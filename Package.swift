// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Starling",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "StarlingCore"),
        .executableTarget(name: "Starling", dependencies: ["StarlingCore"]),
        .testTarget(name: "StarlingCoreTests", dependencies: ["StarlingCore"]),
    ],
    swiftLanguageModes: [.v5]
)
