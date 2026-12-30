import Foundation

@MainActor
final class SoundModel: ObservableObject {
    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
}
