// swift-tools-version: 5.9
import PackageDescription
// Build leaf XCFrameworks first
let package = Package(name: "AlienTouchUIKit", platforms: [.iOS(.v17)],
    products: [.library(name: "AlienTouchUIKit", targets: ["AlienTouchUIKit"])], targets: [
        .binaryTarget(name: "AlienTouchCoreLeafS", path: "ios/build/AlienTouchCoreLeafS.xcframework"),
        .binaryTarget(name: "AlienTouchIosLeafS", path: "ios/build/AlienTouchIosLeafS.xcframework"),
        .target(name: "AlienTouchUIKit", dependencies: ["AlienTouchCoreLeafS", "AlienTouchIosLeafS"], path: ".",
            exclude: ["ios/build", "ios/sdk", "ios/swiftui", "ios/build_leaf_xcframework.aln",
                      "ios/AMUIKitMockRuntime.c", "ios/AMUIKitMockRuntime.h"],
            sources: ["core/am_ambp_stream.c", "core/am_anim.c", "core/am_codec.c",
                      "core/am_layout.c", "core/am_layout_v2.c", "core/am_primitives.c",
                      "core/am_reconcile.c", "core/am_reload.c", "core/am_runtime.c",
                      "core/am_vm.c", "ios/AMUIKitHost.m", "ios/am_ios_reconciler.c"], publicHeadersPath: "ios/include",
            cSettings: [.headerSearchPath("core"), .headerSearchPath("ios"),
                        .define("ALIEN_TOUCH_RELEASE", .when(configuration: .release)),
                        .define("ALIEN_TOUCH_DEBUG", .when(configuration: .debug))],
            linkerSettings: [.linkedFramework("UIKit"), .linkedFramework("QuartzCore")])], cLanguageStandard: .c11)
