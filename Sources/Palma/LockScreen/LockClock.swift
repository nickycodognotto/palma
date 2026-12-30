import SwiftUI
import LockScreen

/// The time, in one of the styles.
struct LockClock: View {
    let style: ClockStyle
    let fontSize: CGFloat
    let now: Date
    let locale: Locale

    var body: some View {
        Group {
            if style == .stacked {
                // Closer than the lines of a text, to stay small.
                VStack(spacing: -fontSize * 0.2) {
                    Text(twoDigits(hour))
                    Text(twoDigits(Calendar.current.component(.minute, from: now)))
                }
            } else {
                Text(now, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute().locale(locale))
            }
        }
        .font(style.font(size: fontSize))
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(now, format: .dateTime.hour().minute().locale(locale)))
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
        }
    }

    func font(size: CGFloat) -> Font {
        switch self {
        case .classic: .system(size: size, weight: .semibold, design: .serif)
        case .rounded: .system(size: size, weight: .bold, design: .rounded)
        case .thin: .system(size: size, weight: .thin)
        case .wide: .system(size: size, weight: .heavy).width(.expanded)
        case .tall: .system(size: size, weight: .bold).width(.compressed)
        case .terminal: .system(size: size, weight: .medium, design: .monospaced)
        case .italic: .system(size: size, weight: .regular, design: .serif).italic()
        case .stacked: .system(size: size, weight: .bold, design: .rounded)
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
        }
    }

    /// The height of the clock for each point of the font.
    private var heightRatio: CGFloat { self == .stacked ? 2.2 : 1.2 }

    /// The chosen size, or the largest that fits in `room`.
    func fontSize(scale: Double, room: CGFloat) -> CGFloat {
        max(1, min(normalSize * scale, room / heightRatio))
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
