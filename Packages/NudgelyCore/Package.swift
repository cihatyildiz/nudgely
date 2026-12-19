// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "NudgelyCore",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "NudgelyCore", targets: ["NudgelyCore"])
    ],
    targets: [
        .target(name: "NudgelyCore"),
        .testTarget(
            name: "NudgelyCoreTests",
            dependencies: ["NudgelyCore"]
        )
    ],
    swiftLanguageVersions: [.v5]
)
