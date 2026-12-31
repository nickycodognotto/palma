import AppKit
import CryptoKit
import ImageIO

struct Wallpaper {
    let image: CGImage
    /// For what is translucent over it.
    let soft: CGImage?

    /// The wallpaper of a screen, no larger than it. Nil when macOS does not give a picture.
    ///
    /// Reads away from the main thread: the file may be in a folder that asks for permission.
    @MainActor
    static func load(for screen: NSScreen) async -> Wallpaper? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let side = max(screen.frame.width, screen.frame.height) * screen.backingScaleFactor
        return await Task.detached(priority: .userInitiated) {
            (read(url, side: side) ?? cachedCopy(of: url).flatMap { read($0, side: side) }).map { Wallpaper(image: $0, soft: $0.softened()) }
        }.value
    }

    /// The copy that macOS keeps of the wallpaper, for when the chosen file was moved or deleted.
    /// Its name starts with the SHA-256 of the path of that file.
    static func cachedCopy(of url: URL) -> URL? {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appending(path:
            "Library/Containers/com.apple.wallpaper.agent/Data/Library/Caches/com.apple.wallpaper.caches/extension-com.apple.wallpaper.extension.image")
        let prefix = SHA256.hash(data: Data(url.path(percentEncoded: false).utf8)).map { String(format: "%02x", $0) }.joined()
        let key = URLResourceKey.contentModificationDateKey
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [key])) ?? []
        func date(_ file: URL) -> Date {
            (try? file.resourceValues(forKeys: [key]).contentModificationDate) ?? .distantPast
        }
        // One for each size of screen: the newest is the one in use.
        return files.filter { $0.lastPathComponent.hasPrefix(prefix) }.max { date($0) < date($1) }
    }

    private static func read(_ url: URL, side: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
