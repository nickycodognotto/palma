/// Processor time since boot, in ticks. Only the difference between two readings means something.
public struct CPUTicks: Equatable, Sendable {
    public var busy: UInt64
    public var idle: UInt64

    public init(busy: UInt64, idle: UInt64) {
        self.busy = busy
        self.idle = idle
    }
}

/// One reading of the Mac. Memory, disk and network are in bytes.
public struct Sample: Equatable, Sendable {
    public var cpu: CPUTicks
    public var memoryUsed: UInt64
    public var memoryTotal: UInt64
    public var diskFree: UInt64
    public var diskTotal: UInt64
    /// Total received by the `en` interfaces, not a rate.
    public var received: UInt64
    /// Total sent by the `en` interfaces, not a rate.
    public var sent: UInt64

    public init(cpu: CPUTicks, memoryUsed: UInt64, memoryTotal: UInt64, diskFree: UInt64,
                diskTotal: UInt64, received: UInt64, sent: UInt64) {
        self.cpu = cpu
        self.memoryUsed = memoryUsed
        self.memoryTotal = memoryTotal
        self.diskFree = diskFree
        self.diskTotal = diskTotal
        self.received = received
        self.sent = sent
    }
}

public enum Stats {
    /// Share of time the processor was busy between two readings, from 0 to 1.
    public static func cpu(from: CPUTicks, to: CPUTicks) -> Double {
        guard to.busy >= from.busy, to.idle >= from.idle else { return 0 }
        let busy = Double(to.busy - from.busy)
        let total = busy + Double(to.idle - from.idle)
        return total > 0 ? busy / total : 0
    }

    /// Units per second. 0 when the counter went back or no time passed.
    public static func rate(from: UInt64, to: UInt64, seconds: Double) -> Double {
        guard to >= from, seconds > 0 else { return 0 }
        return Double(to - from) / seconds
    }

    /// A short size such as `1,5 KB` or `12 MB`, counting by 1000.
    public static func label(bytes: UInt64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB", "PB", "EB"]
        var value = Double(bytes)
        var unit = 0
        // 999.5 would be written as "1000", so it already belongs to the next unit.
        while value >= 999.5, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        let tenths = Int((value * 10).rounded())
        let number: String
        if tenths >= 100 {
            number = String(Int(value.rounded()))
        } else if tenths % 10 == 0 {
            number = String(tenths / 10)
        } else {
            number = "\(tenths / 10),\(tenths % 10)"
        }
        return "\(number) \(units[unit])"
    }

    /// True only on the reading where free space goes from 10 GB or more to less.
    public static func diskIsAlmostFull(before: UInt64, now: UInt64) -> Bool {
        let limit: UInt64 = 10_000_000_000
        return before >= limit && now < limit
    }
}
