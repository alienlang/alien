// swift-tools-version: 5.9
import PackageDescription

// Run `./ext/touch/ios/build_leaf_xcframework.aln` on macOS first to produce
// `ios/build/AlienTouchIosLeafS.xcframework` and `ios/build/AlienTouchCoreLeafS.xcframework`
// (aarch64-apple-ios + aarch64-apple-ios-sim, compiled with `--alien-s --hidden -O2 --verify-ir`).
let package = Package(
    name: "AlienTouchUIKit",
    platforms: [.iOS(.v17)],
    products: [.library(name: "AlienTouchUIKit", targets: ["AlienTouchUIKit"])],
    targets: [
        .binaryTarget(
            name: "AlienTouchCoreLeafS",
            path: "ios/build/AlienTouchCoreLeafS.xcframework"
        ),
        .binaryTarget(
            name: "AlienTouchIosLeafS",
            path: "ios/build/AlienTouchIosLeafS.xcframework"
        ),
        .target(
            name: "AlienTouchCore",
            dependencies: ["AlienTouchCoreLeafS"],
            path: "core",
            sources: ["am_ambp_stream.c", "am_anim.c", "am_codec.c", "am_layout.c", "am_layout_v2.c",
                      "am_primitives.c", "am_reconcile.c",
                      "am_reload.c", "am_runtime.c", "am_vm.c"],
            publicHeadersPath: "."
        ),
        // SwiftPM enables -fobjc-arc for Clang targets on Darwin. Do not use unsafeFlags.
        .target(
            name: "AlienTouchUIKit",
            dependencies: ["AlienTouchCore", "AlienTouchIosLeafS"],
            path: "ios",
            exclude: ["build", "build_leaf_xcframework.aln", "sdk",
                      "AMUIKitMockRuntime.c", "AMUIKitMockRuntime.h"],
            sources: ["AMUIKitHost.m", "am_ios_reconciler.c"],
            publicHeadersPath: "include",
            linkerSettings: [.linkedFramework("UIKit"), .linkedFramework("QuartzCore")]
        )
    ],
    cLanguageStandard: .c11
)
