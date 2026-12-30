import Foundation

@MainActor
final class ReviewsModel: ObservableObject {
    private let context: FeatureContext
    private let dev: DevModel

    init(context: FeatureContext, dev: DevModel) {
        self.context = context
        self.dev = dev
    }

    func start() {}
}
