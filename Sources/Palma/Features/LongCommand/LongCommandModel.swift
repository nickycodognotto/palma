import Foundation

@MainActor
final class LongCommandModel: ObservableObject {
    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func receive(text: String, seconds: Double, status: Int) {}
}
