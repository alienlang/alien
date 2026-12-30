# AlienPic for Android 15 (Material 3)

Single-source 3-screen AlienPic native Android host running the exact same
`examples/alienpic/alienpic.aln` bytecode (`AM_PROFILE_UI_V1`) as the iOS 26
UIKit app and the Wasm32 web PWA.

## Features
- Native Material 3 chrome delegation (`chrome:root`, `chrome:nav`, `chrome:tabbar`,
  `chrome:tab_active`, `chrome:chip`, `chrome:chip_active`, `chrome:card`, `chrome:fab`).
- Embedded native Material 3 `alienpic.world_card` telemetry widget with live
  bidirectional `AM_EV_NATIVE_EVENT` save callbacks.
- Deep-link routing (`alienpic://photo/<id>`, `alienpic://profile/<uid>`),
  pull-to-refresh (`AM_EV_REFRESH`), and swipe-back (`AM_EV_SWIPE`).

## Build
1. Emit single-source bytecode (optionally with `--direct-arm64` for a zero-clang ELF64 object):
   ```bash
   ./examples/alienpic/android/build_android_bundle.aln /tmp/alienpic-android
   # or: ./examples/alienpic/android/build_android_bundle.aln --direct-arm64 /tmp/alienpic-android
   ```
2. Build `libalien_touch_jni.so` with the Android NDK for `arm64-v8a` / `x86_64` using the
   [SDK CMake project](../../../ext/touch/android/sdk/README.md). It links the required Typed Alien-S objects,
   including `am_codec_leaf_s.o` (the whole wire codec), `am_layout_leaf_s.o` and `am_runtime_leaf_s.o` for
   the runtime object the CMake project builds with `ext/touch/core/build_runtime.aln`, `am_reconcile_leaf_s.o`, `am_ambp_stream.o` (`ext/touch/core/am_ambp_stream.als`), and the value
   runtime `am_rt_leaf_s.o` (`ext/touch/core/am_rt_leaf_s.als`). Builds without `ALIEN_TOUCH_AOT_ONLY` also link the
   bytecode VM `am_vm_leaf_s.o` (`ext/touch/core/am_vm_leaf_s.als`). Bundle `/tmp/alienpic-android/alienpic.ambc` and
   `examples/alienpic/assets/{photos/*,avatars}/*.jpg` flat into `assets/`, and compile Java sources under
   `ext/touch/android/src/main/java`, `ext/touch/android/sdk/java`, and
   `examples/alienpic/android/src` with `javac --release 8 -Xlint:all -Werror`. Copy into an empty `assets/`, stop if the
   copy fails, and check that no image is missing or empty:
   `for f in $(seq -f 'photo_%g' 0 239) $(seq -f 'avatar_%g' 0 11); do [ -s "assets/$f.jpg" ] || { echo "missing $f.jpg"; exit 1; }; done`.
