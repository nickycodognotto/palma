import SwiftUI

extension LockTrack {
    /// Only for the preview in the settings and for `--render-lock`. Never on the real lock screen.
    @MainActor
    static let example: LockTrack = {
        var track = LockTrack(title: "Música de exemplo", artist: "Artista de exemplo",
                              cover: ImageRenderer(content: ExampleCover()).cgImage, isPlaying: true)
        track.duration = 214
        track.elapsed = { _ in 62 }
        return track
    }()
}

extension BatteryStatus {
    /// For the same pictures as the example song.
    static let example = BatteryStatus(percent: 80, isCharging: false, isLowPowerMode: false)
}

/// A sunset over hills.
private struct ExampleCover: View {
    private let side: CGFloat = 500

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.23, green: 0.11, blue: 0.30),
                                    Color(red: 0.96, green: 0.41, blue: 0.36),
                                    Color(red: 1, green: 0.76, blue: 0.5)],
                           startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(Color(red: 1, green: 0.94, blue: 0.79))
                .frame(width: side * 0.46)
                .offset(y: side * 0.08)
            Ellipse()
                .fill(Color(red: 0.36, green: 0.13, blue: 0.33))
                .frame(width: side * 1.5, height: side * 0.6)
                .offset(x: -side * 0.2, y: side * 0.5)
            Ellipse()
                .fill(Color(red: 0.2, green: 0.07, blue: 0.2))
                .frame(width: side * 1.3, height: side * 0.5)
                .offset(x: side * 0.3, y: side * 0.56)
        }
        .frame(width: side, height: side)
        .clipped()
    }
}
