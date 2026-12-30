/// What the notch is showing.
public enum NotchMode: Sendable {
    case rest, activity, capsLock, volume, notice, drop, open
}

/// Something that happened and may change what the notch shows.
public enum NotchEvent: Sendable {
    case pointerEntered, pointerExited, dragBegan, dragEnded, open, noticeShown, noticeEnded, volumeChanged, escape
    case capsLock(Bool), activity(Bool), typing(Bool), selectTab(String)
}

/// Decides when the notch opens, closes and shows each thing.
///
/// It has no timers: every call receives the current time in seconds.
public struct NotchMachine: Sendable {
    private static let openDelay = 0.14
    private static let closeDelay = 0.7
    private static let volumeDuration = 1.7

    /// The tab the panel reopens on. Only `selectTab` changes it.
    public private(set) var tab: String

    /// True while the panel is open, even with a notice over it.
    public private(set) var isOpen = false
    private var openDeadline: Double?
    private var closeDeadline: Double?
    private var volumeDeadline: Double?
    private var isPointerInside = false
    private var isTyping = false
    private var isDragging = false
    private var hasNotice = false
    private var isCapsLockOn = false
    private var hasActivity = false

    public init(tab: String) {
        self.tab = tab
    }

    public var mode: NotchMode {
        if isDragging { return .drop }
        if hasNotice { return .notice }
        if volumeDeadline != nil { return .volume }
        if isOpen { return .open }
        if isCapsLockOn { return .capsLock }
        if hasActivity { return .activity }
        return .rest
    }

    public mutating func handle(_ event: NotchEvent, at time: Double) {
        // Anything already due happens before the new event.
        tick(at: time)

        switch event {
        case .pointerEntered:
            isPointerInside = true
            closeDeadline = nil
            if !isOpen && !hasNotice && !isDragging {
                openDeadline = time + Self.openDelay
            }
        case .pointerExited:
            isPointerInside = false
            openDeadline = nil
            scheduleClosing(at: time)
        case .typing(let typing):
            isTyping = typing
            if typing {
                closeDeadline = nil
            } else if !isPointerInside {
                scheduleClosing(at: time)
            }
        case .open:
            // Asked for, so it does not wait, and a notice in front does not forget it.
            openDeadline = nil
            closeDeadline = nil
            if !isDragging { isOpen = true }
        case .escape:
            close()
        case .dragBegan:
            isDragging = true
            close()
        case .dragEnded:
            isDragging = false
        case .noticeShown:
            hasNotice = true
            openDeadline = nil
        case .noticeEnded:
            hasNotice = false
            if !isPointerInside && !isTyping {
                close()
            }
        case .volumeChanged:
            volumeDeadline = time + Self.volumeDuration
            close()
        case .capsLock(let isOn):
            isCapsLockOn = isOn
        case .activity(let isActive):
            hasActivity = isActive
        case .selectTab(let newTab):
            tab = newTab
        }
    }

    public mutating func tick(at time: Double) {
        if let deadline = openDeadline, time >= deadline {
            openDeadline = nil
            isOpen = true
        }
        if let deadline = closeDeadline, time >= deadline {
            close()
        }
        if let deadline = volumeDeadline, time >= deadline {
            volumeDeadline = nil
        }
    }

    private mutating func scheduleClosing(at time: Double) {
        if isOpen && !isTyping {
            closeDeadline = time + Self.closeDelay
        }
    }

    private mutating func close() {
        isOpen = false
        // The text field goes away with the panel, so it cannot still hold it open.
        isTyping = false
        openDeadline = nil
        closeDeadline = nil
    }
}
