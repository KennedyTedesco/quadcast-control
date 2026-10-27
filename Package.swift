// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuadCastControl",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "3.1.0")
    ],
    targets: [
        .executableTarget(
            name: "QuadCastControl",
            dependencies: ["KeyboardShortcuts"]
        )
    ]
)
