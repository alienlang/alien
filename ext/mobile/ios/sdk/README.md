# Alien-Mobile UIKit SDK App

This source-only iOS 17 scaffold runs the full C11 host adapter with native UIKit widgets. It loads `pulse_feed.ambc` from the app bundle by default, falls back to `counter.ambc`, or registers `alien_mobile_aot_vtable` when the target defines `ALIEN_MOBILE_EMBED_AOT`.

## Build in Xcode

1. Emit bundle resources from the repository root:

   ```sh
   build/alien-run examples/mobile/emit_bytecode.aln examples/mobile/pulse_feed.aln /tmp/pulse_feed.ambc
   build/alien-run examples/mobile/emit_bytecode.aln examples/mobile/counter.aln /tmp/counter.ambc
   ```

2. Create an Objective-C iOS app target, remove the storyboard and generated app delegate, then add:
   - `ext/mobile/ios/sdk/main.m` and `Info.plist`
   - `ext/mobile/ios/AMUIKitHost.{h,m}` and `am_ios_reconciler.{h,c}`
   - the C sources and headers under `ext/mobile/core/`
   - one or both emitted `.ambc` files as Copy Bundle Resources
3. Enable ARC, target iOS 17, and add `ext/mobile/core` and `ext/mobile/ios` to Header Search Paths.

`Package.swift` is a library/Xcode integration scaffold for the adapter. The app target still links the core C sources explicitly.

## Scroll benchmark

Add `--bench-scroll` to the scheme launch arguments. After startup the app performs 500 programmatic ticks on the live `UIScrollView` and prints one JSON record containing `p50_ms`, `p95_ms`, and `p99_ms` to stdout and `NSLog`.

The Linux `ALIEN_MOBILE_IOS_SHIM` build verifies Objective-C arm64 Mach-O parsing without claiming an Apple SDK link or Simulator run.
