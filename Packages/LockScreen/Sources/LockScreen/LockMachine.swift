/// Decides when to make room for the password. Times in seconds.
public struct LockMachine: Sendable {
    public enum Phase: Sendable { case hidden, full, password }

    /// Right after locking, the person may still be touching the keyboard or the mouse.
    private static let lockingTime = 1.2
    private static let touchIdle = 0.3
    private static let restIdle = 5.0

    public private(set) var phase = Phase.hidden
    private var lockedAt = 0.0

    public init() {}

    /// Locking again changes nothing.
    public mutating func locked(at time: Double) {
        guard phase == .hidden else { return }
        phase = .full
        lockedAt = time
    }

    public mutating func unlocked() {
        phase = .hidden
    }

    /// `idle` is the time since the last touch on the keyboard, mouse or trackpad.
    public mutating func tick(at time: Double, idle: Double) {
        switch phase {
        case .hidden:
            break
        case .full:
            if idle < Self.touchIdle && time - lockedAt >= Self.lockingTime { phase = .password }
        case .password:
            if idle > Self.restIdle { phase = .full }
        }
    }
}
