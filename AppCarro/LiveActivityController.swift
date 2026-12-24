import ActivityKit
import Foundation

/// Começa, atualiza e termina o painel em direto. A app continua a correr em segundo plano por causa do áudio,
/// por isso as atualizações também chegam com o ecrã bloqueado.
final class LiveActivityController {
    typealias State = CarroActivityAttributes.ContentState

    private var activity: Activity<CarroActivityAttributes>?
    private var sent: State?
    private var sentAt = Date.distantPast

    init() {
        // Painéis que ficaram de uma vez em que a app foi fechada à força.
        for old in Activity<CarroActivityAttributes>.activities {
            Task { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Chamado com a app à frente (o iOS só deixa começar o painel assim).
    func start(_ state: State) {
        guard activity == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(state: state, staleDate: nil)
        activity = try? Activity<CarroActivityAttributes>.request(attributes: CarroActivityAttributes(), content: content, pushType: nil)
        sent = state
        sentAt = Date()
    }

    /// No máximo uma vez por segundo e só se alguma coisa mudou; o que ficar por enviar vai na chamada seguinte.
    func update(_ state: State) {
        guard let activity, state != sent, Date().timeIntervalSince(sentAt) >= 1 else { return }
        sent = state
        sentAt = Date()
        Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
    }

    func end() {
        guard let activity else { return }
        self.activity = nil
        sent = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
