import Foundation

/// The tabs of the notch, in their default order.
public enum Tab: String, CaseIterable, Sendable {
    case home, agents, tray, notes, coffee, terminal, dev, sound, system
}

/// What can be turned on and off. Everything starts on.
public enum Feature: String, CaseIterable, Sendable {
    case closedMusic, closedTimer, closedAgents, closedCoffee
    case noticeClaude, noticeCodex, noticeOcttum, noticeTimer, noticeCoffee, noticeCommand
    case noticeLongCommand, noticeBattery, noticeSystem, noticeGitHub, noticeCapsLock
    case openOnHover, volumeInNotch, screenshotsInTray, clockSound
}

/// Tab order, hidden tabs, last tab and features, saved in `UserDefaults`.
///
/// Nothing is cached: every read goes to the store. `UserDefaults` is thread-safe,
/// and the lock keeps each read-then-write whole, hence `@unchecked Sendable`.
public final class Preferences: @unchecked Sendable {
    private enum Key {
        static let order = "tabs.order"
        static let hidden = "tabs.hidden"
        static let last = "tabs.last"
        static func feature(_ feature: Feature) -> String { "feature.\(feature.rawValue)" }
    }

    private let store: UserDefaults
    private let lock = NSLock()

    public init(store: UserDefaults) {
        self.store = store
    }

    /// Every tab, hidden ones included, in the user's order.
    public var allTabs: [Tab] {
        var tabs: [Tab] = []
        // Saved tabs first, then the ones the saved order does not mention.
        for tab in savedTabs(Key.order) + Tab.allCases where !tabs.contains(tab) {
            tabs.append(tab)
        }
        return tabs
    }

    /// Never empty: if the store says everything is hidden, shows every tab.
    public var visibleTabs: [Tab] {
        let all = allTabs
        let hidden = Set(savedTabs(Key.hidden))
        let visible = all.filter { !hidden.contains($0) }
        return visible.isEmpty ? all : visible
    }

    /// The first visible tab when none was saved or the saved one is hidden.
    public var lastTab: Tab {
        get {
            let visible = visibleTabs
            if let saved = store.string(forKey: Key.last).flatMap(Tab.init(rawValue:)), visible.contains(saved) {
                return saved
            }
            return visible[0]
        }
        set { store.set(newValue.rawValue, forKey: Key.last) }
    }

    /// Moves a tab `offset` places within `allTabs`.
    public func move(_ tab: Tab, by offset: Int) {
        lock.withLock {
            var tabs = allTabs
            guard let index = tabs.firstIndex(of: tab) else { return }
            // Compared as a distance so that a huge offset cannot overflow.
            guard offset >= -index, offset < tabs.count - index else { return }
            tabs.remove(at: index)
            tabs.insert(tab, at: index + offset)
            store.set(tabs.map(\.rawValue), forKey: Key.order)
        }
    }

    /// Returns false, and changes nothing, when it would hide the last visible tab.
    @discardableResult
    public func setVisible(_ visible: Bool, for tab: Tab) -> Bool {
        lock.withLock {
            var hidden = Set(savedTabs(Key.hidden))
            if visible {
                hidden.remove(tab)
            } else {
                guard visibleTabs != [tab] else { return false }
                hidden.insert(tab)
            }
            store.set(Tab.allCases.filter(hidden.contains).map(\.rawValue), forKey: Key.hidden)
            return true
        }
    }

    public func isOn(_ feature: Feature) -> Bool {
        store.object(forKey: Key.feature(feature)) as? Bool ?? true
    }

    public func set(_ feature: Feature, on: Bool) {
        store.set(on, forKey: Key.feature(feature))
    }

    /// A saved list of tabs, without the values this version does not know.
    private func savedTabs(_ key: String) -> [Tab] {
        (store.stringArray(forKey: key) ?? []).compactMap(Tab.init(rawValue:))
    }
}
