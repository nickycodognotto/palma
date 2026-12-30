import Foundation
import SwiftUI
import Testing
import Notices
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    return FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                          store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

private func battery(_ percent: Int, plugged: Bool, saving: Bool = false, minutes: Int? = nil) -> BatteryStatus {
    BatteryStatus(percent: percent, isCharging: plugged, isLowPowerMode: saving, isPlugged: plugged, minutesToFull: minutes)
}

@MainActor @Test func longTextMakesTheNoticeTaller() {
    let short = Notice(id: "a", source: "claude", title: "Pronto", detail: "vitrine")
    let long = Notice(id: "b", source: "claude", title: "Claude Code precisa de você",
                      detail: String(repeating: "npm install um-pacote-qualquer ", count: 8), actions: ["Ok"])
    #expect(NoticeLayout.height(of: nil) == 44)
    #expect(NoticeLayout.height(of: short) == 44)
    #expect(NoticeLayout.height(of: long) > 60)
    #expect(NoticeLayout.height(of: long) <= 200)
}

@MainActor @Test func pictureFollowsTheNotice() throws {
    func picture(_ title: String, _ actions: [String]) throws -> Data {
        let center = makeContext().notices
        center.post(Notice(id: "a", source: "claude", title: title, detail: "vitrine", actions: actions))
        return try Renderer.png(NoticeView(center: center).frame(width: 360, height: 76))
    }
    let first = try picture("Claude Code terminou", [])
    #expect(try first != picture("Outro texto", []))
    #expect(try first != picture("Claude Code terminou", ["Abrir"]))
}

@MainActor @Test func plugAndUnplug() {
    let context = makeContext()
    let power = PowerModel(context: context)
    power.changed(to: battery(50, plugged: false))
    #expect(context.notices.current == nil)

    power.changed(to: battery(50, plugged: true, minutes: 90))
    #expect(context.notices.current?.source == "battery")
    #expect(context.notices.current?.title == "Carregando")
    #expect(context.notices.current?.detail == "50%, cheia em 1h30")
    context.notices.dismiss()

    power.changed(to: battery(51, plugged: true, minutes: 88))
    #expect(context.notices.current == nil)

    power.changed(to: battery(51, plugged: false))
    #expect(context.notices.current?.title == "Fora da tomada")
    #expect(context.notices.current?.detail == "Usando a bateria, 51%")
}

@MainActor @Test func chargingDetails() {
    func detail(_ percent: Int, _ minutes: Int?) -> String? {
        let context = makeContext()
        let power = PowerModel(context: context)
        power.changed(to: battery(percent, plugged: false))
        power.changed(to: battery(percent, plugged: true, minutes: minutes))
        return context.notices.current?.detail
    }
    #expect(detail(80, 40) == "80%, cheia em 40 min")
    #expect(detail(80, nil) == "80%")
    #expect(detail(100, nil) == "Bateria cheia")
}

@MainActor @Test func lowBatteryOffersToSaveEnergyOnce() {
    let context = makeContext()
    let power = PowerModel(context: context)
    power.changed(to: battery(21, plugged: false))
    power.changed(to: battery(20, plugged: false))
    #expect(context.notices.current?.title == "Bateria em 20%")
    #expect(context.notices.current?.actions == ["Poupar energia"])
    context.notices.dismiss()
    power.changed(to: battery(19, plugged: false))
    #expect(context.notices.current == nil)
}

@MainActor @Test func lowPowerMode() {
    let context = makeContext()
    let power = PowerModel(context: context)
    power.changed(to: battery(60, plugged: false))
    power.changed(to: battery(60, plugged: false, saving: true))
    #expect(context.notices.current?.title == "Modo Pouca Energia ligado")
    context.notices.dismiss()
    power.changed(to: battery(60, plugged: false))
    #expect(context.notices.current?.title == "Modo Pouca Energia desligado")
}
