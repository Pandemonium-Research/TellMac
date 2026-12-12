// swift-tools-version: 6.2
// Speech engine comparison for TellMac Part 3 (DECISIONS.md D-005). Kept in its own package so
// TellMac itself doesn't depend on the engines being compared.
import PackageDescription

let package = Package(
    name: "TellMacSpeechBench",
    platforms: [.macOS("26.0")],  // Apple's SpeechAnalyzer needs macOS 26
    dependencies: [
        .package(path: "../.."),
        // traits: [] keeps speech recognition and voice detection only: no prebuilt text library, TTS or diarization.
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.6", traits: []),
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", exact: "1.1.1"),
    ],
    targets: [
        .executableTarget(
            name: "speech-bench",
            dependencies: [
                .product(name: "TellMacCore", package: "TellMac"),
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
            ],
            path: "Sources/speech-bench",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
