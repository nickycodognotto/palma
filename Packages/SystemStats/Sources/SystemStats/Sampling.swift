import Darwin
import Foundation

extension Stats {
    /// Reads the Mac once. A source that fails reads as 0.
    public static func sample() -> Sample {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        let memoryTotal = ProcessInfo.processInfo.physicalMemory
        let disk = diskSpace()
        let network = networkBytes()
        return Sample(cpu: cpuTicks(host),
                      memoryUsed: min(memoryUsed(host), memoryTotal), memoryTotal: memoryTotal,
                      diskFree: disk.free, diskTotal: disk.total,
                      received: network.received, sent: network.sent)
    }

    private static func cpuTicks(_ host: host_t) -> CPUTicks {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return CPUTicks(busy: 0, idle: 0) }
        // In the order of CPU_STATE_USER, SYSTEM, IDLE, NICE.
        let (user, system, idle, nice) = info.cpu_ticks
        return CPUTicks(busy: UInt64(user) + UInt64(system) + UInt64(nice), idle: UInt64(idle))
    }

    /// Active, wired and compressed pages.
    private static func memoryUsed(_ host: host_t) -> UInt64 {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        var pageSize = vm_size_t()
        guard result == KERN_SUCCESS, host_page_size(host, &pageSize) == KERN_SUCCESS else { return 0 }
        let pages = UInt64(info.active_count) + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        return pages * UInt64(pageSize)
    }

    private static func diskSpace() -> (free: UInt64, total: UInt64) {
        guard let attributes = try? FileManager.default.attributesOfFileSystem(forPath: "/") else { return (0, 0) }
        let free = (attributes[.systemFreeSize] as? NSNumber)?.uint64Value ?? 0
        let total = (attributes[.systemSize] as? NSNumber)?.uint64Value ?? 0
        return (free, total)
    }

    /// The system keeps these counters in 32 bits, so they restart every 4 GB.
    private static func networkBytes() -> (received: UInt64, sent: UInt64) {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return (0, 0) }
        defer { freeifaddrs(list) }

        var received: UInt64 = 0
        var sent: UInt64 = 0
        for pointer in sequence(first: list, next: { $0?.pointee.ifa_next }) {
            guard let interface = pointer?.pointee,
                  // Only the link-level entry of each interface carries the counters.
                  interface.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                  let data = interface.ifa_data,
                  strncmp(interface.ifa_name, "en", 2) == 0
            else { continue }
            let counters = data.assumingMemoryBound(to: if_data.self).pointee
            received += UInt64(counters.ifi_ibytes)
            sent += UInt64(counters.ifi_obytes)
        }
        return (received, sent)
    }
}
