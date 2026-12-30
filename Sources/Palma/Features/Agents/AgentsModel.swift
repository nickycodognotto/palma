import AppKit
import AgentLink
import LocalLink
import Notices

/// The sessions of the agents, the notices they cause and the connection to Claude Code.
///
/// The messages of the agents stay in memory: never log them or write them to disk.
@MainActor
final class AgentsModel: ObservableObject {
    nonisolated static var defaultClaudeSettings: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")
    }

    /// The command line inside the app. It only exists when `isInsideApp`.
    nonisolated static var helperPath: String {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/palma").path
    }

    static var isInsideApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    nonisolated static var defaultHookCommand: String {
        // Claude Code runs it in a shell, and these still mean something between double quotes.
        var path = helperPath
        for character in ["\\", "\"", "$", "`"] {
            path = path.replacingOccurrences(of: character, with: "\\" + character)
        }
        return "\"\(path)\" hook claude"
    }

    nonisolated static func socketPath(in folder: URL) -> String {
        folder.appendingPathComponent("palma.sock").path
    }

    private let context: FeatureContext
    private let claudeSettings: URL
    private let hookCommand: String
    private var board = AgentBoard()
    private var server: Server?
    private var termination: NSObjectProtocol?

    /// Waiting, then working, then finished.
    @Published private(set) var sessions: [AgentEvent] = []
    @Published private(set) var isClaudeConnected = false
    var isWorking: Bool { board.isWorking }
    /// Called only when `isWorking` changes.
    var onWorkingChange: (Bool) -> Void = { _ in }

    init(context: FeatureContext, claudeSettings: URL = AgentsModel.defaultClaudeSettings,
         hookCommand: String = AgentsModel.defaultHookCommand) {
        self.context = context
        self.claudeSettings = claudeSettings
        self.hookCommand = hookCommand
        readConnection()
    }

    /// Listens to the `palma` command until the app quits.
    func start() {
        guard server == nil else { return }
        do {
            try FileManager.default.createDirectory(at: context.folder, withIntermediateDirectories: true)
            server = try Server(path: Self.socketPath(in: context.folder)) { [weak self] command in
                // The main queue keeps the order of arrival.
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.receive(command) }
                }
            }
        } catch {
            NSLog("Palma: não foi possível ouvir os avisos: %@", String(describing: error))
            return
        }
        termination = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.server?.stop() }
        }
    }

    // MARK: - Commands

    func receive(_ command: Command) {
        switch command {
        case let .hook(agent, payload):
            let event: AgentEvent? = switch agent {
            case "claude": AgentParser.claude(payload)
            case "codex": AgentParser.codex(payload)
            default: nil
            }
            guard let event else { return }
            apply(event)
            showNotice(for: event)
        case let .notify(title, detail, source):
            if source == AgentSource.octtum.rawValue {
                apply(AgentEvent(source: .octtum, session: source, project: detail,
                                 state: .finished, message: title))
            }
            context.notices.post(Notice(id: UUID().uuidString, source: source, title: title, detail: detail))
        }
    }

    private func apply(_ event: AgentEvent) {
        let wasWorking = isWorking
        board.apply(event)
        sessions = board.sessions
        if isWorking != wasWorking { onWorkingChange(isWorking) }
    }

    private func showNotice(for event: AgentEvent) {
        let key = "\(event.source.rawValue)-\(event.session)"
        let waiting = "agent-waiting-\(key)"
        // Whatever happened, what the session asked before is over.
        context.notices.dismiss(id: waiting)

        let source = event.source.rawValue
        let name = NoticeSource(source).name
        switch event.state {
        case .working, .ended:
            break
        case .waiting:
            let detail = event.message.isEmpty ? event.project : "\(event.project): \(event.message)"
            context.notices.post(Notice(id: waiting, source: source, title: "\(name) precisa de você",
                                        detail: detail, actions: ["Ok"], waitsForAnswer: true))
        case .finished:
            let finished = "agent-finished-\(key)"
            context.notices.dismiss(id: finished)
            let notice = Notice(id: finished, source: source, title: "\(name) terminou",
                                detail: event.project, actions: ["Abrir"])
            context.notices.post(notice) { [weak context] _ in context?.openTab(.agents) }
        }
    }

    // MARK: - Claude Code

    func connectClaude() throws {
        let file = try realSettingsFile()
        let original = try contents(of: file)
        try save(ClaudeSettings.install(in: original, command: hookCommand), to: file, replacing: original)
    }

    func disconnectClaude() throws {
        let file = try realSettingsFile()
        guard let original = try contents(of: file) else { return readConnection() }
        try save(ClaudeSettings.remove(from: original, command: hookCommand), to: file, replacing: original)
    }

    /// Connected means that installing the hook again would change nothing.
    private func readConnection() {
        guard let file = try? realSettingsFile(),
              let data = try? contents(of: file),
              let installed = try? ClaudeSettings.install(in: data, command: hookCommand),
              let before = try? JSONSerialization.jsonObject(with: data) as? NSDictionary,
              let after = try? JSONSerialization.jsonObject(with: installed) as? NSDictionary
        else {
            isClaudeConnected = false
            return
        }
        isClaudeConnected = before == after
    }

    /// Follows symbolic links, even to a file that does not exist yet, so the link survives a save.
    private func realSettingsFile() throws -> URL {
        let manager = FileManager.default
        var file = claudeSettings
        for _ in 0..<32 {
            guard let target = try? manager.destinationOfSymbolicLink(atPath: file.path) else { return file }
            file = URL(fileURLWithPath: target, relativeTo: file.deletingLastPathComponent().resolvingSymlinksInPath())
                .standardizedFileURL
        }
        throw CocoaError(.fileReadUnknown)
    }

    /// `nil` when there is no file. A file that cannot be read throws, so it is never replaced.
    private func contents(of file: URL) throws -> Data? {
        do {
            return try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    /// Keeps a copy of the first original, then replaces the file at once, with the same permissions.
    private func save(_ data: Data, to file: URL, replacing original: Data?) throws {
        let manager = FileManager.default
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
        // Private until it has the right permissions: the settings may hold keys.
        guard manager.createFile(atPath: staged.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try manager.setAttributes([.posixPermissions: permissions], ofItemAtPath: staged.path)
        guard rename(staged.path, file.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
        readConnection()
    }
}
