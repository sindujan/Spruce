// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Spruce",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Spruce", targets: ["Spruce"]),
        .library(name: "SpruceCore", targets: ["SpruceCore"]),
    ],
    targets: [
        .target(
            name: "SpruceCore",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("Security")]
        ),
        .executableTarget(name: "Spruce", dependencies: ["SpruceCore"]),
        .testTarget(name: "SpruceCoreTests", dependencies: ["SpruceCore"]),
    ]
)
