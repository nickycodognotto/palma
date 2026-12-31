import Foundation

/// Follows the lines printed by `mediaremote-adapter` in stream mode.
public struct TrackReader: Sendable {
    public private(set) var track: Track?
    private var fields = Fields()

    public init() {}

    /// Applies one line of the stream. Lines that are not data are ignored.
    public mutating func read(line: String) {
        guard
            let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)),
            let message = object as? [String: Any],
            message["type"] as? String == "data",
            let isDiff = message["diff"] as? Bool,
            let payload = message["payload"] as? [String: Any]
        else { return }

        if !isDiff { fields = Fields() }
        fields.apply(payload)

        if let current = fields.track {
            track = current
        } else {
            track?.isPlaying = false
        }
    }
}

/// What the player has reported so far, merged across diffs.
private struct Fields: Sendable {
    var title: String?
    var artist: String?
    var album: String?
    var app: String?
    /// The app that owns the one playing, when it is a helper.
    var owner: String?
    var isPlaying: Bool?
    var duration: Double?
    var position: Double?
    var timestamp: Date?
    var artwork: Data?

    /// Changes only the keys present in `payload`; a null value clears the field.
    mutating func apply(_ payload: [String: Any]) {
        func update<Value>(_ field: inout Value?, _ key: String, _ convert: (Any) -> Value?) {
            if let raw = payload[key] { field = convert(raw) }
        }
        let text: (Any) -> String? = { $0 as? String }
        let number: (Any) -> Double? = { ($0 as? NSNumber)?.doubleValue }

        update(&title, "title", text)
        update(&artist, "artist", text)
        update(&album, "album", text)
        update(&app, "bundleIdentifier", text)
        update(&owner, "parentApplicationBundleIdentifier", text)
        update(&isPlaying, "playing") { $0 as? Bool }
        update(&duration, "duration", number)
        update(&position, "elapsedTime", number)
        update(&timestamp, "timestamp") { ($0 as? String).flatMap(Self.date) }
        update(&artwork, "artworkData") {
            ($0 as? String).flatMap { Data(base64Encoded: $0, options: .ignoreUnknownCharacters) }
        }
    }

    /// `nil` while there is no title.
    var track: Track? {
        guard let title, !title.isEmpty else { return nil }
        return Track(
            title: title,
            artist: artist ?? "",
            album: album ?? "",
            app: owner ?? app ?? "",
            isPlaying: isPlaying ?? false,
            duration: duration,
            artwork: artwork,
            position: position ?? 0,
            timestamp: timestamp
        )
    }

    /// ISO 8601, with or without fractions of a second.
    private static func date(_ text: String) -> Date? {
        (try? Date(text, strategy: .iso8601))
            ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }
}
