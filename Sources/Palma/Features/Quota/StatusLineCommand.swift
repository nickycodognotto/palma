import Darwin
import Foundation
import AgentLink
import LocalLink

/// The signal that asked this process to stop. A signal handler can only write to a global.
private nonisolated(unsafe) var interruption: Int32 = 0

/// `palma statusline`, which Claude Code runs to draw its status line.
enum StatusLineCommand {
    static func run(_ arguments: [String], input: Data, send: (Command) throws -> Void,
                    output: (Data) -> Void) -> Int32 {
        // Only the numbers leave: the rest of the input is about the session.
        if let quota = ClaudeQuota.parse(statusLine: input), let payload = try? JSONEncoder().encode(quota) {
            try? send(.quota(payload: payload))
        }
        guard arguments.count == 2, arguments[0] == "--then",
              let decoded = Data(base64Encoded: arguments[1]),
              let command = String(data: decoded, encoding: .utf8)
        else { return 0 }
        return pass(input, to: command, output: output)
    }

    /// Runs the line the person had before, as if Claude Code had run it, and returns its code.
    private static func pass(_ input: Data, to command: String, output: (Data) -> Void) -> Int32 {
        var stdin: [Int32] = [-1, -1], stdout: [Int32] = [-1, -1]
        guard pipe(&stdin) == 0 else { return 1 }
        guard pipe(&stdout) == 0 else {
            stdin.forEach { _ = close($0) }
            return 1
        }
        var writing = stdin[1], reading = stdout[0]
        defer {
            if writing >= 0 { close(writing) }
            if reading >= 0 { close(reading) }
        }

        // Handled from before the child exists, so it is never left behind.
        interruption = 0
        let handled = [SIGTERM, SIGINT, SIGHUP]
        let previous = handled.map { signal($0) { interruption = $0 } }
        // A closed pipe is an error to ignore, not a reason to die and leave the child running.
        let previousPipe = signal(SIGPIPE, SIG_IGN)
        defer {
            for (number, handler) in zip(handled, previous) { _ = signal(number, handler) }
            _ = signal(SIGPIPE, previousPipe)
        }

        let child = spawn(command, stdin: stdin[0], stdout: stdout[1])
        close(stdin[0])
        close(stdout[1])
        guard let child else { return 127 }

        // Neither side may block the other, however large the input or the output.
        _ = fcntl(writing, F_SETFL, O_NONBLOCK)
        _ = fcntl(writing, F_SETNOSIGPIPE, 1)
        _ = fcntl(reading, F_SETFL, O_NONBLOCK)

        let bytes = [UInt8](input)
        var written = 0
        var status: Int32 = 0
        var exited = false
        var buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            if interruption != 0 {
                if !exited {
                    kill(tree: child)
                    while waitpid(child, &status, 0) == -1 && errno == EINTR {}
                }
                return 128 + interruption
            }
            if !exited { exited = waitpid(child, &status, WNOHANG) == child }

            if writing >= 0 {
                let count = bytes.withUnsafeBytes { raw in
                    written < raw.count ? write(writing, raw.baseAddress! + written, raw.count - written) : 0
                }
                if count > 0 { written += count }
                // All written, or nobody is going to read the rest.
                if written == bytes.count || (count < 0 && errno != EAGAIN && errno != EINTR) {
                    close(writing)
                    writing = -1
                }
            }
            while reading >= 0 {
                let count = read(reading, &buffer, buffer.count)
                if count > 0 {
                    output(Data(buffer[0..<count]))
                } else if count == 0 {
                    close(reading)
                    reading = -1
                } else {
                    break
                }
            }
            if exited && reading < 0 { break }

            // A negative descriptor is ignored. The limit is there to notice the end of the child.
            var waiting = [pollfd(fd: reading, events: Int16(POLLIN), revents: 0),
                           pollfd(fd: writing, events: Int16(POLLOUT), revents: 0)]
            _ = poll(&waiting, nfds_t(waiting.count), 10)
        }
        // The exit code, or 128 plus the signal, as a shell says it.
        return status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + (status & 0x7f)
    }

    /// `/bin/sh -c`, in the same folder, environment and process group, so that
    /// whoever kills the group of the status line kills this too.
    private static func spawn(_ command: String, stdin: Int32, stdout: Int32) -> pid_t? {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, stdin, 0)
        posix_spawn_file_actions_adddup2(&actions, stdout, 1)
        posix_spawn_file_actions_addinherit_np(&actions, 2)

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        var defaults = sigset_t()
        sigemptyset(&defaults)
        sigaddset(&defaults, SIGPIPE)
        posix_spawnattr_setsigdefault(&attributes, &defaults)
        // No other descriptor goes along: a copy of a pipe would keep it from ever ending.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_CLOEXEC_DEFAULT))

        var arguments: [UnsafeMutablePointer<CChar>?] = [strdup("/bin/sh"), strdup("-c"), strdup(command), nil]
        defer { arguments.forEach { free($0) } }
        var child: pid_t = 0
        let result = posix_spawn(&child, "/bin/sh", &actions, &attributes, &arguments, environ)
        return result == 0 ? child : nil
    }

    /// Kills the process and everything it started. Stopped first, so it starts nothing else meanwhile.
    private static func kill(tree process: pid_t) {
        _ = Darwin.kill(process, SIGSTOP)
        var children = [pid_t](repeating: 0, count: 256)
        let count = proc_listchildpids(process, &children, Int32(children.count * MemoryLayout<pid_t>.stride))
        for child in children.prefix(max(0, Int(count))) where child > 0 {
            kill(tree: child)
        }
        _ = Darwin.kill(process, SIGKILL)
    }
}
