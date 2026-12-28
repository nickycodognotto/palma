// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Power",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Power", targets: ["Power"])],
    targets: [
        .target(name: "Power"),
        .testTarget(name: "PowerTests", dependencies: ["Power"]),
    ],
    swiftLanguageModes: [.v5]
)
