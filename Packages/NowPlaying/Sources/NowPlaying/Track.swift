import Foundation

/// The track known from the player, as of its last report.
public struct Track: Equatable, Sendable {
    public let title: String
    public let artist: String
    public let album: String
    /// Bundle identifier of the player, or of the app that owns it.
    public let app: String
    public internal(set) var isPlaying: Bool
    /// Length in seconds, if the player reports one.
    public let duration: Double?
    public let artwork: Data?

    /// Position in seconds at `timestamp`.
    let position: Double
    let timestamp: Date?

    /// Position in seconds at `date`, never past `duration`.
    public func elapsed(at date: Date) -> Double {
        var seconds = position
        if isPlaying, let timestamp {
            seconds += max(0, date.timeIntervalSince(timestamp))
        }
        if let duration {
            seconds = min(seconds, duration)
        }
        return max(0, seconds)
    }
}
