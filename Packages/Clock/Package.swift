// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Clock",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Clock", targets: ["Clock"])],
    targets: [
        .target(name: "Clock"),
        .testTarget(name: "ClockTests", dependencies: ["Clock"]),
    ],
    swiftLanguageModes: [.v5]
)
