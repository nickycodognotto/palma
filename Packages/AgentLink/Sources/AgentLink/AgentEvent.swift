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
    /// The agent stopped with a question in its reply. It is not stuck in the middle of the work.
    public var isReply: Bool

    public init(source: AgentSource, session: String, project: String, state: AgentState, message: String,
                isReply: Bool = false) {
        self.source = source
        self.session = session
        self.project = project
        self.state = state
        self.message = message
        self.isReply = isReply
    }
}
