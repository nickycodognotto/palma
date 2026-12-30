import Foundation

/// What Claude Code asks permission for, as the person has to read it.
///
/// The text may hold secrets: never log it or write it to disk.
public struct PermissionRequest: Equatable, Sendable {
    public var session: String
    public var project: String
    public var tool: String
    /// Everything that will run, never cut.
    public var text: String

    public init(session: String, project: String, tool: String, text: String) {
        self.session = session
        self.project = project
        self.tool = tool
        self.text = text
    }

    /// Questions that a yes or a no cannot answer.
    private static let terminalTools: Set<String> = ["AskUserQuestion", "ExitPlanMode"]
    private static let mainKeys = ["command", "file_path", "url"]

    /// Nil when the question has to be asked in the terminal.
    public static func parse(_ data: Data) -> PermissionRequest? {
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let session = json["session_id"] as? String,
              let cwd = json["cwd"] as? String,
              let tool = json["tool_name"] as? String,
              !terminalTools.contains(tool),
              let input = json["tool_input"] as? [String: Any],
              let text = describe(input),
              // Something is there, but nothing of it can be shown.
              !text.isEmpty || input.isEmpty
        else { return nil }
        return PermissionRequest(session: session, project: visible((cwd as NSString).lastPathComponent),
                                 tool: visible(tool), text: visible(text))
    }

    /// The answer to this question only: it creates no rule and changes nothing in what runs.
    public static func reply(allow: Bool) -> Data {
        let decision = allow ? #"{"behavior":"allow"}"# : #"{"behavior":"deny","message":"Negado no Palma"}"#
        return Data(#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":\#(decision)}}"#.utf8)
    }

    /// The main value first, then a `name: value` line for each other field. Nil when a value
    /// cannot be written.
    private static func describe(_ input: [String: Any]) -> String? {
        var rest = input
        // The explanation of Claude, not what will run.
        rest["description"] = nil
        var lines: [String] = []
        if let key = mainKeys.first(where: { rest[$0] != nil }), let value = rest.removeValue(forKey: key) {
            guard let line = write(value) else { return nil }
            lines.append(line)
        }
        for key in rest.keys.sorted() {
            guard let value = rest[key], let line = write(value) else { return nil }
            lines.append("\(key): \(line)")
        }
        return lines.joined(separator: "\n")
    }

    private static func write(_ value: Any) -> String? {
        if let text = value as? String { return text }
        let options: JSONSerialization.WritingOptions = [.fragmentsAllowed, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: options) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// Control and invisible formatting characters could hide or reorder what is read.
    private static func visible(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            let category = scalar.properties.generalCategory
            if scalar != "\n", scalar != "\t", category == .control || category == .format {
                result.append(contentsOf: "\\u{\(String(scalar.value, radix: 16))}".unicodeScalars)
            } else {
                result.append(scalar)
            }
        }
        return String(result)
    }
}
