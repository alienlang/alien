# Alien Real-Time Audio DSP (`audio_rt`) Guide

`audio_rt` is Alien's zero-allocation, zero-GC, formally certified real-time audio DSP compiler and runtime library. Audio graphs compile from pure Alien (`lib/audio_rt/`) into deterministic, bounded-work ADSP IR and emit freestanding native artifacts directly across five backends with zero runtime dependencies:

<p align="center">
  <img src="assets/alien-audio-dsp-showcase.gif" alt="AlienAudio Real-Time DSP Studio Showcase GIF" width="640"><br>
  <em><a href="https://alienlang.github.io/alien/audio/">Live AudioWorklet DSP Studio</a> showcase (19 audited direct <code>wasm32</code> SIMD128 AudioWorklet modules + 2 pure-Alien Web Worker Wasm utilities: 64-voice synth, 4-op FM synth, 2D wavetable synth, 16-grain granular engine, 4-pole ZDF ladder, 2x oversampled tape saturator, shimmer delay, 8-band EQ, 13.3 KB 1s dynamic convolver, 5.5 KB Freeverb, 17.5 KB 3D Binaural HRTF, 23.4 KB STFT Phase-Vocoder, 11.6 KB 3-band LR4 Multiband Comp, 29.7 KB Neural RNN-VAD, 98.9 KB gz Neural RNNoise Denoiser, W8 NS, Dual-Filter W9 AEC, Opus audition, and WAV/FLAC export; built via <code>examples/audio_rt/studio/publish_pages.aln</code>).</em>
</p>

- **Direct x86-64 AVX2/FMA (`audio_rt.emit_x64`)**: zero-clang freestanding ELF64 `EM_X86_64` relocatable objects with 12-register XMM linear-scan allocation (`audio_rt.x64_regalloc`), VEX memory-operand folding, pure-AVX2/FMA denormal/NaN guarding, cached baseline-SSE2 CPUID/XGETBV dispatcher, and path-sensitive fail-closed decoded section 6.5/6.6 verification (`audio_rt.x64_audit`, `audio_rt.x64_audit_c11`), sweeping 4/4 native workloads vs bare C++ `-O3` (`W1_biquad8` `1.04` vs `2.34 us` scalar / `2.18 us` `-ffast-math`, `W2_svf16` `1.20` vs `1.56 us` SIMD / `1.29 us` `-ffast-math`, `W3_synth64` `18.70` vs `36.96 us` SIMD / `31.90 us` `-ffast-math`, and `W6_comp_lim` `5.01` vs `6.00 us` scalar) with 0-ULP parity across core, voice, neural, and spatial kernels (plus Win64 COFF, CLAP v1.2, AUv3, WASAPI, and pure-Alien RFC 6716 Opus).
- **Direct AArch64 NEON (`audio_rt.emit_a64`)**: freestanding `arm64` Mach-O (macOS 14+, iOS 17+, iOS Simulator 17+) and ELF64 (Android API 29+) relocatable objects with structured linear-scan register allocation (`audio_rt.a64_regalloc`), pure-NEON denormal/NaN guarding, and fail-closed decoded section 6.5/6.6 verification (`audio_rt.a64_audit`).
- **Direct `wasm32` SIMD128 (`audio_rt.emit_wasm`)**: zero-import WebAssembly SIMD128 modules in both `shared` (`SharedArrayBuffer` atomics) and `unshared` (MessagePort single-grant) AudioWorklet variants with fail-closed decoded verification (`audio_rt.wasm_audit`).
- **Freestanding C11 (`audio_rt.emit_c11`)**: portable `-ffreestanding -fno-builtin` C11 fallback with `vector_size(16)` SIMD and zero libc calls (`nm -u` = 0 undefined symbols).
- **Exact Reference Oracle (`audio_rt.eval`, `audio_rt.sched`)**: pure Alien evaluator with correctly rounded IEEE-754 binary32/64 arithmetic and double-rounding-free `fma`, serving as the 0-ULP bit-exact oracle for every backend.

## Architecture and Safety Guarantees

- **Zero heap allocation, zero locks, zero syscalls on the audio thread**: every kernel operates on a single caller-provided, 128-byte aligned, prefaulted slab (`slab_bytes`, `slab_align`). Verified under Linux `LD_PRELOAD` RT interposer (`ext/audio_rt/linux/adsp_rt_interpose.c`), Valgrind memcheck, trap-mode UBSan, ASan+UBSan, and TSan.
- **Static bounds, alignment, recurrence guards, and work ceilings**: `audio_rt.bounds`, `audio_rt.check`, `audio_rt.guards`, and `audio_rt.work` prove every memory access in bounds, every cyclic float state guarded and denormal-flushed, and every callback strictly bounded by `W_max` IR ops.
- **Lean 4 formal verification (`make verify-audio-rt`)**: 237 verified Lean 4 theorems (0 `sorry`, 0 `sorryAx`) across `bench/verify/audio_rt/AdspCertificates.lean` (151 shared-model + per-kernel `layout_ok`/`access_in_bounds`/`work_bound` certificates), `bench/verify/audio_rt/AdspHelpers.lean` (16 mechanically extracted `audio_rt.voice_alloc` proofs), `bench/verify/audio_rt/AdspWave345.lean` (27 frozen-contract transition-system and bounds proofs covering AArch64 register allocation, SIMD FFT/convolution/3-band DCT, Freeverb, u32-wrapping SPSC FIFO, full-duplex callback conservation + bounded xrun drain, and W9 AEC state bounds), `bench/verify/audio_rt/AdspPhase2.lean` (23 proofs covering whole-step `SFor` interchange and disjoint `KState` indexing, x86-64 AVX2/FMA register allocator / `MXCSR = 0x1F80` / ISA-probe bounds, RNN-VAD 480-pt FFT / LUT / Dense-GRU / cepstral-ring bounds, and binaural HRTF / STFT Phase-Vocoder / 3-band LR4 multiband latency invariants), and `bench/verify/audio_rt/AdspPhase3.lean` (20 frozen-contract Init-only proofs covering Phase 3 `int8` `KConst` packing/unpacking, RNNoise/Opus `eBands`/Kaiser FIR correspondence, and Win64 COFF prologue invariants).
- **Decoded object auditors**: every emitted x86-64 ELF64, AArch64 ELF64/Mach-O, and `wasm32` binary is decoded and checked fail-closed against a closed opcode allowlist, ABI frame/register invariants (`MXCSR = 0x1F80` + `vzeroupper` + zero red-zone on x86-64; `x18` untouched + `x29` frame records intact on AArch64), and slab/relocation bounds before bytes are returned.

## Built-In Node and Workload Catalog

- **Core (`lib/audio_rt/graph.aln`, `lower.aln`, `kernels_w1.aln`)**: gain, mix, pan, DC blocker, one-pole smoother, TDF-II biquad with dual-instance crossfade bank updates (`W1`), topology-preserving state-variable filter (`W2`), integer and fractional delay lines with graph-level delayed feedback cycles.
- **Synthesis, Modular FX & MIDI 2.0 / MPE (`nodes_synth.aln`, `nodes_synth_p3.aln`, `nodes_fx_p3.aln`, `midi_ump.aln`, `nodes_dyn.aln`, `voice_alloc.aln`, `kernels_w2.aln`)**:
  - Core synths & dynamics: PolyBLEP saw/square, triangle, polynomial sine, xorshift32 noise, 4-stage ADSR, Padé tanh waveshaper, 64-voice SIMD128 polyphonic synth (`W3`), lookahead dB-domain compressor + brickwall peak limiter (`W6`), and binary64 peak/RMS meter.
  - Certified modular synth and analog/granular FX suite (all 0-ULP verified across C11, direct x86-64 AVX2/FMA, direct AArch64 NEON, and Node/Bun Wasm32 SIMD128): 16-voice 4-operator FM synthesizer (`fm4_synth`, `10.9 KB` `.wasm`), 16-voice 2D morphing wavetable synthesizer (`wt_synth`, `5.8 KB` `.wasm`), 16-grain stereo Hann granular engine (`granular`, `6.6 KB` `.wasm`), 4-pole zero-delay-feedback resonant ladder filter (`zdf_ladder`, `7.0 KB` `.wasm`), 2x oversampled 31-tap Kaiser FIR (`-68.12 dB` stopband) analog tape saturator (`tape_sat`, `6.5 KB` `.wasm`), and stereo pitch-shifted shimmer delay (`shimmer_delay`, `6.8 KB` `.wasm`).
  - Pure-Alien MIDI 1.0 byte-stream parser, MIDI 2.0 UMP MT `0x2`/`0x4` decoder, and MPE per-note voice allocator (`lib/audio_rt/midi_ump.aln`), paired with dual-slot raised-cosine AudioWorklet hot-swap (`ext/audio_rt/web/adsp_processor.mjs`).
- **Neural Speech Enhancer & Pure-Alien RFC 6716 Opus Codec (`nodes_rnnoise*.aln`, `opus*.aln`)**:
  - **Real-Time Neural Speech Enhancer (`w8b_neural_ns`, `w10c_neural_voice`)**: zero-allocation 48 kHz RNNoise-architecture 42-feature 960-pt FFT + 3-layer packed-`int8` GRU neural denoiser (`124.3 KB` raw / `100.1 KB` gz `.wasm`), verified against pinned upstream `xiph/rnnoise v0.1.1` (`83.10 dB` fused / `85.37 dB` unfused parity SNR, VAD `F1 = 1.00000`, `0.0001 dB` SDR delta), outperforming upstream C `xiph/rnnoise` across every backend via 256-bit YMM and NEON GEMV emitters (`emit_x64_gemv.aln`, `emit_a64_gemv.aln`): `64.07 us` direct x86-64 AVX2/FMA (`2.54x` faster than `162.64 us` C), `44.35 us` Linux C11 (`3.67x`), `65.31 us` Node V8 Wasm32 SIMD128 (`2.49x` faster in browser Wasm than native C), `47.00 us` Apple M4 Pro direct AArch64 NEON (`1.70x` faster than `80.00 us` C), and `29.00 us` Apple M4 Pro C11 (`2.76x`).
  - **Pure-Alien RFC 6716 Opus Codec & RFC 7845 Ogg Opus (`lib/audio_rt/opus*.aln`)**: complete pure-Alien CELT, SILK, Hybrid, and Ogg Opus encoder/decoder plus 12 audited ADSP IR SIMD DSP kernels (`opus_dsp_kernels.aln`). Verified against pinned `libopus 1.5.2`: 10,000/10,000 byte-exact range-coder round-trips (`0` mismatches), **12/12 official RFC 8251 conformance vectors PASS**, bidirectional CELT/SILK/Hybrid interop (`90.81-147.17 dB` CELT/Hybrid and `49.30-62.16 dB` SILK decoder SNR; `100.0%` `opus_compare` on CELT 64k/128k; `31.70 dB` `Alien->libopus` SILK 16k and `hyb48m` ENC passing `opus_compare` at `36.2%`), 20,000-packet Ogg+Opus differential security fuzzer (`0` non-finite / crash), and 4/6 audited Opus DSP kernels beating `libopus 1.5.2` AVX2 (`pitch_xcorr` `2.22 us` C11 `1.11x`; SILK polyphase resamplers `2.32-2.47 us` direct x86-64 `1.51x-1.61x` and `1.51-1.68 us` C11 `2.23x-2.53x`).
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
  - **Certified Zero-Alloc Neural RNN-VAD (`w7-rnn-vad-program`, `29.7 KB` `.wasm`, `59.9 KB` Mach-O) & Self-Contained `W10b_full` (`w10b-full-program`)**: 480-pt mixed-radix real FFT (`2 * 4 * 4 * 3 * 5`), pre-blended SIMD128 32-tap Blackman `SincResampler`, 42-feature `FeaturesExtractor`, and 4-wide SIMD128 `42->24->24->1` Dense/GRU/Dense network (`max_abs_err = 2.98e-7`, `F1 = 1.00000` across `16/24/32/48 kHz`, `1.76x-1.93x` faster than WebRTC 1.3 `VadLevelAnalyzer`, `29.38 us` direct NEON on M4 Pro; full `HPF -> W8 NS -> RNN-VAD -> AGC2` `W10b_full` achieves `99.47%-100.00%` agreement, `57.4-86.0 dB` SNR, `1.53x-1.82x` faster than upstream WebRTC 1.3 `AudioProcessing`, verified against a 124-file SHA-256 source closure and 0-ULP across direct x86-64 AVX2/FMA, AArch64 NEON, and Wasm32).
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

- **Live Apple M4 Pro `[MAC]` highlights (`bench/audio_rt/results_mac_a64.json`, 48 kHz / 128 frames, 0-ULP vs reference; 5/5 direct NEON sweep vs JUCE 8.0.6 + physical Android 16 `SM-S721U1` 7/7 0-ULP pass)**:
  - `W1 biquad8`: `1.34 us` direct NEON (`1,985x` RT, `2.67x` faster than JUCE 8.0.6 `3.59 us`, beats bare C++ scalar `1.39 us` and ties `-ffast-math` `1.34 us`) and `1.28 us` freestanding C11 (`2,081x` RT, `2.81x` JUCE, beats both bare C++ scalar `1.41 us` and `-ffast-math` `1.36 us`).
  - `W2 svf16`: `0.89 us` direct NEON (`2,994x` RT, `2.32x` faster than JUCE 8.0.6 `2.06 us`, `1.65x` faster than C++ scalar `1.47 us`, beats Clang C11 `0.92 us`) and `0.92 us` freestanding C11 (`2,893x` RT).
  - `W5 Freeverb`: `1.41 us` direct NEON (`1,896x` RT, `1.56x` faster than JUCE 8.0.6 `2.19 us`, Mach-O `11,056 B`).
  - `W6 comp_lim`: `3.44 us` direct NEON (`776x` RT, `1.38x` faster than JUCE 8.0.6 `4.75 us`) and `3.20 us` freestanding C11 (`833x` RT, `1.48x` JUCE).
  - `W3 synth64`: `16.63 us` direct NEON (`160.4x` RT, beats BOTH bare `<arm_neon.h>` C++ SIMD `17.81 us` (`1.07x`) and JUCE 8.0.6 `17.38 us` (`1.05x`), `1.41x` faster than C++ scalar `23.38 us`, Mach-O `14,528 B`).
  - Extended direct NEON on M4 Pro: `chorus` `1.94 us` (`1,376x` RT), `binaural_hrtf` `2.03 us` (`1,313x` RT), `W9 aec_16k` `8.38 us` (`955x` RT), `multiband_comp3` `11.56 us` (`231x` RT), `pitch_shift` `22.25 us` (`240x` RT), `W7_rnn_vad_48k` `29.38 us` (`340x` RT, `59,896 B` Mach-O).
- **Linux x86-64 & Wasm32 SIMD128 highlights (`bench/audio_rt/results.json`, 48 kHz / 128 frames, 0-ULP vs reference)**:
  - Direct Wasm32 SIMD128 achieves an 8/8 sweep over bare C++ `-O3` Wasm across both V8 (Node) and JSC (Bun) (unshared arms): `W1` `2.35 / 3.04 us` (`2.14x / 2.84x` faster than C++), `W2` `1.96 / 2.24 us` (`1.11x` vs C++ scalar & `1.13x` vs SIMD128 on V8; `1.13x` vs SIMD128 on JSC), `W3` `44.64 / 58.37 us` (`58.30 us` shared on JSC; `1.26x / 1.03x` vs SIMD128), and `W6` `7.54 / 7.55 us` (`1.22x / 1.56x`).
  - Native x86-64 (`0-ULP`, full ABI vs bare C++ `-O3`): zero-clang direct 256-bit YMM `alien_x64_avx2` sweeps all 4 native workloads, beating even bare C++ `-O3 -ffast-math` on `W1` (`1.04` vs `2.34` scalar / `2.18 us` `-ffast-math`), `W2` (`1.20` vs `1.56` SIMD / `1.29 us` `-ffast-math`), and `W3` (`18.70` vs `36.96` SIMD / `31.90 us` `-ffast-math`), and beating C++ scalar on `W6` (`5.01` vs `6.00 us` scalar / `6.21 us` C11).
- **Spectral & Voice highlights (`bench/audio_rt/results_w45.json`, interleaved `[LINUX]` C11 vs WebRTC `1.3` `-O3` / `[ENGINE]` Node V8 `wasm32`)**:
  - `W7 VAD 16 / 48 kHz`: `0.98 us` vs WebRTC `0.99 us` (`1.01x` faster, `10,204x` RT) and `3.43 us` vs WebRTC `4.37 us` (`1.27x` faster, `2,916x` RT); `1.49 / 7.05 us` in `15.0 / 16.0 KB` direct `wasm32`.
  - `W8 NS 16 / 48 kHz`: `4.39 us` vs WebRTC `5.62 us` (`1.28x` faster, `2,278x` RT; `4.63 us` in `wasm32`, also faster than native WebRTC) and `8.74 us` vs WebRTC `12.91 us` (`1.48x` faster, `1,144x` RT; `17.92 us` in `51.3 KB` `wasm32`).
  - `W10b Voice 16 / 48 kHz`: `7.17 us` vs WebRTC `9.42 us` (`1.31x` faster, `1,395x` RT; `6.98 us` in `wasm32`) and `15.95 us` vs WebRTC `25.00 us` (`1.57x` faster, `627x` RT; `24.39 us` in `wasm32`, 128-frame LCM `4.27 us` mean / `18.27 us` p99).
  - `W4 1s Stereo Conv`: `37.54 us` Alien C11 (`71.0x` RT) and `34.47 us` in direct `wasm32` SIMD128 (`77.4x` RT); dynamic `KTable` variant runs at `37.22 / 34.33 us` in a `13.6 KB` `.wasm` (`59x` smaller) and `26.5 KB` arm64 Mach-O (`31x` smaller).
  - `W5 Stereo Freeverb`: `1.41 us` Apple M4 Pro direct NEON (`1,896x` RT, `1.56x` faster than JUCE 8.0.6 in `results_mac_a64.json`), `3.18 us` Linux C11 (`839x` RT), and `3.24 us` in `5.6 KB` direct `wasm32` (`823x` RT).
  - `W9 AEC 16 kHz`: `8.42 us` Alien C11 (`950.2x` RT), `8.38 us` Apple M4 Pro NEON (`955x` RT in `results_mac_a64.json`), and `14.14 us` in `35.2 KB` direct `wasm32` (`565.9x` RT), achieving `50.84 dB` far-end ERLE and `37.38 dB` double-talk SI-SDR.
  - `W9 AEC vs WebRTC 1.3 AEC3` (speech-like head-to-head, `bench/audio_rt/bench_aec3.cc`): `11.05 us` vs WebRTC AEC3 `77.93 us/10ms` (**7.05x** faster), achieving `59.17 dB` vs `29.51 dB` speech ERLE and `15.31 dB` vs `10.22 dB` speech double-talk SI-SDR.
  - `W7_rnn_vad` & self-contained `W10b_full` vs WebRTC 1.3 APM (`tests/audio_rt/rnn_vad_parity_test.aln`, `124`-file SHA-256 verified closure): `W7_rnn_vad` `27.91-32.93 us` vs WebRTC `49.13-61.50 us` (**1.76x-1.93x** faster, `F1 = 1.00000` across `16/24/32/48 kHz`, `29.7 KB` `.wasm`); `W10b_full` `43.48 / 57.12 / 50.53 us` vs WebRTC `AudioProcessing` `79.03 / 87.33 / 80.02 us` (**1.53x-1.82x** faster across `16/32/48 kHz`, `99.47%-100.00%` agreement, `57.4-86.0 dB` SNR, includes `+10 ms` `SKBlock` framing latency vs APM).
  - `W8b_neural_ns` vs pinned `xiph/rnnoise v0.1.1` (48 kHz / 480 frames = 10,000 us budget, `83.10 dB` fused / `85.37 dB` unfused parity SNR, VAD `F1 = 1.00000`, `100.1 KB` gz `.wasm`): `64.07 us` direct x86-64 AVX2/FMA (**2.54x** faster than `162.64 us` C), `44.35 us` Linux C11 (**3.67x**), `65.31 us` Node V8 Wasm32 SIMD128 (**2.49x** faster than native C), `76.05 us` Bun JSC Wasm32 (**2.14x**), `47.00 us` Apple M4 Pro direct NEON (**1.70x** faster than `80.00 us` C), and `29.00 us` Apple M4 Pro C11 (**2.76x**).
  - Modular Synth & FX Suite (128 frames @ 48 kHz = 2,667 us budget, direct NEON M4 Pro / direct x86-64 AVX2 / Node V8 Wasm32): `shimmer_delay` `2.00 / 4.25 / 3.81 us`, `granular` `3.00 / 10.18 / 9.41 us`, `tape_sat` `4.00 / 6.78 / 5.99 us`, `wt_synth` `8.00 / 17.19 / 19.14 us`, `zdf_ladder` `12.00 / 27.60 / 16.27 us`, `fm4_synth` `54.00 / 87.56 / 77.09 us`.

## Running Tests and Verification

```bash
# Pure dependency-light audio_rt suites (28 suites, --strict-types --caps none -O2)
build/alien-run --lib-dir lib tests/run_pkg_test.aln audio_rt

# Full audio_rt runner (56 pure + effectful oracle/parity/duplex/fuzz/studio suites + 237-theorem Lean 4 gate; pass --fast to skip long parity runs)
make test-audio-rt

# Lean 4 certificate and helper proof gate only (fails closed without lean)
make verify-audio-rt

# Regenerate or check freshness of audio_rt Light/Dark SVG charts
build/alien-run --lib-dir lib bench/audio_rt/gen_charts.aln --check
```

See [`docs/ALIEN-AUDIO-DSP-DESIGN.md`](ALIEN-AUDIO-DSP-DESIGN.md) for the complete architecture specification and [`bench/audio_rt/README.md`](../bench/audio_rt/README.md) for benchmark methodology, tier definitions, and comparator reproduction commands.
