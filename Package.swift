// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Manc",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MancCore"),
        .executableTarget(name: "Manc", dependencies: ["MancCore"]),
        .testTarget(name: "MancCoreTests", dependencies: ["MancCore"]),
    ]
)
