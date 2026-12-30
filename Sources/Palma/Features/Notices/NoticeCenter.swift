import Foundation
import Notices
import Preferences

/// The notices of the app: who is on screen, what its buttons do and when it leaves.
@MainActor
final class NoticeCenter: ObservableObject {
    @Published private(set) var current: Notice?
    /// A notice came to the screen, or the one there changed.
    var onShown: () -> Void = {}
    /// No notice is left on screen.
    var onEnded: () -> Void = {}

    private let preferences: Preferences
    private let uptime: () -> Double
    private var queue = NoticeQueue()
    private var handlers: [String: (Int) -> Void] = [:]
    private var pending: DispatchWorkItem?

    init(preferences: Preferences, uptime: @escaping () -> Double) {
        self.preferences = preferences
        self.uptime = uptime
        queue.muted = mutedSources
    }

    func post(_ notice: Notice, onAction: @escaping (Int) -> Void = { _ in }) {
        var notice = notice
        // Unknown programs share one source, so the settings reach them too.
        notice.source = NoticeSource(notice.source).rawValue
        guard !queue.muted.contains(notice.source) else { return }
        handlers[notice.id] = onAction
        queue.push(notice, at: uptime())
        sync()
    }

    /// A button of the current notice. The notice leaves before its action runs.
    func act(_ index: Int) {
        guard let id = current?.id else { return }
        let handler = handlers[id]
        dismiss()
        handler?(index)
    }

    func dismiss() {
        queue.dismiss(at: uptime())
        sync()
    }

    /// Also works for a notice still in line, which then never shows.
    func dismiss(id: String) {
        queue.dismiss(id: id, at: uptime())
        sync()
    }

    /// On screen or still in line.
    func contains(id: String) -> Bool {
        queue.contains(id: id)
    }

    func setHovering(_ hovering: Bool) {
        queue.setHovering(hovering, at: uptime())
        sync()
    }

    /// While paused, no new notice comes to the screen.
    func setPaused(_ paused: Bool) {
        queue.setPaused(paused, at: uptime())
        sync()
    }

    func tick() {
        queue.tick(at: uptime())
        sync()
    }

    func preferencesChanged() {
        queue.muted = mutedSources
        if let source = queue.current?.source, queue.muted.contains(source) {
            queue.dismiss(at: uptime())
        }
        sync()
    }

    private var mutedSources: Set<String> {
        Set(NoticeSource.allCases.filter { source in
            source.feature.map { !preferences.isOn($0) } ?? false
        }.map(\.rawValue))
    }

    /// Publishes what the queue shows now. The callbacks may call back in, so they come last.
    private func sync() {
        handlers = handlers.filter { queue.contains(id: $0.key) }
        schedule()
        let new = queue.current
        guard new != current else { return }
        current = new
        if new != nil { onShown() } else { onEnded() }
    }

    /// One wait for a notice that leaves by itself, and none without it.
    private func schedule() {
        pending?.cancel()
        pending = nil
        guard let deadline = queue.nextDeadline else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.tick() }
        }
        pending = work
        // A little late, so the deadline has certainly passed.
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, deadline - uptime()) + 0.01, execute: work)
    }
}
