// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "desktop_multi_window",
  platforms: [
    .macOS("11.0")
  ],
  products: [
    .library(name: "desktop-multi-window", targets: ["desktop_multi_window"])
  ],
  dependencies: [],
  targets: [
    .target(
      name: "desktop_multi_window"
    )
  ]
)
