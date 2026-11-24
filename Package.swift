// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Framecheck",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FramecheckCore", path: "Sources/FramecheckCore"),
        .executableTarget(
            name: "Framecheck",
            dependencies: ["FramecheckCore"],
            path: "Sources/Framecheck"
        ),
        .testTarget(
            name: "FramecheckTests",
            dependencies: ["FramecheckCore"],
            path: "Tests/FramecheckTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
