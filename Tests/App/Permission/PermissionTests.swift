import Foundation
import SwiftUI
import Testing
import AgentLink
import LocalLink
import Preferences
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try FileManager.default.createDirectory(at: folder.appendingPathComponent(".claude"), withIntermediateDirectories: true)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
}

private func payload(_ tool: String = "Bash", _ input: [String: Any] = ["command": "npm install zod"],
                     session: String = "s1") -> Data {
    try! JSONSerialization.data(withJSONObject: [
        "session_id": session, "cwd": "/projetos/vitrine", "hook_event_name": "PermissionRequest",
        "tool_name": tool, "tool_input": input,
    ])
}

private func decision(_ data: Data?) -> [String: Any]? {
    let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
    let output = json?["hookSpecificOutput"] as? [String: Any]
    #expect(output?["hookEventName"] as? String == "PermissionRequest")
    return output?["decision"] as? [String: Any]
}

// MARK: What is shown

@Test func showsEverythingThatWillRun() {
    let long = "npm install " + (1...200).map { "pacote-\($0)" }.joined(separator: " ") + "\nrm -rf build"
    let request = PermissionRequest.parse(payload("Bash", ["command": long, "description": "Instala"]))
    #expect(request?.session == "s1")
    #expect(request?.project == "vitrine")
    #expect(request?.tool == "Bash")
    #expect(request?.text == long)
    #expect(PermissionRequest.parse(payload("Bash", ["command": "ls", "dangerouslyDisableSandbox": true, "timeout": 5]))?.text
            == "ls\ndangerouslyDisableSandbox: true\ntimeout: 5")
    #expect(PermissionRequest.parse(payload("Write", ["file_path": "/a/b.txt", "content": "oi"]))?.text
            == "/a/b.txt\ncontent: oi")
}

@Test func hiddenCharactersBecomeVisible() {
    let request = PermissionRequest.parse(payload("Bash", ["command": "echo \u{202E}ok\u{07}\tfim"]))
    #expect(request?.text == "echo \\u{202e}ok\\u{7}\tfim")
}

@Test func questionsThatNeedTheTerminalStayThere() {
    #expect(PermissionRequest.parse(payload("AskUserQuestion", ["questions": []])) == nil)
    #expect(PermissionRequest.parse(payload("ExitPlanMode", ["plan": "x"])) == nil)
    #expect(PermissionRequest.parse(Data("lixo".utf8)) == nil)
}

// MARK: Answering

@MainActor @Test func allowAndDeny() throws {
    for (button, behavior) in [(0, "allow"), (1, "deny")] {
        let features = Features(context: try makeContext())
        let notices = features.notices
        var answers: [Data?] = []
        features.permissions.receive(payload()) { answers.append($0) }
        #expect(notices.current?.source == "claude")
        #expect(notices.current?.title == "Claude quer rodar em vitrine")
        #expect(notices.current?.detail == "npm install zod")
        #expect(notices.current?.actions == ["Permitir", "Negar"])
        #expect(notices.current?.waitsForAnswer == true)
        #expect(features.agents.sessions.first?.state == .waiting)
        #expect(answers.isEmpty)

        notices.act(button)
        #expect(answers.count == 1)
        let result = decision(answers.first ?? nil) ?? [:]
        #expect(result["behavior"] as? String == behavior)
        // It only answers this question: no rule is created and the command is not changed.
        #expect(Set(result.keys).subtracting(["behavior", "message"]).isEmpty)
        #expect(features.permissions.requests.isEmpty)
        #expect(features.agents.sessions.first?.state == .working)
    }
}

@MainActor @Test func answeringInTheTabAnswersOnce() throws {
    let features = Features(context: try makeContext())
    var answers: [Data?] = []
    features.permissions.receive(payload("Edit", ["file_path": "/a.txt"])) { answers.append($0) }
    #expect(features.notices.current?.title == "Claude quer usar Edit em vitrine")
    let id = try #require(features.permissions.requests.first?.id)
    #expect(features.permissions.isAsking(session: "s1"))
    features.permissions.answer(id, allow: false)
    features.permissions.answer(id, allow: true)
    #expect(answers.count == 1)
    #expect(decision(answers.first ?? nil)?["behavior"] as? String == "deny")
    #expect(features.notices.current == nil)
    #expect(!features.permissions.isAsking(session: "s1"))
}

@MainActor @Test func withoutAnswerTheTerminalAsks() throws {
    let features = Features(context: try makeContext())
    var answers: [Data?] = []
    let id = try #require(features.permissions.receive(payload()) { answers.append($0) })
    features.permissions.receive(payload(session: "s2")) { answers.append($0) }
    // The program that asked went away: time is over, or the answer came in the terminal.
    features.permissions.cancel(id)
    #expect(answers.isEmpty)
    #expect(features.permissions.requests.map(\.request.session) == ["s2"])
    #expect(features.notices.current != nil)
    #expect(!features.permissions.isAsking(session: "s1"))
}

@MainActor @Test func whatCannotBeShownGoesToTheTerminal() throws {
    let context = try makeContext()
    let features = Features(context: context)
    var answers: [Data?] = []
    #expect(features.permissions.receive(Data("lixo".utf8)) { answers.append($0) } == nil)
    #expect(answers.count == 1 && answers[0] == nil)

    features.permissions.receive(payload()) { answers.append($0) }
    context.preferences.set(.noticeClaude, on: false)
    features.preferencesChanged()
    #expect(answers.count == 2 && answers[1] == nil)
    #expect(features.permissions.receive(payload()) { answers.append($0) } == nil)
    #expect(answers.count == 3 && answers[2] == nil)
    #expect(features.permissions.requests.isEmpty)
}

@MainActor @Test func theUsualNoticeDoesNotRepeatTheQuestion() throws {
    let features = Features(context: try makeContext())
    features.permissions.receive(payload()) { _ in }
    let usual = Data(#"{"session_id":"s1","cwd":"/projetos/vitrine","hook_event_name":"Notification","message":"Claude needs your permission"}"#.utf8)
    features.agents.receive(.hook(agent: "claude", payload: usual))
    #expect(features.notices.current?.title == "Claude quer rodar em vitrine")
    features.notices.act(1)
    #expect(features.notices.current == nil)
}

@MainActor @Test func theTabShowsTheQuestion() throws {
    func picture(_ command: String) throws -> Data {
        let features = Features(context: try makeContext())
        features.permissions.receive(payload("Bash", ["command": command])) { _ in }
        return try Renderer.png(AgentsTab(features: features).frame(width: 682, height: AgentsTab.height))
    }
    #expect(try picture("ls") != picture("rm -rf build"))
}

// MARK: Turning on

@MainActor @Test func turningOnAndOffKeepsTheSettings() throws {
    let context = try makeContext()
    let file = context.home.appendingPathComponent(".claude/settings.json")
    let original = #"{"model":"opus","hooks":{"PermissionRequest":[{"hooks":[{"type":"command","command":"say oi"}]}]}}"#
    try Data(original.utf8).write(to: file)
    let model = PermissionsModel(context: context, agents: Features(context: context).agents,
                                 hookCommand: "/tmp/palma permission claude")
    #expect(!model.isConnected)
    try model.connect()
    #expect(model.isConnected)
    func hooks() throws -> [[String: Any]] {
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
        return try #require((json?["hooks"] as? [String: Any])?["PermissionRequest"] as? [[String: Any]])
    }
    let entries = try hooks().flatMap { $0["hooks"] as? [[String: Any]] ?? [] }
    #expect(entries.map { $0["command"] as? String } == ["say oi", "/tmp/palma permission claude"])
    #expect(entries.last?["timeout"] as? Int == 70)

    try model.disconnect()
    #expect(!model.isConnected)
    let after = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? NSDictionary
    let before = try JSONSerialization.jsonObject(with: Data(original.utf8)) as? NSDictionary
    #expect(after == before)
}
