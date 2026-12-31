import AppKit
import SwiftUI
import Testing
@testable import Palma

@MainActor @Test func theSettingsOpenInTheMiddle() async throws {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    let store = UserDefaults(suiteName: name)!
    let features = Features(context: FeatureContext(folder: folder, store: store, uptime: { 0 }, home: folder))
    let view = SettingsView(state: AppState(preferences: features.context.preferences), features: features,
                            lockStore: store) {}
    let window = NSWindow(contentViewController: NSHostingController(rootView: view))
    window.styleMask = [.titled, .closable]
    window.isReleasedWhenClosed = false
    window.alphaValue = 0
    AppDelegate.center(window)
    let before = window.frame
    window.orderFront(nil)
    defer { window.orderOut(nil) }
    try await Task.sleep(for: .milliseconds(500))
    // Showing it changes nothing.
    #expect(window.frame == before, "\(window.frame) \(before)")
    let area = try #require(window.screen?.visibleFrame)
    #expect(window.frame.width >= 720 && window.frame.height >= 660)
    #expect(abs(window.frame.midX - area.midX) < 1)
    #expect(window.frame.maxY <= area.maxY && window.frame.minY >= area.minY)
}
