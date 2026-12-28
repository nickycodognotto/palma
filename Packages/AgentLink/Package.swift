// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgentLink",
    platforms: [.macOS("14.4")],
    products: [.library(name: "AgentLink", targets: ["AgentLink"])],
    targets: [
        .target(name: "AgentLink"),
        .testTarget(name: "AgentLinkTests", dependencies: ["AgentLink"]),
    ],
    swiftLanguageModes: [.v5]
)
