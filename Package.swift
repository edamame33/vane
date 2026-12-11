// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Vane",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Vane", targets: ["VaneApp"]),
    ],
    targets: [
        .target(name: "VaneCore"),
        .executableTarget(name: "VaneApp", dependencies: ["VaneCore"]),
        .testTarget(name: "VaneCoreTests", dependencies: ["VaneCore"]),
    ]
)
