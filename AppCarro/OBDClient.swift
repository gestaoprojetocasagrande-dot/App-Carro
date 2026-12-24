import Foundation
import Network
import CarroCore

/// Últimos valores lidos do carro (nil = ainda não chegou ou o carro não dá).
struct OBDReading {
    var rpm: Double?
    var speed: Double?
    /// Valor bruto do PID 11, de 0 a 1.
    var throttle: Double?
    var mapKPa: Double?
    var baroKPa: Double?
}

/// Fala com um ELM327 Wi-Fi por TCP. Tudo corre na fila `queue`; os avisos vão para o fio principal.
final class OBDClient {
    enum Status: Equatable {
        case off, connecting, initializing, searching, live, noCar, retrying
    }

    var onStatus: ((Status) -> Void)?
    var onReading: ((OBDReading) -> Void)?

    private let queue = DispatchQueue(label: "pt.casagrande.appcarro.obd")
    private var connection: NWConnection?
    private var host = "192.168.0.10"
    private var port: UInt16 = 35000
    private var running = false
    /// Muda a cada ligação nova: respostas e temporizadores de ligações antigas são ignorados.
    private var generation = 0
    private var buffer = ""
    private var reply: ((String?) -> Void)?
    private var timeout: DispatchWorkItem?
    private var supported = Set<UInt8>()
    private var reading = OBDReading()
    private var cycle = 0
    private var timeouts = 0
    private var missedRPM = 0

    func start(host: String, port: UInt16) {
        queue.async {
            self.host = host
            self.port = port
            self.running = true
            self.connect()
        }
    }

    func stop() {
        queue.async {
            self.running = false
            self.teardown()
            self.report(.off)
        }
    }

    // MARK: Ligação

    private func connect() {
        teardown()
        guard running, let nwPort = NWEndpoint.Port(rawValue: port) else { return }
        let gen = generation
        report(.connecting)

        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 5
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.prohibitedInterfaceTypes = [.cellular]  // o adaptador está no Wi-Fi

        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: parameters)
        conn.stateUpdateHandler = { [weak self] state in
            guard let self, gen == self.generation else { return }
            switch state {
            case .ready:
                self.receive(on: conn, gen: gen)
                self.runInit(ELM327.initCommands[...])
            case .waiting, .failed:
                self.scheduleReconnect()
            default:
                break
            }
        }
        connection = conn
        conn.start(queue: queue)
    }

    private func teardown() {
        generation += 1
        timeout?.cancel()
        timeout = nil
        reply = nil
        buffer = ""
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
    }

    private func scheduleReconnect() {
        guard running else { return }
        teardown()
        reading = OBDReading()
        deliverReading()
        report(.retrying)
        after(3) { self.connect() }
    }

    private func after(_ seconds: Double, _ work: @escaping () -> Void) {
        let gen = generation
        queue.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.running, gen == self.generation else { return }
            work()
        }
    }

    // MARK: Comandos (um de cada vez, sempre à espera do `>`)

    private func receive(on conn: NWConnection, gen: Int) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
            guard let self, gen == self.generation else { return }
            if let data, !data.isEmpty {
                let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\0", with: "")
                self.buffer += text
                if let end = self.buffer.firstIndex(of: ">") {
                    let answer = String(self.buffer[..<end])
                    self.buffer = ""
                    self.finish(answer)
                }
            }
            if isComplete || error != nil {
                self.scheduleReconnect()
            } else {
                self.receive(on: conn, gen: gen)
            }
        }
    }

    private func send(_ command: String, wait seconds: Double, then handler: @escaping (String?) -> Void) {
        guard let conn = connection else { return }
        let gen = generation
        buffer = ""
        reply = handler
        let work = DispatchWorkItem { [weak self] in
            guard let self, gen == self.generation else { return }
            self.finish(nil)  // o prompt não chegou a tempo
        }
        timeout = work
        queue.asyncAfter(deadline: .now() + seconds, execute: work)
        conn.send(content: Data((command + "\r").utf8), completion: .contentProcessed { [weak self] error in
            guard let self, gen == self.generation, error != nil else { return }
            self.scheduleReconnect()
        })
    }

    private func finish(_ answer: String?) {
        timeout?.cancel()
        timeout = nil
        let handler = reply
        reply = nil
        handler?(answer)
    }

    // MARK: Arranque

    private func runInit(_ commands: ArraySlice<String>) {
        guard let command = commands.first else { return querySupport() }
        report(.initializing)
        send(command, wait: command == "ATZ" ? 5 : 2) { [weak self] answer in
            guard let self else { return }
            guard answer != nil else { return self.scheduleReconnect() }
            self.runInit(commands.dropFirst())
        }
    }

    /// 0100 (e 0120, se existir) para saber que PIDs o carro dá. A primeira vez demora: `SEARCHING...`.
    private func querySupport() {
        report(.searching)
        send(PID.command(PID.supported00), wait: 10) { [weak self] answer in
            guard let self else { return }
            guard let answer else { return self.scheduleReconnect() }
            let lines = ELM327.payloads(ELM327.parse(answer), pid: PID.supported00)
            guard !lines.isEmpty else {
                // Ignição desligada ou carro a dormir: tenta outra vez daqui a pouco.
                self.report(.noCar)
                return self.after(3) { self.querySupport() }
            }
            self.supported = []
            for data in lines { self.supported.formUnion(OBDDecode.supportedPIDs(data, base: 0)) }
            guard self.supported.contains(PID.supported20) else { return self.startReading() }
            self.send(PID.command(PID.supported20), wait: 3) { answer in
                if let answer {
                    for data in ELM327.payloads(ELM327.parse(answer), pid: PID.supported20) {
                        self.supported.formUnion(OBDDecode.supportedPIDs(data, base: 0x20))
                    }
                }
                self.startReading()
            }
        }
    }

    // MARK: Leitura (~10 por segundo)

    private func startReading() {
        timeouts = 0
        missedRPM = 0
        cycle = 0
        report(.live)
        readCycle()
    }

    /// Rotações e acelerador em todos os ciclos; velocidade e MAP alternados; barométrica de vez em quando.
    private func readCycle() {
        let started = Date()
        var pids = [PID.rpm, PID.throttle]
        let useMAP = cycle % 2 == 1 && supported.contains(PID.map)
        pids.append(useMAP ? PID.map : PID.speed)
        if cycle % 50 == 0 && supported.contains(PID.baro) { pids.append(PID.baro) }
        cycle += 1
        readNext(pids[...]) { [weak self] in
            guard let self else { return }
            self.deliverReading()
            let wait = max(0, 0.1 - Date().timeIntervalSince(started))
            self.after(wait) { self.readCycle() }
        }
    }

    private func readNext(_ pids: ArraySlice<UInt8>, done: @escaping () -> Void) {
        guard let pid = pids.first else { return done() }
        send(PID.command(pid), wait: 1.5) { [weak self] answer in
            guard let self else { return }
            if let answer {
                self.timeouts = 0
                self.store(ELM327.parse(answer), pid: pid)
            } else {
                self.timeouts += 1
                if self.timeouts >= 3 { return self.scheduleReconnect() }
            }
            self.readNext(pids.dropFirst(), done: done)
        }
    }

    private func store(_ reply: ELMReply, pid: UInt8) {
        if reply == .unknownCommand && pid != PID.rpm {
            supported.remove(pid)  // `?`: deixa de pedir este PID
            return
        }
        guard let data = ELM327.payload(reply, pid: pid) else {
            // NO DATA, STOPPED, UNABLE TO CONNECT…: o motor deve ter parado.
            if pid == PID.rpm {
                missedRPM += 1
                if missedRPM == 10 {
                    reading.rpm = 0
                    report(.noCar)
                }
            }
            return
        }
        switch pid {
        case PID.rpm:
            if missedRPM >= 10 { report(.live) }
            missedRPM = 0
            reading.rpm = OBDDecode.rpm(data)
        case PID.speed:
            reading.speed = OBDDecode.speed(data)
        case PID.throttle:
            reading.throttle = OBDDecode.throttle(data)
        case PID.map:
            reading.mapKPa = OBDDecode.kPa(data)
        case PID.baro:
            reading.baroKPa = OBDDecode.kPa(data)
        default:
            break
        }
    }

    // MARK: Avisos para a app

    private func report(_ status: Status) {
        let handler = onStatus
        DispatchQueue.main.async { handler?(status) }
    }

    private func deliverReading() {
        let handler = onReading
        let value = reading
        DispatchQueue.main.async { handler?(value) }
    }
}
