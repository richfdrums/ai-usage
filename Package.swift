// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "AIUsage",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "UsageCore"),
        .executableTarget(name: "AIUsage", dependencies: ["UsageCore"]),
        .testTarget(name: "UsageCoreTests", dependencies: ["UsageCore"]),
    ],
    swiftLanguageModes: [.v5]
)
