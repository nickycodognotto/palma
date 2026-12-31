import SwiftUI
import LockScreen

/// The time, in one of the styles.
struct LockClock: View {
    let style: ClockStyle
    let fontSize: CGFloat
    let now: Date
    let locale: Locale
    var weight: Double?
    var height: Double = 1
    var isGlass = false

    var body: some View {
        let face = ClockFace(lines: lines, style: style, fontSize: fontSize, weight: weight, height: height)
        let size = face.size
        Group {
            if isGlass {
                // Lets through what is behind, with a lit edge.
                face.fill(.foreground.opacity(0.45))
                    .overlay(face.stroke(LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0.2), .white.opacity(0.55)],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing),
                                         lineWidth: 1))
            } else {
                face
            }
        }
            .frame(width: size.width, height: size.height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(now, format: .dateTime.hour().minute().locale(locale)))
    }

    private var lines: [String] {
        if style == .stacked {
            return [twoDigits(hour), twoDigits(Calendar.current.component(.minute, from: now))]
        }
        return [now.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute().locale(locale))
            .trimmingCharacters(in: .whitespaces)]
    }

    /// The hour alone comes with words in some languages, so it is counted here.
    private var hour: Int {
        let hour = Calendar.current.component(.hour, from: now)
        return switch locale.hourCycle {
        case .zeroToTwentyThree: hour
        case .oneToTwentyFour: hour == 0 ? 24 : hour
        case .zeroToEleven: hour % 12
        case .oneToTwelve: hour % 12 == 0 ? 12 : hour % 12
        @unknown default: hour
        }
    }

    private func twoDigits(_ value: Int) -> String {
        value.formatted(.number.precision(.integerLength(2)).locale(locale))
    }
}

extension ClockStyle {
    var name: String {
        switch self {
        case .classic: "Clássico"
        case .rounded: "Redondo"
        case .thin: "Fino"
        case .wide: "Largo"
        case .tall: "Alto"
        case .terminal: "Terminal"
        case .italic: "Itálico"
        case .stacked: "Empilhado"
        case .iphone: "iPhone"
        case .condensed: "Condensado"
        }
    }

    /// The styles look equally big, although their letters do not have the same shape.
    var normalSize: CGFloat {
        switch self {
        case .classic, .italic: 104
        case .rounded, .thin: 100
        case .wide, .terminal: 88
        case .tall: 124
        case .stacked: 78
        case .iphone: 108
        case .condensed: 132
        }
    }

    /// The chosen size and height, or the largest that fit in `room`. The height gives in first.
    func fit(scale: Double, height: Double, weight: Double?, room: CGFloat) -> (fontSize: CGFloat, height: Double) {
        let size = normalSize * scale
        func total(_ height: Double) -> CGFloat {
            ClockFace(lines: self == .stacked ? ["00", "00"] : ["00:00"], style: self, fontSize: size,
                      weight: weight, height: height).size.height
        }
        let normal = total(1)
        guard total(height) > room else { return (size, height) }
        guard normal < room else { return (max(1, size * room / normal), 1) }
        // It grows in a straight line.
        return (size, 1 + (room - normal) / (total(2) - normal))
    }
}

extension Locale {
    /// The language, region and hours of the Mac. `current` alone falls back to the
    /// languages of the app, which has no translations, and would write the date in English.
    static var ofMac: Locale {
        guard let language = preferredLanguages.first else { return .current }
        var components = Locale.Components(locale: .current)
        components.languageComponents = Locale.Language.Components(identifier: language)
        components.hourCycle = current.hourCycle
        return Locale(components: components)
    }
}
