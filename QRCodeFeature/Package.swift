// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "QRCodeFeature",
    platforms: [
        .iOS(.v12),
    ],
    products: [
        .library(
            name: "QRCodeFeature",
            targets: ["QRCodeFeature"]
        ),
    ],
    targets: [
        .target(
            name: "QRCodeFeature"
        ),
        .testTarget(
            name: "QRCodeFeatureTests",
            dependencies: ["QRCodeFeature"]
        ),
    ]
)
