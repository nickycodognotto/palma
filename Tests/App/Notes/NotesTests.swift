import Foundation
import Testing
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("cofre/Pasta"),
                                            withIntermediateDirectories: true)
    let context = FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 })
    context.now = { Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))! }
    return context
}

@MainActor private func makeModel(_ context: FeatureContext) -> NotesModel {
    let model = NotesModel(context: context)
    model.setVault(context.folder.appendingPathComponent("cofre"))
    model.setDestinations(["Ideias.md", "Pasta/Pendências.md"])
    return model
}

@MainActor @Test func savesInTheChosenNote() throws {
    let context = try makeContext()
    let model = makeModel(context)
    #expect(model.destination == "Ideias.md")
    model.choose("Pasta/Pendências.md")
    model.draft = "Testar no monitor externo"
    #expect(model.save())
    let file = context.folder.appendingPathComponent("cofre/Pasta/Pendências.md")
    #expect(try String(contentsOf: file, encoding: .utf8) == "- 2026-03-10: Testar no monitor externo\n")
    #expect(model.draft.isEmpty)
    #expect(model.message == nil)
    #expect(model.recent == [.init(text: "Testar no monitor externo", destination: "Pasta/Pendências.md")])
}

@MainActor @Test func keepsTheTextWhenItCannotSave() throws {
    let context = try makeContext()
    let empty = NotesModel(context: context)
    empty.draft = "ideia"
    #expect(!empty.save())
    #expect(empty.draft == "ideia")
    #expect(empty.message == "Escolha o cofre do Obsidian em Ajustes, Conexões.")

    empty.setVault(context.folder.appendingPathComponent("cofre"))
    #expect(!empty.save())
    #expect(empty.message == "Escolha onde salvar em Ajustes, Conexões.")

    let model = makeModel(context)
    try FileManager.default.removeItem(at: context.folder.appendingPathComponent("cofre"))
    model.draft = "ideia"
    #expect(!model.save())
    #expect(model.draft == "ideia")
    #expect(model.message == "Não deu para gravar em Ideias.")
    #expect(model.recent.isEmpty)
}

@MainActor @Test func blankTextDoesNothing() throws {
    let context = try makeContext()
    let model = makeModel(context)
    model.draft = "  "
    #expect(!model.save())
    #expect(model.message == nil)
    #expect(!FileManager.default.fileExists(atPath: context.folder.appendingPathComponent("cofre/Ideias.md").path))
}

@MainActor @Test func choicesAreRemembered() throws {
    let context = try makeContext()
    makeModel(context).choose("Pasta/Pendências.md")
    let reopened = NotesModel(context: context)
    #expect(reopened.vault?.lastPathComponent == "cofre")
    #expect(reopened.destinations == ["Ideias.md", "Pasta/Pendências.md"])
    #expect(reopened.destination == "Pasta/Pendências.md")
    reopened.setDestinations(["Ideias.md"])
    #expect(reopened.destination == "Ideias.md")
    reopened.setDestinations(["1.md", "2.md", "3.md", "4.md", "5.md"])
    #expect(reopened.destinations.count == 4)
    reopened.setVault(nil)
    #expect(reopened.destinations.isEmpty)
}

@MainActor @Test func neverWritesOutsideTheVault() throws {
    let context = try makeContext()
    let model = makeModel(context)
    model.setDestinations(["../fora.md"])
    model.draft = "ideia"
    #expect(!model.save())
    #expect(!FileManager.default.fileExists(atPath: context.folder.appendingPathComponent("fora.md").path))
}
