// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Tim3Core",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "Tim3Core", targets: ["Tim3Core"]),
    ],
    targets: [
        .target(name: "Tim3Core"),
        .testTarget(name: "Tim3CoreTests", dependencies: ["Tim3Core"]),
    ]
)
