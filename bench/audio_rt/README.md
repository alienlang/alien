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
- **Timing & host load:** interleaved rounds (`rounds = 3`) over batched calls (`batch_size = 64` for W1/W2/W6 with `14,976` calls/round and `2,000` warmup calls; `batch_size = 16` for W3 with `3,744` calls/round and `500` warmup calls). `batch_us_p99` and `batch_us_max` in `results.json` report percentiles over per-batch mean durations rather than single-callback spikes. The recorded run executed on a shared host (load average recorded in `results.json` `host_load`); treat Linux numbers as unpinned indicators alongside the Apple Silicon `[MAC]` snapshot in `results_mac_a64.json`.
- **Landed vs. remaining hardware tiers:** Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` (including live iOS Simulator Mobile Safari verification of the 12-module `/audio/` DSP Studio) + JUCE 8.0.6 + Android NDK r27c/Oboe build certification live in [`results_mac_a64.json`](results_mac_a64.json) (below), and W4/W5/W7/W8/W9/W10a/W10b + WebRTC 1.3 voice-parity runs live in [`results_w45.json`](results_w45.json). Live `[BROWSER]` `AudioWorklet` verification lives in `tests/audio_rt/web_worklet_browser_test.mjs`; bare-metal quiet `[MAC]`/`[IOS]` device runs and live `[EMU]`/`[ANDROID]` device execution remain pending.

## Workloads

- **W1 (`adsp_w1_biquad8`)**: stereo (`2 -> 2`), 128 frames; 8-band stereo biquad cascade (DF2T, FMA/unfused, dual-instance bank crossfade warm-up metadata).
- **W2 (`adsp_w2_svf16`)**: mono (`1 -> 1`), 128 frames; 16 parallel Cytomic SVFs grouped in 4x `f32x4` SIMD lanes.
- **W3 (`adsp_w3_synth64`)**: generator (`0 -> 2`), 128 frames; 64-voice polyphonic PolyBLEP saw + Cytomic SVF + ADSR synth in 16x `f32x4` groups.
- **W6 (`adsp_w6_comp_lim`)**: stereo (`2 -> 2`), 128 frames; stereo 16-frame lookahead dB compressor + 16-frame lookahead brickwall limiter.

## Latest `[LINUX]` Snapshot (`bench/audio_rt/results.json`)

Quantum budget at 48 kHz / 128 frames = `2,666.7 us` (`RTF = 2666.7 / us_median`).

### Native x86-64 (`clang` 23.1.3 & Direct `emit_x64` AVX2/FMA, `fused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `2.27 us` (`1,173.8x` RT; beats both C++ scalar and `-ffast-math`)
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI + W1 history): `3.38 us` (`788.5x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `2.47 us` (`1,080.4x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `2.31 us` (`1,154.5x` RT)
- **W2 (`svf16`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `1.73 us` (`1,542.3x` RT; `3.75x` faster than C++ scalar)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `1.77 us` (`1,507.2x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `6.48 us` (`411.3x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `1.66 us` (`1,602.8x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.37 us` (`1,940.5x` RT)
- **W3 (`synth64`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `33.76 us` (`79.0x` RT; `1.15x` faster than C++ SIMD)
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `37.00 us` (`72.1x` RT; beats both C++ SIMD and C++ scalar)
  - C++ matched scalar (`-O3`, bare DSP): `46.48 us` (`57.4x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `38.86 us` (`68.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `33.46 us` (`79.7x` RT)
- **W6 (`comp_lim`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `5.80 us` (`459.4x` RT; beats both C++ scalar and Alien C11)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `6.61 us` (`403.7x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `6.38 us` (`418.0x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `4.96 us` (`537.9x` RT)

### WebAssembly SIMD128 in V8 (`node` v24.19.0, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `13,057 B`): `2.45 us` (`1,086.6x` RT; `2.15x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI + W1 history, `13,069 B`): `2.45 us` (`1,087.0x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `5.29 us` (`504.5x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,710 B`): `2.09 us` (`1,276.6x` RT; `1.13x` faster than C++ SIMD128)
  - Alien Wasm shared (full ABI, `4,722 B`): `2.09 us` (`1,275.3x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `2.33 us` (`1,145.8x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.37 us` (`1,124.8x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `12,820 B`): `50.43 us` (`52.9x` RT; `1.17x` faster than C++ SIMD128)
  - Alien Wasm shared (full ABI, `12,832 B`): `50.67 us` (`52.6x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `70.20 us` (`38.0x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `58.94 us` (`45.2x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `6,009 B`): `7.51 us` (`355.1x` RT; `1.29x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI, `6,021 B`): `7.48 us` (`356.5x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `9.64 us` (`276.7x` RT)

### WebAssembly SIMD128 in JavaScriptCore (`bun` 1.3.11, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `13,057 B`): `3.28 us` (`812.0x` RT; `2.83x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI + W1 history, `13,069 B`): `3.37 us` (`792.3x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `9.29 us` (`287.0x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,710 B`): `2.24 us` (`1,192.1x` RT; `1.14x` faster than C++ SIMD128)
  - Alien Wasm shared (full ABI, `4,722 B`): `2.24 us` (`1,190.8x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `4.06 us` (`656.0x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.54 us` (`1,048.1x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `12,820 B`): `60.79 us` (`43.9x` RT; `1.03x` faster than C++ SIMD128)
  - Alien Wasm shared (full ABI, `12,832 B`): `60.74 us` (`43.9x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `96.25 us` (`27.7x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `62.27 us` (`42.8x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `6,009 B`): `7.26 us` (`367.5x` RT; `1.63x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI, `6,021 B`): `7.74 us` (`344.5x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `11.84 us` (`225.3x` RT)

The shared LLVM C++ wasm32 bundle (`cpp_matched.cc` containing all 6 comparator functions) is `9,696` bytes (`cpp_wasm_bundle_bytes` in `results.json`).

## Spectral, Reverb & Voice Snapshot (`bench/audio_rt/results_w45.json`)

Interleaved `[LINUX]` freestanding C11 (`nm -u == 0`, `-O2 -mfma -mavx2`) vs upstream `webrtc-audio-processing 1.3` (`-O3 -mfma -mavx2`), plus Node V8 `wasm32` SIMD128 and direct arm64 Mach-O object sizes:

- **W4 (`1s stereo conv`, `48 kHz / 128 fr`)**: `37.54 us` C11 (`71.0x` RT), `34.47 us` Wasm V8 (`77.4x` RT); dynamic `KTable` variant runs at `37.22 / 34.33 us` in `14,418 B` `.wasm` (`56x` smaller than static `806,157 B`) and `26,544 B` Mach-O (`31x` smaller).
- **W5 (`stereo Freeverb`, `48 kHz / 128 fr`)**: `3.18 us` C11 (`838.6x` RT), `3.24 us` Wasm V8 (`823.0x` RT), `6,004 B` `.wasm`, `12,016 B` Mach-O.
- **W10a (`music chain`, `48 kHz / 128 fr`)**: `38.42 us` C11 (`69.4x` RT), `57.31 us` Wasm V8 (`46.5x` RT), `16,561 B` `.wasm`, `22,088 B` Mach-O.
- **W7 (`WebRTC VAD`, 100.00% 6,400-frame parity)**:
  - 16 kHz (`160 fr`): `0.98 us` Alien C11 vs `0.99 us` WebRTC (`1.01x`), `1.49 us` Wasm V8 (`14,951 B`).
  - 48 kHz (`480 fr`): `3.43 us` Alien C11 vs `4.37 us` WebRTC (`1.27x`), `7.05 us` Wasm V8 (`17,463 B`).
- **W8 (`WebRTC NS`, `88.1-119.0 dB` SNR parity)**:
  - 16 kHz (`160 fr`): `4.39 us` Alien C11 vs `5.62 us` WebRTC (`1.28x`), `4.63 us` Wasm V8 (`42,698 B`).
  - 48 kHz (`480 fr`): `8.74 us` Alien C11 vs `12.91 us` WebRTC (`1.48x`), `17.92 us` Wasm V8 (`57,236 B`).
- **W9 (`Dual-Filter PFDAF AEC 16 kHz`, `128 fr`)**: `8.42 us` C11 (`950.2x` RT), `14.14 us` Wasm V8 (`565.9x` RT, `39,666 B`), `50.84 dB` far-end ERLE, `37.38 dB` double-talk SI-SDR, `36.40 dB` 1x / `50.71 dB` partial `rho=0.8` / `16.91 dB` noisy `rho=0.8` / `43.65 dB` `+10 dB` shifted echo-path recovery.
- **W10b (`VAD + NS + AGC2`, `105.1-106.9 dB` AGC2 SNR parity)**:
  - 16 kHz (`160 fr`): `7.17 us` Alien C11 vs `9.42 us` WebRTC (`1.31x`), `6.98 us` Wasm V8 (`67,513 B`).
  - 48 kHz (`480 fr`): `15.95 us` Alien C11 vs `25.00 us` WebRTC (`1.57x`), `24.39 us` Wasm V8 (`85,102 B`), 128-frame LCM `4.27 us` mean / `18.27 us` p99 / `25.92 us` max.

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
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `1.27 us` (`2,107.0x` RT; beats both C++ scalar and `-ffast-math`)
  - Alien direct NEON Mach-O (`22,056 B`, full ABI + W1 history): `1.39 us` (`1,917.6x` RT; `2.58x` JUCE, tied with bare C++ scalar)
  - C++ matched scalar (`-O3`, bare DSP): `1.39 us` (`1,917.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.34 us` (`1,984.5x` RT)
  - JUCE 8.0.6 (`juce::dsp::IIR::Filter`, product cohort): `3.59 us` (`742.0x` RT)
- **W2 (`svf16`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `0.91 us` (`2,942.5x` RT)
  - Alien direct NEON Mach-O (`8,800 B`, full ABI): `1.09 us` (`2,438.1x` RT; `1.89x` JUCE, `1.34x` C++ scalar)
  - C++ matched `<arm_neon.h>` (`-O3`, bare DSP): `0.86 us` (`3,103.0x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `1.47 us` (`1,815.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `0.83 us` (`3,220.1x` RT)
  - JUCE 8.0.6 (`juce::dsp::StateVariableTPTFilter`, product cohort): `2.06 us` (`1,292.9x` RT)
- **W3 (`synth64`)**
  - Alien direct NEON Mach-O (`14,672 B`, full ABI): `19.00 us` (`140.4x` RT; `1.25x` C++ scalar, within `5.5%` of bare C++ SIMD)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `22.75 us` (`117.2x` RT)
  - C++ matched `<arm_neon.h>` (`-O3`, bare DSP): `18.00 us` (`148.1x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `23.69 us` (`112.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `14.69 us` (`181.6x` RT)
  - JUCE 8.0.6 (`ADSR` + PolyBLEP + SVF, product cohort): `17.38 us` (`153.5x` RT)
- **W5 (`reverb`, Direct NEON vs JUCE 8.0.6)**
  - Alien direct NEON Mach-O (`11,552 B`, full ABI): `1.47 us` (`1,810.4x` RT; `1.49x` faster than JUCE 8.0.6)
  - JUCE 8.0.6 (`juce::dsp::Reverb`, product cohort): `2.19 us` (`1,219.0x` RT)
- **W6 (`comp_lim`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `3.45 us` (`772.2x` RT; `1.38x` JUCE)
  - Alien direct NEON Mach-O (`11,536 B`, full ABI): `3.70 us` (`720.1x` RT; `1.28x` JUCE)
  - C++ matched scalar (`-O3`, bare DSP): `3.27 us` (`816.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.81 us` (`1,471.3x` RT)
  - JUCE 8.0.6 (`Compressor` + `Limiter`, product cohort): `4.75 us` (`561.4x` RT)
- **Extended Direct NEON Mach-O workloads on Apple M4 Pro**:
  - `chorus_48k` (`10,336 B`): `2.05 us` (`1,302.1x` RT)
  - `binaural_hrtf_48k` (`35,752 B`): `2.09 us` (`1,273.1x` RT)
  - `W9_aec_16k` (`87,256 B`): `8.89 us` (`899.6x` RT)
  - `multiband_comp3_48k` (`26,176 B`): `12.80 us` (`208.4x` RT)
  - `pitch_shift_s_48k` (`60,960 B`, 256 fr): `23.53 us` (`226.7x` RT)
  - `W7_rnn_vad_48k` (`97,544 B`, 480 fr): `29.44 us` (`339.6x` RT)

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
