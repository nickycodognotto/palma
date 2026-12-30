import SwiftUI

struct TerminalTab: TabContent {
    static let height: CGFloat = 230
    /// The `#term` of the prototype.
    private static let screen = Color(red: 0x0e / 255, green: 0x0e / 255, blue: 0x10 / 255)

    @ObservedObject private var model: TerminalModel
    @Environment(\.setNotchTyping) private var setNotchTyping

    init(features: Features) {
        model = features.terminal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            favorites
            terminal
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Self.screen, in: RoundedRectangle(cornerRadius: 14))
        }
        // An ended session stays said so until the button is pressed.
        .onAppear { if !model.hasEnded { model.open() } }
        .onDisappear { setNotchTyping(false) }
        .onChange(of: model.hasEnded) { _, hasEnded in
            if hasEnded {
                setNotchTyping(false)
                AccessibilityNotification.Announcement("Sessão encerrada").post()
            }
        }
    }

    private var favorites: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(model.favorites, id: \.self) { command in
                    Button(command) {
                        model.run(command)
                        setNotchTyping(false)
                    }
                    .buttonStyle(TerminalChip())
                    .accessibilityLabel("Rodar \(command)")
                }
            }
        }
        .frame(height: 26)
    }

    @ViewBuilder private var terminal: some View {
        if model.hasEnded {
            VStack(spacing: 10) {
                Text("Sessão encerrada")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.dim)
                Button("Abrir outra") { model.open() }
                    .buttonStyle(TerminalChip())
                    .accessibilityLabel("Abrir outra sessão do terminal")
            }
        } else if let session = model.session {
            TerminalHost(model: model, session: session, onTyping: setNotchTyping)
                // A new session brings another view.
                .id(ObjectIdentifier(session))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
        } else {
            Color.clear
        }
    }
}

/// The button of a command.
private struct TerminalChip: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(minHeight: 26)
            .foregroundStyle(.white)
            .background(.white.opacity(configuration.isPressed ? 0.2 : 0.12),
                        in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
    }
}
