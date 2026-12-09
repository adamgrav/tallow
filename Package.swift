// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Tallow",
  platforms: [.macOS(.v26)],
  targets: [
    .target(name: "TallowCore"),
    .target(name: "TallowDisplay", dependencies: ["TallowCore"]),
    .executableTarget(name: "Tallow", dependencies: ["TallowCore", "TallowDisplay"]),
    .testTarget(name: "TallowCoreTests", dependencies: ["TallowCore"]),
  ]
)
