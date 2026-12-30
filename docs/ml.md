<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-ml-banner-light.svg">
    <img src="assets/alien-ml-banner-light.svg" alt="Alien-ML: Unified Verified Machine Learning Stack" width="440">
  </picture>
</p>

# Machine Learning with Alien (`ml`): Developer Guide

Modern ML engineering splits one problem across four incompatible worlds: Python for model authoring, C++ for tensor runtimes and allocators, CUDA C++ or Triton for GPU kernels, and C++/NCCL for distributed training.

That split produces hidden `.grad` mutation bugs, fragile graph-capture breaks, multi-minute kernel rebuilds, and silent collective deadlocks.

**Alien-ML (`ml`)** is an opt-in ML stack written in Alien that spans every tier in one pure, immutable S-expression language:

- **Live human code-review views**: renders high-level models, autograd, and distributed code as Python (`alien-render --lang py`), and low-level GPU kernels, PTX/FlashAttention-2, `deftile` DSL, and static GPU verifiers as C++20 (`alien-render --lang cpp`).
- **Zero core compiler bloat**: All ML code lives under [`lib/ml/`](../lib/ml/) and [`ext/ml/`](../ext/ml/). Core Alien (`src/xa_*.aln`), static ELF64 defaults, the Stage-2 == Stage-3 fixed point (the compiler compiling itself twice to byte-identical outputs), and core Lean 4 proofs stay untouched.
- **Zero LLVM, zero compile-time CUDA/NCCL SDK**:
  - Alien-S-GPU and [`ml.triton`](../lib/ml/triton.aln) (`deftile`) compile kernels directly to NVIDIA PTX 7.x (`sm_80` / `sm_90`, including `cp.async` and `mma.sync.aligned.m16n8k16`) or headerless C11.
  - The local runtime daemon loads `libcuda.so.1`, `libcublas.so.*`, and `libnccl.so.2` via `dlopen` at runtime.
- **One AST from Transformer blocks down to PTX**:
  - Pure graph construction (`--caps none`), higher-order reverse-mode autodiff, mixed precision (`bf16`/`f16`), automatic kernel fusion, and static SIMT barrier and 32-bank SMEM verification share one representation.
  - Backed by **625 Lean 4 machine-checked theorems** (`0 sorry`, zero skipped proof steps inside Lean: `209` extracted across `10` pure modules + `416` hand-modeled in [`bench/verify/ml/`](../bench/verify/ml/)), full-stack LLM serving & closed-loop online RLVR, and deadlock-safe multi-GPU collectives.

---

## Choose Your Track

- **PyTorch Developers** -> [Track 1: PyTorch Developers](#track-1-for-pytorch-developers) & [GPT-2, Llama-3 & LoRA](#huggingface-gpt-2-llama-3qwen-bpe-kv-cache-and-lora)
  - `nn` / `ops` (`F`) / `AdamW`, pure functional `value-and-grad` & `grad(grad(f))` on arbitrary PyTrees, HuggingFace GPT-2 & Llama-3/Qwen + BPE + KV-cache + LoRA, strict `.safetensors` interchange, and Python views via `alien-render --lang py`.
- **GPU Kernel Hackers**:
  - *Jump to*: [Track 2: GPU Kernel Hackers](internals/ml-internals.md#track-2-for-gpu-kernel-hackers), [Mixed Precision & FlashAttention-2](#mixed-precision-bf16f16-cublasgemmex-and-flashattention-2).
  - *More GPU sections*: [Certifying Tile GPU DSL](internals/ml-internals.md#certifying-triton-like-tile-gpu-dsl-mltriton--deftile), [NVIDIA A100 GPU Stack](internals/ml-internals.md#nvidia-a100-gpu-stack-1380-0-spill-ptx-kernels).
  - *Kernels & DSL*: Custom SIMT kernels (`Alien-S-GPU` / `defkernel`), FlashAttention-2 & `mma.sync`/`cp.async`, certifying `deftile` DSL + `ptxas`/`nvdisasm` auto-tuner, and C++20 views (`alien-render --lang cpp`).
  - *CUDA Runtime*: 161 PTX modules/variants (1,380 0-spill kernels via [`audit-all-ptx-sass.aln`](../tools/scripts/ptx/audit-all-ptx-sass.aln) & [`m10_ptx_hygiene_test.aln`](../tests/ml/gpu/m10_ptx_hygiene_test.aln)), cuBLASLt, CUDA Graphs, and multi-stream overlap.
- **Distributed Systems Engineers** -> [Track 3: Distributed Systems Engineers](#track-3-for-distributed-systems-engineers)
  - Effect-typed collectives (`!ml-dist`), preflight schedule agreement (`ERR_DIST_SCHEDULE_MISMATCH`), bounded fail-closed timeouts, authenticated TCP ring & `libnccl.so.2` (P2P, 1F1B, AllToAll, uneven collectives).
  - Transactional `BATCH_RUN` + `:donate`, DDP, ZeRO-1, FSDP (**2.16x lower `peak_bytes`**), 1D TP, `2x2` DPxTP, and 4-GPU sharded RecSys.
- **Verification & Performance Engineers**:
  - *Jump to*: [Full-Stack Verifiability](internals/ml-internals.md#full-stack-verifiability-and-turnkey-proof-certificates), [Performance & Benchmarks](#performance-engineering-and-measured-benchmarks), [Full-Stack Inference & Closed-Loop RLVR](#full-stack-inference-and-closed-loop-online-rlvr).
  - *Verification*: 625 Lean 4 machine-checked theorems (`0 sorry`, zero skipped proof steps inside Lean: `209` extracted across `10` pure modules + `416` hand-modeled in `bench/verify/ml/*.lean`).
  - *Testing & hardening*: 4-way GPU/PTX/C11 fuzzer, 20-DAG fusion TV, 33-op gradcheck, and TSan/ASan/UBSan/DST suites.
  - *Performance*: AVX-512F CPU microkernels, SHM-IPC quantized inference, and closed-loop online RLVR.
- **GPU Infrastructure / Ops** -> [Turnkey NVIDIA GPU Runbook](#turnkey-nvidia-gpu-runbook-sm_80)
  - Turnkey `sm_80+` silicon runbook, NCCL multi-GPU launch commands, runtime `INFO` telemetry, and honest certification boundary.

---

- **Low-Level Kernels, Tile DSL, A100/H100/B300 PTX Internals & Formal Proofs** -> **[`docs/internals/ml-internals.md`](internals/ml-internals.md)**

---

## Performance Engineering and Measured Benchmarks

### AlienTrain-GPU: Dual-Arch H100 (`sm_90a`) & A100 (`sm_80`) Training, LoRA & GRPO

Full architecture and proofs: **[`docs/designs/ml/alien-train-gpu-design.md`](designs/ml/alien-train-gpu-design.md)** (`77/77` Lean 4 proofs via `make verify-train`, `114/114` zero-spill kernels).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-train-h100-fp8-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-train-h100-fp8-light.svg"><img src="assets/bench/ml/ml-train-h100-fp8-light.svg" alt="AlienTrain-GPU H100 FP8 (sm_90a): 5/5 #1 vs PyTorch + torchao Float8" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-train-h100-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-train-h100-light.svg"><img src="assets/bench/ml/ml-train-h100-light.svg" alt="AlienTrain-GPU H100 (sm_90a): 5/5 #1 Throughput vs PyTorch" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-train-a100-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-train-a100-light.svg"><img src="assets/bench/ml/ml-train-a100-light.svg" alt="AlienTrain-GPU A100 (sm_80): Training and RL vs PyTorch" width="390"></picture>
</p>

- **NVIDIA H100 Native FP8 (`sm_90a`, `E4M3`/`E5M2`, `5/5 #1` vs `PyTorch 2.17 + torchao Float8 + torch.compile`, [`results_h100_fp8.json`](../bench/ml/train/results_h100_fp8.json)):**
  - `W1_1B_none` **59,307 tok/s** (**1.104x**, `17.9x` cold start, `-10.50 GiB` vs reserved / `-3.22 GiB` vs allocated) and `W1_1B_full` **53,787 tok/s** (**1.117x**, `+13.0%` vs BF16, `23.4x` cold start, `-9.05 GiB` vs reserved)
  - `W2_3B_full` **19,218 tok/s** (**1.220x**, `+25.3%` vs BF16, `23.4x` cold start, `-13.25 GiB` vs reserved / `-3.70 GiB` vs allocated)
  - `W3_8B_lora` **14,785 tok/s** (**1.222x**, `+32.3%` vs BF16, `-15.09 GiB` vs reserved) and `W4_8B_grpo` **12,815 tok/s** (**1.207x**, `+36.4%` vs BF16, `-16.11 GiB` vs reserved)
- **NVIDIA H100 (`sm_90a`, 95.1 GiB, `5/5 #1` vs `PyTorch 2.17 + torch.compile`, [`results_h100.json`](../bench/ml/train/results_h100.json)):**
  - `W1_1B_none` **49,218 tok/s** (**1.019x**, `29.2x` faster cold start, `-15.90 GiB` vs reserved / `-8.30 GiB` vs allocated) and `W1_1B_full` **47,613 tok/s** (**1.050x**, `28.4x` faster cold start, `-8.94 GiB` vs reserved)
  - `W2_3B_full` **15,333 tok/s** (**1.106x**, `36.0x` faster cold start, `-6.15 GiB` vs reserved / `-3.95 GiB` vs allocated)
  - `W3_8B_lora` **11,172 tok/s** (**1.108x**, `-15.31 GiB` vs reserved) and `W4_8B_grpo` **9,393 tok/s** (**1.114x**, `-17.29 GiB` vs reserved)
- **NVIDIA A100 (`sm_80`, 80.0 GiB, `5/5 #1` vs `PyTorch 2.11 + torch.compile`, 5-block ABBA/BAAB, [`results.json`](../bench/ml/train/results.json)):**
  - `W1_1B_none` **23,621 tok/s** (**1.030x** chunked / **1.015x** standard CE, `-13.98 GiB` NVML VRAM / `-8.11 GiB` vs allocated, `12.9x` faster empty-cache cold start) and `W1_1B_full` **20,065 tok/s** (**1.042x** chunked / **1.029x** standard CE, `-6.23 GiB` NVML VRAM, `14.0x` cold start)
  - `W2_3B_full` **7,068 tok/s** (**1.062x** chunked / **1.057x** standard CE, `-6.02 GiB` NVML VRAM / `-3.96 GiB` vs allocated, `18.7x` cold start), `W3_8B_lora` **4,497 tok/s** (**1.099x**, `-15.79 GiB` NVML VRAM), and `W4_8B_grpo` **3,609 tok/s** (**1.095x**, `-17.77 GiB` NVML VRAM)

Alien-ML's C11 CPU runtime ([`ext/ml/rt_ops.h`](../ext/ml/rt_ops.h), [`ext/ml/alien_ml_rt.c`](../ext/ml/alien_ml_rt.c)) and compiler passes (`lib/ml/{cpu_emit,bpe,flash_attn,fuse,runtime}.aln`) pair AVX-512F and AVX2/F16C microkernels with inline batched RPC, fast strided copies, vectorized fusion codegen, and byte-preserving `CONCAT2` KV-cache updates.

### Measured CPU Benchmarks (AMD EPYC Genoa AVX-512F)

Memory columns below report two different metrics: Alien-ML `peak_bytes` is the daemon tensor-pool peak, whereas PyTorch reports full-process RSS.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-1-light.svg"><img src="assets/bench/ml/ml-1-light.svg" alt="Alien-ML vs PyTorch CPU: Core Ops and Training (ms)" width="390"></picture>
</p>

<!-- BENCH:ML_BENCH_SUMMARY:START -->
- **Graph compile (AMD EPYC-Genoa Processor, 8 threads, 0 leaked handles):** Compiles graph plans **1,715x-23,612x faster** than PyTorch `2.16.0+cpu` (**0.032-0.142 ms** vs 55.6-3,344 ms).
- **GEMM & fused blocks:** Runs `256x256` GEMM **2.52x faster** (**1,071 GF/s** vs 426 GF/s) and fused RMSNorm+GELU **2.11x faster** (**0.013 ms** vs 0.028 ms).
- **Training & KV decode:** Runs MiniGPT training step **2.73x faster** (**1.40 ms** vs 3.84 ms) and GPT-2 KV decode **2.35x faster** (**0.097 ms/tok** vs 0.227 ms/tok).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

- [Graph-compile times](../bench/ml/results/cpu/results.json), Alien vs PyTorch:
  - Median plan: `0.032 ms` vs `55.6 ms`.
  - Cold first plan: `0.087 ms` vs `834.8 ms`.
  - Fused block: `0.142 ms` vs `3,344 ms`.

<details>
<summary>Full Alien-ML CPU & quantized inference benchmark tables</summary>

<!-- BENCH:ML_BENCH_TABLE:START -->
#### Alien-ML vs. PyTorch (`2.16.0+cpu`) (CPU Training, Fusion & Graph Compilation)

- **`gemm_f32_256` (single):**
  - **Alien-ML:** **0.031 ms (1071 GF/s)**
  - **PyTorch (`2.16.0+cpu`):** 0.079 ms (426 GF/s)
  - **Comparison:** **2.52x faster single**
  - **Alien-ML tensor-pool peak:** 6.00 MiB
  - **PyTorch process RSS:** 245.2 MiB
- **`gemm_f32_256` (batch-8):**
  - **Alien-ML:** **0.194 ms (1385 GF/s)**
  - **PyTorch (`2.16.0+cpu`):** 0.481 ms (558 GF/s)
  - **Comparison:** **2.48x faster batch-8**
  - **Alien-ML tensor-pool peak:** 6.00 MiB
  - **PyTorch process RSS:** 245.2 MiB
- **`fused_rmsnorm_gelu_block` (eager, unfused):**
  - **Alien-ML:** **0.054 ms**
  - **PyTorch (`2.16.0+cpu`):** 0.100 ms
  - **Comparison:** **1.86x faster eager**
  - **Alien-ML tensor-pool peak:** 0.44 MiB
  - **PyTorch process RSS:** 493.4 MiB
- **`fused_rmsnorm_gelu_block` (fused):**
  - **Alien-ML:** **0.013 ms** (29 -> 1 launches)
  - **PyTorch (`2.16.0+cpu`):** 0.028 ms
  - **Comparison:** **2.11x faster fused**
  - **Alien-ML tensor-pool peak:** 0.44 MiB
  - **PyTorch process RSS:** 493.4 MiB
- **`fused_rmsnorm_gelu_block` (graph compile):**
  - **Alien-ML:** **0.142 ms**
  - **PyTorch (`2.16.0+cpu`):** 3,344 ms
  - **Comparison:** **23,612x faster**
  - **Alien-ML tensor-pool peak:** 0.44 MiB
  - **PyTorch process RSS:** 493.4 MiB
- **`cold_compile_plan` (1st):**
  - **Alien-ML:** **0.087 ms**
  - **PyTorch (`2.16.0+cpu`):** 834.8 ms
  - **Comparison:** **9,634x faster**
  - **Alien-ML tensor-pool peak:** 0 B
  - **PyTorch process RSS:** 498.5 MiB
- **`cold_compile_plan` (median):**
  - **Alien-ML:** **0.032 ms**
  - **PyTorch (`2.16.0+cpu`):** 55.6 ms
  - **Comparison:** **1,715x faster**
  - **Alien-ML tensor-pool peak:** 0 B
  - **PyTorch process RSS:** 498.5 MiB
- **`gpt2_kv_decode` (16 tok):**
  - **Alien-ML:** **0.097 ms/tok (10,327 tok/s)**
  - **PyTorch (`2.16.0+cpu`):** 0.227 ms/tok (4,398 tok/s)
  - **Comparison:** **2.35x faster** (1.59x vs recompute)
  - **Alien-ML tensor-pool peak:** 0.51 MiB
  - **PyTorch process RSS:** 493.4 MiB
- **`minigpt_step_small` (64 tok/step):**
  - **Alien-ML:** **1.40 ms (45,560 tok/s)**
  - **PyTorch (`2.16.0+cpu`):** 3.84 ms (16,682 tok/s)
  - **Comparison:** **2.73x faster**
  - **Alien-ML tensor-pool peak:** 2.63 MiB
  - **PyTorch process RSS:** 386.9 MiB

*Memory note: `Alien-ML tensor-pool peak` measures the daemon tensor-pool allocator peak, while `PyTorch process RSS` measures full-process `ru_maxrss`; they measure different quantities and are not a like-for-like comparison.*

#### Alien-ML Quantized Inference, Radix Prefix Cache & CoW Fork (`llama`, 2L / `d=128`)

- **FP32:**
  - **TTFT:** 0.15 ms
  - **TPOT:** 0.04 ms
  - **Decode:** 28,403 tok/s
  - **Weights:** 1,152 KiB
  - **Compression:** 1.00x
  - **Notes:** Baseline weights
- **Q8_0:**
  - **TTFT:** 0.15 ms
  - **TPOT:** 0.03 ms
  - **Decode:** 35,213 tok/s
  - **Weights:** 296 KiB
  - **Compression:** 3.89x
  - **Notes:** 74% smaller linear weights
- **Q8_VNNI:**
  - **TTFT:** 0.13 ms
  - **TPOT:** 0.02 ms
  - **Decode:** **40,754 tok/s**
  - **Weights:** 296 KiB
  - **Compression:** 3.89x
  - **Notes:** AVX-512 VNNI int8 path
- **Q4_G32:**
  - **TTFT:** 0.16 ms
  - **TPOT:** 0.03 ms
  - **Decode:** 32,437 tok/s
  - **Weights:** **180 KiB**
  - **Compression:** **6.40x**
  - **Notes:** 84% smaller linear weights
- **Radix Prefix Cache (32-tok prefix):**
  - **Cold TTFT:** 0.57 ms
  - **Warm TTFT:** **0.07 ms**
  - **Speedup:** **7.56x faster**
  - **Notes:** 87% lower warm TTFT
- **CoW Fork Rollouts (4x8 tok, 23 shared):**
  - **Independent:** 1.40 ms
  - **Fork:** **1.05 ms**
  - **Speedup:** **1.34x faster**
  - **Notes:** Copy-on-write KV sharing
- **Speculative Decode (Q4 draft `k=4` -> FP32):**
  - **Speculative:** **0.53 ms** (12 tok)
  - **FP32 ref:** 0.58 ms
  - **Speedup:** **1.10x faster**
  - **Notes:** Exact speculative-decode parity verified

- **Host:** `AMD EPYC-Genoa Processor` (`8` threads, per-mode median of `5` runs, fork median of `5` trials; radix/spec rows are single-trial, provenance in `bench/ml/results/cpu/results.json`)
- **Peak inference tensor pool:** `6.94 MiB`
- **Active handles after all benchmarks:** `0` (0 leaks)
<!-- BENCH:ML_BENCH_TABLE:END -->

</details>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-inf-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-inf-1-light.svg"><img src="assets/bench/ml/ml-inf-1-light.svg" alt="Alien-ML Quantized Decode by Mode" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-inf-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-inf-2-light.svg"><img src="assets/bench/ml/ml-inf-2-light.svg" alt="Alien-ML Quantized Weights, Prefix Cache and CoW Fork" width="390"></picture>
</p>

<!-- BENCH:ML_INFER_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, per-mode median of `5` trials, fork median of `5` trials; radix/spec rows are single-trial, `0` leaked handles), in quantized inference (Alien-only settings), Alien-ML:

- shrinks linear weights by **6.4x** with `Q4_G32` (`180 KiB` vs `1,152 KiB`).
- accelerates warm TTFT by **7.56x** with radix prefix caching (`0.07` vs `0.57 ms`).
- speeds up CoW fork rollouts by **1.34x** (`1.05` vs `1.40 ms`).
<!-- BENCH:ML_INFER_SUMMARY:END -->

### Scale CPU LLM Inference Scorecard (192-vCPU AMD EPYC-Genoa)

Across Llama-3.2 `1B` and `3B` at `8` and `16` threads on a shared 192-vCPU AMD EPYC-Genoa host (`prompt_len=32`, `max_new=16`, `5` reps, PyTorch `2.16.0+cpu`, full-vocab `128,256` `FP32` and `BF16` parity PASS, `active_handles == 0`; raw JSON with exact `git_commit` and `host_loadavg` provenance: [`bench/ml/results/results_scale.json`](../bench/ml/results/results_scale.json)):

- **Matched-precision LLM scorecard (`FP32`, `BF16`, `Q8_VNNI` W8A8, same-precision continuous batching):** **118 / 120 Alien wins (`98.3%`, 0 noise-band, 2 losses)** vs PyTorch oneDNN and `torch.compile`, sweeping **32/32 (`100%`)** of all `B=4` continuous-batch cells (**1.16x-2.62x**), `FP32` (`16/16`), and `BF16` (`24/24`).
- **Weight-only LLM scorecard (`Q4_G32` W4A32 and `Q8_0` W8A32 vs PyTorch W8A8 `int8` / `int8_onednn_head`, reported separately):** **26 / 32 Alien wins (`81.3%`)**, with `Q4_G32` winning **15/16** and `Q8_0` winning **11/16** (`Q8_0` wins `1B 16T` TTFT/TPOT and `3B 16T` TPOT; matched `Q8_VNNI` W8A8 wins **15/16**).
- **Unified RecSys CPU suite (`8` threads):** **39 / 39 live Alien wins (`100%` sweep)** (`tbe_v2` `7/7` **2.19x-16.34x**, `hstu_and_dlrm_dot` `24/24` **3.53x-93.43x**, `flash_hstu_ranker` `4/4` **2.15x-8.91x**, and `bf16_gemm` `4/4` **1.04x-1.21x**, up to **2,607 GFLOP/s**).
- **`BF16` B=1 (vs strongest PyTorch arm: `bf16` eager, `bf16_onednn`, or `compile_bf16`)**:
  - `1B 8T`: `38.89 ms` TTFT (**1.66x** vs `64.62 ms` `bf16_onednn`), `12.16 ms` TPOT (**1.89x** vs `22.95 ms` `bf16_onednn`).
  - `1B 16T`: `28.98 ms` TTFT (**1.53x** vs `44.39 ms` `compile_bf16`), `11.06 ms` TPOT (**1.84x** vs `20.41 ms` `compile_bf16`).
  - `3B 8T`: `120.15 ms` TTFT (**1.38x** vs `166.33 ms` `compile_bf16`), `38.70 ms` TPOT (**1.36x** vs `52.67 ms` `compile_bf16`).
  - `3B 16T`: `86.23 ms` TTFT (**1.28x** vs `110.10 ms` `compile_bf16`), `30.83 ms` TPOT (**1.39x** vs `42.77 ms` `bf16` eager).
- **`Q8_VNNI` & `Q4_G32` B=1**:
  - `3B 8T Q8_VNNI`: `66.32 ms` TTFT / `36.97 ms` TPOT (**2.26x** / **2.43x** vs PyTorch `int8`; **1.56x** / **1.09x** vs `int8_onednn_head`).
  - `1B 8T Q4_G32`: `44.2 tok/s` (`37.15 ms` TTFT / `22.60 ms` TPOT).
  - `1B 16T Q4_G32`: `90.1 tok/s` (`20.05 ms` TTFT / `11.10 ms` TPOT).
  - `3B 16T Q4_G32`: `27.7 tok/s` (`59.99 ms` TTFT / `36.10 ms` TPOT).
- **`B=4` continuous batching (`32/32`, `100%` sweep)**:
  - `1B 8T BF16`: **240.8** vs `92.0` oneDNN (**2.62x**) / `96.9 tok/s` compile (**2.48x**).
  - `1B 16T BF16`: **263.0** vs `104.2` oneDNN (**2.52x**) / `130.9 tok/s` compile (**2.01x**).
  - `1B 16T INT8`: **313.5** vs `164.3 tok/s` (**1.91x**).
  - `3B 8T BF16`: **90.0** vs `38.2` oneDNN (**2.35x**) / `38.1 tok/s` compile (**2.36x**).
  - `3B 16T INT8`: **139.4** vs `94.1 tok/s` (**1.48x**).
  - `3B 16T BF16`: **114.9** vs `56.3` oneDNN (**2.04x**) / `48.8 tok/s` compile (**2.36x**).
- **Lossless CPU speculative decoding on synthetic Llama-3.2-shaped weights (`k=4`, `exact_parity=true`, cold KV reset, 5 steady-state warmups, median of 5 interleaved reps vs shared single-call persistent-pool FP32 ref `k_draft=0` via [`lib/ml/serve_mods/spec_fast.aln`](../lib/ml/serve_mods/spec_fast.aln))**:
  - `1B 16T ggml_q8_0 -> fp32`:
    - Speedup: **1.24x** (`299.8` vs `372.7 ms`).
    - Acceptance: `11/13` draft tokens.
  - `1B 8T ggml_q8_0 -> fp32`:
    - Speedup: **1.07x** (`339.2` vs `362.5 ms`).
    - Acceptance: `11/13` draft tokens.
  - `3B 16T ggml_q8_0 -> fp32`:
    - Speedup: **1.15x** (`722.7` vs `831.4 ms`).
    - Acceptance: `8/13` draft tokens.
  - `3B 8T ggml_q8_0 -> fp32` (Active WIP):
    - Speedup: `0.94x` (`1,061.6` vs `997.2 ms`).
    - Acceptance: `8/13` draft tokens.
  - `1B 16T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.74x` (`506.4` vs `372.7 ms`).
    - Acceptance: `1/6` draft tokens (rate-gated backoff).
  - `1B 8T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.77x` (`468.9` vs `362.5 ms`).
    - Acceptance: `1/6` draft tokens (rate-gated backoff).
  - `3B 16T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.93x` (`891.1` vs `831.4 ms`).
    - Acceptance: `0/5` draft tokens (rate-gated backoff).
  - `3B 8T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.77x` (`1,296.6` vs `997.2 ms`).
    - Acceptance: `0/5` draft tokens (rate-gated backoff).
- **Compact 2-layer speculative decode smoke ([`bench/ml/results/cpu/results.json`](../bench/ml/results/cpu/results.json), single timed trial after 1 warmup)**:
  - `q4_g32 -> fp32`: **1.10x** (**0.53** vs `0.58 ms`, `exact_parity=true`).
- **Trailing & noise-band cells (Active WIP, optimization in progress)**:
  - Matched-precision (`2` losses, `0` noise-band out of `120`): `1B 8T` CB `B=1 int8` decode (`32.90` vs `37.59 tok/s`, `0.88x`) and `1B 16T` `q8_vnni` B=1 TPOT vs `int8_onednn_head` (`17.69` vs `16.66 ms`, `0.94x`).
  - Weight-only (`6` losses out of `32`, `W8A32`/`W4A32` vs PyTorch W8A8; matched `Q8_VNNI` W8A8 wins `15/16`): `1B 8T q8_0` TTFT (`57.53` vs `45.37 ms`), `1B 8T q4_g32` TPOT (`22.60` vs `21.10 ms`), `3B 8T q8_0` TTFT (`156.16` vs `149.67`/`103.74 ms`) & TPOT (`45.96` vs `40.47 ms`), and `3B 16T q8_0` TTFT (`87.38` vs `84.58 ms`).

Additional verified CPU microkernel, compiler, and RecSys capabilities:

- **Portable Audio, Vision & Attention CPU Ops ([`ext/ml/rt_cpu_pr1_ops.h`](../ext/ml/rt_cpu_pr1_ops.h), [`lib/ml/plan_mods/ops_cpu_fuse.aln`](../lib/ml/plan_mods/ops_cpu_fuse.aln), [`bench/ml/results/results_cpu_pr1_ops.json`](../bench/ml/results/results_cpu_pr1_ops.json))**:
  - Compute kernels (`t-istft`, `t-conv1d`, `t-conv2d`, `t-conv-transpose2d`, `t-sdpa` with causal/bias support, and `t-rope-interleaved`) dispatch AVX-512 via runtime CPUID on portable builds.
  - `t-pad-1d` and `t-pad-2d` use multi-threaded `memcpy`, fill, and reflect loops, and `.safetensors` snapshot loading uses parallel `pread(2)` I/O.
  - Alien beats PyTorch CPU across all 23 matched 8-thread EPYC-Genoa cells (`1.04x` to `12.97x` faster).
  - Alien beats matched 8-thread SciPy `istft` (`scipy.fft.set_workers(8)`) across all 4 sizes (`11.65x` to `24.82x` faster).
  - f64 iSTFT verified relative L2 error: `<= 5.1e-16`.
  - f64 iSTFT verified max absolute error: `<= 2.3e-15`.
  - f32 ML ops verified relative L2 error: `<= 1.45e-6`.
  - f32 ML ops verified max absolute error: `<= 1.2e-5`.
  - Pad, RoPE, and `.safetensors` snapshot loads match reference outputs with `0.0` elementwise error.
- **AVX2/F16C Mixed-Precision & Decode Kernels (`ext/ml/rt_ops.h`)**:
  - Cuts latency by `-88.3%` on FP16 GEMM, `-74.3%` on BF16 GEMM, `-76.6%` on FP32 decode projection, and `-93.9%` on scalar broadcast while preserving exhaustive bit-exact `f16`/`bf16` parity.
- **Compiler & Tokenizer Optimizations**: `-57.4%` BPE encoding latency via merge-rank edge caching ([`lib/ml/bpe.aln`](../lib/ml/bpe.aln)) and `-21.5%` FlashAttention-2 forward time via clipped tile bounds ([`lib/ml/plan_mods/flash_attn.aln`](../lib/ml/plan_mods/flash_attn.aln)).
- **RecSys & DLRM Stack ([`lib/ml/recsys.aln`](../lib/ml/recsys.aln), [`examples/ml/train_dlrm.aln`](../examples/ml/train_dlrm.aln), [`tests/ml/recsys/m9_recsys_dlrm_test.aln`](../tests/ml/recsys/m9_recsys_dlrm_test.aln))**:
  - Variable-length jagged `EmbeddingBag` / `EmbeddingBagCollection` with reverse-mode AD, numerically stable `BCEWithLogitsLoss`, Normalized Entropy (NE), and Low-Rank DCN.
  - `RowWiseAdagrad`, `Adagrad`, coupled-L2 `Adam`, DLRM, Two-Tower ESR, and a verified Alien-S-GPU `EmbeddingBag` PTX kernel.

Reproduce the full CPU/GPU benchmark comparison directly via the pure Alien runner (writing [`bench/ml/results/cpu/results.json`](../bench/ml/results/cpu/results.json) with quantized inference results):

```bash
./build/alien-run bench/ml/run_bench.aln --backend auto --threads 8 --iters 20 --warmup 5 --out-json bench/ml/results/cpu/results.json --with-infer
```

---

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-a100-1-light.svg"><img src="assets/bench/ml/ml-a100-1-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-a100-2-light.svg"><img src="assets/bench/ml/ml-a100-2-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Prefill S=512 (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-h100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-h100-1-light.svg"><img src="assets/bench/ml/ml-h100-1-light.svg" alt="Alien-ML on NVIDIA H100 Hopper" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-b300-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-b300-1-light.svg"><img src="assets/bench/ml/ml-b300-1-light.svg" alt="Alien-ML on NVIDIA B300 Blackwell" width="390"></picture>
</p>

- **GPU Serving, Training & Ecosystem Highlights:**
  - **4xB300 Blackwell & 2xH100 Hopper:** **1.95x-2.04x** TP4 70B (`3,191 tok/s`), **1.37x** TP4 405B, **1.15x-1.29x** 2xH100 TP2 (`1,682 tok/s` FP8), and **1.54x** 8xA100 70B TP8 (full 1,380-kernel A100/H100/B300 breakdown in **[`ml-internals.md`](internals/ml-internals.md#nvidia-a100-gpu-stack-1380-0-spill-ptx-kernels)**).
  - **Dedicated Pure-OSS Serving & Decoding:** **[`AlienServe`](ml/ml-serve.md)** (`24/24` core & AWQ W4A16 workloads at or above parity vs `vLLM` / `SGLang`: `18` wins, `6` within `+/-1%`, `0` below; `3.5 MiB` single binary, Hopper WGMMA `477.5 TFLOPS`), **[`AlienEmbed`](ml/ml-embed.md)** (`1.19x-4.89x` over `vLLM` / PyTorch at `3.9x-43x` less HBM), and **[`AlienFSM`](ml/ml-fsm.md)** (`0.151-0.220 us` native fill, `6.7x-247x` faster than `xgrammar` / `llguidance`, up to `1.30x` C++20).


---

## 60-Second Quickstart

The examples in this guide come from six runnable scripts in [`examples/ml/guide/`](../examples/ml/guide/) plus five end-to-end showcases in [`examples/ml/`](../examples/ml/). Run them from the repository root with the Alien toolchain already built:

- **Typing & host requirements**: Use default gradual typing (`lib/ml/` is not yet `--strict-types` compatible). Daemon-backed examples need a C11 compiler (`cc`, `gcc`, or `clang`); the CPU path needs no CUDA SDK or GPU.
- **Excerpts & views**: Python and C++20 renderings are code-review views, not standalone programs. Excerpts below omit imports and helpers; run the linked scripts directly.
- **PTX check**: The separate [DDP training showcase](../examples/ml/train_ddp_minigpt.aln) always parses its generated PTX with Alien and runs NVIDIA `ptxas` only when the assembler is available.

```bash
# Run any guide example directly (compiles to native ELF64 and runs)
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_01_minigpt.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_03_custom_kernel.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_04_fusion.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_05_distributed.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_06_cuda_gpu.aln --run main

# Render high-level ML files as idiomatic Python
./build/alien-render --lang py --file examples/ml/guide/guide_01_minigpt.aln

# Render low-level GPU kernels & verifiers as idiomatic C++20
./build/alien-render --lang cpp --file examples/ml/guide/guide_03_custom_kernel.aln
./build/alien-render --lang cpp --file lib/ml/plan_mods/flash_attn.aln
```

`auto` keeps this quickstart usable on a CPU-only host. In the example outputs below, the compiler's build line and the native runner's printed return value (`0` for the daemon-backed scripts) are omitted.

Pure modules (autograd, layers, optimizer math, kernel parser/verifier, SIMT simulator, PTX emitter) compile with zero capabilities (`--caps none`):

```bash
./build/alien -O1 --caps none --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
# -> "loss=0.7584502100944519 d2(x^3)=15.0 nested_tag=2.0 GUIDE_02_OK"
```

---

## Streaming Parquet and Arrow IPC on CPU

Use [`ml.parquet_rt`](../lib/ml/train_mods/parquet_rt.aln) to open an immutable,
regular file with `columnar-open!`. Build a plan with
[`ml.parquet`](../lib/ml/train_mods/parquet.aln)'s `columnar-plan` against the
returned schema. A plan can combine raw numeric tensors, a packed f32 dense
matrix with optional FeatPrep transforms, and i64 CSR bags with optional
modulo or hashing. Outputs are daemon-backed and require no Python or
intermediate export.

Call `columnar-read-batch!` with an absolute row cursor. Advance by the returned
row count, not the requested size: physical groups and Parquet's 65,536-row
ceiling can produce a short batch. A zero-row batch is EOF. Release
batches with `columnar-free-batch!` or in a daemon epoch, then close the reader
with `columnar-close!`. [`ml.trainer`](../lib/ml/train_mods/trainer.aln)'s
`columnar-dataloader-open` wraps this sequence for train/eval and resumes from
the checkpoint's absolute row cursor without converting to ALNDATA1.

Supported inputs are Parquet PLAIN or dictionary pages (uncompressed or
Snappy) and uncompressed Arrow IPC V4/V5 files or streams without dictionaries.
Supported projections use signed numeric or byte/string leaves, including
one-level lists for CSR. Unsigned leaves and null scalar values or list items
are not projectable. Null lists with empty spans produce empty bags. Large
Parquet row groups are read in windows, with byte-limited prefetch for lists
and strings. See the runtime client module for page, batch, and memory limits.
Do not modify input files while a reader is open.

## Architecture at a Glance: PyTorch + Triton + NCCL vs. Alien-ML

```text
  Tier 4: Distributed Training (dist.aln)
    DDP | ZeRO-1 | Layer-Level FSDP | 1D Tensor Parallel | 2x2 DPxTP
    Effect-ordered collectives (!ml-dist) + preflight schedule agreement
         |
  Tier 3: Model & Optimizer Layer (nn.aln, optim.aln, ckpt.aln)
    Pure PyTrees | MiniGPT, RMSNorm, SwiGLU, RoPE, CausalSDPA | AdamW | .safetensors
         |
  Tier 2: Pure Tensor Graph, Reverse-Mode AD & Auto-Fusion (tensor, ops, autograd, graph, fuse)
    120-bit node IDs | TagLeaf higher-order AD | Pointwise + Row-Reduction Fusion
         |
  Tier 1: Host-Device Runtime Bridge (runtime.aln + ext/ml/alien_ml_rt.c)
    0600 AF_UNIX daemon | Generation-tagged handles | Transactional BATCH_RUN & :donate
    Runtime dlopen: libcuda.so.1 (PrimaryCtx + async stream), libcublas, libnccl.so.2
         |
  Tier 0: Alien-S-GPU Kernel Compiler & Verifier (gpu_fe, gpu_verify, simt_sim, ptx_emit, ptx_interp, cpu_emit)
    Static uniformity & :alias checks -> SIMT Race Simulator | Direct PTX 7.x | C11 CPU
```

### Honest Comparison

- **Language Surface**:
  - *PyTorch + Triton + NCCL*: Python + C++/ATen + Triton/CUDA C++ + NCCL.
  - *Alien-ML (`ml`)*: One language (Alien S-expr), with live `alien-render --lang py` (high-level ML) and `alien-render --lang cpp` (low-level GPU) views for code review.
- **Graph Capture & Autodiff**:
  - *PyTorch + Triton + NCCL*: Eager mutation (`.grad`, `zero_grad()`); `torch.compile` traces Python bytecode and can hit graph breaks.
  - *Alien-ML (`ml`)*: Pure immutable DAGs (`--caps none`), a single explicit `ml-run!` boundary, and invocation-scoped `TagLeaf` AD handling higher-order `grad(grad(f))` and nested closures without perturbation confusion.
- **Custom GPU Kernels**:
  - *PyTorch + Triton + NCCL*: Triton (Python DSL -> MLIR -> LLVM -> PTX) or CUDA C++ (`nvcc`).
  - *Alien-ML (`ml`)*: `Alien-S-GPU` (`defkernel`), `air_ptx`, and certifying Triton-like `deftile` DSL -> structured GPU-IR -> direct PTX 7.0/7.8 (`cp.async` + `mma.sync.aligned.m16n8k16`, zero LLVM, zero `nvcc`), plus deterministic SIMT race sim and C11 CPU backend.
- **Static Kernel Safety**:
  - *PyTorch + Triton + NCCL*: Runtime illegal-memory-access / silent warp deadlock on divergent `bar.sync`.
  - *Alien-ML (`ml`)*: Compile-time control-dependence uniformity verifier, 32-bank static SMEM analyzer ([`gpu_bank_check.aln`](../lib/ml/gpu_mods/gpu_bank_check.aln)), `cp.async` drain checks, `:alias` RMW checks, and non-trapping `_err_flag` fault model.
  - *Formal Proofs*: Backed by **625 Lean 4 machine-checked theorems** (`0 sorry`, zero skipped proof steps inside Lean: `209` extracted across `10` pure modules + `416` hand-modeled).
- **Distributed Safety**:
  - *PyTorch + Triton + NCCL*: Collective mismatch or rank drop commonly hangs until NCCL watchdog timeout.
  - *Alien-ML (`ml`)*: Preflight schedule digest rejects mismatches immediately (`ERR_DIST_SCHEDULE_MISMATCH`); bounded `poll()` deadlines; auth-token TCP ring; fail-closed `ERR_DIST_GROUP_ABORTED`.
- **Buffer Reuse & Memory Safety**:
  - *PyTorch + Triton + NCCL*: Caching allocator + manual `del`/in-place ops (aliasing hazards).
  - *Alien-ML (`ml`)*: Whole-graph `:donate` liveness analysis + `pytree_uniq` static/dynamic linear ownership (`ERR_DOUBLE_DONATE`, `ERR_ALIAS_LIVE_INPUT`, `ERR_USE_AFTER_DONATE`) + generation-tagged handles (`ERR_STALE_HANDLE`) + `with-ml-epoch` deterministic cleanup + transactional rollback.
- **Weight Interchange**:
  - *PyTorch + Triton + NCCL*: Native `.safetensors`, HuggingFace Hub, massive pretrained ecosystem.
  - *Alien-ML (`ml`)*: Strict `.safetensors` read/write (duplicate-key & overlap rejecting, `"__metadata__"` compatible with PyTorch/HF), HuggingFace GPT-2 & Llama-3/Qwen loaders, byte-level BPE, KV-cache, and LoRA.
- **Ecosystem & Maturity (Honest Trade-off)**:
  - *PyTorch + Triton + NCCL*: Production-hardened across thousands of models, FlashAttention-3, FP8/FP4 Tensor Cores, multi-node RDMA/InfiniBand.
  - *Alien-ML (`ml`)*:
    - Active GPU stack: `f32`/`f64` + `bf16`/`f16` mixed precision (`cublasGemmEx`/`cuBLASLt` +
      `mma.sync.aligned.m16n8k16`), native-BSHD FlashAttention-2, Hopper `sm_90a` WGMMA+TMA FA3, Blackwell
      `sm_100`/`sm_103` native `tcgen05` FlashAttention-4 (BF16 fwd/bwd + E4M3 FP8 fwd, disable via
      `ALIEN_ML_FA4_SM100=0`), cuBLASLt FP4/FP8, NVSwitch-5 `multimem` one-shot collectives, GPU
      PagedAttention & W4A16/W8A16 MMA / Turbo GEMV, fused `ROPE_PAGED_KV_WRITE`, CUDA Graphs, 4xA100 P2P
      IPC / Host-SHM DDIO + NCCL TP/FSDP, and DLPack CPU offload.
    - AVX-512F/BF16/VNNI CPU microkernels (`113/120` clear matched-precision and `27/32` weight-only Genoa scale CPU wins, `35/39` live RecSys CPU wins, `60/0/0` A100-80GB Llama-3 inference), plus full LLM serving and closed-loop online RLVR.
    - Single-GPU A100-80GB LLM pre-training ([`bench/ml/results_archive/results_a100_train.json`](../bench/ml/results_archive/results_a100_train.json)): **1.053x-1.262x** faster across all 8 cells (**8/8** parity-verified wins vs PyTorch `torch.compile max-autotune-no-cudagraphs` + CUDA Graph + fused AdamW):
      - **`gpt-f32` (`EFFICIENT_ATTENTION` SDPA):** **1.053x** faster (`123.55 ms`, `85.1%` MFU vs same-host PyTorch `2.8.0+cu128` `130.05 ms`; `1.033x` vs retained PyTorch `2.15`, `3/3` exact FP32 reps PASS).
      - **7 retained BF16 cells (vs PyTorch `2.15.0+cu132`, FlashAttention-2):** **`1.089x-1.262x`** faster (`21/21` BF16 reps passing closed-loop, FP64-gold, matched-state step-5, and FP64 AdamW parity).
    - 4xB300 shared-weight CP=4 + DP=4 BF16 training passes strict loss (`<= 1%`) and grad-norm (`<= 5%`) parity.
    - Multi-node IB RDMA remains open work (Hopper `sm_90a` WGMMA+TMA, Blackwell `sm_100`/`sm_103` `tcgen05` FA4 + FP4 + `multimem`, 4-stage SW128 RecSys pipeline, and cuBLASLt FP8 are landed in [`lib/ml/cuda_ops_mods/cuda_sm90a_wgmma.aln`](../lib/ml/cuda_ops_mods/cuda_sm90a_wgmma.aln), [`ext/ml/rt_cuda_flash_fa4_sm100.h`](../ext/ml/rt_cuda_flash_fa4_sm100.h), [`lib/ml/cuda_recsys_mods/cuda_recsys_sm90a_pipe.aln`](../lib/ml/cuda_recsys_mods/cuda_recsys_sm90a_pipe.aln), and [`lib/ml/cuda_ops_mods/cuda_fp8_lt.aln`](../lib/ml/cuda_ops_mods/cuda_fp8_lt.aln)).

---

## Design Philosophy: How an Integrated, Typed Stack Helps Model Optimization

This section states a **design philosophy borne from experience** iterating on production machine learning models (including ranking, recommendation, and multi-task systems), not a proven or benchmarked claim of model-quality gains.

The bet behind Alien-ML is practical: removing stack boundaries and catching structural errors early frees engineers and coding agents to spend more compute and attention on actual modeling hypotheses.

### Why Separate Stacks Slow Down Model-Quality Iteration

- **Silent train/serve and warehouse-to-model skew**:
  - In production ML, many failed quality experiments come from pipeline drift rather than weak modeling ideas.
  - Common culprits include schema renames, missing-value sentinel drift (`0.0` vs. null), offline/online feature divergence, timestamp or label leakage, and rounding mismatches between training and serving.
  - Sharing one language and schema across columnar extraction (`ml.parquet`, [`ml.featprep`](../lib/ml/recsys_core_mods/featprep.aln), and AlienDW), tensor graphs (`lib/ml/`), and native serving ([`ml.recsys_serve`](../lib/ml/recsys_serve_mods/recsys_serve.aln), `ml.infer_engine`) lets teams define feature transforms and policies once.
- **Slow runtime feedback loops**:
  - Architecture edits (sequence towers, jagged inputs, interaction layers, multi-task losses, or fused ops) often fail minutes into distributed startup or silently corrupt gradients through mutated `.grad` state or aliasing.
  - Static typing, shape and finiteness contracts, pure functional autodiff (`value-and-grad`), `:donate` linearity checks, and explicit effect boundaries (`!pure` vs. `ml-run!`) surface structural bugs locally before spending GPU cycles.
- **Disconnected quality and systems budgets**:
  - Production models are **quality-per-millisecond** and **quality-per-gigabyte** problems (reducing log-loss, normalized entropy, or perplexity inside fixed serving latency and memory limits).
  - Keeping feature prep, model topology, quantization ([`ml.fp8`](../lib/ml/train_mods/fp8.aln), `ml.quant`), and GPU kernels (`defkernel`, `deftile`) in one inspectable AST supports joint co-optimization.
  - Teams can trade an expensive dense block for a cheaper fused interaction, quantized table, or sequence kernel while measuring model quality and serving latency in the same codebase.
- **Noisy attribution for small quality deltas**:
  - Improving mature models often hinges on reliably detecting small shifts (fractions of a percent in log-loss, normalized entropy, or calibration error).
  - Deterministic streaming readers, explicit PRNG streams ([`ml.philox`](../lib/ml/gpu_mods/philox.aln)), pure optimizer updates, and low-overhead native runs aim to cut run-to-run variance and raise clean ablations per GPU-hour.

### Honest Boundaries: What Typing and Integration Do Not Solve

- **Signal discovery remains empirical**:
  - Types and verified pipelines can guarantee that a feature is well-typed, finite, policy-compliant, and identical across training and serving.
  - They cannot discover which latent interaction, recency signal, or loss formulation actually lowers test loss on real data.
- **Statistical and online gaps remain real**:
  - Clean plumbing does not eliminate label noise, delayed feedback, exposure or selection bias, distribution shift, or divergence between offline metrics and live online outcomes.
- **Exploratory ergonomics still matter**:
  - Strict verification pays off most when paired with complete native training primitives, fast slice-level evaluation and calibration diagnostics, and concise high-level APIs so strictness helps early prototyping rather than slowing it down.
- **The core thesis**:
  - Integrating data extraction, typed model authoring, kernel generation, and native serving does not replace scientific modeling judgment.
  - It aims to remove the plumbing tax, silent skew, and avoidable runtime failures that dominate real-world model optimization loops.

---

## Track 1: For PyTorch Developers

### 1.1 Familiar `nn` + `optim` + `AdamW`, Zero Hidden Mutation

If you know PyTorch's `torch.nn.functional` (`F`) and `AdamW`, Alien-ML's model layer feels immediately familiar, with one structural upgrade: **tensors, parameters, and optimizer states are immutable values**. There is no `optimizer.zero_grad()`, no in-place `.grad` accumulation hazard, and no hidden tape state.

Instead, a training step is a pure functional DAG transformation (`loss -> value-and-grad -> clip-grad-norm -> adamw-step`) followed by a single effectful realization call `ml-run!` that passes the previous step's parameter and moment handles in `donated` for safe in-place buffer reuse.

Here is the core training step from [`examples/ml/guide/guide_01_minigpt.aln`](../examples/ml/guide/guide_01_minigpt.aln), first in compact Alien S-expressions and then verbatim as rendered by `alien-render --lang py`:

```lisp
;; Compact Alien S-expr (from examples/ml/guide/guide_01_minigpt.aln)
(def loss-fn (cfg params x-ids y-ids)
  (nn/minigpt-loss cfg params x-ids y-ids -100))

(def train-step! (sess cfg ks params opt-state x-ids y-ids step total) (!io !fs !fs-ro !net !try !dyn)
  (let* ((lr (optim/cosine-warmup-lr (- step 1) 4 total 0.04 0.005))
         (vg (ag/value-and-grad (lambda (p) (loss-fn cfg p x-ids y-ids)) params))
         (grads (car (optim/clip-grad-norm (cdr vg) 1.0)))
         (upd (optim/adamw-step params grads opt-state lr 0.9 0.999 1e-8 0.01))
         (new-p (car upd))
         (new-opt (cdr upd))
         (outs (cons (car vg)
                     (append (map-vals new-p ks)
                             (append (map-vals (optim/adamstate-m new-opt) ks)
                                     (map-vals (optim/adamstate-v new-opt) ks)))))
         (donated (append (map-vals params ks)
                          (append (map-vals (optim/adamstate-m opt-state) ks)
                                  (map-vals (optim/adamstate-v opt-state) ks))))
         (realized (unwrap "ml-run!" (xrt/ml-run! sess outs donated)))
         (n (length ks))
         (loss-val (car (unwrap "dl-loss" (xrt/ml-to-host-list! sess (car realized)))))
         (_free (unwrap "free-loss" (rt/rt-free sess (ten/tensor-rt-handle (car realized)))))
         (rest1 (cdr realized))
         (p1 (zip-map ks (take n rest1) (make-map)))
         (rest2 (drop n rest1))
         (m1 (zip-map ks (take n rest2) (make-map)))
         (v1 (zip-map ks (drop n rest2) (make-map))))
    (list loss-val p1 (optim/make-adamstate (optim/adamstate-step new-opt) m1 v1))))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
/// Compact Alien S-expr (from examples/ml/guide/guide_01_minigpt.aln)
pub fn loss_fn(cfg, params, x_ids, y_ids) {
  nn::minigpt_loss(cfg, params, x_ids, y_ids, -100)
}

pub fn `train-step!`(
  sess,
  cfg,
  ks,
  params,
  opt_state,
  x_ids,
  y_ids,
  step,
  total
) (!io !fs !fs-ro !net !try !dyn) {
  let lr = optim::cosine_warmup_lr(step - 1, 4, total, 0.04, 0.005);
  let vg = ag::value_and_grad(|p| loss_fn(cfg, p, x_ids, y_ids), params);
  let grads = car(optim::clip_grad_norm(cdr(vg), 1.0));
  let upd =
    optim::adamw_step(params, grads, opt_state, lr, 0.9, 0.999, 1e-8, 0.01);
  let new_p = car(upd);
  let new_opt = cdr(upd);
  let outs =
    cons(
      car(vg),
      append(
        map_vals(new_p, ks),
        append(
          map_vals(optim::adamstate_m(new_opt), ks),
          map_vals(optim::adamstate_v(new_opt), ks)
        )
      )
    );
  let donated =
    append(
      map_vals(params, ks),
      append(
        map_vals(optim::adamstate_m(opt_state), ks),
        map_vals(optim::adamstate_v(opt_state), ks)
      )
    );
  let realized = unwrap("ml-run!", `xrt/ml-run!`(sess, outs, donated));
  let n = length(ks);
  let loss_val =
    car(unwrap("dl-loss", `xrt/ml-to-host-list!`(sess, car(realized))));
  let _free =
    unwrap(
      "free-loss",
      rt::rt_free(sess, ten::tensor_rt_handle(car(realized)))
    );
  let rest1 = cdr(realized);
  let p1 = zip_map(ks, take(n, rest1), make_map());
  let rest2 = drop(n, rest1);
  let m1 = zip_map(ks, take(n, rest2), make_map());
  let v1 = zip_map(ks, drop(n, rest2), make_map());
  list(
    loss_val,
    p1,
    optim::make_adamstate(optim::adamstate_step(new_opt), m1, v1)
  )
}
```

</details>

Now look at the exact Python view rendered directly by Alien's toolchain:

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_01_minigpt.aln
# (top boilerplate Alien runtime helper defs omitted; functions below are verbatim)

import sh as sh
import ml.philox as philox
import ml.tensor as ten
import ml.nn as nn
import ml.optim as optim
import ml.autograd as ag
import ml.ckpt as ckpt
import ml.runtime as rt
import ml.exec_rt as xrt

# Pure language-modeling cross-entropy loss for MiniGPT.
def loss_fn(cfg, params, x_ids, y_ids):
    return nn.minigpt_loss(cfg, params, x_ids, y_ids, -100)

# Executes one AdamW training step with whole-graph :donate buffer reuse.
# !caps: (!io !fs !fs-ro !net !try !dyn)
def train_step_bang(sess, cfg, ks, params, opt_state, x_ids, y_ids, step, total):
    lr = optim.cosine_warmup_lr((step - 1), 4, total, 0.04, 0.005)
    vg = ag.value_and_grad((lambda p: loss_fn(cfg, p, x_ids, y_ids)), params)
    grads = head(optim.clip_grad_norm(tail(vg), 1.0))
    upd = optim.adamw_step(params, grads, opt_state, lr, 0.9, 0.999, 1.0e-8, 0.01)
    new_p = head(upd)
    new_opt = tail(upd)
    outs = cons(
        head(vg),
        append(
            map_vals(new_p, ks),
            append(map_vals(optim.adamstate_m(new_opt), ks), map_vals(optim.adamstate_v(new_opt), ks))
        )
    )
    donated = append(
        map_vals(params, ks),
        append(map_vals(optim.adamstate_m(opt_state), ks), map_vals(optim.adamstate_v(opt_state), ks))
    )
    realized = unwrap("ml-run!", xrt.ml_run_bang(sess, outs, donated))
    n = al_len(ks)
    loss_val = head(unwrap("dl-loss", xrt.ml_to_host_list_bang(sess, head(realized))))
    _free = unwrap("free-loss", rt.rt_free(sess, ten.tensor_rt_handle(head(realized))))
    rest1 = tail(realized)
    p1 = zip_map(ks, take(n, rest1), {})
    rest2 = drop(n, rest1)
    m1 = zip_map(ks, take(n, rest2), {})
    v1 = zip_map(ks, drop(n, rest2), {})
    return [loss_val, p1, optim.make_adamstate(optim.adamstate_step(new_opt), m1, v1)]

# Trains a 2-layer MiniGPT, verifies loss drops, and round-trips .safetensors weights.
# !caps: (!io !fs !fs-ro !net !exec !try !dyn)
def main() -> int:
    rt_bin = unwrap("build-rt", rt.rt_build_daemon(".", None))
    sess = unwrap("rt-start", rt.rt_start(rt_bin, "auto"))
    tmpdir = sh.mktemp_dir("guide-01")
    cfg = nn.make_minigptcfg(16, 16, 2, 2, 32, 8, 10000.0, 1.0e-5)
    init_p = nn.init_minigpt(cfg, philox.rng_key(42, 7))
    ks = map_keys(init_p)
    init_opt = optim.adamw_init(init_p)
    p0 = upload_params_bang(sess, init_p, ks)
    opt0 = optim.make_adamstate(
        0,
        upload_params_bang(sess, optim.adamstate_m(init_opt), ks),
        upload_params_bang(sess, optim.adamstate_v(init_opt), ks)
    )
    x_ids = unwrap("up-x", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_i64_list([2, 8], [1, 2, 3, 4, 5, 6, 7, 8, 2, 3, 4, 5, 6, 7, 8, 9])
    ))
    y_ids = unwrap("up-y", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_i64_list([2, 8], [2, 3, 4, 5, 6, 7, 8, 9, 3, 4, 5, 6, 7, 8, 9, 10])
    ))
    res = train_loop_bang(sess, cfg, ks, p0, opt0, x_ids, y_ids, 1, 20, 0.0, 0.0)
    host_p = download_params_bang(sess, nth(2, res), ks)
    ckpt_path = (tmpdir + "/minigpt.safetensors")
    meta = map_put(map_put({}, "arch", "MiniGPT"), "steps", "20")
    _save = unwrap("save", ckpt.safetensors_save(ckpt_path, host_p, meta))
    loaded = unwrap("load", ckpt.safetensors_load(ckpt_path))
    _rm = sh.rm_rf(tmpdir)
    _stop = rt.rt_stop(sess)
    if ((nth(1, res) < (0.5 * nth(0, res))) and
        al_equal(ten.tensor_to_list(host_p.get("tok_emb")), ten.tensor_to_list(head(loaded).get("tok_emb")))):
        print("GUIDE_01_OK")
        return 0
    else:
        raise RuntimeError("GUIDE_01_FAILED")
```

#### Real Observed Output (`guide_01_minigpt.aln`)

```text
step 1/20 loss=3.2805025577545166
step 5/20 loss=0.965681254863739
step 10/20 loss=0.26751136779785156
step 15/20 loss=0.0385507307946682
step 20/20 loss=0.014188561588525772
GUIDE_01_OK
```

#### Verified 5-Step PyTorch `f32` Parity (`tests/ml/llm/m4_model_train_test.aln`)

Starting from identical shared `.safetensors` weights ([`tests/ml/fixtures/golden/m4_init.safetensors`](../tests/ml/fixtures/golden/m4_init.safetensors), 2-layer MiniGPT with RoPE, RMSNorm, SwiGLU, CausalSDPA, and AdamW `lr=0.01, wd=0.01`):

- Alien-ML matches single-threaded deterministic PyTorch `f32` ([`tests/ml/fixtures/golden/m4_golden.json`](../tests/ml/fixtures/golden/m4_golden.json)) within **1 `f32` ULP (`2.38e-7`)**, with Step 1 exact (`0.00e+00`) and Steps 2-5 at `2.38e-07`:

<details><summary>5-step PyTorch vs Alien-ML f32 loss parity table</summary>

- **Step 1:**
  - **PyTorch `f32` Loss:** `2.740647315979004`
  - **Alien-ML Loss:** `2.740647315979004`
  - **Absolute Delta:** `0.00e+00`
- **Step 2:**
  - **PyTorch `f32` Loss:** `3.0036325454711914`
  - **Alien-ML Loss:** `3.0036323070526123`
  - **Absolute Delta:** `2.38e-07`
- **Step 3:**
  - **PyTorch `f32` Loss:** `2.885014295578003`
  - **Alien-ML Loss:** `2.885014057159424`
  - **Absolute Delta:** `2.38e-07`
- **Step 4:**
  - **PyTorch `f32` Loss:** `2.8071537017822266`
  - **Alien-ML Loss:** `2.8071539402008057`
  - **Absolute Delta:** `2.38e-07`
- **Step 5:**
  - **PyTorch `f32` Loss:** `2.765260696411133`
  - **Alien-ML Loss:** `2.765260934829712`
  - **Absolute Delta:** `2.38e-07`

</details>

**Why strict `.safetensors` matters:**

- `ckpt/safetensors-save` and `ckpt/safetensors-load` use a duplicate-key-rejecting JSON header parser (64 MiB cap, rank <= 8), validate checked shape products and non-overlapping exact byte offsets, preserve `"__metadata__"`, and publish atomically via temp file + `fsync` + `rename`.
- [`m4_model_train_test.aln`](../tests/ml/llm/m4_model_train_test.aln) verifies Python/PyTorch round-trips plus 11 adversarial malformed-checkpoint rejection cases.

---

### 1.2 Pure Functional Autodiff & Higher-Order `grad(grad(f))`

In Alien-ML, `autograd` operates on **immutable 120-bit content-addressed DAGs** with zero global tape state. Every `value-and-grad` invocation wraps parameter leaves in a transparent `TagLeaf(primal, canonical-path, trace-tag)`. This design eliminates three classic autodiff bugs in one stroke:

1. **Equal-valued distinct parameters** (e.g., two zero-initialized biases): distinct `canonical-path` -> distinct `leaf-id` -> independent gradients.
2. **Explicitly tied weights**: reusing the same `TagLeaf` in multiple sites shares the same `leaf-id` -> cotangents accumulate automatically.
3. **Higher-order AD & Siskind-Pearlmutter perturbation confusion**:
   - Nested traces with distinct tags (`ag.grad_tagged(..., "inner")` inside `ag.grad_tagged(..., "outer")`) isolate inner differentiation from outer variables.
   - Outer `backward` treats inner `TagLeaf` nodes as transparent identity ops so `grad(grad(f))` flows cleanly back to `x`.

For dense models, pair `ml.autograd/value-and-grad-core` with `ml.ops/ml-eval-core` or `ml.ops/tensor-to-list-core`.
These handle primitives, softmax, RMSNorm and LayerNorm without linking the audio, convolution, attention or
recommendation kernels. Use `ml.autograd/value-and-grad` and `ml.ops/ml-eval-pure` (or `ml.ops/tensor-to-list`) for
arbitrary supported graphs. `ml.recsys/dlrm-eval` covers primitives plus embedding-bag, table-stack and
dot-interaction ops, and rejects any fusion that does not match its op. `ml.tensor/ml-eval-pure` is primitive-only.
`ml.ckpt/safetensors-save` links the full evaluator to realize lazy tensors, so pass a narrow one to
`ml.ckpt/safetensors-save-with` in size-sensitive programs.

Look at [`examples/ml/guide/guide_02_autograd.aln`](../examples/ml/guide/guide_02_autograd.aln) rendered verbatim as Python. Notice the renderer header: **`0 effectful`** (it compiles cleanly with `--caps none`):

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_02_autograd.aln
# [Alien pure view (python) | 5 fns, 0 structs | 0 effectful]
# (top boilerplate Alien runtime helper defs omitted; functions below are verbatim)

import ml.philox as philox
import ml.tensor as ten
import ml.ops as f
import ml.nn as nn
import ml.autograd as ag

# Builds a nested PyTree for a custom RMSNorm + SwiGLU MLP block.
def init_block(d_model, d_ff):
    return map_put(map_put({}, "norm", nn.init_rmsnorm(d_model)), "mlp", nn.init_swiglu(philox.rng_key(7, 1), d_model, d_ff))

# Pure forward pass: RMSNorm -> SwiGLU -> residual -> MSE loss.
def block_loss(params, x, target):
    mlp = params.get("mlp")
    h = nn.rmsnorm_fwd(params.get("norm"), 1.0e-5, x)
    out = f.t_add(x, nn.swiglu_fwd(mlp.get("w_gate"), mlp.get("w_up"), mlp.get("w_down"), h))
    diff = f.t_sub(out, target)
    return f.t_mean(f.t_mul(diff, diff), None, None)

# Evaluates a scalar Tensor purely in-process with zero runtime side effects.
def eval_scalar(t):
    return head(f.tensor_to_list_core(t))

# Verifies 1st-order PyTree AD, 2nd-order grad(grad(f)), tied weights, and nested TagLeaf isolation.
def main() -> str:
    params = init_block(4, 8)
    x = ten.tensor_from_f32_list([2, 4], [0.5, -0.2, 0.3, 0.8, -0.4, 0.6, -0.1, 0.2])
    target = ten.tensor_from_f32_list([2, 4], [0.2, 0.1, -0.3, 0.5, 0.1, 0.3, 0.2, -0.2])
    vg = ag.value_and_grad_core((lambda p: block_loss(p, x, target)), params)
    loss_val = eval_scalar(head(vg))
    g_norm = f.tensor_to_list_core(tail(vg).get("norm"))
    g_down = f.tensor_to_list_core(tail(vg).get("mlp").get("w_down"))
    w0 = ten.tensor_from_f64_list([2], [2.0, -1.0])
    three = ten.tensor_full([2], sym("f64"), 3.0)
    g_tied = f.tensor_to_list_core(ag.grad_core((lambda w: f.t_sum(f.t_add(f.t_mul(w, w), f.t_mul(three, w)), None, None)), w0))
    x0 = ten.tensor_full(None, sym("f64"), 2.5)
    d2x = eval_scalar(ag.grad_core_tagged(
        (lambda z: ag.grad_core_tagged((lambda u: f.t_mul(f.t_mul(u, u), u)), z, "d1")),
        x0,
        "d2"
    ))
    one = ten.tensor_full(None, sym("f64"), 1.0)
    sp = eval_scalar(ag.grad_core_tagged(
        (lambda a: f.t_mul(a, ag.grad_core_tagged((lambda b: f.t_mul(a, b)), one, "inner"))),
        one,
        "outer"
    ))
    if ((loss_val > 0.0) and
        al_num_eq(al_len(g_norm), 4) and
        al_num_eq(al_len(g_down), 32) and
        al_truthy(approx_eq(nth(0, g_tied), 7.0, 1.0e-9)) and
        al_truthy(approx_eq(nth(1, g_tied), 1.0, 1.0e-9)) and
        al_truthy(approx_eq(d2x, 15.0, 1.0e-9)) and
        al_truthy(approx_eq(sp, 2.0, 1.0e-9))):
        return ("loss=" + str(loss_val) + " d2(x^3)=" + str(d2x) + " nested_tag=" + str(sp) + " GUIDE_02_OK")
    else:
        raise RuntimeError("GUIDE_02_FAILED")
```

#### Real Observed Output (`guide_02_autograd.aln`)

```text
"loss=0.7584502100944519 d2(x^3)=15.0 nested_tag=2.0 GUIDE_02_OK"
```

---

---

## Track 3: For Distributed Systems Engineers

### 3.1 Why Distributed ML Fails in Practice (and How Alien-ML Fixes It)

Distributed training failures rarely look like clean exceptions; they look like 64 GPUs idling at 100% power until a 30-minute NCCL watchdog fires, silent parameter divergence across ranks, or corrupted optimizer states after a partial failure. Alien-ML addresses each failure mode structurally:

- **Silent collective deadlock** *(e.g. rank 0 calls `allreduce([4])` while rank 1 calls `allreduce([5])` or skips an op)*:
  - **Preflight schedule agreement**: peers exchange `(pg-id, seq-num, op, shape, dtype)` on the control ring before transferring data and abort immediately with `ERR_DIST_SCHEDULE_MISMATCH`.
- **Unbounded hang on dead peer**:
  - Every socket `poll()` and collective wait carries a bounded `timeout-ms`; peer drops or timeouts fail closed (`ERR_DIST_TIMEOUT` / `ERR_DIST_PEER_CLOSED`) and invalidate the process group (`ERR_DIST_GROUP_ABORTED`) for clean checkpoint restart.
- **Non-deterministic reduction order across ranks**:
  - PyTree maps traverse keys in **canonical lexicographic order**, unused parameters contribute deterministic zero tensors, and effect-typed collectives (`!ml-dist`) thread explicit `(pg-id, seq-num, dist-token, phase)` edges that `graph.aln` and [`fuse.aln`](../lib/ml/plan_mods/fuse.aln) never CSE, reorder, or dead-code prune.
- **Local-user traffic injection on shared hosts**:
  - Daemon-owned TCP rings verify `(pg-id, rank, auth-token)` on every peer connection (`ERR_DIST_AUTH` on mismatch); local RPC runs over a `0600` `AF_UNIX` socket inside a `0700` `flock`-guarded session directory.
- **Memory leaks or half-updated state on partial failure**:
  - Inside `BATCH_RUN`, ops write to provisional allocations or validated `:donate` slots; pre-overwrite errors roll back cleanly, while post-overwrite or async CUDA errors poison the session (`ERR_SESSION_POISONED`) to prevent double-stepping an optimizer.

---

### 3.2 DDP, ZeRO-1, 1D Tensor Parallel & Deadlock Safety (`guide_05_distributed.aln`)

[`examples/ml/guide/guide_05_distributed.aln`](../examples/ml/guide/guide_05_distributed.aln) spawns two real worker OS processes over the authenticated TCP ring and runs four distributed workloads back-to-back in one script:

1. **DDP token-weighted gradient sync** (`dist.ddp_sync_grads_bang`): sums gradients and valid tokens across ranks and divides once by the global valid-token count.
2. **ZeRO-1 sharded AdamW** (`dist.zero1_init_bang` + `dist.zero1_step_bang`): shards optimizer moments `1/W` per rank, updates locally, and all-gathers updated weights.
3. **1D Tensor Parallel MLP + sharded grad clipping** (`dist.tp_mlp_fwd_bwd_bang` + `dist.tp_clip_grad_norm_bang`):
   - `ColParallelLinear -> SiLU -> RowParallelLinear` with bias added strictly after the forward all-reduce.
   - Global grad-norm clipping counts replicated parameter norms once while all-reducing sharded parameter norms.
4. **Deliberate shape mismatch** (rank 0 passes length `4`, rank 1 passes length `5`): immediately rejected by preflight agreement with `ERR_DIST_SCHEDULE_MISMATCH`.

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_05_distributed.aln
# (top boilerplate & coordinator spawn plumbing omitted; run_worker_bang below is verbatim)

import str as strx
import sh as sh
import ml.tensor as ten
import ml.runtime as rt
import ml.exec_rt as xrt
import ml.dist as dist

# Runs rank's 2-process DDP + ZeRO-1 + 1D Tensor Parallel + schedule-mismatch check.
# !caps: (!io !fs !fs-ro !net !exec !try !dyn)
def run_worker_bang(rank, port, rt_bin, out_path):
    sess = unwrap("rt-start", rt.rt_start(rt_bin, "cpu"))
    pg = unwrap("dist-init!", dist.dist_init_bang(sess, 0, rank, 2, "tcp", "127.0.0.1", port, "guide05_tok", 15000))
    w0 = unwrap("up-w", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([4], [1.0, 2.0, 3.0, 4.0])))
    g_vals = ([0.2, 0.4, 0.6, 0.8] if al_num_eq(rank, 0) else [0.6, 0.8, 1.0, 1.2])
    g0 = unwrap("up-g", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([4], g_vals)))
    ddp_res = unwrap("ddp-sync-grads!", dist.ddp_sync_grads_bang(pg, 1, ["w"], map_put({}, "w", g0), 2))
    ddp_g = head(ddp_res).get("w")
    ddp_vals = unwrap("dl-ddp", xrt.ml_to_host_list_bang(sess, ddp_g))
    p_map = map_put({}, "w", w0)
    zstate = unwrap("zero1-init!", dist.zero1_init_bang(pg, p_map, ["w"]))
    zres = unwrap("zero1-step!", dist.zero1_step_bang(
        pg,
        tail(ddp_res),
        p_map,
        head(ddp_res),
        zstate,
        ["w"],
        0.05,
        0.9,
        0.999,
        1.0e-8,
        0.01
    ))
    zero_vals = unwrap("dl-zero1", xrt.ml_to_host_list_bang(sess, (nth(0, zres)).get("w")))
    w1_full = ten.tensor_from_f32_list([8, 4], make_seq(0, 32, -0.3, 0.02, None))
    b1_full = ten.tensor_from_f32_list([8], make_seq(0, 8, 0.1, 0.01, None))
    w2_full = ten.tensor_from_f32_list([4, 8], make_seq(0, 32, -0.2, 0.015, None))
    b2_rep = unwrap("up-b2", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([4], [0.05, 0.06, 0.07, 0.08])))
    col = unwrap("tp-shard-col!", dist.tp_shard_col_bang(pg, w1_full, b1_full))
    w2_row = unwrap("tp-shard-row!", dist.tp_shard_row_bang(pg, w2_full))
    x = unwrap("up-x", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([2, 4], make_seq(0, 8, 0.2, 0.05, None))))
    dy = unwrap("up-dy", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([2, 4], make_seq(0, 8, -0.1, 0.02, None))))
    tp = unwrap("tp-mlp-fwd-bwd!", dist.tp_mlp_fwd_bwd_bang(pg, nth(2, zres), x, head(col), tail(col), w2_row, b2_rep, dy))
    clip = unwrap("tp-clip-grad-norm!", dist.tp_clip_grad_norm_bang(pg, nth(6, tp), [nth(5, tp)], [nth(2, tp), nth(3, tp), nth(4, tp)], 0.5))
    tp_y = unwrap("dl-tp-y", xrt.ml_to_host_list_bang(sess, nth(0, tp)))
    tp_norm = nth(2, clip)
    bad_n = (4 if al_num_eq(rank, 0) else 5)
    bad_t = unwrap("up-bad", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_f32_list([bad_n], make_seq(0, bad_n, 1.0, 0.0, None))
    ))
    sched_res = dist.dist_all_reduce_bang(pg, nth(3, clip), bad_t, sym("sum"))
    sched_msg = (tail(sched_res) if al_eq(head(sched_res), sym("err")) else "unexpected-ok")
    _destroy = dist.dist_destroy_bang(pg)
    _stop = rt.rt_stop(sess)
    write_file(out_path, format_sexp([ddp_vals, zero_vals, tp_y, tp_norm, sched_msg]))
    return 0
```

#### Real Observed Output (`guide_05_distributed.aln`)

```text
DDP synced grad=(0.20000000298023224 0.30000001192092896 0.4000000059604645 0.5)
ZeRO-1 weights=(0.9494999647140503 1.9490000009536743 2.948499917984009 3.947999954223633) TP grad_norm=0.16906987314937852
Preflight safety=ERR <request-id> 0 ERR_DIST_SCHEDULE_MISMATCH collective schedule mismatch (seq=8 vs 8, op=1 vs 1)
GUIDE_05_OK
```

Both ranks produce bit-identical DDP gradients, ZeRO-1 weights, and 1D TP outputs, then abort cleanly on the mismatched `allreduce` in milliseconds instead of hanging.

---

### 3.3 Layer-Level FSDP (2.16x Lower `peak_bytes`) & `2x2` DPxTP Composition

Beyond DDP, ZeRO-1, and 1D TP, [`lib/ml/dist.aln`](../lib/ml/dist.aln) provides two higher-scale strategies verified in [`tests/ml/core/m5_dist_test.aln`](../tests/ml/core/m5_dist_test.aln):

1. **Layer-level FSDP (ZeRO-3) via `fsdp-apply`**:
   - Forward gathers `W_full` (`:phase 'fwd`), runs the layer, immediately releases `W_full` back to the allocator, and retains only `(shard-params, x)` for backward.
   - Its custom backward VJP re-gathers `W_full` (`:phase 'bwd`, never CSE'd with `:phase 'fwd`!), computes `(dW_full, dx)`, releases `W_full` immediately, and `reduce-scatter`s `dW_full` onto each rank's shard.
   - **Measured peak resident memory** (`tests/ml/core/m5_dist_test.aln`, 2-rank 4-layer MLP):
     - *Replicated DDP baseline*: `129,316 B` per rank (`1.00x`, reference).
     - *Layer-level FSDP (ZeRO-3)*: **`59,648 B`** per rank (**2.16x lower**).
     - *Numerical parity*: matches single-rank reference within `1e-4` (or `4` `f32` ULPs), with rank 0 == rank 1 bit-identical.

2. **Orthogonal `2x2` DPxTP Process Groups**:
   - Four worker processes split cleanly into orthogonal `dp-pg` (data-parallel replicas) and `tp-pg` (tensor-parallel shards) groups with independent `(pg-id, seq-num)` schedules.
   - Matches the single-rank training trajectory within `1e-4` absolute, widened to relative `2^-21` (4 to 8 f32 ulps) for outputs above ~210 because sharded and single-rank f32 reductions may round an ulp apart.
   - Transport selection (`"tcp"` vs. `"nccl"`) is orthogonal to parallelism strategy: switching a multi-GPU host from daemon TCP to `libnccl.so.2` requires changing only the transport flag (`--transport nccl`).

---

## Mixed Precision (`bf16`/`f16`), `cublasGemmEx` and FlashAttention-2

Alien-ML extends its pure `--caps none` graph and kernel stack with end-to-end mixed-precision training, Tensor Core GEMM, FlashAttention-2, staged kernel macros, and static PyTree linear donation verification:

- **Pure Mixed Precision ([`lib/ml/train_mods/mixed_precision.aln`](../lib/ml/train_mods/mixed_precision.aln))**:
  - `make-bf16-policy` and `make-f16-policy` wrap linear and attention projections (`autocast-linear`, `autocast-causal-sdpa`, `autocast-causal-mha`, `autocast-swiglu`, `autocast-transformer-block`, `autocast-minigpt-forward`, `autocast-minigpt-loss`) in `bf16` or `f16`.
  - Keeps `RMSNorm`, `Softmax`, residual accumulations, `CrossEntropy`, and optimizer master weights in `f32`.
  - Dynamic loss scaling (`grad-scaler-init`, `grad-scaler-scale-loss`, `grad-scaler-unscale-grads`, `grad-scaler-has-nonfinite-p`, `grad-scaler-update`) and `mp-adamw-step` handle underflow/overflow purely without global state.
  - On CUDA, mixed-precision GEMMs dispatch through `cublasGemmEx` (`CUDA_R_16BF` / `CUDA_R_16F` inputs with `CUBLAS_COMPUTE_32F` accumulation).
- **Native 16-bit `CAST`, paired-`u32` fused PTX kernels, and full-model BF16 RecSys graphs ([`ext/ml/rt_cuda_cast.h`](../ext/ml/rt_cuda_cast.h), [`lib/ml/plan_mods/bf16_lower.aln`](../lib/ml/plan_mods/bf16_lower.aln), [`lib/ml/plan_mods/bf16_fuse.aln`](../lib/ml/plan_mods/bf16_fuse.aln))**:
  - `CAST` between `f32`, `bf16` and `f16` runs vectorized 128-bit PTX kernels on CUDA in eager batches, `PLAN_RUN` and CUDA Graph replays, bit-identical to the CPU runtime (round to nearest even, subnormals, overflow to Inf, NaN quieted with its payload kept). `ALIEN_ML_CUDA_CAST=0` restores the scalar fallback kernels for A/B checks.
  - `ml-plan-compile!` and `ml-compile-fast` lower standalone graph casts (`t-to-bf16`, `t-to-f16`, `t-to-f32`) to that verb, fold 16-bit transposes into cuBLAS GEMM / BMM flags, and differentiate every cast (`d cast(x) = cast(dy)`).
  - **Paired-`u32` native 16-bit fused PTX (`lib/ml/plan_mods/bf16_fuse.aln`)**:
    - When a fused elementwise group produces any `bf16` or `f16` output, `cuda_fuse_lower` emits a paired-`u32` Alien-S-GPU kernel processing two elements per thread on a `ceil(N / 2)` launch grid.
    - Uses one coalesced `u32` load/store for contiguous 16-bit buffers, `f32` register compute with `cvt.rn.{bf16,f16}.f32` rounding, safe odd-length tails, and `plan-half-view` for 16-bit strided transposes/slices inside `PLAN_RUN` and CUDA Graphs. Standalone `t-cast` stays unfused on native `CAST` to preserve exact NaN payloads.
  - **Quad kernels and wired RecSys kernels ([`lib/ml/cuda_ops_mods/cuda_fuse_vec.aln`](../lib/ml/cuda_ops_mods/cuda_fuse_vec.aln), [`lib/ml/plan_mods/plan_recsys_wire.aln`](../lib/ml/plan_mods/plan_recsys_wire.aln))**:
    - When a fused group's buffers are all `f32` / `bf16` / `f16` (at least one 16-bit) and both element count and innermost dim are multiples of 4, a quad kernel replaces the paired-`u32` kernel (one `u64` word per 4 halves, bit-identical results).
    - CUDA lowering also runs concats, single-tensor tiled graph outputs, and `f32` LayerNorm as one launch each; see [ML.md section 6.3](designs/ml/ml-architecture-design.md#63-static-graph-capture--sound-kernel-fusion-graphaln-fusealn).
  - **Precision modes (`lib/ml/plan_mods/bf16_lower.aln`)**: `dlrm-forward` (16-bit TBE table), `mtml-forward` (MMoE), and `session-forward` (self-attention session ranker) accept a precision switch for inference and training:
    - `'f32`: plain FP32 graph.
    - `'bf16` / `'f16` (aliases of `'bf16-pure` / `'f16-pure`): pure 16-bit hidden activations with fused paired-`u32` bias/activation epilogues (accepting either `f32` or 16-bit biases), batched stacked-weight MMoE (`mtml-forward-batched`), and fast f32 LayerNorm plus transpose-folded 16-bit attention.
    - `'bf16-legacy` / `'f16-legacy`: per-layer `f32` autocast round-trip policy (kept for A/B comparison).
  - **Helpers & packed MMoE weights**:
    - Helpers: `prec-half-dt`, `prec-pure-p`, `prec-legacy-p`, `prec-linear-keep`, and `prec-mlp-fwd-keep`.
    - `mtml-pack-params` packs per-expert, per-gate, and per-tower tensors from `init-mtml` into `bottom.{0,1}.{w,b}`, `experts.{w,b}`, `gates.{w,b}`, and `towers.{0,1}.{w,b}` (re-packing whenever per-component keys exist, reusing pre-stacked keys when absent).
    - `mtml-pack-params-dt` packs and casts weight matrices to `bf16`/`f16`/`f32` while keeping biases `f32`.
  - **Fused MTML MMoE PTX kernels & CUDA-Graph plans ([`lib/ml/cuda_rank_mods/cuda_mmoe_fused.aln`](../lib/ml/cuda_rank_mods/cuda_mmoe_fused.aln))**:
    - Pure (`--caps none`, zero `!dyn`) `sm_80+` PTX kernels for fused gate-softmax + weighted expert combine fwd/bwd (`dE` with optional ReLU + `d_b_exp`, `dG` with optional `d_b_gate`), compiled into CUDA-Graph-capturable plans via `mtml-fused-plan-compile!`.
    - Also fuses single-launch multi-task BCE fwd+bwd, 3D bias+ReLU, tower-1 GEMV fwd/bwd, and 2D dReLU+colsum.
    - For 16-bit inference (`train = nil`), pass pre-cast 16-bit weight matrices, `a.x`, and `LT_GEMM` biases (`bottom.{0,1}.b`, `experts.b`, `gates.b`) plus `f32` tower biases (`towers.0.b`, `towers.1.b`).
    - For training (`train = t`), pass `f32` master inputs and pair unscaled `f16` runs with dynamic loss scaling (`grad-scaler-*` in `lib/ml/train_mods/mixed_precision.aln`) to avoid subnormal underflow on intermediate gradients.
  - **Fused TensorCore DCN-V2 cross-layer GEMMs ([`lib/ml/cuda_rank_mods/cuda_dcn_tc_gemm.aln`](../lib/ml/cuda_rank_mods/cuda_dcn_tc_gemm.aln))**:
    - Pure (`--caps none`, zero `!dyn`) `sm_80` `mma.sync.m16n8k16` + 3-stage `cp.async.cg` + `ldmatrix` 128x128x32 GEMMs with fused DCN-V2 cross epilogues, backward prep, odd-shape scalar fallbacks, and CUDA-Graph plan compilation via `dcn-tc-plan-compile!`.
    - See [ML.md section 6.3](designs/ml/ml-architecture-design.md#63-static-graph-capture--sound-kernel-fusion-graphaln-fusealn).
  - **Test & benchmark coverage**:
    - Verification:
      [`tests/ml/recsys_perf/m13_cr9_bf16_fullmodel_test.aln`](../tests/ml/recsys_perf/m13_cr9_bf16_fullmodel_test.aln),
      [`tests/ml/recsys_perf/m13_cr10_bf16_pure_fusion_test.aln`](../tests/ml/recsys_perf/m13_cr10_bf16_pure_fusion_test.aln),
      [`tests/ml/recsys_perf/multi_task/m13_cr13_mmoe_fused_test.aln`](../tests/ml/recsys_perf/multi_task/m13_cr13_mmoe_fused_test.aln),
      and
      [`tests/ml/recsys_perf/dcn_dlrm/m13_cr14_dcn_tc_gemm_test.aln`](../tests/ml/recsys_perf/dcn_dlrm/m13_cr14_dcn_tc_gemm_test.aln)
      verify bit-exact CAST, paired-`u32` fused kernels, fused MMoE and TensorCore DCN-V2 PTX kernels, and
      full-model parity.
    - Benchmarks: [`bench/ml/cr/bench_cr9_bf16_fullmodel.aln`](../bench/ml/cr/bench_cr9_bf16_fullmodel.aln) and [`bench/ml/cr/bench_cr10_bf16_pure_fusion.aln`](../bench/ml/cr/bench_cr10_bf16_pure_fusion.aln) compare BF16 against FP32 and legacy autocast.
- **FlashAttention-2 and Tensor Core `mma.sync` / `cp.async` (`lib/ml/plan_mods/flash_attn.aln`)**:
  - `flash-attn-fwd-kernel` emits a tiled online-softmax FlashAttention-2 forward kernel (`O` and log-sum-exp `L` in `O(N)` memory, supporting causal and non-causal masks).
  - `flash-attn-bwd-kernel` emits the matching tiled recomputation backward kernel (`dQ`, `dK`, `dV` in `O(N)` memory).
  - `mma-bf16-gemm-kernel` emits a `16x8x16` BF16 Tensor Core GEMM (`D = A * B + C`) using `cp.async` global-to-shared staging and `mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32`.
- **Staged Kernel Macros & AIR-to-PTX Bridge ([`lib/ml/defkernel.aln`](../lib/ml/defkernel.aln), [`lib/ml/ptx_mods/air_ptx.aln`](../lib/ml/ptx_mods/air_ptx.aln))**:
  - `defkernel`, `defkernel-checked`, and `defkernel-ptx` eliminate quoted AST boilerplate by validating kernel headers at macro-expansion time and compiling directly through `gpu_fe`, `gpu_verify`, and `ptx_emit`.
  - `air-routine->gir` and `air-routine->ptx` lower Typed Alien-S / AIR-L `(routine ...)` forms with `(par-for (i start end) ...)` grid-stride loops directly into verified `GirKernel` IR and PTX 7.0/7.8 (`sm_80`/`sm_90`).
- **Static Nested-PyTree Donation Verification ([`lib/ml/plan_mods/pytree_uniq.aln`](../lib/ml/plan_mods/pytree_uniq.aln))**:
  - Deterministic `pytree-flatten` / `pytree-unflatten` plus `plan-pytree-donation` and the staged `(with-donated-pytree ...)` macro statically and dynamically reject `ERR_DOUBLE_DONATE`, `ERR_ALIAS_LIVE_INPUT`, and `ERR_USE_AFTER_DONATE` before any buffer is overwritten.

Here are verbatim C++20 functions from [`lib/ml/plan_mods/flash_attn.aln`](../lib/ml/plan_mods/flash_attn.aln) rendered via `./build/alien-render --lang cpp --file lib/ml/plan_mods/flash_attn.aln` (the entire 1,335-line rendered file passes `g++ -std=c++20 -fsyntax-only` cleanly):

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file lib/ml/plan_mods/flash_attn.aln
// (C++20 runtime header preamble & full kernel bodies omitted; functions below are verbatim)

/// Computes ceiling division ceil(a / b) for positive integers a, b.
// local
[[nodiscard]] int64_t ceil_div(int64_t a, int64_t b) {
  if ((a <= 0)) {
    return 1;
  } else {
    return ((a + (b - 1)) / b);
  }
}

/// Computes the 3D launch grid (grid-x grid-y grid-z) for flash-attn-fwd-kernel.
[[nodiscard]] std::vector<int64_t> flash_attn_fwd_grid(int64_t bh, int64_t seq_len, int64_t br) {
  return std::vector<int64_t>{ceil_div(seq_len, br), ((bh <= 0) ? 1 : bh), 1};
}

/// Computes the 3D launch grid (grid-x grid-y grid-z) for flash-attn-bwd-kernel.
[[nodiscard]] std::vector<int64_t> flash_attn_bwd_grid(int64_t bh, int64_t seq_len, int64_t bc) {
  return std::vector<int64_t>{ceil_div(seq_len, bc), ((bh <= 0) ? 1 : bh), 1};
}
```

---

## HuggingFace GPT-2, Llama-3/Qwen, BPE, KV-Cache and LoRA

Alien-ML provides zero-Python HuggingFace model loading, tokenization, incremental KV-cached decoding, and LoRA fine-tuning, all using strict `.safetensors` serialization:

- **Byte-Level BPE (`lib/ml/bpe.aln`)**:
  - 100% pure (`--caps none`) GPT-2-style byte-level BPE with 256 raw byte tokens and reserved special-token IDs (callers insert them: `bpe-encode` encodes special spellings as ordinary bytes).
  - Includes an incremental `O(N log N)` heap trainer that never merges across `<|endoftext|>` (`bpe-train`), an `O(N log N)` rank-bucket encoder matching the reference loop exactly (`bpe-encode`), and lossless UTF-8 decoding (`bpe-decode`).
- **HuggingFace GPT-2 ([`lib/ml/models_mods/hf_gpt2.aln`](../lib/ml/models_mods/hf_gpt2.aln), `examples/ml/gpt2_lora_demo.aln`)**:
  - Canonical HF `.safetensors` load/save with automatic `Conv1D [in, out]` vs `Linear [out, in]` weight handling, full-sequence causal forward/loss (`gpt2-forward`, `gpt2-loss`), and incremental KV-cached generation (`gpt2-prefill`, `gpt2-decode-step`, `gpt2-generate`).
- **HuggingFace Llama-3 / Qwen ([`lib/ml/models_mods/hf_llama.aln`](../lib/ml/models_mods/hf_llama.aln), [`tests/ml/llm/m8_llama_test.aln`](../tests/ml/llm/m8_llama_test.aln))**:
  - Pre-norm `RMSNorm`, Rotary Position Embeddings (RoPE) with `pos_offset`, Grouped-Query Attention (`llama-repeat-kv` + causal mask), SwiGLU MLP (`llama-swiglu`), and `llama-default-lora-config`.
  - Pre-allocated incremental KV-cache (`llama-kvcache-init`, `llama-prefill`, `llama-decode-step`, `llama-generate`) verified to **`0.0` parity** against full-sequence recompute.
- **Pure LoRA Adapters ([`lib/ml/train_mods/lora.aln`](../lib/ml/train_mods/lora.aln))**:
  - Zero-perturbation initialization (scaled Gaussian `A`, exact zero `B`) and lazy effective-parameter construction (`lora-apply-params`) so `autograd` differentiates only adapters while base weights stay frozen.
  - Zero-overhead merging (`lora-merge-into-base`) verified to **`0.0` merge diff** against unmerged adapter forward passes.
- **Pure Alien Benchmark Runner ([`bench/ml/run_bench.aln`](../bench/ml/run_bench.aln))**: Executable Alien (`#!/usr/bin/env alien-run`) orchestrator for the ML benchmark suite (`gemm_f32_256`, `minigpt_step_small`, `fused_rmsnorm_gelu_block`, `gpt2_kv_decode`, `cold_compile_plan`), replacing legacy shell orchestration.

Here is the LoRA training step from [`examples/ml/gpt2_lora_demo.aln`](../examples/ml/gpt2_lora_demo.aln) rendered verbatim as Python via `./build/alien-render --lang py --file examples/ml/gpt2_lora_demo.aln`:

```python
# Rendered directly via: ./build/alien-render --lang py --file examples/ml/gpt2_lora_demo.aln
# (top boilerplate & helper defs omitted; lora_train_step_bang below is verbatim)

def lora_train_step_bang(sess, cfg, lora_cfg, rt_base, ad_ks, adapters, opt_state, x_ids, y_ids):
    vg = ag.value_and_grad(
        (lambda ad: (
            lambda eff:
                gpt2.gpt2_loss(cfg, eff, x_ids, y_ids, -100)
        )(lora.lora_apply_params(rt_base, ad, lora_cfg))),
        adapters
    )
    loss_expr = head(vg)
    grads = tail(vg)
    upd = opt.adamw_step(adapters, grads, opt_state, 0.05, 0.9, 0.999, 1.0e-8, 0.0)
    new_ad = head(upd)
    new_opt = tail(upd)
    n = al_len(ad_ks)
    out_exprs = cons(
        loss_expr,
        append(
            map_vals_by_keys(new_ad, ad_ks),
            append(
                map_vals_by_keys(opt.adamstate_m(new_opt), ad_ks),
                map_vals_by_keys(opt.adamstate_v(new_opt), ad_ks)
            )
        )
    )
    donate_ts = append(
        map_vals_by_keys(adapters, ad_ks),
        append(
            map_vals_by_keys(opt.adamstate_m(opt_state), ad_ks),
            map_vals_by_keys(opt.adamstate_v(opt_state), ad_ks)
        )
    )
    realized = assert_ok("ml-run! lora step", xrt.ml_run_bang(sess, out_exprs, donate_ts))
    loss_t = head(realized)
    rest1 = tail(realized)
    ad_ts = list_take(n, rest1)
    rest2 = list_drop(n, rest1)
    m_ts = list_take(n, rest2)
    v_ts = list_drop(n, rest2)
    loss_val = head(assert_ok("dl loss", xrt.ml_to_host_list_bang(sess, loss_t)))
    _fl = assert_ok("free loss", rt.rt_free(sess, ten.tensor_rt_handle(loss_t)))
    ad1 = map_from_keys_vals(ad_ks, ad_ts)
    opt1 = opt.make_adamstate(
        opt.adamstate_step(new_opt),
        map_from_keys_vals(ad_ks, m_ts),
        map_from_keys_vals(ad_ks, v_ts)
    )
    return [loss_val, ad1, opt1]
```

### GGUF `Q8_0` / `Q4_0` Llama Inference (Head-to-Head with llama.cpp)

Alien-ML loads llama.cpp's GGUF files directly and keeps their exact block-quantized weights:

- **Formats and numerics ([`ext/ml/rt_qdecode.h`](../ext/ml/rt_qdecode.h))**:
  - `ggml_q8_0` and `ggml_q4_0` weights use 32-element GGUF blocks along K with an fp16 scale (`w = d * q`, Q4 nibbles offset by 8).
  - `QGEMM` quantizes activation rows to Q8_0 like llama.cpp's x86 path, runs exact int32 block dots (AVX-512F+VNNI `vpdpbusd`, AVX2, or scalar), and sums `isum * (d_w * d_a)` in order.
  - All ISA tiers, thread counts, and M sizes are bit-identical ([`tests/ml/cpu/m14_qdecode_ggml_test.aln`](../tests/ml/cpu/m14_qdecode_ggml_test.aln), [`tests/ml/llm/serving/m14_qdecode_isa_subset_test.aln`](../tests/ml/llm/serving/m14_qdecode_isa_subset_test.aln) across 5 ISA-subset builds plus GCC/Clang `-ffp-contract=fast`).
  - Zero-rounding fp16 scales quantize to exact zero; overflow scales and NaN/Inf inputs reject without FP traps; [`tests/ml/m14_qdecode_hardening_test.aln`](../tests/ml/m14_qdecode_hardening_test.aln) checks `INT64_MAX` extents, QGEMM scratch under ASan/UBSan/LSan/FP traps, and 50,000 hostile GGUF mutations.
- **Loader ([`lib/ml/serve_mods/gguf.aln`](../lib/ml/serve_mods/gguf.aln))**:
  - `gguf-open-rt` parses headers via daemon `FILE_READ`, and `gguf-load-llama!` streams tensors directly into daemon slots (`Q8_0`/`Q4_0` stay quantized, including tied embeddings via `QGATHER`; `F32`/`F16`/`BF16` become f32).
  - Undoes llama.cpp's Q/K RoPE row permutation at pack time and applies Llama 3 `rope_freqs.weight` scaling.
- **Generation ([`lib/ml/plan_mods/static_gen.aln`](../lib/ml/plan_mods/static_gen.aln))**: `static-gen-init!` captures a static decode plan, `static-gen-prefill!` runs the prompt as one ragged batch, and `static-gen-generate!` decodes inside the daemon with `PLAN_DECODE_GREEDY` (no client round trip between tokens).

```lisp
(import ml.gguf :as gg)
(import ml.static_gen :as sg)
;; sess is a CPU rt/RtSession; ids are the prompt's token ids (BOS first).
(let* ((g (cdr (gg/gguf-open-rt sess "llama32-1b-q4_0.gguf")))
       (mw (cdr (gg/gguf-load-llama! sess g)))
       (gen (cdr (sg/static-gen-init! sess mw 512 16)))
       (r (sg/static-gen-generate! gen ids 64)))   ; (ok . (tokens prefill-ns decode-ns))
  (car (cdr r)))
```

[`bench/ml/llm/bench_qdecode_llamacpp.aln`](../bench/ml/llm/bench_qdecode_llamacpp.aln) runs interleaved rep-by-rep comparisons on identical GGUF files (`Llama-3.2-1B-Instruct`, `llama-quantize --pure`, separate `pp128` prefill and decode, median of 5 reps on 16 contiguous idle CPUs of a 192-vCPU AMD EPYC Genoa host).

Per-rep fractional `loadavg`, full `llama.cpp` revision, `reproduce_command`, and binary/weight SHA-256 digests are recorded in [`bench/ml/results/results_qdecode_llamacpp.json`](../bench/ml/results/results_qdecode_llamacpp.json):

- **Protocol scope**:
  - Both arms time separate standalone `pp128` prefill and decode from fresh KV on identical GGUF files and pinned CPU sets.
  - Alien runs `static-gen-prefill!` (`128` tokens) and `static-gen-generate!` (1-token BOS prefill excluded; times and divides by `127` post-BOS decode steps); `llama.cpp` runs `llama-bench -p 128 -n 128` (`n_prompt=128, n_gen=0` and `n_prompt=0, n_gen=128` `tg128`).
  - RSS compares `alien-ml-rt` daemon `VmHWM` (packed buffers, GGUF unmapped after load) against `llama-bench` `VmHWM` (`mmap`-backed GGUF + KV cache).
  - Full `llama.cpp` revision, runtime binary SHA-256, `reproduce_command`, per-rep fractional `loadavg`, and GGUF weight SHA-256 digests are recorded in [`bench/ml/results/results_qdecode_llamacpp.json`](../bench/ml/results/results_qdecode_llamacpp.json).
  - Diagnostic override: set `ALIEN_ML_QD_DISABLE_FAST=1` on the daemon to force stepwise `PLAN_RUN` replay inside `PLAN_DECODE_GREEDY` for differential parity checks.
- **`Q8_0` vs llama.cpp**:
  - Decode `1T`: **1.49x** faster (`27.3` vs `18.4 tok/s`).
  - Decode `8T`: **1.32x** faster (`121.6` vs `92.1 tok/s`).
  - Decode `16T`: **1.15x** faster (`165.3` vs `143.1 tok/s`).
  - Prefill `16T`: **3.05x** faster (`2,455.5` vs `805.9 tok/s`).
  - Prefill range (`1T-16T`): **3.05x-3.97x** faster.
  - Load time `16T`: **`153.6 ms`** via single-pass `mmap`-backed `CPU_QD_PACK_FILE`.
  - Load time `8T`: **`162.6 ms`** via single-pass `mmap`-backed `CPU_QD_PACK_FILE`.
  - Memory `16T`: `~same` RSS (`1,321.0` vs `1,345.5 MiB`).
- **`Q4_0` vs llama.cpp**:
  - Decode `1T`: **1.76x** faster (`46.3` vs `26.2 tok/s`).
  - Decode `8T`: **1.34x** faster (`203.9` vs `151.8 tok/s`).
  - Decode `16T`: **1.06x** faster (`208.8` vs `196.5 tok/s`).
  - Prefill `16T`: **1.86x** faster (`2,521.4` vs `1,354.3 tok/s`).
  - Prefill range (`1T-16T`): **1.86x-2.05x** faster.
  - Load time `16T`: **`99.6 ms`** via single-pass `mmap`-backed `CPU_QD_PACK_FILE`.
  - Load time `8T`: **`113.5 ms`** via single-pass `mmap`-backed `CPU_QD_PACK_FILE`.
  - Memory `16T`: **~half the RSS** (`732.5` vs `1,420.5 MiB`, packed buffers with GGUF unmapped after load).
- **Greedy parity ("The capital of France is")**:
  - `Q4_0` agrees on 32/32 tokens.
  - `Q8_0` agrees teacher-forced on 30/32 steps, with both differences near-ties (llama.cpp top-2 logit gap `0.071`/`0.014`, Alien `0.011`/`0.030`, matching the shift from changing Alien's KV page size).

<details>
<summary>Full GGUF Q8_0 / Q4_0 vs. llama.cpp benchmark table (1, 8, 16 threads)</summary>

- **Q8_0:**
  - **Threads:** 1
  - **Alien decode tok/s:** 27.3
  - **llama.cpp decode tok/s:** 18.4
  - **Decode:** 1.49x
  - **Alien prefill tok/s:** 221.3
  - **llama.cpp prefill tok/s:** 55.7
  - **Prefill:** 3.97x
  - **Alien load ms:** 516.4
  - **Alien RSS MiB:** 1,320.8
  - **llama.cpp RSS MiB:** 1,354.5
- **Q8_0:**
  - **Threads:** 8
  - **Alien decode tok/s:** 121.6
  - **llama.cpp decode tok/s:** 92.1
  - **Decode:** 1.32x
  - **Alien prefill tok/s:** 1,393.9
  - **llama.cpp prefill tok/s:** 408.6
  - **Prefill:** 3.41x
  - **Alien load ms:** 162.6
  - **Alien RSS MiB:** 1,320.9
  - **llama.cpp RSS MiB:** 1,351.5
- **Q8_0:**
  - **Threads:** 16
  - **Alien decode tok/s:** 165.3
  - **llama.cpp decode tok/s:** 143.1
  - **Decode:** 1.15x
  - **Alien prefill tok/s:** 2,455.5
  - **llama.cpp prefill tok/s:** 805.9
  - **Prefill:** 3.05x
  - **Alien load ms:** 153.6
  - **Alien RSS MiB:** 1,321.0
  - **llama.cpp RSS MiB:** 1,345.5
- **Q4_0:**
  - **Threads:** 1
  - **Alien decode tok/s:** 46.3
  - **llama.cpp decode tok/s:** 26.2
  - **Decode:** 1.76x
  - **Alien prefill tok/s:** 227.2
  - **llama.cpp prefill tok/s:** 110.9
  - **Prefill:** 2.05x
  - **Alien load ms:** 329.3
  - **Alien RSS MiB:** 732.3
  - **llama.cpp RSS MiB:** 1,420.6
- **Q4_0:**
  - **Threads:** 8
  - **Alien decode tok/s:** 203.9
  - **llama.cpp decode tok/s:** 151.8
  - **Decode:** 1.34x
  - **Alien prefill tok/s:** 1,479.2
  - **llama.cpp prefill tok/s:** 772.8
  - **Prefill:** 1.91x
  - **Alien load ms:** 113.5
  - **Alien RSS MiB:** 732.4
  - **llama.cpp RSS MiB:** 1,420.6
- **Q4_0:**
  - **Threads:** 16
  - **Alien decode tok/s:** 208.8
  - **llama.cpp decode tok/s:** 196.5
  - **Decode:** 1.06x
  - **Alien prefill tok/s:** 2,521.4
  - **llama.cpp prefill tok/s:** 1,354.3
  - **Prefill:** 1.86x
  - **Alien load ms:** 99.6
  - **Alien RSS MiB:** 732.5
  - **llama.cpp RSS MiB:** 1,420.5

</details>

Per-rep rates, loads, CPU lists and token ids of this run: [`bench/ml/results/results_qdecode_llamacpp.json`](../bench/ml/results/results_qdecode_llamacpp.json). Reproduce (weights and llama.cpp are downloaded and built outside the repository):

```bash
./bench/ml/llm/bench_qdecode_llamacpp.aln --model /m/llama32-1b-q8_0.gguf,/m/llama32-1b-q4_0.gguf \
  --llama-cpp /path/to/llama.cpp --threads 1,8,16 --prompt-len 128 --gen 128 --reps 5 --json /tmp/qd.json
```

---

---

## Full-Stack Inference and Closed-Loop Online RLVR

**`ml.infer`** unifies formally verified LLM serving and online post-training in a single binary with zero Python and zero serialization between training and serving (full design spec: [`docs/designs/ml/ml-infer.md`](designs/ml/ml-infer.md)):

- **Zero-Serialization Shared-Slot Live Train <-> Serve**:
  - Trainer (`autograd`/`optim`/`lora`) and inference engine ([`lib/ml/serve_mods/infer_engine.aln`](../lib/ml/serve_mods/infer_engine.aln), [`lib/ml/serve_mods/infer_model.aln`](../lib/ml/serve_mods/infer_model.aln)) share root-epoch-pinned (`EPOCH_KEEP`) tensor handles via generation-stamped `WeightSnapshot` and `AdapterSnapshot` descriptors.
  - Runs over POSIX SHM SPSC Ring IPC ([`ext/ml/rt_shm.h`](../ext/ml/rt_shm.h)), eliminating `.safetensors` disk round-trips and mid-stream weight tearing.
- **Formally Verified PagedAttention & Quantized Decode**:
  - Pure `--caps none` 2-phase block table + leaf-only LRU radix prefix cache ([`lib/ml/serve_mods/kv_pager.aln`](../lib/ml/serve_mods/kv_pager.aln)) and `q8_0` / `q8_vnni` (`vpdpbusd`) / `q4_g32/64/128` quantized GEMM ([`lib/ml/quant.aln`](../lib/ml/quant.aln)).
  - Ragged `PAGED_ATTN`, lossless speculative decoding ([`lib/ml/serve_mods/spec_decode.aln`](../lib/ml/serve_mods/spec_decode.aln)), and certified `deftile` PTX kernels (`tile-q4-gemv`, `tile-q8-gemv`, `tile-paged-attn-decode`).
- **Multi-Tenant Zero-Copy LoRA Hot-Swapping & Closed-Loop Online RLVR/GRPO**:
  - Single-binary prefill-once + `infer-fork-rollouts!` copy-on-write rollouts, pure `--caps none` deterministic grading, and GRPO with differentiable Schulman `k3` KL against the frozen base policy (`adapter = nil`).
  - Live in-memory `infer-publish-lora!` and OpenAI-compatible SSE serving ([`lib/ml/serve_mods/infer_openai.aln`](../lib/ml/serve_mods/infer_openai.aln), [`examples/ml/serve_llm.aln`](../examples/ml/serve_llm.aln)).
- **35 Lean 4 machine-checked Serving Theorems**:
  - [`lib/ml/gpu_mods/verify_paged_kv.aln`](../lib/ml/gpu_mods/verify_paged_kv.aln) (18 theorems) and [`lib/ml/gpu_mods/verify_infer.aln`](../lib/ml/gpu_mods/verify_infer.aln) (17 theorems).
  - Part of the **625 Lean 4 machine-checked theorem** corpus (`0 sorry`, zero skipped proof steps inside Lean: `209` extracted across `10` pure modules + `416` hand-modeled in `bench/verify/ml/*.lean`).

### Measured Inference & RLVR Benchmarks (AMD EPYC Genoa AVX-512F, POSIX SHM SPSC Ring IPC)

- **Quantized Inference, Radix Prefix Cache, CoW Fork & Speculative Decode ([`bench/ml/standalone/bench_infer.aln`](../bench/ml/standalone/bench_infer.aln))**:
  - See the auto-generated breakdown in [Measured CPU Benchmarks](#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) for current FP32 / `Q8_0` / `Q8_VNNI` / `Q4_G32` decode latencies, weight footprint, radix prefix cache speedup, CoW fork rollouts, and speculative decode (greedy token parity against FP32 verified).
- **Closed-Loop Online RLVR ([`examples/ml/rlvr_loop_demo.aln`](../examples/ml/rlvr_loop_demo.aln))**:
  - Raises reward from `0.563` baseline to **`0.875` (`+0.313` gain)** over 12 online GRPO + Schulman `k3` KL steps (`fork_shared = 3`, `adapter_ver = 1..13`).
  - Serializes **0 bytes to disk**, with exact live train-serve LoRA parity (`0` skew) and `active_handles = 0`.

```bash
# Run closed-loop online RLVR/GRPO demo, inference benchmark, or serving/RLVR E2E suites
./build/alien-run examples/ml/rlvr_loop_demo.aln
./build/alien-run -O2 bench/ml/standalone/bench_infer.aln
./tests/ml/run_ml_tests.aln m9
```

---

<a id="phase-2-nvidia-a100-gpu-stack-445-0-spill-ptx-kernels"></a>

---

## Turnkey NVIDIA GPU Runbook (`sm_80+`)

### Hardware-Certification Boundary (Read First)

Be clear about what is already verified on CPU-only hosts vs. what requires a physical NVIDIA GPU:

- **Verified on CPU-only hosts**:
  - Real NVIDIA `ptxas` compilation (`sm_80` PTX 7.0 and `sm_90` PTX 7.8, 0 errors, 0 bytes spills) + `nvdisasm` SASS inspection.
  - Bit-for-bit emitter faithfulness (`ptx_interp(ptx_emit(ir)) == simt_sim(ir)`).
  - C11 runtime daemon under `-fsanitize=address,undefined` with fatal UBSan reports (0 leaks, 0 UB), and the daemon plus all three GPU mocks built that way so clang's `-fsanitize=function` checks every CUDA Driver, `cuBLAS`, and `NCCL` call against the shared [`ext/ml/rt_device_abi.h`](../ext/ml/rt_device_abi.h) types.
  - Exact CUDA Driver, `cuBLAS`, and `NCCL` ABI call sequences via `mock_libcuda.so`, `mock_libcublas.so`, and `mock_libnccl.so` (`ALIEN_ML_ALLOW_MOCK=1`).
- **Requires physical silicon (`sm_80+` NVIDIA GPU host)**:
  - Real driver PTX JIT (`cuModuleLoadDataEx`), real GPU VRAM execution, live `cuBLAS` numerical throughput, and live NVLink/PCIe `libnccl.so.2` multi-GPU collectives.

### Step-by-Step Live Silicon Runbook

Run the following on a Linux host with 1+ NVIDIA `sm_80+` GPUs (Ampere A100/RTX 30xx, Hopper H100, etc.):

```bash
# 1. Preflight: verify GPU driver, cuBLAS, NCCL, and optional ptxas
nvidia-smi
ldconfig -p | grep -E 'libcuda\.so\.1|libcublas\.so|libnccl\.so\.2'
command -v ptxas && ptxas --version

# 2. Build Alien toolchain (if not already built), then expose alien-run for shebang scripts.
make all
export PATH="$PWD/build:$PATH"

# 3. Run the CUDA/GPU ML test suite, full ML suite, or turnkey M8 proof certificate
./tests/ml/run_ml_tests.aln cuda
./tests/ml/run_ml_tests.aln all
./tests/ml/run_ml_tests.aln verify --cert /tmp/ml_verify_cert.json

# 4. Run a custom Alien-S-GPU kernel on physical CUDA silicon
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_06_cuda_gpu.aln \
  --out-elf /tmp/guide_06_cuda_gpu
/tmp/guide_06_cuda_gpu --call main -- --backend cuda

# 5. Train 2-layer MiniGPT end-to-end on GPU 0 (with cuBLAS GEMM + PTX kernels)
./build/alien -O1 --lib-dir lib --file examples/ml/train_minigpt.aln \
  --out-elf /tmp/train_minigpt
/tmp/train_minigpt --call main -- --backend cuda --device 0 --steps 50

# 6. Train 2-rank DDP MiniGPT across GPU 0 and GPU 1 over real libnccl.so.2
#    (the coordinator automatically pins GPU device <rank> per worker)
./build/alien -O1 --lib-dir lib --file examples/ml/train_ddp_minigpt.aln \
  --out-elf /tmp/train_ddp_minigpt
/tmp/train_ddp_minigpt --call main -- --backend cuda --transport nccl --world 2
```

#### 8-GPU Inference Optimizations vs vLLM / SGLang / llama.cpp (Share-Twin Prefill, Sharded Argmax, Host-Reduced All-Reduce, Qwen3 `tcmoe`)

Measured head-to-head on 8x A100 80 GB over PCIe (no NVLink) against vLLM 0.34, SGLang 1.0, and llama.cpp (CUDA, layer split):

- **Share-twin chunked prefill ([`ext/ml/rt_cuda_llama3_tp4_turbo.h`](../ext/ml/rt_cuda_llama3_tp4_turbo.h), [`lib/ml/models_mods/llama3_70b_tp4.aln`](../lib/ml/models_mods/llama3_70b_tp4.aln))**:
  - `LLAMA3_INIT` option `share` opens a second engine over the parked engine's weights, norms, and paged KV pools (`LLAMA3_AUX_SWAP` swaps active and parked engines; only device pointers are borrowed while the lender retains ownership).
  - A `spec=R,share` twin (`R` up to 64) prefills `R` prompt positions per step via `LLAMA3_SPEC_FILL n p t_0 .. t_{R-1}`, then `B=1` decode continues via `LLAMA3_RESUME start tok` on the same KV pool without copying (`l3-aux-swap!`, `l3-spec-prefill!`, `l3-resume!`, bench `--pf 64`).
  - Llama-3.3-70B `TP=8` TTFT: **814 ms** at 512 tokens and **13.9 s** at 8,536 tokens (all six real-prompt answers unchanged).
- **Sharded greedy argmax ([`ext/ml/rt_cuda_llama3_argmax.h`](../ext/ml/rt_cuda_llama3_argmax.h), INIT option `am=local`)**:
  - Each rank reduces its vocabulary shard to per-row `(order-preserving key, global index)` records, exchanging compact `W x B x 4 f32` records in one captured all-reduce instead of gathering `[W][B][V / W]` logits (`16 MiB` at `B=64`).
  - Uses the same tie rule as `SAMPLE_ARGMAX` (`LLAMA3_LOGITS` is refused), improving `B >= 8` decode throughput by **+4-9%**.
- **Host-reduced eager all-reduce ([`ext/ml/rt_dist_hostred.h`](../ext/ml/rt_dist_hostred.h), opt-in `ALIEN_ML_DIST_HOSTRED_BYTES=<min bytes>`)**:
  - CPUs sum rank contributions in rank-order `f32` (bit-identical to the captured two-shot path) across NUMA-local pipelined chunks so each GPU transfers `S` up + `S` down instead of `~1.9 S`.
  - 8 ranks, eager `bf16`: `16 MiB` in **4.95 ms** (vs NCCL SHM `6.30 ms`, sockets `7.21 ms`); `32 MiB` in **9.25 ms** (vs `12.28 ms` / `13.34 ms`). Below `~8 MiB` NCCL SHM matches it, so set `8388608` as the threshold.
- **Qwen3-MoE `tcmoe` ([`lib/ml/models_mods/qwen3_tp8.aln`](../lib/ml/models_mods/qwen3_tp8.aln), `q8-engine-new-tc!`)**:
  - Zero-repack tensor-core grouped 4-bit kernels (`DSTC_MOE_GU` / `DSTC_MOE_DN`) for `B >= 6` decode and prefill, benchmarked with distinct start tokens (`q8-bench-preseed-ex!`, `--seed distinct`).
  - Qwen3-235B-A22B throughput: **687 tok/s** at `B=32` and **814 tok/s** at `B=64`.
- **Verification & benchmarks**: [`tests/ml/llm/multi_gpu/m11_llama3_twin_test.aln`](../tests/ml/llm/multi_gpu/m11_llama3_twin_test.aln) and [`bench/ml/w7/bench_allreduce_hostred_8gpu.aln`](../bench/ml/w7/bench_allreduce_hostred_8gpu.aln).

#### Compute / All-Reduce Overlap (`mb=2`) and Pipeline-Parallel Prefill Twin (`pp`)

- **Compute / All-Reduce Overlap ([`ext/ml/rt_cuda_llama3_overlap.h`](../ext/ml/rt_cuda_llama3_overlap.h), `LLAMA3_INIT` option `mb=2`, even batch `>= 4`, bench `--mb 2`)**:
  - Runs two row halves as a ping-pong over two CUDA Graph branches so one half's GEMMs overlap the other half's PCIe all-reduce on one totally ordered high-priority comm branch (`ALIEN_ML_LLAMA3_OV_BLOCKS`, default `4`), keeping full-batch split-K/split-KV plans for bit-identical tokens and logits (`m11_llama3_overlap_test`).
  - 70B `B=64` decode (`TP=4`): **980 / 979 / 812 tok/s** at `512 / 2K / 8K` context (vs vLLM `694 / 662 / 550 tok/s`).
  - 70B `B=64` decode (`TP=8`): **831 / 831 / 828 tok/s** at `512 / 2K / 8K` context.
  - `spec=R,share` prefill twin (`TP=8`): reaches **820 tok/s**.
- **Pipeline-Parallel Prefill Twin ([`ext/ml/rt_cuda_llama3_pp.h`](../ext/ml/rt_cuda_llama3_pp.h), INIT `spec=R,pp` in graph mode `0`, verb `LLAMA3_PP_FILL h n`, `l3-pp-prefill!`, bench `--pf 64 --pp 1`)**:
  - Each rank `s` holds full-width layers `[s L / W, (s + 1) L / W)` and pipelines `R`-row prompt chunks (passing only the residual pair across stage boundaries), then hands each layer's KV heads to the parked TP engine's pools for `l3-resume!` decode.
  - Column-parallel GEMMs match the TP shard plan and row-parallel GEMMs sum across `W` shards via `l3pp_rank_sum` (rank-order `f32`), giving bit-exact parity with the TP engine (`m11_llama3_pp_prefill_test`).
  - 70B single-prompt prefill (`8` stages, `512 / 2K / 8K`): **1,952 / 3,015 / 2,859 tok/s** (vs llama.cpp 8-GPU layer split `564 / 1,611 / 2,199 tok/s`, vLLM TP `~960 tok/s`).
  - 70B single-prompt prefill (`4` stages, `512 / 2K / 8K`): **1,546 / 2,047 / 1,733 tok/s**.
  - Extra memory footprint: full-width weights of `L / W` layers (`~4.4 GB` at `W=8`) plus hand-off staging.

### Inspecting Live `INFO` Telemetry Fields

Calling `(rt/rt-info sess)` queries the daemon's `INFO` RPC. It returns `(ok . fields)` with string keys and values, or `(err . message)` if the RPC fails:

- **`backend`:** `"cuda"` when initialized on GPU (`"cpu"` on host fallback)
- **`device_id` / `device_name`:** Active CUDA device ordinal and sanitized GPU model name (e.g. `NVIDIA_A100-SXM4-80GB`)
- **`sm_arch`:** Detected compute capability target used for PTX emission (e.g. `sm_80`, `sm_90`)
- **`cublas`:** `1` when `libcublas.so.*` loaded and bound to the session stream (`0` if disabled via `ALIEN_ML_NO_CUBLAS=1`)
- **`cublas_calls`:** Total `GEMM`/`BMM` dispatches executed through `cuBLAS`
- **`cuda_launches`:** Total PTX `cuLaunchKernel` dispatches on the session's async stream
- **`cuda_syncs`:** Explicit stream synchronizations (keep low: batched ops run asynchronously on one stream)
- **`cuda_allocs` / `cuda_reuses`:** Raw `cuMemAlloc` count vs. stream-event-safe pool hits (`cuda_reuses` should dominate after step 1)
- **`pool_bytes` / `active_bytes` / `peak_bytes`:** Cached pool bytes, currently live tensor bytes, and high-water mark (resettable via `RESET_PEAK`)
- **`last_batch_ms`:** GPU event-timed duration (ms) of the most recent `BATCH_RUN` execution
- **`vram_free` / `vram_total`:** Live CUDA device free and total VRAM bytes (`cuMemGetInfo_v2`, outside graph capture)
- **`capturing` / `live_graphs`:** `1` during active CUDA Graph capture, and count of currently instantiated live CUDA Graphs
- **`deterministic` / `cublas_workspaces`:** `1` when fixed-order deterministic RecSys backward is active (`ALIEN_ML_DETERMINISTIC=1` / `SET_DETERMINISTIC`), plus attached persistent per-stream 32 MiB cuBLAS workspaces
- **`active_handles`:** Live tensor handle count (must return to `0` after `with-ml-epoch` or clean shutdown)

Useful runtime environment knobs:
- `ALIEN_ML_DEVICE_ID=<n>`: pin the daemon to CUDA device `<n>` (automatically set per rank by `train_ddp_minigpt.aln`).
- `ALIEN_ML_NO_CUBLAS=1`: force fallback from `cuBLAS` to Alien-S-GPU PTX GEMM kernels for A/B numerical comparison.
- `ALIEN_ML_STATIC_WEIGHTS=1`: opt-in inference mode declaring that FP32 `[N, K]` `B` weights passed to packed `XFORM_GEMM` (`M > 8`) are never mutated in place after first use, enabling per-slot-generation K-major transposed copies (`wt[K, N]`) for NN cuBLASLt prefill tuning.
- `ALIEN_ML_ALLOW_MOCK=1`: test-only gate permitting `ALIEN_ML_CUDA_LIB` / `ALIEN_ML_CUBLAS_LIB` / `ALIEN_ML_NCCL_LIB` overrides (logged loudly to `stderr`).

---

<a id="m8-full-stack-verification"></a>

---

## Using Alien-ML with Universal AlienMVC & Verified Privacy (Level 4)

Applications built on Universal AlienMVC can opt into pure `--caps none` ML ranking, warehouse feature export, and streaming AI assist via [`lib/mvc/ml.aln`](../lib/mvc/ml.aln):

- **Policy-checked feature specs (`MvcFeatureSpec`)**: Every feature input column is validated by name against the table's `PrivacyPolicy` (blocking `VIS-OWNER` fields like `email` or `private_notes` and requiring `PURP-ML-RANKING` or `PURP-ML-TRAINING`).
- **Consent- & erasure-filtered WH -> ML export & RecSys/ANN ranking**:
  - `mvc-ml-export-dw-matrix` enforces the live warehouse analytics fence and `PURP-ML-TRAINING` consent before exporting `[N, D]` `DwMlTensor` via [`dw.ml_bridge`](../lib/dw/ml_bridge.aln).
  - `mvc-ml-rank-candidates` pre-filters erased and opted-out subjects before `dw-ann-exact-simd-topk` and `ml.recsys_serve/format-recommend-response`.
- **Policy-checked AI prompt projection & SSE (`ml.infer_openai`)**: `mvc-ai-build-chat-prompt` admits only `PURP-AI-ASSIST` record fields into Llama-3/ChatML templates, and `mvc-ai-stream-tokens` emits UTF-8-safe OpenAI SSE chunks.
- **Reference sample**: See [`examples/alienpic/mvc/alienpic_ml.aln`](../examples/alienpic/mvc/alienpic_ml.aln), the **[App Builder Guide](app-builder.md)**, and the **[Verified Privacy Guide](privacy.md)**.

---

## Low-Level GPU Kernels, PTX Internals & Formal Proof Appendix

Deep technical specifications live in **[`docs/internals/ml-internals.md`](internals/ml-internals.md)** (and [`docs/designs/ml/ml-architecture-design.md`](designs/ml/ml-architecture-design.md) for the wire protocol design):

- **[Track 2: For GPU Kernel Hackers](internals/ml-internals.md#track-2-for-gpu-kernel-hackers):** Direct Alien-S-GPU kernel authoring, `cp.async`, Tensor Core `mma.sync`, and SIMT verification.
- **[Certifying Triton-Like Tile GPU DSL (`ml.triton` / `deftile`)](internals/ml-internals.md#certifying-triton-like-tile-gpu-dsl-mltriton--deftile):** Portable tile lowering to PTX 7.x and C11.
- **[Full-Stack Verifiability & Turnkey Proof Certificates](internals/ml-internals.md#full-stack-verifiability-and-turnkey-proof-certificates):** 1,462 public Lean 4 theorems (`0 sorry`, zero skipped proof steps inside Lean), bug-catching case studies, and certificate emission.
- **[NVIDIA A100/H100/B300 GPU Stack (1,380 0-Spill PTX Kernels)](internals/ml-internals.md#nvidia-a100-gpu-stack-1380-0-spill-ptx-kernels):** Complete multi-GPU serving, training, RL, RecSys, and GBDT scorecards.
- **[Full-Stack Verification & Module Map](internals/ml-internals.md#full-stack-verification):** Complete `make test-ml-cpu` / `make test-ml-serve` / `make test-ml-train` / `make test-ml-mobile` / `make test-ml-vulkan` / `make verify-ml` gates and [`lib/ml/`](../lib/ml/) inventory.
