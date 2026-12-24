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
        synth?.set(newControls)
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
    }
}
