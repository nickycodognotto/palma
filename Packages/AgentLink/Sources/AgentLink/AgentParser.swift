import Foundation

/// Turns what Claude Code and Codex send into an `AgentEvent`.
public enum AgentParser {
    public static func claude(_ data: Data) -> AgentEvent? {
        guard let json = object(data),
              let name = json["hook_event_name"] as? String,
              let state = claudeState(name)
        else { return nil }
        return event(.claude, json, sessionKey: "session_id", state: state, messageKey: "message")
    }

    public static func codex(_ data: Data) -> AgentEvent? {
        guard let json = object(data),
              json["type"] as? String == "agent-turn-complete"
        else { return nil }
        return event(.codex, json, sessionKey: "thread-id", state: .finished, messageKey: "last-assistant-message")
    }

    private static func claudeState(_ hookEvent: String) -> AgentState? {
        switch hookEvent {
        case "UserPromptSubmit": .working
        case "Notification": .waiting
        case "Stop": .finished
        case "SessionEnd": .ended
        default: nil
        }
    }

    private static func object(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func event(
        _ source: AgentSource, _ json: [String: Any], sessionKey: String, state: AgentState, messageKey: String
    ) -> AgentEvent? {
        guard let session = json[sessionKey] as? String,
              let cwd = json["cwd"] as? String
        else { return nil }
        return AgentEvent(
            source: source,
            session: session,
            project: (cwd as NSString).lastPathComponent,
            state: state,
            message: json[messageKey] as? String ?? ""
        )
    }
}
