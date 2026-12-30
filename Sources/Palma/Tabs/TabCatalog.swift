import SwiftUI

/// What the file of each tab provides.
protocol TabContent: View {
    /// Height of the panel below the header.
    static var height: CGFloat { get }
    init(features: Features)
}

@MainActor
extension NotchTab {
    var title: String {
        switch self {
        case .home: "Início"
        case .agents: "Agentes"
        case .tray: "Bandeja"
        case .notes: "Notas"
        case .coffee: "Café"
        case .terminal: "Terminal"
        case .dev: "Dev"
        case .sound: "Som"
        case .system: "Sistema"
        }
    }

    /// Views show `TabIcon`, which draws the robot of the agents.
    var symbol: String {
        switch self {
        case .home: "house"
        case .agents: "cpu"
        case .tray: "tray"
        case .notes: "note.text"
        case .coffee: "cup.and.saucer"
        case .terminal: "terminal"
        case .dev: "chevron.left.forwardslash.chevron.right"
        case .sound: "speaker.wave.2"
        case .system: "waveform.path.ecg"
        }
    }

    var contentHeight: CGFloat { page.height }

    func content(_ features: Features) -> AnyView { page.view(features) }

    private var page: (height: CGFloat, view: (Features) -> AnyView) {
        switch self {
        case .home: Self.page(HomeTab.self)
        case .agents: Self.page(AgentsTab.self)
        case .tray: Self.page(TrayTab.self)
        case .notes: Self.page(NotesTab.self)
        case .coffee: Self.page(CoffeeTab.self)
        case .terminal: Self.page(TerminalTab.self)
        case .dev: Self.page(DevTab.self)
        case .sound: Self.page(SoundTab.self)
        case .system: Self.page(SystemTab.self)
        }
    }

    private static func page<Content: TabContent>(_: Content.Type) -> (height: CGFloat, view: (Features) -> AnyView) {
        (Content.height, { AnyView(Content(features: $0)) })
    }
}

/// The card of a tab that has no features yet.
struct TabPlaceholder: View {
    let tab: NotchTab

    var body: some View {
        PlaceholderCard(title: tab.title)
    }
}

/// A card with only a name, until its feature is built.
struct PlaceholderCard: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Palette.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Two cards side by side, with widths in the given proportion.
struct SplitRow<First: View, Second: View>: View {
    let leading: CGFloat
    let trailing: CGFloat
    @ViewBuilder let first: () -> First
    @ViewBuilder let second: () -> Second

    var body: some View {
        GeometryReader { geometry in
            let spacing: CGFloat = 8
            let width = max(0, geometry.size.width - spacing) * leading / (leading + trailing)
            HStack(spacing: spacing) {
                first().frame(width: width)
                second().frame(maxWidth: .infinity)
            }
        }
    }
}
