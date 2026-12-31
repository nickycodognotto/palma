// Draws Resources/installer/background.tiff: swift scripts/make-installer-background.swift
import AppKit

let size = NSSize(width: 560, height: 380)
let folder = FileManager.default.temporaryDirectory.appendingPathComponent("palma-background-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: folder) }

func draw(scale: Int, to file: URL) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
                                  pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGradient(starting: NSColor(red: 1, green: 0.71, blue: 0.54, alpha: 1),
               ending: NSColor(red: 0.96, green: 0.41, blue: 0.36, alpha: 1))!
        .draw(in: NSRect(origin: .zero, size: size), angle: -90)

    // The notch, at the top like in the logo.
    NSColor.black.setFill()
    NSBezierPath(roundedRect: NSRect(x: 130, y: size.height - 72, width: 300, height: 100), xRadius: 26, yRadius: 26).fill()
    let center = NSMutableParagraphStyle()
    center.alignment = .center
    NSAttributedString(string: "Arraste o Palma para Aplicativos", attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.white, .paragraphStyle: center,
    ]).draw(in: NSRect(x: 130, y: size.height - 50, width: 300, height: 22))

    // The arrow has the shape of the prompt in the logo.
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 268, y: 208))
    arrow.line(to: NSPoint(x: 292, y: 185))
    arrow.line(to: NSPoint(x: 268, y: 162))
    arrow.lineWidth = 13
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    NSColor.white.setStroke()
    arrow.stroke()
    NSGraphicsContext.current?.flushGraphics()
    try bitmap.tiffRepresentation!.write(to: file)
}

let files = [1, 2].map { folder.appendingPathComponent("\($0).tiff") }
try draw(scale: 1, to: files[0])
try draw(scale: 2, to: files[1])
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/tiffutil")
tool.arguments = ["-cathidpicheck"] + files.map(\.path) + ["-out", "Resources/installer/background.tiff"]
try tool.run()
tool.waitUntilExit()
exit(tool.terminationStatus)
