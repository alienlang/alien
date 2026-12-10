# Alien Real-Time Audio DSP (`audio_rt`) Guide

`audio_rt` is Alien's zero-allocation, zero-GC, formally certified real-time audio DSP compiler and runtime library. Audio graphs compile from pure Alien (`lib/audio_rt/`) into deterministic, bounded-work ADSP IR and emit freestanding native artifacts directly across four backends with zero runtime dependencies:

- **Direct AArch64 NEON (`audio_rt.emit_a64`)**: freestanding `arm64` Mach-O (macOS 14+, iOS 17+, iOS Simulator 17+) and ELF64 (Android API 29+) relocatable objects with structured linear-scan register allocation (`audio_rt.a64_regalloc`), pure-NEON denormal/NaN guarding, and fail-closed decoded section 6.5/6.6 verification (`audio_rt.a64_audit`).
- **Direct `wasm32` SIMD128 (`audio_rt.emit_wasm`)**: zero-import WebAssembly SIMD128 modules in both `shared` (`SharedArrayBuffer` atomics) and `unshared` (MessagePort single-grant) AudioWorklet variants with fail-closed decoded verification (`audio_rt.wasm_audit`).
- **Freestanding C11 (`audio_rt.emit_c11`)**: portable `-ffreestanding -fno-builtin` C11 fallback with `vector_size(16)` SIMD and zero libc calls (`nm -u` = 0 undefined symbols).
- **Exact Reference Oracle (`audio_rt.eval`, `audio_rt.sched`)**: pure Alien evaluator with correctly rounded IEEE-754 binary32/64 arithmetic and double-rounding-free `fma`, serving as the 0-ULP bit-exact oracle for every backend.

## Architecture and Safety Guarantees

- **Zero heap allocation, zero locks, zero syscalls on the audio thread**: every kernel operates on a single caller-provided, 128-byte aligned, prefaulted slab (`slab_bytes`, `slab_align`). Verified under Linux `LD_PRELOAD` RT interposer (`ext/audio_rt/linux/adsp_rt_interpose.c`), Valgrind memcheck, trap-mode UBSan, ASan+UBSan, and TSan.
- **Static bounds, alignment, recurrence guards, and work ceilings**: `audio_rt.bounds`, `audio_rt.check`, `audio_rt.guards`, and `audio_rt.work` prove every memory access in bounds, every cyclic float state guarded and denormal-flushed, and every callback strictly bounded by `W_max` IR ops.
- **Lean 4 formal verification (`make verify-audio-rt`)**: 194 verified Lean 4 theorems (0 `sorry`, 0 `sorryAx`) across `bench/verify/audio_rt/AdspCertificates.lean` (151 shared-model + per-kernel `layout_ok`/`access_in_bounds`/`work_bound` certificates), `bench/verify/audio_rt/AdspHelpers.lean` (16 mechanically extracted `audio_rt.voice_alloc` proofs), and `bench/verify/audio_rt/AdspWave345.lean` (27 frozen-contract transition-system and bounds proofs covering AArch64 register allocation, SIMD FFT/convolution/3-band DCT, Freeverb, u32-wrapping SPSC FIFO, full-duplex callback conservation + bounded xrun drain, and W9 AEC state bounds).
- **Decoded object auditors**: every emitted AArch64 ELF64/Mach-O and `wasm32` binary is decoded and checked fail-closed against a closed opcode allowlist, AAPCS64 frame/register invariants (`x18` untouched, `x29` frame records intact for macOS `SIGPROF` profiling), and interval-dataflow slab bounds before bytes are returned.

## Built-In Node and Workload Catalog

- **Core (Wave 1, `lib/audio_rt/graph.aln`, `lower.aln`, `kernels_w1.aln`)**: gain, mix, pan, DC blocker, one-pole smoother, TDF-II biquad with dual-instance crossfade bank updates (`W1`), topology-preserving state-variable filter (`W2`), integer and fractional delay lines with graph-level delayed feedback cycles.
- **Synthesis and Dynamics (Wave 2, `nodes_synth.aln`, `nodes_dyn.aln`, `voice_alloc.aln`, `kernels_w2.aln`)**: PolyBLEP saw/square, triangle, polynomial sine, xorshift32 noise, 4-stage ADSR, Padé tanh waveshaper, 64-voice SIMD128 polyphonic synth (`W3`), lookahead dB-domain compressor + brickwall peak limiter (`W6`), and binary64 peak/RMS meter.
- **Spectral and Reverb (Wave 4, `nodes_fft.aln`, `nodes_spectral.aln`, `nodes_reverb.aln`, `kernels_w4.aln`)**:
  - Mixed-radix SIMD128 FFT/IFFT for all power-of-two lengths `64..4096` (radix-4 stages plus at most one radix-2 stage, precomputed `KConst` twiddles and permutations, verified against `lib/fft.aln` in `f64`).
  - 50% overlap-add periodic sqrt-Hann STFT (`< 1e-5` COLA reconstruction error).
  - `W4`: 1.0 s stereo uniformly partitioned convolution reverb (`48 kHz`, `375 x 128`-frame partitions, `latency_frames = 128`, 2-in-1 stereo 256-pt FFT/IFFT, transposed `[j][slot]` FDL with 4 live `TF32x4` register accumulators, `< 2e-5` error vs `lib/dsp_spectral.aln`).
  - Streaming log-mel filterbank (`512`-pt FFT, arbitrary `hop >= n_mels` including 10 ms `hop = 160` @ 16 kHz, `< 1e-6` active-band parity vs `lib/dsp_spectral.aln`).
  - `W5`: Stereo Freeverb algorithmic reverb (16 damped combs + 8 series allpasses, matching JUCE `Reverb` 48 kHz tuning) and `W10a` music chain (64-voice synth + SVF -> Freeverb -> lookahead limiter).
- **Voice Processing (Waves 4 & 5, `nodes_vad*.aln`, `nodes_ns*.aln`, `nodes_agc.aln`, `nodes_aec.aln`, `kernels_w5.aln`)**:
  - `W7` WebRTC VAD port (`lib/audio_rt/nodes_vad.aln`, `nodes_vad_resamp.aln`): 100.00% bit-exact frame-decision agreement across 6,400 frames (all 4 rates `8/16/32/48 kHz` x all 4 modes `0..3`) against upstream `webrtc-audio-processing 1.3`.
  - `W8` WebRTC NoiseSuppressor + 32 kHz 2-band QMF & 48 kHz 3-band polyphase DCT filter bank (`nodes_ns*.aln`): `88.10-119.03 dB` difference SNR across all 12 rate/level configs (`16/32/48 kHz` x `6/12/18/21 dB`, threshold `>= 60 dB`).
  - WebRTC AGC2 components (`nodes_agc.aln`): `NoiseLevelEstimator`, `AdaptiveModeLevelEstimator`, `SaturationProtector`, `AdaptiveDigitalGainApplier`, and `Limiter`, achieving `105.10-106.94 dB` difference SNR across `16/32/48 kHz` (threshold `>= 60 dB`).
  - `W9` Full-duplex PFDAF Acoustic Echo Canceller (`nodes_aec.aln`): 12-partition overlap-save NLMS with partition-0 causal projection, Benesty NCC double-talk detector, capture-validity freeze, and unity-bypass Wiener residual echo suppressor (`27.11 dB` far-end ERLE, `27.18 dB` double-talk SI-SDR).
  - `W10b` Voice Component Chain (`kernels_w5.aln`): 10 ms `VAD + NS + AGC2` at 16, 32, and 48 kHz.
  - Upstream BSD-3-Clause licenses and WebRTC PATENTS grant are retained verbatim in [`lib/audio_rt/THIRD_PARTY_NOTICES.md`](../lib/audio_rt/THIRD_PARTY_NOTICES.md).

## Emitting Certified Kernel Bundles

Use [`examples/audio_rt/emit_kernel.aln`](../examples/audio_rt/emit_kernel.aln) to emit audited release artifacts with SHA-256 manifests and standalone `.cert.lean` files:

```bash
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
- **Web AudioWorklet (`ext/audio_rt/web/`)**: COOP/COEP `SharedArrayBuffer` and MessagePort single-grant processors (`adsp_processor.mjs`), main-thread retirement controller, and `[2^23, 2^24)` generation-tagged `CaptureController` (`adsp_main.mjs`) verified with zero GC collections over `10^6` quanta under `node --trace-gc`.

## Benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio-rt-mac-dark.svg">
  <img alt="Alien Audio DSP Apple M4 Pro Direct NEON vs JUCE 8.0.6" src="assets/bench/audio-rt-mac-light.svg" width="390">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio-rt-voice-dark.svg">
  <img alt="Alien Audio DSP Spectral and Voice Performance" src="assets/bench/audio-rt-voice-light.svg" width="390">
</picture>

- **Live Apple M4 Pro `[MAC]` highlights (`bench/audio_rt/results_mac_a64.json`, 48 kHz / 128 frames, 0-ULP vs reference)**:
  - `W1 biquad8`: `1.95 us` direct NEON (`1,365x` RT, `1.84x` faster than JUCE 8.0.6 `3.59 us`).
  - `W2 svf16`: `0.98 us` direct NEON (`2,709x` RT, `2.10x` faster than JUCE 8.0.6 `2.06 us`, `1.35x` faster than C++ scalar).
  - `W6 comp_lim`: `3.64 us` direct NEON (`733x` RT, `1.30x` faster than JUCE 8.0.6 `4.75 us`).
  - `W3 synth64`: `27.00 us` direct NEON (`98.8x` RT, Mach-O `15,296 B`).
- **Wave 4/5 Spectral & Voice highlights (`bench/audio_rt/results_w45.json`, `[LINUX]` C11 / `[ENGINE]` Node V8 `wasm32`)**:
  - `W8 NS 16 kHz`: `4.80 us` Alien C11 (`2,085x` RT, `1.10x` faster than WebRTC 1.3 `5.29 us`; `10.52 us` in `wasm32`).
  - `W10b Voice 16 kHz`: `8.29 us` Alien C11 (`1,206x` RT) vs WebRTC 1.3 `8.34 us` (parity; `38.59 us` in `wasm32`).
  - `W4 1s Stereo Conv`: `38.05 us` Alien C11 (`70.1x` RT) and `41.20 us` in direct `wasm32` SIMD128 (`64.7x` RT).
  - `W5 Stereo Freeverb`: `18.37 us` Alien C11 (`145x` RT) and `18.69 us` in `7.7 KB` direct `wasm32` (`143x` RT).
  - `W9 AEC 16 kHz`: `3.89 us` Alien C11 (`2,059x` RT) and `7.30 us` in `31.9 KB` direct `wasm32` (`1,096x` RT).

## Running Tests and Verification

```bash
# Pure dependency-light audio_rt suites (24 suites, --strict-types --caps none -O2)
build/alien-run --lib-dir lib tests/run_pkg_test.aln audio_rt

# Full audio_rt runner (all pure + effectful oracle/parity/duplex/fuzz suites + Lean 4 gate)
make test-audio-rt

# Lean 4 certificate and helper proof gate only (fails closed without lean)
make verify-audio-rt

# Regenerate or check freshness of audio_rt Light/Dark SVG charts
build/alien-run --lib-dir lib bench/audio_rt/gen_charts.aln --check
```

See [`docs/ALIEN-AUDIO-DSP-DESIGN.md`](ALIEN-AUDIO-DSP-DESIGN.md) for the complete architecture specification and [`bench/audio_rt/README.md`](../bench/audio_rt/README.md) for benchmark methodology, tier definitions, and comparator reproduction commands.
