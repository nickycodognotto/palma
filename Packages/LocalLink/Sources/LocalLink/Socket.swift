import Foundation

/// Largest message the server accepts, in bytes.
let maxMessageSize = 4 * 1024 * 1024

public enum LinkError: Error, Sendable {
    case pathTooLong
    case messageTooLarge
    /// A system call failed with this `errno`.
    case system(Int32)
}

func check(_ result: Int32) throws {
    if result < 0 { throw LinkError.system(errno) }
}

/// A new Unix stream socket that reports a closed peer as an error instead of raising `SIGPIPE`.
func makeSocket() throws -> Int32 {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    try check(fd)
    var on: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
    return fd
}

/// Calls `body` (`bind` or `connect`) with the socket address of `path`.
func withAddress(of path: String, _ body: (UnsafePointer<sockaddr>, socklen_t) -> Int32) throws {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(path.utf8)
    // One byte is left for the terminating zero.
    guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { throw LinkError.pathTooLong }
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
    let length = socklen_t(MemoryLayout<sockaddr_un>.size)
    try withUnsafePointer(to: &address) {
        try $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { try check(body($0, length)) }
    }
}
