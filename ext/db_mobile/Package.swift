// swift-tools-version: 5.9
import PackageDescription

// Run `./ext/db_mobile/ios/build_xcframework.aln` on macOS first to produce
// `ios/build/AlienDBMobileCore.xcframework` containing 3 arm64 Mach-O slices
// (aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-apple-darwin) linking the
// compiled Alien engine (`profile_*_native.o`), Typed Alien-S host codec &
// CRC32C (`adm_codec_s.o`), the storage adapter (`adm_store_posix.o`), and C11 core with headers `adm_types.h`, `adm_store.h`, `adm_core.h`, and
// `module.modulemap`.
let package = Package(
    name: "AlienDBMobile",
    platforms: [.iOS(.v17)],
    products: [
        // Standalone library product with zero dependency on AlienTouchUIKit.
        .library(name: "AlienDBMobile", targets: ["AlienDBMobile"])
    ],
    targets: [
        .binaryTarget(
            name: "AlienDBMobileCore",
            path: "ios/build/AlienDBMobileCore.xcframework"
        ),
        .target(
            name: "AlienDBMobile",
            dependencies: ["AlienDBMobileCore"],
            path: "ios/Sources/AlienDBMobile"
        )
    ],
    cLanguageStandard: .c11
)
