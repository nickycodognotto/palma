import Foundation
import Testing
@testable import AgentLink

private func claude(_ json: String) -> AgentEvent? { AgentParser.claude(Data(json.utf8)) }
private func object(_ d: Data) throws -> [String: Any] { try #require(try JSONSerialization.jsonObject(with: d) as? [String: Any]) }

@Test func readsClaudeEvents() {
    let base = #""session_id":"s1","cwd":"/Users/x/projetos/vitrine""#
    #expect(claude("{\(base),\"hook_event_name\":\"UserPromptSubmit\"}") == AgentEvent(source: .claude, session: "s1", project: "vitrine", state: .working, message: ""))
    #expect(claude("{\(base),\"hook_event_name\":\"Stop\"}")?.state == .finished)
    #expect(claude("{\(base),\"hook_event_name\":\"SessionEnd\"}")?.state == .ended)
    let ask = claude("{\(base),\"hook_event_name\":\"Notification\",\"message\":\"Claude needs your permission to use Bash\"}")
    #expect(ask?.state == .waiting && ask?.message == "Claude needs your permission to use Bash")
}
@Test func ignoresWhatItDoesNotKnow() {
    #expect(claude("not json") == nil); #expect(claude("{}") == nil)
    #expect(claude(#"{"session_id":"s","cwd":"/a","hook_event_name":"Other"}"#) == nil)
}
@Test func readsCodex() {
    let e = AgentParser.codex(Data(#"{"type":"agent-turn-complete","thread-id":"t9","cwd":"/a/api","last-assistant-message":"Pronto"}"#.utf8))
    #expect(e == AgentEvent(source: .codex, session: "t9", project: "api", state: .finished, message: "Pronto"))
    #expect(AgentParser.codex(Data(#"{"type":"other"}"#.utf8)) == nil)
}
private let cmd = "/Applications/Palma.app/Contents/Helpers/palma hook claude"
@Test func installKeepsWhatWasThere() throws {
    let before = Data(#"{"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"say done"}]}]}}"#.utf8)
    let after = try object(ClaudeSettings.install(in: before, command: cmd)); #expect(after["model"] as? String == "opus")
    let hooks = try #require(after["hooks"] as? [String: [[String: Any]]])
    #expect(Set(hooks.keys) == ["UserPromptSubmit", "Notification", "Stop", "SessionEnd"])
    let text = String(describing: hooks["Stop"]!); #expect(text.contains("say done") && text.contains(cmd))
}
@Test func installTwiceIsTheSame() throws {
    let once = try ClaudeSettings.install(in: nil, command: cmd); #expect(try ClaudeSettings.install(in: once, command: cmd) == once)
}
@Test func removeGivesBackTheOriginal() throws {
    let before = Data(#"{"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"say done"}]}]}}"#.utf8)
    let back = try object(ClaudeSettings.remove(from: ClaudeSettings.install(in: before, command: cmd), command: cmd))
    #expect(NSDictionary(dictionary: back) == NSDictionary(dictionary: try object(before)))
}
@Test func brokenSettingsAreNeverReplaced() { #expect(throws: (any Error).self) { try ClaudeSettings.install(in: Data("{ broken".utf8), command: cmd) } }
@Test func boardFollowsSessions() {
    var b = AgentBoard(); let e = { (s: String, st: AgentState) in AgentEvent(source: .claude, session: s, project: s, state: st, message: "") }
    b.apply(e("a", .working)); b.apply(e("b", .waiting)); b.apply(e("a", .finished)); #expect(b.sessions.map(\.session) == ["b", "a"])
    #expect(!b.isWorking); b.apply(e("a", .working)); #expect(b.isWorking); b.apply(e("a", .ended)); #expect(b.sessions.map(\.session) == ["b"])
}
