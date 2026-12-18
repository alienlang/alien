# `audio_rt` Matched-Algorithm Benchmarks

Reproducible parity-gated benchmarks for `lib/audio_rt` (Wave 2 Slice 5), providing `[LINUX]` development indicators and V8/JSC WebAssembly SIMD128 engine runs alongside the benchmark specification in [`docs/ALIEN-AUDIO-DSP-DESIGN.md`](../../docs/ALIEN-AUDIO-DSP-DESIGN.md) sections 10.1 through 10.6.

## Scope, Parity Gate, and Methodology Disclosures

- **Tier (`[LINUX]` indicators & engines):** Linux x86-64 native C11 (`clang` 23.1.3), direct `emit_x64` AVX2/FMA 256-bit YMM, and direct `wasm32` SIMD128 execution in V8 (`node` v24.19.0) and JavaScriptCore (`bun` 1.3.11) on an AMD EPYC-Genoa host (`fma`, `avx2`).
- **Parity gate (`0 ULP` + reference evaluator across all 512 frames):** before any timing loop runs, every workload executes 4 blocks of 128 frames (`512` frames total) and verifies **0-ULP bit-exact IEEE-754 identity** of both Alien and matched C++ outputs against golden `audio_rt.sched` reference outputs on every block (`ref_verified: true`, `ref_frames: 512`) and against each other. Every `init`, warmup, and timed Alien `_process` call checks `ADSP_OK == 0`.
- **Boundary-mismatched indicator disclosure:** this is a boundary-mismatched indicator comparison, not a quiet/pinned identical-boundary headline run. Specifically:
  - Native Alien arms (`cohort: matched_full_abi`) time the **full public `_process` ABI** (slab magic/init/layout-hash checks, lock-free event ring drain, planar I/O buffer copies, and W1's dual-instance crossfade history ring update).
  - Wasm32 Alien arms (`cohort: matched_full_abi`) time the **full public `_process` ABI** (slab/ring/segment loop and W1 crossfade history) over pre-populated linear-memory planar I/O buffers.
  - C++ comparator arms in `cpp_matched.cc` (`cohort: matched_dsp_bare`) time **bare DSP kernel functions** without slab validation, ring drain, planar copies, or crossfade history buffering. This asymmetry favors the C++ arms.
- **Compile flags (section 7.2):** Alien C11 kernels compile with the full freestanding release flags (`-std=c11 -O2 -ffreestanding -fno-builtin -fno-strict-aliasing -fno-unwind-tables -fno-asynchronous-unwind-tables -fno-stack-protector -fvisibility=hidden -ffp-contract=off -fno-fast-math -fno-math-errno -mfma -mavx2`) and are audited with `nm -u` for zero undefined symbols (`freestanding_nm_audit: true`; skipped with `[SKIP]` if `nm`/`llvm-nm` is absent). Matched C++ arms compile at `-O3 -ffp-contract=off -fno-fast-math -mfma -mavx2` (native) and `--target=wasm32 -msimd128 -O3 -ffp-contract=off -fno-fast-math -nostdlib` (Wasm32). A separate `-ffast-math` C++ cohort (`fast_math_dsp_bare`) is timed natively for context and is never compared for bit-exact parity.
- **Timing & host load:** interleaved rounds (`rounds = 7`) over batched calls (`batch_size = 64` for W1/W2/W6 with `14,976` calls/round and `2,000` warmup calls; `batch_size = 16` for W3 with `3,744` calls/round and `500` warmup calls). `batch_us_p99` and `batch_us_max` in `results.json` report percentiles over per-batch mean durations rather than single-callback spikes. The recorded run executed on a shared host (load average recorded in `results.json` `host_load`); treat Linux numbers as unpinned median/p99 indicators alongside the Apple Silicon `[MAC]` snapshot in `results_mac_a64.json`.
- **Landed vs. remaining hardware tiers:** Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` (including live iOS Simulator Mobile Safari verification of the 19-module `/audio/` DSP Studio v3) + JUCE 8.0.6 + Android NDK r27c/Oboe build certification live in [`results_mac_a64.json`](results_mac_a64.json) (below), and W4/W5/W7/W8/W9/W10a/W10b + WebRTC 1.3 voice-parity runs live in [`results_w45.json`](results_w45.json). Live `[BROWSER]` `AudioWorklet` verification lives in `tests/audio_rt/web_worklet_browser_test.mjs`; bare-metal quiet `[MAC]`/`[IOS]` device runs and live `[EMU]` Android API 29/35 emulator execution remain pending (live physical Android 16 `SM-S911U1` Snapdragon 8 Gen 2 `arm64-v8a` 20/20 0-ULP + hostile FPCR verification already passed in `results_mac_a64.json`).

## Workloads

- **W1 (`adsp_w1_biquad8`)**: stereo (`2 -> 2`), 128 frames; 8-band stereo biquad cascade (DF2T, FMA/unfused, dual-instance bank crossfade warm-up metadata).
- **W2 (`adsp_w2_svf16`)**: mono (`1 -> 1`), 128 frames; 16 parallel Cytomic SVFs grouped in 4x `f32x4` SIMD lanes.
- **W3 (`adsp_w3_synth64`)**: generator (`0 -> 2`), 128 frames; 64-voice polyphonic PolyBLEP saw + Cytomic SVF + ADSR synth in 16x `f32x4` groups.
- **W6 (`adsp_w6_comp_lim`)**: stereo (`2 -> 2`), 128 frames; stereo 16-frame lookahead dB compressor + 16-frame lookahead brickwall limiter.

## Latest `[LINUX]` Snapshot (`bench/audio_rt/results.json`)

Quantum budget at 48 kHz / 128 frames = `2,666.7 us` (`RTF = 2666.7 / us_median`).

### Native x86-64 (`clang` 23.1.3 & Direct `emit_x64` AVX2/FMA 256-bit YMM, `fused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI + W1 history): `1.13 us` median (`2,349.8x` RT; `1.97x` C++ scalar, `1.77x` `-ffast-math`)
  - Alien C11 (`-O2 -ffreestanding`, full ABI + W1 history): `2.20 us` (`1,214.2x` RT; beats strict C++ scalar; WIP vs `-ffast-math`)
  - C++ matched scalar (`-O3`, bare DSP): `2.24 us` (`1,191.2x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `2.01 us` (`1,327.1x` RT)
- **W2 (`svf16`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `1.30 us` median (`2,051.2x` RT; `1.27x` C++ SIMD, `1.26x` C++ scalar, `1.10x` `-ffast-math`)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `1.88 us` (`1,419.7x` RT; WIP vs bare C++)
  - C++ matched scalar (`-O3`, bare DSP): `1.63 us` (`1,633.1x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `1.65 us` (`1,614.2x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `1.43 us` (`1,864.3x` RT)
- **W3 (`synth64`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `19.19 us` median (`139.0x` RT; `1.74x` C++ SIMD, `1.51x` `-ffast-math`, `1.97x` C++ scalar)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `36.61 us` (`72.8x` RT; WIP vs bare C++)
  - C++ matched scalar (`-O3`, bare DSP): `37.86 us` (`70.4x` RT)
  - C++ matched SIMD (`-O3`, bare DSP): `33.33 us` (`80.0x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `29.03 us` (`91.9x` RT)
- **W6 (`comp_lim`)**
  - Alien direct x86-64 AVX2/FMA (zero Clang, full ABI): `4.53 us` median (`588.7x` RT; `1.16x` C++ scalar, `1.23x` Alien C11; `0.90x` vs `-ffast-math` `4.06 us`, WIP vs `-ffast-math`)
  - Alien C11 (`-O2 -ffreestanding`, full ABI): `5.58 us` (`478.0x` RT; WIP vs bare C++)
  - C++ matched scalar (`-O3`, bare DSP): `5.24 us` (`509.3x` RT)
  - C++ `-ffast-math` (separate cohort, bare DSP): `4.06 us` (`657.2x` RT)

### WebAssembly SIMD128 in V8 (`node` v24.19.0, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `12,486 B`): `2.56 us` median (`1,041.7x` RT; `1.88x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI + W1 history, `12,498 B`): `2.57 us` (`1,039.3x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `4.81 us` (`554.4x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,845 B`): `1.95 us` median (`1,365.6x` RT; `1.17x` faster than C++ SIMD128, `1.02x` C++ scalar)
  - Alien Wasm shared (full ABI, `4,857 B`): `1.94 us` (`1,374.8x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `2.00 us` (`1,332.5x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.29 us` (`1,165.4x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `10,248 B`): `47.42 us` median (`56.2x` RT; `1.02x` faster than C++ SIMD128, `1.14x` C++ scalar)
  - Alien Wasm shared (full ABI, `10,260 B`): `47.46 us` (`56.2x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `54.03 us` (`49.4x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `48.29 us` (`55.2x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `5,394 B`): `4.78 us` median (`557.9x` RT; `1.35x` faster than bare C++ Wasm)
  - Alien Wasm shared (full ABI, `5,406 B`): `4.77 us` (`559.2x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `6.45 us` (`413.1x` RT)

### WebAssembly SIMD128 in JavaScriptCore (`bun` 1.3.11, `unfused`, 0-ULP across 512 frames vs `audio_rt.sched` & C++)

- **W1 (`biquad8`)**
  - Alien Wasm unshared (full ABI + W1 history, `12,486 B`): `3.47 us` median (`768.3x` RT; `2.38x` faster than C++ Wasm)
  - Alien Wasm shared (full ABI + W1 history, `12,498 B`): `3.49 us` (`763.6x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `8.27 us` (`322.6x` RT)
- **W2 (`svf16`)**
  - Alien Wasm unshared (full ABI, `4,845 B`): `1.91 us` median (`1,394.4x` RT; `1.22x` faster than C++ SIMD128, `1.21x` C++ scalar)
  - Alien Wasm shared (full ABI, `4,857 B`): `1.92 us` (`1,392.0x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `2.31 us` (`1,155.6x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `2.33 us` (`1,145.5x` RT)
- **W3 (`synth64`)**
  - Alien Wasm unshared (full ABI, `10,248 B`): `51.14 us` median (`52.1x` RT; `1.02x` faster than C++ SIMD128, `1.44x` C++ scalar)
  - Alien Wasm shared (full ABI, `10,260 B`): `51.18 us` (`52.1x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `73.70 us` (`36.2x` RT)
  - C++ Wasm SIMD128 (`-O3`, bare DSP): `52.06 us` (`51.2x` RT)
- **W6 (`comp_lim`)**
  - Alien Wasm unshared (full ABI, `5,394 B`): `4.74 us` median (`562.2x` RT; `1.49x` faster than bare C++ Wasm)
  - Alien Wasm shared (full ABI, `5,406 B`): `5.05 us` (`528.2x` RT)
  - C++ Wasm scalar (`-O3`, bare DSP): `7.07 us` (`377.2x` RT)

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
- `fetch_rnnoise.aln` -- pinned SHA-256 fetcher for `xiph/rnnoise v0.1.1` (atomic private-stage verify, never committed).
- `bench_rnnoise.cc` -- parity and interleaved real-time benchmark comparing `W8b_neural_ns` (direct x86-64/AArch64/C11) against pinned `xiph/rnnoise v0.1.1`.
- `fetch_opus.aln` -- pinned SHA-256 fetcher for `libopus 1.5.2` and optional RFC 8251 vectors (never committed).
- `bench_opus_ref.c`, `bench_opus.aln`, `bench_opus_dsp.cc` -- pure-Alien RFC 6716 Opus codec (`opus_compare` quality + throughput) and audited ADSP IR SIMD hot-kernel benchmarks against pinned `libopus 1.5.2`.
- `gen_charts.aln` -- responsive mobile-friendly Light/Dark SVG generator (`docs/assets/bench/audio-rt-{mac,voice,phase3}-{light,dark}.svg`, 6 SVGs, supports `--check`).
- `run_bench.aln` -- CLI driver that emits Alien kernels, audits freestanding `.o` files with `nm -u`, generates `audio_rt.sched` golden refs, compiles comparators, runs native/V8/JSC suites, and writes `results.json`.
- `results.json` -- latest checked-in `[LINUX]` W1/W2/W3/W6 measurement snapshot.
- `results_mac_a64.json` -- Apple Silicon `[MAC]`/`[IOS]`/`[SIM]` + Android NDK r27c certification and direct NEON vs JUCE 8.0.6 snapshot.
- `results_w45.json` -- Wave 4/5 spectral, convolution, Freeverb, WebRTC VAD/NS/AGC2, W9 AEC, and W10a/W10b quality parity, `[LINUX]` C11 vs WebRTC 1.3, `[ENGINE]` V8 `wasm32`, and Mach-O/Wasm size snapshot.
