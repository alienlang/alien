# Pure-Alien Dual-Arch (A100 sm_80 + Hopper H100 sm_90a) Tabular Deep Learning, Leaf-Wise GBDT & Multi-Task GBDT Design

## Summary

This design extends Pure-Alien (`--caps none`, zero C/C++/CUDA additions, `cu-budget=0`) GPU PTX 8.5 (`sm_90a`) and vectorized Ampere (`sm_80`) coverage across the remaining three Tabular and GBDT benchmark suites:

- **Tabular Deep Learning (`ml.cuda_ple`, `ml.cuda_node_tree`, `ml.cuda_node_flash_sm90a`):**
  - `ml.cuda_ptx_util` adds additive `arch-sm90a-ok-p`, `ptx-target-arch-from-sm` (`sm_90`/`sm_90a` -> `sm_90a`, Blackwell `sm_100`/`sm_103`/`sm_120` -> portable `sm_90`, else `sm_80`), `ptx-hdr-sm90a-ver`, `ptx-mod-sm90a-for`, and `pe-lt-gemm` without altering existing `arch2-ok-p`/`ptx-mod-for`/`pe-gemm` hot paths.
  - `ml.cuda_ple` upgrades `ple-bwd-x` with paired-row 256-thread occupancy for `D_in <= 128` and a preloaded 128-bit vectorized `K=8` aligned fast path, upgrades `ple-bwd-params` with 4x-unrolled coalesced 8-bin batch ILP and `f64`-accumulated 1-barrier intra-warp shuffle reduction (individual element products remain `f32`, while `f64` row/CTA accumulation avoids catastrophic cancellation on the demonstrated `[2^25, 1, -2^25]` fixture), and adds `sm_90a` PTX 8.5 compilation entry points.
  - `ml.cuda_node_flash_sm90a` introduces `node_flash_leaf_fwd_fast` (`BT=4` row-tiled register-cached `leaf`/`thresh`/`steep` reuse with 16 register accumulators `%f41..%f56` and single post-loop warp reduction) and `node_flash_leaf_bwd_s1_fast` (compile-time unrolled depth-specialized forward/reverse butterfly with `S <= 16` split cap, `.minnctapersm 1` achieving 0 stack / 0 spills across all 42 `d=1..6` variants). `ml.cuda_node_tree` wires `node-fwd-plan-build-fast` and `node-train-plan-build-fast` using `pe-lt-gemm` so odd input widths (`D_in = 259`) use cuBLASLt instead of slow non-TensorCore fallback GEMM.
- **Histogram Leaf-Wise GBDT (`ml.cuda_gbdt_lw_sm90a`):**
  - `alien_gbdt_lw_hist_leaf_fast_u8`: 32 KiB dynamic SMEM (up to 8 warp-replicated copies for all legal `n_bins <= 128`, preserving L1 data cache for `lid`/`gh_q`) with 128-bit `v4.s32` `gh_q` root-mode preloads and 128-bit `v4.u32` `lid` fast-skip in split mode.
  - `alien_gbdt_lw_find_split_fast`: register-resident exact `s64` warp-shuffle inclusive prefix scan + 2-barrier cross-warp scan and max reduction (replacing 22-barrier SMEM Hillis-Steele).
  - `alien_gbdt_lw_split_rows_fast`: 128-bit `v4.u32` `lid` load with conditional store skipping >95% of unchanged 4-row writes.
  - `alien_gbdt_lw_infer_fast_u8`: 16 KiB SMEM-cached flat tree topology (16-byte aligned per-tree stride for single-instruction `ld.shared.v4.b32` node fetches, 1 row/thread) with host and device validation matching legacy ABI (`1 <= n_trees <= 65535`, `2 <= max_leaves <= 64`, finite `u32` `base_bits`).
- **Multi-Task Vector-Leaf GBDT (`ml.cuda_gbdt_mt_sm90a`):**
  - `gbdt_mt_hist_fast_u8`: dynamic SMEM (64 KiB on `sm_90a`, 32 KiB on `sm_80`, overflow-proof 64-bit SMEM guard with `p_nl <= 256`) with warp-replicated copies, 128-bit `v4` loads, and `activemask.b32`-guarded `match.any.sync.b32` uniform-warp `s64` butterfly coalescing plus a single tile flush.
  - `gbdt_mt_find_split_fast`: bit-exact legacy `f64` Hillis-Steele parity across all valid `inv_scale` values (0-barrier warp-shuffle fast path for `nb <= 32`, exact 64-bin `f64` Hillis-Steele in SMEM for `32 < nb <= 64`) and register-resident `(g0, g1)` gain accumulators across all `(task, leaf)` pairs.
  - `gbdt_mt_advance_leaf_fast` (128-bit `v4.u32` 4-row leaf advance), `gbdt_mt_leaf_totals_fast` (4 KiB SMEM aggregation + single flush with wrap-free `nctaid.x <= 4194303` guard), and `gbdt_mt_infer_fast_u8` (register-resident `acc[0..T-1]` for `T <= 16` + 16512 B SMEM tree caching handling maximal `depth=8, T=16` + explicit `p_nf` OOB trap check and host config validation).

## Verification

- `tests/ml/recsys/cuda_layers/m46_p1b_tabular_gbdt_sm90a_cert_test.aln` verifies:
  - Pure host `ptx-target-arch-from-sm`, fail-closed invalid-arch and invalid-config rejection (NaN `base_bits`, `base_bits=2^32`, `ntrees=0`, `ntrees=65536`, `nt=17`, `depth=9`, `nf=0`, `ml=1`), `node-all-kernels-for "sm_90a"`, and `.version 8.5` / `.target sm_90a` emission across 146 PTX dumps (73 `sm_80` + 73 `sm_90a`, covering all 42 Flash-NODE variants).
  - Dual-toolchain Gate S (`ptxas` 12.8 and 13.0 `-O3 -v`): 292/292 compiles pass with 0 warnings, 0 stack frame bytes, and 0 spill bytes.
  - Live GPU numerical parity and IEEE-754 `f32-to-bits` finite-output replay equality (`A1 == A2`, distinguishing `+0.0`/`-0.0`) with explicit `PLAN_INFO` `captures=1` / `replays=1` verification when CUDA Graph is enabled across Flash-NODE (`f32`/`bf16`, masked/unmasked, odd `B=19` and `D_in=19`), PLE cancellation (`[2^25, 1, -2^25]` -> `(-1.0, 0.5)`), Leaf-Wise GBDT (`B=32`/`64`, odd `nr=131`, 8-tree chunked infer), and Multi-Task GBDT (dense, sparse uniform-zero, `has_missing=0/1`, `B=32`/`64`, `T=4`/`8`, odd `nr=131`, maximal `T=16, depth=8` infer, and exact `inv_scale=0.1` `nb=64` tie-breaker `bin=62`).
  - Gate 3 fail-closed trap isolation via direct synced `KERNEL_LAUNCH`: in-bounds `tree_feats=0 < nf=1` completes and reads back `0.0`, while OOB `tree_feats=1 >= nf=1` on a padded 2-feature buffer returns the exact numeric status `"CUDA launch/sync failed: 719"` followed by `ERR_SESSION_POISONED`.
  - Gate M 4-tool unmasked `compute-sanitizer` (`memcheck`, `racecheck`, `initcheck`, `synccheck`): 0/0/0/0 on both A100 (`sm_80`) and live H100 (`sm_90a`).
  - Existing regression suites `m22`, `m23`, `m34`, `m38`, `m52`, `m63`, and `m66` rebuilt fresh from HEAD and pass with zero regressions.

## Certified Dual-Arch ABBA Scorecards (42/42 WIN vs Best PyTorch)

Interleaved 3-round ABBA (`A1-B1-B2-A2-A3-B3`, median latency) reproducible directly per GPU via the in-repo `--abba-elf` companion scripts (`bench/ml/recsys/bench_a100_{tabular,gbdt_hist_leafwise,gbdt_multitask}_pt.py`, writing per-GPU JSON to `/tmp/repro_*_abba.json` so they do not overwrite the committed dual-GPU scorecards) on identical deterministic GPU-hashed `u8` bins, matched varied labels, real learned split selection + prediction updates, and verified off-the-clock sampled output parity (exact 1st-tree root split on all 10/10 training cells and sampled first-4 output `max_diff <= 5.96e-8` across all 14/14 GBDT cells, task 0 for Multi-Task) against PyTorch 2.17.0a0 (CUDA 13.3, Triton 3.8.0) Eager, Manual CUDAGraph (`AdamW(capturable=True, fused=True)`), and `torch.compile(fullgraph=True)` forward/helper inside CUDAGraph:

- **NVIDIA H100 (`sm_90a`, 95 GiB) -- 21/21 WIN, overall geomean 8.65x vs best PyTorch per cell:**
  - Tabular Deep Learning (`bench/ml/results/h100/results_h100_tabular.json`, 7/7 WIN, geomean 1.55x vs best PyTorch): PLE `46.55 / 47.02 / 49.66 us` (`1.25x` to `1.39x`), Flash-NODE `385.95 / 337.58 / 318.69 us` (`1.51x` to `1.95x`), NODE `C=8` `501.61 us` (`1.83x`).
  - Histogram Leaf-Wise GBDT (`bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json`, 7/7 WIN, geomean 34.66x vs best PyTorch): full 30-split train `2.08 / 5.63 / 8.54 / 8.68 / 40.97 ms` (`15.38x` to `200.45x`), 100-tree infer `153.48 / 792.44 us` (`4.80x` / `3.83x` vs `torch.compile+CG`; `92.3x` / `44.1x` vs Manual CG).
  - Multi-Task Vector-Leaf GBDT (`bench/ml/results/h100/results_h100_gbdt_multitask.json`, 7/7 WIN, geomean 12.08x vs best PyTorch): matched missing-aware train `2.56 / 10.19 / 19.52 / 19.12 / 37.07 ms` (`9.70x` to `20.40x`), 100-tree infer `118.55 / 942.87 us` (`7.80x` / `7.12x` vs `torch.compile+CG`; `56.2x` / `21.5x` vs Manual CG).
- **NVIDIA A100 (`sm_80`, 80 GiB) -- 21/21 WIN, overall geomean 9.01x vs best PyTorch per cell:**
  - Tabular Deep Learning (7/7 WIN, geomean 2.53x vs best PyTorch): `1.09x` to `9.49x` (note: A100 `ple_f32` sits near parity at `~1.0x-1.1x` across repeated runs, vs `1.25x` on H100 `sm_90a`).
  - Histogram Leaf-Wise GBDT (7/7 WIN, geomean 27.16x vs best PyTorch): `1.91x` to `134.28x`.
  - Multi-Task Vector-Leaf GBDT (7/7 WIN, geomean 10.67x vs best PyTorch): `6.16x` to `16.48x`.
- **Combined dual-arch (42/42 WIN):** overall geomean 8.83x vs best PyTorch per cell (minimum of Eager, Manual CUDAGraph, and `torch.compile + CUDAGraph`).
