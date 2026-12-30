import AppKit
import ImageIO

enum Wallpaper {
    /// The wallpaper of a screen, no larger than it. Nil when macOS does not give a picture.
    ///
    /// Reads away from the main thread: the file may be in a folder that asks for permission.
    @MainActor
    static func load(for screen: NSScreen) async -> CGImage? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let side = max(screen.frame.width, screen.frame.height) * screen.backingScaleFactor
        return await Task.detached(priority: .userInitiated) { read(url, side: side) }.value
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
