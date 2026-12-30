import SwiftUI
import Geometry
import NotchState
import NotchUI
import Notices

/// What the buttons and fields of the notch do.
struct NotchActions {
    var open: () -> Void = {}
    var select: (NotchTab) -> Void = { _ in }
    var settings: () -> Void = {}
    var typing: (NotchTab, Bool) -> Void = { _, _ in }
}

private struct SetNotchTypingKey: EnvironmentKey {
    static let defaultValue: (Bool) -> Void = { _ in }
}

extension EnvironmentValues {
    /// A tab calls it with true while there is text in a field, and with false
    /// when the field is empty or goes away. The notch does not close meanwhile.
    var setNotchTyping: (Bool) -> Void {
        get { self[SetNotchTypingKey.self] }
        set { self[SetNotchTypingKey.self] = newValue }
    }
}

/// The view inside a panel: the notch at the top center.
struct NotchRootView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var state: AppState
    let features: Features
    let actions: NotchActions

    var body: some View {
        NotchView(mode: model.mode, screen: model.screen, state: state, features: features,
                  notice: model.notice, actions: actions)
            .shadow(color: .black.opacity(model.mode == .open ? 0.45 : 0), radius: 18, y: 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
    }
}

/// One black shape that changes size, with the content of the current mode.
struct NotchView: View {
    let mode: NotchMode
    let screen: ScreenInfo
    @ObservedObject var state: AppState
    let features: Features
    var notice: Notice?
    var actions = NotchActions()

    var body: some View {
        let frame = frame(of: mode)
        let radii = NotchLayout.radii(for: mode)
        let shape = NotchShape(topRadius: radii.top, bottomRadius: radii.bottom)
        shape
            .fill(.black)
            .overlay(alignment: .top) { content }
            // The moving shape uncovers the content. Nothing is ever drawn outside the black body.
            .mask { shape }
            .frame(width: frame.width, height: frame.height)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
    }

    /// Each content keeps the final size of its own mode, so it stays still while the shape moves.
    @ViewBuilder private var content: some View {
        switch mode {
        case .open:
            sized(.open) { OpenPanel(screen: screen, state: state, features: features, actions: actions) }
                .transition(.notchContent(delay: 0.05))
        case .capsLock:
            sized(.capsLock) {
                closedButton(label: "Caps Lock ligado. Abrir o notch") {
                    HStack {
                        Image(systemName: "capslock.fill")
                        Spacer()
                        Text("Caps Lock")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.ok)
                    .padding(.horizontal, 13)
                }
            }
            // The black body grows first, then the words appear on it.
            .transition(.notchContent(delay: 0.20))
        case .rest:
            sized(.rest) { closedButton(label: "Abrir o notch") { EmptyView() } }
                .transition(.notchContent(delay: 0.05))
        case .activity:
            // The view says what is happening, so the button only adds what it does.
            sized(.activity) {
                closedButton(hint: "Abrir o notch") { ActivityView(features: features) }
            }
            .transition(.notchContent(delay: 0.05))
        case .volume:
            sized(.volume) { VolumeView(model: features.volume) }
                .transition(.notchContent(delay: 0.05))
        case .notice:
            sized(.notice) { NoticeView(center: features.notices) }
                .transition(.notchContent(delay: 0.20))
        case .drop:
            sized(.drop) { DropView(model: features.tray) }
                .transition(.notchContent(delay: 0.10))
        }
    }

    private func frame(of mode: NotchMode) -> NotchFrame {
        NotchLayout.frame(for: mode, on: screen, tab: state.selectedTab, notice: notice)
    }

    private func sized(_ mode: NotchMode, @ViewBuilder content: () -> some View) -> some View {
        let frame = frame(of: mode)
        return content().frame(width: frame.width, height: frame.height, alignment: .top)
    }

    /// A button over the whole closed notch. Without a label, the content names it.
    @ViewBuilder private func closedButton(label: String? = nil, hint: String = "",
                                           @ViewBuilder content: () -> some View) -> some View {
        let button = Button(action: actions.open) {
            ZStack {
                Color.clear
                content()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if let label {
            button.accessibilityLabel(label)
        } else {
            button.accessibilityHint(hint)
        }
    }
}

extension AnyTransition {
    /// How content enters and leaves the notch: it waits for the body to grow, and is gone before the body shrinks.
    static func notchContent(delay: Double) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.22).delay(delay)),
                    removal: .opacity.animation(.easeOut(duration: 0.08)))
    }
}

enum Palette {
    static let ok = Color(red: 0x5f / 255, green: 0xd3 / 255, blue: 0x8d / 255)
    static let warning = Color(red: 1, green: 0xd2 / 255, blue: 0x4d / 255)
    static let danger = Color(red: 1, green: 0x6b / 255, blue: 0x61 / 255)
    static let dim = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
    static let secondary = Color(red: 0xc3 / 255, green: 0xc3 / 255, blue: 0xc8 / 255)
    static let card = Color.white.opacity(0.08)
}
