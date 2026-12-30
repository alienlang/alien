# Alien Real-Time Audio DSP (`audio_rt`) Guide

`audio_rt` is Alien's zero-allocation, zero-GC, formally certified real-time audio DSP compiler and runtime library. Audio graphs compile from pure Alien ([`lib/audio_rt/`](../lib/audio_rt/)) into deterministic, bounded-work ADSP IR and emit freestanding native artifacts directly across five backends with zero runtime dependencies:

<p align="center">
  <img src="assets/showcases/alien-audio-dsp-showcase.gif" alt="AlienAudio Real-Time DSP Studio Showcase GIF" width="640"><br>
  <em><a href="https://alienlang.github.io/alien/audio/">Live AudioWorklet DSP Studio</a> showcase (19 audited direct <code>wasm32</code> SIMD128 AudioWorklet modules + 2 pure-Alien Web Worker Wasm utilities: 64-voice synth, 4-op FM synth, 2D wavetable synth, 16-grain granular engine, 4-pole ZDF ladder, 2x oversampled tape saturator, shimmer delay, 8-band EQ, 13.3 KB 1s dynamic convolver, 5.5 KB Freeverb, 17.5 KB 3D Binaural HRTF, 23.4 KB STFT Phase-Vocoder, 11.6 KB 3-band LR4 Multiband Comp, 29.7 KB Neural RNN-VAD, 98.9 KB gz Neural RNNoise Denoiser, W8 NS, Dual-Filter W9 AEC, Opus audition, and WAV/FLAC export; built via <code>examples/audio_rt/studio/publish_pages.aln</code>).</em>
</p>

- **Direct x86-64 AVX2/FMA ([`audio_rt.emit_x64`](../lib/audio_rt/emit_mods/emit_x64.aln))**: zero-clang freestanding
  ELF64 `EM_X86_64` relocatable objects with 12-register XMM/YMM linear-scan allocation
  ([`audio_rt.x64_regalloc`](../lib/audio_rt/x64_mods/x64_regalloc.aln)), 8-wide YMM widening (including LUT-indexed
  synth loops), VEX SIB memory-operand folding, loop CSE / `KConst` hoisting, bulk YMM `WireIn` & ring
  readout, pure-AVX2/FMA denormal/NaN guarding, cached baseline-SSE2 CPUID/XGETBV dispatcher, and
  path-sensitive fail-closed decoded section 6.5/6.6 verification
  ([`audio_rt.x64_audit`](../lib/audio_rt/x64_mods/x64_audit.aln),
  [`audio_rt.x64_audit_c11`](../lib/audio_rt/x64_mods/x64_audit_c11.aln)), sweeping 4/4 core native median workloads
  vs strict bare C++ `-O3` (`W1_biquad8` `1.13` vs `2.24 us` scalar / `2.01 us` `-ffast-math`, `W2_svf16`
  `1.30` vs `1.63 us` scalar / `1.43 us` `-ffast-math`, `W3_synth64` `19.19` vs `33.33 us` SIMD / `29.03 us`
  `-ffast-math`, and `W6_comp_lim` `4.53` vs `5.24 us` scalar; `W6` vs `-ffast-math` `4.06 us` is WIP) and
  6/6 audited Opus DSP kernels vs `libopus 1.5.2` AVX2 (`1.26x-6.29x`) with 0-ULP parity across core, voice,
  neural, and spatial kernels (plus Win64 COFF, CLAP v1.2, AUv3, WASAPI, and pure-Alien RFC 6716 Opus).
- **Direct AArch64 NEON ([`audio_rt.emit_a64`](../lib/audio_rt/emit_mods/emit_a64.aln))**: freestanding `arm64` Mach-O (macOS `minos 11.0+`, iOS 17+, iOS Simulator 17+) and 16KB-page ELF64 (Android API 29+) relocatable objects with structured linear-scan register allocation ([`audio_rt.a64_regalloc`](../lib/audio_rt/a64_mods/a64_regalloc.aln)), pure-NEON denormal/NaN guarding, and fail-closed decoded section 6.5/6.6 verification ([`audio_rt.a64_audit`](../lib/audio_rt/a64_mods/a64_audit.aln)).
- **Direct `wasm32` SIMD128 ([`audio_rt.emit_wasm`](../lib/audio_rt/emit_mods/emit_wasm.aln))**: zero-import WebAssembly SIMD128 modules in both `shared` (`SharedArrayBuffer` atomics) and `unshared` (MessagePort single-grant) AudioWorklet variants with fail-closed decoded verification ([`audio_rt.wasm_audit`](../lib/audio_rt/wasm_audit.aln)).
- **Freestanding C11 ([`audio_rt.emit_c11`](../lib/audio_rt/emit_mods/emit_c11.aln))**: portable `-ffreestanding -fno-builtin` C11 fallback with `vector_size(16)` SIMD and zero libc calls (`nm -u` = 0 undefined symbols).
- **Exact Reference Oracle ([`audio_rt.eval`](../lib/audio_rt/eval.aln), [`audio_rt.sched`](../lib/audio_rt/sched.aln))**: pure Alien evaluator with correctly rounded IEEE-754 binary32/64 arithmetic and double-rounding-free `fma`, serving as the 0-ULP bit-exact oracle for every backend.

---

## Benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio/audio-rt-mac-dark.svg">
  <img alt="Alien Audio DSP Apple M4 Pro Direct NEON vs JUCE 8.0.6" src="assets/bench/audio/audio-rt-mac-light.svg" width="390">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio/audio-rt-voice-dark.svg">
  <img alt="Alien Audio DSP Spectral and Voice Performance" src="assets/bench/audio/audio-rt-voice-light.svg" width="390">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio/audio-rt-phase3-dark.svg">
  <img alt="Alien Audio DSP Neural RNNoise and Opus SIMD Performance" src="assets/bench/audio/audio-rt-phase3-light.svg" width="390">
</picture>

- **Live Apple M4 Pro `[MAC]` & Physical Android 16/17 highlights ([`bench/audio_rt/results_mac_a64.json`](../bench/audio_rt/results_mac_a64.json), 48 kHz / 128 frames, 0-ULP vs reference; 5/5 direct NEON sweep vs JUCE 8.0.6 + 20/20 bit-exact 0-ULP FNV-1a parity across Apple M4 Pro, physical Samsung Galaxy S25 `SM-S931U1` Snapdragon 8 Elite Android 17, physical Samsung Galaxy S23 `SM-S911U1` Snapdragon 8 Gen 2 Android 16, and Linux x86-64)**:
  - `W1 biquad8`: `1.34 us` direct NEON (`1,985x` RT, `2.67x` faster than JUCE 8.0.6 `3.59 us`, beats bare C++ scalar `1.39 us` and ties `-ffast-math` `1.34 us`) and `1.28 us` freestanding C11 (`2,081x` RT, `2.81x` JUCE, beats both bare C++ scalar `1.41 us` and `-ffast-math` `1.36 us`).
  - `W2 svf16`: `0.89 us` direct NEON (`2,994x` RT, `2.32x` faster than JUCE 8.0.6 `2.06 us`, `1.65x` faster than C++ scalar `1.47 us`, beats Clang C11 `0.92 us`) and `0.92 us` freestanding C11 (`2,893x` RT).
  - `W5 Freeverb`: `1.41 us` direct NEON (`1,896x` RT, `1.56x` faster than JUCE 8.0.6 `2.19 us`, Mach-O `11,056 B`).
  - `W6 comp_lim`: `3.44 us` direct NEON (`776x` RT, `1.38x` faster than JUCE 8.0.6 `4.75 us`) and `3.20 us` freestanding C11 (`833x` RT, `1.48x` JUCE).
  - `W3 synth64`: `16.63 us` direct NEON (`160.4x` RT, beats BOTH bare `<arm_neon.h>` C++ SIMD `17.81 us` (`1.07x`) and JUCE 8.0.6 `17.38 us` (`1.05x`), `1.41x` faster than C++ scalar `23.38 us`, Mach-O `14,528 B`).
  - Extended direct NEON on M4 Pro (6/6 Opus DSP sweep over Apple Clang `-O3` C11): `opus_silk_resamp_8k`
    `0.44 vs 0.83 us` (`1.89x`), `opus_silk_resamp_16k` `0.56 vs 0.94 us` (`1.68x`), `opus_silk_resamp_12k`
    `0.67 vs 1.00 us` (`1.49x`), `opus_pitch_xcorr` `0.93 vs 1.26 us` (`1.35x`), `opus_celt_imdct_960`
    `1.71 vs 2.44 us` (`1.43x`), `opus_celt_mdct_960` `2.40 vs 3.05 us` (`1.27x`), `chorus` `1.94 us`
    (`1,376x` RT), `binaural_hrtf` `2.03 us` (`1,313x` RT), `shimmer_delay` `3.66 vs 4.06 us` (`1.11x`),
    `W9_aec_16k` `5.53 us` (`3.46 us` C11), `multiband_comp3` `11.56 us`, `zdf_ladder` `16.13 vs 17.41 us`
    (`1.08x`), `W7_rnn_vad_48k` `20.10 us` (`8.26 us` C11), `pitch_shift` `22.25 us`, `fm4_synth` `22.94 us`
    (`17.87 us` C11).
  - Physical Android 17 (`SM-S931U1`, Snapdragon 8 Elite, 16KB-page ELF64 PIE, 20/20 0-ULP matching M4 Pro &
    x86-64): direct NEON beats NDK Clang `-O3` C11 on 14/20 kernels including **6/6 Opus DSP (`1.45x-2.31x`:
    `silk_resamp_{8,12,16}k` `0.49/0.48/0.50 vs 1.09/1.11/1.14 us`, `celt_imdct_960` `1.68 vs 2.74 us`,
    `celt_mdct_960` `2.11 vs 3.19 us`, `pitch_xcorr` `0.80 vs 1.16 us`)**, `W1` `1.60 vs 1.76 us`, `W2`
    `1.07 vs 1.33 us`, `W3` `16.42 vs 30.93 us` (`1.88x`), `W5` `2.04 vs 2.69 us` (`1.32x`), `zdf_ladder`
    `12.12 vs 14.78 us` (`1.22x`), `fm4_synth` `18.91 vs 19.65 us` (`1.04x`), `granular` `3.55 vs 3.92 us`
    (`1.10x`), and `shimmer_delay` `2.52 vs 2.60 us`; plus physical Android 16 (`SM-S911U1`, Snapdragon 8
    Gen 2, 20/20 0-ULP) where `W8b_neural_ns` C11 `44.24 us` beats upstream Xiph RNNoise `46.39 us`.
- **Linux x86-64 & Wasm32 SIMD128 highlights ([`bench/audio_rt/results.json`](../bench/audio_rt/results.json), 48 kHz / 128 frames, 7-round medians, 0-ULP vs reference)**:
  - Direct Wasm32 SIMD128 sweeps 8/8 median comparisons across V8 (Node) and JSC (Bun) (unshared arms): `W1` `2.13 / 2.70 us` (`2.55x / 3.84x` faster than C++, `12,486 B`), `W2` `1.63 / 1.85 us` (`1.35x / 1.29x` vs SIMD128; `1.33x / 1.95x` vs scalar, `4,845 B`), `W3` `54.90 / 46.16 us` (`1.02x / 1.23x` vs SIMD128, `10,240 B`), and `W6` `5.76 / 5.45 us` (`1.28x / 1.56x` faster than bare C++ Wasm, `5,394 B`).
  - Native x86-64 (`0-ULP`, full ABI vs bare C++ `-O3`): zero-clang direct 256-bit YMM `alien_x64_avx2`
    sweeps all 4 core native median workloads against BOTH strict C++ `-O3` AND `-ffast-math` (`W1` `1.04`
    vs `2.26` scalar / `2.03 us` `-ffast-math`, `W2` `1.20` vs `1.56` SIMD / `1.56` scalar / `1.29 us`
    `-ffast-math`, `W3` `18.69` vs `37.56` SIMD / `31.97 us` `-ffast-math`, and `W6` `3.92` vs `6.41 us`
    scalar / `6.33 us` C11 / `4.42 us` `-ffast-math` = `1.13x` faster than `-ffast-math` with strict 0-ULP
    IEEE-754).
- **Spectral & Voice highlights ([`bench/audio_rt/results_w45.json`](../bench/audio_rt/results_w45.json), interleaved `[LINUX]` C11 vs WebRTC `1.3` `-O3` / `[ENGINE]` Node V8 `wasm32`)**:
  - `W7 VAD 16 / 48 kHz`: `0.99 us` vs WebRTC `1.04 us` (`1.05x` faster, `10,101x` RT) and `3.42 us` vs WebRTC `4.46 us` (`1.30x` faster, `2,924x` RT); `1.50 / 5.64 us` in `14.2 / 16.2 KB` direct `wasm32`.
  - `W8 NS 16 / 48 kHz`: `3.02 us` vs WebRTC `5.40 us` (`1.79x` faster, `3,311x` RT; `4.18 us` in `19.8 KB` `wasm32`, also faster than native WebRTC) and `5.11 us` vs WebRTC `8.77 us` (`1.72x` faster, `1,957x` RT; `6.98 us` in `24.5 KB` `wasm32`, also faster than native WebRTC).
  - `W10b Voice 16 / 48 kHz`: `5.21 us` vs WebRTC `8.67 us` (`1.66x` faster, `1,919x` RT; `7.38 us` in `39.2 KB` `wasm32`, also faster than native WebRTC) and `10.84 us` vs WebRTC `18.47 us` (`1.70x` faster, `923x` RT; `15.22 us` in `45.9 KB` `wasm32`, 128-frame LCM `2.92 us` mean / `12.02 us` p99).
  - `W4 1s Stereo Conv`: `37.51 us` Alien C11 (`71.1x` RT) and `31.58 us` in direct `wasm32` SIMD128 (`84.4x` RT); dynamic `KTable` variant runs at `37.29 / 31.11 us` in a `13.5 KB` `.wasm` (`60x` smaller) and `22.3 KB` arm64 Mach-O (`37x` smaller).
  - `W5 Stereo Freeverb`: `1.41 us` Apple M4 Pro direct NEON (`1,896x` RT, `1.56x` faster than JUCE 8.0.6 in `results_mac_a64.json`), `2.73 us` Linux C11 (`977x` RT), and `3.08 us` in `5.5 KB` direct `wasm32` (`866x` RT).
  - `W9 AEC 16 kHz`: `7.20 us` Alien C11 (`1,111.1x` RT), `8.38 us` Apple M4 Pro NEON (`955x` RT in `results_mac_a64.json`), and `9.39 us` in `34.9 KB` direct `wasm32` (`852.0x` RT), achieving `50.84 dB` far-end ERLE and `37.38 dB` double-talk SI-SDR.
  - `W9 AEC vs WebRTC 1.3 AEC3` (speech-like head-to-head, [`bench/audio_rt/bench_aec3.cc`](../bench/audio_rt/bench_aec3.cc)): `9.19 us` C11 (**8.58x** faster than WebRTC AEC3 `78.85 us/10ms`) and `12.09 us` direct x86-64 AVX2 (**6.66x** faster than `80.54 us/10ms`), achieving `54.36 dB` vs `29.51 dB` speech ERLE and `16.88 dB` vs `10.23 dB` speech double-talk SI-SDR.
  - `W7_rnn_vad` & self-contained `W10b_full` vs WebRTC 1.3 APM
    ([`tests/audio_rt/dsp/rnn_vad_parity_test.aln`](../tests/audio_rt/dsp/rnn_vad_parity_test.aln), `124`-file
    SHA-256 verified closure): `W7_rnn_vad` `11.26-12.14 us` vs WebRTC `29.29-31.29 us` (**2.58x-2.61x**
    faster, `F1 = 1.00000` across `16/24/32/48 kHz`, `14.8-16.4 us` Wasm32, `34.4 KB` `.wasm`);
    `W10b_full` `19.71 / 27.21 / 28.31 us` vs WebRTC `AudioProcessing` `44.92 / 56.38 / 54.01 us`
    (**1.91x-2.28x** faster across `16/32/48 kHz`, `23.2 / 29.6 us` Wasm32, `99.47%-100.00%` agreement,
    `57.4-86.0 dB` SNR, includes `+10 ms` `SKBlock` framing latency vs APM).
  - `W8b_neural_ns` vs pinned `xiph/rnnoise v0.1.1` (48 kHz / 480 frames = 10,000 us budget, `83.10 dB`
    fused / `85.37 dB` unfused parity SNR, VAD `F1 = 1.00000`, `100.1 KB` gz `.wasm`): `53.64 us` direct
    x86-64 AVX2/FMA (**2.96x** faster than `158.81 us` C), `42.30 us` Linux C11 (**3.75x**), `65.31 us` Node
    V8 Wasm32 SIMD128 (**2.43x** faster than native C), `76.05 us` Bun JSC Wasm32 (**2.09x**), `47.00 us`
    Apple M4 Pro direct NEON (**1.70x** faster than `80.00 us` C), `29.00 us` Apple M4 Pro C11 (**2.76x**),
    and `44.24 us` physical Android 16 `SM-S911U1` C11 (**1.05x** vs `46.39 us` C).
  - Modular Synth & FX Suite (128 frames @ 48 kHz = 2,667 us budget, direct NEON M4 Pro / direct NEON
    Android 17 S25 / direct x86-64 AVX2 vs Clang `-O3 -march=native` C11; 6/6 direct x86-64 AVX2 `#1`
    sweep): `shimmer_delay` `3.66 / 2.52 / 3.73 us` (x64 `1.08x` vs Clang `4.01 us`), `granular`
    `4.24 / 3.55 / 5.90 us` (x64 `1.08x` vs Clang `6.36 us`), `tape_sat` `4.65 / 4.05 / 3.99 us` (x64 beats
    Clang `4.02 us`), `wt_synth` `7.44 / 6.12 / 5.53 us` (x64 `1.28x` vs Clang `7.08 us`), `zdf_ladder`
    `16.13 / 12.12 / 11.89 us` (x64 `1.09x` vs Clang `13.01 us`; M4 Pro `1.08x`; S25 `1.22x`), `fm4_synth`
    `22.94 / 18.91 / 16.79 us` (x64 8-wide YMM `1.53x` faster than Clang `25.75 us`; S25 beats NDK Clang
    `19.65 us`).

---

## Architecture and Safety Guarantees

- **Zero heap allocation, zero locks, zero syscalls on the audio thread**: every kernel operates on a single caller-provided, 128-byte aligned, prefaulted slab (`slab_bytes`, `slab_align`). Verified under Linux `LD_PRELOAD` RT interposer ([`ext/audio_rt/linux/adsp_rt_interpose.c`](../ext/audio_rt/linux/adsp_rt_interpose.c)), Valgrind memcheck, trap-mode UBSan, ASan+UBSan, and TSan.
- **Static bounds, alignment, recurrence guards, and work ceilings**: [`audio_rt.bounds`](../lib/audio_rt/bounds.aln), [`audio_rt.check`](../lib/audio_rt/check.aln), [`audio_rt.guards`](../lib/audio_rt/guards.aln), and [`audio_rt.work`](../lib/audio_rt/work.aln) prove every memory access in bounds, every cyclic float state guarded and denormal-flushed, and every callback strictly bounded by `W_max` IR ops.
- **Finite-state saturation ceiling**: the voice blocks that work at FloatS16 scale (noise suppression, AGC2, RNNoise, RNN-VAD, the W10b chain, and the OS media voice suppressor) guard non-finite input to silence, pre-rail finite input to `[-65536.0, 65536.0]`, and only then multiply by `32768.0` and clamp to `[-32768.0, 32767.0]`, so no hostile sample can overflow the multiply or trap on it. The VAD's PCM16 conversion takes the same guard and pre-rail before its multiply, half-even rounding, and float-to-int step. Inputs past full scale intentionally become full scale on these paths, which means loud voice audio isn't bit-identical to an unclamped graph. Dynamics, the crossover, chorus, flanger, and W9 AEC use only the `[-65536.0, 65536.0]` safety rail before their state updates, with the non-finite guard first so `Inf` stays silence; that rail does leave sine peaks up to 10 bit-identical on those graphs. Either way, estimator and delay-line scale stays bounded after a `1e30` burst (or a mid-range `1e10`, `1e15`, or `1e18` one), and decay proceeds at the configured time constant: fast under default settings, and proportionally slower when feedback is near `1.0` or release is `0.9999`, where hundreds of blocks of natural decay are expected. AEC rails mic and far-end once at ingestion, with later stages reading the stored values, so mid-range hostile mic energy cannot poison the smoothed energies, block adaptation, or stall shadow-to-main copy; after `1e10..1e30` mic bursts and 100 silent blocks at 16 kHz, the send first beats 10 dB of echo suppression on the output that carries the 82nd resumed echo input.
- **Lean 4 formal verification (`make verify-audio-rt`)**: 175 verified Lean 4 theorems (0 `sorry`, 0
  `sorryAx`). Only 5 are about functions that ship. The other 170 are certificates of six DSP kernels and theorems about
  a shared model and a reference model. They are in
  [`bench/verify/audio_rt/AdspCertificates.lean`](../bench/verify/audio_rt/AdspCertificates.lean) (151
  shared-model + per-kernel `layout_ok`/`access_in_bounds`/`work_bound` certificates),
  [`bench/verify/audio_rt/AdspHelpers.lean`](../bench/verify/audio_rt/AdspHelpers.lean) (19 proofs
  over the extraction of [`audio_rt.voice_alloc`](../lib/audio_rt/voice_alloc.aln), a reference model that only tests
  import), and [`NativePlanProofs.lean`](../bench/verify/audio_rt/NativePlanProofs.lean) (5 claims over the clock and
  drift functions that the Audio Unit and Android shims call).
- **Reference suites**: the suites under [`tests/audio_rt/`](../tests/audio_rt/) compare register allocation, FFTs,
  filters, neural nodes, codecs, plugin adapters and the worklet with independent references, on the shipped code. They
  replace three handwritten Lean models that used none of it. They do not check every line; the
  [verification guide](verification-and-security.md) names examples of what they miss.
- **Decoded object auditors**: every emitted x86-64 ELF64, AArch64 ELF64/Mach-O, and `wasm32` binary is decoded and checked fail-closed against a closed opcode allowlist, ABI frame/register invariants (`MXCSR = 0x1F80` + `vzeroupper` + zero red-zone on x86-64; `x18` untouched + `x29` frame records intact on AArch64), and slab/relocation bounds before bytes are returned.

## Built-In Node and Workload Catalog

- **Core ([`lib/audio_rt/graph.aln`](../lib/audio_rt/graph.aln), [`lower.aln`](../lib/audio_rt/lower.aln), [`kernels_w1.aln`](../lib/audio_rt/kernels_w1.aln))**: gain, mix, pan, DC blocker, one-pole smoother, TDF-II biquad with dual-instance crossfade bank updates (`W1`), topology-preserving state-variable filter (`W2`), integer and fractional delay lines with graph-level delayed feedback cycles.
- **Synthesis, Modular FX & MIDI 2.0 / MPE ([`nodes_synth.aln`](../lib/audio_rt/nodes_mods/nodes_synth.aln), [`nodes_synth_p3.aln`](../lib/audio_rt/nodes_mods/nodes_synth_p3.aln), [`nodes_fx_p3.aln`](../lib/audio_rt/nodes_mods/nodes_fx_p3.aln), [`midi_ump.aln`](../lib/audio_rt/midi_ump.aln), [`nodes_dyn.aln`](../lib/audio_rt/nodes_mods/nodes_dyn.aln), `voice_alloc.aln`, [`kernels_w2.aln`](../lib/audio_rt/kernels_w2.aln))**:
  - Core synths & dynamics: PolyBLEP saw/square, triangle, polynomial sine, xorshift32 noise, 4-stage ADSR, Padé tanh waveshaper, 64-voice SIMD128 polyphonic synth (`W3`), lookahead dB-domain compressor + brickwall peak limiter (`W6`), and binary64 peak/RMS meter.
  - Certified modular synth and analog/granular FX suite (all 0-ULP verified across C11, direct x86-64
    AVX2/FMA, direct AArch64 NEON, and Node/Bun Wasm32 SIMD128): 16-voice 4-operator FM synthesizer
    (`fm4_synth`, `13.6 KB` `.wasm`), 16-voice 2D morphing wavetable synthesizer (`wt_synth`, `6.9 KB`
    `.wasm`), 16-grain stereo Hann granular engine (`granular`, `6.4 KB` `.wasm`), 4-pole
    zero-delay-feedback resonant ladder filter (`zdf_ladder`, `6.0 KB` `.wasm`), 2x oversampled 31-tap
    Kaiser FIR (`-68.12 dB` stopband) analog tape saturator (`tape_sat`, `5.5 KB` `.wasm`), and stereo
    pitch-shifted shimmer delay (`shimmer_delay`, `6.7 KB` `.wasm`).
  - Pure-Alien MIDI 1.0 byte-stream parser, MIDI 2.0 UMP MT `0x2`/`0x4` decoder, and MPE per-note voice allocator (`lib/audio_rt/midi_ump.aln`), paired with dual-slot raised-cosine AudioWorklet hot-swap ([`ext/audio_rt/web/adsp_processor.mjs`](../ext/audio_rt/web/adsp_processor.mjs)).
- **Neural Speech Enhancer & Pure-Alien RFC 6716 Opus Codec (`nodes_rnnoise*.aln`, `opus*.aln`)**:
  - **Real-Time Neural Speech Enhancer (`w8b_neural_ns`, `w10c_neural_voice`)**: zero-allocation 48 kHz
    RNNoise-architecture 42-feature 960-pt FFT + 3-layer packed-`int8` GRU neural denoiser (`124.3 KB` raw /
    `100.1 KB` gz `.wasm`), verified against pinned upstream `xiph/rnnoise v0.1.1` (`83.10 dB` fused /
    `85.37 dB` unfused parity SNR, VAD `F1 = 1.00000`, `0.0001 dB` SDR delta), outperforming upstream C
    `xiph/rnnoise` across Linux x86-64, Wasm32, Apple M4 Pro, and Android C11 via 256-bit YMM and NEON GEMV
    emitters ([`emit_x64_gemv.aln`](../lib/audio_rt/emit_mods/emit_x64_gemv.aln),
    [`emit_a64_gemv.aln`](../lib/audio_rt/emit_mods/emit_a64_gemv.aln)): `53.64 us` direct x86-64 AVX2/FMA (`2.96x`
    faster than `158.81 us` C), `42.30 us` Linux C11 (`3.75x`), `65.31 us` Node V8 Wasm32 SIMD128 (`2.43x`
    faster in browser Wasm than native C), `47.00 us` Apple M4 Pro direct AArch64 NEON (`1.70x` faster than
    `80.00 us` C), `29.00 us` Apple M4 Pro C11 (`2.76x`), and `44.24 us` physical Android 16 (`SM-S911U1`,
    Snapdragon 8 Gen 2) C11 (`1.05x` faster than `46.39 us` C).
  - **Pure-Alien RFC 6716 Opus Codec & RFC 7845 Ogg Opus (`lib/audio_rt/opus_mods/opus*.aln`)**: complete pure-Alien
    CELT, SILK, Hybrid, and Ogg Opus encoder/decoder (`EcDecFast`/`EcEncFast`, closed-form CWRS, unified
    `!i64-vec` SILK) plus 12 audited ADSP IR SIMD DSP kernels
    ([`opus_dsp_kernels.aln`](../lib/audio_rt/opus_mods/opus_dsp_kernels.aln)). Verified against pinned
    `libopus 1.5.2`: 10,000/10,000 byte-exact range-coder round-trips (`0` mismatches), **12/12 official RFC
    8251 conformance vectors PASS**, **4/4 DEC profiles at `100.0%` `opus_compare`** (`celt64m` `143.7 us`,
    `celt128s` `301.8 us`, `silk16m` `152.1 us` with `0.000000` error, `hyb48m` `150.4 us`), bidirectional
    ENC (`celt64m` `98.5 us` / `54.5%`, `celt128s` `217.5 us` / `11.4%`, `hyb48m` `558.5 us` / `49.1%`,
    `silk16m` `593.0 us` / weighted error `2.85` beating `libopus 1.5.2`'s `3.08`), 20,000-packet Ogg+Opus
    differential security fuzzer (`0` non-finite / crash), and **6/6 audited Opus DSP kernels beating BOTH
    `libopus 1.5.2` AVX2 and Clang `-O3` C11 across direct x86-64 AVX2, Apple M4 Pro direct NEON, and
    physical Android 17 direct NEON** (x86-64: `celt_imdct_960` `2.61 vs 3.69 us` `1.41x`, `celt_mdct_960`
    `3.11 vs 3.91 us` `1.26x`, `pitch_xcorr` `1.22 vs 1.98 us` `1.62x`, `silk_resamp_{8,12,16}k`
    `0.58/0.59/0.65 vs 3.45/3.71/3.99 us` `5.95x-6.29x`; M4 Pro direct NEON vs Apple Clang `-O3`:
    `1.27x-1.89x`; Galaxy S25 Android 17 direct NEON vs NDK Clang `-O3`: `1.45x-2.31x`).
    Packet and Ogg encoding return an error when a frame exceeds its payload budget. The error gives the
    budget in bytes and, when available for that frame duration, the bitrate at which the next payload size
    starts. The frame may still fail to fit at that rate. A refused frame leaves the input encoder unchanged.
    `opus-encoder-switch` changes the bitrate of a running stream.
  - **Timing of Ogg Opus files:** measured with short tone sweeps at 48 kHz, in files of 1 to 48,000 samples, 10 and 20 ms
    packets, mono and stereo, 6 to 128 kbit/s. `test-group-7-ogg-align` in
    [`opus_test.aln`](../tests/audio_rt/opus_test.aln) keeps a small part of this as a regression test.
    - All 2,880 files (20 ms packets from `opus-encode-ogg`, 10 ms packets muxed by hand) decoded to exactly the source length.
    - 168 files made with ffmpeg and `libopus` decoded to the source length too.
    - Where the bitrate kept the sweeps intact, CELT and hybrid sound above 8 kHz stayed on the same sample. Voice, and
      hybrid sound below 8 kHz, stayed within about 2 samples up to 2.5 kHz (narrowband: 1.5 kHz).
    - Not an error of the files: the voice decoder's resampler delays high sounds more than low ones, as in `libopus`.
      Compared with its delay at 500 Hz, it adds 10 samples at about 2.97 kHz in narrowband, 4.92 kHz in mediumband and
      6.95 kHz in wideband, and more above.
  - **Encoder delay:** `opus-encoder-delay` returns the total delay of an encoder and any decoder in 48 kHz samples: 120 for a
    stream that starts in CELT or hybrid mode, 312 for voice and 307 for narrowband voice. It stays when the settings change.
    `opus-encode-ogg` writes it as the pre-skip.
  - **Changing settings inside a stream:** `opus-encoder-switch` returns the encoder with a new mode, bandwidth and bitrate for the
    next packets, or an error. The delay of the stream stays, and any decoder plays on without a gap. Only packets count: a
    setting that is replaced before the next packet leaves no trace.
    - Every mode can change its bitrate. CELT and hybrid can also change their bandwidth, and wideband voice can change to
      hybrid and back. The frame size needs no switch: it is an argument of each `opus-encode-packet` call.
    - Refused with an error: any other bandwidth of voice, and changes between CELT and the other two modes (they need
      redundancy frames, RFC 6716 section 4.5). The channel count is fixed. All of these need a new stream.
    - Starting a new encoder instead, even only for another bitrate, makes a click: the error reaches the level of the sound or
      more for some milliseconds. Between voice and the other modes the audio also jumps by 192 samples (4 ms).
    - Measured in 1,568 switches decoded with `libopus` 1.4: compared with the worse of the same two settings without a switch, the
      largest error within 40 ms was 0.5 dB lower in the median and at most 5 dB higher. In a silent pause a switch to hybrid
      leaves noise below -65 dBFS from 16 kbit/s on, and up to -54 dBFS at 6 kbit/s in stereo.
  - **Attacks:** the CELT encoder compares each 2.5 ms block with the mean of the blocks before it and with a peak that fades over about
    15 ms. A sound that starts and stays loud therefore counts as an attack, while the pulses of a low voice don't. Sound below -71 dBFS
    or 30 dB below the other channel doesn't count either. When the bits allow it, an attack uses short blocks, keeps them apart in time
    with the TF flag, and sets the anti-collapse bit.
    - Packets with few bits have no short blocks, because an attack would come out far too loud. Attacks spread over the frame there.
      With CELT each channel needs 60 bits for each 2.5 ms block, so over 24 kbit/s in mono and 48 in stereo. Hybrid needs 20 for each
      block and 120 more, of the bits that the voice part leaves. An attack that is only a tone in band 13 or higher (4 kHz or higher,
      with under 1/40 of the energy below that band) always stays in a long block, because a tone needs pulses in every block and
      the packets just above twice the bit floor still don't have enough of them.
    - Short blocks don't change how the encoder shares bits between bands. Ordinary chords, a 9.6 kHz tone on a band border, and a voice
      with a 9.6 kHz beep keep the signal-to-noise ratio they had before short blocks worked. The tests pin those cases, because a
      large boost for a high band made the chords 2.8 to 3.5 dB worse and turned the 9.6 kHz cases into noise.
    - Two known limits come with the tone check. Its shape check (`tone-shape-p`, threshold 0.65; raising it to 0.85 restores the base
      values) misses repeated mid-band alert tones over speech even though 4.35 kHz lies in band 13 already, so they can still trigger
      short blocks: speech with a short 4.35 kHz beep every 62.5 ms in stereo CELT at 160 kbit/s measures 28.45 dB, against 31.75
      before short blocks worked, and 5.2 kHz beeps in mono at 48.4 kbit/s raise a peak from 0.683 to 0.885 on an input peak of 0.602
      (the committed test cases are milder synthetic signals: 28.0 dB and a 0.72 peak). A quiet steady high-band tone can also suppress
      short blocks on a simultaneous transient: a percussion hit over a 12.1 kHz tone at amplitude 0.025 in mono at 96 kbit/s keeps its
      pre-echo near the old encoder, at -32.2 dB against -33.8, instead of about -60 dB (the committed test uses a decaying noise hit
      and pins its 240-sample early pre-echo window at -29.0 dB against today's -30.5 dB).
- **Spectral and Reverb ([`nodes_fft.aln`](../lib/audio_rt/nodes_mods/nodes_fft.aln), [`nodes_spectral.aln`](../lib/audio_rt/nodes_mods/nodes_spectral.aln), [`nodes_reverb.aln`](../lib/audio_rt/nodes_mods/nodes_reverb.aln), [`kernels_w4.aln`](../lib/audio_rt/kernels_w4.aln))**:
  - Mixed-radix SIMD128 FFT/IFFT for all power-of-two lengths `64..4096` (radix-4 stages plus at most one radix-2 stage, precomputed `KConst` twiddles and permutations, verified against [`lib/num/fft.aln`](../lib/num/fft.aln) in `f64`).
  - 50% overlap-add periodic sqrt-Hann STFT (`< 1e-5` COLA reconstruction error).
  - `W4`: 1.0 s stereo uniformly partitioned convolution reverb (`48 kHz`, `375 x 128`-frame partitions, `latency_frames = 128`, 2-in-1 stereo 256-pt FFT/IFFT, transposed `[j][slot]` FDL with 4 live `TF32x4` register accumulators, `< 2e-5` error vs [`lib/num/dsp_spectral.aln`](../lib/num/dsp_spectral.aln)), available both with static baked IR (`w4-conv-reverb`) and runtime `KTable` IR upload (`w4-conv-reverb-dynamic`, `13.5 KB` `.wasm`, `22.3 KB` arm64 Mach-O).
  - Streaming log-mel filterbank (`512`-pt FFT, arbitrary `hop >= n_mels` including 10 ms `hop = 160` @ 16 kHz, `< 1e-6` active-band parity vs `lib/num/dsp_spectral.aln`).
  - `W5`: Stereo Freeverb algorithmic reverb (16 damped combs + 4 stereo SIMD allpass stages, matching JUCE `Reverb` tuning at both `44.1 kHz` and `48 kHz`, `1.41 us` direct NEON on Apple M4 Pro, `1.56x` faster than JUCE 8.0.6 `2.19 us`) and `W10a` music chain (64-voice synth + SVF -> Freeverb -> lookahead limiter).
- **Spatial & Studio Effects ([`hrtf_synth.aln`](../lib/audio_rt/hrtf_synth.aln), [`nodes_spatial.aln`](../lib/audio_rt/nodes_mods/nodes_spatial.aln), [`nodes_studio.aln`](../lib/audio_rt/nodes_mods/nodes_studio.aln), [`lib/game/sfx_spatial.aln`](../lib/game/sfx_spatial.aln))**:
  - **3D Binaural HRTF Spatializer (`binaural-hrtf-program`, `17.6 KB` `.wasm`, `28.8 KB` Mach-O)**: procedural Woodworth-Schlosberg ITD + Brown-Duda ILD + elevation pinna HRIR synthesizer, unity-DC-gain impulse-response resampler, validated custom HRIR loader (`<= 16.0` peak, `<= 64.0` L1), `M * P * 528` runtime `KTable` atlas, and clickless dual-direction block crossfade (`< 2e-5` rel L2 vs `f64` reference, `2.03 us` direct NEON on M4 Pro, 0-ULP C11/x86-64/AArch64/Wasm32).
  - **Zero-Phase Peak-Locked STFT Phase-Vocoder (`pitch-shift-program`, `23.6 KB` `.wasm`, `44.1 KB` Mach-O)**: `N = 1024`, `hop = 256`, 2-in-1 stereo FFT/IFFT, `fftshift` zero-phase framing, channel-independent common complex rotation preserving exact 0-ULP `L + R == 0` anti-phase, deterministic lower-bin ROI tie-breaking, and 4-hop reversible latency-aligned dry-delay unity handoff (`0.00e+00` unity error, `<= 0.003%` pitch error, `> 85 dB` purity across `{0.5, 0.75, 1.5, 2.0}`).
  - **Modulated Studio Effects & 3-Band LR4 Multiband Compressor (`nodes_studio.aln`)**: stereo quadrature-LFO chorus (`4.9 KB` `.wasm`, `1.94 us` M4 Pro NEON), flanger (`4.9 KB` `.wasm`), and phase-aligned `Split1(250 Hz) -> Split2(2500 Hz) + AP2(2500 Hz)` 3-band Linkwitz-Riley multiband compressor + brickwall limiter (`11.1 KB` `.wasm`, `0.0002 dB` flat bypassed response across `100 Hz-8 kHz`, equal `32`-frame latency).
- **Voice Processing & Certified Neural Voice DSP (`nodes_vad*.aln`, `nodes_rnn_vad*.aln`, `nodes_ns*.aln`, [`nodes_agc.aln`](../lib/audio_rt/nodes_mods/nodes_agc.aln), [`nodes_aec.aln`](../lib/audio_rt/nodes_mods/nodes_aec.aln), [`kernels_w5.aln`](../lib/audio_rt/kernels_w5.aln))**:
  - `W7` WebRTC VAD port ([`lib/audio_rt/nodes_mods/nodes_vad.aln`](../lib/audio_rt/nodes_mods/nodes_vad.aln), [`nodes_vad_resamp.aln`](../lib/audio_rt/nodes_mods/nodes_vad_resamp.aln)): 100.00% bit-exact frame-decision agreement across 6,400 frames (all 4 rates `8/16/32/48 kHz` x all 4 modes `0..3`) against upstream `webrtc-audio-processing 1.3`.
  - **Certified Zero-Alloc Neural RNN-VAD (`w7-rnn-vad-program`, `34.4 KB` `.wasm`, `66.0 KB` Mach-O) &
    Self-Contained `W10b_full` (`w10b-full-program`)**: 480-pt mixed-radix real FFT (`2 * 4 * 4 * 3 * 5`),
    pre-blended SIMD128 32-tap Blackman `SincResampler`, 42-feature `FeaturesExtractor`, and 4-wide SIMD128
    `42->24->24->1` Dense/GRU/Dense network (`max_abs_err = 2.98e-7`, `79/79` pitch match, `F1 = 1.00000`
    across `16/24/32/48 kHz`, `2.58x-2.61x` faster than WebRTC 1.3 `VadLevelAnalyzer` at `11.26-12.14 us`
    C11, `19.07 us` direct NEON / `7.44 us` C11 on M4 Pro, `26.37 us` direct NEON / `12.25 us` C11 on
    physical Android 16 `SM-S911U1`; full `HPF -> W8 NS -> RNN-VAD -> AGC2` `W10b_full` achieves
    `99.47%-100.00%` agreement, `57.4-86.0 dB` SNR, `1.91x-2.28x` faster than upstream WebRTC 1.3
    `AudioProcessing`, verified against a 124-file SHA-256 source closure and 0-ULP across direct x86-64
    AVX2/FMA, AArch64 NEON, and Wasm32).
  - `W8` WebRTC NoiseSuppressor + 32 kHz 2-band QMF & 48 kHz 3-band polyphase DCT filter bank (`nodes_ns*.aln`): `92.37-134.73 dB` difference SNR across all 12 rate/level configs (`16/32/48 kHz` x `6/12/18/21 dB`, threshold `>= 60 dB`).
  - WebRTC AGC2 components (`nodes_agc.aln`): `NoiseLevelEstimator`, `AdaptiveModeLevelEstimator`, `SaturationProtector`, `AdaptiveDigitalGainApplier`, and `Limiter`, achieving `102.75-104.87 dB` difference SNR across `16/32/48 kHz` (threshold `>= 60 dB`).
  - `W9` Full-duplex Dual-Filter (Shadow + Main) PFDAF Acoustic Echo Canceller (`nodes_aec.aln`):
    12-partition overlap-save NLMS with zero extra prediction/error FFTs (main in Real, shadow in Imag of
    the 2-in-1 stereo FFT/IFFT; at most one filter projects per block), rotating causal tail projection,
    Benesty NCC + dual-filter shadow-to-main transfer for instant echo-path-change recovery without
    double-talk divergence, capture-validity freeze, and unity-bypass Wiener residual echo suppressor
    (`50.84 dB` far-end ERLE, `37.38 dB` double-talk SI-SDR, `36.40 dB` 1x / `50.71 dB` partial `rho=0.8` /
    `16.91 dB` noisy `rho=0.8` / `43.65 dB` `+10 dB` shifted echo-path recovery).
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

The C and Objective-C shims call Typed Alien-S leaves. The compiler generates a header for each leaf.
No leaf header is checked in, so a build generates the headers it needs in the same step that compiles the
objects, puts them in its own output directory, and adds that directory to the shim's include path.

AUv3 callers now generate `apple/adsp_auv3.h` and `adsp_auv3.h` from
`ext/audio_rt/apple/adsp_auv3_abi.aln`, pass `-I<out>/include-relative -I<out> -Iext/audio_rt`, and link
`adsp_auv3_lifecycle_leaf_s.o` alongside `adsp_auv3_render_leaf_s.o` and `adsp_auv3_objc_leaf_s.o`.
The generated header contains declarations only and does not include `<stdlib.h>` transitively.
Callers that use `calloc`, `free`, or other standard library functions from that header must include
`<stdlib.h>` themselves. `adsp_auv3_enter` is an out-of-line symbol with hidden visibility, not a
`static inline` function. The lifecycle build uses `--hidden`, while the five `adsp_auv3_adapter_*`
entry points explicitly use default symbol visibility.

```bash
# Generate the shared ABI and its empty relative-include anchor in the same output directory.
build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln <out>
# One output directory per build. <target> is x86-64-linux, aarch64-linux, aarch64-linux-android
# (with --android-api 29), aarch64-apple-darwin (with --minos 14.0), aarch64-apple-ios or
# aarch64-apple-ios-sim (both with --minos 17.0). Build only the modules the shim links.
build/alien --alien-s --hidden -O2 --verify-ir --target <target> \
  --file lib/audio_rt/adsp_native_leaf_s.aln \
  --out-obj <out>/adsp_native_leaf_s.o --emit-header <out>/adsp_native_leaf_s.h
build/alien --alien-s --hidden --allow-fp-simd -O2 --verify-ir --target <target> \
  --file ext/audio_rt/native/adsp_native_core_leaf_s.als \
  --out-obj <out>/adsp_native_core_leaf_s.o --emit-header <out>/adsp_native_core_leaf_s.h
# The FIFO is one leaf object on every target. For Windows, drop --hidden and use --target x86-64-windows.
build/alien --alien-s --hidden --allow-fp-simd -O2 --verify-ir --target <target> \
  --file ext/audio_rt/native/adsp_fifo_leaf_s.als --out-obj <out>/adsp_fifo_leaf_s.o
# Its public header is generated too. The emitter imports nothing and writes only the path it's given.
# Compile with -Iext/audio_rt -I<out> -I<out>/native: <out> finds "native/adsp_fifo.h", and <out>/native
# finds the plain name and, through its parent, the "../native/adsp_fifo.h" of the Windows header.
build/alien-run ext/audio_rt/native/emit_adsp_fifo_h.aln <out>/native/adsp_fifo.h
# The hot-swap rack is a leaf object too. It needs both leaves above and adsp_gate.c.
build/alien --alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir --target <target> \
  --file ext/audio_rt/native/adsp_swap_rack_leaf_s.als --out-obj <out>/adsp_swap_rack_leaf_s.o
# Include --emit-leaf-sigs when linking the Android or CoreAudio core or duplex leaf with the shared shim leaf.
build/alien --alien-s --hidden --allow-fp-simd --emit-leaf-sigs -O2 --verify-ir --target <target> \
  --file ext/audio_rt/native/adsp_shim_leaf_s.aln \
  --out-obj <out>/adsp_shim_leaf_s.o --emit-header <out>/adsp_shim_leaf_s.h
build/alien --alien-s --hidden --allow-fp-simd -O2 --verify-ir --target <target> \
  --file ext/audio_rt/native/adsp_plugin_leaf_s.aln \
  --out-obj <out>/adsp_plugin_leaf_s.o --emit-header <out>/adsp_plugin_leaf_s.h --emit-struct-defs
# Use the same --target and --minos for all three AUv3 objects in one build:
# macOS:         aarch64-apple-darwin  --minos 14.0
# iOS device:    aarch64-apple-ios     --minos 17.0
# iOS Simulator: aarch64-apple-ios-sim --minos 17.0
# The generated lifecycle header is for ABI checks.
build/alien-run --lib-dir lib ext/audio_rt/apple/adsp_auv3_abi.aln <out>
build/alien --alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir \
  --target <apple-target> --minos <apple-minos> \
  --file ext/audio_rt/apple/adsp_auv3_lifecycle_leaf_s.als \
  --out-obj <out>/adsp_auv3_lifecycle_leaf_s.o --emit-header <out>/adsp_auv3_lifecycle_leaf_s.h
build/alien --alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir \
  --target <apple-target> --minos <apple-minos> \
  --file ext/audio_rt/apple/adsp_auv3_render_leaf_s.als \
  --out-obj <out>/adsp_auv3_render_leaf_s.o \
  --emit-header <out>/adsp_auv3_render_leaf_s.h --emit-struct-defs
build/alien --alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir \
  --target <apple-target> --minos <apple-minos> \
  --file ext/audio_rt/apple/adsp_auv3_objc_leaf_s.aln \
  --out-obj <out>/adsp_auv3_objc_leaf_s.o \
  --emit-header <out>/adsp_auv3_objc_leaf_s.h
# The AAudio core is this one leaf object, which calls the shared shim leaves above. Android spells the
# target out in full, because the API level is part of the object contract. It has no C file.
aa_externs=adsp_s_sh_aa_validate_cb:3:gpr:0,adsp_s_sh_interleave:4:gpr:0,adsp_s_sh_zero_u32:3:gpr:0
aa_externs=$aa_externs,adsp_s_sh_aa_stop_step:3:gpr:0,adsp_s_sh_aa_wait_rem:4:gpr:0,adsp_s_sh_slab_reusable:5:gpr:0
build/alien --alien-s --hidden -O2 --verify-ir --target aarch64-linux-android --android-api 29 \
  --allow-extern-c --allow-fp-simd --allow-extern-leaf "$aa_externs" \
  --file ext/audio_rt/android/adsp_aaudio_core_leaf_s.als \
  --out-obj <out>/adsp_aaudio_core_leaf_s.o --emit-header <out>/adsp_aaudio_core_leaf_s.h
build/alien --alien-s --hidden -O2 --verify-ir --target <target> \
  --file ext/audio_rt/clap/adsp_clap_leaf_s.aln \
  --out-obj <out>/adsp_clap_leaf_s.o --emit-header <out>/adsp_clap_leaf_s.h

# Linux periodic runner only. The runner itself is the Alien module ext/audio_rt/linux/adsp_linux_periodic.aln, which
# the program that drives it imports. This is the only leaf object it needs.
build/alien --alien-s --hidden -O2 --verify-ir --target <linux-target> \
  --file ext/audio_rt/linux/adsp_linux_periodic_leaf_s.aln --emit-struct-defs \
  --out-obj <out>/adsp_linux_periodic_leaf_s.o --emit-header <out>/adsp_linux_periodic_leaf_s.h
build/alien --lib-dir lib --lib-dir ext/audio_rt/linux -O2 --strict-types --verify-ir --caps ffi,io,actors,try \
  --target <linux-target> --file <driver>.aln --out-obj <out>/driver.o

# For Android duplex, compile and link this leaf alongside the native, core, shim and FIFO leaves above.
duplex_externs=adsp_s_sh_aa_dup_xrun_step:2:gpr:0,adsp_s_sh_copy_u32:5:gpr:0,adsp_s_sh_aa_dup_cap_finish:8:gpr:0
duplex_externs=$duplex_externs,adsp_s_sh_aa_dup_cap_disconn:5:gpr:0,adsp_s_sh_deinterleave:4:gpr:0
duplex_externs=$duplex_externs,adsp_s_sh_aa_dup_chunk_ptrs:5:gpr:0,adsp_s_sh_zero_u32:3:gpr:0
duplex_externs=$duplex_externs,adsp_s_sh_interleave:4:gpr:0,adsp_s_sh_dup_far_finish:7:gpr:0,adsp_s_sh_aa_validate_cb:3:gpr:0
duplex_externs=$duplex_externs,adsp_s_sh_aa_dup_cb_gate:6:gpr:0,adsp_s_sh_duplex_cfg_ok:5:gpr:0
duplex_externs=$duplex_externs,adsp_s_sh_fifo_ok:6:gpr:0,adsp_s_sh_aa_dup_ctx_init:11:gpr:0
build/alien --alien-s --hidden --allow-fp-simd -O2 --verify-ir --target aarch64-linux-android --android-api 29 \
  --allow-extern-leaf "$duplex_externs" --file ext/audio_rt/android/adsp_aaudio_duplex_leaf_s.als \
  --out-obj <out>/adsp_aaudio_duplex_leaf_s.o --emit-header <out>/adsp_aaudio_duplex_leaf_s.h

# Generate the public AAudio headers side by side, for C and C++ alike.
build/alien-run ext/audio_rt/android/emit_adsp_aaudio_h.aln <out>/android/adsp_aaudio.h
build/alien-run ext/audio_rt/android/emit_adsp_aaudio_duplex_h.aln <out>/android/adsp_aaudio_duplex.h

# Then compile the shim against those headers, for example the Android duplex core:
aarch64-linux-android29-clang -std=c11 -O2 -Wall -Wextra -Werror \
  -I<out>/include-relative -I<out> -Iext/audio_rt -I<out>/android \
  -c ext/audio_rt/android/adsp_aaudio_duplex.c -o <out>/adsp_aaudio_duplex.o
# Compile the macOS arm64 AUv3 wrapper with its generated header.
xcrun --sdk macosx clang -arch arm64 -mmacosx-version-min=14.0 \
  -fobjc-arc -O2 -Wall -Wextra -Werror -I<out>/include-relative -I<out> -Iext/audio_rt \
  -c ext/audio_rt/apple/adsp_auv3.m -o <out>/adsp_auv3.o

# Link the wrapper, callback gate, and AUv3 leaves.
xcrun --sdk macosx clang -arch arm64 -mmacosx-version-min=14.0 \
  -dynamiclib -O2 -I<out>/include-relative -I<out> -Iext/audio_rt \
  <out>/adsp_auv3.o \
  ext/audio_rt/native/adsp_gate.c <out>/adsp_native_leaf_s.o <out>/adsp_native_core_leaf_s.o \
  <out>/adsp_plugin_leaf_s.o <out>/adsp_auv3_render_leaf_s.o \
  <out>/adsp_auv3_lifecycle_leaf_s.o <out>/adsp_auv3_objc_leaf_s.o -framework AudioToolbox \
  -framework AVFoundation -framework Foundation -o <out>/libadsp_auv3.dylib
```

The CoreAudio duplex engine is one Typed Alien-S object without a C file. It calls libc and the native C gate, so it
needs `--allow-extern-c`. Link it with `adsp_gate.c`, the FIFO leaf object and the shared leaves. This builds the Apple Silicon
macOS object. For iOS use `aarch64-apple-ios` and for iOS Simulator use `aarch64-apple-ios-sim`, both with
`--minos 17.0`.

```bash
out=build/coreaudio-duplex
mkdir -p "$out"
# The CoreAudio ABI tables are Alien data. This writes adsp_coreaudio.h and
# adsp_coreaudio_duplex.h into "$out" and "$out/apple"; nothing generated is checked in.
# The duplex view includes the generated FIFO header, so that goes into the same directory.
build/alien-run --lib-dir lib ext/audio_rt/apple/adsp_coreaudio_abi.aln "$out"
build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln "$out"
build/alien-run ext/audio_rt/native/emit_adsp_fifo_h.aln "$out/native/adsp_fifo.h"
ca_externs=adsp_s_sh_duplex_cfg_ok:5:gpr:0,adsp_s_sh_fifo_ok:6:gpr:0,adsp_s_sh_ca_bufs_check:6:gpr:0
ca_externs=$ca_externs,adsp_s_sh_ca_dup_cb_gate:4:gpr:0,adsp_s_sh_ca_ts_step:5:gpr:1,adsp_s_sh_val_fill:3:gpr:0
ca_externs=$ca_externs,adsp_s_sh_zero_u32:3:gpr:0,adsp_s_sh_dup_far_finish:7:gpr:0
ca_externs=$ca_externs,adsp_s_sh_ca_dup_send_acct:4:gpr:0,adsp_s_sh_interleave:4:gpr:0
build/alien --alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir \
  --target aarch64-apple-darwin --minos 14.0 --allow-extern-leaf "$ca_externs" \
  --file ext/audio_rt/apple/adsp_coreaudio_duplex_leaf_s.als \
  --out-obj "$out/adsp_coreaudio_duplex_leaf_s.o"
```

Compile the CoreAudio core shell and any C caller with `-I<out>/include-relative -I<out> -Iext/audio_rt`.
The generated views include the gate and FIFO headers as `"native/..."`, so they don't depend on where a build
staged them, and each view asserts every constant, struct size, alignment and field offset from the tables.

The shared kernel and plugin ABI is emitted from structured constant, record, field and function rows in
[`adsp_abi_gen.aln`](../ext/audio_rt/adsp_abi_gen.aln), not a checked-in C header. Generate it into a private include
root before compiling any audio C/C++ shim:

```bash
build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln <out>
```

Pass `-I<out>/include-relative` FIRST, before `-I<out>`, `-Iext/audio_rt` and every other `-I` directory,
to every C/C++ shim compile. The emitter creates the anchor as an empty directory: an unchanged
`../adsp_abi.h` include resolves through it to `<out>/adsp_abi.h`, while `-include adsp_abi.h` resolves
through `<out>`. A later anchor lets a stale header in another include directory's parent win instead.
Delete any stale checked-in `ext/audio_rt/adsp_abi.h` from overlay checkouts; quoted includes beside it
search the source directory before any `-I` option. No public headers or checkout trees need copying.
The emitter preserves the metadata contracts and pins every record's size, alignment and member offsets for
C11 and C++17 on 64-bit targets. Pointer-free event and note-map pins remain active on 32-bit targets
(the event alignment follows `double`); only pointer-bearing metadata records have 64-bit-only pins.
Directory and file write failures fail closed and name the target. Every standalone suite freshly generates its own header and
anchor inside its existing temporary directory, whose cleanup removes both.

For an out-of-tree C11 or C++17 include check without any platform SDK:

```bash
out=build/audio-abi
build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln "$out"
cc -std=c11 -fsyntax-only -I"$out/include-relative" -I"$out" -Iext/audio_rt \
  -include native/adsp_gate.h -x c /dev/null
clang -std=c++17 -fsyntax-only -I"$out/include-relative" -I"$out" -Iext/audio_rt \
  -include native/adsp_gate.h -x c++ /dev/null
```

`--hidden` matters. Without it the generated header drops the hidden-visibility pragma, and a shared plugin
grows PLT entries for leaves that should stay private. The shims include the generated headers with angle
brackets, so the C compiler only finds them on the include path you give it: a build that forgot the
`--emit-header` step stops with a missing-header error rather than picking up a stale copy that someone left
beside the sources. Keep one output directory per build and the parallel case takes care of itself, since two
builds never write the same header.

The Android SDK adapter is one Typed Alien-S object without a C file. It calls the NDK's C functions, so it needs
`--allow-extern-c`. Link it with the AAudio core and `libaaudio`. The object exports `adsp_aa_android_ops_init` and
`adsp_aa_android_ops_destroy` with default visibility, as the generated `adsp_aaudio.h` declares them. This adapter
supports only 64-bit Android (AArch64 and x86-64, API 29+); its LP64 operations table is not a 32-bit Android ABI.

```bash
build/alien --alien-s --hidden --allow-extern-c -O2 --verify-ir --target aarch64-linux-android --android-api 29 \
  --file ext/audio_rt/android/adsp_aaudio_host_leaf_s.als --out-obj <out>/adsp_aaudio_host_leaf_s.o
```

The host suite checks both SDK callback signatures independently and rejects a header that widens either callback's
frame count or error code to 64 bits. It also opens 96,000 Hz and 44,100 Hz streams and accepts opaque builder and
stream handles with bit 63 set. For a release or CI contract check, require the real NDK instead of an optional skip:

```bash
# Put the NDK's toolchains/llvm/prebuilt/linux-x86_64/bin on PATH first.
build/alien-run --lib-dir lib --lib-dir tests/audio_rt \
  tests/audio_rt/aaudio_host_leaf_s_test.aln --require-ndk
# Equivalent strict mode, also inherited by the audio_rt runner's child suites:
ALIEN_REQUIRE_NDK=1 build/alien-run --lib-dir lib --lib-dir tools/scripts \
  tests/audio_rt/run_audio_rt_tests.aln --filter aaudio --fast
```

`--require-ndk` or `ALIEN_REQUIRE_NDK=1` fails with exit 1 if `aarch64-linux-android29-clang` is absent. Without
strict mode, the suite reports that NDK check as `[SKIP]`, never as verified. The fake SDK contract still runs.

Windows is the exception, because its shims still default to C copies of the leaves (the CLAP adapter uses native
objects on every target). A default `_WIN32` build needs no generated leaf header, but still generates the shared ABI
and links one leaf object, the FIFO, which has no C version. The gate, hot-swap rack and WASAPI shim each define
`ADSP_WIN32_INLINE_LEAVES` before their first include, which turns on the inline leaf copies at the end of the
public header. Nobody else defines the macro, so a plain include of a public header stays clean C++17. Defining `ADSP_USE_WIN64_COFF_OBJ` instead turns the copies off
and includes the generated headers, so the build links real leaf objects compiled with
`--target x86-64-windows` and without `--hidden`, which COFF doesn't have. For WASAPI, build this leaf next to the native and core leaves, then compile
`adsp_wasapi.c` with `-DADSP_USE_WIN64_COFF_OBJ -I<out>/include-relative -I<out> -Iext/audio_rt`
(the anchor must be the first `-I` option) and link these three objects and the FIFO:

```bash
build/alien --alien-s -O2 --verify-ir --target x86-64-windows \
  --file ext/audio_rt/windows/adsp_wasapi_leaf_s.als \
  --out-obj <out>/adsp_wasapi_leaf_s.o --emit-header <out>/adsp_wasapi_leaf_s.h
# Generate adsp_native_leaf_s.h and adsp_native_core_leaf_s.h with their objects above,
# using x86-64-windows without --hidden; then compile the shim against all three.
build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln <out>
build/alien-run ext/audio_rt/native/emit_adsp_fifo_h.aln <out>/native/adsp_fifo.h
x86_64-w64-mingw32-gcc -std=c11 -O2 -DADSP_USE_WIN64_COFF_OBJ \
  -I<out>/include-relative -I<out> -Iext/audio_rt \
  -c ext/audio_rt/windows/adsp_wasapi.c -o <out>/adsp_wasapi.o
```

The C file compares each layout offset the leaf uses with that header, so a moved field stops the build. A
Linux build of the shim always needs the leaf: use a Linux target and add `--hidden`.

The Linux interposer is Typed Alien-S too: `adsp_rt_interpose_s.als` looks up the real symbols, decides what each
intercepted call does and defines the allocation and mutex functions. Alien-S leaves have no unwind tables, so
`adsp_rt_interpose.c` makes every call in which `pthread_cancel` may stop a thread, such as `read`, `poll` and `nanosleep`.
Destructors and cleanup handlers of a canceled thread then run as they do without the interposer. The C file has the full
build command at its top, and every build links it with the three Alien-S objects. Callers can force-include the public
header before it. An x86-64 comparison measured about 49 ns per outside-callback `malloc`/`free` pair, versus 25 ns with
the allocation functions in C (roughly 1.9x the time), and 76 ns versus 68 ns for a `read` that fails (1.1x). These
timings are development measurements of a test tool.

- **Lock-free callback gate, SPSC FIFOs & hot-swap rack
  (`ext/audio_rt/native/adsp_{gate,swap_rack}.{h,c}` + [`emit_adsp_fifo_h.aln`](../ext/audio_rt/native/emit_adsp_fifo_h.aln) + `lib/audio_rt/adsp_native_leaf_s.aln` +
  [`adsp_fifo_leaf_s.als`](../ext/audio_rt/native/adsp_fifo_leaf_s.als) +
  [`adsp_native_core_leaf_s.als`](../ext/audio_rt/native/adsp_native_core_leaf_s.als) +
  [`adsp_swap_rack_leaf_s.als`](../ext/audio_rt/native/adsp_swap_rack_leaf_s.als))**:
  single-word atomic `B | C | GAP` gate guaranteeing zero slab access after close-and-wait, single-producer
  pause/resume handshake, cache-line-padded SPSC audio FIFOs, and dual-slot lock-free hot-swap rack (`C11` &
  `C++17`). The core leaves own clock conversion, stats extremes,
  producer admission and updates, gate wait steps, slot reuse, abort, event fanout, the real-time
  entry state machine, and the smoothstep crossfade blend. C handles vtable calls, allocation and
  OS waits. On POSIX/mobile targets, link `adsp_native_leaf_s.o` and `adsp_native_core_leaf_s.o`
  with their generated headers as shown above (0 UND). Six public stats and producer APIs use
  default visibility in shared plugins. The internal leaves remain hidden. For ThreadSanitizer,
  build the core module with `--tsan-atomics`. Windows uses the C fallback unless
  `ADSP_USE_WIN64_COFF_OBJ` is defined.

  The whole rack is Typed Alien-S outside Windows. `adsp_swap_rack_leaf_s.o` exports the 11 functions
  of `adsp_swap_rack.h` with default visibility. It calls the kernels through their vtables, and
  `adsp_gate.c`, both leaf objects and libc as C functions. A ThreadSanitizer build adds `--tsan-atomics`.
  A host that runs under the Linux interposer enters its callback scope itself. With a kernel that
  does nothing, a 64-frame stereo block takes about 11 ns against 9 to 11 ns for the C it replaced on
  shared x86-64, pushing one event 16 ns against 10 to 11 ns, and a warm commit with the block that
  takes it 22 ns against 15 to 16 ns. `adsp_swap_rack.c` has code only for Windows, where C calls and
  callbacks have no COFF support yet. The core suite runs 16,000 random operations on both and requires the
  same statuses, kernel calls, rack state and output bits.

  `adsp_fifo_leaf_s.o` is the whole FIFO. It exports the six functions of the generated `adsp_fifo.h` with default
  visibility and calls nothing, so Windows links the same source as every other target. A transfer
  acquires the peer's index, copies up to two contiguous spans, and then publishes its own index with a
  release store. A null pop destination discards the spans. AddressSanitizer and ThreadSanitizer don't see
  the leaf's sample copies. `--tsan-atomics` shows ThreadSanitizer the index handshake, so races between the
  caller's own accesses still show. Tests compare the order of every index access on AArch64, relax
  each side of the handshake under ThreadSanitizer, and stop a copy halfway on a protected page to check that
  the index hasn't moved. ABI tests compare the FIFO, stats, producer gate and vtable layouts against the
  generated leaf headers.

  A push plus pop takes 1.0x to 1.9x the time of the C version with its `memcpy` (Clang 21 `-O2`,
  medians of 201 interleaved, unpinned rounds on shared x86-64): 25 vs 22 ns for one stereo frame, 59 vs 37 ns
  for 128, 179 vs 105 ns for 512, and 1.43 vs 1.45 us for 4,096. The copy moves 16 bytes at a time, where glibc's
  `memcpy` uses wider vectors.

  The blend comparison used fifteen interleaved unpinned
  rounds per size against the old C loop verbatim,
  post-fade assembly barrier and all, with channels on a 512-float stride. Weights are computed once in
  v128 registers for all channels instead of once per frame in scalar C, and the remainder under sixteen
  frames gets the same treatment, so short callbacks aren't a special slow case. A stereo crossfade takes
  0.91x, 0.64x, 0.51x, 0.46x and 0.40x of the old GCC time at 15, 31, 63, 64 and 256 frames, and fading
  15 of 64 frames takes 0.41x; Clang gives 1.04x, 0.75x, 0.60x, 0.55x and 0.48x, with 0.40x for the partial
  fade. Eight channels run between 0.31x and 0.64x with GCC and 0.34x and 0.97x with Clang over those
  sizes, and sixteen channels land near 0.04x to 0.12x, where the old frame-outer loop also thrashes the
  cache on the 2 KiB planar channel stride. A 512-frame crossfade takes 0.39x, 0.34x and 0.05x with GCC
  at stereo, eight and sixteen channels, and 0.47x, 0.41x and 0.04x with Clang. Only the smallest blocks
  lose, because the leaf validates its plan and channels where the old inline loop validated nothing:
  eight stereo frames take 1.09x (GCC) and 1.21x (Clang), and one frame takes about 19 ns against about
  6 ns, which a fade under four frames keeps as low as it can by skipping the vector constants entirely.
  Blocks of one to four frames are slower too, and so are short partial fades of three to seven frames
  inside eight to sixteen. They add 10 to 46 ns, which comes to as much as 5x for one frame across eight
  channels.
- **CoreAudio (`ext/audio_rt/apple/adsp_coreaudio*`)** provides a HAL / RemoteIO render shim and a
  full-duplex capture and render engine that pulls element 1 capture on the
  render clock, checks `mSampleTime` continuity, and drives the capture-validity bus into `W9`.
  No CoreAudio header is checked in: [`adsp_coreaudio_abi.aln`](../ext/audio_rt/apple/adsp_coreaudio_abi.aln) holds the
  constants, layouts and prototypes as structured tables and generates both C views into a build directory,
  with a compile-time assertion for every value. The suites' contract probes also pin the exact C type of
  every generated field, which size and offset alone can't do, and they check the views against the macros
  generated from the Typed Alien-S leaves. Each suite uses leaf headers generated for `aarch64-apple-darwin`
  and for `x86-64-linux`, and Clang reads the headers for the shipped targets when it's available. The
  duplex engine has no C file.
  [`adsp_coreaudio_duplex_leaf_s.als`](../ext/audio_rt/apple/adsp_coreaudio_duplex_leaf_s.als) exports the three
  functions of the generated duplex header with default visibility. It owns setup, allocation, gate entry and exit, admission, silencing,
  bus assembly, and the capture and kernel calls, and it calls the FIFO leaf and `adsp_gate.c` for the rest. Link its
  object alongside the shared leaves, with `--emit-leaf-sigs` on the shim leaf. The channel tables are on the callback's
  stack, so a callback allocates nothing. `ADSP_USE_RT_INTERPOSE` doesn't reach the engine, because a leaf can't
  make a call conditional: a host that runs under the RT interposer calls `adsp_rt_enter_callback` and
  `adsp_rt_leave_callback` around the render callback itself, as both test builds do.

  The Apple SDK adapter has no C file. It is
  [`adsp_coreaudio_host_leaf_s.als`](../ext/audio_rt/apple/adsp_coreaudio_host_leaf_s.als), which calls the AudioToolbox
  C functions and so needs `--allow-extern-c`, and one small module that names the platform's output component:
  `adsp_coreaudio_macos_leaf_s.als`, or `adsp_coreaudio_ios_leaf_s.als` for iOS and its Simulator. This builds the
  macOS arm64 objects:

  ```sh
  for leaf in adsp_coreaudio_host_leaf_s adsp_coreaudio_macos_leaf_s; do
    build/alien --alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir \
      --target aarch64-apple-darwin --minos 14.0 --file ext/audio_rt/apple/$leaf.als --out-obj $leaf.o
  done
  ```

  For iOS use `aarch64-apple-ios` and for iOS Simulator use `aarch64-apple-ios-sim`, both with `--minos 17.0`. Link both
  objects with the CoreAudio core and AudioToolbox. The adapter exports `adsp_ca_apple_ops_init` and
  `adsp_ca_apple_ops_destroy` with default visibility, as the generated CoreAudio header declares them.
  The host validates readback before starting the unit. The restart manager checks the returned
  status, sample rate and maximum slice after `create_and_start` and before opening the gate.

  The entire CoreAudio core (all 7 public `adsp_ca_*` functions of `adsp_coreaudio.h` plus its 7 hidden
  `adsp_s_cac_*` policy leaves) lives in verified Typed Alien-S
  ([`adsp_coreaudio_core_leaf_s.als`](../ext/audio_rt/apple/adsp_coreaudio_core_leaf_s.als)); there is no C
  shell file. It uses `--allow-extern-c` to call libc `calloc`/`free`, the shared native gate helpers, and
  kernel/platform function pointers, with zero `.data`, zero `.bss`, zero `.rodata`, and zero `.eh_frame`.
  Build the object with the same shared shim object as the duplex leaf:

  ```bash
  core_externs=adsp_s_sh_core_cfg_ok:5:gpr:0,adsp_s_sh_ca_bufs_check:6:gpr:0,adsp_s_sh_ca_cb_gate:5:gpr:0
  core_externs=$core_externs,adsp_s_sh_ca_ts_step:5:gpr:1,adsp_s_sh_core_val_prep:8:gpr:0
  core_externs=$core_externs,adsp_s_sh_slab_reusable:5:gpr:0,adsp_s_sh_ca_ctx_init:10:gpr:0
  build/alien --alien-s --hidden --allow-fp-simd --allow-extern-c -O2 --verify-ir \
    --target aarch64-apple-darwin --minos 14.0 --allow-extern-leaf "$core_externs" \
    --file ext/audio_rt/apple/adsp_coreaudio_core_leaf_s.als \
    --out-obj <out>/adsp_coreaudio_core_leaf_s.o --emit-header <out>/adsp_coreaudio_core_leaf_s.h
  ```

  Replace the target and drop `--minos` for Linux. Generate the CoreAudio views into the same directory
  and the shared ABI with `build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln <out>`. Pass
  `-I<out>/include-relative -I<out>` before every other include directory, including
  `ext/audio_rt`, to the C compiler. Link the object with the shim object (built with
  `--emit-leaf-sigs`) and the native gate object; no C core file is needed. The generated leaf
  header and the generated `adsp_coreaudio.h` also belong in one translation unit, because the leaf
  uses the public records and signatures directly. The suite compiles both headers together for
  x86-64 Linux, AArch64 Linux and Darwin, each target with a generated leaf header file of its own.
  It checks the exact type of every generated core field and pins every record size and field
  offset, so swapping two fields stops the build.

  A lifecycle run stays on the control thread's stack, exactly where the old shell kept it. That
  ordering matters when allocation fails: a restart stops and disposes the old unit first, then
  reports -7 when it can't allocate the new context, while a stop or destruction allocates nothing.
  The render callback allocates nothing either. It reads each descriptor list once, then fills its
  channel tables directly in the chunk loop, with no helper call per channel and no bypassed chunk
  leaf left behind. One pair of thirty-two-channel stack tables serves every stream. The verifier
  won't follow a stack table into a helper that writes it at a dynamic index, so sizing the tables
  to the stream would mean spelling the whole chunk loop out once per size, and the callback
  doesn't carry two copies of its loop.

  The callback costs 1.33x, 1.32x and 1.12x the deleted C version in one chunk, while eight
  chunks run 1.07x, 1.06x and 1.04x faster. Those ratios come from one pinned x86-64 CPU with an
  empty kernel, telemetry present and 512 frames, taking the median of six interleaved processes
  per side, where each process kept the best of seven runs of two million callbacks. Both versions
  used -O2, with Clang 21 for the old C shell, the same harness on either side, and each side's own
  shared shim object:

  - One 512-frame chunk takes 98.8 ns against 74.3 ns for one channel, 102.6 ns against 77.7 ns
    for stereo, and 253.1 ns against 226.3 ns for 32 channels. Typed Alien-S zeroes both
    256-byte tables on every admitted callback, which is the price a narrow stream pays for the
    single loop.
  - Eight 64-frame chunks take 138.3 ns against 148.6 ns, 160.1 ns against 169.3 ns, and
    846.8 ns against 882.2 ns, in the same channel order. The old shell paid a policy-leaf call
    for every chunk, which is why chunked callbacks still come out ahead here.
  - Code size isn't a win for the core itself. At -Os on x86-64 it's 1.50x the old pair, with
    8,824 B of `.text` against 5,865 B (4,034 B of policy leaf plus 1,831 B of Clang C shell). At
    -O2 it's 10,113 B against 6,798 B (4,725 B plus 2,073 B). The lifecycle dispatch and Alien-S
    bounds and provenance checks account for the growth. The C shell's 136 B of `.rodata` and
    464 B of `.eh_frame` are gone at both settings, and `.data` and `.bss` stay at zero. Deleting
    the bypassed chunk leaf shrinks the shared shim object in the other direction: 9,540 B to
    9,052 B of `.text` at -Os, and 11,205 B to 10,693 B at -O2.

  The native suite links a `--tsan-atomics` build of this core into its ThreadSanitizer mode, so
  TSan sees the atomics the core itself executes through its C11 hooks. The shared shim object
  links plain, so the counters its leaves add stay invisible, and plain loads and stores inside
  any Alien-S leaf aren't instrumented either. Its interposer mode wraps
  the render entry at link time, and a planted `calloc` in the admitted callback has to abort
  through that mode's own link command. Dropping the wrapper therefore fails the suite.
- **Android AAudio & Oboe (`ext/audio_rt/android/adsp_aaudio_duplex.c`, `adsp_oboe_host.hpp`)**: split `open_stream`/`start_stream` API-29 lifecycle manager, Oboe `AudioStreamDataCallback` + `AudioStreamErrorCallback` comparator adapter, and a full-duplex paired input/output restart unit with drift-controlled capture FIFO, bounded xrun drain, and exact frame-accounting conservation. [`adsp_aaudio_duplex_leaf_s.als`](../ext/audio_rt/android/adsp_aaudio_duplex_leaf_s.als) owns admission, the callback-private capture FIFO, and bus assembly. C keeps the SDK and kernel calls, gate entry and exit, and the far-end and send FIFOs, whose other end is on another thread.
  [`emit_adsp_aaudio_h.aln`](../ext/audio_rt/android/emit_adsp_aaudio_h.aln) and
  [`emit_adsp_aaudio_duplex_h.aln`](../ext/audio_rt/android/emit_adsp_aaudio_duplex_h.aln) write `adsp_aaudio.h`
  and `adsp_aaudio_duplex.h` to `<out>/android/`. Generate the shared ABI with
  `build/alien-run --lib-dir lib ext/audio_rt/adsp_abi_gen.aln <out>`, and compile with
  `-I<out>/include-relative -I<out> -Iext/audio_rt -I<out>/android` (anchor first): `-I<out>` resolves `android/`
  includes, `-Iext/audio_rt` resolves `native/` dependencies, and `-I<out>/android` resolves bare header names
  in the duplex C shell and Oboe host. The FIFO emitter above writes `adsp_fifo.h` to `<out>/native/`.
  The duplex header's size, alignment and field-offset assertions are 64-bit only. Its C++17 type checks live
  in the test suite, so the public header does not require C++ standard library headers.
  If you ship the native library, ship both public AAudio headers, the generated shared ABI header, and the
  generated `native/adsp_fifo.h` header with it.
  Build the Oboe adapter's policy object with `--alien-s --verify-ir --hidden` and
  `--emit-header adsp_oboe_host_leaf_s.h`. Add the generated header's directory to the C++ include path and
  link the object into the same executable or shared library as the adapter. The AAudio core now lives
  entirely in [`adsp_aaudio_core_leaf_s.als`](../ext/audio_rt/android/adsp_aaudio_core_leaf_s.als). Its hidden
  policy leaves still decide admission, chunking, negotiation and lifecycle steps, while the public half
  enters and leaves the gate, dispatches kernels and platform operations, runs hooks, and owns allocation,
  selector and replay handling, bounded stop waits, polling and destruction. The object exports 13 public
  functions and 27 hidden policy leaves.

  Channel tables live on the callback stack, so the real-time path allocates nothing and assumes no room
  past the public context. A start allocates one small control-thread block for its active and selected
  kernel tables, stream information and adopted vtable words, because the verifier couldn't follow spilled
  selector and replay callbacks beside large stack records. The leaf doesn't enter the optional RT
  interposer scope itself, since Typed Alien-S can't make that call conditional in the way the old
  preprocessor did. A host running under the interposer enters the scope first; the test build wraps both
  callback entry points at link time, and the Oboe Alien path enters it explicitly.
- **Plugin Formats, Win64 COFF & Cross-Pillar Bridges (`x64_obj_coff*.aln`, [`x64_audit_coff.aln`](../lib/audio_rt/x64_mods/x64_audit_coff.aln), `ext/audio_rt/{clap,apple,windows}`, [`os_media_bridge.aln`](../lib/audio_rt/os_media_bridge.aln), [`lib/browser/web_legacy_mods/web_audio_dsp.aln`](../lib/browser/web_legacy_mods/web_audio_dsp.aln))**:
  - Direct zero-clang Win64 ABI & COFF `.obj` emitter with `.pdata`/`.xdata` unwind generation, independent COFF decoder, software unwind walker, and fail-closed auditor (`audit-x64-coff`, CLI `--target coff`).
  - Real-time plugin and Windows shims: CLAP v1.2 adapter (`ext/audio_rt/clap/adsp_clap_adapter.{h,c}`,
    linked with `adsp_native_leaf_s.o` and `adsp_native_core_leaf_s.o`, the hidden Typed Alien-S
    [`adsp_plugin_leaf_s.aln`](../ext/audio_rt/native/adsp_plugin_leaf_s.aln) event-decode and unboxed `f64`
    clamp/MIDI-pitch/sample-rate leaves (compiled with `--allow-fp-simd`), and its own
    [`adsp_clap_leaf_s.aln`](../ext/audio_rt/clap/adsp_clap_leaf_s.aln) bounds, note-off drain, batch
    transitions. The [adapter policy](../ext/audio_rt/clap/adsp_clap_adapter_s.als) owns the render loop,
    event dispatch, dirty parameter replay, flush, and state transfers. The C boundary supplies the exact CLAP
    callback types, audio copies, allocation and host/kernel calls), Apple AUv3 adapter
    (`ext/audio_rt/apple/adsp_auv3.m`, with the portable C header emitted by
    [`adsp_auv3_abi.aln`](../ext/audio_rt/apple/adsp_auv3_abi.aln)). The generated header contains
    only declarations, and builds pass `-I<out>/include-relative -I<out> -Iext/audio_rt`. Link
    `adsp_auv3_lifecycle_leaf_s.o` from [the lifecycle leaf](../ext/audio_rt/apple/adsp_auv3_lifecycle_leaf_s.als) for allocation,
    lock-free callback admission, and teardown. Compiling `adsp_auv3.m` also requires the generated
    `adsp_auv3.h` and `adsp_auv3_objc_leaf_s.h` on the include path and linking requires `adsp_auv3_objc_leaf_s.o`
    from [the wrapper leaf](../ext/audio_rt/apple/adsp_auv3_objc_leaf_s.aln), which now owns adapter creation,
    allocation and parameter dispatch, and the whole admitted render callback: frame admission, input pull
    acceptance, the bounded event prefix, rendering, and success-only output writeback. Objective-C keeps the
    SDK objects, the gate span, and two hidden thunks that invoke the pull block and read one event-union
    member, because the SDK compiler should decide where a flexible MIDI payload lives. AUv3 also uses the
    Typed Alien-S render machine in
    [`adsp_plugin_leaf_s.aln`](../ext/audio_rt/native/adsp_plugin_leaf_s.aln), and the symbol-audited
    render bridge itself, with its callback gate, kernel calls, call state, event and buffer views,
    checked transfers and context bookkeeping, in
    [`adsp_auv3_render_leaf_s.als`](../ext/audio_rt/apple/adsp_auv3_render_leaf_s.als), with zero
    ObjC/ARC/Swift/heap/lock symbols on the audio thread. The current Objective-C adapter was compiled
    and checked with Clang against stub headers on Linux only. It has not been built with the Apple SDK
    or run on a device since its adapter moved to the heap. That check needs a macOS host with Xcode
    (`xcrun`). The Windows WASAPI exclusive/shared shim is in
    `ext/audio_rt/windows/adsp_wasapi.{h,c}`, with its state and decisions in
    [`adsp_wasapi_leaf_s.als`](../ext/audio_rt/windows/adsp_wasapi_leaf_s.als).
    Build `adsp_clap_adapter_s.als` with `build/alien --alien-s -O2 --verify-ir --hidden --allow-fp-simd --allow-extern-leaf adsp_clap_invoke:6:gpr:0:b1,adsp_s_plg_clap_ev_decode:4:gpr:0:b5,adsp_s_plg_midi_pitch:2:fp:1,adsp_s_clap_find_param_slot:3:gpr:0:b1,adsp_s_clap_param_store_slot:6:gpr:0:b5,adsp_s_clap_clamp_bits:4:gpr:0,adsp_s_clap_fill_param_ev:6:gpr:0:b1,adsp_s_clap_voice_step:6:gpr:0:b5,adsp_s_clap_alloc_voice:3:gpr:0:b1,adsp_s_clap_midi_hz_bits:1:gpr:0,adsp_s_clap_note_on_evs:6:gpr:0:b5,adsp_s_clap_voice_commit_on:5:gpr:0:b1,adsp_s_clap_match_note:5:gpr:0:b1,adsp_s_clap_note_mask_evs:6:gpr:0:b5,adsp_s_clap_suffix_note_off:5:gpr:0:b1,adsp_s_clap_first_event:3:gpr:0,adsp_s_clap_chunk_due:8:gpr:0:b5,adsp_s_clap_suffix_plan:3:gpr:0:b2,adsp_s_clap_ev_action:3:gpr:0:b2,adsp_s_clap_state_pack:6:gpr:0:b21,adsp_s_clap_state_hdr_ok:4:gpr:0,adsp_s_clap_state_apply:6:gpr:0:b21,adsp_s_clap_gate_id:3:gpr:0:b1 --target x86-64-linux --file ext/audio_rt/clap/adsp_clap_adapter_s.als --out-obj adsp_clap_adapter_s.o --emit-header adsp_clap_adapter_s.h` and emit
    `adsp_clap_adapter_s.h` beside its object. The
    [build helper](../tests/audio_rt/clap/clap_adapter_build.aln) pins the complete
    `--allow-extern-leaf` list and shows how to select the SysV/AAPCS64 or Win64 signature format.
    Compile the native, plugin and CLAP policy dependencies with `--emit-leaf-sigs`. Compile
    `adsp_clap_adapter.c` and the shared gate with the generated headers on the include path and link the
    policy and dependency objects. On Win64, use `--target x86-64-windows` without `--hidden`. Both gate
    build modes link the same compiled CLAP policies.

    The earlier 0.12 to 0.15 us (0 events) and 4.9 to 7.3 us (256 events) figures are withdrawn: they do not reproduce at 4,096 stereo frames through a copying kernel. On this host a stereo memcpy copy alone takes 0.0126 us at 128 frames, 0.0238 us at 256, 0.0469 us at 512 and 0.7177 us at 4,096 frames (GCC 14.4.1 -O2, median of 25 rounds of 10,000 copies on unpinned x86-64 Linux), so 0.12 us fits only small blocks without a 4,096-frame copy. The verified 4,096-frame totals are in the table below.

    Chunk zero fetches prefix headers in host order and dispatches its events inline. Single-chunk
    calls skip the timestamp cache. For split blocks, the adapter stores clamped times in a 1 KiB
    stack array. The second chunk builds a bounded 2 KiB queue of deferred indices, ordered by
    chunk and then original index. Monotone chunk numbers need no sort. Unsorted input uses
    in-place heapsort. One leaf call per later chunk advances the queue, and the adapter asks
    the host for a deferred header again only in its due chunk.

    Each shape processed 4,096 stereo frames through a copying kernel with parameter events
    spread evenly over the block. The GCC 14.4.1 and Clang 23.1.3 `-O2` runs used 25 interleaved
    rounds on unpinned x86-64 Linux with matching callback checksums. The measurements compare the
    original C with the first version of the Typed Alien-S event scheduler.
    - 0 events / 1 chunks: GCC 2.7824 to 2.7837 us (+0.05%), Clang 2.7799 to 2.7755 us (-0.16%).
    - 16 events / 1 chunks: GCC 3.1051 to 3.1295 us (+0.79%), Clang 3.1080 to 3.1145 us (+0.21%).
    - 16 events / 64 chunks: GCC 4.7246 to 3.7769 us (-20.06%), Clang 4.8058 to 4.1033 us (-14.62%).
    - 32 events / 16 chunks: GCC 3.5404 to 3.0180 us (-14.76%), Clang 3.4193 to 3.0929 us (-9.55%).
    - 256 events / 1 chunks: GCC 7.7516 to 8.3814 us (+8.12%), Clang 7.7154 to 7.9701 us (+3.30%).
    - 256 events / 4 chunks: GCC 8.6822 to 8.8309 us (+1.71%), Clang 8.2832 to 8.7754 us (+5.94%).
    - 256 events / 64 chunks: GCC 40.1904 to 9.7933 us (-75.63%), Clang 35.2432 to 10.4293 us (-70.41%).
  - Strictly opt-in zero-core-bloat bridges for AlienOS ([`adsp_os_media_gate_leaf_s.als`](../ext/audio_rt/native/adsp_os_media_gate_leaf_s.als), and `lib/audio_rt/os_media_bridge.aln` with a Boehm-fenced seqlock and revocation-safe 4-slot SPSC ring). Build the leaf source once with `--alien-s --hidden --allow-extern-c --allow-fp-simd -O2 --verify-ir`, and add `--emit-header <out>/adsp_os_media_gate_leaf_s.h --emit-struct-defs` for a C11 and C++17 header with every struct and function. Compared with the removed hand-written `adsp_os_media_gate.h`, the generated header has six C API differences (the object ABI is unchanged): (1) no `ADSP_OS_MEDIA_*` macros (`adsp_os_media_permit_read_snapshot` and `adsp_os_media_permit_read_valid` return boolean 1 for valid/success and 0 for any failure including bad arguments, bounded at 64 seqlock retry attempts; `ring_init` returns 0 or -1 (bad argument); `ring_produce` and `ring_produce_ex` return 0, 1 or 2 (permit failure before or after the copy), 3 (ring full), or -1 (bad argument); `ring_consume` returns 0, 1 (permit failure), 4 (ring empty), or -1 (bad argument); `consume_and_process` returns 0, 1 (permit failure), 4 (ring empty), or -1 (bad argument or non-zero kernel callback return, zeroing outputs); ring capacity is 4 slots and max block length is 960 frames); (2) shared words are plain `uint64_t` rather than `_Atomic uint64_t`, so C code should access them through the functions or `__atomic` builtins; (3) `struct adsp_os_media_ring.slots` is typed as raw bytes (`uint8_t slots[15456]`) instead of `struct adsp_os_media_block slots[4]`; (4) `adsp_os_media_consume_and_process` takes `float *far_end` without `const`; (5) its kernel callback parameter has type `int32_t (*)(void *, void * const *, void * const *, uint32_t)` instead of `int32_t (*)(void *, const float *const *, float *const *, uint32_t)` (so `adsp_kernel_vtable.process` is not directly assignable without a wrapper or cast); and (6) the `adsp_os_media_process_fn` and `adsp_os_media_hook_fn` typedef names are omitted in favor of inline function-pointer parameters. The gate has no C file: the object exports all eleven public functions with default visibility, has no other global symbol and links on its own. Two of them call the embedder's hooks and kernel through typed C callbacks. On an unpinned x86-64 Linux host, the median cost of `adsp_os_media_consume_and_process` with a trivial kernel rose from 0.30 us in C to 1.15 us per 960-frame block, which holds 20 ms of audio. Alien-S zeroes both stack buffers first, and the verifier bounds indexed stack stores only for integers. `adsp_os_media_ring_produce_ex` (0.16 us) and `adsp_os_media_ring_consume` (0.21 us) stayed within 4%. AlienBrowser lowers `AudioContext` subgraphs into audited Wasm32 modules with `lib/browser/web_legacy_mods/web_audio_dsp.aln`. AlienGames has a [spatial audio demo](../examples/games/spatial_audio_demo.aln).
- **Web AudioWorklet ([`ext/audio_rt/web/`](../ext/audio_rt/web/README.md))**: COOP/COEP `SharedArrayBuffer`
  and MessagePort single-grant processors (`adsp_processor.mjs`) with zero-GC dual-slot latency-compensated
  raised-cosine hot-swap and shared-mode SAB event mirroring, main-thread retirement controller, and
  `[2^23, 2^24)` generation-tagged `CaptureController`
  ([`adsp_main.mjs`](../ext/audio_rt/web/adsp_main.mjs)) verified with zero GC collections over `10^6`
  quanta under `node --trace-gc` AND live real-browser Apple WebKit (`WKWebView` AudioWorklet + hot-swap +
  Web Worker Opus/WAV/FLAC E2E + iOS 26.2 Simulator Mobile Safari).

The AUv3 render machine checks the address gap for each input or output copy and routes overlapping spans
to memmove. Disjoint copies validate the span lengths before the vector loop and use `slice-memcpy!` for the tail.
On an unpinned Linux x86-64 host, 18 interleaved rounds measured median time per stereo callback against the
previous C transfers using a simple gain kernel. In-place mode passes the scratch buffers directly.
Apple arm64 is the deployment target and was not timed.

- **Separate buffers**, C baseline to Typed Alien-S, in ns/callback at 64, 256, 512 and 1024 frames respectively.
  279.40 to 302.90 (+8.4%), 502.90 to 541.45 (+7.7%), 785.55 to 866.95 (+10.4%), and 1371.60 to 1538.05 (+12.1%).
- **In-place buffers** at the same frame counts. 237.05 to 242.95 (+2.5%), 438.50 to 444.20 (+1.3%),
  706.15 to 712.75 (+0.9%), and 1250.20 to 1254.80 (+0.4%).
- **Overlapping output buffers** at the same frame counts. The 8-byte `slice-memmove!` increased callback
  time by 13%, 23%, 28%, and 33% with the simple gain kernel (+19% to +30% at 512 and 1024 frames with an empty kernel).

---

## Running Tests and Verification

```bash
# Pure dependency-light audio_rt suites (39 suites, --strict-types --caps none -O2)
build/alien-run --lib-dir lib tests/run_pkg_test.aln audio_rt

# Full audio_rt runner (87 suites: 39 pure and 48 effectful + Lean 4 gate over 175 theorems; make verify-audio-rt adds the source faults; pass --fast to skip long parity runs)
make test-audio-rt

# Run the AAudio duplex leaf differential suite by itself
build/alien --lib-dir lib --lib-dir tests/audio_rt --file tests/audio_rt/android/aaudio_duplex_leaf_s_test.aln --run main -O2

# Run the OS media gate differential suite by itself
build/alien --lib-dir lib --lib-dir tests/audio_rt --file tests/audio_rt/studio/os_media_gate_leaf_s_test.aln --run main -O2

# Lean 4 certificate and helper proof gate only (fails closed without lean)
make verify-audio-rt

# Regenerate or check freshness of audio_rt Light/Dark SVG charts
build/alien-run --lib-dir lib bench/audio_rt/gen_charts.aln --check
```

See [`docs/designs/audio/alien-audio-dsp-design.md`](designs/audio/alien-audio-dsp-design.md) for the complete architecture specification and [`bench/audio_rt/README.md`](../bench/audio_rt/README.md) for benchmark methodology, tier definitions, and comparator reproduction commands.

## Architecture & Historical Design Docs

- Core & follow-up design specs: [`alien-audio-dsp-design.md`](designs/audio/alien-audio-dsp-design.md), [`alien-audio-dsp-phase2-design.md`](designs/audio/alien-audio-dsp-phase2-design.md), and [`alien-audio-dsp-phase3-design.md`](designs/audio/alien-audio-dsp-phase3-design.md)
