import SwiftUI

/// The volume inside the band of the notch: icon and percentage on the left, bar on the right.
struct VolumeView: View {
    private static let barWidth: CGFloat = 68

    @ObservedObject var model: VolumeModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let percent = Int((model.level * 100).rounded())
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: model.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .frame(width: 20)
                Text("\(percent)%")
                    .monospacedDigit()
            }
            .font(.system(size: 13))
            Spacer(minLength: 0)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Rectangle()
                    .fill(.white.opacity(model.isMuted ? 0.35 : 1))
                    .frame(width: Self.barWidth * model.level)
            }
            .frame(width: Self.barWidth, height: 5)
            .clipShape(Capsule())
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: model.level)
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Volume")
        .accessibilityValue(model.isMuted ? "Sem som" : "\(percent)%")
    }
}
