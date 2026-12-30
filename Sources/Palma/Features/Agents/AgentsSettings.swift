import AppKit
import SwiftUI

struct AgentsSettings: View {
    @ObservedObject var model: AgentsModel
    @State private var failed = false
    @State private var copied = false

    /// A JSON list of strings is also a TOML one.
    private var codexLine: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        let path = (try? encoder.encode(AgentsModel.helperPath)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
        return "notify = [\(path), \"hook\", \"codex\"]"
    }

    var body: some View {
        Section("Claude Code") {
            if AgentsModel.isInsideApp {
                LabeledContent(model.isClaudeConnected ? "Conectado" : "Não conectado") {
                    Button(model.isClaudeConnected ? "Desconectar" : "Conectar", action: toggle)
                        .accessibilityLabel(model.isClaudeConnected ? "Desconectar o Claude Code" : "Conectar o Claude Code")
                }
                Text("Conectar adiciona os avisos do Palma em ~/.claude/settings.json e guarda uma cópia do original.")
                    .foregroundStyle(.secondary)
            } else {
                needsApp
            }
            if failed {
                Text("Não foi possível mudar ~/.claude/settings.json, e nada foi alterado. "
                     + "Confira se o arquivo é um JSON válido e se você pode gravar nele.")
                    .foregroundStyle(.red)
            }
        }
        Section("Codex") {
            if AgentsModel.isInsideApp {
                Text("Ponha esta linha no topo de ~/.codex/config.toml:")
                Text(codexLine)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                Button(copied ? "Copiado" : "Copiar linha", action: copy)
            } else {
                needsApp
            }
        }
    }

    private var needsApp: some View {
        Text("Para conectar, abra o Palma.app.").foregroundStyle(.secondary)
    }

    private func toggle() {
        do {
            if model.isClaudeConnected {
                try model.disconnectClaude()
            } else {
                try model.connectClaude()
            }
            failed = false
        } catch {
            failed = true
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(codexLine, forType: .string)
        copied = true
    }
}
