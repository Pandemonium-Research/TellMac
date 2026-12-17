// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TellMac",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "tellmac-menus", targets: ["tellmac-menus"]),
        .executable(name: "tellmac", targets: ["tellmac"]),
        .executable(name: "TellMacApp", targets: ["TellMacApp"]),
        .library(name: "TellMacCore", targets: ["TellMacCore"]),
    ],
    dependencies: [
        // The trained command model runs on the GPU with Apple's MLX (D-012, D-013). Building needs Xcode 27.2's
        // Metal compiler: build with DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer (README).
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMinor(from: "3.32.3")),
        // Reads the model's tokenizer (approved by the user with mlx-swift, 12 Dec 2026).
        .package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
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
        // Part 3 (D-012, D-013): the trained FunctionGemma model, kept apart so TellMacCore stays light.
        .target(
            name: "TellMacModel",
            dependencies: [
                "TellMacCore",
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "Tokenizers", package: "swift-transformers"),
            ],
            path: "Sources/TellMacModel"
        ),
        // The listening session (D-009 to D-022), shared by the tellmac tool and TellMac.app (D-023).
        .target(name: "TellMacListen", dependencies: ["TellMacCore", "TellMacModel"], path: "Sources/TellMacListen"),
        .executableTarget(name: "tellmac", dependencies: ["TellMacCore", "TellMacModel", "TellMacListen"], path: "Sources/tellmac"),
        // TellMac.app (D-023): the menu-bar app. scripts/make-app.sh builds it into dist/TellMac.app.
        .executableTarget(name: "TellMacApp", dependencies: ["TellMacCore", "TellMacModel", "TellMacListen"], path: "Sources/TellMacApp"),
        .testTarget(name: "TellMacCoreTests", dependencies: ["TellMacCore"], path: "tests/TellMacCoreTests"),
    ]
)
