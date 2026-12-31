import AppKit

/// Which open apps make sound. macOS only knows the ones that already used the audio, so the
/// others are recognised by what they say they are, or by having played before.
enum SoundApps {
    private static let kinds = ["music", "video", "entertainment", "social-networking"]

    static func makesSound(info: [String: Any]) -> Bool {
        if let category = info["LSApplicationCategoryType"] as? String,
           let kind = category.split(separator: ".").last.map(String.init) {
            // Each kind of game has its own name: "action-games", "puzzle-games".
            if kinds.contains(kind) || kind.hasSuffix("games") { return true }
        }
        // A browser.
        let links = info["CFBundleURLTypes"] as? [[String: Any]] ?? []
        return links.contains { ($0["CFBundleURLSchemes"] as? [String] ?? []).contains { $0.lowercased() == "http" } }
    }

    @MainActor
    static func open(played: Set<String>) -> [TapEngine.OpenApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let id = app.bundleIdentifier,
                  id != Bundle.main.bundleIdentifier else { return nil }
            let info = app.bundleURL.flatMap(Bundle.init(url:))?.infoDictionary ?? [:]
            guard played.contains(id) || makesSound(info: info) else { return nil }
            return TapEngine.OpenApp(id: id, name: app.localizedName ?? id, pid: app.processIdentifier)
        }
    }
}
