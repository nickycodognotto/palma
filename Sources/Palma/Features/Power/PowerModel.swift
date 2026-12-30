import AppKit
import Notices
import Power

/// Turns the changes of the battery into notices.
@MainActor
final class PowerModel: ObservableObject {
    /// The Battery page of System Settings. Turning Low Power Mode on directly asks for an administrator password.
    private static let batterySettings = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")

    private let context: FeatureContext
    private var last: Battery?

    init(context: FeatureContext) {
        self.context = context
    }

    func start() {}

    /// Every reading of the battery. Nil on a Mac without one.
    func changed(to status: BatteryStatus?) {
        let old = last
        last = status.map {
            Battery(percent: $0.percent, isPlugged: $0.isPlugged, isLowPower: $0.isLowPowerMode,
                    minutesToFull: $0.minutesToFull)
        }
        guard let old, let new = last else { return }
        for news in Battery.news(from: old, to: new) {
            announce(news, new)
        }
    }

    private func announce(_ news: Battery.News, _ battery: Battery) {
        switch news {
        case .plugged(let minutes):
            post("Carregando", chargingDetail(battery.percent, minutes))
        case .unplugged:
            post("Fora da tomada", "Usando a bateria, \(battery.percent)%")
        case .low:
            post("Bateria em \(battery.percent)%", "Ligue na tomada quando puder",
                 actions: battery.isLowPower ? [] : ["Poupar energia"])
        case .lowPower(true):
            post("Modo Pouca Energia ligado", "O Mac gasta menos e fica mais lento")
        case .lowPower(false):
            post("Modo Pouca Energia desligado", "Desempenho normal de volta")
        }
    }

    private func chargingDetail(_ percent: Int, _ minutes: Int?) -> String {
        if percent >= 100 { return "Bateria cheia" }
        guard let minutes else { return "\(percent)%" }
        let time = minutes < 60 ? "\(minutes) min" : String(format: "%dh%02d", minutes / 60, minutes % 60)
        return "\(percent)%, cheia em \(time)"
    }

    /// The only button there is opens the settings.
    private func post(_ title: String, _ detail: String, actions: [String] = []) {
        let notice = Notice(id: "battery-\(UUID().uuidString)", source: NoticeSource.battery.rawValue,
                            title: title, detail: detail, actions: actions)
        context.notices.post(notice) { _ in
            if let url = Self.batterySettings { NSWorkspace.shared.open(url) }
        }
    }
}
