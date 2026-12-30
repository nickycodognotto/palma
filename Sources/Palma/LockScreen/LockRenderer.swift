import SwiftUI
import LockScreen

/// Draws the lock screen into PNG files, without locking the Mac or opening windows.
@MainActor
enum LockRenderer {
    static func render(into folder: URL) throws {
        var on = LockPicture(track: .example)
        on.settings.isOn = true
        var password = on
        password.phase = .password
        var off = on
        off.settings.isOn = false

        for (name, picture) in [("full", on), ("password", password), ("off", off)] {
            let view = LockComposition(picture: picture, size: CGSize(width: 1408, height: 881))
            try Renderer.write(view, named: name, into: folder)
        }
    }
}
