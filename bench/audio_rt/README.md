# `audio_rt` Matched-Algorithm Benchmarks

Reproducible parity-gated benchmarks for `lib/audio_rt` (Wave 2 Slice 5), providing `[LINUX]` development indicators and V8/JSC WebAssembly SIMD128 engine runs alongside the benchmark specification in [`docs/ALIEN-AUDIO-DSP-DESIGN.md`](../../docs/ALIEN-AUDIO-DSP-DESIGN.md) sections 10.1 through 10.6.

## Scope, Parity Gate, and Methodology Disclosures

- **Tier (`[LINUX]` indicators & engines):** Linux x86-64 native C11 (`clang` 23.1.3) and direct `wasm32` SIMD128 execution in V8 (`node` v24.19.0) and JavaScriptCore (`bun` 1.3.11) on an AMD EPYC-Genoa host (`fma`, `avx2`).
- **Parity gate (`0 ULP` + reference evaluator across all 512 frames):** before any timing loop runs, every workload executes 4 blocks of 128 frames (`512` frames total) and verifies **0-ULP bit-exact IEEE-754 identity** of both Alien and matched C++ outputs against golden `audio_rt.sched` reference outputs on every block (`ref_verified: true`, `ref_frames: 512`) and against each other. Every `init`, warmup, and timed Alien `_process` call checks `ADSP_OK == 0`.
- **Boundary-mismatched indicator disclosure:** this is a boundary-mismatched indicator comparison, not a quiet/pinned identical-boundary headline run. Specifically:
  - Native Alien arms (`cohort: matched_full_abi`) time the **full public `_process` ABI** (slab magic/init/layout-hash checks, lock-free event ring drain, planar I/O buffer copies, and W1's dual-instance crossfade history ring update).
  - Wasm32 Alien arms (`cohort: matched_full_abi`) time the **full public `_process` ABI** (slab/ring/segment loop and W1 crossfade history) over pre-populated linear-memory planar I/O buffers.
  - C++ comparator arms in `cpp_matched.cc` (`cohort: matched_dsp_bare`) time **bare DSP kernel functions** without slab validation, ring drain, planar copies, or crossfade history buffering. This asymmetry favors the C++ arms.
- **Compile flags (section 7.2):** Alien C11 kernels compile with the full freestanding release flags (`-std=c11 -O2 -ffreestanding -fno-builtin -fno-strict-aliasing -fno-unwind-tables -fno-asynchronous-unwind-tables -fno-stack-protector -fvisibility=hidden -ffp-contract=off -fno-fast-math -fno-math-errno -mfma -mavx2`) and are audited with `nm -u` for zero undefined symbols (`freestanding_nm_audit: true`; skipped with `[SKIP]` if `nm`/`llvm-nm` is absent). Matched C++ arms compile at `-O3 -ffp-contract=off -fno-fast-math -mfma -mavx2` (native) and `--target=wasm32 -msimd128 -O3 -ffp-contract=off -fno-fast-math -nostdlib` (Wasm32). A separate `-ffast-math` C++ cohort (`fast_math_dsp_bare`) is timed natively for context and is never compared for bit-exact parity.
- **Timing & host load:** interleaved rounds (`rounds = 3`) over batched calls (`batch_size = 64` for W1/W2/W6 with `14,976` calls/round and `2,000` warmup calls; `batch_size = 16` for W3 with `3,744` calls/round and `500` warmup calls). `batch_us_p99` and `batch_us_max` in `results.json` report percentiles over per-batch mean durations rather than single-callback spikes. The recorded run executed on a busy shared host (load average ~51.9-56.3); treat numbers as unpinned Linux indicators rather than quiet-machine headlines.
- **Landed vs. remaining hardware tiers:** Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` + JUCE 8.0.6 + Android NDK r27c/Oboe build certification live in [`results_mac_a64.json`](results_mac_a64.json) (below), and W4/W5/W7/W8/W9/W10a/W10b + WebRTC 1.3 voice-parity runs live in [`results_w45.json`](results_w45.json). Bare-metal quiet `[MAC]`/`[IOS]` device runs, live `[EMU]`/`[ANDROID]` device execution, and live `[BROWSER]` `AudioWorklet` runs remain pending.

## Workloads

- **W1 (`adsp_w1_biquad8`)**: stereo (`2 -> 2`), 128 frames; 8-band stereo biquad cascade (DF2T, FMA/unfused, dual-instance bank crossfade warm-up metadata).
- **W2 (`adsp_w2_svf16`)**: mono (`1 -> 1`), 128 frames; 16 parallel Cytomic SVFs grouped in 4x `f32x4` SIMD lanes.
- **W3 (`adsp_w3_synth64`)**: generator (`0 -> 2`), 128 frames; 64-voice polyphonic PolyBLEP saw + Cytomic SVF + ADSR synth in 16x `f32x4` groups.
- **W6 (`adsp_w6_comp_lim`)**: stereo (`2 -> 2`), 128 frames; stereo 16-frame lookahead dB compressor + 16-frame lookahead brickwall limiter.

## Latest `[LINUX]` Snapshot (`bench/audio_rt/results.json`)

Quantum budget at 48 kHz / 128 frames = `2,666.7 us` (`RTF = 2666.7 / us_median`).

### Native x86-64 (`clang` 23.1.3, `fused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `2.63 us` (`1,015.3x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `2.27 us` (`1,175.3x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `2.03 us` (`1,311.7x` RT)
- **W2 (`svf16`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `1.87 us` (`1,422.9x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `1.63 us` (`1,634.5x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `1.65 us` (`1,616.3x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.43 us` (`1,866.0x` RT)
- **W3 (`synth64`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `34.49 us` (`77.3x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `37.84 us` (`70.5x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `33.31 us` (`80.0x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `29.02 us` (`91.9x` RT)
- **W6 (`comp_lim`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `5.77 us` (`462.6x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `5.14 us` (`519.0x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `3.95 us` (`674.6x` RT)

### WebAssembly SIMD128 in V8 (`node` v24.19.0, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `10,965 B`): `3.23 us` (`825.2x` RT)
  - Alien Wasm shared (full ABI + W1 history, `10,977 B`): `3.23 us` (`824.7x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `4.80 us` (`555.7x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,794 B`): `2.15 us` (`1,238.3x` RT)
  - Alien Wasm shared (full ABI, `4,806 B`): `2.14 us` (`1,245.3x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `2.00 us` (`1,333.5x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.26 us` (`1,180.5x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `13,018 B`): `52.52 us` (`50.8x` RT)
  - Alien Wasm shared (full ABI, `13,030 B`): `52.52 us` (`50.8x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `53.44 us` (`49.9x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `47.74 us` (`55.9x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `6,100 B`): `5.56 us` (`479.7x` RT)
  - Alien Wasm shared (full ABI, `6,112 B`): `5.50 us` (`484.5x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `6.39 us` (`417.2x` RT)

### WebAssembly SIMD128 in JavaScriptCore (`bun` 1.3.11, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `10,965 B`): `3.15 us` (`845.9x` RT)
  - Alien Wasm shared (full ABI + W1 history, `10,977 B`): `3.16 us` (`844.4x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `8.38 us` (`318.1x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,794 B`): `2.09 us` (`1,278.5x` RT)
  - Alien Wasm shared (full ABI, `4,806 B`): `2.10 us` (`1,271.3x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `2.30 us` (`1,158.0x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.33 us` (`1,146.5x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `13,018 B`): `50.45 us` (`52.9x` RT)
  - Alien Wasm shared (full ABI, `13,030 B`): `50.48 us` (`52.8x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `73.58 us` (`36.2x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `52.04 us` (`51.2x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `6,100 B`): `5.28 us` (`505.1x` RT)
  - Alien Wasm shared (full ABI, `6,112 B`): `6.74 us` (`395.6x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `7.11 us` (`374.9x` RT)

The shared LLVM C++ wasm32 bundle (`cpp_matched.cc` containing all 6 comparator functions) is `9,696` bytes (`cpp_wasm_bundle_bytes` in `results.json`).

## Apple Silicon `[MAC]` Snapshot & Native Platform Certification (`results_mac_a64.json`)

Measured on an **Apple M4 Pro (Virtual)** macOS 27.0 arm64 VM (Apple clang 21.0.0, `fused` profile, 48 kHz / 128 frames, 0-ULP across 512 frames vs `audio_rt.sched` & C++; `results_mac_a64.json`). Because this run executed inside a virtualized Apple Silicon guest under moderate host load, treat these numbers as a baseline snapshot rather than bare-metal quiet headlines.

- **Boundary & cohort caveat (important):** Alien arms time the **full public `_process` ABI** (slab validation, ring drain, planar I/O copies, and W1 crossfade history), matched C++ arms time **bare DSP kernels only**, and **JUCE 8.0.6 (`Apple Accelerate vDSP`) belongs to the separate product-library cohort** (static library calls, not identical algorithm/ABI). The direct NEON arm uses structured linear-scan register allocation (`audio_rt.a64_regalloc`), pure-NEON `safe32` with pinned `v30`/`v31`, `fmov #imm8` splats, `bit`/`bif` selects, Sethi-Ullman select ordering, and `denan` CSE.

### Platform Certification Status

- **`[MAC]` macOS 27.0 arm64 (run)**: PASS (direct NEON Mach-O link, 0-ULP 512-frame parity across W1/W2/W3/W6, AAPCS64 callee-saved + hostile FPCR/FPSR isolation, 10/10 unbroken `SIGPROF` frame-pointer backtraces inside direct NEON `adsp_w3_synth64_process`, live Apple CoreAudio `GenericOutput` `AudioUnitRender`, freestanding C11 `nm -u` 0 undefined symbols, plus `native_shim_test` & `native_oboe_test`).
- **`[IOS]` iOS 17+ arm64 (link)**: PASS (`iphoneos` SDK 27.1, `LC_BUILD_VERSION` platform 2 `minos 17.0`, `libadsp_ios_cert.dylib` = `138,360 B`).
- **`[SIM]` iOS Simulator arm64 (run)**: PASS (`iphonesimulator` SDK 27.1, `LC_BUILD_VERSION` platform 7 `minos 17.0`, live `xcrun simctl spawn` execution passed).
- **Android API 29 NDK r27c (`aarch64-linux-android29`, link + 16 KiB + Oboe 1.9.3)**: PASS (`libadsp_android_cert.so` = `118,760 B`, `a64_android_smoke` = `129,616 B`, 0 `TEXTREL`, non-exec `GNU_STACK` `RW`, all 4 `PT_LOAD` segments `0x4000` aligned, uncompressed APK offset `16384`, Oboe 1.9.3 `-DADSP_HAS_OBOE -Werror` pass). Live `[EMU]` Android API 29/35 emulator execution remains pending on an emulator-reachable host and is reported as uncertified until executed live.
- **Linux x86-64 sanitizer suite (`native_shim_test.aln`)**: PASS under `LD_PRELOAD` RT interposer, trap-mode UBSan, Valgrind memcheck (0 errors, 0 leaks), ASan+UBSan, and TSan (0 data races).

### Native Apple M4 Pro Results (`results_mac_a64.json`, 48 kHz / 128 frames, budget `2,666.7 us`)

- **W1 (`biquad8`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `1.36 us` (`1,961.7x` RT)
  - Alien direct NEON Mach-O (`17,624 B`, full ABI + W1 history): `1.95 us` (`1,365.3x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `1.25 us` (`2,133.3x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.20 us` (`2,216.5x` RT)
  - JUCE 8.0.6 (`juce::dsp::IIR::Filter`, product cohort): `3.59 us` (`742.0x` RT)
- **W2 (`svf16`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `0.83 us` (`3,220.1x` RT)
  - Alien direct NEON Mach-O (`8,848 B`, full ABI): `0.98 us` (`2,709.0x` RT)
  - C++ matched `<arm_neon.h>` (`-O3`, bare DSP): `0.78 us` (`3,413.3x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `1.33 us` (`2,007.8x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `0.75 us` (`3,555.6x` RT)
  - JUCE 8.0.6 (`juce::dsp::StateVariableTPTFilter`, product cohort): `2.06 us` (`1,292.9x` RT)
- **W3 (`synth64`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `17.25 us` (`154.6x` RT)
  - Alien direct NEON Mach-O (`15,296 B`, full ABI): `27.00 us` (`98.8x` RT)
  - C++ matched `<arm_neon.h>` (`-O3`, bare DSP): `15.94 us` (`167.3x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `21.00 us` (`127.0x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `13.00 us` (`205.1x` RT)
  - JUCE 8.0.6 (`ADSR` + PolyBLEP + SVF, product cohort): `17.38 us` (`153.5x` RT)
- **W5 (`reverb`, JUCE product baseline)**
  - JUCE 8.0.6 (`juce::dsp::Reverb`, product cohort): `2.19 us` (`1,219.0x` RT)
- **W6 (`comp_lim`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `3.08 us` (`866.3x` RT)
  - Alien direct NEON Mach-O (`11,680 B`, full ABI): `3.64 us` (`732.5x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `2.88 us` (`927.5x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.59 us` (`1,673.2x` RT)
  - JUCE 8.0.6 (`Compressor` + `Limiter`, product cohort): `4.75 us` (`561.4x` RT)

## Reproducing

```bash
# Quick 0-ULP parity gate (run by `make test-audio-rt` via tests/audio_rt/bench_parity_test.aln):
./build/alien --lib-dir lib --file tests/audio_rt/bench_parity_test.aln --run main

# Full Linux/Wasm benchmark run (prints JSON to stdout; add --write to refresh results.json):
./bench/audio_rt/run_bench.aln --iters 15000 --warmup 2000 --rounds 3

# Fetch pinned JUCE 8.0.6 (SHA-256 verified, never committed) and build the product comparator:
JUCE_SRC=$(./bench/audio_rt/fetch_juce.aln /tmp/adsp_juce_cache)
cmake -S bench/audio_rt -B /tmp/adsp_juce_build -DJUCE_DIR="$JUCE_SRC"
# (copy or point CMakeLists.juce.txt as CMakeLists.txt in a scratch build dir)
```

## Subdirectories

- [`probe/`](probe/README.md) -- Wave 1 zero-allocation runtime probe (`gain_arg.aln`, `gain_const.aln`, `host.c`).

## Files

- `cpp_matched.cc` -- matched-algorithm C++17 scalar & SIMD (`<immintrin.h>`, `<arm_neon.h>`, `<wasm_simd128.h>`) comparators for W1, W2, W3, and W6.
- `bench_native.c` -- native parity verifier (`audio_rt.sched` 512-frame refs + C++ arms) and interleaved benchmark runner (`-DADSP_ALIEN_ARM_NAME=...` supports both `alien_c11` and `alien_a64_neon`).
- `bench_wasm.mjs` -- fail-closed zero-relocation LLVM wasm32 `.o` exporter, parity verifier (`audio_rt.sched` 512-frame refs + C++ arms), and V8/JSC interleaved benchmark runner.
- `bench_juce.cc` -- JUCE 8.0.6 product-cohort comparator (`IIR::Filter`, `StateVariableTPTFilter`, `ADSR`, `Reverb`, `Compressor`, `Limiter`).
- `CMakeLists.juce.txt` -- headless direct-module CMake build for `bench_juce.cc` (no `juceaide`/X11/freetype).
- `fetch_juce.aln` -- pinned SHA-256 fetcher for JUCE 8.0.6 (never committed to the repo).
- `fetch_webrtc.aln` -- pinned SHA-256 fetcher for `webrtc-audio-processing 1.3` (atomic private-stage verify, never committed).
- `gen_charts.aln` -- responsive mobile-friendly Light/Dark SVG generator (`docs/assets/bench/audio-rt-{mac,voice}-{light,dark}.svg`, supports `--check`).
- `run_bench.aln` -- CLI driver that emits Alien kernels, audits freestanding `.o` files with `nm -u`, generates `audio_rt.sched` golden refs, compiles comparators, runs native/V8/JSC suites, and writes `results.json`.
- `results.json` -- latest checked-in `[LINUX]` W1/W2/W3/W6 measurement snapshot.
- `results_mac_a64.json` -- Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` + Android NDK r27c certification and direct NEON vs JUCE 8.0.6 snapshot.
- `results_w45.json` -- Wave 4/5 spectral, convolution, Freeverb, WebRTC VAD/NS/AGC2, W9 AEC, and W10a/W10b quality parity, `[LINUX]` C11 vs WebRTC 1.3, `[ENGINE]` V8 `wasm32`, and Mach-O/Wasm size snapshot.
