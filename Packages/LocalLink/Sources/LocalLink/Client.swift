import Foundation

public enum Client {
    /// Sends one command. Throws at once when no server is listening at `path`.
    public static func send(_ command: Command, to path: String) throws {
        try sendRaw(encode(command), to: path)
    }

    /// Sends the bytes as they are, over a connection of their own.
    public static func sendRaw(_ data: Data, to path: String) throws {
        close(try open(path, sending: data))
    }

    /// Sends one command and waits for the answer. `nil` when the time is over or the server
    /// closes without answering. Throws at once when no server is listening at `path`.
    public static func request(_ command: Command, to path: String, timeout: TimeInterval) throws -> Data? {
        var message = try encode(command)
        // The line break ends the message, and the connection stays open for the answer.
        message.append(UInt8(ascii: "\n"))
        let fd = try open(path, sending: message)
        defer { close(fd) }

        var answer = Data()
        var chunk = [UInt8](repeating: 0, count: 64 * 1024)
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while true {
            let left = deadline - ProcessInfo.processInfo.systemUptime
            guard left > 0 else { return nil }
            var list = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&list, 1, Int32(min(left * 1000, Double(Int32.max - 1))) + 1)
            if ready == 0 || (ready < 0 && errno == EINTR) { continue }
            guard ready > 0 else { return nil }
            let count = read(fd, &chunk, chunk.count)
            if count == 0 { return answer.isEmpty ? nil : answer }
            if count < 0 {
                if errno == EINTR || errno == EAGAIN { continue }
                return nil
            }
            guard answer.count + count <= maxMessageSize else { return nil }
            answer.append(contentsOf: chunk[0..<count])
        }
    }

    private static func encode(_ command: Command) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        let data = try encoder.encode(command)
        // The server would drop it without telling anyone.
        guard data.count <= maxMessageSize else { throw LinkError.messageTooLarge }
        return data
    }

    /// A connection with `data` already written. The caller closes it.
    private static func open(_ path: String, sending data: Data) throws -> Int32 {
        let fd = try makeSocket()
        do {
            // A stuck server must not hang the program that is calling.
            var timeout = timeval(tv_sec: 2, tv_usec: 0)
            setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
            try withAddress(of: path) { connect(fd, $0, $1) }
            try data.withUnsafeBytes { buffer in
                var sent = 0
                while sent < buffer.count {
                    let count = write(fd, buffer.baseAddress! + sent, buffer.count - sent)
                    if count < 0 && errno == EINTR { continue }
                    guard count > 0 else { throw LinkError.system(errno) }
                    sent += count
                }
            }
        } catch {
            close(fd)
            throw error
        }
        return fd
    }
}
