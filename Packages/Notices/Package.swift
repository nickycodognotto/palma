// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Notices",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Notices", targets: ["Notices"])],
    targets: [
        .target(name: "Notices"),
        .testTarget(name: "NoticesTests", dependencies: ["Notices"]),
    ],
    swiftLanguageModes: [.v5]
)
