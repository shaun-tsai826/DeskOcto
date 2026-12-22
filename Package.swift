// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DeskOcto",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "DeskOcto", path: "Sources/DeskOcto"),
        .testTarget(name: "DeskOctoTests", dependencies: ["DeskOcto"], path: "Tests/DeskOctoTests"),
    ]
)
