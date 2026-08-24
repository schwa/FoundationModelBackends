// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "FoundationModelBackends",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .visionOS(.v27)
    ],
    products: [
        .library(name: "FoundationModelBackends", targets: ["FoundationModelBackends"]),
        .library(name: "FoundationModelBackendsUI", targets: ["FoundationModelBackendsUI"])
    ],
    targets: [
        .target(name: "FoundationModelBackends"),
        .target(name: "FoundationModelBackendsUI", dependencies: ["FoundationModelBackends"])
    ]
)
