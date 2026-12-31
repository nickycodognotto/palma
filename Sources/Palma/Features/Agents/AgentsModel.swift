import AppKit
import AgentLink
import LocalLink
import Notices

/// The sessions of the agents, the notices they cause and the connection to Claude Code.
///
/// The messages of the agents stay in memory: never log them or write them to disk.
@MainActor
final class AgentsModel: ObservableObject {
    /// The command line inside the app. It only exists when `isInsideApp`.
    nonisolated static var helperPath: String {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/palma").path
    }

    static var isInsideApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    nonisolated static var defaultHookCommand: String {
        "\(quotedHelper) hook claude"
    }

    /// `helperPath` between quotes, ready for a shell.
    nonisolated static var quotedHelper: String {
        // Claude Code runs it in a shell, and these still mean something between double quotes.
        var path = helperPath
        for character in ["\\", "\"", "$", "`"] {
            path = path.replacingOccurrences(of: character, with: "\\" + character)
        }
        return "\"\(path)\""
    }

    nonisolated static func socketPath(in folder: URL) -> String {
        folder.appendingPathComponent("palma.sock").path
    }

    private let context: FeatureContext
    private let claudeSettings: EditableFile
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
    /// The commands that are not about agents.
    var onCommand: (Command) -> Void = { _ in }
    /// The commands that wait for an answer.
    var onRequest: (Command, Reply) -> Void = { _, _ in }
    /// Whether the question of this Claude session is already on screen.
    var isAskingPermission: (String) -> Bool = { _ in false }

    init(context: FeatureContext, claudeSettings: URL? = nil,
         hookCommand: String = AgentsModel.defaultHookCommand) {
        self.context = context
        self.claudeSettings = EditableFile(
            url: claudeSettings ?? context.home.appendingPathComponent(".claude/settings.json"))
        self.hookCommand = hookCommand
        readConnection()
    }

    /// Listens to the `palma` command until the app quits.
    func start() {
        guard server == nil else { return }
        do {
            try FileManager.default.createDirectory(at: context.folder, withIntermediateDirectories: true)
            server = try Server(path: Self.socketPath(in: context.folder), onCommand: { [weak self] command in
                // The main queue keeps the order of arrival.
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.receive(command) }
                }
            }, onRequest: { [weak self] command, reply in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.onRequest(command, reply) }
                }
            })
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
            if event.source == .claude, AgentParser.isReminder(payload) {
                // An interrupted turn has no end of its own, so this is what ends it.
                if board.isWorking(on: event) { update(event) }
                return
            }
            // The question is on screen, with its own buttons.
            if event.source == .claude, event.state == .waiting, isAskingPermission(event.session) { return }
            update(event)
            showNotice(for: event)
        case let .notify(title, detail, source):
            if source == AgentSource.octtum.rawValue {
                let event = octtumEvent(.finished, project: detail, message: title)
                update(event)
                context.notices.dismiss(id: waitingNoticeID(for: event))
            }
            context.notices.post(Notice(id: UUID().uuidString, source: source, title: title, detail: detail))
        case let .agent(source, state, project, message):
            // Only Octtum says its state this way, and finishing arrives as `notify`.
            guard source == AgentSource.octtum.rawValue, let state = AgentState(rawValue: state),
                  state == .working || state == .waiting else { return }
            let event = octtumEvent(state, project: project, message: message)
            update(event)
            showNotice(for: event)
        case .commandFinished, .quota:
            onCommand(command)
        case .permission:
            // Arrives through `onRequest`, with someone waiting for the answer.
            break
        }
    }

    /// Each project of Octtum is a session, so finishing ends the right work.
    private func octtumEvent(_ state: AgentState, project: String, message: String) -> AgentEvent {
        AgentEvent(source: .octtum, session: project.isEmpty ? AgentSource.octtum.rawValue : project,
                   project: project, state: state, message: message)
    }

    /// Changes the sessions without a notice.
    func update(_ event: AgentEvent) {
        let wasWorking = isWorking
        board.apply(event)
        sessions = board.sessions
        if isWorking != wasWorking { onWorkingChange(isWorking) }
    }

    private func waitingNoticeID(for event: AgentEvent) -> String {
        "agent-waiting-\(event.source.rawValue)-\(event.session)"
    }

    private func showNotice(for event: AgentEvent) {
        let waiting = waitingNoticeID(for: event)
        // Whatever happened, what the session asked before is over.
        context.notices.dismiss(id: waiting)

        let source = event.source.rawValue
        let name = NoticeSource(source).name
        switch event.state {
        case .working, .ended:
            break
        case .waiting where !event.isReply:
            let detail = [event.project, event.message].filter { !$0.isEmpty }.joined(separator: ": ")
            context.notices.post(Notice(id: waiting, source: source, title: "\(name) precisa de você",
                                        detail: detail, actions: ["Ok"], waitsForAnswer: true))
        case .finished, .waiting:
            let finished = "agent-finished-\(source)-\(event.session)"
            context.notices.dismiss(id: finished)
            // One notice for each reply, whether or not it ends with a question.
            let detail = [event.project, event.isReply ? event.message : ""].filter { !$0.isEmpty }
            let notice = Notice(id: finished, source: source,
                                title: event.isReply ? "\(name) fez uma pergunta" : "\(name) terminou",
                                detail: detail.joined(separator: ": "), actions: ["Abrir"])
            context.notices.post(notice) { [weak context] _ in context?.openTab(.agents) }
        }
    }

    // MARK: - Claude Code

    func connectClaude() throws {
        let original = try claudeSettings.read()
        try claudeSettings.write(ClaudeSettings.install(in: original, command: hookCommand), replacing: original)
        readConnection()
    }

    func disconnectClaude() throws {
        guard let original = try claudeSettings.read() else { return readConnection() }
        try claudeSettings.write(ClaudeSettings.remove(from: original, command: hookCommand), replacing: original)
        readConnection()
    }

    /// Connected means that installing the hook again would change nothing.
    private func readConnection() {
        guard let data = try? claudeSettings.read(),
              let installed = try? ClaudeSettings.install(in: data, command: hookCommand),
              let before = try? JSONSerialization.jsonObject(with: data) as? NSDictionary,
              let after = try? JSONSerialization.jsonObject(with: installed) as? NSDictionary
        else {
            isClaudeConnected = false
            return
        }
        isClaudeConnected = before == after
    }
}
