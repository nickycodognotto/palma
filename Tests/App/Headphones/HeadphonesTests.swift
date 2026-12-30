import Foundation
import Testing
import SystemStats
@testable import Palma

private let report = Data(#"""
{"SPBluetoothDataType":[{"controller_properties":{"controller_state":"attrib_on"},
"device_connected":[
 {"AirPods de Ana":{"device_batteryLevelCase":"65%","device_batteryLevelLeft":"90%","device_batteryLevelRight":"92%","device_minorType":"Headphones"}},
 {"Fone Simples":{"device_batteryLevelMain":"80%","device_minorType":"Headset"}},
 {"Sem Carga":{"device_minorType":"Headphones"}}],
"device_not_connected":[{"Guardado":{"device_batteryLevelMain":"10%"}}]}]}
"""#.utf8)

@Test func readsTheCharge() {
    #expect(HeadphoneCharge.parse(report, name: "AirPods de Ana") == HeadphoneCharge(buds: 90, box: 65))
    #expect(HeadphoneCharge.parse(report, name: "Fone Simples") == HeadphoneCharge(buds: 80, box: nil))
    for name in ["Sem Carga", "Guardado", "Outro"] {
        #expect(HeadphoneCharge.parse(report, name: name) == nil)
    }
    #expect(HeadphoneCharge.parse(Data("lixo".utf8), name: "AirPods de Ana") == nil)
}

@Test func describesTheCharge() {
    #expect(HeadphoneCharge(buds: 90, box: 65).label == "Fones 90%, estojo 65%")
    #expect(HeadphoneCharge(buds: 80, box: nil).label == "Fones 80%")
    #expect(HeadphoneCharge(buds: nil, box: 65).label == "Estojo 65%")
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int { lock.withLock { value } }
    func add() { lock.withLock { value += 1 } }
}

@MainActor private func connect(_ name: String, isBluetooth: Bool, answer: Data?) async -> (detail: String?, readings: Int) {
    let suite = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
    let context = FeatureContext(folder: folder, store: UserDefaults(suiteName: suite)!, uptime: { 0 }, home: folder)
    let counter = Counter()
    let model = SystemModel(context: context, readBluetooth: { counter.add(); return answer })
    #expect(counter.count == 0)
    await model.headphonesConnected(name: name, isBluetooth: isBluetooth)
    #expect(context.notices.current?.title == "\(name) conectado")
    return (context.notices.current?.detail, counter.count)
}

@MainActor @Test func theNoticeHasTheCharge() async {
    let known = await connect("AirPods de Ana", isBluetooth: true, answer: report)
    #expect(known.detail == "Fones 90%, estojo 65%")
    #expect(known.readings == 1)
}

@MainActor @Test func withoutChargeTheNoticeStillComes() async {
    let unknown = await connect("Sem Carga", isBluetooth: true, answer: report)
    #expect(unknown.detail == "Fones de ouvido")
    let failed = await connect("AirPods de Ana", isBluetooth: true, answer: nil)
    #expect(failed.detail == "Fones de ouvido")
}

@MainActor @Test func wiredHeadphonesReadNothing() async {
    let wired = await connect("Fones", isBluetooth: false, answer: report)
    #expect(wired.detail == "Fones de ouvido")
    #expect(wired.readings == 0)
}
