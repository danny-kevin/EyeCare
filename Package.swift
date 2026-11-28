// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EyeCare",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "EyeCareCore", targets: ["EyeCareCore"]),
        .executable(name: "EyeCare", targets: ["EyeCare"])
    ],
    targets: [
        .target(
            name: "EyeCareCore",
            path: "Sources/EyeCareCore"
        ),
        .executableTarget(
            name: "EyeCare",
            dependencies: ["EyeCareCore"],
            path: "Sources/EyeCare"
        ),
        .testTarget(
            name: "EyeCareCoreTests",
            dependencies: ["EyeCareCore"],
            path: "Tests/EyeCareCoreTests"
        )
    ]
)
