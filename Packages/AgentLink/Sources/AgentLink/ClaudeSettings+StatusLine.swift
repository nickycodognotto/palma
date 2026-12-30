import Foundation

/// Puts Palma in front of the status line of Claude Code, and takes it out again.
/// Never touches the disk.
extension ClaudeSettings {
    private static let then = " --then "

    /// Returns `data` itself when there is nothing to change.
    public static func installStatusLine(in data: Data?, command: String) throws -> Data {
        var settings = try data.map(parse) ?? [:]
        guard var line = try statusLine(of: settings) else {
            settings["statusLine"] = ["type": "command", "command": command]
            return try serialize(settings)
        }
        let current = line["command"] as? String ?? ""
        let updated: String
        if let suffix = palmaSuffix(of: current) {
            // Already Palma, maybe from where the app was before.
            updated = command + suffix
        } else {
            updated = command + then + Data(current.utf8).base64EncodedString()
        }
        if updated == current, let data { return data }
        line["command"] = updated
        settings["statusLine"] = line
        return try serialize(settings)
    }

    /// Returns `data` itself when the line is not the one that was installed.
    public static func removeStatusLine(from data: Data, command: String) throws -> Data {
        var settings = try parse(data)
        guard var line = try statusLine(of: settings), let current = line["command"] as? String else { return data }
        if current == command {
            settings["statusLine"] = nil
        } else if current.hasPrefix(command + then),
                  let decoded = Data(base64Encoded: String(current.dropFirst((command + then).count))),
                  let original = String(data: decoded, encoding: .utf8) {
            line["command"] = original
            settings["statusLine"] = line
        } else {
            return data
        }
        return try serialize(settings)
    }

    /// Nil when there is no status line. A shape that is not known throws.
    private static func statusLine(of settings: [String: Any]) throws -> [String: Any]? {
        guard let value = settings["statusLine"] else { return nil }
        guard let line = value as? [String: Any],
              line["type"] as? String == "command",
              line["command"] is String
        else { throw InvalidSettings() }
        return line
    }

    /// What follows `palma statusline` in a line of Palma, whatever its path. Nil for other lines.
    private static func palmaSuffix(of command: String) -> String? {
        let pattern = #"^(?:"(?:(?:[^"\\]|\\.)*/)?palma"|(?:[^\s"';|&]*/)?palma) statusline( --then [A-Za-z0-9+/=]*)?$"#
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(in: command, range: NSRange(command.startIndex..., in: command))
        else { return nil }
        return Range(match.range(at: 1), in: command).map { String(command[$0]) } ?? ""
    }
}
