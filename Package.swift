// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TellMac",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "tellmac-menus", targets: ["tellmac-menus"]),
    ],
    targets: [
        // Part 1 (DECISIONS.md D-004): list every menu item of a running app.
        .executableTarget(name: "tellmac-menus", path: "Sources/tellmac-menus"),
    ]
)
