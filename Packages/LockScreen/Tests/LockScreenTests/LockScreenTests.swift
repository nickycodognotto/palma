import Foundation
import Testing
@testable import LockScreen

private func store() -> UserDefaults { UserDefaults(suiteName: "palma-test-\(UUID().uuidString)")! }

// Settings
@Test func startsOffWithTheClassicClock() {
    let s = LockSettings.load(from: store())
    #expect(!s.isOn && s.clockStyle == .classic && s.clockColor == .white && s.clockSize == 1)
    #expect(s.showsClock && s.showsDate && s.showsCover && s.showsBackground && s.showsControls)
}
@Test func theChoiceStays() {
    let d = store(); var s = LockSettings(); s.isOn = true; s.clockStyle = .terminal; s.clockColor = .custom("#FFD19E"); s.clockSize = 1.2; s.showsDate = false; s.save(to: d)
    #expect(LockSettings.load(from: d) == s); #expect(LockSettings.load(from: d) == s)
}
@Test func sizeHasLimits() { let d = store(); var s = LockSettings(); s.clockSize = 9; s.save(to: d); #expect(LockSettings.load(from: d).clockSize == 1.3); s.clockSize = 0; s.save(to: d); #expect(LockSettings.load(from: d).clockSize == 0.7) }
@Test func oldOrBrokenSettingsStillOpen() {
    let d = store(); d.set(Data(#"{"isOn":true,"clockStyle":"gone"}"#.utf8), forKey: "lockScreen")
    let s = LockSettings.load(from: d); #expect(s.isOn && s.clockStyle == .classic && s.showsCover)
    d.set(Data("x".utf8), forKey: "lockScreen"); #expect(LockSettings.load(from: d) == LockSettings())
}
@Test func offersEveryStyle() { #expect(ClockStyle.allCases == [.classic, .rounded, .thin, .wide, .tall, .terminal, .italic, .stacked, .iphone, .condensed]) }

// What appears
private func on(_ change: (inout LockSettings) -> Void = { _ in }) -> LockSettings { var s = LockSettings(); s.isOn = true; change(&s); return s }
@Test func withMusicShowsEverything() { #expect(LockContent(on(), hasMusic: true, hasWallpaper: true) == LockContent(background: .cover, clock: true, date: true, cover: true, controls: true)) }
@Test func offShowsNothing() { #expect(LockContent(LockSettings(), hasMusic: true, hasWallpaper: true).isEmpty) }
@Test func withoutMusicOnlyTheClockOverTheWallpaper() { #expect(LockContent(on(), hasMusic: false, hasWallpaper: true) == LockContent(background: .wallpaper, clock: true, date: true, cover: false, controls: false)) }
@Test func neverTwoClocks() {
    #expect(LockContent(on(), hasMusic: false, hasWallpaper: false).isEmpty)
    let c = LockContent(on { $0.showsBackground = false }, hasMusic: true, hasWallpaper: false); #expect(c == LockContent(background: .none, clock: false, date: false, cover: true, controls: true))
    #expect(LockContent(on { $0.showsBackground = false }, hasMusic: true, hasWallpaper: true).background == .wallpaper)
}
@Test func eachPartCanBeTurnedOff() {
    let c = LockContent(on { $0.showsClock = false; $0.showsControls = false }, hasMusic: true, hasWallpaper: true); #expect(!c.clock && c.date && c.cover && !c.controls && c.background == .cover)
    #expect(LockContent(on { $0.showsClock = false; $0.showsDate = false }, hasMusic: false, hasWallpaper: true).isEmpty)
}

// Room for the password
@Test func opensRoomOnTouchAndComesBack() {
    var m = LockMachine(); #expect(m.phase == .hidden); m.locked(at: 10); #expect(m.phase == .full)
    m.tick(at: 11, idle: 0); #expect(m.phase == .full)
    m.tick(at: 11.3, idle: 0.1); #expect(m.phase == .password)
    m.tick(at: 15, idle: 3.8); #expect(m.phase == .password)
    m.tick(at: 16.5, idle: 5.1); #expect(m.phase == .full)
    m.unlocked(); #expect(m.phase == .hidden); m.tick(at: 17, idle: 0); #expect(m.phase == .hidden)
}
@Test func lockingTwiceKeepsTheFirstTime() { var m = LockMachine(); m.locked(at: 0); m.tick(at: 2, idle: 0); m.locked(at: 2.1); #expect(m.phase == .password) }

// Places
@Test func approvedPlaces() {
    let l = LockLayout(width: 1408, height: 881)
    #expect(abs(l.cover.width - 250) < 1 && abs(l.cover.minY - 317) < 1 && l.controls.width == 290 && l.controls.height == 84 && abs(l.controls.minY - l.cover.maxY - 14) < 0.01)
}
@Test(arguments: [(1024.0, 640.0), (1408, 881), (1512, 982), (1920, 1080), (3440, 1440)]) func nothingCollides(w: Double, h: Double) {
    let l = LockLayout(width: w, height: h)
    #expect(l.clockTop >= h * 0.05); #expect(l.cover.minY >= h * 0.35); #expect(l.cover.width == l.cover.height && l.cover.width >= 140 && l.cover.width <= 360)
    #expect(l.controls.maxY <= h * 0.8); #expect(abs(l.cover.midX - w / 2) < 0.01 && abs(l.controls.midX - w / 2) < 0.01 && abs(l.password.midX - w / 2) < 0.01)
    #expect(l.password.minY > l.controls.maxY - 70 && l.password.maxY >= h)
}

// Colors
@Test func clockIsReadableOverAnyCover() {
    for c in [RGB(1, 1, 1), RGB(0, 0, 0), RGB(1, 1, 0), RGB(1, 0, 0), RGB(0.2, 0.5, 1)] {
        let p = CoverPalette(pixels: Array(repeating: c, count: 64)); #expect(p.top.contrast(with: RGB(1, 1, 1)) >= 4.5, "\(c)"); #expect(p.top.contrast(with: p.tint) >= 4.5, "\(c)")
    }
}
@Test func keepsTheColorOfTheCover() { let p = CoverPalette(pixels: Array(repeating: RGB(0.9, 0.2, 0.1), count: 64)); for c in [p.top, p.middle, p.bottom] { #expect(c.r > c.g && c.r > c.b) } }
@Test func aCoverWithoutPixelsStillWorks() { #expect(CoverPalette(pixels: []).top.contrast(with: RGB(1, 1, 1)) >= 4.5) }
@Test func readsHex() { #expect(RGB(hex: "#FF0000") == RGB(1, 0, 0)); #expect(RGB(hex: "00ff00") == RGB(0, 1, 0)); #expect(RGB(hex: "#12") == nil) }
