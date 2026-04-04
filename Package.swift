// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgentIsland",
    platforms: [
        .macOS(.v15)
    ],
    targets: [
        .target(
            name: "AgentIslandLib",
            path: "AgentIsland",
            exclude: [
                "Assets.xcassets",
                "AgentIsland.entitlements",
                "Resources/hook-scripts",
                "Resources/SPRITE_ASSETS_TODO.md",
            ],
            sources: nil,  // all .swift files in the path
            swiftSettings: [
                .define("AGENTISLAND_LIB"),
            ]
        ),
        .executableTarget(
            name: "AgentIsland",
            dependencies: ["AgentIslandLib"],
            path: "AgentIslandApp"
        ),
        .testTarget(
            name: "AgentIslandTests",
            dependencies: ["AgentIslandLib"],
            path: "Tests"
        ),
    ]
)
