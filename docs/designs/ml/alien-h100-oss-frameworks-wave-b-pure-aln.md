# Wave B: Pure-Alien Hopper sm_90a and Ampere sm_80 OSS Frameworks Suite

Status: Under 3-LLM Adversarial Review (H100 sm_90a and A100 sm_80; 45W/0T/0L vs PyTorch native CG, 24W/9T/12L vs PyTorch strongest CG across all 114 required arms under 3 alternating matched subpairs).

## 1. Objective and Scope

Wave B replaces the legacy C++/CUDA hybrid path in bench/ml/results_h100_oss_frameworks.json (45 cells: Llama-3 1B, 3B, and 8B across BF16, W8A16, and W4A16 on prefill s128, s512 and decode b1, b8, b32) with Pure-Alien (.aln to PTX) Hopper sm_90a and Ampere sm_80 kernels plus disclosed cuBLASLt GEMM dispatch on high-M cells, reducing the prior 29 losses (13W/3T/29L) down to 12 losses and 9 ties (24W/9T/12L, with all 21 non-WIN cells honestly marked Active WIP) while preserving 100 percent numerical parity, zero spills, zero Pure-Alien sanitizer defects, and fail-closed provenance.

Wave B also eliminates the legacy PyTorch SDPA fallback on llama3_1b (Dh=64) decode cells. Every cell across all three models, all three precisions, and both decode and prefill phases executes Pure-Alien attention and epilogue kernels on the Alien side with zero PyTorch dependency.

## 2. Freeze and Budget Boundaries

Zero edits are permitted to ext/, src/, tools/, README.md, docs/assets/, bench/perf_guard/budgets.json, or lib/ml/. Because lib/ml/*.aln sits near the size.lib_ml.loc budget ceiling (256196 of 256281 LOC), all Wave B Pure-Alien PTX generators, host driver, and fail-closed collector reside under bench/ml/ (honestly disclosed via kernel_location = benchmark_local_kernels), and the Pure-Alien certifier resides under tests/ml/ (wired into tests/ml/run_ml_tests.aln and passing under build/alien-run, keeping size.tests_non_aln.loc strictly +0).

Canonical single-writer cutover: bench/ml/bench_h100_batch2.py Suite B2-4 (--suites 4) is redirected to write bench/ml/results_h100_oss_frameworks_legacy_batch2.json. The sole canonical writer of bench/ml/results_h100_oss_frameworks.json is bench/ml/bench_h100_oss_frameworks_collect_pure_aln.aln.

## 3. Pure-Alien PTX Kernel Architecture

All Wave B PTX emitter modules compile with --caps none (zero side effects, zero dynamic-effect escapes, zero raw PTX string literals, every function at most 150 lines with docblocks). Wave B composes with Wave A's W4A16 and shared kernels (bench/ml/cuda_h100_w4a16_ptx.aln) and adds five Pure-Alien PTX modules under bench/ml/:

- bench/ml/cuda_h100_oss_fw_w8_ptx.aln (12 dual-arch W8A16 kernels):
  - Exact 1-BF16x2-FMA signed int8-to-bf16 conversion verified bit-exact over all 256 signed int8 values b in [-128, 127]: hi = 0x4300 | (ub & 0x7F), sub = 0xC300 | (ub & 0x80), bf16(hi) + bf16(sub) == float(b). Packed constants: 0x007F007F, 0x43004300, 0x00800080, 0xC300C300, 0x3F803F80, 0x80008000.
  - k_w8_gemv_m1_{nores,res,swiglu}_bf16: 64T/128T HBM3 GEMV with fused Gate+Up+SwiGLU for M=1 decode.
  - k_w8_tc_gemm_bm{8,32}_{nores,res,sk_f32}: 128T mma.sync.m16n8k16 tensor-core GEMMs with deterministic FP32 Split-K partials and K=16 Inf-safe predication.
  - k_w8_dequant_{bf16,nslice_bf16,kslice_bf16}: 128T 2D-grid zero-division 4-row-unrolled 16B-to-32B dequantizers for L2-resident prefill and M=32 FFN chunking.

- bench/ml/cuda_h100_oss_fw_bf16_ptx.aln (9 dual-arch BF16 kernels):
  - k_bf16_gemv_m1_{nores,res,swiglu}_bf16: 64T/128T 2-row/warp HBM3 BF16 GEMV with fused Gate+Up+SwiGLU for M=1 decode.
  - k_bf16_tc_gemm_bm{8,32}_{nores,res,sk_f32}: 128T mma.sync.m16n8k16 BF16 tensor-core GEMMs with deterministic FP32 Split-K.

- bench/ml/cuda_h100_oss_fw_wgmma_ptx.aln (9 Hopper sm_90a WGMMA kernels):
  - k_w8_wgmma_m128n128_{nores,res,sk_f32}, k_w4_wg_m128n128_{nores,res,sk_f32}, and k_bf16_wgmma_m128n128_{nores,res,sk_f32}: 256T (2 warp-groups) wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 kernels with 64 KiB 1024B-aligned SWIZZLE_128B shared memory, dynamic_smem_size >= 65536 guard, runtime 1024B SMEM alignment trap, gdim-z == SK trap, minimum grid-coverage traps, 2B BF16 pointer alignment traps, and Split-K support.

- bench/ml/cuda_h100_oss_fw_turbo_ptx.aln (8 dual-arch + 2 Hopper sm_90a kernels):
  - k_rmsnorm_f32_{bf16,512_bf16}: 256T/512T 1-pass register-resident FP32 RMSNorm with automatic IEEE FP64 extreme-range fallback (handles 2^64 overflow, 2^-80 underflow, and zero-row W=+Inf) and gdim-y == 1 CTA guard.
  - k_add_rmsnorm_{bf16,512_bf16}: 256T/512T 1-pass register-resident fused residual-add + FP32 RMSNorm (with IEEE FP64 extreme-range fallback, coherent ld.global slow path, and gdim-y == 1 CTA guard) enabling inter-layer Wo and Down epilogue fusion.
  - k_flash_decode_fast_d{64,128}_bf16: 512T (16-warp) fused Q-RoPE + GQA FlashDecode with pre-scaled ex2.approx.ftz.f32, gdim-y == 1 CTA guard, and parallel 16-lane warp-shuffle softmax merge for B <= 8 (b1, b8).
  - k_flash_decode_gqa_d{64,128}_bf16: 256T (8-warp) GQA-grouped FlashDecode holding up to G=4 Q-heads simultaneously in registers (4x less KV traffic on 1B/8B, 3x on 3B), gdim-y == 1 CTA guard, and parallel 8-lane warp-shuffle merge for B >= 16 (b32).
  - k_flash_prefill_wgmma_d{64,128}_bf16 (sm_90a): 128T (1 warp-group) Br=64 Bc=64 RS WGMMA FlashAttention-3 with 1024B-aligned double-buffered K and V in SWIZZLE_128B SMEM (40 KiB for Dh=64, 80 KiB for Dh=128), dynamic_smem_size guard, exact causal predicate masking (handles finite scores below -1e30), reversed causal Q-tile CTA scheduling, and zero P shared-memory staging.

- bench/ml/cuda_h100_oss_fw_ptx.aln: Dual-arch composer emitting 29 sm_80 kernels and 40 sm_90a kernels with ordered ABI and reqntid schema metadata.

## 4. In-Repo Deterministic Dispatch Policy and Backend Disclosure

The dispatch policy lives directly in bench/ml/bench_h100_oss_frameworks_pure_aln.aln (resolve-use-lt, default --use-lt auto) as a deterministic function of (arch, precision, M, D), and is independently recomputed and enforced by the fail-closed collector on every subpair across all arms. Alien enables cuBLASLt heuristic sweeping via ALIEN_ML_LT_TUNE_MIN_HITS=1 and ALIEN_ML_LT_BF16_SWEEP=1 on cuBLASLt-backed cells, while all PyTorch rival arms (both native and compiled, with compiled arms using torch.compile(..., max_autotune=False)) execute one y_out.copy_ inside CUDA Graph replay (copy overhead is not separately isolated against a no-copy control; narrow-margin wins such as llama3_3b W4A16 b1 at 1.024x could be sensitive to it).

- sm_80 (Ampere A100): --use-lt auto selects 100 percent Pure-Alien GEMM/GEMV across all 45 cells (w8_tc_gemm_bm32 / w4_tc_gemm_bm32 / bf16_tc_gemm_bm32 for M >= 128, zero unallocated scratch paths).
- sm_90a (Hopper H100) backend split (explicitly recorded per cell in alien_linear_backend):
  - pure_alien (16/45 cells): BF16 b1 for D >= 3072 (3B, 8B); W8A16 b1, b8 (1B, 3B, 8B) and 8B s128 (WGMMA); W4A16 b1, b8 (1B, 3B, 8B) and 8B s128 (hardened Wave B W4 WGMMA).
  - pure_alien_dequant_cublaslt (16/45 cells): W8A16 and W4A16 b32, s128 (D <= 3072), and s512 using Pure-Alien 128T/256T L2-chunked dequantizers (1 chunk = 32 MiB on 1B, 2 chunks = 24 MiB on 3B, 4 chunks = 28 MiB on 8B) + cuBLASLt GEMMs.
  - cublaslt_bf16 (13/45 cells): BF16 b1 (1B) and M >= 8 (b8, b32, s128, s512) using cuBLASLt BF16 GEMMs (beta=0 on fused Wo/Down paths with Pure-Alien Add+RMSNorm; beta=1 via cuBLASLt fused-residual accumulation when residual is requested) paired with Pure-Alien RMSNorm, SwiGLU, RoPE, and FlashDecode/FA3.
- Attention (45/45 Pure-Alien): Decode B <= 8 uses k_flash_decode_fast_d{64,128}_bf16 (512T); Decode B >= 16 uses k_flash_decode_gqa_d{64,128}_bf16 (256T GQA); Prefill uses k_flash_prefill_wgmma_d{64,128}_bf16 on sm_90a and k_flash_prefill_causal_br{32,64}_bf16 on sm_80.

## 5. Safety, Verification, and Diminishing-Returns Disclosure

Every kernel enforces explicit CTA thread-count traps, 1D gdim-y == 1 and 2D grid-coverage traps, dynamic_smem_size and 1024B SMEM alignment traps (on Hopper W8/W4/BF16 WGMMA and FA3), positive/divisibility scalar traps, overflow-safe u64 slice-length bounds, pointer-wrap guards, and natural alignment guards (2B/4B/8B/16B). Verification enforces:

- Gate S: ptxas 12.8 and 13.0 -O3 -v with explicit --version headers showing 0 stack frame, 0 spill stores, 0 spill loads, and 0 warnings across all 29 sm_80 and 40 sm_90a kernels.
- Standalone Op-Oracles: true-FP64 and bitwise uint16 verification under python3.14 -I -O using explicit runtime exceptions (zero Python assert stripping) with mandatory --arch sm_80 or --arch sm_90a completeness, covering 39/39 A100 and 51/51 H100 cases including all-256 int8 bit-exact dequant, extreme 2^120 / 2^-120 scale overflow, K=16 +/-Inf zero-NaN, W8/W4/BF16 WGMMA nores/res/Split-K, 2^64 and 2^-80 and zero-row W=+Inf RMSNorm, slow-path D=4112 Add+RMSNorm, FA3 -3.2e31 causal scores, odd N=33, and M=35.
- Dual-Arch 4-Tool compute-sanitizer and Traps on the Exact Final ELFs (driver_os 61dc4210..., alien-ml-rt 8bc00264...): memcheck, racecheck, initcheck (100 percent unfiltered), and synccheck wrapping alien-ml-rt directly on both A100 and H100 with 0/0/0/0 defects across all Pure-Alien runs, plus isolated memcheck-wrapped traps (11/11 A100, 17/17 H100: 1 host CTA validation rejection host_cta plus 10/16 device breakpoint traps including bad_smem_wg, bad_smem_w4_wg, bad_smem_fa3, bad_wg_sk, bad_w4_wg_sk, bad_grid_bm8, and bad_grid_rms_y) with zero misaligned-address or invalid-global faults.
- Fail-Closed Collector and Certifier: enforces 3 alternating matched subpairs per arm (p0 alien_first, p1 rival_first, p2 alien_first), per-cell cross-arm block ordering (max p0.end <= min p1.start and max p1.end <= min p2.start), global 342-span non-overlapping CLOCK_MONOTONIC progression across all 45 cells on the pinned GPU, strict JSON numeric reps_ms with 0.001 ms minimum timing resolution floor and host-interval timing feasibility (repeat * sum(reps_ms) bounded by enclosing t_end_ns - t_start_ns) on both Alien and PyTorch records, all 114 required PyTorch arms (zero omitted baselines), strict JSON boolean use_lt + canonical auto dispatch policy and gemm_backend across all arms, bounded (at most 128 bytes) O(N) hash-map distinct whole-token GPU device_name / gpu_name cross-check against manifest.gpu (minimum 2 distinct tokens), git ancestor verification of base_commit, cryptographic fixtures_sha256 and y_sha256 binding on both Alien and every PyTorch arm, zero-per-element-allocation single-read in-memory BF16-to-f64 parity on ALL rival arms, real rt-set-tf32 acknowledgement, verified finite poisoned-replay bytes, safe ASCII label validation blocking JSON injection, canonical inode-ancestry output/raw-dir non-aliasing, cross-checked rival_script_sha256 against the reviewed repo tree, -Os == -O2 byte-identical collector output, and live emitted PTX + source_tree_sha256 tie-back plus 62 exact-error negative tamper tests in tests/ml/test_h100_oss_frameworks_pure_aln_cert.aln (passing under build/alien-run).
- Diminishing Returns and Rival Version Disclosure: The single-GPU H100 certification runs public PyPI PyTorch 2.11.0+cu128, Triton 3.6.0, CUDA 12.8, and Python 3.14.11 (whereas the prior legacy Batch 2 JSON used PyTorch 2.17.0a0 / Triton 3.8). All 21 non-WIN cells (9 ties and 12 losses, including all 15 BF16 cells where torch.compile CUDA Graph or cuDNN FA3 leads or ties by 0 to 10 percent) are honestly marked Active WIP (optimization in progress).

## 6. Single-GPU H100 and Dual-Arch Verification Summary (driver_os 61dc4210..., alien-ml-rt 8bc00264...)

- Single-GPU H100 45-Cell Paired Scorecard (NVIDIA H100, PyTorch 2.11.0+cu128, Triton 3.6.0, CUDA 12.8, Python 3.14.11, 342 alternating matched subpairs across all 114 required PyTorch arms on one pinned GPU UUID, -Os == -O2 byte-identical collector output):
  - vs PyTorch Native CG: 45 WIN / 0 TIE / 0 LOSS (100 percent sweep across all 45 cells after removing unused K RoPE and V slicing from native PyTorch decode; 1.096x to 1.381x across all 15 BF16 cells; up to 370.9x on 8B W8A16 s512 where native PyTorch calls decode-oriented _weight_int8pack_mm against Alien's Pure-Alien W8 dequant + cuBLASLt).
  - vs PyTorch Strongest CG (all 114 required arms: torch.compile, dequant+mm, gptfast postscale, int4pack compile; strict all-rivals min_pair > 1.00 win gate): 24 WIN / 9 TIE / 12 LOSS (17 losses eliminated vs prior 13W/3T/29L; W8A16 12W/2T/1L at 0.951x to 4.014x, W4A16 12W/2T/1L at 0.966x to 1.775x, BF16 0W/5T/10L at 0.897x to 1.012x; all 21 non-WIN cells marked Active WIP; 0 PyTorch SDPA fallback on llama3_1b Dh=64).
  - Numerical Parity: 45/45 cells across all 114 rival arms pass fail-closed BF16-to-f64 parity (cosine 0.99936 to 0.99999, rel_l2 0.0044 to 0.0358, zero NaN/Inf).
- Gate S (Dual-ptxas): ptxas 12.8 and ptxas 13.0 -O3 -v pass with 0 stack frame, 0 spill stores, 0 spill loads, and 0 warnings across all 29 sm_80 and 40 sm_90a kernels.
- Standalone Op-Oracles: 39/39 A100 (sm_80) and 51/51 H100 (sm_90a) pass float64 and bit-exact uint16 verification under python3.14 -I -O with mandatory --arch.
- Dual-Arch 4-Tool compute-sanitizer (driver_os 61dc4210..., alien-ml-rt 8bc00264...):
  - A100 (sm_80): 24/24 Pure-Alien runs across memcheck, racecheck, initcheck, synccheck = 0/0/0/0 (39/39 op-oracles + 5 llama3_1b --nl 1 live cells per tool).
  - H100 (sm_90a): 28/28 Pure-Alien runs across all 4 unfiltered tools (51/51 op-oracles + 6 llama3_1b --nl 1 lt=0 live cells per tool) + 4/4 mixed cuBLASLt runs (2 llama3_1b --nl 1 lt=1 live cells under memcheck and racecheck) = 32/32 clean logs (0 errors, 0 hazards).
  - Coverage and Scope Disclosure: live cell sanitizer runs exercise llama3_1b --nl 1 (Dh=64), while Dh=128, W8/W4/BF16 WGMMA, FA3 d64/d128, and W8 slice dequant kernels are sanitized through the 51/51 op-oracle suite under all 4 tools. Under lt=1, NVIDIA's closed-source libcublasLt.so.12 internal kernels (splitKreduce_kernel and nvjet_tst_192x192) emit NVIDIA-library initcheck/synccheck diagnostics, so lt=1 initcheck/synccheck are excluded and explicitly disclosed here.
- Live Isolated Traps (driver_os 61dc4210..., alien-ml-rt 8bc00264..., memcheck-wrapped): 11/11 A100 (1 host CTA rejection host_cta + 10 device breakpoint traps including bad_grid_rms_y) and 17/17 H100 (1 host CTA rejection host_cta + 16 device breakpoint traps including bad_smem_wg, bad_smem_w4_wg, bad_smem_fa3, bad_wg_sk, bad_w4_wg_sk, bad_grid_bm8, and bad_grid_rms_y) pass with zero misaligned-address or invalid-global faults.
