import Foundation
import SwiftUI
import Testing
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
}

private struct Refused: Error {}

@MainActor private final class FakeMixer: AppMixer {
    var onChange: () -> Void = {}
    var onBlocked: () -> Void = {}
    var apps = [SoundApp(id: "com.spotify.client", name: "Spotify"), SoundApp(id: "com.google.Chrome", name: "Chrome")]
    var gains: [String: Double] = [:]
    var fails = false
    var begun = 0, ended = 0
    func begin() async throws {
        begun += 1
        if fails { throw Refused() }
    }
    func setGain(_ gain: Double, for id: String) { gains[id] = gain }
    func end() { ended += 1 }
}

private let spotify = "com.spotify.client"

@MainActor @Test func nothingHappensUntilItIsTurnedOn() async {
    var made = 0
    let mixer = FakeMixer()
    let model = SoundModel(context: makeContext(), makeMixer: { made += 1; return mixer })
    model.start()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!model.isOn)
    #expect(made == 0)
    #expect(model.rows.isEmpty)

    await model.setOn(true)
    #expect(model.isOn)
    #expect(mixer.begun == 1)
    #expect(model.rows.map(\.name) == ["Chrome", "Spotify"])
    #expect(model.rows.allSatisfy { $0.volume == 100 && !$0.isMuted })
    // An app at its normal volume is left alone.
    #expect(mixer.gains.isEmpty)
}

@MainActor @Test func volumeAndMute() async {
    let mixer = FakeMixer()
    let model = SoundModel(context: makeContext(), makeMixer: { mixer })
    await model.setOn(true)
    model.setVolume(40, for: spotify)
    #expect(mixer.gains == [spotify: 0.4])
    model.setMuted(true, for: spotify)
    #expect(mixer.gains[spotify] == 0)
    #expect(model.rows.first { $0.id == spotify }?.volume == 40)
    model.setMuted(false, for: spotify)
    #expect(mixer.gains[spotify] == 0.4)
    model.setVolume(180, for: spotify)
    #expect(mixer.gains[spotify] == 1)
    #expect(model.rows.first { $0.id == spotify }?.volume == 100)
}

@MainActor @Test func choicesComeBackWithTheApp() async {
    let context = makeContext()
    let first = FakeMixer()
    let model = SoundModel(context: context, makeMixer: { first })
    await model.setOn(true)
    model.setVolume(25, for: spotify)

    let second = FakeMixer()
    let all = second.apps
    second.apps = []
    let reopened = SoundModel(context: context, makeMixer: { second })
    #expect(reopened.isOn)
    reopened.start()
    for _ in 0..<100 where second.begun == 0 { try? await Task.sleep(for: .milliseconds(20)) }
    #expect(second.begun == 1)
    #expect(second.gains.isEmpty)
    second.apps = all
    second.onChange()
    #expect(second.gains == [spotify: 0.25])
    #expect(reopened.rows.count == 2)
}

@MainActor @Test func turningOffGivesTheSoundBack() async {
    let context = makeContext(), mixer = FakeMixer()
    let model = SoundModel(context: context, makeMixer: { mixer })
    await model.setOn(true)
    model.setVolume(10, for: spotify)
    await model.setOn(false)
    #expect(!model.isOn)
    #expect(mixer.ended == 1)
    #expect(model.rows.isEmpty)
    #expect(!SoundModel(context: context, makeMixer: { mixer }).isOn)
}

@MainActor @Test func withoutPermissionNoAppGoesSilent() async {
    let context = makeContext(), mixer = FakeMixer()
    let model = SoundModel(context: context, makeMixer: { mixer })
    mixer.fails = true
    await model.setOn(true)
    #expect(!model.isOn)
    #expect(model.isBlocked)

    mixer.fails = false
    await model.setOn(true)
    #expect(model.isOn && !model.isBlocked)
    let ended = mixer.ended
    mixer.onBlocked()
    #expect(model.isBlocked)
    #expect(!model.isOn)
    #expect(mixer.ended == ended + 1)
}

@MainActor @Test func theTabIsDrawnWhileOff() throws {
    let features = Features(context: makeContext())
    #expect(try !Renderer.png(SoundTab(features: features).frame(width: 682, height: SoundTab.height)).isEmpty)
    #expect(!features.sound.isOn)
}

@Test func knowsWhichAppsMakeSound() {
    #expect(SoundApps.makesSound(info: ["LSApplicationCategoryType": "public.app-category.music"]))
    #expect(SoundApps.makesSound(info: ["LSApplicationCategoryType": "public.app-category.puzzle-games"]))
    #expect(SoundApps.makesSound(info: ["CFBundleURLTypes": [["CFBundleURLSchemes": ["http", "https"]]]]))
    #expect(!SoundApps.makesSound(info: ["LSApplicationCategoryType": "public.app-category.developer-tools"]))
    #expect(!SoundApps.makesSound(info: [:]))
}
