import Foundation
import AgentLink
import Notices

/// The permission questions of Claude Code that are waiting for the person, and the hook
/// that brings them.
///
/// The text of a question stays in memory: never log it or write it to disk.
@MainActor
final class PermissionsModel: ObservableObject {
    struct Pending: Identifiable, Equatable {
        let id: String
        let request: PermissionRequest
    }

    private let context: FeatureContext
    private let agents: AgentsModel
    private let claudeSettings: EditableFile
    private let hookCommand: String
    /// One for each pending question, taken out before it runs, so it runs at most once.
    private var answers: [String: (Data?) -> Void] = [:]

    /// In order of arrival.
    @Published private(set) var requests: [Pending] = []
    @Published private(set) var isConnected = false

    init(context: FeatureContext, agents: AgentsModel,
         hookCommand: String = "\(AgentsModel.quotedHelper) permission claude") {
        self.context = context
        self.agents = agents
        self.claudeSettings = EditableFile(url: context.home.appendingPathComponent(".claude/settings.json"))
        self.hookCommand = hookCommand
        readConnection()
    }

    // MARK: - Questions

    /// Returns the id of the question, or nil when it goes to the terminal.
    @discardableResult
    func receive(_ payload: Data, answer: @escaping (Data?) -> Void) -> String? {
        guard context.preferences.isOn(.noticeClaude), let request = PermissionRequest.parse(payload) else {
            answer(nil)
            return nil
        }
        let id = UUID().uuidString
        answers[id] = answer
        requests.append(Pending(id: id, request: request))
        // The usual notice of this session may have come first.
        context.notices.dismiss(id: "agent-waiting-\(AgentSource.claude.rawValue)-\(request.session)")
        update(request, state: .waiting)
        post(id, request)
        return id
    }

    func answer(_ id: String, allow: Bool) {
        guard let taken = take(id) else { return }
        // The session keeps waiting while it has another question.
        if let next = requests.first(where: { $0.request.session == taken.request.session }) {
            update(next.request, state: .waiting)
        } else {
            update(taken.request, state: .working)
        }
        taken.reply(PermissionRequest.reply(allow: allow))
    }

    /// Whoever asked is gone.
    func cancel(_ id: String) {
        guard let taken = take(id) else { return }
        if let next = requests.first(where: { $0.request.session == taken.request.session }) {
            update(next.request, state: .waiting)
        }
    }

    func isAsking(session: String) -> Bool {
        requests.contains { $0.request.session == session }
    }

    func preferencesChanged() {
        guard !context.preferences.isOn(.noticeClaude) else { return }
        for pending in requests {
            take(pending.id)?.reply(nil)
        }
    }

    /// Removes the question and its notice, on screen or in line.
    private func take(_ id: String) -> (request: PermissionRequest, reply: (Data?) -> Void)? {
        guard let index = requests.firstIndex(where: { $0.id == id }),
              let reply = answers.removeValue(forKey: id)
        else { return nil }
        let request = requests.remove(at: index).request
        context.notices.dismiss(id: noticeID(id))
        return (request, reply)
    }

    private func update(_ request: PermissionRequest, state: AgentState) {
        agents.update(AgentEvent(source: .claude, session: request.session, project: request.project,
                                 state: state, message: state == .waiting ? request.text : ""))
    }

    private func noticeID(_ id: String) -> String { "permission-\(id)" }

    private func post(_ id: String, _ request: PermissionRequest) {
        let action = request.tool == "Bash" ? "rodar" : "usar \(request.tool)"
        var notice = Notice(id: noticeID(id), source: AgentSource.claude.rawValue,
                            title: "Claude quer \(action) em \(request.project)", detail: request.text,
                            actions: ["Permitir", "Negar"], waitsForAnswer: true)
        if NoticeLayout.scrolls(notice) { notice.title += " (role para ver tudo)" }
        context.notices.post(notice) { [weak self] button in
            self?.answer(id, allow: button == 0)
        }
    }

    // MARK: - Claude Code

    func connect() throws {
        let original = try claudeSettings.read()
        try claudeSettings.write(ClaudeSettings.installPermission(in: original, command: hookCommand),
                                 replacing: original)
        readConnection()
    }

    func disconnect() throws {
        guard let original = try claudeSettings.read() else { return readConnection() }
        try claudeSettings.write(ClaudeSettings.removePermission(from: original, command: hookCommand),
                                 replacing: original)
        readConnection()
    }

    /// Connected means that installing the hook again would change nothing.
    private func readConnection() {
        guard let data = try? claudeSettings.read(),
              let installed = try? ClaudeSettings.installPermission(in: data, command: hookCommand),
              let before = try? JSONSerialization.jsonObject(with: data) as? NSDictionary,
              let after = try? JSONSerialization.jsonObject(with: installed) as? NSDictionary
        else {
            isConnected = false
            return
        }
        isConnected = before == after
    }
}
