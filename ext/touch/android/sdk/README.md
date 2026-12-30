# AlienTouch Android SDK Host (Counter & 10,000-Row Pulse Feed)

This Android `View` SDK host drives both `counter.aln` (`AlienCounterActivity`) and the 10,000-row virtualized `pulse_feed.aln` (`AlienPulseFeedActivity`) over `libalien_touch_jni.so` using `AlienLayoutViewGroup`, `AndroidViewBackend`, `AlienViewReconciler`, and `AlienTouchHost`.

## Supported Widgets & Protocol Surface

- Containers: `BOX`, `VSTACK`, `HSTACK`, `ZSTACK` via `AlienLayoutViewGroup` (exact q4-to-px `onLayout` positioning).
- Virtualized scrolling: `LAZY_LIST` (`ScrollView` + rebased `AlienLayoutViewGroup` surface with `OP_LIST_WINDOW` and atomic mounted-row reprojection) and `SCROLL_VIEW` (`OP_SCROLL_TO`, `OP_SCROLL_RESTORE`).
- Controls: `TEXT` (`StaticLayout`/`TextPaint` measurement), `BUTTON`, `TEXT_FIELD` (`EditText` with `PROP_TEXT_REV` IME echo suppression and submit listener), `TOGGLE` (`Switch`), `IMAGE`, `SPACER`, `PROGRESS` (`ProgressBar` role), and `PRESENT_STACK` (synchronous modal/navigation overlay layer).
- Release builds: pass `-DALIEN_TOUCH_RELEASE=ON` to CMake to exclude `nativeHotReload` and all `am_reload` symbols. Pass `-DALIEN_TOUCH_EMBED_AOT=ON -DALIEN_TOUCH_AOT_SRC=<path>` to link a generated freestanding AOT C11 module.
- 64-bit ABIs & Typed Alien-S leaves: `CMakeLists.txt` requires a 64-bit ABI (`arm64-v8a`, `x86_64`, or 64-bit
  Linux host; 32-bit `armeabi-v7a` is unsupported) and compiles `lib/touch/am_jni_leaf_s.aln`,
  `ext/touch/android/sdk/am_sdk_leaf_s.aln` (with `--allow-fp-simd`), `lib/touch/am_core_leaf_s.aln`,
  `lib/touch/am_core_aot_leaf_s.aln`, `ext/touch/core/am_anim_abi.als` (with `--allow-fp-simd`), `ext/touch/core/am_codec_leaf_s.als`,
  `ext/touch/core/am_layout_leaf_s.als`, `ext/touch/core/am_reconcile_leaf_s.als`,
  `ext/touch/core/am_rt_leaf_s.als`, `ext/touch/core/am_runtime_leaf_s.als`, `ext/touch/core/am_ambp_stream.als`, and
  (when `ALIEN_TOUCH_AOT_ONLY` is `OFF`) `ext/touch/core/am_vm_leaf_s.als` via `ALIEN_COMPILER` by default. Every core link
  needs the layout, reconciliation, value runtime, runtime and AMBS stream objects (`--alien-s --hidden --verify-ir` for
  the target ABI, with `-Os` for the value runtime and the stream and `-O2` for the other three). The codec is compiled at
  `-Os`, which is faster for it. It and the reload are compiled through `ext/touch/core/compile_layout.aln`, which joins
  them to `am_layouts.als` and needs `ALIEN_RUNNER`. The runtime itself comes from `ext/touch/core/build_runtime.aln`, which picks the mode the options name (`dev`, `release`, `aot-dev` or `aot-release`).
  Dev builds also compile `lib/touch/am_core_reload_leaf_s.aln`, `ext/touch/core/am_reload_leaf_s.als` and
  `ext/touch/core/am_reload_s.als` (with `--allow-extern-c`, because it calls the runtime by its C symbols). For Android Studio / Gradle
  builds without a host compiler, precompile objects for the target ABI and pass
  `-DALIEN_TOUCH_JNI_LEAF_OBJ=/path/to/am_jni_leaf_s.o`, `-DALIEN_TOUCH_SDK_LEAF_OBJ=/path/to/am_sdk_leaf_s.o`,
  `-DALIEN_TOUCH_CORE_LEAF_OBJ=/path/to/am_core_leaf_s.o`,
  `-DALIEN_TOUCH_CORE_AOT_LEAF_OBJ=/path/to/am_core_aot_leaf_s.o`,
  `-DALIEN_TOUCH_ANIM_ABI_OBJ=/path/to/am_anim_abi.o`,
  `-DALIEN_TOUCH_CODEC_LEAF_OBJ=/path/to/am_codec_leaf_s.o`,
  `-DALIEN_TOUCH_LAYOUT_LEAF_OBJ=/path/to/am_layout_leaf_s.o`,
  `-DALIEN_TOUCH_RECONCILE_LEAF_OBJ=/path/to/am_reconcile_leaf_s.o`,
  `-DALIEN_TOUCH_RT_LEAF_OBJ=/path/to/am_rt_leaf_s.o`,
  `-DALIEN_TOUCH_RUNTIME_LEAF_OBJ=/path/to/am_runtime_leaf_s.o`,
  `-DALIEN_TOUCH_RUNTIME_DEV_OBJ=/path/to/am_runtime.o` (or the `RELEASE`, `AOT_DEV` or `AOT_RELEASE` key the options name), and
  `-DALIEN_TOUCH_AMBS_STREAM_OBJ=/path/to/am_ambp_stream.o` (plus
  `-DALIEN_TOUCH_VM_LEAF_OBJ=/path/to/am_vm_leaf_s.o` when `ALIEN_TOUCH_AOT_ONLY` is `OFF`, and
  `-DALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ=/path/to/am_core_reload_leaf_s.o`,
  `-DALIEN_TOUCH_RELOAD_LEAF_OBJ=/path/to/am_reload_leaf_s.o` and
  `-DALIEN_TOUCH_RELOAD_OBJ=/path/to/am_reload_s.o` for non-release dev builds).
- JNI: compile `am_touch_jni_bridge.aln` with `--lib --strict-types --strict-c-abi`; it calls both Typed Alien-S leaves.
  For prebuilt-only builds also compile the Android host leaf with `--allow-static-mut` for the JNI class cache and
  pass `-DALIEN_TOUCH_HOST_LEAF_OBJ=/path/to/am_android_leaf_s.o` and
  `-DALIEN_TOUCH_JNI_BRIDGE_OBJ=/path/to/am_touch_jni_bridge.o`. The library stays mapped for attached Java threads.
- Typed Alien-S JNI bridge: `CMakeLists.txt` compiles the `am_jni_*` modules in `ext/touch/android/` by default. The
  compiler lowers every `def` symbol, so each raw object then goes through
  `build/alien-run --lib-dir lib ext/touch/android/rename_jni_case.aln ext/touch/android <stem>.raw.o <stem>.o --expect-src <stem>.als`,
  which restores exact `Java_*` case at the `.symtab` names and proves every `Java_*` export and
  `am_jni_variant_*` marker that source defines, with no extra `Java_*` name. A prebuilt bridge object must be
  that finished `<stem>.o`, never the `.raw.o`; building the target once with a compiler present leaves the
  finished objects in the build directory to ship. Configure reads each prebuilt object's ELF64 symbol table,
  checks all symbols listed for that module, and refuses a raw, hidden or non-function entry point,
  wrong-module, wrong-variant, or extra-export object. Its linker script names the selected mode's exact entry
  points too, so a bad object fails at configure rather than as an `UnsatisfiedLinkError` at load.
  - Every mode needs `-DALIEN_TOUCH_JNI_CORE_OBJ=.../am_jni_core_s.o`, `-DALIEN_TOUCH_JNI_XFER_OBJ=.../am_jni_jni_s.o`,
    `-DALIEN_TOUCH_JNI_FINISH_OBJ=.../am_jni_finish_s.o`, `-DALIEN_TOUCH_JNI_PLAN_OBJ=.../am_jni_plan_s.o`,
    `-DALIEN_TOUCH_JNI_NATIVE_OBJ=.../am_jni_bridge_s.o`, `-DALIEN_TOUCH_JNI_V2_OBJ=.../am_jni_v2_s.o`,
    `-DALIEN_TOUCH_JNI_V2CALL_OBJ=.../am_jni_v2call_s.o`, and `-DALIEN_TOUCH_JNI_SLAB_OBJ=.../am_jni_slab_s.o`.
  - Dev (the default) adds `-DALIEN_TOUCH_JNI_LOAD_OBJ=.../am_jni_load_s.o`,
    `-DALIEN_TOUCH_JNI_AOTREG_OBJ=.../am_jni_aotreg_s.o`, `-DALIEN_TOUCH_JNI_RELOAD_OBJ=.../am_jni_reload_s.o`,
    `-DALIEN_TOUCH_JNI_DEV_OBJ=.../am_jni_dev_s.o`, and `-DALIEN_TOUCH_JNI_MODE_DEV_OBJ=.../am_jni_mode_dev.o`.
    `ALIEN_TOUCH_WAVE3_SHELL=ON` drops the AOT registry object, and a Wave 3 dev build still takes the dev mode object.
  - Release (`ALIEN_TOUCH_RELEASE=ON`) takes the load object, the AOT registry object unless Wave 3 drops it, and
    `-DALIEN_TOUCH_JNI_MODE_RELEASE_OBJ=.../am_jni_mode_rel.o`, with no reload or dev object.
  - AOT-only (`ALIEN_TOUCH_AOT_ONLY=ON`) takes neither load nor registry. Its mode object is
    `-DALIEN_TOUCH_JNI_MODE_AOT_OBJ=.../am_jni_mode_aot.o` on its own, or the release mode object when
    `ALIEN_TOUCH_RELEASE=ON` is set too.
  - The embed object follows `ALIEN_TOUCH_EMBED_AOT` and `ALIEN_TOUCH_EMBED_AOT_NAME`: off takes
    `-DALIEN_TOUCH_JNI_EMBED_OFF_OBJ=.../am_jni_embed_off.o`, on with no name takes
    `-DALIEN_TOUCH_JNI_EMBED_ON_OBJ=.../am_jni_embed_on.o`, the `demo` alias takes
    `-DALIEN_TOUCH_JNI_EMBED_ON_DEMO_OBJ=.../am_jni_embed_on_demo.o`, and any other alias of at most 64 bytes takes
    `-DALIEN_TOUCH_JNI_EMBED_ON_GEN_OBJ=.../am_jni_embed_on_gen.o` for that exact alias. Each variant has its own
    cache key, so toggling a mode or embed option asks for the new variant instead of reusing the cached twin.

## Building & Running in Android Studio

1. Emit the bytecode assets from a Linux Alien checkout:
   ```sh
   build/alien-run examples/touch/emit_bytecode.aln examples/touch/counter.aln /tmp/counter.ambc
   build/alien-run examples/touch/emit_bytecode.aln examples/touch/pulse_feed.aln /tmp/pulse_feed.ambc
   ```
2. In an Android Studio app module (`namespace 'com.alien.touch.sdk'`, `minSdk 29`, `compileSdk 35` / NDK r27b recommended):
   - Add `ext/touch/android/src/main/java` and `ext/touch/android/sdk/java` to `sourceSets.main.java.srcDirs`.
   - Add `ext/touch/android/sdk/res` to `sourceSets.main.res.srcDirs`. It has the `ic_*` icons and keeps them when the release build sets `shrinkResources true`. List your own pictures that only bytecode or a server names in `tools:keep` of a `res/raw/keep.xml`.
   - If the release build sets `minifyEnabled true`, add `ext/touch/android/consumer-rules.pro` to its `proguardFiles`.
   - Copy `counter.ambc` and `pulse_feed.ambc` into `app/src/main/assets/`.
   - Use the supplied `AndroidManifest.xml` (registers both `AlienPulseFeedActivity` and `AlienCounterActivity`).
   - Point `android.externalNativeBuild.cmake.path` at `ext/touch/android/sdk/CMakeLists.txt`.
3. Launch the 10,000-row virtualized feed or run the live 500-frame UI-thread scroll benchmark via `adb`:
   ```sh
   adb shell am start -n com.alien.touch.sdk/.AlienPulseFeedActivity --ez bench_scroll true
   adb logcat -s AlienTouchBench:I
   ```
   To run the counter sample instead:
   ```sh
   adb shell am start -n com.alien.touch.sdk/.AlienCounterActivity
   ```

## View recycling regression on Android

The desktop JNI suites exercise the headless backend. To check actual Android View and RenderNode state, add `ext/touch/android/sdk/tests/java` to `sourceSets.androidTest.java.srcDirs` and set `defaultConfig.testInstrumentationRunner` to `com.alien.touch.sdk.BackendReuseTest`. Install the debug app and its test APK on an API 29+ device, then run (adjust the test package if the application ID differs):

```sh
adb shell am instrument -w com.alien.touch.sdk.test/com.alien.touch.sdk.BackendReuseTest
```

Success prints `BackendReuseTest PASS`; a failure reports a stack trace. The suite checks style, image, clipping, gesture and animation teardown on reuse, as well as text-measurement cache keys and configuration invalidation.
