import Foundation

/// A timer defined by the date it ends, so it needs no ticking and survives restarts.
public struct Countdown: Equatable, Codable, Sendable {
    private var end: Date
    private var pausedAt: Date?

    public init(seconds: Double, startedAt: Date) {
        end = startedAt.addingTimeInterval(seconds)
    }

    public var isPaused: Bool { pausedAt != nil }

    public func remaining(at date: Date) -> Double {
        max(0, end.timeIntervalSince(pausedAt ?? date))
    }

    public func isDone(at date: Date) -> Bool {
        remaining(at: date) == 0
    }

    public mutating func pause(at date: Date) {
        guard pausedAt == nil else { return }
        // A finished timer cannot hold negative time.
        pausedAt = min(date, end)
    }

    public mutating func resume(at date: Date) {
        guard let pausedAt else { return }
        end = date.addingTimeInterval(end.timeIntervalSince(pausedAt))
        self.pausedAt = nil
    }

    public mutating func add(_ seconds: Double) {
        end.addTimeInterval(seconds)
    }

    /// `m:ss`, or `h:mm:ss` from one hour on, rounding seconds up.
    public static func label(_ seconds: Double) -> String {
        // The millisecond of slack keeps date arithmetic noise from adding a whole second.
        let total = Int(max(0, (seconds - 0.001).rounded(.up)))
        let (h, m, s) = (total / 3600, total / 60 % 60, total % 60)
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%d:%02d", m, s)
    }
}
