import Combine
import Preferences
import enum Preferences.Tab

/// The tab of Palma. SwiftUI also has a type called `Tab`.
typealias NotchTab = Tab

/// What every screen shows alike.
@MainActor
final class AppState: ObservableObject {
    let preferences: Preferences
    @Published private(set) var tabs: [NotchTab]
    @Published private(set) var selectedTab: NotchTab
    @Published var battery: BatteryStatus?
    @Published var isCapsLockOn = false

    init(preferences: Preferences) {
        self.preferences = preferences
        tabs = preferences.visibleTabs
        selectedTab = preferences.lastTab
    }

    func select(_ tab: NotchTab) {
        preferences.lastTab = tab
        selectedTab = tab
    }

    /// Shows a tab without saving the choice. False, and nothing changes, when it is hidden.
    @discardableResult func show(_ tab: NotchTab) -> Bool {
        guard tabs.contains(tab) else { return false }
        selectedTab = tab
        return true
    }

    /// Goes back to the saved tab.
    func restoreTab() {
        let saved = preferences.lastTab
        if selectedTab != saved { selectedTab = saved }
    }

    /// Reads the tabs again after the settings changed them.
    func reload() {
        objectWillChange.send()
        tabs = preferences.visibleTabs
        selectedTab = preferences.lastTab
    }
}
