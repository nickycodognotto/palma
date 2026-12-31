import Foundation

public enum ClockStyle: String, Codable, CaseIterable, Sendable {
    case classic, rounded, thin, wide, tall, terminal, italic, stacked, iphone, condensed
}

/// How the cover fills the screen behind everything.
public enum BackgroundStyle: String, Codable, CaseIterable, Sendable {
    case colors, blurred, enlarged
}

/// What is behind the buttons of the music.
public enum ControlsStyle: String, Codable, CaseIterable, Sendable {
    case dark, glass, clear
}

/// Saved as one string: `white`, `cover` or `#RRGGBB`.
public enum ClockColor: Codable, Equatable, Sendable {
    case white, cover
    /// `#RRGGBB`
    case custom(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        switch value {
        case "white": self = .white
        case "cover": self = .cover
        default:
            guard RGB(hex: value) != nil else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown clock color")
            }
            self = .custom(value)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .white: try container.encode("white")
        case .cover: try container.encode("cover")
        case .custom(let hex): try container.encode(hex)
        }
    }
}

/// What the person chose for the lock screen. Starts off, with every part on.
public struct LockSettings: Codable, Equatable, Sendable {
    private static let key = "lockScreen"
    public static let sizeLimits = 0.7...1.3
    public static let heightLimits = 1.0...2.2

    public var isOn = false
    public var showsClock = true
    public var showsDate = true
    public var showsCover = true
    public var showsBackground = true
    public var showsControls = true
    public var showsBattery = true
    public var backgroundStyle = BackgroundStyle.colors
    public var controlsStyle = ControlsStyle.dark
    /// Digits that let the background show through.
    public var clockGlass = false
    public var clockStyle = ClockStyle.classic
    public var clockColor = ClockColor.white
    /// 1 is the normal size. Kept between 0.7 and 1.3 when read.
    public var clockSize = 1.0
    /// How much taller than normal, with the same width. Kept between 1 and 2.2 when read.
    public var clockHeight = 1.0
    /// From 0, the thinnest of the style, to 1. Nil is the weight the style was drawn with.
    public var clockWeight: Double?

    public init() {}

    /// A missing or unknown value keeps its default, without losing the others.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, into value: inout T) {
            if let saved = try? values.decode(T.self, forKey: key) { value = saved }
        }
        read(.isOn, into: &isOn)
        read(.showsClock, into: &showsClock)
        read(.showsDate, into: &showsDate)
        read(.showsCover, into: &showsCover)
        read(.showsBackground, into: &showsBackground)
        read(.showsControls, into: &showsControls)
        read(.showsBattery, into: &showsBattery)
        read(.backgroundStyle, into: &backgroundStyle)
        read(.controlsStyle, into: &controlsStyle)
        read(.clockGlass, into: &clockGlass)
        read(.clockStyle, into: &clockStyle)
        read(.clockColor, into: &clockColor)
        read(.clockSize, into: &clockSize)
        clockSize = min(max(clockSize, Self.sizeLimits.lowerBound), Self.sizeLimits.upperBound)
        read(.clockHeight, into: &clockHeight)
        clockHeight = min(max(clockHeight, Self.heightLimits.lowerBound), Self.heightLimits.upperBound)
        clockWeight = (try? values.decodeIfPresent(Double.self, forKey: .clockWeight)).flatMap { $0 }.map { min(max($0, 0), 1) }
    }

    public static func load(from store: UserDefaults) -> LockSettings {
        guard let data = store.data(forKey: key) else { return LockSettings() }
        return (try? JSONDecoder().decode(LockSettings.self, from: data)) ?? LockSettings()
    }

    public func save(to store: UserDefaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        store.set(data, forKey: Self.key)
    }
}
