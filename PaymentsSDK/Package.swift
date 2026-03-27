// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "PaymentsSDK",
    defaultLocalization: "en",
    platforms: [.iOS(.v15)],
    products: [
        .library(
            name: "PaymentsSDK",
            targets: ["PaymentsSDK"]
        )
    ],
    targets: [
        .target(
            name: "PaymentsSDK",
            resources: [
                .process("Views/Resources"),
                .process("Views/Localization")
            ]
        ),
        .testTarget(
            name: "PaymentsSDKTests",
            dependencies: ["PaymentsSDK"]
        )
    ]
)
