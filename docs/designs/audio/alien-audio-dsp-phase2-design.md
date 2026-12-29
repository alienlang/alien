# Alien Real-Time Audio DSP Phase 2 Design (`audio_rt`)

Status: approved (v15 + F77 lower-bin tie-break; maintainer-approved after Round 15 escalation).

## 1. Summary and Base-Spec Amendments

This addendum extends [`docs/designs/audio/alien-audio-dsp-design.md`](alien-audio-dsp-design.md) (the base spec) with four additive capabilities:

- **Direct x86-64 AVX2/FMA backend and decoded auditor (`audio_rt.emit_x64`, `audio_rt.x64_audit`):** Zero-`clang` ELF64 `ET_REL` machine-code emission from ADSP IR (`fused` profile) with a clause-by-clause decoded auditor.
- **Certified zero-alloc neural voice DSP (`audio_rt.nodes_rnn_vad`):** Pure ADSP IR port of upstream `webrtc-audio-processing 1.3` `rnn_vad` (`FeaturesExtractor` + `RnnBasedVad` 42-24-24-1 Dense/GRU) powering a self-contained `W10b_full` voice chain (`NS -> RNN-VAD -> AGC2`).
- **Spatial 3D binaural HRTF, STFT phase-vocoder, studio effects, and opt-in app wiring (`audio_rt.nodes_spatial`, `audio_rt.nodes_studio`):** Setup-loaded HRIR atlas (`EV_PARAM` live head-tracking), zero-phase peak-locked STFT pitch shifter (`fftshift`), chorus/flanger/3-band LR4 multiband compressor, and zero-bloat opt-in wiring.
- **Live `[BROWSER]` AudioWorklet certification, interactive GitHub Pages DSP Studio (`/audio/`), and reproducible showcase GIF (`examples/audio_rt/studio/`):** Automated Chromium/Firefox/Safari `shared` + `unshared` verification and `docs/assets/showcases/alien-audio-dsp-showcase.gif`.

**Base-spec amendments (numbers are base-spec section labels):** Lifts the base-spec Section 2.2 x86-64 SIMD exclusion (adding baseline SSE2 C11 fallback); adds x86-64 `audio_rt.x64_audit`, `audit-x64-c11-elf`, and per-kernel `AdspCertificates.lean` evidence (base-spec Section 2.3);
adds `isa_requirements` (`AVX`, `AVX2`, `FMA`, `OSXSAVE`, `XCR0[XMM,YMM]` ) to `audio_rt.manifest` (base-spec Section 5.6); adds `W7_rnn_vad` and `W10b_full` voice claim thresholds while keeping existing `W7` /`W8 NS`/`AGC2`
thresholds intact (base-spec Section 10.4); extends the `lib/audio_rt/` module catalog (base-spec Section 11). All inherited zero-alloc, zero-GC, zero-lock, zero-syscall RT invariants remain intact.

## 2. Direct x86-64 AVX2/FMA Backend and Decoded Auditor

### 2.1 Target Format, ISA Admission, and Fallback Dispatch Binding

- **Object format (`audio_rt.x64_obj_elf`):** Linux x86-64 System V ELF64 `ET_REL` (`e_machine = 62`) containing strictly `.text`, 16B-aligned `.rodata`, non-exec `.note.GNU-stack`, `.symtab`/`.strtab`, `.rela.text` (`<= 2 GiB`). Zero external `UND` symbols.
- **ISA baseline:** Strictly x86-64 + AVX + AVX2 + FMA3 + OSXSAVE + `XCR0[1:2]` (`XMM`/`YMM`). Forbids AVX-512, BMI2, LZCNT, TZCNT, legacy non-VEX SSE floats, `movnt*`.
- **Fail-closed ISA probe & fallback dispatch (`emit-probe-fn` in `audio_rt.emit_x64`, and `tests/audio_rt/bridges/oracle_x64_fp.aln` for the oracles):** Compiled with baseline SSE2-only flags (`-march=x86-64 -mno-sse3 ...`), `adsp_x64_has_usable_avx2_fma()` checks `cpuid(0).eax >= 7`, `cpuid(1).ecx` (`AVX`/`FMA`/`OSXSAVE`), `xgetbv(0) & 0x6 == 0x6`, and `cpuid(7,0).ebx` (`AVX2`). Supports separate-object (`manifest_{x64,c11_sse2,disp}.json`), combined (`ld -r` + `objcopy --localize-symbol` localizing
  internal `<p>_{x64,c11}_*` to `STB_LOCAL` ), and heterogeneous-CPU always-fallback (`manifest_c11_wrapped.json`, zero `cpuid` /`xgetbv`/`.bss`).
- **Build-time SHA-256 verification & C11 audit (`audit-x64-c11-elf`):** Verifies `(program_id, profile, layout_hash, object_sha256)`; caches probe state in relaxed `.bss` `adsp_x64_isa_state` (zero `lock`/`xchg`/`*fence`); wraps every FP-touching C11 fallback entry in `adsp_x64_fp_enter`/`leave` MXCSR isolation; audits standalone C11, dispatcher, always-fallback, and combined `.o` objects.

### 2.2 System V ABI, Register Plan, MXCSR Isolation, and Typed IR Lowering

- **Exact 18-symbol `STV_HIDDEN` C ABI (32-bit `u32` args zero-extended):**
  - **9 constant getters (zero memory/FP/VEX):** `_abi_version`, `_layout_hash` (64-bit `movabs rax, imm64`), `_slab_bytes`, `_slab_align`, `_max_frames`, `_channels_in`, `_channels_out`, `_latency_frames`, `_ring_capacity`.
  - **4 non-FP control entries (zero FP/VEX):** `_prefault`, `_position` (validates `slab` + 4B-aligned non-NULL `pos`), `_table_set`, `_ring_push_n`.
  - **5 FP-touching entries (MXCSR isolation + `vzeroupper`):** `_init`, `_param_set`, `_bank_set`, `_process`, `_process_interleaved`.
- **Stack & register plan:** Frame-pointer prologue (`push rbp; mov rbp, rsp`), callee-saves `rbx, r12..r15`, `frame_bytes <= 4096` (zero red-zone `[rsp - k]` ). Inside `_process` : `rbx` = slab, `r12` = `in`, `r13` = `out`, `r14d` = `frames`, `r15d` = cursor, `xmm14 = 0x7FFFFFFF`, `xmm15 = 0xF2000000`. All 5 FP entries execute `vstmxcsr`, canonicalize to `0x1F80` when `(saved & 0xFFC0) != 0x1F80`, and execute `vzeroupper` +
  `vldmxcsr` on every exit path.
- **Typed ADSP IR lowering (`fused` profile):** VEX FP ops (`vadd*`/`vsub*`/`vmul*`/`vdiv*`/`vsqrt*`), `.rodata` -masked `FAbs` /`FNeg`/`FCanon`, `vfmadd231{ss,ps}` for `XFma`, operand-swapped `vmin*` /`vmax*` for exact `FPmin` /`FPmax`, 4-insn `FFlush(XGuard(x, +0.0))` (`safe32`), canonical 64-bit GPR `0` /`-1` scalar `TMask`, `vucomis*` NaN-safe branches, dominating zero/overflow-guarded `idiv` for `IDivS` /`IRemS`, `bsr` for `IClz`
  (zero `lzcnt` ), saturating `IAddSatS` /`ISubSatS`/`ISat16`, exact pairwise `XHadd` (including `TI16x8` sign-extended `i32` sum), and VEX unaligned host I/O.

### 2.3 Full Base-Spec Sections 6.5-6.6 Decoded x86-64 Auditor (`audio_rt.x64_audit`)

Fail-closed clause-by-clause port of `audio_rt.a64_audit`:

- **ELF64 & `.rodata` binding (`audio_rt.x64_obj_dec`):** Verifies `EM_X86_64`, closed section set, exact 18 `STV_HIDDEN` symbols, exact 9 getter bodies, zero `UND`, non-exec `.note.GNU-stack`, unique non-overlapping `R_X86_64_PC32` relocations with exact `r_addend == -(next_insn_off - r_off)`.
- **Closed x86-64/REX/VEX decoder (`audio_rt.x64_dec`):** Deterministically decodes every byte of `.text`, rejecting unknown opcodes, `call`, `jmp` (indirect), `syscall`, `sysenter`, `int`, `ud2`, `cpuid`, `rdtsc`, x87, MMX, `movnt*`, `std`, and `[rsp - k]`.
- **Template-bound CFG, EFLAGS, permissions & ring protocol:** Matches CFG/dominators/loop inductions 1-to-1 with certified IR; tracks reaching definitions across spills and EFLAGS provenance (`vucomis*`, `idiv` guards); verifies callee-save balance, `frame_bytes <= 4096`, MXCSR enter/exit on all paths, all 4 access classes (per-entry slab write permissions, host buffer bounds, stack locals), and ring release-store publication order
  (`event_stage` before `cons`, payload before `prod` ).

### 2.4 Verification (Direct x86-64)

- `tests/audio_rt/compiler/x64_enc_test.aln`: golden-byte verification vs `llvm-mc`/GNU `as` (`[SKIP]` if absent).
- `tests/audio_rt/compiler/x64_oracle_test.aln`: links the emitted ELF64 `.o` files directly with the Pure-Alien `tests/audio_rt/oracle_x64_driver.aln`, which reaches every kernel through the relocatable pointer table in `tests/audio_rt/bridges/oracle_elf_table.aln`, proving 0-ULP parity vs `audio_rt.eval` / `emit_a64`, plus `audit-x64-c11-elf` positive/negative mutant checks and `readelf` `DT_TEXTREL == 0` / non-exec `PT_GNU_STACK` on a `-fPIE -pie` link.
- `tests/audio_rt/compiler/x64_audit_test.aln`: fail-closed negative mutant for every base-spec Section 6.5/6.6 clause.

## 3. Certified Zero-Alloc Neural Voice DSP (`audio_rt.nodes_rnn_vad`)

### 3.1 Exact Upstream Inventory, Licensing, and Algorithm

- **Pinned upstream (`webrtc-audio-processing 1.3`, verified by `bench/audio_rt/fetch_webrtc.aln`):** Ports `rnn_vad/*`, `sinc_resampler`/`push_sinc_resampler`, `rnnoise` `rnn_vad_weights`, and `pffft` structure (all BSD-3-Clause / BSD-like notices added to `lib/audio_rt/THIRD_PARTY_NOTICES.md` and Studio `THIRD_PARTY_NOTICES.txt`).
- **Framing & `SincResampler`:** Runs as a `10 ms` `SKBlock` at `16/24/32/48 kHz` (`160/240/320/480` fr). Standalone `W7_rnn_vad` sanitizes `[-1.0, 1.0]` and scales by `32768.0f`; resamples `16/32/48 -> 24 kHz` via faithful ADSP IR `SincResampler` (`kKernelSize = 32`, `kAlpha = 0.16`, `kKernelOffsetCount = 32`).
- **Front-end stages (`42` floats / 10 ms):** (1) Push 240 samples into `864` -sample buffer; (2) 4th-order autocorrelation + Levinson-Durbin LPC + LP residual + multi-stage pitch search (`12 kHz` coarse -> top-2 `24 kHz` -> sub-harmonic halving -> parabolic refinement, unconditionally updating pitch state); (3) dedicated mixed-radix `240 = 16*3*5` complex + 480-pt real FFT (`audio_rt.nodes_rnn_vad_fft`); (4) Half-Vorbis-windowed 480-pt
  real FFT + `20` -band Opus triangular auto-correlation; (5) exact silence branch (`tot_energy < 0.04f` resets GRU hidden state `h_new[0..23] = 0.0` while preserving resampler/pitch state; non-silence runs lagged FFT, 22-band smoothed log10 spectrum, DCT-II cepstrum, and normalized cepstral correlation).
- **Neural network (`RnnBasedVad`, `KConst` `4,585` scaled `f32` weights + `201`-entry `TansigApproximated` LUT):** Packed into `6` `TF32x4` tiles (`24` units): Input Dense (`42 -> 24`, `TansigApproximated`), Hidden GRU (`24 -> 24`, update `z` Sigmoid, reset `r` Sigmoid, candidate `c` ReLU, `h_new = safe32(z*h_old + (1-z)*c)`), Output Dense (`24 -> 1`, `SigmoidApproximated`).

### 3.2 Workloads, Pinned Full-APM Comparator, and Claim Thresholds

- **Workloads:** `W7_rnn_vad` (`16/24/32/48 kHz`, `1 in -> 1 out` speech probability) and `W10b_full` (`16/32/48 kHz`, `1 in -> 2 out` `[processed_audio, speech_probability]`, executing `NS -> RNN-VAD -> AGC2` matching pinned WebRTC `1.3` `AudioProcessing::ProcessStream` with `noise_suppression = kHigh`, `gain_controller2.adaptive_digital.enabled = true`, `vad_probability_attack = 1.0f`).
- **Strict claim thresholds (per-profile `fused` /`unfused`, per-rate):** Isolated `RnnBasedVad` `< 1e-4` max abs; `24 kHz` `W7_rnn_vad` speech MAE `<= 0.01`, silence `<= 0.005`, transition `<= 0.025`, F1 `>= 0.99`; resampled `16/32/48 kHz` speech MAE `<= 0.02`, silence `<= 0.005`, transition `<= 0.04`, F1 `>= 0.98`; `W10b_full` binary speech agreement `>= 98%` overall / `>= 95%` transition, gain MAE `<= 0.35 dB`, SNR
  `>= 35 dB` (`>= 45 dB` steady), keeping `W8 NS` and `AGC2` `>= 60 dB`.

## 4. Spatial 3D Binaural HRTF, STFT Phase-Vocoder, Studio Effects & App Wiring

### 4.1 Binaural 3D HRTF Spatializer (`audio_rt.nodes_spatial`, `NBinauralHrtf`)

- **Zero-race live head-tracking:** Setup-loaded immutable `KTable` spherical HRIR atlas (`M` directions, e.g., `24`/`48`); live direction updates arrive strictly via `EV_PARAM` (`dir_idx` clamped `0..M-1`), applied at `128`-frame `SKBlock` boundaries with linear crossfade `y_old -> y_new` (`W_max` charges dual-direction accumulation + dual IFFT unconditionally).
- **Layout & procedural HRIR (`audio_rt.hrtf_synth`):** `B = 128`, `256`-pt 2-in-1 stereo FFT/IFFT, `P in {1, 2, 4}` partitions, `528` floats/partition transposed SIMD128 layout (`44.1/48 kHz`). License-clean spherical-head generator (Woodworth-Schlosberg ITD + Brown-Duda ILD/shadowing) and custom HRIR admission (`1..4096` taps, `max |h| <= 16.0`, `L1 <= 64.0`); verified `< 2e-5` rel L2 vs `f64` reference convolution.

### 4.2 Zero-Phase Peak-Locked STFT Phase-Vocoder Pitch Shifter (`audio_rt.nodes_spatial`, `NPitchShift`)

- **Framing & pure-IR helpers:** `N = 1024`, `hop = 256` (`75%` overlap, `latency = 1024`, periodic Hann, `2/3` COLA, `fftshift` by `512`). Zero-libm `hypot_safe`, octant-folded 7th-order `eval-atan2-approx` (`< 2e-5` rad), `eval-sincos-approx` (`< 2e-6`), and `TF64`-widened `wrap_pi` into canonical `[-pi, +pi)`.
- **Unity dry-delay handoff & common-rotation ROI translation:** Pitch ratio `[0.5, 2.0]`. Unity ratio (`|ratio - 1| < 1e-6`) copies spectrum verbatim and crossfades into a `1024` -sample `dry_buf_c` (0-ULP steady unity). Non-unity shifts detect shared peaks (`E[k] > E[k-1] && E[k] >= E[k+1]`), resolve collisions with lower-bin tie-break (F77), and apply a channel-independent common complex rotation
  `dtheta = safe_wrap_pi(base_rot + (ratio - 1) * true_freq * hop)` preserving interchannel stereo phase (`delta_LR`) across pan crossovers.

### 4.3 Studio Effects & Opt-In App Wiring (`audio_rt.nodes_studio`)

- **Chorus/Flanger (`NChorus`, `NFlanger`):** 2-tap convex linear fractional delay (`NDelayFrac`), feedback clamped `[-0.9, 0.9]`, `44.1/48/96 kHz`.
- **3-band Linkwitz-Riley multiband compressor (`NMultibandComp3`):** `250 Hz` LR4 (`L1`/`H1`) + `2500 Hz` LR4 (`L2`/`H2` on `H1`) + `AP2(2500 Hz, Q=1/sqrt(2))` phase alignment on `L1` (exact flat magnitude), feeding three 16-frame lookahead compressors + 16-frame brickwall limiter (`total latency = 32`).
- **Opt-in app wiring:** `examples/alienpic/studio/studio_bridges.aln` verifies `NBinauralHrtf`/`NMultibandComp3` artifacts without touching `lib/touch/`; opt-in `lib/game/sfx_spatial.aln` leaves `lib/game/sfx.aln` untouched (`0 B` cold game bloat); AlienOS Desktop keeps `desktop_worklet.mjs` strictly unmodified.

## 5. Live `[BROWSER]` Certification, Interactive GitHub Pages Studio & Showcase GIF

### 5.1 Live `[BROWSER]` AudioWorklet Certification Runner

`tests/audio_rt/web_worklet_browser.aln` + thin `web_worklet_browser_shim.mjs` (wired into `web_worklet_test.aln` ) detects Chromium/Firefox/Safari (`[SKIP]` per absent browser) and tests loopback `ext/audio_rt/web/` under both `COOP/COEP` (`SharedArrayBuffer` `shared` ) and standard headers (`MessagePort` `unshared` ): deterministic `OfflineAudioContext` parity, fault injection, setup-excluded `10 s` render RTF (`>= 5` runs), and
separated `web_worklet_duplex_live`.

### 5.2 Interactive GitHub Pages AlienAudio DSP Studio (`examples/audio_rt/studio/`)

- Built by `build_studio.aln` and verified fail-closed by `publish_pages.aln` into `build/audio-pages/` (`/audio/` on `gh-pages`, including `THIRD_PARTY_NOTICES.txt`), with strict `<meta http-equiv="Content-Security-Policy">` (`default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; ...`) and `wasm_audit` verification on every `.wasm`.
- Runs music/spatial kernels at `48/44.1 kHz` (`w3_synth64`, `w1_biquad8`, `w5_freeverb_{44,48}k`, `w4_conv_dyn`, `binaural_hrtf_{44,48}k` ) and `48 kHz` voice mode (`adsp_w10b_full_48k.wasm` with app-owned `W10bMicAdapter` + `adsp_w9_aec_48k.wasm` wired through capture-generation markers). Displays verifiable telemetry only (`OfflineAudioContext` 5s benchmark, `slab_bytes`, `W_max`, profile-bound `cert_digest` badges) and supports
  responsive `390px` Mobile Safari (`studio_ios_safari_live`).

### 5.3 Reproducible Pure-Alien Showcase GIF (`AGENTS.md` Rule 14)

`examples/audio_rt/studio/render_showcase_gif.aln` (using `lib/image_mods/gif_encode` + `lib/image_mods/png`) renders deterministic `docs/assets/showcases/alien-audio-dsp-showcase.gif` (`640x400`, `<= 1.5 MiB`, `--check` gated).

## 6. Formal Verification Plan and Optimizer Soundness

- **Profile-bound Lean 4 certificates (`AdspCertificates.lean`):** Strict `(program_id, profile, layout_hash, payload_sha256, cert_digest)` binding with profile-qualified `<k>_fused_*` / `<k>_unfused_*` Lean theorem names (`verify-audio-rt`, `#print axioms`).
- **Model-level helper proofs (`bench/verify/audio_rt/AdspPhase2.lean` + frozen `AdspPhase2Contract.txt` ):** Init-only Lean 4.36.0 (`0 sorry`, zero `bv_decide` /`native_decide`, standard 3 axioms only): `x64_safe32_bias_equiv`, `x64_pmin_pmax_order_equiv`, `x64_regalloc_disjoint_range`, `x64_mxcsr_mask_canonical`, `rnn_vad_weight_index_bounds`, `rnn_vad_tansig_lut_bounds`, `fft240_mixed_radix_bounds`, `hrtf_atlas_index_bounds`,
  `hrtf_xfade_weights_exact`, `pv_roi_bounds`, `sfor_interchange_sum_order`.
  Superseded on 2026-12-26: the file and its contract were deleted, because they used no shipped code. The
  [list per theorem](../compiler/lean-coupling-remediation-design.md#27-audio_rtadspphase2lean) names the suites that check the shipped code instead.
- **Wave P2-1 optimizer soundness:** Segment `KState` register promotion (checked by `a64_audit`/`wasm_audit`/`x64_audit`) and closed whole-step independent-group `SFor` interchange (preserving exact left-to-right IEEE-754 fold order, with negative alias/loop-carry/biased-seed tests).

## 7. Benchmark Methodology, Live Certification Matrix & Wave Plan

- **Methodology:** Linux x86-64 AVX2/FMA runs tagged `[LINUX]` (pinned `-march=x86-64-v3 -mfma`); W9 AEC vs WebRTC AEC3 uses a common speech-modulated non-stationary far-end corpus (`16/48 kHz`, `128`-sample echo delay, `>= 16 ms` convergence); automated doc sync via `update-bench-docs.aln` (`BENCH:AUDIO_RT`).
- **Certification matrix:** `[MAC]` (Apple Silicon NEON + JUCE/WebRTC + CoreAudio duplex), `[SIM]` (iOS Simulator + Mobile Safari Studio), `[EMU]` (Android API 29 & 35 + AAudio + Oboe), `[BROWSER]` (Chromium/Firefox/Safari `shared` + `unshared`).
- **Waves:** `P2-0` design gate; `P2-1` perf sweep + AEC3 comparator + `update-bench-docs`; `P2-2` direct x86-64 AVX2/FMA backend + decoded auditor; `P2-3` certified zero-alloc RNN-VAD (`W7_rnn_vad`, `W10b_full`); `P2-4` spatial HRTF, STFT phase-vocoder, studio effects & opt-in app wiring; `P2-5` live `[BROWSER]`/`[MAC]`/`[SIM]`/`[EMU]` certification, `/audio/` Studio, and showcase GIF.

## 8. File Ownership, Shared Touches, and Size Budgets

- **New modules:** `audio_rt.{x64_enc,x64_dec,x64_regalloc,x64_obj_elf,x64_obj_dec,x64_audit,emit_x64,emit_x64_expr,emit_x64_ops,emit_x64_rt,emit_x64_xf,nodes_rnn_vad_fft,nodes_rnn_vad,nodes_spatial,hrtf_synth,nodes_studio}`, `lib/game/sfx_spatial.aln`, `examples/audio_rt/studio/{build_studio,publish_pages,render_showcase_gif}.aln`,
  `tests/audio_rt/{compiler/x64_enc,compiler/x64_oracle,compiler/x64_audit,rnn_vad,dsp/rnn_vad_parity,studio/spatial_studio,web_worklet_browser}_test.aln`, `bench/verify/audio_rt/{AdspPhase2.lean,AdspPhase2Contract.txt}`.
- **Shared touches:** `Makefile`, `audio_rt.{manifest,opt_licm,emit_a64*,emit_wasm*,cert*,nodes_reverb}`, `tests/audio_rt/run_audio_rt_tests.aln`, `tools/scripts/{check-test-hygiene,update-bench-docs}.aln`. Untouched: `src/`, crypto, `lib/touch/`, `ext/touch/core/`, `lib/game/sfx.aln`, `desktop_worklet.mjs`.
- **Size caps:** Every `lib/**/*.aln <= 2,000` LOC and every function `<= 150` LOC with zero ratchet entries.
