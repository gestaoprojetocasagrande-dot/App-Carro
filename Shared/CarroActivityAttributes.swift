import ActivityKit

/// Painel em direto enquanto o som está ligado (na app e na extensão de widgets).
struct CarroActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var engine: String
        var rpm: Int
        /// nil = mudança desconhecida.
        var gear: Int?
        var pops: Bool
        var boost: Bool
        /// «Turbo» ou «Compressor»; nil num motor atmosférico.
        var boostName: String?
    }
}
