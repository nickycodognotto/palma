import Foundation

/// Conversions done entirely on text, on this Mac.
public enum Converter {
    public enum Failure: Error, Equatable, Sendable {
        case invalidJSON, invalidColor, invalidDate
    }

    /// Indents JSON with 2 spaces, keeping key order, digits and escapes as written.
    public static func json(_ text: String) throws -> String {
        var formatter = JSONFormatter(text)
        return try formatter.run()
    }

    /// Decodes valid Base64 of readable UTF-8; encodes anything else.
    public static func base64(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty,
           let data = Data(base64Encoded: trimmed),
           let decoded = String(data: data, encoding: .utf8),
           isReadable(decoded) {
            return decoded
        }
        return Data(text.utf8).base64EncodedString()
    }

    public static func uuid() -> String {
        UUID().uuidString
    }

    /// `#RRGGBB` or `#RGB` to `rgb(r, g, b)`, and `rgb(r, g, b)` back to `#RRGGBB`.
    public static func color(_ text: String) throws -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if value.hasPrefix("rgb(") && value.hasSuffix(")") {
            let parts = value.dropFirst(4).dropLast()
                .split(separator: ",", omittingEmptySubsequences: false)
                .map { Int($0.trimmingCharacters(in: .whitespaces)) }
            let channels = parts.compactMap { $0 }.filter { (0...255).contains($0) }
            guard parts.count == 3, channels.count == 3 else { throw Failure.invalidColor }
            return String(format: "#%02X%02X%02X", channels[0], channels[1], channels[2])
        }

        var hex = value.hasPrefix("#") ? String(value.dropFirst()) : value
        guard hex.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { throw Failure.invalidColor }
        if hex.count == 3 {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        guard hex.count == 6, let number = Int(hex, radix: 16) else { throw Failure.invalidColor }
        return "rgb(\(number >> 16), \((number >> 8) & 0xFF), \(number & 0xFF))"
    }

    /// Seconds or milliseconds since 1970 to ISO 8601 in `zone`, and ISO 8601 back to seconds.
    public static func date(_ text: String, zone: TimeZone) throws -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = zone

        if let number = Int64(value) {
            // From 1e11 on it can only be milliseconds: as seconds it would be past the year 5000.
            let seconds = number.magnitude >= 100_000_000_000 ? Double(number) / 1000 : Double(number)
            return formatter.string(from: Date(timeIntervalSince1970: seconds.rounded(.down)))
        }

        var date = formatter.date(from: value)
        if date == nil {
            formatter.formatOptions.insert(.withFractionalSeconds)
            date = formatter.date(from: value)
        }
        guard let date else { throw Failure.invalidDate }
        return String(Int64(date.timeIntervalSince1970.rounded(.down)))
    }

    private static func isReadable(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy {
            $0.properties.generalCategory != .control || $0 == "\n" || $0 == "\r" || $0 == "\t"
        }
    }
}
