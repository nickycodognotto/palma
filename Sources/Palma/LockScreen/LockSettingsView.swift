import SwiftUI
import LockScreen

/// Everything the person can choose for the lock screen.
struct LockSettingsView: View {
    private enum ColorChoice { case white, cover, custom }

    private let store: UserDefaults
    @State private var settings: LockSettings
    /// Kept while another choice is selected.
    @State private var customColor: String
    @State private var wallpaper: Wallpaper?

    init(store: UserDefaults) {
        self.store = store
        let settings = LockSettings.load(from: store)
        _settings = State(initialValue: settings)
        if case .custom(let hex) = settings.clockColor {
            _customColor = State(initialValue: hex)
        } else {
            _customColor = State(initialValue: "#FFD60A")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Form {
                Section("Tela de bloqueio") {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle("Usar a tela de bloqueio do Palma", isOn: $settings.isOn)
                        Text("Usa uma parte interna do macOS e pode parar de funcionar depois de uma atualização. Se isso acontecer, aparece a tela normal da Apple.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("O que aparece") {
                    Toggle("Relógio", isOn: $settings.showsClock)
                    Toggle("Data", isOn: $settings.showsDate)
                    Toggle("Capa da música", isOn: $settings.showsCover)
                    Toggle("Fundo com as cores da capa", isOn: $settings.showsBackground)
                    Toggle("Controles da música", isOn: $settings.showsControls)
                    Toggle("Bateria", isOn: $settings.showsBattery)
                }
                .disabled(!settings.isOn)
                Section("Música") {
                    Picker("Fundo", selection: $settings.backgroundStyle) {
                        Text("Cores da capa").tag(BackgroundStyle.colors)
                        Text("Capa desfocada").tag(BackgroundStyle.blurred)
                        Text("Capa ampliada").tag(BackgroundStyle.enlarged)
                    }
                    .disabled(!settings.showsBackground)
                    Picker("Controles", selection: $settings.controlsStyle) {
                        Text("Escuro").tag(ControlsStyle.dark)
                        Text("Transparente").tag(ControlsStyle.glass)
                        Text("Sem fundo").tag(ControlsStyle.clear)
                    }
                    .disabled(!settings.showsControls)
                }
                .disabled(!settings.isOn)
            }
            .toggleStyle(.switch)
            .frame(width: 320)
            Form {
                Section("Prévia") {
                    LockPreview(settings: settings, wallpaper: wallpaper)
                        .frame(maxWidth: .infinity)
                }
                Section("Relógio") {
                    styles
                    slider("Tamanho", $settings.clockSize, in: LockSettings.sizeLimits)
                    slider("Altura", $settings.clockHeight, in: LockSettings.heightLimits)
                    slider("Grossura", weight, in: 0...1)
                    if settings.clockHeight != 1 || settings.clockWeight != nil {
                        Button("Voltar à altura e à grossura do estilo") {
                            settings.clockHeight = 1
                            settings.clockWeight = nil
                        }
                    }
                    color
                    Toggle("Efeito de vidro", isOn: $settings.clockGlass)
                }
                .disabled(!settings.isOn || !settings.showsClock)
            }
        }
        .formStyle(.grouped)
        .onChange(of: settings) { settings.save(to: store) }
        // Reading it here also lets macOS ask for permission while the person can answer.
        .task(id: settings.isOn) {
            guard settings.isOn, wallpaper == nil, let screen = NSScreen.screens.first else { return }
            wallpaper = await Wallpaper.load(for: screen)
        }
    }

    private var styles: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
            ForEach(ClockStyle.allCases, id: \.self) { style in
                ClockStyleButton(style: style, isSelected: settings.clockStyle == style) {
                    guard settings.clockStyle != style else { return }
                    settings.clockStyle = style
                    // Each style starts with the weight it was drawn with.
                    settings.clockWeight = nil
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Estilo do relógio")
    }

    private func slider(_ title: String, _ value: Binding<Double>, in limits: ClosedRange<Double>) -> some View {
        let percent = "\(Int((value.wrappedValue * 100).rounded()))%"
        return LabeledContent(title) {
            HStack {
                Slider(value: value, in: limits)
                    .accessibilityLabel("\(title) do relógio")
                    .accessibilityValue(percent)
                Text(percent)
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
                    .accessibilityHidden(true)
            }
        }
    }

    private var weight: Binding<Double> {
        Binding {
            settings.clockWeight ?? ClockFace.normalWeight(of: settings.clockStyle)
        } set: {
            settings.clockWeight = $0
        }
    }

    @ViewBuilder
    private var color: some View {
        Picker("Cor", selection: colorChoice) {
            Text("Branco").tag(ColorChoice.white)
            Text("Cor da capa").tag(ColorChoice.cover)
            Text("Outra").tag(ColorChoice.custom)
        }
        .accessibilityLabel("Cor do relógio")
        if colorChoice.wrappedValue == .custom {
            ColorPicker("Outra cor", selection: pickedColor, supportsOpacity: false)
                .accessibilityLabel("Escolher outra cor para o relógio")
        }
    }

    private var colorChoice: Binding<ColorChoice> {
        Binding {
            switch settings.clockColor {
            case .white: .white
            case .cover: .cover
            case .custom: .custom
            }
        } set: { choice in
            settings.clockColor = switch choice {
            case .white: .white
            case .cover: .cover
            case .custom: .custom(customColor)
            }
        }
    }

    private var pickedColor: Binding<Color> {
        Binding {
            RGB(hex: customColor).map { Color($0) } ?? .white
        } set: { color in
            guard let hex = color.hex else { return }
            customColor = hex
            settings.clockColor = .custom(hex)
        }
    }
}

/// The lock screen in miniature, with an example song.
private struct LockPreview: View {
    let settings: LockSettings
    let wallpaper: Wallpaper?

    private static let screen = CGSize(width: 1408, height: 881)
    private static let scale: CGFloat = 0.23

    private var picture: LockPicture {
        var picture = LockPicture(settings: settings, track: .example, wallpaper: wallpaper, battery: .example)
        // Also shows what the person would get by turning it on.
        picture.settings.isOn = true
        return picture
    }

    var body: some View {
        ZStack {
            // What Apple shows behind, when the background is off.
            if let wallpaper {
                WallpaperView(image: wallpaper.image, size: Self.screen)
            } else {
                Color(white: 0.3)
            }
            LockComposition(picture: picture, size: Self.screen)
        }
        .frame(width: Self.screen.width, height: Self.screen.height)
        .scaleEffect(Self.scale, anchor: .topLeading)
        .frame(width: Self.screen.width * Self.scale, height: Self.screen.height * Self.scale, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .opacity(settings.isOn ? 1 : 0.5)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Prévia da tela de bloqueio, com uma música de exemplo")
    }
}

/// A clock style as a picture.
private struct ClockStyleButton: View {
    let style: ClockStyle
    let isSelected: Bool
    let select: () -> Void

    /// The same time in every picture, so only the style changes.
    private static let time = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 10, minute: 9)) ?? Date()

    var body: some View {
        let palette = LockTrack.example.palette
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: select) {
            VStack(spacing: 4) {
                LockClock(style: style, fontSize: style.normalSize * 0.24, now: Self.time, locale: .ofMac)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(LinearGradient(colors: [Color(palette.top), Color(palette.middle)],
                                               startPoint: .top, endPoint: .bottom), in: shape)
                    .overlay(shape.strokeBorder(Color.accentColor, lineWidth: isSelected ? 3 : 0))
                Text(style.name)
                    .font(.caption)
                    .fontWeight(isSelected ? .semibold : .regular)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(style.name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
    }
}

private extension Color {
    /// `#RRGGBB`. Nil for a color that sRGB cannot describe.
    var hex: String? {
        guard let color = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        func byte(_ part: CGFloat) -> Int { Int((min(max(part, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(color.redComponent), byte(color.greenComponent), byte(color.blueComponent))
    }
}
