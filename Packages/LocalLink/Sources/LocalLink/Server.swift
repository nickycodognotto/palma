import Foundation

/// Listens on a Unix socket, on a thread of its own that sleeps while nothing arrives.
public final class Server: @unchecked Sendable {
    private let path: String
    private let file: ino_t
    private let lock = NSLock()
    private let pending = PendingReplies()
    /// Write end of the pipe that wakes the thread to end it; `nil` once stopped.
    private var wake: Int32?

    /// Both closures run on the server thread, one command at a time. `onRequest` receives the
    /// commands that wait for an answer; a `Reply` nobody keeps closes the connection.
    public init(path: String, onCommand: @escaping @Sendable (Command) -> Void,
                onRequest: @escaping @Sendable (Command, Reply) -> Void = { _, _ in }) throws {
        let listener = try makeSocket()
        var ends: [Int32] = [-1, -1]
        do {
            file = try Self.listen(listener, at: path)
            if pipe(&ends) < 0 {
                let code = errno
                unlink(path)
                throw LinkError.system(code)
            }
        } catch {
            close(listener)
            throw error
        }
        self.path = path
        wake = ends[1]
        let stopped = ends[0]
        ends.forEach { _ = fcntl($0, F_SETFD, FD_CLOEXEC) }
        let thread = Thread { [pending] in
            Self.run(listener: listener, stopped: stopped, pending: pending,
                     onCommand: onCommand, onRequest: onRequest)
        }
        thread.name = "LocalLink.Server"
        thread.start()
    }

    deinit { stop() }

    /// Removes the socket file and ends the thread. Safe to call more than once.
    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        guard let wake else { return }
        self.wake = nil
        // A newer server may have taken the path over; its file stays.
        var info = stat()
        if lstat(path, &info) == 0 && info.st_ino == file { unlink(path) }
        // Closing the write end wakes the thread, which closes the rest.
        close(wake)
        pending.closeAll()
    }

    /// Binds inside a private folder and only then moves the socket to `path`, so it is never
    /// reachable with other permissions. (`umask` would affect the whole process.)
    private static func listen(_ fd: Int32, at path: String) throws -> ino_t {
        // Clients need the final path to fit in a socket address.
        try withAddress(of: path) { _, _ in 0 }
        let parent = (path as NSString).deletingLastPathComponent
        var template = Array((parent as NSString).appendingPathComponent(".XXXXXX").utf8CString)
        let folder = try template.withUnsafeMutableBufferPointer { buffer in
            guard let made = mkdtemp(buffer.baseAddress!) else { throw LinkError.system(errno) }
            return String(cString: made)
        }
        let staged = folder + "/s"
        defer {
            unlink(staged)
            rmdir(folder)
        }
        try withAddress(of: staged) { bind(fd, $0, $1) }
        try check(chmod(staged, 0o600))
        try check(Darwin.listen(fd, SOMAXCONN))
        try check(fcntl(fd, F_SETFL, O_NONBLOCK))
        var info = stat()
        try check(lstat(staged, &info))
        try check(rename(staged, path))
        return info.st_ino
    }

    private static func run(listener: Int32, stopped: Int32, pending: PendingReplies,
                            onCommand: @Sendable (Command) -> Void,
                            onRequest: @Sendable (Command, Reply) -> Void) {
        defer {
            close(listener)
            close(stopped)
        }
        while wait(for: listener, or: stopped, milliseconds: -1) {
            let connection = accept(listener, nil, nil)
            guard connection >= 0 else {
                usleep(100_000)  // Out of descriptors, for one: do not spin.
                continue
            }
            var on: Int32 = 1
            setsockopt(connection, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
            _ = fcntl(connection, F_SETFD, FD_CLOEXEC)
            _ = fcntl(connection, F_SETFL, O_NONBLOCK)
            autoreleasepool {
                guard let data = read(connection, stopped: stopped),
                      let command = try? JSONDecoder().decode(Command.self, from: data) else {
                    close(connection)
                    return
                }
                switch command {
                case .permission:
                    // The reply owns the connection now.
                    let reply = Reply(connection: connection)
                    pending.add(reply)
                    onRequest(command, reply)
                default:
                    onCommand(command)
                    close(connection)
                }
            }
        }
    }

    /// The whole message, which ends at a line break or when the client closes. `nil` if it is
    /// too large, too slow or the server is stopping.
    private static func read(_ connection: Int32, stopped: Int32) -> Data? {
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 64 * 1024)
        // A client that never ends must not block the others for good.
        let deadline = DispatchTime.now() + .seconds(2)
        while true {
            let now = DispatchTime.now()
            guard now < deadline else { return nil }
            let left = Int32((deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000) + 1
            guard wait(for: connection, or: stopped, milliseconds: left) else { return nil }
            let count = Darwin.read(connection, &chunk, chunk.count)
            if count == 0 { return data }
            if count < 0 {
                if errno == EAGAIN || errno == EINTR { continue }
                return nil
            }
            let end = chunk[0..<count].firstIndex(of: UInt8(ascii: "\n"))
            let part = chunk[0..<(end ?? count)]
            guard data.count + part.count <= maxMessageSize else { return nil }
            data.append(contentsOf: part)
            if end != nil { return data }
        }
    }

    /// Sleeps until `fd` can be read. `false` on timeout or when the server is stopping.
    private static func wait(for fd: Int32, or stopped: Int32, milliseconds: Int32) -> Bool {
        var list = [pollfd(fd: fd, events: Int16(POLLIN), revents: 0),
                    pollfd(fd: stopped, events: Int16(POLLIN), revents: 0)]
        var ready: Int32
        repeat { ready = poll(&list, 2, milliseconds) } while ready < 0 && errno == EINTR
        return ready > 0 && list[1].revents == 0
    }
}
