// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "RetroShelf",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "RetroShelf", targets: ["RetroShelf"]),
        // A tiny libretro core used only to test the emulator frontend without downloading anything.
        .library(name: "TestCore", type: .dynamic, targets: ["TestCore"]),
    ],
    targets: [
        .target(
            name: "CRetro",
            path: "Sources/CRetro",
            cSettings: [.define("GL_SILENCE_DEPRECATION")],
            linkerSettings: [.linkedFramework("OpenGL")]
        ),
        .target(name: "TestCore", path: "Sources/TestCore"),
        .executableTarget(
            name: "RetroShelf",
            dependencies: ["CRetro"],
            path: "Sources/RetroShelf",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("GameController"),
                .linkedFramework("AVFoundation"),
            ]
        ),
    ]
)
