// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuanClashMac",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "QuanClashCoreKit",
            targets: ["QuanClashCoreKit"]
        ),
        .executable(
            name: "QuanClashMac",
            targets: ["QuanClashMac"]
        ),
    ],
    targets: [
        .target(
            name: "QuanClashCoreKit",
            path: "Sources/QuanClashCoreKit",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
        .executableTarget(
            name: "QuanClashMac",
            dependencies: ["QuanClashCoreKit"],
            path: "Sources/QuanClashMac",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
        .testTarget(
            name: "QuanClashCoreKitTests",
            dependencies: ["QuanClashCoreKit"],
            path: "Tests/QuanClashCoreKitTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
