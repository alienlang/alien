# AlienTouch UIKit SDK App

This source-only iOS 17 scaffold runs the full UIKit host, written in Typed Alien-S, over the Typed Alien-S engine, with native UIKit widgets. The core has no C file: `build_runtime.aln` builds the runtime object for the mode a configuration needs, and `am_runtime.h` stays as the header C and Objective-C callers read. It loads `pulse_feed.ambc` from the app bundle by default, falls back to `counter.ambc`, or registers an embedded AOT module when you build `app_aot.als`. The app and scene delegates are Typed Alien-S: `app_scene.als` creates their Objective-C classes at launch. The app target needs neither Objective-C source of its own nor an Alien runtime. It runs on arm64 devices and simulators only.

## Build in Xcode

1. Emit bundle resources from the repository root:

   ```sh
   build/alien-run examples/touch/emit_bytecode.aln examples/touch/pulse_feed.aln /tmp/pulse_feed.ambc
   build/alien-run examples/touch/emit_bytecode.aln examples/touch/counter.aln /tmp/counter.ambc
   ```

2. Create an Objective-C iOS app target, remove the storyboard and generated app delegate, then add:
   - `Info.plist`, and the app entry and symbol companion. Build them:

     ```sh
     build/alien-run --lib-dir lib ext/touch/ios/sdk/build_app.aln build/alien \
       aarch64-apple-ios /tmp/sdk_app.o ext/touch/ios/sdk ext/touch/ios/sdk/app_main.als
     build/alien --alien-s --hidden --allow-extern-c --target aarch64-apple-ios --minos 17.0 -O2 \
       --file ext/touch/ios/sdk/sdk_symbols.als --out-obj /tmp/sdk_symbols.o
     ```

     Link both objects and set Other Linker Flags to `-Wl,-e,_am_touch_sdk_main`. For an embedded AOT module,
     build `app_aot.als` instead and emit the module with the symbol prefix `am_touch_aot`.
   - `ext/touch/ios/AMUIKitHost.{h,m}` and `am_ios_reconciler.h`
   - `uikit_host.o` and `uikit_host_symbols.o`, the methods of `AMUIKitViewController` in Typed Alien-S. A debug build also links
     `uikit_host_dev.o`, which has hot reload, gesture tapes and the error label:

     ```sh
     build/alien-run --lib-dir lib ext/touch/ios/host/join_host.aln objects build/alien aarch64-apple-ios 17.0 /tmp/
     build/alien-run --lib-dir lib ext/touch/ios/host/join_host.aln dev build/alien aarch64-apple-ios 17.0 /tmp/
     ```

     `AMUIKitHost.m` decides: without `ALIEN_TOUCH_RELEASE` and `ALIEN_TOUCH_AOT_ONLY` it is a debug build. If the link then fails on
     `_am_uikit_host_dev`, add the object, or define `ALIEN_TOUCH_RELEASE` for an app to ship.
   - `am_ios_host.o`, which implements `am_ios_reconciler.h`, and for dev builds also
     `am_ios_host_dev.o`. Compile each with
     `build/alien --alien-s --allow-extern-c --target aarch64-apple-ios --minos 17.0 -Os --verify-ir
     --file ext/touch/ios/<name>.als --out-obj /tmp/<name>.o`. Do not add `--hidden`: these are public C-ABI symbols.
     Keep `--hidden` on the inner leaves below.
   - `am_ios_leaf_s.o`, `am_core_leaf_s.o`, `am_core_aot_leaf_s.o`, `am_anim_abi.o` (from
     `ext/touch/core/am_anim_abi.als`, with `--allow-fp-simd` added to the flags below), `am_codec_leaf_s.o` (from
     `ext/touch/core/am_codec_leaf_s.als`), `am_rt_leaf_s.o` (the value runtime, from
     `ext/touch/core/am_rt_leaf_s.als`), `am_vm_leaf_s.o` (the bytecode VM, from `ext/touch/core/am_vm_leaf_s.als`, unless
     defining `ALIEN_TOUCH_AOT_ONLY`), and (for
     non-release dev builds) `am_core_reload_leaf_s.o`, compiled from
     `lib/touch/{am_ios_leaf_s,am_core_leaf_s,am_core_aot_leaf_s,am_core_reload_leaf_s}.aln` and
     `ext/touch/core/{am_codec_leaf_s,am_rt_leaf_s,am_vm_leaf_s}.als` via
     `build/alien --alien-s --hidden --target aarch64-apple-ios --minos 17.0 -O2 --verify-ir
     --file <leaf> --out-obj /tmp/<leaf>.o` (use `--target aarch64-apple-ios-sim` for iOS Simulator). For the codec,
     use `-Os`, which is faster for it, and put
     `build/alien-run --lib-dir lib ext/touch/core/compile_layout.aln ext/touch/core/am_layouts.als` before that
     command, because it uses the records of `am_layouts.als`. Build `am_rt_leaf_s.als` at `-Os` as well.
   - `am_runtime.o`, the runtime itself. A debug build takes the `dev` mode and a release build takes `release`,
     because the mode decides whether the development half the reload leaves call into is in the object at all:

     ```sh
     build/alien-run --lib-dir lib ext/touch/core/build_runtime.aln build/alien \
       dev aarch64-apple-ios /tmp/am_runtime.o --minos 17.0
     ```

     Use `aot-dev` or `aot-release` for an app that registers an embedded AOT module and defines
     `ALIEN_TOUCH_AOT_ONLY`: those modes join no bytecode verifier or interpreter, so the object carries no
     `am_vm_*` or `am_bc_*` symbol. As with the leaves, the simulator takes `--target`'s counterpart here,
     `aarch64-apple-ios-sim`, in place of `aarch64-apple-ios`.
   - Link `am_layout_leaf_s.o` whenever you link `am_runtime.o` or call `am_layout_v2.h`. Use the same target and
     flags as above with `--file ext/touch/core/am_layout_leaf_s.als --out-obj /tmp/am_layout_leaf_s.o`.
   - Link `am_reconcile_leaf_s.o` with `am_runtime.o` and the exact-ABI `am_ambp_stream.o` compiled from `am_ambp_stream.als`. Use the same integer flags with
     `--file ext/touch/core/am_reconcile_leaf_s.als --out-obj /tmp/am_reconcile_leaf_s.o`.
   - Link `am_runtime_leaf_s.o` with `am_runtime.o`. Use the same integer flags with
     `--file ext/touch/core/am_runtime_leaf_s.als --out-obj /tmp/am_runtime_leaf_s.o`.
   - `am_reload_leaf_s.o` for dev builds only. Use the same target with
     `-Os --file ext/touch/core/am_reload_leaf_s.als --out-obj /tmp/am_reload_leaf_s.o`.
   - `am_reload_s.o` and `am_reload_auth_s.o` for dev builds only. They use the layouts in `am_layouts.als` and call
     the runtime, so put `build/alien-run --lib-dir lib ext/touch/core/compile_layout.aln ext/touch/core/am_layouts.als`
     in front of the command above, use `-Os` in place of `-O2`, and add
     `--allow-extern-c --file ext/touch/core/am_reload_s.als --out-obj /tmp/am_reload_s.o`. Do the same for
     `am_reload_auth_s`. Like `am_reload_leaf_s.o`, both build at `-Os`.
   - `am_uikit_leaf_s.o` for the UIKit host and SDK measurements. Use the same target and flags as above, adding
     `--allow-fp-simd` and using `--file ext/touch/ios/am_uikit_leaf_s.aln --out-obj /tmp/am_uikit_leaf_s.o`.
   - `am_uikit_node_index.o` and `am_native_service.o`, from `ext/touch/ios/am_uikit_node_index.als` and
     `ext/touch/core/am_native_service.als`. Both use the same integer flags as the reconciler leaf.
   - the headers under `ext/touch/core/`, which is all that directory still holds for a C compiler
   - one or both emitted `.ambc` files as Copy Bundle Resources
3. Enable ARC, target iOS 17, and add `ext/touch/core` and `ext/touch/ios` to Header Search Paths. If the target mixes `#import "AMUIKitHost.h"` with the `AlienTouchUIKit` module, define `ALIEN_TOUCH_RELEASE=1` in Release: that is the define `AMUIKitHost.m` reads to leave the dev code out. In Debug leave it undefined, and define `DEBUG=1` (or `ALIEN_TOUCH_DEBUG=1`) so the headers give the debug-only methods; `DEBUG=0` counts as no debug build. Without a define, Xcode 16 stops with `'AMUIKitViewController' has different definitions in different modules`.

Alternatively, run `./ext/touch/ios/build_leaf_xcframework.aln` and `build/alien-run --lib-dir lib ext/touch/core/build_runtime_xcframework.aln` on macOS once to produce `ext/touch/ios/build/AlienTouchIosLeafS.xcframework`, `ext/touch/ios/build/AlienTouchCoreLeafS.xcframework` and a runtime XCFramework per configuration under `ext/touch/build/`, then add `ext/touch` as a local Swift package and link one of its products instead of compiling the adapter and the engine in the app target: `AlienTouchUIKitDebug` for a target you build in Debug, and `AlienTouchUIKit` for one you build in Release. Never link both, because each carries a whole engine. The package links `AlienTouchCoreLeafS` and `AlienTouchIosLeafS` transitively, and the product adds the runtime of its mode. SwiftPM conditions build settings on the configuration but not target dependencies, so the manifest can't pick the runtime for you, and a single archive can't hold both modes either: the linker would take the first member that defines the engine, whichever mode that happened to be. A target that has to build in both configurations therefore wants the objects above, where each configuration names its own `am_runtime.o`.
`AlienTouchIosLeafS` contains the UIKit host too, and one archive serves every configuration: the package defines `ALIEN_TOUCH_RELEASE` in Release,
and the linker then leaves reload, gesture tapes and the error label out. The separate `am_ios_host_dev.o` member is also
left out. Do not use `-all_load` or `-force_load` on this shared archive in Release: they force dev members and their dev-only
core imports into the link. Link individual release objects instead when forced loading is required.

- `@import AlienTouchUIKit;` or `import AlienTouchUIKit` shows the reload methods in Debug only, so a call in Release does not compile.
- `#import "AMUIKitHost.h"` in your own target knows nothing of the package's defines. Set `ALIEN_TOUCH_RELEASE=1` in that target's Release
  configuration too, as `AMUIKitHost.m` reads it. Without it, a call to a reload method stops with an error that says so. In Debug leave it undefined and define `DEBUG=1`, as Xcode does, or
  `ALIEN_TOUCH_DEBUG=1`, for the debug-only methods. `DEBUG=0` is none.
Rebuild the XCFrameworks after changes to `ext/touch/ios/host`, TouchKit, or any iOS or core leaf module.

## TouchKit

[TouchKit](../../../../docs/touch-kit.md) is opt-in. An app declares one function and the methods, as the guide shows for Swift and
Objective-C, and links `Security.framework`. It is the same for every configuration.

- With the package or its archive there is nothing more to link: `AlienTouchIosLeafS` has the code. The call for the class refers to it, so `-ObjC` and
  `-force_load` aren't needed. Without it, the linker leaves the code out.
- If you make a dynamic framework of the host, link the archive to the app as well, or put `touch_kit.o` and `touch_kit_symbols.o` into the framework.
- A build that links the leaf objects one by one also needs the Kit's two objects, and `am_native_service.o`:

  ```sh
  build/alien-run --lib-dir lib ext/touch_kit/ios/join_touch_kit.aln object build/alien aarch64-apple-ios 17.0 /tmp/touch_kit.o
  ```

  It writes a second object beside it, whose name ends in `_symbols.o`. Use `aarch64-apple-ios-sim` for the simulator. A link without the objects fails on
  `_am_touch_kit_controller_class`.

## Simulator smoke and measurement

From the repository root on a Mac with Xcode, an iOS simulator, and GNU `timeout` (`gtimeout` or `timeout` on `PATH`):

```text
sim_smoke <sim-udid> <pulse_feed.ambc> <out-dir>
sim_smoke --swift-build-only <out-dir>
```

Use `alien-run --lib-dir lib ext/touch/ios/sdk/sim_smoke.aln` with a Darwin-capable runner, or cross-compile on Linux and link the resulting object on the Mac:

```sh
build/alien --lib-dir lib --target aarch64-apple-darwin \
  --file ext/touch/ios/sdk/sim_smoke.aln --out-obj /tmp/SimSmoke.o
# On Apple Silicon, with the object copied over:
xcrun --sdk macosx clang -arch arm64 -mmacosx-version-min=14.0 \
  /tmp/SimSmoke.o -lpthread -lm -o /tmp/sim_smoke
```

The runner builds and signs both list-only apps in a fresh output directory. The UIKit debug smoke builds `sim_entry.als` with `sim_access.als` and links the hosted `sim_projection.aln`.
The release leg uses `app_main.als` and links none of those test files. The debug leg checks the actual UIKit registry, list windows, hit order, modal bodies,
visibility and dev HUD before the smoke report can be written. It requires a key window and accepted scroll turns from each app before taking screenshots. Each run owns its bundle IDs and removes only its apps. It shuts down the selected simulator only if it successfully booted it. The bounded worker logs to `simulator.log` and can finish cleanup after the launcher receives a normal interrupt. A forced kill of the worker itself can still leave its apps installed or the simulator booted.

UIKit `--bench-scroll` reports percentiles for synchronous batches of 100 offset requests (30 batches after 32 warmups), not frame times. `accepted_scroll_turns` counts committed frames during the requests. The SwiftUI smoke confirms observed scroll positions but does not time them. `cold` and `warm_module_cache` both recompile the SwiftUI source from scratch; only the SDK module cache is reused in the latter.

Each measured turn reads the content size and bounds through `NSInvocation`, to read the UIKit structs without depending on their return-register ABI.
Times from builds that still had an Objective-C `main.m` are not comparable.

`tests/touch/ios_sdk/test_ios_sdk_app.aln` runs the app modules on Linux against a double of the Objective-C runtime and
UIKit. The Linux `ALIEN_TOUCH_IOS_SHIM` build verifies Objective-C arm64 Mach-O parsing without claiming an Apple SDK link or Simulator run.
