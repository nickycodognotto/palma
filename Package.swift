// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Palma",
    platforms: [.macOS("14.4")],
    products: [.executable(name: "Palma", targets: ["Palma"])],
    dependencies: [
        .package(path: "Packages/Geometry"),
        .package(path: "Packages/LockScreen"),
        .package(path: "Packages/NotchState"),
        .package(path: "Packages/NotchUI"),
        .package(path: "Packages/Preferences"),
    ],
    targets: [
        .executableTarget(name: "Palma", dependencies: [
            .product(name: "Geometry", package: "Geometry"),
            .product(name: "LockScreen", package: "LockScreen"),
            .product(name: "NotchState", package: "NotchState"),
            .product(name: "NotchUI", package: "NotchUI"),
            .product(name: "Preferences", package: "Preferences"),
        ]),
    ],
    swiftLanguageModes: [.v5]
)
