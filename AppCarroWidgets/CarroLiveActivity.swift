import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct CarroWidgets: WidgetBundle {
    var body: some Widget {
        CarroLiveActivity()
    }
}

/// Painel em direto: ecrã bloqueado, Dynamic Island e, no iOS 26, CarPlay
/// (que mostra a apresentação compacta: motor e mudança à esquerda, rotações à direita).
struct CarroLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CarroActivityAttributes.self) { context in
            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    EngineTitle(state: context.state)
                    Spacer()
                    RPMText(rpm: context.state.rpm, size: 40)
                }
                Controls(state: context.state)
            }
            .padding()
            .foregroundStyle(Color.white)
            .activityBackgroundTint(Color.black)
            .activitySystemActionForegroundColor(Color.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    EngineTitle(state: context.state)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RPMText(rpm: context.state.rpm, size: 30)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Controls(state: context.state)
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: "engine.combustion.fill")
                    if let gear = context.state.gear {
                        Text("\(gear)").bold()
                    }
                }
                .foregroundStyle(Color.orange)
            } compactTrailing: {
                Text("\(context.state.rpm)")
                    .monospacedDigit()
                    .bold()
            } minimal: {
                Image(systemName: "engine.combustion.fill")
                    .foregroundStyle(Color.orange)
            }
        }
    }
}

private struct EngineTitle: View {
    let state: CarroActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.engine)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("Mudança \(gearText)")
                .font(.subheadline)
                .foregroundStyle(Color.gray)
        }
    }

    private var gearText: String {
        if let gear = state.gear { return String(gear) }
        return "–"
    }
}

private struct RPMText: View {
    let rpm: Int
    let size: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("\(rpm)")
                .font(.system(size: size, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text("rpm")
                .font(.caption)
                .foregroundStyle(Color.gray)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// Botões: laranja = ligado, cinzento = desligado.
private struct Controls: View {
    let state: CarroActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            // O painel só existe com o som ligado: tocar aqui desliga o som e fecha o painel.
            ControlButton(intent: ToggleSoundIntent(), title: "Som", symbol: "speaker.wave.2.fill", isOn: true)
            ControlButton(intent: TogglePopsIntent(), title: "Estalos", symbol: "flame.fill", isOn: state.pops)
            if let boostName = state.boostName {
                ControlButton(intent: ToggleBoostIntent(), title: boostName, symbol: "wind", isOn: state.boost)
            }
            ControlButton(intent: NextEngineIntent(), title: "Motor", symbol: "forward.fill", isOn: nil)
        }
    }
}

private struct ControlButton<I: AppIntent>: View {
    let intent: I
    let title: String
    let symbol: String
    /// nil = botão de ação, sem estado.
    let isOn: Bool?

    var body: some View {
        Button(intent: intent) {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.title3)
                Text(title)
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(isOn == true ? Color.black : Color.white)
            .background(isOn == true ? Color.orange : Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityValue(stateText)
    }

    private var stateText: String {
        guard let isOn else { return "" }
        return isOn ? "Ligado" : "Desligado"
    }
}
