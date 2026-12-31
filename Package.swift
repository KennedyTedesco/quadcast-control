// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuadCastControl",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "QuadCastControl", targets: ["QuadCastControl"])
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "3.1.0")
    ],
    targets: [
        .target(
            name: "QuadCastKit",
            dependencies: ["KeyboardShortcuts"]
        ),
        .executableTarget(
            name: "QuadCastControl",
            dependencies: ["QuadCastKit", "KeyboardShortcuts"]
        ),
        .executableTarget(
            name: "RenderAssets",
            dependencies: ["QuadCastKit", "KeyboardShortcuts"],
            path: "tools/RenderAssets"
        ),
        .testTarget(
            name: "QuadCastKitTests",
            dependencies: ["QuadCastKit"]
        ),
    ]
)
