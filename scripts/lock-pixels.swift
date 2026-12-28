import AppKit

let folder = CommandLine.arguments[1]
var failed = false
func check(_ ok: Bool, _ text: String) { print(ok ? "ok   \(text)" : "FAIL \(text)"); if !ok { failed = true } }
func alpha(_ name: String) -> ((Double, Double) -> Double)? {
    guard let data = FileManager.default.contents(atPath: "\(folder)/\(name).png"), let image = NSBitmapImageRep(data: data) else { check(false, "\(name).png exists"); return nil }
    check(image.pixelsWide == 1408 && image.pixelsHigh == 881, "\(name) is 1408 by 881")
    return { x, y in Double(image.colorAt(x: Int(x * Double(image.pixelsWide - 1)), y: Int(y * Double(image.pixelsHigh - 1)))?.alphaComponent ?? -1) }
}
let edges = [(0.01, 0.01), (0.99, 0.01), (0.01, 0.99), (0.99, 0.99), (0.5, 0.3)]
if let a = alpha("full") { check((edges + [(0.5, 0.93)]).allSatisfy { a($0.0, $0.1) > 0.98 }, "full covers the whole screen") }
if let a = alpha("password") {
    check(edges.allSatisfy { a($0.0, $0.1) > 0.98 }, "password keeps the background around")
    check((0.35...0.75).contains(a(0.5, 0.93)), "password shows through, still tinted")
}
if let a = alpha("off") { check((edges + [(0.5, 0.5), (0.5, 0.93)]).allSatisfy { a($0.0, $0.1) == 0 }, "off draws nothing") }
exit(failed ? 1 : 0)
