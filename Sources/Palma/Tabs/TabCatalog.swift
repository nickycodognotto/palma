import SwiftUI

/// What the file of each tab provides.
protocol TabContent: View {
    /// Height of the panel below the header.
    static var height: CGFloat { get }
    init()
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

    var content: AnyView { page.view() }

    private var page: (height: CGFloat, view: () -> AnyView) {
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

    private static func page<Content: TabContent>(_: Content.Type) -> (height: CGFloat, view: () -> AnyView) {
        (Content.height, { AnyView(Content()) })
    }
}

/// The card of a tab that has no features yet.
struct TabPlaceholder: View {
    let tab: NotchTab

    var body: some View {
        Text(tab.title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Palette.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }
}
