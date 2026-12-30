import AppKit

/// A program running in a terminal, and the view that shows it.
@MainActor
protocol TerminalSession: AnyObject {
    var view: NSView { get }
    /// Called when the program ends by itself. Set after that, it is called at once.
    var onEnd: () -> Void { get set }
    func send(_ text: String)
    func stop()
}
