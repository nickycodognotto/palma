import Foundation

/// Adds and removes Palma's hook in the contents of Claude Code's `settings.json`.
/// Never touches the disk.
public enum ClaudeSettings {
    /// The text is not a JSON object, or its hooks are not shaped as expected.
    /// Throwing keeps the user's file from being overwritten.
    public struct InvalidSettings: Error, Sendable {}

    private static let events = ["UserPromptSubmit", "Notification", "Stop", "SessionEnd"]

    public static func install(in data: Data?, command: String) throws -> Data {
        var settings = try data.map(parse) ?? [:]
        var hooks = try hooks(of: settings) ?? [:]
        for event in events {
            var groups = try groups(of: event, in: hooks)
            guard !groups.contains(where: { contains(command, in: $0) }) else { continue }
            groups.append(["hooks": [["type": "command", "command": command]]])
            hooks[event] = groups
        }
        settings["hooks"] = hooks
        return try serialize(settings)
    }

    public static func remove(from data: Data, command: String) throws -> Data {
        var settings = try parse(data)
        guard var hooks = try hooks(of: settings) else { return try serialize(settings) }
        var removed = false
        for event in events where hooks[event] != nil {
            let groups = try groups(of: event, in: hooks)
            guard groups.contains(where: { contains(command, in: $0) }) else { continue }
            removed = true
            let kept = groups.compactMap { removing(command, from: $0) }
            hooks[event] = kept.isEmpty ? nil : kept
        }
        if removed {
            settings["hooks"] = hooks.isEmpty ? nil : hooks
        }
        return try serialize(settings)
    }

    private static func parse(_ data: Data) throws -> [String: Any] {
        guard let settings = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InvalidSettings()
        }
        return settings
    }

    private static func serialize(_ settings: [String: Any]) throws -> Data {
        // Sorted keys make the output stable from one call to the next.
        try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    private static func hooks(of settings: [String: Any]) throws -> [String: Any]? {
        guard let value = settings["hooks"] else { return nil }
        guard let hooks = value as? [String: Any] else { throw InvalidSettings() }
        return hooks
    }

    private static func groups(of event: String, in hooks: [String: Any]) throws -> [Any] {
        guard let value = hooks[event] else { return [] }
        guard let groups = value as? [Any] else { throw InvalidSettings() }
        return groups
    }

    private static func contains(_ command: String, in group: Any) -> Bool {
        let entries = (group as? [String: Any])?["hooks"] as? [Any] ?? []
        return entries.contains { isCommand(command, $0) }
    }

    private static func isCommand(_ command: String, _ entry: Any) -> Bool {
        (entry as? [String: Any])?["command"] as? String == command
    }

    /// The group without the command, or nil when nothing is left in it.
    private static func removing(_ command: String, from group: Any) -> Any? {
        guard contains(command, in: group),
              var object = group as? [String: Any],
              let entries = object["hooks"] as? [Any]
        else { return group }
        let kept = entries.filter { !isCommand(command, $0) }
        guard !kept.isEmpty else { return nil }
        object["hooks"] = kept
        return object
    }
}
