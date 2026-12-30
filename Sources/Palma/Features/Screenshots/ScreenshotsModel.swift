import Foundation

@MainActor
final class ScreenshotsModel: ObservableObject {
    private let context: FeatureContext
    private let tray: TrayModel

    init(context: FeatureContext, tray: TrayModel) {
        self.context = context
        self.tray = tray
    }

    func start() {}

    func preferencesChanged() {}
}
