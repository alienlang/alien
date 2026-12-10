// swift-tools-version: 5.9
import PackageDescription

// Run `./ext/media_mobile/ios/build_xcframework.aln` on macOS first to produce
// `ios/build/AlienMediaCore.xcframework` containing 3 arm64 Mach-O slices
// (aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-apple-darwin) with a
// headers-only directory containing `amm_core.h` and `module.modulemap`.
let package = Package(
    name: "AlienMedia",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "AlienMedia", targets: ["AlienMedia"])
    ],
    targets: [
        .binaryTarget(
            name: "AlienMediaCore",
            path: "ios/build/AlienMediaCore.xcframework"
        ),
        .target(
            name: "AlienMedia",
            dependencies: ["AlienMediaCore"],
            path: "ios/Sources/AlienMedia"
        ),
        .testTarget(
            name: "AlienMediaTests",
            dependencies: ["AlienMedia"],
            path: "ios/Tests/AlienMediaTests"
        )
    ],
    cLanguageStandard: .c11
)
