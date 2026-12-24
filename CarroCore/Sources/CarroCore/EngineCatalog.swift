import Foundation

public enum Induction: String, Sendable {
    case natural, turbo, biturbo, supercharger
}

/// Os números de um motor virtual: servem para o som e, na v2, para a animação.
public struct EngineSpec: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var summary: String
    /// Cilindros equivalentes num motor a 4 tempos (o rotativo de 2 rotores conta como 4).
    public var cylinders: Int
    public var induction: Induction
    public var idleRPM: Double
    public var redlineRPM: Double
    /// Força de cada explosão ao longo de um ciclo de 720°: dá a irregularidade
    /// (V8 de cambota cruzada, 5 cilindros, boxer). `[1]` = explosões todas iguais.
    public var firingPattern: [Double] = [1]
    /// Amplitudes dos harmónicos da frequência de explosão.
    public var harmonics: [Double]
    /// Variação aleatória de explosão para explosão (mais no ralenti).
    public var roughness: Double = 0.03
    /// Decaimento de cada impulso: maior = mais seco e metálico.
    public var pulseSharpness: Double = 8
    /// Brilho base do filtro do escape, em Hz.
    public var cutoffHz: Double
    /// Ressonância do escape, em Hz.
    public var bodyHz: Double
    /// Ruído de admissão e de escape.
    public var noise: Double = 0.25
    /// 0 = motor à frente; 1 = motor atrás, mais abafado.
    public var muffle: Double = 0
    /// Lado do turbo: −1 esquerda … 1 direita.
    public var turboPan: Double = 0.6
    /// Estalos no escape ao levantar o pé.
    public var pops: Double = 0
    /// Rotações a que o som muda de tom (comando de válvulas variável).
    public var camChangeRPM: Double? = nil
    /// Soluços no ralenti (rotativo).
    public var idleMisfire: Double = 0

    /// Explosões por segundo num 4 tempos: rpm/60 × cilindros/2.
    public func firingFrequency(rpm: Double) -> Double {
        rpm / 60 * Double(cylinders) / 2
    }
}

/// Os 12 motores do brainstorm, com nomes genéricos e sem marcas.
public enum EngineCatalog {
    public static let all: [EngineSpec] = [
        EngineSpec(
            id: "v8-classico", name: "Americano clássico",
            summary: "V8 de 6,4 L dos anos 60, atmosférico, com carburador. Grave e borbulhante; o ralenti abana.",
            cylinders: 8, induction: .natural, idleRPM: 600, redlineRPM: 5000,
            firingPattern: [1.0, 0.6, 0.9, 0.95, 0.55, 0.85, 0.7, 0.65],
            harmonics: [1.0, 0.5, 0.25, 0.12, 0.06],
            roughness: 0.12, pulseSharpness: 5, cutoffHz: 700, bodyHz: 90, noise: 0.35, pops: 0.4),
        EngineSpec(
            id: "v8-compressor", name: "Americano com compressor",
            summary: "V8 com compressor de lóbulos. O assobio do compressor sobe com as rotações.",
            cylinders: 8, induction: .supercharger, idleRPM: 750, redlineRPM: 6500,
            firingPattern: [1.0, 0.75, 0.92, 0.95, 0.7, 0.88, 0.8, 0.75],
            harmonics: [1.0, 0.55, 0.3, 0.15, 0.08],
            roughness: 0.07, pulseSharpness: 6, cutoffHz: 1000, bodyHz: 120, pops: 0.5),
        EngineSpec(
            id: "v8-plano", name: "Americano moderno",
            summary: "V8 de cambota plana, atmosférico. Mais agudo e rápido, a rasgar.",
            cylinders: 8, induction: .natural, idleRPM: 800, redlineRPM: 8200,
            firingPattern: [1.0, 0.9],
            harmonics: [1.0, 0.7, 0.5, 0.35, 0.2, 0.12],
            roughness: 0.04, pulseSharpness: 9, cutoffHz: 2000, bodyHz: 220, pops: 0.5),
        EngineSpec(
            id: "v12-italiano", name: "Italiano",
            summary: "V12 atmosférico, ao centro e atrás. Agudo, a cantar nas altas.",
            cylinders: 12, induction: .natural, idleRPM: 1000, redlineRPM: 9000,
            harmonics: [1.0, 0.8, 0.6, 0.45, 0.3, 0.2, 0.12],
            roughness: 0.02, pulseSharpness: 12, cutoffHz: 3000, bodyHz: 330, muffle: 0.25, pops: 0.4),
        EngineSpec(
            id: "i6-biturbo", name: "Japonês",
            summary: "6 cilindros em linha, biturbo, dos anos 90. Muito suave; turbos do lado direito.",
            cylinders: 6, induction: .biturbo, idleRPM: 800, redlineRPM: 7000,
            harmonics: [1.0, 0.45, 0.3, 0.15, 0.08],
            roughness: 0.02, pulseSharpness: 8, cutoffHz: 1500, bodyHz: 180, turboPan: 0.7, pops: 0.5),
        EngineSpec(
            id: "i4-alta", name: "Japonês de alta rotação",
            summary: "4 cilindros atmosférico. Muda de tom às 6000 rpm e arranha nas altas, como uma moto.",
            cylinders: 4, induction: .natural, idleRPM: 900, redlineRPM: 9000,
            harmonics: [1.0, 0.6, 0.45, 0.35, 0.25, 0.2],
            roughness: 0.04, pulseSharpness: 10, cutoffHz: 1700, bodyHz: 280, pops: 0.3, camChangeRPM: 6000),
        EngineSpec(
            id: "rotativo", name: "Japonês rotativo",
            summary: "Rotativo de dois rotores. Zumbido metálico; ralenti aos soluços.",
            cylinders: 4, induction: .natural, idleRPM: 1000, redlineRPM: 9000,
            firingPattern: [1.0, 0.9],
            harmonics: [1.0, 0.3, 0.7, 0.2, 0.5, 0.15, 0.35],
            roughness: 0.06, pulseSharpness: 14, cutoffHz: 3200, bodyHz: 420, noise: 0.2, pops: 0.8,
            idleMisfire: 0.25),
        EngineSpec(
            id: "boxer6", name: "Alemão boxer",
            summary: "6 cilindros boxer atmosférico, com o motor atrás. Uivo seco e mecânico, a vir de trás.",
            cylinders: 6, induction: .natural, idleRPM: 900, redlineRPM: 9000,
            firingPattern: [1.0, 0.86, 0.95, 0.82, 0.98, 0.88],
            harmonics: [1.0, 0.65, 0.5, 0.3, 0.25, 0.15],
            roughness: 0.04, pulseSharpness: 10, cutoffHz: 2300, bodyHz: 240, muffle: 0.6, pops: 0.3),
        EngineSpec(
            id: "i5-turbo", name: "Alemão de 5 cilindros",
            summary: "5 cilindros em linha, turbo do lado esquerdo. Rouco e irregular, som de rali; estalos no escape.",
            cylinders: 5, induction: .turbo, idleRPM: 850, redlineRPM: 7000,
            firingPattern: [1.0, 0.8, 0.92, 0.72, 0.88],
            harmonics: [1.0, 0.55, 0.4, 0.2, 0.1],
            roughness: 0.06, pulseSharpness: 7, cutoffHz: 1400, bodyHz: 160, turboPan: -0.7, pops: 1.0),
        EngineSpec(
            id: "v8-biturbo", name: "Alemão biturbo",
            summary: "V8 biturbo com os turbos dentro do V. Força grave, com o sopro dos dois turbos.",
            cylinders: 8, induction: .biturbo, idleRPM: 700, redlineRPM: 7200,
            firingPattern: [1.0, 0.8, 0.93, 0.96, 0.78, 0.9, 0.85, 0.8],
            harmonics: [1.0, 0.5, 0.3, 0.15, 0.08],
            roughness: 0.05, pulseSharpness: 6, cutoffHz: 1100, bodyHz: 130, turboPan: 0.35, pops: 0.7),
        EngineSpec(
            id: "v12-ingles", name: "Inglês",
            summary: "V12 de grande turismo, atmosférico. Suave e encorpado, elegante.",
            cylinders: 12, induction: .natural, idleRPM: 650, redlineRPM: 6800,
            harmonics: [1.0, 0.6, 0.35, 0.2, 0.1],
            roughness: 0.02, pulseSharpness: 8, cutoffHz: 1300, bodyHz: 150),
        EngineSpec(
            id: "i4-otto", name: "Ciclo Otto puro",
            summary: "4 cilindros atmosférico simples, sem turbo nem compressor. O som de referência.",
            cylinders: 4, induction: .natural, idleRPM: 800, redlineRPM: 6500,
            harmonics: [1.0, 0.4, 0.2, 0.1],
            roughness: 0.03, pulseSharpness: 7, cutoffHz: 1100, bodyHz: 200),
    ]

    public static func engine(id: String) -> EngineSpec {
        all.first { $0.id == id } ?? all[0]
    }

    public static func index(of id: String) -> Int {
        all.firstIndex { $0.id == id } ?? 0
    }
}
