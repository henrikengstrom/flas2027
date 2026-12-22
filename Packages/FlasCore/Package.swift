// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlasCore",
    platforms: [.macOS(.v15), .watchOS("27.0")],
    products: [
        .library(name: "FlasCore", targets: ["FlasCore"])
    ],
    targets: [
        .target(name: "FlasCore"),
        .testTarget(name: "FlasCoreTests", dependencies: ["FlasCore"])
    ],
    swiftLanguageModes: [.v6]
)
