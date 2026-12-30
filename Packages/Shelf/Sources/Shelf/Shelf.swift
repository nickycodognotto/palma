import Foundation

/// Files kept at hand, newest first. Only references (bookmarks) are saved:
/// the files themselves are never copied, moved or deleted.
public final class Shelf: @unchecked Sendable {
    private struct Entry {
        var bookmark: Data
        var url: URL
    }

    private let store: URL
    private let lock = NSLock()
    private var entries: [Entry] = []

    public init(store: URL) {
        self.store = store
        let saved = (try? JSONDecoder().decode([Data].self, from: Data(contentsOf: store))) ?? []
        // The URL is filled in by `refresh`, which drops what cannot be resolved.
        entries = saved.map { Entry(bookmark: $0, url: store) }
        refresh()
    }

    public var files: [URL] {
        lock.withLock { entries.map(\.url) }
    }

    /// Puts the files on top, in the order given. Files that do not exist are ignored.
    public func add(_ urls: [URL]) {
        lock.withLock {
            var added: [Entry] = []
            for url in urls.map({ $0.resolvingSymlinksInPath() }) {
                guard !added.contains(where: { $0.url.path == url.path }),
                      let bookmark = try? url.bookmarkData() else { continue }
                added.append(Entry(bookmark: bookmark, url: url))
            }
            guard !added.isEmpty else { return }
            let paths = Set(added.map(\.url.path))
            entries = added + entries.filter { !paths.contains($0.url.path) }
            save()
        }
    }

    public func remove(_ url: URL) {
        let path = url.resolvingSymlinksInPath().path
        lock.withLock {
            let count = entries.count
            entries.removeAll { $0.url.path == path }
            if entries.count != count { save() }
        }
    }

    /// Follows renamed and moved files and drops the ones that no longer exist.
    public func refresh() {
        lock.withLock {
            let before = entries.map(\.bookmark)
            var paths = Set<String>()
            entries = entries.compactMap { entry in
                guard let current = Self.resolve(entry.bookmark),
                      paths.insert(current.url.path).inserted else { return nil }
                return current
            }
            if entries.map(\.bookmark) != before { save() }
        }
    }

    private static func resolve(_ bookmark: Data) -> Entry? {
        var isStale = false
        // Never shows a dialog or mounts a network volume just to list a file.
        guard let found = try? URL(resolvingBookmarkData: bookmark,
                                   options: [.withoutUI, .withoutMounting],
                                   bookmarkDataIsStale: &isStale) else { return nil }
        let url = found.resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let renewed = isStale ? try? url.bookmarkData() : nil
        return Entry(bookmark: renewed ?? bookmark, url: url)
    }

    /// Call with the lock held. A failed write keeps the list in memory.
    private func save() {
        try? FileManager.default.createDirectory(at: store.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries.map(\.bookmark)).write(to: store, options: .atomic)
    }
}
