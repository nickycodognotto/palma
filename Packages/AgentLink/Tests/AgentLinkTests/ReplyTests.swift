import Foundation
import Testing
@testable import AgentLink

private func event(_ json: [String: String]) -> AgentEvent? {
    let all = json.merging(["session_id": "s", "cwd": "/a/vitrine"]) { $1 }
    return AgentParser.claude(try! JSONSerialization.data(withJSONObject: all))
}

@Test func aReplyMayEndWithAQuestion() {
    let ask = event(["hook_event_name": "Stop", "last_assistant_message": "Pronto. Testes ok.\n\n**Tudo certo. Posso fazer o commit?**\n"])
    #expect(ask?.state == .waiting && ask?.isReply == true && ask?.message == "Posso fazer o commit?")
    let done = event(["hook_event_name": "Stop", "last_assistant_message": "Quer ver? Já fiz."])
    #expect(done?.state == .finished && done?.isReply == false && done?.message == "")
    #expect(AgentParser.question(endingIn: "Uso a versão 1.2 ou a 2.0?") == "Uso a versão 1.2 ou a 2.0?")
    #expect(AgentParser.question(endingIn: "- Qual?") == "Qual?")
    #expect(AgentParser.question(endingIn: "") == nil)
}

@Test func theReminderIsNotAQuestion() {
    func isReminder(_ json: [String: String]) -> Bool { AgentParser.isReminder(try! JSONSerialization.data(withJSONObject: json)) }
    #expect(isReminder(["hook_event_name": "Notification", "notification_type": "idle_prompt", "message": "x"]))
    #expect(isReminder(["hook_event_name": "Notification", "message": "Claude is waiting for your input"]))
    #expect(!isReminder(["hook_event_name": "Notification", "notification_type": "permission_prompt", "message": "x"]))
    #expect(!isReminder(["hook_event_name": "Notification", "message": "Claude needs your permission"]))
    #expect(!isReminder(["hook_event_name": "Stop"]))
}

@Test func newsAskForNothing() {
    #expect(event(["hook_event_name": "Notification", "notification_type": "auth_success", "message": "x"]) == nil)
    #expect(event(["hook_event_name": "Notification", "notification_type": "agent_needs_input", "message": "x"])?.state == .waiting)
    #expect(event(["hook_event_name": "Notification", "notification_type": "permission_prompt", "message": "x"])?.isReply == false)
}
