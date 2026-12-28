// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Preferences",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Preferences", targets: ["Preferences"])],
    targets: [
        .target(name: "Preferences"),
        .testTarget(name: "PreferencesTests", dependencies: ["Preferences"]),
    ],
    swiftLanguageModes: [.v5]
)
