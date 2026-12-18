// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Spruce",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Spruce", targets: ["Spruce"]),
        .library(name: "SpruceCore", targets: ["SpruceCore"]),
    ],
    dependencies: [
        // Software updates (https://sparkle-project.org). Pinned to an exact version: a new Sparkle is adopted
        // deliberately, with a test update, because it is the code that installs new versions of Spruce.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0"),
    ],
    targets: [
        .target(
            name: "SpruceCore",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("Security")]
        ),
        .executableTarget(
            name: "Spruce",
            dependencies: ["SpruceCore", .product(name: "Sparkle", package: "Sparkle")],
            // SwiftPM adds no runpath for frameworks inside an app bundle, so without this Spruce.app can't load
            // Sparkle.framework from Contents/Frameworks. (`swift run` finds it through SwiftPM's own @loader_path.)
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .testTarget(name: "SpruceCoreTests", dependencies: ["SpruceCore"]),
    ]
)
