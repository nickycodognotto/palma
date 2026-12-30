import AppKit
import SwiftUI
import Geometry
import NotchState
import NotchUI
import Notices

/// The notch of one screen: its state machine and what the view draws.
@MainActor
final class NotchModel: ObservableObject {
    @Published private(set) var mode: NotchMode = .rest
    @Published var screen: ScreenInfo
    /// The last notice shown, which gives the notice mode its height.
    @Published private(set) var notice: Notice?
    private var machine: NotchMachine
    /// The tabs with text in a field.
    private var typingTabs: Set<NotchTab> = []
    /// The shape changed: another mode, or a notice of another size.
    var onModeChange: () -> Void = {}
    var onTypingChange: () -> Void = {}

    /// True also while a notice covers the open panel.
    var isOpen: Bool { machine.isOpen }
    var isTyping: Bool { !typingTabs.isEmpty }

    init(screen: ScreenInfo, tab: NotchTab) {
        self.screen = screen
        machine = NotchMachine(tab: tab.rawValue)
    }

    func send(_ event: NotchEvent) {
        machine.handle(event, at: now)
        apply()
        // The machine has no timers. Look again only when something may be due.
        switch event {
        case .pointerEntered: tick(after: 0.14)
        case .pointerExited, .typing(false): tick(after: 0.7)
        case .volumeChanged: tick(after: 1.7)
        default: break
        }
    }

    /// Opens without the hover delay: a click, VoiceOver or the button of a notice.
    func openNow() {
        machine.handle(.pointerEntered, at: now)
        machine.handle(.open, at: now)
        apply()
    }

    func show(_ new: Notice) {
        if mode == .notice {
            // As between modes, only a notch that grows bounces.
            let grows = NoticeLayout.height(of: new) >= NoticeLayout.height(of: notice)
            animate(grows ? Motion.notice : Motion.close) { notice = new }
            onModeChange()
        } else {
            notice = new
        }
        send(.noticeShown)
    }

    /// A tab has text in a field, or stopped having it. Only an open notch can start.
    func setTyping(_ typing: Bool, in tab: NotchTab) {
        let wasTyping = isTyping
        if !typing {
            typingTabs.remove(tab)
        } else if mode == .open {
            typingTabs.insert(tab)
        }
        guard isTyping != wasTyping else { return }
        send(.typing(isTyping))
        onTypingChange()
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    private func tick(after delay: Double) {
        // A little late, so the deadline has certainly passed. A stale tick does nothing.
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.01) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.machine.tick(at: self.now)
                self.apply()
            }
        }
    }

    private func width(of mode: NotchMode) -> Double {
        // Every tab is as wide as the others.
        NotchLayout.frame(for: mode, on: screen, tab: .home, notice: notice).width
    }

    private func apply() {
        let new = machine.mode
        guard new != mode else { return }
        let spring = switch new {
        case .open: Motion.open
        case .rest, .activity, .volume: Motion.close
        // Only a notch that grows bounces. Shrinking past the final size would cut the content.
        case .capsLock, .notice, .drop: width(of: new) >= width(of: mode) ? Motion.notice : Motion.close
        }
        animate(spring) { mode = new }
        // The fields go away with the panel.
        let stoppedTyping = new != .open && isTyping
        if stoppedTyping { typingTabs = [] }
        onModeChange()
        if stoppedTyping { onTypingChange() }
    }

    private func animate(_ spring: NotchUI.Spring, _ change: () -> Void) {
        withAnimation(spring.animation(reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)) {
            change()
        }
    }
}
