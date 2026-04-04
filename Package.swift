// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgentIsland",
    platforms: [
        .macOS(.v15)
    ],
    targets: [
        .executableTarget(
            name: "AgentIsland",
            path: "AgentIsland",
            exclude: [
                "Assets.xcassets",
                "AgentIsland.entitlements",
                "Resources/hook-scripts",
                "Resources/SPRITE_ASSETS_TODO.md",
            ]
        )
    ]
)
