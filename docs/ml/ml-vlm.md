# AlienVLM: Native Vision-Language Multimodal Inference Engine

AlienVLM is a standalone, zero-Python vision-language multimodal inference engine written in Pure Alien
(`.aln`) with direct PTX 7.0 (`sm_80` Ampere) and PTX 8.5 (`sm_90a` Hopper) emission (zero `nvcc`, zero
`libcudart`, zero `.cu`/`.cuh` files in `ext/ml/vlm/`). It executes real HuggingFace Safetensors checkpoints
for `Qwen2.5-VL-7B-Instruct` (dynamic-resolution NaViT vision encoder, 2x2 spatial merger, 3D M-RoPE
multimodal LLM prefill, and CUDA-Graph paged KV-cache decode in BF16) and `SigLIP-SO400M-Patch14-384`
(27-layer ViT with exact multi-head attention pooling).

## Architecture Overview

- **Pure-Alien Control Plane ([`ext/ml/vlm/`](../../ext/ml/vlm/)):** `vlm_planner.aln`, `vlm_rope_plan.aln`,
  `vlm_ckpt_plan.aln` (using `lib/sjson`), `ext/ml/rt_aln/engines/engine_vlm_arena.als`
  (freestanding Typed Alien-S arena planner), `vlm_ffi.aln` (scalar `c-ptr` C-ABI binding module whose ELF `.o` compilation and C imports are
  verified by `make verify-vlm`), and standalone planner/validator CLI `alien_vlm.aln` compute static VRAM
  arena ledgers, O(M)-time O(1)-space 2D NaViT window bijections, exact IEEE-754 binary32 video M-RoPE
  schedules, production unchunked SigLIP alias extents, and checkpoint schema validation without Python at
  runtime.
- **Pure-Alien GPU Backend (`lib/ptx_models_mods/vlm_ptx_*.aln` + `ext/ml/vlm/vlm_*.aln`):** Pure-C11 ABI headers
  (`vlm_arena_manifest.h`, `alien_vlm_cuda.h`) paired with 9 pure `--caps none` PTX emitters in
  `lib/ptx_models_mods/vlm_ptx_{preproc,ops,rope,flash,siglip_flash,decode,sampler,sm90,all}.aln` (41 kernels: 38 `sm_80`
  PTX 7.0 + 3 `sm_90a` PTX 8.5) and 10 Pure-Alien host runtime modules
  (`vlm_{cuda_ffi,state,mrope,gemm,json_strict,safetensors,vit,decode,llm,engine}.aln`) linked with
  `vlm_arena.o` and the shared `ext/ml/hopper/h100_cu_driver.c` (`-DALIEN_H100_DRV_ONLY`) driver shim
  via `vlm_exports.map` (`DF_1_NODELETE`, zero `nvcc`, zero `libcudart`). Every kernel compiles with zero
  stack frames and zero register spills (`0 / 0 / 0` under `ptxas -O3 -v`).
- **Ampere `sm_80` Kernels (`lib/ptx_models_mods/vlm_ptx_*.aln`):** Tensor Core `mma.sync.aligned.m16n8k16` + `ldmatrix.x4`
  / `ldmatrix.x4.trans` variable-length FlashAttention-2 with causal/segment NaN V-isolation
  (`lib/ptx_models_mods/vlm_ptx_flash.aln`), zero-bounce 2-stage `cp.async` SigLIP FlashAttention-2 and exact MAP attention
  (`lib/ptx_models_mods/vlm_ptx_siglip_flash.aln`), GQA-grouped SMEM-cached Split-KV Paged Flash-Decode and vectorized
  decode GEMVs (`lib/ptx_models_mods/vlm_ptx_decode.aln`), parallel 256-slice `Q18.110` `uint128_t` radix top-p and greedy
  samplers (`lib/ptx_models_mods/vlm_ptx_sampler.aln`), plus preprocessing, norms, and 2D/3D RoPE
  (`lib/ptx_models_mods/vlm_ptx_{preproc,ops,rope}.aln`).
- **Native Hopper `sm_90a` Kernels (`lib/ptx_models_mods/vlm_ptx_sm90.aln`):** 3-warpgroup (`Br=128`, 2 consumer
  warpgroups + 1 producer warpgroup with `setmaxnreg`) split-box `CU_TENSOR_MAP_SWIZZLE_128B` TMA + mbarrier
  (`fence.mbarrier_init.release.cluster`) + `wgmma.mma_async.sync.aligned.m64n64k16` FlashAttention-3
  (`k_vlm_sm90_fa3_varlen_bf16_d128`), plus rowwise FP8 E4M3 quantization (`k_vlm_bf16_to_fp8_rowwise`) and
  FP8 decode GEMV (`k_vlm_decode_gemv_fp8`); end-to-end engine execution currently runs BF16 and rejects
  non-BF16 configs fail-closed with `VLM_ERR_UNSUPPORTED`.
- **Safety and Memory Contracts:** Static single-slab VRAM arena (zero steady-state calls observed across
  the 8 interposed runtime/driver allocation hooks under `LD_PRELOAD`), pointer-passed 24-byte `VlmBufSpan`
  and `VlmSeqHandle` ABI structs, read-only VMM range + per-granule access validation, fail-closed writable
  VMM rejection, per-call CUDA context push/pop restoration (including engine create and destroy), strict
  RFC-8259 safetensors/`generation_config.json` parsing with exact tensor shapes and non-overlapping payload
  spans, checked kernel launches and DMA drain/quarantine preservation, post-BF16 finiteness checks across
  ViT, SigLIP, prefill, and decode, and `atomicMax` fault latches with ordered graph-node verdicts.

## Formal Verification and Certification Gates

- **Gate P (Formal Proofs and Conformance):** 54 Init-only Lean 4 public theorems (`0 sorry`, `0 admit`,
  `0 axiom`, `0 opaque`, `0 native_decide`, `-DwarningAsError=true`) across
  [`bench/verify/vlm/VlmArenaProofs.lean`](../../bench/verify/vlm/VlmArenaProofs.lean) (14 theorems),
  `VlmGeometryProofs.lean` (15 theorems), and `diff_planner_check.lean` (25 theorems) proving static slab
  alignment, non-overlapping disjointness, admission soundness, macro-patch bijection lift from an assumed
  permutation and window-index bounds, M-RoPE coordinate bounds, production SigLIP alias capacity
  (`<= 120,422,400 B` for `B=1..16`), and `rfl` arena-plan parity. Paired with
  [`bench/verify/vlm/check_vlm_conformance.aln`](../../bench/verify/vlm/check_vlm_conformance.aln) (75/75
  executable Pure-Alien arena, smart-resize, O(M)-time O(1)-space closed-form NaViT bijection, video
  `(4096 1 1)` & overflow-guarded cardinality, binary32 video M-RoPE, and SigLIP alias fixtures),
  [`ext/ml/vlm/alien_vlm.aln`](../../ext/ml/vlm/alien_vlm.aln),
  [`ext/ml/vlm/vlm_ffi.aln`](../../ext/ml/vlm/vlm_ffi.aln) (ELF `.o` compilation, exact verification of all 10
  C-ABI imports, and the live Alien whitebox driver
  [`bench/verify/vlm/check_vlm_ffi.aln`](../../bench/verify/vlm/check_vlm_ffi.aln), which calls the
  separate `--lib` object's `export-c` trampolines with OOM, bounds, negative-seed and
  negative-pointer checks),
  [`bench/verify/vlm/check_c11_plan.c`](../../bench/verify/vlm/check_c11_plan.c) (56/56 live C11 checks using
  the single shared `vlm_compute_siglip_work_layout` in `vlm_arena_manifest.h` across `B=1, 6, 15, 16`),
  [`tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln`](../../tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln)
  (Pure-Alien PTX `--caps none`, 41-kernel `ptxas -O3` zero-spill, and mock-driver C11 ABI suite), and
  [`bench/verify/vlm/check_gate_z.aln`](../../bench/verify/vlm/check_gate_z.aln) (eight Alien pthreads
  against the ThreadSanitizer-instrumented interposer, plus NULL-next `rc=3` fail-closed checks, for
  [`bench/ml/vlm/gate_z_preload.als`](../../bench/ml/vlm/gate_z_preload.als)).
  Wired into `make verify-vlm` and `make verify`.
  - **Sanitizer edges in the host gates:** The Alien FFI driver, library object, engine, Gate Z
    workers and mock next library carry no C sanitizer instrumentation, and it doesn't help that
    the C++ CUDA mocks are built without any either. `gate_z_preload.als` reports its atomics to
    ThreadSanitizer in the first Gate Z binary, while the exact counts judge the threads. In the second
    one it is not instrumented and checks its own bounds. The FFI binary gets less, since only the
    AddressSanitizer runtime's intercepts of `malloc`, `free` and `memset` are active there and UndefinedBehaviorSanitizer has
    no emitted checks to run. Exact-size 48-byte and 200-byte struct buffers make those intercepts
    count, because the engine clears both structs through libc `memset`, although a plain Alien
    field store past an end would still slip through. Neither gate plants callee-saved register
    sentinels, so neither proves that a C caller's saved registers survive a trampoline or a hook.
- **Gate S (Register Spills):** `0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads` across every kernel on both `sm_80` and `sm_90a`.
- **Gate M (`compute-sanitizer` 4-Tool Suite):** `memcheck = 0`, `racecheck = 0`, `initcheck = 0`, `synccheck = 0` errors on Pure-Alien `libalien_vlm_cuda.so` (live NVIDIA A100 certification) as well as historical Wave 2 real `Qwen2.5-VL-7B-Instruct` and `SigLIP-SO400M-Patch14-384` runs.
- **Gate Z (Zero Steady-State Interposed CUDA Allocations):** `LD_PRELOAD` interposer
  (`bench/ml/vlm/gate_z_preload.als`) intercepts 8 explicit runtime and driver allocation entry points
  (`cudaMalloc`, `cudaMallocAsync`, `cudaMallocManaged`, `cudaHostAlloc`, `cudaMallocHost`, `cuMemAlloc_v2`,
  `cuMemCreate`, and `cuMemMap`), verifying zero steady-state allocations (`dev=0, pin=0, drv=0`) plus
  positive-control firing on Pure-Alien `libalien_vlm_cuda.so` (and historical Wave 2
  `bench/ml/vlm/test_gate_z.cu` runs).
- **Gate N (PyTorch Numerical Parity):** Live NVIDIA A100 PyTorch BF16 parity on Pure-Alien
  `libalien_vlm_cuda.so`: SigLIP-SO400M-384 (27L) `B=1 cos = 0.999975`, `B=2 cos = 0.999973`;
  Qwen2.5-VL 8L ViT + Merger `cos = 0.999908`, 2L GQA LLM prefill logits `cos = 0.999944`, reordered
  CUDA-Graph decode `8/8` exact match. Historical Wave 2 full-checkpoint numbers (`transformers 5.27.1` via
  `bench/ml/vlm/verify_parity.py` + `bench/ml/vlm/test_vlm_parity.cu`; new runs are orchestrated in pure Alien by
  [`bench/ml/vlm/verify_parity.aln`](../../bench/ml/vlm/verify_parity.aln) +
  [`bench/ml/vlm/verify_parity_core.aln`](../../bench/ml/vlm/verify_parity_core.aln) with the shrunk PyTorch/HF
  reference worker [`bench/ml/vlm/verify_parity.py`](../../bench/ml/vlm/verify_parity.py)): Qwen2.5-VL-7B 448x448 logits
  `cos = 0.999693`, `rel_l2 = 0.029755`, `KL = 2.51e-5`; 448x448 ViT `cos = 0.997995`; 224x448 asymmetric
  ViT `cos = 0.999682`; 64-token greedy decode `common_prefix = 48/64`, teacher-forced per-step argmax
  `64/64` (`100.0%`); SigLIP `B=1` `cos = 0.999954`, `B=16` `cos = 0.999950`.
- **Hopper FA3 & FP8 Kernel Verification:** All 3 native `sm_90a` PTX 8.5 kernels in `lib/ptx_models_mods/vlm_ptx_sm90.aln`
  (`k_vlm_sm90_fa3_varlen_bf16_d128`, `k_vlm_bf16_to_fp8_rowwise`, `k_vlm_decode_gemv_fp8`) are
  `--caps none` pure and compile with `0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads` under
  `ptxas -O3 -arch=sm_90a -v`. The Pure-Alien Driver-API Hopper numerical oracle
  [`ext/ml/vlm/test_vlm_sm90_ptx.aln`](../../ext/ml/vlm/test_vlm_sm90_ptx.aln)
  (`make -C ext/ml/vlm hopper-test`, zero `nvcc`, zero `libcudart`) verifies FA3 vs FA2 differential parity,
  segment and causal future-row NaN V-isolation, and FP8 E4M3 quantize + decode GEMV parity on Hopper
  (`sm_90` / `cc 9.x`, exiting `77` on non-Hopper GPUs). Historical Wave 2 H100 hardware numbers
  (`cos = 0.999999` to `1.000000`, `max_abs <= 0.00195`, `0.000000` cross-segment NaN leakage,
  `1.08x..1.53x` FA3 speedup, `3.76` vs `6.29 ms/tok` FP8 vs BF16 decode GEMV ceiling) are recorded in
  [`bench/ml/vlm/results.json`](../../bench/ml/vlm/results.json). On `VLM_ERR_BUSY` (concurrent non-blocking
  trylock contention), `err.dma_state` conservatively reports `VLM_DMA_UNPROVEN_QUARANTINE` without an
  unsynchronized read of mutable engine state.

## Benchmark Results: NVIDIA A100-SXM4-80GB (BF16)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/alien-vlm-a100-dark.svg">
  <img alt="AlienVLM A100-SXM4-80GB BF16 Serving Measurements" src="../images/alien-vlm-a100-light.svg">
</picture>

Measured on A100-SXM4-80GB as **unranked serving-configuration measurements** (full JSON in `bench/ml/vlm/results.json`). Each engine runs in its own native serving boundary with distinct inputs, generation policies, and timing APIs rather than identical matched-work harnesses:
- **AlienVLM ([`bench/ml/vlm/bench_alien_vlm.cu`](../../bench/ml/vlm/bench_alien_vlm.cu), recorded in interleaved `A1 -> B1 -> B2 -> A2` cuts by the original `run_a100_abba.py`; new runs are orchestrated by [`run_a100_abba.aln`](../../bench/ml/vlm/run_a100_abba.aln)):** Host `std::chrono::steady_clock` wall time from host RGB (`vlm_engine_encode_images` + `vlm_seq_alloc` + `vlm_engine_prefill` for TTFT, `vlm_engine_decode` with `ignore_eos=1` raw argmax for 63 decode tokens) using synthetic RGB frames and synthetic prompt IDs.
- **PyTorch 2.11 SDPA and `torch.compile`
  ([`bench/ml/vlm/run_a100_abba.py`](../../bench/ml/vlm/run_a100_abba.py), now the thin rival worker invoked by [`run_a100_abba.aln`](../../bench/ml/vlm/run_a100_abba.aln) for new runs):** Per-workload timing on
  preprocessed GPU tensors using HF processor tokenization: W1-W4 (Qwen2.5-VL-7B SDPA) use CUDA events on
  separate `max_new_tokens=1` TTFT and `max_new_tokens=64, min_new_tokens=64` E2E loops (where the recorded
  A100 run used stock `min_new_tokens=64` EOS masking and checkpoint default `repetition_penalty=1.05`;
  decode derived as `E2E_median - TTFT_median`); W5 (Qwen B=8 ViT SDPA) uses CUDA events; W6 (SigLIP B=1 and
  B=16 SDPA and `torch.compile`, encoder-only with no generation) uses `torch.cuda.synchronize()` +
  `time.perf_counter()` wall clock.
- **vLLM 0.35.0 ([`bench/ml/vlm/run_a100_vllm.py`](../../bench/ml/vlm/run_a100_vllm.py)):** Separate uncached run from PIL inputs with `enable_prefix_caching=False`, `mm_processor_cache_gb=0`, and `ignore_eos=True`, measuring wall-clock `max_tokens=1` TTFT and `max_tokens=64` E2E on separate request loops and deriving decode latency as `E2E_median - TTFT_median`.

Reported unranked serving-configuration measurements (median across iterations):
- **W1 (Qwen2.5-VL-7B, 448x448, 64 tokens):** AlienVLM ViT `9.96 ms`, TTFT `42.75 ms`, Decode `103.1 tok/s` (`611.17 ms`), E2E `653.91 ms`; vLLM 0.35.0 TTFT `94.18 ms`, Decode `95.0 tok/s`, E2E `757.42 ms`; PyTorch 2.11 SDPA TTFT `125.83 ms`, Decode `22.1 tok/s`, E2E `2975.97 ms`.
- **W2 (Qwen2.5-VL-7B, 1024x1024, 64 tokens):** AlienVLM ViT `53.77 ms`, TTFT `179.77 ms`, Decode `101.0 tok/s`, E2E `803.47 ms`; vLLM 0.35.0 TTFT `199.17 ms`, Decode `94.6 tok/s`, E2E `865.24 ms`; PyTorch 2.11 SDPA TTFT `380.78 ms`, E2E `3100.35 ms`.
- **W3 (Qwen2.5-VL-7B, 1024x1536, 64 tokens):** AlienVLM ViT `77.68 ms`, TTFT `239.68 ms`, Decode `100.1 tok/s`, E2E `868.93 ms`; vLLM 0.35.0 TTFT `296.95 ms`, Decode `93.6 tok/s`, E2E `969.87 ms`; PyTorch 2.11 SDPA TTFT `521.41 ms`, E2E `3212.39 ms`.
- **W4 (Qwen2.5-VL-7B, 4x448 multi-image, 64 tokens):** AlienVLM ViT `31.16 ms`, TTFT `150.77 ms`, Decode `101.4 tok/s`, E2E `772.09 ms`; vLLM 0.35.0 TTFT `159.61 ms`, Decode `94.6 tok/s`, E2E `825.80 ms`; PyTorch 2.11 SDPA TTFT `323.83 ms`, E2E `3587.32 ms`.
- **W5 (Qwen2.5-VL-7B ViT B=8 @ 448x448):** AlienVLM `64.49 ms` (`124.1 img/s`); PyTorch 2.11 SDPA `334.43 ms` (`23.9 img/s`).
- **W6 (SigLIP-SO400M-384 + MAP Head):** At `B=1`, AlienVLM `6.27 ms` (`159.5 img/s`), `torch.compile` `9.42 ms` (`106.2 img/s`), PyTorch SDPA `18.50 ms` (`54.1 img/s`). At `B=16`, AlienVLM `68.47 ms` (`233.7 img/s`), `torch.compile` `69.82 ms` (`229.2 img/s`), PyTorch SDPA `82.96 ms` (`192.9 img/s`).

## Benchmark Results: NVIDIA H100-95GB HBM3 (Native `sm_90a`)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/alien-vlm-h100-dark.svg">
  <img alt="AlienVLM H100-95GB HBM3 Native sm_90a Results" src="../images/alien-vlm-h100-light.svg">
</picture>

Measured on exclusive NVIDIA H100 (`cc 9.0`, `132` SMs, `232,448 B` opt-in SMEM, `95.07 GiB` HBM3, empirical D2D bandwidth `2,174.3 GB/s`, `cuBLASLt 131000`).

- **Native Hopper FA3 (3-Warpgroup WGMMA + Split-Box 128B-Swizzled TMA) vs `sm_90a`-Compiled FA2:** `S=286` `0.017 ms` (`1.08x`), `S=1054` `0.069 ms` (`115.3 TFLOPS`, `1.47x`), `S=1399` `0.093 ms` (`150.1 TFLOPS`, `1.52x`), `S=2065` `0.182 ms` (`168.0 TFLOPS`, `1.53x`).
- **Standalone Hopper FP8 E4M3 Decode GEMV Kernel vs BF16 Decode GEMV Kernel (`vlm_sm90_fp8.cuh` microbenchmark):** Across 7B decode shapes (`QKV`, `W_o`, `W_gu`, `W_down`, `lm_head`), FP8 reduces summed decode GEMV latency from `6.29 ms/tok` (`159.1 tok/s` ceiling, saturating `2,203 - 2,319 GB/s`) down to `3.76 ms/tok` (`265.9 tok/s` ceiling, `1.87x` on MLP `W_gu` and `1.93x` on `lm_head`).
- **End-to-End H100 BF16 Workloads:** W1 `448x448` ViT `4.40 ms`, TTFT `17.02 ms`, Decode `134.3 tok/s`, E2E `486.14 ms`; W2 `1024x1024` TTFT `60.98 ms`, E2E `537.25 ms`; W3 `1024x1536` TTFT `85.02 ms`, E2E `565.11 ms`; W4 `4x448` TTFT `50.38 ms`, E2E `524.92 ms`; W5 Qwen `B=8` ViT `24.56 ms` (`325.8 img/s`); W6 SigLIP `B=1` `3.25 ms` (`308.2 img/s`), `B=16` `25.95 ms` (`616.6 img/s`).

## Pure-Alien Dual-Arch Standalone Matched-Work Certification (A100 `sm_80` + Hopper H100 `sm_90a`)

In addition to the frozen `ext/ml/vlm/` checkpoint serving engine, AlienVLM ships a decoupled 100%
Pure-Alien (`.aln -> PTX`) dual-arch kernel and paired ABBA certification stack
(`lib/ptx_models_mods/vlm_ptx_bench_sm80.aln`, `lib/ptx_models_mods/vlm_ptx_sm90_ext.aln`, `tests/ml/llm/vlm_sm90a_ptxas_test.aln`,
`tests/ml/llm/vlm_sm90a_cert.aln`, `bench/ml/vlm/bench_vlm_pure_aln.aln`, and
`bench/ml/vlm/bench_vlm_pt_worker.py`), specified in
[`designs/ml/alien-vlm-pure-aln-design.md`](../designs/ml/alien-vlm-pure-aln-design.md). All measurements below
are strictly tagged `scope: "standalone_pure_aln_vlm_exact_topology_synthetic_weights"` (matched-equation
Qwen2.5-VL-7B-Instruct and SigLIP-SO400M-Patch14-384 topologies initialized from identical keyed-counter
synthetic weights, seeded 20-block `ABBA/BAAB` interleaved cuts with 256 MiB symmetric read-XOR-write L2
stabilization, Bonferroni `alpha/7` family 95% confidence intervals, AlienVLM `cuBLASLt 130501`, and PyTorch
2.17 eager + full-pipeline `torch.compile` compiling ViT, prefill, and CUDA-Graph-captured decode with
`fullgraph=True`, zero graph breaks, and zero per-step `.item()` syncs, selecting the faster valid mode
between `reduce-overhead` and `max-autotune` on primary E2E).

- **Layer 1 & Layer 2 PTX Kernels:** Upgraded `k_vlm_rmsnorm` (single-pass register-cached path) and
  `k_vlm_decode_gemv_fp8` (3-tier alignment-safe dispatch with odd-address rejection) ABI-preserving in
  `lib/ptx_models_mods/vlm_ptx_{ops,sm90}.aln`; added 15 portable `sm_80` benchmark kernels (`lib/ptx_models_mods/vlm_ptx_bench_sm80.aln`)
  and 4 Deep Hopper `sm_90a` PTX 8.5 extension kernels (`lib/ptx_models_mods/vlm_ptx_sm90_ext.aln`: 3-stage `98,368 B`
  TMA+WGMMA `k_vlm_sm90_fa3_d128_3s`, 3-stage `61,504 B` 2-box `SWIZZLE_128B+32B` `k_vlm_sm90_fa3_d80_full`,
  1-warpgroup ragged windowed `k_vlm_sm90_fa3_d80_win`, and fused `k_vlm_sm90_decode_swiglu_fp8`;
  all three Hopper attention kernels enforce PAG-3 `mbarrier.inval` retirement and `.align 1024` shared
  memory).
- **Dual-Arch Verification Gates (A100 `sm_80` + H100 `sm_90a`):** Gate S passes across distinct CUDA 12.8
  and CUDA 13.0 `ptxas -O3 -v` matrices (53 portable + 7 Hopper `sm_90a` kernels, 0 spills, 0 stack bytes, 0
  warnings, 0 `bra.uni`, PAG-2 live registers `168 / 168 / 102`). Gate M (`tests/ml/llm/vlm_sm90a_cert.aln`)
  and all 4 unmasked `compute-sanitizer` tools (`memcheck`, `racecheck`, `initcheck`, `synccheck`) pass with
  `0 / 0 / 0 / 0` errors and hazards on both A100 and H100, and the harness cryptographically binds
  single-record Gate S, Gate M, and clean build-record provenance lines to the live loaded `ptx_sha256`,
  architecture, GPU name, executed worker digest, harness and cert binary digests, and clean source commit
  (`build_verified: true`). Gate Z (`LD_PRELOAD=libgate_z_vlm.so`, verified by live positive control
  `hooks=1` on both GPUs) records `0` steady-state allocator hook invocations, `0 B` Alien allocation delta,
  and `0 B` free-VRAM delta across all 29 paired ABBA runs. Gate N passes fail-closed per row and per step
  (NaN-safe, `||ref||_2 < 1e-6 -> max_abs <= 1e-4`) against both `pt_eager` and `pt_compile` on every
  workload: patchified input (`max_abs <= 1e-3`, including W5) + scatter index + exact `pos3` M-RoPE parity,
  active-span KV mask poisoning immunity (`1e4` + live-prefix slice oracle on both eager and compiled
  CUDA-Graph replay), A100 `vis_min_cos >= 0.99988`, `lasth_cos >= 0.99951`, prefill logit `cos >= 0.99950`,
  63-step teacher-forced `min_cos >= 0.99979` (`63/63` argmax, `64/64` free-running prefix on all 4
  generation workloads), `map_min_cos >= 0.99997`; H100 `vis_min_cos >= 0.99989`, `lasth_cos >= 0.99982`,
  prefill logit `cos >= 0.99981`, 63-step teacher-forced `min_cos >= 0.99980` (`63/63` argmax, `64/64`
  free-running prefix on all 4 generation workloads), `map_min_cos >= 0.99997`.
- **Certified A100 (`sm_80`, `bench/ml/vlm/results.json` key `a100_pure_aln_dual_arch_abba`, clean commit `41a2efc`, 20 blocks, `7/7` WIN vs eager and `7/7` WIN vs full-pipeline `torch.compile`, Phase A peak `17.00 / 18.84 GiB`, Phase B peak `1.74 / 2.82 GiB`, concurrent peak VRAM `36.82 GiB`):**
  - **W1 (`448x448`, 64 tok):** `644.14 ms` vs `pt_compile` `708.25 ms` (`1.100x`, Bonferroni CI `[1.099, 1.100]`) and `643.04 ms` vs `pt_eager` `1889.81 ms` (`2.968x`, CI `[2.930, 3.009]`).
  - **W2 (`1024x1024` ragged `1036x1036`, 64 tok):** `812.61 ms` vs `pt_compile` `966.39 ms` (`1.189x`, Bonferroni CI `[1.188, 1.190]`) and `810.22 ms` vs `pt_eager` `2059.51 ms` (`2.592x`, CI `[2.496, 2.755]`).
  - **W3 (`1024x1536` ragged `1036x1540`, 64 tok):** `945.47 ms` vs `pt_compile` `1126.30 ms` (`1.192x`, Bonferroni CI `[1.191, 1.192]`) and `941.57 ms` vs `pt_eager` `2128.82 ms` (`2.285x`, CI `[2.234, 2.356]`).
  - **W4 (`4x448` multi-image, 64 tok):** `771.29 ms` vs `pt_compile` `883.45 ms` (`1.145x`, Bonferroni CI `[1.144, 1.146]`) and `769.97 ms` vs `pt_eager` `1970.41 ms` (`2.564x`, CI `[2.533, 2.598]`).
  - **W5 (Qwen `B=8` ViT):** `67.04 ms` vs `pt_compile` `70.02 ms` (`1.044x`, Bonferroni CI `[1.041, 1.049]`) and `65.54 ms` vs `pt_eager` `130.35 ms` (`1.959x`, CI `[1.950, 1.970]`).
  - **W6 (SigLIP `B=1` and `B=16`):** At `B=1`, `6.08 ms` vs `pt_compile` `9.00 ms` (`1.498x`, Bonferroni CI `[1.473, 1.533]`) and `6.08 ms` vs `pt_eager` `8.02 ms` (`1.298x`, CI `[1.245, 1.350]`). At `B=16`, `63.95 ms` vs `pt_compile` `67.94 ms` (`1.063x`, Bonferroni CI `[1.058, 1.068]`) and `63.68 ms` vs `pt_eager` `67.59 ms` (`1.060x`, CI `[1.056, 1.063]`).
- **Certified Deep Hopper H100 (`sm_90a`, `bench/ml/vlm/results_h100.json`, clean commit `41a2efc`, 20 blocks, `7/7` WIN vs eager and `7/7` WIN vs full-pipeline `torch.compile`, Phase A peak `17.00 / 18.89 GiB`, Phase B peak `1.74 / 2.92 GiB`, concurrent peak VRAM `43.28 GiB`):**
  - **W1 (`448x448`, 64 tok):** `473.55 ms` vs `pt_compile` `491.78 ms` (`1.038x`, Bonferroni CI `[1.038, 1.039]`) and `473.35 ms` vs `pt_eager` `758.47 ms` (`1.603x`, CI `[1.602, 1.603]`).
  - **W2 (`1024x1024`, 64 tok):** `540.99 ms` vs `pt_compile` `640.32 ms` (`1.184x`, Bonferroni CI `[1.183, 1.184]`) and `540.40 ms` vs `pt_eager` `900.83 ms` (`1.667x`, CI `[1.666, 1.668]`).
  - **W3 (`1024x1536`, 64 tok):** `599.68 ms` vs `pt_compile` `732.71 ms` (`1.223x`, Bonferroni CI `[1.222, 1.224]`) and `599.30 ms` vs `pt_eager` `993.35 ms` (`1.657x`, CI `[1.656, 1.659]`).
  - **W4 (`4x448`, 64 tok):** `526.61 ms` vs `pt_compile` `588.55 ms` (`1.117x`, Bonferroni CI `[1.117, 1.118]`) and `526.23 ms` vs `pt_eager` `853.09 ms` (`1.622x`, CI `[1.621, 1.622]`).
  - **W5 (Qwen `B=8` ViT):** `24.79 ms` vs `pt_compile` `30.42 ms` (`1.229x`, Bonferroni CI `[1.221, 1.238]`) and `24.09 ms` vs `pt_eager` `77.13 ms` (`3.198x`, CI `[3.191, 3.204]`).
  - **W6 (SigLIP `B=1` and `B=16`):** At `B=1`, `2.61 ms` vs `pt_compile` `5.63 ms` (`2.152x`, Bonferroni CI `[2.148, 2.157]`) and `2.61 ms` vs `pt_eager` `3.86 ms` (`1.486x`, CI `[1.483, 1.489]`). At `B=16`, `26.73 ms` vs `pt_compile` `29.42 ms` (`1.098x`, Bonferroni CI `[1.093, 1.103]`) and `26.71 ms` vs `pt_eager` `27.22 ms` (`1.016x`, CI `[1.011, 1.021]`).
  - **Hopper W8A16 FP8 Decode Ablation (`_hopper_fp8_ablation` on `W1_448x448`, separate from BF16 rankings):** `273.79 ms` E2E (`13.31 ms` TTFT, `260.47 ms` Dec63 = `241.9 tok/s`) vs PyTorch BF16 `max-autotune` `491.87 ms` (`1.797x`, CI `[1.796, 1.797]`; FP8 Gate N `tf63_min_cos = 0.99734`, `63/63` argmax, FP8 peak `23.57 GiB <= 26.0 GiB`, Gate Z `0` hooks, `0 B` VRAM delta).

## Quick Start and Reproduction

```bash
# 1. Verify all 54 Init-only Lean 4 proofs, Pure-Alien control plane, live C11 conformance, and FFI ELF .o
make verify-vlm

# 2. Run the Pure-Alien control plane CLI
./build/alien-run --lib-dir lib ext/ml/vlm/alien_vlm.aln

# 3. Build the Pure-Alien dual-arch (sm_80 + sm_90a) zero-spill engine & verify all 41 PTX kernels
make -C ext/ml/vlm all
# Optional on Hopper (sm_90a): build & run Pure-Alien Driver-API FA3 + FP8 numerical oracle (exits 77 on pre-Hopper)
make -C ext/ml/vlm hopper-test && ./ext/ml/vlm/test_vlm_sm90_ptx

# 4. Run the GPU-free Pure-Alien PTX + ASan/UBSan-instrumented mock-driver C11 ABI suite (also wired into make verify-vlm)
./build/alien-run --lib-dir lib tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln

# 5. Run the GPU-free regression suites for the ABBA benchmark runner and Gate N parity comparator (part of make test-ml-serve)
./build/alien-run --lib-dir lib --lib-dir bench/ml/vlm --lib-dir tests/ml/vlm tests/ml/vlm/run_a100_abba_test.aln
./build/alien-run --lib-dir lib --lib-dir bench/ml/vlm --lib-dir tests/ml/vlm tests/ml/vlm/verify_parity_test.aln
```

### Gate N Numerical Parity Comparator Against HuggingFace

[`verify_parity.aln`](../../bench/ml/vlm/verify_parity.aln) runs Gate N on a Linux GPU host, with its
arithmetic in the capability-free [`verify_parity_core.aln`](../../bench/ml/vlm/verify_parity_core.aln).
Alien writes the deterministic RGB fixtures, runs the compiled parity binary and the thin
PyTorch/Transformers worker [`verify_parity.py`](../../bench/ml/vlm/verify_parity.py) in a temporary
directory, and then judges every tensor and token stream itself. The worker stays in Python because
PyTorch is the thing being compared against, and it holds no thresholds: it loads checkpoints and
dumps reference tensors. This program hasn't run on a GPU yet: its tests use stand-in programs and
the original's NumPy formulas, and the checkpoint numbers above remain historical.

```bash
./build/alien --lib-dir lib --lib-dir bench/ml/vlm -O2 --file bench/ml/vlm/verify_parity.aln --bin verify_parity
./verify_parity --parity-bin ./test_vlm_parity --qwen-dir QWEN --siglip-dir SIGLIP
```

These are the original thresholds, and every float limit also demands a `1e-12` margin, so the gate
rejects everything NumPy rejects at the price of also rejecting values within `1e-12` of a limit:

- SigLIP at `B=1` and `B=16`: cosine `>= 0.9995` and relative L2 `<= 0.015`.
- Qwen2.5-VL-7B vision: 448x448 cosine `>= 0.997` with relative L2 `<= 0.07`, and 224x448 cosine
  `>= 0.999` with relative L2 `<= 0.03`.
- Prefill logits: cosine `>= 0.9995` and softmax KL `<= 1e-3`. Their relative L2 is printed for
  diagnosis and isn't gated, here or in the original.
- Decode: both streams hold 64 tokens, their common prefix reaches 16, and teacher-forced per-step
  argmax matches `64/64`.

A few properties are worth knowing before you trust a run:

- Stdout carries only the comparator's verdict, and the exit status decides. Worker output goes to
  stderr with each line prefixed by its step and control bytes replaced, so a worker can't put a
  banner where it looks like the comparator's.
- The gate protects against mistakes, meaning a stage that fails, stays silent, is late or writes
  wrong data, and it doesn't attempt to defend against one of our own workers deliberately tampering
  with the work directory. Before each stage the runner deletes the files that stage must write, and
  directly after it exits the runner keeps them in memory for evaluation, while inputs are written
  once and checked against their original bytes at the end. A silent stage
  therefore fails at its own boundary, whether an earlier stage planted its tensors or a later one
  was ready to supply them, and a symlink counts as missing. Empty or truncated tensors fail there
  too, as do element counts that don't match the reference,
  NaN or infinity on either side, a step that crashes, is killed or times out, and a teacher-forced
  replay that isn't exactly one entry per generated token. The original sliced that last file, so it
  would have accepted 65 entries for 64 tokens.
- Reductions use compensated (Neumaier) summation, because a plain sum was off by about `2e-11` on
  one KL case and the margin alone wouldn't have caught it. The tests pin the raw boundary vectors,
  including one where compensated Alien arithmetic lands just under the KL limit and NumPy just over.
- Shape checking means element count against the reference, because the programs exchange flat
  float32 files. The original reshaped the candidate to the reference shape, which checked no more.
- Each step is a direct child under GNU `timeout -k 2`, which signals the child's process group, so
  an ordinary descendant dies with a step that times out, while one that detaches into a new session
  is outside that contract. Worker stdout and stderr
  go to files in the temporary directory rather than pipes, so nothing waits for a descendant that
  inherits them, and one that writes the tensors late finds the stage boundary already closed.
- Output appears when a step ends, so a long model load won't show live progress. Ctrl-C or a kill
  of the comparator also leaves the running stage to finish or time out, because `timeout` puts it
  in its own process group; on a GPU host that can hold the card until the step limit expires. The
  temporary directory stays behind too.

`--py-bin` and `--hf-script` choose the Python and worker script. A bare Python name follows the
caller's `PATH` in order, so an active virtual environment wins over the system Python, as it did for
the original's shebang. `--step-timeout-sec` bounds
each step (3600 by default). The command line otherwise reads like the original's, with unknown
options and missing values rejected at exit status `2` and a repeated option taking its last value.

### ABBA Benchmark Against PyTorch

[`run_a100_abba.aln`](../../bench/ml/vlm/run_a100_abba.aln) orchestrates the interleaved `A1 -> B1 -> B2 -> A2` cuts on a Linux GPU host, running the compiled `bench_alien_vlm.cu` alongside the thin PyTorch/Transformers rival probe [`run_a100_abba.py`](../../bench/ml/vlm/run_a100_abba.py), each cut in its own session with file-backed logs and bounded timeout, and atomically writes the medians JSON. Compile it to see live progress:

```bash
./build/alien --lib-dir lib --lib-dir bench/ml/vlm -O2 --file bench/ml/vlm/run_a100_abba.aln --bin run_a100_abba
./run_a100_abba --bench-bin ./bench_alien_vlm --qwen-dir QWEN --siglip-dir SIGLIP --out-json abba.json
```

By default, PyTorch cuts execute `python3 bench/ml/vlm/run_a100_abba.py <qwen_dir> <siglip_dir>`. Use `--py-bin` and `--pt-script` to override the Python interpreter or worker script, `--cut-timeout-sec` to bound each cut (default `3600` seconds), or `--pt-bin` to point directly at a custom executable stand-in that prints the JSON schema described by `--help`.

See [ALIEN-VLM-DESIGN.md](../designs/ml/alien-vlm-design.md) for the full design specification, static arena byte ledgers, and hardware synchronization protocol.
