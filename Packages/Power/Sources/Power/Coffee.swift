/// Keeps the Mac awake through `/usr/bin/caffeinate`.
public enum Coffee {
    public enum Choice: String, CaseIterable, Sendable {
        case m15, m30, h1, h2, h5, noLimit, untilAgentsFinish

        /// Time limit, or `nil` when the choice has none.
        public var seconds: Int? {
            switch self {
            case .m15: 15 * 60
            case .m30: 30 * 60
            case .h1: 60 * 60
            case .h2: 2 * 60 * 60
            case .h5: 5 * 60 * 60
            case .noLimit, .untilAgentsFinish: nil
            }
        }
    }

    /// Arguments for `caffeinate`. `-w` ends it together with the process `pid`.
    public static func arguments(seconds: Int?, displayMaySleep: Bool, pid: Int32) -> [String] {
        var arguments = ["-i"]
        if !displayMaySleep { arguments.append("-d") }
        if let seconds { arguments += ["-t", String(seconds)] }
        arguments += ["-w", String(pid)]
        return arguments
    }
}
