import Foundation
import Testing
@testable import Preferences

private func store() -> UserDefaults { UserDefaults(suiteName: "palma-test-\(UUID().uuidString)")! }

@Test func startsWithEveryTabInOrder() {
    #expect(Preferences(store: store()).visibleTabs == [.home, .agents, .tray, .notes, .coffee, .terminal, .dev, .sound, .system])
}
@Test func orderAndVisibilitySurvive() {
    let s = store(); let p = Preferences(store: s)
    p.move(.system, by: -1); #expect(p.setVisible(false, for: .terminal))
    #expect(Preferences(store: s).visibleTabs == [.home, .agents, .tray, .notes, .coffee, .dev, .system, .sound])
}
@Test func movingPastTheEndDoesNothing() {
    let p = Preferences(store: store()); p.move(.home, by: -1); p.move(.system, by: 1)
    #expect(p.visibleTabs.first == .home && p.visibleTabs.last == .system)
}
@Test func lastTabCannotBeHidden() {
    let p = Preferences(store: store())
    for t in Tab.allCases where t != .notes { #expect(p.setVisible(false, for: t)) }
    #expect(!p.setVisible(false, for: .notes)); #expect(p.visibleTabs == [.notes])
}
@Test func hidingTheChosenTabFallsBack() {
    let s = store(); let p = Preferences(store: s)
    p.lastTab = .dev; #expect(Preferences(store: s).lastTab == .dev)
    p.setVisible(false, for: .dev); #expect(p.lastTab == .home)
}
@Test func newAndUnknownTabsAreHandled() {
    let s = store(); s.set(["sound", "gone", "home"], forKey: "tabs.order")
    let v = Preferences(store: s).visibleTabs
    #expect(Array(v.prefix(2)) == [.sound, .home]); #expect(Set(v) == Set(Tab.allCases)); #expect(v.count == Tab.allCases.count)
}
@Test func featuresStartOnAndPersist() {
    let s = store(); let p = Preferences(store: s)
    for f in Feature.allCases { #expect(p.isOn(f)) }
    p.set(.noticeCodex, on: false); #expect(!Preferences(store: s).isOn(.noticeCodex)); #expect(Preferences(store: s).isOn(.noticeClaude))
}
