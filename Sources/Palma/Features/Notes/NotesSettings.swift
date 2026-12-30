import AppKit
import Notes
import SwiftUI

/// The Obsidian vault and the notes that show up as destinations.
struct NotesSettings: View {
    @ObservedObject var model: NotesModel
    @State private var notes: [String] = []
    @State private var isListing = false
    @State private var search = ""

    var body: some View {
        Section("Obsidian") {
            LabeledContent {
                Button("Escolher cofre…", action: chooseVault)
            } label: {
                Text("Cofre")
                Text(model.vault?.path ?? "Nenhum cofre escolhido")
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            // On one row, because a modifier on the section would run once for each row.
            .task(id: model.vault) { await list() }
            if model.vault != nil {
                destinationPicker
            }
        }
    }

    @ViewBuilder private var destinationPicker: some View {
        // Shown even when the file is gone, so it can still be removed.
        ForEach(model.destinations, id: \.self) { path in
            LabeledContent(path) {
                Button("Remover") { toggle(path) }
                    .accessibilityLabel("Remover \(path)")
            }
        }
        TextField("Buscar nota", text: $search)
        if isListing {
            ProgressView("Procurando notas…").controlSize(.small)
        } else if matches.isEmpty {
            Text("Nenhuma nota encontrada.").foregroundStyle(.secondary)
        } else {
            // Lazy, because a vault can have thousands of notes.
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(matches, id: \.self, content: row)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 160)
        }
        Text("Escolha até \(NotesModel.destinationLimit) notas para salvar pelo notch.")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private var matches: [String] {
        search.isEmpty ? notes : notes.filter { $0.localizedStandardContains(search) }
    }

    private func row(_ path: String) -> some View {
        let isChosen = model.destinations.contains(path)
        return Toggle(path, isOn: Binding(get: { isChosen }, set: { _ in toggle(path) }))
            .toggleStyle(.checkbox)
            .disabled(!isChosen && model.destinations.count >= NotesModel.destinationLimit)
    }

    private func toggle(_ path: String) {
        if model.destinations.contains(path) {
            model.setDestinations(model.destinations.filter { $0 != path })
        } else {
            model.setDestinations(model.destinations + [path])
        }
    }

    private func list() async {
        notes = []
        guard let vault = model.vault else {
            isListing = false
            return
        }
        isListing = true
        let found = await Task.detached(priority: .userInitiated) { NoteWriter.notes(in: vault) }.value
        // Another vault was chosen meanwhile.
        guard !Task.isCancelled else { return }
        notes = found
        isListing = false
    }

    private func chooseVault() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = model.vault
        panel.prompt = "Escolher"
        panel.message = "Escolha a pasta do cofre do Obsidian."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        search = ""
        model.setVault(url)
    }
}
