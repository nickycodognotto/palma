import AppKit
import SwiftUI
import Preferences

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let state = AppState(preferences: Preferences(store: .standard))
    private var notch: NotchController?
    private var battery: BatteryMonitor?
    private var lockScreen: LockController?
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        battery = BatteryMonitor { [state] status in state.battery = status }
        notch = NotchController(state: state) { [weak self] in self?.showSettings() }
        lockScreen = LockController(store: .standard, music: NoMusic())
        addStatusItem()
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
            let view = SettingsView(state: state, lockStore: .standard) { [weak self] in self?.notch?.preferencesChanged() }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Ajustes do Palma"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
