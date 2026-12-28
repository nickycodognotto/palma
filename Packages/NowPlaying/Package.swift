// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NowPlaying",
    platforms: [.macOS("14.4")],
    products: [.library(name: "NowPlaying", targets: ["NowPlaying"])],
    targets: [
        .target(name: "NowPlaying"),
        .testTarget(name: "NowPlayingTests", dependencies: ["NowPlaying"]),
    ],
    swiftLanguageModes: [.v5]
)
