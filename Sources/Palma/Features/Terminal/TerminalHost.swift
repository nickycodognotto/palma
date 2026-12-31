import AppKit
import SwiftUI

/// Shows the view of the session. It fits in one window at a time, so the last tab opened takes it.
struct TerminalHost: NSViewRepresentable {
    let model: TerminalModel
    let session: TerminalSession
    let onTyping: (Bool) -> Void

    func makeNSView(context: Context) -> TerminalHostView {
        TerminalHostView(model: model, terminal: session.view, onTyping: onTyping)
    }

    func updateNSView(_ view: TerminalHostView, context: Context) {
        view.onTyping = onTyping
    }
}

/// Looks after the keyboard around the terminal view.
final class TerminalHostView: NSView {
    private let model: TerminalModel
    private let terminal: NSView
    var onTyping: (Bool) -> Void
    private weak var hostWindow: NSWindow?
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var responder: NSKeyValueObservation?

    init(model: TerminalModel, terminal: NSView, onTyping: @escaping (Bool) -> Void) {
        self.model = model
        self.terminal = terminal
        self.onTyping = onTyping
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            hostWindow = window
            watch(window)
            takeTerminal()
        } else {
            leave()
        }
    }

    override func layout() {
        super.layout()
        fit()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fit()
    }

    /// The other screen took the terminal, or this tab is leaving.
    override func willRemoveSubview(_ subview: NSView) {
        super.willRemoveSubview(subview)
        guard subview === terminal else { return }
        // Later, because this may happen in the middle of a view update. The closure
        // is kept by itself: this view may be going away.
        let report = onTyping
        DispatchQueue.main.async { MainActor.assumeIsolated { report(false) } }
    }

    private func fit() {
        guard terminal.superview === self, bounds.width > 0, bounds.height > 0,
              terminal.frame != bounds else { return }
        terminal.frame = bounds
    }

    private func takeTerminal() {
        if terminal.superview !== self {
            addSubview(terminal)
            fit()
        }
        // Later, when the view has its place in the window.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.takeKeyboard() }
        }
    }

    private func takeKeyboard() {
        guard let window, terminal.superview === self else { return }
        // The panel does not activate the app, it only receives the keys.
        window.makeKey()
        window.makeFirstResponder(terminal)
        updateFocus()
    }

    private func updateFocus() {
        let window = terminal.window
        model.isFocused = window?.isKeyWindow == true && window?.firstResponder === terminal
    }

    /// After the window has finished changing.
    private nonisolated func updateFocusLater() {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.updateFocus() }
        }
    }

    private func watch(_ window: NSWindow) {
        stopWatching()
        responder = window.observe(\.firstResponder) { [weak self] _, _ in self?.updateFocusLater() }
        observers = [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification].map {
            NotificationCenter.default.addObserver(forName: $0, object: window, queue: .main) { [weak self] _ in
                self?.updateFocusLater()
            }
        }
        // The library does not let its key and mouse methods be overridden.
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            let isDone = MainActor.assumeIsolated { self?.handle(event) ?? false }
            return isDone ? nil : event
        }
    }

    private func stopWatching() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers = []
        responder = nil
    }

    /// True when the key was answered here and must go no further.
    private func handle(_ event: NSEvent) -> Bool {
        guard let window, event.window === window else { return false }
        if event.type == .leftMouseDown {
            if bounds.contains(convert(event.locationInWindow, from: nil)) { takeTerminal() }
            return false
        }
        guard terminal.superview === self, window.firstResponder === terminal else { return false }
        let flags = event.modifierFlags
        let key = event.charactersIgnoringModifiers?.lowercased()
        // Return, Enter of the number pad and Control+C end the line.
        if event.keyCode == 36 || event.keyCode == 76 || (flags.contains(.control) && key == "c") {
            onTyping(false)
        } else if flags.isDisjoint(with: [.command, .control]) || (flags.contains(.command) && key == "v") {
            onTyping(true)
        }
        // Before the menus and the views, which may keep a shortcut for themselves.
        switch TerminalKeys.action(for: event) {
        case .send(let bytes): model.session?.send(String(decoding: bytes, as: UTF8.self))
        case .clear: model.session?.clear()
        case nil: return false
        }
        return true
    }

    private func leave() {
        stopWatching()
        guard let old = hostWindow else { return }
        hostWindow = nil
        let hadKeyboard = old.firstResponder === terminal
        if terminal.superview === self { terminal.removeFromSuperview() }
        DispatchQueue.main.async { [model, terminal, weak old] in
            MainActor.assumeIsolated {
                let window = terminal.window
                model.isFocused = window?.isKeyWindow == true && window?.firstResponder === terminal
                // A panel with nothing to type into would keep swallowing the keys of the
                // app in front. Leaving the screen for an instant gives them back.
                guard hadKeyboard, let panel = old as? NotchPanel, panel.isKeyWindow,
                      panel.firstResponder === panel || panel.firstResponder === terminal else { return }
                panel.orderOut(nil)
                panel.orderFrontRegardless()
            }
        }
    }
}
