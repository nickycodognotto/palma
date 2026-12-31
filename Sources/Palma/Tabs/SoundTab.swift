import AppKit
import SwiftUI

struct SoundTab: TabContent {
    static let height: CGFloat = 140
    @ObservedObject private var model: SoundModel

    init(features: Features) {
        model = features.sound
    }

    var body: some View {
        content
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder private var content: some View {
        if model.isBlocked {
            message("O macOS não liberou o áudio.") {
                Button("Abrir Ajustes do Sistema", action: Self.openPrivacySettings)
                    .buttonStyle(SoundChip())
                Button("Tentar de novo", action: turnOn)
                    .buttonStyle(SoundChip())
            }
        } else if !model.isOn {
            message("Ajuste o volume de cada app. O macOS vai pedir permissão para acessar o áudio.") {
                if AgentsModel.isInsideApp {
                    Button("Ligar", action: turnOn)
                        .buttonStyle(SoundChip())
                } else {
                    Text("Para ligar, abra o Palma.app.")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
        } else if model.rows.isEmpty {
            Text("Nenhum app com som aberto.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.dim)
        } else if model.rows.count > 6 {
            ScrollView { grid.padding(.vertical, 13) }
        } else {
            grid
        }
    }

    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: 2),
                  alignment: .leading, spacing: 12) {
            ForEach(model.rows) { row in
                volumeRow(row)
            }
        }
    }

    private func volumeRow(_ row: SoundModel.Row) -> some View {
        HStack(spacing: 8) {
            AppIcon(id: row.id, name: row.name)
            Text(row.name)
                .font(.system(size: 13))
                .lineLimit(1)
                .frame(width: 58, alignment: .leading)
                .accessibilityHidden(true)
            VolumeSlider(name: row.name, volume: row.volume) { model.setVolume($0, for: row.id) }
            Button {
                model.setMuted(!row.isMuted, for: row.id)
            } label: {
                Image(systemName: row.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 13))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Silenciar \(row.name)")
            .accessibilityValue(row.isMuted ? "ligado" : "desligado")
            .accessibilityAddTraits(.isToggle)
        }
        .opacity(row.isMuted ? 0.45 : 1)
    }

    private func message<Actions: View>(_ text: String, @ViewBuilder actions: () -> Actions) -> some View {
        VStack(spacing: 10) {
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Palette.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6, content: actions)
        }
    }

    private func turnOn() {
        Task { await model.setOn(true) }
    }

    /// Privacy and Security, where the recording of the audio of the system is allowed.
    static func openPrivacySettings() {
        let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}

/// The icon of an app, or its first letter when it has none.
private struct AppIcon: View {
    let id: String
    let name: String

    /// Reading an icon takes a while, and the tab is drawn at each step of a slider.
    private static let cache = NSCache<NSString, NSImage>()

    var body: some View {
        Group {
            if let image = icon {
                Image(nsImage: image).resizable()
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(.white.opacity(0.2))
                    .overlay(Text(String(name.prefix(1))).font(.system(size: 13, weight: .bold)))
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }

    private var icon: NSImage? {
        if let image = Self.cache.object(forKey: id as NSString) { return image }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        Self.cache.setObject(image, forKey: id as NSString)
        return image
    }
}

/// Drawn here, so it also shows in the pictures of the app.
private struct VolumeSlider: View {
    let name: String
    let volume: Double
    let change: (Double) -> Void

    private static let thumb: CGFloat = 18

    var body: some View {
        GeometryReader { geometry in
            let travel = max(geometry.size.width - Self.thumb, 1)
            let position = travel * volume / 100
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18)).frame(height: 8)
                Capsule().fill(.white).frame(width: position + Self.thumb / 2, height: 8)
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .frame(width: Self.thumb, height: Self.thumb)
                    .offset(x: position)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                change(((drag.location.x - Self.thumb / 2) / travel * 100).rounded())
            })
        }
        .frame(height: 26)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Volume de \(name)")
        .accessibilityValue("\(Int(volume.rounded()))%")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(volume + 10)
            case .decrement: change(volume - 10)
            @unknown default: break
            }
        }
    }
}

private struct SoundChip: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(.white.opacity(configuration.isPressed ? 0.2 : 0.12),
                        in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
    }
}
