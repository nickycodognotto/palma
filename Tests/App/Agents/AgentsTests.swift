import Foundation
import SwiftUI
import Testing
import AgentLink
import LocalLink
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

@MainActor private func makeModel(_ context: FeatureContext) -> AgentsModel {
    AgentsModel(context: context, claudeSettings: context.folder.appendingPathComponent("settings.json"),
                hookCommand: "/tmp/palma hook claude")
}

private func claude(_ event: String, session: String = "s1", message: String? = nil) -> Command {
    var json = ["session_id": session, "cwd": "/projetos/vitrine", "hook_event_name": event]
    json["message"] = message
    return .hook(agent: "claude", payload: try! JSONSerialization.data(withJSONObject: json))
}

@MainActor @Test func followsASession() {
    let context = makeContext()
    let model = makeModel(context)
    var working: [Bool] = [], opened: [NotchTab] = []
    model.onWorkingChange = { working.append($0) }
    context.openTab = { opened.append($0) }

    model.receive(claude("UserPromptSubmit"))
    #expect(model.sessions.map(\.state) == [.working])
    #expect(model.isWorking)
    #expect(context.notices.current == nil)

    model.receive(claude("Notification", message: "Posso rodar npm test?"))
    #expect(context.notices.current?.source == "claude")
    #expect(context.notices.current?.title == "Claude Code precisa de você")
    #expect(context.notices.current?.detail == "vitrine: Posso rodar npm test?")
    #expect(context.notices.current?.waitsForAnswer == true)

    model.receive(claude("UserPromptSubmit"))
    #expect(context.notices.current == nil)

    model.receive(claude("Stop"))
    #expect(context.notices.current?.title == "Claude Code terminou")
    #expect(context.notices.current?.detail == "vitrine")
    context.notices.act(0)
    #expect(opened == [.agents])
    #expect(!model.isWorking)
    #expect(working == [true, false, true, false])

    model.receive(claude("SessionEnd"))
    #expect(model.sessions.isEmpty)
}

@MainActor @Test func codexAndUnknownMessages() {
    let context = makeContext()
    let model = makeModel(context)
    model.receive(.hook(agent: "claude", payload: Data("lixo".utf8)))
    #expect(model.sessions.isEmpty)
    let payload = #"{"type":"agent-turn-complete","thread-id":"t","cwd":"/projetos/api","last-assistant-message":"Feito"}"#
    model.receive(.hook(agent: "codex", payload: Data(payload.utf8)))
    #expect(model.sessions.first?.source == .codex)
    #expect(context.notices.current?.title == "Codex terminou")
}

@MainActor @Test func notifyShowsANotice() {
    let context = makeContext()
    let model = makeModel(context)
    model.receive(.notify(title: "Pronto", detail: "build", source: "palma"))
    #expect(context.notices.current?.title == "Pronto")
    #expect(context.notices.current?.detail == "build")
    #expect(model.sessions.isEmpty)
    context.notices.dismiss()
    model.receive(.notify(title: "3 de 3 tarefas aprovadas", detail: "palma", source: "octtum"))
    #expect(context.notices.current?.source == "octtum")
    #expect(model.sessions.first?.source == .octtum)
    #expect(model.sessions.first?.project == "palma")
    #expect(model.sessions.first?.state == .finished)
}

@MainActor @Test func connectingKeepsTheSettings() throws {
    let context = makeContext()
    let file = context.folder.appendingPathComponent("settings.json")
    let original = Data(#"{"model":"opus"}"#.utf8)
    try original.write(to: file)
    let model = makeModel(context)
    #expect(!model.isClaudeConnected)
    try model.connectClaude()
    #expect(model.isClaudeConnected)
    #expect(makeModel(context).isClaudeConnected)
    let text = try String(contentsOf: file, encoding: .utf8)
    #expect(text.contains("/tmp/palma hook claude"))
    #expect(text.contains("opus"))
    #expect(try Data(contentsOf: context.folder.appendingPathComponent("settings.json.palma-backup")) == original)
    try model.disconnectClaude()
    #expect(!model.isClaudeConnected)
    let after = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: String]
    #expect(after == ["model": "opus"])
}

@MainActor @Test func brokenSettingsAreNotTouched() throws {
    let context = makeContext()
    let file = context.folder.appendingPathComponent("settings.json")
    try Data("{ quebrado".utf8).write(to: file)
    let model = makeModel(context)
    #expect(throws: (any Error).self) { try model.connectClaude() }
    #expect(try Data(contentsOf: file) == Data("{ quebrado".utf8))
    #expect(!model.isClaudeConnected)
}

private struct Closed: Error {}

@Test func commandLine() {
    var sent: [Command] = []
    let send: (Command) throws -> Void = { sent.append($0) }
    #expect(CommandLineClient.run([], input: { Data() }, send: send) == nil)
    #expect(CommandLineClient.run(["--render", "/tmp"], input: { Data() }, send: send) == nil)
    #expect(CommandLineClient.run(["notify"], input: { Data() }, send: send) == 64)
    #expect(sent.isEmpty)
    #expect(CommandLineClient.run(["notify", "Pronto"], input: { Data() }, send: send) == 0)
    #expect(CommandLineClient.run(["hook", "claude"], input: { Data("{}".utf8) }, send: send) == 0)
    #expect(sent == [.notify(title: "Pronto", detail: "", source: "palma"), .hook(agent: "claude", payload: Data("{}".utf8))])
    let closed: (Command) throws -> Void = { _ in throw Closed() }
    #expect(CommandLineClient.run(["hook", "claude"], input: { Data("{}".utf8) }, send: closed) == 0)
    #expect(CommandLineClient.run(["notify", "Pronto"], input: { Data() }, send: closed) == 1)
}

@MainActor @Test func tabShowsTheSessions() throws {
    func picture(_ commands: [Command]) throws -> Data {
        let features = Features(context: makeContext())
        for command in commands { features.agents.receive(command) }
        return try Renderer.png(AgentsTab(features: features).frame(width: 682, height: AgentsTab.height))
    }
    let empty = try picture([])
    let finished = try picture([claude("Stop")])
    #expect(finished != empty)
    #expect(try finished != picture([claude("Notification", message: "Posso?")]))
}

/// A minute after the reply, Claude Code repeats that it is waiting.
@MainActor @Test func eachReplyGivesOneNotice() {
    let context = makeContext()
    let model = makeModel(context)
    var posted = 0
    context.notices.onShown = { posted += 1 }
    func stop(_ reply: String) -> Command {
        .hook(agent: "claude", payload: try! JSONSerialization.data(withJSONObject: [
            "session_id": "s1", "cwd": "/projetos/vitrine", "hook_event_name": "Stop", "last_assistant_message": reply]))
    }
    let reminder = claude("Notification", message: "Claude is waiting for your input")

    model.receive(claude("UserPromptSubmit"))
    model.receive(stop("Feito. Posso fazer o commit?"))
    #expect(context.notices.current?.title == "Claude Code fez uma pergunta")
    #expect(context.notices.current?.detail == "vitrine: Posso fazer o commit?")
    // It leaves by itself, like the one of the end.
    #expect(context.notices.current?.waitsForAnswer == false)
    context.notices.act(0)
    let before = posted
    model.receive(reminder)
    #expect(posted == before && context.notices.current == nil)
    #expect(model.sessions.first?.message == "Posso fazer o commit?")

    // Interrupted with Esc: there was no end, so the session stops working in silence.
    model.receive(claude("UserPromptSubmit"))
    #expect(model.isWorking)
    model.receive(reminder)
    #expect(!model.isWorking && context.notices.current == nil)
}
