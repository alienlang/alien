# AlienVLM Pure-Alien Dual-Arch (A100 sm_80 + Hopper sm_90a) Design Specification

Status: implementation-ready (v6; 3-LLM 5-round pre-implementation review complete: Neon APPROVE 0C/0H/0M/0L, Opus APPROVE 0C/0H/0M/0L, GPT-6.2 Sol R5 6 final spec tightenings incorporated verbatim).

## 1. Executive Summary and Scope Separation

AlienVLM ships 38 portable PTX 7.0 (`sm_80`) kernels and 3 Hopper PTX 8.5 (`sm_90a`) kernels emitted by Pure-Alien modules in `lib/vlm_ptx_*.aln`, consumed by `ext/ml/vlm/emit_vlm_ptx.aln` to build `ext/ml/vlm/libalien_vlm_cuda.so`. Existing `bench/ml/vlm/results.json` stores historical unranked A100 serving-configuration measurements (`a100_sxm4_80gb_abba`) and historical H100 native `sm_90a` standalone/E2E measurements (`h100_95gb_hbm3_native_sm90a`), but lacks a matched-work, shared-weight, paired ABBA certification scorecard against strong PyTorch Eager and `torch.compile` rivals on both A100 (`sm_80`) and H100 (`sm_90a`).

This design separates two layers while keeping `ext/`, `src/`, `tools/`, root `README.md`, `docs/assets/*.svg`, `bench/perf_guard/budgets.json`, and `lib/vlm_ptx_all.aln` strictly frozen:

1. **Layer 1: ABI-Preserving In-Place PTX Upgrades (`lib/vlm_ptx_{ops,sm90}.aln`):**
   - Preserve exact entry counts (`38` in `vlm-sm80-ptx-str`, `3` in `vlm-sm90-ptx-str`), exact entry names, exact parameter ABIs, and exact launch shared-memory contracts so frozen `ext/ml/vlm/libalien_vlm_cuda.so`, `ext/ml/vlm/test_vlm_sm90_ptx.aln`, `make -C ext/ml/vlm all`, `make -C ext/ml/vlm hopper-test` (on H100), `make verify-vlm`, and `tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln` pass with zero `ext/` edits.
   - `k_vlm_sm90_fa3_varlen_bf16_d128` (`lib/vlm_ptx_sm90.aln`) stays at its 2-stage `65,600 B` dynamic shared-memory ABI and legacy `.maxntid 384, 1, 1` + `.minnctapersm 1` directives because frozen `ext/ml/vlm/vlm_vit.aln:37-38` and `ext/ml/vlm/test_vlm_sm90_ptx.aln:108` launch it with `65600` bytes.
   - `k_vlm_bf16_to_fp8_rowwise` (`lib/vlm_ptx_sm90.aln`) keeps its `1e-12f` scale floor (`0f2B8CBCCC`) and fault-latch ABI.
   - `k_vlm_rmsnorm` (`lib/vlm_ptx_ops.aln`): drop-in BF16 production upgrade removing the second activation global-load pass when `ceil(H / 8) <= 2 * %ntid.x` (e.g., `H <= 4096` at 256 threads) by caching `x` in registers during the sum-of-squares reduction (still reading `gamma` once and preserving the two-pass fallback whenever `ceil(H / 8) > 2 * %ntid.x`).
   - `k_vlm_decode_gemv_fp8` (`lib/vlm_ptx_sm90.aln`): standalone Hopper FP8 kernel upgrade (frozen `ext/ml/vlm/vlm_engine.aln:421` admits only `VLM_PREC_BF16`, so this kernel is exercised by `test_vlm_sm90_ptx.aln` and the standalone benchmark harness, not production BF16 serving). Requires natural 2-byte BF16 alignment on `X` (`(X & 1) == 0`; odd byte addresses are rejected fail-closed before launch). Adds a guarded 2x-unrolled 128-bit `ld.global.nc.v4.u32` fast path when `(K & 15) == 0 && (X & 15) == 0 && (W_fp8 & 15) == 0` (plus a `512`-element `v4.u32` tail), falling back to the 64-bit `v2.u32` 8-element path when `(K & 7) == 0 && (X & 15) == 0 && (W_fp8 & 7) == 0`, and to a scalar byte/BF16 remainder loop for any 2-byte-aligned non-16B `X`, arbitrary 1-byte-aligned `W_fp8`, or `K % 8 != 0`.
   - Production `k_vlm_paged_gqa_split` / `k_vlm_paged_gqa_merge` (`lib/vlm_ptx_decode.aln`) remain untouched.
2. **Layer 2: Standalone Dual-Arch Pure-Alien VLM Benchmark Engine (`lib/vlm_ptx_bench_sm80.aln`, `lib/vlm_ptx_sm90_ext.aln`, `bench/ml/vlm/bench_vlm_pure_aln.aln`):**
   - Two decoupled benchmark PTX modules (zero new imports in `lib/vlm_ptx_all.aln`):
     - `lib/vlm_ptx_bench_sm80.aln` (`.target sm_80`, PTX 7.0, portable across `sm_80`, `sm_90`, `sm_90a`).
     - `lib/vlm_ptx_sm90_ext.aln` (`.target sm_90a`, PTX 8.5, loaded strictly on exact Hopper compute capability `cc_major == 9 && cc_minor == 0` with TMA support, matching `docs/designs/ml/alien-pure-aln-gpu-design.md:93-103`).
   - **Strict Device & Scorecard SKU Eligibility Profiles:** Module admission for `lib/vlm_ptx_sm90_ext.aln` requires exact Hopper compute capability `cc_major == 9 && cc_minor == 0` with TMA support (matching `docs/designs/ml/alien-pure-aln-gpu-design.md:93-103`). In addition, each named scorecard enforces an explicit SKU allowlist before execution: the A100 scorecard (`a100_pure_aln_dual_arch_abba` in `bench/ml/vlm/results.json`) admits strictly `{"NVIDIA A100-SXM4-80GB", "NVIDIA PG509-210"}` (`NVIDIA PG509-210` is the canonical NVIDIA board ID for A100-SXM4-80GB, verified `cc == 8.0 && total_mem >= 75 GiB && bus_width == 5120`); the H100 scorecard (`bench/ml/vlm/results_h100.json`) admits strictly HBM3 H100 SKUs `{"NVIDIA H100 80GB HBM3", "NVIDIA H100 SXM5 80GB", "NVIDIA H100 95GB HBM3", "NVIDIA H100"}` with verified HBM3 memory bus width `>= 5120`-bit (`cc == 9.0` with TMA, explicitly rejecting HBM2e `NVIDIA H100 PCIe` and `NVIDIA H200` / non-H100 SKUs, verified by a Gate M negative SKU-rejection unit test). Any ineligible device is rejected fail-closed before module load.
   - **Honest Scope & Gate P Boundary:** Scorecards from `bench_vlm_pure_aln.aln` carry `scope: "standalone_pure_aln_vlm_exact_topology_synthetic_weights"` and are unpromoted standalone records (frozen `README.md` and `docs/assets/*.svg` are untouched; any future public promotion is coordinated with the docs maintainer). Existing Lean 4 Gate P proofs (`bench/verify/vlm/*.lean`) certify `ext/ml/vlm/`'s production arena layout, not the standalone benchmark slab layout.
   - All 6 existing top-level keys in `bench/ml/vlm/results.json` (`engine`, `version`, `models`, `certification_gates`, `a100_sxm4_80gb_abba`, `h100_95gb_hbm3_native_sm90a`) remain byte-identical. The new A100 ABBA block is added under `a100_pure_aln_dual_arch_abba`; the H100 ABBA scorecard is written to `bench/ml/vlm/results_h100.json`.

Design targets are hypotheses tested by Gate A; no performance win is claimed prior to certified measurement. Any trailing row is reported as `Active WIP (optimization in progress)` unless a hardware ceiling is demonstrated.

## 2. File Manifest, Freeze Rules, and Perf-Guard Budget Accounting

### 2.1 Strictly Frozen Paths and Zero-Overlap Boundaries

- **Hard-frozen (0 lines modified):** `ext/` (including `ext/ml/vlm/`), `src/`, `tools/`, root `README.md`, `docs/assets/*.svg`, `bench/perf_guard/budgets.json`, and `lib/vlm_ptx_all.aln`.
- **Active-lane exclusion (0 files touched):** `bench/ml/infer/`, `bench/ml/train/`, `bench/ml/long_horizon_train/`, `bench/ml/8b_grpo/`, `bench/ml/results_a100_vit.json`, `bench/ml/results_a100_multimodal_oss.json`, and all files under `lib/ml/`.
- **Retained legacy evidence (0 files deleted):** `bench/ml/vlm/test_vlm_gates.cu` (312 LOC) and `bench/ml/vlm/test_gate_m_race.cu` (77 LOC) remain intact.

### 2.2 Allowed File Manifest and Required Bundle Entry Manifests

- **In-place PTX upgrades (`lib/`):**
  - `lib/vlm_ptx_ops.aln`: register-cached `k_vlm_rmsnorm` (preserving 38-entry `vlm-sm80-ptx-str`).
  - `lib/vlm_ptx_sm90.aln`: guarded `v4.u32` + `v2.u32` + scalar fallback in `k_vlm_decode_gemv_fp8` (preserving 3-entry `vlm-sm90-ptx-str`).
- **Required entries in `lib/vlm_ptx_bench_sm80.aln` (15 entries, `.target sm_80`):**
  1. `k_vlm_bench_init_bf16_2d`
  2. `k_vlm_bench_init_rgb8`
  3. `k_vlm_bench_qwen_patchify_pad`
  4. `k_vlm_bench_siglip_patchify_pad`
  5. `k_vlm_bench_siglip_qkv_pad80`
  6. `k_vlm_bench_rmsnorm_res`
  7. `k_vlm_bench_vit_swiglu_pad`
  8. `k_vlm_bench_l2_stabilize`
  9. `k_vlm_bench_prefill_rope3d_kv`
  10. `k_vlm_bench_decode_embed`
  11. `k_vlm_bench_decode_rope3d_kv`
  12. `k_vlm_bench_paged_gqa_split`
  13. `k_vlm_bench_paged_gqa_merge`
  14. `k_vlm_bench_greedy_stage1`
  15. `k_vlm_bench_greedy_stage2_commit`
  - Optional empirically-ablated candidate (tracked separately from required manifest): `k_vlm_bench_gemv_smemx_bf16`.
- **Required entries in `lib/vlm_ptx_sm90_ext.aln` (4 entries, `.target sm_90a`, reusing low-level ISA helpers from `lib/ml/cuda_hopper_sm90a_isa.aln`):**
  1. `k_vlm_sm90_fa3_d128_3s`
  2. `k_vlm_sm90_fa3_d80_full`
  3. `k_vlm_sm90_fa3_d80_win`
  4. `k_vlm_sm90_decode_swiglu_fp8`
  - Optional empirically-ablated candidate (tracked separately): `k_vlm_sm90_gemm_bf16_aligned`.
- **Tests (`tests/ml/` + narrow single-line runner registrations):**
  - `tests/ml/llm/vlm_sm90a_ptxas_test.aln` (wired in `tests/run_pkg_test.aln`).
  - `tests/ml/llm/vlm_sm90a_cert.aln` (wired in `tests/ml/run_ml_tests.aln` under `vlm_sm90a` and `cuda`).
- **Benchmark harness, rival, scorecards, and docs:**
  - `bench/ml/vlm/bench_vlm_pure_aln.aln`
  - `bench/ml/vlm/bench_vlm_pt_worker.py` (clean readable rival baseline, zero minification, target `<= 550` LOC covering full 3-stage ViT+prefill+decode `torch.compile` + `CUDAGraph` replay verification + KV-mask oracle + full tensor digest; exempt under `bench-rival-baseline-p` in `tools/scripts/check_pre_push.aln:86-93`, strictly a PyTorch model rival with zero orchestration/reporting/bootstrap logic)
  - `bench/ml/vlm/results.json` (append-only `a100_pure_aln_dual_arch_abba`), `bench/ml/vlm/results_h100.json`
  - `docs/designs/ml/alien-vlm-pure-aln-design.md`, `docs/designs/README.md` (already indexed), `docs/ml-vlm.md`.

### 2.3 Perf-Guard Gate 1 and Gate 2 Accounting

- **`size.lib_ml.loc`:** Net delta `0` LOC.
- **`size.lib.loc`:** Base `1,789,368` LOC vs Gate 2 cap `1,887,000` (`1,850,000 + 200 bp`) and Gate 1 `+20 bp` matched-baseline cap `+3,578` LOC (`lib/perf_guard_verdict.aln:279-282`). Planned net delta across `lib/vlm_ptx_*.aln` is `<= +1,800` LOC, verified by a matched before/after `perf-guard` check (and re-measured against the integration base). Every `.aln` file `<= 2,000` LOC; every function `<= 120` LOC.
- **Non-`.aln` discipline:** `frozen_convertible_non_aln_delta = 0`, `size.ext_ml_cu.loc` delta `0`, `size.tests_non_aln.loc` delta `0`.

## 3. Exact Model Equations, Workloads, Fixtures, Physical Layouts, and VRAM Ledger

### 3.1 Exact Model Equations and Execution Order

1. **`Qwen/Qwen2.5-VL-7B-Instruct` (Untied BF16 = `8.292B` params = `15.45 GiB`):**
   - **Pre-Resized Input Boundary:** Both arms receive pre-resized canonical `smart_resize` RGB8 uint8 tensors on GPU (`smart_resize` binary64 math is verified separately in Gate C/M). Timed preprocessing runs normalization `(x / 255.0 - mean) / std` (`mean = [0.48145466, 0.4578275, 0.40821073]`, `std = [0.26862954, 0.26130258, 0.27577711]`), temporal duplication (`T_patch = 2`), channel-first patchify to `[N_patches, 1176]` padded in `k_vlm_bench_qwen_patchify_pad` to physical stride `1184` (leaving production `k_vlm_qwen_patchify_frame` untouched), followed by the **patch embedding projection `Linear(1184, 1280)` (without bias, matching production `ext/ml/vlm/vlm_vit.aln:365-369` over the zero-padded `1184` benchmark stride, logical `1176`)** into `[N_patches, 1280]`.
   - **NaViT Window Planning (`O(N_patches)`):** Partition 2D patch grid `(H_p, W_p)` into `8x8` patch (`112x112` px) windows (ragged edge windows `4, 12, 16, 48` on `W2`/`W3`), computing `win_perm[N_patches]`, `win_inv_perm_merged[N_vis]`, `win_cu_seqlens`, and O(1) tile-to-window table. Multi-image (`W4`) uses disjoint image segments.
   - **ViT Encoder (32 layers, `H_vit = 1280`, `n_h = 16`, `Dh = 80`, logical `I_vit = 3420`, physical `I_vit_pad = 3424`, `eps = 1e-6`):**
     - `RMSNorm -> QKV Linear(1280, 3840) + bias -> 2D Split-Half RoPE -> Attention -> O Linear(1280, 1280) + bias + res -> RMSNorm -> SwiGLU(Gate/Up Linear(1280, 3420 [3424 pad]) + bias, SiLU(gate)*up with cols [3420..3424) zeroed) -> Down Linear(3424, 1280) + bias + res`.
     - **2D Split-Half RoPE (`theta = 10000.0`):** `40` rotary pairs per head: `20` H pairs `(d, d + 40)` for `d in [0..20)` (`freq_d = theta^(-2*d/40)`) and `20` W pairs `(d, d + 40)` for `d in [20..40)` (`freq_{d-20}`), `128` threads/CTA (`8` threads/head x `5` pairs/thread).
     - Layers `{7, 15, 23, 31}` run per-image full attention; the other `28` layers run `112x112` window attention (`<= 64` patches/window).
   - **Post-ViT 2x2 Merger + Inverse Un-Permutation:** Window-ordered `[N_patches, 1280]` is contiguous as `[N_vis, 5120]` (`N_vis = N_patches / 4`). Apply `RMSNorm(1280)` per patch -> `Linear(5120, 5120) + bias -> GELU -> Linear(5120, 3584) + bias` -> apply `win_inv_perm_merged[N_vis]` -> scatter into LLM prompt embeddings at exact visual placeholder positions (`151655`).
   - **LLM Decoder (28 layers + Final RMSNorm + LM Head; `H = 3584`, `n_q = 28`, `n_kv = 4`, `Dh = 128`, `I = 18944`, `V = 152064`, `eps = 1e-6`, untied `embed` and `lm_head`):**
     - Each layer: `RMSNorm -> QKV Linear(3584, 4608) + bias -> 3D M-RoPE + Paged KV Write -> Causal GQA Attention -> O Linear(3584, 3584) + res -> RMSNorm -> Gate+Up SwiGLU(3584 -> 18944) -> Down Linear(18944, 3584) + res`.
     - **Final Head (`ext/ml/vlm/vlm_llm.aln:245`, `vlm_decode.aln:206-207`):** `Final RMSNorm(3584) -> LM-Head Linear(3584, 152064) -> Greedy Argmax`.
     - **3D Split-Half M-RoPE (`theta = 1000000.0`):** `64` pairs `(d, d + 64)` (`freq_d = theta^(-2*d/128)`), sections `[0, 16)` T, `[16, 40)` H, `[40, 64)` W. Text tokens use `(p, p, p)`. Each image run `k` with merged grid `(H_m = H_p / 2, W_m = W_p / 2)` uses `(p_start, p_start + r, p_start + c)` for `r in [0..H_m), c in [0..W_m)`, advancing the subsequent text position counter by `max(H_m, W_m)` (in merged-grid units, matching `ext/ml/vlm/vlm_mrope.aln`). Decode step `s >= 0` uses `(max_prefill_pos + 1 + s)` across all 3 axes.
     - **6D Paged KV Cache:** `[L = 28, 2 (K=0, V=1), num_pages, page_size = 16, n_kv = 4, Dh = 128]`. Per-token BF16 decode reads `~13.17 GiB` of LLM layer + `lm_head` weights.
2. **`google/siglip-so400m-patch14-384` (BF16 = `856,463,104 B` = `0.798 GiB`):**
   - `384x384` RGB8 -> normalize `(x / 255.0 - 0.5) / 0.5` -> `729` (`27x27`) patches `[B, 729, 588 -> 592 pad]` -> `Linear(592, 1152) + bias + learned_pos_emb[729, 1152]`.
   - `27` encoder layers (`H = 1152`, `n_h = 16`, `Dh = 72`, `I = 4304`, `eps = 1e-6`): `LayerNorm -> QKV Linear(1152, 3456) + bias -> Bidirectional Attention (16 x 72) -> O Linear(1152, 1152) + bias + res -> LayerNorm -> FC1(1152, 4304) + bias -> GELU-tanh -> FC2(4304, 1152) + bias + res`.
   - **Post-Encoder LayerNorm + Exact MAP Head (`ext/ml/vlm/vlm_vit.aln:461-486`):** `LayerNorm(1152)` on `729` tokens -> learned probe `[B, 1, 1152]` via `W_q + b_q`, tokens via `W_k + b_k` and `W_v + b_v` -> cross-attention (`16 x 72`, `scale = 1/sqrt(72)`) -> `O Linear(1152, 1152) + bias` (no residual) -> `h_pool` -> `LayerNorm(1152)` -> `FC1(1152, 4304) + bias -> GELU-tanh -> FC2(4304, 1152) + bias + h_pool` -> `[B, 1152]`.

### 3.2 Benchmark Workload Matrix

- **Primary Matched-Work BF16 Matrix (7 workloads, A100 `sm_80` and H100 `sm_90a`):**
  - `W1_448x448`: Qwen2.5-VL-7B, 1x `448x448` (`1024` patches -> `256` vis at `[3..259)` + `28` text = `284` prefill tokens) + `63` greedy decode tokens.
  - `W2_1024x1024`: Qwen2.5-VL-7B, 1x pre-resized `1036x1036` (`74x74 = 5476` patches -> `1369` vis at `[3..1372)` + `28` text = `1397` prefill tokens) + `63` greedy decode tokens.
  - `W3_1024x1536`: Qwen2.5-VL-7B, 1x pre-resized `1036x1540` (`74x110 = 8140` patches -> `2035` vis at `[3..2038)` + `28` text = `2063` prefill tokens) + `63` greedy decode tokens.
  - `W4_4x448`: Qwen2.5-VL-7B, 4x `448x448` (`4096` patches -> 4 runs of `256` vis tokens at exact prompt start indices `{3, 265, 527, 789}`, `40` text tokens total = `1064` prefill tokens) + `63` greedy decode tokens.
  - `W5_Qwen_B8_ViT`: Qwen2.5-VL-7B ViT+Merger encoder-only, `B = 8` x `448x448` (`8192` patches across 8 disjoint segments).
  - `W6_SigLIP_B1` and `W6_SigLIP_B16`: SigLIP-SO400M-384 full encoder + MAP head, `B = 1` and `B = 16` x `384x384`.
- **Separate Hopper W8A16 FP8 Decode Ablation (H100 `sm_90a` only, excluded from BF16 rankings):**
  - `W1_448x448_fp8_w8a16`: Qwen2.5-VL-7B W1 with BF16 prefill and Hopper W8A16 FP8 E4M3 decode GEMV + fused FP8 Gate+Up SwiGLU. W8A8 FP8 prefill GEMM is out of scope.

### 3.3 Keyed Counter Fixture Generator and Canonical Unique Tensor ID Manifest

Both AlienVLM (`k_vlm_bench_init_bf16_2d`, `k_vlm_bench_init_rgb8`) and PyTorch (`bench_vlm_pt_worker.py`) use a **2-round keyed counter construction** built on `fmix32` (provably eliminating additive shift collisions across arbitrary tensor sizes):

- `mul32(a, b)`: PTX `mul.lo.u32`; PyTorch `int64` 16-bit split `(((a & 0xFFFF) * b) + (((((a >> 16) & 0xFFFF) * b) & 0xFFFF) << 16)) & 0xFFFFFFFF` (max `<= 2.82e14 << 2^63 - 1`, zero `int64` overflow; verified bit-exact with `(a * b) & 0xFFFFFFFF`).
- `fmix32(x)`: `x = mul32((x ^ (x >> 16)) & 0xFFFFFFFF, 0x85EBCA6B)`; `x = mul32((x ^ (x >> 13)) & 0xFFFFFFFF, 0xC2B2AE35)`; `return (x ^ (x >> 16)) & 0xFFFFFFFF`.
- **Keyed Counter (`keyed_hash(tensor_id, idx64)` over supported fixture domain `idx64 < 2^32`, where every tensor uses logical row-major index `idx64 = u64(row) * u64(cols_active) + u64(col)`, max Qwen tensor `152064 * 3584 = 544,997,376 < 2^32` so `hi == 0`):**
  - `k0 = fmix32(tensor_id)`, `k1 = fmix32((tensor_id ^ 0x9E3779B9) & 0xFFFFFFFF)`.
  - `lo = u32(idx64 & 0xFFFFFFFF)`, `hi = u32(idx64 >> 32)` (asserted `hi == 0` in Gate M for all model/input fixtures).
  - `ctr_mix = fmix32((lo ^ mul32(hi, 0x85EBCA6B) ^ k1) & 0xFFFFFFFF)`.
  - `h = fmix32((ctr_mix ^ k0) & 0xFFFFFFFF)`.
  - Over the supported fixture domain (`idx64 < 2^32`, `hi == 0`), `fmix32` is a bijection on `u32`, so every distinct `(tensor_id, idx64)` inside a tensor is collision-free and distinct `tensor_id` values never produce shifted copies of one another.
- **Canonical Unique `u32` Tensor ID Table (asserted strictly unique in Gate M across all tensors & fixtures):**
  - `Qwen_ViT` (`1000..1999`): `1000` = `patch_proj_w [1280, 1176 pad 1184]`; layer `l in 0..31` uses `1024 + l * 16 + p` (`p = 0:norm1_w, 1:qkv_w, 2:qkv_b, 3:o_w, 4:o_b, 5:norm2_w, 6:gate_w, 7:gate_b, 8:up_w, 9:up_b, 10:down_w, 11:down_b`).
  - `Qwen_Merger` (`2000..2099`): `2000:ln_w`, `2001:fc1_w`, `2002:fc1_b`, `2003:fc2_w`, `2004:fc2_b`.
  - `Qwen_LLM` (`3000..3999`): `3000:embed_w [152064, 3584]`, `3001:final_norm_w [3584]`, `3007:lm_head_w [152064, 3584]` (amended from initial draft `3002`: `3002` accidentally produced 12 exact 0-ULP BF16 top1-top2 logit ties with margins `0.000..0.016` on `W2`/`W3`, yielding `56-57/63` argmax despite `cos >= 0.9998`; `3007` preserves the exact `(0.0f, -21)` distribution with clean `>= 0.406` top1-top2 margins across `W1..W4`); layer `l in 0..27` uses `3024 + l * 16 + p` (`p = 0:norm1_w, 1:qkv_w, 2:qkv_b, 3:o_w, 4:norm2_w, 5:gate_w, 6:up_w, 7:down_w`).
  - `SigLIP` (`4000..4999`): `4000:patch_w [1152, 588 pad 592]`, `4001:patch_b [1152]`, `4002:pos_emb [729, 1152]`, `4003:post_ln_w`, `4004:post_ln_b`, `4005:map_probe [1, 1152]`, `4006:map_q_w`, `4007:map_q_b`, `4008:map_k_w`, `4009:map_k_b`, `4010:map_v_w`, `4011:map_v_b`, `4012:map_o_w`, `4013:map_o_b`, `4014:map_ln_w`, `4015:map_ln_b`, `4016:map_fc1_w`, `4017:map_fc1_b`, `4018:map_fc2_w`, `4019:map_fc2_b`; layer `l in 0..26` uses `4032 + l * 16 + p` (`p = 0:ln1_w, 1:ln1_b, 2:qkv_w, 3:qkv_b, 4:o_w, 5:o_b, 6:ln2_w, 7:ln2_b, 8:fc1_w, 9:fc1_b, 10:fc2_w, 11:fc2_b`).
  - `Inputs` (`5000..5099`): `5001..5007` = RGB8 image fixtures for `W1..W6_B16`; `5011..5014` = prompt token-ID fixtures for `W1..W4`.
- **Exact BF16 / RGB8 / Token-ID Mapping:**
  - BF16: padded cols `[cols_active..cols_stride)` = exact `0x0000`; active cols compute `q = int32(keyed_hash(tid, idx64) >> 16) - 32768`, `val_f32 = base + float32(q) * ldexp(1.0f, exp2)` with exact dyadic `(base, exp2)`: `(0.0f, -21)` for all projection/head weights, `(0.0f, -20)` for embeddings/biases/probe, `(1.0f, -21)` for norm gammas (binary32 exact, zero rounding/FMA variance), RNE `cvt.rn.bf16.f32` / `.to(torch.bfloat16)` with `-0.0` canonicalized to `0x0000`.
  - RGB8: `u8(keyed_hash(input_id, pixel_idx) >> 24)`.
  - Prompt IDs: text slots use `100 + (keyed_hash(prompt_id, pos) % 30000)`; visual slots use `151655` at Section 3.2's exact indices.
- **Pre-Timing Attestation & Literal Known-Answer Vectors:** Gate M verifies exact literal outputs:
  - `(tid=1000, idx=0)` -> `h=0x7431fd9a`, `q=-3023`, `bf16=0xbabd`
  - `(tid=1000, idx=1)` -> `h=0xe6c76e8c`, `q=26311`, `bf16=0x3c4e`
  - `(tid=1000, idx=1175)` -> `h=0xf878a923`, `q=30840`, `bf16=0x3c71`
  - `(tid=3000, idx=0)` -> `h=0x8244c50a`, `q=580`, `bf16=0x3a11`
  - `(tid=3000, idx=1)` -> `h=0x98f02266`, `q=6384`, `bf16=0x3bc8`
  - `(tid=5001, idx=0,1,2)` -> `h={0xf7cfd300, 0x782fae22, 0xf1e6b188}`, `rgb8={247, 120, 241}`.
  Before timing, both arms assert chunked (`<= 64 MiB`) little-endian SHA-256 equality across every logical tensor and fixture AND verify all padded bytes (`[1176..1184)`, `[3420..3424)`, `[588..592)`, `[72..80)`) are exact `0x0000`.

### 3.4 Physical Alignment and Padding Ledger

- `Qwen ViT patch_embed`: logical `1176`, physical `1184` (`2368 B`, `16 B` aligned, `% 16 == 0`); zero writers `k_vlm_bench_qwen_patchify_pad` & `k_vlm_bench_init_bf16_2d`.
- `Qwen ViT MLP`: logical `3420`, physical `3424` (`6848 B`, `16 B` aligned, `% 32 == 0`); zero writers `k_vlm_bench_vit_swiglu_pad` & `k_vlm_bench_init_bf16_2d`.
- `SigLIP patch_embed`: logical `588`, physical `592` (`1184 B`, `16 B` aligned, `% 16 == 0`); zero writers `k_vlm_bench_siglip_patchify_pad` & `k_vlm_bench_init_bf16_2d`.
- `SigLIP Q/K/V (Hopper FA3)`: logical `Dh = 72`, physical `Dh_pad = 80` (`160 B/head`, `16 B` aligned, `% 16 == 0`); zero writer `k_vlm_bench_siglip_qkv_pad80`.

### 3.5 Per-Phase Persistent and Peak VRAM Allocation Ledger

Qwen (`W1..W5`) runs sequentially per shape (releasing prior compiled pools and graphs before admitting the next shape) and frees all Qwen memory before SigLIP (`W6_B1`, `W6_B16`) allocates. Exact 4096-token Qwen BF16 KV cache = `28 * 2 * 4096 * 4 * 128 * 2 = 234,881,024 B = 0.21875 GiB`.

- **Phase A: Qwen2.5-VL-7B (`W1..W5` BF16, worst-case shape `W3`/`W5` `~8192` patches):**
  - AlienVLM: weights `15.45 GiB` + 4096-tok 6D KV `0.22 GiB` + activation/TMA slab `1.35 GiB` + cuBLASLt workspace `0.25 GiB` + L2 stabilization buffer `0.25 GiB` + CUDA Graph pool `0.15 GiB` + init scratch `0.00 GiB` (in-place PTX init) = **`17.67 GiB`** (H100 FP8 ablation adds `6.59 GiB` FP8 LLM weights+scales only during `W1_448x448_fp8_w8a16` = `24.26 GiB`).
  - PyTorch rival: weights `15.45 GiB` + static KV `0.22 GiB` + activations/SDPA `1.60 GiB` + L2 buffer `0.25 GiB` + chunked `int64` init scratch `<= 0.06 GiB` (freed before compile) + single-shape `torch.compile` graph pool & caching-allocator reserve `<= 6.50 GiB` = **`<= 24.08 GiB`**.
  - Combined Phase A cap: `<= 41.75 GiB` on `80 GiB` A100 (`<= 48.34 GiB` on `95 GiB` H100).
- **Phase B: SigLIP-SO400M-384 (`W6_B1`, then `W6_B16`, after Qwen teardown):**
  - `W6_B1`: Alien weights `0.80 GiB` + activations/workspace `0.12 GiB` + L2 buffer `0.25 GiB` + init scratch `0.00 GiB` = `1.17 GiB`; PyTorch weights `0.80 GiB` + activations `0.15 GiB` + compile graph pool & reserve `<= 0.50 GiB` + L2 buffer `0.25 GiB` + chunked init scratch `<= 0.06 GiB` (freed before compile) = `<= 1.70 GiB` post-init (combined `<= 2.9 GiB`).
  - `W6_B16`: Alien weights `0.80 GiB` + activations/workspace `0.55 GiB` + L2 buffer `0.25 GiB` + init scratch `0.00 GiB` = `1.60 GiB`; PyTorch weights `0.80 GiB` + activations `0.70 GiB` + compile graph pool & reserve `<= 1.20 GiB` + L2 buffer `0.25 GiB` + chunked init scratch `<= 0.06 GiB` (freed before compile) = `<= 2.95 GiB` post-init (combined `<= 4.6 GiB`).
- **Preflight, Pool Release, Hard Certification Caps & Peak Measurement:** Preflight checks `cuMemGetInfo_v2` against phase cap + `4 GiB` margin. Between shapes, PyTorch calls `torch._dynamo.reset(); gc.collect(); torch.cuda.empty_cache()` and verifies `torch.cuda.memory_reserved()` drops to persistent weights+KV+L2 baseline before admitting the next shape. **Hard fail-closed per-arm certification caps (explicit validity conditions inside Gate A `measurement_valid`):** enforced via exact high-water measurements: Alien peak = tracked cumulative `cuMemAlloc_v2` high-water bytes (`alien_alloc_peak_bytes`), PyTorch peak = `torch.cuda.max_memory_reserved()` (`pt_reserved_peak_bytes`), and combined peak = `total_vram - min(cuMemGetInfo_v2.free)` sampled across phases (`combined_vram_peak_bytes`, cross-checked against per-PID NVML `nvmlDeviceGetComputeRunningProcesses`). Phase A fails `measurement_valid` if `alien_alloc_peak_bytes > 19.0 GiB` (BF16) / `26.0 GiB` (H100 FP8), `pt_reserved_peak_bytes > 28.0 GiB`, or `combined_vram_peak_bytes > 47.0 GiB` (A100) / `54.0 GiB` (H100); Phase B fails `measurement_valid` if `alien_alloc_peak_bytes > 2.2 GiB` or `pt_reserved_peak_bytes > 3.8 GiB`. Scorecard records all allocator high-water marks alongside sampled per-PID NVML peaks, explicitly distinguishing them.

## 4. Dual-Arch Pure-Alien PTX Kernel Design

All PTX emitter modules compile with `--caps none`.

### 4.1 Portable Standalone Benchmark Bundle (`lib/vlm_ptx_bench_sm80.aln`, `.target sm_80`)

- **Standalone 1-Token CUDA-Graph Replay State Machine (`BenchDecodeCtrl`, completely self-contained, zero use of production `lib/vlm_ptx_{decode,rope,sampler}.aln` control offsets):**
  - Immutable capacity header written once by host before graph capture (never modified by replay kernels): `max_seq_len`, `phys_num_pages`, `max_rope_pos`, `max_gen` (`63`), `vocab_size` (`152064`), `page_table[max_logical_pages]` (host also validates all `page_table[p] < phys_num_pages` at reset).
  - Mutable replay state (offset `0..35` of `BenchDecodeCtrl`): `cur_token_id`, `kv_len` (tokens already in KV before this step), `rope_pos`, `step_idx`, `status_flag` (`0 = OK`, sticky non-zero fault code).
  - **Pre-Layer-0 Complete Validation Gate (`k_vlm_bench_decode_embed`):** Before ANY layer runs, validates ALL 6 invariants: (1) `status_flag == 0`, (2) `cur_token_id < vocab_size`, (3) `kv_len < max_seq_len`, (4) `(kv_len >> 4) < max_logical_pages`, (5) `phys_page = page_table[kv_len >> 4] < phys_num_pages`, AND (6) `rope_pos < max_rope_pos` and `step_idx < max_gen`. On ANY failure, preserves the first sticky fault via `atom.global.cas.b32 [status_flag], 0, ERR_BOUNDS` and returns without touching `d_x`.
  - **Every persistent-state mutating node checks `status_flag == 0` BEFORE any write (ephemeral scratch isolation):**
    - Retained `lib/vlm_ptx_decode.aln` BF16 GEMVs (`k_vlm_decode_gemv_bf16`, `k_vlm_decode_gemv_res_bf16`, `k_vlm_decode_gu_swiglu_bf16`) and `k_vlm_rmsnorm` write strictly to ephemeral per-step activation scratch buffers (`d_x`, `d_xn`, `d_qkv`, `d_gu`, `d_ao`), never to persistent KV cache, `BenchDecodeCtrl`, or `out_tokens`. Every kernel that writes persistent state (`k_vlm_bench_decode_rope3d_kv`, `k_vlm_bench_paged_gqa_split`, `k_vlm_bench_paged_gqa_merge`, `k_vlm_bench_greedy_stage1`, `k_vlm_bench_greedy_stage2_commit`) takes `BenchDecodeCtrl*` and exits immediately before any write when `status_flag != 0` (preserving the first sticky fault via `atom.global.cas.b32 [status_flag], 0, err`).
    - `k_vlm_bench_decode_rope3d_kv` re-validates `status_flag == 0`, `phys_page < phys_num_pages`, and `rope_pos < max_rope_pos` before reading RoPE tables or writing KV (zero out-of-bounds reads or KV corruption on any admission fault).
    - `k_vlm_bench_paged_gqa_split` + `k_vlm_bench_paged_gqa_merge`: exit immediately on `status_flag != 0`. On `status_flag == 0`, both compute `live_len = kv_len + 1` (including the newly written slot), `num_pages = (live_len + 15) >> 4`, `active_splits = min(32, num_pages)`, and exact disjoint non-empty page range `[s * num_pages / active_splits, (s + 1) * num_pages / active_splits)` validating each `page_table[p] < phys_num_pages` before reading. Fixed grid launches `32` splits; scorecard reports useful active CTAs separately from launched CTAs.
    - Standalone `k_vlm_bench_greedy_stage1` + `k_vlm_bench_greedy_stage2_commit` (explicit `u32 commit_mode`: `0 = prefill_only`, `1 = decode_commit`; zero reliance on production sampler `ctrl`): `stage1` reduces BOTH `(max_val, min_argmax_id)` AND an **`any_nonfinite` boolean flag OR-reduced across ALL `152,064` logits** (catching any `NaN`/`Inf` even if another logit is finite). `stage2` checks `status_flag == 0` (in decode mode), checks `any_nonfinite == 0 && argmax_id < vocab_size` (else `atom.global.cas.b32 [status_flag], 0, ERR_NONFINITE` and aborts without writing `out_tokens` or advancing state); in `commit_mode == 0` (prefill), writes `tok_0` to `d_prefill_tok` only without touching `out_tokens` or advancing `BenchDecodeCtrl`; in `commit_mode == 1` (decode replay), writes `out_tokens[step_idx] = argmax_id`, sets `cur_token_id = argmax_id`, and increments `kv_len += 1`, `rope_pos += 1`, `step_idx += 1`.
  - **Prefill ABI, Handoff, Reset & Fault Quarantine:** Prefill uses standalone `k_vlm_bench_prefill_rope3d_kv` (accepting explicit `page_table`, `phys_num_pages`, and precomputed M-RoPE `(t,h,w)` IDs, zero reliance on production `ctrl+488`) to populate KV `[0..prefill_len)`, computes first greedy token `tok_0` via `k_vlm_bench_greedy_stage1/2` with **`commit_mode = 0`**, and then initializes `BenchDecodeCtrl` with `{cur_token_id = tok_0, kv_len = prefill_len, rope_pos = max_prefill_pos + 1, step_idx = 0, status_flag = 0}`. After 63 replays (`commit_mode = 1`), host checks `status_flag == 0 && step_idx == 63`:
    - **Pre-layer-0 admission fault** (invalid token, bad physical page, bad `rope_pos`, `kv_len >= max_seq_len`, excess `64th` replay): zero KV writes occur (verified by identical pre/post KV SHA-256), zero tokens published, state unchanged.
    - **Late mid-replay fault** (e.g., non-finite logit at `k_vlm_bench_greedy_stage2_commit` after layer KV writes): request is quarantined (`status_flag = ERR_NONFINITE`), zero tokens are published, `kv_len`/`rope_pos`/`step_idx` do not advance, no subsequent replay can write KV or `out_tokens` while `status_flag != 0`, and full sequence reset is required before reuse.

### 4.2 Hopper `sm_90a` Attention Kernels (`lib/vlm_ptx_sm90_ext.aln`, `.target sm_90a`)

All NEW Hopper entries in `lib/vlm_ptx_sm90_ext.aln` emit `.reqntid` + `.minnctapersm` with zero `.maxnreg`, satisfy all 4 `PAG-2` load-time register inequalities via `cuFuncGetAttribute(CU_FUNC_ATTRIBUTE_NUM_REGS)`, predicate register-mode Q global loads on `row < seg_end` / `row < win_len`, and follow exact `PAG-2`/`PAG-3` synchronization:

- **Barrier, Proxy-Fence & Publication Discipline (`PAG-2` / `PAG-3`):**
  - On all 3 Hopper FA3 kernels (`d128_3s`, `d80_full`, `d80_win`): thread 0 executes `mbarrier.init.shared::cta.b64` followed by **BOTH `fence.mbarrier_init.release.cluster` AND `fence.proxy.async.shared::cta`** (matching `lib/vlm_ptx_sm90.aln:366` to establish both cluster release and generic-to-async proxy visibility to TMA) and a full-CTA `bar.sync 0` BEFORE any producer/consumer fork or TMA issue.
  - Every `mbarrier.try_wait.parity.shared::cta.b64 %p_done, [mbar], phase` runs inside an explicit polling loop (`@!%p_done bra L_WAIT`) until `%p_done` succeeds.
  - Because producer WG2 remains live on a disjoint PC path in 3-WG kernels (`d128_3s`, `d80_full`), all consumer-only barriers use the explicit non-aligned counted cohort instruction **`barrier.cta.sync 1, 256`** (never aligned `bar.sync 1`).
  - After `P @ V` WGMMA drain (`wgmma.commit_group.sync.aligned` + `wgmma.wait_group.sync.aligned 0`), each consumer WG converges (`barrier.cta.sync (2 + wg_id), 128`) and thread 0 of that consumer WG issues exactly ONE `mbarrier.arrive` on `mbar_empty[s]` (total `2` arrivals matching `mbar_empty` init count `2`) before advancing to the next stage.
- **`k_vlm_sm90_fa3_d128_3s` (3-Stage LLM Causal FA3, `Br=128, Bc=64, Dh=128`):**
  - `.reqntid 384, 1, 1`, `.minnctapersm 1` (`1 CTA/SM`, `144 <= R_actual <= 168`, WG2 `setmaxnreg.dec 40`, WG0+WG1 `setmaxnreg.inc 192`).
  - `4` `64x64` BF16 `SWIZZLE_128B` TMA boxes per stage (`8,192 B` each = `32,768 B` exact `expect_tx`). SMEM = `3 * 32,768 + 48 (6 mbars) + 12 (s_vnan[0..2]) + 4 = 98,368 B` (`96.0625 KiB <= 232,448 B` per-CTA opt-in and `<= 233,472 B` per-SM).
  - Producer: `s = tile % 3`, `p = (tile / 3) & 1`, waits `mbar_empty[s]` on phase `(p ^ 1)` for `tile >= 3`, issues `expect_tx 32768` + 4 TMA loads.
  - Consumers: wait `mbar_full[s]` on phase `p`; on partial tail tiles (`ktile + 64 > seg_end`), zero SMEM `V` rows `r >= seg_end - ktile`, issue `fence.proxy.async.shared::cta`, and converge on **`barrier.cta.sync 1, 256`**; on diagonal causal tiles, scan SMEM `V` into `s_vnan[s]` and take the element-predicated scalar `V_raw` fallback if non-finite; drain `P@V` and release `mbar_empty[s]`.
- **`k_vlm_sm90_fa3_d80_full` (3-Stage Full-Image ViT `Dh=80` & SigLIP `Dh=72->80` FA3, `Br=128, Bc=64`):**
  - `.reqntid 384, 1, 1`, `.minnctapersm 1` (`1 CTA/SM`, `144 <= R_actual <= 168`, `40/192` `setmaxnreg`).
  - Exact same `mbarrier.init` -> `bar.sync 0` publication, 3-stage `mbar_full`/`mbar_empty` phase/drain/release protocol, and consumer **`barrier.cta.sync 1, 256`** as `d128_3s`.
  - Per stage loads `K_lo` (`64x64` `SWIZZLE_128B`, `8,192 B`), `K_hi` (`64x16` `SWIZZLE_32B`, `2,048 B`), `V_lo` (`64x64` `SWIZZLE_128B`, `8,192 B`), `V_hi` (`64x16` `SWIZZLE_32B`, `2,048 B`) = `20,480 B` exact `expect_tx`. SMEM = `3 * 20,480 + 64 = 61,504 B` (`60.0625 KiB`).
  - `Q@K^T`: `4`x `m64n64k16` + `1`x `m64n64k16` (`5` K16 slices across `Dh_phys = 80`); `P@V`: `4`x `m64n64k16` on `V_lo` + `4`x `m64n16k16` on `V_hi` (`4` K16 slices across `Bc = 64`). Bidirectional tail `V` zeroing + `fence.proxy.async.shared::cta` + `barrier.cta.sync 1, 256` prevents `0.0 * NaN`. Scale = `1/sqrt(logical_Dh)`; stores `d < logical_Dh`.
- **`k_vlm_sm90_fa3_d80_win` (Single-Warpgroup Windowed ViT FA3, `Br=64, Bc=64, Dh=80`):**
  - `.reqntid 128, 1, 1`, `.minnctapersm 2` (single warpgroup, zero `setmaxnreg`, `<= 256` regs -> `>= 2 CTAs/SM`, `SMEM = 20,544 B/CTA`, `41,088 B` at 2 CTAs/SM `<= 233,472 B` per-SM).
  - Exact all-128-thread collective sequence: (1) thread 0 runs `mbarrier.init.shared::cta.b64 mbar_full, 1` + **`fence.mbarrier_init.release.cluster` + `fence.proxy.async.shared::cta`**; (2) all 128 threads converge on `bar.sync 0`; (3) thread 0 issues `expect_tx 20480` + 4 TMA loads (`K_lo, K_hi, V_lo, V_hi`); (4) all 128 threads poll `mbarrier.try_wait.parity mbar_full, 0` until done; (5) all 128 threads cooperatively zero SMEM `V` tail rows `[win_len..64)`, execute `fence.proxy.async.shared::cta`, and converge on `bar.sync 0`; (6) all 128 threads execute predicated Q load (`row < win_len`), `wgmma.fence.sync.aligned`, `5` K16 `Q@K^T` WGMMA, `wgmma.commit_group.sync.aligned` + `wgmma.wait_group.sync.aligned 0`, masked softmax (packing `P` into BF16 A-fragment registers), `wgmma.fence.sync.aligned`, `4`x `m64n64k16` `P@V_lo` + `4`x `m64n16k16` `P@V_hi`, `wgmma.commit_group.sync.aligned` + `wgmma.wait_group.sync.aligned 0`, and predicated store (`row < win_len`).

### 4.3 GEMV, FP8 W8A16 Contract, and Prefill GEMM

- **BF16 Decode GEMV:** Default uses `lib/vlm_ptx_decode.aln` (`ld.global.nc.v4.u32`). Optional `k_vlm_bench_gemv_smemx_bf16` is selected per `(arch, K)` strictly if live profiling beats L1-NC.
- **Hopper W8A16 FP8 Contract (`k_vlm_decode_gemv_fp8` + `k_vlm_sm90_decode_swiglu_fp8`):**
  - Quantizer reuses `k_vlm_bf16_to_fp8_rowwise` (PTX E4M3FN, max `448.0`, RNE `cvt.rn.satfinite.e4m3x2.f32`, `1e-12f` scale floor, non-finite fault latch).
  - Tiered alignment-safe dispatch in both `k_vlm_decode_gemv_fp8` (checking `X, W_fp8`) and `k_vlm_sm90_decode_swiglu_fp8` (checking `X, W_gate, W_up` across all 3 pointers), with natural 2-byte BF16 alignment required on `X` (`(X & 1) == 0`, odd addresses rejected fail-closed before launch):
    1. Fast path (`v4.u32` 2x-unrolled + `512`-elem `v4.u32` tail): ONLY when `(K & 15) == 0` AND all operand bases are 16B-aligned.
    2. Mid path (`v2.u32` 8-element loop): ONLY when `(K & 7) == 0`, `X` 16B-aligned, and FP8 weight base(s) 8B-aligned.
    3. Scalar fallback (`u8` / `b16` loop): handles any 2-byte-aligned non-16B `X`, arbitrary 1-byte-aligned `W_fp8`, or `K % 8 != 0` without dropping remainder elements.
  - Fused `k_vlm_sm90_decode_swiglu_fp8` applies independent per-row scales `s_gate[n]` and `s_up[n]` in FP32 BEFORE `SiLU(gate_scaled) * up_scaled`.
  - Two distinct oracles: (1) kernel correctness vs same-quantized-input dequantized FP32 reference (`cos >= 0.9999`, `max_abs <= 1e-2`), and (2) end-to-end W8A16 vs Alien BF16 (`cos >= 0.995`, `rel_l2 <= 0.10`, teacher-forced `argmax >= 56/63`).
- **Prefill GEMM (BF16):** Default `cublasLtMatmul` (heuristics pre-cached, workspace pre-allocated before timing). Optional `k_vlm_sm90_gemm_bf16_aligned` dispatched strictly on tile-aligned `(M, N, K)` shapes where live H100 timing beats cuBLASLt; exact per-shape dispatch logged in JSON provenance.

## 5. Verification Gates (S, M, N, Z, and A)

### 5.1 Gate S: Suffix-Aware Dual-Toolchain `ptxas` (`tests/ml/llm/vlm_sm90a_ptxas_test.aln`)

- **Unconditional (CPU-safe, in `tests/run_pkg_test.aln`):** `--caps none` compilation of all 4 bundles (`vlm-sm80-ptx-str` [38 entries], `vlm-sm90-ptx-str` [3 entries], `vlm-bench-sm80` [15 required entries], `vlm-sm90-ext` [4 required entries]), `0` `.local`, `0` `bra.uni`. Directive checks are scoped accurately: retained legacy `vlm-sm90-ptx-str` FA3 checks `.maxntid 384, 1, 1` + `.minnctapersm 1`; all NEW `vlm-sm90-ext` entries check `.reqntid` + `.minnctapersm` with zero `.maxnreg`.
- **Dual-Toolchain `ptxas` (`CUDA 12.8` & `CUDA 13.0`, `PAG-1`):**
  - Portable bundles (`vlm-sm80-ptx-str`, `vlm-bench-sm80`): assemble on `{-arch=sm_80, -arch=sm_90, -arch=sm_90a}` under BOTH toolchains (`0 B` stack, `0 B` spill, `0` warnings).
  - Hopper bundles (`vlm-sm90-ptx-str`, `vlm-sm90-ext`): assemble on `-arch=sm_90a` under BOTH toolchains (`0 B` stack, `0 B` spill, `0` warnings, `PAG-2` bounds: `144 <= R_actual <= 168` for 384-thread `40/192`, `<= 256` for 128-thread `mincta=2`), AND negative tests verify `ptxas -arch=sm_80` and `ptxas -arch=sm_90` reject `.target sm_90a`.
- **Developer vs Release Mode:** Prints `[SKIP] <check>: ptxas (<ver>) not found` when absent; standalone `--require-dual-ptxas` fails closed if either toolchain is missing.

### 5.2 Gate M & Gate Z: Executable Release Contract (`tests/ml/llm/vlm_sm90a_cert.aln`)

- **Concrete Standalone Release Commands (zero reliance on unimplemented runner flags):**
  - Developer/CI smoke (CPU-safe): `tests/ml/run_ml_tests.aln --suite vlm_sm90a` (`tk/skip-suite!` + `[SKIP]` on CPU-only hosts).
  - A100 release certification: `vlm_sm90a_cert --require-gpu --require-arch=sm_80 --timeout-sec=600` plus `make verify-vlm`, `make -C ext/ml/vlm all`, `tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln`, and `make check-pure-aln-gpu`.
  - H100 release certification: `vlm_sm90a_cert --require-gpu --require-arch=sm_90a --timeout-sec=600` plus `make -C ext/ml/vlm hopper-test` (live production Hopper oracle) and `vlm_sm90a_ptxas_test --require-dual-ptxas`.
  - Records exact per-arch case ledger (`APPLICABLE` vs `N/A_ARCH`); negative controls verify wrong-arch, missing-tool, and partial-case runs fail closed.
- **4-Tool Unmasked `compute-sanitizer` (Tool-Specific Summary Parsing, Both A100 & H100):**
  - `memcheck`, `initcheck`, `synccheck`: require exit code `0` AND parsed `ERROR SUMMARY: 0 errors`.
  - `racecheck`: require exit code `0` AND parsed **`RACECHECK SUMMARY: 0 hazards displayed (0 errors, 0 warnings)`** (matching `tests/ml/recsys_perf/m13_cr13_seq_peak_test.aln:1109-1120`).
  - Exercises 100% of active kernels (reduced 2-layer full-pipeline passes + standalone kernel adversarial tests).
- **Mandatory Adversarial Matrix:**
  - Keyed-counter fixture uniqueness assertion, known-answer vectors, logical SHA-256 + physical padded-zero byte check.
  - Ragged windows (`4, 12, 16, 48, 64`), multi-image disjoint segments (`W4`), 3-stage TMA wraparound (`>= 10` KV tiles) under `synccheck`, and adjacent-`NaN` isolation (poisoned adjacent windows, segments, `head + 1`, causal future `V`, padded cols -> `0` `NaN`s, `max_diff == 0.0`).
  - Active-split page-range parity at `L = 1, 15, 16, 17, 284, 512, 513, 2063` with poisoned stale scratch `0..31`.
  - FP8 tests: `amax == 0` (`1e-12f` floor), `> 448.0` saturation, multi-row `K = 24` (`v2` fallback), 2B-aligned `X` / odd-aligned `W_fp8` & `K = 29` (`scalar` fallback), odd-address `X` fail-closed rejection, `K = 3584` & `K = 18944` (`512`-elem tail), independent Gate/Up scales before SiLU, same-quantized-input FP32 oracle, and non-finite fault latch.
  - CUDA Graph replay: page-boundary crossing (`15 -> 16 -> 32`), `A/B/A` distinct-request reset, bit-exact same-engine determinism, AND isolated-process fault tests: (a) **pre-layer-0 admission faults** (invalid token `-1`/`V`, bad physical `page_table[p] >= phys_num_pages`, bad `rope_pos >= max_rope_pos`, excess `64th` replay) verifying `status_flag != 0`, **identical pre/post KV SHA-256** (zero KV writes), and zero token publication; and (b) **late mid-replay non-finite logit fault** verifying quarantine (`status_flag = ERR_NONFINITE`, zero token publication, no `kv_len`/`rope_pos`/`step_idx` advance, and unchanged KV SHA-256 across any subsequent replay while latched).
- **Gate Z Steady-State Allocation Observation (Both A100 and H100, Narrowed Honest Scope):**
  - Verifies (1) zero observed calls to the 8 interposed `bench/ml/vlm/gate_z_preload.c` allocator hooks (compiled via `cc -O2 -shared -fPIC bench/ml/vlm/gate_z_preload.c -ldl -o /tmp/libgate_z_vlm.so` and loaded via `LD_PRELOAD=/tmp/libgate_z_vlm.so`) during the synchronized steady-state interval (outside warmup, capture, and cuBLASLt heuristic init), with a `cuMemAlloc_v2` positive control (`--gate-z-pos-ctrl`, printing `GATE_Z_POS_CTRL_OK hooks=1`) invoked through the harness's actual Driver-API resolver; (2) static import audit confirming `bench_vlm_pure_aln.aln` calls zero unhooked Driver allocators (`cuMemAllocAsync`, `cuMemAllocFromPoolAsync`, `cuMemHostAlloc`, `cuMemAllocHost_v2`, `cuMemAllocPitch_v2`); and (3) `0 B` net endpoint `cuMemGetInfo_v2` free-VRAM delta across the steady-state interval. Explicitly scopes the claim to zero observed calls on named hooks and zero endpoint device-memory delta (not claiming visibility into unobserved transient internal-library pool alloc+free pairs).
- **Negative Provenance Controls (8 checks):** Fail closed on (a) dirty git tree, (b) wrong `source_git_commit`, (c) stale binary vs manifest, (d) joint binary+manifest substitution against clean-tree derivation check, (e) substituted `bench_vlm_pt_worker.py`, (f) substituted PTX image, (g) swapped gate-evidence artifact from another architecture, and (h) **swapped gate-evidence artifact between two same-key (`arch, commit, binary, ptx_manifest`) runs with different verifier-issued `run_id`s**.

### 5.3 Gate N: Enforceable Per-Row / Per-Step Numeric Parity Contract

Parity runs on the exact timed binary, weights, inputs, and dispatch paths against **BOTH `pt_eager` AND the winning selected `pt_compile` mode**. Any `NaN`/`Inf` fails immediately. Zero-norm rule: if `||ref||_2 < 1e-6`, cosine is skipped (not computed) and `max_abs <= 1e-4` is required; otherwise `rel_l2 = ||out - ref||_2 / ||ref||_2`. Deterministic argmax tie-break selects the smallest token ID.

- **Independent Exact Planner Oracle + Per-Row / Per-Step Thresholds (`W2`, `W3`, `W4`, `W6`):** Gate N runs an independent reference planner verifying 100% exact integer equality of `(t, h, w)` M-RoPE position IDs and visual placeholder scatter indices on `W2`, `W3`, and `W4` (preventing any shared planner bug from passing parity), and checks EVERY row and EVERY step including named intermediates (patchified input [`max_abs <= 1e-3`], post-merger un-permuted visual tokens, pre-head final-norm vector [`cos >= 0.9990, rel_l2 <= 0.04, max_abs <= max(0.25, 0.02*max|ref|)` matching 28-layer accumulation depth], and SigLIP MAP embedding):
  - Every visual-token row (`W1..W5`): `cos >= 0.9990`, `rel_l2 <= 0.04`, **`max_abs <= max(0.15, 0.02 * max(|ref|))`**.
  - Every SigLIP MAP row (`W6_B1`, `W6_B16`): `cos >= 0.9995`, `rel_l2 <= 0.02`, `max_abs <= 0.10`.
  - Prefill first-token logits (`[152064]`): `cos >= 0.9990`, `rel_l2 <= 0.04`, `max_abs <= max(0.25, 0.02 * max(|ref|))`, top-1 argmax match = PASS.
  - **Teacher-forced 63-step decode:** EVERY step `cos >= 0.9985`, `rel_l2 <= 0.05`, **`max_abs <= max(0.25, 0.02 * max(|ref|))`**, and total teacher-forced `argmax_match >= 60/63`.
  - **Unambiguous Free-Running 63-Step Predicate:** `PASS` iff `common_prefix_len >= 16` OR (`teacher_forced_argmax >= 60/63` AND `top1_top2_margin_at_earliest_div < 1e-2`), recording exact `common_prefix_len`, `earliest_divergence_step`, and logit margin. Same-engine CUDA-Graph replay determinism is verified separately (`max_diff == 0.0`, `64/64` identical tokens).

### 5.4 Gate A: Matched-Work Paired ABBA Protocol, Verdict Rules, and Reproducible Provenance

- **Per-Workload Timed Endpoints (Matched on Both Arms, In-Process `CLOCK_MONOTONIC`):**
  - Pre-initialized weights, static KV, workspaces, captured CUDA graphs, and cached cuBLASLt heuristics sit strictly outside timing. Persistent stdin/stdout IPC to `bench_vlm_pt_worker.py`.
  - `W1..W4`: `t0 -> encode + prefill + first argmax token -> gpu_sync -> t1 -> 63 greedy decode steps (ignore_eos=True, repetition_penalty=1.0, active-span static KV) -> gpu_sync -> t2`, yielding paired `TTFT = t1 - t0`, `Dec63 = t2 - t1`, and `E2E = t2 - t0` (no derived ITL percentiles).
  - `W5` & `W6`: `t0 -> full encoder (+ MAP head) -> gpu_sync -> t1`.
- **Strong Fair PyTorch Rival (`bench_vlm_pt_worker.py`):**
  - **Immutable Dependency Lock:** Each certified scorecard locks and verifies exact runtime versions (`torch >= 2.5` CUDA build, Python, CUDA runtime, cuDNN, Triton, OSS-sanitized with `+...` stripped) across all cuts and parity checks; any version mismatch across cuts fails closed (`measurement_valid = false`).
  - Windowed Qwen ViT groups full `64`-patch windows into one unmasked batched SDPA call and ragged edge windows into exact-size unmasked batched SDPA buckets (`4, 12, 16, 48`), logging active SDPA backend.
  - **Matched Static Per-Workload Decode KV & Equivalent Boundaries:** Both arms start every cut from identical device-resident pre-resized RGB8 and prompt IDs with identical pre-cut KV/state reset (zero upload inside timed cuts). PyTorch sizes each workload's static KV cache to `kv_cap = ceil_16(prefill_len + 63)` (keeping static tensor shapes across all 63 decode steps so `torch.compile` captures a single reusable CUDA Graph with `<= 78` unused tail slots instead of scanning `4096` slots). Outside ranked cuts on every workload, the harness verifies on BOTH eager decode and compiled CUDA-Graph replay: (a) **active-span masking on `W1..W4`** by poisoning unused KV tail slots `[live_len..kv_cap)` with `1e4` and asserting `max_diff == 0.0` vs clean zero-filled static KV, `cos >= 0.99999, max_abs <= 1e-2` on single-layer SDPA vs an exact unmasked `[:live_len]` live-prefix slice oracle, and `cos >= 0.9995, max_abs <= 0.1` on the full 28-layer BF16 logit stack vs the unmasked `[:live_len]` SDPA kernel (28 stacked BF16 layers accumulate ~0.035-0.044 ULP rounding between PyTorch's unmasked Flash/MemEff and masked SDPA kernels while `1e4`-poison vs clean static KV remains exact `0.0`); (b) zero dynamo graph breaks; and (c) live CUDA-graph replay (`CUDAGraph.replay` count incrementing by `>= 63` per request on generation workloads `W1..W4`, and `>= 1` encoder replay per request on encoder-only `W5`/`W6`).
  - Probes BOTH `torch.compile(mode="reduce-overhead")` and `torch.compile(mode="max-autotune")` on dedicated tuning cuts, selecting the faster valid mode on the prespecified primary endpoint (`E2E` for `W1..W4`, encoder latency for `W5`, `W6_B1`, `W6_B16`); if compile falls back or fails replay verification, mark `compile_valid = false` and exclude from valid compiled rankings.
- **Counterbalanced Paired ABBA Schedule, Cache Policy & Statistical Verdicts:**
  - Each pairwise comparison (`Alien vs pt_eager`, `Alien vs pt_compile`) runs **`20` complete paired blocks** (`10` `A1-B1-B2-A2` + `10` `B1-A1-A2-B2` in seeded order `seed = 20261222`, after `3` warmups per arm).
  - **Matched Pre-Cut L2-Stabilization Protocol:** Before every cut, each arm runs an identical untimed synchronized `256 MiB` non-repeating write+readback (`k_vlm_bench_l2_stabilize` / matched PyTorch tensor op) to equalize pre-cut cache pressure between A and B cuts (honestly labeled as matched L2-pressure stabilization rather than claiming proved 100% cache eviction).
  - **Pre-Declared Primary Endpoint & Familywise CI (5,000-Resample Whole-Block Bootstrap, `seed = 20261222`):**
    - Prespecified primary ranking endpoint per workload: **`E2E`** for `W1..W4` and **encoder latency** for `W5`, `W6_B1`, `W6_B16` (1 primary endpoint x 7 workloads = exact 7-row family per rival). Secondary metrics (`TTFT`, `Dec63`) carry nominal per-row 95% CIs explicitly labeled exploratory.
    - Per-block log speedup `r_b = ln((B1_b + B2_b) / (A1_b + A2_b))`, paired geometric-mean speedup `exp(mean(r_b))`. Reports nominal 95% CI (`alpha = 0.05`) AND **Bonferroni family-adjusted 95% CI** (`alpha_adj = 0.05 / 7`, `99.286%` percentile CI) on the 7-row primary family, plus raw 20-block cuts and arm medians.
  - **Validity, Verdict & `certified` Definitions:**
    - `measurement_valid`: `true` iff all 20 blocks (80 cuts) succeed with zero CUDA errors, timeouts, or non-finite outputs, valid rival route, immutable dependency lock verified, AND Section 3.5's hard per-arm & combined VRAM certification caps (`alien_alloc_peak_bytes`, `pt_reserved_peak_bytes`, `combined_vram_peak_bytes`) are satisfied. Any violation sets `measurement_valid = false` and `verdict = "INVALID"`.
    - `verdict` (when `measurement_valid == true`): `"WIN"` iff per-row 95% CI `ci_lo > 1.0`; `"LOSS"` iff `ci_hi < 1.0`; `"TIE"` otherwise. Any family-wide 7-row sweep claim requires Bonferroni `fam_ci_lo > 1.0` across all 7 primary endpoints.
    - `certified`: `true` iff `dirty_tree == false`, clean-tree build derivation verifies, Gate S (`--require-dual-ptxas`), Gate M (4-tool sanitizer 0/0/0/0 on that arch), Gate N (parity PASS vs both eager & selected compile), Gate Z (PASS on that arch), AND `measurement_valid == true` on all 7 BF16 workloads.
- **Reproducible Clean-Tree Build Derivation & Provenance (Serialized via `lib/sjson.aln`):**
  - Certification builds `bench_vlm_pure_aln` fresh from the clean immutable `source_git_commit` tree (`dirty_tree == false`), recording `source_git_commit` (40-hex via `git rev-parse HEAD`, distinct from any later commit recording JSON scorecards), `source_tree_sha256` (all transitive `.aln` + `.py` files), compiler binary SHA-256 + flags + shared-lib dependency versions, `harness_binary_sha256`, and `pt_worker_sha256` in a verified build record (reproducible rebuild from the same commit reproduces identical source/worker digests and binds the launched binary).
  - Runtime length-framed `loaded_ptx_manifest_sha256` records every `cuModuleLoadDataEx` image `(module_name, ptx_target, entry_names, jit_options, ptx_input_sha256)` separately from driver/cubin JIT identity. Every certification run issues a fresh **128-bit verifier `run_id`** binding raw 20-block cuts, fixture SHA-256s, case ledger, dispatch manifest, and all gate evidence hashes to `(run_id, arch, sku_profile, source_git_commit, harness_binary_sha256, loaded_ptx_manifest_sha256)` alongside GPU/driver/CUDA/cuBLASLt/PyTorch versions, active SDPA backend, selected compile mode, and cuBLASLt-vs-PTX dispatch table.

## 6. Execution Plan and Rollout Gates

1. **Pre-Implementation Sign-Off:** Unanimous 3-LLM (`gemini-4-neon`, `claude-opus-5-5`, `gpt-6.2-sol`) `APPROVE` (`0C/0H/0M`) on this specification (`docs/designs/README.md` already indexed).
2. **PTX Implementation & Gate S:** Implement `lib/vlm_ptx_{ops,sm90}.aln`, `lib/vlm_ptx_bench_sm80.aln`, `lib/vlm_ptx_sm90_ext.aln`, and `tests/ml/llm/vlm_sm90a_ptxas_test.aln` (wired in `tests/run_pkg_test.aln`). Verify `make -C ext/ml/vlm all`, `make verify-vlm`, `tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln`, and `vlm_sm90a_ptxas_test --require-dual-ptxas` on CUDA 12.8 & 13.0.
3. **A100 (`sm_80`) Gate M, Gate Z & Gate N:** Implement `tests/ml/llm/vlm_sm90a_cert.aln` (wired in `tests/ml/run_ml_tests.aln`), pass A100 `--require-gpu --require-arch=sm_80` + 4-tool unmasked `compute-sanitizer` (tool-specific zero-error/zero-hazard summaries) + Gate Z + Gate N.
4. **Dual-Arch Tuning & Gate A Certification:** Implement `bench/ml/vlm/bench_vlm_pure_aln.aln` and `bench/ml/vlm/bench_vlm_pt_worker.py`, empirically ablate GEMV/FA3/GEMM schedules on A100 (`sm_80`) and an exclusive single-GPU H100 (`sm_90a`) host, pass H100 `--require-gpu --require-arch=sm_90a` + `make -C ext/ml/vlm hopper-test` + 4-tool `compute-sanitizer` + Gate Z + Gate N, and certify `bench/ml/vlm/results.json` (`a100_pure_aln_dual_arch_abba`) and `bench/ml/vlm/results_h100.json`.
5. **Repo Gates & Final 3-LLM Audit:** Update `docs/ml-vlm.md`, pass matched before/after `perf-guard` (Gate 1 + Gate 2), `alien-fmt --check`, `check-test-hygiene.aln`, `check_pre_push.aln`, `STRICT_IP_HITS=0`, and unanimous 3-LLM final adversarial audit (`0C/0H/0M`).
