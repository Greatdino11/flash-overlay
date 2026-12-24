// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "flash-overlay",
    platforms: [.macOS(.v12)],
    products: [.executable(name: "flash-overlay", targets: ["FlashOverlay"])],
    targets: [
        // The cards and their schedule. No windows or sound, so it can be tested on its own.
        .target(name: "FlashCards"),
        .executableTarget(name: "FlashOverlay", dependencies: ["FlashCards"]),
        .testTarget(name: "FlashCardsTests", dependencies: ["FlashCards"]),
        .testTarget(name: "FlashOverlayTests", dependencies: ["FlashOverlay"]),
    ]
)
