import AppKit
import SwiftUI
import Geometry
import NotchState
import Preferences

/// Draws the notch into PNG files, without opening windows.
@MainActor
enum Renderer {
    /// A Mac without notch and with the menu bar hidden.
    private static let screen = ScreenInfo(width: 1408, height: 881, notchWidth: nil,
                                           notchHeight: 0, menuBarHeight: 0)

    private struct Failure: LocalizedError {
        let errorDescription: String?
    }

    static func render(into folder: URL) throws {
        // Its own empty store, so the pictures do not depend on the user's settings.
        let suite = "app.palma.Palma.render"
        guard let store = UserDefaults(suiteName: suite) else {
            throw Failure(errorDescription: "sem armazenamento de preferências")
        }
        store.removePersistentDomain(forName: suite)
        let state = AppState(preferences: Preferences(store: store))
        state.battery = BatteryStatus(percent: 84, isCharging: false, isLowPowerMode: false)

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let pictures: [(String, NotchMode)] = [("rest", .rest), ("activity", .activity), ("open", .open)]
        for (name, mode) in pictures {
            let renderer = ImageRenderer(content: NotchView(mode: mode, screen: screen, state: state))
            renderer.scale = 1
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw Failure(errorDescription: "a imagem \(name) saiu vazia")
            }
            try png.write(to: folder.appendingPathComponent("\(name).png"))
        }
    }
}
