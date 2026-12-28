import SwiftUI
import Testing
@testable import NotchUI

private let rect = CGRect(x: 100, y: 0, width: 200, height: 80)
private let path = NotchShape(topRadius: 12, bottomRadius: 26).path(in: rect)

@Test func topCurvesReachOutside() {
    let b = path.boundingRect
    #expect(abs(b.minX - 88) < 0.5 && abs(b.maxX - 312) < 0.5 && abs(b.minY) < 0.5 && abs(b.maxY - 80) < 0.5)
    #expect(path.contains(CGPoint(x: 98, y: 0.5))); #expect(!path.contains(CGPoint(x: 90, y: 10)))
}
@Test func bottomCornersAreRound() {
    #expect(path.contains(CGPoint(x: 200, y: 79))); #expect(!path.contains(CGPoint(x: 102, y: 78))); #expect(!path.contains(CGPoint(x: 298, y: 78)))
}
@Test func radiusFitsSmallShape() {
    let p = NotchShape(topRadius: 40, bottomRadius: 90).path(in: CGRect(x: 0, y: 0, width: 150, height: 28))
    #expect(p.contains(CGPoint(x: 75, y: 14))); #expect(p.boundingRect.height <= 28.5)
}
@Test func radiiAnimate() {
    var s = NotchShape(topRadius: 6, bottomRadius: 10); s.animatableData = AnimatablePair(12, 26)
    #expect(s.topRadius == 12 && s.bottomRadius == 26)
}
@Test func approvedSprings() {
    #expect(Motion.open == Spring(response: 0.25, damping: 1)); #expect(Motion.close == Spring(response: 0.20, damping: 1))
    #expect(Motion.notice == Spring(response: 0.58, damping: 0.68)); #expect(Motion.tab == Spring(response: 0.42, damping: 1))
}
@Test func reducedMotionHasNoAnimation() {
    #expect(Motion.notice.animation(reduceMotion: true) == nil)
    #expect(Motion.notice.animation(reduceMotion: false) == .spring(response: 0.58, dampingFraction: 0.68))
}
