import Foundation

/// O que a app manda ao sintetizador (vem do OBD ou do modo demo).
public struct SynthControls: Equatable, Sendable {
    public var engineIndex = 0
    /// Rotações do carro; abaixo de 300 o motor está desligado e o som apaga-se.
    public var rpm = 0.0
    /// Acelerador de 0 a 1.
    public var throttle = 0.0
    /// Pressão do turbo, de 0 a ~1 (bar).
    public var boost = 0.0
    public var engineVolume = 0.8
    public var turboVolume = 0.6
    /// Estalos no escape: fator de 0 (nenhum) a 1 (os do motor escolhido).
    public var popsLevel = 1.0

    public init() {}
}

/// Gerador de som do motor, puro (sem AVFoundation): a app chama `render` no fio de áudio.
public final class EngineSynth {
    public let sampleRate: Double
    static let master = 1.4

    // Valores da app: `set` escreve com o cadeado; `render` lê-os sem nunca esperar.
    private let lock = NSLock()
    private var pending = SynthControls()
    private var controls = SynthControls()

    private var spec: EngineSpec
    private var requestedIndex: Int
    private var harmonicScale = 1.0
    private var pulseMean = 0.0

    // Valores suavizados (sem saltos não há estalidos).
    private var rpm = 0.0
    private var throttle = 0.0
    private var onGain = 0.0
    private var engineGain = 0.0
    private var turboGain = 0.0
    private var camMix = 0.0

    // Motor
    private var cyclePhase = 0.0
    private var lastEvent = -1
    private var eventGain = 1.0
    private var lp1 = 0.0
    private var lp2 = 0.0
    private var noiseLP = 0.0
    private var dcIn = 0.0
    private var dcOut = 0.0
    private var body = SVF()
    private var intake = SVF()

    // Estalos no escape
    private var popsLeft = 0
    private var popTimer = 0.0
    private var popEnv = 0.0
    private var popAmp = 0.0
    private var popPhase = 0.0
    /// Estalos já feitos (para os testes).
    private(set) var popCount = 0

    // Turbo e compressor
    private var spool = 0.0
    private var whistlePhase = 0.0
    private var whistlePhase2 = 0.0
    private var whinePhase = 0.0
    private var blowOff = 0.0
    private var air = SVF()
    private var blowOffFilter = SVF()

    private var lift = LiftDetector()
    private var random = XorShift(seed: 0x2545F4914F6CDD1D)

    public init(sampleRate: Double, engineIndex: Int = 0) {
        self.sampleRate = sampleRate
        spec = EngineCatalog.all[0]
        requestedIndex = engineIndex
        pending.engineIndex = engineIndex
        controls.engineIndex = engineIndex
        selectEngine(engineIndex)
        rpm = spec.idleRPM
    }

    /// Chamado pela app; o fio de áudio apanha os valores no bloco seguinte.
    public func set(_ newControls: SynthControls) {
        lock.lock()
        pending = newControls
        lock.unlock()
    }

    /// Pressão do turbo inventada pelo acelerador e pelas rotações (modo demo, ou carro sem PID 0B).
    public static func simulatedBoost(rpm: Double, throttle: Double) -> Double {
        let spoolUp = min(max((rpm - 1500) / 2000, 0), 1)
        return min(max(throttle, 0), 1) * spoolUp
    }

    /// Para os testes: devolve `frames` amostras em estéreo.
    public func render(frames: Int) -> (left: [Float], right: [Float]) {
        guard frames > 0 else { return ([], []) }
        var left = [Float](repeating: 0, count: frames)
        var right = [Float](repeating: 0, count: frames)
        left.withUnsafeMutableBufferPointer { l in
            right.withUnsafeMutableBufferPointer { r in
                render(frames: frames, into: (left: l.baseAddress!, right: r.baseAddress!))
            }
        }
        return (left, right)
    }

    /// Escreve `frames` amostras nos canais esquerdo e direito (Float, não intercalados).
    public func render(frames: Int, into channels: (left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>)) {
        if lock.`try`() {
            controls = pending
            lock.unlock()
        }
        if controls.engineIndex != requestedIndex {
            requestedIndex = controls.engineIndex
            selectEngine(requestedIndex)
        }

        let dt = 1 / sampleRate
        let kRPM = smoothing(0.08, dt)
        let kFast = smoothing(0.05, dt)
        let kOn = smoothing(0.3, dt)
        let kSpoolUp = smoothing(0.25, dt)
        let kSpoolDown = smoothing(0.6, dt)
        let blowOffDecay = exp(-dt / 0.35)
        let popDecay = exp(-dt / 0.012)

        let idle = spec.idleRPM
        let redline = spec.redlineRPM
        let cylinders = spec.cylinders
        let pattern = spec.firingPattern
        let harmonics = spec.harmonics
        let sharpness = spec.pulseSharpness
        let muffle = spec.muffle
        let noiseLevel = spec.noise
        let pops = spec.pops * min(max(controls.popsLevel, 0), 1)
        let baseCutoff = spec.cutoffHz * (1 - 0.6 * muffle)
        let bodyF = SVF.coefficient(spec.bodyHz, sampleRate)
        let noiseCoef = onePole(2500 * (1 - 0.5 * muffle), dt)
        let camRPM = spec.camChangeRPM ?? Double.infinity
        let hasTurbo = spec.induction == .turbo || spec.induction == .biturbo
        let twinTurbo = spec.induction == .biturbo
        let hasCompressor = spec.induction == .supercharger
        let center = EngineSynth.pan(0)
        let turboSide = hasCompressor ? center : EngineSynth.pan(spec.turboPan)

        let running = controls.rpm >= 300
        let targetRPM = running ? min(max(controls.rpm, idle), redline) : idle
        let targetOn = running ? 1.0 : 0.0
        let targetThrottle = min(max(controls.throttle, 0), 1)
        let targetBoost = min(max(controls.boost, 0), 1.5)
        let targetEngineVolume = controls.engineVolume
        let targetTurboVolume = controls.turboVolume
        let twoPi = 2 * Double.pi

        for i in 0..<frames {
            rpm += (targetRPM - rpm) * kRPM
            throttle += (targetThrottle - throttle) * kFast
            onGain += (targetOn - onGain) * kOn
            engineGain += (targetEngineVolume - engineGain) * kFast
            turboGain += (targetTurboVolume - turboGain) * kFast
            let camTarget: Double = rpm > camRPM ? 1 : 0
            camMix += (camTarget - camMix) * kFast
            let rpmNorm = rpm / redline
            let white = random.signed()
            let lifted = lift.update(throttle: targetThrottle, dt: dt)

            // Ciclo de 720° (duas voltas): rpm/120 ciclos por segundo, uma explosão por cilindro.
            cyclePhase = wrap(cyclePhase + rpm / 120 * dt)
            let x = cyclePhase * Double(cylinders)
            let event = min(Int(x), cylinders - 1)
            let p = x - Double(event)
            if event != lastEvent {
                lastEvent = event
                eventGain = nextEventGain(pattern[event % pattern.count])
            }
            let envelope = exp(-p * sharpness)
            var harm = 0.0
            for h in 0..<harmonics.count {
                harm += harmonics[h] * sin(twoPi * Double(h + 1) * x)
            }
            let tone = eventGain * (envelope - pulseMean + 0.8 * harm * harmonicScale)

            // Mais brilho com carga e rotações; abafado se o motor vem de trás.
            let loadBright = 0.55 + 0.9 * throttle
            let rpmBright = 0.7 + 0.6 * rpmNorm
            let camBright = 1 + 0.8 * camMix
            let a = onePole(baseCutoff * loadBright * rpmBright * camBright, dt)
            lp1 += (tone - lp1) * a
            lp2 += (lp1 - lp2) * a
            let resonance = body.process(lp2, f: bodyF, damping: 0.7).band

            // Ruído do escape (aos impulsos) e da admissão (sobe com o acelerador).
            noiseLP += (white - noiseLP) * noiseCoef
            let exhaustNoise = noiseLP * (0.3 + envelope) * (0.25 + 0.75 * throttle)
            let intakeF = SVF.coefficient(900 + 1800 * rpmNorm, sampleRate)
            let intakeNoise = intake.process(white, f: intakeF, damping: 0.9).band * throttle * rpmNorm
            var engine = lp2 + 0.6 * resonance + noiseLevel * (exhaustNoise + 0.8 * intakeNoise)
            engine *= (0.35 + 0.65 * throttle) * onGain * engineGain

            // Estalos no escape ao levantar o pé com rotações altas.
            if lifted && rpm > 3000 && pops > 0 {
                popsLeft = 3 + Int(random.unit() * 6 * pops)
                popTimer = 0.03
            }
            if targetThrottle > 0.3 { popsLeft = 0 }
            if popsLeft > 0 {
                popTimer -= dt
                if popTimer <= 0 {
                    popsLeft -= 1
                    popCount += 1
                    popEnv = 1
                    popAmp = pops * (0.4 + 0.6 * random.unit())
                    popTimer = 0.04 + 0.12 * random.unit()
                }
            }
            popEnv *= popDecay
            popPhase = wrap(popPhase + 70 * dt)
            let pop = popEnv * popAmp * (0.7 * white + sin(twoPi * popPhase))
            engine += 0.8 * pop * onGain * engineGain

            // Tira a componente contínua.
            let dcFree = engine - dcIn + 0.999 * dcOut
            dcIn = engine
            dcOut = dcFree

            var boostSound = 0.0
            if hasTurbo {
                // Assobio que acompanha a pressão, sopro (blow-off) ao levantar o pé.
                let spoolK = targetBoost > spool ? kSpoolUp : kSpoolDown
                spool += (targetBoost - spool) * spoolK
                let whistleHz = 1800 + 5200 * spool
                whistlePhase = wrap(whistlePhase + whistleHz * dt)
                var whistle = sin(twoPi * whistlePhase)
                if twinTurbo {
                    whistlePhase2 = wrap(whistlePhase2 + 1.04 * whistleHz * dt)
                    whistle = 0.6 * (whistle + sin(twoPi * whistlePhase2))
                }
                let airF = SVF.coefficient(whistleHz, sampleRate)
                let hiss = air.process(white, f: airF, damping: 0.3).band
                let spoolLevel = spool * spool * (0.3 + 0.7 * throttle)
                boostSound = 0.5 * spoolLevel * (0.5 * whistle + 0.5 * hiss)
                if lifted && spool > 0.25 { blowOff = min(spool, 1) }
                blowOff *= blowOffDecay
                let blowOffF = SVF.coefficient(500 + 1800 * blowOff, sampleRate)
                let puff = blowOffFilter.process(white, f: blowOffF, damping: 0.5).band
                boostSound += 0.9 * blowOff * puff
            } else if hasCompressor {
                // Compressor de lóbulos: assobio proporcional às rotações.
                whinePhase = wrap(whinePhase + rpm / 60 * 16 * dt)
                let angle = twoPi * whinePhase
                let whine = sin(angle) + 0.4 * sin(2 * angle) + 0.2 * sin(3 * angle)
                boostSound = 0.3 * whine * rpmNorm * (0.35 + 0.65 * throttle)
            }
            boostSound *= turboGain * onGain

            let l = dcFree * center.left + boostSound * turboSide.left
            let r = dcFree * center.right + boostSound * turboSide.right
            channels.left[i] = Float(tanh(EngineSynth.master * l))
            channels.right[i] = Float(tanh(EngineSynth.master * r))
        }
    }

    private func selectEngine(_ index: Int) {
        let all = EngineCatalog.all
        spec = all[min(max(index, 0), all.count - 1)]
        let sum = spec.harmonics.reduce(0, +)
        harmonicScale = sum > 0 ? 1 / sum : 0
        let k = spec.pulseSharpness
        pulseMean = (1 - exp(-k)) / k
    }

    /// Força da próxima explosão: o padrão do motor, mais irregular perto do ralenti.
    private func nextEventGain(_ base: Double) -> Double {
        let nearIdle = max(0, 1 - (rpm - spec.idleRPM) / 800)
        let rough = spec.roughness * (1 + 2 * nearIdle)
        var gain = base * (1 + rough * random.signed())
        if spec.idleMisfire > 0 && random.unit() < spec.idleMisfire * nearIdle {
            gain *= 0.25
        }
        return gain
    }

    /// Pan de potência constante: −1 esquerda, 0 centro, 1 direita.
    static func pan(_ position: Double) -> (left: Double, right: Double) {
        let angle = (min(max(position, -1), 1) + 1) * Double.pi / 4
        return (cos(angle), sin(angle))
    }
}

/// Deteta o pé a sair do acelerador depressa (para o blow-off, os estalos e as chamas).
public struct LiftDetector: Sendable {
    private var fast = 0.0
    private var slow = 0.0
    private var armed = true

    public init() {}

    /// `throttle` de 0 a 1; `dt` em segundos desde a última chamada. Dá true uma vez por levantamento.
    public mutating func update(throttle: Double, dt: Double) -> Bool {
        fast += (throttle - fast) * min(1, dt / 0.03)
        slow += (throttle - slow) * min(1, dt / 0.35)
        let drop = slow - fast
        if armed && drop > 0.3 {
            armed = false
            return true
        }
        if drop < 0.05 { armed = true }
        return false
    }
}

/// Filtro de estado variável (Chamberlin): passa-baixo e passa-banda.
struct SVF {
    var low = 0.0
    var band = 0.0

    mutating func process(_ input: Double, f: Double, damping: Double) -> (low: Double, band: Double) {
        low += f * band
        let high = input - low - damping * band
        band += f * high
        return (low, band)
    }

    /// Limitado a sampleRate/8 para o filtro ficar estável.
    static func coefficient(_ hz: Double, _ sampleRate: Double) -> Double {
        2 * sin(Double.pi * min(hz, sampleRate / 8) / sampleRate)
    }
}

/// Gerador aleatório rápido e determinista (seguro no fio de áudio).
struct XorShift {
    var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    /// 0 ..< 1
    mutating func unit() -> Double {
        Double(next() >> 11) * 0x1p-53
    }

    /// −1 ..< 1
    mutating func signed() -> Double {
        unit() * 2 - 1
    }
}

/// Coeficiente de uma suavização de 1.ª ordem com constante de tempo `tau` (s).
private func smoothing(_ tau: Double, _ dt: Double) -> Double {
    1 - exp(-dt / tau)
}

/// Coeficiente de um passa-baixo de 1.ª ordem com corte em `hz`.
private func onePole(_ hz: Double, _ dt: Double) -> Double {
    1 - exp(-2 * Double.pi * hz * dt)
}

/// Fase em [0, 1): os incrementos são sempre menores que 1.
private func wrap(_ phase: Double) -> Double {
    phase >= 1 ? phase - 1 : phase
}
