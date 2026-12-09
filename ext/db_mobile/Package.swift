// swift-tools-version: 5.9
import Foundation
import PackageDescription

// Run `ext/db_mobile/ios/build_xcframework.sh` to build the combined core + compiled Alien engine
// XCFramework at `ios/build/AlienDBMobileCore.xcframework`. When present, SwiftPM links the
// self-contained binary target (including the compiled `profile_*_native.o` engine symbols).
// Otherwise, the source C11 core target compiles with ADM_NO_NATIVE_ENGINE for contract/unit builds.
let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let prebuiltXcfRel = "ios/build/AlienDBMobileCore.xcframework"
let hasPrebuiltXcf = FileManager.default.fileExists(atPath: packageDir + "/" + prebuiltXcfRel)

let coreTarget: Target = hasPrebuiltXcf
    ? .binaryTarget(
        name: "AlienDBMobileCore",
        path: prebuiltXcfRel
    )
    : .target(
        name: "AlienDBMobileCore",
        path: "core",
        sources: [
            "adm_crc32c.c",
            "adm_store_posix.c",
            "adm_core.c",
            "adm_apple_hooks.m"
        ],
        publicHeadersPath: ".",
        cSettings: [.define("ADM_NO_NATIVE_ENGINE")],
        linkerSettings: [.linkedFramework("Foundation")]
    )

let package = Package(
    name: "AlienDBMobile",
    platforms: [.iOS(.v17)],
    products: [
        // Standalone library product with zero dependency on AlienTouchUIKit.
        .library(name: "AlienDBMobile", targets: ["AlienDBMobile"])
    ],
    targets: [
        coreTarget,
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
