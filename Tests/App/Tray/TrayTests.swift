import Foundation
import Testing
import Notices
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

@MainActor private func makeFile(_ name: String, in context: FeatureContext) throws -> URL {
    let url = context.folder.appendingPathComponent(name)
    try Data(name.utf8).write(to: url)
    return url
}

@MainActor @Test func keepsDroppedFiles() throws {
    let context = try makeContext()
    let file = try makeFile("proposta.pdf", in: context)
    let model = TrayModel(context: context)
    #expect(model.files.isEmpty)
    model.drop([file])
    #expect(model.files.map(\.lastPathComponent) == ["proposta.pdf"])
    #expect(context.notices.current?.source == "tray")
    #expect(context.notices.current?.title == "proposta.pdf guardado")
    #expect(context.notices.current?.detail == "Está na aba Bandeja")
    #expect(TrayModel(context: context).files.map(\.lastPathComponent) == ["proposta.pdf"])
    #expect(FileManager.default.fileExists(atPath: file.path))
}

@MainActor @Test func severalFilesMakeOneNotice() throws {
    let context = try makeContext()
    let model = TrayModel(context: context)
    let missing = context.folder.appendingPathComponent("nao-existe.txt")
    model.drop([missing])
    #expect(context.notices.current == nil)
    model.drop([try makeFile("a.txt", in: context), try makeFile("b.txt", in: context), missing])
    #expect(context.notices.current?.title == "2 arquivos guardados")
    #expect(context.notices.current?.detail == "Estão na aba Bandeja")
    #expect(model.files.count == 2)
}

@MainActor @Test func leavesOnlyWhenAccepted() throws {
    let context = try makeContext()
    let file = try makeFile("a.txt", in: context)
    let model = TrayModel(context: context)
    model.drop([file])
    model.draggedOut(file, accepted: false)
    #expect(model.files.count == 1)
    model.draggedOut(file, accepted: true)
    #expect(model.files.isEmpty)
    #expect(FileManager.default.fileExists(atPath: file.path))
}

@MainActor @Test func removingKeepsTheOriginal() throws {
    let context = try makeContext()
    let file = try makeFile("a.txt", in: context)
    let model = TrayModel(context: context)
    model.drop([file])
    model.remove(file)
    #expect(model.files.isEmpty)
    #expect(TrayModel(context: context).files.isEmpty)
    #expect(FileManager.default.fileExists(atPath: file.path))
}

@MainActor @Test func deletedFilesDisappear() throws {
    let context = try makeContext()
    let file = try makeFile("a.txt", in: context)
    let model = TrayModel(context: context)
    model.drop([file])
    try FileManager.default.removeItem(at: file)
    model.refresh()
    #expect(model.files.isEmpty)
}
