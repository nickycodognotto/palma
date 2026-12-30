import Foundation

/// The hook that lets Palma answer the permission questions of Claude Code.
/// Never touches the disk.
extension ClaudeSettings {
    private static let permissionEvent = "PermissionRequest"
    /// Longer than the 60 seconds the command waits, so it is the command that gives up.
    private static let permissionTimeout = 70

    public static func installPermission(in data: Data?, command: String) throws -> Data {
        var settings = try data.map(parse) ?? [:]
        var hooks = try hooks(of: settings) ?? [:]
        var groups = try groups(of: permissionEvent, in: hooks)
        if !groups.contains(where: { contains(command, in: $0) }) {
            groups.append(["hooks": [["type": "command", "command": command, "timeout": permissionTimeout]]])
            hooks[permissionEvent] = groups
        }
        settings["hooks"] = hooks
        return try serialize(settings)
    }

    public static func removePermission(from data: Data, command: String) throws -> Data {
        var settings = try parse(data)
        guard var hooks = try hooks(of: settings) else { return try serialize(settings) }
        let groups = try groups(of: permissionEvent, in: hooks)
        guard groups.contains(where: { contains(command, in: $0) }) else { return try serialize(settings) }
        let kept = groups.compactMap { removing(command, from: $0) }
        hooks[permissionEvent] = kept.isEmpty ? nil : kept
        settings["hooks"] = hooks.isEmpty ? nil : hooks
        return try serialize(settings)
    }
}
