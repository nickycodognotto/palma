import AppKit
import SwiftUI
import Geometry
import NotchState

/// One panel per screen, and the events that move their notches.
@MainActor
final class NotchController {
    private struct Screen {
        let panel: NotchPanel
        let model: NotchModel
        var frame: CGRect
        var isPointerInside = false
    }

    private static let panelSize = CGSize(width: 814, height: 380)

    private let state: AppState
    private let features: Features
    private let openSettings: () -> Void
    private var screens: [CGDirectDisplayID: Screen] = [:]
    private var monitors: [Any] = []
    private var isDragging = false
    private var hasActivity = false
    private lazy var escape = EscapeKey { [weak self] in self?.broadcast(.escape) }

    init(state: AppState, features: Features, openSettings: @escaping () -> Void) {
        self.state = state
        self.features = features
        self.openSettings = openSettings
        // Before the screens, so nothing reported meanwhile is lost.
        connectFeatures()
        updateScreens()
        observeScreens()
        observeInput()
        updateCapsLock()
    }

    /// The settings window changed tabs or switches.
    func preferencesChanged() {
        state.reload()
        features.preferencesChanged()
        updateCapsLock(force: true)
    }

    // MARK: Features

    private func connectFeatures() {
        features.notices.onShown = { [weak self] in self?.noticeShown() }
        features.notices.onEnded = { [weak self] in self?.broadcast(.noticeEnded) }
        features.tray.onDrag = { [weak self] isDragging in self?.dragChanged(isDragging) }
        features.activity.onChange = { [weak self] hasActivity in
            self?.hasActivity = hasActivity
            self?.broadcast(.activity(hasActivity))
        }
        features.volume.onChange = { [weak self] in self?.broadcast(.volumeChanged) }
        features.context.openTab = { [weak self] tab in self?.open(tab) }
        features.terminal.onFocusChange = { [weak self] in self?.updateEscape() }
    }

    private func noticeShown() {
        for screen in screens.values {
            // Read each time: showing on one screen may already bring the next notice.
            if let notice = features.notices.current { screen.model.show(notice) }
        }
    }

    private func dragChanged(_ isDragging: Bool) {
        self.isDragging = isDragging
        updatePaused()
        if isDragging {
            screenUnderPointer?.model.send(.dragBegan)
        } else {
            broadcast(.dragEnded)
        }
    }

    private func open(_ tab: NotchTab) {
        guard state.show(tab) else { return }
        screenUnderPointer?.model.openNow()
    }

    /// Typing and dragged files hold new notices back.
    private func updatePaused() {
        features.notices.setPaused(isDragging || screens.values.contains { $0.model.isTyping })
    }

    /// The pointer over a notice keeps it on screen.
    private func updateHovering() {
        features.notices.setHovering(screens.values.contains { $0.model.mode == .notice && $0.isPointerInside })
    }

    // MARK: Screens

    private func observeScreens() {
        let update: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.updateScreens() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main, using: update)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                                          object: nil, queue: .main, using: update)
    }

    private func updateScreens() {
        var seen: Set<CGDirectDisplayID> = []
        for screen in NSScreen.screens {
            let id = screen.displayID
            seen.insert(id)
            let info = ScreenInfo(screen)
            let width = min(Self.panelSize.width, screen.frame.width)
            let panelFrame = CGRect(x: screen.frame.midX - width / 2,
                                    y: screen.frame.maxY - Self.panelSize.height,
                                    width: width, height: Self.panelSize.height)
            if let existing = screens[id] {
                if existing.model.screen != info { existing.model.screen = info }
                existing.panel.setFrame(panelFrame, display: true)
                screens[id]?.frame = screen.frame
            } else {
                screens[id] = makeScreen(id: id, info: info, frame: screen.frame, panelFrame: panelFrame)
            }
        }
        for (id, screen) in screens where !seen.contains(id) {
            screen.panel.close()
            screens[id] = nil
        }
        updateEscape()
        updatePaused()
        updateHovering()
        // A screen unplugged with its notch open never reports that it closed.
        restoreTabIfClosed()
    }

    private func makeScreen(id: CGDirectDisplayID, info: ScreenInfo, frame: CGRect, panelFrame: CGRect) -> Screen {
        let model = NotchModel(screen: info, tab: state.selectedTab)
        let actions = NotchActions(
            open: { [weak model] in model?.openNow() },
            select: { [weak self] tab in self?.state.select(tab) },
            settings: { [weak self, weak model] in
                model?.send(.escape)
                self?.openSettings()
            },
            typing: { [weak model] tab, isTyping in model?.setTyping(isTyping, in: tab) })
        let panel = NotchPanel()
        let view = NotchHostingView(rootView: NotchRootView(model: model, state: state,
                                                            features: features, actions: actions))
        view.sizingOptions = []
        panel.contentView = view
        panel.setFrame(panelFrame, display: true)
        panel.orderFrontRegardless()
        model.onModeChange = { [weak self] in
            self?.updateEscape()
            // The shape changed under a pointer that may not have moved.
            self?.updatePointer(on: id)
            self?.updateHovering()
            self?.restoreTabIfClosed()
        }
        model.onTypingChange = { [weak self] in self?.updatePaused() }
        if state.isCapsLockOn && state.preferences.isOn(.noticeCapsLock) {
            model.send(.capsLock(true))
        }
        // A screen plugged in later shows what the others show.
        if hasActivity { model.send(.activity(true)) }
        if let notice = features.notices.current { model.show(notice) }
        return Screen(panel: panel, model: model, frame: frame)
    }

    // MARK: Pointer and keys

    private func observeInput() {
        let pointer: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .rightMouseDown,
                                              .leftMouseDragged, .leftMouseUp]
        let handle: (NSEvent) -> Void = { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                // Checked on pointer events too, in case macOS withholds the key events.
                self.updateCapsLock()
                if event.type == .leftMouseDragged, let screen = self.screenUnderPointer {
                    self.features.tray.pointerDragged(at: NSEvent.mouseLocation, on: screen.frame)
                } else if event.type == .leftMouseUp {
                    self.features.tray.pointerReleased()
                }
                if event.type != .flagsChanged {
                    for id in Array(self.screens.keys) { self.updatePointer(on: id) }
                    self.updateHovering()
                }
                if event.type == .leftMouseDown || event.type == .rightMouseDown {
                    self.closeAwayFromPointer()
                }
            }
        }
        let mask = pointer.union(.flagsChanged)
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handle) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { handle($0); return $0 }) {
            monitors.append(local)
        }
    }

    /// A press outside an open notch closes it at once. This is also how the
    /// pointer closes one that VoiceOver opened, since it never entered it.
    private func closeAwayFromPointer() {
        for screen in screens.values where screen.model.mode == .open && !isPointer(over: screen) {
            screen.model.send(.escape)
        }
    }

    private var screenUnderPointer: Screen? {
        let point = NSEvent.mouseLocation
        // Both edges count, as in `isPointer(over:)`.
        return screens.values.first { screen in
            point.x >= screen.frame.minX && point.x <= screen.frame.maxX
                && point.y >= screen.frame.minY && point.y <= screen.frame.maxY
        } ?? screens[CGMainDisplayID()]
    }

    /// A tab opened by a notice lasts only while a notch is open.
    private func restoreTabIfClosed() {
        if !screens.values.contains(where: { $0.model.isOpen }) { state.restoreTab() }
    }

    private func isPointer(over screen: Screen) -> Bool {
        let notch = NotchLayout.frame(for: screen.model.mode, on: screen.model.screen,
                                      tab: state.selectedTab, notice: screen.model.notice)
        let point = NSEvent.mouseLocation
        let left = screen.frame.minX + notch.x
        // Both edges count: at the very top of the screen the pointer is on `maxY`.
        return point.x >= left && point.x <= left + notch.width
            && point.y <= screen.frame.maxY && point.y >= screen.frame.maxY - notch.height
    }

    private func updatePointer(on id: CGDirectDisplayID) {
        guard let screen = screens[id] else { return }
        let isInside = isPointer(over: screen)
        screen.panel.ignoresMouseEvents = !isInside
        guard isInside != screen.isPointerInside else { return }
        screens[id]?.isPointerInside = isInside
        if !isInside {
            screen.model.send(.pointerExited)
        } else if state.preferences.isOn(.openOnHover) || screen.model.mode == .open {
            screen.model.send(.pointerEntered)
        }
    }

    private func updateCapsLock(force: Bool = false) {
        let isOn = NSEvent.modifierFlags.contains(.capsLock)
        guard force || isOn != state.isCapsLockOn else { return }
        state.isCapsLockOn = isOn
        broadcast(.capsLock(isOn && state.preferences.isOn(.noticeCapsLock)))
    }

    private func broadcast(_ event: NotchEvent) {
        for screen in screens.values { screen.model.send(event) }
    }

    private func updateEscape() {
        // The programs of the terminal use Escape.
        escape.isEnabled = !features.terminal.isFocused && screens.values.contains { $0.model.mode == .open }
    }
}
