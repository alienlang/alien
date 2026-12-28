# AlienAudio-GPU: Standalone Pure-Alien and Dual-Architecture CUDA Whisper-large-v3 ASR Engine

Status: Approved (unanimous 3/3 adversarial Design Review sign-off on Draft v9: 0C/0H/0M/0L; superseded on implementation backend and tested baseline versions by Section 10 Pure-Alien `.aln -> PTX` realization).

## 1. Mission, Scope, Reuse Boundaries, Licensing, and Non-Goals

AlienAudio-GPU is a standalone, zero-Python speech-to-text (ASR) inference engine for single-clip (`<= 30 s`, `B = 1..32`) and bounded-memory long-form (`> 30 s`, `B = 1`) transcription of `openai/whisper-large-v3` on Ampere (`sm_80`) and Hopper (`sm_90a`, `117 KiB` SMEM, optional CUDA `>= 12.9` FP8 E4M3).

- **Reuse and Ownership Boundaries:**
  - Zero edits to `src/` or `lib/` in the initial design; engine lives under `ext/ml/audio_gpu/`, benchmarks under `bench/ml/audio_gpu/`, docs in `docs/ml/ml-audio-gpu.md`. Reuses pure-Alien `lib/sjson` for checkpoint configs, Safetensors headers, and BPE vocab. Standalone binary `alien-audio-gpu` (`< 10 MiB`), decoupled from legacy `ext/ml/rt_cuda_whisper.h` / `alien_ml_rt.c`.
- **Pinned Reference Oracle & Content-Addressed Manifest (`openai/whisper-large-v3`):**
  - Zero bundled model weights; users supply local HuggingFace `.safetensors` checkpoints.
  - Reference oracle: `transformers 5.27.1` on PyTorch `2.11.0+cu128`, pinned by 64-hex SHA-256:
    - `model.safetensors`: `a8e94b85976e5864ba3e9525c7e6c83b2a1eca42d4b797a0c7c24d778e40fd95`
    - `config.json`: `ad0e8d1e46f4d01f7861a21509e5d0f977d6cc1f367a370603c92541d819807b`
    - `generation_config.json`: `fbdfa70135de9b1d31553393f14e80aaeb1936ea36576b2ba864055943c09d23`
    - `preprocessor_config.json`: `7ccc62c6f2765af1f3b46c00c9b5894426835a05021c8b9c01eecb6dfb542711`
    - `tokenizer_config.json`: `844b642c73a91359722f47b35705f7174686df33d252695d8572cf9ac03a6389`
    - `vocab.json`: `e2aa043ef015641d363d8288e7c241c85e36a5c761fb303598e0710233344387`
    - `merges.txt`: `2df2990a395e35e8dfbc7511e08c12d56018d8d04691e0133e5d63b21e154dc6`
    - `added_tokens.json`: `3c51f66c4c21f9e126970078f11ae77a78c74aee8df606ee9daba86e467108e0`
  - **Manifest verification policy:** `audio_ckpt_plan.aln` verifies all 7 sidecar files; the loader verifies `model.safetensors` and `SHA-256(suppress_token_ids_i32)` in a single `open`/`pread` stream (`AG_LOAD_REQUIRE_VERIFIED_MANIFEST` -> `AG_OUT_C_WEIGHTS_AND_SUPPRESS_VERIFIED = 1`; custom models use `AG_LOAD_CUSTOM_PINNED` with `expected_model_sha256` or explicit `AG_LOAD_UNVERIFIED_CUSTOM`).
- **Verified Architecture (`1,259` F16 tensors -> `1,035` post-fusion device tensors):**
  - Frontend: `16,000 Hz` mono PCM, `n_fft = 400`, `hop_length = 160`, `num_mel_bins = 128`, `30 s` (`480,000` samples, `3,000` frames).
  - Encoder: `conv1` (`128 -> 1280`, k=3, s=1, p=1, bias, exact GELU), `conv2` (`1280 -> 1280`, k=3, s=2, p=1, bias, exact GELU), `embed_positions` `[1500, 1280]`, `32` Pre-LN blocks (`20` heads, `Dh = 64`, `eps = 1e-5`, biasless `k_proj`), final `encoder.layer_norm`.
  - Decoder: weight-tied `embed_tokens` `[51866, 1280]`, `embed_positions` `[448, 1280]`, `32` Pre-LN blocks (`self_attn_layer_norm`, `encoder_attn_layer_norm`, `final_layer_norm`, biasless `k_proj`), final `decoder.layer_norm`. Exact count: `11 + 32*15 + 32*24 = 1,259` F16 tensors.
- **Non-Goals (v1):** No Python/PyTorch runtime, no training, no multi-GPU TP, no compressed audio demux (MP3/Opus/AAC), no dynamic `S_enc < 1500` shortening, no `B > 1` long-form.

## 2. Two-Layer Architecture and Strict Module Budget

- **Layer 1: Pure-Alien Control Plane & CLI (`ext/ml/audio_gpu/`):**
  - `audio_planner.aln` (`--caps none`): Closed-form static VRAM ledger (`AudioArenaPlan`, `32 x uint64_t`, `256 B`, SHA-256 over bytes `0..223` in words `28..31`).
  - `audio_ckpt_plan.aln` (`--caps none`): Single-pass content-addressed validator for the 7 sidecars and Safetensors header (`<= 64 MiB`, contiguous offsets, `8 + header_len + last.end == file_size`).
  - `audio_wav.aln`: RIFF/WAVE walker supporting PCM (`0x0001`, 16/24-bit), IEEE float (`0x0003`), and `WAVE_FORMAT_EXTENSIBLE` (`0xFFFE` PCM/float), plus 32-tap Blackman-windowed sinc resampling to `16,000 Hz` (`N_out = floor(N_in * 16000 / sr_in)`, `f_c = 0.45 * min(1, 16000 / sr_in)`).
  - `audio_bpe.aln` (`--caps none`): Exact Whisper GPT-2 byte-level BPE encoder/detokenizer (`50257..51865`, `<|0.00|>..<|30.00|>`, `U+FFFD` replacement matching `WhisperTokenizer`).
  - `audio_longform.aln` (`--caps none`): Bounded-memory `B = 1` two-pass long-form coordinator (Pass 1 `<= 480,000`-sample chunks + `200`-sample halos; Pass 2 sliding windows + exact HF `_retrieve_segment`).
  - `audio_ffi.aln` & `alien_audio_gpu.aln`: Generation-tagged refcounted handle table (`AG_ERR_BUSY` on active destroy, zero raw `c-ptr` escape) and standalone CLI (`B = 1, 8, 32`, long-form).
- **Layer 2: Historical Reference Direct C11/CUDA Backend (every `.cuh`/`.cu` `<= 350` lines; superseded in production by Section 10 `.aln -> PTX`):**
  - `alien_audio_gpu_cuda.h` (C11 ABI), `ag_arena_manifest.h` (`AudioArenaPlan`, overflow-checked arithmetic & `AgView` ), `ag_internal.cuh` (context RAII & plan cache), `ag_safetensors.cuh` (`O_RDONLY|O_CLOEXEC|O_NONBLOCK`, `S_ISREG`, `<= 32 MiB` chunks via `A_host_stage` ), `ag_mel_frontend.cuh`, `ag_conv_norm.cuh`, `ag_enc_fa2.cuh` (`sm_80` FA2), `ag_dec_attn.cuh` (prefill buckets `{4,8,16,32,64,128,224}`, Split-K Flash-Decode),
    `ag_logit_decode.cuh`, `ag_sm90_tma.cuh`, `ag_sm90_fa3.cuh` (3-WG 384-thread persistent FA3, `117 KiB` ), `ag_sm90_gemm.cuh` (FP16 WGMMA + opt-in FP8 `OUTER_VEC_32F` ), `ag_encoder.cuh`, `ag_decoder.cuh`, `ag_engine.cu`.

## 3. Exact Mathematical Specification

### 3.1 GPU-Native Log-Mel Spectrogram Frontend (`transformers 5.27.1` Parity)

- **PCM validation & reflect framing:** Per item `b`, mono `f32` PCM (`1 <= N_b <= 480,000`, all finite) right-zero-padded on GPU to `480,000`. Signed `int64_t` reflect map `x_reflect(i)` (`-i` if `i < 0`, `2*(N_eff-1)-i` if `i >= N_eff`); frame `t in [0, 3000)` reads `160*t + n - 200`, dropping trailing frame `3000`.
- **Window & 400-pt real FFT:** Periodic Hann `w[n] = 0.5 * (1 - cos(2*pi*n/400))` (`f64 -> f32`). Pack 400 reals into 200 complex values -> mixed-radix `8 x 25` Cooley-Tukey DFT -> unpack `X[0..200]` -> power `P[b,t,k] = Re^2 + Im^2`.
- **Slaney 128-bin filterbank & log scaling:** Binary64 table vs HF `< 1e-15` (verified `4.51e-16`); device `f32` table `<= 2e-9`; end-to-end `f32` log-mel `< 1e-4` (`> 20 dB` above clamp floor), `< 5e-4` (`-80..-60 dB`), FP16 `<= 1` ULP. `log_mel = log10f(fmaxf(mel, 1e-10f))`, clamp `>= M_b - 8.0`, output `(log_mel + 4.0) / 4.0` cast to `FP16`.

### 3.2 Whisper-large-v3 Audio Encoder, Exact Rounding Boundaries, and Cross-KV Precomputation

- **Exact FP16 rounding boundaries:** Stored activations/weights/KV are `FP16`; GEMM accumulation (`CUBLAS_COMPUTE_32F`), LayerNorm (`eps = 1e-5`), exact `erff` GELU, softmax, and residuals use `FP32`. `conv1`/`conv2` round GEMM+bias to FP16 -> GELU to FP16 (+ `embed_positions` to FP16 on `conv2`). Fused residual+LayerNorm rounds `sum_f16` FIRST before LayerNorm.
- **NaN-preserving encoder clamp:** Every encoder block's final residual add applies `fminf(fmaxf(h_f32, -64504.0f), 64504.0f)` before FP16 cast (matching PyTorch while preserving NaN for fault detection).
- **32 blocks + one-shot Cross-KV:** Bidirectional FA2/FA3 (`scale = 0.125f`, `col >= 1500 -> -INF`), final `encoder.layer_norm`, then fused `[K_cross, V_cross]` scattered to `[B, 20, 1500, 64]` FP16 while checking `__hisnan`/`__hisinf` (`d_item_fault[b] = 1`).

### 3.3 Autoregressive Decoder, Exact Logit Processors, Beam Search, and Long-Form Transcription

- **Bounds & row validity:** `1 <= S_pfx <= cfg.max_prompt_tokens <= 224`, `1 <= req->max_new_tokens <= min(cfg.max_new_tokens, 448 - S_pfx)`. Distinguish `R_phys = B_bucket * beam_size`, `R_valid = req_B * beam_size`, live bitmap `d_row_live[0..R_phys)`, and `d_active_items`; padded/dead rows zero outputs and never write KV.
- **Prefill (`gen_step = 0`) & Graph Decode (`gen_step >= 1`):** Prefill pads `S_pfx` to fixed bucket `{4, 8, 16, 32, 64, 128, 224}` and writes Self-KV strictly for `t < S_pfx`. Decode replays `G_decode[B_bucket, beam_size]` in `K`-step bursts (default `K = 4`, clamped to remaining steps) checking `d_active_items`.
- **Logit precision & `transformers 5.27.1` processor chain:** Default parity rounds `lm_head` `[0, 51866)` to FP16 then widens to FP32 (opt-in `AG_OPT_FAST_F32_LOGITS` skips rounding; `[51866, 51968)` masked `-INF`). For `beam_size > 1`, apply fixed-tree binary32 `log_softmax` BEFORE processors:
  1. `SuppressTokensAtBegin`: mask `{220, 50257}` at `gen_step == 0`.
  2. `SuppressTokens`: mask all 88 verified IDs from `generation_config.json`.
  3. `AG_DEC_NO_TIMESTAMPS`: fused two-stage greedy `argmax` for `beam = 1`.
  4. `AG_DEC_TIMESTAMPS`: exact `WhisperTimeStampLogitsProcessor` (suppress `50364`, pair/initial timestamp rules, deterministic binary32 `log_softmax` comparing `ts_lse` vs `max_text_logprob`).
- **Zero-copy immutable beam search (`beam_size in [2, 8]`):** Matches HF `5.27.1` `_beam_search` (`early_stopping = False`, `length_penalty = 1.0`, `beams_to_keep = 2 * beam_size`), separating active running lanes from finalized hypotheses with deterministic tie-breaking by lowest `flat = parent_beam * 51866 + tok_id` and immutable per-lane KV writes.
- **Single-recording (`B = 1`) timestamps & long-form (`<= 30 s` and `> 30 s`):**
  - Short-clip (`1 <= N_total <= 480,000`, `return_timestamps = True`): right-zero-pad PCM to `480,000` (`T_total = 3,000`), Pass 1 `ag_engine_mel_global_max`, Pass 2 `AG_REQ_LONGFORM_WINDOW`.
  - Long-form (`N_total > 480,000`, `T_total = floor(N_total / 160)`): Pass 1 streams hop-aligned `<= 480,000`-sample chunks (`total_samples >= 201`) with `200`-sample halos; Pass 2 decodes `<= 3,000`-frame windows right-padded with `0.0` in log-Mel domain; `audio_longform.aln` runs exact HF `_retrieve_segment` seek state machine (`advance_frames` with `0 -> seek_num_frames` liveness guard).

## 4. Dual-Architecture Execution: Ampere (`sm_80`) and Native Hopper (`sm_90a`)

- **Compilation & fail-closed ISA dispatch:** Dual-arch fatbin (`sm_80`, `sm_90a`, `--fmad=true --ptxas-options=-v`). `ag_engine_create` checks `cudaDeviceGetAttribute` + per-device `cudaFuncGetAttributes`, admitting only `sm_80` (A100) and `sm_90a` (H100, `maxSharedMemoryPerBlockOptin >= 117 KiB`, `sm_count`-scaled persistent grids); other architectures fail closed with `AG_ERR_UNSUPPORTED`.
- **Hopper opt-in `AG_OPT_FP8_LINEAR` (CUDA/cuBLASLt `>= 12.9`):** Uses `E4M3` with `OUTER_VEC_32F` (per-channel weight scales in `A_weights_fp8`, dynamic per-row activation scales in `A_work`), eligible on all 64 Transformer blocks + Cross-KV when `M_phys >= 16` (`conv1`/`conv2`/`lm_head` stay FP16/FP32). Post-bias FP16 conversion checks `__hisnan`/`__hisinf` to match FP16 fault semantics.
- **Ampere (`sm_80`) `cp.async` FA2 & Split-K:** Explicit 3-phase `cp.async` double-buffering (`Br = 64, Bc = 64, Dh = 64`), zero-spill `mma.sync.aligned.m16n8k16`, empty-split safe Split-K Flash-Decode (`l_total > 0 ? 1/l_total : 0`).
- **Hopper (`sm_90a`) 3-WG persistent TMA + WGMMA FA3 (`ag_sm90_fa3.cuh`):**
  - `384` threads = `WG 0` producer (`R_prod = 24`) + `WG 1/2` consumers (`R_cons = 232`), `__launch_bounds__(384, 1)`. Create-time `cudaFuncGetAttributes` verifies `R_pool >= R_prod`, `R_pool <= R_cons`, `3 * R_pool >= R_prod + 2 * R_cons`, and `384 * R_pool <= 65536` so `setmaxnreg.dec`/`inc` can never deadlock.
  - Exact SMEM: `119,808 B` (`117 KiB <= 227 KiB`) holding `Q_smem` (`16 KiB`) + 3-stage `K`/`V` ring (`98,304 B`) + barriers (`q_full_bar`, `q_empty_bar`, `full_bar[3]`, `empty_bar[3]`).
  - 3D `128B`-swizzled `CUtensorMap` (`(64, 1500, B*20)`, box `(64, 128, 1)`); K-major `Q`/`K` (`SBO = 1,024 B`) and MN-major `V` (`transB = 1`, `+2,048 B` K-step); shuffle-free `CLayout_64x128 -> ALayout_64x16` RS-mode fragment mapping (`0` cross-lane shuffles).

## 5. Byte-Exact Static VRAM Arena Ledger, Complete Plan Cache, Checked Views, and Gate Z

- **Canonical `AudioArenaPlan` (`256 B`, `32 x uint64_t`):** Words `0..27` (`224 B`) hashed via SHA-256 into words `28..31`; `ag_engine_create` recomputes and `memcmp`s against caller's `expected_plan`, then makes one `cudaMalloc` (`A_slab`) + one `cudaHostAlloc` (`A_host_stage = 64 MiB`). Every slice uses overflow-checked `ag_view_slice`, narrowing guards (`ag_narrow_*`), and 16-byte checked `ag_view_vec16_ptr`.
- **Byte-exact 256B-aligned `A_slab` regions:**
  - `A_weights`: `3,087,488,000 B` (`2.875 GiB`, `1,035` post-fusion FP16 tensors).
  - `A_weights_fp8` (opt-in): `1,471,610,880 B` (`1,468,006,400 B` weights + `3,604,480 B` scales).
  - `A_persist`: `16,777,216 B` (`16 MiB`: Hann, twiddles, Mel FB, suppress masks, decode/beam state).
  - `A_kv_cross`: `max_batch * 245,760,000 B`; `A_kv_self`: `(max_batch * max_beams) * 73,400,320 B`.
  - `A_work`: Fixed handoff slots `H0`/`H1` plus disjoint scratch across `Mel`, `Conv1`, `Conv2`, `Enc`, `Prefill`, `Decode`: `max(H0+H1+max(Mel,Conv1,Conv2), H0+Enc, Prefill, Decode)`.
  - `A_cublas_ws`: `33,554,432 B` (`32 MiB`).
- **Dispatch-derived cuBLASLt plan cache:** Built and deduplicated once at create time across all reachable `Conv1`/`Conv2` (`b_mb in {1,2,4,8}`), `Encoder`/`Cross-KV` (`B_bucket`), `Prefill` (`B_bucket * S_pfx_bucket`), and `Decode` (`R_phys`). Any runtime lookup miss fails closed.
- **Armed boundary (`READY`) & Gate Z:** Before returning `READY`, `ag_engine_create` zeroes `A_slab` /`A_host_stage`, queries `cudaFuncGetAttributes` on all compatible kernels, warms every distinct cuBLASLt plan + captured CUDA graph on zeroed in-bounds buffers, and audits every graph node recursively (forbidding `MEM_ALLOC` /`MEM_FREE`/`CONDITIONAL`). Gate Z verifies `0` host/device allocations post-`READY` via `LD_PRELOAD` + CUPTI
  (`0` `MODULE_LOADED`, `0` `MEMORY2`, `0` dropped records) on A100 and H100.

## 6. Exact C11 Public ABI (`ext/ml/audio_gpu/audio_c_abi.aln`), Custody, Context Affinity, and Error Precedence

Historical C11/CUDA prototypes are exported directly in production from `ext/ml/audio_gpu/audio_c_abi.aln` into `libalien_audio_gpu.so` (zero `.c`/`.h`/`.cu`/`.cuh` files):

- `int32_t ag_plan_compute(const AgConfig* cfg, AudioArenaPlan* out_plan, AgError* out_err);`
- `int32_t ag_engine_create(const AgConfig* cfg, const AudioArenaPlan* expected_plan, AgEngine** out_eng, AgError* out_err);`
- `int32_t ag_engine_destroy(AgEngine* eng, AgError* out_err);`
- `int32_t ag_engine_load_model(AgEngine* eng, const AgModelLoadReq* req, AgError* out_err);`
- `int32_t ag_engine_mel_global_max(AgEngine* eng, const AgMelPassReq* req, float* out_m_global, AgError* out_err);`
- `int32_t ag_engine_transcribe(AgEngine* eng, const AgTranscribeReq* req, AgTranscribeOut* out, AgError* out_err);`
- `int32_t ag_engine_transcribe_features_bench(AgEngine* eng, const AgFeatureBenchReq* req, AgTranscribeOut* out, AgError* out_err);`

- **Fixed zero-padding structs (`alignof == 8`):** `AgBufSpan` (`16 B`), `AudioArenaPlan` (`256 B`), `AgConfig` (`64 B`), `AgModelLoadReq` (`80 B`), `AgMelPassReq` (`64 B`), `AgTranscribeReq` (`120 B`), `AgFeatureBenchReq` (`80 B`), `AgTranscribeOut` (`80 B`), `AgError` (`160 B`).
- **Validation & commit rules:** Validate `abi_version == 1`, zero reserved fields, legal flags/enums, exact input/output span capacities, and pairwise struct+payload non-overlap BEFORE any staging/enqueue. `1 <= max_batch <= 32`, `1 <= max_beams <= 8`, `max_batch * max_beams <= 160`, `max_prompt_tokens <= 224`, `max_new_tokens <= 447`. Never mutate result outputs on pre-launch errors; `ag_ctx_guard_exit` always runs BEFORE
  populating caller outputs.
- **Context affinity & error precedence (`Class 3 > Class 2 > Class 1b > Class 1a`):**
  - `Class 1a` (pre-DMA): `AG_ERR_INVALID_ARG (-1)` .. `AG_ERR_PLAN_MISMATCH (-12)`.
  - `Class 1b` (drained recoverable): `AG_ERR_NONFINITE (-50)` (per-item `AG_ROW_OK` vs `AG_ROW_FAULT_NONFINITE`), mid-load I/O/digest error leaving engine unloaded.
  - `Class 2`: `AG_ERR_CUDA (-90)`, `AG_ERR_POISONED (-100)`.
  - `Class 3`: `AG_ERR_CONTEXT_LOST (-200)`, split into process-fatal latch (`g_process_cuda_fatal`) and device/context-fatal latch (`g_dev[d].context_lost`), probed safely via `cuStreamQuery(eng->stream)` (never `cuCtxSynchronize()`).
- **Atomic quarantine cap & 4-state DMA custody:** Per-device CAS counter `g_dev[d].admitted_or_retained_bytes <= g_dev[d].cap_bytes` (`quarantined_bytes <= admitted_or_retained_bytes <= cap_bytes`). Monotonic states `AG_DMA_NONE -> AG_DMA_IN_FLIGHT -> AG_DMA_DRAINED | AG_DMA_UNPROVEN_QUARANTINE`. Both partial create failure and destroy share one unwind routine: free resources only when `NONE` /`DRAINED`; quarantine and retain primary
  context on `UNPROVEN_QUARANTINE`.

## 7. Verification Gates and Counterbalanced Benchmark Methodology

### 7.1 Mandatory Correctness, Safety, and Zero-Alloc Gates

- **Gate A (Numerical & Multi-Step Parity on A100 & H100):** Requires verified 8-file SHA-256 manifest. Frontend DFT/Slaney/log-mel tolerances; encoder cosine `>= 0.9999` (including `64504.0` clamp); decoder teacher-forced cosine `>= 0.9999` across `{0,1,5,15,31,446}`; self-noise-calibrated near-tie policy (`tau_999 <= max(2*sigma_self, 0.02)`, `0` unjustified divergences, WER delta bound) across 5s/30s/`B=8`/`B=32`/`beam=5` and both
  short-clip (`N_total = 160,000`) and long-form (`{480000, 480001, 480159, 480160}`) timestamp branches; Hopper FP8 cosine `>= 0.995` and WER delta `<= 0.2%`.
- **Gate P (`ptxas` Zero-Spill & Fatbin Inventory):** `0` missing kernels, `0` spill bytes on both `sm_80` and `sm_90a`, and verified Hopper FA3 `setmaxnreg` pool inequalities.
- **Gate S (`compute-sanitizer` Dual-Arch):** `memcheck`/`racecheck`/`initcheck`/`synccheck` `0/0/0/0` on A100 (`sm_80`) and native H100 (`sm_90a`) covering create-time warmup, greedy/beam/long-form, and TMA/WGMMA FA3.
- **Gate Z (Two-Layer Zero-Alloc):** `LD_PRELOAD` + CUPTI (`0` post-`READY` allocs/module loads/dropped records, with positive controls) across A100 and H100.
- **Gate C (ABI, Pure-Alien Control Plane & Hygiene):** `-std=c11 -Wall -Wextra -Werror -pedantic`, Alien/C struct layout parity, `audio_planner.aln == ag_arena_manifest.h`, WAV resampling (`8k..192k Hz`), BPE `U+FFFD` parity, and fault injection.

### 7.2 Counterbalanced Benchmark Methodology (Gate B)

- **Isolation & statistics:** Exclusive A100-SXM4-80GB and H100-SXM5-80GB runs; held-out eval suite (`N_blocks = 60` / `40`, `10,000` paired bootstrap resamples, Holm-Bonferroni `alpha = 0.05` across `W1..W4`). Confirmatory Win: `CI_low(R) > 1.02` & `p_adj < 0.05`; Loss: `CI_high(R) < 0.98`; Equivalent: inside `[0.98, 1.02]`; else `Inconclusive`.
- **Frozen manifest & baselines:** Every run emits a resolved manifest JSON (prompts, suppress IDs, `max_new_tokens`, fixed-step 64-token trace with `AG_DEC_FIXED_STEPS_BENCH` and per-engine `prefill_calls`/`decode` accounting). Baselines: `faster-whisper 1.2.1` / `CTranslate2 4.9.4` (`float16` + separate `int8_float16`), PyTorch `2.11.0+cu128` Eager (`transformers 5.27.1` FP16 SDPA), and warmed `torch.compile(mode="max-autotune")`.
- **Workloads (`W1..W5`):** `W1` 30s `B=1` (greedy/`beam=5`); `W2` `B=8` (homo/hetero, effective xRT); `W3` `B=32` greedy; `W4` 5s `B=1` (native product-level + precomputed `[1,128,3000]` feature parity via `ag_engine_transcribe_features_bench`); `W5` cold start and binary/VRAM footprint.

## 8. Implementation Wave Plan

- **Wave 0 (Design Gate):** Unanimous 3-LLM adversarial design sign-off (`0C/0H/0M`).
- **Wave 1 (A100 `sm_80` Engine & Gates A/P/S/Z/C/B):** Pure-Alien control plane + `sm_80` backend (`<= 350` lines/file), full gates, and A100 `W1..W5`.
- **Wave 2 (Hopper `sm_90a` Tuning):** TMA/WGMMA FA3, `sm_count` decode GEMV, opt-in FP8 (`CUDA >= 12.9`), H100 `W1..W5`.
- **Wave 3 (Docs, Audit & Pure-OSS Delivery):** `docs/ml/ml-audio-gpu.md`, certified A100/H100 results, `3/3 APPROVE 0C/0H/0M`, `STRICT_IP_HITS = 0`.

## 10. Pure-Alien (`.aln -> PTX`) Realization Addendum

The shipped implementation under `ext/ml/audio_gpu/` realizes this design in **100% Pure Alien (`.aln -> PTX`)** with zero `.cu`, `.cuh`, `.h`, `.c`, or `.cpp` source files and zero `nvcc` dependency:

- **Direct CUDA Driver & cuBLASLt FFI (`audio_drv.aln`, `audio_lt_cache.aln`):** Calls `libcuda.so.1` and `libcublasLt.so` via `(extern-c ...)` with hardened anonymous `memfd` + `MAP_SHARED` staging (`SHA-256(AT_RANDOM)`), `pthread_mutex_t`, `posix_memalign`, and `pread`.
- **Programmatic Dual-Arch PTX Emitters (`lib/ptx_models_mods/audio_gpu_ptx_*.aln`, `ext/ml/audio_gpu/audio_ptx_mod.aln`):** Pure `--caps none` modules emit 60 `sm_80` and 61 `sm_90a` PTX kernels directly (`0` local stack, `0` spills under `ptxas` and runtime enforcement).
- **Bounded Long-Form & `O(N log N)` BPE (`alien_audio_gpu.aln`, `audio_bpe.aln`):** Streams `480,000 + 400`-sample windows through `max_batch = 1` VRAM and uses integer-interned `O(N log N)` BPE.
- **Streaming Safetensors Loader (`audio_safetensors.aln`):** Strict RFC-8259 / RFC-3629 UTF-8 JSON parser (`__metadata__`, offsets `< 2^60` within `[0, data_bytes)`) with streaming SHA-256 via `lib/secret_mods/crypto_stream.aln` (`AG_LOAD_VERIFY_PINNED`, `AG_OUT_C_WEIGHTS_VERIFIED`, `expected_model_sha256`).
- **C-ABI Export & Certified Benchmarks (`audio_c_abi.aln`, `bench_whisper_v3_e2e.py`):** Exports all 7 C11 entrypoints directly from `.aln` (`load_flags in {0, AG_LOAD_VERIFY_PINNED (1), AG_LOAD_BENCH_UNVERIFIED (2)}`) with certified results in `certified_a100_sm80.json` and `certified_h100_sm90a.json` (benchmarked against `transformers 4.57.1` and `CTranslate2 4.8.4`, confirming `CI95_lower > 1.02`, `p_adj < 0.05`).
