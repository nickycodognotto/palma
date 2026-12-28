// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LockScreen",
    platforms: [.macOS("14.4")],
    products: [.library(name: "LockScreen", targets: ["LockScreen"])],
    targets: [
        .target(name: "LockScreen"),
        .testTarget(name: "LockScreenTests", dependencies: ["LockScreen"]),
    ],
    swiftLanguageModes: [.v5]
)
