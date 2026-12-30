import Foundation
import SwiftUI
import Testing
import LocalLink
@testable import Palma

@MainActor private func makeFeatures() -> Features {
    let name = "palma-test-\(UUID().uuidString)"
    return Features(context: FeatureContext(
        folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
        store: UserDefaults(suiteName: name)!, uptime: { 0 }))
}

@MainActor private func play(_ features: Features, _ playing: Bool = true) {
    features.music.read(line: #"{"type":"data","diff":false,"payload":{"title":"Maré alta","playing":\#(playing)}}"#)
}

@MainActor private func work(_ features: Features, _ event: String = "UserPromptSubmit") {
    let payload = #"{"session_id":"s","cwd":"/projetos/vitrine","hook_event_name":"\#(event)"}"#
    features.agents.receive(.hook(agent: "claude", payload: Data(payload.utf8)))
}

@MainActor @Test func eachActivityAlone() {
    let music = makeFeatures()
    music.activity.refresh()
    #expect(music.activity.content == nil)
    play(music)
    music.activity.refresh()
    #expect(music.activity.content == ActivityContent(mark: .music, showsCup: false, side: .playing))

    let agent = makeFeatures()
    work(agent)
    agent.activity.refresh()
    #expect(agent.activity.content == ActivityContent(mark: .agent(.claude), showsCup: false, side: .working))

    let timer = makeFeatures()
    timer.clock.startTimer(seconds: 1500)
    timer.activity.refresh()
    #expect(timer.activity.content == ActivityContent(mark: .timer, showsCup: false, side: .timer))

    let coffee = makeFeatures()
    coffee.coffee.choose(.noLimit)
    defer { coffee.coffee.turnOff() }
    coffee.activity.refresh()
    #expect(coffee.activity.content == ActivityContent(mark: nil, showsCup: true, side: .coffee))
}

@MainActor @Test func everythingTogether() {
    let features = makeFeatures()
    play(features)
    work(features)
    features.coffee.choose(.noLimit)
    defer { features.coffee.turnOff() }
    features.activity.refresh()
    #expect(features.activity.content == ActivityContent(mark: .music, showsCup: true, side: .working))
    features.clock.startTimer(seconds: 1500)
    features.activity.refresh()
    #expect(features.activity.content == ActivityContent(mark: .music, showsCup: true, side: .timer))
}

@MainActor @Test func settingsHideActivities() {
    let features = makeFeatures()
    var changes: [Bool] = []
    features.activity.onChange = { changes.append($0) }
    play(features)
    features.activity.refresh()
    features.activity.refresh()
    features.context.preferences.set(.closedMusic, on: false)
    features.activity.refresh()
    #expect(features.activity.content == nil)
    #expect(changes == [true, false])
}

@MainActor @Test func pausedMusicAndFinishedAgentsRest() {
    let features = makeFeatures()
    play(features, false)
    work(features, "Stop")
    features.activity.refresh()
    #expect(features.activity.content == nil)
}

@MainActor @Test func volumeShowsOnlyChanges() {
    let features = makeFeatures()
    var shown = 0
    features.volume.onChange = { shown += 1 }
    features.volume.read(level: 0.5, isMuted: false)
    features.volume.read(level: 0.5, isMuted: false)
    #expect(shown == 0)
    features.volume.read(level: 0.6, isMuted: false)
    #expect(shown == 1)
    #expect(features.volume.level == 0.6)
    features.volume.read(level: 0.6, isMuted: true)
    #expect(shown == 2)
    features.context.preferences.set(.volumeInNotch, on: false)
    features.volume.read(level: 0.2, isMuted: false)
    #expect(shown == 2)
    #expect(features.volume.level == 0.2)
}

@MainActor @Test func volumeIsDrawn() throws {
    func picture(_ level: Double) throws -> Data {
        let features = makeFeatures()
        features.volume.read(level: level, isMuted: false)
        return try Renderer.png(VolumeView(model: features.volume).frame(width: 326, height: 28))
    }
    #expect(try picture(0.2) != picture(0.8))
}
