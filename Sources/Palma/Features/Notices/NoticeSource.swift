import SwiftUI
import Preferences

/// Who a notice comes from. The raw value is `Notice.source`.
enum NoticeSource: String, CaseIterable {
    case claude, codex, octtum, timer, coffee, github, command, longCommand, battery, system, tray

    /// Names this version does not know come from a command.
    init(_ source: String) {
        self = NoticeSource(rawValue: source) ?? .command
    }

    /// The switch of the settings that silences it. The tray has none.
    var feature: Feature? {
        switch self {
        case .claude: .noticeClaude
        case .codex: .noticeCodex
        case .octtum: .noticeOcttum
        case .timer: .noticeTimer
        case .coffee: .noticeCoffee
        case .github: .noticeGitHub
        case .command: .noticeCommand
        case .longCommand: .noticeLongCommand
        case .battery: .noticeBattery
        case .system: .noticeSystem
        case .tray: nil
        }
    }

    var name: String {
        switch self {
        case .claude: "Claude Code"
        case .codex: "Codex"
        case .octtum: "Octtum"
        case .timer: "Timer"
        case .coffee: "Café"
        case .github: "GitHub"
        case .command, .longCommand: "Terminal"
        case .battery: "Energia"
        case .system: "Sistema"
        case .tray: "Bandeja"
        }
    }

    var symbol: String {
        switch self {
        case .claude: "sparkle"
        case .codex: "chevron.right"
        case .octtum: "circle.hexagongrid.fill"
        case .timer: "bell.fill"
        case .coffee: "cup.and.saucer.fill"
        case .github: "arrow.triangle.pull"
        case .command, .longCommand: "terminal"
        case .battery: "bolt.fill"
        case .system: "desktopcomputer"
        case .tray: "tray.fill"
        }
    }

    var color: Color {
        switch self {
        case .claude: Color(hex: 0xe8896a)
        case .codex: Color(hex: 0x8fc7ff)
        case .octtum: Color(hex: 0x7ff0c0)
        case .timer: Color(hex: 0xffc861)
        case .coffee: Color(hex: 0xedbd8c)
        case .github: Color(hex: 0xc9b8ff)
        case .command: Color(hex: 0xff9a76)
        case .longCommand: Color(hex: 0x5fd38d)
        case .battery: Color(hex: 0x5fd38d)
        case .system: Color(hex: 0xe9e9ee)
        case .tray: Color(hex: 0xff9a76)
        }
    }
}

/// The small colored square with the symbol of a source.
struct SourceMark: View {
    let source: NoticeSource
    var size: CGFloat = 26

    var body: some View {
        // Octtum is drawn the other way around: its color on a dark square.
        let isDark = source == .octtum
        RoundedRectangle(cornerRadius: size * 0.26)
            .fill(isDark ? Color(hex: 0x07130f) : source.color)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: source.symbol)
                    .font(.system(size: size * 0.54, weight: .semibold))
                    .foregroundStyle(isDark ? source.color : Color(hex: 0x1a0d08))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(source.name)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xff) / 255,
                  green: Double(hex >> 8 & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
}
