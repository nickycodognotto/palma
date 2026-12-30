import AppKit
import SwiftUI

struct AgentsSettings: View {
    @ObservedObject var model: AgentsModel
    @State private var failed = false
    /// The text put in the clipboard, among the ones offered here.
    @State private var copied: String?

    /// A JSON list of strings is also a TOML one.
    private var codexLine: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        let path = (try? encoder.encode(AgentsModel.helperPath)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
        return "notify = [\(path), \"hook\", \"codex\"]"
    }

    private var octtumCommands: [(state: String, command: String)] {
        let notify = "\(AgentsModel.quotedHelper) notify"
        let options = "--source octtum --detail palma"
        return [
            ("trabalhando", "\(notify) \"Aba Som\" \(options) --state working"),
            ("esperando", "\(notify) \"Aprovar o plano?\" \(options) --state waiting"),
            ("terminou", "\(notify) \"3 de 3 tarefas aprovadas\" \(options)"),
        ]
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
                Button(copied == codexLine ? "Copiado" : "Copiar linha") { copy(codexLine) }
            } else {
                needsApp
            }
        }
        Section("Octtum") {
            if AgentsModel.isInsideApp {
                Text("O Octtum avisa o Palma com estes comandos. Troque o texto e o nome do projeto:")
                ForEach(octtumCommands, id: \.state) { item in
                    Text(item.command)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                    Button(copied == item.command ? "Copiado" : "Copiar “\(item.state)”") { copy(item.command) }
                        .accessibilityLabel(copied == item.command
                                            ? "Copiado" : "Copiar o comando de \(item.state)")
                }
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

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = text
    }
}
