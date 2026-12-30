// swift-tools-version: 6.0
import PackageDescription

/// What the app and its tests use.
var modules: [Target.Dependency] = [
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
    .target(name: "SwiftTerm"),
]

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
        .executableTarget(name: "Palma", dependencies: modules),
        // Vendored: its own Package.swift asks for packages from the internet.
        .target(name: "SwiftTerm", path: "Vendor/SwiftTerm/Sources/SwiftTerm", exclude: ["Mac/README.md"]),
    ],
    swiftLanguageModes: [.v5]
)

// SwiftPM names the root package after its folder. If a module has that same name, build its sources here.
for name in ["Notes", "Notices"] where Context.packageDirectory.lowercased().hasSuffix("/" + name.lowercased()) {
    package.dependencies.removeAll { if case .fileSystem(_, let path) = $0.kind { path.hasSuffix("Packages/" + name) } else { false } }
    modules = modules.map { if case .productItem(name, _, _, _) = $0 { .target(name: name) } else { $0 } }
    package.targets[0].dependencies = modules
    package.targets.append(.target(name: name, path: "Packages/\(name)/Sources/\(name)"))
}

// One test target at a time, chosen by scripts/test-app.sh.
if let name = Context.environment["PALMA_TEST"] {
    package.targets.append(.testTarget(name: "App\(name)Tests", dependencies: ["Palma"] + modules, path: "Tests/App/\(name)"))
}

// SwiftPM names the root package after its folder. In a folder called "clock" (a worktree
// of that task), Packages/Clock has the same identity and cannot be a dependency, so its
// sources are built here as a target. In any other folder nothing changes.
// It stays last, so that it also reaches the test target.
if Context.packageDirectory.split(separator: "/").last?.lowercased() == "clock" {
    package.dependencies.removeAll { dependency in
        if case .fileSystem(_, let path) = dependency.kind { return path.hasSuffix("Packages/Clock") }
        return false
    }
    package.targets.append(.target(name: "Clock", path: "Packages/Clock/Sources/Clock"))
    for target in package.targets {
        target.dependencies = target.dependencies.map { dependency in
            if case .productItem(name: "Clock", _, _, _) = dependency { return "Clock" }
            return dependency
        }
    }
}
