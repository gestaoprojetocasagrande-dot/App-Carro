import AppIntents

/// O que os botões do painel em direto pedem à app.
enum CarroAction {
    case sound, pops, boost, nextEngine
}

/// A app regista aqui o que fazer. Na extensão fica nil: os `LiveActivityIntent` correm no processo da app.
enum CarroActions {
    static var perform: ((CarroAction) -> Void)?
}

// Públicos para a compilação Release não os retirar da app, onde nenhum código os chama.

public struct ToggleSoundIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Ligar ou desligar o som"
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        CarroActions.perform?(.sound)
        return .result()
    }
}

public struct TogglePopsIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Ligar ou desligar os estalos"
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        CarroActions.perform?(.pops)
        return .result()
    }
}

public struct ToggleBoostIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Ligar ou desligar o turbo ou o compressor"
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        CarroActions.perform?(.boost)
        return .result()
    }
}

public struct NextEngineIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Passar ao motor seguinte"
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        CarroActions.perform?(.nextEngine)
        return .result()
    }
}
