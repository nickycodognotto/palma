/// Where a git project stands.
public struct ProjectStatus: Equatable, Sendable {
    public var branch: String
    public var changes: Int
    public var ahead: Int
    public var behind: Int

    public init(branch: String, changes: Int, ahead: Int, behind: Int) {
        self.branch = branch
        self.changes = changes
        self.ahead = ahead
        self.behind = behind
    }

    /// Reads the output of `git status --porcelain=v2 --branch`.
    public static func parse(_ text: String) -> ProjectStatus {
        var commit = ""
        var status = ProjectStatus(branch: "", changes: 0, ahead: 0, behind: 0)

        for line in text.split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: " ")
            guard let kind = fields.first else { continue }
            switch kind {
            case "#" where fields.count >= 3:
                switch fields[1] {
                case "branch.oid":
                    commit = String(fields[2].prefix(7))
                case "branch.head":
                    status.branch = String(fields[2])
                case "branch.ab" where fields.count >= 4:
                    status.ahead = Int(fields[2].dropFirst()) ?? 0
                    status.behind = Int(fields[3].dropFirst()) ?? 0
                default:
                    break
                }
            case "1", "2", "u", "?":
                status.changes += 1
            default:
                break
            }
        }
        if status.branch == "(detached)" {
            status.branch = commit
        }
        return status
    }
}
