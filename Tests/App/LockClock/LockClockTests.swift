import CoreGraphics
import LockScreen
import SwiftUI
import Testing
@testable import Palma

private func face(_ style: ClockStyle, weight: Double? = nil, height: Double = 1) -> ClockFace {
    ClockFace(lines: ["10:09"], style: style, fontSize: 100, weight: weight, height: height)
}

private func box(_ face: ClockFace) -> CGRect { face.path(in: CGRect(origin: .zero, size: face.size)).boundingRect }

/// How much of the drawing is ink.
@MainActor private func ink(_ face: ClockFace) -> Double {
    let size = face.size, width = Int(size.width) + 1, height = Int(size.height) + 1
    var pixels = [UInt8](repeating: 0, count: width * height)
    let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    context.setFillColor(gray: 1, alpha: 1)
    context.addPath(face.path(in: CGRect(origin: .zero, size: size)).cgPath)
    context.fillPath()
    return pixels.reduce(0) { $0 + Double($1) } / 255
}

@Test(arguments: ClockStyle.allCases) func growsOnlyInHeight(style: ClockStyle) {
    let normal = box(face(style)), tall = box(face(style, height: 1.8))
    #expect(abs(tall.height / normal.height - 1.8) < 0.08)
    #expect(abs(tall.width / normal.width - 1) < 0.06)
}

@MainActor @Test(arguments: ClockStyle.allCases) func weightChangesTheInk(style: ClockStyle) {
    let thin = ink(face(style, weight: 0)), normal = ink(face(style)), thick = ink(face(style, weight: 1))
    #expect(thin <= normal && normal < thick && thin < thick)
    let own = ClockFace.normalWeight(of: style)
    #expect(own >= 0 && own < 1)
    #expect(abs(ink(face(style, weight: own)) / normal - 1) < 0.05)
}

@Test(arguments: ClockStyle.allCases) func neverPassesTheRoom(style: ClockStyle) {
    for (scale, height, room) in [(1.3, 2.2, 185.0), (0.7, 1, 185), (1.3, 1, 60)] {
        let fit = style.fit(scale: scale, height: height, weight: 1, room: room)
        let lines = style == .stacked ? ["00", "00"] : ["00:00"]
        let size = ClockFace(lines: lines, style: style, fontSize: fit.fontSize, weight: 1, height: fit.height).size
        #expect(size.height <= room + 0.5)
        #expect(fit.height >= 1)
    }
}
