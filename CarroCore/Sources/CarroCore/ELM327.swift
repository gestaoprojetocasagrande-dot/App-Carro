import Foundation

/// Resposta do ELM327, já sem o prompt `>` nem o `SEARCHING...`.
public enum ELMReply: Equatable, Sendable {
    /// Uma linha de bytes por cada centralina que respondeu.
    case data([[UInt8]])
    case noData
    /// `?`: o adaptador não percebeu o comando.
    case unknownCommand
    /// `UNABLE TO CONNECT`, `CAN ERROR`, `STOPPED`, …
    case error(String)
}

public enum ELM327 {
    /// Arranque do adaptador, um comando de cada vez, sempre à espera do prompt `>`.
    public static let initCommands = ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0"]

    static let errorMarkers = [
        "UNABLE TO CONNECT", "ERROR", "STOPPED", "BUS BUSY", "BUFFER FULL",
        "LV RESET", "ACT ALERT", "NO RESPONSE",
    ]

    /// Lê o texto que chegou antes do `>` (com ou sem espaços, com `\r` ou `\n`).
    public static func parse(_ raw: String) -> ELMReply {
        let text = raw.uppercased()
            .replacingOccurrences(of: ">", with: "")
            .replacingOccurrences(of: "SEARCHING...", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var lines: [[UInt8]] = []
        for part in text.split(separator: "\n") {
            let line = part.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line == "NO DATA" { return .noData }
            if line == "?" { return .unknownCommand }
            if errorMarkers.contains(where: { line.contains($0) }) { return .error(line) }
            // Linhas que não são hexadecimal (eco, «OK», versão) ficam de fora.
            if let bytes = hexBytes(line) { lines.append(bytes) }
        }
        return lines.isEmpty ? .noData : .data(lines)
    }

    /// Bytes de dados (A, B, …) de cada linha `41 <pid> …` da resposta.
    public static func payloads(_ reply: ELMReply, pid: UInt8) -> [[UInt8]] {
        guard case .data(let lines) = reply else { return [] }
        return lines
            .filter { $0.count >= 2 && $0[0] == 0x41 && $0[1] == pid }
            .map { Array($0.dropFirst(2)) }
    }

    public static func payload(_ reply: ELMReply, pid: UInt8) -> [UInt8]? {
        payloads(reply, pid: pid).first
    }

    static func hexBytes(_ line: String) -> [UInt8]? {
        let hex = Array(line.filter { !$0.isWhitespace })
        guard !hex.isEmpty, hex.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(hex.count / 2)
        var i = 0
        while i < hex.count {
            guard let high = hex[i].hexDigitValue, let low = hex[i + 1].hexDigitValue else { return nil }
            bytes.append(UInt8(high * 16 + low))
            i += 2
        }
        return bytes
    }
}

/// PIDs do modo 01 que a app usa.
public enum PID {
    public static let supported00: UInt8 = 0x00
    public static let supported20: UInt8 = 0x20
    public static let map: UInt8 = 0x0B
    public static let rpm: UInt8 = 0x0C
    public static let speed: UInt8 = 0x0D
    public static let throttle: UInt8 = 0x11
    public static let baro: UInt8 = 0x33

    /// `0x0C` → `"010C"`.
    public static func command(_ pid: UInt8) -> String {
        let hex = String(pid, radix: 16, uppercase: true)
        return "01" + (hex.count == 1 ? "0" + hex : hex)
    }
}

/// Fórmulas SAE J1979 dos PIDs.
public enum OBDDecode {
    /// (256·A + B) / 4
    public static func rpm(_ d: [UInt8]) -> Double? {
        guard d.count >= 2 else { return nil }
        return (Double(d[0]) * 256 + Double(d[1])) / 4
    }

    /// km/h
    public static func speed(_ d: [UInt8]) -> Double? {
        d.first.map { Double($0) }
    }

    /// Posição do acelerador de 0 a 1 (A / 255).
    public static func throttle(_ d: [UInt8]) -> Double? {
        d.first.map { Double($0) / 255 }
    }

    /// Pressão no coletor (0B) ou barométrica (33), em kPa.
    public static func kPa(_ d: [UInt8]) -> Double? {
        d.first.map { Double($0) }
    }

    /// Bitmap do 0100/0120: o bit 7 do 1.º byte é o PID base+1 … o bit 0 do 4.º byte é base+0x20.
    public static func supportedPIDs(_ d: [UInt8], base: UInt8) -> Set<UInt8> {
        var set = Set<UInt8>()
        for (i, byte) in d.prefix(4).enumerated() {
            for bit in 0..<8 where byte & (UInt8(0x80) >> bit) != 0 {
                set.insert(base + UInt8(i * 8 + bit + 1))
            }
        }
        return set
    }

    /// Pressão do turbo em bar = MAP − barométrica. Sem PID 33, usa a pressão normal ao nível do mar.
    public static func boostBar(mapKPa: Double, baroKPa: Double?) -> Double {
        (mapKPa - (baroKPa ?? 101.3)) / 100
    }
}
