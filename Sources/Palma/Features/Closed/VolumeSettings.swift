import AppKit
import SwiftUI

/// Leaves only the volume of the notch on screen.
struct VolumeSettings: View {
    @ObservedObject var model: VolumeModel

    var body: some View {
        Section("Volume do Mac") {
            Toggle("Esconder o aviso de volume da Apple", isOn: Binding(
                get: { model.hidesApple }, set: { model.setHidesApple($0) }))
                .toggleStyle(.switch)
                .disabled(!model.hidesApple && !AgentsModel.isInsideApp)
            if !AgentsModel.isInsideApp {
                Text("Para ligar, abra o Palma.app.").foregroundStyle(.secondary)
            } else if model.needsPermission {
                Text("Falta permitir o Palma em Acessibilidade. Se ele já estiver na lista, remova e adicione de novo.")
                    .foregroundStyle(.secondary)
                Button("Abrir Ajustes do Sistema", action: Self.openSystemSettings)
            } else {
                Text("O Palma recebe só as teclas de volume, no lugar do macOS.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private static func openSystemSettings() {
        let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}
