// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "TestApp",
    platforms: [.iOS(.v15)],
    products: [
        .library(
            name: "TestApp",
            targets: ["TestApp"]
        ),
    ],
    dependencies: [
        .package(path: "../PaymentsSDK"),
    ],
    targets: [
        .target(
            name: "TestApp",
            dependencies: [
                .product(name: "PaymentsSDK", package: "PaymentsSDK"),
            ]
        ),
    ]
)
