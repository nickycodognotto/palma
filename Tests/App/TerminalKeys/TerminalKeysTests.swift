import AppKit
import Foundation
import Testing
@testable import Palma

/// What the keyboard sends while Control is held: the character is already the control one.
@MainActor private func press(_ key: String, code: UInt16, _ flags: NSEvent.ModifierFlags, in window: NSWindow) {
    let isControl = flags.contains(.control)
    let characters = isControl ? String(UnicodeScalar(UInt8(key.uppercased().unicodeScalars.first!.value & 0x1f))) : key
    let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                 windowNumber: window.windowNumber, context: nil, characters: characters,
                                 charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!
    if window.performKeyEquivalent(with: event) { return }
    window.firstResponder?.keyDown(with: event)
}

@MainActor private func open(_ session: ShellSession) -> NSWindow {
    let panel = NotchPanel()
    panel.setContentSize(NSSize(width: 658, height: 170))
    panel.contentView = session.view
    panel.makeFirstResponder(session.view)
    return panel
}

@MainActor private func wait(_ session: ShellSession, until ready: (String) -> Bool) async throws {
    for _ in 0..<100 where !ready(session.text) { try await Task.sleep(for: .milliseconds(50)) }
    #expect(ready(session.text), "\(session.text)")
}

/// `-f` skips the files of the person.
@MainActor private func makeShell() -> ShellSession {
    ShellSession(shell: "/bin/zsh", arguments: ["-f", "-i"], folder: FileManager.default.temporaryDirectory)
}

@MainActor @Test func controlLClears() async throws {
    let session = makeShell(), window = open(session)
    defer { session.stop() }
    session.send("echo palma-$((40 + 2))\r")
    try await wait(session) { $0.contains("palma-42") }
    press("l", code: 37, .control, in: window)
    try await wait(session) { !$0.contains("palma") && $0.contains("%") }
}

@MainActor @Test func clearAlsoEmptiesWhatIsAbove() async throws {
    let session = makeShell(), window = open(session)
    defer { session.stop() }
    session.send("seq 1 200\r")
    try await wait(session) { $0.contains("200") }
    session.clear()
    try await wait(session) { !$0.contains("200") && $0.contains("%") }
    _ = window
}

@MainActor private func action(_ key: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags) -> TerminalKeys.Action? {
    TerminalKeys.action(for: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                              windowNumber: 0, context: nil, characters: key,
                                              charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!)
}

@MainActor @Test func shortcutsOfATerminal() {
    #expect(action("l", 37, .control) == .send([0x0c]))
    #expect(action("L", 37, [.control, .capsLock]) == .send([0x0c]))
    #expect(action("c", 8, .control) == .send([0x03]))
    #expect(action("r", 15, .control) == .send([0x12]))
    #expect(action("z", 6, .control) == .send([0x1a]))
    #expect(action("k", 40, .command) == .clear)
    #expect(action("l", 37, .command) == .clear)
    #expect(action("\u{f702}", 123, .command) == .send([0x01]))
    #expect(action("\u{f703}", 124, .command) == .send([0x05]))
    #expect(action("\u{7f}", 51, .command) == .send([0x15]))
    // Left to the library: letters, copy, paste and the arrows.
    #expect(action("l", 37, []) == nil)
    #expect(action("c", 8, .command) == nil)
    #expect(action("v", 9, .command) == nil)
    #expect(action("\u{f700}", 126, []) == nil)
}

/// The view of a library drew the lines above over the tabs of the notch.
@MainActor @Test func drawsOnlyInItsPlace() async throws {
    let session = makeShell()
    defer { session.stop() }
    let parent = NSView(frame: NSRect(x: 0, y: 0, width: 658, height: 400))
    session.view.frame = NSRect(x: 0, y: 100, width: 658, height: 170)
    parent.addSubview(session.view)
    let panel = NotchPanel()
    panel.setContentSize(parent.frame.size)
    panel.contentView = parent
    session.send("seq 1 200\r")
    try await wait(session) { $0.contains("200") }
    let picture = try #require(parent.bitmapImageRepForCachingDisplay(in: parent.bounds))
    parent.cacheDisplay(in: parent.bounds, to: picture)
    let scale = picture.pixelsHigh / 400
    for y in stride(from: 5, to: 400, by: 5) {
        // From the top: 130 free, 170 of terminal, 100 free.
        let isFree = y < 128 || y > 302
        let ink = stride(from: 2, to: 650, by: 3).contains { (picture.colorAt(x: $0 * scale, y: y * scale)?.alphaComponent ?? 0) > 0.01 }
        if isFree { #expect(!ink, "drew at \(y)") }
    }
}
