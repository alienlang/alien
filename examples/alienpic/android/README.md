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
1. Emit single-source bytecode:
   ```bash
   ./build/alien-run --lib-dir lib examples/mobile/emit_bytecode.aln \
     examples/alienpic/alienpic.aln /tmp/alienpic.ambc
   ```
2. Compile `libalien_mobile.so` (`ext/mobile/core/*.c` + `ext/mobile/android/am_jni_bridge.c`)
   with Android NDK for `arm64-v8a` / `x86_64`, bundle `/tmp/alienpic.ambc` and
   `examples/alienpic/assets/*.jpg` into `assets/`, and compile Java sources under
   `ext/mobile/android/src/main/java`, `ext/mobile/android/sdk/java`, and
   `examples/alienpic/android/src` with `javac --release 8 -Xlint:all -Werror`.
