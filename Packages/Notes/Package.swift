// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Notes",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Notes", targets: ["Notes"])],
    targets: [
        .target(name: "Notes"),
        .testTarget(name: "NotesTests", dependencies: ["Notes"]),
    ],
    swiftLanguageModes: [.v5]
)
