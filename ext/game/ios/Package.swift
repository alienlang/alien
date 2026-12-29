// swift-tools-version: 5.9
// ext/game/ios/Package.swift -- Native arm64 iOS & macOS SwiftPM host for AlienGames.
import PackageDescription

let package = Package(
    name: "AlienGameHost",
    platforms: [
        .iOS(.v15),
        .macOS(.v13),
    ],
    products: [
        .library(name: "AlienGameHost", targets: ["AlienGameHost"]),
    ],
    targets: [
        .target(
            name: "AlienGameHost",
            path: "Sources/AlienGameHost"
        ),
    ]
)
