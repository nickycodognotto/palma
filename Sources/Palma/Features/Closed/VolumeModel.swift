import Foundation

/// Placeholder until the feature is built.
@MainActor
final class VolumeModel: ObservableObject {
    private let context: FeatureContext
    /// Shows the volume in the notch.
    var onChange: () -> Void = {}

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
}
