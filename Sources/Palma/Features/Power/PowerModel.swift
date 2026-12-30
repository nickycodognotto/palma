import Foundation

/// Placeholder until the feature is built.
@MainActor
final class PowerModel: ObservableObject {
    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}

    /// Every reading of the battery. Nil on a Mac without one.
    func changed(to status: BatteryStatus?) {}
}
