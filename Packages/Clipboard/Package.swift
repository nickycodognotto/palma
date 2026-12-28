// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Clipboard",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Clipboard", targets: ["Clipboard"])],
    targets: [
        .target(name: "Clipboard"),
        .testTarget(name: "ClipboardTests", dependencies: ["Clipboard"]),
    ],
    swiftLanguageModes: [.v5]
)
