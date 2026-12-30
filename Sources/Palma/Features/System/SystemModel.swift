import Foundation

/// Placeholder until the feature is built.
@MainActor
final class SystemModel: ObservableObject {
    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
}
