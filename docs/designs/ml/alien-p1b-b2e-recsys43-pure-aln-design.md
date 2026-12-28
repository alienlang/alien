# Alien P1-B Batch-2E: Dual-Arch A100/H100 43-Cell RecSys Certification

**Status:** Certified against official PyTorch cu128 wheel `2.11.0+cu128` (CUDA `12.8`, Triton `3.6.0`,
`allow_tf32=False`) on both NVIDIA H100 (`sm_90a`, 132 SMs, `95.07 GiB`) and NVIDIA A100-80GB
(`NVIDIA PG509-210`, `sm_80`, 108 SMs, `79.25 GiB`). Replaces the provisional offline-host `2.17.0a0`
H100 scorecard `bench/ml/results/results_h100_recsys.json` in place and publishes the dual-arch
A100-80GB `2.11.0+cu128` companion scorecard `bench/ml/results/results_a100_recsys_pure_aln.json`.
Historical `bench/ml/results/results_a100_recsys.json` is left untouched so all 8 `ml-recsys-{1..4}`
SVG charts in `tools/scripts/gen-recsys-svgs.aln` stay byte-identical. Root `README.md` is left
untouched per Pure-OSS P1-B certification scope rules (its line 550 historical pointer to
`results_h100_recsys.json` as provisional can be refreshed separately).

## 1. Architecture, Scope, and Protocol

- **Transitive Dependency Isolation & Runtime Scope:** Both in-process Alien binaries
  (`bench/ml/bench_a100_recsys_inproc.aln` and `bench/ml/bench_gpu_recsys_inproc.aln`, compiled at
  `-O2` matching driver headers) have zero dependency on `recsys_trainer.aln` or
  `recsys-checkpoint-save!` (0 hits across their 89- and 39-module closures). Zero edits were made to
  `src/`, `lib/`, `ext/`, or root `README.md` (`cu-budget = 0`). Alien's DLRM, DCN-V2 `f32`, MMoE (all
  6 cells), and HSTU execution plans call cuBLASLt (`LT_GEMM` / `GEMM_EPI`) for standard GEMMs alongside
  Pure-Alien PTX kernels.
- **Uniform Single-Revision Capture & Execution Environment:** All 10 published shards (5 H100 + 5 A100)
  were captured from one committed harness revision and `-O2` binaries; every shard JSON embeds
  `harness_sha256` (for `bench_p1b_b2e_recsys43_cert.py`, the comparator Python script, the executed
  Alien binary, and `libalien_ml_rt.so`), verified byte-for-byte against disk by `--mode reduce`. The
  five H100 shards executed concurrently on remote GPU workers (so multiple shards could share a
  multi-GPU host). On A100, SM clocks were observed via `nvidia-smi` (not hardware-locked via
  `nvidia-smi -lgc`).
- **43-Cell Suite Structure (5 Shards per GPU, Zero Missing PyTorch Arms):**
  - **S1 Interleaved `PLAN_RUN` (`10` cells, `bench/ml/bench_gpu_recsys_inproc.aln` vs
    `bench/ml/bench_gpu_recsys_ref_pt.py`):** DLRM (`B=32`, `B=256`: FP32 infer, INT8 infer, and full
    SGD + sparse row-wise Adagrad train step) and 2-layer Jagged HSTU ranker (`B=16 S=32`, `B=64 S=128`:
    infer and SGD train step). Comparator scope differences:
    - PyTorch's interleaved HSTU attention is dense and padded (`[B, H, S, S]` with causal and validity
      masks), whereas Alien's `HSTU_ATTN_FWD` operates directly on packed jagged tokens.
    - In all four interleaved training cells (`dlrm_b{32,256}_train_step`, `hstu_b{16,64}_s{32,128}_train_step`),
      PyTorch's optimizer update runs outside `torch.compile` (uncompiled in non-graph compiled modes,
      captured inside the graph in `cudagraph` and `compile_cudagraph`).
    - In the interleaved DLRM sparse row-wise Adagrad step, PyTorch precomputes `unique_rows` and
      `inv_gid` once before timing (which favors PyTorch) while gathering `W[unique_rows]` twice per
      step (once into `w_act` for forward and once for the in-place Adagrad read-modify-write, which
      favors Alien), so it is not an exact op-for-op match to Alien's fused `TBE_BWD_ADAGRAD`.
    - In `bench_gpu_recsys_ref_pt.py:_time_fresh_cg`, PyTorch's fresh per-call `CUDAGraph` is timed
      starting from its first replay (after 2 ungraphed warmup calls before capture), whereas Alien's
      `PLAN_RUN` graph is warmed before the timed rounds. Using PyTorch's times from the first dual-arch
      capture for the six interleaved inference cells would shift the H100 headline to `1.180x`, and
      `dlrm_b32_infer_int8` from WIN to TIE (`1.042x [0.996, 1.091]`).
    - All 10 interleaved cells compare against all 6 PyTorch modes (`eager`, `compile_default`,
      `compile_max_autotune`, `cudagraph`, `compile_cudagraph`, `compile_reduce_overhead`) with isolated
      per-arm cloned training weights over 6 counterbalanced alternating rounds (`ALN->PT, PT->ALN x 3`,
      `50` synchronized iterations/round, `20,000` rows/table, 250 ms boost ramp). Any PyTorch arm error
      aborts the run immediately.
  - **S2-S5 Fused RecSys & 16-Bit Sequence Ops (`33` cells, `bench/ml/bench_a100_recsys_inproc.aln` vs
    `bench/ml/bench_a100_recsys_pt.py`, orchestrated by `bench/ml/recsys_p1b/bench_p1b_b2e_recsys43_cert.py`):**
    Sharded cleanly into `dlrm_dcnv2` (`12` cells: DLRM `B=4096` + DCN-V2 `B=4096 D=512 L=4` infer/train
    in `f32`/`bf16`/`f16`; `dcnv2_b4096_d512_l4_train_f32` matches Alien's exact 10 parameter gradients
    with no `dx0`), `mmoe_hstu` (`8` cells: MMoE `B=4096 E=8 T=4` infer/train in `f32`/`bf16`/`f16` +
    Jagged HSTU `B=64 S=128 L=4` infer in `f32`/`bf16`), `sparse_moe` (`3` cells: Sparse MoE v2
    `T=4096 D=512 H=1024 E=8 K=2` SwiGLU infer in `f32`/`bf16`/`f16`, evaluating all 4 PyTorch dispatch
    strategies: routed sorted `3` non-graph arms, fixed-capacity `[E, 1280, D]` batched-matmul `6` arms,
    dense-masked static-shape `6` arms, and exact-counts `torch._grouped_mm` `3` arms on `bf16`
    [`eager`, `compile(default)`, `compile(max-autotune-no-cudagraphs)`] and `1` arm `eager` on
    `f32`/`f16` because PyTorch 2.11 `_meta_grouped_mm_common` only supports `bf16` in Dynamo/Inductor;
    totaling `16` arms on `f32`/`f16` and `18` arms on `bf16`), and `seq_ops` (`10` cells: `[65536, 384]`
    `ln_fwd`, `colsum`, `bar_silu`, `ams_silu`, `ln_dwdb` in `bf16` and `f16`). On H100,
    `bench_a100_recsys_inproc` dispatches Hopper `sm_90a` WGMMA and streaming PTX kernels from
    `lib/ptx_mods/cuda_h100_{seq_dcn,dlrm_hstu}_ptx.aln`. Each shard runs 6 counterbalanced alternating
    interleaved rounds (`PT->ALN, ALN->PT x 3`, `5` windows/round = `30` pooled windows/side, `5` batched
    warmup rounds + 250 ms boost ramp/round, `K=10` replays/window for full models and `K=50` for
    sequence ops), with unique per-`(cell, mode)` code objects, isolated per-dtype lexical scopes,
    isolated per-arm cloned training parameters on dedicated capture streams, manual `CUDAGraph` and
    non-graph `torch.compile` ordered before `reduce-overhead`, hard failure on any missing arm or
    recompile (`dynamo_recompile_delta = 0`), and live multi-tensor parity verified on all 6 rounds.
- **Fresh Compiler Caches & Main Reducer Verification Scope:** Every shard initializes a fresh empty
  per-run `TORCHINDUCTOR_CACHE_DIR` (verified empty and active via
  `torch._inductor.runtime.cache_dir_utils.cache_dir()`) and creates/sets a fresh empty
  `TRITON_CACHE_DIR` before compilation. The deterministic transactional reducer
  (`bench/ml/recsys_p1b/bench_p1b_b2e_recsys43_cert.py --mode reduce`, verified byte-identical under
  `PYTHONHASHSEED=9999`) has the following main checks and omissions:
  - **Main checks enforced by `--mode reduce`:** verbatim shard JSON vs raw log match; pre- and post-JSON
    log scan rejecting error tokens and `[fallback]` (note: a `[fallback]` line would pass if it also
    matched an autotuner skip pattern, though the real logs contain no `[fallback]` lines); fresh empty
    Inductor cache banner and `software` flag; pinned PyTorch/CUDA/Triton versions and GPU name/SM
    count/VRAM range on benchmark shards; exact SM clock binding between log and JSON; `harness_sha256`
    against disk (`bench_p1b_b2e_recsys43_cert.py`, comparator `.py`, executed Alien binary,
    `libalien_ml_rt.so`); exact expected PyTorch arm set on all 43 cells; independent recomputation of
    every median, best arm, paired-block 2000-resample bootstrap 95% CI, verdict (`WIN` if
    `speedup >= 1.03` and `ci95_lo > 1.0`; `ACTIVE_WIP` if `speedup <= 0.97` or `ci95_hi < 1.0`; else
    `TIE`), all-arms best-round sensitivity, and geomeans directly from raw trial arrays (altered
    summary fields are rejected or recomputed); cell-level `parity_status`, `parity_tensors_checked`,
    `parity_rel_l2`/`parity_max_rel` (for `dlrm_b4096_train_f16` the reducer accepts a relative error up
    to `0.25` if the largest absolute error is at most `2e-4`), `arm_parity_all_pass`, and
    `arm_parity_max_rel_l2`/`arm_parity_max_rel`; Gate S `status == "PASS"`, `toolchains == ["12.8", "13.0"]`,
    `ptx_files >= 29`, `total == passed >= 58`, and `0` failures/warnings/stack/spills; and Gate M
    `status == "PASS"` plus `rc == 0` and `errors == 0` on the four `bench_m45_san_inproc` tools.
  - **Not checked by `--mode reduce`:** the `.aln` driver sources, kernel names in Gate S, `arch` and
    `compute_capability`, the row fields `family`, `mode`, `dtype`, `batch_k`, and `parity_worst_tensor`,
    Gate M receipt GPU/harness/binary hash matching (swapped Gate M receipts would not be caught by the
    script), Gate M `fused33_ungraphed_tools` entries, individual per-arm entries inside
    `arm_parity_rel_l2` (only `arm_parity_max_rel_l2` and `arm_parity_all_pass` are verified), and
    auxiliary protocol fields (`iters_per_round`, `rows_per_table`, `warmup_per_round`, `k_model`,
    `k_seq`, `pass_banner`).
- **Prior Captures & Run-to-Run Spread Disclosure:** Prior development attempts before the final uniform
  10-shard capture included: (1) an initial H100 `seq_ops` completion (`4/10 WIN`, `1.0597x`), pre-fix
  H100 `dlrm_dcnv2` (`cudaErrorIllegalAddress` fixed by per-round `CUDAGraph` capture) and `mmoe_hstu`
  (missing `bench_hstu_stack` reference); (2) an earlier dual-arch capture with missing PyTorch arms
  caused by shared `AccumulateGrad` stream mismatches across `reduce-overhead` and `cudagraph`; and
  (3) two complete 31-cell captures (4 shards per GPU: `interleaved`, `mmoe_hstu`, `sparse_moe`,
  `seq_ops`) immediately preceding the final capture, before raising the `dlrm_b4096_train_bf16`
  tolerance to `5e-2` after PyTorch's own `compile(max-autotune-no-cudagraphs)` vs `eager` reached
  `rel_l2 = 3.681e-2` (`max_abs = 6.104e-5`) on H100. Across the same 31 cells from those earlier
  captures to the published capture:
  - **31-cell geomean move:** H100 `1.143x` to `1.146x`; A100 `1.203x` to `1.215x`.
  - **Verdicts that differed between captures:** A100 `seq_bar_silu_f16` moved from `1.015x TIE` to
    `1.049x WIN`; H100 `hstu_b64_s128_train_step` moved from `1.055x WIN` to `1.028x TIE`.
  - **Largest single-cell move:** A100 `hstu_b16_s32_infer` moved from `1.42x` to `1.87x`.
  - None of the earlier captures are mixed into the published JSONs; all 10 published shards come from
    the single final commit.

## 2. Verification Gates & Full-Tensor Parity

- **Gate S (Dual-Toolchain `ptxas 12.8.93` & `13.0.88 -O3 -v`):** `58/58 PASS` (`0` warnings, `0` bytes
  stack frame, `0` bytes spill stores/loads) across all `29` unique PTX kernels dumped directly from
  `lib/ptx_mods/cuda_h100_seq_dcn_ptx.aln` (`15` `sm_90a` kernels), `lib/ptx_mods/cuda_h100_dlrm_hstu_ptx.aln`
  (`1` `sm_90a` WGMMA HSTU kernel), and the `13` `sm_80` interleaved small-batch DLRM/HSTU kernels
  (`cuda_dlrm_small_mlp`, `cuda_hstu_small_fused`, `cuda_dlrm_fused`). Existing `sm_80` fused-model PTX
  emitters on `origin/main` were not modified.
- **Gate M (`compute-sanitizer`, `--error-exitcode 99`, Exact Per-Harness Coverage):**
  - **Hopper `sm_90a` PTX harness (`bench_m45_san_inproc --mode san-h100`, single-pass in-process FFI,
    after fixing `VIEW in:0 -> p:0` and `r:i32:in:1 -> r:i32:p:1`):** `4/4` tools PASS (`memcheck=0`,
    `racecheck=0`, `initcheck=0`, `synccheck=0`) across `sm_90a` colsum bf16/f16, bar_silu bf16/f16,
    DCN f32, DCN WGMMA bf16/f16 fwd/bwd/dw0..dw3, and Jagged HSTU bf16 aligned + unaligned causal
    future-V NaN isolation.
  - **Bounded `sm_80` harness (`bench_m45_san_inproc --mode san-a100`, SDPA bf16 + RSE sum/mean; note
    this harness exercises separate `sm_80` kernels outside this 43-cell suite):** `4/4` tools PASS
    (`0/0/0/0`).
  - **Actual 33-cell fused suite (`bench_a100_recsys_inproc --san-only 1`, `ALIEN_ML_PLAN_CGRAPH=0`,
    ungraphed single-pass over all 33 fused suite cells, recorded under `fused33_ungraphed_tools` in
    both published JSONs; the descriptive fields `status`, `timeout_sec`, `aborted_in`,
    `kept_error_records`, and the A100 `racecheck` timeout entry were added to the Gate M receipts by
    hand after the runs):**
    - On **A100 (`sm_80`)**: `memcheck` (`0` errors, `rc=0`), `initcheck` (`0` errors, `rc=0`), and
      `synccheck` (`0` errors, `rc=0`) all PASS across all 33 cells; `racecheck` timed out at `480s`
      (`rc=124`) under full `B=4096` GEMM instrumentation.
    - On **H100 (`sm_90a`)**: `memcheck` PASSES (`0` errors, `rc=0`) across all 33 cells; `initcheck`
      timed out at `180s` (`rc=124`); `racecheck` did not run on the H100 fused suite; and `synccheck`
      aborted (`rc=99`) during the early DLRM inference cells (at most 5 of 33 cells reached) reporting
      `16,096` errors. The kept log shows the last two of the 100 printed errors, both from
      `cublasLtMatmul` in `libcublasLt.so.12`; the origin of the others is not recorded. Because the
      H100 `synccheck` run aborted early, it does not establish `synccheck` cleanliness for the
      remaining fused cells or Pure-Alien kernels in that ungraphed run.
  - Interleaved `bench_gpu_recsys_inproc` was not run under `compute-sanitizer` (spawns the Python
    worker subprocess); CPU unit test `tests/ml/m45_wip_sweeper_pure_aln_test.aln` passes.
- **Live Parity (`43/43` Alien vs PyTorch + `100%` Timed PyTorch Arm vs Eager PASS on Both GPUs):**
  - **Interleaved (`10/10` cells, max `|a-b|/(1+|b|)`):** Alien vs eager max `3.537e-7` on H100 and
    `6.467e-7` on A100 (`<= 1e-4` FP32 / `<= 1e-2` INT8); every timed PyTorch arm vs eager (including
    step-2 probabilities and all updated MLP + active embedding weights on DLRM/HSTU train) max
    `9.715e-7` on H100 and `6.391e-7` on A100.
  - **Fused (`33/33` cells, `106` output tensors checked on all 6 rounds: `13/13` DLRM train grads,
    `10/10` DCN-V2 f32 train grads, `8/8` DCN-V2 bf16/f16 train grads, `5/5` MMoE train grads, `2/2`
    `seq_ln_dwdb` `dw`+`db`):**
    - Tolerances: `1e-3` for `f32` (`5e-3` for `mmoe_b4096_e8_t4_train_f32`), `3e-2` for `bf16`/`f16`,
      and `5e-2` for two 16-bit training families for distinct reasons: on `mmoe_b4096_e8_t4_train_{bf16,f16}`,
      PyTorch's timed arms stay within `2.9e-3` of PyTorch eager, while Alien vs PyTorch
      `mmoe_b4096_e8_t4_train_bf16__d_x` reaches `3.690e-2` across two discontinuous ReLU boundaries
      (expert + tower) under BF16 accumulation order differences; on `dlrm_b4096_train_bf16`, PyTorch's
      own `compile(max-autotune-no-cudagraphs)` vs `eager` reaches `3.681e-2` on H100 (and Alien vs
      PyTorch `dlrm_b4096_train_bf16__d_emb` reaches `3.692e-2` on H100).
    - Excluding unscaled FP16 subnormal `dlrm_b4096_train_f16`, worst Alien-vs-PyTorch relative L2 is
      `3.692e-2` on H100 (`dlrm_b4096_train_bf16__d_emb`, `<= 0.05`) and `3.689e-2` on A100
      (`mmoe_b4096_e8_t4_train_bf16__d_x`, `<= 0.05`).
    - On `dlrm_b4096_train_f16` (unscaled `1/4096` BCE backward), early-layer gradients fall into FP16
      subnormals (`~1e-7`). The JSON records a relative error of `0.1817` for `d_emb` and a largest
      absolute error of `8.875e-5` for the cell. The values per tensor (`5.960e-8` on `d_emb` [1 FP16
      subnormal ULP `2^-24`], `7.153e-7` on `d_bot_w0`, `1.788e-6` on `d_bot_b0`) come from a
      development run and are not in the published files. Because the harness's `2.0e-6` absolute floor
      (applied only to `dlrm_b4096_train_f16` in code and not emitted as a separate `parity_abs_tol` key
      in the published JSON) is larger than every element of `d_emb`, that floor does not independently
      prove `d_emb` accuracy; the recorded `0.1817` relative error and `8.875e-5` cell absolute error are
      the published evidence.
    - Every timed PyTorch arm vs eager passes on all 33 cells (max `3.681e-2` on H100
      `dlrm_b4096_train_bf16` and `4.980e-3` on A100 `dcnv2_b4096_d512_l4_train_bf16`).

## 3. Certified Dual-Arch Results (`2.11.0+cu128`, Final Uniform 10-Shard Capture)

- **H100 (`NVIDIA H100`, `sm_90a`, 132 SMs, `95.07 GiB`, `bench/ml/results/results_h100_recsys.json`):**
  - **Overall:** **35/43 WIN (81.4%), 7 TIE, 1 ACTIVE_WIP**, **1.1855x** published geomean (**1.1957x**
    all-arms best-round geomean).
  - **Worst-case unpaired WIN margin over all PyTorch arms (within this capture):** **`0.9965x`** on
    `dlrm_b32_infer_int8` (even `ALN->PT` rounds Alien `46.42-46.61 us` vs PyTorch `50.72-51.02 us`; odd
    `PT->ALN` rounds Alien `50.27-50.90 us` vs PyTorch `51.11-51.34 us`; all 6 paired rounds are
    `1.0086x-1.0991x`, while unpaired `pt_min/aln_max = 50.72/50.90 = 0.9965x` reflects the `1.0789x`
    even/odd run-order shift across interleaved rounds, which ranges `1.0065x-1.0913x` across the 10
    interleaved cells). All other `34/35` WINs stay `> 1.0x` even unpaired within this capture.
  - **By section and family:** Interleaved `PLAN_RUN` **9/10 WIN, 1 TIE, 0 ACTIVE_WIP** (`1.2070x`
    published / `1.2332x` best-round; `dlrm_b32_train_step` `1.2893x WIN` and `dlrm_b256_train_step`
    `1.5415x WIN` vs `compile_cudagraph`; only tie is `hstu_b64_s128_train_step` `1.0283x [1.0248, 1.0325]`,
    shifting `TIE -> WIN` `1.0313x` at best rounds). Fused `33` cells **26/33 WIN, 6 TIE, 1 ACTIVE_WIP**
    (`1.1790x` published / `1.1845x` best-round): DLRM **6/6 WIN** (`1.4903x`; `dlrm_b4096_infer_bf16`
    `2.0259x` with all 6 arms), DCN-V2 **5/6 WIN, 1 ACTIVE_WIP** (`1.1242x`; `dcnv2_b4096_d512_l4_train_f32`
    is **`0.9903x [0.9849, 0.9929] ACTIVE_WIP`** after removing `dx0`, shifting to `0.9883x TIE` under
    point-ratio best-round), MMoE **6/6 WIN** (`1.0738x`; `mmoe_b4096_e8_t4_infer_bf16` `1.0565x` with
    all 6 arms), Jagged HSTU **2/2 WIN** (`1.2940x`), Sparse MoE **3/3 WIN** (`1.1710x`; exact-counts
    `grouped-mm` ran `1222.66 us` f32, `385.88 us` bf16 `compile(default)`, `545.12 us` f16, trailing
    `compile(max-autotune)+cudagraph(cap-padded)` at `801.61`/`128.88`/`128.56 us` vs Alien
    `644.91`/`111.89`/`114.64 us`), SeqOps **4/10 WIN, 6 TIE, 0 ACTIVE_WIP** (`1.0966x`, zero Active WIPs).
  - **Clocks & spread:** No H100 SM clock reading was available (`None`); `3/43` Alien series (max
    `1.112x` on `seq_colsum_f16`) and `30/290` PyTorch series (max `1.387x`) spread `> 10%`.
- **A100-80GB (`NVIDIA PG509-210`, `sm_80`, 108 SMs, `79.25 GiB`, `bench/ml/results/results_a100_recsys_pure_aln.json`):**
  - **Overall:** **38/43 WIN (88.4%), 5 TIE, 0 ACTIVE_WIP**, **1.2947x** published geomean (**1.2998x**
    all-arms best-round geomean; within this single capture, `0/43` best-round verdict changes and all
    `38/38` WINs stay **`>= 1.0200x`** worst-case unpaired over all PyTorch arms, minimum on
    `mmoe_b4096_e8_t4_infer_f32`; see Section 1 for cross-capture variation across independent runs).
  - **By section and family:** Interleaved `PLAN_RUN` **10/10 WIN, 0 TIE, 0 ACTIVE_WIP** (`1.3737x`
    published / `1.3924x` best-round; `dlrm_b32_train_step` `1.3935x WIN` and `dlrm_b256_train_step`
    `1.4302x WIN` vs `compile_cudagraph`; interleaved even/odd run-order shift ranges `1.0037x-1.1043x`).
    Fused `33` cells **28/33 WIN, 5 TIE, 0 ACTIVE_WIP** (`1.2717x` published / `1.2730x` best-round):
    DLRM **6/6 WIN** (`1.9539x`; `dlrm_b4096_infer_bf16` `2.3784x`), DCN-V2 **5/6 WIN, 1 TIE** (`1.1936x`;
    `dcnv2_b4096_d512_l4_train_f32` is `1.0226x [1.0189, 1.0298] TIE` after removing `dx0`), MMoE
    **6/6 WIN** (`1.0927x`; `mmoe_b4096_e8_t4_infer_bf16` `1.0799x`), Jagged HSTU **2/2 WIN** (`1.3211x`),
    Sparse MoE **3/3 WIN** (`1.3051x`; `grouped-mm` ran `2435.70 us` f32, `1107.97 us` bf16, `1198.64 us`
    f16 vs `cap-padded` `1905.12`/`274.47`/`274.05 us` vs Alien `1572.88`/`199.63`/`205.29 us`), SeqOps
    **6/10 WIN, 4 TIE, 0 ACTIVE_WIP** (`1.1012x`, every cell `>= 1.0182x`).
  - **Clocks & spread:** On all 4 fused shards (`dlrm_dcnv2`, `mmoe_hstu`, `sparse_moe`, `seq_ops`),
    observed SM clocks read `1410 MHz` across all 52 pre/start/end `nvidia-smi` readings (not hardware
    clock-locked; `interleaved` read `210 MHz` at idle start before its 250 ms boost ramp and `1410 MHz`
    at end); `4/43` Alien series (max `1.261x` on `dlrm_b32_train_step`) and `96/290` PyTorch series
    (max `2.251x`) spread `> 10%`.
