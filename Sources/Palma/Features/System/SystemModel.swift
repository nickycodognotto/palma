import Foundation
import SystemStats

/// How the Mac is doing, and the notices about Wi-Fi, headphones and disk.
@MainActor
final class SystemModel: ObservableObject {
    /// From 0 to 1; the last 24.
    @Published private(set) var cpu: [Double] = []
    /// Share of the memory in use, from 0 to 1; the last 24.
    @Published private(set) var memory: [Double] = []
    /// Bytes per second, received plus sent; the last 24.
    @Published private(set) var network: [Double] = []
    /// From 0 to 1.
    @Published private(set) var diskUsed: Double = 0

    private static let historyLength = 24
    private static let missing = "–"

    private let context: FeatureContext
    private let readBluetooth: @Sendable () async -> Data?
    private var latest: Sample?
    /// What the next reading is compared with.
    private var previous: (sample: Sample, date: Date)?
    private var viewers = 0
    private var reading: Task<Void, Never>?
    private var wasOnWifi: Bool?
    private var diskFreeBefore: UInt64?
    private var watcher: SystemWatcher?

    init(context: FeatureContext,
         readBluetooth: @escaping @Sendable () async -> Data? = { await SystemProfiler.bluetooth() }) {
        self.context = context
        self.readBluetooth = readBluetooth
    }

    var cpuLabel: String {
        cpu.last.map { "\(Int(($0 * 100).rounded()))%" } ?? Self.missing
    }

    var memoryLabel: String {
        latest.map { Stats.label(bytes: $0.memoryUsed) } ?? Self.missing
    }

    var networkLabel: String {
        network.last.map { "\(Stats.label(bytes: UInt64($0)))/s" } ?? Self.missing
    }

    var diskLabel: String {
        latest.map { Stats.label(bytes: $0.diskFree) } ?? Self.missing
    }

    func start() {
        watcher = SystemWatcher(model: self)
    }

    // MARK: Readings

    /// The tab came to the screen. There may be one on each screen.
    func tabAppeared() {
        viewers += 1
        guard viewers == 1 else { return }
        // The time the tab was closed does not count.
        previous = nil
        reading = Task { [weak self] in
            while !Task.isCancelled {
                self?.record(Stats.sample(), at: self?.context.now() ?? Date())
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func tabDisappeared() {
        viewers = max(0, viewers - 1)
        guard viewers == 0 else { return }
        reading?.cancel()
        reading = nil
    }

    func record(_ sample: Sample, at date: Date) {
        latest = sample
        append(Self.share(sample.memoryUsed, of: sample.memoryTotal), to: &memory)
        diskUsed = Self.share(sample.diskTotal - min(sample.diskFree, sample.diskTotal), of: sample.diskTotal)

        if let previous {
            let seconds = date.timeIntervalSince(previous.date)
            append(Stats.cpu(from: previous.sample.cpu, to: sample.cpu), to: &cpu)
            append(Stats.rate(from: previous.sample.received, to: sample.received, seconds: seconds)
                   + Stats.rate(from: previous.sample.sent, to: sample.sent, seconds: seconds),
                   to: &network)
        }
        previous = (sample, date)
    }

    private func append(_ value: Double, to history: inout [Double]) {
        history = Array((history + [value]).suffix(Self.historyLength))
    }

    private static func share(_ part: UInt64, of total: UInt64) -> Double {
        total > 0 ? Double(part) / Double(total) : 0
    }

    // MARK: Notices

    func wifiChanged(isConnected: Bool) {
        defer { wasOnWifi = isConnected }
        guard wasOnWifi == true, !isConnected else { return }
        post(id: "wifi", title: "Wi-Fi caiu", detail: "O Mac está sem Wi-Fi")
    }

    /// The person turned the Wi-Fi off, so the next reading is like the first.
    func wifiTurnedOff() {
        wasOnWifi = nil
    }

    func headphonesConnected(name: String) {
        headphonesConnected(name: name, charge: nil)
    }

    /// Only Bluetooth headphones are asked for their charge, and the notice waits for the answer.
    /// Cancel the task when the headphones leave or others come in.
    func headphonesConnected(name: String, isBluetooth: Bool) async {
        var charge: HeadphoneCharge?
        if isBluetooth, let data = await readBluetooth() {
            charge = HeadphoneCharge.parse(data, name: name)
        }
        guard !Task.isCancelled else { return }
        headphonesConnected(name: name, charge: charge)
    }

    private func headphonesConnected(name: String, charge: HeadphoneCharge?) {
        post(id: "headphones", title: "\(name) conectado", detail: charge?.label ?? "Fones de ouvido")
    }

    func diskChecked(free: UInt64) {
        defer { diskFreeBefore = free }
        guard let before = diskFreeBefore, Stats.diskIsAlmostFull(before: before, now: free) else { return }
        post(id: "disk", title: "Disco quase cheio", detail: "Restam \(Stats.label(bytes: free)) livres",
             actions: ["Ver"]) { [weak context] _ in context?.openTab(.system) }
    }

    private func post(id: String, title: String, detail: String, actions: [String] = [],
                      onAction: @escaping (Int) -> Void = { _ in }) {
        context.notices.post(.init(id: "system.\(id)", source: "system", title: title, detail: detail,
                                   actions: actions),
                             onAction: onAction)
    }
}
