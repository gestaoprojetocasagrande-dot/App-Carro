import Foundation
import Combine
import CarroCore

/// Um carro do Tomás (ou outro): as mudanças aprendidas ficam guardadas aqui.
struct CarProfile: Codable, Identifiable, Hashable {
    var id = UUID()
    var make = "Renault"
    var model = "Clio"
    var year = "2021"
    var version = "1.0 TCe GPL"
    var gears: [GearCluster] = []

    var title: String {
        [make, model, year, version].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

/// Estado da app: junta o OBD (ou o modo demo), o estimador da mudança e o som.
final class AppModel: ObservableObject {
    // Leituras para o ecrã
    @Published private(set) var status = "Desligado"
    @Published private(set) var isLive = false
    @Published private(set) var rpm = 0.0
    @Published private(set) var speed: Double?
    @Published private(set) var throttle = 0.0
    /// Pressão do turbo em bar (nil = o carro não dá a pressão no coletor).
    @Published private(set) var boostBar: Double?
    @Published private(set) var gear: Int?
    /// Pé levantado há pouco com rotações altas (chamas na v2).
    @Published private(set) var lifted = false
    @Published private(set) var soundOn = false
    @Published private(set) var soundError: String?

    // Escolhas guardadas
    @Published var engineID: String { didSet { defaults.set(engineID, forKey: "engineID") } }
    @Published var engineVolume: Double { didSet { defaults.set(engineVolume, forKey: "engineVolume") } }
    @Published var turboVolume: Double { didSet { defaults.set(turboVolume, forKey: "turboVolume") } }
    /// Liga ou desliga o som do turbo ou do compressor (sem perder o volume).
    @Published var boostOn: Bool { didSet { defaults.set(boostOn, forKey: "boostOn") } }
    @Published var popsOn: Bool { didSet { defaults.set(popsOn, forKey: "popsOn") } }
    /// Intensidade dos estalos no escape, de 0 a 1.
    @Published var popsLevel: Double { didSet { defaults.set(popsLevel, forKey: "popsLevel") } }
    @Published var demoMode: Bool { didSet { defaults.set(demoMode, forKey: "demoMode"); restartSource() } }
    @Published var demoRPM = 900.0
    @Published var demoThrottle = 0.0
    @Published var host: String { didSet { defaults.set(host, forKey: "host") } }
    @Published var portText: String { didSet { defaults.set(portText, forKey: "port") } }
    /// Guardado para a v2; por agora só decide se a animação aparece com o carro a andar.
    @Published var passenger: Bool { didSet { defaults.set(passenger, forKey: "passenger") } }
    @Published var profiles: [CarProfile] { didSet { saveProfiles() } }
    @Published var profileID: UUID { didSet { profileChanged() } }

    var engine: EngineSpec { EngineCatalog.engine(id: engineID) }
    var profileIndex: Int { profiles.firstIndex { $0.id == profileID } ?? 0 }

    private let defaults = UserDefaults.standard
    private let obd = OBDClient()
    private let sound = SoundEngine()
    private let liveActivity = LiveActivityController()
    private var reading = OBDReading()
    private var calibration = ThrottleCalibration()
    private var gearEstimator: GearEstimator
    private var lift = LiftDetector()
    private var liftUntil = Date.distantPast
    private var lastTick = Date()
    private var readingsSinceSave = 0
    private var timer: Timer?

    init() {
        let d = UserDefaults.standard
        engineID = d.string(forKey: "engineID") ?? EngineCatalog.all[0].id
        engineVolume = d.object(forKey: "engineVolume") as? Double ?? 0.8
        turboVolume = d.object(forKey: "turboVolume") as? Double ?? 0.6
        boostOn = d.object(forKey: "boostOn") as? Bool ?? true
        popsOn = d.object(forKey: "popsOn") as? Bool ?? true
        popsLevel = d.object(forKey: "popsLevel") as? Double ?? 1
        demoMode = d.bool(forKey: "demoMode")
        host = d.string(forKey: "host") ?? "192.168.0.10"
        portText = d.string(forKey: "port") ?? "35000"
        passenger = d.bool(forKey: "passenger")

        var saved: [CarProfile] = []
        if let data = d.data(forKey: "profiles"), let list = try? JSONDecoder().decode([CarProfile].self, from: data) {
            saved = list
        }
        if saved.isEmpty { saved = [CarProfile()] }
        let savedID = d.string(forKey: "profileID").flatMap { UUID(uuidString: $0) }
        let selected = saved.first { $0.id == savedID } ?? saved[0]
        profiles = saved
        profileID = selected.id
        gearEstimator = GearEstimator(clusters: selected.gears)

        obd.onStatus = { [weak self] status in self?.show(status) }
        obd.onReading = { [weak self] reading in self?.handle(reading) }
        CarroActions.perform = { [weak self] action in self?.perform(action) }

        // 20 vezes por segundo: passa os valores ao som (também durante o arrastar dos sliders).
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        restartSource()
    }

    // MARK: Ações

    func toggleSound() {
        if soundOn {
            sound.stop()
            soundOn = false
            liveActivity.end()
            return
        }
        do {
            try sound.start()
            soundOn = true
            soundError = nil
            liveActivity.start(activityState)
        } catch {
            soundError = "Não foi possível ligar o som: \(error.localizedDescription)"
        }
    }

    /// Botões do painel em direto.
    private func perform(_ action: CarroAction) {
        switch action {
        case .sound: toggleSound()
        case .pops: popsOn.toggle()
        case .boost: boostOn.toggle()
        case .nextEngine:
            let all = EngineCatalog.all
            engineID = all[(EngineCatalog.index(of: engineID) + 1) % all.count].id
        }
    }

    private var activityState: CarroActivityAttributes.ContentState {
        let boostName: String?
        switch engine.induction {
        case .turbo, .biturbo: boostName = "Turbo"
        case .supercharger: boostName = "Compressor"
        case .natural: boostName = nil
        }
        return CarroActivityAttributes.ContentState(
            engine: engine.name,
            rpm: Int((rpm / 50).rounded()) * 50,  // de 50 em 50: lê-se melhor e muda menos vezes
            gear: gear,
            pops: popsOn,
            boost: boostOn,
            boostName: boostName
        )
    }

    /// Depois de mudar o IP ou a porta.
    func reconnect() {
        restartSource()
    }

    func addProfile() {
        let profile = CarProfile(make: "", model: "Carro novo", year: "", version: "")
        profiles.append(profile)
        profileID = profile.id
    }

    func deleteProfiles(at offsets: IndexSet) {
        guard profiles.count > offsets.count else { return }
        let removedSelected = offsets.contains(profileIndex)
        for index in offsets.sorted(by: >) { profiles.remove(at: index) }
        if removedSelected { profileID = profiles[0].id }
    }

    func forgetGears() {
        gearEstimator = GearEstimator()
        profiles[profileIndex].gears = []
        gear = nil
    }

    func saveGears() {
        guard profiles.indices.contains(profileIndex),
              profiles[profileIndex].gears != gearEstimator.clusters else { return }
        profiles[profileIndex].gears = gearEstimator.clusters
    }

    // MARK: Fontes: OBD ou demo

    private func restartSource() {
        obd.stop()
        reading = OBDReading()
        speed = nil
        gear = nil
        if demoMode {
            status = "Modo demonstração"
            isLive = false
        } else {
            obd.start(host: host, port: UInt16(portText) ?? 35000)
        }
    }

    private func show(_ status: OBDClient.Status) {
        guard !demoMode else { return }
        isLive = status == .live
        switch status {
        case .off: self.status = "Desligado"
        case .connecting: self.status = "A ligar ao adaptador…"
        case .initializing: self.status = "A preparar o adaptador…"
        case .searching: self.status = "À procura do carro…"
        case .live: self.status = "Ligado ao carro"
        case .noCar: self.status = "O carro não responde (ignição desligada?)"
        case .retrying: self.status = "Sem ligação ao adaptador. Nova tentativa…"
        }
    }

    private func handle(_ latest: OBDReading) {
        guard !demoMode else { return }
        reading = latest
        if let raw = latest.throttle { reading.throttle = calibration.normalize(raw) }
        speed = latest.speed
        if let rpm = latest.rpm, let speed = latest.speed {
            gear = gearEstimator.update(rpm: rpm, speed: speed)
        } else {
            gear = nil
        }
        readingsSinceSave += 1
        if readingsSinceSave >= 300 {  // ~30 s
            readingsSinceSave = 0
            saveGears()
        }
    }

    private func tick() {
        let now = Date()
        let dt = min(now.timeIntervalSince(lastTick), 0.2)
        lastTick = now

        let rpmNow: Double
        let throttleNow: Double
        var realBoost: Double?
        if demoMode {
            rpmNow = demoRPM
            throttleNow = demoThrottle
        } else {
            rpmNow = reading.rpm ?? 0
            throttleNow = reading.throttle ?? 0
            if let map = reading.mapKPa {
                realBoost = OBDDecode.boostBar(mapKPa: map, baroKPa: reading.baroKPa)
            }
        }
        // Sem pressão no coletor, o turbo virtual segue o acelerador e as rotações.
        let synthBoost = realBoost.map { max(0, $0) } ?? EngineSynth.simulatedBoost(rpm: rpmNow, throttle: throttleNow)

        if lift.update(throttle: throttleNow, dt: dt) && rpmNow > 3000 {
            liftUntil = now.addingTimeInterval(1.2)
        }
        let isLifted = now < liftUntil
        if lifted != isLifted { lifted = isLifted }
        if rpm != rpmNow { rpm = rpmNow }
        if throttle != throttleNow { throttle = throttleNow }
        let shownBoost = demoMode ? synthBoost : realBoost
        if boostBar != shownBoost { boostBar = shownBoost }

        var controls = SynthControls()
        controls.engineIndex = EngineCatalog.index(of: engineID)
        controls.rpm = rpmNow
        controls.throttle = throttleNow
        controls.boost = synthBoost
        controls.engineVolume = engineVolume
        controls.turboVolume = boostOn ? turboVolume : 0
        controls.popsLevel = popsOn ? popsLevel : 0
        sound.update(controls)
        if soundOn { liveActivity.update(activityState) }
    }

    // MARK: Perfis

    private func saveProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            defaults.set(data, forKey: "profiles")
        }
    }

    private func profileChanged() {
        defaults.set(profileID.uuidString, forKey: "profileID")
        gearEstimator = GearEstimator(clusters: profiles[profileIndex].gears)
        gear = nil
    }
}
