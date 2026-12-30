public enum AgentSource: String, Codable, Sendable {
    case claude, codex, octtum
}

public enum AgentState: String, Codable, Sendable {
    case working, waiting, finished, ended
}

public struct AgentEvent: Equatable, Codable, Sendable {
    public var source: AgentSource
    public var session: String
    public var project: String
    public var state: AgentState
    public var message: String

    public init(source: AgentSource, session: String, project: String, state: AgentState, message: String) {
        self.source = source
        self.session = session
        self.project = project
        self.state = state
        self.message = message
    }
}
