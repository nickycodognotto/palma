import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let features = Features(context: FeatureContext(folder: FeatureContext.defaultFolder, store: .standard))
    private lazy var state = AppState(preferences: features.context.preferences)
    private var notch: NotchController?
    private var battery: BatteryMonitor?
    private var lockScreen: LockController?
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch = NotchController(state: state, features: features) { [weak self] in self?.showSettings() }
        battery = BatteryMonitor { [weak self, state, features] status in
            state.battery = status
            features.power.changed(to: status)
            self?.lockScreen?.battery = status
        }
        lockScreen = LockController(store: .standard, music: features.music)
        lockScreen?.battery = state.battery
        addStatusItem()
        // Last, so everything a model reports already has somewhere to go.
        features.start()
    }

    private func addStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "hand.raised.fill", accessibilityDescription: "Palma")
        item.button?.setAccessibilityLabel("Palma")

        let menu = NSMenu()
        let settings = NSMenuItem(title: "Ajustes…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Sair do Palma", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let view = SettingsView(state: state, features: features, lockStore: .standard) { [weak self] in self?.notch?.preferencesChanged() }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Ajustes do Palma"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        guard let window = settingsWindow else { return }
        if !window.isVisible { Self.center(window) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        Task { await features.updates.settingsOpened() }
    }

    /// In the middle of the screen with the pointer. A new window has no size until its content
    /// is measured: centering it before that left the title bar out of reach.
    static func center(_ window: NSWindow) {
        if let content = window.contentViewController?.view {
            content.layoutSubtreeIfNeeded()
            window.setContentSize(content.fittingSize)
        }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(x: area.midX - size.width / 2,
                                      // The title bar always stays inside.
                                      y: min(area.midY - size.height / 2, area.maxY - size.height)))
    }
}
