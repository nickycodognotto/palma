import AppKit
import SwiftUI

/// A window of the lock screen. Never takes the keyboard, which belongs to the password.
final class LockPanel: NSPanel {
    init(frame: NSRect, takesClicks: Bool, content: some View) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = !takesClicks
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        let view = NotchHostingView(rootView: content)
        view.sizingOptions = []
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
