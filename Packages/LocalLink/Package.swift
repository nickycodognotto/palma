// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LocalLink",
    platforms: [.macOS("14.4")],
    products: [.library(name: "LocalLink", targets: ["LocalLink"])],
    targets: [
        .target(name: "LocalLink"),
        .testTarget(name: "LocalLinkTests", dependencies: ["LocalLink"]),
    ],
    swiftLanguageModes: [.v5]
)
