# AlienVLM: Native Pure-Alien and Dual-Architecture CUDA Vision-Language Multimodal Inference Engine

Status: approved (v16, unanimous 3/3 APPROVE with 0C/0H/0M/0L from independent reviewer, independent reviewer, and OpenAI independent-reviewer Sol).

## 1. Mission, Scope, Reuse Boundaries, Licensing, and Non-Goals

AlienVLM is a standalone, general-purpose, zero-Python Vision-Language Multimodal (VLM) inference engine built in compiled Pure Alien (`ext/ml/vlm/*.aln`) linked to a modular dual-architecture (`sm_80` / `sm_90a`) direct CUDA backend.

- **Reuse & ownership:** Reuses `lib/sjson` (`--caps none`) for `vlm_ckpt_plan.aln`, `ext/ml/embed/embed_tok.aln` (Qwen2/Qwen2.5 BPE), and header-validation idioms from `lib/ml_mobile/safetensors_stream.aln`. Decoupled from `ext/ml/serve/` (text-only), `ext/ml/embed/` (no KV cache), and `ext/ml/rt_cuda_vlm.h` / `alien_ml_rt.c`. Zero edits to `src/` or `lib/`; every `.cuh` strictly `<= 350` lines.
- **Supported model families (zero bundled weights; user supplies local `.safetensors`):**
  - `VLM_FAMILY_QWEN25_VL`: `Qwen/Qwen2.5-VL-7B-Instruct` (Apache-2.0; NaViT `depth=32, H_vit=1280, heads=16, Dh=80, I_vit=3420->3424, patch=14, temporal=2, merge=2, win=112, fullatt=[7,15,23,31]`; LLM `L=28`, 2x2 merger `5120->3584`) and opt-in `Qwen/Qwen2.5-VL-3B-Instruct` (`L=36, H=2048, I=11008, n_h=16, n_kv=2, Dh=128, V=151936`, tied `lm_head`).
  - `VLM_FAMILY_SIGLIP`: `google/siglip-so400m-patch14-384` (Apache-2.0, stock single-file F32 `model.safetensors`, `depth=27, H_vit=1152, I_vit=4304, heads=16, Dh=72->80, 27x27=729` patches, `gelu_pytorch_tanh`, `post_layernorm`, SigLIP MAP head).
- **Non-Goals (v1):** Zero Python/PyTorch runtime interop, no training, no multi-GPU TP, no multi-turn incremental prefill (`past_kv_len > 0` returns `VLM_ERR_UNSUPPORTED`).

## 2. Two-Layer Architecture and Strict Module Budget

- **Layer 1: Pure-Alien Control Plane (`ext/ml/vlm/`):**
  - `vlm_planner.aln` (`--caps none`): Closed-form static VRAM slab planner (Qwen2.5-VL + SigLIP) and normative binary64 `smart_resize` matching `transformers 5.27.1`.
  - `vlm_rope_plan.aln` (`--caps none`): Deterministic NaViT `window_index`/`reverse_index`/`cu_seqlens`/`cu_window_seqlens` bijection builder and 1-pass 3D M-RoPE `get_rope_index`.
  - `vlm_ckpt_plan.aln` (`--caps none`, uses `lib/sjson`): Parses `config.json`, `generation_config.json` (`eos_token_id = {151645, 151643}`, `pad_id = 151643`), and `.safetensors` shard manifests (`header_len <= 64 MiB`).
  - `vlm_ffi.aln` & `alien_vlm.aln`: Mutex-guarded refcounted handle table (pointer-passed `VlmSeqHandle*` / `VlmBufSpan*`, zero raw `c-ptr` escape) and standalone CLI (`--link-lib alien_vlm_cuda`).
- **Layer 2: Modular Direct C11/CUDA Backend (`ext/ml/vlm/`, every `.cuh <= 350` lines):**
  - `alien_vlm_cuda.h` (C11 ABI, `_Static_assert(sizeof(VlmSeqHandle) == 24)`, `_Static_assert(sizeof(VlmBufSpan) == 24)` ), `vlm_arena_manifest.h`, `vlm_safetensors.cuh` (chunked `pread` via `64 MiB` `A_host_stage`, `3420 -> 3424` pad, F32->BF16 RNE for SigLIP), `vlm_preprocess.cuh` (per-frame separable bicubic antialias resize + 3D patchify), `vlm_rope_norm.cuh`, `vlm_flash_varlen.cuh` (`sm_80` + `sm_90a` FA2),
    `vlm_flash_decode.cuh` (Paged KV GQA Flash-Decode + `0 B` radix Top-P sampler), `vlm_sm90_{tma,fa3_bf16,gemm}.cuh`, `vlm_{vit,llm}_engine.cuh`, `vlm_engine.cu`.

## 3. Exact Mathematical Specification

### 3.1 Family-Specific Geometry, Normative Binary64 `smart_resize`, Per-Frame Bicubic Resize, and Half-Patch Patchify

- **Oracles & create-time validation (`vlm_validate_config`):** Pinned to `transformers 5.27.1` (`Qwen2VLImageProcessorPil` / Pillow 13.0.0 for stills, `Qwen2VLVideoProcessor` for video). Enforces `max_media_items <= 64` (16 SigLIP), `max_batch <= 8` (16 SigLIP), `max_pages <= 2048`, `max_prefill <= 8192`, `max_patches <= 16384`, `max_gen <= 4096`, `max_rope_pos <= 32768`, `max_grid_side <= 512`.
- **Pre-enqueue resize staging bounds:** Total RGB `<= 64 MiB` (`rgb_in`), per-item horizontal temp `<= 24 MiB` (`rgb_horiz_tmp`), resized frame `<= 20 MiB` (`rgb_resized`), checked with overflow-safe `uint64_t` math before any GPU enqueue.
- **Normative binary64 `smart_resize` (`factor = 28`, `min_pixels = 3136`, `MAX_RATIO = 200` ):** Exact IEEE-754 binary64 evaluation (`-ffp-contract=off`) using `round_half_even_f64` without clamping to zero before rescale (`1 x 100 -> 28 x 560`; `19 x 19 -> 84 x 84`; `448 x 448 -> 448 x 448` ). Separable bicubic resize skips zero-copy when dimensions match (`<= 1` LSB vs Pillow); strided half-patch 3D patchify writes frames
  `(2*t, 2*t+1)` (or duplicates still / odd-last video frame) into `[C=3, T=2, 14, 14]` BF16 with CLIP/SigLIP normalization.

### 3.2 NaViT Window-Partition Bijection and 2D Vision RoPE

Partitions `(grid_t, llm_grid_h, llm_grid_w)` (`grid = H_out/14`, `llm_grid = grid/2`) into `<= 4 x 4` windows producing bijective `window_index` / `reverse_index` (`reverse_index[window_index[r]] == r`), strictly increasing `cu_window_seqlens` (lengths `[4, 64]`), and `cu_seqlens` per temporal slice. 2D Vision RoPE (`Dh_vit = 80`, `spatial_dim = 40`, `theta = 10000.0`, FP64 -> FP32 table `[512, 20]`).

### 3.3 ViT Blocks, 2x2 Merger (Atomic Precision-Independent Publication Check), and Per-Image-Isolated SigLIP Path

- **Checked-view & padding-disjoint GEMM dispatcher:** Every operand tracks `operand_base` (`chunk_start` on full-sequence slabs, `0` on chunk-local scratch like `mlp_gu[4096]`). Nonfinal chunks execute strictly unpadded (`M == M_pad == 4096` / `2048` / `2916`) so padding never clobbers live rows.
- **Qwen2.5-VL ViT (32 blocks) & 2x2 Merger:** RMSNorm (`eps = 1e-6`) -> QKV + 2D-RoPE -> VarlenFA (`cu_seqlens` on `[7, 15, 23, 31]`, else `cu_window_seqlens` ) -> Residual 1 -> RMSNorm -> aligned SwiGLU MLP (`3420 -> 3424`) -> Residual 2. Merger unpermutes via `A_persist.vis_embed_buf[r] = v_win[reverse_index[r]]` into raster order while checking `isfinite(val)` (`atomicMax(&d_encode_nonfinite, 1u)`); `eng->vis_epoch` is invalidated
  before overwrite and published ONLY after drain confirms `d_encode_nonfinite == 0`.
- **SigLIP-SO400M (27 blocks, per-image isolation):** `cu_seqlens[b] = 729 * b` isolates each image with `Dh = 72 -> 80` zero-padded split, `LayerNorm(eps = 1e-6)`, `gelu_pytorch_tanh`, `post_layernorm`, and dedicated cross-attention `k_vlm_siglip_map_attn` (`1` probe query per image over `[729*b, 729*(b+1))`, no probe residual).

### 3.4 Multimodal LLM Prefill, Exact-Bound 3D M-RoPE, Eager Page Ownership, and Single-Graph Decode

- **Visual manifest & 1-to-1 modality-run matching:** Validates `total_vis_tokens <= vis_backing_bytes / row_bytes`, `eng->vis_epoch` / `model_gen`, and exact 1-to-1 mapping of maximal modality runs (`151655` image / `151656` video) to manifest entries (matching `transformers 5.27.1` `get_rope_index`).
- **1-pass 3D M-RoPE (`get_rope_index`, 0 mismatches across 704 PyTorch cases):** Validates every temporal/spatial coordinate `< cfg.max_rope_pos` before narrowing and computes `decode_pos_base[b] = max_prefill_pos[b] + 1`.
- **Eager page reservation (`vlm_seq_alloc`):** Atomically reserves all `ceil(max_slots / 16)` physical pages per sequence handle (`VLM_ERR_OOM_KV` on exhaustion), validated via `(engine_id, slot_idx, seq_gen)` on every call.
- **Row-local prefill & fault isolation:** `k_vlm_rope_and_kv_write` checks finiteness on every K/V write (neutralizing nonfinite entries to `0.0` so future `V` never poisons causal rows) and latches `atomicMax(&d_prefill_row_fault[b], 1u)` (binary search over `prefill_cu_seqlens[9]`).
- **Single-graph zero-alloc decode (`G_decode[B_bucket]`, `B_bucket in {1, 2, 4, 8}`):** Explicit `ignore_eos` against `{151645, 151643}`. Per-call write-before-read scratch invariant + race-free ordered fault cut (`k_vlm_commit_row_verdict` folds `d_step_fault` into `d_row_fault`/`d_finished`/`pad_id`). Uniform Split-KV (`max_splits = 32`).
- **Deterministic `O(V)` greedy & `0 B` `Q18.110` `uint128_t` dual-4-pass radix Top-P sampler:** Greedy uses fixed-tree FP32 lowest-index tie-break; stochastic (`temperature > 0`) recomputes `uint128_t` masses on the fly from L2-resident logits (`0 B` extra VRAM, Philox-4x32-10 RNG, exact associative integer thresholds).

## 4. Dual-Architecture Execution: Ampere (`sm_80`) and Native Hopper (`sm_90a`)

- **Dual-arch dispatch:** Fatbin (`sm_80`, `sm_90a`); `vlm_engine_create` queries compute capability, SM count, and opt-in SMEM, failing closed with `VLM_ERR_UNSUPPORTED` on unsupported GPUs or FP8 on `cc != 9.0`.
- **Ampere (`sm_80`):** MMA `m16n8k16` FA2 (`Br=64, Bc=64`), stride `88` BF16 for `Dh=80`, zero-padded `Dh=72->80`.
- **Hopper (`sm_90a`):** Dynamic SMEM `<= 227 KiB`, split `128B`-swizzled TMA boxes (`Dh=128` two 64-col boxes; `Dh=80` `64+16` boxes), `+128` zero guard rows, complete PTX sync protocol (`cp.async.bulk.tensor` -> `full_bar` -> OOB `V` zeroing + `bar.sync` + `fence.proxy.async.shared::cta` -> `wgmma.fence.sync.aligned` -> `wgmma.mma_async` -> `wgmma.wait_group 0` -> `empty_bar`).
- **Opt-in Hopper FP8 (`VLM_PREC_FP8_E4M3`, `cuBLASLt >= 12.9` `OUTER_VEC_32F`):** Static per-channel weight scales + dynamic per-row activation scales on LLM/ViT linear projections; FP8-primary decode uses on-the-fly FP8-dequant GEMV.

## 5. Closed-Form Static VRAM Arena Ledger and Zero-Alloc Invariant

One `cudaMalloc` slab (all regions 256B-aligned) + `64 MiB` `cuBLASLt` workspace + `64 MiB` pinned `A_host_stage`:

- **Preset 1 (`Qwen2.5-VL-7B`, BF16):** `W_vit 1.2625 GiB`, `W_llm 14.1852 GiB`, `KV_cache 1.7500 GiB`, `A_persist 44.524 MiB` (13 itemized sub-buffers), `A_work = max(vit 653.9, prefill 539.8, decode 9.3) MiB` -> **Total `17.9423 GiB`** (`FP8-Primary 11.3370 GiB`; `FP8-Dual 24.6656 GiB`).
- **Preset 2 (`SigLIP-SO400M`, BF16, `B <= 16`):** `W_vit 0.7976 GiB`, `A_persist 0.035 MiB`, `A_work 474.841 MiB` -> **Total `1.3239 GiB`**.
- **Readiness warmup & Gate Z:** `vlm_engine_create` + `vlm_engine_load_safetensors` warm all 4 decode graphs (`G_decode[1,2,4,8]`) and exact padded cuBLASLt GEMM buckets. Gate Z verifies `0` calls to host/CUDA allocators post-readiness across unseen admitted shapes.

## 6. Public C11 ABI (`ext/ml/vlm/alien_vlm_cuda.h`), Split Allocation-Kind Authorization, Custody, and Reload Safety

- **Pointer-passed `VlmBufSpan` & allocation-kind authorization:** Checks non-NULL, `required_bytes <= capacity_bytes`, pointer wrap safety, and overlap rejection. `VLM_MEM_DEVICE` requires 16B alignment, `cudaMemoryTypeDevice` on `eng->device_id`, and branches on allocation kind: standard (`ctx == eng->cu_ctx` + `cuMemGetAddressRange` ), stream-ordered pool (`CU_POINTER_ATTRIBUTE_RANGE_START_ADDR/SIZE`), or VMM (`ctx == NULL && pool
  == NULL`, accepted for read-only inputs via granule-walk access check; writable VMM outputs return `VLM_ERR_UNSUPPORTED` in v1).
- **Context restore, custody & DMA quarantine:** Every entry point saves/restores caller `CUcontext` (`cuCtxPushCurrent`/`PopCurrent`). `VlmError` reports `VLM_DMA_DRAINED (0)` vs `VLM_DMA_UNPROVEN_QUARANTINE (1)`. On failed Class 2 drain or Class 3 context loss, latches `eng->dma_quarantined = 1` and skips `cudaFree`/`cudaFreeHost` on destroy so active DMA cannot corrupt freed memory.
- **Chunked safetensors loader & reload safety:** `vlm_engine_load_safetensors` rejects `VLM_ERR_BUSY` while any sequence is live, bumps `model_gen`, invalidates `vis_epoch = 0`, streams `<= 64 MiB` BF16 (or `<= 32 MiB` F32 -> BF16 RNE for SigLIP) through `A_host_stage` with mandatory per-slot completion sync before reuse, and re-runs full readiness warmup. Externally serialized via `in_flight` atomic guard (`VLM_ERR_BUSY`).

## 7. Formal Verification Plan (`bench/verify/vlm/`, Init-Only Lean 4)

Init-only Lean 4 (`0 sorry`, `0 admit`, `0 axiom`, `0 native_decide`, `-DwarningAsError=true`, wired into `Makefile` `verify-vlm` -> `make verify` via `bench/verify/run_verify.aln --verify-acr-file`):

- `diff_planner_check.lean` + `check_vlm_conformance.aln`: 3-way conformance bridge across Lean, `vlm_planner.aln`/`vlm_rope_plan.aln`, and C `vlm_compute_arena_plan`/`vlm_validate_config` (covering Qwen2.5-VL 7B/3B, SigLIP, `smart_resize`, M-RoPE, modality runs, and GEMM chunk bounds).
- `VlmGeometryProofs.lean`: NaViT `window_index`/`reverse_index` bijection, `cu_seqlens` bounds, `3420 -> 3424` pad, padding disjointness, visual scatter & KV slot safety.
- `VlmArenaProofs.lean`: 256B-aligned monotonic carving (`carveRegions_disjoint`) and `uint64_t` overflow safety for both presets.

## 8. Verification Gates and Interleaved Benchmark Methodology

### 8.1 Mandatory Correctness, Safety, and Hygiene Gates

- **Gate P:** `make verify-vlm` + `check_vlm_conformance.aln` (`0 sorry`).
- **Gate C:** `-std=c11 -Wall -Wextra -Werror -pedantic`, `<= 350` lines/file, Host ASan, CUDA allocation-kind/context-bind tests, and compiled Alien FFI tests.
- **Gate S:** `0` stack frame / `0` spills on `sm_80` and `sm_90a` + PTX audit confirming `atom.global.max.u32` on fault latches.
- **Gate M:** 4-tool `compute-sanitizer` (`0 errors`, `0 hazards`) across SigLIP `B=6/15/16`, `G_decode[4]` (`B=3`), and `A_work` overwrite sequences.
- **Gate Z:** Zero steady-state host/CUDA allocations across unseen tail shapes.
- **Gate N (`bench/ml/vlm/verify_parity.aln` + thin `bench/ml/vlm/verify_parity.py` HF worker):** The comparator checks the original thresholds, with a `1e-12` margin on every float limit so rounding differences from NumPy cannot turn a rejection into a pass. SigLIP at `B=1` and `B=16` needs cosine `>= 0.9995` and rel L2 `<= 0.015`. Qwen2.5-VL vision needs 448x448 cosine `>= 0.997` with rel L2 `<= 0.07`, and 224x448 cosine `>= 0.999` with rel L2 `<= 0.03`. Prefill logits need cosine `>= 0.9995` and softmax KL `<= 1e-3`, while their rel L2 is only printed. Decode needs two 64-token streams, a common prefix of at least 16, and `64/64` teacher-forced per-step argmax matches, which is not the same as 64/64 greedy agreement. Nonfinite, missing, truncated or wrongly sized tensors fail the run. This gate does not check `smart_resize` or bicubic resizing; those are covered by the conformance checks in section 7.
- **Gate I:** `STRICT_IP_HITS=0`, zero `src/`/`lib/` diffs, zero em dashes/tables, `sync-doc-links.aln --check`.

### 8.2 Interleaved Benchmark Methodology (Work-Equivalent, Apples-to-Apples)

- **Workloads (`temperature = 0`, `ignore_eos = true`, identical `smart_resize`/`max_pixels`/`input_ids`, no cached media UUIDs):** `W1` Qwen2.5-VL-7B `448x448` (256 merged tokens, 64 emitted); `W2` `1024x1024 -> 1036x1036` (1,369 tokens); `W3` `1024x1536 -> 1036x1540` (2,035 tokens); `W4` multi-image `4 x (448x448)`; `W5` batched ViT `B = 8`; `W6` SigLIP `B = 1` & `B = 16` at `384x384`.
- **Rivals & stats:** Matched BF16 weights & activations against `PyTorch + transformers 5.27.1` (`flash_attention_2` + `StaticCache` + `torch.compile`), `vLLM` (`--dtype bfloat16 --no-enable-prefix-caching --mm-processor-cache-gb 0`), and `SGLang` (`--disable-radix-cache`). Latin-square interleaved blocks (`>= 5` warmup, `>= 5` blocks, `>= 20` timed iters) reporting phase timings, median, IQR, and paired speedup CI.

## 9. Implementation Wave Plan

- **Phase 0:** Unanimous 3-LLM design review (`0C/0H/0M`).
- **Wave 1:** `bench/verify/vlm/` (Gate P), modular `ext/ml/vlm/` (`sm_80`, Gates C/S/M/Z/N), and A100 `W1..W6` `#1` sweep.
- **Wave 2:** Exclusive H100 `sm_90a` TMA/FA3/FP8 tuning (`W1..W6`).
- **Wave 3:** Read-only 3-LLM adversarial audit (`0C/0H/0M`), Gate I, consolidation review, `docs/ml/ml-vlm.md`, and Light/Dark SVGs.
