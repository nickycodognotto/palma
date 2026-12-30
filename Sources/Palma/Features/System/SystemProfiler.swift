import Foundation

/// Asks macOS about the Bluetooth devices. The answer stays in memory.
enum SystemProfiler {
    private static let limit: TimeInterval = 10

    /// Nil when the program fails, takes too long or the task is cancelled.
    static func bluetooth() async -> Data? {
        // The charge takes a moment to arrive after the headphones connect.
        do { try await Task.sleep(for: .seconds(2)) } catch { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: run())
            }
        }
    }

    /// Blocks; never call it on the main thread.
    private static func run() -> Data? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }

        let output = Output()
        let done = DispatchSemaphore(value: 0)
        // The pipe is emptied while the program runs, so it never fills up.
        DispatchQueue.global(qos: .utility).async {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            if process.terminationReason == .exit, process.terminationStatus == 0 { output.data = data }
            done.signal()
        }
        guard done.wait(timeout: .now() + limit) == .success else {
            kill(process.processIdentifier, SIGKILL)
            return nil
        }
        return output.data
    }

    /// Written before the signal and read after it.
    private final class Output: @unchecked Sendable {
        var data: Data?
    }
}
