import Foundation

public enum Client {
    /// Sends one command. Throws at once when no server is listening at `path`.
    public static func send(_ command: Command, to path: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        let data = try encoder.encode(command)
        // The server would drop it without telling anyone.
        guard data.count <= maxMessageSize else { throw LinkError.messageTooLarge }
        try sendRaw(data, to: path)
    }

    /// Sends the bytes as they are, over a connection of their own.
    public static func sendRaw(_ data: Data, to path: String) throws {
        let fd = try makeSocket()
        defer { close(fd) }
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
    }
}
