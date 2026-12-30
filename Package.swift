// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Palma",
    platforms: [.macOS("14.4")],
    products: [.executable(name: "Palma", targets: ["Palma"])],
    dependencies: [
        .package(path: "Packages/AgentLink"),
        .package(path: "Packages/Clipboard"),
        .package(path: "Packages/Clock"),
        .package(path: "Packages/DevKit"),
        .package(path: "Packages/Geometry"),
        .package(path: "Packages/LocalLink"),
        .package(path: "Packages/LockScreen"),
        .package(path: "Packages/NotchState"),
        .package(path: "Packages/NotchUI"),
        .package(path: "Packages/Notes"),
        .package(path: "Packages/Notices"),
        .package(path: "Packages/NowPlaying"),
        .package(path: "Packages/Power"),
        .package(path: "Packages/Preferences"),
        .package(path: "Packages/Shelf"),
        .package(path: "Packages/SystemStats"),
    ],
    targets: [
        .executableTarget(name: "Palma", dependencies: [
            .product(name: "AgentLink", package: "AgentLink"),
            .product(name: "Clipboard", package: "Clipboard"),
            .product(name: "Clock", package: "Clock"),
            .product(name: "DevKit", package: "DevKit"),
            .product(name: "Geometry", package: "Geometry"),
            .product(name: "LocalLink", package: "LocalLink"),
            .product(name: "LockScreen", package: "LockScreen"),
            .product(name: "NotchState", package: "NotchState"),
            .product(name: "NotchUI", package: "NotchUI"),
            .product(name: "Notes", package: "Notes"),
            .product(name: "Notices", package: "Notices"),
            .product(name: "NowPlaying", package: "NowPlaying"),
            .product(name: "Power", package: "Power"),
            .product(name: "Preferences", package: "Preferences"),
            .product(name: "Shelf", package: "Shelf"),
            .product(name: "SystemStats", package: "SystemStats"),
        ]),
    ],
    swiftLanguageModes: [.v5]
)
