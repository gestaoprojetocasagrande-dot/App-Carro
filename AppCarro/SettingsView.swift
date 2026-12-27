import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Carro", selection: $model.profileID) {
                        ForEach(model.profiles) { profile in
                            Text(profile.title).tag(profile.id)
                        }
                    }
                    TextField("Marca", text: field(\.make))
                    TextField("Modelo", text: field(\.model))
                    TextField("Ano", text: field(\.year))
                        .keyboardType(.numberPad)
                    TextField("Motor / versão", text: field(\.version))
                    Button("Novo perfil de carro") { model.addProfile() }
                    Button("Esquecer as mudanças aprendidas", role: .destructive) { model.forgetGears() }
                } header: {
                    Text("Carro")
                } footer: {
                    Text("As relações de caixa aprendem-se sozinhas enquanto conduz e ficam guardadas neste perfil.")
                }

                if model.profiles.count > 1 {
                    Section("Apagar perfis") {
                        ForEach(model.profiles) { profile in
                            Text(profile.title)
                        }
                        .onDelete { model.deleteProfiles(at: $0) }
                    }
                }

                Section {
                    TextField("Endereço IP", text: $model.host)
                        .keyboardType(.decimalPad)
                        .autocorrectionDisabled()
                    TextField("Porta", text: $model.portText)
                        .keyboardType(.numberPad)
                    Button("Aplicar e voltar a ligar") { model.reconnect() }
                } header: {
                    Text("Adaptador OBD-II Wi-Fi")
                } footer: {
                    Text("Normalmente 192.168.0.10, porta 35000. O iPhone tem de estar ligado à rede Wi-Fi do adaptador.")
                }

                Section {
                    Toggle("Vou como passageiro", isOn: $model.passenger)
                } footer: {
                    Text("Com o carro a andar, a animação do motor só aparece a quem vai como passageiro. Na versão 2 este botão mostra a animação completa.")
                }

                Section("Créditos") {
                    Text("Motor em 3D: «Animated Engine V8», de meeww (Sketchfab), com licença Creative Commons Atribuição 4.0.")
                        .font(.footnote)
                    Text("Sons reais (Freesound): «ferrari355underhood4», de enginemusic, e «Hot-Rod-AngryV8-supercharged», de Ears68, com licença Creative Commons Atribuição; os outros são do domínio público (CC0): jackthemurray, mharo, AndrewAlexander, Heigh-hoo e editboy23.")
                        .font(.footnote)
                }
            }
            .font(.title3)
            .navigationTitle("Definições")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
    }

    /// Campo do perfil escolhido; o índice lê-se na hora, por isso apagar perfis não sai do intervalo.
    private func field(_ keyPath: WritableKeyPath<CarProfile, String>) -> Binding<String> {
        Binding(
            get: { model.profiles[model.profileIndex][keyPath: keyPath] },
            set: { model.profiles[model.profileIndex][keyPath: keyPath] = $0 }
        )
    }
}
