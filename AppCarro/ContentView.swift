import SwiftUI
import CarroCore

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    StatusBar(text: model.status, color: statusColor)

                    // Quem conduz fica com o ecrã simples; a animação só com o carro parado ou como passageiro.
                    if model.passenger || (model.speed ?? 0) < 5 {
                        EngineView(engine: model.engine, rpm: model.rpm, lifted: model.lifted)
                            .frame(height: 230)
                    }

                    gauges
                    soundButton

                    if let error = model.soundError {
                        Text(error).foregroundStyle(.red)
                    }

                    enginePicker
                    volumes
                    demo
                }
                .padding()
            }
            .navigationTitle("App Carro")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.title2)
                    }
                    .accessibilityLabel("Definições")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(model)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.saveGears() }
        }
    }

    private var statusColor: Color {
        if model.demoMode { return .blue }
        return model.isLive ? .green : .orange
    }

    private var gauges: some View {
        VStack(spacing: 12) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    BigNumber(title: "Rotações", value: "\(Int(model.rpm))", unit: "rpm")
                    BigNumber(title: "Velocidade", value: model.speed.map { "\(Int($0))" } ?? "–", unit: "km/h")
                }
                GridRow {
                    BigNumber(title: "Mudança", value: model.gear.map { "\($0)" } ?? "–", unit: "estimada")
                    BigNumber(
                        title: "Turbo",
                        value: model.boostBar.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "–",
                        unit: "bar"
                    )
                }
            }
            ProgressView(value: model.throttle) {
                Text("Acelerador \(Int(model.throttle * 100)) %")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            .tint(.orange)
        }
    }

    private var soundButton: some View {
        Button {
            model.toggleSound()
        } label: {
            Label(
                model.soundOn ? "Desligar som" : "Ligar som",
                systemImage: model.soundOn ? "speaker.slash.fill" : "speaker.wave.3.fill"
            )
            .font(.title.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        }
        .buttonStyle(.borderedProminent)
        .tint(model.soundOn ? .red : .green)
    }

    private var enginePicker: some View {
        NavigationLink {
            EngineListView()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Motor").font(.headline).foregroundStyle(.secondary)
                    Text(model.engine.name).font(.title2.bold())
                }
                Spacer()
                Image(systemName: "chevron.right").font(.title3)
            }
            .padding()
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var volumes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Volume do motor").font(.headline)
            Slider(value: $model.engineVolume, in: 0...1)
            Toggle("Turbo / compressor", isOn: $model.boostOn)
                .font(.headline)
            Slider(value: $model.turboVolume, in: 0...1)
                .disabled(!model.boostOn)
                .accessibilityLabel("Volume do turbo / compressor")
            Toggle("Estalos no escape", isOn: $model.popsOn)
                .font(.headline)
            if model.popsOn {
                Text("Intensidade dos estalos: \(Int(model.popsLevel * 100)) %")
                Slider(value: $model.popsLevel, in: 0...1)
                    .accessibilityLabel("Intensidade dos estalos")
            }
        }
        .padding()
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private var demo: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Modo demonstração (sem carro)", isOn: $model.demoMode)
                .font(.headline)
            if model.demoMode {
                Text("Rotações: \(Int(model.demoRPM)) rpm")
                Slider(value: $model.demoRPM, in: model.engine.idleRPM...model.engine.redlineRPM, step: 50)
                Text("Acelerador: \(Int(model.demoThrottle * 100)) %")
                Slider(value: $model.demoThrottle, in: 0...1)
                Text("Para ouvir o blow-off e os estalos: acelerador a fundo acima das 3000 rpm e largar de repente.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct StatusBar: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 14, height: 14)
            Text(text).font(.headline)
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.08), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

struct BigNumber: View {
    let title: String
    let value: String
    let unit: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.headline).foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(unit).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

struct EngineListView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(EngineCatalog.all) { engine in
            Button {
                model.engineID = engine.id
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(engine.name).font(.title3.bold())
                        Text(engine.summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if engine.id == model.engineID {
                        Image(systemName: "checkmark").font(.title3.bold()).foregroundStyle(.green)
                    }
                }
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
        }
        .navigationTitle("Escolher o motor")
    }
}
