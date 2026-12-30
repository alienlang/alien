# AlienMoE: Pure-OSS Dual-Architecture A100 (sm_80) and Hopper H100 (sm_90a) Mixture-of-Experts Engine

Status: approved (v10; unanimous 3/3 independent 3-LLM review: 0C/0H/0M/0L across independent reviewer, independent reviewer, and independent-reviewer Sol).

## 1. Mission, Scope & Repo Boundaries

AlienMoE is a standalone, general-purpose native Alien CUDA Mixture-of-Experts (MoE) engine providing fused deterministic Top-K routing, strictly `O(B * K + E)` zero-atomic dispatch, and dual-architecture (`sm_80` / `sm_90a`) grouped GEMM + SwiGLU + combine pipelines.

- **Pure-OSS path scope:**
  - [`ext/ml/moe/`](../../../ext/ml/moe/) : Pure-Alien (`--caps none`) GIR -> PTX 7.4/8.5 emitters covering all 62 MoE kernels (`53` `sm_80` + `9` `sm_90a` ), freestanding Typed Alien-S planner (`ext/ml/rt_aln/engines/engine_moe_plan.als`, built with `--verify-ir` ), Pure-Alien CUDA Driver API host engine (`amoe_cuda_ffi.aln`, `amoe_launch.aln`, `amoe_host_engine.aln`, `amoe_exports.map` linking only `libcuda.so.1` and shared
    `ext/ml/hopper/h100_cu_driver.c`, zero `.cu` /`.cuh` files), C11 header (`alien_moe_cuda.h`), and Pure-Alien CLI/FFI (`moe_ffi.aln`, `moe_engine.aln`, `moe_bench.aln` ).
  - [`bench/ml/moe/`](../../../bench/ml/moe/): Interleaved ABBA A100/H100 harnesses, baselines, and JSON artifacts.
  - [`bench/verify/moe/`](../../../bench/verify/moe/): Four Init-only Lean 4.36.0 proof modules (`0 sorry`, wired into `Makefile` `verify-moe` -> `verify:`).
  - Minimal doc/index wiring in [`docs/README.md`](../../README.md), [`docs/verification-and-security.md`](../../verification-and-security.md), [`docs/cli-and-tooling.md`](../../cli-and-tooling.md). Zero edits to `src/`; additive GIR statements only in `lib/ptx_mods/ptx_emit_{cabi*,sm90a}.aln`.
- **Build model & primary-context interop:** `make -C ext/ml/moe all` requires zero `nvcc` /`libcudart`/CUDA SDK headers (`cc`, `ld`, `objcopy`, `ar`, `build/alien*` ). Verification ladder: static Oracle 2 + `ptx_parse` (`ptx-check`, 62/62 kernels, zero `.local` ), `ptxas 12.9/13.5 -v` zero-spill check, Clang UBSan host test against real `h100_cu_driver.c` + mock driver, and live-GPU `test-moe-gpu`
  /`cert-moe`/`sanitize-moe`/`bench-moe` (`[SKIP]` without GPU). Binds to primary CUDA context (`cuDevicePrimaryCtxRetain`).
- **Legacy compatibility & OSS hygiene:** Legacy headers ([`ext/ml/rt_cuda_moe.h`](../../../ext/ml/rt_cuda_moe.h), [`ext/ml/rt_cuda_moe_w4_tc.h`](../../../ext/ml/rt_cuda_moe_w4_tc.h), [`ext/ml/rt_cuda_qwen3_moe.h`](../../../ext/ml/rt_cuda_qwen3_moe.h), [`ext/ml/q3_bf16_moe_ptx.h`](../../../ext/ml/q3_bf16_moe_ptx.h), [`ext/ml/rt_cuda_sm90a_wgmma.h`](../../../ext/ml/rt_cuda_sm90a_wgmma.h)) remain untouched. `STRICT_IP_HITS = 0`.

## 2. Target Production MoE Geometries, Bounds & Exact Planner Ledger

Validated fail-closed by shared `amoe_as_plan_workspace` (`engine_moe_plan.als`):

- **Hard dimension & router bounds:** `1 <= max_tokens <= 16384` (Lean proves up to `65536` ), `1 <= top_k <= num_experts <= 512`, `top_k <= 16`, `max_tokens * top_k <= 262144` (`padded_max <= 294,400`), `128 <= hidden_dim, moe_inter_dim <= 16384` (`% 128 == 0`, or `moe_inter_dim == 0` if `dispatch_only == 1` ), `shared_inter_dim == 0` or `128..16384 (% 128 == 0)`. `AMOE_ROUTER_SOFTMAX` requires `n_group == topk_group == 0`;
  `AMOE_ROUTER_SIGMOID_GROUP` allows `(0,0)`, `(1,1)`, or `2 <= n_group <= 16` with `num_experts % n_group == 0`, `group_size >= 2`, `topk_group * group_size >= top_k`. Hopper TMA legality (`amoe_tma_desc_legal`) checks 16B/128B/256B alignment, `boxDim[0]*elem_bytes == 128`, `SWIZZLE_128B`.
- **Workspace ledger (`amoe_plan_workspace`, 256B-aligned sub-buffers):** Main-stream buffers (`X_perm` for `Bmax > 32`, `X_fp8_tok` for decode W8A8, `inter`/`inter_fp8`, unpadded `Y_perm`, decode `split_k_scratch`, metadata/scales) plus strictly disjoint `shared_*` buffers when `I_shared > 0`. Exact reserved totals at `max_tokens = 2048`:
  - **Qwen3-30B-A3B** (`E=128, K=8, D=2048, I=768`): `227.75 MiB` BF16 / `198.16 MiB` FP8-PC / `164.21 MiB` FP8-B128.
  - **Qwen3-235B-A22B** (`E=128, K=8, D=4096, I=1536`): `455.07 MiB` BF16 / `395.69 MiB` FP8-PC / `327.99 MiB` FP8-B128.
  - **DeepSeek-V3/R1** (`E=256, K=8, D=7168, I=2048, I_shared=2048`): `958.06 MiB` BF16 / `817.79 MiB` FP8-PC / `692.03 MiB` FP8-B128.
  - **Mixtral-8x7B** (`E=8, K=2, D=4096, I=14336`): `305.81 MiB` BF16 / `350.89 MiB` FP8-PC / `227.60 MiB` FP8-B128.
- **Canonical layouts & quantized equations (identical on `sm_80` and `sm_90a` ):** Split-halves Gate+Up `[E, 2*I, D]`, Down `[E, D, I]`. Supports `AMOE_DTYPE_BF16`, `AMOE_DTYPE_FP8_E4M3` (NaN-propagating dynamic quant, `-ftz=false`, hardware `cvt.rn.satfinite.e4m3x2.f32` on `sm_90a` and bit-exact software `amoe_f32_to_e4m3_sw` on `sm_80`; both `PER_CHANNEL` and `BLOCK_128` with periodic `K = 128` FP32 promotion on Hopper),
  `AMOE_DTYPE_FP8_W8A16`, and `AMOE_DTYPE_W4A16` (packed `W4T` + group-major `[E, K/128, N]` scales via `alien_moe_pack_w4` ).

## 3. Modular File Layout (100% Pure-Alien PTX + Typed Alien-S + C11 ABI)

All 20 legacy `.cu`/`.cuh` files were retired into Pure-Alien modules:

- [`ext/ml/moe/alien_moe_cuda.h`](../../../ext/ml/moe/alien_moe_cuda.h): Public C11 ABI (`abi_version = 1`, 12 exported symbols).
- [`ext/ml/rt_aln/engines/engine_moe_plan.als`](../../../ext/ml/rt_aln/engines/engine_moe_plan.als): Freestanding Typed Alien-S planner (`AmoePlanS`, `TM in {16, 64}`, `split_k`).
- [`ext/ml/moe/amoe_cuda_ffi.aln`](../../../ext/ml/moe/amoe_cuda_ffi.aln), [`ext/ml/moe/amoe_launch.aln`](../../../ext/ml/moe/amoe_launch.aln), [`ext/ml/moe/amoe_host_engine.aln`](../../../ext/ml/moe/amoe_host_engine.aln), [`ext/ml/moe/amoe_exports.map`](../../../ext/ml/moe/amoe_exports.map): Driver API host engine & launcher.
- Pure-Alien PTX emitters: [`ext/ml/moe/moe_ptx_common.aln`](../../../ext/ml/moe/moe_ptx_common.aln) , [`ext/ml/moe/moe_ptx_router.aln`](../../../ext/ml/moe/moe_ptx_router.aln) , [`ext/ml/moe/moe_ptx_dispatch.aln`](../../../ext/ml/moe/moe_ptx_dispatch.aln) , [`ext/ml/moe/moe_ptx_perm_comb.aln`](../../../ext/ml/moe/moe_ptx_perm_comb.aln) , [`ext/ml/moe/moe_ptx_sm80_bf16.aln`](../../../ext/ml/moe/moe_ptx_sm80_bf16.aln) ,
  [`ext/ml/moe/moe_ptx_sm80_gemv_shared.aln`](../../../ext/ml/moe/moe_ptx_sm80_gemv_shared.aln) , [`ext/ml/moe/moe_ptx_sm80_quant.aln`](../../../ext/ml/moe/moe_ptx_sm80_quant.aln) , [`ext/ml/moe/moe_ptx_sm90.aln`](../../../ext/ml/moe/moe_ptx_sm90.aln) , [`ext/ml/moe/moe_ptx_all.aln`](../../../ext/ml/moe/moe_ptx_all.aln) , [`ext/ml/moe/emit_moe_ptx.aln`](../../../ext/ml/moe/emit_moe_ptx.aln) .
- Alien frontend/bench: [`ext/ml/moe/moe_ffi.aln`](../../../ext/ml/moe/moe_ffi.aln), [`ext/ml/moe/moe_engine.aln`](../../../ext/ml/moe/moe_engine.aln), [`ext/ml/moe/moe_bench.aln`](../../../ext/ml/moe/moe_bench.aln).

## 4. Core Algorithms & Semantic Contracts

### 4.1 Deterministic Total-Order Top-K Routing (`moe_ptx_router.aln`)

Compiles with `-ftz=false`, IEEE `__f{add,mul,div}_rn` / `__fmaf_rn`, and compensated `amoe_expf_det` (`<= 0.52 ULP` host/device identical). Order-preserving `ord32(x)` maps NaN to `0` (`< -Inf`) and `-0.0` to `+0.0`, forming `rank_key(x, j) = (ord32(x) << 32) | (0xFFFFFFFFu - j)` for deterministic lowest-index tie-breaks in `O(B * (E*K + n_group*topk_group) / 32)` work across `AMOE_ROUTER_SOFTMAX` and `AMOE_ROUTER_SIGMOID_GROUP`.

### 4.2 Strictly `O(B * K + E)` Zero-Atomic Deterministic Dispatch Metadata (`moe_ptx_dispatch.aln`)

- Whole-token chunks `CT = 512 / K`, `CS = CT * K`, `C = ceil(M / CS)`. Graph-safe host selectors pick decode direct-gather + Split-K (`1 <= B <= 32`, `TM = 16`) vs prefill `X_perm` (`B >= 33`, `split_k = 1`, `TM = (B*K < 16*E) ? 16 : 64`).
- Validates `(unsigned)e < (unsigned)E` with full-warp `__ballot_sync(0xffffffffu, ...)` and `__syncwarp(0xffffffffu)` (never partial masks) to aggregate faults without atomics. `C == 1` executes in a single 4-warp fused CTA; `C > 1` runs 3 atomic-free stages (per-chunk histogram -> Blelloch prefix scan -> two-barrier warp ranking) writing `slot_map`, `padded_slot_map`, and `inv_padded_tok` (`-1` padding sentinels).

### 4.3 Unconditionally Deterministic Reduction, SwiGLU, Down & Combine

Bijective `task_id -> (m_tile, n_tile, k_slice)` ownership. Exact `amoe_silu(g) = __fdiv_rn(g, 1.0f + amoe_expf_det(-g))` (`silu(-Inf) = NaN`), `swiglu(g, u) = __fmul_rn(silu(g), u)`. Single Gather Combine checks all `K` slots (writing canonical quiet NaN on any `-1` fault slot), sums in fixed ascending `k = 0..K-1` order, and adds `shared_out` when `I_shared > 0`.

### 4.4 Dual-Architecture Kernel Pipelines (`sm_80` and Deep `sm_90a`)

- **A100 (`sm_80`):** Direct-gather skinny-MMA (`mma.m16n8k16`) / streaming `B = 1` GEMV with whole-group-128 Split-K for decode; 3-stage `cp.async.cg` + `ldmatrix.x4` persistent 108-SM prefill.
- **Hopper (`sm_90a`):** Native 3D weight + 2D activation `SWIZZLE_128B` TMA + WGMMA kernels (`<= 227 KB` SMEM, `<= 232` regs/thread, 0 spills) with 4-stage monotonic-step `mbarrier` ring (`setmaxnreg.dec 40` producer, `setmaxnreg.inc 232` consumers) for `TM = 64` BF16 and FP8 W8A8 prefill (2-WG Gate+Up with two-barrier `s_amax` exchange in block-128 mode, periodic `K = 128` FP32 promotion, 2-WG `BN = 256` / 1-WG `BN = 128` Down),
  reported via `alien_moe_last_dispatch_flags()`.

### 4.5 Shared-Expert Overlap & Stream Concurrency (`moe_ptx_sm80_gemv_shared.aln`, `amoe_launch.aln`)

Non-blocking `shared_stream` + `ev_fork`/`ev_join` execute shared experts concurrently over strictly disjoint `shared_*` buffers while routed persistent grids launch `num_sms - S_shared` CTAs.

## 5. Public C11 ABI, Ownership & Zero-Allocation Contract (`alien_moe_cuda.h`)

- **12 exported C11 functions (`abi_version == 1`, exact `struct_size`):** `alien_moe_workspace_bytes`, `alien_moe_w4t_bytes`, `alien_moe_create`, `alien_moe_set_weights`, `alien_moe_forward`, `alien_moe_forward_routed`, `alien_moe_query_fault`, `alien_moe_gate_dispatch`, `alien_moe_gate_dispatch_args`, `alien_moe_pack_w4`, `alien_moe_last_dispatch_flags`, `alien_moe_destroy`. Status codes `AMOE_OK (0) .. AMOE_ERR_POISONED (8)`.
- **Fail-closed validation & disjointness:** Enforces `eng->poisoned == 0`, `0 <= num_tokens <= max_tokens` (`num_tokens == 0` is a valid no-op; `gate_dispatch` zeroes `counts`/`offsets`/`aux_loss`), context/device match, pointer wrap-free span bounds, alignment (`>= 256B` arena, `>= 128B` weights), and pairwise disjointness between writable arena and every caller span.
- **Error recovery & zero-alloc steady state:** Eager shared-stream failures drain `shared_stream`; failed drains latch `eng->poisoned = 1` and quarantine owned allocations on destroy. Graph capture never synchronizes. Strictly `0` host/device allocations inside `forward`, `forward_routed`, and `gate_dispatch`.

## 6. Formal Verification Plan (4 Init-Only Lean 4.36.0 Modules in `bench/verify/moe/`)

Zero-import Init-only Lean 4.36.0 (`0 sorry`, `#print axioms` audited, wired into `verify-moe` -> `verify:`):

1. [`bench/verify/moe/MoeRouterProofs.lean`](../../../bench/verify/moe/MoeRouterProofs.lean): `ord32_monotone`, `ord32_zero_canon`, `rank_key` total order and tie-breaking.
2. [`bench/verify/moe/MoeDispatchProofs.lean`](../../../bench/verify/moe/MoeDispatchProofs.lean): `prefix_monotone_and_total`, `chunked_rank_eq_global_rank`, `slotMap_bijection`, `weight_route_correspondence`, `token_mass_conservation`.
3. [`bench/verify/moe/MoeTileProofs.lean`](../../../bench/verify/moe/MoeTileProofs.lean): `paddedCount_aligned_and_bounded`, tile-map bijection and padding bounds parametric in `TM > 0`.
4. [`bench/verify/moe/MoeWorkspaceProofs.lean`](../../../bench/verify/moe/MoeWorkspaceProofs.lean): `UInt32`/`UInt64` overflow safety (`paddedMax_lt_2pow19`), 256B alignment, and main vs `shared_stream` disjointness.

## 7. Verification, Sanitizer & Certification Gates

Target is all 7 gates green on both A100 (`sm_80`) and H100 (`sm_90a`):

- **Gate 1 (Purity & ABI):** Zero `.cu`/`.cuh` under `ext/ml/moe/`; `-std=c11 -Wall -Wextra -Werror -pedantic`; exact 12 exported symbols; `--caps none` PTX emitters.
- **Gate 2 (Zero-Spill PTXAS):** `0` stack frame, `0` spill stores/loads across all 62 kernels on `sm_80` and `sm_90a`.
- **Gate 3 (4-Tool `compute-sanitizer`):** `memcheck`/`racecheck`/`initcheck`/`synccheck` `0/0/0/0` across all 4 geometries x 5 modes x decode/prefill (`B = 0..2048`), plus Hopper poisoned-smem `mbarrier` wrap stress.
- **Gate 4 (Zero-Alloc):** CUPTI / allocator interposer confirms `0` steady-state allocations.
- **Gate 5 (Numerical & Determinism Oracle):** 100% bit-exact router match + FP64 interval cross-check; `amoe_f32_to_e4m3_sw` bit-exact vs `sm_90a` hardware; 20x bit-identical determinism; BF16/W4A16/FP8-W8A16 `rel L2 <= 5e-3`, cosine `>= 0.9999`; FP8 W8A8 operand-level exactness + finite E2E (`rel L2 <= 7.5e-2`, cosine `>= 0.997`); `gate_dispatch` FP64 `aux_loss`.
- **Gate 6 (Lean 4):** `make verify-moe` (`0 sorry`).
- **Gate 7 (OSS Hygiene):** `STRICT_IP_HITS = 0`, zero em dashes/tables, `sync-doc-links.aln --check`.

## 8. Dual-Architecture Benchmark Methodology & Iterative H100 Tuning Plan

- **Interleaved ABBA protocol:** Warmup `>= 20`, timed `>= 50` in `A-B-B-A` order, paired 95% bootstrap CIs, eager-vs-eager and graph-vs-graph, `>= 128 MB` L2 flush on decode.
- **Tracks:** Track A (`alien_moe_forward`), Track B (`alien_moe_forward_routed` vs vLLM/SGLang/Triton/CUTLASS/DeepGEMM/Marlin/Machete), Track B-GEMM (internal grouped-GEMM vs `rt_cuda_sm90a_wgmma.h`), Track C (`alien_moe_gate_dispatch` vs legacy [`lib/ml/cuda_ops_mods/cuda_moe_gate_dispatch.aln`](../../../lib/ml/cuda_ops_mods/cuda_moe_gate_dispatch.aln)).
- **Certified scope & rescoped tracks (per [`docs/design-review.md`](../../design-review.md)):** Waves 3-4 certified Uniform/Zipf eager, matched CUDA Graph decode (`12/12`), `C == 1` 4-warp dispatch, and all 7 gates on A100/H100 (historical nvcc baseline in `results_{a100,h100}_alien_moe.json`; Pure-Alien PTX live re-certification and external third-party/FP8 comparative runs tracked under `active_wip_tracks`).

## 9. Implementation Wave Plan

- **Phase 0:** Unanimous 3-LLM design review (`0C/0H/0M`).
- **Wave 1:** A100 `sm_80` engine, Pure-Alien frontend, Lean 4 proofs (`verify-moe`), Gates 1-7, Tracks A/B/C.
- **Wave 2:** Hopper `sm_90a` TMA/WGMMA implementation, H100 Gates 1-7, iterative tuning.
- **Wave 3:** Read-only 3-LLM adversarial code audit (`3/3 APPROVE 0C/0H/0M`), full gates, `STRICT_IP_HITS = 0`.
