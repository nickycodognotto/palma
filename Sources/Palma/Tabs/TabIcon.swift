import SwiftUI

/// The icon of a tab. SF Symbols has no robot, so that one is drawn here.
struct TabIcon: View {
    let tab: NotchTab

    var body: some View {
        if tab == .agents {
            RobotShape()
                .stroke(style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
                .frame(width: 17, height: 17)
        } else {
            Image(systemName: tab.symbol)
        }
    }
}

/// The robot of the prototype, on a grid of 24 by 24.
struct RobotShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRoundedRect(in: CGRect(x: 5, y: 7, width: 14, height: 12), cornerSize: CGSize(width: 3, height: 3))
        for (x, y, length) in [(12.0, 3.0, 4.0), (9, 12, 2), (15, 12, 2), (2, 12, 3), (22, 12, 3)] {
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + length))
        }
        let scale = min(rect.width, rect.height) / 24
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }
}
