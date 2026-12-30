<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../assets/alien-ml-banner-light.svg">
    <img src="../assets/alien-ml-banner-light.svg" alt="Alien-ML Recommendation Systems" width="440">
  </picture>
</p>

# Recommendation Systems with Alien (Alien-ML RecSys)

**Alien-ML RecSys** is a native recommendation, sequential ranking, tabular, and GPU GBDT stack written in pure Alien (`--caps none`) with direct NVIDIA PTX kernel generation (PTX 7.x, and PTX 8.5 on Hopper `sm_90a`) and single-binary ACR HTTP/binary serving. It eliminates the Python/C++/CUDA/Triton split while keeping zero compile-time CUDA, NCCL, or LLVM dependencies.

- **Parent guide:** [Alien-ML User Guide](../ml.md)
- **Retrieval engine:** [CPU ANN Retrieval Engine (`ml.ann`, `ml.ann_rt`)](../designs/ml/ml-ann.md)
- **Full benchmark charts:** [Benchmarks & Charts (Section 5.4)](../benchmarks.md#54-nvidia-a100-recsys--16-bit-sequence-op-benchmarks)
- **Formal verification:** [Verification & Security](../verification-and-security.md)

---

---

## Measured Benchmarks (NVIDIA A100 and H100)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/ml/recsys/ml-recsys-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/ml/recsys/ml-recsys-1-light.svg"><img src="../assets/bench/ml/recsys/ml-recsys-1-light.svg" alt="Alien-ML A100 RecSys Core Benchmarks" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/ml/recsys/ml-recsys-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/ml/recsys/ml-recsys-2-light.svg"><img src="../assets/bench/ml/recsys/ml-recsys-2-light.svg" alt="Alien-ML A100 RecSys Interleaved & HSTU Benchmarks" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/ml/tabular/ml-tabular-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/ml/tabular/ml-tabular-3-light.svg"><img src="../assets/bench/ml/tabular/ml-tabular-3-light.svg" alt="Alien-ML A100 Low-Rank DCN-V2 Cross Benchmarks" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/ml/tabular/ml-tabular-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/ml/tabular/ml-tabular-4-light.svg"><img src="../assets/bench/ml/tabular/ml-tabular-4-light.svg" alt="Alien-ML A100 TensorCore Bilinear-FM Benchmarks" width="390"></picture>
</p>

- **Provisional 4-stage validation (A100 `sm_80` vs PyTorch `2.17.0a0` CUDA; [results](../../bench/ml/results/results_a100_recsys_realworld_e2e.json)):**
  - **Stage A (synthetic Zipfian CTR, DLRM-V2):** **8.37x** faster after warmup (`30.51` vs `255.38 ms/epoch`, three epochs), with matching validation AUC and `2.02e-9` log-loss difference.
  - **Stage A (synthetic jagged sequences, HSTU):** **3.49x** faster after warmup (`41.98` vs `146.61 ms/epoch`, eight epochs), with matching validation AUC and `2.22e-16` NDCG@10 difference.
  - **Stage B (Mid-epoch checkpoint save/resume):** Exact bit-identical parity (`loss_diff = 0.0`, `max_param_diff = 0.0`).
  - **Stage C (Calibrated embedding quantization):** INT8 AUC delta `4.5e-5` (`2.83x` compression); INT4 AUC delta `8.1e-6` (`3.78x` compression).
  - **Stage D (CPU HTTP serving soak with model reload):** `2,048/2,048` OK, `0` failed, `1,040` v1 / `1,008` v2 responses, max score drift `9.54e-7`, `p50 4.72 ms`, `p99 7.81 ms`, **3,302 req/s**.
- **43-Cell Core A100 RecSys Scorecard ([`results_a100_recsys.json`](../../bench/ml/results/results_a100_recsys.json)):**
  - Headline (`43` cells, `3.0%` tie rule): up to **13.37x** faster (**39 Alien wins, 4 timing ties, 0 PyTorch wins**; `43/43` faster in raw latency).
  - Scope & parity: **43/43** live GPU parity PASS (`33` fused/seq cells on `A100-80GB` vs PyTorch `2.8.0+cu128`; `10` interleaved retained from `A100-40GB` / `39 GiB` measured, PyTorch `2.17.0a0`).
  - Fused model sweeps (`23/23` wins) & interleaved `PLAN_RUN` (`10/10` wins):
    - DLRM (`6/6`): **1.23x-2.97x**.
    - DCN-V2 (`6/6`): **1.08x-1.27x**.
    - MMoE (`6/6`): **1.04x-1.13x**.
    - Jagged HSTU (`2/2`): **1.04x-1.24x**.
    - Sparse MoE v2 (`3/3`): **1.23x-1.35x**.
    - Interleaved DLRM/HSTU (`10/10`): **1.21x-13.37x**.
  - 16-bit sequence ops (`6/10` wins, `4` timing ties):
    - `seq_ln_dwdb_bf16`: **1.47x**.
    - `seq_ln_dwdb_f16`: **1.50x**.
    - `seq_colsum_bf16` (direct kernel): **1.03x** (`36.57 us` vs `37.78 us`).
    - `CR16_PLAN colsum` (`ml-plan-compile!` with `ALLOC ZERO_ONCE`): **37.56 us** (`3.64%` lower latency vs `38.98 us` with per-replay `FILL`).
    - `seq_colsum_f16`: **1.07x**.
    - `seq_ln_fwd_bf16`: **1.03x**.
    - `seq_bar_silu_bf16`: **1.03x**.
    - `seq_ln_fwd_f16` (`1.03x` tie): `+0.79%` above bare `host1x50` 1R+1W floor (standalone `ln_w32`: `+0.68%` / `+0.58%`).
    - `seq_bar_silu_f16` (`1.01x` tie): `+0.25%` above bare `host1x50` 2R+1W floor (standalone `bar_silu`: `+0.11%` / `+0.08%`).
    - `seq_ams_silu_bf16` (`1.02x` tie): `+0.43%` above bare `host1x50` 3R+1W floor (standalone `ams_silu`: `+0.36%` / `+0.32%`).
    - `seq_ams_silu_f16` (`1.03x` tie): `+0.37%` above bare `host1x50` 3R+1W floor.
  - Live PyTorch parity for `seq_ln_dwdb_{bf16,f16}` checks `dw`; full `dw`+`db` FP64 parity is verified in [`tests/ml/recsys_perf/sequence/m13_cr13_seq_peak_test.aln`](../../tests/ml/recsys_perf/sequence/m13_cr13_seq_peak_test.aln).
  - Attribution: isolated 3-pass hermetic A/B confirms `ALLOC ZERO_ONCE` (0-memset CUDA Graph replay) reduces `CR16_PLAN colsum` from `38.98 us` to **37.56 us** (`3.64%` lower latency, `1.04x` faster), matching PyTorch's single-op median (`37.78 us`, within the `3.0%` tie band; different protocols: `K=32` best-of-10 plan vs single-op median).
  - Full-stack pipelines: **145.4 us** 6-kernel (`605k req/s`, **1.73x-1.98x** serve / **2.72x-4.23x** train; [`results_a100_recsys_fullstack.json`](../../bench/ml/results_a100_recsys_fullstack.json)) and **218.0 us** 9-module HSTU+SwiGLU+AdamW (**1.82x-2.13x** serve / **1.35x-1.43x** train; [`results_a100_recsys_fullstack_v2.json`](../../bench/ml/results_a100_recsys_fullstack_v2.json)).
- **Low-Rank DCN-V2 Cross & TensorCore Bilinear-FM (5-run quiet-GPU A100 medians vs PyTorch `2.17.0a0` CG; [`results_a100_recsys_cross.json`](../../bench/ml/results/results_a100_recsys_cross.json)):**
  - **0 PyTorch wins across all 7 cells**: DCN-V2 `D=1024` fwd **108.6 us** (**1.64x** CG), train **368.4 us** (**1.17x** CG), SiLU train **372.2 us** (**1.57x** CG), `D=2048, R=256` train **657.3 us** (**1.44x** CG); Bilinear-FM `BF16` fwd **27.2 us** (**1.46x** CG, **3.18x** eager), `BF16` train **95.0 us** (**1.80x** CG), `FP32` train **253.9 us** (**1.37x** CG).
- **GPU GBDT, Multi-Task Loss & 4-GPU Sharded HSTU+TBE:**
  - GPU GBDT: **3.05x-218.22x** faster training (oblivious, leaf-wise `48.2 ms/tree` at 5M rows, multi-task `T=4/8`) and **11.60x-73.60x** faster 100-tree inference ([oblivious](../../bench/ml/results/a100/results_a100_gbdt_oblivious.json), [leaf-wise](../../bench/ml/results/results_a100_gbdt_hist_leafwise.json), [multi-task](../../bench/ml/results/results_a100_gbdt_multitask.json)).
  - Multi-task fused BCE & Focal loss+grad: **2.00x-3.35x** faster than PyTorch CG (**14.61x-31.44x** vs eager; [`results_a100_recsys_loss.json`](../../bench/ml/results/results_a100_recsys_loss.json)).
  - 4-GPU A100-80GB sharded HSTU + giant TBE (`AllToAllV` overlap): **1.21x+** HSTU ranking inference and sharded training ([`results_4gpu_hstu_tbe_oss.json`](../../bench/ml/results/results_4gpu_hstu_tbe_oss.json)).
- **Certified Hopper H100 (`sm_90a`) and Ampere A100-80GB (`sm_80`) full-stack RecSys & oblivious GBDT vs public PyPI PyTorch `2.11.0+cu128` ([all 17 cells per GPU](../benchmarks.md#55-multi-gpu-70b-live-serving-rl-speculative-decoding-sparse-moe-ep4ep8--multimodal-scorecards), [design](../designs/ml/alien-p1b-recsys-gbdt-sm90a-design.md)):**
  - **At a Glance (vs fastest successful measured PyTorch `2.11.0+cu128` arm per cell across Eager, Manual CUDA Graph, and `torch.compile+CUDAGraph`; `allow_tf32 = False`, `CG_PATCH = 0`, aligned timed trajectories; numerical parity verified on all 34 cells: 100% of parameter gradients across the 8 RecSys training cells, logits on all 12 RecSys serving cells, first-tree splits/leaves on all 10 GBDT training cells, and 100-tree scores on all 4 GBDT inference cells):**
    - H100 (`sm_90a`, 95 GiB usable): **2.61x** faster overall geometric mean (`16/17` wins; `10` RecSys cells alone **10/10** wins, **1.33x** geomean).
      - [6-kernel pipeline](../../bench/ml/recsys/results_h100_recsys_fullstack.json): **1.09x-1.78x** serving, **1.36x-1.44x** training (all 14/14 parameter grads verified; **1.42x** geomean).
      - [9-module pipeline](../../bench/ml/recsys/results_h100_recsys_fullstack_v2.json): **1.07x-1.56x** serving, **1.05x-1.29x** training (true `BSHD <-> BHSD` HSTU permutes, BF16 TensorCore HSTU in PyTorch, all 17/17 parameter grads + pure out-of-place AdamW verified over aligned `t=0 -> t=40` steps; **1.25x** geomean).
      - [Oblivious GBDT](../../bench/ml/recsys/results_h100_gbdt_oblivious.json): **4.40x-26.45x** training (eager plan, aligned `preds = -1.5` window, `feats_exact=true`, `bins_exact=true`), **0.73x** (`N=100k`, PyTorch unchunked `torch.compile+CG` wins on H100) and **1.31x** (`N=1M`) 100-tree inference on non-constant metadata (`scores_max_abs = 1e-6`; **6.81x** geomean, `6/7` wins).
    - A100-80GB (`sm_80`, 79 GiB usable / 80 GB nominal; separate from the historical A100-40GB / PyTorch `2.8.0+cu128` results above): **2.63x** faster overall geometric mean (`17/17` wins; `10` RecSys cells **10/10** wins, **1.32x** geomean): [6-kernel](../../bench/ml/recsys/results_a100_80gb_recsys_fullstack.json) **1.37x** (`5/5`), [9-module](../../bench/ml/recsys/results_a100_80gb_recsys_fullstack_v2.json) **1.27x** (`5/5`; clock-locked at `1410 MHz` on both sides, `B=32` train **1.11x** with `CG_PATCH=0` and in-place AdamW), [GBDT](../../bench/ml/recsys/results_a100_80gb_gbdt_oblivious.json) **7.06x** (`7/7`).
    - Cross-reference to unified Batch-2B `bench/ml/results/` pipelines: this standalone `bench/ml/recsys/` suite remains the canonical reference for full 14/14 and 17/17 parameter differentiation and true `BSHD <-> BHSD` HSTU permutes (H100 target `sm_90a`, not re-measured in the A100 fused-kernel update), whereas the separate unified 15-cell P1-B Batch-2B certification ([design](../designs/ml/alien-p1b-b2b-pure-aln-design.md), [benchmarks](../benchmarks.md)) is the current certified replacement for the 7 legacy `bench/ml/results/results_{a100,h100}_recsys_{e2e,fullstack,fullstack_v2}*.json` scorecards. Both suites share the same kernel modules; key methodological differences are fused `LT_GEMM_ACC` vs `LT_GEMM` + separate add, default attention with boolean mask vs `aten._scaled_dot_product_efficient_attention` with prebuilt mask on the 6-kernel cells, host clock over 3 paired rounds vs CUDA events over 6 alternating rounds, plus full parameter differentiation, true HSTU permutes, and in-place AdamW on A100 here (retained out-of-place on H100) vs matched partial backward subset, synthetic BHLD-reinterpreted HSTU, and in-place AdamW on both sides there (H100 `8/15 WIN` `1.1220x`, A100-80GB `14/15 WIN, 1 TIE, 0 ACTIVE_WIP` `1.1926x`; e.g., A100 `fullstack_serve_b16` `1.410x` WIN here vs `1.147x` WIN there, H100 `fullstack_serve_b16` `1.091x` WIN here vs `0.850x` there, H100 `fullstack_v2_serve_b16` `1.067x` WIN here vs `0.960x` there, A100 `fullstack_v2_train_b32` `1.112x` WIN here vs `1.077x` WIN there).
  - **Absolute H100 latency:**
    - 6-kernel: **55.5-147.4 us** serving (`B=16-256`), **619.6-901.4 us** training (`B=128-256`).
    - 9-module: **92.9-256.0 us** serving (`B=16-128`), **770.8-994.7 us** training (`B=32-64`).
    - GBDT: **0.92-27.80 ms** per tree (`100k-5M` rows), **78.6-377.0 us** inference (`100k-1M` rows).
  - **Reproducibility & gates:**
    - Driven end-to-end by [`bench/ml/recsys/bench_p1b_abba_cert.py`](../../bench/ml/recsys/bench_p1b_abba_cert.py) (3 paired interleaved rounds `A1-B1-B2-A2-A3-B3`, `CG_PATCH=0`, bit-reproducible binaries pinned byte-for-byte across both GPUs, requires `>= 2` unthrottled CPU cores for lock-free IPC, `active_handles = 0`).
    - Dual CUDA 12.8 & 13.0 `ptxas -O3 -v` 172/172 pass on `cert_m45` + 24/24 across all 6 benchmark helper kernels (0 warnings, 0 stack, 0 spills); Gate M `--smoke 1 --no-cgraph 1`, `CG_PATCH=0`: A100 16/16 4-tool 0/0/0/0 across `cert_m45` and all three smoke drivers; H100 `cert_m45` + `bench_gbdt` 4-tool 0/0/0/0, `bench_fs1`/`bench_fs2` `memcheck=0, racecheck=0` (H100 `synccheck` fails inside `libcublasLt.so.12`, H100 `initcheck` reports unresolved `alien_rc_cross_fwd_none_bf16+0x550` reads downstream of `LT_GEMM_ACC`; 4/4 fail-closed traps on both GPUs).
- **Provisional dual-GPU tabular, leaf-wise GBDT and multi-task GBDT ([all cells, evidence and limits](../benchmarks.md#55-multi-gpu-70b-live-serving-rl-speculative-decoding-sparse-moe-ep4ep8--multimodal-scorecards), [design](../designs/ml/alien-p1b-tabular-gbdt-sm90a-design.md)):**
  - These three suites are separate from the full-stack and oblivious GBDT result above. Do not combine their means.
  - **At a Glance (geometric mean vs the fastest of three PyTorch arms per cell, `7` cells per suite):**
    - [Tabular `PLE` / `NODE`](../../bench/ml/results/h100/results_h100_tabular.json):
      - H100: **1.55x** faster (**1.25x-1.95x** per cell)
      - A100: **2.53x** faster (**1.09x-9.49x** per cell)
    - [Leaf-wise GBDT](../../bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json):
      - H100: **34.66x** faster (**3.83x-200.44x** per cell)
      - A100: **27.16x** faster (**1.91x-134.28x** per cell)
    - [Multi-task GBDT](../../bench/ml/results/h100/results_h100_gbdt_multitask.json):
      - H100: **12.08x** faster (**7.12x-20.40x** per cell)
      - A100: **10.67x** faster (**6.16x-16.48x** per cell)
  - **Absolute latency (H100):**
    - Tabular: **46.6-501.6 us** per step vs `58.0-915.7 us`.
    - Leaf-wise: **2.08-40.97 ms** per tree vs `31.94-8,212.14 ms` (`100k-5M` rows).
    - Leaf-wise, `100` trees: **153.5-792.4 us** inference vs `735.9-3,032.0 us` (`100k-1M` rows).
    - Multi-task: **2.56-37.07 ms** per tree vs `24.82-635.76 ms` (`100k-1M` rows, `4-8` tasks).
    - Multi-task, `100` trees: **118.5-942.9 us** inference vs `924.4-6,711.6 us` (`100k-1M` rows, `8` tasks).
  - **Limits:**
    - The recorded comparator is PyTorch `2.17.0a0`, with no verified matching public wheel. Here all three PyTorch arms are checked in: [tabular](../../bench/ml/recsys/bench_a100_tabular_pt.py), [leaf-wise](../../bench/ml/recsys/bench_a100_gbdt_hist_leafwise_pt.py) and [multi-task](../../bench/ml/recsys/bench_a100_gbdt_multitask_pt.py).
    - GBDT checks the first tree's root split and samples four outputs against an untimed eager PyTorch reference (task `0` only for multi-task). This does not check the separately timed compiled arm.
    - The tabular harness has no output parity check.
    - The GBDT baselines are hand-written PyTorch, not XGBoost, LightGBM or CatBoost.
    - The A100 has `79 GiB`. Do not mix these ratios with the A100-40GB / PyTorch `2.8.0+cu128` results above.
- **Hardware Certification Scope:**
  - Unless marked provisional or H100, the single-GPU and 4-GPU live parity, sanitizer (`memcheck`, `synccheck`, `racecheck` `0/0/0`), and benchmark numbers above were measured on NVIDIA A100 (`sm_80`).
  - The H100 full-stack and oblivious GBDT suites above ran live on Hopper `sm_90a`. The dual-architecture check is [`m45_p1b_recsys_gbdt_sm90a_cert_test.aln`](../../tests/ml/recsys/cuda_layers/m45_p1b_recsys_gbdt_sm90a_cert_test.aln).
  - The tabular, leaf-wise and multi-task suites ran live on both GPUs. Their dual-architecture check is [`m46_p1b_tabular_gbdt_sm90a_cert_test.aln`](../../tests/ml/recsys/cuda_layers/m46_p1b_tabular_gbdt_sm90a_cert_test.aln).
  - The separate 43-cell dual-arch RecSys suite ([H100 JSON](../../bench/ml/results/results_h100_recsys.json), [A100 JSON](../../bench/ml/results/results_a100_recsys_pure_aln.json), [design](../designs/ml/alien-p1b-b2e-recsys43-pure-aln-design.md)) is certified against official PyTorch `2.11.0+cu128` across all compiled/CUDAGraph arms including sparse-row DLRM train and `torch._grouped_mm` (`35/43 WIN, 7 TIE, 1 ACTIVE_WIP`, `1.1855x` published / `1.1957x` best-round on H100 `sm_90a`, within-capture min unpaired WIN margin `0.9965x` on `dlrm_b32_infer_int8`; `38/43 WIN, 5 TIE, 0 ACTIVE_WIP`, `1.2947x` published / `1.2998x` best-round on A100-80GB `sm_80`, within-capture min unpaired WIN `1.0200x`; `43/43` full-tensor + timed-arm parity PASS, Gate S `58/58`, Gate M `bench_m45_san_inproc` `4/4 0/0/0/0` on both GPUs plus ungraphed 33-cell `memcheck`/`initcheck`/`synccheck` `0/0/0` on A100 [`racecheck` 480s timeout] and `memcheck` `0` on H100 [`initcheck` 180s timeout, `racecheck` not run, `synccheck` aborted early in DLRM infer with 16,096 errors; kept log shows the last 2 of 100 printed errors, both in `libcublasLt.so.12`, others not recorded]).
  - Other Hopper (`sm_90a`, e.g. [`cuda_recsys_sm90a_pipe.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_sm90a_pipe.aln), `cuda_hstu_sm90a.aln`) and Blackwell (`sm_100`) PTX emitters are statically verified via `ptxas -v` (`0` stack / `0` spill / `0` warnings) and semantic PTX interpreters.

---

---

## Architecture at a Glance

- **Pure model & plan authoring (`--caps none`):** Ranking architectures, feature transforms, sparse embedding tables, loss functions, and static execution plans are pure immutable Alien modules under [`lib/ml/`](../../lib/ml/).
- **Direct zero-spill PTX kernels:** Fused RecSys, HSTU, Cross/Bilinear-FM, MMoE/PLE, sparse TBE, tabular, and GPU GBDT kernels compile directly from Alien to NVIDIA PTX (`sm_80`, `sm_86`, `sm_89`, `sm_90`, `sm_100`) with zero stack frame, zero register spills, upper-bound `setp.gt.u32` trap guards before byte-span arithmetic, and scalar alignment fallbacks.
- **Minimal C11 runtime daemon:** [`ext/ml/alien_ml_rt.c`](../../ext/ml/alien_ml_rt.c) loads `libcuda.so.1`, `libcublas.so.*`, and `libnccl.so.2` via `dlopen` at runtime, executes precompiled CUDA Graphs (`PLAN_RUN`), and speaks POSIX shared-memory SPSC rings (`~0.9-1.7 us/rpc`) or `AF_UNIX` to the serving frontend.
- **Decomposed ACR serving binary:** [`examples/ml/serve_recsys.aln`](../../examples/ml/serve_recsys.aln) (`565` LOC entrypoint) delegates CLI parsing to [`lib/ml/recsys_serve_mods/recsys_serve_cli.aln`](../../lib/ml/recsys_serve_mods/recsys_serve_cli.aln) and HTTP/1.1 framing, routing, batching, and atomic hot reload to [`lib/ml/recsys_serve_mods/recsys_serve_http.aln`](../../lib/ml/recsys_serve_mods/recsys_serve_http.aln).

---

## 60-Second Quickstart

Build the compiler and runtime once (`make build/alien ext/ml/build/alien-ml-rt`), then run any end-to-end RecSys workflow:

```bash
# 1. Train a pure-Alien DLRM CTR model
./build/alien -O1 --lib-dir lib --run main --file examples/ml/train_dlrm.aln

# 2. Run the multi-task PLE + DCN-V2 tabular/RecSys pipeline
./build/alien -O1 --lib-dir lib --run main --file examples/ml/recsys_multitask_pipeline.aln

# 3. Build the standalone ACR serving binary and RFC 9112 HTTP/1.1 load generator
./build/alien --acr -O2 --lib-dir lib --file examples/ml/serve_recsys.aln --out-elf /tmp/serve_recsys
./build/alien --acr -O2 --lib-dir lib --file examples/ml/loadgen_recsys.aln --out-elf /tmp/loadgen_recsys

# 4. Run the four-stage A100 suite on synthetic datasets
./build/alien -O1 --lib-dir lib --file bench/ml/bench_recsys_realworld_e2e.aln --out-elf /tmp/bench_rw_e2e
/tmp/bench_rw_e2e --backend cuda --out-json /tmp/recsys_e2e.json
```

---

## Model Zoo & Pure RecSys Layers

- **DLRM & DLRM-V2 CTR ranking:**
  - Pure reference & trainers: [`lib/ml/recsys.aln`](../../lib/ml/recsys.aln), [`lib/ml/recsys_core_mods/recsys_layers.aln`](../../lib/ml/recsys_core_mods/recsys_layers.aln), [`lib/ml/recsys_core_mods/recsys_trainer.aln`](../../lib/ml/recsys_core_mods/recsys_trainer.aln), [`lib/ml/init.aln`](../../lib/ml/init.aln).
  - Fused GPU kernels: [`lib/ml/cuda_rank_mods/cuda_dlrm_fused.aln`](../../lib/ml/cuda_rank_mods/cuda_dlrm_fused.aln), [`lib/ml/cuda_recsys_mods/cuda_fuse_recsys.aln`](../../lib/ml/cuda_recsys_mods/cuda_fuse_recsys.aln), [`lib/ml/cuda_recsys_mods/cuda_recsys_v2.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_v2.aln).
- **Low-Rank DCN-V2 Cross & TensorCore Bilinear-FM:**
  - Low-rank cross networks (`L=1..4`, optional SiLU, fused `LT_GEMM_ACC` backward accumulation, 4 KB SMEM vectorized `rc_colsum_s2`, 216-split backward planner): [`lib/ml/cuda_recsys_mods/cuda_recsys_cross.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_cross.aln), [`lib/ml/cuda_rank_mods/cuda_dcn_tc_gemm.aln`](../../lib/ml/cuda_rank_mods/cuda_dcn_tc_gemm.aln), [`lib/ml/cuda_rank_mods/cuda_dcn_tc_dw.aln`](../../lib/ml/cuda_rank_mods/cuda_dcn_tc_dw.aln), [`lib/ml/cuda_rank_mods/cuda_dcn_quant.aln`](../../lib/ml/cuda_rank_mods/cuda_dcn_quant.aln).
  - TensorCore `mma.sync` Bilinear-FM (`BM=64, BN=64, BK=64` 2-stage `cp.async.cg.L2::256B` into 32 KiB XOR-swizzled SMEM): [`lib/ml/cuda_ops_mods/cuda_bfm_tc.aln`](../../lib/ml/cuda_ops_mods/cuda_bfm_tc.aln).
- **Multi-Task MMoE, PLE & SENet:**
  - Pure CPU & model definitions: [`lib/ml/recsys_core_mods/recsys_models.aln`](../../lib/ml/recsys_core_mods/recsys_models.aln), [`lib/ml/recsys_core_mods/ple_cpu.aln`](../../lib/ml/recsys_core_mods/ple_cpu.aln).
  - Fused GPU gate/combine, packed multi-level PLE (`L=1..4`), and single-pass tower backward: [`lib/ml/cuda_recsys_mods/cuda_recsys_mmoe.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_mmoe.aln), [`lib/ml/cuda_rank_mods/cuda_mmoe_fused.aln`](../../lib/ml/cuda_rank_mods/cuda_mmoe_fused.aln), [`lib/ml/cuda_rank_mods/cuda_mmoe_ple_fused.aln`](../../lib/ml/cuda_rank_mods/cuda_mmoe_ple_fused.aln), [`lib/ml/cuda_rank_mods/cuda_mmoe_tower_fused.aln`](../../lib/ml/cuda_rank_mods/cuda_mmoe_tower_fused.aln), [`lib/ml/cuda_rank_mods/cuda_ple_multilevel.aln`](../../lib/ml/cuda_rank_mods/cuda_ple_multilevel.aln).
- **Jagged Sequential Ranking (HSTU):**
  - Pure jagged Flash-HSTU reference & GPU kernels: [`lib/ml/recsys_core_mods/flash_hstu.aln`](../../lib/ml/recsys_core_mods/flash_hstu.aln),
    [`lib/ml/cuda_recsys_mods/cuda_recsys_hstu.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_hstu.aln),
    [`lib/ml/cuda_recsys_mods/cuda_jagged_hstu_attn.aln`](../../lib/ml/cuda_recsys_mods/cuda_jagged_hstu_attn.aln),
    [`lib/ml/cuda_recsys_mods/cuda_jagged_hstu_gate.aln`](../../lib/ml/cuda_recsys_mods/cuda_jagged_hstu_gate.aln),
    [`lib/ml/cuda_recsys_mods/cuda_hstu_small_fused.aln`](../../lib/ml/cuda_recsys_mods/cuda_hstu_small_fused.aln),
    [`lib/ml/cuda_recsys_mods/cuda_hstu_prefix_cache.aln`](../../lib/ml/cuda_recsys_mods/cuda_hstu_prefix_cache.aln),
    [`lib/ml/cuda_recsys_mods/cuda_hstu_sm90a.aln`](../../lib/ml/cuda_recsys_mods/cuda_hstu_sm90a.aln).
- **Two-Tower Retrieval, Ranking Losses & Optimizers:**
  - CPU ANN retrieval (`flat`, `ivf_flat`, `ivf_pq`, `hnsw`): [`lib/ml/train_mods/ann.aln`](../../lib/ml/train_mods/ann.aln), [`lib/ml/train_mods/ann_rt.aln`](../../lib/ml/train_mods/ann_rt.aln), [CPU ANN Guide](../designs/ml/ml-ann.md).
  - Fused multi-task BCE/Focal, InfoNCE/Log-Q, chunked CE/sampled-softmax, ListNet/LambdaRank,
    LayerNorm/RMSNorm, and multi-tensor AdamW:
    [`lib/ml/cuda_recsys_mods/cuda_recsys_loss.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_loss.aln),
    [`lib/ml/cuda_recsys_mods/cuda_retrieval_infonce.aln`](../../lib/ml/cuda_recsys_mods/cuda_retrieval_infonce.aln),
    [`lib/ml/cuda_attn_mods/cuda_fused_ce_retrieval.aln`](../../lib/ml/cuda_attn_mods/cuda_fused_ce_retrieval.aln),
    [`lib/ml/cuda_recsys_mods/cuda_listwise_rank_loss.aln`](../../lib/ml/cuda_recsys_mods/cuda_listwise_rank_loss.aln),
    [`lib/ml/cuda_recsys_mods/cuda_recsys_fused_ln.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_fused_ln.aln),
    [`lib/ml/cuda_recsys_mods/cuda_recsys_adamw_fused.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_adamw_fused.aln).
- **Tabular Feature Embeddings & GPU GBDT:**
  - Piecewise-Linear Quantile Embeddings (`PLE`), Flash-NODE, and oblivious, leaf-wise, and multi-task
    vector-leaf GPU GBDT: [`lib/ml/recsys_core_mods/tabular_layers.aln`](../../lib/ml/recsys_core_mods/tabular_layers.aln),
    [`lib/ml/cuda_rank_mods/cuda_ple.aln`](../../lib/ml/cuda_rank_mods/cuda_ple.aln),
    [`lib/ml/cuda_recsys_mods/cuda_node_flash.aln`](../../lib/ml/cuda_recsys_mods/cuda_node_flash.aln),
    [`lib/ml/cuda_rank_mods/cuda_gbdt_oblivious.aln`](../../lib/ml/cuda_rank_mods/cuda_gbdt_oblivious.aln),
    [`lib/ml/cuda_rank_mods/cuda_gbdt_hist_leafwise.aln`](../../lib/ml/cuda_rank_mods/cuda_gbdt_hist_leafwise.aln),
    [`lib/ml/cuda_rank_mods/cuda_gbdt_multitask.aln`](../../lib/ml/cuda_rank_mods/cuda_gbdt_multitask.aln).

---

## Training, Checkpointing, Sparse Embeddings & 4-GPU Sharding

- **Table-Batched Embeddings (TBE) & Sparse Updates:**
  - Deterministic forward and backward with fused rowwise Adagrad (`SET_DETERMINISTIC`): [`lib/ml/recsys_core_mods/tbe.aln`](../../lib/ml/recsys_core_mods/tbe.aln), [`lib/ml/recsys_core_mods/tbe_rt.aln`](../../lib/ml/recsys_core_mods/tbe_rt.aln), [`lib/ml/cuda_recsys_mods/cuda_recsys_sparse_emb.aln`](../../lib/ml/cuda_recsys_mods/cuda_recsys_sparse_emb.aln).
  - Hybrid CPU+GPU hot-cache TBE and dynamic open-addressed embedding tables: [`lib/ml/recsys_core_mods/hybrid_tbe.aln`](../../lib/ml/recsys_core_mods/hybrid_tbe.aln), [`lib/ml/recsys_core_mods/dyn_emb.aln`](../../lib/ml/recsys_core_mods/dyn_emb.aln), [`lib/ml/recsys_core_mods/recsys_emb_cache.aln`](../../lib/ml/recsys_core_mods/recsys_emb_cache.aln).
- **Exact Mid-Epoch Checkpointing & Dataloading:**
  - Bounded streaming dataloader with pure configuration validation: [`lib/ml/recsys_serve_mods/recsys_dataloader.aln`](../../lib/ml/recsys_serve_mods/recsys_dataloader.aln), [`lib/ml/recsys_core_mods/recsys_metrics.aln`](../../lib/ml/recsys_core_mods/recsys_metrics.aln).
  - Bit-exact mid-epoch save/resume verified in [`bench_recsys_realworld_e2e.aln`](../../bench/ml/bench_recsys_realworld_e2e.aln) (`loss_diff = 0.0`, `max_param_diff = 0.0`).
- **4-GPU Sharded Embeddings & NCCL Overlap:**
  - Model-parallel table sharding via NCCL `AllToAllV` paired with data-parallel dense `AllReduce` and compute/communication overlap: [`lib/ml/recsys_core_mods/recsys_sharded_4gpu.aln`](../../lib/ml/recsys_core_mods/recsys_sharded_4gpu.aln), [`lib/ml/recsys_core_mods/recsys_sharded_hstu_4gpu.aln`](../../lib/ml/recsys_core_mods/recsys_sharded_hstu_4gpu.aln), [`lib/ml/recsys_core_mods/recsys_sharded_overlap.aln`](../../lib/ml/recsys_core_mods/recsys_sharded_overlap.aln).

---

## Production Serving, Atomic Hot Reload & Quantization

- **Serving Binary & Endpoints (`examples/ml/serve_recsys.aln`):**
  - `GET /healthz`, `GET /readyz`, `GET /metrics`: liveness, versioned readiness (`active_handles`, `active_blobs`), and p50/p95/p99 latency telemetry.
  - `POST /v1/predict`: coalesced micro-batching over JSON or compact binary wire format ([`lib/ml/recsys_serve_mods/recsys_serve_codec.aln`](../../lib/ml/recsys_serve_mods/recsys_serve_codec.aln)) with per-item error isolation (malformed/non-finite items return HTTP `400` without poisoning healthy siblings).
  - `POST /v1/recommend`: end-to-end two-stage retrieval (`mmap` HNSW + bitmap filter + `featprep`) and ranking ([`lib/ml/recsys_serve_mods/recsys_serve_recommend.aln`](../../lib/ml/recsys_serve_mods/recsys_serve_recommend.aln)).
  - `POST /v1/reload`: atomic zero-downtime model bundle swap (`v1 -> v2`) with SHA-256 manifest verification, staged validation, timeout fencing (`504`), and zero handle leaks on rollback (`422`).
  - `POST /v1/shutdown`: bounded graceful teardown verifying zero residual handles/blobs.
- **Multi-Worker Pool & Fault Tolerance ([`lib/ml/recsys_serve_mods/recsys_serve_pool.aln`](../../lib/ml/recsys_serve_mods/recsys_serve_pool.aln)):**
  - Multi-worker daemon pool over POSIX SHM SPSC rings (`~0.9-1.7 us/rpc`) or `AF_UNIX`, automatic crashed-worker restart, fail-closed stalled-daemon detection (`503`), and queue backpressure (`429`).
- **Calibrated Quantized Serving ([`lib/ml/recsys_serve_mods/recsys_quant_serve.aln`](../../lib/ml/recsys_serve_mods/recsys_quant_serve.aln), [`lib/ml/cuda_rank_mods/cuda_tbe_quant.aln`](../../lib/ml/cuda_rank_mods/cuda_tbe_quant.aln)):**
  - Precompiled `PLAN_RUN` graphs for `--quant bf16`, `--quant int8` (`2.83x` embedding compression, `4.5e-5` AUC delta), and `--quant int4` (`3.78x` embedding compression, `8.1e-6` AUC delta).
- **Standalone Load Generator ([`examples/ml/loadgen_recsys.aln`](../../examples/ml/loadgen_recsys.aln)):**
  - Closed-loop and open-loop JSON/binary load generator built on a bounded RFC 9112 HTTP/1.1 keep-alive client (no TLS stack pulled into local serving benchmarks).

---

## Formal Verification, Adversarial Security & Binary Footprint

- **Lean 4.36.0 Machine-Checked RecSys Proofs (`0 sorry`, `0 axiom`):**
  - [`bench/verify/ml/RecSysProofs.lean`](../../bench/verify/ml/RecSysProofs.lean) (`134` public theorems across Sections 1-6, pure `Init`, `lean -DwarningAsError=true` exit `0`, wired into [`Makefile`](../../Makefile) `verify-ml` and [`tests/ml/core/m13_lean_ml_proofs_test.aln`](../../tests/ml/core/m13_lean_ml_proofs_test.aln)):
    - TBE & Jagged-HSTU CSR offset-table monotonicity, zero-OOB segment bounds, telescoping sum, and serving-pool bucket routing & exact unpadding (`14` theorems).
    - PTX 64-bit byte-span overflow (grid/host bounded) and pointer-disjointness trap guards (`cuda_dcn_tc_dw`, `cuda_mmoe_tower_fused`, `cuda_recsys_cross` 2-bit `accum_dx0` & 4 KB SMEM `colsum_s2` bank-distinct indexing) (`16` theorems).
    - Abstract 4-GPU `AllToAllV` exclusive-prefix partition conservation, disjointness, and unique rank ownership (`12` theorems).
    - Pure two-phase hot-reload FSM (`ReloadTxn` / `PoolState`), step-by-step multi-worker commit-barrier dispatch fencing and single-retirement old-handle tracking across ack and worker exclusion (`CommitBarrierState`), inflight worker drain & version convergence, and abstract LRU bucket-pool eviction with explicit retired-victim tracking (`TrackedPoolState`) (`41` theorems).
    - Ideal exact-arithmetic bounds for round-to-even (`rt_rne_i32`) `q8_0`/`q4_g32` symmetric and affine unsigned TBE quantization, zero-scale fail-closed safety, INT4 nibble pack/unpack bijectivity, plus conditional rounded-arithmetic affine TBE bounds under parameterized rounding budgets and a concrete f32 INT4 slack witness (`25` theorems).
    - Fisher-Yates epoch shuffle permutation soundness, raw-permutation and live `floor(N/B)` dropped-tail (`emittedEpoch` / `droppedTail`) checkpoint resume conservation, and abstract multi-shard stride-partition invariants (`26` theorems).
  - [`lib/ml/gpu_mods/verify_tbe_hstu.aln`](../../lib/ml/gpu_mods/verify_tbe_hstu.aln) (`19` compiler-extracted theorems) covering TBE sharding adjacency, INT8/INT4 quantization bounds, and jagged Flash-HSTU tile invariants.
  - Across Alien-ML, the `19` checked-in `bench/verify/ml/*.lean` files contain **`1,030` public theorems** with `0 sorry` (`86` private helper lemmas excluded). See the [full proof corpus](../internals/ml-internals.md#lean-4-0-sorry-proof-corpus-1239-public-theorems) for the total that adds compiler-extracted contracts.
- **Adversarial Codec, Bundle & Dataloader Hardening ([`tests/ml/recsys/m32_recsys_security_fuzz_test.aln`](../../tests/ml/recsys/m32_recsys_security_fuzz_test.aln), `254` checks):**
  - Aligned binary scanner/decoder `table_sizes` validation, multi-task MMoE response preservation (`batch_size >= 1`), explicit NaN rejection in probability checks, `4 MiB` manifest cap, strict 64-char hex SHA-256 verification, path-traversal/control-char/duplicate rejection in shard & table names, and `2^28` per-table / `2^31` total embedding bounds.
- **Stripped Binary Footprint & Symbol Ratchet ([`tests/ml/recsys/m32_recsys_binary_size_test.aln`](../../tests/ml/recsys/m32_recsys_binary_size_test.aln)):**
  - [`examples/ml/train_dlrm.aln`](../../examples/ml/train_dlrm.aln): **2.05 MB** stripped raw
    (**717 KB** gzip; `~3.3x` smaller than prior `6.45 MiB`), `0` banned symbols. It evaluates with
    `ml.recsys/dlrm-eval` and saves with `ml.ckpt/safetensors-save-with`, because a single `ml.ops/ml-eval-pure` or
    `safetensors-save` call links every attention, normalization and audio kernel (about `442 KB`).
  - [`examples/ml/recsys_multitask_pipeline.aln`](../../examples/ml/recsys_multitask_pipeline.aln): **962 KB** stripped raw (**328 KB** gzip; `~3.7x` smaller), `0` banned symbols.
  - `examples/ml/loadgen_recsys.aln` (`--acr`): **1.22 MB** stripped raw (**428 KB** gzip; `~4.9x` smaller), `0` banned symbols, plus 6 live loopback HTTP/1.1 tests (`ok`, `chunked`, `eof`, `stale-retry`, `garbage` under `ulimit -n 96`, and `mixed` alternating garbage/EOF for `300` requests under `ulimit -n 64` -> `150` ok / `150` err, `0` FD leaks).

---

---

## Verification Suite

```bash
# Lean 4 ML & serve-scale proof corpus (21 files / 1,086 public theorems, 0 sorry)
./build/alien-run --lib-dir lib tests/ml/core/m13_lean_ml_proofs_test.aln --require-lean

# Adversarial codec, bundle & dataloader security fuzzing (118 checks)
./build/alien -O2 --lib-dir lib --run main --file tests/ml/recsys/m32_recsys_security_fuzz_test.aln

# Stripped binary size, gzip, banned-symbol & RFC 9112 loopback HTTP/1.1 ratchet
./build/alien --lib-dir lib --run main --file tests/ml/recsys/m32_recsys_binary_size_test.aln

# Serving E2E (17 gates) & v2.5 multi-worker pool / quantization / 2-stage recommend (16 gates)
./build/alien --lib-dir lib --run main --file tests/ml/recsys/m10_serve_recsys_e2e_test.aln
./build/alien --lib-dir lib --lib-dir tests/ml/llm --run main --file tests/ml/llm/serving/m11_serve_v2_test.aln

# Live CUDA GPU RecSys parity, CUDA Graph replay & 719 trap guards
ALIEN_ML_CUDA_LIVE=1 ./build/alien --lib-dir lib --lib-dir tests/ml/recsys --run main --file tests/ml/recsys/cuda_layers/m30_cuda_bfm_tc_test.aln
ALIEN_ML_CUDA_LIVE=1 ./build/alien --lib-dir lib --lib-dir tests/ml/recsys --run main --file tests/ml/recsys/cuda_layers/m24_cuda_recsys_cross_test.aln
./build/alien -O1 --lib-dir lib --run main --file tests/ml/recsys/m32_recsys_realworld_e2e_test.aln
```
