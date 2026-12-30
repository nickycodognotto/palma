import SwiftUI

struct LongCommandSettings: View {
    @ObservedObject var model: LongCommandModel
    @State private var failed = false

    var body: some View {
        Section("Comando demorado") {
            if AgentsModel.isInsideApp {
                LabeledContent(model.isInstalled ? "Instalado" : "Não instalado") {
                    Button(model.isInstalled ? "Remover" : "Instalar", action: toggle)
                        .accessibilityLabel(model.isInstalled
                            ? "Remover o aviso de comando demorado"
                            : "Instalar o aviso de comando demorado")
                }
                Text("Instalar acrescenta uma linha ao ~/.zshrc e guarda uma cópia do original. "
                     + "Vale para terminais abertos depois.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Para instalar, abra o Palma.app.").foregroundStyle(.secondary)
            }
            if failed {
                Text("Não foi possível mudar ~/.zshrc, e nada foi alterado. "
                     + "Confira se você pode ler e gravar o arquivo.")
                    .foregroundStyle(.red)
            }
        }
        .onAppear(perform: model.refresh)
    }

    private func toggle() {
        do {
            if model.isInstalled {
                try model.remove()
            } else {
                try model.install()
            }
            failed = false
        } catch {
            failed = true
        }
    }
}
