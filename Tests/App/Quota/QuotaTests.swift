import Foundation
import SwiftUI
import Testing
import AgentLink
import LocalLink
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try FileManager.default.createDirectory(at: folder.appendingPathComponent(".claude"), withIntermediateDirectories: true)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
}

private let line = Data(#"{"session_id":"segredo","cwd":"/a","rate_limits":{"five_hour":{"used_percentage":62.4,"resets_at":1000000},"seven_day":{"used_percentage":38,"resets_at":2000000}}}"#.utf8)
private let full = ClaudeQuota(fiveHour: .init(percent: 62.4, resetsAt: Date(timeIntervalSince1970: 1_000_000)),
                               weekly: .init(percent: 38, resetsAt: Date(timeIntervalSince1970: 2_000_000)))

// MARK: Reading

@Test func readsOnlyTheRateLimits() {
    #expect(ClaudeQuota.parse(statusLine: line) == full)
    let half = ClaudeQuota.parse(statusLine: Data(#"{"rate_limits":{"seven_day":{"used_percentage":5}}}"#.utf8))
    #expect(half == ClaudeQuota(fiveHour: nil, weekly: .init(percent: 5, resetsAt: nil)))
    #expect(ClaudeQuota.parse(statusLine: Data(#"{"cwd":"/a"}"#.utf8)) == nil)
    #expect(ClaudeQuota.parse(statusLine: Data(#"{"rate_limits":{}}"#.utf8)) == nil)
    #expect(ClaudeQuota.parse(statusLine: Data("lixo".utf8)) == nil)
}

@Test func saysWhenItResets() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
    func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
    }
    let now = date(10, 12, 0)
    #expect(ClaudeQuota.resetLabel(date(10, 14, 30), now: now, calendar: calendar) == "zera às 14:30")
    #expect(ClaudeQuota.resetLabel(date(16, 9, 0), now: now, calendar: calendar) == "zera segunda, 09:00")
}

@MainActor @Test func keepsTheLastReading() throws {
    let context = try makeContext()
    context.now = { Date(timeIntervalSince1970: 900_000) }
    let model = QuotaModel(context: context, command: "/tmp/palma statusline")
    #expect(model.fiveHour == nil && model.weekly == nil)
    model.receive(try JSONEncoder().encode(full))
    #expect(model.fiveHour == full.fiveHour)
    #expect(model.weekly == full.weekly)
    // A reading without one of them does not erase it.
    model.receive(try JSONEncoder().encode(ClaudeQuota(fiveHour: nil, weekly: .init(percent: 40, resetsAt: full.weekly?.resetsAt))))
    #expect(model.fiveHour == full.fiveHour)
    #expect(model.weekly?.percent == 40)
    model.receive(Data("lixo".utf8))
    #expect(QuotaModel(context: context, command: "/tmp/palma statusline").weekly?.percent == 40)
    // After the reset the old number is no longer true.
    context.now = { Date(timeIntervalSince1970: 1_000_001) }
    #expect(model.fiveHour == nil)
    #expect(model.weekly?.percent == 40)
}

@MainActor @Test func theTabShowsTheQuota() throws {
    func picture(_ quota: ClaudeQuota?) throws -> Data {
        let context = try makeContext()
        context.now = { Date(timeIntervalSince1970: 900_000) }
        let features = Features(context: context)
        if let quota { features.agents.receive(.quota(payload: try JSONEncoder().encode(quota))) }
        return try Renderer.png(AgentsTab(features: features).frame(width: 682, height: AgentsTab.height))
    }
    #expect(try picture(nil) != picture(full))
}

// MARK: The status line

private struct Closed: Error {}

@Test func thePreviousStatusLineStillWorks() throws {
    var sent: [Command] = [], written = Data()
    let previous = Data("tr a-z A-Z".utf8).base64EncodedString()
    #expect(StatusLineCommand.run(["--then", previous], input: line, send: { sent.append($0) },
                                  output: { written.append($0) }) == 0)
    #expect(String(decoding: written, as: UTF8.self) == String(decoding: line, as: UTF8.self).uppercased())
    // Only the numbers leave: nothing about the session.
    guard case let .quota(payload)? = sent.first else { Issue.record("nada foi enviado"); return }
    #expect(sent.count == 1)
    #expect(try JSONDecoder().decode(ClaudeQuota.self, from: payload) == full)
    #expect(!String(decoding: payload, as: UTF8.self).contains("segredo"))
}

@Test func theStatusLineSurvivesAClosedApp() {
    var written = Data()
    let previous = Data("printf oi; exit 3".utf8).base64EncodedString()
    #expect(StatusLineCommand.run(["--then", previous], input: line, send: { _ in throw Closed() },
                                  output: { written.append($0) }) == 3)
    #expect(written == Data("oi".utf8))
}

@Test func withoutAPreviousLineNothingIsPrinted() {
    var sent = 0, written = Data()
    #expect(StatusLineCommand.run([], input: Data("{}".utf8), send: { _ in sent += 1 }, output: { written.append($0) }) == 0)
    #expect(sent == 0)
    #expect(written.isEmpty)
}

// MARK: Turning on

@MainActor private func connectAndDisconnect(_ original: String) throws -> [String: Any]? {
    let context = try makeContext()
    let file = context.home.appendingPathComponent(".claude/settings.json")
    try Data(original.utf8).write(to: file)
    func json() throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    }
    let model = QuotaModel(context: context, command: "/tmp/palma statusline")
    #expect(!model.isConnected)
    try model.connect()
    try model.connect()
    #expect(model.isConnected)
    #expect(QuotaModel(context: context, command: "/tmp/palma statusline").isConnected)
    let installed = try json()["statusLine"] as? [String: Any]
    try model.disconnect()
    #expect(!model.isConnected)
    let after = try json() as NSDictionary
    let before = try JSONSerialization.jsonObject(with: Data(original.utf8)) as? NSDictionary
    #expect(after == before)
    return installed
}

@MainActor @Test func turningOnKeepsTheStatusLineOfThePerson() throws {
    let mine = try connectAndDisconnect(#"{"model":"opus","statusLine":{"type":"command","command":"~/.claude/linha.sh --cor","padding":2}}"#)
    #expect(mine?["padding"] as? Int == 2)
    #expect(mine?["command"] as? String
            == "/tmp/palma statusline --then " + Data("~/.claude/linha.sh --cor".utf8).base64EncodedString())
    let none = try connectAndDisconnect(#"{"model":"opus"}"#)
    #expect(none?["type"] as? String == "command")
    #expect(none?["command"] as? String == "/tmp/palma statusline")
}

@MainActor @Test func anUnknownStatusLineIsNotTouched() throws {
    let context = try makeContext()
    let file = context.home.appendingPathComponent(".claude/settings.json")
    let original = Data(#"{"statusLine":"estranho"}"#.utf8)
    try original.write(to: file)
    let model = QuotaModel(context: context, command: "/tmp/palma statusline")
    #expect(throws: (any Error).self) { try model.connect() }
    #expect(try Data(contentsOf: file) == original)
}

/// Each open session of Claude Code repeats the last numbers it saw, even hours later.
@MainActor @Test func anIdleSessionDoesNotBringOldNumbersBack() throws {
    let context = try makeContext()
    context.now = { Date(timeIntervalSince1970: 900_000) }
    let model = QuotaModel(context: context, command: "/tmp/palma statusline")
    func receive(_ percent: Double, reset: Double) throws {
        model.receive(try JSONEncoder().encode(ClaudeQuota(
            fiveHour: .init(percent: percent, resetsAt: Date(timeIntervalSince1970: reset)), weekly: nil)))
    }
    try receive(50, reset: 910_000)
    // The same window, seen earlier.
    try receive(20, reset: 910_000)
    #expect(model.fiveHour?.percent == 50)
    // A window that is over.
    try receive(90, reset: 890_000)
    #expect(model.fiveHour?.percent == 50)
    try receive(55, reset: 910_001)
    #expect(model.fiveHour?.percent == 55)
    // The next window starts low.
    context.now = { Date(timeIntervalSince1970: 911_000) }
    try receive(55, reset: 910_000)
    #expect(model.fiveHour == nil)
    try receive(3, reset: 928_000)
    #expect(model.fiveHour?.percent == 3)
}
