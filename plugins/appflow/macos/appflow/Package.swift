// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "appflow",
    platforms: [
        .macOS("11.0")
    ],
    products: [
        .library(name: "appflow", targets: ["appflow"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "appflow",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            path: "Sources/appflow"
        )
    ]
)
