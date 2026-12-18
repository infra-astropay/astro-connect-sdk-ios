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
            url: "https://github.com/infra-astropay/astro-connect-sdk-ios/releases/download/v1.0.18/AstroConnectSDK-1.0.18.zip",
            checksum: "8ac2491c64031ff45060c783eccd5104ca46914da1872bad98a40ae7f4a4293b"
        ),
        .binaryTarget(
            name: "AstroConnectSDKNativeKYC",
            url: "https://github.com/infra-astropay/astro-connect-sdk-ios/releases/download/v1.0.18/AstroConnectSDKNativeKYC-1.0.18.zip",
            checksum: "2d98438e3d4862ae91389a38a405f93bff8bd8b9d5f06dba2ca5b5798f8d87e1"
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
