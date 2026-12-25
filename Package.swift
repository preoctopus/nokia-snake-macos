// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NokiaSnake",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SnakeCore",
            targets: ["SnakeCore"]
        ),
        .executable(
            name: "NokiaSnake",
            targets: ["NokiaSnake"]
        )
    ],
    targets: [
        .target(
            name: "SnakeCore",
            path: "Sources/SnakeCore"
        ),
        .executableTarget(
            name: "NokiaSnake",
            dependencies: ["SnakeCore"],
            path: "Sources/NokiaSnake"
        ),
        .testTarget(
            name: "SnakeCoreTests",
            dependencies: ["SnakeCore"],
            path: "Tests/SnakeCoreTests"
        )
    ]
)
