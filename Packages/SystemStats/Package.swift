// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SystemStats",
    platforms: [.macOS("14.4")],
    products: [.library(name: "SystemStats", targets: ["SystemStats"])],
    targets: [
        .target(name: "SystemStats"),
        .testTarget(name: "SystemStatsTests", dependencies: ["SystemStats"]),
    ],
    swiftLanguageModes: [.v5]
)
