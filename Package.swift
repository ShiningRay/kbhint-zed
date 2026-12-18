// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "kbhint-zed",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "kbhint-zed", targets: ["kbhint-zed"]),
        .library(name: "KBHintCore", targets: ["KBHintCore"]),
    ],
    targets: [
        .target(
            name: "KBHintCore",
            path: "Sources/KBHintCore"
        ),
        .executableTarget(
            name: "kbhint-zed",
            dependencies: ["KBHintCore"],
            path: "Sources/kbhint-zed"
        ),
        .testTarget(
            name: "KBHintCoreTests",
            dependencies: ["KBHintCore"],
            path: "Tests/KBHintCoreTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
