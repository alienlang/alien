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

Alternatively, add `ext/mobile` as a local Swift package and link its `AlienMobileUIKit` product instead of compiling the adapter and C sources in the app target. The package links `AlienMobileCore` transitively. When using the package, replace the relative `AMUIKitHost.h` include in `main.m` with `@import AlienMobileUIKit;`.

## Simulator smoke and measurement

From the repository root on a Mac with Xcode, an iOS simulator, and GNU `timeout` (`gtimeout` or `timeout` on `PATH`):

```text
sim_smoke <sim-udid> <pulse_feed.ambc> <out-dir>
sim_smoke --swift-build-only <out-dir>
```

Use `alien-run --lib-dir lib ext/mobile/ios/sdk/sim_smoke.aln` with a Darwin-capable runner, or cross-compile on Linux and link the resulting object on the Mac:

```sh
build/alien --lib-dir lib --target aarch64-apple-darwin \
  --file ext/mobile/ios/sdk/sim_smoke.aln --out-obj /tmp/SimSmoke.o
# On Apple Silicon, with the object copied over:
xcrun --sdk macosx clang -arch arm64 -mmacosx-version-min=14.0 \
  /tmp/SimSmoke.o -lpthread -lm -o /tmp/sim_smoke
```

The runner builds and signs both list-only apps in a fresh output directory. It requires a key window and accepted scroll turns from each app before taking screenshots. Each run owns its bundle IDs and removes only its apps. It shuts down the selected simulator only if it successfully booted it. The bounded worker logs to `simulator.log` and can finish cleanup after the launcher receives a normal interrupt. A forced kill of the worker itself can still leave its apps installed or the simulator booted.

UIKit `--bench-scroll` reports percentiles for synchronous batches of 100 offset requests (30 batches after 32 warmups), not frame times. `accepted_scroll_turns` counts committed frames during the requests. The SwiftUI smoke confirms observed scroll positions but does not time them. `cold` and `warm_module_cache` both recompile the SwiftUI source from scratch; only the SDK module cache is reused in the latter.

The Linux `ALIEN_MOBILE_IOS_SHIM` build verifies Objective-C arm64 Mach-O parsing without claiming an Apple SDK link or Simulator run.
