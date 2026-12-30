import SwiftUI

/// The commands that become buttons on the Terminal tab.
struct TerminalSettings: View {
    @ObservedObject var model: TerminalModel
    @State private var command = ""

    var body: some View {
        Section("Terminal") {
            if model.favorites.isEmpty {
                Text("Nenhum comando favorito.").foregroundStyle(.secondary)
            }
            ForEach(model.favorites, id: \.self) { favorite in
                HStack {
                    Text(favorite)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Remover") { model.removeFavorite(favorite) }
                        .accessibilityLabel("Remover \(favorite)")
                }
            }
            HStack {
                TextField("Novo comando", text: $command)
                    .autocorrectionDisabled()
                    .onSubmit(add)
                Button("Adicionar", action: add)
                    .disabled(command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel("Adicionar comando favorito")
            }
        }
    }

    private func add() {
        model.addFavorite(command)
        command = ""
    }
}
