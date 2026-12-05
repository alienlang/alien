# Alien-Mobile Android SDK Host (Counter & 10,000-Row Pulse Feed)

This Android `View` SDK host drives both `counter.aln` (`AlienCounterActivity`) and the 10,000-row virtualized `pulse_feed.aln` (`AlienPulseFeedActivity`) over `libalien_mobile_jni.so` using `AlienLayoutViewGroup`, `AndroidViewBackend`, `AlienViewReconciler`, and `AlienMobileHost`.

## Supported Widgets & Protocol Surface

- Containers: `BOX`, `VSTACK`, `HSTACK`, `ZSTACK` via `AlienLayoutViewGroup` (exact q4-to-px `onLayout` positioning).
- Virtualized scrolling: `LAZY_LIST` (`ScrollView` + rebased `AlienLayoutViewGroup` surface with `OP_LIST_WINDOW` and atomic mounted-row reprojection) and `SCROLL_VIEW` (`OP_SCROLL_TO`, `OP_SCROLL_RESTORE`).
- Controls: `TEXT` (`StaticLayout`/`TextPaint` measurement), `BUTTON`, `TEXT_FIELD` (`EditText` with `PROP_TEXT_REV` IME echo suppression and submit listener), `TOGGLE` (`Switch`), `IMAGE`, `SPACER`, `PROGRESS` (`ProgressBar` role), and `PRESENT_STACK` (synchronous modal/navigation overlay layer).
- Release builds: pass `-DALIEN_MOBILE_RELEASE=ON` to CMake to exclude `nativeHotReload` and all `am_reload` symbols. Pass `-DALIEN_MOBILE_EMBED_AOT=ON -DALIEN_MOBILE_AOT_SRC=<path>` to link a generated freestanding AOT C11 module.

## Building & Running in Android Studio

1. Emit the bytecode assets from a Linux Alien checkout:
   ```sh
   build/alien-run examples/mobile/emit_bytecode.aln examples/mobile/counter.aln /tmp/counter.ambc
   build/alien-run examples/mobile/emit_bytecode.aln examples/mobile/pulse_feed.aln /tmp/pulse_feed.ambc
   ```
2. In an Android Studio app module (`namespace 'com.alien.mobile.sdk'`, `minSdk 29`, `compileSdk 35` / NDK r27b recommended):
   - Add `ext/mobile/android/src/main/java` and `ext/mobile/android/sdk/java` to `sourceSets.main.java.srcDirs`.
   - Copy `counter.ambc` and `pulse_feed.ambc` into `app/src/main/assets/`.
   - Use the supplied `AndroidManifest.xml` (registers both `AlienPulseFeedActivity` and `AlienCounterActivity`).
   - Point `android.externalNativeBuild.cmake.path` at `ext/mobile/android/sdk/CMakeLists.txt` (do not enable `ALIEN_MOBILE_ANDROID_SHIM` in an APK).
3. Launch the 10,000-row virtualized feed or run the live 500-frame UI-thread scroll benchmark via `adb`:
   ```sh
   adb shell am start -n com.alien.mobile.sdk/.AlienPulseFeedActivity --ez bench_scroll true
   adb logcat -s AlienMobileBench:I
   ```
   To run the counter sample instead:
   ```sh
   adb shell am start -n com.alien.mobile.sdk/.AlienCounterActivity
   ```
