import Foundation

@MainActor
final class QuotaModel: ObservableObject {
    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func receive(_ payload: Data) {}
}
