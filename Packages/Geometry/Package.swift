// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Geometry",
    platforms: [.macOS("14.4")],
    products: [.library(name: "Geometry", targets: ["Geometry"])],
    targets: [
        .target(name: "Geometry"),
        .testTarget(name: "GeometryTests", dependencies: ["Geometry"]),
    ],
    swiftLanguageModes: [.v5]
)
