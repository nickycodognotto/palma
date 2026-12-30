import Foundation

/// The battery of the headphones, in percent, as far as the Mac knows it.
public struct HeadphoneCharge: Equatable, Sendable {
    /// The lower of the two sides, or the only value.
    public var buds: Int?
    public var box: Int?

    public init(buds: Int?, box: Int?) {
        self.buds = buds
        self.box = box
    }

    /// Reads the output of `system_profiler SPBluetoothDataType -json`.
    /// Nil when the connected device of this name has no charge at all.
    public static func parse(_ data: Data, name: String) -> HeadphoneCharge? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let reports = root["SPBluetoothDataType"] as? [[String: Any]],
              let devices = reports.first?["device_connected"] as? [[String: Any]] else { return nil }
        let wanted = plain(name)
        for device in devices {
            guard let entry = device.first(where: { plain($0.key) == wanted }),
                  let values = entry.value as? [String: Any] else { continue }
            func percent(_ key: String) -> Int? {
                (values["device_batteryLevel\(key)"] as? String)
                    .flatMap { Int($0.filter { $0 != "%" && !$0.isWhitespace }) }
            }
            let sides = [percent("Left"), percent("Right")].compactMap { $0 }
            let charge = HeadphoneCharge(buds: sides.min() ?? percent("Main"), box: percent("Case"))
            if charge.buds != nil || charge.box != nil { return charge }
        }
        return nil
    }

    public var label: String {
        switch (buds, box) {
        case let (buds?, box?): "Fones \(buds)%, estojo \(box)%"
        case let (buds?, nil): "Fones \(buds)%"
        case let (nil, box?): "Estojo \(box)%"
        case (nil, nil): ""
        }
    }

    /// Apple names devices with non-breaking spaces and curly apostrophes.
    private static func plain(_ name: String) -> String {
        String(name.map { character -> Character in
            if character.isWhitespace { return " " }
            return character == "’" || character == "‘" ? "'" : character
        })
    }
}
