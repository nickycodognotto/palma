import Foundation

/// A message another program sends to Palma.
public enum Command: Equatable, Codable, Sendable {
    case notify(title: String, detail: String, source: String)
    /// An empty payload means the caller still has to read it from standard input.
    case hook(agent: String, payload: Data)

    /// Reads the command line arguments that follow the program name.
    public static func parse(_ arguments: [String]) throws -> Command {
        var rest = arguments[...]
        switch rest.popFirst() {
        case "notify":
            guard let title = rest.popFirst() else { throw ParseError.invalidArguments }
            var detail = "", source = "palma"
            while let option = rest.popFirst() {
                guard let value = rest.popFirst() else { throw ParseError.invalidArguments }
                switch option {
                case "--detail": detail = value
                case "--source": source = value
                default: throw ParseError.invalidArguments
                }
            }
            return .notify(title: title, detail: detail, source: source)
        case "hook":
            guard let agent = rest.popFirst(), ["claude", "codex"].contains(agent), rest.count <= 1
            else { throw ParseError.invalidArguments }
            return .hook(agent: agent, payload: Data((rest.first ?? "").utf8))
        default:
            throw ParseError.invalidArguments
        }
    }

    public enum ParseError: Error, Sendable {
        case invalidArguments
    }
}
