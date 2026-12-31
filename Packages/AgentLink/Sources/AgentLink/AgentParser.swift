import Foundation

/// Turns what Claude Code and Codex send into an `AgentEvent`.
public enum AgentParser {
    private static let news: Set = ["auth_success", "elicitation_complete", "elicitation_response", "agent_completed"]

    public static func claude(_ data: Data) -> AgentEvent? {
        guard let json = object(data),
              let name = json["hook_event_name"] as? String,
              let state = claudeState(name)
        else { return nil }
        // Something ended well: nobody has to do anything.
        if name == "Notification", let type = json["notification_type"] as? String, news.contains(type) { return nil }
        var event = event(.claude, json, sessionKey: "session_id", state: state, messageKey: "message")
        if isReminder(json) {
            event?.state = .finished
            event?.message = ""
        } else if state == .finished, let reply = json["last_assistant_message"] as? String,
                  let question = question(endingIn: reply) {
            event?.state = .waiting
            event?.message = question
            event?.isReply = true
        }
        return event
    }

    /// A minute after its reply, Claude Code says that it still waits. That is not news.
    public static func isReminder(_ data: Data) -> Bool {
        object(data).map(isReminder) ?? false
    }

    private static func isReminder(_ json: [String: Any]) -> Bool {
        guard json["hook_event_name"] as? String == "Notification" else { return false }
        if let type = json["notification_type"] as? String { return type == "idle_prompt" }
        // Older versions only have the text.
        return json["message"] as? String == "Claude is waiting for your input"
    }

    /// The last sentence of a reply, if it is a question.
    static func question(endingIn reply: String) -> String? {
        let marks = CharacterSet(charactersIn: "*_`\"”») ").union(.whitespacesAndNewlines)
        let text = reply.trimmingCharacters(in: marks)
        guard text.hasSuffix("?"), let line = text.split(whereSeparator: \.isNewline).last else { return nil }
        var start = line.startIndex
        for index in line.indices.dropLast() where ".!?:".contains(line[index]) {
            let next = line.index(after: index)
            if line[next...].first?.isWhitespace == true { start = next }
        }
        return line[start...].trimmingCharacters(in: marks.union(CharacterSet(charactersIn: "-#>(“«")))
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
