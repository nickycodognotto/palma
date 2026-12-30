import SwiftUI

/// The cup of the prototype: full and steaming while the coffee is on.
struct CoffeeCup: View {
    let size: CGFloat
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = NoticeSource.coffee.color
        let line = StrokeStyle(lineWidth: 1.9 * size / 24, lineCap: .round, lineJoin: .round)
        ZStack {
            if isOn {
                CupLiquid().fill(color)
                wisp(x: 8, delay: 0, line: line)
                wisp(x: 12, delay: 0.8, line: line)
            }
            CupOutline().stroke(color, style: line)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func wisp(x: CGFloat, delay: Double, line: StrokeStyle) -> some View {
        let shape = Steam(x: x).stroke(NoticeSource.coffee.color, style: line)
        if reduceMotion {
            shape
        } else {
            // Phases: rising from below, fully seen, gone above.
            let unit = size / 24
            shape.phaseAnimator([0, 1, 2]) { content, phase in
                content
                    .opacity(phase == 1 ? 1 : 0)
                    .offset(y: CGFloat(1 - phase) * 3 * unit)
            } animation: { phase in
                switch phase {
                case 0: .linear(duration: 0.01).delay(delay)
                default: .easeInOut(duration: 1.2)
                }
            }
        }
    }
}

/// Draws in the 24 by 24 box of the prototype.
private func scaled(_ path: Path, to rect: CGRect) -> Path {
    let scale = min(rect.width, rect.height) / 24
    return path.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: rect.minX, ty: rect.minY))
}

private struct CupOutline: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 4, y: 10))
        path.addLine(to: CGPoint(x: 16, y: 10))
        path.addLine(to: CGPoint(x: 16, y: 15))
        path.addArc(tangent1End: CGPoint(x: 16, y: 19), tangent2End: CGPoint(x: 12, y: 19), radius: 4)
        path.addLine(to: CGPoint(x: 8, y: 19))
        path.addArc(tangent1End: CGPoint(x: 4, y: 19), tangent2End: CGPoint(x: 4, y: 15), radius: 4)
        path.closeSubpath()
        // Handle.
        path.move(to: CGPoint(x: 16, y: 11))
        path.addLine(to: CGPoint(x: 17.5, y: 11))
        path.addArc(tangent1End: CGPoint(x: 20, y: 11), tangent2End: CGPoint(x: 20, y: 13.5), radius: 2.5)
        path.addArc(tangent1End: CGPoint(x: 20, y: 16), tangent2End: CGPoint(x: 17.5, y: 16), radius: 2.5)
        path.addLine(to: CGPoint(x: 16, y: 16))
        return scaled(path, to: rect)
    }
}

private struct CupLiquid: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 5.5, y: 12.5))
        path.addLine(to: CGPoint(x: 14.5, y: 12.5))
        path.addLine(to: CGPoint(x: 14.5, y: 15))
        path.addArc(tangent1End: CGPoint(x: 14.5, y: 17.5), tangent2End: CGPoint(x: 12, y: 17.5), radius: 2.5)
        path.addLine(to: CGPoint(x: 8, y: 17.5))
        path.addArc(tangent1End: CGPoint(x: 5.5, y: 17.5), tangent2End: CGPoint(x: 5.5, y: 15), radius: 2.5)
        path.closeSubpath()
        return scaled(path, to: rect)
    }
}

private struct Steam: Shape {
    let x: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x, y: 7))
        path.addQuadCurve(to: CGPoint(x: x, y: 4), control: CGPoint(x: x - 1.5, y: 5.5))
        return scaled(path, to: rect)
    }
}
