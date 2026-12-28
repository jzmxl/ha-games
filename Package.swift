// swift-tools-version:5.9
// Only for testing the shared game code away from Xcode. The iPhone app is built from project.yml.
import PackageDescription
let package = Package(
    name: "HAGames",
    targets: [
        .target(name: "Core", path: "Core"),
        .executableTarget(name: "Checks", dependencies: ["Core"], path: "Checks"),
    ]
)
