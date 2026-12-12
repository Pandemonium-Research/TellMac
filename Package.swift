// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TellMac",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "tellmac-menus", targets: ["tellmac-menus"]),
        .executable(name: "tellmac", targets: ["tellmac"]),
        .library(name: "TellMacCore", targets: ["TellMacCore"]),
    ],
    targets: [
        // Part 1 (DECISIONS.md D-004): list every menu item of a running app.
        .executableTarget(name: "tellmac-menus", dependencies: ["TellMacCore"], path: "Sources/tellmac-menus"),

        // Part 2 (D-006, D-007): the starter command list, its safety levels and the code that runs it.
        .target(
            name: "TellMacCore",
            path: "Sources/TellMacCore",
            resources: [.process("Resources")]
        ),
        .executableTarget(name: "tellmac", dependencies: ["TellMacCore"], path: "Sources/tellmac"),
        .testTarget(name: "TellMacCoreTests", dependencies: ["TellMacCore"], path: "tests/TellMacCoreTests"),
    ]
)
