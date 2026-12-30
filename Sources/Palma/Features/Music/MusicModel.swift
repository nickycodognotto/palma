import Foundation

/// Placeholder until the feature is built: there is never music.
@MainActor
final class MusicModel: ObservableObject, LockMusic {
    private let context: FeatureContext
    let track: LockTrack? = nil
    var onChange: () -> Void = {}

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
    func playPause() {}
    func next() {}
    func previous() {}
}
