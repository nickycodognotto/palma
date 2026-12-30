import SwiftUI
import NotchUI

/// The sides and the bottom of the notch. The top is the edge of the screen and never lights.
///
/// The path is symmetric, so its middle is the middle of the bottom.
private struct NoticeEdge: Shape {
    let shape: NotchShape

    func path(in rect: CGRect) -> Path {
        var edge = Path()
        shape.path(in: rect).forEach { element in
            switch element {
            case .move(let point): edge.move(to: point)
            case .line(let point): edge.addLine(to: point)
            case .quadCurve(let point, let control): edge.addQuadCurve(to: point, control: control)
            case .curve(let point, let first, let second): edge.addCurve(to: point, control1: first, control2: second)
            case .closeSubpath: break
            }
        }
        return edge
    }
}

/// The light of the color of the source, inside the black body.
///
/// It grows from the middle of the bottom, twice, and goes out. With "Reduce motion" it stays lit, still.
struct NoticeOutline: View {
    let color: Color
    /// A new value lights it again.
    let key: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var run = 0

    private struct Light {
        var length = 0.0
        var opacity = 0.0
    }

    private var shape: NotchShape {
        let radii = NotchLayout.radii(for: .notice)
        return NotchShape(topRadius: radii.top, bottomRadius: radii.bottom)
    }

    var body: some View {
        Group {
            if reduceMotion {
                line(length: 1)
            } else {
                Color.clear
                    .keyframeAnimator(initialValue: Light(), trigger: run) { content, light in
                        content.overlay { line(length: light.length).opacity(light.opacity) }
                    } keyframes: { _ in
                        KeyframeTrack(\.length) {
                            MoveKeyframe(0)
                            LinearKeyframe(0, duration: 0.12)
                            CubicKeyframe(1, duration: 0.9)
                            LinearKeyframe(1, duration: 0.6)
                            MoveKeyframe(0)
                            CubicKeyframe(1, duration: 0.9)
                            LinearKeyframe(1, duration: 0.6)
                        }
                        KeyframeTrack(\.opacity) {
                            MoveKeyframe(0)
                            LinearKeyframe(0, duration: 0.12)
                            LinearKeyframe(1, duration: 0.3)
                            LinearKeyframe(1, duration: 0.6)
                            LinearKeyframe(0, duration: 0.6)
                            LinearKeyframe(1, duration: 0.3)
                            LinearKeyframe(1, duration: 0.6)
                            LinearKeyframe(0, duration: 0.6)
                        }
                    }
            }
        }
        .onChange(of: key, initial: true) { run += 1 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Twice as wide as it looks: the half outside the body is clipped away.
    private func line(length: Double) -> some View {
        NoticeEdge(shape: shape)
            .trim(from: 0.5 - length / 2, to: 0.5 + length / 2)
            .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .mask { shape }
    }
}
