// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ValleyRush",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "ValleyRush",
            targets: ["ValleyRush"]
        ),
    ],
    targets: [
        .target(
            name: "ValleyRush",
            path: "Sources/ValleyRush",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
