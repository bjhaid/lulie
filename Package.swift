// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LulieCore",
    platforms: [.macOS(.v13)],
    products: [.library(name: "LulieCore", targets: ["LulieCore"])],
    targets: [
        .target(name: "LulieCore", path: "Lulie/Core"),
        .testTarget(name: "LulieCoreTests", dependencies: ["LulieCore"])
    ]
)
