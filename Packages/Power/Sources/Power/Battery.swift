/// A snapshot of the battery and power settings.
public struct Battery: Equatable, Sendable {
    public enum Tint: Sendable {
        case normal, green, yellow, red
    }

    /// Something that changed between two snapshots and is worth announcing.
    public enum News: Equatable, Sendable {
        case plugged(minutesToFull: Int?)
        case unplugged
        case low
        case lowPower(Bool)
    }

    private static let lowPercent = 20

    public var percent: Int
    public var isPlugged: Bool
    public var isLowPower: Bool
    public var minutesToFull: Int?

    public init(percent: Int, isPlugged: Bool, isLowPower: Bool, minutesToFull: Int?) {
        self.percent = percent
        self.isPlugged = isPlugged
        self.isLowPower = isLowPower
        self.minutesToFull = minutesToFull
    }

    public var tint: Tint {
        if isPlugged { return .green }
        if percent <= Self.lowPercent { return .red }
        if isLowPower { return .yellow }
        return .normal
    }

    /// Changes from `old` to `new`, in the order: plug, low, low power.
    public static func news(from old: Battery, to new: Battery) -> [News] {
        var news: [News] = []
        if old.isPlugged != new.isPlugged {
            news.append(new.isPlugged ? .plugged(minutesToFull: new.minutesToFull) : .unplugged)
        }
        if !new.isPlugged, old.percent > lowPercent, new.percent <= lowPercent {
            news.append(.low)
        }
        if old.isLowPower != new.isLowPower {
            news.append(.lowPower(new.isLowPower))
        }
        return news
    }
}
