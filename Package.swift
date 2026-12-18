// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "manc",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "mancCore"),
        .executableTarget(name: "manc", dependencies: ["mancCore"]),
        .testTarget(name: "mancCoreTests", dependencies: ["mancCore"]),
    ]
)
