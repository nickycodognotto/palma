import CoreGraphics

/// Where each part goes, in points from the top left of the screen.
public struct LockLayout: Equatable, Sendable {
    public let clockTop: CGFloat
    public let cover: CGRect
    public let controls: CGRect
    /// The gap that opens for the password. Goes past the bottom edge on purpose.
    public let password: CGRect

    public init(width: CGFloat, height: CGFloat) {
        func centered(top: CGFloat, _ itemWidth: CGFloat, _ itemHeight: CGFloat) -> CGRect {
            CGRect(x: (width - itemWidth) / 2, y: top, width: itemWidth, height: itemHeight)
        }
        let gap: CGFloat = 14
        let controlsHeight: CGFloat = 84
        let coverTop = height * 0.36
        // What is left for the cover when the controls end at 80% of the height.
        let room = height * 0.8 - controlsHeight - gap - coverTop
        let side = max(0, min(height * 0.284, 360, room))

        clockTop = height * 0.07
        cover = centered(top: coverTop, side, side)
        controls = centered(top: coverTop + side + gap, 290, controlsHeight)
        password = centered(top: height - 190, 420, 230)
    }
}
