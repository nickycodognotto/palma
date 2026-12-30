import Foundation

/// A message another program sends to Palma.
public enum Command: Equatable, Codable, Sendable {
    case notify(title: String, detail: String, source: String)
    /// An empty payload means the caller still has to read it from standard input.
    case hook(agent: String, payload: Data)
    /// An agent asks for permission and waits for the answer. Parsed with an empty payload.
    case permission(agent: String, payload: Data)
    /// A command of the shell ended. Parsed with an empty text.
    case commandFinished(text: String, seconds: Double, status: Int)
    /// What is left of the plan. Has no form on the command line: `palma statusline` sends it.
    case quota(payload: Data)
    /// An agent says it is `working` or `waiting`. When it finishes, it sends `notify`.
    case agent(source: String, state: String, project: String, message: String)

    /// Reads the command line arguments that follow the program name.
    public static func parse(_ arguments: [String]) throws -> Command {
        var rest = arguments[...]
        switch rest.popFirst() {
        case "notify":
            guard let title = rest.popFirst() else { throw ParseError.invalidArguments }
            var detail = "", source = "palma"
            var state: String?
            while let option = rest.popFirst() {
                guard let value = rest.popFirst() else { throw ParseError.invalidArguments }
                switch option {
                case "--detail": detail = value
                case "--source": source = value
                case "--state": state = value
                default: throw ParseError.invalidArguments
                }
            }
            if let state {
                guard source == "octtum", ["working", "waiting", "finished"].contains(state)
                else { throw ParseError.invalidArguments }
                if state != "finished" {
                    return .agent(source: source, state: state, project: detail, message: title)
                }
            }
            return .notify(title: title, detail: detail, source: source)
        case "hook":
            guard let agent = rest.popFirst(), ["claude", "codex"].contains(agent), rest.count <= 1
            else { throw ParseError.invalidArguments }
            return .hook(agent: agent, payload: Data((rest.first ?? "").utf8))
        case "permission":
            guard rest.popFirst() == "claude", rest.isEmpty else { throw ParseError.invalidArguments }
            return .permission(agent: "claude", payload: Data())
        case "command-finished":
            var seconds: Double?, status: Int?
            while let option = rest.popFirst() {
                guard let value = rest.popFirst() else { throw ParseError.invalidArguments }
                switch option {
                case "--seconds": seconds = Double(value)
                case "--status": status = Int(value)
                default: throw ParseError.invalidArguments
                }
            }
            // JSON has no infinity, so it could not be sent.
            guard let seconds, seconds.isFinite, seconds >= 0, let status else { throw ParseError.invalidArguments }
            return .commandFinished(text: "", seconds: seconds, status: status)
        default:
            throw ParseError.invalidArguments
        }
    }

    public enum ParseError: Error, Sendable {
        case invalidArguments
    }
}
