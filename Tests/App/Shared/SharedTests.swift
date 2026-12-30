import AppKit
import Foundation
import Testing
import AgentLink
import LocalLink
import Notices
import Preferences
import SwiftTerm
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
}

private final class Box<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value
    init(_ value: Value) { self.value = value }
    var current: Value { lock.withLock { value } }
    func change(_ body: (inout Value) -> Void) { lock.withLock { body(&value) } }
}

private func wait(_ isDone: () -> Bool) {
    let end = Date().addingTimeInterval(5)
    while !isDone() && Date() < end { usleep(10_000) }
}

private func socketPath() -> String { "/tmp/palma-\(UUID().uuidString.prefix(8)).sock" }

// MARK: Terminal library

@Test func terminalLibraryIsLinked() {
    #expect(TerminalView.isSubclass(of: NSView.self))
}

// MARK: Files of the person

@Test func editingKeepsLinksPermissionsAndACopy() throws {
    let manager = FileManager.default
    let folder = manager.temporaryDirectory.appendingPathComponent("palma-test-\(UUID().uuidString)")
    let real = folder.appendingPathComponent("dotfiles/zshrc"), link = folder.appendingPathComponent(".zshrc")
    try manager.createDirectory(at: real.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("um".utf8).write(to: real)
    try manager.setAttributes([.posixPermissions: 0o640], ofItemAtPath: real.path)
    try manager.createSymbolicLink(at: link, withDestinationURL: real)

    let file = EditableFile(url: link)
    let original = try file.read()
    #expect(original == Data("um".utf8))
    try file.write(Data("dois".utf8), replacing: original)
    #expect(try manager.destinationOfSymbolicLink(atPath: link.path) == real.path)
    #expect(try Data(contentsOf: real) == Data("dois".utf8))
    #expect(try manager.attributesOfItem(atPath: real.path)[.posixPermissions] as? Int == 0o640)
    let copy = folder.appendingPathComponent("dotfiles/zshrc.palma-backup")
    #expect(try Data(contentsOf: copy) == Data("um".utf8))

    // The first copy is the one that stays.
    try file.write(Data("tres".utf8), replacing: Data("dois".utf8))
    #expect(try Data(contentsOf: copy) == Data("um".utf8))
}

@Test func editingRefusesAFileThatChanged() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("palma-test-\(UUID().uuidString)/a.json")
    let file = EditableFile(url: url)
    #expect(try file.read() == nil)
    try file.write(Data("um".utf8), replacing: nil)
    #expect(try file.read() == Data("um".utf8))
    #expect(throws: (any Error).self) { try file.write(Data("dois".utf8), replacing: Data("outro".utf8)) }
    #expect(throws: (any Error).self) { try file.write(Data("dois".utf8), replacing: nil) }
    #expect(try file.read() == Data("um".utf8))
}

// MARK: Questions with an answer

@Test func aQuestionGetsItsAnswer() throws {
    let path = socketPath()
    let server = try Server(path: path, onCommand: { _ in }, onRequest: { command, reply in
        guard case let .permission(_, payload) = command else { return }
        reply.send(payload + Data("!".utf8))
    })
    defer { server.stop() }
    let question = Command.permission(agent: "claude", payload: Data("oi".utf8))
    #expect(try Client.request(question, to: path, timeout: 5) == Data("oi!".utf8))
}

@Test func aQuestionWithoutAnswerDoesNotStopTheOthers() throws {
    let path = socketPath()
    let replies = Box<[Reply]>([]), commands = Box<[Command]>([]), cancelled = Box(0), finished = Box(false)
    let answer = Box<Data?>(Data("antes".utf8))
    let server = try Server(path: path, onCommand: { command in commands.change { $0.append(command) } },
                            onRequest: { _, reply in
        reply.whenCancelled { cancelled.change { $0 += 1 } }
        replies.change { $0.append(reply) }
    })
    defer { server.stop() }
    Thread.detachNewThread {
        let result = try? Client.request(.permission(agent: "claude", payload: Data()), to: path, timeout: 1.5)
        answer.change { $0 = result ?? nil }
        finished.change { $0 = true }
    }
    wait { replies.current.count == 1 }
    try Client.send(.notify(title: "a", detail: "", source: "t"), to: path)
    wait { !commands.current.isEmpty }
    #expect(commands.current == [.notify(title: "a", detail: "", source: "t")])
    #expect(!finished.current)

    wait { finished.current && cancelled.current == 1 }
    #expect(finished.current)
    #expect(answer.current == nil)
    #expect(cancelled.current == 1)
    // Too late: nothing happens.
    replies.current.first?.send(Data("tarde".utf8))
}

@Test func aQuestionToAClosedAppFailsFast() {
    let start = Date()
    #expect(throws: (any Error).self) {
        try Client.request(.permission(agent: "claude", payload: Data()), to: socketPath(), timeout: 30)
    }
    #expect(Date().timeIntervalSince(start) < 1)
}

// MARK: The palma command

@Test func newCommandsAreParsed() throws {
    #expect(try Command.parse(["permission", "claude"]) == .permission(agent: "claude", payload: Data()))
    #expect(try Command.parse(["command-finished", "--seconds", "134", "--status", "1"])
            == .commandFinished(text: "", seconds: 134, status: 1))
    for bad in [["permission"], ["permission", "vim"], ["command-finished"], ["command-finished", "--seconds", "x", "--status", "0"]] {
        #expect(throws: (any Error).self) { try Command.parse(bad) }
    }
}

private struct Closed: Error {}

@Test func permissionPrintsOnlyTheAnswer() {
    var asked: [Command] = [], written = Data()
    let input = { Data("{}".utf8) }
    #expect(CommandLineClient.run(["permission", "claude"], input: input, send: { _ in },
                                  request: { command, _ in asked.append(command); return Data("resposta".utf8) },
                                  output: { written.append($0) }) == 0)
    #expect(asked == [.permission(agent: "claude", payload: Data("{}".utf8))])
    #expect(written == Data("resposta".utf8))

    written = Data()
    #expect(CommandLineClient.run(["permission", "claude"], input: input, send: { _ in },
                                  request: { _, _ in nil }, output: { written.append($0) }) == 0)
    #expect(CommandLineClient.run(["permission", "claude"], input: input, send: { _ in },
                                  request: { _, _ in throw Closed() }, output: { written.append($0) }) == 0)
    #expect(written.isEmpty)
}

@Test func finishedCommandIsReadFromTheInput() {
    var sent: [Command] = []
    let arguments = ["command-finished", "--seconds", "134", "--status", "0"]
    #expect(CommandLineClient.run(arguments, input: { Data("npm run build".utf8) }, send: { sent.append($0) }) == 0)
    #expect(sent == [.commandFinished(text: "npm run build", seconds: 134, status: 0)])
    #expect(CommandLineClient.run(arguments, input: { Data("x".utf8) }, send: { _ in throw Closed() }) == 0)
}

// MARK: Shared by the features

@MainActor @Test func otherCommandsAreHandedOver() throws {
    let context = try makeContext()
    let model = AgentsModel(context: context, claudeSettings: context.home.appendingPathComponent("settings.json"),
                            hookCommand: "x")
    var handed: [Command] = []
    model.onCommand = { handed.append($0) }
    let command = Command.commandFinished(text: "ls", seconds: 40, status: 0)
    let quota = Command.quota(payload: Data("{}".utf8))
    model.receive(command)
    model.receive(quota)
    #expect(handed == [command, quota])
    #expect(model.sessions.isEmpty)
}

@MainActor @Test func aPendingPermissionIsNotAnnouncedTwice() throws {
    let context = try makeContext()
    let model = AgentsModel(context: context, claudeSettings: context.home.appendingPathComponent("settings.json"),
                            hookCommand: "x")
    model.update(AgentEvent(source: .claude, session: "s1", project: "vitrine", state: .waiting, message: "npm test"))
    #expect(model.sessions.first?.message == "npm test")
    #expect(context.notices.current == nil)

    let payload = Data(#"{"session_id":"s1","cwd":"/a/vitrine","hook_event_name":"Notification","message":"Outra"}"#.utf8)
    model.isAskingPermission = { $0 == "s1" }
    model.receive(.hook(agent: "claude", payload: payload))
    #expect(context.notices.current == nil)
    #expect(model.sessions.first?.message == "npm test")
    model.isAskingPermission = { _ in false }
    model.receive(.hook(agent: "claude", payload: payload))
    #expect(context.notices.current?.title == "Claude Code precisa de você")
}

@MainActor @Test func longCommandsHaveTheirOwnSwitch() throws {
    let context = try makeContext()
    context.preferences.set(.noticeLongCommand, on: false)
    context.notices.preferencesChanged()
    context.notices.post(Notice(id: "a", source: "longCommand", title: "a", detail: ""))
    #expect(context.notices.current == nil)
    context.notices.post(Notice(id: "b", source: "command", title: "b", detail: ""))
    #expect(context.notices.contains(id: "b"))
    #expect(!context.notices.contains(id: "a"))
}

@MainActor @Test func keepingAFileIsSilent() throws {
    let context = try makeContext()
    let file = context.folder.appendingPathComponent("a.png")
    try Data("a".utf8).write(to: file)
    let tray = TrayModel(context: context)
    tray.keep([file])
    #expect(tray.files.map(\.lastPathComponent) == ["a.png"])
    #expect(context.notices.current == nil)
}

@MainActor @Test func everyFeatureExists() throws {
    let context = try makeContext()
    #expect(context.preferences.isOn(.clockSound))
    let features = Features(context: context)
    _ = (features.permissions, features.quota, features.longCommands, features.terminal,
         features.sound, features.screenshots, features.reviews)
    #expect(!features.terminal.isFocused)
    features.preferencesChanged()
    // Creating the features writes nothing in the home folder.
    #expect(!FileManager.default.fileExists(atPath: context.home.appendingPathComponent(".claude").path))
    #expect(!FileManager.default.fileExists(atPath: context.home.appendingPathComponent(".zshrc").path))
}
