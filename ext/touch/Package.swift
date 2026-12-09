// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AlienTouchUIKit",
    platforms: [.iOS(.v17)],
    products: [.library(name: "AlienTouchUIKit", targets: ["AlienTouchUIKit"])],
    targets: [
        .target(
            name: "AlienTouchCore",
            path: "core",
            sources: ["am_ambp_stream.c", "am_anim.c", "am_codec.c", "am_layout.c", "am_layout_v2.c",
                      "am_primitives.c", "am_reconcile.c",
                      "am_reload.c", "am_runtime.c", "am_vm.c"],
            publicHeadersPath: "."
        ),
        // SwiftPM enables -fobjc-arc for Clang targets on Darwin. Do not use
        // unsafeFlags: that would prevent clients from depending on the library.
        .target(
            name: "AlienTouchUIKit",
            dependencies: ["AlienTouchCore"],
            path: "ios",
            exclude: ["sdk", "test_ios_smoke.c", "AMUIKitMockRuntime.c", "AMUIKitMockRuntime.h"],
            sources: ["AMUIKitHost.m", "am_ios_reconciler.c"],
            publicHeadersPath: "include",
            linkerSettings: [.linkedFramework("UIKit"), .linkedFramework("QuartzCore")]
        )
    ],
    cLanguageStandard: .c11
)
