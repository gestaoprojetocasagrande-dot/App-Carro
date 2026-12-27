import AVFoundation
import CarroCore

/// Liga o `EngineSynth` às colunas: AVAudioEngine + AVAudioSourceNode, em estéreo,
/// com a sessão `.playback` + `.mixWithOthers` (toca por cima da música e em segundo plano).
final class SoundEngine {
    private let engine = AVAudioEngine()
    private var synth: EngineSynth?
    private var controls = SynthControls()
    private var observers: [NSObjectProtocol] = []
    private(set) var isOn = false

    // Som real: se o bundle tiver `som-<id>.caf`, a gravação toca em loop e acelera com as rotações
    // (o sintetizador fica só com o turbo e os estalos). Sem gravação, fica o som sintetizado.
    private let player = AVAudioPlayerNode()
    private let varispeed = AVAudioUnitVarispeed()
    private var amostraTentada: String?
    private var amostraRPM: Double?
    /// Rotações a que cada gravação foi feita (medidas pela frequência das explosões).
    static let rpmDasAmostras: [String: Double] = [
        "v8-classico": 470, "v8-plano": 1670, "boxer6": 1200, "i4-otto": 1380,
        "i4-alta": 1580, "i6-biturbo": 1730, "v8-compressor": 1930,
    ]

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            self?.handleInterruption(note)
        })
        // Mudou a saída (CarPlay, Bluetooth, auscultadores): o motor de áudio para e é preciso arrancá-lo.
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.resume()
        })
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    func start() throws {
        guard !isOn else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
        if synth == nil { attachSynth() }
        engine.prepare()
        try engine.start()
        if amostraRPM != nil { player.play() }
        isOn = true
    }

    func stop() {
        guard isOn else { return }
        isOn = false
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func update(_ newControls: SynthControls) {
        controls = newControls
        let all = EngineCatalog.all
        carregaAmostra(all[min(max(newControls.engineIndex, 0), all.count - 1)].id)
        var forSynth = newControls
        if let base = amostraRPM {
            forSynth.engineVolume = 0
            varispeed.rate = Float(min(max(newControls.rpm / base, 0.25), 4))
            player.volume = newControls.rpm < 300 ? 0 : Float(newControls.engineVolume * (0.45 + 0.55 * newControls.throttle))
        }
        synth?.set(forSynth)
    }

    private func carregaAmostra(_ id: String) {
        guard id != amostraTentada else { return }
        amostraTentada = id
        player.stop()
        amostraRPM = nil
        guard let url = Bundle.main.url(forResource: "som-\(id)", withExtension: "caf"),
              let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil
        else { return }
        if player.engine == nil { engine.attach(player); engine.attach(varispeed) }
        engine.connect(player, to: varispeed, format: buffer.format)
        engine.connect(varispeed, to: engine.mainMixerNode, format: buffer.format)
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        amostraRPM = Self.rpmDasAmostras[id] ?? 1000
        if engine.isRunning { player.play() }
    }

    private func attachSynth() {
        let hardwareRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let sampleRate = hardwareRate > 0 ? hardwareRate : 48_000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return }
        let synth = EngineSynth(sampleRate: sampleRate, engineIndex: controls.engineIndex)
        synth.set(controls)
        // Fio de áudio: só chama o sintetizador, sem alocar nem esperar.
        let node = AVAudioSourceNode(format: format) { (_, _, frameCount, audioBufferList) -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard buffers.count >= 2,
                  let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
                  let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
            else { return noErr }
            synth.render(frames: Int(frameCount), into: (left: left, right: right))
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        self.synth = synth
    }

    private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw),
              type == .ended
        else { return }
        resume()
    }

    private func resume() {
        guard isOn, !engine.isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        engine.prepare()
        try? engine.start()
        if amostraRPM != nil { player.play() }
    }
}
