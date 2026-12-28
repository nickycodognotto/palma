import Testing
@testable import Geometry

private let neo = ScreenInfo(width: 1408, height: 881, notchWidth: nil, notchHeight: 0, menuBarHeight: 0)
private let plain = ScreenInfo(width: 1440, height: 900, notchWidth: nil, notchHeight: 0, menuBarHeight: 25)
private let pro = ScreenInfo(width: 1512, height: 982, notchWidth: 190, notchHeight: 32, menuBarHeight: 32)

@Test func realNotchKeepsItsSize() { #expect(NotchGeometry.closed(on: pro) == NotchFrame(x: 661, width: 190, height: 32)) }
@Test func realNotchStaysWithHiddenMenu() {
    var s = pro; s.menuBarHeight = 0
    #expect(NotchGeometry.closed(on: s).height == 32)
}
@Test func drawnNotchFollowsMenuBar() { #expect(NotchGeometry.closed(on: plain) == NotchFrame(x: 645, width: 150, height: 25)) }
@Test func hiddenMenuNeverMakesItVanish() { #expect(NotchGeometry.closed(on: neo) == NotchFrame(x: 629, width: 150, height: 28)) }
@Test func activityGrowsEqually() {
    #expect(NotchGeometry.activity(on: neo) == NotchFrame(x: 569, width: 270, height: 28))
    #expect(NotchGeometry.activity(on: pro).width == 310)
}
@Test func openIsCentered() { #expect(NotchGeometry.open(on: plain, contentHeight: 158) == NotchFrame(x: 365, width: 710, height: 158)) }
@Test func openFitsNarrowScreen() {
    let s = ScreenInfo(width: 640, height: 480, notchWidth: nil, notchHeight: 0, menuBarHeight: 25)
    #expect(NotchGeometry.open(on: s, contentHeight: 158) == NotchFrame(x: 14, width: 612, height: 158))
}
