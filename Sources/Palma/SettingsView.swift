import SwiftUI
import Preferences

/// Order and visibility of the tabs, the switches, and the lock screen.
struct SettingsView: View {
    @ObservedObject var state: AppState
    let features: Features
    let lockStore: UserDefaults
    let onChange: () -> Void

    private static let general: [(Feature, String)] = [
        (.openOnHover, "Abrir ao passar o mouse"),
        (.volumeInNotch, "Volume do Mac no notch"),
        (.screenshotsInTray, "Guardar prints na Bandeja"),
        (.clockSound, "Som no timer e no alarme"),
    ]
    private static let closed: [(Feature, String)] = [
        (.closedMusic, "Música"),
        (.closedTimer, "Timer"),
        (.closedAgents, "Agentes trabalhando"),
        (.closedCoffee, "Cafezinho"),
    ]
    private static let notices: [(Feature, String)] = [
        (.noticeClaude, "Claude Code"),
        (.noticeCodex, "Codex"),
        (.noticeOcttum, "Octtum"),
        (.noticeTimer, "Timer e alarme"),
        (.noticeCoffee, "Fim do café"),
        (.noticeCapsLock, "Caps Lock (fica até desligar)"),
        (.noticeGitHub, "GitHub: testes e revisões"),
        (.noticeLongCommand, "Comando demorado terminou"),
        (.noticeCommand, "Comando notify"),
        (.noticeBattery, "Bateria e energia"),
        (.noticeSystem, "Fones, Wi-Fi e disco"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            tabs
            Divider()
            UpdatesBar(model: features.updates)
        }
        .frame(width: 720)
    }

    private var tabs: some View {
        TabView {
            notch.tabItem { Text("Notch") }
            connections.tabItem { Text("Conexões") }
            LockSettingsView(store: lockStore).tabItem { Text("Tela de bloqueio") }
        }
        .padding(.top, 10)
        .frame(width: 720, height: 660)
    }

    private var connections: some View {
        Form {
            AgentsSettings(model: features.agents)
            PermissionSettings(model: features.permissions)
            QuotaSettings(model: features.quota)
            LongCommandSettings(model: features.longCommands)
            TerminalSettings(model: features.terminal)
            SoundSettings(model: features.sound)
            NotesSettings(model: features.notes)
            DevSettings(model: features.dev)
        }
        .formStyle(.grouped)
    }

    private var notch: some View {
        HStack(alignment: .top, spacing: 0) {
            Form {
                Section("Abas") {
                    let tabs = state.preferences.allTabs
                    ForEach(Array(tabs.enumerated()), id: \.element) { index, tab in
                        tabRow(tab, isFirst: index == 0, isLast: index == tabs.count - 1)
                    }
                }
                section("Geral", Self.general)
                VolumeSettings(model: features.volume)
            }
            Form {
                section("Mostrar com o notch fechado", Self.closed)
                section("Avisos", Self.notices)
            }
        }
        .formStyle(.grouped)
    }

    private func tabRow(_ tab: NotchTab, isFirst: Bool, isLast: Bool) -> some View {
        let isVisible = state.tabs.contains(tab)
        return HStack {
            Label { Text(tab.title) } icon: { TabIcon(tab: tab) }
            Spacer()
            moveButton("chevron.up", label: "Subir \(tab.title)", tab: tab, by: -1).disabled(isFirst)
            moveButton("chevron.down", label: "Descer \(tab.title)", tab: tab, by: 1).disabled(isLast)
            Toggle("Mostrar \(tab.title)", isOn: Binding(
                get: { isVisible },
                set: { visible in
                    state.preferences.setVisible(visible, for: tab)
                    onChange()
                }))
                .labelsHidden()
                .toggleStyle(.switch)
                // The last visible tab cannot be hidden.
                .disabled(state.tabs == [tab])
        }
    }

    private func moveButton(_ symbol: String, label: String, tab: NotchTab, by offset: Int) -> some View {
        Button {
            state.preferences.move(tab, by: offset)
            onChange()
        } label: {
            Image(systemName: symbol)
        }
        .accessibilityLabel(label)
        .help(label)
    }

    private func section(_ title: String, _ features: [(Feature, String)]) -> some View {
        Section(title) {
            ForEach(features, id: \.0) { feature, label in
                Toggle(label, isOn: Binding(
                    get: { state.preferences.isOn(feature) },
                    set: { on in
                        state.preferences.set(feature, on: on)
                        onChange()
                    }))
                    .toggleStyle(.switch)
            }
        }
    }
}
