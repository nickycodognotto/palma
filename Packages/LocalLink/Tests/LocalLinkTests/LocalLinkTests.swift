import Foundation
import Testing
@testable import LocalLink

@Test func parsesNotify() throws {
    #expect(try Command.parse(["notify", "Pronto"]) == .notify(title: "Pronto", detail: "", source: "palma"))
    #expect(try Command.parse(["notify", "Pronto", "--detail", "3 min", "--source", "build"]) == .notify(title: "Pronto", detail: "3 min", source: "build"))
    #expect(try Command.parse(["hook", "claude"]) == .hook(agent: "claude", payload: Data()))
    #expect(try Command.parse(["hook", "codex", "{}"]) == .hook(agent: "codex", payload: Data("{}".utf8)))
}
@Test func refusesBadArguments() {
    for bad in [[], ["other"], ["notify"], ["notify", "a", "--detail"], ["notify", "a", "--x", "b"], ["hook"], ["hook", "vim"]] as [[String]] {
        #expect(throws: (any Error).self) { try Command.parse(bad) }
    }
}
private func path() -> String { "/tmp/palma-\(UUID().uuidString.prefix(8)).sock" }
private final class Box: @unchecked Sendable { private let lock = NSLock(); private var list: [Command] = []
    func add(_ c: Command) { lock.withLock { list.append(c) } }; var all: [Command] { lock.withLock { list } } }
private func wait(_ ok: () -> Bool) { let end = Date().addingTimeInterval(5); while !ok() && Date() < end { usleep(10_000) } }

@Test func messageArrives() throws {
    let p = path(), box = Box(); let server = try Server(path: p) { box.add($0) }; defer { server.stop() }
    #expect((try FileManager.default.attributesOfItem(atPath: p)[.posixPermissions] as? Int) == 0o600)
    let big = Command.hook(agent: "claude", payload: Data(repeating: 65, count: 200_000))
    try Client.send(.notify(title: "Olá", detail: "", source: "t"), to: p); try Client.send(big, to: p); wait { box.all.count == 2 }
    #expect(box.all.contains(.notify(title: "Olá", detail: "", source: "t")) && box.all.contains(big))
}
@Test func garbageDoesNotStopTheServer() throws {
    let p = path(), box = Box(); let server = try Server(path: p) { box.add($0) }; defer { server.stop() }
    try Client.sendRaw(Data("garbage".utf8), to: p); try Client.send(.notify(title: "a", detail: "", source: "t"), to: p); wait { !box.all.isEmpty }
    #expect(box.all.count == 1)
}
@Test func appClosedFailsFast() {
    let start = Date(); #expect(throws: (any Error).self) { try Client.send(.notify(title: "a", detail: "", source: "t"), to: path()) }
    #expect(Date().timeIntervalSince(start) < 1)
}
@Test func oldSocketFileIsReplaced() throws {
    let p = path(); FileManager.default.createFile(atPath: p, contents: nil); let server = try Server(path: p) { _ in }; server.stop()
    #expect(!FileManager.default.fileExists(atPath: p))
}
