import Foundation

/// Placeholder until the feature is built.
@MainActor
final class TrayModel: ObservableObject {
    private let context: FeatureContext
    /// Files are being dragged near the notch, or stopped being.
    var onDrag: (Bool) -> Void = { _ in }

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}

    /// The pointer moved with the button down, over the screen with this frame.
    func pointerDragged(at point: NSPoint, on screen: NSRect) {}
    func pointerReleased() {}
}
