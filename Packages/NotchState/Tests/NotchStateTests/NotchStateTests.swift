import Testing
@testable import NotchState

private func machine() -> NotchMachine { NotchMachine(tab: "home") }

@Test func opensAfterShortDelay() {
    var m = machine(); m.handle(.pointerEntered, at: 0)
    m.tick(at: 0.10); #expect(m.mode == .rest)
    m.tick(at: 0.15); #expect(m.mode == .open)
}
@Test func quickPassDoesNotOpen() {
    var m = machine(); m.handle(.pointerEntered, at: 0); m.handle(.pointerExited, at: 0.1); m.tick(at: 2)
    #expect(m.mode == .rest)
}
private func opened() -> NotchMachine { var m = machine(); m.handle(.pointerEntered, at: 0); m.tick(at: 0.2); return m }
@Test func closesAfterDelay() {
    var m = opened(); m.handle(.pointerExited, at: 1)
    m.tick(at: 1.6); #expect(m.mode == .open)
    m.tick(at: 1.75); #expect(m.mode == .rest)
}
@Test func comingBackKeepsItOpen() {
    var m = opened(); m.handle(.pointerExited, at: 1); m.handle(.pointerEntered, at: 1.5); m.tick(at: 5)
    #expect(m.mode == .open)
}
@Test func typingKeepsItOpen() {
    var m = opened(); m.handle(.typing(true), at: 0.5); m.handle(.pointerExited, at: 1); m.tick(at: 9)
    #expect(m.mode == .open)
    m.handle(.typing(false), at: 10); m.tick(at: 10.8); #expect(m.mode == .rest)
}
@Test func escapeCloses() { var m = opened(); m.handle(.escape, at: 1); #expect(m.mode == .rest) }
@Test func remembersTheTab() {
    var m = opened(); m.handle(.selectTab("terminal"), at: 0.5); m.handle(.escape, at: 1)
    m.handle(.noticeShown, at: 2); m.handle(.noticeEnded, at: 3); m.handle(.dragBegan, at: 4); m.handle(.dragEnded, at: 5)
    #expect(m.tab == "terminal")
}
@Test func noticeComesOverAndGivesBack() {
    var m = opened(); m.handle(.noticeShown, at: 1); #expect(m.mode == .notice)
    m.handle(.noticeEnded, at: 2); #expect(m.mode == .open)
}
@Test func noticeEndsClosedWhenPointerLeft() {
    var m = opened(); m.handle(.noticeShown, at: 1); m.handle(.pointerExited, at: 1.2); m.handle(.noticeEnded, at: 5); m.tick(at: 5)
    #expect(m.mode == .rest)
}
@Test func pointerOnNoticeDoesNotOpenPanel() {
    var m = machine(); m.handle(.noticeShown, at: 0); m.handle(.pointerEntered, at: 0.1); m.tick(at: 1); m.handle(.noticeEnded, at: 2); m.tick(at: 3)
    #expect(m.mode == .rest)
}
@Test func openAskedUnderANoticeAppearsAfterIt() {
    var m = machine(); m.handle(.noticeShown, at: 0); m.handle(.pointerEntered, at: 0); m.handle(.open, at: 0)
    #expect(m.mode == .notice); #expect(m.isOpen)
    m.handle(.noticeEnded, at: 1); #expect(m.mode == .open)
}
@Test func priorities() {
    var m = machine()
    m.handle(.activity(true), at: 0); #expect(m.mode == .activity)
    m.handle(.capsLock(true), at: 0); #expect(m.mode == .capsLock)
    m.handle(.volumeChanged, at: 0); #expect(m.mode == .volume)
    m.handle(.noticeShown, at: 0); #expect(m.mode == .notice)
    m.handle(.dragBegan, at: 0); #expect(m.mode == .drop)
    m.handle(.dragEnded, at: 1); m.handle(.noticeEnded, at: 1); #expect(m.mode == .volume)
    m.tick(at: 1.8); #expect(m.mode == .capsLock)
    m.handle(.capsLock(false), at: 2); #expect(m.mode == .activity)
    m.handle(.activity(false), at: 2); #expect(m.mode == .rest)
}
@Test func volumeRestartsItsTime() {
    var m = machine(); m.handle(.volumeChanged, at: 0); m.handle(.volumeChanged, at: 1)
    m.tick(at: 2.5); #expect(m.mode == .volume)
    m.tick(at: 2.8); #expect(m.mode == .rest)
}
