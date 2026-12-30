import Foundation
import SwiftUI
import Testing
import Notices
import Preferences
@testable import Palma

@MainActor private func makeContext(uptime: @escaping () -> Double = { 0 }) -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    return FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                          store: UserDefaults(suiteName: name)!, uptime: uptime)
}

private func notice(_ id: String, source: String = "claude", actions: [String] = []) -> Notice {
    Notice(id: id, source: source, title: id, detail: "", actions: actions)
}

@MainActor @Test func noticeRunsTheChosenButton() {
    let center = makeContext().notices
    var shown = 0, ended = 0, chosen: Int?
    center.onShown = { shown += 1 }
    center.onEnded = { ended += 1 }
    center.post(notice("a", actions: ["Sim", "Não"])) { chosen = $0 }
    #expect(center.current?.id == "a")
    #expect(shown == 1)
    center.act(1)
    #expect(chosen == 1)
    #expect(center.current == nil)
    #expect(ended == 1)
}

@MainActor @Test func noticesWaitTheirTurnAndLeave() {
    var time = 0.0
    let center = makeContext(uptime: { time }).notices
    center.post(notice("a"))
    center.post(notice("b"))
    #expect(center.current?.id == "a")
    time = 5.3
    center.tick()
    #expect(center.current?.id == "b")
    time = 11
    center.tick()
    #expect(center.current == nil)
}

@MainActor @Test func dismissedInLineNeverShows() {
    let center = makeContext().notices
    center.post(notice("a"))
    center.post(notice("b"))
    center.post(notice("c"))
    center.dismiss(id: "b")
    #expect(center.current?.id == "a")
    center.dismiss()
    #expect(center.current?.id == "c")
    center.dismiss(id: "c")
    #expect(center.current == nil)
}

@MainActor @Test func switchedOffSourcesStaySilent() {
    let context = makeContext()
    context.preferences.set(.noticeCodex, on: false)
    context.preferences.set(.noticeCommand, on: false)
    context.notices.preferencesChanged()
    context.notices.post(notice("a", source: "codex"))
    context.notices.post(notice("b", source: "outro-programa"))
    #expect(context.notices.current == nil)
    context.notices.post(notice("c", source: "claude"))
    #expect(context.notices.current?.id == "c")
}

@MainActor @Test func openingFromANoticeKeepsTheSavedTab() {
    let context = makeContext()
    let state = AppState(preferences: context.preferences)
    state.select(.notes)
    #expect(state.show(.agents))
    #expect(state.selectedTab == .agents)
    #expect(context.preferences.lastTab == .notes)
    state.restoreTab()
    #expect(state.selectedTab == .notes)

    context.preferences.setVisible(false, for: .dev)
    state.reload()
    #expect(!state.show(.dev))
    #expect(state.selectedTab == .notes)
}

@MainActor @Test func everyTabIsDrawn() throws {
    let features = Features(context: makeContext())
    for tab in NotchTab.allCases {
        let view = tab.content(features).frame(width: 682, height: tab.contentHeight)
        #expect(try !Renderer.png(view).isEmpty)
    }
}
