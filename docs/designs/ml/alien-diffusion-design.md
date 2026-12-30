# AlienDiffusion: Native Pure-Alien and Direct CUDA Diffusion Transformer Inference Engine

Status: Approved (unanimous 3-LLM adversarial design review: independent reviewer, independent reviewer, independent-reviewer Sol; `0C/0H/0M`).

---

## 1. Overview, Mission, and Boundaries

AlienDiffusion (`ext/ml/diffusion/`, stripped single binary `alien-diffusion-stripped`) is a standalone Diffusion Transformer (DiT & MMDiT) inference engine combining compiled Pure Alien (`.aln`) control plane with direct CUDA/PTX kernels (`sm_80` certified, `sm_90a` 0-spill build-verified). External weights are acquired separately by users (`bench/ml/diffusion/verify_manifest.aln`); zero edits to `src/` or `lib/`.

- **Checkpoint verification:** compares the size and SHA-256 digest of every pinned file with a manifest, and rejects files that could shadow them.
  - Run `build/alien-run --lib-dir lib --lib-dir bench/ml/diffusion bench/ml/diffusion/verify_manifest.aln --flux-dir DIR --dit-dir DIR --expected-manifest FILE`. Use `--generate-manifest --out-json FILE` instead to record a new manifest.
  - Checkpoint directories must hold regular files. Symbolic links inside them are refused, so download with `hf download --local-dir DIR` instead of passing a snapshot from the Hugging Face cache.
  - A file that could shadow a pinned one must be absent. Any other result of its lookup, such as a permission or I/O error, fails the run.
  - A value that starts with `-` must be passed as `--option=VALUE`, for example `--out-json=-1`. So a forgotten value, as in `--out-json --generate-manifest`, always exits with status 2. No option may be repeated.
  - `--out-json` atomically publishes a new file of mode `0644` (less the umask) with `renameat2`. This replaces even a read-only file in a writable directory.
  - All directories of the `--out-json` path must be readable (`0755` or `0700`, not `0311` or `0711`), because `fd-openat` has no `O_PATH`, and none may be a symbolic link.
  - No file is written when `RLIMIT_FSIZE` is too small for it or, except on macOS, when `/proc/self/limits` cannot be read.
- **Two supported v1 model families (compiled-in trusted descriptors):**
  - **Family A (`AD_ARCH_FLUX`, `FLUX_1_V1` ):** Primary `Freepik/flux.1-lite-8B-alpha` (`812d3764...`, `8` double + `38` single layers, `24` heads x `128`, `D=3072`, `axes_dims_rope=[16,56,56]`, `guidance_embeds=true`, `use_dynamic_shifting=true`; also config-driven `FLUX.1-schnell` `guidance_embeds=false` ); 16-ch AutoencoderKL VAE (`[128,256,512,512]`, `scaling=0.3611`, `shift=0.1159` ); `CLIPTextModel` (12L, `D=768`,
    `max_len=77` ) + `T5EncoderModel` (24L, `D=4096`, `max_len=512`, `softmax_scale=1.0` ). Resident BF16 footprint `~24.5 GiB`.
  - **Family B (`AD_ARCH_DIT`, `DIT_XL_2_256_V1`):** Primary `facebook/DiT-XL-2-256` (`eab87f77...`, 675M, `28` layers, `16` heads x `72`, `D=1152`, `256x256`, `1000` classes, offline `.bin -> .safetensors` converter); `DDIMScheduler` (`eta=0`, `leading`) and `DPMSolverMultistepScheduler` (DPM++ 2M, `linspace`, `lower_order_final=true`, batched CFG `B_eff = 2*B`); 4-ch AutoencoderKL VAE (`scaling=0.18215`).
- **Precision & deferrals:** Certified `AD_QUANT_BF16 = 0` with FP32 TensorCore accumulation, `AD_STATE_BF16 = 0` (exact `diffusers v0.43.0` op-by-op rounding) or optional `AD_STATE_FP32 = 1`. `AD_QUANT_W4A16` and `vae_fp32 != 0` fail closed with `AD_ERR_UNSUPPORTED` in v1.

---

## 2. Two-Layer System Architecture and Public C-ABI

- **Layer 1 (`ext/ml/diffusion/*.aln`, `--lib-dir ../../../lib -O2 --out-obj` ):** `alien_diffusion.aln` (CLI `generate` /`bench`/`parity`/`inspect`), `diff_scheduler.aln` (exact `FlowMatchEuler` /`DDIM`/`DPM2M` scalar tables), `diff_slab.aln` (authoritative 256 B-aligned phase-partitioned static VRAM planner), `diff_tokenizer.aln` (100% token-ID parity with HuggingFace `CLIPTokenizer` & `T5TokenizerFast` ), `diff_image.aln`
  (Philox-4x32-10 Gaussian noise, PPM, `lib/image_mods/png.aln` ).
- **Layer 2 (`libalien_diffusion_cuda.a`, `nvcc -O3 -std=c++17` `sm_80` + `sm_90a`):** `alien_diffusion_cuda.{h,cu}`, `ad_{safetensors,kernels,flash_attn,vae_kernels,text_kernels}.cuh`.
- **Public C-ABI (`alien_diffusion_cuda.h`, `AD_ABI_VERSION = 1`):**
  - Status codes `AD_OK (0)`, `INVALID_ARG (-1)` .. `STATE (-8)`. Single-threaded opaque `int64_t handle` (`UNPREPARED -> PREPARED -> FAILED`), unified input/readback validity flags (`cond_valid`, `z0_valid`, `lat_valid`, `dpm_history_valid_for_step`), atomic `ad_ffi_prepare_run`, sticky CUDA fault -> `FAILED`, event-fenced pinned staging (`staging_done_event` + drain fallback).
  - Hard caps: `AD_MAX_STEPS=256`, `AD_GRAPH_UNROLL_MAX_STEPS=64`, `AD_MAX_BATCH=16`, `AD_MAX_TXT_LEN=512`, `AD_MAX_RESOLUTION=2048`, `AD_SLAB_ALIGN=256`.
  - 4 phase-masked slab region families (`PHASE_ALL=0x7`, `PHASE_TEXT=0x1`, `PHASE_XFORM=0x2`, `PHASE_VAE=0x4` ), strict C-contiguous `AdTensorSlotId` readbacks with phase-based overlay invalidation, `static_assert` -frozen structs (`AdModelConfig`, `AdRunConfig`, `AdScheduleTables`, `AdSlabPlan` ), 16 `ad_ffi_*` entrypoints, and authoritative C `ad_validate_slab_plan` checking alignment, overflow, phase masks, and `O(R log R)`
    interval disjointness.

---

## 3. Mathematical and Architectural Specification

- **FLUX.1 scheduler & MMDiT:** Exact FP64-scalar to FP32-array `FlowMatchEuler` shifting (`use_dynamic_shifting` `exp(mu)` or fixed `shift in [1, 64]` ), exact BF16 entry-state and Euler rounding (`AD_STATE_BF16`), exact `CombinedTimestepGuidanceTextProjEmbeddings` add order, double-stream AdaLN/QK-RMSNorm/3-axis RoPE/FlashAttention-2 -> single `ad_pack_joint_stream_bf16` -> parallel single-stream fused `W_qkv_mlp` (`21504`) +
  `ld_o = 15360` output pack -> image-only output head. 2x2 packing bijection & 3-axis RoPE (`theta=10000`, `[16,56,56]` ).
- **DiT-XL/2, CFG, DDIM & DPM++ 2M:** Batched CFG `[2*B, 4, 32, 32]`, GEMM patchify + 2D sincos embed, 28 blocks (`D=72` FA2, `norm1 eps=1e-6`, `norm3 eps=1e-5` ), op-by-op BF16 CFG on first 4 noise channels, `f64` -accumulated `alpha_bar` `cumprod`, exact op-by-op DDIM (`AD_STATE_BF16`), and terminal-first DPM++ 2M with strict order-1 no-read rule on `d_dpm_prev_x0` (avoiding `0 * NaN` / `initcheck` faults on step `0` and terminal
  `N - 1`, including `N = 1` ).

---

## 4. Native CUDA Kernel Architecture (`sm_80` + `sm_90a`, 0 Register Spills, 64-Bit Indexing)

Every kernel is gated via `-Xptxas=-v` to **`0 B` stack / `0 B` spill** on `sm_80` and `sm_90a` using `int64_t` offsets (safe past `> 2^31` elements / `> 2^32` bytes):

- **Load-time weight fusion:** Fuses QKV / QKV+MLP matrices and transposes VAE Conv2d weights into immutable `d_weight_slab`.
- **Fused Transformer kernels (`ad_kernels.cuh`):** `ad_adaln_layernorm_bf16` (2-pass centered variance), `ad_gated_residual_adaln_bf16`, `ad_qkv_qknorm_rope_pack_bf16`, `ad_{pack,slice}_*_stream_bf16`, `ad_single_gelu_pack_bf16`, `ad_step_{flow_euler,cfg_ddim,cfg_dpm2m}`.
- **Custom `sm_80` TensorCore FlashAttention-2 (`ad_flash_attn.cuh`):** Predicated Q/K/V/bias/output bounds, `-INFINITY` tail/causal masking, exact `cp.async` double-buffer single-/final-tile drains, specialized for `D=128` (FLUX), `D=72->80` padded (DiT), `D=64` (CLIP causal & T5 bidirectional + `O(S)` `bucket_lut` relative bias), plus streamed chunked-Q FP32-logit cuBLASLt attention for VAE `H=1, D=512`.
- **cuBLASLt plan cache & lossless fallback:** Transposed col-major view, alignment-checked `AlgoCheck` cache, lossless FP32 `AD_REG_GEMM_F32_STRIP` fallback (disjoint from 32 MiB `d_cublas_ws`), `deterministic_plan` default + initialized-operand autotune.
- **NHWC VAE & text encoders (`ad_{vae,text}_kernels.cuh`):** Zero-alias 3-buffer (`ping`/`pong`/`res`) + fused 2x nearest upsample `3x3` Conv2d (`~1.09 GiB` peak scratch @ `1024x1024`), 3-step deterministic Welford/Chan `GroupNorm(32)+SiLU`, tiled NHWC `im2col` + implicit-GEMM spike, non-finite-safe `ad_nhwc_to_rgb8`, and native CLIP-L + T5-XXL kernels.

---

## 5. Whole-Trajectory CUDA Graph Capture and Replay State Machine

- **Eager vs 3-tier capture (`cudaStreamCaptureModeThreadLocal`):** `use_cuda_graph == 0` runs eagerly (`AD_STAT_GRAPH_NODES = 0`); `use_cuda_graph == 1` captures `graph_step` (device `d_step_idx` for `N > 64`), `graph_vae`, and flat unrolled `graph_e2e` (step-0 init + `0..N-1` + VAE for `N <= 64`).
- **Capture recovery & zero-alloc replay gate:** Invalidated capture cleans up `tmp_graph` and checks sticky faults (`FAILED` vs `AD_ERR_GRAPH`); post-capture `cudaGraphGetNodes` rejects any `MemAlloc`/`MemFree` node; CUPTI Runtime+Driver API audit + host allocator interposer certify `0` allocations during replay.

---

## 6. Deterministic VRAM Slab, Trusted Descriptors, and Hardened Safetensors Loader

- **Phase-partitioned bump allocator (`diff_slab.aln`):** Persistent `PHASE_ALL` prefix (`0 -> base_scratch`) followed by mutually exclusive `PHASE_TEXT`, `PHASE_XFORM`, and `PHASE_VAE` overlays (`total = max(end_text, end_xform, end_vae)`, 256 B aligned).
- **Hardened zero-`mmap` loader (`ad_safetensors.cuh`, standalone):** Trusted compiled-in `FLUX_1_V1` /`DIT_XL_2_256_V1` descriptors (`config.json` checked before reads), descriptor-relative `openat(..., O_NOFOLLOW | O_NONBLOCK)` + `fstat(S_ISREG)`, basename-only multi-shard index, bounded depth-8 duplicate-key-rejecting JSON parser (`<= 64 MiB`), checked contiguous `data_offsets`, and checked `pread()` streaming into pinned host
  staging (zero `mmap` /`SIGBUS`).

---

## 7. Formal Verification Plan (`bench/verify/diffusion/`)

Pure Init-only `DiffusionProofs.lean` (`0 sorry`, `0` custom axioms, `0 #eval`, audited by `make verify-diffusion`) paired with separate differential `DiffusionEvalDriver.lean` against `diff_slab.aln`:

- **Group 1 (Schedulers):** `flow_sigma_strict_mono_rat`, `ddim_leading_bounds`, `dpm2m_linspace_bounds`.
- **Group 2 (Geometry):** `flux_pack_unpack_inv`, `flux_unpack_pack_inv`, `dit_patch_unpatch_inv`, `dit_unpatch_patch_inv`, `flux_rope_axes_valid`.
- **Group 3 (CFG):** `cfg_index_in_bounds_and_disjoint`.
- **Group 4 (Slab allocator):** `alignUp256_{mod,ge}`, `planSlab_{all_aligned,disjoint_overlapping_phases,regions_within_total,total_aligned}` + `u64` non-overflow. (Warp sync, CUDA streams, and PTX spills are covered by `-Xptxas=-v` & `compute-sanitizer`.)

---

## 8. Safety, Numerical Parity (Gate A), and Interleaved ABBA Benchmark Plan (Gate B)

- **Safety gates:** `ptx-check` (`0` spills on `sm_80` /`sm_90a`), reachable 4-tool `sanitizer-check` (`0/0/0/0` across single-tile/partial-tile FLUX, DiT DDIM/DPM2M + order-1 `nullptr` guard, fresh-handle autotune, `memcheck --padding 4096` FA2 + mutation controls, `64/65` forced graph equivalence, `> 2^31` `2048x2048 B=3` 64-bit indexing, and full real checkpoints), `test-host` (ASan/UBSan/LSan), `make verify-diffusion`,
  `STRICT_IP_HITS=0`, `sync-doc-links.aln --check`.
- **Gate A (5-stage numerical parity vs PyTorch `diffusers v0.43.0`):** (1) bitwise schedule/step/conditioning/100% tokenizer parity, (2) CLIP-L/T5-XXL cosine `>= 0.9998`, (3) teacher-forced per-step slot matrix cosine `>= 0.9998` / rel-L2 `<= 0.02`, (4) VAE `AD_SLOT_VAE_F32` cosine `>= 0.9995` & `RGB8` PSNR `>= 42 dB`, (5) 16-seed free-running pre-RGB8 finiteness check + median/min PSNR floors (`>= 28/26 dB` 512, `>= 26 dB` 1024).
- **Gate B (1x A100-80GB interleaved A-B-B-A vs eager & `torch.compile` BF16 `diffusers`):** Workloads `W1` (FLUX 512 8-step), `W2a/W2b` (FLUX 1024 8-/22-step), `W3` (DiT 256 B=1 DDIM 20-step), `W4` (DiT 256 B=4 DPM++ 2M 20-step), `W5` (cache-controlled cold start + View A/B inode-deduplicated footprint), plus `>= 1 kHz` NVML peak VRAM sampling.

---

## 9. Implementation Wave Plan

- **Wave 1:** `DiffusionProofs.lean` + `DiffusionEvalDriver.lean`, `verify_manifest.aln`, `alien_diffusion_cuda.h`, `ad_safetensors.cuh`, `ad_validate_slab_plan`, `diff_slab.aln`, `diff_scheduler.aln`, `test-host` (ASan/UBSan/LSan).
- **Wave 2:** CUDA kernels (`ad_{kernels,flash_attn,vae_kernels,text_kernels}.cuh`, `alien_diffusion_cuda.cu`), VAE Conv2d spike, `ptx-check` (0 spills), 4-tool `sanitizer-check`, CUPTI zero-alloc replay gate.
- **Wave 3:** Pure-Alien CLI (`alien_diffusion.aln`, `diff_tokenizer.aln`, `diff_image.aln`), `alien-diffusion-stripped`, 100% tokenizer + 5-stage Gate A parity.
- **Wave 4:** Gate B interleaved ABBA chase across `W1..W5` to 100% `#1`, unanimous 3-LLM code audit (`0C/0H/0M`), `docs/ml/ml-diffusion.md` & `Makefile` wiring.
