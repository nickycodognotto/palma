import AppKit
import Foundation
import SwiftUI
import Testing
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
}

@MainActor private final class FakeSession: TerminalSession {
    let view = NSView()
    var onEnd: () -> Void = {}
    var sent: [String] = []
    var isStopped = false
    func send(_ text: String) { sent.append(text) }
    func clear() {}
    func stop() { isStopped = true }
}

@MainActor @Test func theSessionStaysAlive() {
    var made: [FakeSession] = []
    let model = TerminalModel(context: makeContext(), makeSession: { made.append(FakeSession()); return made.last! })
    model.open()
    #expect(made.isEmpty)

    model.start()
    #expect(made.isEmpty)
    model.open()
    model.open()
    #expect(made.count == 1)
    #expect(model.session === made[0])

    made[0].onEnd()
    #expect(model.session == nil)
    #expect(model.hasEnded)
    model.open()
    #expect(made.count == 2)
    #expect(!model.hasEnded)
    model.stop()
    #expect(made[1].isStopped)
}

@MainActor @Test func favoritesRunInTheSession() {
    let session = FakeSession()
    let model = TerminalModel(context: makeContext(), makeSession: { session })
    model.start()
    model.run("git status")
    #expect(session.sent == ["git status\r"])
}

@MainActor @Test func favoritesAreRemembered() {
    let context = makeContext()
    let model = TerminalModel(context: context, makeSession: { FakeSession() })
    #expect(model.favorites == ["npm test", "npm run build", "git status", "ls"])
    model.addFavorite("  swift build\n")
    model.addFavorite("swift build")
    model.addFavorite("   ")
    model.removeFavorite("ls")
    #expect(model.favorites == ["npm test", "npm run build", "git status", "swift build"])
    #expect(TerminalModel(context: context, makeSession: { FakeSession() }).favorites == model.favorites)
}

@MainActor @Test func aRealProgramRunsInTheTerminal() async throws {
    let session = ShellSession(shell: "/bin/sh", arguments: ["-c", "echo palma-$((40 + 2)); read answer; echo \"li $answer\"; sleep 30"],
                               folder: FileManager.default.temporaryDirectory)
    defer { session.stop() }
    func wait(for text: String) async throws {
        for _ in 0..<200 where !session.text.contains(text) { try await Task.sleep(for: .milliseconds(50)) }
        #expect(session.text.contains(text))
    }
    try await wait(for: "palma-42")
    session.send("oi\r")
    try await wait(for: "li oi")
}

@MainActor @Test func endingTheProgramIsReported() async throws {
    let session = ShellSession(shell: "/bin/sh", arguments: ["-c", "exit 0"], folder: FileManager.default.temporaryDirectory)
    var ended = false
    session.onEnd = { ended = true }
    for _ in 0..<200 where !ended { try await Task.sleep(for: .milliseconds(50)) }
    #expect(ended)
}

@MainActor @Test func drawingTheTabOpensNoSession() throws {
    let features = Features(context: makeContext())
    #expect(try !Renderer.png(TerminalTab(features: features).frame(width: 682, height: TerminalTab.height)).isEmpty)
    #expect(features.terminal.session == nil)
}
