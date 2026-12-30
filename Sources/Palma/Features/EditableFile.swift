import Foundation

/// A file of the person that Palma changes, such as the settings of Claude Code.
///
/// Its contents may hold keys: never log them.
struct EditableFile {
    /// The file is not what was read before, so writing would lose a change.
    struct Changed: Error {}

    let url: URL

    /// `nil` only when there is no file. A file that cannot be read throws, so it is never replaced.
    func read() throws -> Data? {
        try contents(of: realFile())
    }

    /// Replaces the file at once, with the same permissions, keeping a copy of the first original.
    /// Throws, and changes nothing, when the file no longer holds `original`.
    func write(_ data: Data, replacing original: Data?) throws {
        let manager = FileManager.default
        let file = try realFile()
        guard try contents(of: file) == original else { throw Changed() }
        let folder = file.deletingLastPathComponent()
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)

        var permissions = 0o600
        if original != nil {
            let attributes = try manager.attributesOfItem(atPath: file.path)
            permissions = attributes[.posixPermissions] as? Int ?? permissions
            let backup = folder.appendingPathComponent(file.lastPathComponent + ".palma-backup")
            if !manager.fileExists(atPath: backup.path) {
                try manager.copyItem(at: file, to: backup)
            }
        }

        let staged = folder.appendingPathComponent(".palma-\(UUID().uuidString)")
        defer { try? manager.removeItem(at: staged) }
        // Private until it has the right permissions.
        guard manager.createFile(atPath: staged.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try manager.setAttributes([.posixPermissions: permissions], ofItemAtPath: staged.path)
        guard rename(staged.path, file.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }

    /// Follows symbolic links, even to a file that does not exist yet, so the link survives a save.
    private func realFile() throws -> URL {
        let manager = FileManager.default
        var file = url
        for _ in 0..<32 {
            guard let target = try? manager.destinationOfSymbolicLink(atPath: file.path) else { return file }
            file = URL(fileURLWithPath: target, relativeTo: file.deletingLastPathComponent().resolvingSymlinksInPath())
                .standardizedFileURL
        }
        throw CocoaError(.fileReadUnknown)
    }

    private func contents(of file: URL) throws -> Data? {
        do {
            return try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }
}
