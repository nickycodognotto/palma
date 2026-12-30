import AppKit
import Clipboard

/// The history of what was copied. Only the pinned items are saved.
@MainActor
final class ClipsModel: NSObject, ObservableObject {
    private static let imageLimit = 10 * 1024 * 1024

    private let context: FeatureContext
    private let pasteboard: NSPasteboard
    private var lastChangeCount: Int
    private var timer: Timer?
    private var isStarted = false
    private var isScreenLocked = false
    private var isDisplayAsleep = false
    private var isTabHidden = false

    @Published private(set) var history = ClipHistory()
    @Published var query = ""
    /// The user told macOS not to let Palma read what other apps copy.
    @Published private(set) var isAccessDenied = false

    private var file: URL { context.folder.appendingPathComponent("clips.json") }
    private var temporaryFile: URL { context.folder.appendingPathComponent("clips.json.tmp") }

    init(context: FeatureContext, pasteboard: NSPasteboard = .general) {
        self.context = context
        self.pasteboard = pasteboard
        // What was copied before the app opened stays out.
        lastChangeCount = pasteboard.changeCount
        super.init()
        load()
    }

    /// The search applied, pinned items first, each group in the order of the history.
    var visible: [ClipItem] {
        let found = history.search(query)
        return found.filter(\.pinned) + found.filter { !$0.pinned }
    }

    // MARK: Actions

    @discardableResult
    func setPinned(_ pinned: Bool, _ item: ClipItem) -> Bool {
        change { $0.setPinned(pinned, id: item.id) }
    }

    func copy(_ item: ClipItem) {
        // Keeps what was copied since the last look, which is about to be replaced.
        if timer != nil { checkPasteboard() }
        pasteboard.clearContents()
        switch item.content {
        case .text(let text): pasteboard.setString(text, forType: .string)
        case .image(let data): pasteboard.setData(data, forType: .png)
        }
        lastChangeCount = pasteboard.changeCount
        change { $0.add(item.content, types: []) }
    }

    func remove(_ item: ClipItem) {
        change { $0.remove(id: item.id) }
    }

    /// Keeps the pinned items.
    func clear() {
        change { $0.clear() }
    }

    // MARK: Pasteboard

    /// Keeps the content of the pasteboard if it changed since the last look.
    func checkPasteboard() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        refreshAccess()
        guard !isAccessDenied, let content = readContent() else { return }
        // Something else may have been copied while reading, such as a password.
        guard pasteboard.changeCount == count else { return }
        change { $0.add(content, types: []) }
    }

    func refreshAccess() {
        var denied = false
        if #available(macOS 15.4, *) {
            denied = pasteboard.accessBehavior == .alwaysDeny
        }
        if isAccessDenied != denied { isAccessDenied = denied }
    }

    /// The types are read first: what the history would refuse is never read.
    private func readContent() -> ClipContent? {
        let types = (pasteboard.types ?? []) + (pasteboard.pasteboardItems ?? []).flatMap(\.types)
        var probe = ClipHistory()
        probe.add(.text("probe"), types: types.map(\.rawValue))
        // Files copied in the Finder also carry their names and icons.
        guard !probe.items.isEmpty, !types.contains(.fileURL) else { return nil }

        if types.contains(.string), let text = pasteboard.string(forType: .string),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .text(text)
        }
        var png: Data?
        if types.contains(.png) {
            png = pasteboard.data(forType: .png)
        } else if types.contains(.tiff), let tiff = pasteboard.data(forType: .tiff) {
            png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        }
        guard let png, png.count <= Self.imageLimit else { return nil }
        return .image(png)
    }

    // MARK: Disk

    /// Every change of the history goes through here, so the file never falls behind.
    @discardableResult
    private func change<Result>(_ body: (inout ClipHistory) -> Result) -> Result {
        var changed = history
        let result = body(&changed)
        guard changed != history else { return result }
        let before = history.items.filter(\.pinned)
        history = changed
        let after = changed.items.filter(\.pinned)
        if before != after {
            // An old file must not keep what was unpinned or removed.
            if !save(), !Set(before.map(\.id)).isSubset(of: after.map(\.id)) {
                try? FileManager.default.removeItem(at: file)
            }
        }
        return result
    }

    private func load() {
        // Left behind if the app stopped in the middle of saving.
        try? FileManager.default.removeItem(at: temporaryFile)
        guard let data = try? Data(contentsOf: file),
              var saved = try? JSONDecoder().decode(ClipHistory.self, from: data) else { return }
        saved.clear()
        history = saved
    }

    /// Writes the pinned items to a file that only the user can read, then puts it in place.
    private func save() -> Bool {
        var pinned = history
        pinned.clear()
        guard let data = try? JSONEncoder().encode(pinned) else { return false }
        try? FileManager.default.createDirectory(at: context.folder, withIntermediateDirectories: true)

        let temporary = temporaryFile.path
        unlink(temporary)
        let descriptor = open(temporary, O_WRONLY | O_CREAT | O_EXCL, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { return false }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        do {
            try handle.write(contentsOf: data)
            try handle.synchronize()
            try handle.close()
        } catch {
            unlink(temporary)
            return false
        }
        guard rename(temporary, file.path) == 0 else {
            unlink(temporary)
            return false
        }
        return true
    }

    // MARK: Watching

    /// macOS does not tell when something is copied, so the change count is compared every second.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        isDisplayAsleep = CGDisplayIsAsleep(CGMainDisplayID()) != 0
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        isScreenLocked = session?["CGSSessionScreenIsLocked"] as? Bool ?? false
        isTabHidden = !context.preferences.visibleTabs.contains(.tray)

        let lock = DistributedNotificationCenter.default()
        lock.addObserver(self, selector: #selector(screenLocked), name: .init("com.apple.screenIsLocked"),
                         object: nil, suspensionBehavior: .deliverImmediately)
        lock.addObserver(self, selector: #selector(screenUnlocked), name: .init("com.apple.screenIsUnlocked"),
                         object: nil, suspensionBehavior: .deliverImmediately)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(displaySlept),
                              name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke),
                              name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: UserDefaults.didChangeNotification, object: context.store)
        updateTimer()
    }

    @objc private func screenLocked() {
        isScreenLocked = true
        updateTimer()
    }

    @objc private func screenUnlocked() {
        isScreenLocked = false
        updateTimer()
    }

    @objc private func displaySlept() {
        isDisplayAsleep = true
        updateTimer()
    }

    @objc private func displayWoke() {
        isDisplayAsleep = false
        updateTimer()
    }

    /// `UserDefaults` may post this away from the main thread.
    @objc nonisolated private func settingsChanged() {
        Task { @MainActor [weak self] in self?.tabVisibilityChanged() }
    }

    private func tabVisibilityChanged() {
        let hidden = !context.preferences.visibleTabs.contains(.tray)
        guard hidden != isTabHidden else { return }
        isTabHidden = hidden
        // What was copied while the tray was off stays out.
        if !hidden { lastChangeCount = pasteboard.changeCount }
        updateTimer()
    }

    private func updateTimer() {
        guard !isScreenLocked, !isDisplayAsleep, !isTabHidden else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPasteboard() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
