import Foundation

/// Placeholder until the feature is built.
@MainActor
final class AgentsModel: ObservableObject {
    private let context: FeatureContext
    var onWorkingChange: (Bool) -> Void = { _ in }

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
}
