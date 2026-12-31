import Foundation
import Testing
@testable import LockScreen

@Test func heightAndWeightAreKept() {
    let store = UserDefaults(suiteName: "lock-shape-\(UUID().uuidString)")!
    var settings = LockSettings()
    #expect(settings.clockHeight == 1 && settings.clockWeight == nil)
    settings.save(to: store)
    #expect(LockSettings.load(from: store) == settings)
    settings.clockHeight = 1.6
    settings.clockWeight = 0.3
    settings.save(to: store)
    #expect(LockSettings.load(from: store) == settings)
    settings.clockHeight = 9
    settings.clockWeight = -2
    settings.save(to: store)
    let read = LockSettings.load(from: store)
    #expect(read.clockHeight == 2.2 && read.clockWeight == 0)
}
