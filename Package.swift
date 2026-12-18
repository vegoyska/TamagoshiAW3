// swift-tools-version: 5.8
import PackageDescription

let package = Package(
    name: "TamagoshiAW3",
    platforms: [
        .iOS(.v15),
        .watchOS(.v8),
        .macOS(.v12)
    ],
    products: [
        .library(
            name: "TamagoshiCore",
            targets: ["TamagoshiCore"]
        )
    ],
    targets: [
        .target(
            name: "TamagoshiCore",
            path: "Sources/TamagoshiCore"
        ),
        .testTarget(
            name: "TamagoshiCoreTests",
            dependencies: ["TamagoshiCore"],
            path: "Tests/TamagoshiCoreTests"
        )
    ]
)
