import AppKit
import LockScreen
import SwiftUI

/// The digits of the clock as a drawing, so they can grow in height and change weight.
struct ClockFace: Shape {
    let lines: [String]
    let style: ClockStyle
    let fontSize: CGFloat
    /// From 0 to 1. Nil is the weight of the style.
    var weight: Double?
    /// How much taller than normal, with the same width.
    var height: Double = 1

    private static let lineGap: CGFloat = 0.12

    var size: CGSize {
        let normal = font(size: fontSize)
        let digits = CGFloat(lines.count) * Self.digitHeight(normal) * height
        return CGSize(width: lines.map { Self.width($0, normal) }.max() ?? 0,
                      height: digits + CGFloat(lines.count - 1) * fontSize * Self.lineGap)
    }

    func path(in rect: CGRect) -> Path {
        let normal = font(size: fontSize)
        let digit = Self.digitHeight(normal)
        var path = Path()
        for (index, line) in lines.enumerated() {
            let bottom = rect.minY + CGFloat(index + 1) * digit * height + CGFloat(index) * fontSize * Self.lineGap
            let left = rect.midX - Self.width(line, normal) / 2
            path.addPath(Path(outline(line, normal: normal))
                .applying(CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: left, ty: bottom)))
        }
        return path
    }

    /// One line, from its left and its base.
    private func outline(_ text: String, normal: NSFont) -> CGPath {
        let path = CGMutablePath()
        let (tall, stretch) = tallFont(normal: normal)
        let glyphs = Self.glyphs(text, tall), places = Self.glyphs(text, normal)
        for (glyph, place) in zip(glyphs, places) {
            if place.isDots {
                // The dots move apart, but keep their size and stay round.
                for dot in CTFontCreatePathForGlyph(normal, place.id, nil)?.componentsSeparated() ?? [] {
                    let up = dot.boundingBoxOfPath.midY * (height - 1)
                    path.addPath(dot, transform: CGAffineTransform(translationX: place.x, y: up))
                }
                continue
            }
            guard let digit = CTFontCreatePathForGlyph(tall, glyph.id, nil) else { continue }
            // Centered in the place of the normal glyph, so nothing gets wider.
            let left = place.x + (place.advance - glyph.advance * stretch.width) / 2
            path.addPath(digit, transform: CGAffineTransform(a: stretch.width, b: 0, c: 0, d: stretch.height, tx: left, ty: 0))
        }
        // Some fonts build a digit from parts that overlap, and an edge would show them.
        return path.normalized(using: .winding)
    }

    /// The font of Apple with a width axis is drawn bigger and narrower, so its lines keep their
    /// thickness. The others are stretched, and so is the style that is already narrow.
    private func tallFont(normal: NSFont) -> (NSFont, stretch: CGSize) {
        guard height > 1, style != .tall, let axis = Self.axis(Self.widthAxis, of: normal) else {
            return (normal, CGSize(width: 1, height: height))
        }
        let goal = Self.width("0", normal), size = fontSize * height
        var low = axis.range.lowerBound, high = axis.value
        for _ in 0..<12 {
            let middle = (low + high) / 2
            if Self.width("0", font(size: size, width: middle)) > goal { high = middle } else { low = middle }
        }
        let tall = font(size: size, width: low)
        return (tall, CGSize(width: min(1, goal / max(Self.width("0", tall), 1)),
                             height: Self.digitHeight(normal) * height / Self.digitHeight(tall)))
    }

    // MARK: Font

    private static let weightAxis = 0x7767_6874 // wght
    private static let widthAxis = 0x7764_7468 // wdth

    private func font(size: CGFloat, width: Double? = nil) -> NSFont {
        let base = style.baseFont(size: size)
        var axes: [Int: Double] = [:]
        if let weight, let axis = Self.axis(Self.weightAxis, of: base) {
            // Thinner than this is almost invisible over a photo.
            let low = max(axis.range.lowerBound, 60)
            axes[Self.weightAxis] = low + (axis.range.upperBound - low) * weight
        }
        if let width { axes[Self.widthAxis] = width }
        guard !axes.isEmpty else { return base }
        var all = CTFontCopyVariation(base) as? [Int: Double] ?? [:]
        all.merge(axes) { $1 }
        let descriptor = base.fontDescriptor.addingAttributes([.variation: all])
        return NSFont(descriptor: descriptor, size: size) ?? base
    }

    /// Where the style is between the thinnest and the thickest.
    static func normalWeight(of style: ClockStyle) -> Double {
        guard let axis = axis(weightAxis, of: style.baseFont(size: 100)) else { return 0.5 }
        let low = max(axis.range.lowerBound, 60)
        return min(max((axis.value - low) / (axis.range.upperBound - low), 0), 1)
    }

    private static func axis(_ id: Int, of font: NSFont) -> (range: ClosedRange<Double>, value: Double)? {
        let axes = CTFontCopyVariationAxes(font) as? [[String: Any]] ?? []
        guard let axis = axes.first(where: { ($0[kCTFontVariationAxisIdentifierKey as String] as? Int) == id }),
              let low = axis[kCTFontVariationAxisMinimumValueKey as String] as? Double,
              let high = axis[kCTFontVariationAxisMaximumValueKey as String] as? Double, low < high else { return nil }
        let normal = axis[kCTFontVariationAxisDefaultValueKey as String] as? Double ?? low
        let chosen = (CTFontCopyVariation(font) as? [Int: Double])?[id]
        return (low...high, chosen ?? normal)
    }

    // MARK: Measures

    private struct Glyph {
        let id: CGGlyph
        let x: CGFloat
        let advance: CGFloat
        let isDots: Bool
    }

    private static func glyphs(_ text: String, _ font: NSFont) -> [Glyph] {
        var characters = Array(text.utf16)
        var ids = [CGGlyph](repeating: 0, count: characters.count)
        CTFontGetGlyphsForCharacters(font, &characters, &ids, characters.count)
        // Every digit takes the same place, that of the widest, so the clock does not shake at each minute.
        var digits = Array("0123456789".utf16)
        var digitIDs = [CGGlyph](repeating: 0, count: digits.count)
        CTFontGetGlyphsForCharacters(font, &digits, &digitIDs, digits.count)
        let digit = digitIDs.map { id in
            var id = id
            return CTFontGetAdvancesForGlyphs(font, .horizontal, &id, nil, 1)
        }.max() ?? 0
        var x: CGFloat = 0
        return zip(characters, ids).map { character, id in
            var id = id
            let isDots = character == 0x3a
            let own = CTFontGetAdvancesForGlyphs(font, .horizontal, &id, nil, 1)
            let advance = isDots ? own : max(digit, 1)
            defer { x += advance }
            return Glyph(id: id, x: x + (advance - own) / 2, advance: own, isDots: isDots)
        }
    }

    private static func width(_ text: String, _ font: NSFont) -> CGFloat {
        glyphs(text, font).last.map { $0.x + $0.advance } ?? 0
    }

    private static func digitHeight(_ font: NSFont) -> CGFloat {
        var glyph = CGGlyph(0), text = Array("0".utf16)
        guard CTFontGetGlyphsForCharacters(font, &text, &glyph, 1),
              let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return font.capHeight }
        return max(path.boundingBoxOfPath.maxY, 1)
    }
}

extension ClockStyle {
    /// The file of the digits of the clocks of Apple, which macOS does not offer by name.
    private static let numericFile = CTFontManagerCreateFontDescriptorsFromURL(
        URL(fileURLWithPath: "/System/Library/Fonts/ADTNumeric.ttc") as CFURL) as? [CTFontDescriptor]

    /// Nil on a macOS without the file.
    private static func numeric(size: CGFloat, width: Double, weight: Double) -> NSFont? {
        guard let first = numericFile?.first else { return nil }
        // `wdth` and `wght`.
        let axes = [0x7764_7468: width, 0x7767_6874: weight]
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(first, [kCTFontVariationAttribute: axes] as CFDictionary)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil) as NSFont
    }

    /// The font of the style with its own weight.
    func baseFont(size: CGFloat) -> NSFont {
        func font(_ weight: NSFont.Weight, _ design: NSFontDescriptor.SystemDesign, italic: Bool = false) -> NSFont {
            var descriptor = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor
            descriptor = descriptor.withDesign(design) ?? descriptor
            if italic { descriptor = descriptor.withSymbolicTraits(.italic) }
            return NSFont(descriptor: descriptor, size: size) ?? .systemFont(ofSize: size, weight: weight)
        }
        return switch self {
        case .classic: font(.semibold, .serif)
        case .rounded, .stacked: font(.bold, .rounded)
        case .thin: .systemFont(ofSize: size, weight: .thin)
        case .wide: .systemFont(ofSize: size, weight: .heavy, width: .expanded)
        case .tall: .systemFont(ofSize: size, weight: .bold, width: .compressed)
        case .terminal: font(.medium, .monospaced)
        case .italic: font(.regular, .serif, italic: true)
        case .iphone: Self.numeric(size: size, width: 75, weight: 600) ?? font(.semibold, .default)
        case .condensed: Self.numeric(size: size, width: 46, weight: 600) ?? .systemFont(ofSize: size, weight: .bold, width: .compressed)
        }
    }
}
