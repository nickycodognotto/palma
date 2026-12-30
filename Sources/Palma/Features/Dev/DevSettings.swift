import AppKit
import SwiftUI

/// The folders of the projects the Dev tab follows.
struct DevSettings: View {
    @ObservedObject var model: DevModel

    var body: some View {
        Section("Projetos") {
            if model.folders.isEmpty {
                Text("Nenhuma pasta escolhida.").foregroundStyle(.secondary)
            }
            ForEach(model.folders, id: \.path) { folder in
                HStack {
                    VStack(alignment: .leading) {
                        Text(folder.lastPathComponent)
                        Text((folder.path as NSString).abbreviatingWithTildeInPath)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("Remover") {
                        model.setFolders(model.folders.filter { $0 != folder })
                    }
                    .accessibilityLabel("Remover \(folder.lastPathComponent)")
                }
            }
            Button("Adicionar pasta…", action: chooseFolders)
        }
    }

    private func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Adicionar"
        panel.message = "Escolha as pastas dos seus projetos."
        guard panel.runModal() == .OK else { return }
        model.setFolders(model.folders + panel.urls)
    }
}
