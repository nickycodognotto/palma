import Foundation
import Notices
import Shelf

/// Keeps in the tray the screenshots that macOS saves. The files are only read.
@MainActor
final class ScreenshotsModel: ObservableObject {
    private let context: FeatureContext
    private let tray: TrayModel
    /// Given by the caller; without it, the folder is the one of macOS.
    private let fixedFolder: URL?
    private var folder: URL

    /// The names of the last read. Nil before the first one.
    private var known: Set<String>?
    /// The folder those names came from.
    private var knownFolder: FolderIdentity?

    private var isStarted = false
    private var watcher: DispatchSourceFileSystemObject?
    private var watched: FolderIdentity?

    /// The last notice and how many screenshots its title counts.
    private var noticeID: String?
    private var noticeCount = 0

    /// `folder` nil: the folder where macOS saves the screenshots.
    init(context: FeatureContext, tray: TrayModel, folder: URL? = nil) {
        self.context = context
        self.tray = tray
        fixedFolder = folder
        self.folder = folder ?? Self.systemFolder(home: context.home)
    }

    func start() {
        isStarted = true
        scan()
    }

    func stop() {
        isStarted = false
        unwatch()
        known = nil
    }

    func preferencesChanged() {
        let current = fixedFolder ?? Self.systemFolder(home: context.home)
        if current != folder {
            folder = current
            unwatch()
            known = nil
        }
        if isStarted || !isOn { scan() }
    }

    func scan() {
        // Turned off, the folder is not even opened, so macOS does not ask for permission.
        guard isOn else {
            unwatch()
            known = nil
            return
        }
        // Watching begins before reading, so nothing falls between the two.
        if isStarted { watch() }
        guard let identity = FolderIdentity(folder),
              let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path)
        else { return }
        // In another folder under the same path, every name would look new.
        let previous = identity == knownFolder ? known : nil
        known = Set(names)
        knownFolder = identity
        guard let previous else { return }
        keep(screenshots(Set(names).subtracting(previous)))
    }

    private var isOn: Bool { context.preferences.isOn(.screenshotsInTray) }

    /// The screenshots among the names, in the order they were taken.
    private func screenshots(_ names: Set<String>) -> [URL] {
        names.filter { !$0.hasPrefix(".") }
            .map { folder.appendingPathComponent($0) }
            .filter(Self.isScreenshot)
            .map { url in
                (url: url, date: (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast)
            }
            .sorted { ($0.date, $0.url.lastPathComponent) < ($1.date, $1.url.lastPathComponent) }
            .map(\.url)
    }

    /// The attribute marks a screenshot in any language.
    private static func isScreenshot(_ url: URL) -> Bool {
        Screenshots.isScreenshot(fileName: url.lastPathComponent)
            || getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) >= 0
    }

    /// Oldest first, so the newest ends on top of the tray.
    private func keep(_ urls: [URL]) {
        for url in urls {
            tray.keep([url])
            post()
        }
    }

    /// One notice for each screenshot; the group makes the line join them.
    private func post() {
        let isJoining = noticeID.map { context.notices.contains(id: $0) } ?? false
        noticeCount = isJoining ? noticeCount + 1 : 1
        let id = "screenshot-\(UUID().uuidString)"
        noticeID = id
        let isOne = noticeCount == 1
        let notice = Notice(id: id, source: NoticeSource.tray.rawValue,
                            title: isOne ? "Print guardado" : "\(noticeCount) prints guardados",
                            detail: isOne ? "Já está na Bandeja" : "Já estão na Bandeja",
                            actions: ["Abrir"], group: "screenshots")
        context.notices.post(notice) { [weak context] _ in context?.openTab(.tray) }
    }

    // MARK: Watching

    /// Does nothing while the folder watched is still the one at the path. A folder that is gone
    /// or was replaced is picked up at the next call: there are no retries.
    private func watch() {
        let identity = FolderIdentity(folder)
        if watcher != nil, identity == watched { return }
        unwatch()
        guard identity != nil else { return }
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor,
                                                               eventMask: [.write, .delete, .rename, .revoke],
                                                               queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.scan() }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watcher = source
        watched = identity
    }

    private func unwatch() {
        watcher?.cancel()
        watcher = nil
        watched = nil
    }

    // MARK: The folder of macOS

    /// Where macOS saves the screenshots, or the Desktop. The setting is only read.
    private static func systemFolder(home: URL) -> URL {
        let desktop = home.appendingPathComponent("Desktop", isDirectory: true)
        guard let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location")
        else { return desktop }
        let path = (location as NSString).expandingTildeInPath
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue
        else { return desktop }
        return URL(fileURLWithPath: path, isDirectory: true)
    }
}

/// Tells a folder apart from another one that took its path.
private struct FolderIdentity: Equatable {
    private let device: dev_t
    private let inode: ino_t

    init?(_ url: URL) {
        var info = stat()
        guard stat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else { return nil }
        device = info.st_dev
        inode = info.st_ino
    }
}
