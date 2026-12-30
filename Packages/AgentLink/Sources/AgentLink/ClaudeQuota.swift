import Foundation

/// How much of the Claude plan was used, as Claude Code tells its status line.
public struct ClaudeQuota: Equatable, Codable, Sendable {
    public struct Window: Equatable, Codable, Sendable {
        public var percent: Double
        public var resetsAt: Date?

        public init(percent: Double, resetsAt: Date?) {
            self.percent = percent
            self.resetsAt = resetsAt
        }
    }

    public var fiveHour: Window?
    public var weekly: Window?

    public init(fiveHour: Window?, weekly: Window?) {
        self.fiveHour = fiveHour
        self.weekly = weekly
    }

    /// Reads only `rate_limits`. Nil when it has neither of the two windows.
    public static func parse(statusLine: Data) -> ClaudeQuota? {
        guard let root = try? JSONSerialization.jsonObject(with: statusLine) as? [String: Any],
              let limits = root["rate_limits"] as? [String: Any]
        else { return nil }

        func window(_ key: String) -> Window? {
            guard let object = limits[key] as? [String: Any],
                  let percent = object["used_percentage"] as? Double
            else { return nil }
            let resetsAt = (object["resets_at"] as? Double).map { Date(timeIntervalSince1970: $0) }
            return Window(percent: percent, resetsAt: resetsAt)
        }

        let quota = ClaudeQuota(fiveHour: window("five_hour"), weekly: window("seven_day"))
        return quota.fiveHour == nil && quota.weekly == nil ? nil : quota
    }

    public static func resetLabel(_ date: Date, now: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        if calendar.isDate(date, inSameDayAs: now) { return "zera às \(time)" }
        // Written here so that they do not follow the language of the Mac. Sunday is 1.
        let days = ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"]
        return "zera \(days[((parts.weekday ?? 1) - 1) % days.count]), \(time)"
    }
}
