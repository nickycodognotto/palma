import SwiftUI
import Geometry
import NotchState
import NotchUI

/// What the buttons of the notch do.
struct NotchActions {
    var open: () -> Void = {}
    var select: (NotchTab) -> Void = { _ in }
    var settings: () -> Void = {}
}

/// The view inside a panel: the notch at the top center.
struct NotchRootView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var state: AppState
    let actions: NotchActions

    var body: some View {
        NotchView(mode: model.mode, screen: model.screen, state: state, actions: actions)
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
    var actions = NotchActions()

    var body: some View {
        let frame = NotchLayout.frame(for: mode, on: screen, tab: state.selectedTab)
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
            sized(.open) { OpenPanel(screen: screen, state: state, actions: actions) }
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
        case .rest, .activity:
            // The sides of the activity get their content with each feature.
            sized(mode) { closedButton(label: "Abrir o notch") { EmptyView() } }
                .transition(.notchContent(delay: 0.05))
        case .volume, .notice, .drop:
            EmptyView()
        }
    }

    private func sized(_ mode: NotchMode, @ViewBuilder content: () -> some View) -> some View {
        let frame = NotchLayout.frame(for: mode, on: screen, tab: state.selectedTab)
        return content().frame(width: frame.width, height: frame.height, alignment: .top)
    }

    private func closedButton(label: String, @ViewBuilder content: () -> some View) -> some View {
        Button(action: actions.open) {
            ZStack {
                Color.clear
                content()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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
