import CoreGraphics
import Foundation
import LockScreen

/// The music that is playing or paused.
struct LockTrack {
    let title: String
    let artist: String
    let cover: CGImage?
    var isPlaying: Bool
    let softCover: CGImage?
    /// In seconds. Zero when the player does not say.
    var duration: Double = 0
    var elapsed: @Sendable (Date) -> Double = { _ in 0 }
    /// Neutral when there is no cover.
    let palette: CoverPalette

    init(title: String, artist: String, cover: CGImage?, isPlaying: Bool) {
        self.title = title
        self.artist = artist
        self.cover = cover
        softCover = cover?.softened()
        self.isPlaying = isPlaying
        palette = CoverPalette(pixels: cover?.samples() ?? [])
    }
}

/// What the lock screen needs from a music player.
@MainActor
protocol LockMusic: AnyObject {
    /// Nil when there is no music.
    var track: LockTrack? { get }
    /// Called on every change of `track`.
    var onChange: () -> Void { get set }

    func playPause()
    func next()
    func previous()
}

private extension CGImage {
    /// The colors of a tiny copy of the image. Empty if it cannot be drawn.
    func samples() -> [RGB] {
        let side = 16
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return [] }
        context.interpolationQuality = .medium
        context.draw(self, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = context.data else { return [] }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        return (0..<side * side).map { pixel in
            func part(_ offset: Int) -> Double { Double(bytes[pixel * 4 + offset]) / 255 }
            return RGB(part(0), part(1), part(2))
        }
    }
}
