import SwiftUI

struct SystemTab: TabContent {
    static let height: CGFloat = 100
    @ObservedObject private var model: SystemModel

    init(features: Features) {
        model = features.system
    }

    var body: some View {
        HStack(spacing: 6) {
            card("CPU", model.cpuLabel) {
                Sparkline(values: model.cpu, color: Color(red: 1, green: 0x9a / 255, blue: 0x76 / 255))
            }
            card("RAM", model.memoryLabel) {
                Sparkline(values: model.memory, color: Color(red: 0x8f / 255, green: 0xc7 / 255, blue: 1))
            }
            card("Rede", model.networkLabel) {
                Sparkline(values: model.network, color: Palette.ok)
            }
            card("Livre", model.diskLabel) {
                bar.frame(maxHeight: .infinity)
            }
        }
        // Only while on screen, so the Mac is not read with the notch closed.
        .onAppear { model.tabAppeared() }
        .onDisappear { model.tabDisappeared() }
    }

    private func card(_ name: String, _ value: String, @ViewBuilder graph: () -> some View) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Text(name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.dim)
                Spacer(minLength: 0)
                Text(value)
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
            }
            .lineLimit(1)
            graph().frame(height: 36)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(value == "–" ? "Sem leitura" : value)
    }

    private var bar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(.white).frame(width: geometry.size.width * model.diskUsed)
            }
        }
        .frame(height: 6)
    }
}

/// The line of the last readings over a soft area, scaled to the highest of them.
private struct Sparkline: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            let line = line(in: geometry.size)
            ZStack {
                Path { area in
                    guard !line.isEmpty else { return }
                    area.addPath(line)
                    area.addLine(to: CGPoint(x: geometry.size.width, y: geometry.size.height))
                    area.addLine(to: CGPoint(x: 0, y: geometry.size.height))
                    area.closeSubpath()
                }
                .fill(color.opacity(0.18))
                line.stroke(color, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            }
        }
    }

    /// Empty with less than two readings.
    private func line(in size: CGSize) -> Path {
        Path { path in
            guard values.count > 1 else { return }
            // All zeros stay at the bottom.
            let top = max((values.max() ?? 0) * 1.15, .leastNonzeroMagnitude)
            let points = values.enumerated().map { index, value in
                CGPoint(x: size.width * CGFloat(index) / CGFloat(values.count - 1),
                        y: size.height - 2 - CGFloat(value / top) * (size.height - 4))
            }
            path.addLines(points)
        }
    }
}
