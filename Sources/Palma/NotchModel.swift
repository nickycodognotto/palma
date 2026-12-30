import AppKit
import SwiftUI
import Geometry
import NotchState
import NotchUI

/// The notch of one screen: its state machine and what the view draws.
@MainActor
final class NotchModel: ObservableObject {
    @Published private(set) var mode: NotchMode = .rest
    @Published var screen: ScreenInfo
    private var machine: NotchMachine
    var onModeChange: () -> Void = {}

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

    /// Opens without the hover delay: a click or VoiceOver.
    func openNow() {
        machine.handle(.pointerEntered, at: now)
        machine.tick(at: now + 0.15)
        apply()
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
        NotchLayout.frame(for: mode, on: screen, tab: .home).width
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
        withAnimation(spring.animation(reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)) {
            mode = new
        }
        onModeChange()
    }
}
