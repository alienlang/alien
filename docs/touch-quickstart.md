# AlienTouch Quickstart & Production Shipping Guide

> **Evaluating AlienTouch for iOS or Android?** Read the **[AlienTouch Mobile FAQ](touch-faq.md)** for objective answers on native views, hot reload vs. zero-VM AOT release builds, 120 Hz feeds, incremental adoption, hardware SDKs, and debugging.

Build one pure, strictly typed (`--strict-types --caps none`) mobile app in Alien and ship native UIKit on iOS, native Views on Android, and a zero-framework Wasm32 PWA on the Web.

[Build Alien from source](install.md#build-from-source) for the repository tools used below.

## 1. Five-Minute First App

All commands below run from the repository root after building the Alien toolchain (`make build/alien-compiler build/alien build/alien-run`).

- **Check host prerequisites (Clang, Wasm, Android SDK, Xcode):**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln doctor
  ```
- **Scaffold a new multi-target project (accessible starter app, deterministic replay tape, manifest):**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln init /tmp/my_touch_app --name OrbitNotes
  ```
- **Run strict accessibility linting (WCAG / 44 pt touch targets / VoiceOver & TalkBack labels):**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln a11y-lint --strict /tmp/my_touch_app/app.aln
  ```
- **Replay a deterministic gesture tape against the freestanding C11 engine:**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln replay /tmp/my_touch_app/app.aln /tmp/my_touch_app/smoke.tape
  ```
- **Start live hot-reload development (`AMDP v1` incremental edits preserve live `State` across saves):**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln dev /tmp/my_touch_app/app.aln
  ```
  Edit and save `app.aln`, then stop the dev process with Ctrl-C before packaging.
- **Emit drop-in production packages for iOS, Android, and Web/PWA:**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln pack /tmp/my_touch_app/app.aln \
    --target all --out /tmp/orbit_dist --name OrbitNotes
  ```

## 2. Core App Structure & Production Form/Lifecycle APIs

Every AlienTouch app declares one root `(struct State ...)` and three pure functions: `(def init () -> State ...)`, `(def update ((s State) (ev Event)) ...)`, and `(def view ((s State)) ...)`. Side effects leave `update` purely as typed `Effect` records; syntax, type, schema, and purity errors report exact `file:line:col` carets and fix hints.

- **Layout & coordinates:** All layout geometry uses deterministic signed `Q4` fixed-point pixels (`16 = 1 pt`), `Q8` opacity/scale (`256 = 1.0x`), and packed `RGBA` colors so iOS, Android, and Web layout agree bit-for-bit without floating-point drift.
- **Text input, keyboard & IME (`AM_PROFILE_UI_V1`):**
  - `AM_PROP_INPUT_TYPE` (`30`, DSL `p-input-type`): `0` plain text, `1` email (disables autocapitalization/autocorrect on iOS, sets `type="email"` on Web), `2` numeric (`UIKeyboardTypeNumberPad`, `TYPE_CLASS_NUMBER`, `inputMode="numeric"`), `3` search, `4` password (`secureTextEntry`, `TYPE_TEXT_VARIATION_PASSWORD`, `type="password"`).
  - `AM_PROP_RETURN_KEY` (`31`, DSL `p-return-key`): `0` default, `1` done, `2` next, `3` search, `4` send (`UIReturnKeyType`, `EditorInfo.IME_ACTION_*`, `enterKeyHint`).
  - `AM_PROP_FOCUSED` (`32`, DSL `p-focused`): `0` blur, `1` focus (deferred safely when mounted off-window on iOS/Android).
  - Active CJK and dead-key IME compositions are shielded across iOS (`markedTextRange`), Android (`EditText` composing span), and Web (`compositionstart`/`compositionend` guard).
- **App lifecycle (`AM_EV_LIFECYCLE = 19`):**
  - Delivered as a singleton `flags=0` event (`node_id = 0`, `handler_id = 0`, stamped with `committed_code_epoch`) carrying `arg0`: `0` foreground, `1` background (flush local WALs / pause work), `2` memory warning, `3` system light theme, `4` system dark theme.
  - Native dispatch entrypoints: `am_ios_host_send_lifecycle` (iOS), `AlienTouchHost.sendLifecycle` (Android), and `host.lifecycle(k)` (Web).

## 3. Brownfield Integration (Existing Apps)

`touch_cli.aln pack --target all` produces self-contained drop-in directories with zero VM, reload, or dev-tape symbols compiled into release artifacts (`-DALIEN_TOUCH_RELEASE -DALIEN_TOUCH_AOT_ONLY`).

- **iOS (UIKit & SwiftUI via SwiftPM `ios/`):**
  - Add the generated `ios/` directory as a local Swift Package in Xcode, and link only the `AlienTouchCore` product unless the app registers native SwiftUI views. Xcode links a package product directly rather than as an archive, so an unused `AlienTouchSwiftUI` bridge stays in the app.
  - Link the app object and every runtime leaf named in the generated `ios/INTEGRATION.md` in Other Linker Flags. The app object alone does not link.
  - Write `@import AlienTouchCore;` in Objective-C, or `import AlienTouchCore` in Swift. Mount `AMUIKitViewController` on `AM_PROFILE_UI_V1`, register `&am_aot_vtable` in Objective-C or `am_aot_get_vtable()` in Swift, and add optional native SwiftUI escape-hatch views via `AMSwiftUIBridge.register(on:kind:content:)`.
  - **What Xcode already does, and what it does not.** A Release build compiles package C at `-Os`, links the app with `-dead_strip`, and strips every symbol from an archive, so the app target needs no linker settings of its own. Xcode does not use the benchmark's `-Oz -mno-outline`. SwiftPM has no safe `cSettings` spelling for an optimization level, and a project setting does not reach package targets. Pack with `--ios-size-flags` to add those flags to the local package, or pass `GCC_OPTIMIZATION_LEVEL=z 'OTHER_CFLAGS=$(inherited) -mno-outline'` to `xcodebuild archive`, which reaches every target. Do not publish a package that carries the flags, because SwiftPM rejects `unsafeFlags` in a remote dependency.
  - **The repository package is not AOT-only.** [`ext/touch/Package.swift`](../ext/touch/Package.swift) also serves AMBC apps that load bytecode at launch, so its VM stays in every configuration. Its Release builds do drop hot reload, the gesture tape and the dev error HUD. Build Debug when you want reload back. Use the packed package above when you want no VM at all.

  Both examples need the scene manifest Xcode's template creates, with `UISceneDelegateClassName` set to `SceneDelegate` in Objective-C and `$(PRODUCT_MODULE_NAME).SceneDelegate` in Swift. Remove the template's `UISceneStoryboardFile` key and its `UIMainStoryboardFile` entry, since these examples build the window in code. Recent iOS refuses to launch an app that hasn't adopted the scene lifecycle. The generated module declares the app object it ships, so registration needs no bridging header in either language. In Objective-C, `main.m` is the whole app target:

  ```objc
  #import <UIKit/UIKit.h>
  @import AlienTouchCore;

  @interface AppDelegate : UIResponder <UIApplicationDelegate>
  @end
  @implementation AppDelegate
  @end

  @interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
  @property(nonatomic, strong) UIWindow *window;
  @property(nonatomic, strong) AMUIKitViewController *host;
  @end

  @implementation SceneDelegate
  - (void)scene:(UIScene *)scene
      willConnectToSession:(UISceneSession *)session
                   options:(UISceneConnectionOptions *)options {
    (void)session;
    (void)options;
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.host = [[AMUIKitViewController alloc]
        initWithProfile:AM_PROFILE_UI_V1
             policyMask:(AM_CAP_TIMER | AM_CAP_HAPTIC)
             slabConfig:&AM_SLAB_FEED];
    [self.host registerAotModule:&am_aot_vtable];
    self.window.rootViewController = self.host;
    [self.window makeKeyAndVisible];
  }
  @end

  int main(int argc, char *argv[]) {
    @autoreleasepool {
      return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
  }
  ```

  In Swift, the same app is `AppDelegate.swift`. It can't go in `main.swift`, because Swift treats that file as top-level code and rejects `@main` there.

  ```swift
  import AlienTouchCore
  import UIKit

  @main
  final class AppDelegate: UIResponder, UIApplicationDelegate {}

  final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
      var window: UIWindow?
      var host: AMUIKitViewController?

      func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                 options connectionOptions: UIScene.ConnectionOptions) {
          guard let windowScene = scene as? UIWindowScene else { return }
          let window = UIWindow(windowScene: windowScene)
          let host = withUnsafePointer(to: AM_SLAB_FEED) { slab in
              AMUIKitViewController(profile: UInt32(AM_PROFILE_UI_V1.rawValue),
                                    policyMask: UInt32(AM_CAP_TIMER | AM_CAP_HAPTIC),
                                    slabConfig: slab)
          }
          guard let host else { return }
          _ = host.registerAotModule(am_aot_get_vtable())
          window.rootViewController = host
          window.makeKeyAndVisible()
          self.window = window
          self.host = host
      }
  }
  ```

  Each package keeps importers honest in its own way, and calling an API the library doesn't contain is a compile error either way. The packed package carries `AMTouchConfig.h` in its public headers, and that header states its AOT-only configuration outright. The repository package sets its state explicitly in both configurations, and its public reconciler header gives module importers the Release state whenever `DEBUG` is missing or zero. Code that includes headers textually doesn't run that module check, TouchKit included, although a packed app can include `AMTouchConfig.h` itself. Other textual targets should define `ALIEN_TOUCH_RELEASE` in Release, plus `ALIEN_TOUCH_AOT_ONLY` when they link the packed package. A hand-made Xcode target that takes the sources and mixes `#import "AMUIKitHost.h"` with the `AlienTouchUIKit` module must define `ALIEN_TOUCH_RELEASE=1` in Release, as `AMUIKitHost.m` reads it to leave the dev code out. In Debug it leaves that define out and defines `DEBUG=1` (or `ALIEN_TOUCH_DEBUG=1`) so the headers give the debug-only methods; `DEBUG=0` counts as no debug build. Without a define, Xcode 16 stops with `'AMUIKitViewController' has different definitions in different modules`.

- **Android (Views & Jetpack Compose via Gradle/AAR `android/`):**
  - Include the generated `android/` module in `settings.gradle`; `build.gradle` enables `com.android.library`, `org.jetbrains.kotlin.android`, Jetpack Compose, `minSdk 29`, `compileSdk 35`, and `arm64-v8a` with 16 KB ELF page-size alignment (`-Wl,-z,max-page-size=16384`).
  - `src/main/cpp/CMakeLists.txt` compiles the freestanding C11 core and links the prebuilt Typed Alien-S bridge objects ([`am_jni_bridge_s.als`](../ext/touch/android/am_jni_bridge_s.als) and its `am_jni_*_s.als` siblings, compiled to `am_jni_*_s.o`) against `Artifacts/<slug>_android_arm64.o`, whose linked embedded-AOT object references the packed app vtable. A version script beside it exports only the JNI names, which is what lets section garbage collection drop the core code those names never reach.
  - Mount `AlienTouchHost`, call `bindEmbeddedAot()` to attach the app the module was packed from, and register optional native Composable views via `AlienComposeBridge.register(...)`. The AOT-only library has no bytecode loader and no `am_jni_register_aot_vtable`, so `bindEmbeddedAot()` is the way in; the APK the CLI builds itself keeps that registry entry point exported.
- **Web / PWA (`web/`):**
  - Deploy `web/` directly to any static HTTPS host (`index.html`, `boot.mjs`, `alien_touch_web.mjs`, `alien_touch_core.wasm`, `app.aot.wasm`, `manifest.webmanifest`, `sw.js`, `sri-manifest.json`).
  - `index.html` pins `alien_touch_web.mjs` and `boot.mjs` with `integrity="sha256-..." crossorigin="anonymous"`, `boot.mjs` verifies both Wasm fetches via Subresource Integrity, and `sw.js` precaches the exact versioned asset set.
- **Standalone zero-Alien-runtime SwiftUI & Jetpack Compose Eject (`--target swiftui|compose --mode eject`):**
  - Emit a self-contained Swift 6 + SwiftUI (SwiftPM + XcodeGen) or Kotlin + Jetpack Compose Material 3 (Android SDK 35 Gradle KTS) project with zero Alien runtime dependency:
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln build /tmp/my_touch_app/app.aln \
    --target swiftui --mode eject --app-name OrbitNotes --out /tmp/orbit_swiftui
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln build /tmp/my_touch_app/app.aln \
    --target compose --mode eject --app-name OrbitNotes --package com.example.orbitnotes --out /tmp/orbit_compose
  ```
  - See [Native SwiftUI & Compose Codegen Guide](designs/touch/touch-native-codegen.md) for headless parity, atomic no-replace/--force publishing, and benchmark figures.

## 4. Crash Symbolication & Debugging

Every `touch_cli.aln build` and `touch_cli.aln pack` emits a compact `app.linemap.tsv` source table (compiled into `16 B` binary `AotLineEntry` records in memory) alongside the compiled AOT artifact. A release `android-apk` build also strips the library it ships and writes `libalien_touch_jni.so.unstripped` beside `app.apk`, since no Gradle step does that job here. The ELF inside the APK carries the same build id as the unstripped file, so archive that file with the release. The next build into the same `--out` replaces it, or removes it when that is a debug build. The library in the APK is stored uncompressed and 16 KiB aligned (`extractNativeLibs="false"`), so an installed app keeps one copy of it.

- **Resolve a production AOT trap `(fn_id, pc_offset)` back to source `file:line`:**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_cli.aln symbolicate /tmp/orbit_dist/web/app.linemap.tsv 1 0
  ```
- **Generate a local DevTools snapshot of the starter app:**
  ```sh
  ./build/alien-run --lib-dir lib examples/touch/touch_dev_daemon.aln \
    /tmp/my_touch_app/app.aln --inspect /tmp/orbit_inspect.html
  ```
  Open `/tmp/orbit_inspect.html` in a browser to inspect the generated layout and widget tree.

## 5. Production Release Checklist

Before shipping to the App Store, Google Play, or production Web:

- **Accessibility:** `touch_cli.aln a11y-lint --strict <APP.aln>` passes with `0` findings.
- **Deterministic replay:** `touch_cli.aln replay <APP.aln> smoke.tape --expect-sig <HEX>` passes with exact patch digest parity.
- **Zero-VM release audit:** Built via `touch_cli.aln pack` or `build --release --aot-only` with `0` VM, hot-reload, or dev-tape symbols (`am_reload_*`, `am_dev_tape*`, `am_vm_invoke` absent).
- **Android 16 KB page alignment:** Verify `CMakeLists.txt` links with `-Wl,-z,max-page-size=16384` (required by Google Play on Android 15+).
- **Web security & Mobile Safari verification:** Confirm `sri-manifest.json` digests match deployed files, strict CSP (`script-src 'self' 'wasm-unsafe-eval'`, zero inline script) is active, and the live bundle boots cleanly with zero horizontal overflow in iOS Mobile Safari.
- **Keep optional pillars opt-in:** Use [`lib/touch/runtime_mods/bridges.aln`](../lib/touch/runtime_mods/bridges.aln) (`touch.bridge.{db,ml,audio,media}.v1`) only when needed so core UI bundles stay minimal (`0 B` core bloat).

## Related Documentation

- [AlienTouch Architecture & Reference](touch.md)
- [Direct ARM64 AOT & Product Widgets Spec](designs/touch/touch-wave3.md)
- [AlienPic Showcase & Studio](../examples/alienpic/README.md)
- [CLI & Tooling Reference](cli-and-tooling.md)
- [Verification & Security](verification-and-security.md)
