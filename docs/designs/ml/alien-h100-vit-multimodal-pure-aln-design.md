# Pure-Alien Dual-Arch A100 (sm_80) and Hopper H100 (sm_90a) ViT-B/16 and Multimodal OSS Certification

## Executive Summary

This design documents the 100% Pure-Alien (`.aln -> PTX`, `--caps none`, `cu-budget=0`) Hopper H100 (`sm_90a`) and dual-arch Ampere A100 (`sm_80`) kernel modules, benchmark drivers, certification harness, OSS PyTorch reference scripts, and exclusive H100 results for ViT-B/16 (12 cells) and Multimodal OSS (9 cells: Whisper Large-v3 1.55B, Flux.1-schnell 12B DiT + VAE, and Qwen3-VL-8B ViT).

All benchmark numbers below come verbatim from passing, provenance-stamped runs (`cert9` and `mm_cert10`) on NVIDIA H100 (`sm_90a`, `cc=9.0`, `132 SMs`, `vram_gb=102.1`, PyTorch 2.11.0+cu128, CUDA 12.8, cuDNN 9.19, Triton 3.6.0, Buck2 RE `H100-exclusive` request; `nvidia-smi` unavailable inside the sandbox):

- Combined scorecard on the final `cert9` + `mm_cert10` runs matching the final committed binaries byte-for-byte (21 cells, `+/-3%` tie band, `runner_gate_passed = true` on both suites; `post_cert_merge_only_note` in `results_h100_multimodal_oss.json` records a `cmd_merge`-only hardening edit to `bench_h100_multimodal_pt.py` after `mm_cert10`): **19/21 WIN, 2 TIE, 0 LOSS** (`10/12 WIN, 2 TIE, 0 LOSS` on ViT-B/16 + `9/9 WIN, 0 TIE, 0 LOSS` on Multimodal OSS; Alien-ML is strictly faster than PyTorch on all 21/21 cells from `1.0245x` to `11.49x`). Two borderline FP32 ViT cells (`infer_f32_b8` and `train_f32_b32`) exhibit observed run-to-run variation near the `+3%` boundary across five complete H100 runs (`0 LOSS` on all five runs; `cert5` used the same kernel math with looser lower-bound grid guards while `cert6` through `cert9` used the exact final PTX kernels; all five runs are listed in full below).
- End-to-end numerical parity: **21/21 (100%) PASS**:
  - ViT-B/16: **36/36 in-plan FP64 gold parity PASS across all 3 timing trials** (`12/12` exact cell set verified per trial into fresh per-trial output directories `data_t0`, `data_t1`, `data_t2` on the exact timed CUDA graphs and tuned GEMM layouts) plus `12/12` PyTorch FP64 gold parity PASS.
  - Multimodal OSS: **9/9 PyTorch reference parity PASS** in FP64 cosine (`>= 0.99987`): Whisper B1/B4/B8 FP16 (`enc_out` and `dec_logits`), Flux 512/1024 BF16 (`latent` and VAE-decoded `image`), and Qwen3-VL-8B ViT 224/448/768x512/1024 BF16 (`vis` and all three `deepstack` outputs `ds0`, `ds1`, `ds2`).
- Compiler and sanitizer verification:
  - Gate S dual-toolkit `ptxas -O3 -v` (CUDA 12.8 and CUDA 13.0): **90/90 entry compiles** across `sm_80` and `sm_90a` with `0` warnings, `0` stack frames, and `0` register spills.
  - Unmasked 4-tool `compute-sanitizer` (`memcheck`, `racecheck`, `initcheck`, `synccheck`): **0/0/0/0** on both local A100 (`sm_80`, 20 kernels) and live exclusive H100 (`sm_90a`, all 25 kernels) using uninitialized output buffers, tail shapes (`M=1, 17, 197, 257, 513`; `N=132, 264, 1028`; `S=133, 196`), nonuniform analytical Q/K/V/dO checks verifying `O`, `dQ`, `dK`, and `dV` separately (`<= 5e-5` on FP32), and targeted `--trap-check` device trap verification (`6/6` targeted probes on A100, `8/8` targeted probes on H100, each parsing the exact 8-token daemon wire frame `ERR <digits-id> <digits-rc> ERR_SESSION_POISONED CUDA launch/sync failed: 719`, including valid-buffer/full-SMEM oversized-grid and isolated unaligned `N=130` probes where all other guards pass).
  - Resource and precision hygiene: `active_handles = 0` and `tf32_enabled = false` (`SET_TF32 0`) are enforced and verified on all 36 ViT H100 runs, all 9 Multimodal H100 runs, and all positive sanitizer runs (`ALL_PASSED tf32_enabled=false active_handles=0`); daemon exit code `0` is asserted via `rt-stop` across both drivers and the test harness.

## File Inventory

All new files reside in low-density subdirectories (`<= 50` files per directory):

- `bench/ml/multimodal/cuda_h100_vit_ptx.aln`: Dual-arch (`sm_80` + `sm_90a`) ViT-B/16 core kernels (zero-loop LayerNorm `bbb`/`bfb`/`fff`, 2D-grid FP32 Bias-GELU via `c-tanhf-ieee`, 32x8 256T BF16/FP32 dGELU-Bgrad, deterministic Part-Reduce) plus Hopper `sm_90a` 1-WG WGMMA FlashAttention-3 forward.
- `bench/ml/multimodal/cuda_h100_vit_bwd_ptx.aln`: Dual-arch (`sm_80` + `sm_90a`) ViT-B/16 backward support kernels (Delta, 32x8 BF16/FP32 Colsum, 2-pass LayerNorm backward `dx`/`dw`/`red3`) plus Hopper `sm_90a` split zero-atomic WGMMA FlashAttention-3 backward (`dQ` and `dKV`).
- `bench/ml/multimodal/cuda_h100_vit_f32_attn_ptx.aln`: Dual-arch (`sm_80` + `sm_90a`) FP32 (no-TF32) FlashAttention-2 forward, Delta, single-kernel 5-matmul backward, and vectorized 4-plane `dQ` reduction.
- `bench/ml/multimodal/cuda_h100_mm_wgmma_ptx.aln`: Hopper `sm_90a` 2-WG (256T, `BM=128`, `BN=64`, 96 KiB `SWIZZLE_128B`) WGMMA FlashAttention-3 kernels for Flux.1-schnell (`D=128`) and Qwen3-VL-8B ViT (`D=72` padded to `80`).
- `bench/ml/multimodal/bench_h100_vit_pure_aln.aln`: Dual-arch ViT-B/16 driver supporting `--mode bench`, `--mode parity`, `--mode bench-parity`, and `--mode profile`, with explicit `SET_TF32 0`, strict full-argv CLI (rejecting unknown/duplicate/missing/flag-like values; use `./` for literal `-`-prefixed paths) and finite metric validation, and checked `rt-stop` exit code.
- `bench/ml/multimodal/bench_h100_multimodal_oss_pure_aln.aln`: Dual-arch Multimodal OSS driver (Whisper Large-v3, Flux.1-schnell, Qwen3-VL-8B ViT) with explicit `SET_TF32 0`, `--fixtures` (shared nonzero inputs across all trials), `--parity-out` (full 9-cell tensor export), strict full-argv CLI parsing (rejecting unknown/duplicate/missing/flag-like values), exact even-count medians, per-iteration `reps_ms`, and checked `rt-stop` exit code.
- `bench/ml/multimodal/bench_h100_multimodal_pt.py`, `bench/ml/multimodal/bench_h100_whisper_pt.py`, `bench/ml/multimodal/bench_h100_mm_fixtures_pt.py`: Committed OSS PyTorch reference scripts (with self-contained `gen-inputs` fixture generator using exact per-resolution seed schedule `42 + idx`, direct imports resolving `bench/ml/multimodal` before `bench/ml`, Whisper FP16 on saved mel fixtures, Flux eager + compile reps, Qwen 4-output `(vis, ds0, ds1, ds2)`, and fail-closed atomic `tempfile.mkstemp` 9-cell H100 faster-baseline `merge` requiring both Whisper modes, Flux compile, finite positive raw/summary samples, finite derived ratios, and explicit non-negative integer handle counts; timed `ref_scripts_sha256` from `mm_cert10` is preserved verbatim alongside `post_cert_merge_only_note` documenting the `cmd_merge`-only hardening patch).
- `bench/ml/multimodal/results_h100_vit.json`: Certified H100 ViT-B/16 12-cell paired 3-trial x 7-window JSON (`cert9`: `10/12 WIN, 2 TIE, 0 LOSS`, `runner_gate_passed = true`, `36/36` in-plan parity across fresh per-trial dirs, `36/36` `active_handles = 0`, `36/36` `tf32_enabled = false`, full 5-run disclosure, source/binary/runner/reference SHA-256 digests).
- `bench/ml/multimodal/results_h100_multimodal_oss.json`: Certified H100 Multimodal OSS 9-cell JSON (`mm_cert10`: `9/9 WIN`, `runner_gate_passed = true`, `9/9` parity, per-iteration Alien & PyTorch & Whisper eager/compile & Flux eager/compile distributions, `9/9` `active_handles = 0`, `9/9` `tf32_enabled = false`, source/binary/runner/reference SHA-256 digests).
- `tests/ml/vlm/test_h100_vit_mm_pure_aln.aln`: Dual-arch 20/25-kernel certification, explicit `SET_TF32 0`, uninitialized-output 4-tool sanitizer, nonuniform analytical `O`/`dQ`/`dK`/`dV` verification, and `--trap-check` harness (wired into `Makefile` target `ml-h100-vit-mm-check`, building `$(ML_RT_BUILD)/alien-ml-rt`).

## Kernel Architecture and Fail-Closed Invariants

### 1. ViT-B/16 Hopper `sm_90a` BF16 WGMMA FlashAttention-3

- `k_vit_h100_attn_fwd_wgmma_bf16` (128T / 1 WG, 93 regs, 40 KiB `SWIZZLE_128B` dynamic SMEM): double-buffered `cp.async.cg.L2::256B` staging of packed QKV `[B, 197, 3, 12, 64]`, `wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16`, IEEE `-Inf` (`0xff800000`) masking for padded keys `>= 197`, guarded `1.0 / l`, optional natural-log LSE store.
- `k_vit_h100_attn_bwd_dq_wgmma_bf16` (128T / 1 WG, 128 regs, 48 KiB double-buffered `SWIZZLE_128B` dynamic SMEM) and `k_vit_h100_attn_bwd_dkv_wgmma_bf16` (128T / 1 WG, 152 regs, 64 KiB `SWIZZLE_128B` dynamic SMEM): split zero-atomic backward kernels computing `dQ` and `dK`/`dV` directly into packed `dQKV` with exact LSE/Delta scaling (`0.125` and `0.125 * log2(e)`).

### 2. ViT-B/16 Dual-Arch FP32 (No-TF32) FlashAttention-2 and Elementwise Kernels

- Precision contract: the ViT driver explicitly calls `rt-set-tf32 sess false` (`SET_TF32 0`) so all FP32 GEMMs run strictly without TF32. FP32 GELU (`k_vit_h100_bias_gelu_f32`, `k_vit_h100_bias_gelu_ip_f32`, 32 regs `sm_90a` / 31 regs `sm_80`) and FP32 dGELU (`k_vit_h100_dgelu_bgrad_f32`, 43 regs) use `c-tanhf-ieee` from `lib/ptx_emit_cabi.aln` (measured max `3.36 ULP` on `tanhf`, `4.59 ULP` on GELU for `x > -1`, max absolute GELU error `<= 5.2e-7` vs FP64). FP32 attention uses `ex2.approx.ftz.f32` and `lg2.approx.ftz.f32` with single-scalar `lse = m + log2(l)`, IEEE `-Inf` (`0xff800000`) initial maxima/masked-key sentinels, and guarded `rl > 0.0` normalization. This single-scalar LSE formulation is intended for well-conditioned transformer attention scores where `score + log2(S)` avoids FP32 mantissa cancellation (verified to `<= 4e-6` max_abs against FP64 gold on ViT-B/16); extreme scores such as `65536^2 / 8` where `m + log2(197)` rounds back to `m` in FP32, or scores overflowing FP32 to `+Inf`, are outside the supported input domain.
- `k_vit_h100_attn_fwd_f32` (128T, 162 regs `sm_90a` / 168 regs `sm_80`, 51 KiB dynamic SMEM) and `k_vit_h100_attn_bwd_5mm_f32` (128T, 198 regs `sm_90a` / 200 regs `sm_80`, 102.5 KiB dynamic SMEM, 2 CTAs/SM on H100, 1 CTA/SM on A100): software-pipelined 4x8 outer-product register tiles with 64x68 bank-conflict-free SMEM, dense 5-row / 5-key tail paths, and coalesced 4-plane `dQ` reduction (`k_vit_h100_attn_reduce_dq_f32`, 192T).
- Dual-arch zero-loop LayerNorm forward (`k_vit_h100_ln_bbb`, `k_vit_h100_ln_bfb`, `k_vit_h100_ln_fff`), 2-pass LayerNorm backward (`k_vit_h100_ln_bwd_dx_{bfb,f32}` zero-barrier 1-warp/row + `k_vit_h100_ln_bwd_dw_{bfb,f32}` 32x8 256T + `k_vit_h100_ln_bwd_red3_f32`), and 32x8 256T 512-row/CTA reductions (`k_vit_h100_dgelu_bgrad_{bf16,f32}`, `k_vit_h100_colsum_{bf16,f32}`) with CTA-uniform `bar.sync 0` requiring `N % 8 == 0` (BF16) or `N % 4 == 0` (FP32).

### 3. Multimodal OSS Hopper `sm_90a` 2-WG WGMMA FlashAttention-3

- `k_mm_h100_flux_attn_qkv_wgmma_bf16` (256T / 2 WG, 122 regs, 96 KiB `SWIZZLE_128B` dynamic SMEM, `BM=128`, `BN=64`, `D=128`): direct packed-QKV read into strided `CAT` output for Flux.1-schnell 12B DiT, with guarded `l > 0.0` reciprocal epilogue.
- `k_mm_h100_qwen_vit_attn_wgmma_bf16` (256T / 2 WG, 122 regs, 96 KiB `SWIZZLE_128B` dynamic SMEM, `BM=128`, `BN=64`, `D=72` padded to `80`): direct BHSD padded `[H, S, 80]` read into token-major `[S, H*72]` output using `5x m64n64k16` QK^T, `4x m64n64k16` `O_lo` (cols 0..63), and `4x m64n64k16` `O_hi` on zero-padded upper columns (writing active cols 64..71), with guarded `l > 0.0` reciprocal epilogue.

### 4. Fail-Closed Guards

- All 25 kernels validate exact CTA dimensions, positive problem sizes, pointer/stride alignment (`N % 8 == 0` BF16, `N % 4 == 0` FP32, 16B/4B pointer alignment, u64 overflow guards), and exact grid dimensions (`gdim.x != expected`, `gdim.y != expected`, `gdim.z != 1`, rejecting both undersized and oversized grids).
- All 7 dynamic-SMEM attention kernels trap on undersized `%dynamic_smem_size` (`40960`, `49152`, `52224`, `65536`, `98304`, `104960` bytes).
- All 5 Hopper `sm_90a` WGMMA kernels additionally trap on non-1024B-aligned `SWIZZLE_128B` SMEM bases.
- Both variable-`q0` 2-WG multimodal WGMMA kernels (`Flux`, `Qwen`) compute `bid.x << 7` in 64-bit unsigned arithmetic and early-return (`c-return`) if out of range before narrowing to `u32` (after exact-grid traps reject out-of-range `gdim.x`).
- Targeted negative trap probes (`6/6` on A100, `8/8` on H100, including valid-buffer/full-SMEM oversized grids `(5, 12)`, `(17, 2)`, `(3, 4)` and an isolated unaligned `N=130` probe on `k_vit_h100_dgelu_bgrad_f32` where exact grid `(2, 1)` and all other guards pass) were verified live via `--trap-check`, each parsing the exact 8-token daemon wire frame `ERR <digits-id> <digits-rc> ERR_SESSION_POISONED CUDA launch/sync failed: 719` (`CUDA_ERROR_LAUNCH_FAILED` from PTX `trap;`, distinct from `CUDA error 700` `ILLEGAL_ADDRESS`).

## Certified H100 Benchmark Results

### ViT-B/16 (12 cells, paired same-host 3-trial x 7-window medians, 1s idle pause)

PyTorch baseline modes: `torch.compile(mode=max-autotune)` with CUDA Graphs for inference (8 cells); `torch.compile(mode=max-autotune-no-cudagraphs)` for training (4 cells). Source run: `results_h100_vit.json` (`cert9`, `date_utc = 2026-12-26T20:39:48Z`, `runner_gate_passed = true`, `36/36` in-plan FP64 gold parity PASS across fresh per-trial output directories `data_t0`, `data_t1`, `data_t2`, `36/36` `tf32_enabled = false`, `36/36` `active_handles = 0`).

- `infer_bf16_b1`: Alien `0.43739 ms` vs PyTorch `0.61121 ms` -> **1.3974x [WIN]** (FP64 cos `0.999946`)
- `infer_bf16_b8`: Alien `0.79139 ms` vs PyTorch `1.03078 ms` -> **1.3025x [WIN]** (FP64 cos `0.999941`)
- `infer_bf16_b32`: Alien `2.72108 ms` vs PyTorch `3.25455 ms` -> **1.1961x [WIN]** (FP64 cos `0.999940`)
- `infer_bf16_b64`: Alien `5.19005 ms` vs PyTorch `6.32587 ms` -> **1.2188x [WIN]** (FP64 cos `0.999938`)
- `infer_f32_b1`: Alien `1.93580 ms` vs PyTorch `2.07952 ms` -> **1.0742x [WIN]** (FP64 cos `0.99999999999963`, max_abs `1.76e-6`)
- `infer_f32_b8` (borderline cell): Alien `7.83740 ms` vs PyTorch `8.02941 ms` -> **1.0245x [TIE]** (FP64 cos `0.99999999999929`, max_abs `2.53e-6`)
- `infer_f32_b32`: Alien `28.54923 ms` vs PyTorch `29.94238 ms` -> **1.0488x [WIN]** (FP64 cos `0.99999999999916`, max_abs `3.53e-6`)
- `infer_f32_b64`: Alien `53.63319 ms` vs PyTorch `59.03593 ms` -> **1.1007x [WIN]** (FP64 cos `0.99999999999906`, max_abs `2.95e-6`)
- `train_bf16_b32`: Alien `12.50721 ms` vs PyTorch `13.32007 ms` -> **1.0650x [WIN]** (loss rel err `2.18e-4`, grad cos `0.999959`)
- `train_bf16_b64`: Alien `22.39025 ms` vs PyTorch `24.42203 ms` -> **1.0907x [WIN]** (loss rel err `1.34e-4`, grad cos `0.999959`)
- `train_f32_b32` (borderline cell): Alien `86.82772 ms` vs PyTorch `89.21658 ms` -> **1.0275x [TIE]** (loss rel err `5.22e-8`, grad cos `0.9999999999987`)
- `train_f32_b64`: Alien `164.51934 ms` vs PyTorch `169.71190 ms` -> **1.0316x [WIN]** (loss rel err `4.79e-8`, grad cos `0.9999999999985`)

Observed run-to-run variation disclosure across all five complete H100 runs (`0 LOSS` on all five runs; `cert5` used the same kernel math with looser lower-bound grid guards, while `cert6` through `cert9` used the exact final PTX kernels):
- `cert5` (11W/1T/0L, looser lower-bound grid guards): `infer_f32_b8 = 1.0297x [TIE]`, `train_f32_b32 = 1.0333x [WIN]`.
- `cert6` (10W/2T/0L, final PTX kernels): `infer_f32_b8 = 1.0049x [TIE]`, `train_f32_b32 = 1.0080x [TIE]`.
- `cert7` (12W/0T/0L, final PTX kernels): `infer_f32_b8 = 1.0348x [WIN]`, `train_f32_b32 = 1.0356x [WIN]`.
- `cert8` (12W/0T/0L, final PTX kernels): `infer_f32_b8 = 1.0335x [WIN]`, `train_f32_b32 = 1.0377x [WIN]`.
- `cert9` (10W/2T/0L, final committed CLI/driver binary): `infer_f32_b8 = 1.0245x [TIE]`, `train_f32_b32 = 1.0275x [TIE]`.
These two FP32 cells consistently beat PyTorch across all five runs (`1.0049x` to `1.0377x`), while crossing the `+3%` tie boundary across runs (the logs record this observed run-to-run variation and do not isolate host clocks, thermals, or autotuning as the single cause).

### Multimodal OSS (9 cells, same-host exclusive H100, synthetic normal-initialized production-shape weights)

Weight, input, and precision disclosure: Multimodal OSS runs use deterministic synthetic normal-initialized weights with exact production tensor shapes and dtypes (`Whisper Large-v3` 1.55B FP16, `Flux.1-schnell` 12B DiT + VAE BF16, `Qwen3-VL-8B ViT` 27-layer BF16 + 3 deepstack mergers). Both engines explicitly disable TF32 (`SET_TF32 0`, `allow_tf32 = False`). All 3 Alien timing trials and PyTorch timing runs load the exact same saved nonzero safetensors fixtures (`whisper_mel_b{1,4,8}.safetensors`, Flux `cond`/`z0`, Qwen RGB patches). PyTorch medians are computed from full-precision float samples before 4-decimal JSON formatting; Alien per-iteration samples are serialized by the driver to 5 decimals and published to 4 decimals (all medians reconcile at published precision). Source run: `results_h100_multimodal_oss.json` (`mm_cert10`, `date_utc = 2026-12-26T21:39:53Z`, `runner_gate_passed = true`, `9/9` `active_handles = 0`, `9/9` `tf32_enabled = false`). Across passing H100 runs (`mm_cert7..mm_cert10`), all 9/9 cells win consistently, with typical speedups around `11.2x-11.6x` on Whisper B1 (`14.37x` in `mm_cert8` during a slower PyTorch host run) and `1.59x-1.66x` on Flux 512 (`1.97x` in `mm_cert8`).

- Whisper Large-v3 (apples-to-apples **FP16** on identical saved mel fixtures, scored against the faster of PyTorch FP16 eager and `torch.compile(mode=reduce-overhead)`; in `mm_cert10` PyTorch FP16 eager was faster on all 3 batches, and both full distributions are recorded):
  - `B1_tot`: Alien `163.29 ms` vs PyTorch FP16 eager `1876.81 ms` (compile `1887.92 ms`) -> **11.49x [WIN]** (enc cos `0.999998`, dec cos `0.999998`)
  - `B4_tot`: Alien `235.54 ms` vs PyTorch FP16 eager `1851.99 ms` (compile `1912.45 ms`) -> **7.86x [WIN]** (enc cos `0.999998`, dec cos `0.999998`)
  - `B8_tot`: Alien `294.62 ms` vs PyTorch FP16 eager `1880.67 ms` (compile `1923.14 ms`) -> **6.38x [WIN]** (enc cos `0.999998`, dec cos `0.999936`)
- Flux.1-schnell 12B DiT + VAE (BF16, PyTorch `torch.compile(dynamic=False)` default mode, no CUDA Graphs; PyTorch eager reps also recorded):
  - `512_e2e`: Alien `131.36 ms` vs PyTorch `216.01 ms` (eager `370.82 ms`) -> **1.64x [WIN]** (latent cos `0.999977`, VAE image cos `0.999878`)
  - `1024_e2e`: Alien `529.67 ms` vs PyTorch `562.36 ms` (eager `921.72 ms`) -> **1.06x [WIN]** (latent cos `0.999978`, VAE image cos `0.999880`)
- Qwen3-VL-8B ViT (BF16, PyTorch `torch.compile(mode=reduce-overhead)` with CUDA Graphs materializing and returning all 4 outputs `(vis, ds0, ds1, ds2)` on identical nonzero patches; all 30 Alien reps and 10 PyTorch reps preserved):
  - `224x224`: Alien `2.12 ms` vs PyTorch `4.21 ms` -> **1.98x [WIN]** (vis cos `0.999873`, ds min cos `0.999877`)
  - `448x448`: Alien `2.74 ms` vs PyTorch `5.27 ms` -> **1.92x [WIN]** (vis cos `0.999874`, ds min cos `0.999879`)
  - `768x512`: Alien `5.00 ms` vs PyTorch `7.36 ms` -> **1.47x [WIN]** (vis cos `0.999875`, ds min cos `0.999880`)
  - `1024x1024`: Alien `15.83 ms` vs PyTorch `17.59 ms` -> **1.11x [WIN]** (vis cos `0.999877`, ds min cos `0.999881`)

## Dual-Arch A100 (sm_80) Verification and Disclosure

- All 20 `sm_80` kernels compile cleanly under both CUDA 12.8 and CUDA 13.0 with 0 spills and pass unmasked 4-tool `compute-sanitizer` (`0/0/0/0`, `tf32_enabled=false`, `active_handles=0`) plus `6/6` targeted `--trap-check` device trap probes on local A100-80GB (`make ml-h100-vit-mm-check`).
- `bench_h100_vit_pure_aln.aln` passed 12/12 FP64 gold parity on local A100-80GB with `active_handles_end = 0` and `tf32_enabled = false` recorded in the parity artifact (`infer_f32` cosine `>= 0.9999999999987`, `train_f32` loss rel err `<= 4.5e-8`).
- The existing A100 baseline drivers and committed A100 JSONs are untouched and remain canonical for A100 timing. When the H100-tuned driver itself is executed on A100 (`sm_80`), `infer_f32_b1` ran ~5.3-5.7% slower than the A100 baseline driver in spot checks (individual kernel contributions were not ablated on A100), while `train_bf16_b32` tracked level with the baseline.

## Purity, Hygiene, and Verification Gates

- `--caps none --check-only` on all 4 PTX modules: PASS.
- `alien-fmt --check` on all 7 `.aln` files: PASS.
- `tools/scripts/sync-doc-links.aln --check`: PASS (0 errors).
- `make check-pure-aln-gpu` and `make check-test-hygiene`: PASS (0 violations; `ml-h100-vit-mm-check` wired in `Makefile` with `$(ML_RT_BUILD)/alien-ml-rt` dependency).
- `tools/scripts/check-oss-hygiene.aln`: PASS (`STRICT_IP_HITS=0`, 0 binary blobs, ASCII-only, 0 Markdown tables).
- `tools/scripts/check_pre_push.aln`: 0 non-review violations; `--require-3-llm` is verified after unanimous 3-LLM read-only adversarial audit (`independent-reviewer`, `independent-reviewer`, `independent-reviewer`) and private review tracking (never include review trailers in public commits) trailer amendment.
