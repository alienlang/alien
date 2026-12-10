// swift-tools-version: 5.9
import Foundation
import PackageDescription

// Run `./ext/media_mobile/ios/build_xcframework.aln` on macOS to produce
// `ios/build/AlienMediaCore.xcframework` containing 3 arm64 Mach-O slices
// (aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-apple-darwin).
let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let prebuiltXcfRel = "ios/build/AlienMediaCore.xcframework"
let hasPrebuiltXcf = FileManager.default.fileExists(atPath: packageDir + "/" + prebuiltXcfRel)

let coreTarget: Target = hasPrebuiltXcf
    ? .binaryTarget(
        name: "AlienMediaCore",
        path: prebuiltXcfRel
    )
    : .target(
        name: "AlienMediaCore",
        path: "core",
        sources: ["amm_core.c"],
        publicHeadersPath: ".",
        cSettings: [.define("AMM_PROFILE", to: "0")]
    )

let package = Package(
    name: "AlienMedia",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "AlienMedia", targets: ["AlienMedia"])
    ],
    targets: [
        coreTarget,
        .target(
            name: "AlienMedia",
            dependencies: ["AlienMediaCore"],
            path: "ios/Sources/AlienMedia"
        )
    ],
    cLanguageStandard: .c11
)
