// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AstroConnectSDK",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "AstroConnectSDK",
            targets: ["AstroConnectSDK"]
        ),
        .library(
            name: "AstroConnectSDKNativeKYC",
            targets: ["AstroConnectSDKNativeKYC", "AstroConnectNativeKYCCafLink"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/combateafraude/caf-ios-sdk.git", exact: "7.0.0")
    ],
    targets: [
        .binaryTarget(
            name: "AstroConnectSDK",
            url: "https://github.com/infra-astropay/astro-connect-sdk-ios/releases/download/v1.0.17/AstroConnectSDK-1.0.17.zip",
            checksum: "8ae9412c4cb9a5913746d7b87de00a011dd37bac4b779e8dc8766fd63de17629"
        ),
        .binaryTarget(
            name: "AstroConnectSDKNativeKYC",
            url: "https://github.com/infra-astropay/astro-connect-sdk-ios/releases/download/v1.0.17/AstroConnectSDKNativeKYC-1.0.17.zip",
            checksum: "33a4c0eefb356894bd011e977fa3e06415402ea58e3ad8c6423b2d74cf62e92b"
        ),
        .target(
            name: "AstroConnectNativeKYCCafLink",
            dependencies: [
                .product(name: "CafSDK", package: "caf-ios-sdk")
            ],
            path: "Sources/AstroConnectNativeKYCCafLink"
        )
    ]
)
