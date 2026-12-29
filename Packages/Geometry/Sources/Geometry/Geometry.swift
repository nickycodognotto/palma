/// Screen measurements in points.
public struct ScreenInfo: Sendable, Equatable {
    public var width: Double
    public var height: Double
    /// `nil` when the screen has no real notch.
    public var notchWidth: Double?
    public var notchHeight: Double
    /// 0 when the menu bar is hidden.
    public var menuBarHeight: Double

    public init(width: Double, height: Double, notchWidth: Double?, notchHeight: Double, menuBarHeight: Double) {
        self.width = width
        self.height = height
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        self.menuBarHeight = menuBarHeight
    }
}

/// A frame touching the top of the screen. `x` is its left edge on the screen.
public struct NotchFrame: Sendable, Equatable {
    public var x: Double
    public var width: Double
    public var height: Double

    public init(x: Double, width: Double, height: Double) {
        self.x = x
        self.width = width
        self.height = height
    }
}

/// Size and place of the notch in each of its states, in points.
public enum NotchGeometry {
    private static let drawnWidth: Double = 150
    private static let fallbackHeight: Double = 28
    private static let activitySide: Double = 60
    private static let openWidth: Double = 710
    private static let openMargin: Double = 14

    /// The real notch, or a drawn one as tall as the menu bar.
    public static func closed(on screen: ScreenInfo) -> NotchFrame {
        if let notchWidth = screen.notchWidth {
            return centered(on: screen, width: notchWidth, height: screen.notchHeight)
        }
        let height = screen.menuBarHeight > 0 ? screen.menuBarHeight : fallbackHeight
        return centered(on: screen, width: drawnWidth, height: height)
    }

    /// The closed notch widened on both sides.
    public static func activity(on screen: ScreenInfo) -> NotchFrame {
        let base = closed(on: screen)
        return centered(on: screen, width: base.width + 2 * activitySide, height: base.height)
    }

    /// The open panel, narrowed if needed to keep a margin on each side.
    public static func open(on screen: ScreenInfo, contentHeight: Double) -> NotchFrame {
        let width = min(openWidth, screen.width - 2 * openMargin)
        return centered(on: screen, width: width, height: contentHeight)
    }

    private static func centered(on screen: ScreenInfo, width: Double, height: Double) -> NotchFrame {
        NotchFrame(x: (screen.width - width) / 2, width: width, height: height)
    }
}
