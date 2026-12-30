import Foundation

@MainActor
final class TerminalModel: ObservableObject {
    /// The keyboard is in the terminal.
    @Published var isFocused = false {
        didSet { if isFocused != oldValue { onFocusChange() } }
    }
    var onFocusChange: () -> Void = {}

    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}
}
