import Foundation

/// Placeholder until the feature is built.
@MainActor
final class DevModel: ObservableObject {
    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
}
