# `audio_rt` Matched-Algorithm Benchmarks

Reproducible parity-gated benchmarks for `lib/audio_rt` (Wave 2 Slice 5), providing `[LINUX]` development indicators and V8/JSC WebAssembly SIMD128 engine runs alongside the benchmark specification in [`docs/designs/audio/alien-audio-dsp-design.md`](../../docs/designs/audio/alien-audio-dsp-design.md) sections 10.1 through 10.6.

## Scope, Parity Gate, and Methodology Disclosures

- **Tier (`[LINUX]` indicators & engines):** Linux x86-64 native C11 (`clang` 23.1.3), direct `emit_x64` AVX2/FMA 256-bit YMM, and direct `wasm32` SIMD128 execution in V8 (`node` v24.19.0) and JavaScriptCore (`bun` 1.3.11) on an AMD EPYC-Genoa host (`fma`, `avx2`).
- **Parity gate (`0 ULP` + reference evaluator across all 512 frames):** before any timing loop runs, every workload executes 4 blocks of 128 frames (`512` frames total) and verifies **0-ULP bit-exact IEEE-754 identity** of both Alien and matched C++ outputs against golden `audio_rt.sched` reference outputs on every block (`ref_verified: true`, `ref_frames: 512`) and against each other. Every `init`, warmup, and timed Alien `_process` call checks `ADSP_OK == 0`.
- **Boundary-mismatched indicator disclosure:** this is a boundary-mismatched indicator comparison, not a quiet/pinned identical-boundary headline run. Specifically:
  - Native Alien arms (`cohort: matched_full_abi`) time the **full public `_process` ABI** (slab magic/init/layout-hash checks, lock-free event ring drain, planar I/O buffer copies, and W1's dual-instance crossfade history ring update).
  - Wasm32 Alien arms (`cohort: matched_full_abi`) time the **full public `_process` ABI** (slab/ring/segment loop and W1 crossfade history) over pre-populated linear-memory planar I/O buffers.
  - C++ comparator arms in `cpp_matched.cc` (`cohort: matched_dsp_bare`) time **bare DSP kernel functions** without slab validation, ring drain, planar copies, or crossfade history buffering. This asymmetry favors the C++ arms.
- **Compile flags (section 7.2):** Alien C11 kernels compile with the full freestanding release flags (`-std=c11 -O2 -ffreestanding -fno-builtin -fno-strict-aliasing -fno-unwind-tables -fno-asynchronous-unwind-tables -fno-stack-protector -fvisibility=hidden -ffp-contract=off -fno-fast-math -fno-math-errno -mfma -mavx2`) and are audited with `nm -u` for zero undefined symbols (`freestanding_nm_audit: true`; skipped with `[SKIP]` if `nm`/`llvm-nm` is absent). Matched C++ arms compile at `-O3 -ffp-contract=off -fno-fast-math -mfma -mavx2` (native) and `--target=wasm32 -msimd128 -O3 -ffp-contract=off -fno-fast-math -nostdlib` (Wasm32). A separate `-ffast-math` C++ cohort (`fast_math_dsp_bare`) is timed natively for context and is never compared for bit-exact parity.
- **Timing & host load:** interleaved rounds (`rounds = 7`) over batched calls (`batch_size = 64` for W1/W2/W6 with `14,976` calls/round and `2,000` warmup calls; `batch_size = 16` for W3 with `3,744` calls/round and `500` warmup calls). `batch_us_p99` and `batch_us_max` in `results.json` report percentiles over per-batch mean durations rather than single-callback spikes. Every native arm is called from the same Alien timing loops in `bench_native.aln`, with one explicit batch loop per arm over a direct `extern-c` call, so the driver itself doesn't favor an arm. The recorded run executed on a shared host (load average recorded in `results.json` `host_load`); treat Linux numbers as unpinned median/p99 indicators alongside the Apple Silicon `[MAC]` snapshot in `results_mac_a64.json`.
- **Landed vs. remaining hardware tiers:** Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` (including live iOS Simulator Mobile Safari verification of the 19-module `/audio/` DSP Studio v3) + JUCE 8.0.6 + Android NDK r27c/Oboe build certification live in [`results_mac_a64.json`](results_mac_a64.json) (below), and W4/W5/W7/W8/W9/W10a/W10b + WebRTC 1.3 voice-parity runs live in [`results_w45.json`](results_w45.json). Live `[BROWSER]` `AudioWorklet` verification lives in `tests/audio_rt/web_worklet_browser.aln`; bare-metal quiet `[MAC]`/`[IOS]` device runs and live `[EMU]` Android API 29/35 emulator execution remain pending (live physical Android 16 `SM-S911U1` Snapdragon 8 Gen 2 `arm64-v8a` 20/20 0-ULP + hostile FPCR verification already passed in `results_mac_a64.json`).

## Workloads

- **W1 (`adsp_w1_biquad8`)**: stereo (`2 -> 2`), 128 frames; 8-band stereo biquad cascade (DF2T, FMA/unfused, dual-instance bank crossfade warm-up metadata).
- **W2 (`adsp_w2_svf16`)**: mono (`1 -> 1`), 128 frames; 16 parallel Cytomic SVFs grouped in 4x `f32x4` SIMD lanes.
- **W3 (`adsp_w3_synth64`)**: generator (`0 -> 2`), 128 frames; 64-voice polyphonic PolyBLEP saw + Cytomic SVF + ADSR synth in 16x `f32x4` groups.
- **W6 (`adsp_w6_comp_lim`)**: stereo (`2 -> 2`), 128 frames; stereo 16-frame lookahead dB compressor + 16-frame lookahead brickwall limiter.

## Latest `[LINUX]` Snapshot (`bench/audio_rt/results.json`)

Quantum budget at 48 kHz / 128 frames = `2,666.7 us` (`RTF = 2666.7 / us_median`).

### Native x86-64 (`clang` 23.1.3 & Direct `emit_x64` AVX2/FMA 256-bit YMM, `fused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI + W1 history): `1.04 us` median (`2,560.2x` RT; `2.17x` C++ scalar, `1.95x` `-ffast-math`)
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `2.13 us` (`1,251.0x` RT; beats strict C++ scalar; WIP vs `-ffast-math`)
  - C++ matched scalar (`-O3`, bare DSP): `2.26 us` (`1,181.8x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `2.03 us` (`1,314.7x` RT)
- **W2 (`svf16`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `1.20 us` median (`2,224.4x` RT; `1.30x` C++ SIMD, `1.30x` C++ scalar, `1.08x` `-ffast-math`)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `1.73 us` (`1,541.2x` RT; WIP vs bare C++)
  - C++ matched scalar (`-O3`, bare DSP): `1.56 us` (`1,704.9x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `1.56 us` (`1,704.9x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.29 us` (`2,062.8x` RT)
- **W3 (`synth64`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `18.69 us` median (`142.7x` RT; `2.01x` C++ SIMD, `1.71x` `-ffast-math`, `2.32x` C++ scalar)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `33.89 us` (`78.7x` RT; beats strict C++ scalar and SIMD; WIP vs `-ffast-math`)
  - C++ matched scalar (`-O3`, bare DSP): `43.41 us` (`61.4x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `37.56 us` (`71.0x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `31.97 us` (`83.4x` RT)
- **W6 (`comp_lim`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `3.92 us` median (`681.1x` RT; `1.64x` C++ scalar, `1.62x` Alien C11, `1.13x` `-ffast-math` with strict 0-ULP IEEE-754)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `6.33 us` (`421.0x` RT; beats strict C++ scalar; WIP vs `-ffast-math`)
  - C++ matched scalar (`-O3`, bare DSP): `6.41 us` (`416.1x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `4.42 us` (`603.6x` RT)

### Phase 3 Synth & FX Kernels (`synth_fx_p3_128fr_us_median`, 48 kHz / 128 frames, 0-ULP parity across all backends)

- **`fm4_synth`**: `16.79 us` direct x86-64 AVX2/FMA (`1.53x` faster than Clang C11 `25.75 us`), `39.91 us` Wasm V8, `37.25 us` Wasm Bun (`13,582 B`)
- **`wt_synth`**: `5.53 us` direct x86-64 AVX2/FMA (`1.28x` faster than Clang C11 `7.08 us`), `11.40 us` Wasm V8, `11.18 us` Wasm Bun (`6,899 B`)
- **`granular`**: `5.90 us` direct x86-64 AVX2/FMA (`1.08x` faster than Clang C11 `6.36 us`), `8.87 us` Wasm V8, `8.68 us` Wasm Bun (`6,442 B`)
- **`zdf_ladder`**: `11.89 us` direct x86-64 AVX2/FMA (`1.09x` faster than Clang C11 `13.01 us`), `13.25 us` Wasm V8, `14.05 us` Wasm Bun (`6,035 B`)
- **`tape_sat`**: `3.99 us` direct x86-64 AVX2/FMA (beats Clang C11 `4.02 us`), `4.92 us` Wasm V8, `4.97 us` Wasm Bun (`5,534 B`)
- **`shimmer_delay`**: `3.73 us` direct x86-64 AVX2/FMA (`1.08x` faster than Clang C11 `4.01 us`), `3.80 us` Wasm V8, `3.61 us` Wasm Bun (`6,700 B`)

### WebAssembly SIMD128 in V8 (`node` v24.19.0, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `12,486 B`): `2.13 us` median (`1,251.9x` RT; `2.55x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI + W1 history, `12,498 B`): `2.14 us` (`1,247.6x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `5.43 us` (`490.7x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,845 B`): `1.63 us` median (`1,633.2x` RT; `1.35x` faster than C++ SIMD128, `1.33x` C++ scalar)
  - Alien Wasm shared (full ABI, `4,857 B`): `1.64 us` (`1,627.7x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `2.17 us` (`1,231.4x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.21 us` (`1,206.7x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `10,240 B`): `54.90 us` median (`48.6x` RT; `1.02x` faster than C++ SIMD128, `1.19x` C++ scalar)
  - Alien Wasm shared (full ABI, `10,252 B`): `54.92 us` (`48.6x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `65.11 us` (`41.0x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `56.17 us` (`47.5x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `5,394 B`): `5.76 us` median (`463.1x` RT; `1.28x` faster than bare C++ Wasm)
  - Alien Wasm shared (full ABI, `5,406 B`): `5.76 us` (`462.9x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `7.37 us` (`361.9x` RT)

### WebAssembly SIMD128 in JavaScriptCore (`bun` 1.3.11, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `12,486 B`): `2.70 us` median (`987.1x` RT; `3.84x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI + W1 history, `12,498 B`): `2.70 us` (`986.2x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `10.38 us` (`257.0x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,845 B`): `1.85 us` median (`1,439.6x` RT; `1.29x` faster than C++ SIMD128, `1.95x` C++ scalar)
  - Alien Wasm shared (full ABI, `4,857 B`): `1.85 us` (`1,442.1x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `3.61 us` (`738.7x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.38 us` (`1,119.4x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `10,240 B`): `46.16 us` median (`57.8x` RT; `1.23x` faster than C++ SIMD128, `1.94x` C++ scalar)
  - Alien Wasm shared (full ABI, `10,252 B`): `46.16 us` (`57.8x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `89.37 us` (`29.8x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `56.87 us` (`46.9x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `5,394 B`): `5.45 us` median (`488.9x` RT; `1.56x` faster than bare C++ Wasm)
  - Alien Wasm shared (full ABI, `5,406 B`): `6.41 us` (`415.8x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `8.50 us` (`313.6x` RT)

The shared LLVM C++ wasm32 bundle (`cpp_matched.cc` containing all 6 comparator functions) is `9,696` bytes (`cpp_wasm_bundle_bytes` in `results.json`).

## Spectral, Reverb & Voice Snapshot (`bench/audio_rt/results_w45.json`)

Interleaved `[LINUX]` freestanding C11 (`nm -u == 0`, `-O2 -mfma -mavx2`) vs upstream `webrtc-audio-processing 1.3` (`-O3 -mfma -mavx2`), plus Node V8 `wasm32` SIMD128 and direct arm64 Mach-O object sizes:

- **W4 (`1s stereo conv`, `48 kHz / 128 fr`)**: `37.51 us` C11 (`71.1x` RT), `31.58 us` Wasm V8 (`84.4x` RT); dynamic `KTable` variant runs at `37.29 / 31.11 us` in `13,479 B` `.wasm` (`60x` smaller than static `805,218 B`) and `22,256 B` Mach-O (`37x` smaller).
- **W5 (`stereo Freeverb`, `48 kHz / 128 fr`)**: `2.73 us` C11 (`976.8x` RT), `3.08 us` Wasm V8 (`865.8x` RT), `5,462 B` `.wasm`, `11,040 B` Mach-O.
- **W10a (`music chain`, `48 kHz / 128 fr`)**: `37.19 us` C11 (`71.7x` RT), `49.08 us` Wasm V8 (`54.3x` RT), `12,957 B` `.wasm`, `20,296 B` Mach-O.
- **W7 (`WebRTC VAD`, 100.00% 6,400-frame parity)**:
  - 16 kHz (`160 fr`): `0.99 us` Alien C11 vs `1.04 us` WebRTC (`1.05x`), `1.50 us` Wasm V8 (`14,158 B`).
  - 48 kHz (`480 fr`): `3.42 us` Alien C11 vs `4.46 us` WebRTC (`1.30x`), `5.64 us` Wasm V8 (`16,150 B`).
- **W8 (`WebRTC NS`, `92.4-134.7 dB` SNR parity)**:
  - 16 kHz (`160 fr`): `3.02 us` Alien C11 vs `5.40 us` WebRTC (`1.79x`), `4.18 us` Wasm V8 (`19,804 B`).
  - 48 kHz (`480 fr`): `5.11 us` Alien C11 vs `8.77 us` WebRTC (`1.72x`), `6.98 us` Wasm V8 (`24,524 B`).
- **W9 (`Dual-Filter PFDAF AEC 16 kHz`, `128 fr`)**: `7.20 us` C11 (`1,111.1x` RT), `9.39 us` Wasm V8 (`852.0x` RT, `34,926 B`), `50.84 dB` far-end ERLE, `37.38 dB` double-talk SI-SDR, `36.40 dB` 1x / `50.71 dB` partial `rho=0.8` / `16.91 dB` noisy `rho=0.8` / `43.65 dB` `+10 dB` shifted echo-path recovery.
- **W10b (`VAD + NS + AGC2`, `102.8-104.9 dB` AGC2 SNR parity)**:
  - 16 kHz (`160 fr`): `5.21 us` Alien C11 vs `8.67 us` WebRTC (`1.66x`), `7.38 us` Wasm V8 (`39,209 B`).
  - 48 kHz (`480 fr`): `10.84 us` Alien C11 vs `18.47 us` WebRTC (`1.70x`), `15.22 us` Wasm V8 (`45,946 B`), 128-frame LCM `2.92 us` mean / `12.02 us` p99 / `21.23 us` max.

## Apple Silicon `[MAC]` Snapshot & Native Platform Certification (`results_mac_a64.json`)

Measured on an **Apple M4 Pro (Virtual)** macOS 27.0 arm64 VM (Apple clang 21.0.0, `fused` profile, 48 kHz / 128 frames, 0-ULP across 512 frames vs `audio_rt.sched` & C++; `results_mac_a64.json`). Because this run executed inside a virtualized Apple Silicon guest under moderate host load, treat these numbers as a baseline snapshot rather than bare-metal quiet headlines.

- **Boundary & cohort caveat (important):** Alien arms time the **full public `_process` ABI** (slab validation, ring drain, planar I/O copies, and W1 crossfade history), matched C++ arms time **bare DSP kernels only**, and **JUCE 8.0.6 (`Apple Accelerate vDSP`) belongs to the separate product-library cohort** (static library calls, not identical algorithm/ABI). The direct NEON arm uses structured linear-scan register allocation (`audio_rt.a64_regalloc`), pure-NEON `safe32` with pinned `v30`/`v31`, `fmov #imm8` splats, `bit`/`bif` selects, Sethi-Ullman select ordering, and `denan` CSE.

### Platform Certification Status

- **`[MAC]` macOS 27.0 arm64 (run)**: PASS (direct NEON Mach-O link, 0-ULP 512-frame parity across W1/W2/W3/W6, AAPCS64 callee-saved + hostile FPCR/FPSR isolation, 10/10 unbroken `SIGPROF` frame-pointer backtraces inside direct NEON `adsp_w3_synth64_process`, live Apple CoreAudio `GenericOutput` `AudioUnitRender`, freestanding C11 `nm -u` 0 undefined symbols, plus `native_shim_test` & `native_oboe_test`).
- **`[IOS]` iOS 17+ arm64 (link)**: PASS (`iphoneos` SDK 27.1, `LC_BUILD_VERSION` platform 2 `minos 17.0`, `libadsp_ios_cert.dylib` = `138,360 B`).
- **`[SIM]` iOS Simulator arm64 (run)**: PASS (`iphonesimulator` SDK 27.1, `LC_BUILD_VERSION` platform 7 `minos 17.0`, live `xcrun simctl spawn` execution passed).
- **Android API 29 NDK r27c (`aarch64-linux-android29`, link + 16 KiB + Oboe 1.9.3) & Physical Android 16 (`SM-S911U1`, Snapdragon 8 Gen 2, SDK 36)**: PASS (`libadsp_android_cert.so` = `118,760 B`, `a64_android_smoke` = `129,616 B`, 0 `TEXTREL`, non-exec `GNU_STACK` `RW`, all 4 `PT_LOAD` segments `0x4000` aligned, uncompressed APK offset `16384`, Oboe 1.9.3 `-DADSP_HAS_OBOE -Werror` pass, and live physical Android 16 `arm64-v8a` 20/20 0-ULP + hostile FPCR pass; live `[EMU]` API 29/35 emulator execution remains pending).
- **Linux x86-64 sanitizer suite (`native_shim_test.aln`)**: PASS under `LD_PRELOAD` RT interposer, trap-mode UBSan, Valgrind memcheck (0 errors, 0 leaks), ASan+UBSan, and TSan (0 data races).

### Native Apple M4 Pro Results (`results_mac_a64.json`, 48 kHz / 128 frames, budget `2,666.7 us`)

- **W1 (`biquad8`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `1.28 us` (`2,081.3x` RT; `2.81x` JUCE, beats both C++ scalar `1.41 us` and `-ffast-math` `1.36 us`)
  - Alien direct NEON Mach-O (`21,544 B`, full ABI + W1 history): `1.34 us` (`1,984.5x` RT; `2.67x` JUCE, beats bare C++ scalar `1.39 us` and ties `-ffast-math` `1.34 us`)
  - C++ matched scalar (`-O3`, bare DSP): `1.39 us` (`1,917.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.34 us` (`1,984.5x` RT)
  - JUCE 8.0.6 (`juce::dsp::IIR::Filter`, product cohort): `3.59 us` (`742.0x` RT)
- **W2 (`svf16`)**
  - Alien direct NEON Mach-O (`8,784 B`, full ABI): `0.89 us` (`2,994.2x` RT; `2.32x` JUCE, `1.65x` C++ scalar, beats Clang C11 `0.92 us`)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `0.92 us` (`2,892.7x` RT)
  - C++ matched `<arm_neon.h>` (`-O3`, bare DSP): `0.86 us` (`3,103.0x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `1.47 us` (`1,815.6x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `0.83 us` (`3,220.1x` RT)
  - JUCE 8.0.6 (`juce::dsp::StateVariableTPTFilter`, product cohort): `2.06 us` (`1,292.9x` RT)
- **W3 (`synth64`)**
  - Alien direct NEON Mach-O (`14,528 B`, full ABI): `16.63 us` (`160.4x` RT; beats BOTH bare `<arm_neon.h>` C++ SIMD `17.81 us` (`1.07x`) and JUCE 8.0.6 `17.38 us` (`1.05x`), `1.41x` C++ scalar)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `22.75 us` (`117.2x` RT)
  - C++ matched `<arm_neon.h>` (`-O3`, bare DSP): `17.81 us` (`149.7x` RT)
  - C++ matched scalar (`-O3`, bare DSP): `23.38 us` (`114.1x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `14.50 us` (`183.9x` RT)
  - JUCE 8.0.6 (`ADSR` + PolyBLEP + SVF, product cohort): `17.38 us` (`153.5x` RT)
- **W5 (`reverb`, Direct NEON vs JUCE 8.0.6)**
  - Alien direct NEON Mach-O (`11,056 B`, full ABI): `1.41 us` (`1,896.3x` RT; `1.56x` faster than JUCE 8.0.6)
  - JUCE 8.0.6 (`juce::dsp::Reverb`, product cohort): `2.19 us` (`1,219.0x` RT)
- **W6 (`comp_lim`)**
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `3.20 us` (`832.5x` RT; `1.48x` JUCE)
  - Alien direct NEON Mach-O (`10,688 B`, full ABI): `3.44 us` (`775.8x` RT; `1.38x` JUCE)
  - C++ matched scalar (`-O3`, bare DSP): `3.22 us` (`828.5x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.80 us` (`1,484.1x` RT)
  - JUCE 8.0.6 (`Compressor` + `Limiter`, product cohort): `4.75 us` (`561.4x` RT)
- **Extended Direct NEON Mach-O workloads on Apple M4 Pro**:
  - `chorus_48k` (`9,808 B`): `1.94 us` (`1,376.3x` RT)
  - `binaural_hrtf_48k` (`35,400 B`): `2.03 us` (`1,312.8x` RT)
  - `W9_aec_16k` (`86,456 B`): `8.38 us` (`955.2x` RT)
  - `multiband_comp3_48k` (`25,072 B`): `11.56 us` (`230.6x` RT)
  - `pitch_shift_s_48k` (`50,208 B`, 256 fr): `22.25 us` (`239.7x` RT)
  - `W7_rnn_vad_48k` (`59,896 B`, 480 fr): `29.38 us` (`340.4x` RT)

## Reproducing

```bash
# Quick 0-ULP parity gate (run by `make test-audio-rt` via tests/audio_rt/compiler/bench_parity_test.aln):
./build/alien --lib-dir lib --lib-dir tests/audio_rt --file tests/audio_rt/compiler/bench_parity_test.aln --run main

# Full Linux/Wasm benchmark run (prints JSON to stdout; add --write to refresh results.json):
./bench/audio_rt/run_bench.aln --iters 15000 --warmup 2000 --rounds 3

# Wasm benchmark alone, on the spec file of a run_bench.aln run (see "Wasm benchmark" below):
./build/alien-run --lib-dir lib bench/audio_rt/bench_wasm.aln --engine bun spec.json 15000 2000 3

# Fetch pinned JUCE 8.0.6 (SHA-256 verified, never committed) and build the product comparator:
JUCE_SRC=$(./bench/audio_rt/fetch_juce.aln /tmp/adsp_juce_cache)
cmake -S bench/audio_rt -B /tmp/adsp_juce_build -DJUCE_DIR="$JUCE_SRC"
# (copy or point CMakeLists.juce.txt as CMakeLists.txt in a scratch build dir)
```

## Wasm benchmark

`bench_wasm.aln [--engine node|bun|PATH] <spec.json> [iters] [warmup] [rounds]` prints one JSON report.

- **Spec file:** a JSON object with the paths `cpp_wasm_obj`, `w1_u`, `w1_s`, `w2_u`, `w2_s`, `w3_u`, `w3_s`, `w6_u` and `w6_s`, and optionally `refs_path`. Unknown and duplicate keys are errors. Every path must name a regular file, not a symbolic link.
- **Two engine processes:** the first only runs four blocks of 128 frames per kernel. All arms and the golden outputs must agree bit for bit before the second one starts. The second repeats those blocks, so that every kernel is in the same state, and then times the arms. It returns the blocks' output along with the times, and Alien checks that output too, after the process has ended and before it reports any time.
- **Memory:** the times take 8 bytes per batch and arm, 350 MB at the largest counts. Alien reads one arm at a time, at most 25 MB, and finds median, p99 and maximum in linear time.
- **Exit status:** 0 on success, 1 on a failed check, 2 on a bad command line.
- **`--self-test`:** runs the controls of the pure modules, which also run before every benchmark.

`tests/audio_rt/bench_wasm_runner_test.aln` compares the report with an independent JavaScript calculation under a fixed clock, plants faults in every input and in the engine's results, and runs the largest counts (`10000000` iterations in 20 rounds) on kernels that do nothing.

## Subdirectories

- [`probe/`](probe/README.md) -- Wave 1 zero-allocation runtime probe (`gain_arg.aln`, `gain_const.aln`, `host.c`).

## Files

- `cpp_matched.cc` -- matched-algorithm C++17 scalar & SIMD (`<immintrin.h>`, `<arm_neon.h>`, `<wasm_simd128.h>`) comparators for W1, W2, W3, and W6.
- `bench_native.aln` -- native parity verifier (`audio_rt.sched` 512-frame refs + C++ arms) and interleaved benchmark runner in pure Alien, linked directly against the kernel and `cpp_matched.cc` objects (`--arm` accepts `alien_c11`, `alien_x64_avx2`, and `alien_a64_neon`).
- `bench_wasm.aln` -- wasm32 parity check (`audio_rt.sched` 512-frame refs + C++ arms) and interleaved V8/JSC benchmark. `run_bench.aln` runs the same code. See [Wasm benchmark](#wasm-benchmark).
- `wasm_bench_input.aln`, `wasm_bench_object.aln`, `wasm_bench_plan.aln`, `wasm_bench_report.aln`, `wasm_bench_selftest.aln` -- its pure (`--caps none`) parts: command line and input files, export section for the relocation-free LLVM wasm32 `.o`, engine jobs and bit-exact checks, statistics and JSON report, and controls.
- `wasm_bench_run.aln` -- its effects: private directory, engine processes and time limits.
- `bench_wasm.mjs` -- its only JavaScript. Runs one job on V8 or JavaScriptCore and writes raw bytes.
- `bench_juce.cc` -- JUCE 8.0.6 product-cohort comparator (`IIR::Filter`, `StateVariableTPTFilter`, `ADSR`, `Reverb`, `Compressor`, `Limiter`).
- `CMakeLists.juce.txt` -- headless direct-module CMake build for `bench_juce.cc` (no `juceaide`/X11/freetype).
- `fetch_juce.aln` -- pinned SHA-256 fetcher for JUCE 8.0.6 (never committed to the repo).
- `fetch_webrtc.aln` -- pinned SHA-256 fetcher for `webrtc-audio-processing 1.3` (atomic private-stage verify, never committed).
- `fetch_rnnoise.aln` -- pinned SHA-256 fetcher for `xiph/rnnoise v0.1.1` (atomic private-stage verify, never committed).
- `bench_rnnoise.cc` -- parity and interleaved real-time benchmark comparing `W8b_neural_ns` (direct x86-64/AArch64/C11) against pinned `xiph/rnnoise v0.1.1`.
- `fetch_opus.aln` -- pinned SHA-256 fetcher for `libopus 1.5.2` and optional RFC 8251 vectors (never committed).
- `bench_opus_ref.c`, `bench_opus.aln`, `bench_opus_dsp.cc` -- pure-Alien RFC 6716 Opus codec (`opus_compare` quality + throughput) and audited ADSP IR SIMD hot-kernel benchmarks against pinned `libopus 1.5.2`.
- `gen_charts.aln` -- responsive mobile-friendly Light/Dark SVG generator (`docs/assets/bench/audio/audio-rt-{mac,voice,phase3}-{light,dark}.svg`, 6 SVGs, supports `--check`).
- `run_bench.aln` -- CLI driver that emits Alien kernels, audits freestanding `.o` files with `nm -u`, generates `audio_rt.sched` golden refs, compiles comparators, runs native/V8/JSC suites, and writes `results.json`.
- `results.json` -- latest checked-in `[LINUX]` W1/W2/W3/W6 measurement snapshot.
- `results_mac_a64.json` -- Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` + Android NDK r27c certification and direct NEON vs JUCE 8.0.6 snapshot.
- `results_w45.json` -- Wave 4/5 spectral, convolution, Freeverb, WebRTC VAD/NS/AGC2, W9 AEC, and W10a/W10b quality parity, `[LINUX]` C11 vs WebRTC 1.3, `[ENGINE]` V8 `wasm32`, and Mach-O/Wasm size snapshot.
