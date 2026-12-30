import Foundation
import SwiftUI
import Testing
import NowPlaying
@testable import Palma

@MainActor private func makeModel() -> MusicModel {
    let name = "palma-test-\(UUID().uuidString)"
    return MusicModel(context: FeatureContext(
        folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
        store: UserDefaults(suiteName: name)!, uptime: { 0 }))
}

private func line(_ title: String, playing: Bool = true) -> String {
    #"{"type":"data","diff":false,"payload":{"title":"\#(title)","artist":"Os Vizinhos","album":"","playing":\#(playing),"duration":214,"elapsedTime":62,"bundleIdentifier":"com.exemplo.player"}}"#
}

@MainActor @Test func followsThePlayer() {
    let model = makeModel()
    #expect(model.playing == nil)
    model.read(line: line("Maré alta"))
    #expect(model.playing?.title == "Maré alta")
    #expect(model.playing?.artist == "Os Vizinhos")
    #expect(model.playing?.isPlaying == true)
    model.read(line: #"{"type":"data","diff":true,"payload":{"playing":false}}"#)
    #expect(model.playing?.title == "Maré alta")
    #expect(model.playing?.isPlaying == false)
}

@MainActor @Test func keepsTheLastTrackWhenThePlayerCloses() {
    let model = makeModel()
    model.read(line: line("Maré alta"))
    model.read(line: #"{"type":"data","diff":false,"payload":{}}"#)
    #expect(model.playing?.title == "Maré alta")
    #expect(model.playing?.isPlaying == false)
}

@MainActor @Test func buttonsSendCommands() {
    let model = makeModel()
    var sent: [MusicCommand] = []
    model.send = { sent.append($0) }
    model.playPause()
    model.next()
    model.previous()
    #expect(sent == [.toggle, .next, .previous])
    #expect(sent.map(\.rawValue) == [2, 4, 5])
}

@MainActor @Test func lockScreenGetsTheMusic() {
    let model = makeModel()
    var changes = 0
    model.onChange = { changes += 1 }
    #expect(model.track == nil)
    model.read(line: line("Maré alta"))
    #expect(model.track?.title == "Maré alta")
    #expect(model.track?.artist == "Os Vizinhos")
    #expect(model.track?.isPlaying == true)
    #expect(changes == 1)
}

@MainActor @Test func cardShowsTheTrack() throws {
    func picture(_ text: String?) throws -> Data {
        let model = makeModel()
        if let text { model.read(line: text) }
        return try Renderer.png(MusicCard(model: model).frame(width: 380, height: 118))
    }
    let empty = try picture(nil)
    let first = try picture(line("Maré alta", playing: false))
    #expect(try first != empty)
    #expect(try first != picture(line("Neon no asfalto", playing: false)))
}
