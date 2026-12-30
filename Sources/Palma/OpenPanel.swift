import SwiftUI
import Geometry
import NotchUI

/// The open notch: tabs, clock and battery at the top, then the chosen tab.
struct OpenPanel: View {
    let screen: ScreenInfo
    @ObservedObject var state: AppState
    let features: Features
    let actions: NotchActions
    @Namespace private var pill

    var body: some View {
        VStack(spacing: NotchLayout.headerSpacing) {
            header.frame(height: NotchGeometry.closed(on: screen).height)
            // Captured, so a tab that is leaving still answers for itself.
            let tab = state.selectedTab
            tab.content(features)
                .environment(\.setNotchTyping) { actions.typing(tab, $0) }
                .frame(maxWidth: .infinity)
                .frame(height: tab.contentHeight)
                .id(tab)
                .transition(.opacity)
        }
        .padding(.horizontal, NotchLayout.padding)
        .padding(.bottom, NotchLayout.padding)
    }

    private var header: some View {
        HStack(spacing: 0) {
            ForEach(state.tabs, id: \.self, content: tabButton)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                if state.isCapsLockOn {
                    Image(systemName: "capslock.fill")
                        .foregroundStyle(Palette.ok)
                        .accessibilityLabel("Caps Lock ligado")
                }
                // Inside the open panel only, so the clock stops when it closes.
                TimelineView(.everyMinute) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                if let battery = state.battery {
                    BatteryView(status: battery)
                }
                Button(action: actions.settings) {
                    Image(systemName: "slider.horizontal.3")
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.dim)
                .accessibilityLabel("Abrir ajustes")
                .help("Ajustes")
            }
            .font(.system(size: 13))
            .foregroundStyle(Palette.secondary)
            .fixedSize()
        }
    }

    private func tabButton(_ tab: NotchTab) -> some View {
        let isSelected = tab == state.selectedTab
        return Button {
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            withAnimation(Motion.tab.animation(reduceMotion: reduceMotion)) {
                actions.select(tab)
            }
        } label: {
            TabIcon(tab: tab)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 26, height: 26)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(.white.opacity(0.15))
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? .white : Palette.dim)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help(tab.title)
    }
}
