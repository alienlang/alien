# AlienVLM: Native Vision-Language Multimodal Inference Engine

AlienVLM is a standalone, zero-Python vision-language multimodal inference engine written in Pure Alien (`.aln`) and modular C11/CUDA (`sm_80` Ampere and native `sm_90a` Hopper). It executes real HuggingFace Safetensors checkpoints for `Qwen2.5-VL-7B-Instruct` (dynamic-resolution NaViT vision encoder, 2x2 spatial merger, 3D M-RoPE multimodal LLM prefill, and CUDA-Graph paged KV-cache decode in BF16) and `SigLIP-SO400M-Patch14-384` (27-layer ViT with exact multi-head attention pooling).

## Architecture Overview

- **Pure-Alien Control Plane ([`ext/ml/vlm/`](../ext/ml/vlm/)):** `vlm_planner.aln`, `vlm_rope_plan.aln`, `vlm_ckpt_plan.aln` (using `lib/sjson`), `vlm_ffi.aln` (scalar `c-ptr` C-ABI binding module whose ELF `.o` compilation and C imports are verified by `make verify-vlm`), and standalone planner/validator CLI `alien_vlm.aln` compute static VRAM arena ledgers, O(M)-time O(1)-space 2D NaViT window bijections, exact IEEE-754 binary32 video M-RoPE schedules, production unchunked SigLIP alias extents, and checkpoint schema validation without Python at runtime.
- **Modular C11/CUDA Backend (`ext/ml/vlm/`):** Pure-C11 ABI headers (`vlm_arena_manifest.h`, `alien_vlm_cuda.h`) paired with 21 modular `.cuh` headers (every `.cuh` strictly at or under 350 lines) and `vlm_engine.cu`. Every kernel compiles for both `sm_80` and `sm_90a` with zero stack frames and zero register spills (`0 / 0 / 0` under `ptxas -v`).
- **Ampere `sm_80` Kernels:** Tensor Core `mma.sync.aligned.m16n8k16` + `ldmatrix.x4` / `ldmatrix.x4.trans` variable-length FlashAttention-2 with causal/segment NaN V-isolation (`vlm_flash_varlen.cuh`), zero-bounce 2-stage `cp.async` SigLIP FlashAttention-2 and exact MAP attention (`vlm_flash_siglip.cuh`), GQA-grouped SMEM-cached Split-KV Paged Flash-Decode (`vlm_flash_decode.cuh`), fused `W_gu + SwiGLU` and residual decode GEMVs, and parallel 256-slice `Q18.110` `uint128_t` radix top-p sampling (`vlm_sampler.cuh`).
- **Native Hopper `sm_90a` Kernels:** 3-warpgroup (`Br=128`, 2 consumer warpgroups + 1 producer warpgroup with `setmaxnreg`) split-box `CU_TENSOR_MAP_SWIZZLE_128B` TMA + mbarrier (`fence.mbarrier_init.release.cluster`) + `wgmma.mma_async.sync.aligned.m64n64k16` FlashAttention-3 (`vlm_sm90_fa3_bf16.cuh`). Standalone Hopper rowwise FP8 E4M3 quantization and decode GEMV kernels (`vlm_sm90_fp8.cuh`) are included with a nonuniform numerical oracle and timing harness in [`bench/ml/vlm/test_h100_hopper.cu`](../bench/ml/vlm/test_h100_hopper.cu); end-to-end engine execution currently runs BF16 and rejects non-BF16 configs fail-closed with `VLM_ERR_UNSUPPORTED`.
- **Safety and Memory Contracts:** Static single-slab VRAM arena (zero steady-state calls observed across the 8 interposed runtime/driver allocation hooks under `LD_PRELOAD`), pointer-passed 24-byte `VlmBufSpan` and `VlmSeqHandle` ABI structs, read-only VMM range + per-granule access validation, fail-closed writable VMM rejection, per-call CUDA context push/pop restoration (including engine create and destroy), strict RFC-8259 safetensors/`generation_config.json` parsing with exact tensor shapes and non-overlapping payload spans, checked kernel launches and DMA drain/quarantine preservation, post-BF16 finiteness checks across ViT, SigLIP, prefill, and decode, and `atomicMax` fault latches with ordered graph-node verdicts.

## Formal Verification and Certification Gates

- **Gate P (Formal Proofs and Conformance):** 54 Init-only Lean 4 public theorems (`0 sorry`, `0 admit`, `0 axiom`, `0 opaque`, `0 native_decide`, `-DwarningAsError=true`) across [`bench/verify/vlm/VlmArenaProofs.lean`](../bench/verify/vlm/VlmArenaProofs.lean) (14 theorems), `VlmGeometryProofs.lean` (15 theorems), and `diff_planner_check.lean` (25 theorems) proving static slab alignment, non-overlapping disjointness, admission soundness, macro-patch bijection lift from an assumed permutation and window-index bounds, M-RoPE coordinate bounds, production SigLIP alias capacity (`<= 120,422,400 B` for `B=1..16`), and `rfl` arena-plan parity. Paired with [`bench/verify/vlm/check_vlm_conformance.aln`](../bench/verify/vlm/check_vlm_conformance.aln) (75/75 executable Pure-Alien arena, smart-resize, O(M)-time O(1)-space closed-form NaViT bijection, video `(4096 1 1)` & overflow-guarded cardinality, binary32 video M-RoPE, and SigLIP alias fixtures), [`ext/ml/vlm/alien_vlm.aln`](../ext/ml/vlm/alien_vlm.aln), [`ext/ml/vlm/vlm_ffi.aln`](../ext/ml/vlm/vlm_ffi.aln) (ELF `.o` compilation, exact verification of all 10 C-ABI imports, and live C-ABI whitebox driver [`bench/verify/vlm/check_vlm_ffi.c`](../bench/verify/vlm/check_vlm_ffi.c) with OOM/bounds/negative-seed/negative-pointer checks), [`bench/verify/vlm/check_c11_plan.c`](../bench/verify/vlm/check_c11_plan.c) (56/56 live C11 checks using the single shared `vlm_compute_siglip_work_layout` in `vlm_arena_manifest.h` across `B=1, 6, 15, 16`), [`bench/verify/vlm/check_cuda_host.cu`](../bench/verify/vlm/check_cuda_host.cu) (101/101 GPU-free C++ CUDA-host whitebox checks under mock CUDA headers), and [`bench/verify/vlm/check_gate_z.c`](../bench/verify/vlm/check_gate_z.c) (multi-threaded TSan + NULL-next `rc=3` fail-closed checks for [`bench/ml/vlm/gate_z_preload.c`](../bench/ml/vlm/gate_z_preload.c)). Wired into `make verify-vlm` and `make verify`.
- **Gate S (Register Spills):** `0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads` across every kernel on both `sm_80` and `sm_90a`.
- **Gate M (`compute-sanitizer` 4-Tool Suite):** `memcheck = 0`, `racecheck = 0`, `initcheck = 0`, `synccheck = 0` errors on real `Qwen2.5-VL-7B-Instruct` and `SigLIP-SO400M-Patch14-384` weights.
- **Gate Z (Zero Steady-State Interposed CUDA Allocations):** `LD_PRELOAD` interposer (`bench/ml/vlm/gate_z_preload.c`) intercepts 8 explicit runtime and driver allocation entry points (`cudaMalloc`, `cudaMallocAsync`, `cudaMallocManaged`, `cudaHostAlloc`, `cudaMallocHost`, `cuMemAlloc_v2`, `cuMemCreate`, and `cuMemMap`). [`bench/ml/vlm/test_gate_z.cu`](../bench/ml/vlm/test_gate_z.cu) independently tests each of the 8 hooks in its positive control (`8/8` fired) and verifies zero calls across all 8 observed hooks (`dev=0, pin=0, drv=0`) during steady-state unseen-resolution Qwen2.5-VL-7B (`336x336`, `B=3`, stochastic top-p) and SigLIP `B=16` inference.
- **Gate N (HuggingFace Numerical Parity):** Verified live against PyTorch 2.11 + `transformers 5.27.1` via [`bench/ml/vlm/verify_parity.py`](../bench/ml/vlm/verify_parity.py) + [`bench/ml/vlm/test_vlm_parity.cu`](../bench/ml/vlm/test_vlm_parity.cu) (comparing 448x448 ViT, 224x448 asymmetric reverse-index ViT, prefill logits, matched-EOS raw greedy common-prefix + teacher-forced per-step argmax decode with `repetition_penalty=1.0`, and SigLIP B=1/B=16): Qwen2.5-VL-7B 448x448 logits `cos = 0.999693`, `rel_l2 = 0.029755`, `KL = 2.51e-5`; 448x448 ViT `cos = 0.997995`; 224x448 asymmetric ViT `cos = 0.999682`; 64-token greedy decode `common_prefix = 48/64`, teacher-forced per-step argmax `64/64` (`100.0%`); SigLIP `B=1` `cos = 0.999954`, `B=16` `cos = 0.999950`.
- **Hopper FA3 & FP8 Kernel Verification:** `bench/ml/vlm/test_h100_hopper.cu` (`make -C ext/ml/vlm hopper-tests`) requires `rc == 1` from `vlm_launch_sm90_fa3_bf16_strict` (no FA2 fallback, returning `[SKIP]` exit code `77` on pre-Hopper GPUs) across 14 varlen edge cases (comparing both segments, `causal in {0, 1}`, segment lengths `{4, 12, 16, 48, 64, 128, 1024}`), checks clean-vs-poisoned NaN V-isolation across adjacent segments and future causal rows, and checks the standalone Hopper FP8 E4M3 decode GEMV kernel (`vlm_sm90_fp8.cuh`) against BF16 GEMV on nonuniform signed weights and activations. Executed Wave 2 H100 hardware numbers (`cos = 0.999999` to `1.000000`, `max_abs <= 0.00195`, `0.000000` cross-segment NaN leakage, `1.08x..1.53x` FA3 speedup, `3.76` vs `6.29 ms/tok` FP8 vs BF16 decode GEMV ceiling) are recorded in [`bench/ml/vlm/results.json`](../bench/ml/vlm/results.json); the subsequent `sm_90a` cold causal `s_vnan` guard and expanded `test_h100_hopper.cu` checks are `0/0/0` spill compile-verified on `sm_90a` and skip-code verified (`77`) on `sm_80`.

## Benchmark Results: NVIDIA A100-SXM4-80GB (BF16)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/alien-vlm-a100-dark.svg">
  <img alt="AlienVLM A100-SXM4-80GB BF16 Serving Measurements" src="images/alien-vlm-a100-light.svg">
</picture>

Measured on A100-SXM4-80GB as **unranked serving-configuration measurements** (full JSON in `bench/ml/vlm/results.json`). Each engine runs in its own native serving boundary with distinct inputs, generation policies, and timing APIs rather than identical matched-work harnesses:
- **AlienVLM ([`bench/ml/vlm/bench_alien_vlm.cu`](../bench/ml/vlm/bench_alien_vlm.cu), invoked in interleaved `A1 -> B1 -> B2 -> A2` cuts by `run_a100_abba.py`):** Host `std::chrono::steady_clock` wall time from host RGB (`vlm_engine_encode_images` + `vlm_seq_alloc` + `vlm_engine_prefill` for TTFT, `vlm_engine_decode` with `ignore_eos=1` raw argmax for 63 decode tokens) using synthetic RGB frames and synthetic prompt IDs.
- **PyTorch 2.11 SDPA and `torch.compile` ([`bench/ml/vlm/run_a100_abba.py`](../bench/ml/vlm/run_a100_abba.py)):** Per-workload timing on preprocessed GPU tensors using HF processor tokenization: W1-W4 (Qwen2.5-VL-7B SDPA) use CUDA events on separate `max_new_tokens=1` TTFT and `max_new_tokens=64, min_new_tokens=64` E2E loops (where the recorded A100 run used stock `min_new_tokens=64` EOS masking and checkpoint default `repetition_penalty=1.05`; decode derived as `E2E_median - TTFT_median`); W5 (Qwen B=8 ViT SDPA) uses CUDA events; W6 (SigLIP B=1 and B=16 SDPA and `torch.compile`, encoder-only with no generation) uses `torch.cuda.synchronize()` + `time.perf_counter()` wall clock.
- **vLLM 0.35.0 ([`bench/ml/vlm/run_a100_vllm.py`](../bench/ml/vlm/run_a100_vllm.py)):** Separate uncached run from PIL inputs with `enable_prefix_caching=False`, `mm_processor_cache_gb=0`, and `ignore_eos=True`, measuring wall-clock `max_tokens=1` TTFT and `max_tokens=64` E2E on separate request loops and deriving decode latency as `E2E_median - TTFT_median`.

Reported unranked serving-configuration measurements (median across iterations):
- **W1 (Qwen2.5-VL-7B, 448x448, 64 tokens):** AlienVLM ViT `9.96 ms`, TTFT `42.75 ms`, Decode `103.1 tok/s` (`611.17 ms`), E2E `653.91 ms`; vLLM 0.35.0 TTFT `94.18 ms`, Decode `95.0 tok/s`, E2E `757.42 ms`; PyTorch 2.11 SDPA TTFT `125.83 ms`, Decode `22.1 tok/s`, E2E `2975.97 ms`.
- **W2 (Qwen2.5-VL-7B, 1024x1024, 64 tokens):** AlienVLM ViT `53.77 ms`, TTFT `179.77 ms`, Decode `101.0 tok/s`, E2E `803.47 ms`; vLLM 0.35.0 TTFT `199.17 ms`, Decode `94.6 tok/s`, E2E `865.24 ms`; PyTorch 2.11 SDPA TTFT `380.78 ms`, E2E `3100.35 ms`.
- **W3 (Qwen2.5-VL-7B, 1024x1536, 64 tokens):** AlienVLM ViT `77.68 ms`, TTFT `239.68 ms`, Decode `100.1 tok/s`, E2E `868.93 ms`; vLLM 0.35.0 TTFT `296.95 ms`, Decode `93.6 tok/s`, E2E `969.87 ms`; PyTorch 2.11 SDPA TTFT `521.41 ms`, E2E `3212.39 ms`.
- **W4 (Qwen2.5-VL-7B, 4x448 multi-image, 64 tokens):** AlienVLM ViT `31.16 ms`, TTFT `150.77 ms`, Decode `101.4 tok/s`, E2E `772.09 ms`; vLLM 0.35.0 TTFT `159.61 ms`, Decode `94.6 tok/s`, E2E `825.80 ms`; PyTorch 2.11 SDPA TTFT `323.83 ms`, E2E `3587.32 ms`.
- **W5 (Qwen2.5-VL-7B ViT B=8 @ 448x448):** AlienVLM `64.49 ms` (`124.1 img/s`); PyTorch 2.11 SDPA `334.43 ms` (`23.9 img/s`).
- **W6 (SigLIP-SO400M-384 + MAP Head):** At `B=1`, AlienVLM `6.27 ms` (`159.5 img/s`), `torch.compile` `9.42 ms` (`106.2 img/s`), PyTorch SDPA `18.50 ms` (`54.1 img/s`). At `B=16`, AlienVLM `68.47 ms` (`233.7 img/s`), `torch.compile` `69.82 ms` (`229.2 img/s`), PyTorch SDPA `82.96 ms` (`192.9 img/s`).

## Benchmark Results: NVIDIA H100-95GB HBM3 (Native `sm_90a`)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/alien-vlm-h100-dark.svg">
  <img alt="AlienVLM H100-95GB HBM3 Native sm_90a Results" src="images/alien-vlm-h100-light.svg">
</picture>

Measured on exclusive NVIDIA H100 (`cc 9.0`, `132` SMs, `232,448 B` opt-in SMEM, `95.07 GiB` HBM3, empirical D2D bandwidth `2,174.3 GB/s`, `cuBLASLt 131000`).

- **Native Hopper FA3 (3-Warpgroup WGMMA + Split-Box 128B-Swizzled TMA) vs `sm_90a`-Compiled FA2:** `S=286` `0.017 ms` (`1.08x`), `S=1054` `0.069 ms` (`115.3 TFLOPS`, `1.47x`), `S=1399` `0.093 ms` (`150.1 TFLOPS`, `1.52x`), `S=2065` `0.182 ms` (`168.0 TFLOPS`, `1.53x`).
- **Standalone Hopper FP8 E4M3 Decode GEMV Kernel vs BF16 Decode GEMV Kernel (`vlm_sm90_fp8.cuh` microbenchmark):** Across 7B decode shapes (`QKV`, `W_o`, `W_gu`, `W_down`, `lm_head`), FP8 reduces summed decode GEMV latency from `6.29 ms/tok` (`159.1 tok/s` ceiling, saturating `2,203 - 2,319 GB/s`) down to `3.76 ms/tok` (`265.9 tok/s` ceiling, `1.87x` on MLP `W_gu` and `1.93x` on `lm_head`).
- **End-to-End H100 BF16 Workloads:** W1 `448x448` ViT `4.40 ms`, TTFT `17.02 ms`, Decode `134.3 tok/s`, E2E `486.14 ms`; W2 `1024x1024` TTFT `60.98 ms`, E2E `537.25 ms`; W3 `1024x1536` TTFT `85.02 ms`, E2E `565.11 ms`; W4 `4x448` TTFT `50.38 ms`, E2E `524.92 ms`; W5 Qwen `B=8` ViT `24.56 ms` (`325.8 img/s`); W6 SigLIP `B=1` `3.25 ms` (`308.2 img/s`), `B=16` `25.95 ms` (`616.6 img/s`).

## Quick Start and Reproduction

```bash
# 1. Verify all 54 Init-only Lean 4 proofs, Pure-Alien control plane, live C11 conformance, and FFI ELF .o
make verify-vlm

# 2. Run the Pure-Alien control plane CLI
./build/alien-run --lib-dir lib ext/ml/vlm/alien_vlm.aln

# 3. Build the dual-arch (sm_80 + sm_90a) zero-spill CUDA library and test/benchmark binaries
make -C ext/ml/vlm tests
# Optional on Hopper (sm_90a): build standalone FA3 parity/sweep & FP8 E4M3 decode GEMV suite
make -C ext/ml/vlm hopper-tests

# 4. Run safety gates, zero-alloc gate, and W1..W6 benchmarks (pass local HF weight directories)
./bench/ml/vlm/test_vlm_gates ./models/Qwen2.5-VL-7B-Instruct ./models/siglip-so400m-patch14-384
LD_PRELOAD=./bench/ml/vlm/libgate_z_preload.so ./bench/ml/vlm/test_gate_z ./models/Qwen2.5-VL-7B-Instruct ./models/siglip-so400m-patch14-384
./bench/ml/vlm/bench_alien_vlm ./models/Qwen2.5-VL-7B-Instruct ./models/siglip-so400m-patch14-384
# On H100 (CC 9.0): reproduce 14/14 FA3 parity, NaN V-isolation, FA3 vs FA2 sweep & FP8 GEMV oracle/bench
./bench/ml/vlm/test_h100_hopper
```

See [ALIEN-VLM-DESIGN.md](ALIEN-VLM-DESIGN.md) for the full design specification, static arena byte ledgers, and hardware synchronization protocol.
