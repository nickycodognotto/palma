// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotchUI",
    platforms: [.macOS("14.4")],
    products: [.library(name: "NotchUI", targets: ["NotchUI"])],
    targets: [
        .target(name: "NotchUI"),
        .testTarget(name: "NotchUITests", dependencies: ["NotchUI"]),
    ],
    swiftLanguageModes: [.v5]
)
