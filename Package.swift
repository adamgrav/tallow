// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Tallow",
  platforms: [.macOS(.v26)],
  targets: [
    .target(name: "TallowCore"),
    .testTarget(name: "TallowCoreTests", dependencies: ["TallowCore"]),
  ]
)
