import Foundation

/// An sRGB color, each part from 0 to 1.
public struct RGB: Equatable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    /// `#RRGGBB`, with or without the `#`.
    public init?(hex: String) {
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : hex[...]
        // `UInt32` alone would accept a sign.
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16) else { return nil }
        self.init(Double(value >> 16) / 255, Double(value >> 8 & 0xFF) / 255, Double(value & 0xFF) / 255)
    }

    /// WCAG contrast, from 1 to 21.
    public func contrast(with other: RGB) -> Double {
        let (a, b) = (luminance, other.luminance)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// WCAG relative luminance.
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// Darker or lighter with the same hue: stops before any part goes over 1.
    func scaled(by factor: Double) -> RGB {
        let highest = max(r, g, b)
        let factor = highest > 0 ? min(factor, 1 / highest) : factor
        return RGB(r * factor, g * factor, b * factor)
    }

    /// Closer to white, with the same hue. 1 is white.
    func lightened(by amount: Double) -> RGB {
        RGB(r + (1 - r) * amount, g + (1 - g) * amount, b + (1 - b) * amount)
    }
}

/// The colors of the lock screen, taken from the cover of the music.
public struct CoverPalette: Equatable, Sendable {
    private static let readable = 4.5
    /// Dark enough for white text, with room left for a `tint` that still has color.
    private static let topLuminance = 0.06
    private static let neutral = RGB(0.16, 0.16, 0.16)

    /// The background, from top to bottom. The clock is over `top`.
    public let top: RGB
    public let middle: RGB
    public let bottom: RGB
    /// A light version of the color, readable over `top`.
    public let tint: RGB

    public init(pixels: [RGB]) {
        let color = Self.average(pixels) ?? Self.neutral

        var top = color
        while top.luminance > Self.topLuminance { top = top.scaled(by: 0.95) }

        var amount = 0.6
        var tint = color.lightened(by: amount)
        while tint.contrast(with: top) < Self.readable && amount < 1 {
            amount = min(1, amount + 0.05)
            tint = color.lightened(by: amount)
        }

        self.top = top
        self.middle = top.scaled(by: 1.35)
        self.bottom = top.scaled(by: 0.5)
        self.tint = tint
    }

    private static func average(_ pixels: [RGB]) -> RGB? {
        guard !pixels.isEmpty else { return nil }
        var sum = RGB(0, 0, 0)
        for pixel in pixels {
            sum.r += pixel.r
            sum.g += pixel.g
            sum.b += pixel.b
        }
        let count = Double(pixels.count)
        return RGB(sum.r / count, sum.g / count, sum.b / count)
    }
}
