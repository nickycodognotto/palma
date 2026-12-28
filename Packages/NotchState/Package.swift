// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotchState",
    platforms: [.macOS("14.4")],
    products: [.library(name: "NotchState", targets: ["NotchState"])],
    targets: [
        .target(name: "NotchState"),
        .testTarget(name: "NotchStateTests", dependencies: ["NotchState"]),
    ],
    swiftLanguageModes: [.v5]
)
