// swift-tools-version: 5.9
import PackageDescription

// Run `./ext/db_mobile/ios/build_xcframework.aln` on macOS first to produce
// `ios/build/AlienDBMobileCore.xcframework` containing 3 arm64 Mach-O slices
// (aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-apple-darwin) linking the
// compiled Alien engine (`profile_*_native.o`), pure-Alien host codec
// (`host_codec_native.o`), SIMD CRC32C leaf (`adm_crc32c_simd.c`), and C11/ObjC
// POSIX core with headers `adm_types.h`, `adm_store.h`, `adm_core.h`, and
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
        // SwiftPM enables -fobjc-arc for Clang targets on Darwin. Do not use
        // unsafeFlags: that would prevent downstream consumers from depending on the package.
        .target(
            name: "AlienDBMobile",
            dependencies: ["AlienDBMobileCore"],
            path: "ios/Sources/AlienDBMobile"
        )
    ],
    cLanguageStandard: .c11
)
