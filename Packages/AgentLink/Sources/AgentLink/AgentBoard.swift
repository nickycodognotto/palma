/// The sessions that are still open, as shown to the user.
public struct AgentBoard: Sendable {
    /// Most recently updated first.
    private var recent: [AgentEvent] = []

    public init() {}

    /// Waiting, then working, then finished; the most recent first in each.
    public var sessions: [AgentEvent] {
        [AgentState.waiting, .working, .finished].flatMap { state in
            recent.filter { $0.state == state }
        }
    }

    public var isWorking: Bool {
        recent.contains { $0.state == .working }
    }

    /// Whether the session of `event` is working.
    public func isWorking(on event: AgentEvent) -> Bool {
        recent.contains { $0.source == event.source && $0.session == event.session && $0.state == .working }
    }

    public mutating func apply(_ event: AgentEvent) {
        recent.removeAll { $0.source == event.source && $0.session == event.session }
        if event.state != .ended {
            recent.insert(event, at: 0)
        }
    }
}
