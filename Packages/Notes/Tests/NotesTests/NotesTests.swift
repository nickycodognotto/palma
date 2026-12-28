import Foundation
import Testing
@testable import Notes

private func folder() throws -> URL { let u = FileManager.default.temporaryDirectory.appending(path: "palma-\(UUID().uuidString)"); try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
private let day = DateComponents(calendar: .current, year: 2026, month: 12, day: 27, hour: 9, minute: 5).date!
private func read(_ u: URL) throws -> String { try String(contentsOf: u, encoding: .utf8) }
@Test func addsAtTheEnd() throws { let f = try folder().appending(path: "Caixa.md"); try Data("# Caixa\n- antiga".utf8).write(to: f); try NoteWriter.append("nova ideia", to: f, at: day); #expect(try read(f) == "# Caixa\n- antiga\n- 2026-12-27: nova ideia\n") }
@Test func createsTheNote() throws { let f = try folder().appending(path: "Nova.md"); try NoteWriter.append("oi", to: f, at: day); #expect(try read(f) == "- 2026-12-27: oi\n") }
@Test func manyLinesStayInOneItem() throws { let f = try folder().appending(path: "N.md"); try NoteWriter.append("um\ndois\n", to: f, at: day); #expect(try read(f) == "- 2026-12-27: um\n  dois\n") }
@Test func blankWritesNothing() throws { let f = try folder().appending(path: "N.md"); #expect(throws: (any Error).self) { try NoteWriter.append(" \n", to: f, at: day) }; #expect(!FileManager.default.fileExists(atPath: f.path)) }
@Test func missingFolderIsAnError() throws { let f = try folder().appending(path: "sem/N.md"); #expect(throws: (any Error).self) { try NoteWriter.append("a", to: f, at: day) } }
@Test func unreadableNoteIsKept() throws { let f = try folder().appending(path: "N.md"), raw = Data([0xff, 0xfe, 0x00, 0xd8]); try raw.write(to: f); #expect(throws: (any Error).self) { try NoteWriter.append("a", to: f, at: day) }; #expect(try Data(contentsOf: f) == raw) }
@Test func listsNotesOfTheVault() throws { let v = try folder(); for d in ["P", ".obsidian"] { try FileManager.default.createDirectory(at: v.appending(path: d), withIntermediateDirectories: true) }; for n in ["b.md", "P/a.md", ".obsidian/x.md", "foto.png"] { try Data().write(to: v.appending(path: n)) }; #expect(NoteWriter.notes(in: v) == ["P/a.md", "b.md"]) }
