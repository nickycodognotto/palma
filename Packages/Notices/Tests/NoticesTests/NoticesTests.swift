import Testing
@testable import Notices

private func n(_ id: String, source: String = "claude", waits: Bool = false, group: String? = nil) -> Notice {
    Notice(id: id, source: source, title: id, detail: "", actions: [], waitsForAnswer: waits, group: group)
}
@Test func leavesByItself() {
    var q = NoticeQueue(); q.push(n("a"), at: 0); #expect(q.current?.id == "a")
    q.tick(at: 5.1); #expect(q.current != nil); q.tick(at: 5.3); #expect(q.current == nil)
}
@Test func questionWaits() { var q = NoticeQueue(); q.push(n("a", waits: true), at: 0); q.tick(at: 9999); #expect(q.current?.id == "a") }
@Test func keepsArrivalOrder() {
    var q = NoticeQueue(); q.push(n("a"), at: 0); q.push(n("b"), at: 1); q.push(n("c"), at: 2); #expect(q.current?.id == "a")
    q.dismiss(at: 3); #expect(q.current?.id == "b"); q.tick(at: 8.1); #expect(q.current?.id == "b"); q.tick(at: 8.3); #expect(q.current?.id == "c")
}
@Test func pointerHolds() {
    var q = NoticeQueue(); q.push(n("a"), at: 0); q.setHovering(true, at: 4); q.tick(at: 60); #expect(q.current != nil)
    q.setHovering(false, at: 60); q.tick(at: 61.7); #expect(q.current != nil); q.tick(at: 61.9); #expect(q.current == nil)
}
@Test func sameGroupBecomesOne() {
    var q = NoticeQueue(); q.push(n("p1", group: "print"), at: 0); q.push(n("p2", group: "print"), at: 4)
    #expect(q.current?.id == "p2"); #expect(q.current?.count == 2)
    q.tick(at: 6); #expect(q.current != nil); q.tick(at: 9.3); #expect(q.current == nil)
}
@Test func groupInLineAlsoJoins() {
    var q = NoticeQueue(); q.push(n("a"), at: 0); q.push(n("p1", group: "print"), at: 1); q.push(n("p2", group: "print"), at: 2); q.dismiss(at: 3)
    #expect(q.current?.count == 2); q.dismiss(at: 4); #expect(q.current == nil)
}
@Test func mutedSourceNeverShows() {
    var q = NoticeQueue(); q.muted = ["codex"]; q.push(n("a", source: "codex"), at: 0); #expect(q.current == nil)
}
@Test func dismissByIdAlsoLeavesTheLine() {
    var q = NoticeQueue(); q.push(n("a"), at: 0); q.push(n("b"), at: 0); q.push(n("c"), at: 0)
    q.dismiss(id: "b", at: 1); #expect(q.current?.id == "a"); #expect(!q.contains(id: "b")); #expect(q.nextDeadline != nil)
    q.dismiss(id: "a", at: 1); #expect(q.current?.id == "c")
}
@Test func pausedHoldsNewOnes() {
    var q = NoticeQueue(); q.setPaused(true, at: 0); q.push(n("a"), at: 1); #expect(q.current == nil)
    q.setPaused(false, at: 100); #expect(q.current?.id == "a"); q.tick(at: 105); #expect(q.current != nil)
}
