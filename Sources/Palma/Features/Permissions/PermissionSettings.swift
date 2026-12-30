import SwiftUI

struct PermissionSettings: View {
    @ObservedObject var model: PermissionsModel
    @State private var failed = false

    var body: some View {
        Section("Pedidos do Claude Code") {
            if AgentsModel.isInsideApp {
                LabeledContent(model.isConnected ? "Ligado" : "Desligado") {
                    Button(model.isConnected ? "Desligar" : "Ligar", action: toggle)
                        .accessibilityLabel(model.isConnected ? "Desligar os pedidos do Claude Code"
                                                              : "Ligar os pedidos do Claude Code")
                }
                Text("Permita ou negue pelo notch o que o Claude Code pede. Ligar muda ~/.claude/settings.json "
                     + "e guarda uma cópia do original. Sem resposta em 60 segundos, a pergunta aparece no terminal. "
                     + "Conecte também o Claude Code, para o Palma saber quando ele termina.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Para ligar, abra o Palma.app.").foregroundStyle(.secondary)
            }
            if failed {
                Text("Não foi possível mudar ~/.claude/settings.json, e nada foi alterado. "
                     + "Confira se o arquivo é um JSON válido e se você pode gravar nele.")
                    .foregroundStyle(.red)
            }
        }
    }

    private func toggle() {
        do {
            if model.isConnected {
                try model.disconnect()
            } else {
                try model.connect()
            }
            failed = false
        } catch {
            failed = true
        }
    }
}
