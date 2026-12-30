// swift-tools-version: 5.9
import PackageDescription
// Build leaf and runtime XCFrameworks first (build_leaf_xcframework.aln, core/build_runtime_xcframework.aln)
let package = Package(name: "AlienTouchUIKit", platforms: [.iOS(.v17)],
    products: [.library(name: "AlienTouchUIKit", targets: ["AlienTouchUIKit"])], targets: [
        .binaryTarget(name: "AlienTouchCoreLeafS", path: "ios/build/AlienTouchCoreLeafS.xcframework"),
        .binaryTarget(name: "AlienTouchIosLeafS", path: "ios/build/AlienTouchIosLeafS.xcframework"),
        .binaryTarget(name: "AlienTouchRuntimeDebug", path: "build/AlienTouchRuntimeDebug.xcframework"),
        .binaryTarget(name: "AlienTouchRuntimeRelease", path: "build/AlienTouchRuntimeRelease.xcframework"),
        .target(name: "AlienTouchUIKit", dependencies: ["AlienTouchCoreLeafS", "AlienTouchIosLeafS",
            .byName(name: "AlienTouchRuntimeDebug", condition: .when(configuration: .debug)),
            .byName(name: "AlienTouchRuntimeRelease", condition: .when(configuration: .release))], path: ".",
            exclude: ["build", "ios/build", "ios/host", "ios/sdk", "ios/swiftui", "ios/build_leaf_xcframework.aln", "ios/ios_mock_lib.aln"],
            sources: ["ios/AMUIKitHost.m"], publicHeadersPath: "ios/include",
            cSettings: [.headerSearchPath("core"), .headerSearchPath("ios"),
                        .define("ALIEN_TOUCH_RELEASE", .when(configuration: .release)),
                        .define("ALIEN_TOUCH_DEBUG", .when(configuration: .debug))],
            linkerSettings: [.linkedFramework("UIKit"), .linkedFramework("QuartzCore")])], cLanguageStandard: .c11)
