import Foundation
import IOKit.ps
import SwiftUI

struct BatteryStatus: Equatable {
    var percent: Int
    var isCharging: Bool
    var isLowPowerMode: Bool
    var isPlugged = false
    var minutesToFull: Int? = nil
}

/// Reads the battery when macOS says it changed. No polling.
@MainActor
final class BatteryMonitor {
    private let onChange: (BatteryStatus?) -> Void

    init(onChange: @escaping (BatteryStatus?) -> Void) {
        self.onChange = onChange
        // The monitor lives as long as the app, so the unretained pointer stays valid.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue().read()
            }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.read() }
        }
        read()
    }

    private func read() {
        onChange(Self.current())
    }

    /// Nil on a Mac without a battery.
    private static func current() -> BatteryStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let capacity = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            let isPlugged = description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            // macOS says -1 while it has no estimate.
            let minutes = description[kIOPSTimeToFullChargeKey] as? Int
            return BatteryStatus(percent: capacity * 100 / maximum,
                                 isCharging: description[kIOPSIsChargingKey] as? Bool ?? false,
                                 isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                 isPlugged: isPlugged,
                                 minutesToFull: minutes.flatMap { isPlugged && $0 > 0 ? $0 : nil })
        }
        return nil
    }
}

/// A symbol that fills with the charge.
struct BatteryView: View {
    let status: BatteryStatus

    private var color: Color {
        if status.isCharging { return Palette.ok }
        if status.percent <= 20 { return Palette.danger }
        if status.isLowPowerMode { return Palette.warning }
        return .white
    }

    private var label: String {
        var text = "Bateria em \(status.percent)%"
        if status.isCharging { text += ", carregando" }
        if status.isLowPowerMode { text += ", modo Pouca Energia" }
        return text
    }

    var body: some View {
        HStack(spacing: 5) {
            HStack(spacing: 1) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3.5)
                        .strokeBorder(.white.opacity(0.45), lineWidth: 1.2)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color)
                        .frame(width: 19 * CGFloat(min(max(status.percent, 0), 100)) / 100)
                        .padding(.leading, 2)
                        .padding(.vertical, 2)
                    if status.isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.white)
                            .shadow(color: .black, radius: 1)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(width: 23, height: 12)
                Capsule().fill(.white.opacity(0.45)).frame(width: 2, height: 4)
            }
            Text("\(status.percent)%").monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}
