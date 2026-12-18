# Alien Real-Time Audio DSP (`audio_rt`) Guide

`audio_rt` is Alien's zero-allocation, zero-GC, formally certified real-time audio DSP compiler and runtime library. Audio graphs compile from pure Alien (`lib/audio_rt/`) into deterministic, bounded-work ADSP IR and emit freestanding native artifacts directly across five backends with zero runtime dependencies:

<p align="center">
  <img src="assets/alien-audio-dsp-showcase.gif" alt="AlienAudio Real-Time DSP Studio Showcase GIF" width="640"><br>
  <em><a href="https://alienlang.github.io/alien/audio/">Live AudioWorklet DSP Studio</a> showcase (19 audited direct <code>wasm32</code> SIMD128 AudioWorklet modules + 2 pure-Alien Web Worker Wasm utilities: 64-voice synth, 4-op FM synth, 2D wavetable synth, 16-grain granular engine, 4-pole ZDF ladder, 2x oversampled tape saturator, shimmer delay, 8-band EQ, 13.3 KB 1s dynamic convolver, 5.5 KB Freeverb, 17.5 KB 3D Binaural HRTF, 23.4 KB STFT Phase-Vocoder, 11.6 KB 3-band LR4 Multiband Comp, 29.7 KB Neural RNN-VAD, 98.9 KB gz Neural RNNoise Denoiser, W8 NS, Dual-Filter W9 AEC, Opus audition, and WAV/FLAC export; built via <code>examples/audio_rt/studio/publish_pages.aln</code>).</em>
</p>

- **Direct x86-64 AVX2/FMA (`audio_rt.emit_x64`)**: zero-clang freestanding ELF64 `EM_X86_64` relocatable objects with 12-register XMM/YMM linear-scan allocation (`audio_rt.x64_regalloc`), 8-wide YMM widening (including LUT-indexed synth loops), VEX SIB memory-operand folding, loop CSE / `KConst` hoisting, bulk YMM `WireIn` & ring readout, pure-AVX2/FMA denormal/NaN guarding, cached baseline-SSE2 CPUID/XGETBV dispatcher, and path-sensitive fail-closed decoded section 6.5/6.6 verification (`audio_rt.x64_audit`, `audio_rt.x64_audit_c11`), sweeping 4/4 core native median workloads vs strict bare C++ `-O3` (`W1_biquad8` `1.13` vs `2.24 us` scalar / `2.01 us` `-ffast-math`, `W2_svf16` `1.30` vs `1.63 us` scalar / `1.43 us` `-ffast-math`, `W3_synth64` `19.19` vs `33.33 us` SIMD / `29.03 us` `-ffast-math`, and `W6_comp_lim` `4.53` vs `5.24 us` scalar; `W6` vs `-ffast-math` `4.06 us` is WIP) and 6/6 audited Opus DSP kernels vs `libopus 1.5.2` AVX2 (`1.26x-6.29x`) with 0-ULP parity across core, voice, neural, and spatial kernels (plus Win64 COFF, CLAP v1.2, AUv3, WASAPI, and pure-Alien RFC 6716 Opus).
- **Direct AArch64 NEON (`audio_rt.emit_a64`)**: freestanding `arm64` Mach-O (macOS `minos 11.0+`, iOS 17+, iOS Simulator 17+) and 16KB-page ELF64 (Android API 29+) relocatable objects with structured linear-scan register allocation (`audio_rt.a64_regalloc`), pure-NEON denormal/NaN guarding, and fail-closed decoded section 6.5/6.6 verification (`audio_rt.a64_audit`).
- **Direct `wasm32` SIMD128 (`audio_rt.emit_wasm`)**: zero-import WebAssembly SIMD128 modules in both `shared` (`SharedArrayBuffer` atomics) and `unshared` (MessagePort single-grant) AudioWorklet variants with fail-closed decoded verification (`audio_rt.wasm_audit`).
- **Freestanding C11 (`audio_rt.emit_c11`)**: portable `-ffreestanding -fno-builtin` C11 fallback with `vector_size(16)` SIMD and zero libc calls (`nm -u` = 0 undefined symbols).
- **Exact Reference Oracle (`audio_rt.eval`, `audio_rt.sched`)**: pure Alien evaluator with correctly rounded IEEE-754 binary32/64 arithmetic and double-rounding-free `fma`, serving as the 0-ULP bit-exact oracle for every backend.

---

## Benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio-rt-mac-dark.svg">
  <img alt="Alien Audio DSP Apple M4 Pro Direct NEON vs JUCE 8.0.6" src="assets/bench/audio-rt-mac-light.svg" width="390">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio-rt-voice-dark.svg">
  <img alt="Alien Audio DSP Spectral and Voice Performance" src="assets/bench/audio-rt-voice-light.svg" width="390">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio-rt-phase3-dark.svg">
  <img alt="Alien Audio DSP Neural RNNoise and Opus SIMD Performance" src="assets/bench/audio-rt-phase3-light.svg" width="390">
</picture>

- **Live Apple M4 Pro `[MAC]` & Physical Android 16/17 highlights (`bench/audio_rt/results_mac_a64.json`, 48 kHz / 128 frames, 0-ULP vs reference; 5/5 direct NEON sweep vs JUCE 8.0.6 + 20/20 bit-exact 0-ULP FNV-1a parity across Apple M4 Pro, physical Samsung Galaxy S25 `SM-S931U1` Snapdragon 8 Elite Android 17, physical Samsung Galaxy S23 `SM-S911U1` Snapdragon 8 Gen 2 Android 16, and Linux x86-64)**:
  - `W1 biquad8`: `1.34 us` direct NEON (`1,985x` RT, `2.67x` faster than JUCE 8.0.6 `3.59 us`, beats bare C++ scalar `1.39 us` and ties `-ffast-math` `1.34 us`) and `1.28 us` freestanding C11 (`2,081x` RT, `2.81x` JUCE, beats both bare C++ scalar `1.41 us` and `-ffast-math` `1.36 us`).
  - `W2 svf16`: `0.89 us` direct NEON (`2,994x` RT, `2.32x` faster than JUCE 8.0.6 `2.06 us`, `1.65x` faster than C++ scalar `1.47 us`, beats Clang C11 `0.92 us`) and `0.92 us` freestanding C11 (`2,893x` RT).
  - `W5 Freeverb`: `1.41 us` direct NEON (`1,896x` RT, `1.56x` faster than JUCE 8.0.6 `2.19 us`, Mach-O `11,056 B`).
  - `W6 comp_lim`: `3.44 us` direct NEON (`776x` RT, `1.38x` faster than JUCE 8.0.6 `4.75 us`) and `3.20 us` freestanding C11 (`833x` RT, `1.48x` JUCE).
  - `W3 synth64`: `16.63 us` direct NEON (`160.4x` RT, beats BOTH bare `<arm_neon.h>` C++ SIMD `17.81 us` (`1.07x`) and JUCE 8.0.6 `17.38 us` (`1.05x`), `1.41x` faster than C++ scalar `23.38 us`, Mach-O `14,528 B`).
  - Extended direct NEON on M4 Pro (6/6 Opus DSP sweep over Apple Clang `-O3` C11): `opus_silk_resamp_8k` `0.44 vs 0.83 us` (`1.89x`), `opus_silk_resamp_16k` `0.56 vs 0.94 us` (`1.68x`), `opus_silk_resamp_12k` `0.67 vs 1.00 us` (`1.49x`), `opus_pitch_xcorr` `0.93 vs 1.26 us` (`1.35x`), `opus_celt_imdct_960` `1.71 vs 2.44 us` (`1.43x`), `opus_celt_mdct_960` `2.40 vs 3.05 us` (`1.27x`), `chorus` `1.94 us` (`1,376x` RT), `binaural_hrtf` `2.03 us` (`1,313x` RT), `shimmer_delay` `3.66 vs 4.06 us` (`1.11x`), `W9_aec_16k` `5.53 us` (`3.46 us` C11), `multiband_comp3` `11.56 us`, `zdf_ladder` `16.13 vs 17.41 us` (`1.08x`), `W7_rnn_vad_48k` `20.10 us` (`8.26 us` C11), `pitch_shift` `22.25 us`, `fm4_synth` `22.94 us` (`17.87 us` C11).
  - Physical Android 17 (`SM-S931U1`, Snapdragon 8 Elite, 16KB-page ELF64 PIE, 20/20 0-ULP matching M4 Pro & x86-64): direct NEON beats NDK Clang `-O3` C11 on 14/20 kernels including **6/6 Opus DSP (`1.45x-2.31x`: `silk_resamp_{8,12,16}k` `0.49/0.48/0.50 vs 1.09/1.11/1.14 us`, `celt_imdct_960` `1.68 vs 2.74 us`, `celt_mdct_960` `2.11 vs 3.19 us`, `pitch_xcorr` `0.80 vs 1.16 us`)**, `W1` `1.60 vs 1.76 us`, `W2` `1.07 vs 1.33 us`, `W3` `16.42 vs 30.93 us` (`1.88x`), `W5` `2.04 vs 2.69 us` (`1.32x`), `zdf_ladder` `12.12 vs 14.78 us` (`1.22x`), `fm4_synth` `18.91 vs 19.65 us` (`1.04x`), `granular` `3.55 vs 3.92 us` (`1.10x`), and `shimmer_delay` `2.52 vs 2.60 us`; plus physical Android 16 (`SM-S911U1`, Snapdragon 8 Gen 2, 20/20 0-ULP) where `W8b_neural_ns` C11 `44.24 us` beats upstream Xiph RNNoise `46.39 us`.
- **Linux x86-64 & Wasm32 SIMD128 highlights (`bench/audio_rt/results.json`, 48 kHz / 128 frames, 7-round medians, 0-ULP vs reference)**:
  - Direct Wasm32 SIMD128 sweeps 8/8 median comparisons across V8 (Node) and JSC (Bun) (unshared arms): `W1` `2.56 / 3.47 us` (`1.88x / 2.38x` faster than C++, `12,486 B`), `W2` `1.95 / 1.91 us` (`1.17x / 1.22x` vs SIMD128; `1.02x / 1.21x` vs scalar, `4,845 B`), `W3` `47.42 / 51.14 us` (`1.02x / 1.02x` vs SIMD128, `10,248 B`), and `W6` `4.78 / 4.74 us` (`1.35x / 1.49x` faster than bare C++ Wasm, `5,394 B`).
  - Native x86-64 (`0-ULP`, full ABI vs strict bare C++ `-O3`): zero-clang direct 256-bit YMM `alien_x64_avx2` sweeps all 4 core native median workloads (`W1` `1.13` vs `2.24` scalar / `2.01 us` `-ffast-math`, `W2` `1.30` vs `1.65` SIMD / `1.63` scalar / `1.43 us` `-ffast-math`, `W3` `19.19` vs `33.33` SIMD / `29.03 us` `-ffast-math`, and `W6` `4.53` vs `5.24 us` scalar / `5.58 us` C11; `W6` trails `-ffast-math` `4.06 us` at `0.90x`, WIP).
- **Spectral & Voice highlights (`bench/audio_rt/results_w45.json`, interleaved `[LINUX]` C11 vs WebRTC `1.3` `-O3` / `[ENGINE]` Node V8 `wasm32`)**:
  - `W7 VAD 16 / 48 kHz`: `0.98 us` vs WebRTC `0.99 us` (`1.01x` faster, `10,204x` RT) and `3.43 us` vs WebRTC `4.37 us` (`1.27x` faster, `2,916x` RT); `1.49 / 7.05 us` in `15.0 / 16.0 KB` direct `wasm32`.
  - `W8 NS 16 / 48 kHz`: `4.39 us` vs WebRTC `5.62 us` (`1.28x` faster, `2,278x` RT; `4.63 us` in `wasm32`, also faster than native WebRTC) and `8.74 us` vs WebRTC `12.91 us` (`1.48x` faster, `1,144x` RT; `17.92 us` in `51.3 KB` `wasm32`).
  - `W10b Voice 16 / 48 kHz`: `7.17 us` vs WebRTC `9.42 us` (`1.31x` faster, `1,395x` RT; `6.98 us` in `wasm32`) and `15.95 us` vs WebRTC `25.00 us` (`1.57x` faster, `627x` RT; `24.39 us` in `wasm32`, 128-frame LCM `4.27 us` mean / `18.27 us` p99).
  - `W4 1s Stereo Conv`: `37.54 us` Alien C11 (`71.0x` RT) and `34.47 us` in direct `wasm32` SIMD128 (`77.4x` RT); dynamic `KTable` variant runs at `37.22 / 34.33 us` in a `13.6 KB` `.wasm` (`59x` smaller) and `26.5 KB` arm64 Mach-O (`31x` smaller).
  - `W5 Stereo Freeverb`: `1.41 us` Apple M4 Pro direct NEON (`1,896x` RT, `1.56x` faster than JUCE 8.0.6 in `results_mac_a64.json`), `3.18 us` Linux C11 (`839x` RT), and `3.24 us` in `5.6 KB` direct `wasm32` (`823x` RT).
  - `W9 AEC 16 kHz`: `8.42 us` Alien C11 (`950.2x` RT), `8.38 us` Apple M4 Pro NEON (`955x` RT in `results_mac_a64.json`), and `14.14 us` in `35.2 KB` direct `wasm32` (`565.9x` RT), achieving `50.84 dB` far-end ERLE and `37.38 dB` double-talk SI-SDR.
  - `W9 AEC vs WebRTC 1.3 AEC3` (speech-like head-to-head, `bench/audio_rt/bench_aec3.cc`): `9.19 us` C11 (**8.58x** faster than WebRTC AEC3 `78.85 us/10ms`) and `12.09 us` direct x86-64 AVX2 (**6.66x** faster than `80.54 us/10ms`), achieving `54.36 dB` vs `29.51 dB` speech ERLE and `16.88 dB` vs `10.23 dB` speech double-talk SI-SDR.
  - `W7_rnn_vad` & self-contained `W10b_full` vs WebRTC 1.3 APM (`tests/audio_rt/rnn_vad_parity_test.aln`, `124`-file SHA-256 verified closure): `W7_rnn_vad` `11.26-12.14 us` vs WebRTC `29.29-31.29 us` (**2.58x-2.61x** faster, `F1 = 1.00000` across `16/24/32/48 kHz`, `40.7-46.9 us` Wasm32, `29.7 KB` `.wasm`); `W10b_full` `19.71 / 27.21 / 28.31 us` vs WebRTC `AudioProcessing` `44.92 / 56.38 / 54.01 us` (**1.91x-2.28x** faster across `16/32/48 kHz`, `99.47%-100.00%` agreement, `57.4-86.0 dB` SNR, includes `+10 ms` `SKBlock` framing latency vs APM).
  - `W8b_neural_ns` vs pinned `xiph/rnnoise v0.1.1` (48 kHz / 480 frames = 10,000 us budget, `83.10 dB` fused / `85.37 dB` unfused parity SNR, VAD `F1 = 1.00000`, `100.1 KB` gz `.wasm`): `53.64 us` direct x86-64 AVX2/FMA (**2.96x** faster than `158.81 us` C), `42.30 us` Linux C11 (**3.75x**), `65.31 us` Node V8 Wasm32 SIMD128 (**2.43x** faster than native C), `76.05 us` Bun JSC Wasm32 (**2.09x**), `47.00 us` Apple M4 Pro direct NEON (**1.70x** faster than `80.00 us` C), `29.00 us` Apple M4 Pro C11 (**2.76x**), and `44.24 us` physical Android 16 `SM-S911U1` C11 (**1.05x** vs `46.39 us` C).
  - Modular Synth & FX Suite (128 frames @ 48 kHz = 2,667 us budget, direct NEON M4 Pro / direct NEON Android 17 S25 / direct x86-64 AVX2 vs Clang `-O3 -march=native` C11): `shimmer_delay` `3.66 / 2.52 / 3.94 us` (x64 `1.52x` vs Clang `5.97 us`), `granular` `4.24 / 3.55 / 6.47 us` (x64 beats Clang `6.55 us`), `tape_sat` `4.65 / 4.05 / 6.27 us` (x64 `1.07x` vs Clang `6.72 us`), `wt_synth` `7.44 / 6.12 / 7.66 us` (vs `7.18 us` Clang), `zdf_ladder` `16.13 / 12.12 / 12.41 us` (x64 `1.14x` vs Clang `14.13 us`; M4 Pro `1.08x`; S25 `1.22x`), `fm4_synth` `22.94 / 18.91 / 23.89 us` (x64 8-wide YMM matches Clang AVX-512 `23.79 us`; S25 beats NDK Clang `19.65 us`).

---

## Architecture and Safety Guarantees

- **Zero heap allocation, zero locks, zero syscalls on the audio thread**: every kernel operates on a single caller-provided, 128-byte aligned, prefaulted slab (`slab_bytes`, `slab_align`). Verified under Linux `LD_PRELOAD` RT interposer (`ext/audio_rt/linux/adsp_rt_interpose.c`), Valgrind memcheck, trap-mode UBSan, ASan+UBSan, and TSan.
- **Static bounds, alignment, recurrence guards, and work ceilings**: `audio_rt.bounds`, `audio_rt.check`, `audio_rt.guards`, and `audio_rt.work` prove every memory access in bounds, every cyclic float state guarded and denormal-flushed, and every callback strictly bounded by `W_max` IR ops.
- **Lean 4 formal verification (`make verify-audio-rt`)**: 248 verified Lean 4 theorems (0 `sorry`, 0 `sorryAx`) across `bench/verify/audio_rt/AdspCertificates.lean` (151 shared-model + per-kernel `layout_ok`/`access_in_bounds`/`work_bound` certificates), `bench/verify/audio_rt/AdspHelpers.lean` (16 mechanically extracted `audio_rt.voice_alloc` proofs), `bench/verify/audio_rt/AdspWave345.lean` (27 frozen-contract transition-system and bounds proofs covering AArch64 register allocation, SIMD FFT/convolution/3-band DCT, Freeverb, u32-wrapping SPSC FIFO, full-duplex callback conservation + bounded xrun drain, and W9 AEC state bounds), `bench/verify/audio_rt/AdspPhase2.lean` (23 proofs covering whole-step `SFor` interchange and disjoint `KState` indexing, x86-64 AVX2/FMA register allocator / `MXCSR = 0x1F80` / ISA-probe bounds, RNN-VAD 480-pt FFT / LUT / Dense-GRU / cepstral-ring bounds, and binaural HRTF / STFT Phase-Vocoder / 3-band LR4 multiband latency invariants), and `bench/verify/audio_rt/AdspPhase3.lean` (31 frozen-contract Init-only proofs covering `int8` `KConst` packing/unpacking, RNNoise/Opus `eBands`/Kaiser FIR correspondence, Win64 COFF prologue invariants, 4-phase AVX2/NEON xcorr bounds, A64 Mach-O `LC_BUILD_VERSION` minos encoding, and dual-slot hot-swap crossfade conservation).
- **Decoded object auditors**: every emitted x86-64 ELF64, AArch64 ELF64/Mach-O, and `wasm32` binary is decoded and checked fail-closed against a closed opcode allowlist, ABI frame/register invariants (`MXCSR = 0x1F80` + `vzeroupper` + zero red-zone on x86-64; `x18` untouched + `x29` frame records intact on AArch64), and slab/relocation bounds before bytes are returned.

## Built-In Node and Workload Catalog

- **Core (`lib/audio_rt/graph.aln`, `lower.aln`, `kernels_w1.aln`)**: gain, mix, pan, DC blocker, one-pole smoother, TDF-II biquad with dual-instance crossfade bank updates (`W1`), topology-preserving state-variable filter (`W2`), integer and fractional delay lines with graph-level delayed feedback cycles.
- **Synthesis, Modular FX & MIDI 2.0 / MPE (`nodes_synth.aln`, `nodes_synth_p3.aln`, `nodes_fx_p3.aln`, `midi_ump.aln`, `nodes_dyn.aln`, `voice_alloc.aln`, `kernels_w2.aln`)**:
  - Core synths & dynamics: PolyBLEP saw/square, triangle, polynomial sine, xorshift32 noise, 4-stage ADSR, Padé tanh waveshaper, 64-voice SIMD128 polyphonic synth (`W3`), lookahead dB-domain compressor + brickwall peak limiter (`W6`), and binary64 peak/RMS meter.
  - Certified modular synth and analog/granular FX suite (all 0-ULP verified across C11, direct x86-64 AVX2/FMA, direct AArch64 NEON, and Node/Bun Wasm32 SIMD128): 16-voice 4-operator FM synthesizer (`fm4_synth`, `10.9 KB` `.wasm`), 16-voice 2D morphing wavetable synthesizer (`wt_synth`, `5.8 KB` `.wasm`), 16-grain stereo Hann granular engine (`granular`, `6.6 KB` `.wasm`), 4-pole zero-delay-feedback resonant ladder filter (`zdf_ladder`, `7.0 KB` `.wasm`), 2x oversampled 31-tap Kaiser FIR (`-68.12 dB` stopband) analog tape saturator (`tape_sat`, `6.5 KB` `.wasm`), and stereo pitch-shifted shimmer delay (`shimmer_delay`, `6.8 KB` `.wasm`).
  - Pure-Alien MIDI 1.0 byte-stream parser, MIDI 2.0 UMP MT `0x2`/`0x4` decoder, and MPE per-note voice allocator (`lib/audio_rt/midi_ump.aln`), paired with dual-slot raised-cosine AudioWorklet hot-swap (`ext/audio_rt/web/adsp_processor.mjs`).
- **Neural Speech Enhancer & Pure-Alien RFC 6716 Opus Codec (`nodes_rnnoise*.aln`, `opus*.aln`)**:
  - **Real-Time Neural Speech Enhancer (`w8b_neural_ns`, `w10c_neural_voice`)**: zero-allocation 48 kHz RNNoise-architecture 42-feature 960-pt FFT + 3-layer packed-`int8` GRU neural denoiser (`124.3 KB` raw / `100.1 KB` gz `.wasm`), verified against pinned upstream `xiph/rnnoise v0.1.1` (`83.10 dB` fused / `85.37 dB` unfused parity SNR, VAD `F1 = 1.00000`, `0.0001 dB` SDR delta), outperforming upstream C `xiph/rnnoise` across Linux x86-64, Wasm32, Apple M4 Pro, and Android C11 via 256-bit YMM and NEON GEMV emitters (`emit_x64_gemv.aln`, `emit_a64_gemv.aln`): `53.64 us` direct x86-64 AVX2/FMA (`2.96x` faster than `158.81 us` C), `42.30 us` Linux C11 (`3.75x`), `65.31 us` Node V8 Wasm32 SIMD128 (`2.43x` faster in browser Wasm than native C), `47.00 us` Apple M4 Pro direct AArch64 NEON (`1.70x` faster than `80.00 us` C), `29.00 us` Apple M4 Pro C11 (`2.76x`), and `44.24 us` physical Android 16 (`SM-S911U1`, Snapdragon 8 Gen 2) C11 (`1.05x` faster than `46.39 us` C).
  - **Pure-Alien RFC 6716 Opus Codec & RFC 7845 Ogg Opus (`lib/audio_rt/opus*.aln`)**: complete pure-Alien CELT, SILK, Hybrid, and Ogg Opus encoder/decoder (`EcDecFast`/`EcEncFast`, closed-form CWRS, unified `!i64-vec` SILK) plus 12 audited ADSP IR SIMD DSP kernels (`opus_dsp_kernels.aln`). Verified against pinned `libopus 1.5.2`: 10,000/10,000 byte-exact range-coder round-trips (`0` mismatches), **12/12 official RFC 8251 conformance vectors PASS**, **4/4 DEC profiles at `100.0%` `opus_compare`** (`celt64m` `143.7 us`, `celt128s` `301.8 us`, `silk16m` `152.1 us` with `0.000000` error, `hyb48m` `150.4 us`), bidirectional ENC (`celt64m` `98.5 us` / `54.5%`, `celt128s` `217.5 us` / `11.4%`, `hyb48m` `558.5 us` / `49.1%`, `silk16m` `593.0 us` / weighted error `2.85` beating `libopus 1.5.2`'s `3.08`), 20,000-packet Ogg+Opus differential security fuzzer (`0` non-finite / crash), and **6/6 audited Opus DSP kernels beating BOTH `libopus 1.5.2` AVX2 and Clang `-O3` C11 across direct x86-64 AVX2, Apple M4 Pro direct NEON, and physical Android 17 direct NEON** (x86-64: `celt_imdct_960` `2.61 vs 3.69 us` `1.41x`, `celt_mdct_960` `3.11 vs 3.91 us` `1.26x`, `pitch_xcorr` `1.22 vs 1.98 us` `1.62x`, `silk_resamp_{8,12,16}k` `0.58/0.59/0.65 vs 3.45/3.71/3.99 us` `5.95x-6.29x`; M4 Pro direct NEON vs Apple Clang `-O3`: `1.27x-1.89x`; Galaxy S25 Android 17 direct NEON vs NDK Clang `-O3`: `1.45x-2.31x`).
- **Spectral and Reverb (`nodes_fft.aln`, `nodes_spectral.aln`, `nodes_reverb.aln`, `kernels_w4.aln`)**:
  - Mixed-radix SIMD128 FFT/IFFT for all power-of-two lengths `64..4096` (radix-4 stages plus at most one radix-2 stage, precomputed `KConst` twiddles and permutations, verified against `lib/fft.aln` in `f64`).
  - 50% overlap-add periodic sqrt-Hann STFT (`< 1e-5` COLA reconstruction error).
  - `W4`: 1.0 s stereo uniformly partitioned convolution reverb (`48 kHz`, `375 x 128`-frame partitions, `latency_frames = 128`, 2-in-1 stereo 256-pt FFT/IFFT, transposed `[j][slot]` FDL with 4 live `TF32x4` register accumulators, `< 2e-5` error vs `lib/dsp_spectral.aln`), available both with static baked IR (`w4-conv-reverb`) and runtime `KTable` IR upload (`w4-conv-reverb-dynamic`, `13.6 KB` `.wasm`, `26.5 KB` arm64 Mach-O).
  - Streaming log-mel filterbank (`512`-pt FFT, arbitrary `hop >= n_mels` including 10 ms `hop = 160` @ 16 kHz, `< 1e-6` active-band parity vs `lib/dsp_spectral.aln`).
  - `W5`: Stereo Freeverb algorithmic reverb (16 damped combs + 4 stereo SIMD allpass stages, matching JUCE `Reverb` tuning at both `44.1 kHz` and `48 kHz`, `1.41 us` direct NEON on Apple M4 Pro, `1.56x` faster than JUCE 8.0.6 `2.19 us`) and `W10a` music chain (64-voice synth + SVF -> Freeverb -> lookahead limiter).
- **Spatial & Studio Effects (`hrtf_synth.aln`, `nodes_spatial.aln`, `nodes_studio.aln`, `lib/game/sfx_spatial.aln`)**:
  - **3D Binaural HRTF Spatializer (`binaural-hrtf-program`, `18.0 KB` `.wasm`, `35.4 KB` Mach-O)**: procedural Woodworth-Schlosberg ITD + Brown-Duda ILD + elevation pinna HRIR synthesizer, unity-DC-gain impulse-response resampler, validated custom HRIR loader (`<= 16.0` peak, `<= 64.0` L1), `M * P * 528` runtime `KTable` atlas, and clickless dual-direction block crossfade (`< 2e-5` rel L2 vs `f64` reference, `2.03 us` direct NEON on M4 Pro, 0-ULP C11/x86-64/AArch64/Wasm32).
  - **Zero-Phase Peak-Locked STFT Phase-Vocoder (`pitch-shift-program`, `35.0 KB` `.wasm`, `61.0 KB` Mach-O)**: `N = 1024`, `hop = 256`, 2-in-1 stereo FFT/IFFT, `fftshift` zero-phase framing, channel-independent common complex rotation preserving exact 0-ULP `L + R == 0` anti-phase, deterministic lower-bin ROI tie-breaking, and 4-hop reversible latency-aligned dry-delay unity handoff (`0.00e+00` unity error, `<= 0.003%` pitch error, `> 85 dB` purity across `{0.5, 0.75, 1.5, 2.0}`).
  - **Modulated Studio Effects & 3-Band LR4 Multiband Compressor (`nodes_studio.aln`)**: stereo quadrature-LFO chorus (`5.1 KB` `.wasm`, `1.94 us` M4 Pro NEON), flanger (`5.1 KB` `.wasm`), and phase-aligned `Split1(250 Hz) -> Split2(2500 Hz) + AP2(2500 Hz)` 3-band Linkwitz-Riley multiband compressor + brickwall limiter (`12.9 KB` `.wasm`, `0.0002 dB` flat bypassed response across `100 Hz-8 kHz`, equal `32`-frame latency).
- **Voice Processing & Certified Neural Voice DSP (`nodes_vad*.aln`, `nodes_rnn_vad*.aln`, `nodes_ns*.aln`, `nodes_agc.aln`, `nodes_aec.aln`, `kernels_w5.aln`)**:
  - `W7` WebRTC VAD port (`lib/audio_rt/nodes_vad.aln`, `nodes_vad_resamp.aln`): 100.00% bit-exact frame-decision agreement across 6,400 frames (all 4 rates `8/16/32/48 kHz` x all 4 modes `0..3`) against upstream `webrtc-audio-processing 1.3`.
  - **Certified Zero-Alloc Neural RNN-VAD (`w7-rnn-vad-program`, `29.7 KB` `.wasm`, `73.8 KB` Mach-O) & Self-Contained `W10b_full` (`w10b-full-program`)**: 480-pt mixed-radix real FFT (`2 * 4 * 4 * 3 * 5`), pre-blended SIMD128 32-tap Blackman `SincResampler`, 42-feature `FeaturesExtractor`, and 4-wide SIMD128 `42->24->24->1` Dense/GRU/Dense network (`max_abs_err = 2.98e-7`, `79/79` pitch match, `F1 = 1.00000` across `16/24/32/48 kHz`, `2.58x-2.61x` faster than WebRTC 1.3 `VadLevelAnalyzer` at `11.26-12.14 us` C11, `19.07 us` direct NEON / `7.44 us` C11 on M4 Pro, `26.37 us` direct NEON / `12.25 us` C11 on physical Android 16 `SM-S911U1`; full `HPF -> W8 NS -> RNN-VAD -> AGC2` `W10b_full` achieves `99.47%-100.00%` agreement, `57.4-86.0 dB` SNR, `1.91x-2.28x` faster than upstream WebRTC 1.3 `AudioProcessing`, verified against a 124-file SHA-256 source closure and 0-ULP across direct x86-64 AVX2/FMA, AArch64 NEON, and Wasm32).
  - `W8` WebRTC NoiseSuppressor + 32 kHz 2-band QMF & 48 kHz 3-band polyphase DCT filter bank (`nodes_ns*.aln`): `88.10-119.03 dB` difference SNR across all 12 rate/level configs (`16/32/48 kHz` x `6/12/18/21 dB`, threshold `>= 60 dB`).
  - WebRTC AGC2 components (`nodes_agc.aln`): `NoiseLevelEstimator`, `AdaptiveModeLevelEstimator`, `SaturationProtector`, `AdaptiveDigitalGainApplier`, and `Limiter`, achieving `105.10-106.94 dB` difference SNR across `16/32/48 kHz` (threshold `>= 60 dB`).
  - `W9` Full-duplex Dual-Filter (Shadow + Main) PFDAF Acoustic Echo Canceller (`nodes_aec.aln`): 12-partition overlap-save NLMS with zero extra prediction/error FFTs (main in Real, shadow in Imag of the 2-in-1 stereo FFT/IFFT; at most one filter projects per block), rotating causal tail projection, Benesty NCC + dual-filter shadow-to-main transfer for instant echo-path-change recovery without double-talk divergence, capture-validity freeze, and unity-bypass Wiener residual echo suppressor (`50.84 dB` far-end ERLE, `37.38 dB` double-talk SI-SDR, `36.40 dB` 1x / `50.71 dB` partial `rho=0.8` / `16.91 dB` noisy `rho=0.8` / `43.65 dB` `+10 dB` shifted echo-path recovery).
  - `W10b` Voice Component Chain (`kernels_w5.aln`): 10 ms `VAD + NS + AGC2` at 16, 32, and 48 kHz.
  - Upstream BSD-3-Clause licenses and WebRTC PATENTS grant are retained verbatim in [`lib/audio_rt/THIRD_PARTY_NOTICES.md`](../lib/audio_rt/THIRD_PARTY_NOTICES.md).

## Emitting Certified Kernel Bundles

Use [`examples/audio_rt/emit_kernel.aln`](../examples/audio_rt/emit_kernel.aln) to emit audited release artifacts with SHA-256 manifests and standalone `.cert.lean` files:

```bash
# Direct x86-64 AVX2/FMA ELF64 bundle (zero Clang, audited .o + .h + manifest + Lean cert)
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln --kernel binaural_hrtf --target x64 --out /tmp/out_x64

# Direct AArch64 NEON bundle (Android ELF64 + macOS/iOS/iOS-Sim Mach-O + manifest)
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln --kernel w1_biquad8 --target a64 --out /tmp/out_a64

# Direct wasm32 SIMD128 AudioWorklet bundle (shared + unshared .wasm + manifest)
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln --kernel w3_synth64 --target wasm --out /tmp/out_wasm

# Freestanding C11 bundle (.c + .h + manifest + Lean certificate)
build/alien-run --lib-dir lib examples/audio_rt/emit_kernel.aln --kernel w6_comp_lim --target c11 --out /tmp/out_c11
```

## Host Integration and Full-Duplex Shims

- **Lock-free callback gate & SPSC FIFOs (`ext/audio_rt/native/adsp_gate.{h,c}`, `adsp_fifo.{h,c}`)**: single-word atomic `B | C | GAP` gate guaranteeing zero slab access after close-and-wait, single-producer pause/resume handshake, and cache-line-padded SPSC audio FIFOs (`C11` & `C++17`).
- **CoreAudio (`ext/audio_rt/apple/adsp_coreaudio*.{h,c}`)**: HAL / RemoteIO render shim and full-duplex capture+render engine (`adsp_coreaudio_duplex.{h,c}`) pulling element 1 capture on the render clock, checking `mSampleTime` continuity, and driving the capture-validity bus into `W9`.
- **Android AAudio & Oboe (`ext/audio_rt/android/adsp_aaudio*.{h,c}`, `adsp_oboe_host.hpp`)**: split `open_stream`/`start_stream` API-29 lifecycle manager, Oboe `AudioStreamDataCallback` + `AudioStreamErrorCallback` comparator adapter, and full-duplex paired input/output restart unit (`adsp_aaudio_duplex.{h,c}`) with drift-controlled capture FIFO, bounded xrun drain, and exact frame-accounting conservation.
- **Plugin Formats, Win64 COFF & Cross-Pillar Bridges (`x64_obj_coff*.aln`, `x64_audit_coff.aln`, `ext/audio_rt/{clap,apple,windows}`, `os_media_bridge.aln`, `lib/browser/web_audio_dsp.aln`)**:
  - Direct zero-clang Win64 ABI & COFF `.obj` emitter with `.pdata`/`.xdata` unwind generation, independent COFF decoder, software unwind walker, and fail-closed auditor (`audit-x64-coff`, CLI `--target coff`).
  - Real-time plugin and Windows shims: CLAP v1.2 adapter (`ext/audio_rt/clap/adsp_clap_adapter.{h,c}`), Apple AUv3 adapter (`ext/audio_rt/apple/adsp_auv3.{h,m}` + symbol-audited pure-C `adsp_auv3_render_c.c`, verified live on macOS 26.6 / Xcode 27.1 SDK with `-Werror` and zero ObjC/ARC/Swift/heap/lock symbols on the audio thread), and Windows WASAPI exclusive/shared shim (`ext/audio_rt/windows/adsp_wasapi.{h,c}`).
  - Strictly opt-in zero-core-bloat bridges for AlienOS (`ext/audio_rt/native/adsp_os_media_gate.{h,c}` + `lib/audio_rt/os_media_bridge.aln` with Boehm-fenced C11 seqlock and revocation-safe 4-slot SPSC ring), AlienBrowser (`lib/browser/web_audio_dsp.aln` lowering `AudioContext` subgraphs into audited Wasm32 modules), and AlienGames (`examples/games/spatial_audio_demo.aln`).
- **Web AudioWorklet (`ext/audio_rt/web/`)**: COOP/COEP `SharedArrayBuffer` and MessagePort single-grant processors (`adsp_processor.mjs`) with zero-GC dual-slot latency-compensated raised-cosine hot-swap and shared-mode SAB event mirroring, main-thread retirement controller, and `[2^23, 2^24)` generation-tagged `CaptureController` (`adsp_main.mjs`) verified with zero GC collections over `10^6` quanta under `node --trace-gc` AND live real-browser Apple WebKit (`WKWebView` AudioWorklet + hot-swap + Web Worker Opus/WAV/FLAC E2E + iOS 26.2 Simulator Mobile Safari).

---

## Running Tests and Verification

```bash
# Pure dependency-light audio_rt suites (28 suites, --strict-types --caps none -O2)
build/alien-run --lib-dir lib tests/run_pkg_test.aln audio_rt

# Full audio_rt runner (56 pure + effectful oracle/parity/duplex/fuzz/studio suites + 248-theorem Lean 4 gate; pass --fast to skip long parity runs)
make test-audio-rt

# Lean 4 certificate and helper proof gate only (fails closed without lean)
make verify-audio-rt

# Regenerate or check freshness of audio_rt Light/Dark SVG charts
build/alien-run --lib-dir lib bench/audio_rt/gen_charts.aln --check
```

See [`docs/ALIEN-AUDIO-DSP-DESIGN.md`](ALIEN-AUDIO-DSP-DESIGN.md) for the complete architecture specification and [`bench/audio_rt/README.md`](../bench/audio_rt/README.md) for benchmark methodology, tier definitions, and comparator reproduction commands.
