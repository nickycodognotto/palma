import SwiftUI

struct QuotaSettings: View {
    @ObservedObject var model: QuotaModel
    @State private var failed = false

    var body: some View {
        Section("Cota do Claude") {
            if AgentsModel.isInsideApp {
                LabeledContent(model.isConnected ? "Ligada" : "Desligada") {
                    Button(model.isConnected ? "Desligar" : "Ligar", action: toggle)
                        .accessibilityLabel(model.isConnected ? "Desligar a cota do Claude" : "Ligar a cota do Claude")
                }
                Text("Ligar usa a linha de status do Claude Code, em ~/.claude/settings.json. "
                     + "A linha que você já tem continua aparecendo, e uma cópia do arquivo é guardada. "
                     + "A leitura chega no próximo uso do Claude Code.")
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
        // The file may have changed since the app opened.
        .onAppear { model.readConnection() }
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
