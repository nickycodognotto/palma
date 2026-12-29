import AppKit
import Geometry

extension ScreenInfo {
    init(_ screen: NSScreen) {
        var notchWidth: Double?
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notchWidth = Double(screen.frame.width - left.width - right.width)
        }
        self.init(width: Double(screen.frame.width),
                  height: Double(screen.frame.height),
                  notchWidth: notchWidth,
                  notchHeight: Double(screen.safeAreaInsets.top),
                  // Zero when the menu bar hides itself.
                  menuBarHeight: Double(max(0, screen.frame.maxY - screen.visibleFrame.maxY)))
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}
