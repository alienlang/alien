# AlienTouch clean compilation benchmarks

[Results](results_clean_aot_compile.json) and [native codegen guide](../../docs/designs/touch/touch-native-codegen.md#clean-aot-compile-time-zero-hot-reload-and-real-app-stripped-binary-sizes).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/touch/touch-clean-aot-dark.svg">
  <img src="../../docs/assets/bench/touch/touch-clean-aot-light.svg" alt="Raw bytes for linked, stripped iOS release executables across AlienPic (multi-screen) and PulseFeed (small app, Active WIP against handwritten SwiftUI)" width="390">
</picture>

These measurements use public repository apps: the multi-screen [AlienPic](../../examples/alienpic/alienpic.aln), the 10,000-row [PulseFeed](../../examples/touch/pulse_feed.aln), and five [engine workloads](workloads/). The generated backends use the same app source. The handwritten comparators are separate: PulseFeed covers the same feed scenario; the compact AlienPic Compose comparator does not reproduce the full multi-screen app.

## What the rows measure

- **Alien Direct ARM64:** A fresh `.aln` to target `.o` compiler process. The iOS UIKit link rows separately measure object emission and linking against a prebuilt engine. Full-build rows rebuild the engine too.
- **C11:** Alien-to-C lowering plus Clang compile and link, with separate prebuilt-engine and from-scratch rows. The Linux programs hold the generated module and its engine but no host code. The linker keeps the entry points that a first frame needs, and an untimed second link with [`app_first_frame.aln`](app_first_frame.aln) commits a frame from the same inputs. These rows are therefore not directly comparable with the Swift rows, whose Linux programs include a first-frame host, or with older C11 rows, which include one too.
- **Swift 6:** Alien-to-Swift generation and downstream `swiftc` compilation are timed separately. Linux output is a headless ELF; `iphoneos` output is a SwiftUI Mach-O, not an `.app` bundle.
- **Kotlin:** Alien-to-Kotlin generation is separate from `kotlinc` and `d8`. A headless JAR or DEX is not an APK. Compose packaging, with R8 for release, is measured separately.
- **Size:** Raw bytes, native `.text` or `__TEXT,__text` bytes when applicable, and gzip level 9. APK and `classes.dex` are reported separately. Demo assets are excluded. The named artifact and gzip implementation affect the archived gzip measurements; the new runner omits filename and timestamp metadata with `gzip -9 -n`.

The ejected AlienPic projects contain 10,078 SwiftUI source lines and 10,594 Compose source lines versus 737 shared Alien source lines. For PulseFeed those counts are 52 SwiftUI, 3,964 Compose, and 16 Alien (standalone SwiftUI eject uses sound direct-native lowering in `aot_direct_native.aln`; Compose eject emits `PulseFeedDirectView` using Compose Foundation `BasicText` + lazy `PulseFeedKernel` so R8 strips unused runtime to 772,299 B APK and 1,255,764 B `classes.dex` while preserving the full `StateHolder`/oracle API). These are physical lines, including generated runtime and entry points. They exclude build manifests and do not estimate how much handwritten Swift or Kotlin a developer would need.

Object-only builds do less work than executable and APK builds. Do not interpret ratios between them as end-to-end
build speedups. C11 and Direct ARM64 UIKit binaries include a statically linked Touch engine, whereas the handwritten
SwiftUI binary links OS frameworks. In the iOS schema, `alien_direct_arm64_linked_release_o2` and
`alien_direct_arm64_linked_release_os` link the same Direct ARM64 object against the same UIKit archive.
Link-time `-O2` and `-Os` are equivalent here; small timing differences are measurement noise.

Fresh builds compile the archive's C and Objective-C with `-Oz -mno-outline`. The Direct ARM64 full size build uses the
same flags. The full C11 `-O2` build remains an all-`-O2` comparison. Both iOS backends link the same Pure Alien UIKit
entry point, which includes its own Alien FFI runtime. Prebuilt rows compile it before timing; full-build rows compile it
within each trial. Archived executable sizes predate this entry point and the C/Objective-C size flag change. The linked
PulseFeed build is larger than handwritten SwiftUI, and generated SwiftUI and Compose
compile-time and footprint reductions remain `Active WIP`.

## Reproduce

From the repository root, build `build/alien` and `build/alien-run`. On Linux, install Clang, Swift 6, Kotlin 2.1.21, JDK 21, and Android SDK 35 with build-tools 35.0.0. Put `$JAVA_HOME/bin` first on `PATH`. Set `SWIFTC`, `KOTLINC`, `KT_STDLIB`, `ANDROID_SDK_ROOT`, and `GRADLE` as needed for your installation. For Gradle, install Gradle 8.11.1 and populate its dependency cache before timing; the benchmark runs offline. Counter runs require working Linux `perf` access. The `--self-check` mode exercises parser regressions without a mobile SDK.
On Linux, `--self-check-linux-hosts` checks the four C11 build configurations and requires byte-for-byte first-frame
parity without Swift, Kotlin, Android SDK or perf.

```sh
work=$(mktemp -d)
bench=bench/touch/bench_clean_aot_compile.aln
./build/alien-run --lib-dir lib "$bench" --mode linux --skip-gradle --work "$work/wall" --out "$work/linux-wall.json"
./build/alien-run --lib-dir lib "$bench" --mode linux-perf --work "$work/perf" --out "$work/linux-perf.json"
./build/alien-run --lib-dir lib "$bench" --mode linux-gradle --work "$work/android" --out "$work/linux-gradle.json"
```

On Apple Silicon with full Xcode and the `iphoneos` SDK, run `macos-ios` with `--bin-dir` pointing at native macOS builds of `emit_arm64`, `emit_aot`, and `emit_swift`. Use `--workload pulse_feed --quick` for a smoke test, not a benchmark result. For wall measurements, use an otherwise idle machine and report the host and affinity settings. The runner keeps OS and downloaded dependency caches warm while deleting previous build outputs. It measures counters in separate runs from wall time. With the current sample counts (`n <= 15`), nearest-rank `p95` is the maximum observed sample, not a stable estimate of tail latency.

After copying the complete `macos-ios` output to `$work/macos-ios.json`, combine the four outputs with the [checked merger](merge_clean_aot_compile.aln):

```sh
./build/alien-run --lib-dir lib --strict-types bench/touch/merge_clean_aot_compile.aln \
  --linux "$work/linux-wall.json" --linux-perf "$work/linux-perf.json" \
  --linux-gradle "$work/linux-gradle.json" --macos-ios "$work/macos-ios.json" \
  --out "$work/results_clean_aot_compile.json"
```

Repeat a mode flag to supply per-workload input shards. In strict mode, the merger requires exact canonical runner methodology strings, structured provenance booleans, full sample floors, and an exact-artifact pre-strip iOS symbol audit, and emits a 12-boolean machine-readable `methodology.provenance` summary (covering AOT-only C11, post-timing stripping, in-process non-incremental Gradle Kotlin, exact iOS zero-VM audit, and per-mode `dexdump` availability). Published methodology prose and derived caveats for any `false` provenance group (including `dexdump_available=false`) are always generated canonically from validated inputs (both with and without `--meta`, which supplies `source_line_counts` fallback only). `--allow-legacy` is only for inspecting older data: shards with missing structured booleans or non-canonical methodology strings have their provenance downgraded to `false` with warnings, and derived caveats are appended unconditionally so non-canonical legacy shards never publish `true` provenance.

The checked-in JSON carries canonical `methodology.provenance` flags. An earlier revision of the runner captured its Linux x86-64 wall (5, 11, or 15 samples per row), `perf stat` (3 or 5 samples per row), and Android SDK 35 Compose Gradle rows (`n=5` wall + `n=5` `perf stat` per Gradle build variant). It already used `-DALIEN_TOUCH_AOT_ONLY`, post-timing strip, in-process non-incremental Kotlin, and `dexdump` verification, so those flags are `true`. Its C11 and Swift programs still linked the parity driver, though. The current runner links no host code into the C11 programs and an app-only first-frame host into the Swift programs, so new Linux C11 and Swift rows are not comparable with the checked-in ones until all of them are captured again. The `macos_arm64_iphoneos` section remains an archived Apple Silicon snapshot (`macos_c11_aot_only`, `macos_strip_outside_timing`, and `macos_exact_zero_vm_symbols_audited` are `false` with derived caveats) until recaptured on an Apple Silicon macOS host with Xcode.

To reproduce the matched PulseFeed Compose R8 release APK, `classes.dex`, and `dex_gz9` sizes against all three checked-in handwritten comparators under `bench/touch/comparators/android-compose/`, stage each activity into the identical `hw-compose-build-gradle` project (`AGP 8.7.3`, `Kotlin 2.1.21`, `Compose BOM 2025.02.00`, `minSdk 26`, `isMinifyEnabled = true`, `isShrinkResources = true`, `-keep class com.comparator.pulsefeed.compose.<Activity> { *; }`) with its matching `AndroidManifest.xml` `android:label` (`PulseFeedHandwritten` for `PulseFeedComposeActivity.kt` -> `772,303 B` APK, `PulseFeedBasicText` for `PulseFeedBasicTextActivity.kt` -> `772,295 B` APK, and `PulseFeedBasicTextGuarded` for `PulseFeedBasicTextGuardedActivity.kt` -> `772,299 B` APK; using `PulseFeedHandwritten` on the two `BasicText` controls grows each final APK by `+8 B` to `772,303 B` / `772,307 B` while keeping `classes.dex` and `dex_gz9` byte-identical) and run Gradle 8.11.1 offline under JDK 21:

```sh
JAVA_HOME=<jdk21> PATH="$JAVA_HOME/bin:$PATH" \
  gradle --no-daemon --no-build-cache --no-configuration-cache --offline \
    -Pkotlin.compiler.execution.strategy=in-process -Pkotlin.incremental=false :app:assembleRelease
unzip -p app/build/outputs/apk/release/app-release-unsigned.apk classes.dex > classes.dex
"$ANDROID_SDK_ROOT/build-tools/35.0.0/dexdump" -f classes.dex >/dev/null
stat -c%s app/build/outputs/apk/release/app-release-unsigned.apk classes.dex
gzip -9 -n -c classes.dex | wc -c
```

To regenerate the size charts from the results, run [`gen_clean_aot_chart.aln`](gen_clean_aot_chart.aln) with `./build/alien-run --lib-dir lib`. The benchmark-doc updater also refreshes and checks both themes.

## One-line edit probe

The separate [edit probe](bench_clean_aot_edit.aln) runs on Linux with JDK 21 and a warm Android dependency cache. It compares the same source edit in AlienPic and PulseFeed. The C11 test checks that the AMDP delta reconstructs the edited AMBC byte for byte and that the reloaded app emits the new text without a state reset. The Kotlin test times a one-file edit to the generated source in an already-built Gradle project. It checks the compiler report, runs a JVM rendering check, and inspects the rebuilt debug APK. Kotlin project generation is measured separately. These are headless or build-stage checks, not device installation or UI-reconciliation timings.

```sh
./build/alien --lib-dir lib -O2 --file bench/touch/bench_clean_aot_edit.aln --bin "$work/bench_clean_aot_edit"
"$work/bench_clean_aot_edit" --workload pulse_feed --reps 5 --out "$work/edit-probe.json"
```
