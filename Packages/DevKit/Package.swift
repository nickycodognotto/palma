// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevKit",
    platforms: [.macOS("14.4")],
    products: [.library(name: "DevKit", targets: ["DevKit"])],
    targets: [
        .target(name: "DevKit"),
        .testTarget(name: "DevKitTests", dependencies: ["DevKit"]),
    ],
    swiftLanguageModes: [.v5]
)
