import Foundation

/// The files of `mediaremote-adapter`, which reads and controls the player for the app.
struct MusicAdapter: Sendable {
    let script: URL
    let framework: URL

    /// Inside the `.app`, the copy in its resources; outside it, the one in `.build/`.
    /// Nil if the files are not there.
    static func find(in bundle: Bundle = .main) -> MusicAdapter? {
        let parent: URL?
        if bundle.bundleURL.pathExtension == "app" {
            parent = bundle.resourceURL
        } else {
            var folder = bundle.executableURL
            while let current = folder, current.lastPathComponent != ".build", current.pathComponents.count > 1 {
                folder = current.deletingLastPathComponent()
            }
            parent = folder?.lastPathComponent == ".build" ? folder : nil
        }
        guard let folder = parent?.appendingPathComponent("mediaremote-adapter", isDirectory: true) else { return nil }
        let adapter = MusicAdapter(script: folder.appendingPathComponent("mediaremote-adapter.pl"),
                                   framework: folder.appendingPathComponent("MediaRemoteAdapter.framework"))
        let files = FileManager.default
        guard files.fileExists(atPath: adapter.script.path),
              files.fileExists(atPath: adapter.framework.path) else { return nil }
        return adapter
    }

    /// `perl <script> <framework> <arguments>`, not started. Its output and errors are discarded.
    func process(_ arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, framework.path] + arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return process
    }
}
