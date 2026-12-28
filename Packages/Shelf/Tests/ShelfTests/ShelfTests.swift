import Foundation
import Testing
@testable import Shelf

private struct Place { let dir: URL; var store: URL { dir.appending(path: "shelf.json") }
    init() throws { dir = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appending(path: "palma-\(UUID().uuidString)"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }
    func file(_ n: String) throws -> URL { let u = dir.appending(path: n); try Data(n.utf8).write(to: u); return u } }
private func names(_ s: Shelf) -> [String] { s.files.map(\.lastPathComponent) }

@Test func newestFirstWithoutRepeating() throws {
    let p = try Place(), s = Shelf(store: p.store), a = try p.file("a.txt"), b = try p.file("b.txt")
    s.add([a]); s.add([b]); s.add([a]); #expect(names(s) == ["a.txt", "b.txt"])
}
@Test func survivesRestart() throws { let p = try Place(); Shelf(store: p.store).add([try p.file("a.txt")]); #expect(names(Shelf(store: p.store)) == ["a.txt"]) }
@Test func followsARenamedFile() throws {
    let p = try Place(), a = try p.file("a.txt"); Shelf(store: p.store).add([a])
    try FileManager.default.moveItem(at: a, to: p.dir.appending(path: "novo.txt")); #expect(names(Shelf(store: p.store)) == ["novo.txt"])
}
@Test func removingNeverTouchesTheFile() throws {
    let p = try Place(), a = try p.file("a.txt"), s = Shelf(store: p.store); s.add([a]); s.remove(a)
    #expect(s.files.isEmpty && Shelf(store: p.store).files.isEmpty); #expect(FileManager.default.fileExists(atPath: a.path))
}
@Test func deletedFileLeavesTheList() throws {
    let p = try Place(), a = try p.file("a.txt"), s = Shelf(store: p.store); s.add([a, try p.file("b.txt")]); try FileManager.default.removeItem(at: a)
    s.refresh(); #expect(names(s) == ["b.txt"])
}
@Test func hasNoLimit() throws { let p = try Place(), s = Shelf(store: p.store); s.add(try (0..<60).map { try p.file("\($0).txt") }); #expect(s.files.count == 60) }
@Test func brokenStoreStartsEmpty() throws { let p = try Place(); try Data("x".utf8).write(to: p.store); #expect(Shelf(store: p.store).files.isEmpty) }
@Test func tellsScreenshotsFromOtherFiles() {
    for n in ["Captura de Tela 2026-12-27 às 22.10.11.png", "Screenshot 2026-12-27 at 22.10.11.png", "Screen Shot 2020-01-01 at 10.00.00.png"] { #expect(Screenshots.isScreenshot(fileName: n), "\(n)") }
    for n in ["foto.png", ".Captura de Tela 2026.png", "Screenshot notes.txt"] { #expect(!Screenshots.isScreenshot(fileName: n), "\(n)") }
}
