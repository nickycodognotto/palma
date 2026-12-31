import SwiftUI
import LockScreen

/// Draws the lock screen into PNG files, without locking the Mac or opening windows.
@MainActor
enum LockRenderer {
    static func render(into folder: URL) throws {
        var on = LockPicture(track: .example, battery: .example)
        on.settings.isOn = true
        var password = on
        password.phase = .password
        var off = on
        off.settings.isOn = false

        var blurred = on
        blurred.settings.backgroundStyle = .blurred
        blurred.settings.controlsStyle = .glass
        blurred.settings.clockGlass = true
        var enlarged = blurred
        enlarged.settings.backgroundStyle = .enlarged
        enlarged.settings.controlsStyle = .clear
        enlarged.settings.clockStyle = .iphone
        var condensed = enlarged
        condensed.settings.controlsStyle = .glass
        condensed.settings.clockStyle = .condensed
        condensed.settings.clockHeight = 1.4

        for (name, picture) in [("full", on), ("password", password), ("off", off),
                                ("blurred", blurred), ("enlarged", enlarged), ("condensed", condensed)] {
            let view = LockComposition(picture: picture, size: CGSize(width: 1408, height: 881))
            try Renderer.write(view, named: name, into: folder)
        }
    }
}
