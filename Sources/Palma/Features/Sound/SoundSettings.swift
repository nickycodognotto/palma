import SwiftUI

struct SoundSettings: View {
    @ObservedObject var model: SoundModel

    var body: some View {
        Section("Som") {
            Toggle("Volume e mudo por app", isOn: Binding(
                get: { model.isOn },
                set: { on in Task { await model.setOn(on) } }))
                .toggleStyle(.switch)
                // Turning it off is always possible.
                .disabled(!model.isOn && !AgentsModel.isInsideApp)
            if !AgentsModel.isInsideApp {
                Text("Para ligar, abra o Palma.app.").foregroundStyle(.secondary)
            }
            if model.isBlocked {
                Text("O macOS não liberou o áudio.").foregroundStyle(.red)
                Button("Abrir Ajustes do Sistema", action: SoundTab.openPrivacySettings)
            }
        }
    }
}
