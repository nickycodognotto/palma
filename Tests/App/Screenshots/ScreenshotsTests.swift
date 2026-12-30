import Foundation
import Testing
import Preferences
@testable import Palma

@MainActor private struct Place {
    let context: FeatureContext
    let folder: URL
    let tray: TrayModel
    let model: ScreenshotsModel

    init() throws {
        let name = "palma-test-\(UUID().uuidString)"
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        folder = root.appendingPathComponent("mesa")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        context = FeatureContext(folder: root, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: root)
        tray = TrayModel(context: context)
        model = ScreenshotsModel(context: context, tray: tray, folder: folder)
    }

    func add(_ name: String) throws { try Data(name.utf8).write(to: folder.appendingPathComponent(name)) }
}

private func shot(_ second: Int) -> String { "Captura de Tela 2026-12-27 às 22.10.\(second).png" }

@MainActor @Test func newScreenshotsEnterTheTray() throws {
    let place = try Place()
    try place.add(shot(10))
    place.model.scan()
    // What was already there stays out.
    #expect(place.tray.files.isEmpty)

    try place.add(shot(11))
    try place.add("foto.png")
    try place.add("." + shot(12))
    place.model.scan()
    #expect(place.tray.files.map(\.lastPathComponent) == [shot(11)])
    let notice = place.context.notices.current
    #expect(notice?.source == "tray")
    #expect(notice?.title == "Print guardado")
    #expect(notice?.detail == "Já está na Bandeja")
    #expect(notice?.actions == ["Abrir"])

    place.context.notices.dismiss()
    place.model.scan()
    #expect(place.context.notices.current == nil)
    #expect(place.tray.files.count == 1)
}

@MainActor @Test func severalInARowMakeOneNotice() throws {
    let place = try Place()
    var opened: [NotchTab] = []
    place.context.openTab = { opened.append($0) }
    place.model.scan()
    try place.add(shot(10))
    place.model.scan()
    try place.add(shot(11))
    try place.add(shot(12))
    place.model.scan()
    #expect(place.context.notices.current?.title == "3 prints guardados")
    #expect(place.context.notices.current?.detail == "Já estão na Bandeja")
    #expect(place.tray.files.count == 3)
    place.context.notices.act(0)
    #expect(opened == [.tray])
    // It was a single notice, so nothing is left in line.
    #expect(place.context.notices.current == nil)

    try place.add(shot(13))
    place.model.scan()
    #expect(place.context.notices.current?.title == "Print guardado")
}

@MainActor @Test func turnedOffNothingEnters() throws {
    let place = try Place()
    place.model.scan()
    place.context.preferences.set(.screenshotsInTray, on: false)
    place.model.preferencesChanged()
    try place.add(shot(10))
    place.model.scan()
    #expect(place.tray.files.isEmpty)
    #expect(place.context.notices.current == nil)

    // Back on, the ones taken meanwhile stay out.
    place.context.preferences.set(.screenshotsInTray, on: true)
    place.model.scan()
    #expect(place.tray.files.isEmpty)
    try place.add(shot(11))
    place.model.scan()
    #expect(place.tray.files.map(\.lastPathComponent) == [shot(11)])
}

@MainActor @Test func watchesTheFolder() async throws {
    let place = try Place()
    place.model.start()
    defer { place.model.stop() }
    try await Task.sleep(for: .milliseconds(200))
    try place.add(shot(10))
    for _ in 0..<100 where place.tray.files.isEmpty { try await Task.sleep(for: .milliseconds(50)) }
    #expect(place.tray.files.map(\.lastPathComponent) == [shot(10)])
}
