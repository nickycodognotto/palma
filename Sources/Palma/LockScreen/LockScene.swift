import SwiftUI
import LockScreen
import NotchUI

/// All that the lock screen draws from.
struct LockPicture {
    var settings = LockSettings()
    var track: LockTrack?
    var wallpaper: CGImage?
    var phase = LockMachine.Phase.full
    var now = Date()
    var locale = Locale.ofMac

    var content: LockContent {
        LockContent(settings, hasMusic: track != nil, hasWallpaper: wallpaper != nil)
    }

    var clockColor: Color {
        switch settings.clockColor {
        case .white: .white
        case .cover: track.map { Color($0.palette.tint) } ?? .white
        case .custom(let hex): RGB(hex: hex).map { Color($0) } ?? .white
        }
    }
}

/// The background, the clock and the cover. The controls are in another window.
struct LockScene: View {
    let picture: LockPicture
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var layout: LockLayout { LockLayout(width: size.width, height: size.height) }
    private var isYielding: Bool { picture.phase == .password }

    var body: some View {
        let content = picture.content
        let spring = Motion.tab.animation(reduceMotion: reduceMotion)
        ZStack(alignment: .top) {
            background(content.background)
                .mask { passwordGap }
            time(content)
            if content.cover, let track = picture.track {
                LockCover(track: track, side: layout.cover.width)
                    .scaleEffect(isYielding ? 0.86 : track.isPlaying ? 1 : 0.92, anchor: .bottom)
                    .animation(spring, value: track.isPlaying)
                    .padding(.top, layout.cover.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .animation(spring, value: isYielding)
    }

    @ViewBuilder
    private func background(_ background: LockContent.Background) -> some View {
        switch background {
        case .none:
            Color.clear
        case .wallpaper:
            if let wallpaper = picture.wallpaper {
                WallpaperView(image: wallpaper, size: size)
            }
        case .cover:
            if let palette = picture.track?.palette {
                CoverBackground(palette: palette, width: size.width)
            }
        }
    }

    /// Opens softly over the password of Apple, still tinted by the background.
    private var passwordGap: some View {
        let gap = layout.password
        return ZStack {
            Rectangle()
            Ellipse()
                .frame(width: gap.width, height: gap.height)
                .blur(radius: 50)
                .position(x: gap.midX, y: gap.midY)
                .opacity(isYielding ? 0.52 : 0)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
    }

    private func time(_ content: LockContent) -> some View {
        let dateHeight: CGFloat = 24
        let margin: CGFloat = 24
        // Without a cover below, the clock may use more of the screen.
        let floor = content.cover ? layout.cover.minY : content.controls ? layout.controls.minY : size.height * 0.62
        let room = floor - layout.clockTop - dateHeight - 2 * margin
        let settings = picture.settings, style = settings.clockStyle
        let fit = style.fit(scale: settings.clockSize, height: settings.clockHeight, weight: settings.clockWeight, room: room)
        return VStack(spacing: 0) {
            if content.date {
                Text(picture.now, format: .dateTime.weekday(.wide).day().month(.wide).locale(picture.locale))
                    .font(.system(size: 20, weight: .semibold))
                    .frame(height: dateHeight)
            }
            if content.clock {
                LockClock(style: style,
                          fontSize: fit.fontSize, now: picture.now, locale: picture.locale,
                          weight: settings.clockWeight, height: fit.height)
                    .padding(.top, margin)
            }
        }
        .foregroundStyle(picture.clockColor.opacity(0.92))
        // For a wallpaper as light as the text.
        .shadow(color: .black.opacity(content.background == .wallpaper ? 0.45 : 0), radius: 10)
        .padding(.top, layout.clockTop)
    }
}

/// The wallpaper, filling the screen as macOS does.
struct WallpaperView: View {
    let image: CGImage
    let size: CGSize

    var body: some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
    }
}

private struct CoverBackground: View {
    let palette: CoverPalette
    let width: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(palette.top), Color(palette.middle), Color(palette.bottom)],
                           startPoint: .top, endPoint: .bottom)
            glow(palette.tint, opacity: 0.16, at: UnitPoint(x: 0.78, y: 0.6))
            glow(palette.bottom, opacity: 0.6, at: UnitPoint(x: 0.12, y: 0.5))
        }
    }

    private func glow(_ color: RGB, opacity: Double, at center: UnitPoint) -> some View {
        RadialGradient(colors: [Color(color).opacity(opacity), Color(color).opacity(0)],
                       center: center, startRadius: 0, endRadius: width * 0.42)
    }
}

private struct LockCover: View {
    let track: LockTrack
    let side: CGFloat

    var body: some View {
        Group {
            if let cover = track.cover {
                Image(decorative: cover, scale: 1).resizable().scaledToFill()
            } else {
                ZStack {
                    Color(track.palette.middle)
                    Image(systemName: "music.note")
                        .font(.system(size: side * 0.36))
                        .foregroundStyle(Color(track.palette.tint))
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.4), radius: 30, y: 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Capa de \(track.title)")
    }
}

/// The song and its buttons.
struct LockControls: View {
    let track: LockTrack
    var playPause: () -> Void = {}
    var next: () -> Void = {}
    var previous: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            Text(track.title).font(.system(size: 14, weight: .semibold))
            if !track.artist.isEmpty {
                Text(track.artist).font(.system(size: 11)).opacity(0.75)
            }
            HStack(spacing: 14) {
                button("backward.fill", "Música anterior", previous)
                button(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "Pausar" : "Tocar", playPause)
                button("forward.fill", "Próxima música", next)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 16)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 52, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The two windows together, for the preview and the pictures.
struct LockComposition: View {
    let picture: LockPicture
    let size: CGSize

    var body: some View {
        let controls = LockLayout(width: size.width, height: size.height).controls
        ZStack(alignment: .top) {
            LockScene(picture: picture, size: size)
            if picture.content.controls, let track = picture.track {
                LockControls(track: track)
                    .frame(width: controls.width, height: controls.height)
                    .padding(.top, controls.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }
}

extension Color {
    init(_ color: RGB) {
        self.init(.sRGB, red: color.r, green: color.g, blue: color.b)
    }
}
