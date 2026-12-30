import Foundation
import LocalLink

/// The `palma` command: the same program as the app, sending one message to the one that is open.
enum CommandLineClient {
    private static let usage = """
        uso: palma notify <título> [--detail <texto>] [--source <origem>]
                          [--state working|waiting|finished]  (só com --source octtum)
             palma hook claude|codex [<json>]
             palma permission claude
             palma command-finished --seconds <n> --status <n>
             palma statusline

        """

    /// Nil when the arguments are not a command, and the app opens as usual.
    static func run(_ arguments: [String], input: () -> Data, send: (Command) throws -> Void,
                    request: (Command, TimeInterval) throws -> Data? = { _, _ in nil },
                    output: (Data) -> Void = { _ in }) -> Int32? {
        guard let name = arguments.first,
              ["notify", "hook", "permission", "command-finished", "statusline"].contains(name)
        else { return nil }
        if name == "statusline" {
            return StatusLineCommand.run(Array(arguments.dropFirst()), input: input(), send: send, output: output)
        }
        guard var command = try? Command.parse(arguments) else {
            complain(usage)
            return 64
        }
        switch command {
        case let .hook(agent, payload) where payload.isEmpty:
            command = .hook(agent: agent, payload: input())
        case let .permission(agent, _):
            // Printing nothing is how Claude Code ends up asking in the terminal.
            if let answer = try? request(.permission(agent: agent, payload: input()), 60), !answer.isEmpty {
                output(answer)
            }
            return 0
        case let .commandFinished(_, seconds, status):
            let text = String(decoding: input(), as: UTF8.self).trimmingCharacters(in: .newlines)
            command = .commandFinished(text: text, seconds: seconds, status: status)
        default:
            break
        }
        do {
            try send(command)
            return 0
        } catch {
            // A hook never gets in the way of the agent, nor of the shell.
            if name != "notify" { return 0 }
            complain("Não foi possível avisar o Palma. Confira se o app está aberto.\n")
            return 1
        }
    }

    private static func complain(_ text: String) {
        FileHandle.standardError.write(Data(text.utf8))
    }
}
