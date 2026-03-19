// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "PaymentsSDK",
    platforms: [.iOS(.v15)],
    products: [
        .library(
            name: "PaymentsSDK",
            targets: ["PaymentsSDK"]
        ),
    ],
    targets: [
        .target(
            name: "PaymentsSDK",
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "PaymentsSDKTests",
            dependencies: ["PaymentsSDK"]
        ),
    ]
)
