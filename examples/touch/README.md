<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/alien-touch-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/alien-touch-icon.svg">
    <img src="../../docs/assets/alien-touch-icon.svg" alt="AlienTouch icon" width="44">
  </picture>
</p>

# AlienTouch (`touch`)

AlienTouch is an opt-in `touch` stack. It includes the checked mobile frontend, AMBC v1 bytecode emitter and verifier, C11 AOT emitter, direct native ARM64 AOT object emitter (`lib/touch/aot_arm64.aln`), deterministic VM/AOT runtime, transactional iOS and Android host adapters (including Wave 3 core AMEV/insets/deep-links and Android View Host), authenticated development reload, and reproducible test and benchmark drivers. It does not alter the default Alien compiler or embedded standard library.

The dual-platform widget gallery (real iOS 26.2 + Android 15 screenshots from [`widget_gallery.aln`](widget_gallery.aln)), developer API reference, and protocol contracts live in [`docs/touch.md`](../../docs/touch.md). This page describes what can be reproduced from the current checkout.

## Unified mobile CLI

Run from the repository root. `-O2` optimizes the Alien script, not the mobile app's release policy.

```sh
build/alien-run -O2 examples/touch/touch_cli.aln dev examples/touch/counter.aln
build/alien-run -O2 examples/touch/touch_cli.aln build examples/touch/counter.aln \
  --target ios-arm64 --out /tmp/touch-artifacts --release
build/alien-run -O2 examples/touch/touch_cli.aln test --quick
```

### Live reload

`dev` builds the local Alien transport and launches a headless host that
mounts checked AMBC with the AlienTouch desktop host. Edit and save the
named source file. The CLI polls its nanosecond mtime and inode, compiles
changed source to AMBC in-process, and sends the authenticated reload
frame. Invalid edits do not replace the running app. Each `patched` line
means the host acknowledged a successfully applied patch with a valid
HMAC. `compile_us` measures AMBC emission; `detect_to_patch_us` measures
detection to verified acknowledgment; `mtime_to_patch_us` estimates
save-to-ack time, or reports `unknown` for unusable mtimes. The goals are
under 5 ms for emission and under 10 ms end to end for small edits on
loopback. Scheduling, app size, and transport can change those numbers.
`--once` exits after one applied edit. Stop a continuous session with
Ctrl-C before running the build and test commands.

The CLI listens only on `127.0.0.1`. Use `--port N` for a stable port (the default, `0`, asks the OS for a free port). `--host-bin PATH` launches a custom development executable with arguments `PORT INITIAL_AMBC KEY_FILE` (a relative `PATH` is resolved from the current directory, and the host's standard output is forwarded to the CLI's standard error). The host must start from that AMBC, read the 32 raw bytes of the private key, connect to the CLI, and exit or disconnect when that socket closes. `--transport-bin PATH` uses a transport that is built already and saves its compile at each start; build it from the same checkout with `build/alien --acr --strict-types --lib-dir lib -O2 --file examples/touch/touch_dev_posix.aln --bin PATH`. An empty `PATH` means none, and the CLI compiles its own. The CLI waits for the transport's first two lines (the port and a key), so stop one that hangs yourself. The option is refused when `ALIEN_TOUCH_RELEASE` is set and neither empty nor `0`. If `--ws-port` gets no listener, because the port is taken or `./build/alien` is missing, the CLI says so, goes on without it and leaves `+ws` out of its reports. For an independently launched host, use `--key FILE` instead and provision the same 32-byte random key and initial AMBC to both sides. With an Android device, `adb reverse tcp:7331 tcp:7331` makes a CLI listening on port 7331 reachable from the device at `127.0.0.1:7331`; a simulator sharing the host loopback can connect directly. The bundled SDK activities do not open the development socket themselves. USB or simulator use requires a development host implementing this contract.

On each reload the host sends a fresh 16-byte challenge, then reads the 60-byte request header and bounded AMBC body. Verify it using the existing `am_reload_*` APIs, apply the resulting patch on the host thread, and answer with the final little-endian i32 status (zero on success) and the 32-byte HMAC over that status. Use the same TCP connection for subsequent challenges and enable `TCP_NODELAY` to avoid delaying the next short challenge behind the previous acknowledgment. If an external host has not connected, the latest unsent edit waits for it. A failed or lost acknowledgment is not treated as success, and the CLI does not replay an edit of uncertain outcome. If a managed host fails to connect or disconnects, the CLI exits with an error.

### Build targets

- **`ambc`:**
  - **Output under `--out`:** `app.ambc`, checked AMBC v1
  - **Prerequisites:** Alien only
- **`aot-c11`:**
  - **Output under `--out`:** `app.c`, compiler-checked freestanding C11 with `am_aot_vtable`
  - **Prerequisites:** Clang
- **`ios-arm64`:**
  - **Output under `--out`:** `ios-arm64.o`, iOS 17 arm64 Mach-O AOT module
  - **Prerequisites:** Clang
- **`android-arm64`:**
  - **Output under `--out`:** `android-arm64.o`, Android API 29 aarch64 ELF PIC AOT module
  - **Prerequisites:** Clang
- **`android-apk`:**
  - **Output under `--out`:** `app.apk`, signed arm64-v8a APK using the SDK activity; a release build also writes `libalien_touch_jni.so.unstripped` beside it
  - **Prerequisites:** JDK 17, SDK platform 35, build-tools 35.0.0, Linux x86-64 NDK (a release build also needs `llvm-strip` beside the NDK clang)

For **Direct Native ARM64 AOT** (emitting freestanding iOS Mach-O arm64 or Android ELF64 aarch64 `.o` modules directly from Alien with zero C compiler or Clang), use [`examples/touch/emit_arm64.aln`](emit_arm64.aln) (and [`bench/touch/bench_aot_arm64.aln`](../../bench/touch/bench_aot_arm64.aln)):

```sh
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln \
  examples/touch/counter.aln /tmp/touch-artifacts/counter_ios.o counter ios
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln \
  examples/touch/counter.aln /tmp/touch-artifacts/counter_android.o counter android
```

The object targets do not link, sign, or install a platform application. `--release` compiles native output with `ALIEN_TOUCH_RELEASE` and fails if the symbol audit cannot run or finds a reload symbol. For Mach-O, use `llvm-nm` on `PATH` or set `TOUCH_LLVM_NM` to its absolute path. The CLI also looks for `llvm-nm` in the configured NDK. AMBC carries no native reload symbols and is unchanged by `--release`.

For an APK, set `JAVA_HOME`, `ANDROID_HOME`, and `ANDROID_NDK_HOME`. Dev APKs reuse `--out`'s `.touch-debug.p12` so they can update in place. Set `TOUCH_DEBUG_KEYSTORE` to a shared debug keystore path to use the same signing identity across output directories. The generated debug keystore is for local development only. Release APKs embed the AOT module, omit JNI reload, and require `TOUCH_KEYSTORE` (path), `TOUCH_KEY_ALIAS`, `TOUCH_STORE_PASS`, and optionally `TOUCH_KEY_PASS`. Passwords are read from the environment, not passed on the command line. The CLI verifies the APK signature and alignment before publishing; it does not certify a device launch.

The manifest sets `extractNativeLibs="false"`, so Android maps the library out of the APK instead of unpacking a second copy at install time. That needs the library stored without compression, starting on a 16 KiB boundary, with ELF segments aligned to 16 KiB. The CLI refuses an APK that breaks any of these, or whose ZIP records or ELF headers Android would reject ([`apk_check.aln`](../../lib/touch/pack_mods/apk_check.aln)), because `zipalign -c` accepts a compressed library. The APK file itself is larger, since the library is no longer deflated in it.

Nothing else strips this APK, because the CLI assembles it without Gradle. A release build therefore strips the library that ships and publishes `libalien_touch_jni.so.unstripped` next to `app.apk`, and the ELF inside the APK carries the same build id as that file, so keep it with the release it came from if you want Play crashes to symbolicate. The pair is staged and checked before either destination changes, and the previous symbols are kept aside until both renames are done, so a build that reports a failure leaves the previous pair where it was. When the pair can't be staged, the message names the cause, such as a folder or a symbolic link in the way. If putting the symbols back fails too, the CLI says so and names the staging file that still holds them. A release build that is killed can't put anything back: between the two renames, the new symbols sit beside the old APK and the previous ones are in a `.mobile.*` file next to them, so build again. A debug build into the same `--out` replaces `app.apk` and removes the unstripped library of the release that was there, because a debug library isn't stripped and has another build id. The APK goes first, so a debug build killed in between leaves symbols that belong to no APK there, and the next build removes them. Two builds into the same `--out` publish one after the other, because each locks the folder for that long; where a folder can't be locked, the CLI warns. Copy a release you need to keep somewhere else first. Only the JNI names export from the library, along with `am_jni_register_aot_vtable`, which stays because another native library may reasonably register an AOT module through it. The CLI reads the library before it packs it and stops if a segment doesn't fit 16 KiB pages, the stack is executable, or anything else is exported. It keeps such a library in `--out` as `libalien_touch_jni.so.refused`, for you to look at with `llvm-readelf`.

`test --quick` runs the host smoke and differential parity replay; `test` runs the consolidated gate below. Both accept `--out SCRATCH_DIR` to retain artifacts, otherwise a private temporary directory is used.

## Run the complete verification suite

From the repository root, point `JAVA_HOME` at a JDK 17 install (any location) and give the runner a scratch path. The path does not need to exist. The runner probes `clang`, `javac`/`java`, and the ASan/UBSan runtime at startup and transparently `[SKIP]`s gates that require missing optional tools:

```sh
export JAVA_HOME=/path/to/jdk-17
scratch=/tmp/alien-touch-tests
rm -rf "$scratch"
build/alien-run --no-cache tests/touch/run_touch_tests.aln "$scratch"
```

The consolidated runner fails closed and covers:

- Wave 1 Alien, C11, checked-counter, and differential replay suites.
- Frozen Phase 0 contracts and Wave 1C native proof verification, including its negative mutation. The independent Lean audit is run when `lean` is installed and is reported as `[SKIP]` otherwise.
- Wave 2 frontend positive and negative cases, AMBC verification, VM execution, C11 AOT emission, three-way patch parity, fuel traps, state migration, mutual-HMAC reload, and negative security cases.
- Host `-Wall -Wextra -Werror -O2` builds, Valgrind when available, and release zero-reload-symbol audits.
- The full iOS mock adapter and both Android JNI smoke classes. `AndroidPulseFeedSmoke` runs all nine suites against separate DEV and `ALIEN_TOUCH_RELEASE` libraries under `java -Xcheck:jni`.
- Freestanding iOS arm64 Mach-O and Android aarch64 ELF PIC cross-object builds.
- `--strict-types --caps none` compilation of every pure `lib/touch` module, `alien-fmt --check`, and zero-core-impact isolation checks.
- Unified CLI integration: byte-identical AMBC, C11 and ARM64 builds, signed release APK when the SDK is configured, loopback reload against the real runtime (including a verbose `--host-bin` host), and `test --quick`.

The runner keeps all generated bytecode, C, object, class, and executable files below the supplied scratch directory.

## Emit bytecode and AOT C11

Emit checked AMBC v1 bytecode (including the 10,000-photo `AlienPic` showcase app):

```sh
mkdir -p /tmp/alien-touch-artifacts
build/alien-run --no-cache examples/touch/emit_bytecode.aln \
  examples/touch/counter.aln /tmp/alien-touch-artifacts/counter.ambc
build/alien-run --no-cache examples/touch/emit_bytecode.aln \
  examples/touch/pulse_feed.aln /tmp/alien-touch-artifacts/pulse_feed.ambc
build/alien-run --no-cache examples/touch/emit_bytecode.aln \
  examples/touch/alienpic.aln /tmp/alien-touch-artifacts/alienpic.ambc
```

The full `AlienPic` editorial asset library (240 bespoke 640x480 alien photos across 6 worlds plus 12 dedicated creator profile avatars) is checked in under [`examples/alienpic/assets/`](../alienpic/assets/) ([`photos/<world>/photo_0..239.jpg`](../alienpic/assets/photos/) and [`avatars/avatar_0..11.jpg`](../alienpic/assets/avatars/); see [`examples/alienpic/README.md`](../alienpic/README.md)). For minimal synthetic smoke tests, you can also generate the 6 legacy deterministic alien-world PNGs:

```sh
build/alien-run --lib-dir lib examples/touch/alienpic_gen_assets.aln \
  /tmp/alien-touch-artifacts
```

Slab footprint presets in `ext/touch/core/am_runtime.h` (`AM_SLAB_WIDGET` < 1 MiB for widgets/App Clips/`wasm32`, `AM_SLAB_COMPACT` < 4 MiB, `AM_SLAB_FEED` < 8 MiB for 10K-row feeds like `alienpic.aln`, `AM_SLAB_MAX` ~114 MiB) produce byte-identical AMBP output and compile freestanding to `wasm32-unknown-unknown`.

Emit a freestanding C11 AOT module. The final argument is the generated symbol prefix:

```sh
build/alien-run --no-cache examples/touch/emit_aot.aln \
  examples/touch/counter.aln /tmp/alien-touch-artifacts/counter_aot.c counter
clang -std=c11 -Wall -Wextra -Werror -O2 -DALIEN_TOUCH_RELEASE \
  -Iext/touch/core -c /tmp/alien-touch-artifacts/counter_aot.c \
  -o /tmp/alien-touch-artifacts/counter_aot.o
```

## Run the reproducible benchmark

A quick host smoke is suitable for iteration:

```sh
mkdir -p /tmp/alien-touch-bench
build/alien-run --no-cache bench/touch/run_touch_bench.aln \
  --quick /tmp/alien-touch-bench
```

Run the full configured workload by omitting `--quick`:

```sh
build/alien-run --no-cache bench/touch/run_touch_bench.aln \
  /tmp/alien-touch-bench-full
```

The runner labels every arm in its JSON and Markdown output. Host mock, VM, boundary-proxy, or compile-proxy measurements are not native device UI results and are not React Native measurements.

## Build the UIKit SDK app

The repository provides UIKit host sources and an app entrypoint, but intentionally does not commit an `.xcodeproj`. On macOS, first emit `counter.ambc` and `pulse_feed.ambc`, then create the iOS 17 Objective-C target described in [`ext/touch/ios/sdk/README.md`](../../ext/touch/ios/sdk/README.md). After adding the listed sources and bytecode resources, build it with Xcode or:

```sh
xcodebuild \
  -project /path/to/AlienTouchDemo.xcodeproj \
  -scheme AlienTouchDemo \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 15' \
  CODE_SIGNING_ALLOWED=NO build
```

For an embedded AOT app, add the emitted C file, generated with the symbol prefix `am_touch_aot`, and build `app_aot.als` instead of `app_main.als`. Add `--bench-scroll` to the scheme launch arguments to time 3,000 synchronous UIKit scroll turns and print the result.

## Build the Android SDK/NDK app

The Android host supplies Java sources, JNI C, a CMake file, and a manifest, but not a generated Gradle project. Wire them into an Android Studio app as described in [`ext/touch/android/sdk/README.md`](../../ext/touch/android/sdk/README.md), place both `.ambc` files in `app/src/main/assets/`, then run:

```sh
export ANDROID_HOME=/path/to/Android/Sdk
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/26.3.11579264"
cd /path/to/AlienTouchAndroidProject
./gradlew :app:assembleDebug
./gradlew :app:installDebug
adb shell am start -n com.alien.touch.sdk/.AlienPulseFeedActivity
```

For a release native library, pass `-DALIEN_TOUCH_RELEASE=ON` through the module's CMake arguments. For embedded AOT, also pass `-DALIEN_TOUCH_EMBED_AOT=ON` and `-DALIEN_TOUCH_AOT_SRC=/absolute/path/to/generated.c`.

## Certification boundaries

The consolidated suite certifies the following on a Linux host when its tools are present:

- Checked Alien source to AMBC and AOT C11 generation.
- Native Linux C11 execution and deterministic VM/AOT patch parity for the tested corpus.
- iOS adapter behavior through the in-memory UIKit mock.
- Android adapter behavior through desktop OpenJDK 17 JNI and the headless Java backend.
- Valgrind cleanliness of the exercised native paths.
- Clang cross-compilation to iOS arm64 Mach-O objects and Android API 29 aarch64 PIC ELF objects.
- Release builds with reload entrypoints absent from audited symbols.

Linux-host headless runs alone do **not** certify physical device performance or hardware-specific lifecycle behavior. Real Apple Silicon Xcode/UIKit SDK linking and iOS 26.2 Simulator 60 FPS live captures (SF Symbols + `UIVisualEffectView`), as well as real Android 15 (SDK 35) NDK/Gradle APK builds and Emulator 60 FPS live captures (Material 3), are separately certified in [`docs/touch.md#10-live-60-fps-alienpic-showcase--high-fps-capture-pipeline`](../../docs/touch.md#10-live-60-fps-alienpic-showcase--high-fps-capture-pipeline). Cross-object success and desktop JNI success on Linux must still not be reported as physical device certification.
