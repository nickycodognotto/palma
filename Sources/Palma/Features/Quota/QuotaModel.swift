import Foundation
import AgentLink

/// The quota of the Claude plan and the connection to the status line of Claude Code.
@MainActor
final class QuotaModel: ObservableObject {
    private static let key = "quota.last"

    private let context: FeatureContext
    private let command: String
    private let claudeSettings: EditableFile

    @Published private var last: ClaudeQuota?
    @Published private(set) var isConnected = false

    var fiveHour: ClaudeQuota.Window? { current(last?.fiveHour) }
    var weekly: ClaudeQuota.Window? { current(last?.weekly) }

    /// The moments when what is on screen has to change: now and each reset to come.
    var changes: [Date] {
        let now = context.now()
        return [now] + [fiveHour?.resetsAt, weekly?.resetsAt].compactMap { $0 }.sorted()
    }

    var now: Date { context.now() }

    init(context: FeatureContext, command: String = "\(AgentsModel.quotedHelper) statusline") {
        self.context = context
        self.command = command
        claudeSettings = EditableFile(url: context.home.appendingPathComponent(".claude/settings.json"))
        last = context.store.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ClaudeQuota.self, from: $0) }
        readConnection()
    }

    func receive(_ payload: Data) {
        guard let new = try? JSONDecoder().decode(ClaudeQuota.self, from: payload) else { return }
        let merged = ClaudeQuota(fiveHour: new.fiveHour ?? last?.fiveHour, weekly: new.weekly ?? last?.weekly)
        // It arrives many times with the same numbers.
        guard merged != last, let data = try? JSONEncoder().encode(merged) else { return }
        last = merged
        context.store.set(data, forKey: Self.key)
    }

    func connect() throws {
        let original = try claudeSettings.read()
        let installed = try ClaudeSettings.installStatusLine(in: original, command: command)
        if installed != original { try claudeSettings.write(installed, replacing: original) }
        readConnection()
    }

    func disconnect() throws {
        guard let original = try claudeSettings.read() else { return readConnection() }
        let removed = try ClaudeSettings.removeStatusLine(from: original, command: command)
        if removed != original { try claudeSettings.write(removed, replacing: original) }
        readConnection()
    }

    /// Connected means that installing the line again would change nothing.
    func readConnection() {
        guard let data = try? claudeSettings.read() else {
            isConnected = false
            return
        }
        isConnected = (try? ClaudeSettings.installStatusLine(in: data, command: command)) == data
    }

    /// After the reset the old number is no longer true.
    private func current(_ window: ClaudeQuota.Window?) -> ClaudeQuota.Window? {
        guard let resetsAt = window?.resetsAt else { return window }
        return context.now() < resetsAt ? window : nil
    }
}
