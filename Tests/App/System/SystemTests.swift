import Foundation
import SwiftUI
import Testing
import SystemStats
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    return FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                          store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

private func sample(busy: UInt64, idle: UInt64, received: UInt64 = 0, sent: UInt64 = 0) -> Sample {
    Sample(cpu: CPUTicks(busy: busy, idle: idle), memoryUsed: 8_000_000_000, memoryTotal: 16_000_000_000,
           diskFree: 250_000_000_000, diskTotal: 1_000_000_000_000, received: received, sent: sent)
}

private let start = Date(timeIntervalSince1970: 1_000_000)

@MainActor @Test func showsTheNumbers() {
    let model = SystemModel(context: makeContext())
    #expect(model.cpuLabel == "–")
    model.record(sample(busy: 100, idle: 100), at: start)
    #expect(model.cpu.isEmpty)
    #expect(model.networkLabel == "–")
    model.record(sample(busy: 150, idle: 150, received: 4_000_000, sent: 2_000_000), at: start.addingTimeInterval(2))
    #expect(model.cpu == [0.5])
    #expect(model.cpuLabel == "50%")
    #expect(model.network == [3_000_000])
    #expect(model.networkLabel == "3 MB/s")
    #expect(model.memory.last == 0.5)
    #expect(model.memoryLabel == "8 GB")
    #expect(model.diskUsed == 0.75)
    #expect(model.diskLabel == "250 GB")
}

@MainActor @Test func keepsTheLastReadings() {
    let model = SystemModel(context: makeContext())
    for index in 0..<40 {
        model.record(sample(busy: UInt64(index), idle: UInt64(index)), at: start.addingTimeInterval(Double(index)))
    }
    #expect(model.cpu.count == 24)
    #expect(model.memory.count == 24)
    #expect(model.network.count == 24)
}

@MainActor @Test func wifiWarnsOnlyWhenItDrops() {
    let context = makeContext()
    let model = SystemModel(context: context)
    model.wifiChanged(isConnected: false)
    model.wifiChanged(isConnected: true)
    #expect(context.notices.current == nil)
    model.wifiChanged(isConnected: false)
    #expect(context.notices.current?.source == "system")
    #expect(context.notices.current?.title == "Wi-Fi caiu")
    context.notices.dismiss()
    model.wifiChanged(isConnected: false)
    #expect(context.notices.current == nil)
}

@MainActor @Test func headphones() {
    let context = makeContext()
    SystemModel(context: context).headphonesConnected(name: "AirPods")
    #expect(context.notices.current?.title == "AirPods conectado")
    #expect(context.notices.current?.detail == "Fones de ouvido")
}

@MainActor @Test func diskWarnsOnce() {
    let context = makeContext()
    var opened: [NotchTab] = []
    context.openTab = { opened.append($0) }
    let model = SystemModel(context: context)
    model.diskChecked(free: 12_000_000_000)
    #expect(context.notices.current == nil)
    model.diskChecked(free: 8_000_000_000)
    #expect(context.notices.current?.title == "Disco quase cheio")
    #expect(context.notices.current?.detail == "Restam 8 GB livres")
    context.notices.act(0)
    #expect(opened == [.system])
    model.diskChecked(free: 7_000_000_000)
    #expect(context.notices.current == nil)
}

@MainActor @Test func tabShowsTheReadings() throws {
    func picture(_ readings: [Sample]) throws -> Data {
        let features = Features(context: makeContext())
        for (index, reading) in readings.enumerated() {
            features.system.record(reading, at: start.addingTimeInterval(Double(index)))
        }
        return try Renderer.png(SystemTab(features: features).frame(width: 682, height: SystemTab.height))
    }
    let busy = try picture([sample(busy: 0, idle: 0), sample(busy: 90, idle: 10)])
    #expect(try busy != picture([sample(busy: 0, idle: 0), sample(busy: 10, idle: 90)]))
}
