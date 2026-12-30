import Foundation
import NowPlaying

/// Joins the pieces that arrive from a pipe into whole lines. A line with a cover has megabytes.
struct LineJoiner {
    private var pending = Data()

    /// The lines completed by `chunk`, without the line break.
    mutating func add(_ chunk: Data) -> [String] {
        var lines: [String] = []
        var rest = chunk[...]
        while let end = rest.firstIndex(of: UInt8(ascii: "\n")) {
            pending.append(rest[..<end])
            lines.append(String(decoding: pending, as: UTF8.self))
            pending = Data()
            rest = rest[rest.index(after: end)...]
        }
        pending.append(rest)
        return lines
    }
}

/// Keeps `stream` running on its own thread, which sleeps while there is nothing to read.
/// If the program ends, it starts again after a wait that doubles up to a minute.
final class MusicStream: @unchecked Sendable {
    private let adapter: MusicAdapter
    private let report: @Sendable (Track) -> Void
    private let lock = NSLock()
    private var process: Process?
    private var isStopped = false

    /// `report` is called on the main thread.
    init(adapter: MusicAdapter, report: @escaping @Sendable (Track) -> Void) {
        self.adapter = adapter
        self.report = report
    }

    func start() {
        Thread.detachNewThread { [self] in
            var wait: TimeInterval = 1
            while !locked({ isStopped }) {
                let began = ProcessInfo.processInfo.systemUptime
                run()
                // One that lasted was working: the next failure is a new one.
                if ProcessInfo.processInfo.systemUptime - began > 60 { wait = 1 }
                if locked({ isStopped }) { return }
                Thread.sleep(forTimeInterval: wait)
                wait = min(wait * 2, 60)
            }
        }
    }

    /// Ends the program. It does not start again.
    func stop() {
        locked {
            isStopped = true
            process?.terminate()
        }
    }

    /// Returns when the program ends.
    private func run() {
        let process = adapter.process(["stream"])
        let pipe = Pipe()
        process.standardOutput = pipe
        let started = locked { () -> Bool in
            guard !isStopped, (try? process.run()) != nil else { return false }
            self.process = process
            return true
        }
        guard started else { return }

        var reader = TrackReader()
        var lines = LineJoiner()
        var reported: Track?
        func read(_ line: String) {
            reader.read(line: line)
            guard let track = reader.track, track != reported else { return }
            reported = track
            DispatchQueue.main.async { [report] in report(track) }
        }
        while true {
            let chunk = pipe.fileHandleForReading.availableData
            if chunk.isEmpty { break }
            autoreleasepool { lines.add(chunk).forEach(read) }
        }
        process.waitUntilExit()
        locked { self.process = nil }
        // Nothing reports the player any more, so its time must not keep running.
        read(#"{"type":"data","diff":false,"payload":{}}"#)
    }

    private func locked<Value>(_ body: () -> Value) -> Value {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}
