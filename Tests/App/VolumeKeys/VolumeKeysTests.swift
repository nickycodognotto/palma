import Foundation
import Testing
@testable import Palma

@Test func readsTheKeysOfVolume() {
    #expect(VolumeKey(data: 0x0000_0a00) == VolumeKey(data: 0x0000_0a00))
    let up = VolumeKey(data: 0x0000_0a00), down = VolumeKey(data: 0x0001_0a01), mute = VolumeKey(data: 0x0007_0b00)
    #expect(up?.kind == .up && up?.isDown == true && up?.isRepeat == false)
    #expect(down?.kind == .down && down?.isRepeat == true)
    #expect(mute?.kind == .mute && mute?.isDown == false)
    // Brightness and play stay with macOS.
    #expect(VolumeKey(data: 0x0002_0a00) == nil)
    #expect(VolumeKey(data: 0x0010_0a00) == nil)
}

@Test func goesByTheStepsOfMacOS() {
    #expect(VolumeKey.level(from: 0.5, up: true, fine: false) == 0.5625)
    #expect(VolumeKey.level(from: 0.5, up: false, fine: false) == 0.4375)
    #expect(VolumeKey.level(from: 0.52, up: true, fine: false) == 0.5625)
    #expect(VolumeKey.level(from: 0.52, up: false, fine: false) == 0.5)
    #expect(VolumeKey.level(from: 0.5, up: true, fine: true) == 0.515625)
    #expect(VolumeKey.level(from: 1, up: true, fine: false) == 1)
    #expect(VolumeKey.level(from: 0, up: false, fine: false) == 0)
    // Rounding of the audio must not hold the volume in place.
    var level = 0.0
    for _ in 0..<16 { level = Double(Float(VolumeKey.level(from: level, up: true, fine: false))) - 0.0001 }
    #expect(level > 0.99)
}

@MainActor @Test func startsWithTheNoticeOfApple() {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    let model = VolumeModel(context: FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder))
    #expect(!model.hidesApple && !model.needsPermission)
}
