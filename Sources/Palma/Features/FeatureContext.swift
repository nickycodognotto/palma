import Foundation
import Preferences

/// What every feature receives: where to save, the settings, the notices and the time.
@MainActor
final class FeatureContext {
    static var defaultFolder: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Palma", isDirectory: true)
    }

    /// Created by whoever writes into it first.
    let folder: URL
    let store: UserDefaults
    let preferences: Preferences
    let notices: NoticeCenter
    /// The tests replace it.
    var now: () -> Date = { Date() }
    /// Opens the notch on a tab, without saving the choice.
    var openTab: (NotchTab) -> Void = { _ in }

    init(folder: URL, store: UserDefaults,
         uptime: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }) {
        self.folder = folder
        self.store = store
        preferences = Preferences(store: store)
        notices = NoticeCenter(preferences: preferences, uptime: uptime)
    }
}
