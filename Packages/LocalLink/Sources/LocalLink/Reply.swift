import Foundation

/// The connection of a client that is waiting for an answer.
///
/// Watched by a Dispatch source, so waiting takes no thread. The descriptor is closed by the
/// cancel handler of that source, the only safe place for it.
public final class Reply: @unchecked Sendable {
    private let lock = NSLock()
    private let connection: Int32
    private let source: DispatchSourceRead
    private var isOpen = true
    private var clientLeft = false
    private var actions: [@Sendable () -> Void] = []

    /// Owns `connection` from here on.
    init(connection: Int32) {
        self.connection = connection
        source = DispatchSource.makeReadSource(fileDescriptor: connection, queue: .global(qos: .userInitiated))
        source.setEventHandler { [weak self] in self?.checkClient() }
        source.setCancelHandler { Darwin.close(connection) }
        source.resume()
    }

    deinit { close() }

    /// The first call writes and closes; the others do nothing.
    public func send(_ data: Data) {
        lock.withLock {
            guard isOpen else { return }
            write(data)
            finish()
        }
    }

    /// Runs `action` once if the client leaves before the answer, at once if it already left.
    public func whenCancelled(_ action: @escaping @Sendable () -> Void) {
        // The source may not have noticed yet.
        checkClient()
        let runNow = lock.withLock {
            if isOpen { actions.append(action) }
            return clientLeft
        }
        if runNow { action() }
    }

    /// Gives up without an answer.
    func close() {
        lock.withLock {
            guard isOpen else { return }
            finish()
        }
    }

    private func checkClient() {
        let waiting: [@Sendable () -> Void] = lock.withLock {
            guard isOpen else { return [] }
            var chunk = [UInt8](repeating: 0, count: 4096)
            let count = Darwin.read(connection, &chunk, chunk.count)
            // Anything else the client says is ignored.
            if count > 0 || (count < 0 && (errno == EAGAIN || errno == EINTR)) { return [] }
            clientLeft = true
            let waiting = actions
            finish()
            return waiting
        }
        waiting.forEach { $0() }
    }

    /// With the lock held.
    private func finish() {
        isOpen = false
        actions = []
        // The client sees the end now; the descriptor is closed a moment later.
        shutdown(connection, SHUT_RDWR)
        source.cancel()
    }

    /// With the lock held. A client that left or stopped reading only loses the answer.
    private func write(_ data: Data) {
        data.withUnsafeBytes { buffer in
            var sent = 0
            while sent < buffer.count {
                let count = Darwin.write(connection, buffer.baseAddress! + sent, buffer.count - sent)
                if count > 0 {
                    sent += count
                } else if count < 0 && errno == EINTR {
                    continue
                } else if count < 0 && errno == EAGAIN {
                    var list = pollfd(fd: connection, events: Int16(POLLOUT), revents: 0)
                    guard poll(&list, 1, 2000) > 0 else { return }
                } else {
                    return
                }
            }
        }
    }
}

/// The replies still waiting, so that stopping the server closes them.
final class PendingReplies: @unchecked Sendable {
    private struct Entry { weak var reply: Reply? }

    private let lock = NSLock()
    private var entries: [Entry] = []
    private var isStopped = false

    func add(_ reply: Reply) {
        let stopped = lock.withLock {
            entries.removeAll { $0.reply == nil }
            entries.append(Entry(reply: reply))
            return isStopped
        }
        if stopped { reply.close() }
    }

    func closeAll() {
        let replies = lock.withLock {
            isStopped = true
            return entries.compactMap(\.reply)
        }
        replies.forEach { $0.close() }
    }
}
