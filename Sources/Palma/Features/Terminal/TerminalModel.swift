import AppKit

@MainActor
final class TerminalModel: ObservableObject {
    /// The keyboard is in the terminal.
    @Published var isFocused = false {
        didSet { if isFocused != oldValue { onFocusChange() } }
    }
    var onFocusChange: () -> Void = {}

    /// Kept here, with its view, so it survives a closed notch and a change of tab.
    @Published private(set) var session: TerminalSession?
    /// The last program ended by itself.
    @Published private(set) var hasEnded = false
    @Published private(set) var favorites: [String]

    private static let key = "terminal.favorites"
    private static let defaults = ["npm test", "npm run build", "git status", "ls"]

    private let context: FeatureContext
    private let makeSession: @MainActor () -> TerminalSession
    private var isStarted = false

    init(context: FeatureContext,
         makeSession: @escaping @MainActor () -> TerminalSession = { ShellSession() }) {
        self.context = context
        self.makeSession = makeSession
        favorites = context.store.stringArray(forKey: Self.key) ?? Self.defaults
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                               object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func open() {
        guard isStarted, session == nil else { return }
        let new = makeSession()
        hasEnded = false
        session = new
        // After `session`, because an ended program is reported at once.
        new.onEnd = { [weak self, weak new] in
            guard let self, let new, self.session === new else { return }
            self.session = nil
            self.hasEnded = true
            self.isFocused = false
        }
    }

    func run(_ command: String) {
        open()
        session?.send(command + "\r")
    }

    func stop() {
        session?.stop()
        session = nil
        isFocused = false
    }

    func addFavorite(_ command: String) {
        let command = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty, !favorites.contains(command) else { return }
        save(favorites + [command])
    }

    func removeFavorite(_ command: String) {
        save(favorites.filter { $0 != command })
    }

    private func save(_ new: [String]) {
        favorites = new
        context.store.set(new, forKey: Self.key)
    }
}
