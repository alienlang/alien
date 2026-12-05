// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AlienMobileUIKit",
    platforms: [.iOS(.v17)],
    products: [.library(name: "AlienMobileUIKit", targets: ["AlienMobileUIKit"])],
    targets: [
        .target(
            name: "AlienMobileUIKit",
            path: ".",
            exclude: ["sdk", "test_ios_smoke.c", "AMUIKitMockRuntime.c", "AMUIKitMockRuntime.h", "Package.swift"],
            sources: ["AMUIKitHost.m", "am_ios_reconciler.c"],
            publicHeadersPath: ".",
            cSettings: [.headerSearchPath("../core")],
            linkerSettings: [.linkedFramework("UIKit"), .linkedFramework("QuartzCore")]
        )
    ]
)
