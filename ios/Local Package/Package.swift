// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Phantom Packages",
    platforms: [
        // Minimum platform version
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "Libcore",
            targets: ["Libcore"])
    ],
    dependencies: [
        // No dependencies
    ],
    targets: [
        .binaryTarget(
            name: "Libcore",
            path: "../Frameworks/Libcore.xcframework"
        )
    ]
)
