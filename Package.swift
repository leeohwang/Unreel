// swift-tools-version:5.9
// Lets the game's rules (Unreel/Game/Core, plain Foundation, no UI) be built and
// tested on their own with `swift test`, on a Mac or on Linux. The app itself is
// still built from project.yml with XcodeGen; this file is not part of it.
import PackageDescription

let package = Package(
    name: "NectarCore",
    targets: [
        .target(name: "NectarCore", path: "Unreel/Game/Core"),
        .testTarget(name: "NectarCoreTests", dependencies: ["NectarCore"], path: "tests/NectarCoreTests"),
    ]
)
