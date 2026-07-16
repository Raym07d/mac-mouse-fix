// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MacMouseFix",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "MacMouseFix",
            targets: ["MacMouseFix"]
        )
    ],
    targets: [
        .executableTarget(
            name: "MacMouseFix",
            path: "Sources/MacMouseFix"
        )
    ]
)
