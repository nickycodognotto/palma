/// Shows one notice at a time, in order of arrival.
///
/// It has no clock of its own: every change receives the current time in seconds.
public struct NoticeQueue: Sendable {
    private static let lifetime = 5.2
    private static let lingerAfterHover = 1.8

    public private(set) var current: Notice?
    /// Sources whose notices are dropped, both new ones and those still in line.
    public var muted: Set<String> = []

    private var waiting: [Notice] = []
    /// When the current notice leaves, unless it waits for an answer or the pointer is over it.
    private var deadline = 0.0
    private var isHovering = false
    private var isPaused = false

    public init() {}

    /// When the current notice leaves by itself. Nil when nothing is due.
    public var nextDeadline: Double? {
        guard let current, !current.waitsForAnswer, !isHovering else { return nil }
        return deadline
    }

    /// True while the notice is shown or waiting in line.
    public func contains(id: String) -> Bool {
        current?.id == id || waiting.contains { $0.id == id }
    }

    /// Takes a notice off the screen or out of the line.
    public mutating func dismiss(id: String, at time: Double) {
        tick(at: time)
        waiting.removeAll { $0.id == id }
        if current?.id == id { dismiss(at: time) }
    }

    public mutating func push(_ notice: Notice, at time: Double) {
        tick(at: time)
        guard !muted.contains(notice.source) else { return }

        if let shown = current, Self.sameGroup(shown, notice) {
            current = Self.merged(notice, over: shown)
            deadline = time + Self.lifetime
        } else if let index = waiting.firstIndex(where: { Self.sameGroup($0, notice) }) {
            waiting[index] = Self.merged(notice, over: waiting[index])
        } else {
            waiting.append(notice)
            showNext(at: time)
        }
    }

    public mutating func tick(at time: Double) {
        guard let shown = current, !shown.waitsForAnswer, !isHovering, time >= deadline else { return }
        current = nil
        showNext(at: time)
    }

    public mutating func dismiss(at time: Double) {
        current = nil
        showNext(at: time)
    }

    public mutating func setHovering(_ hovering: Bool, at time: Double) {
        guard hovering != isHovering else { return }
        tick(at: time)
        isHovering = hovering
        if !hovering { deadline = time + Self.lingerAfterHover }
    }

    public mutating func setPaused(_ paused: Bool, at time: Double) {
        tick(at: time)
        isPaused = paused
        showNext(at: time)
    }

    private mutating func showNext(at time: Double) {
        waiting.removeAll { muted.contains($0.source) }
        guard current == nil, !isPaused, !waiting.isEmpty else { return }
        current = waiting.removeFirst()
        deadline = time + Self.lifetime
    }

    private static func sameGroup(_ a: Notice, _ b: Notice) -> Bool {
        a.group != nil && a.group == b.group
    }

    private static func merged(_ new: Notice, over old: Notice) -> Notice {
        var result = new
        result.count = old.count + 1
        return result
    }
}
