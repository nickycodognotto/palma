import Foundation
import LocalLink

/// The `palma` command: the same program as the app, sending one message to the one that is open.
enum CommandLineClient {
    private static let usage = """
        uso: palma notify <título> [--detail <texto>] [--source <origem>]
             palma hook claude|codex [<json>]

        """

    /// Nil when the arguments are not a command, and the app opens as usual.
    static func run(_ arguments: [String], input: () -> Data, send: (Command) throws -> Void) -> Int32? {
        guard let name = arguments.first, name == "notify" || name == "hook" else { return nil }
        guard var command = try? Command.parse(arguments) else {
            complain(usage)
            return 64
        }
        if case let .hook(agent, payload) = command, payload.isEmpty {
            command = .hook(agent: agent, payload: input())
        }
        do {
            try send(command)
            return 0
        } catch {
            // A hook never gets in the way of the agent.
            if name == "hook" { return 0 }
            complain("Não foi possível avisar o Palma. Confira se o app está aberto.\n")
            return 1
        }
    }

    private static func complain(_ text: String) {
        FileHandle.standardError.write(Data(text.utf8))
    }
}
