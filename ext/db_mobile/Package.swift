// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AlienDBMobile",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        // Standalone library product with zero dependency on AlienTouchUIKit.
        .library(name: "AlienDBMobile", targets: ["AlienDBMobile"])
    ],
    targets: [
        .target(
            name: "AlienDBMobileCore",
            path: "core",
            sources: [
                "adm_crc32c.c",
                "adm_store_posix.c",
                "adm_core.c",
                "adm_apple_hooks.m"
            ],
            publicHeadersPath: ".",
            linkerSettings: [.linkedFramework("Foundation")]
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
