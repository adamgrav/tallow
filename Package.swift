// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Tallow",
  platforms: [.macOS(.v26)],
  products: [
    .library(name: "TallowDisplay", targets: ["TallowDisplay"])
  ],
  targets: [
    .target(name: "TallowCore"),
    .target(name: "TallowDisplay", dependencies: ["TallowCore"]),
    .testTarget(name: "TallowCoreTests", dependencies: ["TallowCore"]),
  ]
)
