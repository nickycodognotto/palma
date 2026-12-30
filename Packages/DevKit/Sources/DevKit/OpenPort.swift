/// A TCP port some process is listening on.
public struct OpenPort: Equatable, Sendable {
    public var port: Int
    public var pid: Int32
    public var process: String

    public init(port: Int, pid: Int32, process: String) {
        self.port = port
        self.pid = pid
        self.process = process
    }
}

public enum PortList {
    /// Reads the output of `lsof -nP -iTCP -sTCP:LISTEN -FpcnT`.
    public static func parse(lsof: String) -> [OpenPort] {
        var pid: Int32?
        var process = ""
        var ports: [Int: OpenPort] = [:]

        for line in lsof.split(whereSeparator: \.isNewline) {
            let value = String(line.dropFirst())
            switch line.first {
            case "p":
                pid = Int32(value)
                process = ""
            case "c":
                process = value
            case "n":
                guard let pid,
                      let colon = value.lastIndex(of: ":"),
                      let port = Int(value[value.index(after: colon)...]),
                      ports[port] == nil
                else { continue }
                ports[port] = OpenPort(port: port, pid: pid, process: process)
            default:
                continue
            }
        }
        return ports.values.sorted { $0.port < $1.port }
    }
}
