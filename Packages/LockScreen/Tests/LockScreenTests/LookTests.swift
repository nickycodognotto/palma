import Foundation
import Testing
@testable import LockScreen

@Test func theNewLooksStartAsBeforeAndAreKept() {
    let store = UserDefaults(suiteName: "lock-look-\(UUID().uuidString)")!
    var settings = LockSettings()
    #expect(settings.backgroundStyle == .colors && settings.controlsStyle == .dark && !settings.clockGlass)
    settings.backgroundStyle = .enlarged
    settings.controlsStyle = .clear
    settings.clockGlass = true
    settings.clockStyle = .iphone
    settings.save(to: store)
    #expect(LockSettings.load(from: store) == settings)
}
