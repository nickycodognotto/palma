import AppKit
import SwiftUI
import Geometry
import NotchState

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
        // Its own empty store and folder, so the pictures do not depend on the user's data.
        let suite = "app.palma.Palma.render"
        guard let store = UserDefaults(suiteName: suite) else {
            throw Failure(errorDescription: "sem armazenamento de preferências")
        }
        store.removePersistentDomain(forName: suite)
        let data = FileManager.default.temporaryDirectory
            .appendingPathComponent("palma-render-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: data) }
        // Never started, so nothing watches the Mac.
        let features = Features(context: FeatureContext(folder: data, store: store, home: data))
        let state = AppState(preferences: features.context.preferences)
        state.battery = BatteryStatus(percent: 84, isCharging: false, isLowPowerMode: false)

        let pictures: [(String, NotchMode)] = [("rest", .rest), ("activity", .activity), ("open", .open)]
        for (name, mode) in pictures {
            try write(NotchView(mode: mode, screen: screen, state: state, features: features),
                      named: name, into: folder)
        }
        for tab in NotchTab.allCases {
            let view = tab.content(features)
                .frame(width: 682, height: tab.contentHeight)
                .background(.black)
                .foregroundStyle(.white)
                .environment(\.colorScheme, .dark)
            try write(view, named: "tab-\(tab.rawValue)", into: folder)
        }
    }

    /// The PNG of a view, a pixel for each point, with transparency.
    static func png(_ view: some View) throws -> Data {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw Failure(errorDescription: "a imagem saiu vazia")
        }
        return png
    }

    static func write(_ view: some View, named name: String, into folder: URL) throws {
        let data = try png(view)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: folder.appendingPathComponent("\(name).png"))
    }
}
