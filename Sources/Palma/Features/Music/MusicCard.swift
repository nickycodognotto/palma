import NowPlaying
import SwiftUI

/// The music on the Home tab: cover, names, controls and time.
struct MusicCard: View {
    @ObservedObject var model: MusicModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                cover
                names
                controls
            }
            if let track = model.playing, let duration = track.duration, duration > 0 {
                if track.isPlaying {
                    // Only while playing: stopped, nothing wakes the app.
                    TimelineView(.periodic(from: .now, by: 1)) { timeline in
                        time(track.elapsed(at: timeline.date), of: duration)
                    }
                } else {
                    time(track.elapsed(at: Date()), of: duration)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private var cover: some View {
        let isPaused = model.playing?.isPlaying == false
        return ZStack {
            Color(white: 0.2)
            if let image = model.track?.cover {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 20))
                    .foregroundStyle(Palette.dim)
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .saturation(isPaused ? 0.3 : 1)
        .colorMultiply(Color(white: isPaused ? 0.7 : 1))
        .scaleEffect(isPaused ? 0.88 : 1)
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.65), value: isPaused)
        .accessibilityHidden(true)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(model.playing?.title ?? "Nada tocando")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
            if let artist = model.playing?.artist, !artist.isEmpty {
                Text(artist)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.secondary)
            }
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var controls: some View {
        let isPlaying = model.playing?.isPlaying == true
        return HStack(spacing: 0) {
            button("Anterior", "backward.fill", model.previous)
            button(isPlaying ? "Pausar" : "Tocar", isPlaying ? "pause.fill" : "play.fill", model.playPause)
            button("Próxima", "forward.fill", model.next)
        }
        .disabled(model.playing == nil)
        .opacity(model.playing == nil ? 0.35 : 1)
    }

    private func button(_ name: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }

    private func time(_ elapsed: Double, of duration: Double) -> some View {
        let color = model.track.flatMap { $0.cover == nil ? nil : Color($0.palette.tint) } ?? .white
        return HStack(spacing: 10) {
            Text(clock(elapsed))
            Capsule()
                .fill(.white.opacity(0.18))
                .overlay {
                    GeometryReader { bar in
                        Rectangle()
                            .fill(color)
                            .frame(width: bar.size.width * min(1, elapsed / duration))
                    }
                }
                .clipShape(Capsule())
                .frame(height: 4)
            Text(clock(duration))
        }
        .font(.system(size: 13).monospacedDigit())
        .foregroundStyle(Palette.dim)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tempo \(clock(elapsed)) de \(clock(duration))")
    }

    /// `1:02`, or `1:02:03` from an hour on.
    private func clock(_ seconds: Double) -> String { Self.clock(seconds) }

    static func clock(_ seconds: Double) -> String {
        let total = Duration.seconds(seconds.rounded(.down))
        return seconds < 3600
            ? total.formatted(.time(pattern: .minuteSecond))
            : total.formatted(.time(pattern: .hourMinuteSecond))
    }
}
