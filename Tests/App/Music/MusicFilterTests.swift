import Foundation
import Testing
@testable import Palma

private func line(_ app: String) -> String {
    #"{"type":"data","diff":false,"payload":{"title":"Áudio","playing":true,"bundleIdentifier":"\#(app)"}}"#
}

@MainActor @Test func aBrowserIsNotShownAsMusic() {
    let name = "palma-test-\(UUID().uuidString)"
    let model = MusicModel(context: FeatureContext(
        folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
        store: UserDefaults(suiteName: name)!, uptime: { 0 }))
    model.read(line: line("com.apple.Music"))
    #expect(model.playing != nil && model.track != nil)
    model.read(line: line("com.apple.Safari"))
    #expect(model.playing == nil && model.track == nil)
}
