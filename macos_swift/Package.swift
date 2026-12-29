// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "QuanClash",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "QuanClash", targets: ["QuanClash"])
    ],
    targets: [
        .executableTarget(
            name: "QuanClash",
            path: "Sources/QuanClash",
            resources: [
                .process("Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreImage"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("Security")
            ]
        ),
        .testTarget(
            name: "QuanClashTests",
            dependencies: ["QuanClash"],
            path: "Tests/QuanClashTests"
        )
    ]
)
