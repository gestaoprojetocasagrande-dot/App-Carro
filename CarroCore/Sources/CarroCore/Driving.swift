import Foundation

/// Uma relação de caixa aprendida: km/h por cada 1000 rpm.
public struct GearCluster: Codable, Hashable, Sendable {
    public var ratio: Double
    public var count: Int

    public init(ratio: Double, count: Int) {
        self.ratio = ratio
        self.count = count
    }
}

/// Estima a mudança engatada pela razão velocidade/rotações.
/// As relações aprendem-se por agrupamento enquanto se conduz; a app guarda `clusters` no perfil do carro.
public struct GearEstimator: Sendable {
    public var clusters: [GearCluster]
    private var window: [Double] = []

    static let windowSize = 5          // ~0,5 s a 10 leituras por segundo
    static let joinTolerance = 0.07    // a mesma relação, com ruído
    static let matchTolerance = 0.12   // metade da distância típica entre duas mudanças
    static let confirmCount = 30       // ~3 s estável até contar como mudança
    static let minSpeed = 5.0          // abaixo disto o carro está parado: «–»
    static let learnSpeed = 10.0       // abaixo disto a velocidade inteira do OBD é imprecisa
    static let maxClusters = 16

    public init(clusters: [GearCluster] = []) {
        self.clusters = clusters
    }

    /// Relações confirmadas, da 1.ª para a última.
    public var learnedRatios: [Double] {
        clusters.filter { $0.count >= Self.confirmCount }.map { $0.ratio }.sorted()
    }

    /// Junta uma leitura e devolve a mudança (1, 2, …), ou nil se o carro está parado,
    /// se a embraiagem patina (razão instável) ou se ainda não aprendeu essa relação.
    public mutating func update(rpm: Double, speed: Double) -> Int? {
        guard speed >= Self.minSpeed, rpm >= 500 else {
            window.removeAll()
            return nil
        }
        window.append(speed / rpm * 1000)
        if window.count > Self.windowSize { window.removeFirst() }
        guard window.count == Self.windowSize else { return nil }

        let mean = window.reduce(0, +) / Double(window.count)
        // A velocidade do OBD vem em km/h inteiros: a baixa velocidade aceita mais variação.
        let tolerance = 0.04 + 0.6 / speed
        guard window.allSatisfy({ abs($0 - mean) <= mean * tolerance }) else { return nil }

        if speed >= Self.learnSpeed { learn(mean) }
        return gear(for: mean)
    }

    public func gear(for ratio: Double) -> Int? {
        let ratios = learnedRatios
        guard let best = ratios.indices.min(by: { abs(ratios[$0] - ratio) < abs(ratios[$1] - ratio) }),
              abs(ratios[best] - ratio) <= ratios[best] * Self.matchTolerance
        else { return nil }
        return best + 1
    }

    mutating func learn(_ ratio: Double) {
        let nearest = clusters.indices.min(by: { abs(clusters[$0].ratio - ratio) < abs(clusters[$1].ratio - ratio) })
        if let i = nearest, abs(clusters[i].ratio - ratio) <= clusters[i].ratio * Self.joinTolerance {
            clusters[i].count += 1
            let weight = Double(min(clusters[i].count, 200))
            clusters[i].ratio += (ratio - clusters[i].ratio) / weight
        } else {
            clusters.append(GearCluster(ratio: ratio, count: 1))
            if clusters.count > Self.maxClusters,
               let weakest = clusters.indices.min(by: { clusters[$0].count < clusters[$1].count }) {
                clusters.remove(at: weakest)
            }
        }
        // Junta grupos vizinhos que se aproximaram.
        clusters.sort { $0.ratio < $1.ratio }
        var i = 0
        while i + 1 < clusters.count {
            let a = clusters[i]
            let b = clusters[i + 1]
            if b.ratio - a.ratio <= a.ratio * Self.joinTolerance {
                let n = a.count + b.count
                let merged = (a.ratio * Double(a.count) + b.ratio * Double(b.count)) / Double(n)
                clusters[i] = GearCluster(ratio: merged, count: n)
                clusters.remove(at: i + 1)
            } else {
                i += 1
            }
        }
    }
}

/// O PID 11 raramente vai de 0 a 100 %: com o pé levantado lê ~15 % e a fundo ~80 %.
/// Aprende o mínimo e o máximo vistos e devolve o acelerador de 0 a 1.
public struct ThrottleCalibration: Sendable {
    public private(set) var low = 1.0
    public private(set) var high = 0.0

    public init() {}

    public mutating func normalize(_ raw: Double) -> Double {
        low = min(low, raw)
        high = max(high, raw, low + 0.6)
        return min(max((raw - low) / (high - low), 0), 1)
    }
}
