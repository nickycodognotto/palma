import AppKit
import Testing
import Clipboard
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

private func write(_ text: String, to pasteboard: NSPasteboard, secret: Bool = false) {
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    if secret { pasteboard.setString("", forType: .init("org.nspasteboard.ConcealedType")) }
}

@MainActor private func texts(_ model: ClipsModel) -> [String] {
    model.visible.compactMap { item -> String? in
        guard case .text(let text) = item.content else { return nil }
        return text
    }
}

@MainActor @Test func collectsWhatIsCopied() throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    write("antes de abrir", to: pasteboard)
    let model = ClipsModel(context: try makeContext(), pasteboard: pasteboard)
    model.checkPasteboard()
    #expect(texts(model).isEmpty)
    write("um", to: pasteboard)
    model.checkPasteboard()
    write("dois", to: pasteboard)
    model.checkPasteboard()
    model.checkPasteboard()
    #expect(texts(model) == ["dois", "um"])
    write("senha", to: pasteboard, secret: true)
    model.checkPasteboard()
    #expect(texts(model) == ["dois", "um"])
}

@MainActor @Test func searchPinCopyAndClear() throws {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let model = ClipsModel(context: try makeContext(), pasteboard: pasteboard)
    for text in ["café", "brew install", "npm test"] {
        write(text, to: pasteboard)
        model.checkPasteboard()
    }
    model.query = "CAFE"
    #expect(texts(model) == ["café"])
    model.query = ""
    let coffee = try #require(model.visible.last)
    #expect(model.setPinned(true, coffee))
    #expect(texts(model) == ["café", "npm test", "brew install"])

    let brew = try #require(model.visible.last)
    model.copy(brew)
    model.checkPasteboard()
    #expect(pasteboard.string(forType: .string) == "brew install")
    #expect(texts(model) == ["café", "brew install", "npm test"])

    model.clear()
    #expect(texts(model) == ["café"])
}

/// Everything written in the folder of the app, as text.
@MainActor private func saved(in context: FeatureContext) throws -> String {
    try FileManager.default.contentsOfDirectory(at: context.folder, includingPropertiesForKeys: nil)
        .map { String(decoding: try Data(contentsOf: $0), as: UTF8.self) }
        .joined()
}

@MainActor @Test func savesOnlyPinnedItems() throws {
    let context = try makeContext()
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let model = ClipsModel(context: context, pasteboard: pasteboard)
    for text in ["fixado", "passageiro"] {
        write(text, to: pasteboard)
        model.checkPasteboard()
    }
    #expect(try !saved(in: context).contains("fixado"))

    let item = try #require(model.visible.last)
    #expect(model.setPinned(true, item))
    #expect(texts(model) == ["fixado", "passageiro"])
    #expect(try saved(in: context).contains("fixado"))
    #expect(try !saved(in: context).contains("passageiro"))

    let reopened = ClipsModel(context: context, pasteboard: pasteboard)
    #expect(texts(reopened) == ["fixado"])
    #expect(reopened.visible.first?.pinned == true)

    let file = context.folder.appendingPathComponent("clips.json").path
    let mode = try FileManager.default.attributesOfItem(atPath: file)[.posixPermissions] as? NSNumber
    #expect(mode?.intValue == 0o600)
}

@MainActor @Test func unpinnedItemLeavesTheDisk() throws {
    let context = try makeContext()
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    let model = ClipsModel(context: context, pasteboard: pasteboard)
    write("fixado", to: pasteboard)
    model.checkPasteboard()
    let item = try #require(model.visible.first)
    model.setPinned(true, item)
    model.setPinned(false, item)
    #expect(texts(model) == ["fixado"])
    #expect(try !saved(in: context).contains("fixado"))
    #expect(texts(ClipsModel(context: context, pasteboard: pasteboard)).isEmpty)
}

@MainActor @Test func brokenFileStartsEmpty() throws {
    let context = try makeContext()
    try Data("lixo".utf8).write(to: context.folder.appendingPathComponent("clips.json"))
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    #expect(ClipsModel(context: context, pasteboard: pasteboard).visible.isEmpty)
}
