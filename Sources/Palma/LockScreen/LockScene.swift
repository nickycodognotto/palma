import SwiftUI
import LockScreen
import NotchUI

/// All that the lock screen draws from.
struct LockPicture {
    var settings = LockSettings()
    var track: LockTrack?
    var wallpaper: Wallpaper?
    var phase = LockMachine.Phase.full
    var now = Date()
    /// Unlocked, and still over the desktop: it must hide all of it.
    var isLeaving = false
    /// Nil on a Mac without a battery.
    var battery: BatteryStatus?
    /// Nothing moves: the display is asleep, or this is only a picture.
    var isStill = false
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
    private var isYielding: Bool { picture.phase == .password && !picture.isLeaving }

    var body: some View {
        let content = picture.content
        let spring = Motion.tab.animation(reduceMotion: reduceMotion)
        ZStack(alignment: .top) {
            LockBackground(picture: picture, size: size)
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
        .overlay(alignment: .topTrailing) {
            if content.showsBattery(picture.settings), let battery = picture.battery {
                BatteryView(status: battery)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 6)
                    .padding(.top, 14)
                    .padding(.trailing, 22)
            }
        }
        // At once when leaving: the gap would show the desktop while it closed.
        .animation(picture.isLeaving ? nil : spring, value: isYielding)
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
        let isGlass = settings.clockGlass
        /// `asMask` keeps only the shape of the digits, to cut the background that shows through them.
        func stack(asMask: Bool) -> some View {
        VStack(spacing: 0) {
            if content.date {
                Text(picture.now, format: .dateTime.weekday(.wide).day().month(.wide).locale(picture.locale))
                    .font(.system(size: 20, weight: .semibold))
                    .frame(height: dateHeight)
                    .opacity(asMask ? 0 : 1)
            }
            if content.clock {
                LockClock(style: style,
                          fontSize: fit.fontSize, now: picture.now, locale: picture.locale,
                          weight: settings.clockWeight, height: fit.height, isGlass: isGlass && !asMask)
                    .padding(.top, margin)
            }
        }
        .foregroundStyle(picture.clockColor.opacity(0.92))
        // For a wallpaper as light as the text.
        .shadow(color: .black.opacity(shadowOpacity(content.background)), radius: 10)
        .padding(.top, layout.clockTop)
        }
        return ZStack(alignment: .top) {
            if isGlass && content.clock {
                LockBackdrop(picture: picture, size: size)
                    .brightness(0.22)
                    .saturation(1.3)
                    .mask(alignment: .top) { stack(asMask: true) }
                    .accessibilityHidden(true)
            }
            stack(asMask: false)
        }
    }

    /// For a picture behind as light as the text.
    private func shadowOpacity(_ background: LockContent.Background) -> Double {
        switch background {
        case .wallpaper: 0.45
        case .cover where picture.settings.backgroundStyle != .colors: 0.45
        default: 0
        }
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

/// What covers the screen, as the person chose.
struct LockBackground: View {
    let picture: LockPicture
    let size: CGSize

    var body: some View {
        switch picture.content.background {
        case .none:
            Color.clear
        case .wallpaper:
            if let wallpaper = picture.wallpaper {
                WallpaperView(image: wallpaper.image, size: size)
            }
        case .cover:
            if let track = picture.track {
                cover(track)
            }
        }
    }

    @ViewBuilder
    private func cover(_ track: LockTrack) -> some View {
        let style = picture.settings.backgroundStyle
        if style == .blurred, let image = track.softCover {
            WallpaperView(image: image, size: size)
                .overlay(Color.black.opacity(0.25))
        } else if style == .enlarged, let image = track.cover {
            WallpaperView(image: image, size: size)
                // Darker at the top, where the clock is.
                .overlay(LinearGradient(colors: [.black.opacity(0.4), .black.opacity(0.15), .black.opacity(0.3)],
                                        startPoint: .top, endPoint: .bottom))
        } else {
            CoverBackground(palette: track.palette, width: size.width)
        }
    }
}

/// The background out of focus, for what is translucent over it.
struct LockBackdrop: View {
    let picture: LockPicture
    let size: CGSize

    var body: some View {
        let soft: CGImage? = switch picture.content.background {
        case .none: nil
        case .wallpaper: picture.wallpaper?.soft
        case .cover: picture.settings.backgroundStyle == .colors ? nil : picture.track?.softCover
        }
        if let soft {
            WallpaperView(image: soft, size: size)
        } else if picture.content.background == .cover, let palette = picture.track?.palette {
            CoverBackground(palette: palette, width: size.width)
        } else {
            Color.white.opacity(0.15).frame(width: size.width, height: size.height)
        }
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
    let picture: LockPicture
    let screen: CGSize
    let track: LockTrack
    var playPause: () -> Void = {}
    var next: () -> Void = {}
    var previous: () -> Void = {}
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var style: ControlsStyle { reduceTransparency ? .dark : picture.settings.controlsStyle }

    var body: some View {
        VStack(spacing: 0) {
            Text(track.title).font(.system(size: 14, weight: .semibold))
            if !track.artist.isEmpty {
                Text(track.artist).font(.system(size: 11)).opacity(0.75)
            }
            if track.duration > 0 {
                progress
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
        // Without a plate, the text needs its own edge.
        .shadow(color: .black.opacity(style == .dark ? 0 : 0.5), radius: 6)
        .background { plate }
    }

    @ViewBuilder
    private var progress: some View {
        if track.isPlaying && !picture.isStill {
            // The only thing that changes each second, so only this is drawn again.
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                bar(at: timeline.date)
            }
        } else {
            bar(at: Date())
        }
    }

    private func bar(at date: Date) -> some View {
        let elapsed = min(track.elapsed(date), track.duration)
        let now = MusicCard.clock(elapsed), total = MusicCard.clock(track.duration)
        return HStack(spacing: 8) {
            Text(now)
            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule().frame(width: bar.size.width * elapsed / track.duration)
                }
            }
            .frame(height: 4)
            Text(total)
        }
        .font(.system(size: 10).monospacedDigit())
        .frame(height: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tempo \(now) de \(total)")
    }

    @ViewBuilder
    private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        switch style {
        case .dark:
            shape.fill(.black.opacity(0.42))
        case .glass:
            // This window is apart from the background, so it draws again the part that is behind it.
            let place = LockLayout(width: screen.width, height: screen.height).controls
            Color.clear
                .overlay(alignment: .topLeading) {
                    LockBackdrop(picture: picture, size: screen)
                        .offset(x: -place.minX, y: -place.minY)
                }
                // Keeps the white text readable over a light cover.
                .overlay(Color.black.opacity(0.32))
                .clipShape(shape)
                .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 1))
                .accessibilityHidden(true)
        case .clear:
            Color.clear
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 52, height: 30)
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
        var picture = picture
        picture.isStill = true
        let controls = LockLayout(width: size.width, height: size.height).controls
        return ZStack(alignment: .top) {
            LockScene(picture: picture, size: size)
            if picture.content.controls, let track = picture.track {
                LockControls(picture: picture, screen: size, track: track)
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
