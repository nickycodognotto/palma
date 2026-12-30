import Foundation

/// Writes quick notes into a Markdown file of an Obsidian vault.
public enum NoteWriter {
    public enum Failure: Error, Sendable {
        case blankText
        case notUTF8
    }

    /// Adds `- AAAA-MM-DD: text` at the end of the note, creating the file but never its folder.
    public static func append(_ text: String, to url: URL, at date: Date) throws {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { throw Failure.blankText }

        // An atomic write replaces the path, so write to the target to keep a linked note linked.
        let file = url.resolvingSymlinksInPath()
        var data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            data = Data()
        }
        guard String(data: data, encoding: .utf8) != nil else { throw Failure.notUTF8 }

        // Compare bytes: in a String, "\r\n" is one character and does not end in "\n".
        if let last = data.last, last != UInt8(ascii: "\n") {
            data.append(UInt8(ascii: "\n"))
        }
        let lines = body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let item = "- \(day(of: date)): \(lines.joined(separator: "\n  "))\n"
        data.append(contentsOf: item.utf8)
        try data.write(to: file, options: .atomic)
    }

    /// Paths of the `.md` files relative to the vault, sorted, skipping folders that begin with a dot.
    public static func notes(in vault: URL) -> [String] {
        let root = vault.resolvingSymlinksInPath()
        guard let walker = FileManager.default.enumerator(atPath: root.path) else { return [] }
        var found: [String] = []
        while let path = walker.nextObject() as? String {
            let name = (path as NSString).lastPathComponent
            if walker.fileAttributes?[.type] as? FileAttributeType == .typeDirectory {
                if name.hasPrefix(".") { walker.skipDescendants() }
            } else if (name as NSString).pathExtension.lowercased() == "md" {
                found.append(path)
            }
        }
        return found.sorted()
    }

    /// The day in the Mac's time zone, always in the Gregorian calendar.
    private static func day(of date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
