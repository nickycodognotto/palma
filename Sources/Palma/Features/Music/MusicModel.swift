import AppKit
import ImageIO
import NowPlaying

/// What can be asked of the player. The numbers are the ones of MediaRemote.
enum MusicCommand: Int, Sendable { case toggle = 2, next = 4, previous = 5 }

/// The music of any player, as reported by `mediaremote-adapter`.
@MainActor
final class MusicModel: ObservableObject, LockMusic {
    /// The last track, even paused or with the player closed.
    @Published private(set) var playing: Track?
    /// The same track with its cover decoded.
    private(set) var track: LockTrack?
    var onChange: () -> Void = {}
    /// The tests replace it.
    var send: (MusicCommand) -> Void = { _ in }

    private var reader = TrackReader()
    private var stream: MusicStream?
    private var quitObserver: NSObjectProtocol?
    private var artwork: Data?
    private var cover: CGImage?

    /// Nothing is saved, so the context is not kept.
    init(context: FeatureContext) {}

    func start() {
        guard stream == nil, let adapter = MusicAdapter.find() else { return }
        send = { command in
            try? adapter.process(["send", String(command.rawValue)]).run()
        }
        let stream = MusicStream(adapter: adapter) { [weak self] track in
            MainActor.assumeIsolated { self?.show(track) }
        }
        self.stream = stream
        quitObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: nil
        ) { _ in stream.stop() }
        stream.start()
    }

    /// Applies one line of the stream.
    func read(line: String) {
        reader.read(line: line)
        if let track = reader.track { show(track) }
    }

    func playPause() { send(.toggle) }
    func next() { send(.next) }
    func previous() { send(.previous) }

    private func show(_ new: Track) {
        guard new != playing else { return }
        // A browser or a messenger leaves no music: the buttons would act on it.
        guard Self.isMusic(new.app) else { return clear() }
        if new.artwork != artwork {
            artwork = new.artwork
            cover = new.artwork.flatMap(Self.image)
            track = nil
        }
        // Built again only when what it shows changes: its colors come from the cover.
        if let current = track, current.title == new.title, current.artist == new.artist {
            track?.isPlaying = new.isPlaying
        } else {
            track = LockTrack(title: new.title, artist: new.artist, cover: cover, isPlaying: new.isPlaying)
        }
        track?.duration = new.duration ?? 0
        track?.elapsed = { new.elapsed(at: $0) }
        playing = new
        onChange()
    }

    private func clear() {
        guard playing != nil else { return }
        artwork = nil
        cover = nil
        track = nil
        playing = nil
        onChange()
    }

    private static func isMusic(_ app: String) -> Bool {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app)
        let category = url.flatMap(Bundle.init(url:))?.object(forInfoDictionaryKey: "LSApplicationCategoryType")
        return MusicApps.isMusic(app, isInstalled: url != nil, category: category as? String)
    }

    /// Decoded now, and no larger than the lock screen needs.
    private static func image(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 1024,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
