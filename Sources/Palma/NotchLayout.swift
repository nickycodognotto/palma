import Geometry
import NotchState
import Notices

/// Size and corners of the notch in each mode.
@MainActor
enum NotchLayout {
    static let headerSpacing = 8.0
    static let padding = 14.0

    static func frame(for mode: NotchMode, on screen: ScreenInfo, tab: NotchTab,
                      notice: Notice?) -> NotchFrame {
        let closed = NotchGeometry.closed(on: screen)
        switch mode {
        case .rest:
            return closed
        case .activity:
            return NotchGeometry.activity(on: screen)
        case .capsLock:
            return centered(on: screen, width: closed.width + 150, height: closed.height)
        case .volume:
            return centered(on: screen, width: closed.width + 176, height: closed.height)
        case .notice:
            return centered(on: screen, width: max(360, closed.width + 120), height: closed.height + NoticeLayout.height(of: notice))
        case .drop:
            return centered(on: screen, width: max(270, closed.width + 60), height: closed.height + 50)
        case .open:
            let height = closed.height + headerSpacing + Double(tab.contentHeight) + padding
            return NotchGeometry.open(on: screen, contentHeight: height)
        }
    }

    static func radii(for mode: NotchMode) -> (top: Double, bottom: Double) {
        switch mode {
        case .rest, .activity, .capsLock, .volume: (6, 10)
        case .notice, .drop: (12, 22)
        case .open: (12, 26)
        }
    }

    private static func centered(on screen: ScreenInfo, width: Double, height: Double) -> NotchFrame {
        NotchFrame(x: (screen.width - width) / 2, width: width, height: height)
    }
}
