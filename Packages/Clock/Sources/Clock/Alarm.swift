import Foundation

/// A time of day. Out of range values are clamped.
public struct Alarm: Equatable, Codable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    /// The first time the alarm rings strictly after `date`.
    public func next(after date: Date, calendar: Calendar) -> Date {
        let time = DateComponents(hour: hour, minute: minute, second: 0)
        // `.nextTime` rings right after the gap when daylight saving skips the hour.
        // The fallback is unreachable for in-range values.
        return calendar.nextDate(after: date, matching: time, matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(86_400)
    }
}
