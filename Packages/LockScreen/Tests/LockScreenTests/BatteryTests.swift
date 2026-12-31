import Testing
@testable import LockScreen

@Test func theBatteryOnlyTakesThePlaceOfTheOneOfApple() {
    var settings = LockSettings()
    settings.isOn = true
    #expect(LockContent(settings, hasMusic: true, hasWallpaper: false).showsBattery(settings))
    #expect(LockContent(settings, hasMusic: false, hasWallpaper: true).showsBattery(settings))
    #expect(!LockContent(settings, hasMusic: false, hasWallpaper: false).showsBattery(settings))
    settings.showsBattery = false
    #expect(!LockContent(settings, hasMusic: true, hasWallpaper: true).showsBattery(settings))
}
