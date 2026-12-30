# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **7 languages**: **Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, **Go**, **Node.js**, **Erlang/OTP (BEAM)**, and **Python (CPython)**.

Covers the 4-workload **Mini-Alien** core, **6-Language ACR Concurrency & HTTP/1.1**, and **Alien-ML** (CPU, NVIDIA A100-80GB, 4xA100 Multi-GPU & Quantized Inference).

Also includes stack suites (**AlienDB**, **AlienWeb** + TechEmpower HTTP+DB, **AlienDW**, **AlienTouch**), **Workload 5: Lean 4 Verifiability**, and **Token Efficiency & Footprint**.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [Alien-ML Guide](ml.md) · [Concurrency Guide](concurrency-guide.md)
> [ACR Runtime](acr.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Compile Time](#2-compile-time)
3. [Runtime Comparison](#3-runtime-comparison)
4. [Concurrency Comparison (`--acr`, 6 Languages)](#4-concurrency-comparison---acr-6-languages)
   - [4.1 Native ARM64 & Multicore Scaling](#41-native-arm64--multicore-scaling)
5. [Alien-ML Benchmarks (vs. PyTorch & Quantized Inference)](#5-alien-ml-benchmarks-vs-pytorch--quantized-inference)
   - [5.1 NVIDIA A100-80GB 60-Cell Llama-3 Inference Scorecard](#51-nvidia-a100-80gb-60-cell-llama-3-inference-scorecard)
   - [5.2 192-vCPU AMD EPYC-Genoa Scale LLM Inference Scorecard](#52-192-vcpu-amd-epyc-genoa-scale-llm-inference-scorecard)
   - [5.3 Multi-GPU (4xA100-40GB PCIe) Collectives, TP2/TP4, DP4 FSDP & Zero-Copy DLPack Offload](#53-multi-gpu-4xa100-40gb-pcie-collectives-tp2tp4-dp4-fsdp--zero-copy-dlpack-offload)
   - [5.4 NVIDIA A100 RecSys & 16-Bit Sequence-Op Benchmarks](#54-nvidia-a100-recsys--16-bit-sequence-op-benchmarks)
   - [5.5 Multi-GPU 70B Live Serving, RL, Speculative Decoding, Sparse MoE (EP=4/EP=8) & Multimodal Scorecards](#55-multi-gpu-70b-live-serving-rl-speculative-decoding-sparse-moe-ep4ep8--multimodal-scorecards)
   - [Stack Charts: NVIDIA A100 GPU, AlienDB, AlienWeb & AlienDW](#stack-charts-nvidia-a100-gpu-aliendb-alienweb--aliendw)
     - [Built-in Cryptography (`crypto`, PQC & Classical vs OpenSSL 3.5.9 & Go 1.27.3)](#built-in-cryptography-crypto-pqc--classical-vs-openssl-359--go-1273)
     - [Mobile Media Codecs (`png`, `webp_lossless` vs libpng 1.6.59, Wuffs & libwebp 1.6.0)](#mobile-media-codecs-png-webp_lossless-vs-libpng-1659-wuffs--libwebp-160)
6. [Workload 5: Lean 4 Formal Verifiability](#6-workload-5-lean-4-formal-verifiability)
7. [Token Efficiency, Code & Binary Footprint](#7-token-efficiency-code--binary-footprint)
   - [7.1 Agent Token Efficiency & Code Compactness](#71-agent-token-efficiency--code-compactness)
   - [7.2 Code & Compiled Binary Footprint](#72-code--compiled-binary-footprint)
8. [AlienBrowser Benchmarks (AML vs Legacy & 5-Engine Scorecard)](#8-alienbrowser-benchmarks-aml-vs-legacy--5-engine-scorecard)
9. [Additional A/B Harnesses](#9-additional-ab-harnesses)
10. [Reproducing & Auto-Updating](#10-reproducing--auto-updating)

---

## 1. Overview & Methodology

> **Note:** Alien's compiler, optimizer, and runtime are undergoing active, ongoing optimization, so the numbers on this page are a point-in-time snapshot and may continue to improve as optimizations land.

All combined and responsive Light/Dark charts plus auto-generated tables in Sections 2-7 (including built-in cryptography, AlienDB, AlienWeb, TechEmpower, AlienMVC, AlienDW, AlienOS, and Alien-ML A100/H100/B300 GPU) are built by [`tools/scripts/update-bench-docs.aln`](../tools/scripts/update-bench-docs.aln).

The pure Alien updater checks 266 outputs in this checkout. Its main pass covers 12 combined SVGs, 128 responsive SVGs and four Markdown files. Suite-specific generators check another 122 charts.

- **Selected benchmark inputs**:
  - Core, concurrency & crypto: [`bench/results.json`](../bench/results.json), [`bench/acr/conc_bench/results.json`](../bench/acr/conc_bench/results.json), [`bench/crypto/results.json`](../bench/crypto/results.json).
  - Alien-ML core & LLM: [`bench/ml/results/cpu/results.json`](../bench/ml/results/cpu/results.json), [`bench/ml/results/results_a100_infer.json`](../bench/ml/results/results_a100_infer.json), [`bench/ml/results/results_a100_multigpu.json`](../bench/ml/results/results_a100_multigpu.json), [`bench/ml/results_msl_2xh100_sm90a_oss.json`](../bench/ml/results_msl_2xh100_sm90a_oss.json), [`bench/ml/results_msl_4xgb300_blackwell_oss.json`](../bench/ml/results_msl_4xgb300_blackwell_oss.json).
  - Alien-ML CPU audio, vision & attention ops: [`bench/ml/results/results_cpu_pr1_ops.json`](../bench/ml/results/results_cpu_pr1_ops.json).
  - Alien-ML RecSys & tabular:
    [`bench/ml/results/results_a100_recsys.json`](../bench/ml/results/results_a100_recsys.json),
    [`bench/ml/results/results_a100_tabular.json`](../bench/ml/results/results_a100_tabular.json),
    [`bench/ml/results/results_a100_recsys_cross.json`](../bench/ml/results/results_a100_recsys_cross.json),
    [`bench/ml/results/a100/results_a100_gbdt_oblivious.json`](../bench/ml/results/a100/results_a100_gbdt_oblivious.json),
    [`bench/ml/results/results_a100_gbdt_hist_leafwise.json`](../bench/ml/results/results_a100_gbdt_hist_leafwise.json),
    [`bench/ml/results/results_a100_gbdt_multitask.json`](../bench/ml/results/results_a100_gbdt_multitask.json),
    [`bench/ml/results/results_a100_recsys_loss.json`](../bench/ml/results/results_a100_recsys_loss.json),
    [`bench/ml/results/results_a100_listwise_attn.json`](../bench/ml/results/results_a100_listwise_attn.json),
    [`bench/ml/results/results_a100_recsys_hstu.json`](../bench/ml/results/results_a100_recsys_hstu.json),
    [`bench/ml/results/results_a100_recsys_realworld_e2e.json`](../bench/ml/results/results_a100_recsys_realworld_e2e.json).
  - Alien-ML pipelines & fused ops:
    [`bench/ml/results/results_a100_recsys_e2e.json`](../bench/ml/results/results_a100_recsys_e2e.json),
    [`bench/ml/results/results_a100_recsys_sparse_emb.json`](../bench/ml/results/results_a100_recsys_sparse_emb.json),
    [`bench/ml/results/results_a100_recsys_mmoe.json`](../bench/ml/results/results_a100_recsys_mmoe.json),
    [`bench/ml/results_a100_recsys_fullstack.json`](../bench/ml/results_a100_recsys_fullstack.json),
    [`bench/ml/results_a100_recsys_fullstack_v2.json`](../bench/ml/results_a100_recsys_fullstack_v2.json),
    [`bench/ml/results/results_a100_fp8_quant_fused.json`](../bench/ml/results/results_a100_fp8_quant_fused.json),
    [`bench/ml/results/results_a100_recsys_fused_ln.json`](../bench/ml/results/results_a100_recsys_fused_ln.json).
  - Alien-ML H100 & A100-80GB full-stack RecSys & GBDT (certified vs public PyPI PyTorch `2.11.0+cu128`):
    [`bench/ml/recsys/results_h100_recsys_fullstack.json`](../bench/ml/recsys/results_h100_recsys_fullstack.json),
    [`bench/ml/recsys/results_h100_recsys_fullstack_v2.json`](../bench/ml/recsys/results_h100_recsys_fullstack_v2.json),
    [`bench/ml/recsys/results_h100_gbdt_oblivious.json`](../bench/ml/recsys/results_h100_gbdt_oblivious.json),
    [`bench/ml/recsys/results_a100_80gb_recsys_fullstack.json`](../bench/ml/recsys/results_a100_80gb_recsys_fullstack.json),
    [`bench/ml/recsys/results_a100_80gb_recsys_fullstack_v2.json`](../bench/ml/recsys/results_a100_80gb_recsys_fullstack_v2.json),
    [`bench/ml/recsys/results_a100_80gb_gbdt_oblivious.json`](../bench/ml/recsys/results_a100_80gb_gbdt_oblivious.json).
  - Alien-ML H100 and A100 tabular, leaf-wise GBDT and multi-task GBDT (provisional):
    [`bench/ml/results/h100/results_h100_tabular.json`](../bench/ml/results/h100/results_h100_tabular.json),
    [`bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json`](../bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json),
    [`bench/ml/results/h100/results_h100_gbdt_multitask.json`](../bench/ml/results/h100/results_h100_gbdt_multitask.json).
  - Alien-ML optimizer & transformer ops: [`bench/ml/results/results_a100_recsys_adamw_fused.json`](../bench/ml/results/results_a100_recsys_adamw_fused.json), [`bench/ml/results/results_a100_fused_swiglu.json`](../bench/ml/results/results_a100_fused_swiglu.json), [`bench/ml/results/results_a100_fused_qkv_rope.json`](../bench/ml/results/results_a100_fused_qkv_rope.json).
  - Alien-ML Pure-Alien Conv / SDPA / RoPE / Pad & `LT_GEMM_ACC` ops: [`bench/ml/results_a100_pr1_ops.json`](../bench/ml/results_a100_pr1_ops.json).
  - Stack suites: [`bench/db/results.json`](../bench/db/results.json), [`bench/web/results.json`](../bench/web/results.json), [`bench/web/techempower/results.json`](../bench/web/techempower/results.json), [`bench/web/mvc/results.json`](../bench/web/mvc/results.json), [`bench/dw/results.json`](../bench/dw/results.json).
  - AlienOS: [`bench/alien_os/results/results.json`](../bench/alien_os/results/results.json), [`bench/alien_os/results/kvm_md_results.json`](../bench/alien_os/results/kvm_md_results.json), [`bench/alien_os/results/density_results.json`](../bench/alien_os/results/density_results.json).
  - AlienAudio DSP: [`bench/audio_rt/results_mac_a64.json`](../bench/audio_rt/results_mac_a64.json), [`bench/audio_rt/results_w45.json`](../bench/audio_rt/results_w45.json).
  - Formal verification: [`bench/verify/verif_results.json`](../bench/verify/verif_results.json).
- **Bit-for-bit output parity**:
  - Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Go`, `Node.js`, `Erlang`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload.
  - All 10 arms are asserted to emit **100% identical stdout**.
- **No artificial handicaps**:
  - **C**: chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`.
  - **Rust**: `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`.
  - **Go**: native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`.
  - **Node.js**: persistent 32-way HAMT, `node:worker_threads`, and `new Function`.
  - **Erlang**: BEAM OTP persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`.
  - **Python**: iterative regex parsing, `ProcessPoolExecutor`, and `exec`.
  - **Alien**: 1-token defaults with gradual type hints, 32-way HAMT, [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), scoped [`with-arena`](language-guide.md#scoped-pure-bump-arenas-with-arena), and static zero-libc ELF64 emission.
- **Full methodology**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for the measurement protocol and an honest trade-off analysis, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

- **Official Benchmarked Languages:** **C** (`gcc`/`clang -O3`), **C++**, **Rust**, **Go**, **[Rattle](https://github.com/anthropics/rattle)** (`-O3 --whole-program --no-fallback` including proved AVX2/AVX-512 builds; [`bench/rattle/`](../bench/rattle/README.md)), **OCaml**, **Erlang/BEAM**, **Node.js V8 / Bun**, and **Python / NumPy / SciPy / PyTorch**.

## 2. Compile Time

Cold build latency across all 7 languages for the full macro-free Mini-Alien core (see [Section 7](#7-token-efficiency-code--binary-footprint) for per-language LOC and token counts). Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

> **Macros:** compile times are measured after macro expansion, which Alien caches by content hash, so the benchmark never rewards hand-unrolled or bloated code.
> No Mini-Alien implementation defines macros (Alien and every baseline; C keeps only `_POSIX_C_SOURCE` and Rust calls only standard-library macros such as `println!`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang-compile-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang-compile-light.svg"><img src="assets/bench/lang-compile-light.svg" alt="Compile Time (ms)" width="390"></picture>
</p>

---

## 3. Runtime Comparison

Steady-state runtime across all 7 languages on the Mini-Alien workloads. The table and summary below are regenerated from the latest full `make bench` run.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang-parse-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang-parse-light.svg"><img src="assets/bench/lang-parse-light.svg" alt="Runtime: parse-audit (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/lang-eval-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/lang-eval-light.svg"><img src="assets/bench/lang/lang-eval-light.svg" alt="Runtime: eval-symbolic (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/lang-parallel-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/lang-parallel-light.svg"><img src="assets/bench/lang/lang-parallel-light.svg" alt="Runtime: parallel-batch (ms)" width="390"></picture>
</p>

<!-- BENCH:STEADY_SUMMARY:START -->
- **Compiled rivals (4.97M-node corpus):** Alien `-O2` beats `rustc -O` by **2.2x-3.4x** (**49.4 ms** vs 166.0 ms on `parallel-batch`) and `gcc -O2` by **1.2x-1.6x**; leads Go on all **3/3** workloads (1.0x-2.8x; **2/3** >= 1.05x).
- **Managed & dynamic rivals:** Beats Node.js by **1.8x-9.2x**, Erlang/BEAM by **7.4x-17.4x**, and Python by **14.4x-35.2x** across steady-state workloads.
- **Cold compile speed:** Compiles **6.9x-45.1x faster** than C `-O2` / Rust `-O`, **1.4x faster** than Go (`-O1`), and **6.4x-17.3x faster** than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<details>
<summary>Full 7-language steady-state runtime table</summary>

<!-- BENCH:STEADY_TABLE:START -->
- **`parse-audit` (`4,969,241` nodes):**
  - **Alien `-O2`:** **346.25 ms**
  - **Alien `-O1`:** 623.24 ms
  - **C `-O2`:** 405.37 ms
  - **Go (`go1.27.3`):** 354.98 ms
  - **Rust `-O`:** 856.53 ms
  - **Node.js (v24):** 628.25 ms
  - **Erlang (BEAM OTP 26):** 2,552.08 ms
  - **Python (CPython 3.14):** 4,998.83 ms
  - **C `-O0` / Rust `-O0`:** 895.5 / 3,482.4 ms
- **`eval-symbolic` (`50k` TCO + HAMT):**
  - **Alien `-O2`:** **10.65 ms**
  - **Alien `-O1`:** 12.13 ms
  - **C `-O2`:** 17.46 ms
  - **Go (`go1.27.3`):** 29.76 ms
  - **Rust `-O`:** 23.46 ms
  - **Node.js (v24):** 98.49 ms
  - **Erlang (BEAM OTP 26):** 185.34 ms
  - **Python (CPython 3.14):** 374.81 ms
  - **C `-O0` / Rust `-O0`:** 40.2 / 86.8 ms
- **`parallel-batch` (`72` files, `6,126,716` nodes, 4c):**
  - **Alien `-O2`:** **49.38 ms**
  - **Alien `-O1`:** 59.85 ms
  - **C `-O2`:** 76.01 ms
  - **Go (`go1.27.3`):** 93.35 ms
  - **Rust `-O`:** 166.02 ms
  - **Node.js (v24):** 266.07 ms
  - **Erlang (BEAM OTP 26):** 481.32 ms
  - **Python (CPython 3.14):** 1,213.12 ms
  - **C `-O0` / Rust `-O0`:** 222.9 / 603.4 ms
- **`live-codegen` (`20` fns x `50k`)<sup>1</sup>:**
  - **Alien `-O1`:** **45.00 ms** *(1-shot 57.31)*
  - **C `-O2`:** 872.81 ms
  - **Go (`go1.27.3`):** 7,934.05 ms
  - **Rust `-O`:** 2,975.16 ms
  - **Node.js (v24):** 55.81 ms
  - **Erlang (BEAM OTP 26):** 321.03 ms
  - **Python (CPython 3.14):** 162.75 ms
  - **C `-O0` / Rust `-O0`:** 873.0 / 2,977.3 ms

Verified bit-for-bit identical stdout across all 10 execution arms (7 languages):
- `parse-audit`: `AUDIT defuns=38218 forms=38321 nodes=4969241 issues=115045`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=72 defuns=47828 forms=48888 nodes=6126716`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

</details>

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` measures dynamic-codegen latency rather than general compiler throughput (Node.js and Python have no separate AOT step, `n/a`).*

- *Dynamic arms*: Alien runs an in-process W^X JIT (host compile time excluded from steady-state; `1-shot` is `--jit-aln`); Erlang compiles in-VM (`compile:forms` + `code:load_binary`); Node.js uses `new Function`; Python uses `exec`.
- *AOT arms*: C, Rust, and Go fork `cc`/`rustc`/`go build -buildmode=plugin` + `dlopen` for the 20 generated functions.

---

### Fork/join result handoff

[`pmap_handoff.aln`](../bench/pmap_handoff.aln) times result construction and transfer, excluding validation and process startup. Use a fixed CPU affinity and alternate baseline and candidate runs.

- **Arguments `(kind bytes-per-task batches tasks)`**: `0` is a scalar, `1` is a string, `2`-`6` are `i64`, `f64`, `u8`, `i32`, and `f32` packed vectors, and `7` is a nested result.

```sh
build/alien -O2 --file bench/pmap_handoff.aln --bin /tmp/pmap-handoff
for bytes in 131072 262144 524288 786432 1048576 2097152 8388608; do
  taskset -c 0-7 /tmp/pmap-handoff --call main --args "(4 $bytes 32 8)"
done
build/alien -O2 --file bench/pmap_handoff_retained.aln --bin /tmp/pmap-retained
taskset -c 0-7 /tmp/pmap-retained --call main --args '(131072 400 64)'
/tmp/pmap-retained --call wire --args '(25600)'
```

The retained join keeps 25,600 results (3.125 GiB of payload) live. The `wire` case keeps the same number of distinct 8 KiB shared binaries live, isolating the hold table from the join's snapshot threshold.

[`pmap_alloc_scaling.aln`](../bench/pmap_alloc_scaling.aln) separates the cost of allocating inside a task from returning what it allocated, printing best and total round times in microseconds.

- **Arguments `(mode items lanes rounds)`**: `0` is pure arithmetic; `1` fills a `lanes`-lane `f64-vec` (2048 lanes = 16 KiB) and returns only its sum; `2` returns the vector itself; `3` and `4` do the same after a chain of 8 whole-vector ops.

Compare one core with eight:

```sh
build/alien -O2 --file bench/pmap_alloc_scaling.aln --bin /tmp/pmap-scale
for cpus in 0 0-7; do
  taskset -c $cpus /tmp/pmap-scale --call main --args '(2 64 2048 2000)'
done
```

Task results are packed into per-worker output arenas and the caller copies large batches back in parallel ([Zero-Copy Borrowed Fork-Join Parallelism](internals.md#zero-copy-borrowed-fork-join-parallelism)).

In steady state, returning a medium vector makes no system call and retained results scale close to transient ones.

Best round time (median of 5 runs on a 192-vCPU AMD EPYC Genoa KVM guest) reaches **4.1x-7.1x** scaling on 8 cores:

- Pure arithmetic: **6.1x**
- Transient 16 KiB vectors: **7.1x**
- Retained 16-64 KiB vectors: **4.1x-5.2x**

<details><summary>8-core pmap_alloc_scaling table</summary>

- **Pure arithmetic (`0 64 2048`):**
  - **1 core:** 135 µs
  - **8 cores:** 22 µs
  - **Speedup:** 6.1x
- **Transient 16 KiB (`1 64 2048`):**
  - **1 core:** 307 µs
  - **8 cores:** 43 µs
  - **Speedup:** 7.1x
- **Retained 16 KiB (`2 64 2048`):**
  - **1 core:** 224 µs
  - **8 cores:** 55 µs
  - **Speedup:** 4.1x
- **Retained 16 KiB (`2 126 2048`):**
  - **1 core:** 434 µs
  - **8 cores:** 103 µs
  - **Speedup:** 4.2x
- **Retained 16 KiB, chunked (`2 256 2048`):**
  - **1 core:** 1,000 µs
  - **8 cores:** 201 µs
  - **Speedup:** 5.0x
- **Retained 64 KiB (`2 64 8192`):**
  - **1 core:** 855 µs
  - **8 cores:** 166 µs
  - **Speedup:** 5.2x

</details>

### 3.1 Alien vs. Rattle (`anthropics/rattle`) Head-to-Head Scorecard

Full methodology, per-row hardware counters, and disassembly-grounded root causes: **[`bench/rattle/README.md`](../bench/rattle/README.md)** | **[`bench/rattle/results.json`](../bench/rattle/results.json)** (Alien `-O2` vs [`anthropics/rattle`](https://github.com/anthropics/rattle) `-O3 --whole-program --no-fallback` including proved AVX2/AVX-512 `verdict` builds on pinned AMD EPYC 9654 Genoa).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/rattle-awfy-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/rattle-awfy-light.svg"><img src="assets/bench/lang/rattle-awfy-light.svg" alt="Alien vs Rattle: AWFY 14/14 (1.772x Faster Geomean)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/rattle-toolchain-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/rattle-toolchain-light.svg"><img src="assets/bench/lang/rattle-toolchain-light.svg" alt="Alien vs Rattle: Toolchain, Binary Size, Self-Compile and Core Systems" width="390"></picture>
</p>

- **Current Canonical Tally (`63` canonical rows across 5 categories; sweep-or-ceiling policy; 44 live-remeasured rows refreshed on `8cc959a085b` against recorded Rattle reference medians on the same host/protocol plus live interleaved `zlib` controls, 19 unmeasured/missing-harness rows preserved untouched from the baseline capture):** **47 `#1 vs Rattle`**, **2 `Tie (hardware ceiling)`**, and **14 `Active WIP (optimization in progress)`** (`+8` live `#1` flips, `0` regressions vs Dec-23 `39 / 2 / 22`).
- **Category 1: AWFY 14/14 (`14/14 #1` 100% sweep, `0 Active WIP`, `1.772x` faster geomean vs Rattle best; `1.785x` `rattle_plain`, `1.931x` `rattle_rustdialect`, `1.821x` GCC, `2.003x` Clang, `2.273x` Rust):**
  - **Wins (`#1 vs Rattle`):** All 14 workloads (`Richards`, `DeltaBlue`, `NBody`, `Mandelbrot`, `Sieve`, `Queens`, `Permute`, `Towers`, `Bounce`, `List`, `Storage`, `CD`, `Havlak`, `Json`; anti-constant-folding control variant `PermuteNoFold` reuses the live `Permute` Alien measurement and is excluded from canonical 14/63 totals).
- **Category 2: Alien Mesh Ray Tracer (`3/3 = 100% #1 vs Rattle and C`, baseline capture):** `bvh_torus_1t`, `mesh_render_640x480_1t`, and `mesh_render_640x480_8t` (`7.18x` 8-core scaling).
- **Category 3: Core Systems & Stdlib Micros (`8 #1`, `0 Tie`, `3 Active WIP`, baseline capture):**
  - **Wins (`#1 vs Rattle`):** `fib42`, `int_loop`, `vec_i32`, `sort_i64`, `text_i64`, `sha256_2m`, `json_xlang`, `sexp_audit`.
  - **Trailing (`Active WIP (optimization in progress)`):** `vec_f64_scalar`, `vec_f64_simd`, `hashmap_u64` (held conservatively in WIP pending harness check-in).
- **Category 4: Rattle Flagship Examples (`15 #1`, `1 Tie`, `9 Active WIP`):**
  - `exprc` (**`2/2 #1`**, baseline capture), `rounding` (`Tie`, baseline capture), `ray_tracer` (**`4/4 #1` 100% sweep** over Rattle AVX2 and AVX-512 on `stairs`/`town` 1T and 8T), and `zlib` (**`9/18 #1`** vs Rattle / AVX-512 `asm fn`, **`13/18 #1`** vs pure Rattle `rattle_faster`, `18/18` faster than `c_libz` at `4.85x` geomean; Alien uses **2.9x-7.0x** lower peak RSS).
- **Category 5: Compiler, Binary Size, Startup & Self-Compile (`7 #1`, `1 Tie`, `2 Active WIP`; 8 rows live-remeasured, `compile_fib42` and `compile_json_xlang` preserved from the baseline capture):**
  - **Wins & Tie:** Stripped `empty`/`hello` binaries (**5.56x** / **6.91x** smaller: `9,752` / `9,816 B` vs `54,264` / `67,848 B`), cold release compile `hello` (**6.68x** 8T / **7.17x** 1T faster) & `fib42` (**4.39x** faster, baseline capture), Stage-3 self-compile fixed point (**17.361 s** wall under default parallel M4b at `460%` median CPU util vs Rattle 24-thread **48.0 s** = **2.76x** faster wall time; **82.127 s** 1-core pinned CPU time; **2.46x** smaller compiler binary), `startup_hello`, and `startup_empty` (`Tie`).
  - **Trailing (`Active WIP (optimization in progress)`):** `compile_json_xlang` (baseline capture) and `compile_awfy_all14`.

## 4. Concurrency Comparison (`--acr`, 6 Languages)

Head-to-head comparison of Alien's opt-in [`--acr`](acr.md) M:N green-actor runtime (`-O2`, 4 workers) against **Go**, **Erlang/BEAM**, **Node.js**, **C (`pthreads`/`epoll`)**, and **Rust (`std`)**, using standard libraries only with zero external packages and bit-for-bit verified checksums.

All six arms and the shared HTTP client inherit the same 16-CPU affinity mask. See the [Concurrency Guide](concurrency-guide.md), [ACR Runtime Reference](acr.md), [methodology](../bench/acr/conc_bench/README.md), and [raw JSON results](../bench/acr/conc_bench/results.json).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc/conc-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc/conc-1-light.svg"><img src="assets/bench/conc/conc-1-light.svg" alt="Actor Ping-Pong (ns/hop)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc-2-light.svg"><img src="assets/bench/conc-2-light.svg" alt="HTTP/1.1 Keep-Alive (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc/conc-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc/conc-3-light.svg"><img src="assets/bench/conc/conc-3-light.svg" alt="1,000-Actor Ring (ns/hop)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc/conc-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc/conc-4-light.svg"><img src="assets/bench/conc/conc-4-light.svg" alt="Actor Churn (us/actor)" width="390"></picture>
</p>

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
- **Ping-pong (W=4 workers, median of 7 runs, verified checksums):** Leads at **51.9 ns/hop** (**2.97x** Go, **3.44x** Node.js, **4.14x** Erlang, **129x-130x** C/Rust; **1.35 MB** VmHWM).
- **Ring & actor churn:** `ring` at **101.2 ns/hop** (**1.73x** Go, **3.41x** Node.js, **3.29x** Erlang); `churn` at **0.42 us/actor** (**7.19x** Erlang, **46.6x-53.9x** C/Rust).
- **HTTP/1.1 keep-alive:** Delivers **608.5k req/s** (**2.94x** Go `net/http`, **2.77x** Erlang, **6.29x** Node.js) with actor-per-connection isolation.
- **Fanout scale-up:** Scales to **50,000** live actors on 4 workers at **0.69 KB/actor** (vs Go 2.82, Node.js 3.63, Erlang 3.96 KB/actor; C/Rust run 1,000 OS threads each, unranked at this scale).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

<details>
<summary>Full 6-language ACR concurrency table</summary>

<!-- BENCH:CONCURRENCY_TABLE:START -->
- **`pingpong` (`100k` rounds / `200k` hops):**
  - **Metric:** ns/hop (wall ms)
  - **Alien ACR:** **51.92** (10.38 ms)
  - **Go (`go1.27.4`):** 153.97 (30.79 ms)
  - **Erlang (`OTP-26`):** 214.72 (42.94 ms)
  - **Node.js (`v24.19.0`):** 178.74 (35.75 ms)
  - **C (`pthreads`/`epoll`):** 6,702.72 (1,340.54 ms)
  - **Rust (`std`):** 6,745.96 (1,349.19 ms)
- **`ring` (`N=1,000`, `M=100` / `100k` hops):**
  - **Metric:** ns/hop (wall ms)
  - **Alien ACR:** **101.21** (10.12 ms)
  - **Go (`go1.27.4`):** 175.17 (17.52 ms)
  - **Erlang (`OTP-26`):** 332.49 (33.25 ms)
  - **Node.js (`v24.19.0`):** 344.89 (34.49 ms)
  - **C (`pthreads`/`epoll`):** 11,520.51 (1,152.05 ms)
  - **Rust (`std`):** 11,541.65 (1,154.17 ms)
- **`fanout` (live barrier + sum `1..N`):**
  - **Metric:** wall ms / VmHWM (`KB/actor`)
  - **Alien ACR:** **32.51 ms / 34,528 KB** (0.69 KB/act, N=50k)
  - **Go (`go1.27.4`):** 97.23 ms / 140,856 KB (2.82 KB/act, N=50k)
  - **Erlang (`OTP-26`):** 239.21 ms / 198,084 KB (3.96 KB/act, N=50k)
  - **Node.js (`v24.19.0`):** 114.68 ms / 181,308 KB (3.63 KB/act, N=50k)
  - **C (`pthreads`/`epoll`):** 36.63 ms / 6,644 KB (6.64 KB/act, N=1k OS-limit)
  - **Rust (`std`):** 43.75 ms / 9,324 KB (9.32 KB/act, N=1k OS-limit)
- **`churn` (`N=10,000`, `batch=64`):**
  - **Metric:** us/actor (wall ms)
  - **Alien ACR:** **0.42** (4.25 ms)
  - **Go (`go1.27.4`):** 0.81 (8.12 ms)
  - **Erlang (`OTP-26`):** 3.06 (30.59 ms)
  - **Node.js (`v24.19.0`):** 0.65 (6.54 ms)
  - **C (`pthreads`/`epoll`):** 19.84 (198.45 ms)
  - **Rust (`std`):** 22.93 (229.30 ms)
- **`http_ka` (`64x200` = `12,800` reqs):**
  - **Metric:** req/s (`p50` / `p99` us, server VmHWM)
  - **Alien ACR:** **608,451.6** (91.3 / 255.8 us, 5,604 KB)
  - **Go (`go1.27.4`):** 206,951.1 (225.5 / 1,236.1 us, 13,808 KB)
  - **Erlang (`OTP-26`):** 219,650.3 (267.2 / 527.6 us, 69,496 KB)
  - **Node.js (`v24.19.0`):** 96,761.4 (418.4 / 2,459.0 us, 349,760 KB)
  - **C (`pthreads`/`epoll`):** 551,078.5 (83.5 / 323.2 us, 2,236 KB)
  - **Rust (`std`):** 306,697.2 (39.3 / 1,108.8 us, 3,476 KB)
- **`http_ka_varied` (`64x200` = `12,800` reqs, unique `X-Request-Id`):**
  - **Metric:** req/s (`p50` / `p99` us, server VmHWM)
  - **Alien ACR:** **589,777.6** (87.4 / 362.0 us, 5,532 KB)
  - **Go (`go1.27.4`):** 202,794.3 (240.5 / 1,212.2 us, 14,120 KB)
  - **Erlang (`OTP-26`):** 207,327.1 (279.7 / 500.5 us, 69,104 KB)
  - **Node.js (`v24.19.0`):** 102,945.9 (406.3 / 2,377.0 us, 349,816 KB)
  - **C (`pthreads`/`epoll`):** 502,941.1 (88.0 / 252.7 us, 2,232 KB)
  - **Rust (`std`):** 443,946.0 (46.7 / 1,439.1 us, 3,480 KB)

Verified bit-for-bit identical checksums across all 6 languages (`W=4` workers, median of 7 runs, stdlib-only with zero external packages, commit `d8b183b2`): `pingpong=100000`, `ring=100000`, `fanout=1250025000` (`N=50,000`) / `500500` (`N=1,000` OS-limit), `churn=150055000`, `http_ka=39129600`.
<!-- BENCH:CONCURRENCY_TABLE:END -->

</details>

The separate [protocol and scale scorecard](../bench/acr/proto_bench/README.md) records **155 checksum-verified samples** across ten workloads. The HTTP/3 showcase is Alien-only and has no rank.

- **HTTPS keep-alive:** **342,627.78 req/s** (**1.66x** Go), **13,328 KiB** peak RSS (**-17.6%** lower than Go `16,184 KiB`).
- **gRPC (TLS / h2c):** **166,707.14 calls/s** (**1.75x** Go) / **212,718.31 calls/s** (**2.40x** Go).
- **Resumed TLS 1.3 / Raft (#1 clean sweep):** **7,603.21 req/s** (**1.58x** Go `4,801.06`, **12,328** vs `14,764 KiB` RSS) and **135,967.91 commits/s** (**1.43x** Go `94,872.99`, **1.61x** Erlang `84,541.94`) at `5,280 KiB` RSS.
- **500,000 live actors:** **399.69 ms** total wall time (**2.00x** faster than Node.js, **2.18x** Go).
- **500,000 live actors, peak memory:** **0.57 KiB/actor** (**2.45x** less than Node.js, **5.04x** Go).

### 4.1 Native ARM64 & Multicore Scaling

Unless noted, each speedup compares eight workers with one worker of the same Alien program on the same host.
These runs include no C, Rust or Go baseline, so they support no ranking against other languages.

**At a Glance (one to eight workers):**

- AlienDB sharded scan on Linux ARM64: **7.08x** faster.
- AlienDB sharded scan on Apple ARM64: **7.02x** faster.
- AlienDB sharded scan on x86-64: **7.09x** faster.
- Parquet decode on Linux ARM64: **4.23x** faster.
- Parquet decode on Apple ARM64: **5.96x** faster.
- Parquet decode on x86-64: **5.83x** faster.
- On x86-64 (`4e42fa5734`), all 13 of 13 multicore workloads meet both T4 and T8 targets (zero Active WIP rows remaining); Apple ARM64 (`063d82678d`) now meets 10 of 13 targets with 3 Active WIP rows (`par_pmap_vec_large_ret` and `par_let_nested_4x2` promoted to target met, while `dw_q4` moved from 3.62x to 2.98x as its T1 sped up 2.44x), and Linux ARM64 remains on its earlier recorded revision (`3a78841300`) pending quiet native Linux ARM64 re-capture.

**Host profiles:**

- **x86-64** ([raw JSON](../bench/multicore/results.json)): AMD EPYC Genoa VM with 192 visible physical cores (`4e42fa5734`, CPUs `128-139`, 13/13 targets met).
- **Linux ARM64** ([raw JSON](../bench/multicore/results_linux_a64.json)): Arm Neoverse V2 (CPU part `0xd4f`) with 72 logical CPUs (`3a78841300`, 9/13 targets met; predates W3C-2/W3D-5).
- **Apple ARM64** ([raw JSON](../bench/multicore/results_a64.json)): virtualized Apple M4 Pro with 13 logical CPUs (`063d82678d`, 10/13 targets met, 3 Active WIP).

x86-64 met 13 of the 13 eight-worker targets; Apple ARM64 met 10 of 13 (`063d82678d`) and the earlier Linux ARM64 capture met 9 of 13 (`3a78841300`). Compare scaling ratios within a host, not milliseconds between hosts.
The x86-64 run times 42 batches per repetition and the ARM64 runs time seven. The source revisions also differ.

<details>
<summary>All 13 workloads: eight-worker speedup on each host</summary>

Active WIP marks a miss against the Linux scaling targets in [`floors.json`](../bench/multicore/floors.json).
For Apple ARM64 those targets are only a reference, because macOS may mix performance and efficiency cores.

- **Parallel fold, compute-bound (`par_pfold`):**
  - x86-64: **8.13x**
  - Linux ARM64: **7.69x**
  - Apple ARM64: **7.13x**
- **List map, compute-bound (`par_pmap_compute`):**
  - x86-64: **7.93x**
  - Linux ARM64: **6.74x**
  - Apple ARM64: **6.82x**
- **Vector map, compute-bound (`par_pmap_vec_compute`):**
  - x86-64: **7.91x**
  - Linux ARM64: **5.14x**
  - Apple ARM64: **6.92x**
- **Eight-way fork (`par_let_flat_8`):**
  - x86-64: **7.94x**
  - Linux ARM64: **5.14x**
  - Apple ARM64: **7.00x**
- **Actor request and reply (`acr_worker_throughput`):**
  - x86-64: **6.16x**
  - Linux ARM64: **7.67x**
  - Apple ARM64: **6.06x**
- **AlienDB 32-shard scan (`db_multi_shard`):**
  - x86-64: **7.09x**
  - Linux ARM64: **7.08x**
  - Apple ARM64: **7.02x**
- **Parquet Snappy decode (`parquet_par_read`):**
  - x86-64: **5.83x**
  - Linux ARM64: **4.23x**
  - Apple ARM64: **5.96x**
- **AlienDW filtered aggregate (`dw_q1`):**
  - x86-64: **5.92x**
  - Linux ARM64: **3.83x**
  - Apple ARM64: **2.41x** (Active WIP; T4 **3.51x**)
- **AlienDW 64-key group-by (`dw_q2`):**
  - x86-64: **7.10x**
  - Linux ARM64: **5.03x**
  - Apple ARM64: **4.09x**
- **AlienDW star join (`dw_q4`):**
  - x86-64: **4.31x**
  - Linux ARM64: **2.63x** (Active WIP)
  - Apple ARM64: **2.98x** (Active WIP; T1 2.44x faster than `3a78841300`)
- **AlienDW 50,000-key group-by with Top-20 (`dw_q3`):**
  - x86-64: **4.71x**
  - Linux ARM64: **2.03x** (Active WIP)
  - Apple ARM64: **1.45x** (Active WIP)
- **Nested four-by-two fork (`par_let_nested_4x2`):**
  - x86-64: **7.84x**
  - Linux ARM64: **4.00x** (Active WIP)
  - Apple ARM64: **7.03x**
- **512 KiB vector returns (`par_pmap_vec_large_ret`):**
  - x86-64: **3.94x**
  - Linux ARM64: **1.70x** (Active WIP)
  - Apple ARM64: **4.85x**

</details>

**Selected timings from the separate ARM64 application suite, one to eight workers** ([Linux JSON](../bench/aarch64/results_linux_a64.json), [Apple JSON](../bench/aarch64/results_a64.json)):

- **TPC-H-style Q1 over a Parquet file:**
  - Linux ARM64: **5.44x** (`63.437` to `11.654 ms`). The eight-worker p95 is `45.605 ms`.
  - Apple ARM64: **3.47x** (`31.575` to `9.101 ms`).
- **TPC-H-style Q6 over a Parquet file:**
  - Linux ARM64: **3.79x** (`6.426` to `1.696 ms`).
  - Apple ARM64: **3.46x** (`3.264` to `0.943 ms`).
- **AlienDB range reads over eight in-memory shards:**
  - Linux ARM64: **7.12x** (`2.583` to `0.363 ms`).
  - Apple ARM64: **4.51x** (`0.848` to `0.188 ms`).

**Where application scaling falls short (Active WIP):**

The application suite times different jobs from the multicore suite. Its eight-way fork is not the multicore suite's `par_let_flat_8`. The pruned Parquet cases gain little from adding workers beyond four.

- **Eight-way fork (`par_let_compute_8`):**
  - Linux ARM64: **1.96x**
  - Apple ARM64: **1.52x**
- **Four-way fork (`par_let_compute_4`):**
  - Linux ARM64: **1.92x**
  - Apple ARM64: **1.36x**
- **Pruned Parquet scan (`PQ2_PRUNED_5PCT`):**
  - Linux ARM64: **2.27x**
  - Apple ARM64: **1.92x**
- **Pruned Zstandard Parquet scan (`PQ5_ZSTD_PRUNED`):**
  - Linux ARM64: **1.58x**
  - Apple ARM64: **1.37x**
- **AlienDW Q1 (`dw_q1`):**
  - Linux ARM64: **4.09x**
  - Apple ARM64: **1.46x**

**ARM64 slowdowns at eight workers (Active WIP):**

- **Fan-out to 2,048 actors** ([Linux JSON](../bench/aarch64/results_linux_acr_a64.json), [Apple JSON](../bench/aarch64/results_acr_a64.json)):
  - Apple ARM64: **17.0x** slower (`1.159` to `19.732 ms`).
  - Linux ARM64: **1.68x** slower (`4.658` to `7.831 ms`).
- **AlienDW Top-20 group-by over a 131,072-key range:**
  - Apple ARM64: **2.88x** slower (`0.572` to `1.647 ms`).
  - Linux ARM64 gains only **1.33x** (`2.403` to `1.803 ms`).
- **AlienDW filtered aggregate (`dw_q1`), four to eight workers on Apple ARM64:**
  - [Multicore suite](../bench/multicore/results_a64.json), `dw_q1`: eight workers take **1.45x** as long as four (`34.74` to `50.54 ms`; T4 reaches **3.51x**, T8 **2.41x**). In the refreshed run, `dw_q3` is no longer a T4-to-T8 slowdown (`164.64` to `155.65 ms`, **1.06x** faster at eight workers), matching the [application suite](../bench/aarch64/results_a64.json) `dw_q3_50k` direction (`0.352` to `0.321 ms`).
- **Eight 400 KiB vector returns:**
  - Apple ARM64: **1.35x** slower (`0.300` to `0.406 ms`).
  - Linux ARM64: no gain (`0.371` to `0.372 ms`).
- **Eight 64 KiB vector returns:**
  - Apple ARM64: **3.37x** slower (`0.035` to `0.118 ms`).
  - Linux ARM64: **1.60x** slower (`0.027` to `0.043 ms`).
- **Eight 4 KiB vector returns:**
  - Apple ARM64: **15.7x** slower (`0.003` to `0.047 ms`). This clock ticks in microseconds, so the ratio is approximate.
  - Linux ARM64: **6.09x** slower (`0.003` to `0.018 ms`).

**How to read these results:**

- Every row checks that all worker counts return the same result. The ARM64 timings are native, not QEMU.
- The multicore suite uses medians of seven repetitions. The ARM64 application suite uses medians of 21 trials.
- x86-64 runs were confined to distinct physical cores. The ARM64 files record neither CPU placement nor active threads.
- Linux ARM64 was noisier (9 of its 39 medians exceed the fastest repetition by over 8%). On the refreshed Apple ARM64 capture (`063d82678d`), 3 of 39 medians exceed 8% (`dw_q2` T8 bimodal at `1.719`, `db_multi_shard` T4 at `1.105`, and `parquet_par_read` T8 at `1.095`), versus none on x86-64.
- The [x86-64 run](../bench/multicore/README.md#recorded-run) passed all 26 regression floors and all 13 T4/T8 scaling targets (25 of 26 floors now sit at full target, with `par_pmap_vec_large_ret` T8 ratcheted to 3.36x vs its 3.5x target).
  - `dw_q3` reached **2.97x** at four workers and **4.71x** at eight workers (clearing both its `2.20x` and `3.50x` targets), with T8 batch spread narrowed to `1.14x` (`iqr_ratio`; widest workload is `dw_q1` at `1.20x`).
  - The 512 KiB vector-return workload (`par_pmap_vec_large_ret`) runs with Wave W3C-2 zero-copy LOS slab adoption and reached **2.84x** at four workers and **3.94x** at eight workers, clearing its `3.50x` target.
- The Linux ARM64 multicore run and the separate ARM64 application suite predate the current [result handoff](internals.md#zero-copy-borrowed-fork-join-parallelism), so their vector-return rows need a rerun (Active WIP); Apple ARM64 multicore `par_pmap_vec_large_ret` (`063d82678d`) now runs with zero-copy handoff and reaches **4.85x** at eight workers.
- We omit the ARM64 application suite's `pfold` and Linux `db_pk` ratios. At **11x** to **27x** they far exceed the worker count, so they do not measure scaling alone.

**Methods:**

- [Multicore suite](../bench/multicore/README.md). The checked-in runner supports only Linux x86-64.
- [ARM64 application suite](../bench/aarch64/bench_mc_scaling.aln).
- [ARM64 actor fan-out](../bench/aarch64/bench_mc_acr.aln).

---

## 5. Alien-ML Benchmarks (vs. PyTorch & Quantized Inference)

Measured CPU training, fused kernel, and quantized LLM inference benchmarks for Alien-ML (`ml`) compared against PyTorch MKL and across `FP32`/`Q8_0`/`Q8_VNNI`/`Q4_G32` decode modes.

- **Memory metric note**: Alien-ML `peak_bytes` is the daemon tensor-pool peak, whereas PyTorch reports full-process RSS.
- **Docs & runners**: [Alien-ML User Guide](ml.md), [`bench/ml/results/cpu/results.json`](../bench/ml/results/cpu/results.json), [`bench/ml/run_bench.aln`](../bench/ml/run_bench.aln), and [`bench/ml/standalone/bench_infer.aln`](../bench/ml/standalone/bench_infer.aln).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-1-light.svg"><img src="assets/bench/ml/ml-1-light.svg" alt="Alien-ML vs PyTorch CPU: Core Ops and Training (ms)" width="390"></picture>
</p>

<!-- BENCH:ML_BENCH_SUMMARY:START -->
- **Graph compile (AMD EPYC-Genoa Processor, 8 threads, 0 leaked handles):** Compiles graph plans **1,715x-23,612x faster** than PyTorch `2.16.0+cpu` (**0.032-0.142 ms** vs 55.6-3,344 ms).
- **GEMM & fused blocks:** Runs `256x256` GEMM **2.52x faster** (**1,071 GF/s** vs 426 GF/s) and fused RMSNorm+GELU **2.11x faster** (**0.013 ms** vs 0.028 ms).
- **Training & KV decode:** Runs MiniGPT training step **2.73x faster** (**1.40 ms** vs 3.84 ms) and GPT-2 KV decode **2.35x faster** (**0.097 ms/tok** vs 0.227 ms/tok).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

- **Graph-compile endpoints (`bench/ml/results/cpu/results.json`):** median plan **0.032 ms** vs `55.6 ms` (**1,715x**), cold-first plan **0.087 ms** vs `834.8 ms` (**9,634x**), and fused block **0.142 ms** vs `3,344 ms` (**23,612x**).

<details>
<summary>Full Alien-ML CPU & quantized inference tables</summary>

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

### README Overview Charts: Sources and Method

The four `ml-overview` charts in the [README](../README.md#2-machine-learning-alien-ml) are computed from checked-in JSON by [`ml_overview_svg.aln`](../tools/scripts/bench_docs/ml_overview_svg.aln). No speedup is typed in by hand.

- **Method:**
  - Each bar is the geometric mean of rival time over Alien time, or of Alien rate over rival rate.
  - "Fastest rival" means the smallest lead over any rival or PyTorch mode measured on that workload.
  - The small range beside it is the lowest and highest cell. The number in parentheses is the cell count.
  - Bars share one linear scale per chart. Training cold start has its own scale.
  - Generation fails if a row does not have its expected number of cells, repeats one, or stores a class or total that disagrees with its cells.
  - Speedups that compare two medians must match those medians. Speedups measured over paired runs are used as stored, because they can differ from the ratio of the separate medians.
- **Which engine was measured:**
  - The A100, live-serving and multi-GPU inference and training rows, all AlienTrain-GPU rows, both diffusion rows and the A100 embedding row predate the Pure-Alien PTX port. Most of their GPU kernels were compiled from CUDA C++ with `nvcc`, and some were generated or handwritten PTX. New runs on the current kernels are pending.
  - The H100 inference and embedding rows, RecSys, vision-language and Whisper rows ran on Pure-Alien PTX kernels. Some of them also call NVIDIA cuBLASLt for matrix multiplies.
- **LLM inference:**
  - A100 vs [PyTorch](../bench/ml/results/results_a100_infer.json) in its fastest mode per cell, with synthetic weights. Both sides use the same CUDA-event timing and three processes.
  - A100 vs [JAX, ONNX Runtime, vLLM and `llama.cpp`](../bench/ml/results_a100_oss_frameworks.json), with synthetic weights.
    - These four rivals' timings were carried forward from an earlier capture on the same host, while Alien was timed again.
    - Alien is timed with CUDA events around repeated graph runs. vLLM and `llama.cpp` are timed by the wall clock with their engine overhead, which matters most in the smallest cells.
  - H100: [the fastest PyTorch mode per cell](../bench/ml/results/h100/results_h100_oss_frameworks.json), on a synthetic fixed-KV forward pass. The summary box also counts wins over native PyTorch CUDA Graphs. The pass reuses one layer's weights for every layer. A tie is within 2%, or a lead that not every paired run or PyTorch mode confirms. The current certified sweep scores 35W/9T/1L (one loss: Llama-3 8B BF16 s128 at 0.973x); earlier sweeps on other H100 GPUs scored 41W/4T/0L and 36W/8T/1L (one cell at 0.970x; [multi-sweep variance disclosure](designs/ml/alien-h100-oss-frameworks-wave-b-pure-aln.md#5-safety-verification-and-multi-sweep-variance-disclosure)).
  - 4xA100 live HTTP with real checkpoints: [70B](../bench/ml/results_msl_4gpu_live_serving_oss.json) and [235B MoE](../bench/ml/results_msl_4gpu_235b_live_serving_oss.json).
    - The A100s are connected by PCIe only, without NVLink. Cold start runs from launch to a healthy server, with warm compile caches for every engine.
    - All engines load the same 4-bit checkpoint. Alien keeps a BF16 copy of some weights for prefill.
    - The notes on p99 and p99.9 inter-token latency at 32 clients compare Alien with the fastest rival at that percentile, and name it.
  - CPU: [GGUF vs `llama.cpp`](../bench/ml/results/results_qdecode_llamacpp.json) with real weights.
- **Multi-GPU vs PyTorch,** in offline runs rather than live serving:
  - 2xH100: [70B TP2 and 8B FSDP2](../bench/ml/results_msl_2xh100_sm90a_oss.json). The isolated kernels in the same file ran on one H100 at matched precision.
  - 4xB300: [70B/405B TP4, DP4/CP4 training and the full suite](../bench/ml/results_msl_4xgb300_blackwell_oss.json).
    - The full suite has 14 four-GPU cells and 24 single-GPU cells. The single-GPU cells are 9 model runs and 15 isolated kernels.
    - DP4 training uses all 32 layers of the 8B model. CP4 uses 16 layers at 32K and 64K context, and 8 at 128K.
    - FP8 attention is left out because PyTorch has no FP8 timing for it. If PyTorch runs out of memory in a cell, the chart leaves that cell out and says how many there are.
  - 8xA100: [70B TP8](../bench/ml/results_8gpu_70b_oss.json), [FSDP8](../bench/ml/results_8gpu_train_oss.json) and [ring attention](../bench/ml/results_msl_8gpu_cp_ring_oss.json).
    - FSDP8 runs the full 1B and 3B models. Its 8B cells use 16 of 32 layers.
    - The ring runs use a 16-layer model of about 1B parameters.
    - The TP8 batch-32 cell compares Alien wall time with PyTorch GPU events.
    - In the ring runs both engines recompute activations to save memory. Alien keeps the attention outputs, so it is faster but uses more.
  - 4xA100: [70B TP4](../bench/ml/results/a100/results_4gpu_70b_oss.json) and [70B GRPO/DPO](../bench/ml/results_msl_4gpu_70b_grpo_oss.json).
  - Weights are synthetic, except that Alien's GRPO/DPO runs load a real Llama-3.3-70B base.
- **Training** ([A100 BF16](../bench/ml/train/results.json), [H100 BF16](../bench/ml/train/results_h100.json), [H100 FP8](../bench/ml/train/results_h100_fp8.json)):
  - All bars compare with chunked-loss `torch.compile`, which computes the same loss as Alien. Throughput uses the paired speedup.
  - The 8B GRPO workload is not matched in precision: Alien computes its output logits in FP32, while PyTorch computes them in BF16 and then widens them to FP32.
  - PyTorch's standard loss is often slightly faster but was run once. The first two notes under the bars use the faster loss per workload: the average for each suite, then the range over all 15 workloads. If a standard-loss run failed, the average uses the chunked loss for that workload. The range leaves it out and gives the number compared.
  - Models start from random weights.
  - Cold start runs from launch to the first step. The bars use an empty compile cache.
  - VRAM divides PyTorch's reserved memory by Alien's driver-level footprint. The notes repeat this for the standard loss and for PyTorch's allocated memory.
- **ML beyond LLMs,** against the fastest rival measured on each workload:
  - Diffusion: the stronger of PyTorch eager and the faster `torch.compile` mode, which is `torch.compile` in every workload so far. Results are on [A100](../bench/ml/diffusion/results.json) with real checkpoints, and on [H100](../bench/ml/diffusion/results_h100.json) with synthetic ones. One A100 workload is unresolved: its 95% interval includes parity.
  - Embeddings: `torch.compile` or vLLM on [A100](../bench/ml/embed/results.json) with real checkpoints, and `torch.compile` on [H100](../bench/ml/embed/results_h100.json).
    - The H100 runs time a synthetic stack of transformer blocks with the models' layer counts and input lengths, not the full embedding pipeline. The SigLIP2 case uses head size 64 instead of 72.
    - vLLM was not installed on the H100 host.
  - RecSys: [PyTorch CUDA Graphs](../bench/ml/results_a100_recsys_fullstack_v2.json), which beat eager mode in every cell.
  - Vision-language: the faster of PyTorch eager and `torch.compile` on [A100](../bench/ml/vlm/results.json) and [H100](../bench/ml/vlm/results_h100.json), in the matched [AlienVLM](ml/ml-vlm.md) runs with synthetic weights. Its real-checkpoint serving results stay unranked because each engine ran in its own setup.
  - Whisper-large-v3: `torch.compile` or CTranslate2 on [A100](../bench/ml/audio_gpu/certified_a100_sm80.json) and [H100](../bench/ml/audio_gpu/certified_h100_sm90a.json). These runs turn precomputed features into a fixed 64 tokens with seeded random weights. They are not a test on real speech.
  - GBDT is in a note, not a bar: [its tree kernels](../bench/ml/results/a100/results_a100_gbdt_oblivious.json) are a specialized case whose range would flatten the other bars.
- **Benchmark gaps:** chart labels flag measured gaps, not which results have an active owner.
  - H100 inference: the non-wins (nine ties and one loss, Llama-3 8B BF16 s128 at 0.973x, in the current certified sweep; earlier sweeps on other H100 GPUs scored 36W/8T/1L and 41W/4T/0L) against the fastest PyTorch mode, counted in the summary box.
  - H100 isolated kernels: the attention, matrix multiply and normalization cells below 1.0x.
  - B300 full suite: the cells below 1.0x, counted in the summary box.
  - Live serving: p99 inter-token latency at 32 clients against SGLang.
  - Ring attention: memory use against PyTorch.
  - Training: single-run unchunked standard-loss notes on A100 `W1_1B_none` (`0.991x`) and H100 BF16 `W1_1B_none` (`0.9994x`); paired chunked-loss throughput and allocated/reserved/standard-loss VRAM are all `15/15` wins across A100 BF16, H100 BF16, and H100 FP8.
  - A lead on average does not mean Alien leads in every cell.
- **Proof count:** the public GPU/ML, serving, FSM, training, VLM, diffusion and MoE theorems in the [verification inventory](verification-and-security.md#complete-lean-4-verification-inventory).

### 5.1 NVIDIA A100-80GB 60-Cell Llama-3 Inference Scorecard

Measured on `NVIDIA A100-SXM4-80GB` (`sm_80`, TF32 disabled, 3 independent processes per arm, median with `[min, max]` interval overlap / `<3%` tie rule; raw JSON: [`bench/ml/results/results_a100_infer.json`](../bench/ml/results/results_a100_infer.json)).

Baseline: PyTorch `2.8.0` `gpt-fast` (`torch.compile` + explicit CUDA Graphs + Triton `3.4.0` + FlashAttn-2 + matched cuBLAS `12.8.4` / `120804`), on the same NVIDIA A100-SXM4-80GB host (fresh 3-process Alien-ML runs reusing the PyTorch `2.8.0` / Triton `3.4.0` captures from the same host session under identical 5-replay prefill warmup).

- **Overall 60-cell scorecard:** **60 Alien wins / 0 ties / 0 PyTorch wins** (**1.05x-4.32x** faster across all 60 cells).
- **By phase:**
  - Decode: **36 wins / 0 ties / 0 losses**
  - Prefill: **24 wins / 0 ties / 0 losses**
- **By precision:**
  - `W8A16`: **15 wins / 0 ties / 0 losses** (**1.14x-2.23x**)
  - `W4A16`: **15 wins / 0 ties / 0 losses** (**1.28x-4.32x**)
  - `BF16`: **15 wins / 0 ties / 0 losses** (**1.07x-1.37x**)
  - Strict IEEE `FP32`: **15 wins / 0 ties / 0 losses** (**1.05x-2.10x**; opt-in `XFORM_STATIC_WEIGHTS` caches K-major FP32 linear weights when NN times faster, up to `2x` FP32 linear-weight VRAM)
- **Correctness & memory:** **7/7** numerical parity cases PASS (`f32`/`bf16`/`w8a16`/`w4a16` on `1B`, `f32`/`bf16` on `3B`, `bf16` on `8B`, all non-tie top-1 exact, all `22/22` Alien and `22/22` PyTorch logit tensors finite, `active_handles == 0` across all 3 runs).

<details>
<summary>Full 60-cell NVIDIA A100-80GB Llama-3 inference breakdown</summary>

- **Llama-3 1B `BF16`:**
  - **Prefill `S=128` (ms):** **2.68** vs 3.14 (**1.17x**)
  - **Prefill `S=512` (ms):** **5.98** vs 7.32 (**1.22x**)
  - **Decode `B=1` (ms/tok):** **1.95** vs 2.67 (**1.37x**)
  - **Decode `B=8` (ms/step):** **2.13** vs 2.79 (**1.31x**)
  - **Decode `B=32` (ms/step):** **2.43** vs 3.12 (**1.28x**)
- **Llama-3 1B `W8A16`:**
  - **Prefill `S=128` (ms):** **4.65** vs 8.65 (**1.86x**)
  - **Prefill `S=512` (ms):** **10.53** vs 14.16 (**1.34x**)
  - **Decode `B=1` (ms/tok):** **1.63** vs 2.25 (**1.38x**)
  - **Decode `B=8` (ms/step):** **1.82** vs 2.47 (**1.36x**)
  - **Decode `B=32` (ms/step):** **2.45** vs 3.26 (**1.33x**)
- **Llama-3 1B `W4A16`:**
  - **Prefill `S=128` (ms):** **4.73** vs 14.92 (**3.16x**)
  - **Prefill `S=512` (ms):** **14.77** vs 56.05 (**3.80x**)
  - **Decode `B=1` (ms/tok):** **1.25** vs 1.66 (**1.33x**)
  - **Decode `B=8` (ms/step):** **1.60** vs 2.49 (**1.56x**)
  - **Decode `B=32` (ms/step):** **2.52** vs 6.08 (**2.42x**)
- **Llama-3 1B `FP32`:**
  - **Prefill `S=128` (ms):** **16.06** vs 19.42 (**1.21x**)
  - **Prefill `S=512` (ms):** **59.07** vs 65.93 (**1.12x**)
  - **Decode `B=1` (ms/tok):** **3.40** vs 4.09 (**1.20x**)
  - **Decode `B=8` (ms/step):** **3.68** vs 7.75 (**2.10x**)
  - **Decode `B=32` (ms/step):** **6.15** vs 10.76 (**1.75x**)
- **Llama-3 3B `BF16`:**
  - **Prefill `S=128` (ms):** **6.39** vs 7.55 (**1.18x**)
  - **Prefill `S=512` (ms):** **14.49** vs 15.72 (**1.08x**)
  - **Decode `B=1` (ms/tok):** **4.73** vs 5.78 (**1.22x**)
  - **Decode `B=8` (ms/step):** **5.04** vs 6.27 (**1.25x**)
  - **Decode `B=32` (ms/step):** **5.75** vs 6.91 (**1.20x**)
- **Llama-3 3B `W8A16`:**
  - **Prefill `S=128` (ms):** **10.52** vs 20.29 (**1.93x**)
  - **Prefill `S=512` (ms):** **24.57** vs 30.35 (**1.24x**)
  - **Decode `B=1` (ms/tok):** **3.58** vs 4.55 (**1.27x**)
  - **Decode `B=8` (ms/step):** **4.00** vs 5.06 (**1.26x**)
  - **Decode `B=32` (ms/step):** **5.51** vs 6.95 (**1.26x**)
- **Llama-3 3B `W4A16`:**
  - **Prefill `S=128` (ms):** **10.94** vs 41.35 (**3.78x**)
  - **Prefill `S=512` (ms):** **37.85** vs 159.33 (**4.21x**)
  - **Decode `B=1` (ms/tok):** **2.58** vs 3.36 (**1.30x**)
  - **Decode `B=8` (ms/step):** **3.38** vs 5.77 (**1.71x**)
  - **Decode `B=32` (ms/step):** **5.68** vs 12.82 (**2.26x**)
- **Llama-3 3B `FP32`:**
  - **Prefill `S=128` (ms):** **43.01** vs 48.99 (**1.14x**)
  - **Prefill `S=512` (ms):** **167.75** vs 177.95 (**1.06x**)
  - **Decode `B=1` (ms/tok):** **8.54** vs 9.80 (**1.15x**)
  - **Decode `B=8` (ms/step):** **9.15** vs 16.62 (**1.82x**)
  - **Decode `B=32` (ms/step):** **15.33** vs 22.23 (**1.45x**)
- **Llama-3 8B `BF16`:**
  - **Prefill `S=128` (ms):** **13.57** vs 15.36 (**1.13x**)
  - **Prefill `S=512` (ms):** **32.48** vs 34.63 (**1.07x**)
  - **Decode `B=1` (ms/tok):** **9.92** vs 11.24 (**1.13x**)
  - **Decode `B=8` (ms/step):** **10.32** vs 11.39 (**1.10x**)
  - **Decode `B=32` (ms/step):** **11.79** vs 13.01 (**1.10x**)
- **Llama-3 8B `W8A16`:**
  - **Prefill `S=128` (ms):** **21.74** vs 48.48 (**2.23x**)
  - **Prefill `S=512` (ms):** **57.69** vs 69.38 (**1.20x**)
  - **Decode `B=1` (ms/tok):** **6.73** vs 9.20 (**1.37x**)
  - **Decode `B=8` (ms/step):** **7.83** vs 8.95 (**1.14x**)
  - **Decode `B=32` (ms/step):** **9.83** vs 11.36 (**1.16x**)
- **Llama-3 8B `W4A16`:**
  - **Prefill `S=128` (ms):** **24.20** vs 99.75 (**4.12x**)
  - **Prefill `S=512` (ms):** **90.52** vs 390.67 (**4.32x**)
  - **Decode `B=1` (ms/tok):** **4.75** vs 6.08 (**1.28x**)
  - **Decode `B=8` (ms/step):** **6.22** vs 12.04 (**1.94x**)
  - **Decode `B=32` (ms/step):** **10.36** vs 27.63 (**2.67x**)
- **Llama-3 8B `FP32`:**
  - **Prefill `S=128` (ms):** **105.71** vs 112.44 (**1.06x**)
  - **Prefill `S=512` (ms):** **405.11** vs 427.40 (**1.05x**)
  - **Decode `B=1` (ms/tok):** **18.82** vs 20.28 (**1.08x**)
  - **Decode `B=8` (ms/step):** **20.26** vs 34.39 (**1.70x**)
  - **Decode `B=32` (ms/step):** **33.38** vs 44.53 (**1.33x**)

</details>

- **Zero ties & clean separation:** All 60 inference cells separate cleanly outside the 3% tie band (minimum win **1.055x** on strict IEEE `8B FP32 S=512` at `91.3%` of A100's `19.5 TF/s` FP32 peak).
- **Single-GPU A100-80GB cross-framework OSS GPU scorecard** ([`bench/ml/results_a100_oss_frameworks.json`](../bench/ml/results_a100_oss_frameworks.json)):
  - **Per-cell speedup range:** **1.034x-5.586x** faster
  - **Cross-framework geomean range:** **1.17x-2.06x** faster
  - **Cells won:** **111/111**
  - **Ties:** `0`
  - **Framework wins:** `0`
  - **Capture setup:** Fresh 3-process Alien-ML A100 runs paired with carried-forward same-host framework baselines in `baseline_provenance`.
  - **Decode KV depth:** `ctx=512`
  - **Handle hygiene:** `active_handles == 0` after every Alien-ML run.
  - **Shared-weight PyTorch parity cases passed:** `7/7`
  - **Finite logit tensors verified:** `44/44`
  - **Narrowest JAX margins (same-window re-runs need a JAX-equipped A100 host):**
    - Narrowest 4 JAX margins: **1.034x-1.045x**
    - Minimum margin (`1B FP32 S=128` and `8B BF16 B=8`): **1.034x** faster
  - **JAX (`0.12.1`, XLA + cuDNN):**
    - Geomean speedup: **1.171x** faster
    - Cells won: **30/30**
    - Ties: `0`
    - Framework wins: `0`
    - `1B BF16 S=128` speedup: **1.073x** faster
    - `8B BF16 B=32` speedup: **1.051x** faster
    - Strict IEEE `3B FP32 S=512` speedup: **1.054x** faster
    - Strict IEEE `3B FP32 S=512` utilization: `92.6%` of A100 FP32 peak
    - Strict IEEE `8B FP32 S=512` speedup: **1.050x** faster
    - Strict IEEE `8B FP32 S=512` utilization: `93.1%` of A100 FP32 peak
  - **ONNX Runtime (`1.32.0`, CUDA EP + GQA + CUDA Graphs):**
    - Geomean speedup: **1.202x** faster
    - Cells won: **21/21**
    - Ties: `0`
    - Framework wins: `0`
  - **`llama.cpp` (`ggml-cuda`, FlashAttn, F16/BF16/Q8_0/Q4_0):**
    - Geomean speedup: **2.064x** faster
    - Peak per-cell speedup: **5.586x** faster
    - Cells won: **45/45**
    - Ties: `0`
    - Framework wins: `0`
  - **vLLM (`0.34.0`, V1 engine, CUDA Graphs, BF16):**
    - Geomean speedup: **1.548x** faster
    - Cells won: **15/15**
    - Ties: `0`
    - Framework wins: `0`
- **Single-GPU A100-80GB LLM pre-training** ([`bench/ml/results_archive/results_a100_train.json`](../bench/ml/results_archive/results_a100_train.json), `1.053x-1.262x` faster across all 8 cells, `8/8` parity-verified wins, `24/24` fresh-process reps PASS vs PyTorch `torch.compile max-autotune-no-cudagraphs` + CUDA Graph + fused AdamW):
  - **Baseline versions & attention:** `gpt-f32` runs alternating against same-host PyTorch `2.8.0+cu128` (`EFFICIENT_ATTENTION` SDPA); 7 BF16 cells are retained from PyTorch `2.15.0+cu132` (FlashAttention-2).
  - **`gpt-f32` speedup (strict IEEE FP32, `3/3` alternating reps PASS):** **1.0526x** (`1.053x` rounded) faster vs same-host PyTorch `2.8.0+cu128` (`1.0331x` vs retained PyTorch `2.15` `127.64 ms`).
  - **`gpt-f32` latency & MFU:** **123.55 ms** (`85.1%` MFU) vs `130.05 ms` (`80.8%` MFU).
  - **`gpt-f32` FP64 gold & 5-step parity:** step-1 grad rel-L2 `2.09e-6` vs FP64 gold (`1.33x` closer than PyTorch compiled `2.78e-6`), 5-step grad cosine `> 0.99999999`, gnorm self-consistency `<= 2.9e-7`.
  - **`gpt-bf16`:** **15.55 ms** (`42.3%` MFU) vs `16.94 ms` (**1.089x**).
  - **`350m-b4`:** **36.46 ms** (`38.2%` MFU) vs `41.75 ms` (**1.145x**).
  - **`350m-b8`:** **62.27 ms** (`44.7%` MFU) vs `68.34 ms` (**1.097x**).
  - **`1b-v32k` (ckpt):** **64.91 ms** (`32.0%` MFU) vs `81.18 ms` (**1.251x**).
  - **`1b-v128k` (ckpt):** **78.22 ms** (`31.5%` MFU) vs `97.70 ms` (**1.249x**).
  - **`8b-block`:** **44.83 ms** (`32.7%` MFU) vs `56.22 ms` (**1.254x**).
  - **`8b-4layer`:** **76.66 ms** (`36.1%` MFU) vs `96.74 ms` (**1.262x**).
  - **BF16 2-pillar 5-step parity (`21/21` reps PASS):**
    - Closed-loop 5-step relative loss diff `<= 0.085%`; step-1 FP64-gold error matches PyTorch within `2.0%` (`0.958x-1.020x` PyTorch error); closed-loop step-5 grads gated on `gpt-bf16`/`8b-block` (`1.50%-2.15%`).
    - Matched-state step-5 replay from PyTorch's step-4 state (with live unzeroed sparse-embed carry-over): relative loss diff `<= 7.1e-5`, grad cosine `0.99981-0.99999`, single-step update rel-L2 `0.84%-2.10%`.
    - Self-consistency across all 21 reps: grad-norm self-consistency `<= 2.2e-6`, exact FP64 AdamW self-consistency `<= 3.21e-8` params and `<= 6.22e-6` update.

### 5.2 192-vCPU AMD EPYC-Genoa Scale LLM Inference Scorecard

Measured on a shared 192-vCPU AMD EPYC-Genoa CPU host (PyTorch `2.16.0+cu132` CPU/oneDNN execution,
shared-host `uptime_snapshot` loadavg `55.8`; exact base `git_commit`, `git_dirty`, and environment
provenance recorded in [`bench/ml/results/results_scale.json`](../bench/ml/results/results_scale.json))
across Llama-3.2 `1B` and `3B` at `8` and `16` threads (prompt length `32`, `16` generated tokens, `5` reps,
full-vocab `128,256` `FP32` and `BF16` parity PASS across all 4 presets, `active_handles == 0`).

- **Matched-precision LLM scorecard (`FP32`, `BF16`, `Q8_VNNI` W8A8, same-precision continuous batching):** **120 / 120 clear wins (`>= 1.03x`, `100%` sweep), 0 noise-band results, and 0 losses** against PyTorch oneDNN and `torch.compile`:
  - **Single-request full-model (`56/56`, `100%`):** Alien sweeps `FP32` (`16/16`, **1.16x-2.27x** vs `fp32_onednn`, up to **7.98x** vs eager), `BF16` (`24/24`, **1.19x-2.52x** vs eager / oneDNN / `torch.compile`), and `Q8_VNNI` W8A8 (`16/16`, **1.52x-5.24x**, including **1.52x-2.23x** vs `int8_onednn_head`, closing the prior `1B 16T` TPOT gap via packed `M=1` 64-col 4x-unrolled VNNI + fused exact `f64` epilogue + dynamic work-stealing + 2 MiB `MADV_HUGEPAGE`).
  - **Same-precision continuous batching (`64/64`, `100%`):** Alien sweeps **32/32 (`100%`)** `B=1` cells and **32/32 (`100%`)** `B=4` cells (**1.09x-2.82x** across `FP32`, `BF16` vs oneDNN/`torch.compile`, and `INT8`, flipping `1B 8T B=1 INT8` decode from `32.90` vs `37.59 tok/s` [`0.88x`] to **87.0** vs `45.9 tok/s` [**1.89x**]).
- **Weight-only LLM scorecard (`Q4_G32` W4A8 packed prefill / W4A32 decode and `Q8_0` W8A32 vs PyTorch W8A8 `int8` / `int8_onednn_head`, reported separately):** **28 / 32 Alien wins (`87.5%`)**:
  - `Q4_G32` (W4A8 packed prefill for `M >= 4`, W4A32 canonical decode for `M = 1`) sweeps **16/16 (`100%`)** cells (**1.58x-6.25x**, flipping `1B 8T` TPOT from `22.60` vs `21.10 ms` [`0.93x`] to **11.86** vs `27.11 ms` [**2.29x**, `84.3 tok/s`] via scratch-reused activation pre-split, inner-group prefetch, dynamic work-stealing, and `MADV_HUGEPAGE`).
  - `Q8_0` (W8A32) wins **12/16** cells (sweeping **8/8** TPOT cells and **8/8** vs PyTorch stock `int8`,
    flipping `3B 8T` TPOT to **35.47** vs `44.84 ms` [**1.26x**] and `3B 8T` TTFT vs stock `int8` to
    **157.07** vs `181.99 ms` [**1.16x**]); the 4 remaining cells compare W8A32 `Q8_0` FP32-activation
    prefill against PyTorch `int8_onednn_head` (dynamic INT8 transformer linears + oneDNN FP32 head), listed
    below alongside Alien's matched W8A8 `Q8_VNNI` results which win all 4 cells by **1.65x-2.04x**.
- **Unified RecSys CPU suite (`8` threads, [`bench/ml/recsys/bench_recsys_cpu_suite.aln`](../bench/ml/recsys/bench_recsys_cpu_suite.aln), [`bench/ml/results/results_scale.json`](../bench/ml/results/results_scale.json)):** **39 / 39 live Alien wins (`100%` sweep)** (optional `ann`/`featprep` skipped without `faiss`/`mmh3`/`xxhash`):
  - `tbe_v2` (DLRM/TBE): **7/7** wins (**2.19x-16.34x** vs PyTorch).
  - `hstu_and_dlrm_dot`: **24/24** wins (**3.53x-93.43x** vs PyTorch).
  - `flash_hstu_ranker`: **4/4** wins (**2.15x-8.91x** vs PyTorch).
  - `bf16_gemm` (in-process `libalien_ml_rt.so` AVX-512 BF16 FFI, `15` interleaved reps): **4/4** wins (**1.04x-1.21x**, up to **2,607 GFLOP/s** on 8 threads):
    - `256x1024x512`: **0.11 ms** (`2,485 GFLOP/s`) vs `0.13 ms` (**1.21x**; standalone repro `[1.49x, 1.17x, 1.21x]`).
    - `256x2048x1024`: **0.45 ms** (`2,400 GFLOP/s`) vs `0.52 ms` (**1.16x**; standalone repro `[1.07x, 1.06x, 1.09x]`).
    - `1024x1024x1024`: **0.91 ms** (`2,370 GFLOP/s`) vs `1.01 ms` (**1.11x**; standalone repro `[1.01x, 1.03x, 0.97x]`).
    - `2048x2048x2048`: **6.59 ms** (`2,607 GFLOP/s`) vs `6.84 ms` (**1.04x**; standalone repro `[1.09x, 1.06x, 1.03x]`).
- **GGUF `Q8_0`/`Q4_0` CPU Inference vs. `llama.cpp`** (`Llama-3.2-1B-Instruct`, `llama-quantize --pure`, 5 interleaved reps; exact per-rep fractional `loadavg`, `reproduce_command`, and provenance in [`bench/ml/results/results_qdecode_llamacpp.json`](../bench/ml/results/results_qdecode_llamacpp.json)):
  - `Q8_0` decode `1T`: **1.49x** (`27.3` vs `18.4 tok/s`).
  - `Q8_0` decode `8T`: **1.32x** (`121.6` vs `92.1 tok/s`).
  - `Q8_0` decode `16T`: **1.15x** (`165.3` vs `143.1 tok/s`).
  - `Q8_0` prefill `16T`: **3.05x** (`2,455.5` vs `805.9 tok/s`).
  - `Q8_0` prefill range (`1T-16T`): **3.05x-3.97x**.
  - `Q8_0` load `16T`: `153.6 ms`.
  - `Q8_0` load `8T`: `162.6 ms`.
  - `Q8_0` RSS `16T`: `1,321.0` vs `1,345.5 MiB` (`~same`).
  - `Q4_0` decode `1T`: **1.76x** (`46.3` vs `26.2 tok/s`).
  - `Q4_0` decode `8T`: **1.34x** (`203.9` vs `151.8 tok/s`).
  - `Q4_0` decode `16T`: **1.06x** (`208.8` vs `196.5 tok/s`).
  - `Q4_0` prefill `16T`: **1.86x** (`2,521.4` vs `1,354.3 tok/s`).
  - `Q4_0` prefill range (`1T-16T`): **1.86x-2.05x**.
  - `Q4_0` load `16T`: `99.6 ms`.
  - `Q4_0` load `8T`: `113.5 ms`.
  - `Q4_0` RSS `16T`: `732.5` vs `1,420.5 MiB` (`~half`).
- **Lossless CPU speculative decoding on synthetic Llama-3.2-shaped weights (`k=4`, `exact_parity=true`, cold KV reset, 5 steady-state warmups, median of 5 interleaved reps vs shared single-call persistent-pool FP32 ref `k_draft=0`)**:
  - `1B 16T ggml_q8_0 -> fp32`:
    - Speedup: **1.40x** (`329.2` vs `459.8 ms`).
    - Acceptance: `11/13` draft tokens.
  - `1B 8T ggml_q8_0 -> fp32`:
    - Speedup: **1.11x** (`345.2` vs `381.7 ms`).
    - Acceptance: `11/13` draft tokens.
  - `3B 16T ggml_q8_0 -> fp32`:
    - Speedup: **1.11x** (`822.9` vs `916.6 ms`).
    - Acceptance: `8/13` draft tokens.
  - `3B 8T ggml_q8_0 -> fp32` (Active WIP):
    - Speedup: `0.98x` (`1,318.2` vs `1,294.8 ms`).
    - Acceptance: `8/13` draft tokens.
  - `1B 16T q4_g32 -> fp32` (Active WIP):
    - Speedup: `1.00x` (`462.0` vs `459.8 ms`).
    - Acceptance: `1/6` draft tokens (rate-gated backoff on near-tied synthetic logits).
  - `1B 8T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.80x` (`474.8` vs `381.7 ms`).
    - Acceptance: `1/6` draft tokens (rate-gated backoff on near-tied synthetic logits).
  - `3B 16T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.76x` (`1,210.9` vs `916.6 ms`).
    - Acceptance: `0/5` draft tokens (rate-gated backoff on near-tied synthetic logits).
  - `3B 8T q4_g32 -> fp32` (Active WIP):
    - Speedup: `0.83x` (`1,551.3` vs `1,294.8 ms`).
    - Acceptance: `0/5` draft tokens (rate-gated backoff on near-tied synthetic logits).
- **Compact 2-layer speculative decode smoke ([`bench/ml/results/cpu/results.json`](../bench/ml/results/cpu/results.json), single timed trial)**:
  - `q4_g32 -> fp32`: **1.10x** (**0.53** vs `0.58 ms`, `exact_parity=true`).

<details>
<summary>Full 192-vCPU AMD EPYC-Genoa scale LLM inference breakdown</summary>

- **1B 8T:**
  - **`FP32` B=1 TTFT / TPOT:** **79.99** / **29.72 ms** vs 123.31 / 67.57 ms `fp32_onednn` (**1.54x** / **2.27x**)
  - **`BF16` B=1 TTFT:** **43.45 ms** vs 73.34 ms `bf16_onednn` (**1.69x**) / 62.15 ms `compile_bf16` (**1.43x**)
  - **`BF16` B=1 TPOT:** **14.34 ms** vs 26.61 ms `bf16_onednn` (**1.86x**) / 28.04 ms `compile_bf16` (**1.96x**)
  - **`Q8_VNNI` B=1 TTFT / TPOT:** **29.83** / **12.13 ms** vs 53.09 / 27.11 ms `int8_onednn_head` (**1.78x** / **2.23x**)
  - **`Q4_G32` B=1 TTFT / TPOT:** **27.87** / **11.86 ms** (`84.3 tok/s`, **1.90x** / **2.29x** vs `int8_onednn_head`)
  - **`B=1` Continuous Batch `INT8`:** **87.0 tok/s** vs 45.9 (**1.89x**)
  - **`B=4` Continuous Batch `BF16`:** **215.1 tok/s** vs 79.5 oneDNN (**2.71x**) / 79.8 compile (**2.69x**)
  - **`B=4` Continuous Batch `INT8`:** **248.6 tok/s** vs 125.8 (**1.98x**)
- **1B 16T:**
  - **`FP32` B=1 TTFT / TPOT:** **73.92** / **26.11 ms** vs 97.50 / 44.34 ms `fp32_onednn` (**1.32x** / **1.70x**)
  - **`BF16` B=1 TTFT:** **30.86 ms** vs 59.50 ms `compile_bf16` (**1.93x**) / 57.05 ms `bf16_onednn` (**1.85x**)
  - **`BF16` B=1 TPOT:** **11.74 ms** vs 29.62 ms `compile_bf16` (**2.52x**) / 28.71 ms `bf16_onednn` (**2.45x**)
  - **`Q8_VNNI` B=1 TTFT / TPOT:** **20.56** / **10.99 ms** vs 40.87 / 19.50 ms `int8_onednn_head` (**1.99x** / **1.77x**)
  - **`Q4_G32` B=1 TTFT / TPOT:** **20.07** / **9.22 ms** (`108.5 tok/s`, **2.04x** / **2.12x** vs `int8_onednn_head`)
  - **`B=1` Continuous Batch `INT8`:** **84.3 tok/s** vs 38.6 (**2.18x**)
  - **`B=4` Continuous Batch `BF16`:** **250.2 tok/s** vs 97.0 oneDNN (**2.58x**) / 109.7 compile (**2.28x**)
  - **`B=4` Continuous Batch `INT8`:** **303.9 tok/s** vs 160.2 (**1.90x**)
- **3B 8T:**
  - **`FP32` B=1 TTFT / TPOT:** **243.42** / **96.75 ms** vs 303.18 / 126.21 ms `fp32_onednn` (**1.25x** / **1.30x**)
  - **`BF16` B=1 TTFT:** **123.43 ms** vs 174.52 ms `compile_bf16` (**1.41x**) / 182.39 ms `bf16_onednn` (**1.48x**)
  - **`BF16` B=1 TPOT:** **46.70 ms** vs 65.49 ms `compile_bf16` (**1.40x**) / 69.45 ms `bf16_onednn` (**1.49x**)
  - **`Q8_VNNI` B=1 TTFT / TPOT:** **68.40** / **29.57 ms** vs 112.59 / 44.84 ms `int8_onednn_head` (**1.65x** / **1.52x**)
  - **`Q4_G32` B=1 TTFT / TPOT:** **71.38** / **27.65 ms** (`36.2 tok/s`, **1.58x** / **1.62x** vs `int8_onednn_head`)
  - **`B=1` Continuous Batch `INT8`:** **38.6 tok/s** vs 18.3 (**2.11x**)
  - **`B=4` Continuous Batch `BF16`:** **83.5 tok/s** vs 32.9 oneDNN (**2.54x**) / 29.7 compile (**2.82x**)
  - **`B=4` Continuous Batch `INT8`:** **123.5 tok/s** vs 64.9 (**1.90x**)
- **3B 16T:**
  - **`FP32` B=1 TTFT / TPOT:** **163.52** / **66.43 ms** vs 189.49 / 100.97 ms `fp32_onednn` (**1.16x** / **1.52x**)
  - **`BF16` B=1 TTFT:** **74.37 ms** vs 132.26 ms `compile_bf16` (**1.78x**) / 128.03 ms `bf16_onednn` (**1.72x**)
  - **`BF16` B=1 TPOT:** **30.00 ms** vs 55.45 ms `bf16` eager (**1.85x**) / 54.47 ms `bf16_onednn` (**1.82x**) / 71.62 ms `compile_bf16` (**2.39x**)
  - **`Q8_VNNI` B=1 TTFT / TPOT:** **49.15** / **23.59 ms** vs 100.38 / 44.35 ms `int8_onednn_head` (**2.04x** / **1.88x**)
  - **`Q4_G32` B=1 TTFT / TPOT:** **45.26** / **18.37 ms** (`54.4 tok/s`, **2.22x** / **2.41x** vs `int8_onednn_head`)
  - **`B=1` Continuous Batch `INT8`:** **44.9 tok/s** vs 23.3 (**1.93x**)
  - **`B=4` Continuous Batch `BF16`:** **100.0 tok/s** vs 57.9 oneDNN (**1.73x**) / 55.0 compile (**1.82x**)
  - **`B=4` Continuous Batch `INT8`:** **150.4 tok/s** vs 70.4 (**2.14x**)

</details>

*Honest accounting of all trailing cells (0 matched-precision losses; 4 cross-precision `Q8_0` W8A32 TTFT cells vs PyTorch W8A8 `int8_onednn_head`, Active WIP):*

- **Matched-precision (`0` losses, `0` noise-band out of `120` cells; `100%` sweep):** all 56 single-request cells (`FP32`, `BF16`, `Q8_VNNI` W8A8) and all 64 continuous-batching cells (`B=1` and `B=4`) are `#1` Alien wins (`1.09x-7.98x`).
- **Weight-only (`4` cross-precision TTFT Active WIP cells out of `32`; `Q4_G32` sweeps `16/16`, `Q8_0` sweeps `8/8` TPOT and `8/8` vs stock `int8`):**
  - `Q8_0` (W8A32 FP32-activation `vfmadd231ps`, theoretical 16 FP32 MACs/inst) TTFT vs PyTorch `int8_onednn_head` (dynamic INT8 linears + oneDNN FP32 head, Active WIP): `1B 8T` `62.21` vs `53.09 ms` (`0.85x`), `1B 16T` `47.07` vs `40.87 ms` (`0.87x`), `3B 8T` `157.07` vs `112.59 ms` (`0.72x`), `3B 16T` `104.14` vs `100.38 ms` (`0.96x`).
  - **Precision context:** `Q8_0` preserves exact FP32 activations (`vfmadd231ps`, 16 FP32 MACs/inst) rather than quantizing prefill activations to INT8 (where AVX-512 VNNI `vpdpbusd` provides a theoretical 64 INT8 MACs/inst). When Alien runs the matched W8A8 precision (`Q8_VNNI`), Alien wins all 4 TTFT cells by **1.65x-2.04x** (`29.83`, `20.56`, `68.40`, `49.15 ms`).

#### 166-vCPU AMD EPYC-Genoa Portable CPU Audio, Vision & Attention Ops

Measured on a 166-vCPU AMD EPYC-Genoa host at matched 8 threads using the default portable `ML_RT_PACK_PTX=1` runtime with runtime CPUID AVX-512 compute dispatch and verified elementwise parity across all 23 cells (raw JSON: [`bench/ml/results/results_cpu_pr1_ops.json`](../bench/ml/results/results_cpu_pr1_ops.json)).

- Alien vs. PyTorch CPU (`2.16.0+cpu`, 8T): **1.04x to 12.97x faster** across all 23 cells (`t-istft`, `t-conv1d`, `t-conv2d`, `t-conv-transpose2d`, `t-sdpa`, `t-rope-interleaved`, `t-pad-1d`, `t-pad-2d`, and parallel-`pread` `.safetensors` load).
- Alien vs. SciPy `istft` (`1.18.1`, matched 8T via `scipy.fft.set_workers(8)`): **11.65x to 24.82x faster** across `n_fft = 512..4096`.
- Elementwise parity (`f64` iSTFT) relative L2 error: `<= 5.1e-16`.
- Elementwise parity (`f64` iSTFT) max absolute error: `<= 2.3e-15`.
- Elementwise parity (`f32` ML ops) relative L2 error: `<= 1.45e-6`.
- Elementwise parity (`f32` ML ops) max absolute error: `<= 1.2e-5`.
- Elementwise parity (pad, RoPE, and `.safetensors` snapshot load): `0.0` exact error.

### 5.3 Multi-GPU (4xA100-40GB PCIe) Collectives, TP2/TP4, DP4 FSDP & Zero-Copy DLPack Offload

Measured on `4x NVIDIA A100-SXM4-40GB` over PCIe Gen4 x16 (`PHB`, `BF16`, 3 runs, PyTorch `2.17.0a0` with CUDA Graphs + `symm_mem` `one_shot_all_reduce` + matched `NCCL_P2P_LEVEL`, `active_handles == 0`; raw JSON: [`bench/ml/results/results_a100_multigpu.json`](../bench/ml/results/results_a100_multigpu.json)).

- **Small-message `BF16` AllReduce (`<= 512 KB`):**
  - P2P IPC (`W=2`): **1.16x-1.36x** faster than PyTorch `symm_mem` (up to **3.71x** vs NCCL).
  - Host-SHM DDIO (`W=4`): **1.15x-3.19x** faster than `symm_mem` and **2.94x-8.59x** faster than NCCL.
- **Tensor Parallel & Overlapped `DP4` FSDP:**
  - Llama-3 8B `TP2`: **1.07x-1.21x** faster across all 5 cells.
  - Llama-3 8B `TP4`: **1.05x-3.70x** faster across all 5 cells.
  - 16L 1B `DP4` FSDP: **1,081.08** vs **1,086.01 ms** (**1.005x**, full-math parity).
- **Zero-Copy DLPack CPU Offload (`8` threads, 0 copies):**
  - Reward scoring: **1.66x** vs `qint8`, **8.23x** vs `fp32`.
  - Batched TBE prep: **1.18x** (`fp32`) / **1.07x** (`int8`).
  - ANN Top-K: **1.52x** Flat / **4.02x** HNSW.
  - Fused RMSNorm+SwiGLU: **2.16x** compile / **3.01x** eager.

<details>
<summary>Full 4xA100-40GB multi-GPU collectives, TP/FSDP & DLPack offload table</summary>

- **W=2 BF16 AllReduce (P2P IPC):**
  - **Configuration:** `4 KB` / `16 KB`
  - **Alien-ML:** **17.79** / **21.73 us**
  - **PyTorch (`2.17.0a0`):** 22.51 / 29.64 us (`symm_mem`)
  - **Speedup:** **1.27x** / **1.36x**
  - **Notes:** **3.71x** / **3.64x** vs PyTorch NCCL (`65.92` / `79.05 us`)
- **W=2 BF16 AllReduce (P2P IPC):**
  - **Configuration:** `64 KB` / `256 KB`
  - **Alien-ML:** **42.22** / **109.10 us**
  - **PyTorch (`2.17.0a0`):** 53.90 / 126.95 us (`symm_mem`)
  - **Speedup:** **1.28x** / **1.16x**
  - **Notes:** **2.33x** / **1.36x** vs PyTorch NCCL (`98.44` / `147.85 us`)
- **W=4 BF16 AllReduce (SHM DDIO):**
  - **Configuration:** `4 KB` / `16 KB`
  - **Alien-ML:** **37.68** / **47.81 us**
  - **PyTorch (`2.17.0a0`):** 43.45 / 152.67 us (`symm_mem`)
  - **Speedup:** **1.15x** / **3.19x**
  - **Notes:** **8.59x** / **7.17x** vs PyTorch NCCL (`323.80` / `342.58 us`)
- **W=4 BF16 AllReduce (SHM DDIO):**
  - **Configuration:** `64 KB` / `256 KB`
  - **Alien-ML:** **84.55** / **219.66 us**
  - **PyTorch (`2.17.0a0`):** 580.27 / 644.79 us (NCCL)
  - **Speedup:** **6.86x** / **2.94x**
  - **Notes:** Zero-copy Host-SHM DDIO `<= 512 KB`
- **Llama-3 8B `TP2` (`BF16`):**
  - **Configuration:** `B=1` / `B=8` / `B=32`
  - **Alien-ML:** **8.85** / **10.22** / **15.36 ms**
  - **PyTorch (`2.17.0a0`):** 9.72 / 12.32 / 17.94 ms
  - **Speedup:** **1.10x** / **1.21x** / **1.17x**
  - **Notes:** Prefill `S=128`/`S=512`: **1.14x** / **1.07x** (`30.24` / `104.01 ms`)
- **Llama-3 8B `TP4` (`BF16`):**
  - **Configuration:** `B=1` / `B=8` / `B=32`
  - **Alien-ML:** **7.11** / **10.01** / **19.01 ms**
  - **PyTorch (`2.17.0a0`):** 10.72 / 37.04 / 43.18 ms
  - **Speedup:** **1.51x** / **3.70x** / **2.27x**
  - **Notes:** Prefill `S=128`/`S=512`: **1.08x** / **1.05x** (`60.44` / `128.96 ms`)
- **Overlapped `DP4` FSDP (16L 1B):**
  - **Configuration:** `B=2/GPU`, `S=512` (4,096 tok)
  - **Alien-ML:** **1,081.08 ms** (3,788.8 tok/s)
  - **PyTorch (`2.17.0a0`):** 1,086.01 ms (3,771.6 tok/s)
  - **Speedup:** **1.005x**
  - **Notes:** Full-math fwd+bwd parity (`1.2e-6` layer-15 grad sumsq rel diff)
- **DLPack CPU: Reward Scoring:**
  - **Configuration:** `[32,2048] x [2048,2048]^T` (`q8_vnni`)
  - **Alien-ML:** **0.233 ms**
  - **PyTorch (`2.17.0a0`):** 0.386 ms (`qint8`) / 1.917 ms (`fp32`)
  - **Speedup:** **1.66x** / **8.23x**
  - **Notes:** 0 copies, pointer-verified, `8` threads
- **DLPack CPU: Batched TBE Prep:**
  - **Configuration:** `T=28, V=16384, D=64, B=256, L=20`
  - **Alien-ML:** **0.309 ms** (`fp32`) / **0.341 ms** (`int8`)
  - **PyTorch (`2.17.0a0`):** 0.364 ms (fused `embedding_bag`)
  - **Speedup:** **1.18x** / **1.07x**
  - **Notes:** `0.0` max abs diff (`fp32`), `0.0056` rel err (`int8`)
- **DLPack CPU: ANN Top-K:**
  - **Configuration:** `N=50000, D=128, Q=32, K=10`
  - **Alien-ML:** **1.778 ms** (Flat) / **0.672 ms** (HNSW)
  - **PyTorch (`2.17.0a0`):** 2.702 ms (PyTorch exact)
  - **Speedup:** **1.52x** / **4.02x**
  - **Notes:** `0.0` score diff (Flat), `0.9875` recall@10 (HNSW)
- **DLPack CPU: RMSNorm+SwiGLU:**
  - **Configuration:** `[256,2048]` fused `BATCH_INLINE`
  - **Alien-ML:** **0.215 ms**
  - **PyTorch (`2.17.0a0`):** 0.464 ms (`compile`) / 0.649 ms (eager)
  - **Speedup:** **2.16x** / **3.01x**
  - **Notes:** `2e-6` max abs diff, `0` leaked handles

</details>

*Honest note on large NCCL buffers (`> 512 KB`: `1 MB`, `16 MB`, `64 MB`):* both Alien and PyTorch dispatch to NCCL and track closely (`0.963x-1.064x`; Alien leads 5, ties 2, PyTorch leads 11 out of 18 cells).

- PyTorch holds a `<4%` edge on several large NCCL sizes (`11/18` cells; largest delta: `W=4` `1 MB` ReduceScatter at `606.93` vs `584.49 us`, `0.963x`, and `W=4` `1 MB`/`16 MB`/`64 MB` AllReduce at `0.978x-0.984x`).

**2xA100-SXM4-80GB PCIe Gen4 x16 (`PHB`) Full-Range Collectives + Fused `AllReduce+Residual+RMSNorm` (`22/22` `#1` wins vs PyTorch `2.8.0+cu128` / NCCL `2.27.3`, 3-pass quiet GPU median; raw JSON: [`bench/ml/results/results_a100_2x80g_multigpu_colls.json`](../bench/ml/results/results_a100_2x80g_multigpu_colls.json)):**
- **AllReduce (`4 KB..64 MB`, `8/8` wins, `1.061x-1.533x`):** vectorized `v4.u32` P2P IPC (`4 KB` `15.17` vs
  `18.33 us` [**1.208x**], `16 KB` `19.42` vs `25.54 us` [**1.315x**], `64 KB` `39.25` vs `52.38 us`
  [**1.334x**], `256 KB` `105.95` vs `116.17 us` [**1.097x**], `512 KB` `191.19` vs `202.90 us`
  [**1.061x**]) and full-duplex Host-SHM DMA `RtDmaCap` (`1 MB` `329.02` vs `372.14 us` [**1.131x**],
  `16 MB` `3,788.87` vs `5,349.40 us` [**1.412x**], `64 MB` `13,828.63` vs `21,201.36 us` [**1.533x**,
  `4.853 GB/s` busbw]).
- **AllGather & ReduceScatter (`64 KB..64 MB`, `10/10` wins, `1.078x-1.506x`):** adaptive-CTA `RtDmaCap` beats NCCL across both sub-1MB (`64 KB` AG `28.23` vs `32.07 us` [**1.136x**], `256 KB` AG `58.20` vs `71.27 us` [**1.225x**], `64 KB` RS `29.27` vs `32.37 us` [**1.106x**], `256 KB` RS `58.74` vs `69.14 us` [**1.177x**]) and `1 MB..64 MB` (`64 MB` AG `7,213.84` vs `10,858.19 us` [**1.505x**], `64 MB` RS `7,250.13` vs `10,919.86 us` [**1.506x**]).
- **CUDA-Graph Fused `AllReduce+Residual+RMSNorm` (`NCCL_ALLREDUCE_RMSNORM_CAPTURE`, `4/4` wins, `1.126x-1.808x`):** matched 10-distinct-buffer continuous GPU CUDA-event window against zero-copy out-of-place `libnccl_oop_2.27.3` + `add_` + `F.rms_norm` (`1x4096` `20.04` vs `32.34 us` [**1.614x**], `8x4096` `39.47` vs `71.36 us` [**1.808x**], `32x4096` `115.14` vs `137.32 us` [**1.193x**], `16x8192` `114.81` vs `129.23 us` [**1.126x**]).

**Single-GPU A100-SXM4-80GB BF16 / INT8 / FP8 PagedAttention Flash-Decode (`27/27` decisive wins vs PyTorch `2.8.0+cu128` SDPA `FLASH_ATTENTION` CUDA Graph; raw JSON: [`bench/ml/results/results_a100_kv_quant_decode.json`](../bench/ml/results/results_a100_kv_quant_decode.json)):**
- GQA `Hq=32, Hkv=8, D=128` across `9` shapes (`B=1 x Tkv in {2048, 8192, 16384, 32768}`, `B=4 x {2048, 8192, 16384}`, `B=8 x {2048, 8192}`; 3-pass median GPU CUDA-event timing inside 100x CUDA Graph, non-constant `FILL_RAND` KV pools, explicit output zeroing).
- **2-warp D-split `D=128` BF16:**
  - **Speedup vs PyTorch SDPA CUDA Graph:** **1.051x-1.808x** (`9/9` decisive wins).
  - **Peak bandwidth:** **1,591.2 GB/s** on `B4_T16384`.
  - **Registers (`sm_80/86/89`, `ptxas 12.8.93`):** `74` regs.
  - **Registers (`sm_90/100`, `ptxas 12.8.93`):** `78` regs.
  - **Shared memory:** `1.5 KB` SMEM.
  - **Occupancy:** `12 CTAs/SM`.
  - **Spills (`sm_80/86/89/90/100`):** `0` spills.
  - **`B1_T2048` speedup:** **1.808x** vs PyTorch CG (**11.88 us** vs `21.48 us`).
  - **`B1_T8192` speedup:** **1.540x** vs PyTorch CG (**23.87 us** vs `36.77 us`).
  - **`B1_T8192` bandwidth:** **1,405.7 GB/s**.
  - **`B1_T32768` speedup:** **1.131x** vs PyTorch CG (**92.58 us** vs `104.70 us`).
  - **`B1_T32768` bandwidth:** **1,449.8 GB/s**.
  - **`B4_T8192` speedup:** **1.051x** vs PyTorch CG (**91.01 us** vs `95.67 us`).
  - **`B4_T8192` bandwidth:** **1,474.8 GB/s**.
  - **`B4_T16384` speedup:** **1.058x** vs PyTorch CG (**168.70 us** vs `178.48 us`).
  - **`B4_T16384` bandwidth:** **1,591.2 GB/s**.
  - **`B8_T2048` speedup:** **1.065x** vs PyTorch CG (**51.70 us** vs `55.08 us`).
  - **`B8_T2048` bandwidth:** **1,298.0 GB/s**.
  - **`B8_T8192` speedup:** **1.053x** vs PyTorch CG (**168.76 us** vs `177.73 us`).
  - **`B8_T8192` bandwidth:** **1,590.6 GB/s**.
- **2-warp D-split `D=128` INT8:**
  - **Speedup vs dense BF16 PyTorch CG:** **1.58x-2.07x** (`9/9` wins).
  - **Peak bandwidth:** **1,341.6 GB/s** on `B4_T16384`.
  - **Registers (`sm_80`, `ptxas 12.8.93`, `f16` scales):** `62` regs.
  - **Registers (`sm_80`, `ptxas 12.8.93`, `f32` scales):** `61` regs.
  - **Registers (5-arch range, `ptxas 12.8.93`):** `58-64` regs across `sm_80/86/89/90/100`.
  - **Shared memory:** `3.5 KB` SMEM.
  - **Occupancy:** `16 CTAs/SM`.
  - **Spills (`sm_80/86/89/90/100`):** `0` spills.
  - **Accuracy:** `cos >= 0.99999` vs full BF16 reference.
  - **Quantized parity:** within `max(1.01 ULP, 1e-4)` vs BF16-rounded quantize/dequantize reference.
  - **`B1_T2048` speedup:** **2.07x** vs PyTorch CG (**10.36 us** vs `21.48 us`).
  - **`B1_T32768` speedup:** **1.84x** vs PyTorch CG (**56.98 us** vs `104.70 us`).
  - **`B1_T32768` bandwidth:** **1,196.2 GB/s**.
  - **`B4_T16384` speedup:** **1.76x** vs PyTorch CG (**101.61 us** vs `178.48 us`).
  - **`B4_T16384` bandwidth:** **1,341.6 GB/s**.
  - **`B8_T2048` speedup:** **1.74x** vs PyTorch CG (**31.72 us** vs `55.08 us`).
  - **`B8_T2048` bandwidth:** **1,074.4 GB/s**.
  - **`B8_T8192` speedup:** **1.74x** vs PyTorch CG (**101.89 us** vs `177.73 us`).
  - **`B8_T8192` bandwidth:** **1,337.9 GB/s**.
- **2-warp D-split `D=128` FP8-E4M3FN:**
  - **Speedup vs dense BF16 PyTorch CG:** **1.50x-2.02x** (`9/9` wins).
  - **Peak bandwidth:** **1,326.3 GB/s** on `B4_T16384`.
  - **Registers (`sm_80`, `ptxas 12.8.93`):** `58` regs.
  - **Registers (5-arch range, `ptxas 12.8.93`):** `56-61` regs across `sm_80/86/89/90/100`.
  - **Shared memory:** `3.5 KB` SMEM.
  - **Occupancy:** `16 CTAs/SM`.
  - **Spills (`sm_80/86/89/90/100`):** `0` spills.
  - **Accuracy:** `cos >= 0.99964` vs full BF16 reference.
  - **Quantized parity:** within `max(1.01 ULP, 1e-4)` vs BF16-rounded quantize/dequantize reference.
  - **`B1_T2048` speedup:** **2.02x** vs PyTorch CG (**10.66 us** vs `21.48 us`).
  - **`B1_T32768` speedup:** **1.83x** vs PyTorch CG (**57.18 us** vs `104.70 us`).
  - **`B1_T32768` bandwidth:** **1,192.0 GB/s**.
  - **`B4_T16384` speedup:** **1.74x** vs PyTorch CG (**102.78 us** vs `178.48 us`).
  - **`B4_T16384` bandwidth:** **1,326.3 GB/s**.
  - **`B8_T2048` speedup:** **1.72x** vs PyTorch CG (**31.95 us** vs `55.08 us`).
  - **`B8_T2048` bandwidth:** **1,066.6 GB/s**.
  - **`B8_T8192` speedup:** **1.72x** vs PyTorch CG (**103.28 us** vs `177.73 us`).
  - **`B8_T8192` bandwidth:** **1,319.9 GB/s**.

### 5.4 NVIDIA A100 RecSys & 16-Bit Sequence-Op Benchmarks

Dual-scope A100 RecSys benchmark (TF32 disabled for strict IEEE `FP32`, in-process direct C FFI over `libalien_ml_rt.so`, zero socket IPC, symmetric `250 ms` boost-clock ramp):
- **33 fused model & 16-bit sequence-op cells (`NVIDIA A100-SXM4-80GB` vs PyTorch `2.8.0+cu128`):** 3-run median of `15` batched windows (`K=10` full models, `K=50` static CUDA-Graph sequence ops, `5` warmups).
  - Best-of-6 valid PyTorch modes (`eager`, manual `CUDAGraph`, `compile(default)`, `compile(max-autotune-no-cudagraphs)`, `compile(reduce-overhead)`, and `compile(max-autotune-no-cudagraphs)+cudagraph`).
  - Compile modes hitting Dynamo recompile limits are rejected; multi-pass PyTorch selection takes the per-mode median across passes and then the minimum across valid modes.
  - Sparse MoE evaluates routed sorted dispatch, fixed-capacity `[E, 1280, D]` batched-matmul dispatch (`1.25x` capacity, `0` drops, all 6 modes), and dense-masked static dispatch, taking the fastest valid arm.
  - Live relative L2 parity: `3.29e-8` to `6.27e-7` forward/single-grad `FP32`, `1.26e-7` to `5.54e-3` `BF16`/`F16`, and full 5-gradient MMoE train (`1.57e-3` `FP32`, `1.32e-2` `F16`, `3.69e-2` `BF16`).
  - Live PyTorch parity for `seq_ln_dwdb_{bf16,f16}` checks `dw`; full `dw` and `db` FP64 parity is verified in [`m13_cr13_seq_peak_test.aln`](../tests/ml/recsys_perf/sequence/m13_cr13_seq_peak_test.aln).
- **10 interleaved `PLAN_RUN` cells (`NVIDIA A100-PG509-200` `39 GiB` measured / `40 GiB` nominal vs PyTorch `2.17.0a0`, retained verbatim):** `5` alternating passes of `50` exact per-call synchronized runs (DLRM sparse-Adagrad train is eager-only due to `nonzero()`).
  - Verified by max relative error `|a-b|/(1+|b|)`: `7.35e-8` to `7.90e-7` on live `A100-80GB` recapture (`10/10` PASS; historical `A100-40GB` retained max was `6.83e-7`).

Overall across `43` cells (`3.0%` tie rule; faster in raw latency on all `43/43` cells, **43/43 live GPU parity PASS**):
- **Headline:** up to **13.37x** faster (**39 Alien wins, 4 timing ties, 0 PyTorch wins**).
  - **23/23** fused model wins, **10/10** interleaved `PLAN_RUN` wins, and **6/10** sequence-op wins.
- **Artifacts:** [`bench/ml/results/results_a100_recsys.json`](../bench/ml/results/results_a100_recsys.json), merged via [`merge_a100_recsys.aln`](../bench/ml/standalone/merge_a100_recsys.aln), charts via [`gen-recsys-svgs.aln`](../tools/scripts/gen-recsys-svgs.aln).
- **Attribution (isolated same-host 3-pass hermetic A/B vs base):**
  - `ALLOC ZERO_ONCE` plan scratch (zero per-replay memset inside CUDA Graphs) reduces `CR16_PLAN colsum` from `38.98 us` to **37.56 us** (`3.64%` lower latency, `1.04x` faster), matching PyTorch's single-op median (`37.78 us`, within the `3.0%` tie band under different protocols: `K=32` best-of-10 plan vs single-op median).
  - Direct sequence kernels and fused model ops are unchanged from base (`seq_ln_fwd_f16` `1.028x` fluctuates across the `3.0%` tie boundary between captures).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-1-light.svg" alt="A100: RecSys Infer (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-2-light.svg" alt="A100: RecSys Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-3-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-3-light.svg" alt="A100-80GB: 16-Bit Seq Ops (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-4-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-4-light.svg" alt="A100-40GB: Interleaved PLAN_RUN" width="390"></picture>
</p>

- **Interleaved `PLAN_RUN` DLRM & HSTU (`10/10` wins, retained `A100-40GB` / PyTorch `2.17.0a0`, [`bench_gpu_recsys_inproc.aln`](../bench/ml/standalone/bench_gpu_recsys_inproc.aln)):**
  - **DLRM `B=32` (`26` tables x `20k` x `64`):** **58.14 us** (`FP32`, **1.21x** vs `70.41 us`), **59.62 us** (`INT8`, **1.21x** vs `72.03 us`), **263.04 us** (sparse-Adagrad train, **13.37x** vs `3,515.87 us` eager).
  - **DLRM `B=256`:** **82.63 us** (`FP32`, **1.26x** vs `104.50 us`), **82.20 us** (`INT8`, **1.40x** vs `115.11 us`), **383.14 us** (sparse-Adagrad train, **9.11x** vs `3,488.71 us` eager).
  - **Jagged HSTU (`Dm=128`, `H=2`, `Dh=64`):** **75.11 us** (`B=16 S=32` infer, **1.42x** vs `106.85 us`) / **224.55 us** (train, **1.58x** vs `353.96 us`); **313.84 us** (`B=64 S=128` infer, **1.40x** vs `439.03 us`) / **958.40 us** (train, **1.27x** vs `1,219.07 us`).
- **23 Fused RecSys Model Cells (`23/23` wins on `A100-80GB` vs Best-of-6 PyTorch `2.8.0+cu128`, [`bench_a100_recsys_inproc.aln`](../bench/ml/a100/bench_a100_recsys_inproc.aln)):**
  - **DLRM Fused (`6/6` wins, `B=4096`, `26` tables, `D=64`):**
    - `BF16` infer: **168.04 us** (**2.60x**).
    - `BF16` train: **318.23 us** (**2.97x**).
    - `F16` infer: **162.33 us** (**2.66x**).
    - `F16` train: **314.41 us** (**1.35x**).
    - `FP32` infer: **473.01 us** (**1.71x**).
    - `FP32` train: **1,161.16 us** (**1.23x**).
  - **DCN-V2 Fused (`6/6` wins, `B=4096`, `D=512`, `L=4`):**
    - `BF16` infer: **78.72 us** (**1.12x**).
    - `BF16` train: **233.26 us** (**1.25x**).
    - `F16` infer: **79.62 us** (**1.16x**).
    - `F16` train: **236.67 us** (**1.27x**).
    - `FP32` infer: **565.23 us** (**1.08x**).
    - `FP32` train: **1,707.24 us** (**1.13x**).
  - **MMoE Packed Fused (`6/6` wins, `B=4096`, `D_in=1024`, `E=8`, `T=4`):**
    - `BF16` infer: **239.44 us** (**1.07x**).
    - `BF16` train: **769.34 us** (**1.13x**).
    - `F16` infer: **243.35 us** (**1.08x**).
    - `F16` train: **763.41 us** (**1.09x**).
    - `FP32` infer: **2,260.79 us** (**1.05x**).
    - `FP32` train: **6,960.74 us** (**1.04x**).
  - **Jagged HSTU Stack (`2/2` wins, `B=64`, `S=128`, `L=4`, `Dm=256`):**
    - `BF16`: **310.88 us** (**1.24x** vs `385.76 us`).
    - Strict `FP32`: **1,852.28 us** (**1.04x** vs `1,932.02 us`).
  - **Sparse MoE v2 (`3/3` wins, `T=4096`, `E=8`, `K=2`, `SwiGLU` infer):**
    - `BF16`: **198.89 us** (**1.35x** vs `268.99 us`).
    - `F16`: **202.89 us** (**1.35x** vs `274.52 us`).
    - Strict `FP32`: **1,551.78 us** (**1.23x** vs `1,912.21 us`).
- **16-Bit Sequence Ops (`[65536, 384]`, `BF16` & `F16`, `6` Alien wins, `4` timing ties, `0` PyTorch wins):**
  - **Wins (`6/10`):**
    - `seq_ln_dwdb_bf16`: **70.54 us** (**1.47x** vs `103.45 us`; live PyTorch parity checks `dw`, full `dw`+`db` FP64 parity in `m13_cr13_seq_peak_test.aln`).
    - `seq_ln_dwdb_f16`: **70.52 us** (**1.50x** vs `105.51 us`).
    - `seq_colsum_bf16` (direct kernel): **36.57 us** (**1.03x** vs `37.78 us`).
    - `CR16_PLAN colsum` (`ml-plan-compile!` with `ALLOC ZERO_ONCE`): **37.56 us** (`3.64%` lower latency vs `38.98 us` with per-replay `FILL`).
    - `seq_colsum_f16`: **36.62 us** (**1.07x** vs `39.23 us`).
    - `seq_ln_fwd_bf16`: **64.71 us** (**1.03x** vs `66.73 us`).
    - `seq_bar_silu_bf16`: **93.10 us** (**1.03x** vs `96.23 us`).
  - **Bare incompressible-random zero-math PTX HBM2e floors (`dev50` / `host1x50`):**
    - `1R` (`50.33 MB`): `32.27 us` (`1,559.6 GB/s`) / `33.12 us` (`1,519.5 GB/s`).
    - `1R+1W` (`100.66 MB`): `63.30 us` (`1,590.1 GB/s`) / `64.23 us` (`1,567.2 GB/s`).
    - `2R+1W` (`150.99 MB`): `91.96 us` (`1,642.0 GB/s`) / `92.86 us` (`1,626.0 GB/s`).
    - `3R+1W` (`201.33 MB`): `120.33 us` (`1,673.1 GB/s`) / `121.30 us` (`1,659.7 GB/s`).
  - **Timing ties (`4/10`, `1.01x-1.03x`) & standalone floor headroom:**
    - `seq_ln_fwd_f16` (**64.74 us** vs `66.56 us`, `1.03x` tie): `+0.79%` above bare `host1x50` 1R+1W floor (standalone `ln_w32`: `+0.68%` `dev50` / `+0.58%` `host1x50`).
    - `seq_bar_silu_f16` (**93.09 us** vs `93.89 us`, `1.01x` tie): `+0.25%` above bare `host1x50` 2R+1W floor (standalone `bar_silu`: `+0.11%` `dev50` / `+0.08%` `host1x50`).
    - `seq_ams_silu_bf16` (**121.82 us** vs `124.05 us`, `1.02x` tie): `+0.43%` above bare `host1x50` 3R+1W floor (standalone `ams_silu`: `+0.36%` `dev50` / `+0.32%` `host1x50`).
    - `seq_ams_silu_f16` (**121.75 us** vs `124.81 us`, `1.03x` tie): `+0.37%` above bare `host1x50` 3R+1W floor.
    - `seq_ln_fwd_bf16` win vs bare 1R+1W floor: `+0.75%` above bare `host1x50`.
    - `seq_colsum_bf16` win vs bare 1R floor: `+10.42%` above bare `host1x50` (standalone `pk_cs_1k`: `+11.62%` `dev50` / `+10.93%` `host1x50`, partial writes + fence + atomic ticket + Stage-2 fold).
    - `seq_colsum_f16` win vs bare 1R floor: `+10.57%` above bare `host1x50`.
- **Correctness (`43/43` live GPU parity PASS vs PyTorch on identical seeded inputs):**
  - Interleaved `PLAN_RUN`: `7.35e-8`-`7.90e-7` live `A100-80GB` recapture max rel (`6.83e-7` historical `A100-40GB` / `39 GiB` measured).
  - Fused & sequence ops: `3.29e-8`-`6.27e-7` `FP32`, `1.26e-7`-`5.54e-3` `BF16`/`F16`, and `1.57e-3` `FP32` / `1.32e-2` `F16` / `3.69e-2` `BF16` across all 5 MMoE train grads.

### 5.5 Multi-GPU 70B Live Serving, RL, Speculative Decoding, Sparse MoE (EP=4/EP=8) & Multimodal Scorecards

- **2x NVIDIA H100 80GB HBM3 NV18 (`sm_90a`, Hopper 3-WG Persistent FA3, 70B TP2 & 8B FSDP2 vs PyTorch `2.11.0+cu128` + Triton `3.6.0` + NCCL `2.28.9`; [`results_msl_2xh100_sm90a_oss.json`](../bench/ml/results_msl_2xh100_sm90a_oss.json)):**
  - Persistent Hopper FA3 (`D=128`, `H=32 / H_kv=8`, shared random weights): peaks at **665.4 TFLOPS** `BF16` (**1.06x** full / **1.07x** causal at `S=16384`; **1.03x / 1.01x** at `S=8192`) and **750.5 TFLOPS** `FP8` (**1.19x** full / **1.26x** causal at `S=16384`; **1.20x-1.21x** at `S=8192`). PyTorch SDPA leads `S=2048` (`0.96x-0.97x` BF16, `0.90x-0.95x` FP8).
  - Dense GEMM, Grouped GEMM & fused ops (`sm_90a`): Persistent Grouped GEMM hits `600.2-823.2 TF` BF16 (`0.90x-0.97x`) and `1,169.2-1,381.0 TF` FP8 (`0.95x-1.01x`, leading `G1` FP8); cuBLASLt dense GEMM ranges `0.95x-1.00x` `BF16` and `0.98x-1.07x` `FP8` (peaking **1,330.5 TF**, **1.07x** at `8192^3`, PyTorch leads `8192^3` BF16 `0.95x`); decode GEMV hits **3.03 TB/s** (**1.04x**) and SwiGLU ties (`1.00x`), while PyTorch leads `residual_rmsnorm` (`0.94x`).
  - 70B TP2 NV18 decode (`BF16 cos 0.99994`, **0** PyTorch wins across all 6 configs): `BF16` **26.11 ms** `B=1` (`38.30 tok/s`, **1.25x**), **28.70 ms** `B=8` (`278.8 tok/s`, **1.15x**), and **29.43 ms** `B=32` (`1,087.3 tok/s`, **1.18x**); `FP8` **16.24 ms** `B=1` (`61.57 tok/s`, **1.29x**), **17.35 ms** `B=8` (`461.0 tok/s`, **1.23x**), and **19.03 ms** `B=32` (`1,681.8 tok/s`, **1.21x**); `W4A16` **12.92 ms** `B=1` (`77.43 tok/s`) / **16.84 ms** `B=8` (`475.1 tok/s`).
  - 70B TP2 NV18 prefill (`cos 0.99936-0.99995`, **0** PyTorch wins): `BF16` **69.47 ms** `S=512` (**1.04x**) and **255.49 ms** `S=2048` (**1.02x**, `565.9 TF/gpu`); `FP8` **43.83 ms** `S=512` (**1.07x**, `824.7 TF/gpu`) and **156.31 ms** `S=2048` (**1.03x**, **925.0 TF/gpu**).
  - 8B `32L` FSDP2 NV18 training (`fwd cos 0.99996`, `grad cos 0.99998`, **0** PyTorch wins across all 4 cells): `BF16` **226.1 ms** `S=2048` (**1.21x**, `379.4 TF/gpu`) and **406.2 ms** `S=4096` (**1.04x**, `422.3 TF/gpu`); `FP8` **216.7 ms** `S=2048` (**1.22x**, `395.9 TF/gpu`) and **384.4 ms** `S=4096` (**1.04x**, **446.2 TF/gpu**).
- **Single-GPU `NVIDIA H100` (`sm_90a`, `132` SMs) Pure-Alien `.aln->PTX` microkernels ([`ext/ml/hopper/`](../ext/ml/hopper/)) & `A100` MIG `1g.5gb` (`sm_80`, `14` SMs) regressions (PyTorch `2.17.0a0` + CUDA `13.3.0`, A-B-B-A 6-sample medians; [`results_hopper_soc_dual_arch_oss.json`](../bench/ml/results_hopper_soc_dual_arch_oss.json)):**
  - Hardware & baselines: H100 (`2.447 TB/s` HBM peak, `2.115 TB/s` `torch.Tensor.copy_` `128 MiB`) and A100 MIG `1g.5gb` (`0.194 TB/s` peak, `0.174 TB/s` `Tensor.copy_`), both forcing the selected `flash_attention` PyTorch SDPA backend during graph capture (`bench_hopper_soc_dual_arch_oss.py`).
  - `residual_rmsnorm` BF16 (`rel_l2 <= 0.002809`): H100 (`alien_hopper_res_rmsnorm_bf16`) separated wins `8192^2` (`1.005x`, `2.160 TB/s`, `88.3%` peak, `1.021x` `Tensor.copy_`), `8192x4096` (**1.045x**) & `8192x5120` (**1.119x**). A100 `rt_xf_fast` separated wins `1.009x`, **1.181x**, **1.317x**.
  - Persistent Grouped GEMM BF16 (`alien_hopper_ggemm_bf16_c1`, `rel_l2 <= 0.000167`): overlapping median leads vs `torch._grouped_mm` (`G8` **1.044x** `5.7%`, `G4` **1.026x** `3.2%`, `G1` **1.055x** `15.6%`); vs `torch.matmul` loop `G8` `1.003x` (`725.1 TF`), `G4` Active WIP (`0.996x`), `G1` Active WIP (`0.986x`).
  - Persistent Grouped GEMM FP8 `E4M3` (`alien_hopper_ggemm_fp8_c1`, `rel_l2 = 0.0`, vs `torch._scaled_mm` loop): overlapping median leads on `G8` (**1.086x**, `1,335.7 TF`, `13.4%` spread) & `G4` (**1.037x**, `1,324.1 TF`, `9.2%`), Active WIP on `G1` (`0.964x`, `1,324.5 TF`, `11.3%`).
  - Dense BF16 GEMM (cuBLAS/cuBLASLt, `rel_l2 = 0.0`): H100 overlapping leads `4096^3` (**1.029x**, `691.7 TF`) & `8192^3` (**1.099x**, `730.8 TF`), Active WIP `28672` (`0.996x`). A100 separated wins `4096^3` (**1.152x**), `8192^3` (**1.122x**) & `28672` (`1.002x`).
  - Dense FP8 GEMM (`sm_90a`, matched `fast_accum`, `rel_l2 = 0.0`): `fast_accum=1` (`alien_hopper_ggemm_fp8_c1`) parity `8192^3` (`1.012x`, `1,272.9 TF`) & `28672` (`1.013x`, `1,295.9 TF`), Active WIP `4096^3` (`0.975x`); `fast_accum=0` parity `4096^3` (`1.002x`) & `28672` (`1.006x`), Active WIP `8192^3` (`0.987x`).
  - Persistent FA3 (`D=128`, `H=32 / H_kv=8`, `S=2048` vs prior Alien `sm_90a` PTX via `ALIEN_ML_DISABLE_HSOC_FA3=1`): Pure-Alien `alien_hopper_fa3_*` separated win **1.253x** FP8 causal (`14.1%`), overlapping median gains **1.050x** FP8 full (`15.3%`), **1.106x** BF16 causal (`9.7%`) & `1.015x` BF16 full (`10.1%`).
  - Attention vs forced `flash_attention` BF16 SDPA (`rel_l2 <= 0.003169` BF16, `<= 0.039614` FP8): H100 separated wins `1.932x-2.221x` BF16 (`548.7-676.4 TF`, `<= 26.3%`) & `1.899x-2.287x` FP8 (`549.8-725.9 TF`, `<= 13.2%`) across `S=2048` (Pure-Alien) & `S=8192/16384` (`jag_attn_fwd`); A100 Active WIP (`0.579x`/`0.632x`).
  - Verification: `0` PTX register spills across all 6 Pure-Alien `sm_90a` entries, `0` `compute-sanitizer` errors (`memcheck`/`racecheck`/`initcheck`/`synccheck` on H100 Pure-Alien RMSNorm+GroupedGEMM overlap+4D-TMA FA3 and A100 RMSNorm), `18/18` (`14+4`) host mock suites, `0` steady-state CUDA allocs, `0` active handles.
- **4x NVIDIA B300 277 GiB HBM3e NVLink-5 + Grace aarch64 (`sm_103`, matched random inputs, PyTorch `2.9.0.dev20250828+cu130` (Inductor + CUDA Graphs + cuDNN `9.12`) + NCCL `2.27.7`; [`results_msl_4xgb300_blackwell_oss.json`](../bench/ml/results_msl_4xgb300_blackwell_oss.json)):**
  - Overall (**1.28x** / `1.2813x` raw and fast-NCCL-normalized geomean over **38** scored cells on a fast `21.5-24.1 us` NCCL host, `3` timed trials/cell, `0` leaked Alien handles):
    - **32/38** scored median wins (+ **1/1** unscored `1.170x` 2-CTA `FP8` FA4 win) and **30/38** separated wins: **15/15** serving (`1.28x-2.81x`), **4/4** NVLink-5 all-reduce (`1.05x-1.45x` vs `21.5-24.1 us` NCCL), **6/6** FP4 GEMMs/GEMV, `BF16 8192^3`, `BF16` FA4 `S=8192`, `3/4` training.
    - **4/4** default DP4/CP4 training median wins (`1.003x-1.81x`: `3/4` separated + `128K` overlapping `1,072.9` vs `1,076.0 ms`) AND **4/4** lower peak VRAM than PyTorch by default (`-59.34 / -0.61 / -3.31 / -1.70 GiB` with zero env vars).
    - **5/38** overlapping parity cells (`0.991x-1.021x`): `BF16` `8192x28672` (`1.021x`), `128K` CP4 train (`1.003x`), `FP8` `4096^3` (`0.994x`), `FP8` `8192x28672` (`0.993x`), and `BF16` FA4 `S=32768` (`0.991x`).
    - **0** step-time/throughput or default-VRAM Active WIP across all scored serving (`15/15`), collective (`4/4`), default training (`4/4`), and unscored FP8 attention (`1.170x`) cells.
    - Active WIP (microkernels): **3** separated PyTorch leads (`BF16` `4096^3` `0.998x` / `0.15 us`, `FP8` `8192^3` `0.989x` / `3.1 us`, `BF16` FA4 `S=2048` `0.996x` / `0.5 us`) plus `3` overlapping median deficits (`0.991x-0.994x`).
  - Method:
    - Bit-identical `FILL_RAND` inputs, symmetric `2.5 s` post-capture settle before roofline GEMMs, 4 ms adaptive wall-clock SHM spin (short-circuiting on expired deadlines), native aarch64 Alien-ML vs PyTorch `2.9.0.dev20250828+cu130` (Inductor + CUDA Graphs + `CUDNN_ATTENTION`) + NCCL `2.27.7`.
    - Native Blackwell 2-CTA `cta_group::2` FA4 BF16 (`512` Q-rows/cluster, `6K/4V` TMA) & native `E4M3 FP8` `tcgen05.mma.cta_group::2.kind::f8f6f4` fwd (`8K/8V` half-K/V TMA with `64B` V swizzle, `(s - m) * scale_log2`, `165,888 B` SMEM, `0 B` spill) + 3-WG zero-stall SS-dK `128x32` DB TMA-reduce bwd (`159`/`161` regs, `0 B` spill).
    - Zero-copy Ring-CP4 with compact zero-GEMM activation retention (aliasing lifetime-disjoint scratch), budgeted `a1` layer retention via unanimous `world-pg` `seq=4999` prefix-indicator consensus + pre-allocated `seq=4998` commit votes, fail-closed quiescence + LIFO teardown, and `ALIEN_ML_CP_AC=0/1` overrides.
    - NVSwitch-5 direct PTX `multimem` (`1/4/16/32` CTAs x `1024` threads, bounded `32`-replay chunked graph pipelining with host progress watchdog, `512 KiB` threshold), and 2-layer shared-weight CP4 parity (step-0 loss `7.0258` vs `7.0257`, step-1 loss `7.0397` vs `7.0397`, step-1 grad-norm `2.5164` vs `2.5165`, `loaded_master_params=true`).
  - Roofline GEMM (`4096^3` to `8192x28672x8192`, cuBLASLt up to 64-candidate autotuning, low-TDP top-8 screen for `> 5e11` FLOPs, symmetric `2.5 s` settle):
    - `BF16` (`0.998x-1.021x`): `4096^3` `1,805 TF` (`0.998x` separated, `+0.15 us`, Active WIP), `8192^3` **1,956 TF** (`1.017x` separated win), `8192x28672` **1,853 TF** (`1.021x` parity).
    - `FP8` (`0.989x-0.994x`): `4096^3` `3,357 TF` (`0.994x` parity, Active WIP), `8192^3` `3,769 TF` (`0.989x` separated, Active WIP), `8192x28672` `3,668 TF` (`0.993x` parity, Active WIP).
    - `NVFP4` **3/3** separated wins (**1.004x-1.066x**): `4096^3` **5,122 TF** (`1.066x`), `8192^3` **7,406 TF** (`1.004x`), `8192x28672` peak **7,960 TF** (`1.023x`).
    - `MXFP4` (UE8M0 re-encoded to NVFP4) **2/2** separated wins (**1.009x-1.024x**): `8192^3` **7,274 TF** (`1.009x`), `8192x28672` peak **7,731 TF** (`1.024x`).
  - M=1 NVFP4 GEMV (`28672x8192`, tcgen05 padded to `M=16`): **0.0328 ms** (`4.03 TB/s`, **1.29x** vs PyTorch `_scaled_mm`).
  - Native `tcgen05.mma.cta_group::2` FlashAttention-4 (`D=128`, `32/8` GQA, causal, zero-dependency PTX 9.0):
    - BF16: `S=2048` (`1,073` vs `1,077 TF`, `0.996x` separated, Active WIP), `S=8192` (**1,551** vs `1,542 TF`, **1.006x** separated win), `S=32768` (`1,658` vs `1,672 TF`, `0.991x` overlapping parity, Active WIP).
    - Native `E4M3 FP8` 2-CTA CG2 (`S=8192`, unscored because PyTorch runs BF16 `CUDNN_ATTENTION`): **1,854 TF** (`0.5931` vs `0.6941 ms`, **1.170x** separated win, `+372 TF` over 1-CTA FP8).
  - 70B single GPU (full `80L`, `BF16`, `132 GiB` weights): decode `B=1/8/32` **23.27** / **23.12** / **25.91 ms** (**1.33x** / **1.41x** / **1.53x**), prefill `S=512` **49.32 ms** (**1.31x**).
  - 70B single-GPU NVFP4 (`40 GiB` peak, fused RMSNorm/SwiGLU-to-FP4): decode `B=1` **11.64 ms** (**1.69x**) and prefill `S=512` **19.92 ms** (**2.81x**, **25,704 tok/s**).
  - 405B single GPU (full `126L` NVFP4, `226 GiB` peak on one `277 GiB` GPU): decode `B=1` **43.40 ms** (**1.28x**), decode `B=8` **44.26 ms** (**1.34x**, GQA-16 TC split-K), prefill `S=512` **86.90 ms** (**2.14x**, **5,892 tok/s**).
  - TP4 over NVLink-5 (`multimem` + GQA-16 TC split-K): 70B `BF16` decode `B=1/8` **9.20** / **9.52 ms** (**1.95x** / **2.02x**), `B=32` **10.03 ms** (**2.04x**, **3,191 tok/s**), prefill `S=512` **22.87 ms** (**1.47x**); 405B `BF16` decode `B=1/8` **38.07** / **40.01 ms** (**1.37x** / **1.37x**).
  - All-reduce (`16-512 KiB`, NVSwitch-5 `multimem` + bounded `32`-replay pipelining, **4/4** separated wins): **0.0148 ms** (`1.45x`) at `16 KiB`, **0.0168 ms** (`1.35x`) at `64 KiB`, **0.0208 ms** (`1.14x`) at `256 KiB`, and **0.0229 ms** (`1.05x`) at `512 KiB` vs fast `21.5-24.1 us` NCCL `2.27.7`.
  - Training (8B Llama, fp32 master weights, BF16 compute, global-norm clip, decoupled AdamW; **4/4** default step-time median wins (`3/4` separated + `128K` overlapping) AND **4/4** lower peak VRAM than PyTorch by default):
    - DP4 `S=2048`: **151.1 ms** vs `274.2 ms` (**1.81x**, **54,210 tok/s**, peak **116.0** vs `175.4 GiB`, **-59.34 GiB** VRAM).
    - Ring-CP4 `32K` (`16L`): **299.9** vs `369.3 ms` (**1.23x**, **109,256 tok/s**, peak **69.3** vs `69.9 GiB`, **-0.61 GiB** VRAM).
    - Ring-CP4 `64K` (`16L`): **717.6** vs `780.9 ms` (**1.09x**, **91,326 tok/s**, peak **85.5** vs `88.8 GiB`, **-3.31 GiB** VRAM).
    - Ring-CP4 `128K` (`8L`): **1,072.9** vs `1,076.0 ms` (**1.003x** overlapping `[1075.0, 1072.9, 1061.3]` vs `[1078.5, 1076.0, 1065.4]`, **122,161 tok/s**, peak **64.9** vs `66.6 GiB`, **-1.70 GiB** VRAM).
    - Explicit `ALIEN_ML_CP_AC=1` selective checkpointing cuts VRAM further (`110.8/62.3/68.0/47.4 GiB`) at `166.1 ms` DP4 (`1.65x`), `318.5 ms` `32K` (`1.16x`), `761.0 ms` `64K` (`1.03x`), and `1,118.0 ms` `128K` (`0.962x`).
    - Standalone FA4 diagnostic wins (same-run diagnostic vs cuDNN `9.12`, outside committed 39-cell JSON): `S=4096/8192/16384` causal bwd (`873` vs `867 TF` `1.007x`, `1,150` vs `1,116 TF` `1.031x` at `B=2`, `1,142` vs `1,086 TF` `1.051x` at `B=1`, `1,258` vs `1,216 TF` `1.034x`) and `S=2048/4096/8192 c=1` fwd (`1.09x-1.46x`).
    - Chunk-weighted CP4 ZigZag bwd estimates (same-run diagnostic vs cuDNN `9.12`, outside committed JSON, Active WIP; CP4 training beats PyTorch): `64K` `16L` `243.99` vs `236.64 ms` (`+7.36 ms`), `128K` `8L` `475.19` vs `455.42 ms` (`+19.77 ms`).
    - Standalone FA4 diagnostic deficits (same-run log-only diagnostic outside committed 39-cell JSON, Active WIP): `B=4 S=2048 c=1` bwd (`0.943x`), `S=8192 c=0` fwd/bwd (`0.998x`/`0.955x`), `S=16384 c=1` fwd (`0.959x`), `S=16384 c=0` fwd/bwd (`0.928x`/`0.945x`), and `S=32768 c=1` fwd (`0.954x`).
  - PyTorch DP4 step breakdown (untimed probe outside committed 39-cell JSON, GPU ms): forward **32.0 ms**, backward + DDP AR **112.8 ms**, clip **19.4 ms**, AdamW **109.7 ms** (`foreach` chosen over fused: `3.85` vs `11.77 ms` on `0.252B` fp32 params; timed loops have no per-step host sync or extra loss collective).
  - Verification (3 evidence tiers; all 5 GPU/ML source SHA-256s match verbatim across Tier 2 live GPU runs):
    - Tier 1 (4xB300 benchmark JSON, `AC=1`, 2L CP4 parity): captured before the final comment, `qk_scale >= 1e-37f`, and SHM post-reply `clock_gettime` patches (not re-timed on 4xB300); the JSON M15 verifier `script_sha256` was updated post-capture when adding the `1e-40` G2c check (run live in Tier 2).
    - Tier 2 (live GPU verification, matching all 5 GPU/ML source SHA-256s, predating the host SHM deadline patch): 4xB300 (`14/14` `ptxas 13.0` 0-spill, Checks A-H incl. `1e-40`/`1e8` G2c, `DET_PARITY`, 4/4 `compute-sanitizer 13.0`) + 2xA100-80GB (0-skip Check H, `initcheck`, CP2/OOM-guard, M11 PP2, verbatim `nvcc 13.0` PTX).
    - Tier 3 (local host): Stage-2==Stage-3 fixed point, x64 & QEMU AArch64 SHM deadline regression, `gcc`/`clang -Werror`, packed `check-ml-rt-size`, and size-ratchet lint.
    - Live `sm_103` Checks A-F (`4/4` source SHA-256 matched, `active_handles=0`): NVFP4/MXFP4/GEMV/FP8, `vt_scratch` UAF, peaked GQA-16 `B=1..8`/`Hkv=1..8`, `0xFF` FP4 fusions, wide RMSNorm `D=65536`, capture-abort, and 4-GPU NVSwitch-5 `multimem` (`bf16 sum/max + f32 sum`, varied/multi-op CG, `<=64 KiB` fallback).
    - Live `sm_103` Check G (FA4 Fwd): BF16 & native `E4M3 FP8` `Br=128`/`Br=256`/2-CTA `CG2` (`B=1/2`, `Sq=521`, `Sk=528/640`, `qk_scale=1e8` equal-logits=`127`, forced `CG2=1` `256x256`, `+inf`/masked+unmasked NaN V, `CG2=0`, `fa4_fwd_fp8_cg2_launches`).
    - Live `sm_103` Check G (FA4 Bwd): 3-WG SS-dK (`S=137/256/521`, `521x640` BHSD/BSHD `accum`, `256x640` rect+causal-reject, full-tile `P=0 * dP=+inf`, `FA4_BWD=0`, `+inf` V, L-F1 NaN, CG A/B vs `FA4=0`).
    - Live Check H (`cp_train_8gpu`, 4xB300 & 2xA100-80GB strict `alien-run`): `H-neg1` missing `world-pg`, `H-neg2` tail `ERR_OOM` rollback, `H-neg-ring` mid-ring `ERR_OOM` rollback, `H-neg3` `DP=2` overlap consensus, `H-neg4` asymmetric tail OOM peer unwind + retry; live 2xA100 also verifies CP2/OOM-guard & M11 PP2.
    - Mock-driver rollback suite ([`tests/ml/llm/multi_gpu/m15_cp_rollback_test.aln`](../tests/ml/llm/multi_gpu/m15_cp_rollback_test.aln), host & 2xA100): `24/24` partial-ring, `21/21` quiescence/single-SYNC/LIFO, `4/4` `TP=2` free, partial `0 < k-a1 < L` rollback + `world=2` consensus, pending-collective, `G3`/`G4` last-slot, `pad-free`, `double-free`, `dl-fail`, `tail+pad`.
    - Determinism & PTX: 3-process + `0->1` flip SHA-256 parity (`BF16`/`FP8`/`NVFP4` GEMM, `FA4` BF16/FP8 Fwd & Bwd; `cg2`/`fp8_cg2`/`bwd` deltas `0`, `flash_det_bwd_launches >= 1`); `ptxas 13.0` confirms `0 B` stack/spill on `sm_100a` & `sm_103a` across all `14` kernels (`3` `multimem`, `8` FA4 1-CTA, `3` FA4 CG2).
    - Sanitizers: single-GPU `compute-sanitizer 13.0` (`memcheck`/`initcheck`/`synccheck`/`racecheck`) reports `0` errors/hazards across Checks A-E + G (including BF16 & FP8 CG2; skipping multi-GPU Checks F/H, which pass unsanitized on 4 GPUs); `H-neg1`/`H-neg2`/`H-neg-ring` + retry pass `initcheck` (`0` errors) on A100 `sm_80`.
- **4xA100-SXM4-80GB (PCIe-only) Live Concurrent OpenAI HTTP/SSE Serving (`Llama-3.3-70B-Instruct` AutoAWQ W4A16 g128 vs vLLM `0.34.0` & SGLang `1.0.0`; [`results_msl_4gpu_live_serving_oss.json`](../bench/ml/results_msl_4gpu_live_serving_oss.json), `#1` on `37/38` metrics):**
  - Cold start & memory (warm JIT/compile caches across all engines): **20.57 s** cold start (**4.52x** faster than vLLM `92.88 s`, **6.03x** faster than SGLang `124.02 s`) at **49.29 GiB/GPU** peak footprint vs vLLM `71.38 GiB` (`gpu-memory-utilization=0.90` reservation, `-30.9%`) and SGLang `70.34 GiB` (`mem-fraction-static=0.85` reservation, `-29.9%`, `0` handle leaks).
  - `C=1` interactive (`~512`-tok prompt, `128` out): **56.05 tok/s** (**1.23x** vLLM `45.70`, **1.16x** SGLang `48.44`), TTFT p50 **380.3 ms** (**1.61x** vLLM `610.8`, **1.61x** SGLang `611.6`), TPOT p50 **14.99 ms** (**1.15x** vLLM, **1.07x** SGLang), ITL p99 **15.32 ms** (**1.16x** vLLM, **1.08x** SGLang).
  - `C=8` prefix cache (`~512`-tok shared system + `~64`-tok unique): **278.47 tok/s** (**1.28x** vLLM `217.70`, **1.16x** SGLang `240.42`), TTFT p50 **375.0 ms** (**2.07x** vLLM `775.7`, **1.57x** SGLang `589.7`), E2EL p50 **3,674.5 ms** (**1.28x** vLLM, **1.16x** SGLang), ITL p99 **26.52 ms** (**1.20x** vLLM `31.82`, **1.12x** SGLang `29.64 ms`), and worst-request max ITL p50 **26.61 ms** (**1.20x** vLLM `31.87`, **1.28x** SGLang `34.08 ms`; max `26.69 ms` vs `620.2` / `130.6 ms`).
  - `C=32` saturated (`128..512`-tok unique prompts, starvation-free aged-SRPF decode-first chunked prefill):
    - Throughput: **277.42 tok/s** (**1.25x** vLLM `222.31`, **1.22x** SGLang `227.60`)
    - TTFT p50 / p99: **2,752.2 ms** (**2.49x** vLLM `6,864.7`, **2.97x** SGLang `8,162.1`) / **10,115.6 ms** (**1.13x** vLLM, **1.08x** SGLang)
    - TPOT p50 / E2EL p50: **76.14 ms** (**1.19x** vLLM, **1.02x** SGLang) / **12,668.5 ms** (**1.45x** vLLM, **1.42x** SGLang)
    - Tail stall: ITL p99.9 **111.05 ms** (**63.42x** lower than SGLang `7,042.6 ms`) and worst-request max ITL p50 **110.63 ms** (**19.37x** vLLM `2,143.1 ms`, **25.53x** SGLang `2,824.5 ms`)
    - Scheduling trade-off: SGLang leads raw `C=32` ITL p99 (`77.79` vs `107.66 ms`, `0.72x`) by pushing `2,048`-token prefill stalls into the `<1%` tail (`9,153.8 ms` max) and slower median TTFT.
- **4xA100-SXM4-80GB (PCIe-only) Live Concurrent OpenAI HTTP/SSE Serving (`Qwen3-235B-A22B-GPTQ-Int4`, 94L 128E top-8 MoE vs vLLM `0.34.0` & SGLang `1.0.0` default flags; [`results_msl_4gpu_235b_live_serving_oss.json`](../bench/ml/results_msl_4gpu_235b_live_serving_oss.json), `#1` on `37/38` metrics):**
  - Cold start & memory (warm JIT/compile caches across all engines): **41.18 s** cold start (**4.62x** faster than vLLM `190.43 s`, **3.95x** faster than SGLang `162.63 s`) at **38.10 GiB/GPU** peak footprint vs vLLM `71.26 GiB` (`-46.5%`) and SGLang `71.02 GiB` (`-46.4%`, `0` handle leaks).
  - `C=1` interactive (`~512`-tok prompt, `128` out): **78.01 tok/s** (**1.52x** vLLM `51.34`, **1.37x** SGLang `56.74`), TTFT p50 **263.1 ms** (**1.46x** vLLM `383.6`, **1.47x** SGLang `386.2`), TPOT p50 **10.84 ms** (**1.53x** vLLM `16.61`, **1.36x** SGLang `14.72`), E2EL p50 **1,640.2 ms** (**1.52x** vLLM, **1.37x** SGLang).
  - `C=8` prefix cache: **313.96 tok/s** (**1.26x** vLLM `249.13`, **1.17x** SGLang `268.47`), TTFT p50 **270.9 ms** (**1.98x** vLLM `535.0`, **1.55x** SGLang `420.9`), ITL p99 **25.10 ms** (**1.18x** vLLM `29.50`, **1.12x** SGLang `28.19`), and worst-request max ITL p50 **25.48 ms** (**1.16x** vLLM, **1.28x** SGLang; max `25.63 ms` vs `400.7` / `77.6 ms`).
  - `C=32` saturated (starvation-free FCFS decode-first chunked prefill; `--pf-mode aged-srpf` remains selectable for lower median TTFT):
    - Throughput: **353.88 tok/s** (**1.15x** vLLM `307.61`, **1.14x** SGLang `310.10`)
    - TTFT p50 / p99: **2,847.9 ms** (**1.44x** vLLM `4,090.9`, **1.67x** SGLang `4,764.3`) / **6,282.3 ms** (**1.08x** vLLM, **1.02x** SGLang)
    - TPOT p50 / E2EL p50: **61.21 ms** (**1.19x** vLLM, **1.08x** SGLang) / **10,687.2 ms** (**1.24x** vLLM and SGLang)
    - Tail stall: ITL p99.9 **112.24 ms** (**36.46x** lower than SGLang `4,091.7 ms`) and worst-request max ITL p50 **112.03 ms** (**10.97x** vLLM `1,229.4 ms`, **14.93x** SGLang `1,672.6 ms`)
    - Scheduling trade-off: SGLang leads raw `C=32` ITL p99 (`75.35` vs `109.88 ms`, `0.69x`) at the cost of multi-second p99.9/max stalls (`5,304.2 ms` max).
- **8xA100-40GB TP8 `BF16` Llama-3 70B, FSDP8 Pre-Training & 16K-128K Ring Attention FA2 (`16/16` wins vs PyTorch `2.8.0+cu128` + NCCL `2.32.7` [TP8/FSDP8] / `2.27.3` [CP Ring]):**
  - 8xA100 TP8 Llama-3 70B ([`results_8gpu_70b_oss.json`](../bench/ml/results_8gpu_70b_oss.json)): **1.54x** average speedup (**0** PyTorch wins): decode `S=512` `B=1` **19.63 ms** (`51.0 tok/s`, **1.62x**), `B=8` **29.81 ms** (`268.4 tok/s`, **1.47x**), `B=32` **57.37 ms** (`557.8 tok/s`, **1.59x**, eager Host-SHM host wall-clock timed across steps + barrier; `B=1/8` and PyTorch use CUDA Graph GPU events); prefill `S=128` **118.65 ms** (**1.47x**) and `S=512` **383.82 ms** (**1.56x**).
  - 8xA100 `BF16` FSDP8 ZeRO-2 pre-training ([`results_8gpu_train_oss.json`](../bench/ml/results_8gpu_train_oss.json)): **1.42x** average speedup (**0** PyTorch FSDP2+`compile` wins): Llama-3 1B `S=512/1024` **572.2 / 569.8 ms** (**1.36x / 1.40x**), 3B **1,565.6 / 1,568.9 ms** (**1.45x / 1.41x**), and 8B-16L **1,877.9 / 1,898.9 ms** (**1.46x / 1.43x**).
  - 8xA100 Zig-Zag Ring FA2 context-parallel training
    ([`results_msl_8gpu_cp_ring_oss.json`](../bench/ml/results_msl_8gpu_cp_ring_oss.json), matched NCCL
    `2.27.3` and matched SplitMix64 `alien_pt_init` initialization): **2.40x** average speedup (**0**
    PyTorch wins): `CP=8` `16K` **998.1 ms** (**2.65x**), `32K` **1,577.3 ms** (**2.60x**), `64K` **2,782.6
    ms** (**2.40x**), `128K` **5,790.0 ms** (**2.16x**), and `CP=4xDP=2` `32K` **2,158.4 ms** (**2.21x**;
    peak VRAM `14.5-20.2 GiB` vs PyTorch `13.6-15.3 GiB`, `0` handle leaks, matched loss and `grad_norm`
    across all 5 cells).
- **4xA100-SXM4-80GB TP4 `BF16` Llama-3 70B Inference (vs PyTorch `2.8.0+cu128`; [`results_4gpu_70b_oss.json`](../bench/ml/results/a100/results_4gpu_70b_oss.json)):**
  - **1.29x** average speedup across all 5 decode/prefill configs (**0** PyTorch wins): decode `S=512` `B=1` **27.39 ms** (`36.51 tok/s`, **1.37x**), `B=8` **35.31 ms** (`226.55 tok/s`, **1.48x**), `B=32` **67.96 ms** (`470.86 tok/s`, **1.14x**); prefill `S=128` **129.51 ms** (**1.32x**) and `S=512` **506.27 ms** (**1.13x**).
- **Single-GPU A100-80GB Native FP4 Frontier Models (`Gemma-4-31B` NVFP4 & `GPT-OSS-120B` MXFP4 vs PyTorch `2.6.0+cu124` `CUDAGraph`):**
  - `Gemma-4-31B-IT` NVFP4
    ([`results_msl_gemma4_31b_nvfp4_oss.json`](../bench/ml/results_msl_gemma4_31b_nvfp4_oss.json)):
    **1.69x** geomean speedup (**0** PyTorch wins) at **1.95x** less VRAM (`29.32` vs `57.25 GiB`): `B=1`
    **27.07 ms** (`36.9 tok/s`, **2.00x**), `B=8` **41.55 ms** (`192.6 tok/s`, **1.96x**), `B=32` **48.31
    ms** (`662.3 tok/s`, **1.83x**), and `S=512` prefill **182.10 ms** (`2,811.6 tok/s`, **1.15x**);
    Alien `B=1` GEMVs/`lm_head` and `M=2..4` GU accumulate in `BF16x2` vs PyTorch `FP32` (exact greedy
    parity at `M=19` `cos=0.99994` and `M=96` `cos=0.998213`).
  - `GPT-OSS-120B` MXFP4 `128E top-4` (vs PyTorch + Triton `3.2.0`; [`results_msl_gpt_oss_120b_mxfp4_oss.json`](../bench/ml/results_msl_gpt_oss_120b_mxfp4_oss.json)): **2.06x** geomean speedup (**0** PyTorch+Triton wins) in `61.67 GiB` VRAM (`19.1 s` load vs `25.3 s`): `B=1` **6.41 ms** (`155.9 tok/s`, **1.97x**), `B=8` **17.43 ms** (`459.0 tok/s`, **2.24x**), `B=32` **38.47 ms** (`831.8 tok/s`, **1.93x**), and `S=512` prefill **111.83 ms** (`4,578.2 tok/s`, **2.11x**).
- **8xA100-40GB EP=8 & 4xA100-40GB EP=4 Sparse MoE training (`Qwen3-30B-A3B`, 128E Top-8 vs PyTorch `2.8.0+cu128` + NCCL `2.27.3`):**
  - 8xA100 EP=8 ([`results_msl_8gpu_ep8_moe_train_oss.json`](../bench/ml/results_msl_8gpu_ep8_moe_train_oss.json)): **1.65x-1.67x** faster across all 6 configs (`291.4 ms` vs `482.2 ms` on 8L `B=2 S=512`, up to `3,093.7 ms` vs `5,166.7 ms` on 48L `B=4 S=512`, **0** PyTorch wins).
  - 4xA100 EP=4 ([`results_msl_4gpu_ep_moe_train_oss.json`](../bench/ml/results_msl_4gpu_ep_moe_train_oss.json)): **1.46x-1.68x** faster across all 6 configs (`269.4 ms` vs `452.0 ms` on 8L `B=2 S=512`, `1,645.7 ms` vs `2,682.9 ms` on 48L `B=2 S=512`, **0** PyTorch wins).
  - Single-GPU A100-80GB pure-Alien `--caps none` Fused MoE Top-K Gate + 0-Atomic Dispatch (`BF16`, `cgraph=1` vs same-session PyTorch `2.8.0` eager; [`results_a100_m40_moe_gate_dispatch.json`](../bench/ml/results/results_a100_m40_moe_gate_dispatch.json), `48/48` `ptxas` 0-spill, `compute-sanitizer` `0/0/0`):
    - `RecSys N=4096 D=1024 E=16 K=2`: **115.7 us** end-to-end (**47.3 us** GPU-only, **4.49x** vs `519.7 us`).
    - `Mixtral N=4096 D=4096 E=8 K=2`: **248.2 us** end-to-end (**101.2 us** GPU-only, **2.31x** vs `572.6 us`).
    - `QwenMoE N=4096 D=2048 E=64 K=4`: **237.0 us** end-to-end (**96.4 us** GPU-only, **2.49x** vs `590.9 us`).
  - Single-GPU A100-80GB pure-Alien `--caps none` Split-K Flash-Decoding GQA/Paged-KV Attention (`BF16`/`FP16`, full FP32 `part_o`, fast-path KV `L2::evict_first` + `L2::256B` streaming + all-TC `L2::evict_last` `part_o`/`part_lse` + `ld.global.ca` reducer, `cgraph=1` vs same-session PyTorch `2.11.0+cu128` FA2 SDPA; [`results_a100_m41_flash_decode.json`](../bench/ml/results/results_a100_m41_flash_decode.json), `100/100` 4-arch `ptxas` 0-spill on CUDA 12.8 & 13.0, 4-tool `compute-sanitizer` `0/0/0/0`):
    - **1.126x-1.818x** faster than PyTorch CUDA Graph (**1.156x-4.681x** vs Eager), up to **1,560.9 GB/s** HBM bandwidth across all **8/8** matched dense Llama-3 8B/70B shapes (`0` PyTorch wins, `0` ties).
    - **1.097x-1.421x** faster than dense PyTorch CUDA Graph (**1.129x-2.750x** vs Eager) across all **3/3** randomized paged-KV (`page_size=16`) shapes (`10/11 >=1.10x`, `11/11 >=1.097x` CG).
  - Single-GPU A100-80GB ViT-B/16 inference & AdamW training (`BF16`/`FP32`, Alien-ML `cgraph=1`; PyTorch training uses `max-autotune-no-cudagraphs`, [`results_a100_vit.json`](../bench/ml/results/a100/results_a100_vit.json), `12/12` FP64 parity):
    - **Overall speedup:** `1.04x-1.88x` faster across all 32 comparisons.
    - **Overall wins:** `32` of `32` comparisons (`>3%` win threshold).
    - **Overall ties:** `0`.
    - **Overall losses:** `0`.
    - **BF16 inference vs PyTorch:** `1.11x-1.48x` faster.
    - **BF16 training vs PyTorch:** `1.10x-1.12x` faster.
    - **FP32 inference vs PyTorch `2.8`:** `1.04x-1.13x` faster.
    - **FP32 training vs PyTorch `2.8`:** `1.04x` faster (`1.0366x` `B=32`, `1.0424x` `B=64`).
    - **BF16 vs JAX:** `1.15x-1.52x` faster.
    - **FP32 vs JAX:** `1.06x-1.10x` faster.
    - **JAX verdict:** `12W/0T/0L`.
    - **BF16 vs ONNXRuntime:** `1.44x-1.88x` faster.
    - **FP32 vs ONNXRuntime:** `1.07x-1.23x` faster.
    - **ONNXRuntime verdict:** `8W/0T/0L`.
    - **FP32 methodology:** 3 alternating interleaved trials vs PyTorch `2.8.0+cu128` (`330 W` cap, TF32 off, CUDA libdevice `expf`/`logf`/`tanhf` (`~2 ULP` for `tanhf`, no `--ftz=true`, no `--use_fast_math`, no manual `tanh.approx.f32`/`lg2.approx`/`ex2.approx.f32`) + `1/sqrtf`, FP32 cuBLASLt GELU/dGELU epilogues disallowed).
    - **Cross-version PyTorch `2.17` nightly wins:** `1.0396x-1.1569x` faster on `infer_f32_b1` and `infer_f32_b64` (`>3%` win threshold).
    - **Cross-version PyTorch `2.17` nightly ties:** `1.0224x-1.0295x` faster in raw latency on `infer_f32_b8`, `infer_f32_b32`, `train_f32_b32`, and `train_f32_b64` (within the `3%` tie band).
    - **Retained baselines:** BF16 PyTorch `2.17` nightly, JAX `0.12.1`, and ONNXRuntime `1.32.0` baselines are retained from the prior A100 capture.
  - Single-GPU A100-80GB Pure-Alien Conv / SDPA / RoPE / Pad & `LT_GEMM_ACC` (`31` base + `7` A100 opt PTX kernels, 4-pass ABBA merge [order and GPU lock operator-attested] with matched `K=10` CUDA Graphs vs PyTorch `2.11.0+cu128` `torch.compile max-autotune-no-cudagraphs` + auto-SDPA, strict IEEE FP32; [`results_a100_pr1_ops.json`](../bench/ml/results_a100_pr1_ops.json)):
    - **Geomean vs PyTorch best:** `1.2774x`.
    - **Geomean vs PyTorch eager CG:** `1.7063x`.
    - **Peak speedup:** `5.1259x` on `conv2d_patch_bf16`.
    - **Minimum speedup:** `1.0135x` on `sdpa_causal_f32` (`0` `.approx`/`.ftz`/`.tf32`).
    - **Wins (3% tie rule):** `20/24` cells (`>= 1.03x`).
    - **Ties (3% tie rule):** `4/24` cells (`0.97x-1.03x`; all 4 strictly faster than PyTorch best).
    - **Pad-1D hardware ceiling:** both Pad-1D cells (`1.0244x` BF16, `1.0136x` FP32) beat PyTorch best and the live HBM2e `cudaMemcpyAsync` D2D floor via 2D zero-FastDiv grids + dynamic 7 MiB L2 range policy.
    - **`lt_acc_grad_f32`:** `1.0650x` (strict win).
    - **Strict IEEE FP32 SDPA:** `sdpa_causal_f32` reaches `1.0135x` (`0` `.approx`/`.ftz`/`.tf32`, 256T 4x4 `pr1_sdpa_causal_f32_d64_v4`).
    - **Raw latency faster:** `24/24` cells faster than PyTorch best and PyTorch eager (`20` wins, `4` ties, `0` WIP).
    - **Active WIP (`< 0.97x`):** `0/24` cells.
    - **Win-or-tie coverage:** `24/24` cells.
    - **Parity:** `24/24` strict float64 parity.
    - **Handle hygiene:** `0` leaked runtime handles (`active_handles == 0`).
    - **Compute-sanitizer:** `4/4` PASS (`memcheck=0`, `synccheck=0`, `racecheck=0` hazards, `initcheck=0` on `kns=pr1_`).
    - **5-arch + 6-arch opt `ptxas -v` pass rate:** `155/155` base + `42/42` opt builds pass (`0` stack, `0` spills, `0` warnings).
    - **Edge repros:** `29/29` live GPU 0 edge repros.
- **4xA100-80GB TP4 Llama-3.3-70B Online RL (Zero-Copy DPO/GRPO & Long-CoT Reasoning RL):**
  - DPO & GRPO ([`results_msl_4gpu_70b_grpo_oss.json`](../bench/ml/results_msl_4gpu_70b_grpo_oss.json)):
    precision-matched BF16+LoRA vs PyTorch BF16+LoRA (no activation checkpointing, full TP4 LoRA AllReduce &
    full-vocab argmax) wins all 5 configs (**0** PyTorch wins) with **1.59x** avg GRPO speedup
    (`1.52x-1.63x`), **1.53x** 5-cell avg (**1.43x-1.47x** DPO), and **1.45x** lower peak VRAM (`52.70` vs
    `76.65 GiB/GPU`; model VRAM `35.59` vs `34.60 GiB`, `0.97x`); companion AWQ W4A16 QLoRA mode delivers
    **1.73x** avg GRPO (`1.63x-1.80x`) and **1.42x-1.46x** DPO at **2.81x** less model VRAM
    (`12.30 GiB/GPU`).
  - Long-CoT Reasoning RL ([`results_msl_4gpu_70b_reasoning_rl_oss.json`](../bench/ml/results_msl_4gpu_70b_reasoning_rl_oss.json)): **1.52x** avg speedup (**1.63x** peak, **1.78x** rollout) across all 4 configs at **2.79x** less VRAM (**0** PyTorch wins).
- **4xA100-80GB TP4 Llama-3.3-70B Lossless Speculative Decoding ([`results_msl_4gpu_70b_spec_oss.json`](../bench/ml/results_msl_4gpu_70b_spec_oss.json)):**
  - **1.54x** geomean speedup over PyTorch across all 4 configs (**0** PyTorch wins).
  - Peak lossless throughput **113.9 tok/s** (**1.59x** over `71.6 tok/s` autoregressive decode).
- **Single-GPU A100-80GB Real Pretrained `Llama-3.1-8B` W4A16 & 500-Step Real-Corpus `BF16` Training ([`results_msl_real_weights_convergence_oss.json`](../bench/ml/results_msl_real_weights_convergence_oss.json)):**
  - `Llama-3.1-8B` W4A16 g128 (`5.47 s` load+quant vs `6.04 s` PyTorch, `PPL 4.68` vs `4.67` PT W4 / `4.71` BF16 gold, `0.9985` logit cosine): `B=1` **4.66 ms** (**1.51x**), `B=8` **6.06 ms** (**2.13x**), and `B=32` **8.98 ms** (**3.55x**).
  - Paired 500-step `BF16`+FP32-master training (`llama-6L-105M`, `0` NaNs, final loss `7.0415` vs `7.0430` [`0.0015` diff]): **13.71 ms/step** vs `17.40 ms/step` (**1.27x** steady-state, **3.17x** cold-to-500-steps `6.90 s` vs `21.88 s`).
- **Single-GPU A100-80GB Pure-OSS Serving (`AlienServe`), Zero-KV Embeddings (`AlienEmbed`) & Constrained Decoding (`AlienFSM`):**
  - **[`AlienServe`](ml/ml-serve.md) (`3.5 MiB` zero-Python binary, `108/108` zero-spill `sm_80`+`sm_90a` kernels, `0/0/0/0` `compute-sanitizer`, [`bench_harness.aln`](../bench/ml/serve/bench_harness.aln)):**
    - **24/24 core & AWQ W4A16 workloads at or above parity** vs tuned `vLLM 0.35.0` and `SGLang 1.0.0` (**18** clear wins `+1.1%..+22.4%`, **6** parity within `+/-1%`, **0** below parity; Llama-3.1-8B-AWQ `+7.2%..+18.7%`, Qwen3-8B-AWQ `+8.4%..+22.4%`, AWQ W4 arrival-capped parity `-0.29%`/`-0.31%` with `-5.0%` TTFT p99; Hopper `sm_90a` WGMMA `1.01x-2.35x` vs prior H100 AlienServe baseline, up to `477.5 TFLOPS`):
    - Cold-start ready time (`Popen` to `/v1/models` 200): **8.81 s** (`Llama-3.1-8B` AWQ vs vLLM `82.01 s`) and **8.90 s** (`Qwen3-8B` AWQ vs vLLM `141.43 s`; **9.3x-15.9x** faster on the certified `3.5 MiB` binary; pre-wave BF16 **8.02 s** Qwen3 / **9.88 s** Llama-3.1 vs `70.01-96.67 s`, **8.1x-12.1x** faster) at **812-974 MB** host peak RSS (`839-888 MB` Llama-3.1 AWQ vs vLLM `4,429-4,452 MB`, **5.0x-5.3x** lower).
    - `Llama-3.1-8B` BF16 (**6/6**: 4 clear wins + 2 parity): `W1` **92.1 tok/s** (`+5.7%`), `W2_c16` **946.6** (`-0.6%` parity), `W2_c64` **1,900.1** (`+5.6%`), `W2_c128` **2,119.1** (`+3.7%`), `W3` **2,751.0 tok/s** (`+17.6%` vs SGLang `2,339.8`), `W4` **1,322.4** (`+0.1%` parity, TPOT p99 **28.75 ms**).
    - `Qwen3-8B` BF16 (**6/6**: 4 clear wins + 2 parity): `W1` **89.5 tok/s** (`+4.2%`), `W2_c16` **939.0** (`+1.1%`), `W2_c64` **1,874.2** (`+0.1%` parity), `W2_c128` **2,117.7** (`+1.3%`), `W3` **2,679.0 tok/s** (`+6.9%` vs SGLang `2,505.9`), `W4` **1,324.9** (`+0.0%` parity, TPOT p99 **28.54 ms**).
    - `Llama-3.1-8B` AWQ W4A16 (**6/6**: 5 clear wins + 1 arrival-capped parity, True A-B-B-A vs vLLM): `W1` **192.1 tok/s** (`+7.2%`), `W2_c16` **1,402.4** (`+7.3%`), `W2_c64` **1,963.5** (`+10.9%`), `W2_c128` **2,100.6** (`+13.9%`), `W3` **2,867.4 tok/s** (`+18.7%` vs vLLM `2,415.1`), `W4` **1,417.7 tok/s** vs vLLM `1,421.8` (`-0.29%` arrival-capped parity, TTFT p99 `419.2` vs `441.3 ms`, `-5.0%`).
    - `Qwen3-8B` AWQ W4A16 (**6/6**: 5 clear wins + 1 arrival-capped parity vs vLLM): `W1` **180.8 tok/s** (`+9.0%`), `W2_c16` **1,366.3** (`+8.4%`), `W2_c64` **1,930.6** (`+11.5%`), `W2_c128` **2,073.3** (`+13.9%`), `W3` **2,772.3 tok/s** (`+22.4%` vs vLLM `2,264.5`), `W4` **1,406.6 tok/s** vs vLLM `1,411.0` (`-0.31%` arrival-capped parity).
  - **Hopper H100 `sm_90a` Inference Kernels (`43` core zero-spill Pure-Alien `.aln -> PTX 8.5` kernels in [`lib/ml/`](../lib/ml/) + [`ext/ml/hopper/`](../ext/ml/hopper/), `0/0/0/0` `compute-sanitizer`):**
    - Core matched kernel suites (wins, ties and losses):
      - [Fused QKV and RoPE](../bench/ml/results_archive/results_h100_fused_qkv_rope.json): 10 wins against both PyTorch and compiled CUDA Graphs.
      - [Quantized KV decode](../bench/ml/results_archive/results_h100_kv_quant_decode.json): nine wins each for INT8 and FP8. BF16 has five wins, two ties and two losses.
      - [Fused FP8 quantization](../bench/ml/results_archive/results_h100_fp8_quant_fused.json): eight wins against PyTorch CUDA Graphs, six wins and two losses against `torch.compile`.
      - [Fused SwiGLU](../bench/ml/results_archive/results_h100_fused_swiglu.json): eight wins against PyTorch CUDA Graphs, three wins, three ties and two losses against `torch.compile`.
      - [Flash decode](../bench/ml/results_archive/results_h100_m41_flash_decode.json): seven wins, three ties and one loss.
      - [MoE dispatch](../bench/ml/results_archive/results_h100_m40_moe_gate_dispatch.json): four wins. See also the [Hopper microkernel results](../bench/ml/results_hopper_soc_dual_arch_oss.json).
      - The trailing kernels remain Active WIP.
    - These Hopper tests use synthetic fixed-KV or block-stack workloads. They do not measure live serving:
      - [`w4a16_llama3_8b`](../bench/ml/results/h100/results_h100_w4a16_llama3_8b_oss.json) (`benchmark_scope: "synthetic_fixed_kv_forward_pass"`): **7/7 WIN** (`0 Active WIP`, Pure-Alien `.aln -> PTX`, `1.34x-11.00x` vs `int4pack` CG and `1.03x-1.65x` vs strongest compiled/dequant CG, `0/0/0/0` H100 unfiltered `compute-sanitizer`).
      - [`embed`](../bench/ml/embed/results_h100.json) (`benchmark_scope: "synthetic_block_stack_matched_seq_dist"`, vLLM not installed on capture host): **6W/0T/0L** across all three baselines (`1.20x-2.42x` padded CG, `1.19x-1.47x` sorted CG, `1.079x-1.303x` `pytorch_sorted_compile_cg`; `0 Active WIP`).
      - [Framework comparisons](../bench/ml/results/h100/results_h100_oss_frameworks.json) use a shared layer and fixed KV cache, not a full serving workload.
        - Native PyTorch CUDA Graphs: Alien leads on all 45 cells. The native INT8 path uses a decode-oriented operator.
        - Strongest compiled or alternative baseline: 35 wins, nine ties and one loss (Llama-3 8B BF16 s128 at 0.973x) in the certified H100 sweep; all ten non-wins remain Active WIP under this suite's rule. Earlier sweeps of the prior Wave B4 build on other H100 GPUs scored 41 wins, four ties and zero losses (`1a7d0f23`) and 36 wins, eight ties and one loss (`ea57b248`, 8B BF16 s512 at 0.970x; [variance disclosure](designs/ml/alien-h100-oss-frameworks-wave-b-pure-aln.md#5-safety-verification-and-multi-sweep-variance-disclosure)).
        - Of the 45 cells, 20 use pure Alien GEMMs, 13 use Alien dequantization with cuBLASLt and 12 use cuBLASLt BF16. All attention and epilogue kernels use Alien.
    - **Dual-Arch Certified P1-B Batch-2A Core RecSys Layers (A100 `sm_80` + H100 `sm_90`, vs official PyTorch cu128 wheel `2.11.0+cu128`, CUDA `12.8`, Triton `3.6.0`, `allow_tf32 = False`, 6 interleaved alternating suite rounds `PT->ALN, ALN->PT x3`, 30 pooled trials/side, paired-block bootstrap CI, 3% tie band, unweakened `torch.compile` arms with unique per-`(cell, arm)` code objects, zero-recompile assertion, and per-round timed-graph parity, 104-tensor live float64 parity; [design](designs/ml/alien-p1b-b2a-pure-aln-design.md)):**
      - Scope & gates: `24/29` cells run 100% Pure-Alien PTX (`recsys_mmoe` 8, `recsys_loss` 6, `listwise_attn` 8, BF16 Bilinear-FM 2) while `5/29` `recsys_cross` cells (`4` DCN-v2 + `1` FP32 Bilinear-FM) combine Pure-Alien PTX with cuBLASLt GEMMs; A100 uses native CUDA Graph replay with zero per-replay output copies (`alien_copied_bytes_per_replay = 0`, matched `--warmup 120` replays, identical `1000 x 4096x4096` BF16 GPU clock prime inside each arm's active CUDA context, and UUID-targeted live SM clock verification at `1410 MHz` across all 24/24 start/end readings), while the earlier H100 companion capture used `cg_patch = 0` with per-replay output copies (up to `604.5 MB` on `pma_32x256_d128_bf16_train`); `11/29` cells (`recsys_loss` 6 + `listwise_attn self_*` 5) have `graph_breaks = 1` in compiled arms; Gate S `224/224` PASS across all `112` dual-arch PTX kernels (`56` `sm_80` + `56` `sm_90`, covering 34 base + 22 optimized `cuda_b2a_*` kernels per arch) on CUDA `12.8.93` & `13.0.88` (`0` warns/stack/spills); Gate M `cert_p1b_b2a` eager/plan smoke (CUDA Graphs disabled) passes `4/4` tools `0/0/0/0` on live A100 across all 4 base families plus all 22 optimized `cuda_b2a_*` kernels (with standalone 11-probe trap proof `traps_verified: true` pinned in the receipt), while the earlier H100 companion Gate M receipt covers the 4 base kernel families (`0/0/0/0`; the 22 new `sm_90` kernels are Gate-S dual-`ptxas`-verified on `sm_90`/`sm_90a` with no live H100 Gate M run yet).
      - H100 (`sm_90`, 132 SMs, 29 cells, earlier companion capture): **7/29 WIN (24.1%)**, `0` ties, `22` Active WIP, **0.7433x** overall geomean (Pure-Alien 24-cell **7/24 WIN**, **0.7449x**; [Listwise Attn](../bench/ml/results/results_h100_listwise_attn.json) **7/8 WIN** `1.3405x`; Active WIP vs fused Triton Inductor: [Cross](../bench/ml/results/results_h100_recsys_cross.json) `0/7` `0.7387x`, [MMoE](../bench/ml/results/results_h100_recsys_mmoe.json) `0/8` `0.4876x`, [Loss](../bench/ml/results/results_h100_recsys_loss.json) `0/6` `0.5984x`; `0` series `> 10%` spread, no H100 SM clock available).
      - A100-80GB (`sm_80`, 108 SMs, [`results_a100_p1b_b2a_pure_aln.json`](../bench/ml/results/results_a100_p1b_b2a_pure_aln.json), 29 cells): **27/29 WIN (93.1%)**, `2` ties, `0` Active WIP, **1.5157x** overall geomean (Pure-Alien 24-cell **23/24 WIN (95.8%)**, `1` tie, `0` Active WIP, **1.6350x**; `recsys_cross` **6/7 WIN, 1 TIE** `1.1005x`, `recsys_mmoe` **7/8 WIN, 1 TIE** `1.2271x`, `recsys_loss` **6/6 WIN** `1.7640x`, `listwise_attn` **8/8 WIN** `2.2111x`; all 29/29 cells strictly faster with min speedup `1.0042x`; all 24/24 live start/end SM clock readings `1410 MHz` on both arms).
    - **Dual-Arch Certified P1-B Batch-2B Composed RecSys Pipelines (A100 `sm_80` + H100 `sm_90`, vs official PyTorch cu128 wheel `2.11.0+cu128`, CUDA `12.8`, Triton `3.6.0`, `allow_tf32 = False`, `CG_PATCH = 0`, fresh empty per-run Inductor/Triton caches, 6 interleaved alternating suite rounds `PT->ALN, ALN->PT x3`, 30 pooled trials/side, 20 warmup replays, paired-block bootstrap CI, verdict rule `WIN` if `speedup >= 1.03` and `ci95_lo > 1.0`, `ACTIVE_WIP` if `speedup <= 0.97` or `ci95_hi < 1.0`, else `TIE`; matched 1-to-1 backward weight gradients audited on explicit matrix products before fusion in the actual timed compiled Inductor FX graphs of both `torch.compile` arms, unique per-`(cell, arm)` code objects, zero-recompile assertion, and 103-check live float64 parity including 2-step AdamW progression `t=0 -> t=1 -> t=2` on all 6 rounds; [design](designs/ml/alien-p1b-b2b-pure-aln-design.md)):**
      - Scope & gates: composed pipelines combine `4`/`13` (`recsys_e2e`), `7`/`13` (`recsys_fullstack`), or `7`/`9` (`recsys_fullstack_v2`) serve/train Pure-Alien PTX modules (including the 20 fused kernels in `recsys_a100_fused_ptx.aln`) with cuBLASLt GEMMs (`pure_alien_gpu: false`; `recsys_e2e` and `recsys_fullstack` use stride-8-aligned `aten._scaled_dot_product_efficient_attention`, while `recsys_fullstack_v2` uses a synthetic BHLD-reinterpreted HSTU layout and hand-written in-place AdamW on both sides; `ALIEN_ML_LT_TUNE_MIN_HITS = 1`; backward gradients use unnormalized weighted loss matching `rl-bce-bwd` while reported loss divides by row-weight sum; `recsys_e2e` training matches 1-to-1 DCN/QKV/Head backward gradients on both sides); `cg_patch = 0` copies every output buffer per replay inside Alien's timed window (penalizing Alien, up to `109.8 MB` on `fullstack_v2_train`); `13/15` cells compile with `graph_breaks = 0` while the `2` `fullstack_v2_train` cells record `graph_breaks = 1`; Gate S `180/180` PASS across exact `90` PTX files (`45 sm_80 + 45 sm_90` in the B2B receipt, plus separate `120/120` PASS across `sm_80`/`sm_90`/`sm_90a` on the `20` `recsys_a100_fused_ptx` kernels) on CUDA `12.8.93` & `13.0.88` (`0` warns/stack/spills); Gate M `cert_p1b_b2b` smoke (CUDA Graph capture enabled, single execution per plan, no repeated timed replay, no cuBLASLt) passes `4/4` tools `0/0/0/0` on A100 (and `m47_recsys_a100_fused_ptx_test` verifies 6/6 live fail-closed CUDA 719 GPU traps + NaN-checked analytical float64 oracles). Current certified replacement for the 7 `bench/ml/results/` pipeline JSONs; see the separate standalone full-parameter `bench/ml/recsys/` certification below (H100 not re-measured in the A100 fused-kernel update; key methodological differences: fused `LT_GEMM_ACC` vs `LT_GEMM` + separate add, default attention with boolean mask vs `aten._scaled_dot_product_efficient_attention` with prebuilt mask on the 6-kernel cells, host clock over 3 paired rounds vs CUDA events over 6 alternating rounds, plus full 14/14 and 17/17 parameter differentiation, true `BSHD <-> BHSD` HSTU permutes, and in-place AdamW in both suites on A100; e.g., A100 `fullstack_serve_b16` `1.410x` WIN there vs `1.147x` WIN here, H100 `fullstack_serve_b16` `1.091x` WIN there vs `0.850x` here, H100 `fullstack_v2_serve_b16` `1.067x` WIN there vs `0.960x` here, A100 `fullstack_v2_train_b32` `1.112x` WIN there vs `1.077x` WIN here).
      - H100 (`sm_90`, 132 SMs, 15 cells; not re-measured in the A100 fused-kernel update): **8/15 WIN (53.3%)**, `0` ties, `7` Active WIP, **1.1220x** overall geomean (`1.1229x` best-round; [E2E](../bench/ml/results/results_h100_recsys_e2e.json) `0/5` `0.8164x`, [Fullstack v1](../bench/ml/results/results_h100_recsys_fullstack.json) **4/5 WIN** `1.3090x`, [Fullstack v2](../bench/ml/results/results_h100_recsys_fullstack_v2.json) **4/5 WIN** `1.3217x`; leads Eager CG on **15/15** cells; `0` series `> 10%` spread, no H100 SM clock available).
      - A100-80GB (`sm_80`, 108 SMs, [`results_a100_p1b_b2b_pipelines_pure_aln.json`](../bench/ml/results/results_a100_p1b_b2b_pipelines_pure_aln.json), 15 cells): **14/15 WIN (93.3%)**, `1` tie (`train_b256_l20_t8_bf16` `1.024x [1.010, 1.028]`), **0 Active WIP**, **1.1926x** overall geomean (`recsys_e2e` **4/5 WIN**, `1` tie, `0` WIP, `1.1014x`; `recsys_fullstack` **5/5 WIN** `1.2614x`; `recsys_fullstack_v2` **5/5 WIN** `1.2209x`; leads Eager CG on **15/15** cells; `103/103` live float64 parity PASS with `max_rel_l2 = 0.011129`).
    - **Dual-Arch Certified P1-B Batch-2E 43-Cell Core RecSys & 16-Bit SeqOps Suite (A100 `sm_80` + H100 `sm_90a`, vs official PyTorch cu128 wheel `2.11.0+cu128`, CUDA `12.8`, Triton `3.6.0`, `allow_tf32 = False`, fresh empty per-run Inductor/Triton caches, single uniform committed harness & `-O2` binaries across all 10 shards, 6 counterbalanced alternating interleaved rounds per shard, paired-block 2000-resample bootstrap CI, verdict rule `WIN` if `speedup >= 1.03` and `ci95_lo > 1.0`, `ACTIVE_WIP` if `speedup <= 0.97` or `ci95_hi < 1.0`, else `TIE`; zero missing arms, zero-recompile assertion, full multi-tensor live parity across all 106 fused tensors on all 6 rounds plus 100% timed PyTorch arm vs eager parity; [design](designs/ml/alien-p1b-b2e-recsys43-pure-aln-design.md)):**
      - Scope & gates: `10` interleaved `PLAN_RUN` cells (`bench_gpu_recsys_inproc.aln`; all 10 cells incl. sparse-row DLRM train vs all 6 PyTorch modes incl. `compile_cudagraph`; Alien uses cuBLASLt GEMMs alongside Pure-Alien PTX across DLRM, DCN-V2 f32, MMoE, and HSTU; PyTorch interleaved HSTU is dense/padded, train optimizers run uncompiled outside `torch.compile`, sparse Adagrad precomputes unique rows before timing while gathering active rows twice, and PyTorch fresh per-call graphs time from first replay [using the times of the first dual-arch capture for the 6 infer cells shifts H100 to `1.180x` and `dlrm_b32_infer_int8` from WIN to TIE `1.042x`]) + `33` fused RecSys/SeqOps cells (`bench_a100_recsys_inproc.aln`, Hopper `sm_90a` WGMMA/streaming PTX on H100; DCN-V2 f32 train matches Alien's 10 parameter grads with no `dx0`; Sparse MoE evaluates sorted, cap-padded, dense-masked, and exact-counts `torch._grouped_mm`). Parity uses `1e-3`/`3e-2` (`5e-3`/`5e-2` on MMoE train + `5e-2` on `dlrm_b4096_train_bf16`; unscaled FP16 subnormal `dlrm_b4096_train_f16` records `rel_l2 = 0.1817` on `d_emb` and cell `max_abs = 8.875e-5` under a code-side `2e-6` floor larger than `d_emb`). Gate S `58/58` PASS across all `29` Hopper `sm_90a` + interleaved `sm_80` PTX kernels on CUDA `12.8.93` & `13.0.88` (`0` warns/stack/spills). Gate M: `bench_m45_san_inproc` (`--mode san-h100` covers Hopper `sm_90a` suite kernels; `--mode san-a100` covers separate bounded `sm_80` SDPA/RSE) passes `4/4` tools `0/0/0/0` on both GPUs; ungraphed 33-cell `bench_a100_recsys_inproc --san-only 1` passes `memcheck`/`initcheck`/`synccheck` `0/0/0` on A100 (`racecheck` timed out at `480s`) and `memcheck` `0` on H100 (`initcheck` timed out at `180s`, `racecheck` not run, `synccheck` aborted early in DLRM infer at `<= 5/33` cells with `16,096` errors; the kept log shows the last two of the 100 printed errors, both from `cublasLtMatmul` in `libcublasLt.so.12`, and the origin of the others is not recorded). Replaces provisional `results_h100_recsys.json` in place and adds `results_a100_recsys_pure_aln.json` (historical `results_a100_recsys.json` untouched for SVG charts).
      - H100 (`sm_90a`, 132 SMs, [`results_h100_recsys.json`](../bench/ml/results/results_h100_recsys.json), 43 cells; 5 shards ran concurrently on remote workers): **35/43 WIN (81.4%)**, `7` ties, `1` Active WIP (`dcnv2_b4096_d512_l4_train_f32` `0.9903x [0.9849, 0.9929]`), **1.1855x** published geomean (**1.1957x** all-arms best-round; Interleaved **9/10 WIN, 1 TIE** `1.2070x`, Fused **26/33 WIN, 6 TIE, 1 ACTIVE_WIP** `1.1790x`: DLRM `6/6`, DCN-V2 `5/6` + `1` WIP, MMoE `6/6`, HSTU `2/2`, Sparse MoE `3/3`, SeqOps `4/10` + `6` ties, `0` SeqOps WIPs). Within-capture worst-case unpaired WIN margin over all arms is **`0.9965x`** on `dlrm_b32_infer_int8` (all 6 paired rounds `1.0086x-1.0991x`; even/odd interleaved order shift `1.0065x-1.0913x`; no H100 SM clock available; cross-capture 31-cell geomean moved `1.143x->1.146x`, with `hstu_b64_s128_train_step` `1.055x WIN -> 1.028x TIE`).
      - A100-80GB (`sm_80`, 108 SMs, [`results_a100_recsys_pure_aln.json`](../bench/ml/results/results_a100_recsys_pure_aln.json), 43 cells): **38/43 WIN (88.4%)**, `5` ties, **0 Active WIP**, **1.2947x** published geomean (**1.2998x** all-arms best-round; within this capture, `0/43` best-round verdict changes and all `38/38` WINs stay **`>= 1.0200x`** worst-case unpaired over all arms, min on `mmoe_b4096_e8_t4_infer_f32`; cross-capture 31-cell geomean moved `1.203x->1.215x`, with `seq_bar_silu_f16` `1.015x TIE -> 1.049x WIN` and `hstu_b16_s32_infer` `1.42x->1.87x`; Interleaved **10/10 WIN** `1.3737x`, even/odd order shift `1.0037x-1.1043x`; Fused **28/33 WIN, 5 TIE** `1.2717x`: DLRM `6/6`, DCN-V2 `5/6` + `1` tie on f32 train, MMoE `6/6`, HSTU `2/2`, Sparse MoE `3/3`, SeqOps `6/10` + `4` ties; observed SM clocks read `1410 MHz` across all 52 readings on the 4 fused shards, `210->1410 MHz` interleaved).
    - **A100 (`sm_80`) Tier P1-B Batch-1 54-Cell Capture (vs official public PyPI PyTorch `2.11.0+cu128`, `allow_tf32=False` asserted on live readback, matched cu128 wheel libraries hashed freshly per pass; [`results_a100_p1b_pure_aln.json`](../bench/ml/results/results_a100_p1b_pure_aln.json)):**
      - **53/54 (98.1%) WIN, 1 TIE (`lt_acc_grad_f32` `1.007x`, `pass_speedup=[0.996, 1.007]`), 0 ACTIVE_WIP** (`4`-pass `A-B-B-A`, `5` trials/pass = `10` trials/side, `WIN` requires both `pass_speedup_lo > 1.0` and `within_run_trial_band_lo > 1.0`; `max rel_l2 = 0.00309`, `active_handles_end = 0`; `11,677` `torch/` files + `3,472` `.pyc` code objects including `co_exceptiontable` verified against pinned `RECORD` with symlink and unreadable-dir rejection).
      - **PR1 Ops (`24` cells, `23/24` WIN + `1` TIE, `1.007x-5.255x`):** faster pure PyTorch arm of `eager_cgraph` (`10` cells) vs `torch.compile(mode='max-autotune-no-cudagraphs')+cgraph` (`14` cells); `14/24` cells are Pure-Alien PTX-only, `6/24` combine Pure-Alien PTX with cuBLAS/cuBLASLt (`20/24` total run Pure-Alien PTX), and `4/24` are pure `cublaslt` (tagged per row in `kernel_backend`).
      - **RecSys Ops (`30` cells, `30/30` WIN, handwritten `eager_cgraph` PyTorch comparators, matched `reps=10` across all cells including AdamW `64m`):** HSTU `8/8` (`5.679x-20.319x` vs eager FP32-materialized `[B,H,L,L]` attention), FusedLN `7/7` (`2.894x-5.758x` vs eager FP32 norm), AdamW Fused `8/8` (`1.409x-2.624x` vs fused capturable AdamW), SparseEmb `7/7` (`1.412x-4.332x` vs single-call packed `F.embedding_bag`).
    - Provisional offline-host PyTorch captures (`benchmark_status: "provisional_offline_host_pytorch"`, quarantined pending rerun against a pinned public PyPI PyTorch wheel on an internet-connected GPU host):
      - Dual-GPU [tabular](../bench/ml/results/h100/results_h100_tabular.json), [leaf-wise GBDT](../bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json) and [multi-task GBDT](../bench/ml/results/h100/results_h100_gbdt_multitask.json): faster medians in all `21` cells on each GPU. These files also use `2.17.0a0` and have no `benchmark_status` field. Per-cell results follow the certified full-stack entry below.
      - Hopper PR1 ops (`results_h100_pr1_ops.json`): **23/24 WIN**, `1` tie, `0` Active WIP.
  - **[AlienDW-GPU Pure-Alien `.aln -> PTX` matrix](designs/ml/alien-dw-pure-aln-gpu-design.md) (A100 `sm_80` and H100 `sm_90`, provisional):**
    - At a Glance (relative gains across both GPUs):
      - vs CUB 12.8 filters: **1.14x-1.91x** faster.
      - vs CUB 12.8 radix sort: near parity, **1.4%-4.3%** faster.
      - vs CUB 12.8 TPC-H Q6: **1.76x-1.97x** faster.
      - vs PyTorch joins: **1.90x-4.09x** faster.
      - vs hand-written PyTorch group-by with five aggregates: **1.56x-79.89x** faster.
      - vs FAISS GPU exact `FP32` search: **2.44x-11.13x** faster.
      - vs FAISS GPU exact `FP16` search: **2.69x-3.00x** faster.
      - vs FAISS GPU IVF-PQ at equal Recall@10: **1.40x-3.59x** faster.
      - vs FAISS GPU CAGRA at one fixed setting: **2.19x-2.33x** faster, with higher Recall@10.
    - Scope and limits:
      - Raw data: [A100 JSON](../bench/dw/results_a100_dw_pure_aln.json) and [H100 JSON](../bench/dw/results_h100_dw_pure_aln.json); [harness](../bench/dw/bench_dw_gpu_rivals_pt_faiss.py) and [Alien benchmark](../bench/dw/bench_dw_gpu_pure_aln.aln).
      - Both captures are marked `provisional_offline_host_pytorch`. They rerun all 28 cells and were checked in with [`8a10e18c88`](https://github.com/alienlang/alien/commit/8a10e18c8871898d735698366546e32c5be387ca). The recorded harness hash matches that commit.
      - Each GPU has 28 scored cells. The paired 95% CI is above parity in every cell.
      - Times are medians over all samples. Speed ratios are paired block geometric means of rival/Alien time, so they can differ from the quotient of the two medians.
      - PyTorch rivals are tensor code written in the harness, not a database engine. These captures do not measure cuDF.
      - Sample counts per block vary from 2 to 30; see `samples_per_block` in the JSON.
      - Exact `FP16`, exact cosine and graph ANN have different `index_sha256` values on the two GPUs, so do not treat those cells as a same-fixture A100-to-H100 comparison.
      - IVF-PQ Recall@10 is low (`0.166` L2, `0.101` inner product) for both engines, so it does not describe a high-recall operating point.
      - Graph ANN compares two search algorithms on the same graph, vectors and queries:
        - Alien runs three searches per query in parallel and merges them. FAISS runs with `itopk_size = 64` and `search_width = 1`. Other FAISS settings were not tested, so this is not a full speed and recall comparison.
        - A win requires Alien's mean Recall@10 to be at least as high as FAISS's and the paired 95% CI to be above parity. Recall is not matched, despite the JSON label `MATCHED_RECALL_COMPARISON`.
        - Recall@10 is low for both engines (about `0.25` vs `0.18`), so this is not a high-recall operating point.
        - FAISS builds a new graph for each run, so do not compare these times or recall values with earlier captures.
    - Measured medians (Alien vs rival):
      - Filter 100M `i32`, 50% selected, vs CUB 12.8:
        - A100: `0.505 ms` vs `0.811 ms`, **1.61x** faster
        - H100: `0.341 ms` vs `0.510 ms`, **1.50x** faster
      - Filter 100M `i32`, 10% selected, vs CUB 12.8:
        - A100: `0.406 ms` vs `0.777 ms`, **1.91x** faster
        - H100: `0.275 ms` vs `0.484 ms`, **1.76x** faster
      - Filter 50M `f64`, 50% selected, vs CUB 12.8:
        - A100: `0.414 ms` vs `0.524 ms`, **1.27x** faster
        - H100: `0.290 ms` vs `0.331 ms`, **1.14x** faster
      - Filter 50M nullable `i32`, vs CUB 12.8:
        - A100: `0.269 ms` vs `0.412 ms`, **1.53x** faster
        - H100: `0.182 ms` vs `0.261 ms`, **1.43x** faster
      - Radix sort 50M `u32` pairs, vs CUB 12.8:
        - A100: `2.661 ms` vs `2.701 ms`, **1.4%** faster
        - H100: `1.919 ms` vs `1.993 ms`, **3.8%** faster
      - Radix sort 25M `u64` pairs, vs CUB 12.8:
        - A100: `5.062 ms` vs `5.155 ms`, **1.8%** faster
        - H100: `3.547 ms` vs `3.700 ms`, **4.3%** faster
      - Radix sort 50M `f32`/`u32` pairs, vs CUB 12.8:
        - A100: `2.569 ms` vs `2.654 ms`, **3.3%** faster
        - H100: `1.860 ms` vs `1.911 ms`, **2.7%** faster
      - Top-64 of 10M `f32`, vs PyTorch:
        - A100: `0.242 ms` vs `0.430 ms`, **1.77x** faster
        - H100: `0.163 ms` vs `0.276 ms`, **1.69x** faster
      - Inner join 60M x 1M, vs PyTorch sort/search:
        - A100: `3.671 ms` vs `8.540 ms`, **2.33x** faster
        - H100: `1.906 ms` vs `5.541 ms`, **2.90x** faster
      - Left outer join 60M x 1M, vs PyTorch sort/search:
        - A100: `3.713 ms` vs `8.538 ms`, **2.30x** faster
        - H100: `1.941 ms` vs `5.660 ms`, **2.92x** faster
      - Semi join 60M x 1M, vs PyTorch sort/search:
        - A100: `2.542 ms` vs `7.693 ms`, **3.03x** faster
        - H100: `1.485 ms` vs `4.931 ms`, **3.32x** faster
      - Inner join 60M x 15M, vs PyTorch sort/search:
        - A100: `8.695 ms` vs `35.522 ms`, **4.09x** faster
        - H100: `6.505 ms` vs `12.362 ms`, **1.90x** faster
      - Group-by 100M `f64`, 16 groups, vs PyTorch:
        - A100: `4.913 ms` vs `268.074 ms`, **54.58x** faster
        - H100: `2.547 ms` vs `137.936 ms`, **54.38x** faster
      - Group-by 100M, 100K Zipf groups, vs PyTorch:
        - A100: `19.963 ms` vs `187.001 ms`, **9.36x** faster
        - H100: `15.006 ms` vs `82.694 ms`, **5.51x** faster
      - Group-by 50M, 10M groups, vs PyTorch:
        - A100: `25.126 ms` vs `129.985 ms`, **5.17x** faster
        - H100: `19.073 ms` vs `29.708 ms`, **1.56x** faster
      - Multi-aggregate group-by 50M `i64`, 16 groups, vs PyTorch:
        - A100: `2.467 ms` vs `175.342 ms`, **71.11x** faster
        - H100: `1.276 ms` vs `101.991 ms`, **79.89x** faster
      - TPC-H Q6 60M, vs CUB 12.8:
        - A100: `0.810 ms` vs `1.431 ms`, **1.76x** faster
        - H100: `0.544 ms` vs `1.072 ms`, **1.97x** faster
      - TPC-H Q1 60M, vs PyTorch:
        - A100: `5.548 ms` vs `239.706 ms`, **43.17x** faster
        - H100: `3.421 ms` vs `189.226 ms`, **55.34x** faster
      - TPC-H Q9 60M, vs PyTorch:
        - A100: `4.657 ms` vs `27.960 ms`, **6.00x** faster
        - H100: `2.653 ms` vs `21.374 ms`, **8.05x** faster
      - Jagged-feature preprocessing 1M, vs PyTorch:
        - A100: `0.492 ms` vs `3.495 ms`, **7.09x** faster
        - H100: `0.291 ms` vs `2.667 ms`, **9.16x** faster
      - DLPack zero-copy pipe, vs PyTorch:
        - A100: `0.095 ms` vs `0.168 ms`, **1.77x** faster
        - H100: `0.070 ms` vs `0.126 ms`, **1.80x** faster
      - Exact L2 `FP32`, 1M x 128, Q=1, vs FAISS GPU:
        - A100: `0.711 ms` vs `4.653 ms`, **6.55x** faster; Recall@10 `1.000` vs `1.000`
        - H100: `0.331 ms` vs `3.690 ms`, **11.13x** faster; Recall@10 `1.000` vs `1.000`
      - Exact L2 `FP32`, 1M x 128, Q=64, vs FAISS GPU:
        - A100: `2.214 ms` vs `5.401 ms`, **2.44x** faster; Recall@10 `1.000` vs `1.000`
        - H100: `0.931 ms` vs `4.091 ms`, **4.39x** faster; Recall@10 `1.000` vs `1.000`
      - Exact L2 `FP16`, 1M x 128, Q=1024, vs FAISS GPU:
        - A100: `8.176 ms` vs `21.933 ms`, **2.69x** faster; Recall@10 `1.000` vs `0.999609`
        - H100: `5.045 ms` vs `15.176 ms`, **3.00x** faster; Recall@10 `1.000` vs `0.999902`
      - Exact cosine `BF16`, 980K x 768, Q=64, vs PyTorch:
        - A100: `2.041 ms` vs `3.564 ms`, **1.74x** faster; Recall@10 `1.000` vs `0.990625`
        - H100: `1.272 ms` vs `2.423 ms`, **1.90x** faster; Recall@10 `1.000` vs `0.995313`
      - IVF-PQ L2, 1M x 128, Q=64, vs FAISS GPU:
        - A100: `0.335 ms` vs `0.498 ms`, **1.48x** faster; Recall@10 `0.165625` vs `0.165625`
        - H100: `0.183 ms` vs `0.256 ms`, **1.40x** faster; Recall@10 `0.165625` vs `0.165625`
      - IVF-PQ inner product, 1M x 128, Q=1024, vs FAISS GPU:
        - A100: `0.925 ms` vs `2.752 ms`, **2.97x** faster; Recall@10 `0.100879` vs `0.100879`
        - H100: `0.456 ms` vs `1.640 ms`, **3.59x** faster; Recall@10 `0.100879` vs `0.100879`
      - Graph ANN, 1M x 128, Q=64, vs FAISS GPU CAGRA:
        - A100: `0.214 ms` vs `0.477 ms`, **2.19x** faster; Recall@10 `0.256250` vs `0.182813` (paired 95% CI for speed `2.15x-2.25x`)
        - H100: `0.154 ms` vs `0.358 ms`, **2.33x** faster; Recall@10 `0.253125` vs `0.178125` (paired 95% CI for speed `2.32x-2.33x`)
  - **[`AlienDW-GPU`](designs/ml/alien-dw-gpu-design.md) (`sm_80`+`sm_90a`, `0` `.cu`/`.cuh` files, `76/76`
    0-spill PTX 7.8/8.5, `16/16` Gate-M split-alloc `compute-sanitizer` runs clean, `0/0/0/0` Layer-1+CUPTI
    Gate-Z in unified 3/3 cold-process passing runs per GPU, `78` public / `157` total Lean 4 proofs in
    [`bench/verify/dw_gpu/`](../bench/verify/dw_gpu/)):** In live CUB rival ABBA (`B=20`, `ITERS=30`,
    [`bench_dw_gpu_abba.cu`](../bench/dw/gpu/bench_dw_gpu_abba.cu); V1 verifies exact IDs and `<= 1e-4`
    normalized score error while the live suite verifies `max_delta == 0` canonical `fmaf` bit-exactness),
    an earlier four-workload capture (distinct from the 28-cell matrix above, with no raw JSON checked in for
    these figures) reported `BEATS_RIVAL_CI95` on each row:
    **4/4** on A100 MIG `3g.20gb` (`R1` Filter 100M **1.16x** [`0.931` vs `1.084 ms`], `R4` GroupBy 100M
    **4.05x** [`4.874` vs `19.735 ms`; `3.01x-4.81x` across reruns], `R5` TPC-H Q6 60M **1.50x** [`0.875` vs
    `1.314 ms`], `V1` Exact FP32 1Mx128 Q1 **1.15x** [`0.830` vs `0.953 ms`]) and **4/4** on Hopper H100
    (`R1` **1.02x** [`0.324` vs `0.332 ms`], `R4` **3.78x** [`1.582` vs `5.982 ms`; `3.78x-4.48x` across
    reruns], `R5` **1.50x** [`0.277` vs `0.417 ms`], `V1` **1.07x** [`0.311` vs `0.332 ms`]).
    In balanced pre-port CUDA C++ migration ABBA, Pure-Alien beats pre-port across all **6/6 rows** on both
    A100 MIG `1g.5gb` (`CI_lo >= 1.0277x`, `1.397x` 5-row general / `1.400x` 6-row geomean, up to `2.84x` on
    exact vector search) and Hopper H100 (`CI_lo >= 1.0106x`, `1.393x` 5-row general / `1.401x` 6-row
    geomean, up to `2.62x` on exact vector search and `1.76x` on radix sort). Pre-port CUDA C++ FAISS-GPU
    baselines ([`A100`](../bench/dw/gpu/results_a100_sm80.json) /
    [`H100`](../bench/dw/gpu/results_h100_sm90a.json)) are historical and recorded these relative results:
    - vs FAISS exact FP32 on A100: **9.88x** faster.
    - vs FAISS exact FP32 on H100: **11.32x** faster (`0.331 ms`).
    - vs FAISS FP16 Q1024 on A100: **1.39x** faster.
    - vs FAISS FP16 Q1024 on H100: **1.83x** faster.
    - vs CUB filter and TPC-H Q6 on both GPUs: slower in that pre-port engine; the 28-cell matrix above
      supersedes it.

    FAISS-GPU re-certification via rewired
    [`bench_dw_gpu_vs_faiss.cu`](../bench/dw/gpu/bench_dw_gpu_vs_faiss.cu) is tracked in Section 10 of
    [`alien-dw-gpu-design.md`](designs/ml/alien-dw-gpu-design.md).
  - **[`AlienServe-Scale TP=2`](designs/ml/alien-serve-scale-design.md) (`2x A100-80GB`, zero-NCCL P2P +
    PeerDMA CUDA Graphs, `56` Lean 4 proofs in [`bench/verify/serve_scale/`](../bench/verify/serve_scale/),
    [`bench/ml/serve_scale/`](../bench/ml/serve_scale/)):** **7/7 `#1`** `Qwen3-32B` BF16 (`17.70 s` boot,
    **5.7x-10.2x** faster), **7/7 `#1`** `Qwen3-32B-AWQ` (`12.59 s` boot, **7.9x-14.3x** faster), and **4/7
    `#1`** + `2` tie `Llama-3.1-70B-AWQ` (`19.63 s` boot, **9.2x-15.4x** faster; `W1` `Active WIP`) vs
    `vLLM 0.35.0` and `SGLang 1.0.0`.
  - **[`AlienMoE`](designs/ml/alien-moe-design.md) (historical pre-port CUDA C++ baseline; `0`-spill `sm_80`+`sm_90a`, `0/0/0/0` `compute-sanitizer`, `113` Lean 4 proofs, [`A100`](../bench/ml/moe/results_a100_alien_moe.json) / [`H100`](../bench/ml/moe/results_h100_alien_moe.json)):** Dual-arch Mixture-of-Experts grouped-GEMM & dispatch engine sweeping **`86/86` (`100.0% #1`)** across both A100 and H100 (**23/23** uniform eager + **8/8** Zipf + **12/12** matched CUDA Graph decode on both CUDA-event and host wall-clock on each GPU).
    - **Status of these numbers:** the `86/86` sweep, `0/0/0/0` `compute-sanitizer`, and A100/H100 JSON
      artifacts were measured on the pre-port nvcc-built CUDA engine and are a **historical pre-C3 baseline
      pending live GPU re-certification** of the current Pure-Alien GIR PTX engine (62/62 kernels statically
      verified, `ptxas 12.9` and `ptxas 13.5` 0-spill, Clang UBSan real-shim E2E in
      `tests/ml/llm/m39_moe_cuda_pure_aln_test.aln`). Re-certify with
      `make -C ext/ml/moe cert-moe sanitize-moe bench-moe` on A100/H100; the engine now generates each
      module's PTX host-side with Pure-Alien emitters at the first pin of that module in a process (an
      already-pinned module skips generation) and the driver JIT-compiles it (the compute cache amortizes
      only the JIT), unlike the prior prebuilt fatbin. The default build links against `libcuda` (`-lcuda`,
      so a linkable driver library or stub must exist at build time); passing `CUDA_LIBS=` builds the shared
      library with the direct CUDA Driver symbols left unresolved, for linking against a mock driver or host
      stub, and is not a standalone link.
  - **[`AlienDiffusion`](ml/ml-diffusion.md) (`3.24 MiB` zero-Python binary, `134/134` zero-spill `sm_80`+`sm_90a` kernels, `0/0/0/0` `compute-sanitizer`, `23` Lean 4 proofs, [`A100`](../bench/ml/diffusion/results.json) · [`H100`](../bench/ml/diffusion/results_h100.json)):** `DiT-XL/2` & `FLUX.1-lite-8B` CUDA inference sweeping **`6/6` (`100% #1`)** on Hopper H100 `sm_90a` vs faster of `torch.compile` `reduce-overhead`/`max-autotune` (**1.050x-1.221x**, closing `dit_256_b4_dpm25` at `139.52` vs `146.51 ms` = `1.050x`; `6/6` vs eager **1.489x-3.656x**), plus A100 `6/6` vs PyTorch 2.16 eager (**1.27x-8.58x**, up to **-4.94 GiB** VRAM) / `5/6` vs `torch.compile` (`dit_256_b4_dpm25` A100 `1.001x` `Active WIP`), **8.66x** faster autotuned cold start (`9.34 s` vs `80.88 s`), and **42.82 dB** `1024x1024` PSNR.
  - **[`AlienEmbed`](ml/ml-embed.md) (`0 B` KV cache, `32/32` zero-spill PTX kernels, [`bench/ml/embed/results.json`](../bench/ml/embed/results.json)):**
    - Offline end-to-end throughput (`Qwen3-Embedding-0.6B`, `SigLIP2`, `Qwen3-VL-8B`): `Text-200` **891.8
      QPS** (**1.42x** `torch.compile`, **2.08x** `vLLM 0.35.0` at **43.4x** less HBM `1,594` vs
      `69,086 MB`), `Text-Mixed` **1,436.3 QPS** (**1.96x** `torch.compile`, **2.35x** vLLM, **7.23x**
      HF-Padded64), `Text-450` **381.3 QPS** (**1.43x** / **1.81x**), `Long-Stress` **114.5 QPS** (**1.52x**
      vLLM / **1.81x** `torch.compile`), `Vision-SigLIP2` **210.5 img/s** (**2.14x** `torch.compile`), and
      `Multimodal-Qwen3-VL-8B` **18.92 items/s** (**1.19x** vLLM at **3.88x** less HBM, **1.89x**
      HF-Sorted16).
    - Online HTTP/1.1 (`POST /v1/embeddings` vs live `vllm serve 0.35.0`, 0 errors): `Text-200 c=64` **680.8 QPS** (**1.50x**, p99 `117.8` vs `166.0 ms`, `32.3x` less HBM), `Text-Mixed c=64` **826.9 QPS** (**1.68x**, p50 `55.7` vs `125.8 ms`), `Text-200 c=1` **232.2 QPS** (**4.89x**, p50 `3.99` vs `20.54 ms` = **5.15x** lower latency), and `AE01` binary `c=64` **691.9 QPS** (p99 `104.6 ms`).
  - **[`AlienFSM`](ml/ml-fsm.md) (`100%` pure-`.aln` DPDA + thin CUDA logit-mask kernel, `15` core / `35` public Lean 4.36.0 proofs, [`bench/ml/fsm/results.json`](../bench/ml/fsm/results.json)):**
    - CPU mask fill p50 (`V = 151,936`, Genoa): **0.151-0.220 us** native (**0.251-0.320 us** Python C-ext)
      across `S1..S5`, beating `xgrammar 0.2.9` (**6.7x-13.2x** native / **4.8x-9.0x** Python) and
      `llguidance 1.11.0` (**8.6x-247x** native / **6.2x-169x** Python), and beating hand-tuned `clang++ 23`
      C++20 (`0.196-0.210 us`) on `S3` (**1.30x**, `0.151` vs `0.196 us`) and `S4` (**1.24x**, `0.170` vs
      `0.210 us`) while tying `S1`/`S2` (`0.200`/`0.201` vs `0.200 us`); speculative draft-tree legality
      verify `0.78-1.85 us` (64 nodes) / `1.15-2.37 us` (128 nodes) and remaining C++20 gaps (`V = 151,936`
      `S5` `0.220` vs `0.210 us`, `V = 128,256` `S3` `0.180` vs `0.171 us`, `V = 32,000` `0.105-0.126` vs
      `0.070-0.084 us`) remain `Active WIP (optimization in progress)`.
    - Live A100 GPU logit mask: **1.74 us** (`V = 128,256`) and **1.80 us** (`V = 151,936`) CUDA Graph with `0` measurable decode overhead in an 8B fp16 loop (`5.975` constrained vs `6.082 ms/tok` unconstrained, `64/64` legal).
  - **On-Device Mobile ML (`ml_mobile` AMPK, [`real_model_m4pro_vm_measurements.json`](../bench/ml_mobile/real_model_m4pro_vm_measurements.json) · [`w7_kernel_measurements.json`](../bench/ml_mobile/w7_kernel_measurements.json), non-headline diagnostic on virtualized Apple M4 Pro `VirtualMac2,1`, `device.physical=false`; `models.json` remains `status=proposed` pending bare-metal physical Apple Silicon qualification):**
    - Full runtime footprints (`< 200 KB` across all platforms):
      - Apple ARM64 stripped `-dead_strip`: **196.9 KB** (`196,852 B`) macOS and **197.9 KB** (`197,931 B`) iOS.
      - Linux AArch64, stripped with GNU hash ([size report](../bench/ml_mobile/size_report.aln)):
        - Clang 17: **169,400 B** linked.
        - Clang 17: **199,283 B** including hosted and glue reserves.
        - Clang 23: **164,808 B** linked.
        - Clang 23: **194,621 B** including hosted and glue reserves.
      - Wasm32 SIMD128 browser full runtime including the loader:
        - Clang 17: **165,394 B**.
        - Clang 23: **163,951 B**.
    - Pure Alien `Q8_0` kernel harness ([`w7_kernel_measurements.json`](../bench/ml_mobile/w7_kernel_measurements.json), Linux x86-64 + Wasm32 Node/Bun):
      - Kernel-bearing footprints: **48.9 KB** (`48,945 B`) stripped `w7_lib.wasm` (`0` imports), **151.0 KB** (`151,008 B`) x86-64 `--lib`, **125.9 KB** (`125,880 B`) AArch64 `--a64-dotprod --lib`, and **90.9 KB** (`90,896 B`, `61.2 KB` `.text`) compiled `kernels_q8.aln` object (empty zero-`export-c` `--lib` runtime stubs: `3,312 B` x86-64, `3,720 B` AArch64, `2,794 B` Wasm32).
      - x86-64 native resident `Q8_0` dot (`K=2048`): **412 ns** vs Clang `-O2` C11 `365 ns` (`Active WIP`); resident `64x2048` GEMV **25.4 us** vs `23.1 us` (`Active WIP`).
      - Wasm32 Node resident `Q8_0` dot (`K=2048`): **843 ns** vs C11 SIMD128 `804 ns` (`Active WIP`, `O(1)` memory); resident `64x2048` GEMV **50.7 us** vs `33.3 us` (`Active WIP`).
    - Single-trial VM CPU captures compared against `prior_baseline_not_remeasured_this_run` `llama.cpp` and `whisper.cpp` baselines: beats `llama.cpp` across all `Qwen2.5-0.5B Q8_0` decode threads (`t=1/4/8`: `+2.4% / +18.6% / +30.7%`)
      and `t=8` prefill (`+1.2%`), sweeps `#1` across all `Llama-3.2-1B Q4_K_M` prefill threads
      (`t=1/4/8`) + `t=4/8` decode (`+0.8% / +9.5%`) and Metal across all models, and sweeps `#1` on
      `Whisper tiny.en` vs portable NEON `whisper.cpp` (`-16.3% / -24.9% / -37.0%`) while beating Apple AMX
      at `t=8` (`-30.0%`). Live same-host `-ffp-contract=off` vs `fast` counter proofs verify the exact
      contract/hardware ceilings on the 5 remaining CPU cells (`0-ULP` no-FMA contract, frozen Layout-3 zero
      load-time repacking on single-core DRAM prefetcher, and `62` pinned Lean 4 obligations); `Qwen2.5-0.5B` `t=1/4` prefill and `Llama-3.2-1B` `t=1` decode remain `Active WIP`.
- **Single-GPU A100-80GB Multimodal Inference (`BF16` vs PyTorch `2.6.0+cu124` `torch.compile`; [`results_a100_multimodal_oss.json`](../bench/ml/results_a100_multimodal_oss.json)):**
  - Whisper Large v3 (`1.55B`): **22.21x** (`B=1`, `195.9` vs `4,351.7 ms`), **14.59x** (`B=4`), **11.76x** (`B=8`).
  - Qwen3-VL-8B ViT: **1.82x** (`224x224`), **1.41x** (`448x448`), **1.34x** (`768x512`), **1.13x** (`1024x1024`).
  - Flux.1-Schnell (`12B`, dual-stream fusion): **1.29x** (`512` end-to-end, `372.4` vs `480.0 ms`) and **1.07x** (`1024` end-to-end, `1,418.3` vs `1,515.4 ms`).
  - **0** PyTorch wins across all 9 multimodal configs (`active_handles == 0`).
- **Single-GPU A100-40GB Tabular `PLE` & `Flash-NODE` Oblivious Trees (CUDA Graph vs PyTorch `2.8.0+cu128` Eager; [`results_a100_tabular.json`](../bench/ml/results/results_a100_tabular.json), charts rebuilt via [`gen-recsys-svgs.aln`](../tools/scripts/gen-recsys-svgs.aln)):**
  - Fused `PLE` (`B=4096, D_in=128, K=8`, fwd+bwd): `FP32` **153.7 us** (`60.4` fwd / `93.3` bwd vs `516.6 us`, **3.36x**), `BF16` **115.6 us** (`36.4` fwd / `79.2` bwd vs `859.2 us`, **7.44x**), and `BF16` + zero/one atom indicators (`D_out=1280`) **125.3 us** (`44.1` fwd / `81.3` bwd vs `875.5 us`, **6.99x**).
  - `Flash-NODE` (`B=2048, D_in=259, M=160, d=6, C=3`, full step in 1 CUDA Graph): `FP32`+AdamW **1,150.9 us** (`55.6 ms` compile vs `4,342.4 us`, **3.77x**), `TF32`+AdamW **764.8 us** (`48.1 ms` compile vs `4,371.7 us`, **5.72x**), and `BF16` **622.9 us** (`33.4 ms` compile vs `3,964.0 us`, **6.36x**).
  - `NODE` (`B=4096, D_in=256, M=128, d=6, C=8`, `BF16`): **899.0 us** (`60.0 ms` compile vs `4,597.6 us`, **5.11x**; **0** PyTorch wins across all 7 tabular cells).
- **Single-GPU A100-40GB Fused GPU Oblivious GBDT (14 pure `--caps none` PTX kernels, 1 CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_gbdt_oblivious.json`](../bench/ml/results/a100/results_a100_gbdt_oblivious.json)):**
  - Depth-6 tree training (`F=128`, 0 host syncs): `N=100k B=32` **2.79 ms** (**3.05x** CG, **3.87x** eager), `N=500k B=32` **7.85 ms** (**11.02x** CG, **11.09x** eager), `N=1M B=32` **13.29 ms** (**19.29x** CG, **19.30x** eager), `N=1M B=64` **13.42 ms** (**22.38x** CG, **21.05x** eager), and `N=5M B=32` **61.39 ms** (**34.44x** CG, **34.45x** eager).
  - Branchless 100-tree depth-6 inference (`F=128`): `N=100k` **155.6 us** (**57.60x** CG `8.96 ms`, **417.04x** eager) and `N=1M` **1.15 ms** (`1,153.9 us`, **20.13x** CG `23.22 ms`, **55.72x** eager; **0** PyTorch wins across all 7 cells).
- **Single-GPU A100-40GB Leaf-Wise GPU GBDT (`s64` histogram subtraction, 1 CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_gbdt_hist_leafwise.json`](../bench/ml/results/results_a100_gbdt_hist_leafwise.json)):**
  - 31-leaf (`max_depth=8`) tree training (`F=128`): `N=100k B=32` **2.70 ms** (**19.29x** CG, **21.65x** eager), `N=500k B=32` **7.50 ms** (**79.35x** CG, **79.04x** eager), `N=1M B=32` **11.93 ms** (**135.35x** CG, **135.77x** eager), `N=1M B=64` **11.56 ms** (**136.61x** CG, **136.12x** eager), and `N=5M B=32` **48.18 ms/tree** (**218.22x** CG, **218.26x** eager).
  - 100-tree 31-leaf inference (`F=128`): `N=100k` **271.0 us** (**73.60x** CG `19.95 ms`, **416.52x** eager) and `N=1M` **1,982.9 us** (**29.96x** CG `59.41 ms`, **54.46x** eager; **0** PyTorch wins across all 7 cells).
- **Single-GPU A100-40GB Multi-Task Vector-Leaf GPU GBDT (missing-value routing, 1 CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_gbdt_multitask.json`](../bench/ml/results/results_a100_gbdt_multitask.json)):**
  - Depth-6 multi-task training (`F=64`): `100k T=4` **11.81 ms** (**20.36x** CG, **20.78x** eager), `500k T=4` **48.67 ms** (**26.77x** CG), `500k T=8` **93.65 ms** (**24.58x** CG), `1M T=4` **100.27 ms** (**39.47x** CG, **40.27x** eager), and `1M T=8` **195.57 ms** (**36.03x** CG, **36.76x** eager).
  - 100-tree 8-task single-traversal inference (`F=64`): `100k` **262.8 us** (**26.81x** CG `7.05 ms`, **160.89x** eager; `3.04B` task-preds/s) and `1M` **2,697.0 us** (**11.60x** CG `31.27 ms`, **15.74x** eager; **0** PyTorch wins across all 7 cells).
- **Single-GPU A100 end-to-end RecSys training on synthetic datasets (vs offline-host PyTorch `2.17.0a0` CUDA, provisional; [results](../bench/ml/results/results_a100_recsys_realworld_e2e.json)):**
  - DLRM-V2 CTR: **8.37x** faster over three measured epochs (`30.51` vs `255.38 ms/epoch`; `logloss_diff = 2.02e-9`, `auc_diff = 0.0`).
  - Jagged HSTU: **3.49x** faster over eight measured epochs (`41.98` vs `146.61 ms/epoch`; `logloss_diff = 1.09e-8`, `ndcg10_diff = 2.22e-16`).
- **Single-GPU A100-40GB Low-Rank `DCN-V2` Cross & TensorCore `Bilinear-FM` (CUDA Graph vs PyTorch `2.17.0a0` Eager & Manual CUDAGraph, 5-run median; [`results_a100_recsys_cross.json`](../bench/ml/results/results_a100_recsys_cross.json)):**
  - Low-rank `DCN-V2` (`B=4096, L=2`, `BF16`): `D=1024, R=128` fwd **108.6 us** (**1.64x** vs CG `177.6 us`, **1.79x** vs eager), train **368.4 us** (**1.17x** vs CG `430.5 us`, **1.99x** vs eager), SiLU train **372.2 us** (**1.57x** vs CG `584.1 us`, **2.44x** vs eager), and `D=2048, R=256` train **657.3 us** (**1.44x** vs CG `949.2 us`, **1.50x** vs eager).
  - TensorCore `Bilinear-FM` (`B=4096, D=1024, R=128`): `BF16` fwd **27.2 us** (**1.46x** vs CG `39.7 us`, **3.18x** eager), `BF16` train **95.0 us** (**1.80x** vs CG `170.8 us`, **5.37x** eager), and `FP32` train **253.9 us** (**1.37x** vs CG `347.1 us`, **2.08x** eager; **0** PyTorch wins across all 7 cells).
- **Single-GPU A100-40GB Multi-Task Fused `BCE` & `Focal` Loss+Grad (CUDA Graph vs PyTorch `2.8.0+cu128` Eager & Manual CUDAGraph; [`results_a100_recsys_loss.json`](../bench/ml/results/results_a100_recsys_loss.json)):**
  - Multi-task `BCE` loss+grad: `F32 B=4096 T=7` **30.6 us** (**2.22x** vs CG `68.0 us`, **17.21x** vs eager), `BF16 B=4096 T=8` **29.3 us** (**2.94x** vs CG `86.2 us`, **19.69x** vs eager), and `F32 B=10240 T=3` **35.8 us** (**2.00x** vs CG `71.5 us`, **14.61x** vs eager).
  - Multi-task sigmoid `Focal` loss+grad: `F32 B=4096 T=7` **28.7 us** (**3.25x** vs CG `93.2 us`, **26.19x** vs eager), `BF16 B=4096 T=8` **33.4 us** (**3.35x** vs CG `112.2 us`, **28.41x** vs eager), and `F32 B=10240 T=3` **32.1 us** (**3.01x** vs CG `96.5 us`, **31.44x** vs eager; **0** PyTorch wins across all 6 cells).
- **Single-GPU A100-40GB Variable-Length Listwise Self-Attention & PMA Cross-Attention (`ALIEN_ML_PLAN_CG_PATCH=1` vs PyTorch `2.8.0+cu128`; [`results_a100_listwise_attn.json`](../bench/ml/results/results_a100_listwise_attn.json)):**
  - Short-list self-attention (`B=2048, H=4, D=64`): `15x15 BF16` fwd **97.2 us** (**1.86x** CG, **1.96x** eager) / train **379.7 us** (**1.54x** CG, **1.58x** eager); `20x20 BF16` fwd **112.3 us** (**1.87x** CG, **1.97x** eager) / train **449.8 us** (**1.35x** CG, **1.58x** eager); `20x20 F32` train **867.3 us** (**1.69x** CG, **1.71x** eager).
  - PMA cross-attention: `16x128 D=64 BF16` fwd **229.4 us** (**1.45x** CG, **1.48x** eager); `32x256 D=128 BF16` fwd **422.2 us** (**1.22x** CG, **1.24x** eager) / train **2,479.2 us** (**1.39x** CG, **1.40x** eager; **0** PyTorch wins across all 8 cells).
- **Single-GPU A100-40GB End-to-End 4-Kernel Fused RecSys Ranking Pipeline (`PLE` + 2L `DCN-V2` + `Listwise Attn TC` + 8-Task Masked `BCE` in 1 CUDA Graph; [`results_a100_recsys_e2e.json`](../bench/ml/results/results_a100_recsys_e2e.json)):**
  - Online serving (`L=20, T=8, BF16`): `B=16` **73.3 us** (`p50 87.1` / `p99 100.7 us`, **1.63x** CG, **6.80x** eager), `B=64` **85.2 us** (`751k req/s`, **1.56x** CG, **6.03x** eager), and `B=256` **145.0 us** (**1.76M req/s** / **35.3M cands/s**, **1.45x** CG, **3.47x** eager).
  - Full training step (`L=20, T=8, BF16`): `B=256` **462.9 us** (`11.06M cands/s`, **1.18x** CG, **4.07x** eager) and `B=512` **637.6 us** (`16.06M cands/s`, **1.39x** CG `883.8 us`, **3.04x** eager; **0** PyTorch wins across all 5 cells).
- **Single-GPU A100-40GB Fused Multi-Table Jagged `EmbeddingBag` & Sparse Adagrad (CUDA Graph vs PyTorch `2.8.0+cu128` `nn.ModuleList(EmbeddingBag)`; [`results_a100_recsys_sparse_emb.json`](../bench/ml/results/results_a100_recsys_sparse_emb.json)):**
  - Forward: `T=26 B=512 D=64 BF16` **20.9 us** (**6.12x** CG, **36.77x** eager), `T=26 B=4096 D=64 BF16` **59.0 us** (**7.74x** CG, **12.39x** eager), `T=64 B=1024 D=64 BF16` **31.9 us** (**15.71x** CG, **58.01x** eager), and `T=26 B=2048 D=128 F32` **143.8 us** (**3.59x** CG, **5.42x** eager).
  - Training (fwd + bwd + row-sparse Adagrad): `T=26 B=4096 D=64 BF16` **1,168.7 us** (**3.46x** CG, **6.49x** eager), `T=64 B=1024 D=64 BF16` **655.7 us** (**15.10x** CG, **26.51x** eager), and `T=26 B=2048 D=128 F32` **733.6 us** (**5.54x** CG, **10.52x** eager; **0** PyTorch wins across all 7 cells).
- **Single-GPU A100-40GB Fused Multi-Task `MMoE` Softmax Gate & Combine (CUDA Graph vs PyTorch `2.8.0+cu128` `softmax + bmm`; [`results_a100_recsys_mmoe.json`](../bench/ml/results/results_a100_recsys_mmoe.json)):**
  - Forward (`H=512`): `B=4096 T=4 E=6 BF16` **63.2 us** (**3.51x** CG, **3.59x** eager), `B=4096 T=7 E=6 BF16` **73.7 us** (**2.65x** CG, **3.15x** eager), `B=2048 T=15 E=8 BF16` **68.5 us** (**1.26x** CG, **1.32x** eager), and `B=2048 T=7 E=6 F32` **65.2 us** (**2.41x** CG, **2.44x** eager).
  - Training (`H=512`): `B=4096 T=4 E=6 BF16` **173.5 us** (**2.84x** CG, **2.93x** eager), `B=4096 T=7 E=6 BF16` **203.5 us** (**2.08x** CG, **2.27x** eager), `B=2048 T=15 E=8 BF16` **212.0 us** (**1.18x** CG, **2.04x** eager), and `B=2048 T=7 E=6 F32` **189.9 us** (**2.60x** CG, **2.69x** eager; **0** PyTorch wins across all 8 cells).
- **Single-GPU A100-40GB Full-Stack 6-Kernel Fused RecSys Pipeline (`T=26 EmbeddingBag` + `PLE` + 2L `DCN-V2` + `Listwise Attn` + `8x6 MMoE` + 8-Task `BCE` in 1 CUDA Graph; [`results_a100_recsys_fullstack.json`](../bench/ml/results_a100_recsys_fullstack.json)):**
  - Online serving (`L=20, T=26, BF16`): `B=16` **145.4 us** (`110k req/s`, **1.98x** CG, **11.57x** eager), `B=64` **211.5 us** (`303k req/s`, **1.73x** CG, **8.17x** eager), and `B=256` **423.0 us** (**605k req/s**, **1.97x** CG, **3.99x** eager).
  - Full training step (`L=20, T=26, BF16`): `B=128` **1,200.5 us** (`2.13M cands/s`, **4.23x** CG, **8.77x** eager) and `B=256` **1,969.7 us** (**2.60M cands/s**, **2.72x** CG, **6.07x** eager; **0** PyTorch wins across all 5 cells).
- **Single-GPU A100-40GB Fused FP8 `E4M3FN` Quantization, Transpose & Dequant (CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_fp8_quant_fused.json`](../bench/ml/results/results_a100_fp8_quant_fused.json)):**
  - Dual quant+transpose (`BF16 -> E4M3FN`): `4096x4096` **125.5 us** (`535 GB/s`, **5.01x** CG, **5.71x** eager), `8192x4096` **205.5 us** (`653 GB/s`, **5.92x** CG, **5.98x** eager), `4096x11008` **267.7 us** (`674 GB/s`, **6.12x** CG, **6.20x** eager), and transpose-only `4096x4096` **116.0 us** (**5.41x** CG, **5.54x** eager).
  - Rowwise, tensor & dequant: rowwise `4096x4096` **70.0 us** (`719 GB/s`, **6.57x** CG, **6.79x** eager) / `16384x1024` **107.4 us** (**4.31x** CG, **4.46x** eager), tensor `4096x4096` **101.9 us** (**4.57x** CG, **4.69x** eager), and dequant `4096x4096` **53.6 us** (**939 GB/s**, **5.16x** CG, **5.24x** eager; **0** PyTorch wins across all 8 cells).
- **Single-GPU A100-40GB Fused Residual+Bias+LayerNorm/RMSNorm+SiLU (CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_recsys_fused_ln.json`](../bench/ml/results/results_a100_recsys_fused_ln.json)):**
  - Narrow `LN+SiLU` (`BF16`): `65536x128` fwd **75.4 us** (**3.13x** CG, **3.19x** eager) / train **240.2 us** (**3.61x** CG, **4.06x** eager), `32768x256` train **238.3 us** (**2.36x** CG, **2.40x** eager), and `16384x512` train **238.4 us** (**1.78x** CG, **1.97x** eager).
  - Wide `LN/RMSNorm+SiLU` train (`BF16`): `8192x1024` **250.2 us** (**1.42x** CG, **1.63x** eager), `4096x2048` **261.2 us** (**1.24x** CG, **1.66x** eager), and `RMSNorm+SiLU` `16384x512` **226.2 us** (**5.06x** CG, **5.24x** eager; **0** PyTorch wins across all 7 cells).
- **Single-GPU A100-40GB TensorCore Fused HSTU Sequential Attention (CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_recsys_hstu.json`](../bench/ml/results/results_a100_recsys_hstu.json)):**
  - Forward (`BF16`, causal `H=4, D=64`): `L=128 B=64` **35.7 us** (**4.22x** CG, **5.59x** eager), `L=256 B=64` **76.0 us** (**9.27x** CG, **9.48x** eager), `L=512 B=32` jagged+RAB **118.1 us** (**12.81x** CG, **13.24x** eager), and `L=1024 B=16` **206.3 us** (**12.25x** CG, **12.32x** eager).
  - Full training (`O, dQ, dK, dV`, `BF16`): `L=128 B=64` **139.9 us** (**2.24x** CG, **5.70x** eager), `L=256 B=32` jagged+RAB **183.2 us** (**4.45x** CG, **4.63x** eager), `L=512 D=64 B=32` **562.3 us** (**5.06x** CG, **5.11x** eager), and `L=512 D=128 B=16` **485.4 us** (**3.16x** CG, **3.22x** eager; **0** PyTorch wins across all 8 cells).
- **Single-GPU A100-40GB Multi-Tensor Fused `AdamW` + Grad-Clip + BF16/FP8 Shadow (CUDA Graph vs PyTorch `2.8.0+cu128` `AdamW(fused=True)`; [`results_a100_recsys_adamw_fused.json`](../bench/ml/results/results_a100_recsys_adamw_fused.json)):**
  - `BF16` shadow (`5` configs): `4M` clip **142.7 us** (**1.41x** CG, **2.25x** eager), `16M` clip **448.1 us** (**1.72x** CG), `16M` no-clip **407.5 us** (**1.39x** CG), `16M` FP32-grad **480.9 us** (**1.57x** CG), and `40M` clip **1,036.6 us** (**1.65x** CG, `1,213.9 GB/s`).
  - Dual `BF16+FP8` shadow (`3` configs): `16M` **471.0 us** (**2.78x** CG, **2.84x** eager), `40M` **1,082.9 us** (**2.89x** CG & eager, `1,200.7 GB/s`), and `64M` **1,780.2 us** (**2.78x** CG, **2.80x** eager; **0** PyTorch wins across all 8 cells).
- **Single-GPU A100-40GB Fused `SwiGLU`/`GeGLU` Fwd+Bwd+Bias (CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_fused_swiglu.json`](../bench/ml/results/results_a100_fused_swiglu.json)):**
  - Forward (`BF16`): `4096x2048` **61.6 us** (**1.69x** CG), `4096x4096` **107.5 us** (**1.84x** CG), `8192x4096` + bias **181.9 us** (**3.39x** CG, **4.01x** eager, `1,106.6 GB/s`), and `GeGLU` `4096x4096` + bias **112.5 us** (**2.81x** CG).
  - Full training (`BF16`): `4096x2048` **148.8 us** (**1.82x** CG), `4096x4096` **244.9 us** (**2.14x** CG, `1,096.0 GB/s`), `8192x4096` + bias **729.5 us** (**1.98x** CG), and `GeGLU` `4096x4096` + bias **425.8 us** (**1.74x** CG; **0** PyTorch wins across all 8 cells).
- **Single-GPU A100-40GB Fused `QKV-Split` + `QK-Norm` + `RoPE` (CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_fused_qkv_rope.json`](../bench/ml/results/results_a100_fused_qkv_rope.json)):**
  - Forward (`BF16`): `Llama3-8B N=4096` **221.6 us** (**4.13x** CG), `Qwen3-8B N=4096/8192` QK-Norm **252.3 / 470.8 us** (**6.05x / 6.57x** CG), `RecSys N=8192` QK-Norm **246.9 us** (**6.20x** CG), and `Gemma3 D=256` QK-Norm **176.7 us** (**10.73x** CG, **11.09x** eager).
  - Full training (`BF16`): `Llama3-8B N=4096` **339.1 us** (**6.52x** CG), `Qwen3-8B N=4096/8192` **755.0 / 1,213.2 us** (**6.12x / 7.58x** CG), `RecSys N=8192` **592.1 us** (**7.82x** CG), and `Gemma3 D=256` **514.9 us** (**10.92x** CG, **11.24x** eager; **0** PyTorch wins across all 10 cells).
- **Single-GPU A100-40GB 9-Module Full-Stack RecSys v2 (`HSTU` + `SwiGLU` + `AdamW` in 1 CUDA Graph vs PyTorch `2.8.0+cu128`; [`results_a100_recsys_fullstack_v2.json`](../bench/ml/results_a100_recsys_fullstack_v2.json)):**
  - Serving (`L=64`): `B=16` **218.0 us** (`73.4k req/s`, **1.85x** CG, **5.07x** eager), `B=64` **409.1 us** (`156.4k req/s`, **1.82x** CG, **2.68x** eager), and `B=128` **588.0 us** (`217.7k req/s`, **2.13x** CG, **2.27x** eager).
  - Full training (`L=64` + fused AdamW): `B=32` **1,235.2 us** (`1.66M cands/s`, **1.43x** CG, **4.27x** eager) and `B=64` **2,033.4 us** (`2.01M cands/s`, **1.35x** CG, **2.80x** eager; **0** PyTorch wins across all 5 cells).
- **Certified H100 (`sm_90a`) and A100-80GB (`sm_80`) full-stack RecSys and oblivious GBDT (`17` cells per GPU vs public PyPI PyTorch `2.11.0+cu128`; [design](designs/ml/alien-p1b-recsys-gbdt-sm90a-design.md)):**
  - **At a Glance (unrounded geometric mean vs the fastest successful measured PyTorch `2.11.0+cu128` arm per cell across Eager, Manual CUDA Graph, and `torch.compile + CUDAGraph`; `allow_tf32 = False`, `CG_PATCH = 0`, aligned timed trajectories):**
    - H100 (`sm_90a`, 95 GiB usable, 132 SMs): **2.6070x** faster over `16/17` wins (**0.726x-26.450x** per cell).
      - 6-kernel pipeline: **1.4159x** (`5/5` wins, all 14/14 parameter gradients verified on non-uniform weights).
      - 9-module pipeline: **1.2512x** (`5/5` wins, true `BSHD <-> BHSD` HSTU permutes, BF16 TensorCore HSTU in PyTorch, all 17/17 parameter gradients + pure out-of-place AdamW verified over aligned `t=0 -> t=40` steps).
      - Oblivious GBDT: **6.8111x** (`6/7` wins; eager plan on train over aligned `preds = -1.5` window with `feats_exact=true`/`bins_exact=true`; CUDA Graph on infer vs unchunked all-100-trees PyTorch on non-constant metadata, where PyTorch wins `N=100k` at `0.726x`). The `10` pipeline cells alone average **1.3310x** (`10/10` wins).
    - A100-80GB (`sm_80`, 79 GiB usable / 80 GB nominal, 108 SMs): **2.6303x** faster over `17/17` wins (**1.070x-22.023x** per cell; `1.3692x` `5/5`, `1.2672x` `5/5` clock-locked at `1410 MHz` per cell across all 3x2 rounds on both sides with `B=32` train `1.112x`, and `7.0649x` `7/7` by suite; `10` pipeline cells average **1.3172x** `10/10`).
  - **Evidence and scope:**
    - Raw H100 JSON: [6-kernel](../bench/ml/recsys/results_h100_recsys_fullstack.json), [9-module](../bench/ml/recsys/results_h100_recsys_fullstack_v2.json), [GBDT](../bench/ml/recsys/results_h100_gbdt_oblivious.json).
    - Raw A100-80GB JSON: [6-kernel](../bench/ml/recsys/results_a100_80gb_recsys_fullstack.json), [9-module](../bench/ml/recsys/results_a100_80gb_recsys_fullstack_v2.json), [GBDT](../bench/ml/recsys/results_a100_80gb_gbdt_oblivious.json).
    - Reproducible runner & reducer: [`bench/ml/recsys/bench_p1b_abba_cert.py`](../bench/ml/recsys/bench_p1b_abba_cert.py) (3 paired interleaved rounds `A1-B1-B2-A2-A3-B3`, live `cg_patch = 0` verified across all 3 rounds on every cell, symmetric 500-iter `4096x4096` BF16 clock stabilization locking A100 at `1410 MHz` with per-cell SM clocks sampled directly after each timed cell on `fs2`, requires `>= 2` unthrottled CPU cores for lock-free IPC, `active_handles = 0`, strict fail-closed Round-1 parity verified on every cell; H100 JSONs retain their prior capture hashes and were not re-measured in the A100 fused-kernel update; superseded stalled remote H100 runs disclosed in the design doc).
    - Training rows omit `alien_p50_us`/`alien_p99_us` (only serve cells sample per-iteration tail latency).
    - These PyPI `2.11.0+cu128` scorecards are separate from the historical A100-40GB / PyTorch `2.8.0+cu128` JSONs (`bench/ml/results_a100_*.json`) rendered by [`gen-recsys-svgs.aln`](../tools/scripts/gen-recsys-svgs.aln) in the `ml-recsys-full-*`, `ml-recsys-full2-*`, and `ml-tabular-{5,6}` charts below, and from the unified 15-cell P1-B Batch-2B composed pipeline suite above (`bench/ml/results/results_{a100,h100}_recsys_{e2e,fullstack,fullstack_v2}*.json`, [Batch-2B design](designs/ml/alien-p1b-b2b-pure-aln-design.md), which replaces the 7 legacy `bench/ml/results/` scorecards). Both suites share the same Pure-Alien kernel modules; key methodological differences are fused `LT_GEMM_ACC` vs `LT_GEMM` + separate add, default attention with boolean mask vs `aten._scaled_dot_product_efficient_attention` with prebuilt mask on the 6-kernel cells, host clock over 3 paired rounds vs CUDA events over 6 alternating rounds, plus full 14/14 and 17/17 parameter differentiation, true `BSHD <-> BHSD` HSTU permutes, and in-place AdamW (resets via `COPY_INTO` back to `t=0` before timing) on A100 here vs matched partial backward subset, synthetic BHLD-reinterpreted HSTU, and in-place AdamW on both sides in Batch-2B (e.g., A100 `fullstack_serve_b16` `1.410x` WIN here vs `1.147x` WIN in Batch-2B; H100 `fullstack_serve_b16` `1.091x` WIN here vs `0.850x` Active WIP in Batch-2B; H100 `fullstack_v2_serve_b16` `1.067x` WIN here vs `0.960x` Active WIP in Batch-2B; A100 `fullstack_v2_train_b32` `1.112x` WIN here vs `1.077x` WIN in Batch-2B).
  - **6-kernel pipeline (`L=20`, `26` tables, `8` tasks, `BF16`; baseline is fastest measured PyTorch `2.11.0+cu128` arm):**
    - Serve `B=16`: H100 **55.48 us** vs `60.55 us` (**1.091x**); A100-80GB **92.50 us** vs `130.46 us` (**1.410x**).
    - Serve `B=64`: H100 **68.09 us** vs `102.06 us` (**1.499x**); A100-80GB **140.58 us** vs `204.77 us` (**1.457x**).
    - Serve `B=256`: H100 **147.40 us** vs `261.93 us` (**1.777x**); A100-80GB **297.52 us** vs `561.96 us` (**1.889x**).
    - Train `B=128`: H100 **619.58 us** vs `843.26 us` (**1.361x**); A100-80GB **1,183.33 us** vs `1,370.84 us` (**1.158x**).
    - Train `B=256`: H100 **901.42 us** vs `1,296.55 us` (**1.438x**); A100-80GB **1,868.04 us** vs `1,999.63 us` (**1.070x**).
  - **9-module pipeline (`L=64`, true `BSHD <-> BHSD` HSTU + SwiGLU, in-place AdamW in A100 training / out-of-place in retained H100 capture over aligned `t=0 -> t=40`, `BF16`):**
    - Serve `B=16`: H100 **92.88 us** vs `99.13 us` (**1.067x**); A100-80GB **158.52 us** vs `195.99 us` (**1.236x**).
    - Serve `B=64`: H100 **166.66 us** vs `227.00 us` (**1.362x**); A100-80GB **318.59 us** vs `426.81 us` (**1.340x**).
    - Serve `B=128`: H100 **256.00 us** vs `398.40 us` (**1.556x**); A100-80GB **517.82 us** vs `746.09 us` (**1.441x**).
    - Train `B=32`: H100 **770.75 us** vs `810.65 us` (**1.052x**); A100-80GB **1,086.28 us** vs `1,207.82 us` (**1.112x**).
    - Train `B=64`: H100 **994.70 us** vs `1,281.85 us` (**1.289x**); A100-80GB **1,610.85 us** vs `1,983.32 us` (**1.231x**).
  - **Oblivious GBDT (`F=128`, depth `6`; Alien trains with eager plan `cgraph=0` over aligned `preds = -1.5` window and infers with CUDA Graph `cgraph=1`):**
    - Train `N=100k, B=32`: H100 **0.92 ms** vs `4.03 ms` (**4.396x**); A100-80GB **1.65 ms** vs `9.05 ms` (**5.481x**).
    - Train `N=500k, B=32`: H100 **3.36 ms** vs `42.82 ms` (**12.743x**); A100-80GB **6.13 ms** vs `68.56 ms` (**11.176x**).
    - Train `N=1M, B=32`: H100 **6.06 ms** vs `126.58 ms` (**20.874x**); A100-80GB **10.05 ms** vs `188.10 ms` (**18.721x**).
    - Train `N=5M, B=32`: H100 **27.80 ms** vs `735.20 ms` (**26.450x**); A100-80GB **46.10 ms** vs `1,015.28 ms` (**22.023x**).
    - Train `N=1M, B=64`: H100 **6.38 ms** vs `147.13 ms` (**23.062x**); A100-80GB **10.85 ms** vs `221.32 ms` (**20.405x**).
    - Infer `100` trees `N=100k`: H100 **78.61 us** vs `57.04 us` (**0.726x**, PyTorch wins); A100-80GB **90.38 us** vs `108.28 us` (**1.198x**).
    - Infer `100` trees `N=1M`: H100 **377.04 us** vs `495.38 us` (**1.314x**); A100-80GB **630.18 us** vs `896.66 us` (**1.423x**).
- **Provisional H100 (`sm_90a`) and A100 (`sm_80`) tabular, leaf-wise GBDT and multi-task GBDT (`7` cells per suite and GPU vs PyTorch `2.17.0a0`; [design](designs/ml/alien-p1b-tabular-gbdt-sm90a-design.md)):**
  - **At a Glance (geometric mean vs the fastest PyTorch arm in each cell; three separate suites, not one combined score):**
    - Tabular `PLE` / `NODE`:
      - H100: **1.55x** faster (**1.25x-1.95x** per cell)
      - A100: **2.53x** faster (**1.09x-9.49x** per cell)
    - Leaf-wise GBDT:
      - H100: **34.66x** faster (**3.83x-200.44x** per cell)
      - A100: **27.16x** faster (**1.91x-134.28x** per cell)
    - Multi-task GBDT:
      - H100: **12.08x** faster (**7.12x-20.40x** per cell)
      - A100: **10.67x** faster (**6.16x-16.48x** per cell)
  - **Evidence:**
    - Raw data for both GPUs: [tabular](../bench/ml/results/h100/results_h100_tabular.json), [leaf-wise](../bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json) and [multi-task](../bench/ml/results/h100/results_h100_gbdt_multitask.json) JSON.
    - Hardware: H100 with `95 GiB` and A100 (PG509-210) with `79 GiB`, both on PyTorch `2.17.0a0` with CUDA `13.3.0`.
    - Each latency is the median of three interleaved ABBA rounds. Speedups are recomputed from the recorded medians on both GPUs.
    - The fastest PyTorch arm is chosen per cell from eager, manual CUDA Graph and `torch.compile` + CUDA Graph. It is `torch.compile` + CUDA Graph unless a line below says otherwise.
    - All three PyTorch arms are checked in, with an `--abba-elf` runner per suite:
      - Tabular: [Alien](../bench/ml/recsys/bench_a100_tabular.aln), [PyTorch](../bench/ml/recsys/bench_a100_tabular_pt.py)
      - Leaf-wise: [Alien](../bench/ml/recsys/bench_a100_gbdt_hist_leafwise.aln), [PyTorch](../bench/ml/recsys/bench_a100_gbdt_hist_leafwise_pt.py)
      - Multi-task: [Alien](../bench/ml/recsys/bench_a100_gbdt_multitask.aln), [PyTorch](../bench/ml/recsys/bench_a100_gbdt_multitask_pt.py)
    - Exact build and run commands are in each JSON file's `provenance` block.
  - **Inputs and parity:**
    - Both GBDT suites generate the same hashed `u8` bins and labels in each arm. Inference uses the same synthetic trees.
    - Before timing, the GBDT harnesses compare the first training tree's root split against an untimed eager PyTorch reference in all `10` training workloads.
    - They also compare the first four outputs in all `14` GBDT workloads (task `0` only for multi-task), not the independently timed compiled arm.
    - The JSON provenance notes report maximum sampled differences of `2.98e-8` for leaf-wise and `5.96e-8` for multi-task. The files do not preserve the per-GPU parity samples.
    - The tabular suite uses matching shapes and constant-filled inputs, but its harness has no output parity check. A separate [certification test](../tests/ml/recsys/cuda_layers/m46_p1b_tabular_gbdt_sm90a_cert_test.aln) covers the kernels.
  - **Limits:**
    - PyTorch `2.17.0a0` is an alpha build with no verified public PyPI wheel. All `42` results stay provisional until rerun on a pinned public wheel.
    - The GBDT baselines are hand-written PyTorch implementations, not XGBoost, LightGBM or CatBoost.
    - The JSON files hold medians only, with no per-round samples or source commit. The runner writes one file per GPU; the step that merged both GPUs is not checked in.
    - Timed GBDT training keeps boosting from earlier trees. Warm-up and iteration counts differ between Alien and PyTorch, so later trees can differ.
    - `PLE` adds separately timed Alien forward and backward plans. PyTorch times both in one step.
    - A100 `PLE` `FP32` is near parity: the JSON notes about `1.0x-1.1x` across repeated runs.
    - The two large A100 `PLE` `BF16` ratios are against manual CUDA Graph because `torch.compile` was slower there (`1.09 ms` and `1.10 ms`).
    - No charts cover these files. The `ml-tabular-{1,2,7,8,9,10}` charts below use the separate A100-40GB / PyTorch `2.8.0+cu128` captures. Do not mix the two sets of ratios.
  - **Tabular (`PLE`: `B=4096`, `D_in=128`, `K=8`, forward + backward; `Flash-NODE`: `B=2048`, `D_in=259`, `M=160`, depth `6`; `NODE`: `B=4096`, `D_in=256`, `M=128`, depth `6`):**
    - `PLE` `FP32`:
      - H100: **46.6 us** vs `58.0 us`, **1.25x** faster
      - A100: **86.8 us** vs `94.3 us`, **1.09x** faster
    - `PLE` `BF16`:
      - H100: **47.0 us** vs `65.4 us`, **1.39x** faster
      - A100: **70.7 us** vs `633.9 us` (manual CUDA Graph), **8.96x** faster
    - `PLE` `BF16` with zero/one atoms:
      - H100: **49.7 us** vs `68.9 us`, **1.39x** faster
      - A100: **71.2 us** vs `675.7 us` (manual CUDA Graph), **9.49x** faster
    - `Flash-NODE` `FP32` + AdamW:
      - H100: **385.9 us** vs `584.2 us`, **1.51x** faster
      - A100: **715.4 us** vs `994.8 us`, **1.39x** faster
    - `Flash-NODE` `TF32` + AdamW:
      - H100: **337.6 us** vs `550.5 us`, **1.63x** faster
      - A100: **574.9 us** vs `875.6 us`, **1.52x** faster
    - `Flash-NODE` `BF16`, no optimizer:
      - H100: **318.7 us** vs `622.6 us`, **1.95x** faster
      - A100: **542.6 us** vs `1.04 ms`, **1.92x** faster
    - `NODE` `BF16`, no optimizer:
      - H100: **501.6 us** vs `915.7 us`, **1.83x** faster
      - A100: **836.9 us** vs `1.46 ms`, **1.75x** faster
  - **Leaf-wise GBDT (`F=128`, up to `31` leaves and depth `8`):**
    - Train one tree, `N=100k`, `32` bins:
      - H100: **2.08 ms** vs `31.94 ms`, **15.38x** faster
      - A100: **3.17 ms** vs `50.52 ms`, **15.94x** faster
    - Train one tree, `N=500k`, `32` bins:
      - H100: **5.63 ms** vs `390.85 ms`, **69.46x** faster
      - A100: **10.03 ms** vs `587.27 ms`, **58.54x** faster
    - Train one tree, `N=1M`, `32` bins:
      - H100: **8.54 ms** vs `1,131.1 ms`, **132.43x** faster
      - A100: **16.42 ms** vs `1,613.1 ms`, **98.22x** faster
    - Train one tree, `N=1M`, `64` bins:
      - H100: **8.68 ms** vs `1,001.5 ms`, **115.41x** faster
      - A100: **16.18 ms** vs `1,571.3 ms`, **97.09x** faster
    - Train one tree, `N=5M`, `32` bins:
      - H100: **40.97 ms** vs `8,212.1 ms`, **200.44x** faster
      - A100: **78.24 ms** vs `10,505.9 ms`, **134.28x** faster
    - Infer `100` trees, `N=100k`:
      - H100: **153.5 us** vs `735.9 us`, **4.79x** faster
      - A100: **205.1 us** vs `981.3 us`, **4.78x** faster
    - Infer `100` trees, `N=1M`:
      - H100: **792.4 us** vs `3.03 ms`, **3.83x** faster
      - A100: **2.46 ms** vs `4.69 ms`, **1.91x** faster
  - **Multi-task GBDT (`F=64`, `32` bins, depth `6`, missing-value routing in training):**
    - Train one tree, `N=100k`, `4` tasks:
      - H100: **2.56 ms** vs `24.82 ms`, **9.70x** faster
      - A100: **4.22 ms** vs `38.97 ms`, **9.23x** faster
    - Train one tree, `N=500k`, `4` tasks:
      - H100: **10.19 ms** vs `158.40 ms` (manual CUDA Graph), **15.55x** faster
      - A100: **16.32 ms** vs `234.91 ms` (manual CUDA Graph), **14.39x** faster
    - Train one tree, `N=500k`, `8` tasks:
      - H100: **19.52 ms** vs `250.68 ms`, **12.84x** faster
      - A100: **32.04 ms** vs `381.53 ms`, **11.91x** faster
    - Train one tree, `N=1M`, `4` tasks:
      - H100: **19.12 ms** vs `390.07 ms`, **20.40x** faster
      - A100: **31.64 ms** vs `521.31 ms`, **16.48x** faster
    - Train one tree, `N=1M`, `8` tasks:
      - H100: **37.07 ms** vs `635.76 ms`, **17.15x** faster
      - A100: **61.51 ms** vs `863.86 ms`, **14.04x** faster
    - Infer `100` trees, `N=100k`, `8` tasks:
      - H100: **118.5 us** vs `924.4 us`, **7.80x** faster
      - A100: **218.5 us** vs `1.35 ms`, **6.16x** faster
    - Infer `100` trees, `N=1M`, `8` tasks:
      - H100: **942.9 us** vs `6.71 ms`, **7.12x** faster
      - A100: **1.62 ms** vs `11.34 ms`, **6.99x** faster

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-1-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-1-light.svg" alt="A100-40GB: Fused GPU PLE (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-2-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-2-light.svg" alt="A100-40GB: Flash-NODE Trees (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-3-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-3-light.svg" alt="A100-40GB: Low-Rank DCN-V2 (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-4-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-4-light.svg" alt="A100-40GB: Bilinear-FM Cross (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-5-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-5-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-5-light.svg" alt="A100-40GB: GBDT Train (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-6-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-6-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-6-light.svg" alt="A100-40GB: GBDT Infer (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-7-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-7-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-7-light.svg" alt="A100-40GB: Leaf GBDT Train (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-8-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-8-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-8-light.svg" alt="A100-40GB: Leaf GBDT Infer (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-9-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-9-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-9-light.svg" alt="A100-40GB: MT-GBDT Train (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/tabular/ml-tabular-10-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/tabular/ml-tabular-10-light.svg"><img src="assets/bench/ml/tabular/ml-tabular-10-light.svg" alt="A100-40GB: MT-GBDT Infer (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-loss-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-loss-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-loss-1-light.svg" alt="A100-40GB: Fused BCE Loss (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-loss-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-loss-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-loss-2-light.svg" alt="A100-40GB: Fused Focal Loss (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-attn-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-attn-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-attn-1-light.svg" alt="A100-40GB: Short-List Attn (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-attn-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-attn-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-attn-2-light.svg" alt="A100-40GB: PMA Cross-Attn (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-e2e-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-e2e-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-e2e-1-light.svg" alt="A100-40GB: E2E RecSys Serve (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-e2e-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-e2e-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-e2e-2-light.svg" alt="A100-40GB: E2E RecSys Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-emb-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-emb-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-emb-1-light.svg" alt="A100-40GB: Sparse Emb Fwd (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-emb-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-emb-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-emb-2-light.svg" alt="A100-40GB: Sparse Emb Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-mmoe-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-mmoe-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-mmoe-1-light.svg" alt="A100-40GB: MMoE Gate Fwd (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-mmoe-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-mmoe-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-mmoe-2-light.svg" alt="A100-40GB: MMoE Gate Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-full-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-full-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-full-1-light.svg" alt="A100-40GB: 6-Kernel Serve (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-full-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-full-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-full-2-light.svg" alt="A100-40GB: 6-Kernel Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-full2-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-full2-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-full2-1-light.svg" alt="A100-40GB: 9-Mod Serve (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-full2-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-full2-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-full2-2-light.svg" alt="A100-40GB: 9-Mod Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-fp8-quant-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-fp8-quant-1-light.svg"><img src="assets/bench/ml/ml-fp8-quant-1-light.svg" alt="A100-40GB: FP8 Dual Quant (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-fp8-quant-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-fp8-quant-2-light.svg"><img src="assets/bench/ml/ml-fp8-quant-2-light.svg" alt="A100-40GB: FP8 Quant/Deq (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-ln-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-ln-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-ln-1-light.svg" alt="A100-40GB: Fused LN Narrow (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-ln-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-ln-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-ln-2-light.svg" alt="A100-40GB: Fused LN/RMS (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-hstu-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-hstu-1-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-hstu-1-light.svg" alt="A100-40GB: HSTU Attn Fwd (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/recsys/ml-recsys-hstu-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/recsys/ml-recsys-hstu-2-light.svg"><img src="assets/bench/ml/recsys/ml-recsys-hstu-2-light.svg" alt="A100-40GB: HSTU Attn Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-adamw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-adamw-1-light.svg"><img src="assets/bench/ml/ml-adamw-1-light.svg" alt="A100-40GB: AdamW BF16 (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-adamw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-adamw-2-light.svg"><img src="assets/bench/ml/ml-adamw-2-light.svg" alt="A100-40GB: AdamW BF16+FP8 (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-swiglu-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-swiglu-1-light.svg"><img src="assets/bench/ml/ml-swiglu-1-light.svg" alt="A100-40GB: SwiGLU Fwd (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-swiglu-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-swiglu-2-light.svg"><img src="assets/bench/ml/ml-swiglu-2-light.svg" alt="A100-40GB: SwiGLU Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-qkv-rope-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-qkv-rope-1-light.svg"><img src="assets/bench/ml/ml-qkv-rope-1-light.svg" alt="A100-40GB: QKV+RoPE Fwd (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-qkv-rope-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-qkv-rope-2-light.svg"><img src="assets/bench/ml/ml-qkv-rope-2-light.svg" alt="A100-40GB: QKV+RoPE Train (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-h100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-h100-1-light.svg"><img src="assets/bench/ml/ml-h100-1-light.svg" alt="2xH100 NV18: 70B TP2 Decode (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-h100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-h100-2-light.svg"><img src="assets/bench/ml/ml-h100-2-light.svg" alt="2xH100 NV18: 8B FSDP2 Train (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-b300-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-b300-1-light.svg"><img src="assets/bench/ml/ml-b300-1-light.svg" alt="1xB300 288GB: 70B/405B (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-b300-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-b300-2-light.svg"><img src="assets/bench/ml/ml-b300-2-light.svg" alt="4xB300 NVLink-5: TP4/DP4 (ms)" width="390"></picture>
</p>

### 5.6 AlienTrain-GPU Dual-Arch (H100 `sm_90a` + A100 `sm_80`) & Zero-Cost OpenTelemetry (`bench/otel`)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-train-h100-fp8-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-train-h100-fp8-light.svg"><img src="assets/bench/ml/ml-train-h100-fp8-light.svg" alt="AlienTrain-GPU H100 FP8 (sm_90a): 5/5 #1 vs PyTorch + torchao Float8" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-train-h100-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-train-h100-light.svg"><img src="assets/bench/ml/ml-train-h100-light.svg" alt="AlienTrain-GPU H100 (sm_90a): 5/5 #1 Throughput vs PyTorch" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-train-a100-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-train-a100-light.svg"><img src="assets/bench/ml/ml-train-a100-light.svg" alt="AlienTrain-GPU A100 (sm_80): Training and RL vs PyTorch" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/otel/otel-bench-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/otel/otel-bench-light.svg"><img src="assets/bench/otel/otel-bench-light.svg" alt="Alien OpenTelemetry Benchmarks vs C++ and Go" width="390"></picture>
</p>

- **AlienTrain-GPU ([`alien-train-gpu-design.md`](designs/ml/alien-train-gpu-design.md),
  [`results_h100_fp8.json`](../bench/ml/train/results_h100_fp8.json),
  [`results_h100.json`](../bench/ml/train/results_h100.json),
  [`results.json`](../bench/ml/train/results.json)):** Pre-port CUDA C++ baseline (`cb214b2483`) measured
  `5/5 #1` on NVIDIA H100 `sm_90a` Native FP8 (**1.085x-1.200x** vs
  `PyTorch 2.17 + torchao Float8 + torch.compile`, up to **+37.1%** over H100 BF16, **5/5 lower VRAM**,
  **18.2x-187.5x** faster cold start), `5/5 #1` on H100 BF16 (**1.006x-1.096x**, up to **-14.44 GiB** VRAM),
  and **1.009x-1.085x** across 4/5 workloads (`0.997x` on W1-none, up to **-14.91 GiB** NVML VRAM) on A100
  `sm_80`, with `77/77` Lean 4 proofs (`make verify-train`). The current Pure-Alien host+PTX engine retires
  all `7` `.cu`/`.cuh` files into `102/102` zero-spill Pure-Alien PTX kernel-arch builds (`60` kernels),
  measuring `0.990x-1.004x` on 3-block interleaved H100 BF16 ABBA across W1-W4 and `0.986x` on H100 FP8 W1
  against the pinned pre-port CUDA C++ binary (full multi-arm PyTorch/torchao JSON refresh tracked as
  follow-up).
- **OpenTelemetry ([guide](otel.md), [full results](../bench/otel/README.md),
  [`results.json`](../bench/otel/results.json); median of 5 runs):**
  - **Disabled tracing:** `1.14x` faster than C++ and `1.15x` faster than Go, tied with Rust.
  - **Disabled binary-size delta:** `0 B`.
  - **SDK disabled:** `1.20x` faster than C++ and `2.25x` faster than Go. Alien's earlier `0.70 ns/span` did not
    reproduce; it now measures `1.73` (Active WIP).
  - **Sampled out:** `1.15x` faster than C++. The `1.03x` lead over Go is too close to call.
  - **Lossless, one producer:** `1.37x` faster than Go. The `1.02x` lead over C++ is too close to call.
  - **Lossless, eight producers:** `1.42x` faster than Go, each at its own fastest lossless pace. The `1.02x` lead
    over C++ is too close to call.
  - **Matched load, eight producers:** Alien and C++ kept up in all five trials. Go dropped spans in four of five,
    so it has no valid timing.
  - **Full ring:** `1.16x` faster than C++ and `2.00x` faster than Go.
  - **W3C round trip (Active WIP):** `1.3%` slower than C++ and `1.76x` faster than Go.
  - **OTLP batch encode:** `1.66x` faster than C++ and `4.00x` faster than Go. C++ took `37.03 us`, up from `27.92`
    in the previous capture; against that figure the lead is `1.25x`.
  - **HTTP throughput, tracing off:** `1.34x` C++ and `2.03x` Go.
  - **HTTP throughput, 1% sampling:** `1.11x` C++ and `1.74x` Go.
  - **HTTP throughput, 100% sampling:** `1.66x` Go. The `1.046x` lead over C++ is just below the `1.05x` clear-win threshold.
  - **HTTP p50 (Active WIP):** higher than C++ in all three modes.
  - **HTTP p99 at 100% sampling (Active WIP):** higher than C++.
  - **Parked-actor memory:** `3.81x` less than Go.
  - **Actor wake time (Active WIP):** `1.09x` faster than Go in this run, but slower than Go's previous result.
  - **Open-span total memory:** `1.14x` less than Go.
  - **Open-span added memory (Active WIP):** `3.02 KiB` per span vs `2.79 KiB` for Go.
  - **Open-span resume time:** `1.24x` faster than Go.
  - **Lean 4 proofs:** **214** public (**249** total), checked by `make verify-otel`.
  - **Slower rivals:** many C++ and Go results are 16-66% slower than in the previous capture. The previous C++ HTTP
    throughput was above Alien's current result in all three modes ([prior figures](../bench/otel/README.md#how-to-read-this-run)).
  - **CPU budget:** the HTTP server and load generator each had 8 logical CPUs (4 physical cores with SMT).

### Stack Charts: NVIDIA A100 GPU, AlienDB, AlienWeb & AlienDW

In addition to the core language, concurrency, and CPU ML charts above, `update-bench-docs.aln` renders four linear-scale stack charts directly from checked-in benchmark JSONs:

- **Alien-ML on NVIDIA A100-80GB & 4xA100-40GB** ([single-GPU JSON](../bench/ml/results/results_a100_infer.json), [multi-GPU JSON](../bench/ml/results/results_a100_multigpu.json), [ML Internals](internals/ml-internals.md#nvidia-a100-gpu-stack-1380-0-spill-ptx-kernels)):

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-a100-1-light.svg"><img src="assets/bench/ml/ml-a100-1-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-a100-2-light.svg"><img src="assets/bench/ml/ml-a100-2-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Prefill S=512 (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-a100-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-a100-3-light.svg"><img src="assets/bench/ml/ml-a100-3-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Batched Decode B=8 (ms/step)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml/ml-a100-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml/ml-a100-4-light.svg"><img src="assets/bench/ml/ml-a100-4-light.svg" alt="Alien-ML 4xA100: Multi-GPU TP and FSDP Training (ms)" width="390"></picture>
</p>

- **AlienDB vs. 6 Open-Source Databases** ([raw JSON](../bench/db/results.json),
  [AlienDB Internals](internals/db-internals.md#11-head-to-head-benchmarks-7-databases--mobile-hardware),
  [AlienDB Mobile results](../bench/db_mobile/results.json),
  [R2 mmap JSON](../bench/db_mobile/results_r2_mmap.json),
  [R2 vector JSON](../bench/db_mobile/results_r2_vector.json),
  [W3/W4 JSON](../bench/db_mobile/results_w3w4.json),
  [W7 vector JSON](../bench/db_mobile/results_w7_vector.json),
  [sizes JSON](../bench/db_mobile/results_sizes.json), [seal JSON](../bench/db_mobile/results_seal.json),
  [AlienDB Mobile Guide](db-mobile.md)):
  - **AlienDB Mobile (`-O1` profile gz9 footprints, `0` dead runtime leaks):** `local` **144.3 KiB** Wasm32 / **344.5 KiB** AArch64; `core` **184.1 KiB** Wasm32 / **436.9 KiB** AArch64; `search` **242.0 KiB** Wasm32 / **557.5 KiB** AArch64; `full` **301.0 KiB** Wasm32 / **680.2 KiB** AArch64.
  - **AlienDB Mobile vs SQLite3 `3.34.1` WAL+FTS5 (`100k` docs, `8,000` keystrokes, exact parity):**
    - Matched search, bulk load & batch (`results.json`):
      - Bulk load **1.29 s** (`1,294.36 ms`, **6.34x** vs `8.21 s`), 1-2 char match-set **4.03 / 41.49 us** p50/p99 (**19.5x / 4.8x**), 3+ char match-set **1.82 / 31.42 us** (**29.8x / 5.2x**), static-rank 1-2 char **0.75 / 1.27 us** (**18,324x / 16,048x**), 50-row range **2.88 us** (**2.67x**), 1k-row update **0.43 ms** (**63.2x**), and zero-copy `search-seg-open-view` **1.24 ms** (vs SQLite3 `0.738 ms`, full ADMF CRC32C vs unverified page-1 read).
      - Separately ranked product BM25 arm (different ranking semantics, no "faster than" claim): Alien **8.80 / 113.86 us** p50/p99 vs SQLite3 FTS5 `309.12 / 54,778.21 us`.
    - POSIX `mmap` zero-copy reopen & `ADMS v2` block-CRC lazy open (`results_r2_mmap.json`, 7 interleaved trials/arm, isolated reopen):
      - Warm cache, 100k rows: Alien opens in `0.597 ms` vs SQLite3 `0.614-0.621 ms`. Including reads changes the ranking (Active WIP):
        - Open and first query: `0.657 ms` vs `0.635-0.638 ms`.
        - First 100 queries: `1.241 ms` vs `0.420-0.524 ms`. Repeating after block verification takes `0.150 ms` in Alien.
        - Total: `1.901 ms` vs `1.028-1.156 ms`.
      - Evicted cache, 100k rows (`mincore_res=0`). SQLite3 times below use `mmap=0` and `mmap=512m`, respectively:
        - Open: `1.173 ms` vs `1.014 ms` and `1.001 ms` (Active WIP).
        - Open and first query: `1.835 ms` vs `1.868 ms` and `2.840 ms`.
        - First 100 queries: `4.055 ms` vs `16.589 ms` and `1.843 ms` (Active WIP vs mapped SQLite3).
        - Total: `5.813 ms` vs `18.403 ms` and `4.683 ms` (Active WIP vs mapped SQLite3).
      - `100k` search `mmap` reopen (cross-semantics per `ranking_note`: Alien reads precomputed static-rank `ADMF`; SQLite3 FTS5 joins docs and sorts by `score DESC`): warm `open` **2.677 ms** / `q100` **1.370 ms** (`996 KiB` anon); evicted `open` **9.090 ms** / `q100` **1.346 ms**.
    - Durable POSIX WAL, sync & encryption (`results_w3w4.json` `durability=full` `mmap=64M`,
      `results_seal.json`): leads SQLite3 WAL on all 4 steady-state OLTP workloads (W3 PK read **0.39 us**
      p50 / `1.73M ops/s` = **3.97x** faster p50 and **3.07x** throughput vs SQLite3 `1.55 us` /
      `563k ops/s`, 50-row range **5.87 us** = **1.71x** faster p50 and **1.74x** throughput vs `10.05 us`,
      single-row commit **0.323 ms** p50 / **2,598 ops/s** = **1.43x** faster p50 and **1.33x** throughput
      vs `0.461 ms` / `1,949 ops/s`, 1k-row batch commit **1.618 ms** / `617.9k rows/s` = **1.15x** vs
      `1.855 ms`), while `10k` seed (`18.608` vs `14.944 ms`) and warm lazy reopen (`0.573` vs `0.418 ms`)
      are Active WIP (optimization in progress); `10k`-row `ADMC` W4 sync **64.72 ms**
      (`154.5k diff-rows/s`), `16.6 MiB` W3 VmHWM, and `ADME v1` **1,466.1 / 1,505.1 / 3,988.2 MB/s**
      seal/open/64 KiB chunk.
    - Persistent HNSW vector & hybrid RRF (`results_w7_vector.json`, `ADMH-v1`, 10k vectors, bit-identical
      reopen; exact brute-force and approximate HNSW ANN reported separately):
      - `dim=128`: HNSW ANN **0.102 ms** p50 (`6,172 QPS`, `99.4%` Recall@10); Alien exact brute-force **0.131 ms** / `7,114 QPS` beats C11+SQLite3 exact `0.162 ms` / `5,964 QPS` (`1.24x`); file reopen **2.816 ms** (**3.51x** vs `9.885 ms`, `183.2x` vs rebuild); hybrid RRF **0.157 ms**.
      - `dim=384`: HNSW ANN **0.203 ms** p50 (`4,784 QPS`, `99.0%` Recall@10); Alien exact brute-force `0.628 ms` / `1,618 QPS` vs C11+SQLite3 exact `0.590 ms` / `1,697 QPS`; file reopen **5.275 ms** (**3.35x** vs `17.684 ms`, `193.6x` vs rebuild); hybrid RRF **0.221 ms**.
    - Zero-copy POSIX `mmap` `VectorSegView` (`results_r2_vector.json`, `16.6 MB` `ADMH v1`, exact parity
      `35255dbef3a849b2`): warm reopen **2.036 ms** (**10.5x** faster than `21.301 ms` `admv_heap`; certified arm open `3.402 ms`) at
      **2,200 KiB** open dirty anon RAM (**28.7x** lower than `63,040 KiB` `admv_heap` open anon), and
      certified SIMD mode (`ADM_VEC_IMPORT_CERTIFY_LANES`, 4-row AVX2+FMA / NEON `ext-bytes-f32-dot-batch` +
      exact scalar `f64` top-k rescore) hits **0.097 ms** p50 / **0.141 ms** p99 ANN (`99.2%` Recall@10,
      `2,732 KiB` anon RAM, **7.52x** faster than uncertified scalar `0.729 ms`, matching in-process
      `admv_heap` `0.096 ms` p50 / `0.151 ms` p99 across the C-host pthread RPC boundary).
    - Proven hardware/language-design ceilings: isolated lazy reopen `VmHWM` (`5.04 MiB` / `5,156 KiB` warm and `4.99 MiB` / `5,108 KiB` evicted vs SQLite3 `3.59-3.61 MiB` / `3,676-3,696 KiB` from static AOT `.text`, Alien runtime/nursery, and Block-0+ADMB CRC buffers) and cold-block CRC32C verification (`vpclmulqdq` hardware floor vs SQLite3 zero-CRC open).
    - Durable write gaps (Active WIP): the 10k-row seed takes `18.608 ms` vs SQLite3 `14.944 ms`. Writable warm reopen takes `0.573 ms` vs `0.418 ms`, and the first post-reopen commit takes `2.853 ms` vs `1.266 ms`.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-mobile-sizes-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-mobile-sizes-light.svg"><img src="assets/bench/db/db-mobile-sizes-light.svg" alt="AlienDB Mobile profile binary sizes (Wasm32 vs AArch64 gzip-9 KiB)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-mobile-search-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-mobile-search-light.svg"><img src="assets/bench/db/db-mobile-search-light.svg" alt="AlienDB Mobile vs SQLite3 FTS5 100k matched keystroke search latency" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-mobile-open-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-mobile-open-light.svg"><img src="assets/bench/db/db-mobile-open-light.svg" alt="AlienDB Mobile vs SQLite3 100k load, open-view, and durable WAL OLTP" width="390"></picture>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-1-light.svg"><img src="assets/bench/db/db-1-light.svg" alt="AlienDB: 500k PK Lookup (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-2-light.svg"><img src="assets/bench/db/db-2-light.svg" alt="AlienDB: 50k Secondary Index (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-3-light.svg"><img src="assets/bench/db/db-3-light.svg" alt="AlienDB: 1M Columnar Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-4-light.svg"><img src="assets/bench/db/db-4-light.svg" alt="AlienDB: 50k Bulk Load (ms)" width="390"></picture>
</p>

- **AlienWeb vs. C, Go & Node.js** ([raw JSON](../bench/web/results.json), [AlienWeb Internals](internals/web-internals.md#benchmarks-and-tuning)):

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web/web-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web/web-1-light.svg"><img src="assets/bench/web/web-1-light.svg" alt="AlienWeb W1: Dynamic JSON API (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web-2-light.svg"><img src="assets/bench/web-2-light.svg" alt="AlienWeb W3: Typed Binary RPC (RPC/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web-3-light.svg"><img src="assets/bench/web-3-light.svg" alt="AlienWeb W4: Escaped SSR HTML (pages/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web/web-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web/web-4-light.svg"><img src="assets/bench/web/web-4-light.svg" alt="AlienWeb W8a: HTTP + 10k KV (req/s)" width="390"></picture>
</p>

- **AlienDW vs. DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0.0, chdb 4.5.1 & SQLite 3.53.1** ([raw JSON](../bench/dw/results.json), [AlienDW Internals](internals/dw-internals.md#5-benchmarks)):
  - Leads every query across all four interleaved quiet-core CPU suites (Core 1M, TPC-H SF1, ClickBench 1M, and Direct-on-Disk Parquet 6M):
    - **TPC-H SF1 (`T=8`, 22 queries):** **331.1 ms** total (**2.46x** DuckDB `2.0.1` `815.7 ms`, **3.63x** DataFusion `55.0.0` `1,201.8 ms`, every query **1.11x-7.85x** faster)
    - **ClickBench 1M (`T=8`, 13 queries):** **4.66 ms** total (**11.6x** faster than DuckDB `2.0.1` `54.3 ms`)
    - **6M-row direct-on-disk `io_uring` Parquet ([runner](../bench/dw/bench_w8b_parquet_lake.aln)):** `PQ1` **0.28 ms**, `PQ3` **3.58 ms** (**1.17x** Polars `4.19 ms`), `PQ4` **25.81 ms** (**1.12x** DuckDB `28.80 ms`), `PQ5` **1.45 ms** (**1.55x** Polars `2.25 ms`)
    - **Edge Wasm footprint:** stripped `AlienDW-Lite` Wasm32 is **16.2 KiB** `gzip -9 -n` (`42.1 KiB` raw, **>800x** smaller than DuckDB-Wasm)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-1-light.svg"><img src="assets/bench/db/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-2-light.svg"><img src="assets/bench/db/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-3-light.svg"><img src="assets/bench/db/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-4-light.svg"><img src="assets/bench/db/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

- **AlienTouch clean compilation and stripped sizes:** The [native codegen benchmark](../bench/touch/README.md) measures AlienPic and PulseFeed across direct ARM64, C11, Swift, and Kotlin. It separates object emission from executable and APK builds, and Linux instruction counts from wall-clock runs.
- **AlienTouch Live iOS 26.2 & Android 15 Iteration Suite:**
  - **1-line `AMDP v1` live push:** **5.58 ms** iOS (`176 B` delta vs `1.48 s` warm SwiftUI rebuild+install+launch / `0.77 s` warm `swiftc`, **266x**) / **1.28 ms** Android (`104 B` delta vs `5.91 s` Android SDK rebuild+install+launch, **4,613x**).
  - **10K scroll (p50 / max):** **208.6 us** p50 / **2.72 ms** max iOS (**0.00%** 120 Hz jank) / **452.5 us** p50 Android.
  - **Touch-to-frame (p50 / max):** **24.3 us** p50 / **242.8 us** max iOS / **277.0 us** p50 Android.
  - **Live app shootout (`AlienPic`):** iOS cold-start **156.0 vs 178.1 ms** SwiftUI (`119.5 ms` zero-VM AOT) with **38.1 vs 49.2 MiB** peak RAM (`19.38 MiB` AOT); Android cold-start **203 vs 738 ms** Native SDK (`3.64x`) with **56.1 vs 90.3 MiB** peak PSS.
  - **Engine W1-W5 (best Alien arm `#1` on 5/5 vs fastest V8 JIT arm, 30-run per-frame `p50`) & 120 Hz
    `ScrollView` fast scroll:** `alien-aot-release` **98.21 / 110.36 / 8.12 / 3.27 / 19.35 us** (`#1` on
    `w1`, `w3`, `w4`) and pure-Alien `alien-native` **107.04 / 110.08 / 10.39 / 3.70 / 13.21 us** (`#1` overall on
    `w2` and `w5`; beats `js-boundary-v8-jit` by `2.17x-4.18x` across `w1`..`w5`, trailing `pure-js-v8-jit` on `w3`
    by `1.19 us` due to `AMBP v1` wire framing); 64-row `AM_VIEW_SCROLL_VIEW` intra-frame scroll drops
    `43.99 -> 0.24 us` p50 C11 (**183.3x**) and `16.44 -> 0.99 us` avg pure Alien (**16.6x**, `0 B` slab
    growth).
  - **Direct ARM64 AOT & Web/PWA footprint:** **9.17 us** min / **9.67 us** p50 pinch on Apple Silicon M4 Pro (**1.13x** p50 vs Clang `-O2` `10.88 us`), **1.46 us** min / **1.58 us** p50 `w3_lazy10k` (**1.06x** p50 vs Clang `-O2` `1.67 us`), direct `TgtIosSimArm64` (`PLATFORM_IOSSIMULATOR=7`) + `AM_PROFILE_UI_V1=2` verified live under Apple `ld64 -Wl,-fatal_warnings` against Xcode iOS 27.1 Simulator SDK on iPhone 17 Pro / iOS 26.2 Simulator runtime, **64.80 KiB** (`66,357 B` gz9) cold Web/PWA shell (**30.23 KiB** / `30,959 B` AOT-only core, including 120 Hz `AM_VIEW_SCROLL_VIEW` fast scroll; `17.48 KiB` `core-js`; `16.80 / 18.90 KiB` pure-Wasm32 core modules with `poly_rt_hits=0`), and **475** public (**504** total) core/host + **35** compiler-extracted (**510** combined) Init-only Lean 4 proofs.
  - **Data & visuals:** [`head_to_head_report.json`](../bench/touch/head_to_head_report.json), [`app_shootout_report.json`](../bench/touch/app_shootout_report.json), [`iteration_timings_ios.json`](../bench/touch/iteration_timings_ios.json), [`iteration_timings_android.json`](../bench/touch/iteration_timings_android.json), [combined side-by-side capture GIF](assets/touch-iteration-combined.gif), [AlienTouch §10](touch.md#10-live-60-fps-alienpic-showcase--high-fps-capture-pipeline).
- **AlienAudio Real-Time DSP (`Apple M4 Pro` arm64, `128` frames @ `48 kHz`, `0`-ULP parity; [`results_mac_a64.json`](../bench/audio_rt/results_mac_a64.json), [`results.json`](../bench/audio_rt/results.json), [`results_w45.json`](../bench/audio_rt/results_w45.json), [Audio DSP Guide](audio-dsp.md)):**
  - **Freestanding C11 emitted DSP (`0` libc symbols, full public ABI) on Apple M4 Pro vs JUCE `8.0.6`:**
    `W1_biquad8` **1.28 us** (`2,081x` real-time, **2.81x** JUCE `3.59 us`, beats both bare C++ scalar
    `1.41 us` and `-ffast-math` `1.36 us`), `W2_svf16` **0.92 us** (`2,893x` real-time, **2.24x** JUCE
    `2.06 us`), `W3_synth64` **22.75 us** (`117x` real-time, beats bare C++ scalar `23.38 us`), and
    `W6_comp_lim` **3.20 us** (`833x` real-time, **1.48x** JUCE `4.75 us`, at parity with bare C++ scalar
    `3.19 us`).
  - **Direct AArch64 NEON (`a64_regalloc`, zero Clang, 5/5 sweep vs JUCE `8.0.6`, 10/10 macOS `SIGPROF`
    `x29` backtraces, iOS `135.1 KiB` dylib, physical Android 17 `SM-S931U1` Snapdragon 8 Elite + Android 16
    `SM-S911U1` 20/20 0-ULP pass):** `W1_biquad8` **1.34 us** (`1,985x` RTF, **2.67x** JUCE, beats bare C++
    scalar `1.39 us` and ties `-ffast-math` `1.34 us`), `W2_svf16` **0.89 us** (`2,994x` RTF, **2.32x** JUCE
    / **1.65x** C++ scalar, beats Clang C11 `0.92 us`), `W3_synth64` **16.63 us** (`160.4x` RTF, **beats
    BOTH bare `<arm_neon.h>` C++ SIMD `17.81 us` (`1.07x`) and JUCE `17.38 us` (`1.05x`)**, **1.37x** Clang
    C11), `W5_freeverb` **1.41 us** (`1,896x` RTF, **1.56x** JUCE `2.19 us`), and `W6_comp_lim` **3.44 us**
    (`776x` RTF, **1.38x** JUCE), plus **6/6 Opus DSP direct NEON sweep over Apple Clang `-O3`
    (`1.27x-1.89x`) and NDK Clang `-O3` (`1.45x-2.31x`)** (M4 Pro: `silk_resamp_{8,12,16}k` **0.44/0.67/0.56
    us**, `pitch_xcorr` **0.93 us**, `celt_imdct_960` **1.71 us**, `celt_mdct_960` **2.40 us**;
    Galaxy S25 Android 17: direct NEON wins **14/20** vs NDK Clang including `silk_resamp` **0.48-0.50 us**,
    `celt_imdct_960` **1.68 us**, `W3_synth64` **16.42 us**, `zdf_ladder` **12.12 us**, and `fm4_synth`
    **18.91 us**).
  - **Direct x86-64 AVX2/FMA 256-bit YMM (`4/4` `#1` median core sweep vs BOTH strict bare C++ `-O3` AND
    `-ffast-math` + `6/6` `#1` modular synth/FX sweep + `6/6` `#1` Opus DSP sweep vs `libopus 1.5.2`, zero
    Clang) & Direct `wasm32` SIMD128 (`8/8` `#1` median sweep on Node V8 & Bun JSC, `results.json`):**
    Direct audited 256-bit YMM `alien_x64_avx2` sweeps every native x86-64 core workload (7-round medians,
    0-ULP strict IEEE-754 full ABI: `W1_biquad8` **1.04 us** = **2.17x** C++ scalar / **1.95x**
    `-ffast-math`; `W2_svf16` **1.20 us** = **1.30x** C++ SIMD / **1.30x** scalar / **1.08x** `-ffast-math`;
    `W3_synth64` **18.69 us** = **2.01x** C++ SIMD / **1.71x** `-ffast-math`; `W6_comp_lim` **3.92 us** =
    **1.64x** C++ scalar / **1.62x** C11 / **1.13x** `-ffast-math` `4.42 us`). Direct `wasm32` SIMD128
    sweeps 8/8 Node V8 & Bun JSC median runs (`W1` **2.13 / 2.70 us** = **2.55x / 3.84x**, `W2` **1.63 /
    1.85 us** = **1.33x / 1.95x** vs scalar & **1.35x / 1.29x** vs SIMD128, `W3` **54.90 / 46.16 us** =
    **1.02x / 1.23x** vs SIMD128, `W6` **5.76 / 5.45 us** = **1.28x / 1.56x**) with compacted neural/DSP
    `.wasm` binaries (`w7_rnn_vad` **34.4 KB**; `ns_48k` **24.5 KB**, `-52.2%`; `pitch_shift` **23.6 KB**,
    `-32.5%`; `comp_lim` **5.4 KB** (`5,394 B`); `opus_audition.wasm` **228.7 KB**).
  - **Spectral, convolution & spatial footprint (`results_w45.json`, `48 kHz`, `0-ULP` cross-backend):**
    `W4` 1s stereo conv **37.51 / 31.58 us** (`71.1x / 84.4x` RT; dynamic `KTable` **37.29 / 31.11 us** in
    `13.5 KB` `.wasm`, 60x smaller), `W5` stereo Freeverb (`5.5 KB` `.wasm`), `binaural_hrtf` (`17.6 KB`
    `.wasm`), `pitch_shift` (`23.6 KB` `.wasm`, `0.00e+00` unity err, `>85 dB` purity, exact `L+R==0`),
    `multiband_comp3` (`11.1 KB` `.wasm`, `0.0002 dB` flat), and `W10a` music chain **37.19 / 49.08 us**.
  - **Voice DSP vs WebRTC `1.3` (`100%` 6,400-frame VAD parity, `92.4-134.7 dB` NS SNR, `102.8-104.9 dB` AGC2 SNR, `50.84 dB` AEC ERLE / `37.38 dB` SI-SDR, 170 Lean 4 theorems about kernel certificates and models and 5 about shipped shim functions, [Live DSP Studio](https://alienlang.github.io/alien/audio/), [Showcase GIF](assets/showcases/alien-audio-dsp-showcase.gif)):**
    - Freestanding C11 leads every compared WebRTC `1.3` `-O3` benchmark: `W9` AEC vs WebRTC AEC3 **9.19 vs
      78.85 us/10ms** (**8.58x** faster; direct x86-64 AVX2 **12.09 vs 80.54 us/10ms**, **6.66x** faster,
      `54.36 vs 29.51 dB` speech ERLE, `16.88 vs 10.23 dB` speech DT SI-SDR), `W7` VAD **0.99 vs 1.04 us**
      (16 kHz, **1.05x**) and **3.42 vs 4.46 us** (48 kHz, **1.30x**), `W8` NS **3.02 vs 5.40 us** (16 kHz,
      **1.79x**) and **5.11 vs 8.77 us** (48 kHz, **1.72x**), `W10b` full voice chain **5.21 vs 8.67 us**
      (16 kHz, **1.66x**) and **10.84 vs 18.47 us** (48 kHz, **1.70x**), `W7` RNN-VAD **11.26-12.14 vs
      29.29-31.29 us** (**2.58x-2.61x** faster across `16/24/32/48 kHz`, `F1=1.0`, `34.4 KB` `.wasm`), and
      `W10b_full` **19.71 / 27.21 / 28.31 vs 44.92 / 56.38 / 54.01 us** (**1.91x-2.28x** faster than WebRTC
      APM, `99.47%-100.0%` agreement, `+10 ms` SKBlock framing).
    - Direct Node V8 `wasm32` SIMD128 (`4.18 us` `W8` 16 kHz, `6.98 us` `W8` 48 kHz, `7.38 us` `W10b` 16 kHz, `15.22 us` `W10b` 48 kHz) also beats native C++ WebRTC `1.3` on all four NS and voice-chain workloads (`1.17x-1.29x` faster in browser Wasm than native C++); `W9` 16 kHz dual-filter AEC runs in **7.20 us** C11 / **9.39 us** `wasm32` (`1,111.1x / 852.0x` RT).
  - **Neural Speech Denoiser (`W8b` vs `xiph/rnnoise v0.1.1`) & Pure-Alien RFC 6716 Opus
    (`vs libopus 1.5.2`):** `w8b_neural_ns` (`100.1 KB` gz `.wasm`, `83.1-85.4 dB` parity SNR, VAD `F1=1.0`)
    beats native C `rnnoise` across Linux x86-64, Wasm32, Apple M4 Pro, and Android C11 via 256-bit YMM &
    NEON GEMV emitters: **53.64 us** direct x86-64 AVX2/FMA (**2.96x** vs `158.81 us` C), **42.30 us** Linux
    C11 (**3.75x**), **65.31 us** Node V8 Wasm32 SIMD128 (**2.43x** native C), **76.05 us** Bun JSC Wasm32
    (**2.09x**), **47.00 us** Apple M4 Pro direct NEON (**1.70x** vs `80.00 us` C) / **29.00 us** M4 Pro C11
    (**2.76x**), and **44.24 us** physical Android 16 `SM-S911U1` C11 (**1.05x** vs `46.39 us` C);
    pure-Alien Opus passes **12/12 official RFC 8251 conformance vectors**, achieves **4/4 `100.0%` DEC
    `opus_compare`** plus `silk16m` ENC `2.85 < libopus 3.08`, and beats both `libopus 1.5.2` AVX2 and Clang
    `-O3` C11 on **6/6 audited DSP kernels in direct x86-64 AVX2** (`celt_imdct_960` **1.41x**,
    `celt_mdct_960` **1.26x**, `pitch_xcorr` **1.62x**, SILK resamplers **5.95x-6.29x** direct x86-64 /
    **3.48x-3.67x** C11) plus **6/6 direct NEON wins over Clang `-O3` on M4 Pro (`1.27x-1.89x`) and Android
    17 Galaxy S25 (`1.45x-2.31x`)**, while 8-wide YMM widening drives **6/6 `#1` modular Synth & FX wins**
    vs Clang C11 (`fm4_synth` **16.79 vs 25.75 us**, **1.53x**; `wt_synth` **5.53 vs 7.08 us**, **1.28x**;
    `zdf_ladder` **11.89 vs 13.01 us**, **1.09x**; `shimmer_delay` **3.73 vs 4.01 us**, **1.08x**;
    `granular` **5.90 vs 6.36 us**, **1.08x**; `tape_sat` **3.99 vs 4.02 us**).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio/audio-rt-mac-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/audio/audio-rt-mac-light.svg"><img src="assets/bench/audio/audio-rt-mac-light.svg" alt="Alien Audio DSP: Apple M4 Pro Direct NEON vs JUCE 8.0.6" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/audio/audio-rt-voice-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/audio/audio-rt-voice-light.svg"><img src="assets/bench/audio/audio-rt-voice-light.svg" alt="Alien Audio DSP: Spectral and Voice vs WebRTC 1.3" width="390"></picture>
</p>

- **AlienGames Wasm32 Runtime, Footprint & Live Hot-Reload (`G1-G4`, 4/4 #1 vs measured JS `Float64Array` & Node V8 Go Wasm; per-run exact determinism & `< 1e-4` raw cross-engine checksum agreement; [`results.json`](../bench/games/results.json), [AlienGames Guide](games.md), [Live 9-Game Showcase](https://alienlang.github.io/alien/games/)):**
  - `G1` (`6,512` entities/tick x 300 ticks, checksum `6801931.0691`): #1 on both Bun JSC (**8.75 ms**, `29.18 us/tick`, **1.29x** faster than JS `11.30 ms`; `c11`/`rust` Wasm not run by this harness) and Node V8 (**8.93 ms**, `29.76 us/tick`, **1.29x** faster than JS `Float64Array` `11.51 ms` and **1.55x** faster than Node V8 Go Wasm `13.81 ms`).
  - `G2A` (`200` dynamic circles x 300 ticks, checksum `335502.0419`): #1 on both Bun JSC (**10.36 ms**,
    `34.52 us/tick`, **1.09x** vs JS `Float64Array` `11.29 ms`, ranges overlap `10.34-13.38` vs
    `10.99-15.68 ms`, `483x` under 60 Hz budget) and Node V8 (**10.61 ms**, `35.37 us/tick`, **1.34x**
    faster than JS `Float64Array` `14.18 ms` and **1.71x** faster than Node V8 Go Wasm `18.14 ms`, `471x`
    under 60 Hz budget), driven by Wasm32 SIMD128 `f64x2.gt` + `i64x2.bitmask` AIR-L distance vectorization,
    2-param PTW + read-only PWF, and polymorphic `lpres`/return-range/Cousot-threshold IPA.
  - `G3` (gzip-9 footprint): benchmark kernel **21.9 KiB** (`22,463 B`) vs Go Wasm `583.2 KiB` (**26.58x**
    smaller); all 9 live 2D & 3D games **33.7-41.5 KiB** gz9 (*Void Sentinel 3D* `33.7 KiB`, *Plasma Rift*
    `37.0 KiB`, *Kepler Dash* `37.9 KiB`, *Aether Drift 3D* `38.4 KiB`, *Hyperion 3D* `39.4 KiB`, *Titan
    Defense* `39.6 KiB`, *Swarm of Gliese* `40.2 KiB`, *Nebula Drop* `40.3 KiB`, *Saucer Breaker*
    `41.5 KiB`) plus `8.5 KiB` host, `11.3 KiB` WebGL2 HDR+3D renderer, `3.7 KiB` synth64, and **29.0 KiB**
    `livec`.
  - `G4` (compile & live mutation): *Saucer Breaker* compiles in **592.95 ms** `-O1` (`41.4 KiB` gz9) /
    **1,052.32 ms** `-O2` (`50.4 KiB` gz9); headless Node `AGMP v1` compile-to-frame-generation live edits
    (`100/100` applied; excludes browser Worker IPC & display RAF) hit **0.241 ms** `livec` p50 and **1.573
    ms** E2E p50 (`2.240 ms` p95, `2.532 ms` p99, `2.923 ms` max, `100%` within `16.67 ms`), backed by
    **140** public (**145** total) Lean 4 proofs (`G-P1..G-P20`, including standalone extracted guard-kernel
    specs `G-P19`/`G-P20`) and a 2,000-program `AGMP v2` Wasm 1.0 == reference differential oracle.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/charts/aliengames-benchmarks-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/charts/aliengames-benchmarks.svg"><img src="assets/charts/aliengames-benchmarks.svg" alt="AlienGames Wasm32 Benchmarks: Speed, Footprint and Live Hot-Reload" width="390"></picture>
</p>

- **AlienWeb TechEmpower-Style 5-Endpoint HTTP + AlienDB Suite:**
  - Fastest across all 5 endpoints vs Go, Bun, Node.js, and Python + SQLite (pinned disjoint cores, non-overlapping wins on every endpoint):
    - `/json`: **454.0k req/s** (**1.55x** Bun, **2.49x** Go)
    - `/db`: **342.4k req/s** (**1.44x** Bun, **1.83x** Go)
    - `/queries?queries=20`: **299.7k req/s** (**1.55x** Bun, **2.09x** Go)
    - `/fortunes`: **346.4k req/s** (**2.51x** Bun, **6.26x** Go)
    - `/updates?queries=20`: **279.6k req/s** (**1.92x** Bun, **2.23x** Go)
  - See [`bench/web/techempower/README.md`](../bench/web/techempower/README.md) and [`docs/assets/charts/alienweb-benchmarks.svg`](assets/charts/alienweb-benchmarks.svg).
- **AlienOS (IPC, Layer-0, Bare-Metal `/dev/kvm`, K3 Multi-Domain MMU, K4 1,000-Domain Density & KVM Boot):**
  - **[AlienWeb on AlienOS](../bench/alien_os/uk_web/README.md) vs Linux:** The [recorded results](../bench/alien_os/uk_web/results.json) compare the best standard `aw-*` configuration (excluding the no-prefault experiment) with the fastest Linux server at each reserved core count.
    - Five of twelve workload and core-count combinations lead by median throughput. Only the single-core JSON API and key-value tests have non-overlapping interquartile ranges in Alien's favor.
    - Seven combinations trail Linux and remain **Active WIP (optimization in progress)**.
    - The recorded sizes and timings predate the VMM control-flow and system-call moves to Typed Alien-S, the HTTP/1.1 overload changes and the guest TCP and polling split.
  - **IPC & Layer-0 ([`results.json`](../bench/alien_os/results/results.json), 7 pinned rounds on CPU `4` /
    CPUs `4,5,7,8`):** Pinned IPC **135.4 ns** (`13.54 ms` / 100k vs Go `375.3 ns` / `37.53 ms`, **2.77x**);
    4-CPU fan-out **14.66M req/s** (`17.88 ms` / 262,144 vs Go `7.23M` / `36.26 ms`, **2.03x**);
    supervised recovery **3.91 us** (`0.391 ms` / 100 vs Linux `fork`+`waitpid` `93.78 us`, **24.0x**);
    Reference SDK simulator **0.724 ms** native / **7.416 ms** Wasm32. Layer-0 x86-64 controls vs GCC 11.5.0
    `-O3`: `ring` **6.69 vs 7.04 ns/op** (**-5.0%**, `#1`), `cap` **7.27 vs 7.25 ns/op** (`+0.27%`, parity
    band, `Active WIP (optimization in progress)`), `frame` **3.13 vs 2.84 ns/op**
    (`Active WIP (optimization in progress)`); AArch64 QEMU user-mode beats Clang 23.1.3 `-O3` on all 3/3
    Layer-0 controls (`ring` **83.67 vs 85.89**, `cap` **85.04 vs 86.51**, `frame` **32.46 vs 34.02
    ns/op**).
  - **Bare-metal `/dev/kvm` Ring-3 -> Ring-0 `SYSCALL`/`SYSRET`:** **5/5** functional workloads beat bare-metal GCC `-O3` (`0.916x-0.998x` across 5 VMM procs: `cap_check` `0.916x`, `pte_map` `0.933x`, `ipc_send_recv` `0.954x`, `cap_mint_check_revoke` `0.979x`, `frame_alloc_free` `0.998x`; `null` control at `0.999x` ceiling).
  - **K3 multi-domain hardware-MMU `/dev/kvm`
    ([`kvm_md_results.json`](../bench/alien_os/results/kvm_md_results.json), CPUs `32,33`, 3 procs x 9
    rounds, `1,547,672 kHz`, shared busy host):** `404.9 cyc` (`261.6 ns`) CR3+PCID IPC (parity vs C
    `405.0 cyc` `10/27` paired wins / **9.28x** Linux `pipe2`; no-PCID `872.0 cyc` = `0.960x` C, `15/27`),
    `#PF` demand paging `831.6 cyc` (`537.3 ns`, `0.986x` C `15/27` / **4.53x** Linux), fault+respawn
    `1,415.3 cyc` (`914.5 ns`, **0.996x** C `17/27` / **106.9x** Linux `fork`+`waitpid`), `virtio_mmio_io`
    `0.990x` C (parity `13/27`), `smp_ipc` `0.997x` C (parity `12/27`), polled SMP IPC `1,153.5 cyc`
    (`745.3 ns`, **2.5%** faster than C `-O3`, `22/27`), `virtio_mmio_io_poll` and `smp_tlb_shootdown` at
    `1.005x` (`+0.5%`, `Active WIP (optimization in progress)`), SIP direct calls **3/3 #1** vs C `-O3`, and
    ACR supervisor restart **9.67 us** (`-57.4%`).
  - **K4 1,000-domain density ([`density_results.json`](../bench/alien_os/results/density_results.json),
    CPUs `181-184`, 11 rounds, noisy host `loadavg 159.54 -> 116.25`):** L2/ACR reaches READY in **0.974
    ms** with **1,856 KiB** live PSS (`1.86 KiB/domain`, **3.63x** smaller than Linux `6,729 KiB`, **2.82x**
    smaller than Go `5,228 KiB`), **2.72M req/s** 4-stage RPC (`0.320 us` p50 / `0.401 us` p99, **2.29x** Go
    / **93.1x** Linux), and **1.752 ms** 100-fault storm (**19.1x** Linux `33.52 ms`); hardware KVM reaches
    READY in **32.64 ms** (**5.55x** Linux `181.11 ms`), **295.6k req/s** 4-stage RPC (`3.23 us` p50 /
    `4.01 us` p99, **10.1x** Linux), and **1.908 ms** 100-fault storm (**17.6x** Linux); matched handoff
    sweeps beat Go on handoff timing (`1w`: `0.398` vs `0.488 ms`, **1.23x**; `4w`: `0.212` vs `0.335 ms`,
    **1.58x**), while Go still reaches READY faster and uses lower PSS than the cached ACR profile in both
    matched runs (`matched_1`: Go `1.60 ms`/`5,088 KiB` vs ACR `5.14 ms`/`17,560 KiB`; `matched_4`: Go
    `1.47 ms`/`5,368 KiB` vs ACR `3.02 ms`/`17,724 KiB`) and wins the 1w-ACR vs 4w-Go full-batch sweep
    (`0.749` vs `0.941 ms`).
  - **Equal-width ACR vs Go ([`acr_go_results.json`](../bench/alien_os/density/acr_go_results.json)):**
    Compact ACR uses **1.86x-3.46x** less READY PSS than Go and leads READY launch on all 4 workloads
    (`0.789-1.088 ms` vs `1.501-1.723 ms`); on sweeps, ACR leads Go default on all 4 workloads
    (`density_1000` 1w hot `0.316` vs `0.390 ms` = `1.23x`, `density_1000` 4w default `0.216` vs `0.275 ms`
    = `1.27x` [within `+1.4%` of Go `GOGC=off` `0.213 ms`], `density_matched_1` 1w default `0.294` vs
    `0.419 ms` = `1.43x`, and `density_matched_4` 4w hot `0.131 ms` / default `0.180 ms` vs Go default
    `0.204 ms` / `GOGC=off` `0.210 ms` = `1.56x-1.60x`).
  - **KVM boot & standalone warm KVM reset ([`boot_results.json`](../examples/alien_os/boot_x64/boot_results.json), [`warm_kvm/results.json`](../bench/alien_os/warm_kvm/results.json)):**
    - Standalone `warm_kvm_bench` (CPUs `24,25`, 31 runs, 37/37 SHA-256 RAM+vCPU+54 MSRs+disk witness
      verified, 0 leaks, `pvh-packed-com1`, shared busy host, captured from the C harness before its Typed
      Alien-S port): selective dirty-page warm reset **17.5 us**
      restore-only (**10.4x** `linux_posix_spawn` `180.9 us`, **52.4x** `linux_unshare` `916.3 us`;
      up from `8.98 us` prior baseline), **154.1 us** pre-banner to banner (**1.17x** `linux_posix_spawn`),
      **222.9 us** ready to `ps` (`299.8 us` pre-banner to `ps`), **697.3 us** full 8 MiB memset to banner,
      and **2.94 ms** cold KVM boot to banner. A paired check of the port against that C harness
      (30 interleaved runs each) measured `0.93x` on full wipe and `0.96x` on ready reset, both within noise
      ([details](os-boot.md)).
    - Integrated `kvm_boot` (`boot_results.json`): selective dirty-page warm reset **203.5 us** to banner, **221.2 us** to `ps`, **78.3 us** restore-only; full warm reset **761.5 us**; cold KVM boot **1.67 ms**.
  - **SMP + `virtio-net`:** **7/7** direct-call leaves beat GCC `-O3` (`0.933x` 31-round geomean; [SMP + Net guide](designs/os/alien-os-smp-net.md), [`smp_net_results.json`](../bench/alien_os/results/smp_net_results.json), [`bench-os-smp-net.svg`](assets/charts/bench-os-smp-net.svg)).
  - **AlienNet (`-O2` + Typed Alien-S S2 leaves vs matched `gcc -O3 -march=native` and `rustc -C opt-level=3 -C target-cpu=native`, 9/9 exact unique ID + per-round checksum parity on the shared fixtures, **9/9 #1 vs C11 and 9/9 #1 vs Rust**, x86-64 + AArch64 `--strict-unpriv` MIR PASS, pinned runs with 9/9 matched warmup counts `2000/2000/1000/1000/2000/500/500/2000/100`; anti-hoisted pure `-O2` shadow timings for the 6 S2 rows are recorded separately in `pure_o2_p50_ns`):**
    - `os-net-zone-v4` (S2 leaf): **1.74 ns** p50 (`4.34 ns` p99; pure `-O2` `5.07 ns`) vs C11 `2.44 ns` (**1.40x**) and Rust `2.45 ns` (**1.41x**; target `< 10 ns`).
    - `os-net-zone-v6` (S2 leaf): **2.40 ns** p50 (`4.69 ns` p99; pure `-O2` `3.97 ns`) vs C11 `2.70 ns` (**1.13x**) and Rust `2.78 ns` (**1.16x**; target `< 20 ns`).
    - `os-net-tx-chunk-ok` (S2 leaf): **4.53 ns** p50 (`5.15 ns` p99; pure `-O2` `19.02 ns`) vs C11 `5.31 ns` (**1.17x**) and Rust `5.21 ns` (**1.15x**; target `< 30 ns`).
    - `os-net-dial-allowed-core` (S2 leaf): **7.51 ns** p50 (`15.10 ns` p99; pure `-O2` `33.29 ns`) vs C11 `7.65 ns` (**1.02x**) and Rust `9.17 ns` (**1.22x**; target `< 60 ns`).
    - `l2l3-eth-build-pad` (50 B to 60 B caller-owned general loop, S2 leaf): **5.21 ns** p50 (`5.55 ns` p99; pure `-O2` `18.51 ns`) vs C11 `5.77 ns` (**1.11x**) and Rust `6.11 ns` (**1.17x**).
    - `os-net-url-parse` (`-O2`, alternating 2 HTTPS fixture URLs incl. fragment): **70.15 ns** p50 (`95.21 ns` p99) vs C11 `217.55 ns` (**3.10x**) and Rust `230.99 ns` (**3.29x**).
    - `os-net-policy-validate` (matched S2/C11/Rust wire validator on 364 B `t2h` host-mode `AOSN1` v3 fixture with DoH resolver `/dns-query`, `/v1/photos`, and empty interface/host-map tables; pure `-O2` struct validator `278.48 ns`): **81.44 ns** p50 (`100.29 ns` p99) vs C11 `106.00 ns` (**1.30x**) and Rust `145.78 ns` (**1.79x**).
    - `os-net-http1-resp-feed` (200 OK 3-header head + body, `-O2`): **105.12 ns** p50 (`188.51 ns` p99) vs C11 `152.99 ns` (**1.46x**) and Rust `303.76 ns` (**2.89x**).
    - `net-broker-admit` (`S0..S1` O(1) hash-map request and name-gate admission, `-O2`): **440.27 ns** p50 (`535.01 ns` p99) vs C11 `620.64 ns` (**1.41x**) and structural-sharing `Rc<HashMap>` Rust `984.48 ns` (**2.24x**).
    - Comparative AlienNet v3 suites (fail-closed 3-round median pinned runs; [`bench/os_net/results.json`](../bench/os_net/results.json), [Suite README](../bench/os_net/README.md); 12 optional rival baselines unavailable on capture host, including `lwIP`, `smoltcp`, `rust_httparse`, `rust_h2`, `go_x_net_http2`, `rust_h3`, `mbedTLS`, and `rustls`):
      - Userspace IPv4/TCP ring on pre-accepted `WireRing` slot (`64 / 1,220 B`, live authority refresh, RFC 5961 + RX copy + 40 B ACK): **10.02M / 10.09M seg/s** (`0.060 / 0.060 us` p50, **11,744.7 MiB/s** at 1,220 B; optional `lwIP` / `smoltcp` unavailable on capture host).
      - In-broker provenance loopback: 20,000 operations in 2,000 batches of ten (`SINK=8`). All arms use a matched `key56` and `qb + plen <= 65536` fast path and copy the payload; Alien also bounds the byte counter below 2^60 and rejects state bits 38 to 63 and negative queue counts. Alien inlines its step; the ranked C11 and Rust binaries do not.
        - 1,220 B: **51.47M msg/s** (`59,879.8 MiB/s`, `0.015 us` p50).
          - **1.10x** vs C11 `-O3` (`46.85M msg/s`).
          - **1.12x** vs Rust `-O3` (`45.85M msg/s`).
        - 64 B: **94.81M msg/s** (`0.007 us` p50, Active WIP).
          - **0.98x** vs C11 `-O3` (`96.91M msg/s`).
          - **1.42x** vs Rust `-O3` (`66.87M msg/s`).
        - [Separate 300-round check](../bench/os_net/results.json) of the newer Alien loop with all steps inlined, using paired throughput ratios:
          - 1,220 B vs C11: **1.06x**.
          - 1,220 B vs Rust: **1.13x**.
          - 64 B vs C11: **0.99x** (Active WIP); **0.93x** in 200 separate rounds where C11 also copies inline.
          - 64 B vs Rust: **1.49x**.
      - Matched HTTP/1.1 12-header codec **1.37M ops/s** (`0.601 us` p50, **11.37x** faster than Go `net/http` `120.5k ops/s`, **#1**).
      - Matched HTTP/1.1 12-header zero-alloc response span parser **3.92M ops/s** (`0.220 us` p50, `0.221 us` p99, **1.33x** faster than C11 `llhttp` `2.95M ops/s` / `0.291 us` p50 / `0.551 us` p99, **#1**).
      - Matched HTTP/2 12-header HPACK Huffman + 16 KiB DATA **394.3k ops/s** (**6,160.9 MiB/s**, `2.444 us` p50, **1.36x** faster than C11 `nghttp2` `290.0k ops/s` / `4,530.7 MiB/s`, **#1**).
        - The ranked capture predates the single-pass Huffman encoder. A [separate check](../bench/os_net/README.md) ran 240 pinned, interleaved rounds on a shared host with the newer codec.
          - Median paired throughput ratio: **1.38x** vs nghttp2. The ratio uses pairs, not the quotient of the two overall medians.
          - Median paired p50 speedup: **1.39x**.
          - Alien: `380.7k ops/s` median, with 64 rounds in the slow cluster.
          - nghttp2: `269.4k ops/s` median, with 78 rounds in the slow cluster.
      - Standalone HTTP/3 + static non-Huffman QPACK `705.0k ops/s` (`11,015.2 MiB/s`, `1.252 us` p50, unranked vs `ls-qpack` Huffman+history `399.2k ops/s` / `2.384 us` p50).
      - Matched 16 KiB TLS 1.3 record seal-only **13,938.7 MiB/s** (`1.041 us` p50, **1.59x** faster than OpenSSL 3.5.10 BIO `8,767.3 MiB/s` / `1.743 us`, **#1**; wrapper `0.049 us`) and 16 KiB record seal + open **7,067.2 MiB/s** (`2.083 us` p50, **1.58x** faster than OpenSSL 3.5.10 BIO `4,485.7 MiB/s` / `3.405 us`, **#1**).
      - Matched live pure sans-I/O QUIC v1 1-RTT 1,200 B payload client-seal + advancing 4 B PN +
        AES-128-ECB HP apply/remove + server-open (`acr_quic_sansio` cached per-epoch `SecretSlot`,
        programmatic exact-token full-packet SHA-256 + RX HP unmask `--verify-vec` parity PASS vs OpenSSL
        `3.5.10`): **2.07M ops/s** (**2,365.6 MiB/s**, `0.471 us` p50, **1.12x** faster than OpenSSL 3.5.10
        EVP `1.84M ops/s` / `2,103.4 MiB/s` / `0.521 us`, **#1**); `T2-quic-h3` **5.53 MiB** stripped
        (`5,800,824 B`); `T3-Wasm` + JS bridge bundles **136.5-144.1 KiB** gzipped (`139,807-147,577 B`).
    - Footprint: `T0` **0 B** network code/data; `T1` **16 KiB A.6 static data design budget** (`16,384 B`, **0 B** crypto); full standalone `embedded_net_udp.o` `1,368.4 KiB` (`1,401,253 B`) `.text` / `129.3 KiB` (`131,816 B` `.data` + `544 B` `.bss`, `1,533,613 B` total; includes the full static Alien runtime, broker, FS store, and demo).
    - Reproduce: `./build/alien -O2 --lib-dir lib --file bench/alien_os/aliennet_bench.aln --bin /tmp/aliennet_bench_O2 && ALIEN_BENCH_CPU=0 taskset -c 0 /tmp/aliennet_bench_O2 --write`.
    - Source & runner: [`bench/alien_os/aliennet_bench.aln`](../bench/alien_os/aliennet_bench.aln), [`bench/alien_os/aliennet_results.json`](../bench/alien_os/aliennet_results.json), [`bench/alien_os/aliennet_s2_leaves.aln`](../bench/alien_os/aliennet_s2_leaves.aln).
  - **Capstone 4-vCPU KVM vertical slice (`CAP-B1..CAP-B4`, `CAPSTONE_PQ_STAGE1=0` + interleaved
    `CAP-B4 PQ`, `fsync_medium = tmpfs`, pinned CPUs `117,118,119,120`, 1 warmup + 5 timed iterations,
    `loadavg 42.26 -> 36.63`, `quiet_window = false`, `tsc_khz = 1,547,672`, `max_vcpu_tsc_skew_us = 5 us`,
    `tsc_skew_rtt_us = 12 us`, `noisy_preemption_aborts = 0`;
    [Capstone benchmarks](../bench/alien_os/capstone/README.md),
    [`results.json`](../bench/alien_os/capstone/results.json),
    [chart](assets/charts/bench-os-capstone-light.svg)):**
    - `CAP-B1` (V1 cold boot to first dual-band frame): **36.56 ms** wall median (**30.97 ms** guest first flush; `15.59 ms` Stage-1 verify, `11.52 ms` service spawn).
    - `CAP-B2` (V1 signed app vertical slice, `--tab-delay-ms 0`): **464.06 ms** total (medians: **450.22 ms** Root-11 protected exposure, **13.84 ms** OS execution excl. exposure).
    - `CAP-B3` (4-vCPU hardware `#PF` `pf_vec=14` crash-reclaim-respawn, min-RTT offset-calibrated): **1.75 ms** median (IQR `1.72..1.75 ms`, p95 `1.75 ms`, `cap_b3_max_skew_us = 0 us`, `rtt = 1 us`).
    - `CAP-B4` (V2.1 vTPM + `AOSKBLK1` CoW end-to-end feature cost): steady-state `S6` cold reboot **59.62 ms** wall median (**53.59 ms** guest first flush) and **17.65 ms** slice excl. exposure; first-boot `S0->S6` provisioning **66.02 ms** wall median (**60.39 ms** guest first flush) and **13.89 ms** slice excl. exposure.
    - `CAP-B4` (V2.1 true Ring-3 `SYS_KEYSTORE_OP` round-trip, `v21_b4_ring3`, 5x15 serialized `lfence; rdtsc; lfence` CPL=3 ops): `Ring-3 KS_OP_COUNTER_READ` (`SYSCALL` + `8 B` pinned copyout + `SYSRETQ`) **527 cycles** (**341 ns**; min `512 cyc`), and `Ring-3 KS_OP_AOSK_SEAL_BLOCK` (`SYSCALL` + `4,056 B` copyin + bitsliced CT AES-256-GCM-SIV + SHA-256 + `4,096 B` pinned copyout + `SYSRETQ`) **121,544 cycles** (**79 us**; min `120,281 cyc`).
    - `CAP-B4` (V2.1 in-kernel Ring-0 leaf costs, `v21_w2_105`, 5x15 serialized `lfence; rdtsc; lfence`
      ops): `in-kernel kkeystore_syscall COUNTER_READ` (bypasses Ring-3 `SYSCALL`/copyout) **311 cycles**
      (**201 ns**), `in-kernel aosk_seal_sector` (`4,032 B` -> `4,096 B` `AOSKBLK1`, bitsliced constant-time
      GPR-only AES-256-GCM-SIV + 5-bit `mulq` POLYVAL) **85,447 cycles** (**55 us**; min `85,168 cyc`), and
      `in-kernel TPM_H_FRESH 112 B NV commit` (64-bit CRB MMIO + persistent host `fsync` + `rename` +
      `dirsync` on `tmpfs`) **950,655 cycles** (**614 us** / `0.61 ms`).
    - `CAP-B4 PQ` (real in-guest Post-Quantum Stage-1 `CAPSTONE_PQ_STAGE1=1` vs `CAPSTONE_PQ_STAGE1=0`,
      interleaved 1-warmup + 5-timed 4-vCPU `S6` cold reboot A/B on `tmpfs`, pinned CPUs `117,118,119,120`,
      `tsc_khz = 1,547,672`, `max_skew = 0 us`, `rtt = 1 us`, host `loadavg 37.03 -> 36.63`,
      `quiet_window = false`): in-guest Ring-0 `cap_mldsa65_verify` (FIPS 204 ML-DSA-65 `ctx = "AOSTS1"`,
      `20/20` `--strict-unpriv` leaves, `0` SIMD/FP/x87/AMX instructions in `mldsa65-leaf.x64.o` and
      `.alien.leaves`, only kernel FPU save/restore `fxsave64`/`xsave64` in the outer kernel) **1,605,506
      cycles** median (**1.04 ms**; IQR `1.03..1.05 ms`, p95 `1.05 ms`, min **1.02 ms** / `1,582,891 cyc`,
      max `1.33 ms`). Matched `S6` cold reboot medians: wall **52.48 -> 54.67 ms** (**+2.19 ms**), Stage-1
      **27.58 -> 29.68 ms** (**+2.10 ms**), and first dual-band flush **46.66 -> 48.85 ms** (**+2.19 ms**).
    - **Cross-host caveat**: Raw TSC cycle counts are NOT directly comparable across different TSC frequencies (`1,547,672 kHz` vs `1,198,200 kHz`), and cross-host wall-clock E2E numbers are NOT directly comparable across different TSC frequencies and host contention.
  - **HW-HAL Typed Alien-S leaves & freestanding `T0` ([`alienhal_results.json`](../bench/alien_os/alienhal_results.json), 4/4 `#1` S2 leaves vs. C11 `-O3`, 13/13 Section 10 targets met):**
    - TimePage seqlock read (symmetrically inlined): **1.41 ns** p50 (`1.54 ns` p99) vs inlined C11 `-O3` `1.70 ns` (**1.21x** faster, target `< 25 ns` met).
    - NVMe 4K QD1 queue/SQE/CQE leaf: **38.58 ns** p50 (`43.20 ns` p99) vs fair inlined C11 `-O3` `46.96 ns` (**1.22x** faster).
    - ACPI 8-table semantic walk leaf: **0.30 us** p50 (`0.33 us` p99) vs C11 `-O3` `0.39 us` (**1.30x** faster; pure Alien `1.03 us`).
    - FDT 64 KiB scan leaf (650 nodes, 1,947 props, `< 1%` `FDT_NOP`): **11.81 us** p50 (`12.43 us` p99) vs fair SWAR C11 `-O3` `12.79 us` (**1.08x** faster; pure Alien `177.37 us`).
    - Bare-metal freestanding `T0` ELF64 (`x86-64-none` / `aarch64-none`): **8,015 B** / **9,772 B** `.text` (`<= 24 KiB`), **504 B** / **512 B** `.rodata+.data+.bss` (`<= 8 KiB`), **136 B** / **256 B** static stack (`<= 4 KiB`), `0` undefined/forbidden/outside-allowlist symbols.
    - `T3-Wasm` unshaken stripped footprint (`--no-shake --wasm-compact --wasm-strip`): **242.9 KiB** (`248,707 B` gz9 / `772,272 B` raw, `0` forbidden symbols in `T0`/`T1`).
  - **Desktop compositor ([`desktop_results.json`](../bench/alien_os/results/desktop_results.json), matching 52-bit `1280x40` strip FNV-1a digest `1105983313066077` across all 4 targets, pinned idle physical core, `host_load_1m = 36.66`):**
    - Native x86-64: **8.81 us** 10% damage blit (`14.89 us` p99; `0.98x` vs C11 `-O3` `8.61 us` p50 /
      `12.21 us` p99, `Active WIP (optimization in progress)`; **1.88x** faster than V8 JS `16.59 us`),
      **88.78 us** 100% full-frame compose (`103.36 us` p99; **1.48x** faster p50 and **1.43x** faster p99
      than matched-source C11 `-O3` `131.58 / 147.89 us` via `-O2` bulk-fill dispatch and guarded affine
      fill dead-store trimming), **3.29 us** safe dynamic 1-row L1 TCB strip self-check (p50-only **1.01x**
      ahead of matched C11 `-O3` 1-row ref `3.31 us`; p99 `4.57 us` trails C11 `3.42 us`,
      `Active WIP (optimization in progress)`; **3.00x** faster than C11 full 204.8 KiB scratch `9.84 us`,
      **21.69x** faster than V8 JS `71.24 us`), **4.18 us** `Compact48` decode (`5.57 us` p99), **2 ns**
      inlined `Root6` (`p99 2 ns`; C11 [`desktop_c_ref.c`](../bench/alien_os/rivals/desktop_c_ref.c)
      disables inlining/IPA via `noipa` -> `7 ns`, different call contract; V8 JS `12.11 ns`), **2.19 ms**
      still PNG encode (`2.93 ms` p99), **223 us** adverse 56-surface scene, and **0.023 us** zero-alloc
      hit-test routing.
    - Wasm32 (Node v24; Wasm32 reports 500-op compose / 25-op strip batch-mean p50/p99 alongside V8 JS
      per-op p50/p99): **9.91 us** 10% damage blit (`10.10 us` batch-mean p99; V8 JS per-op `16.59 us` p50 /
      `205.12 us` p99), **97.80 us** 100% full-frame compose (`98.29 us` batch-mean p99; V8 JS
      matched-source `TypedArray.fill/set` per-op `161.63 us` p50 / `182.87 us` p99; lowered via large-fill
      `memory.fill` dispatch and guarded affine fill dead-store trimming), **22.39 us** 1-row L1 strip
      self-check (`42.39 us` batch-mean p99; V8 JS full 204.8 KiB scratch alloc+render per-op `71.24 us` p50
      / `2125.96 us` p99), **1.68 ns** inlined `Root6` (`1.96 ns` batch-mean p99), **9.08 us** `Compact48`
      (`65.04 us` p99), and **8.33 ms** still PNG encode (`9.04 ms` p99).
    - Wasm32 footprint & live browser verification: **311.4 KiB** (`318,855 B` <= `385,000 B` ratchet;
      optional fixture-only [`desktop_core_wasm.aln`](../examples/alien_os/desktop/desktop_core_wasm.aln)
      **195.8 KiB**) gzipped interactive desktop kernel `alien_os_desktop.wasm` with built-in persistent
      AlienFS and Lean-extracted session/V2 state machines (`802,984 B` raw, `--wasm-no-eh` with live
      `AOSD1` validation, `0` imports, `0` T2 symbol delta; verified live on headless Chromium and iPhone 17
      Pro iOS 26.2 Mobile Safari at
      [alienlang.github.io/alien/desktop/](https://alienlang.github.io/alien/desktop/)).
  - **Verified boot, packages & keystore ([`bpk_results.json`](../bench/alien_os/bpk_results.json), [Design Spec](designs/os/alien-os-boot-pkg-keystore-design.md), [Post-v1 Spec](designs/os/alien-os-boot-pkg-postv1-design.md), [Wasm32 Inspector](../examples/alien_os/bpk_lab/README.md)):**
    - **12/12 recorded software/Wasm/KVM targets green** and **5/5 matched-contract #1** vs C11 `-O3` + OpenSSL `3.5.9` (`targets_status` all `true`; physical discrete TPM/SPI-NOR and freestanding XIP targets await target hardware):
    - Native x86-64 `-O2` vs C11 `-O3` + OpenSSL `3.5.9`:
      - `HKDF-SHA256` subkey: **0.56 us** (`0.60 us` p99, **4.32x** faster than C11+OpenSSL `2.42 us` / `3.10 us` p99).
      - Hybrid `SIG-HYBRID-1` verify: **170.40 us** (`178.06 us` p99, **2.02x** faster than C11+OpenSSL `344.34 us` / `353.29 us` p99).
      - Arena-scoped `AOSA1` decode: **0.26 us** (`0.33 us` p99, **1.50x** faster than C11+OpenSSL `0.39 us` / `0.46 us` p99).
      - Arena-scoped single-pass 64-service Kahn plan: **1.05 us** (`1.32 us` p99, **1.34x** faster than C11 `1.41 us` / `1.95 us` p99).
      - Zero-copy `bytes-sha256-slice` 1 MiB `BlobRef` verify: **0.73 ms** (`734.54 us` vs C11+OpenSSL SHA-NI `0.74 ms` = `742.84 us`, **1.01x** faster).
      - Inlined 5-root check: **4.48 ns** (`5.18 ns` p99; each root `0.68-1.58 ns <= 80 ns`; different call contract from `bpk_c_ref.c`, which marks all 5 roots `noinline,noipa` -> `14.13 ns`, while inlined C with an opaque `b` barrier folds constant args to `0.76 ns`), `Stage-1` 2 MiB RAM E2E **2.39 ms**, and `os.init` launch **9.54 us**.
    - Post-v1 hot paths & live hardware legs: combined 16-root post-v1 state-machine iteration
      (`os.boot_m5_sm`, runtime-salted multi-state) **12.57 ns** p50, warm 1-of-1-per-role tri-signed
      `AOSPR1` publisher rotation verify **658.07 us** p50, bare-metal `/dev/kvm` Stage-1 + `libtpms` CRB
      MMIO baseline timed runs (`--bench 15`, `guest_exec_only`, where the guest unconditionally runs
      `TPM2_NV_ReadPublic` + `TPM2_NV_Read` over CRB MMIO against the `CTR-BOOT` `0x01400001` fixture
      counter; production Stage 1 also reads `BE-CTR-SVN`) **70.53 ms** p50 (`70.15 ms` min, `71.19 ms`
      p95) in **146.1 KiB** (`149,632 B <= 448 KiB` budget), plus separate `K8` (`MODE-RECOVERY=3`), `K9`
      (`AOSPV2`), `K10` (zero-libc freestanding `x86_64-none`/`aarch64-none` ELFs + `--strict-unpriv`), and
      `K11` (5-reboot callback-backed persistent `libtpms` `CTR-BOOT` NV power-cut soak) verification modes,
      live TCG `libtpms` hostile-transport (`L1..L11`), shared `AOSHF-AGG1` super-root (`LM1..LM6`), live
      Wasm32 `AOSKW1` OPFS/WebCrypto, loopback TLS 1.3 `AOSUPD1` OTA E2E, `qemu-aarch64` native+freestanding
      execution, 5-protocol BFS crash model checker, 12-decoder seeded wire fuzzer + `build/alien-pkg` CLI
      fuzzer (`4,056` hostile inputs incl. non-blocking FIFO check) + C11 wire parity, and core TCB MIR
      audit in `make verify-alienboot` (physical SPI-NOR & discrete TPM2 hardware pending).
    - `T3-Wasm` (Node `v24.19.0`, also live-verified on iPhone 17 Pro iOS 26.2 Mobile Safari): **92.4 KiB**
      (`94,597 B` gz9 / `207,063 B` raw) verified boot kernel, streamed `BlobRef` verify **5.02 ms/MiB**
      (`<= 12 ms/MiB` target **PASS**), hybrid signature verify **0.94 ms**, boot+init E2E **2.32 ms**,
      `AOSA1`+SHA-256 **5.68 us**, 5-root check **113.7 ns**, **0 B** defined crypto symbols in `T0`/`T1`
      (`0` post-v1 symbols leaked into v1 profiles), and tree-shaken native `build/alien-pkg` **1.61 MiB**
      (`1,687,480 B`).
  - **AlienFS (`-O2` native, Typed Alien-S S2 vs GCC `-O3`, Wasm32 & SQLite3 `3.34.1`; [`alienfs_results.json`](../bench/alien_os/alienfs_results.json), [method](../bench/alien_os/README.md#alienfs--proven-access-make-bench-alienfs)):**
    - Typed Alien-S S2 leaves vs GCC `-O3` lead on median in all five repeats of all five leaves. Each value is
      the median of five repeats of 1,000 fresh processes per side. The leaves pass `60` parity probes and
      `--strict-unpriv` MIR checks on x86-64 and AArch64, with **40** Lean 4.36.0 proofs in
      [`AlienFsS2Proofs.lean`](../bench/verify/alien_s/AlienFsS2Proofs.lean).
      - `cow_snapshot_pin`: **4.58 vs 5.03 ns** (**1.10x** faster).
      - `aoslog_frame_verify`: **86.61 vs 97.03 ns** (**1.12x** faster).
      - `hot_log_append`: **8.80 vs 10.20 ns** (**1.16x** faster).
      - `os_acc_fs_allowed`: **9.98 vs 10.88 ns** (**1.09x** faster).
      - `hot_log_read_4k`: **711.22 vs 715.97 ns** (under `1%` faster).
      - p99 trailed C in every repeat on `aoslog_frame_verify` (Active WIP) and was inconclusive on the other four. These
        verdicts change between full runs on a loaded host.
    - Latency: **10/10 native** and **10/10 Wasm32** operations meet their p50 and p99 targets. Medians, native
      then Wasm32:
      - `op1` scalar access check: **7.89 ns** / **8.45 ns**.
      - `op2` wrapper and depth-8 chain: **153.34 ns** / **258.82 ns**.
      - `op3` hot 4 KiB read: **44.42 ns** / **123.43 ns**.
      - `op4` 128 B log append: **233.25 ns** / **1.40 us**.
      - `op5` 4 KiB log read: **213.93 ns** / **1.27 us**.
      - `op6` cold 4 KiB read: **3.17 us** / **54.31 us**.
      - `op7` first 1 KiB create in an empty Space: **2.62 us** / **30.33 us**.
      - `op8` snapshot of 10 objects: **1.13 us** / **8.19 us**.
      - `op8` snapshot of 100 objects: **1.12 us** / **7.67 us**.
      - `op9` replay of 100 x 1 KiB: **0.68 ms** / **7.58 ms**.
    - Hosted Wasm32 gzip deltas (`-O1 --wasm-compact`) meet **3/3** targets:
      - `T0`: **11.8 KiB** (`12,075 B`, target `12,288 B`).
      - `T1`: **120.9 KiB** (`123,822 B`, target `131,072 B`).
      - `T1-Enc`: **148.4 KiB** (`151,938 B`, target `393,216 B`).
      - `T3-Wasm` [`fs_wasm.aln`](../examples/alien_os/fs_wasm.aln), no target: **212.8 KiB** (`217,912 B` gzip,
        `543,361 B` raw, `0` imports).
    - Hosted native `os.*` `.text` deltas miss all three targets (`Active WIP (optimization in progress)`):
      - `T0`: `22,144 B` vs a `16,384 B` target.
      - `T1`: `772,638 B` vs a `98,304 B` target.
      - `T1-Enc`: `1,005,879 B` vs a `393,216 B` target.
      - The separate `make test-alienfs-footprint` audit measures 4-root `T0` leaf ELFs at `256 B`
        (`x86_64-none`) and `244 B` (`aarch64-none`) of `.text`. Full freestanding profiles and Cortex-M33
        remain `"skipped"` in `alienfs_results.json`.
    - SQLite3 `3.34.1` ([`alienfs_rivals_c.c`](../bench/alien_os/alienfs_rivals_c.c)): AlienFS leads on **4/6**
      median ratios over 15 paired runs. Ranges are the lowest and highest pair. AlienFS hashes written data
      on sparse RAM with a no-op flush. SQLite3 does not hash; its WAL uses tmpfs with `synchronous=NORMAL` and no
      per-commit `fsync`.
      - Hot 4 KiB read vs `:memory:`: **11.58x** faster (`7.79x` to `19.72x`).
      - `ReadView` pin vs the WAL read mark, which also reads one row: **13.53x** faster (`11.94x` to `17.91x`).
      - `query_tag_100obj` vs `:memory:`: **1.76x** faster (`1.21x` to `3.28x`).
      - 100-object snapshot vs the WAL read mark: **1.08x** (`0.77x` to `1.50x`), not a consistent lead.
      - 1 KiB replacement put vs WAL: `0.80x` (`0.59x` to `1.05x`), `Active WIP (optimization in progress)`.
      - 1 KiB replacement put vs `:memory:`: `0.16x` (`0.13x` to `0.27x`), `Active WIP (optimization in progress)`.
    - Two operations do different work from their SQLite3 counterpart, so they are not ranked:
      - 100-object snapshot vs a 100-row table copy: `32.48x` faster.
      - Replay with SHA-256 vs an unhashed WAL reopen: `0.23x` the speed.
  - **AlienKey Credential Vault & Blind Agent Auth ([`alienvault_results.json`](../bench/alien_os/alienvault_results.json), [Design Spec](designs/os/alien-os-vault-design.md), [chart](../bench/alien_os/charts/alienvault_bench_light.svg)):**
    - Native x86-64 pure-Alien true interleaved ABBA vs C11 `-O3` + OpenSSL `3.5.9` (**4/4 checksum-parity
      matched workloads #1** plus **5/5 paired OpenSSL crypto/ceremony comparisons faster**):
      checksum-parity matched rows: all-18-root pure decision check **0.270 ns/root** vs C11 `-O3`
      `1.915 ns/root` (**7.09x** faster), 256 B RFC 8452 `AES-256-GCM-SIV` seal/open+wipe **1.42 us** vs
      OpenSSL `4.56 us` (**3.22x** faster, beating OpenSSL non-SIV `AES-256-GCM` `1.63 us`), 19.0 MiB
      (`19,456 KiB`) `Argon2id` **10.14 ms** vs OpenSSL `28.88 ms` (**2.85x** faster), and two-phase blind
      auth cut **0.208 us** vs C11+OpenSSL `0.213 us` (**1.02x** faster); paired OpenSSL crypto/ceremony
      rows (where Alien executes the real vault ceremony on Blind SSH, Passkey A/B CAS, and v2 sync merge
      while OpenSSL runs lighter in-memory crypto/reseal loops): Blind SSH Agent **74.47 us** vs OpenSSL
      `123.18 us` (**1.65x** faster), warm-session Passkey assertion **24.53 us** (in-memory A/B image +
      anchor CAS with final RFC 8032 signature verified outside timing) vs OpenSSL `36.19 us` (**1.48x**
      faster), `AOSVLTSYNC1` v2 sync frame **88.72 us** vs OpenSSL `128.84 us` (**1.45x** faster), FIPS 203
      `ML-KEM-768 + X25519 + GCM-SIV` **140.62 us** vs OpenSSL `197.94 us` (**1.41x** faster), and FIPS 204
      `ML-DSA-65 + Ed25519` **973.61 us** vs OpenSSL `1,135.31 us` (**1.17x** faster).
    - `-O1` Wasm32 & formal safety: stateful zero-import `vaultd.wasm` **115.6 KiB** gz9 (`118,329 B` gz9 /
      `245,629 B` raw, `74.89 us` 256 B SIV, `65.04 ms` Argon2id unlock on Node 24; Wasm-enforced 400 ms
      scope-bound HMAC consent tokens, Worker-pinned SHA-256 zero-plaintext import/export, prod Argon2id
      default + stale-slot scrub), lazy `vaultd_v2.wasm` **177.6 KiB** gz9 (`181,824 B` gz9 / `405,140 B`
      raw, `29.43 ms` WebAuthn/SSH), lazy `vaultd_pq.wasm` **126.6 KiB** gz9 (`129,589 B` gz9 / `264,485 B`
      raw, `181.73 ms` PQ ceremony), `alien_key.wasm` **6.1 KiB** gz9 (`6,281 B` gz9 / `13,118 B` raw;
      zero transitive vault-module imports in Stage-1/headless/cold Browser verified by
      `run_os_vault_modularity_test.aln`), and **184** public (**229** total) Init-only Lean 4.36.0 proofs
      across 15 files (`make verify-alienvault`; [v2 Design](designs/os/alien-os-vault-v2-design.md),
      [PQ Design](designs/os/alien-os-vault-v2-pq-design.md)).
  - **AlienOS Wireless Networking (Wi-Fi WPA3/OWE/PMF, BLE 5.x, IEEE 802.15.4/6LoWPAN & WWAN LTE/5G MBIM; [`aliennet_wireless_results.json`](../bench/alien_os/aliennet_wireless_results.json), [Design Spec](designs/os/alien-os-wireless-design.md)):**
    - `-O2` x86-64 decision-kernel & zero-alloc affine `!u8-vec` packet-buffer codec p50 (`0` wireless
      modules leaked into wired closures, **#1** vs matched `gcc -O3 -march=native` and `rustc -O3` on every
      v3 root and codec): decision kernels **1.04-1.65 ns** (vs C11 `1.77-2.15 ns`, Rust `1.73-2.09 ns`),
      WPA3 EAPOL-M3 parse+classify **11.22 ns** (C11 `17.02 ns`, Rust `12.92 ns`), BLE GATT 256 B
      10-frag+reasm **33.45 ns** (C11 `61.09 ns`, Rust `88.63 ns`), 6LoWPAN IPHC 1280 B 12-frag reasm
      **133.20 ns** (1 slot; C11 `186.58 ns`, Rust `162.06 ns`) / **135.90 ns** (4 slots; C11 `185.98 ns`,
      Rust `200.80 ns`), and WWAN MBIM 4x1500 B deframe **85.13 ns** (`NTB16`; C11 `107.26 ns`, Rust
      `99.85 ns`) / **86.53 ns** (`NTB32`; C11 `103.76 ns`, Rust `101.76 ns`), backed by **203** public
      (**238** total) Lean 4.36.0 proofs and a **47.6 KiB** gz9 (`127.5 KiB` raw) zero-import Wasm32 lab.
    - Multi-interface v4 failover & canonical wire codec
      ([`aliennet_wireless_v4_results.json`](../bench/alien_os/results/aliennet_wireless_v4_results.json),
      matched C11 `-O3`
      [`aliennet_wireless_v4_c_ref.c`](../bench/alien_os/rivals/aliennet_wireless_v4_c_ref.c) & Rust `-O3`
      [`aliennet_wireless_v4_rs_ref.rs`](../bench/alien_os/rivals/aliennet_wireless_v4_rs_ref.rs), 4/4
      checksums matched, `GC_COLLECTIONS=0`, **#1** on every v4 benchmark): `wl4_r5_accept` **1.02 ns**
      (**4.15x faster than GCC `-O3` `noipa` `4.23 ns`, 1.70x faster than Rust `1.73 ns`**), `wl4_r5_reject`
      **1.02 ns** (**3.82x faster than GCC `-O3` `noipa` `3.90 ns`, 1.70x faster than Rust `1.73 ns`**),
      4-slot 40-frag BLE **221.74 ns** (C11 `299.84 ns`, Rust `241.74 ns`), and canonical `AOSWL1 v2`
      encode+structural-validate **38.73 ns** (C11 `38.97 ns`, Rust `54.67 ns`).
    - Live CT `C-WL1..C-WL6` wireless crypto
      ([`aliennet_wl_crypto_results.json`](../bench/alien_os/results/aliennet_wl_crypto_results.json),
      reproduced via [`run_wl_crypto_bench.aln`](../bench/alien_os/run_wl_crypto_bench.aln), **8/8
      single-call SHA-256 byte-exact output digest parity** across all 5 ABBA rounds, **64/64**
      [`lib/crypto_wl.aln`](../lib/crypto_wl.aln) + **52/52**
      [`lib/secret_mods/crypto_wl_ecc.aln`](../lib/secret_mods/crypto_wl_ecc.aln) dual-ISA `--ct-check-all` PASS, faster on **6/6**
      vs maximally pre-bound OpenSSL 3.5.9 and on **2/2** (SAE) vs our own code on OpenSSL's big-number functions):
      - `AES-128-CMAC` (64 B, pre-bound subkeys): **0.13 us** vs OpenSSL `0.14 us` (**1.08x faster**).
      - `AES-128-CCM*` (128 B seal+open, fused single-expand AES-NI CBC-MAC+CTR32BE + branchless CT output mask): **0.58 us** vs OpenSSL `0.69 us` (**1.19x faster**).
      - `AES-256-KW` (32 B wrap+unwrap): **2.93 us** vs OpenSSL `9.08 us` (**3.10x faster**).
      - `HMAC-SHA-384` (64 B, pre-bound 128-byte midstate + fused inner/outer AVX-512VL): **0.43 us** vs OpenSSL `0.51 us` (**1.19x faster**).
      - `P-256 ECDH` (5-bit odd-signed affine + `T_lo` BMI2/ADX + native x86-64 half-delta `safegcd`): **56.26 us** vs OpenSSL `57.21 us` (**1.02x faster**).
      - `P-384 ECDH`: **262.32 us** vs OpenSSL `418.93 us` (**1.60x faster**).
      - `SAE-H2E G19 PT`: **42.32 us** vs our own code on OpenSSL's big-number functions `81.31 us` (**1.92x faster**).
      - `SAE-H2E G20 PT`: **148.89 us** vs our own code on OpenSSL's big-number functions `203.84 us` (**1.37x faster**).
  - **Formal proofs:** **215** public (`389` total) Init-only Lean 4.36.0 microkernel proofs ([Formal guide](os-formal.md)), plus **49** public (`80` total) `unified_x64` extracted proofs and **100** public (`120` total) Capstone bridge proofs.
  - **Reports:**
    - IPC & KVM: [`bench/alien_os/README.md`](../bench/alien_os/README.md) ([`results.json`](../bench/alien_os/results/results.json)), [`bench/alien_os/kvm/README.md`](../bench/alien_os/kvm/README.md) ([`results.json`](../bench/alien_os/kvm/results.json)).
    - Multi-domain & density: [`bench/alien_os/kvm_md/README.md`](../bench/alien_os/kvm_md/README.md) ([`kvm_md_results.json`](../bench/alien_os/results/kvm_md_results.json)), [`bench/alien_os/density/README.md`](../bench/alien_os/density/README.md) ([`density_results.json`](../bench/alien_os/results/density_results.json)).
    - KVM boot: [`docs/os-boot.md`](os-boot.md) ([`boot_results.json`](../examples/alien_os/boot_x64/boot_results.json)).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-1-light.svg"><img src="assets/bench/os/os-1-light.svg" alt="AlienOS: Scheduled IPC Ping-Pong" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-2-light.svg"><img src="assets/bench/os/os-2-light.svg" alt="AlienOS: 4-Worker Fan-Out / Fan-In" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-3-light.svg"><img src="assets/bench/os/os-3-light.svg" alt="AlienOS: Crash and Replacement" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-4-light.svg"><img src="assets/bench/os/os-4-light.svg" alt="AlienOS: Layer-0 Primitives vs C -O3" width="390"></picture>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os-kvm-1-light.svg"><img src="assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-kvm-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-kvm-2-light.svg"><img src="assets/bench/os/os-kvm-2-light.svg" alt="AlienOS KVM HW-MMU: Demand Page Fault" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os-kvm-3-light.svg"><img src="assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-kvm-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-kvm-4-light.svg"><img src="assets/bench/os/os-kvm-4-light.svg" alt="AlienOS KVM HW-MMU: Cross-Core Poll IPC" width="390"></picture>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os-den-1-light.svg"><img src="assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-den-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-den-2-light.svg"><img src="assets/bench/os/os-den-2-light.svg" alt="AlienOS: 1,000 Domains Live PSS Footprint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os-den-3-light.svg"><img src="assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-den-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-den-4-light.svg"><img src="assets/bench/os/os-den-4-light.svg" alt="AlienOS: 100-Domain Fault Storm Recovery" width="390"></picture>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/charts/bench-aliennet-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/charts/bench-aliennet-light.svg"><img src="assets/charts/bench-aliennet-light.svg" alt="AlienNet Native -O2 Benchmarks" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-net-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-net-1-light.svg"><img src="assets/bench/os/os-net-1-light.svg" alt="AlienNet v3 Suites 1-3 Throughput" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/os/os-net-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/os/os-net-2-light.svg"><img src="assets/bench/os/os-net-2-light.svg" alt="AlienNet v3 Suite 4 Memory and Wasm Bundles" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/charts/bench-aliennet-wireless-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/charts/bench-aliennet-wireless-light.svg"><img src="assets/charts/bench-aliennet-wireless-light.svg" alt="AlienOS Wireless v3 Native -O2 Benchmarks" width="390"></picture>
</p>

#### Aggregated Core Standard Library Baselines (38 Core Suites + Production Libraries)

Generated by [`bench/gen_stdlib_verif_charts.aln`](../bench/gen_stdlib_verif_charts.aln) from
[`bench/stdlib_summary.json`](../bench/stdlib_summary.json) (equal-suite geometric mean of
`rival_time / alien_time` across **38** of 45 checked-in non-pillar core `bench/*/results.json` stdlib
suites, with 7 skipped schemas, plus exact geometric means of dedicated production C/C++ library suites;
the 112 scientific and engineering suites live in
[`alienlang/alien-sci`](https://github.com/alienlang/alien-sci)):

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang-stdlib-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang-stdlib-light.svg"><img src="assets/bench/lang-stdlib-light.svg" alt="Stdlib Suites vs. Competition (Equal-Suite Geometric Mean)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang-verif-lean-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang-verif-lean-light.svg"><img src="assets/bench/lang-verif-lean-light.svg" alt="Lean 4 Proof Effort: Alien vs. C11 Machine Model" width="390"></picture>
</p>

- **Language baselines (equal-suite geometric mean):**
  - Fastest eligible native rival per workload: **2.144x** across suites.
    - Alien leads on `34/34` suite averages and `159/161` workload medians.
    - Equal-weight geometric mean across workloads: `2.178x`.
    - [Zstandard, 64 KiB pages](../bench/zstd/README.md): `0.9945x` vs C with a reused buffer (Active WIP).
    - [Comparison limits](why-alien-is-fast.md#core-benchmark-gaps) include TSDB runs with different core counts.
    - [CSV](../bench/xlang/README.md#core-workloads): `1.236x` vs C including startup, up from `0.991x`.
    - [WebSocket](../bench/h2_ws/README.md): `1.049x` vs Rust by wall time. The timing ranges overlap (Active WIP).
    - [Eight-core sparse matrix-vector multiplication](../bench/scicomp/README.md): `0.820x` vs C with OpenMP (Active WIP).
    - [Network and archive round trips](../bench/netarch/README.md): Alien leads on all six medians, but DNS ranges overlap despite eight wins in nine paired rounds against C (Active WIP).
  - C and native command-line tools: **2.196x** across suites.
    - Alien leads on `34/34` suite averages and `147/149` workload medians.
    - Equal-weight geometric mean across workloads: `2.231x`.
    - The C group includes the [Bzip2 and XZ command-line tools](../bench/bzip2_xz/README.md). The [query suite](../bench/query/README.md) scores `2.105x` with exact hashes and `2.058x` when the faster valid GNU diff patch on `diff-20pct` is included.
  - Rust `-O`: **2.340x** across suites.
    - Alien leads on `20/20` suite averages and `87/87` workload medians.
    - Equal-weight geometric mean across workloads: `2.508x`.
  - Go: **4.100x** across suites.
    - Alien leads on `32/32` suite averages and `140/140` workload medians.
    - Equal-weight geometric mean across workloads: `4.311x`.
  - Node V8: **12.446x** across suites.
    - Alien leads on `30/30` suite averages and `126/126` workload medians.
    - Equal-weight geometric mean across workloads: `13.068x`.
    - The Wasm component uses wall time, including Node startup. It does not measure steady-state execution alone.
  - Python and its libraries: **20.891x** across suites.
    - Alien leads on `35/35` suite averages and `156/159` workload medians.
    - Equal-weight geometric mean across workloads: `15.572x`.
    - In [FFT and linear algebra](../bench/linalg_fft/README.md), Alien leads NumPy cleanly on `7/11` workloads. All four dense GEMMs remain Active WIP against OpenBLAS, including `gemm_256_8c`, a narrow lead treated as parity.
- **Production library baselines:**
  - OpenSSL `3.5.9`: the average was withdrawn until its handshake rows are measured again. See the [single results](#built-in-cryptography-crypto-pqc--classical-vs-openssl-359--go-1273).
  - Image codecs: **1.43x** in the [stdlib summary](../bench/stdlib_summary.json) across 23 [exploratory rows](../bench/media/results.json). The [media guide](../bench/media/README.md) reports its matched-arm comparison separately.
  - `libyuv`: **1.24x** across five 1080p camera stages.
  - `JUCE 8.0.6`: **1.73x** across four M4 Pro audio graphs.
  - [ICU 67.1](../bench/xlang/README.md#unicode-rows): **2.76x** across six Unicode workloads.
  - [Frame decoding](../bench/xlang/README.md#frame-decode-results) includes process startup and is separate from the standard library aggregate:
    - LZ4: **1.059x** vs `liblz4`. Level 1 JSON trailed and level 12 JSON was near parity (Active WIP).
    - Zstandard: **1.086x** vs `libzstd`. JSON trailed at levels 3 and 19 (Active WIP).

- **Certified CDCL SAT
  ([`bench/sat/`](https://github.com/alienlang/alien-sci/blob/main/bench/sat/README.md),
  [`results.json`](https://github.com/alienlang/alien-sci/blob/main/bench/sat/results.json)):** `41/41 #1`
  sweep across all 6 languages on identical-search CDCL (`8e9d918984`, GCC 15.2.1 `-O3 -march=native`, Rust
  1.99.1, Go 1.27.3, Node.js v24.19.0, Python 3.14.10; pinned CPU 59, 9 interleaved rounds, every model and
  UNSAT DRAT proof certified): **93.47 ms** total (**1.08x** faster than C `-O3` `100.72 ms`, **1.22x** Rust
  `113.64 ms`, **1.48x** Go `138.27 ms`, **2.77x** Node.js `259.11 ms`, **47.06x** Python `4,399.12 ms`).
- **[Pure-Alien WebAssembly interpreter](../bench/wasm/README.md):** These [seven workloads](../bench/wasm/results.json) exercise specialized loop and recursion paths on CPU 112 over 11 rotated rounds.
  - Node V8: Alien leads on all seven medians, including `float` (`1.809x` in process).
    - In process: **3.848x** geometric mean.
    - Wall time including startup: **35.285x** geometric mean.
  - wazero v1.10.1: Alien leads on all six supported workloads. The engine does not support `return_call`.
    - In process: **2.985x** geometric mean.
    - Wall time including startup: **3.672x** geometric mean.
  - Native C runs six kernels faster in process without a Wasm engine.
- **Pure-Alien Zstd ([methodology](../bench/zstd/README.md), [results](../bench/zstd/results.json)):** Alien has the faster in-process median on eight of nine workloads against `libzstd` 1.5.5 at [`b64d66d192`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6). It trails on `pages_64k_l3_nocheck` (Active WIP). This is one pinned capture on a shared host.
  - Faster C arm per workload: **1.103x** geometric mean.
  - Reused output buffer (`dctx`): **1.104x** geometric mean.
  - Fresh output buffer per chunk (`alloc`): **1.106x** geometric mean.
  - Six leads have no sample overlap with either C arm. The `source_l3_nocheck` and `json_l3_nocheck` ranges overlap, so those leads remain Active WIP.
  - In `source_l3_nocheck`, all three arms ran about 1.5x slower in the first three of seven rounds. Every sample is retained.
  - Speed relative to the faster C arm on each workload, with Alien throughput:
    - `source_l3_nocheck`: **1.0772x** (`4,001.3 MB/s`, overlapping ranges, Active WIP).
    - `source_l3_check`: **1.1226x** (`3,152.5 MB/s`).
    - `source_l9_nocheck`: **1.0508x** (`4,727.7 MB/s`).
    - `json_l3_nocheck`: **1.0388x** (`2,524.4 MB/s`, overlapping ranges, Active WIP).
    - `int64_col_l3_nocheck`: **1.3476x** (`900.8 MB/s`).
    - `huff_heavy_l1_nocheck`: **1.1316x** (`1,413.9 MB/s`).
    - `match_heavy_l3_nocheck`: **1.1299x** (`12,371.3 MB/s`).
    - `pages_64k_l3_nocheck`: **0.9945x** (`2,265.8 MB/s`, trailing, Active WIP).
    - `dict_4k_l3_nocheck`: **1.0687x** (`1,436.4 MB/s`).

#### Built-in Cryptography (`crypto`, PQC & Classical vs OpenSSL 3.5.9 & Go 1.27.3)

Measured on a single pinned AMD EPYC Genoa x86-64 core (`taskset -c 91`, 1 thread/core, 11 interleaved
rounds, SHA-256 digest-matched across all 16 OpenSSL and 15 Go workloads, Go built with `GOFIPS140=off`).
Without the withdrawn comparisons, Alien is **faster than OpenSSL 3.5.9 on 10 of 11 workloads (`1.04x-3.50x`) and faster than
Go 1.27.3 on 10 of 11 (`1.18x-3.97x`), with SHA-NI hardware-floor parity on `sha256_64k`** (`1,449` MB/s
Alien vs `1,451` OpenSSL and `1,448` Go, `1.00x`). See
[`bench/crypto/results.json`](../bench/crypto/results.json),
[`bench/crypto/tls_results.json`](../bench/crypto/tls_results.json),
[`bench/crypto/README.md`](../bench/crypto/README.md), and [`docs/cryptography.md`](cryptography.md):

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/crypto/crypto-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/crypto/crypto-1-light.svg"><img src="assets/bench/crypto/crypto-1-light.svg" alt="Alien Crypto: Post-Quantum ML-KEM-768 and ML-DSA-65 vs OpenSSL and Go (ops/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/crypto/crypto-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/crypto/crypto-2-light.svg"><img src="assets/bench/crypto/crypto-2-light.svg" alt="Alien Crypto: Classical Hashes and AEAD vs OpenSSL and Go (MB/s)" width="390"></picture>
</p>

- **Post-quantum ML-KEM-768 & ML-DSA-65 (`bench/crypto/results.json`, ops/s, expanded keys matching OpenSSL `EVP_PKEY` and Go key objects):**
  - ML-KEM-768 keygen: **39,628 ops/s** (**2.65x** Go). The comparison with OpenSSL was withdrawn because the OpenSSL loop created a new context for every operation; a corrected measurement follows.
  - ML-KEM-768 encapsulation: **73,392 ops/s** (**2.51x** OpenSSL). The comparison with Go was withdrawn because the Go loop used a test-only entry point that loads the key for every call; a corrected measurement follows.
  - ML-KEM-768 decapsulation: **47,822 ops/s** (**2.47x** OpenSSL, **3.22x** Go)
  - ML-DSA-65 sign: **1,907 ops/s** (**1.38x** Go). The comparison with OpenSSL was withdrawn because the OpenSSL loop created a new context for every operation; a corrected measurement follows.
  - ML-DSA-65 verify: **18,943 ops/s** (**3.50x** OpenSSL, **3.97x** Go) for a key that is kept; when the key arrives as bytes the advantage is smaller
- **Classical hashes, AEAD & ECC (`bench/crypto/results.json`, MB/s or ops/s; AEAD rows time 16 KiB seal + open pairs with pre-expanded keys and reused buffers):**
  - AES-128-GCM / AES-256-GCM: **8,503 / 7,187 MB/s** (**1.14x / 1.10x** OpenSSL; **3.67x / 3.38x** Go)
  - ChaCha20-Poly1305 (AVX-512 IFMA): **2,180 MB/s** (**1.33x** OpenSSL)
  - SHA-256 / SHA-512 / SHA3-256: **1,449 / 861 / 495 MB/s** (SHA-256 `1.00x` OpenSSL `1,451` / `1.00x` Go `1,448`, parity at the SHA-NI `sha256rnds2` dependency-chain floor; SHA-512 **1.04x** OpenSSL / **1.19x** Go via 4.0-cycle/round dependency-schedule staggered AVX-512VL; SHA3-256 **1.14x** OpenSSL / **1.58x** Go)
  - X25519: The X25519 comparison was withdrawn because the OpenSSL and Go loops also loaded a new private key for every multiplication and computed its public key; a corrected measurement follows.
  - Ed25519: **63,670 ops/s** sign (**2.07x** OpenSSL, **1.37x** Go) and **23,168 ops/s** verify (**2.02x** OpenSSL, **1.18x** Go)
  - P-256: **54,920 ops/s** sign and **19,779 ops/s** verify. For signing, the comparison with OpenSSL was withdrawn because OpenSSL was forced into deterministic nonces and decoded each signature again, and the comparison with Go because the Go loop decoded each signature again. For verification, the comparison with OpenSSL was withdrawn because the Alien loop started from an already decoded signature, while OpenSSL decoded it in every call, and the comparison with Go because the Go loop encoded the signature again for every call. Corrected measurements follow.
- **TLS 1.3 SansIO, QUIC 1-RTT, Noise & protocol suites:**
  - TLS 1.3 SansIO, QUIC 1-RTT & Noise AESGCM
    ([`bench/crypto/tls_results.json`](../bench/crypto/tls_results.json), **11/11 `#1`** vs OpenSSL 3.5.9,
    `1.05x-2.32x`, pinned core 91, 11 interleaved rounds,
    setup/certgen/handshake-for-record-rows/warmup/teardown outside timing on both arms, OpenSSL swapping
    two plaintext buffer pointers instead of copying the plaintext and Alien feeding `sansio-open-app` plaintext
    directly into the next iteration; handshake rows pair Alien's production SansIO client against a minimal
    bench responder executing all server crypto, cookie-only RFC 8446 Section 4.1.4 stateless HMAC-SHA256
    HRR cookie verification + CH1-hash reconstruction, strict RFC 8446 Section 4.4.2/4.4.3 mTLS Client
    Certificate chain + clientAuth EKU + empty per-entry extensions + exact 68-byte Ed25519
    CertificateVerify validation, and CT Finished HMAC, without generic ClientHello suite/group negotiation,
    vs OpenSSL full `libssl`): 1-RTT X25519 **4,861 ops/s** (**2.06x**), PQ `X25519MLKEM768` **2,541 ops/s**
    (**1.63x**), HRR+cookie **4,444 ops/s** (**2.02x**), mTLS PQ **2,086 ops/s** (**1.81x**), 16 KiB
    AES-128-GCM **6,981 MB/s** (**1.50x**), 1200 B AES-128-GCM **2,398 MB/s** (**2.32x**), 16 KiB
    AES-256-GCM **6,082 MB/s** (**1.40x**), 16 KiB ChaCha20-Poly1305 **1,892 MB/s** (**1.34x**), QUIC 1-RTT
    1200 B **2,876 MB/s** (**1.12x**), QUIC 1-RTT 16 KiB **8,288 MB/s** (**1.11x**), and
    `Noise_XX_25519_AESGCM_SHA256` 10 MiB **7,315 MB/s** (**1.05x**). The four handshake ratios compare different amounts of work, because OpenSSL runs its full server and Alien a minimal one; a client-only measurement follows. In the TLS record rows OpenSSL copied each record twice in its transport and Alien not at all, which favors Alien; the corrected runner copies once on both sides.
  - Argon2id, Noise XX ChaChaPoly & `age` ([`bench/crypto_proto/run.aln`](../bench/crypto_proto/run.aln), faster than our own portable C on **3/3** compared workloads, on 4 distinct quiet cores `163,19,161,165`, 11 interleaved rounds, 6/6 SHA-256 digests matched): Argon2id 64 MiB **37.7 ms** `p=1` (**1.52x** our own portable C) / **14.5 ms** `p=4` (**1.39x** our own portable C), Noise XX **473.0 ms** 1k HS (**1.10x** our own portable C) / **6.9 ms** 10 MiB enc+dec, `age` 10 MiB **5.2 ms** enc / **5.0 ms** dec. The comparisons with C for the 10 MiB Noise and `age` rows were withdrawn because the C side was our own portable code without hand-written vector instructions, not a library; a corrected measurement follows.
- **Separate pinned head-to-head measurements (outside `bench/crypto/results.json` and `bench/crypto/tls_results.json`, SHA-256 bit-exact with OpenSSL 3.5.9):**
  - AES-256-GCM-SIV (16 KiB, RFC 8452, ZMM VAES + VPCLMULQDQ): **7,743 MB/s** (**22.6x** faster than OpenSSL 3.5.9's 342 MB/s)
  - SLH-DSA-SHA2-128f (FIPS 205, SHA-256 midstate): **2,674 ops/s** keygen (**1.89x** OpenSSL), **100.6 ops/s** sign (**1.67x** OpenSSL), **1,793 ops/s** verify (**1.85x** OpenSSL)
  - SLH-DSA-SHAKE-128f (FIPS 205, 4-lane AVX2 Keccak): **677 ops/s** keygen (**1.38x** OpenSSL), **25.6 ops/s** sign (**1.22x** OpenSSL), **433 ops/s** verify (**1.26x** OpenSSL)
- **Audit scope & internal verification:**
  - Not externally audited or FIPS 140-3 validated ([`docs/cryptography.md`](cryptography.md), [`docs/designs/crypto/crypto-audit-scope.md`](designs/crypto/crypto-audit-scope.md)).
  - Internally verified with **36** Lean 4.36.0 proof files (**1,732** public theorems, including **1,286** in `bench/verify/crypto/`, with `0 sorry` (zero skipped proof steps inside Lean), `#print axioms` audited), `1,416` `--ct-leaf` suite checks (`1,077` ELF/object/negative + `1` JIT fuel + `338` synthetic `--ct-leaf-hex`, plus `123` unit tests in `alien-ir-verify --selftest`), `4,232` checks in the CT-taint suite `ct_taint_test.aln` (checks of compiler dumps, hand-written dumps and the command line), `SecretSlot` non-moving key storage, and OpenSSL 3.5.9 / reference-oracle differential parity (`make verify-crypto`, strict PASS).

#### Mobile Media Codecs (`png`, `webp_lossless` vs libpng 1.6.59, Wuffs & libwebp 1.6.0)

Generated by [`bench/media/gen_charts.aln`](../bench/media/gen_charts.aln) from [`bench/media/results.json`](../bench/media/results.json); reproduce with [`bench/media/run.aln`](../bench/media/run.aln) (see [`bench/media/README.md`](../bench/media/README.md)).

<!-- BENCH:MEDIA:START -->
<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/media/media-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/media/media-1-light.svg"><img src="assets/bench/media/media-1-light.svg" alt="Mobile media: PNG decode, Alien vs libpng and Wuffs (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/media/media-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/media/media-2-light.svg"><img src="assets/bench/media/media-2-light.svg" alt="Mobile media: PNG encode, Alien vs libpng (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/media/media-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/media/media-3-light.svg"><img src="assets/bench/media/media-3-light.svg" alt="Mobile media: lossless WebP decode and encode, Alien vs libwebp (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/media/media-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/media/media-4-light.svg"><img src="assets/bench/media/media-4-light.svg" alt="JPEG decode and encode, Alien vs libjpeg-turbo (ms)" width="390"></picture>
</p>

- **Scope:** the frozen 23-row scored set of the [mobile media design](designs/media/alien-mobile-media-design.md#102-waves) (W1 18-row set + W8 VP8 lossy `photo1080_q75` + W10 4 JPEG rows).
  - Alien at `-O2`, library tree `bb87e5c8bff3`.
  - Pinned libpng 1.6.59 (zlib 1.3.1), Wuffs 0.4.0-alpha.12, libwebp 1.6.0, and libjpeg-turbo 3.1.0 (`jpeg_simd=true`).
  - One pinned AMD EPYC-Genoa Processor core, 5 rotated rounds.
  - Plain and sanitized parity verified before timing: 0-diff pixels and geometry on all decode and lossless encode rows; zero warnings, exact geometry, PSNR (`>= -0.25 dB`), and size-ratio (`<= 1.02x`) gates on JPEG encode rows.
- **PNG decode:** Alien takes **0.36x to 0.68x** the libpng time across 8 rows.
- **PNG encode:** Alien takes **0.43x to 0.76x** the libpng time across 4 rows.
- **Lossless WebP decode:** Alien takes **0.74x to 0.92x** the libwebp time across 3 rows.
- **Lossy WebP decode (`VP8 `):** Alien takes **0.98x** the libwebp time on `photo1080_q75` (0-diff YUV + RGBA parity vs SIMD-disabled libwebp 1.6.0).
- **Lossless WebP encode time:** Alien takes **0.63x to 0.78x** the libwebp preset 0 time (`exact = 1`).
- **Lossless WebP encode size:** Alien's files are **0.86x to 0.99x** the preset 0 size.
- **JPEG decode:** Alien takes **0.83x to 0.98x** the libjpeg-turbo 3.1.0 time across 2 rows (0-diff parity vs `JDCT_ISLOW`).
- **JPEG encode:** Alien takes **0.74x to 0.82x** the libjpeg-turbo `optimize_coding=TRUE` time and **0.65x to 0.92x** the `optimize_coding=FALSE` time at Q75 (output size **1.00x to 1.00x**, passing zero-warning, PSNR, and size gates).
- **Camera pipeline (1080p NV21 to 720p RGBA8):** `camera/w5_static_1080p_grade_to_720p` takes **19.60 ms** (1 core, serial `media_pipeline`) and **10.38 ms** (4 cores, stock `media_par`, bit-identical output SHA-256 `0777c96fd030`).
  - 1080p building blocks (1 core, R4 SIMD + pure Alien): `nv21-rgba` **0.38 ms** reused / **0.37 ms** fresh (`identical` to libyuv `MaskCpuFlags(1)` C path), `bilinear-720p` **0.41 ms**, `box-480x270` **0.20 ms**, `rgba-gray` **0.17 ms**.
  - Promoted `wasm32` parity verified on pinned Node `v24.19.0` and Bun `1.3.11` across all 21 promoted modules + H4 camera demo and 4 cells.
- **Status:** exploratory (Section 9.3), so these are exploratory measurements, not published results:
  - Host load was above 10% in 18 of 23 rows.
  - The CV was 3% or more in 18 of 23 rows.
- **Data:** raw samples, report-only rows, oracle classes, fault tests, and memory telemetry are in [`bench/media/results.json`](../bench/media/results.json).
<!-- BENCH:MEDIA:END -->

---

## 6. Workload 5: Lean 4 Formal Verifiability

**Why measure formal verifiability?** Unit tests only verify sampled inputs; formal verification in **Lean 4** mathematically proves invariants (bounds safety, algebraic laws, security rules, termination) across **every possible input**.

This benchmark measures how much friction each language adds when proving real code correct.

Pure-by-default semantics (no mutable globals, no pointer aliasing, no `unsafe` blocks, no signed-overflow UB, plus managed GC) let [`build/alien-lean`](../tools/xa_lean.aln) mechanically extract unmodified Alien source directly into kernel-checked **Lean 4** with `0 sorry` (zero skipped proof steps inside Lean):

- Eliminates the manual heap, aliasing, framing, and `int64_t` overflow hypotheses required to verify C11, and avoids static mutation/pointer/unsafe/FFI hazards found in Erlang, Node.js, Python, Rust, Go, and C11.
- Concrete proofs: [`bench/verify/contracts/contracts_demo.lean`](../bench/verify/contracts/contracts_demo.lean) (13 auto-proved "freebie" theorems) and [`bench/verify/alien_proofs.lean`](../bench/verify/alien_proofs.lean) (8 universal theorems over [`bench/verify/alien_extracted.lean`](../bench/verify/alien_extracted.lean)).
- Guide: [Why Formal Verification & Example Workflows](verification-and-security.md#why-formal-verification-and-why-lean-4).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/verif-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/verif-1-light.svg"><img src="assets/bench/lang/verif-1-light.svg" alt="Formal Verifiability: Handwritten Lean 4 Proof LOC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/verif-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/verif-2-light.svg"><img src="assets/bench/lang/verif-2-light.svg" alt="Formal Verifiability: Manual Proof Hypotheses" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/verif-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/verif-3-light.svg"><img src="assets/bench/lang/verif-3-light.svg" alt="Formal Verifiability: Static Verification Hazards" width="390"></picture>
</p>

- **Static audit:** **0** counted hazards in Alien vs `2` (Erlang), `106` (Python), `146` (Rust), `342` (Go), `526` (Node.js), and `968` (C11).
- **Lean 4.36.0 proof effort:**
  - **103** vs `524` handwritten Lean LOC (**5.09x** less).
  - **1** vs `53` manual hypotheses (**53.0x** fewer).
  - **512** kernel-checked theorems in `make verify` (`0 sorry`, zero skipped proof steps inside Lean).

<details>
<summary>Full 7-language verification-surface & Lean 4 proof tables</summary>

<!-- BENCH:VERIF_TABLE:START -->
#### Static Verification-Surface Audit (`bench/mini_alien.*`, All 7 Languages)

- **Total LOC / Functions:**
  - **Alien:** **1,414 / 81**
  - **Erlang/OTP:** 1,642 / 83
  - **Python:** 1,641 / 95
  - **Rust:** 2,458 / 44
  - **Go:** 3,182 / 73
  - **Node.js:** 1,899 / 71
  - **C11:** 2,839 / 90
- **Mutable globals:**
  - **Alien:** **0**
  - **Erlang/OTP:** 0
  - **Python:** 2
  - **Rust:** 0
  - **Go:** 6
  - **Node.js:** 2
  - **C11:** 0 *(1 atomic)*
- **Mutating bindings / `RefCell`:**
  - **Alien:** **0**
  - **Erlang/OTP:** 0
  - **Python:** 103 mut sites
  - **Rust:** 124 `mut` + 10 `RefCell`
  - **Go:** 316 mut sites
  - **Node.js:** 523 mut sites
  - **C11:** unmanaged
- **Raw ptr derefs / `malloc`+`free`:**
  - **Alien:** **0 / 0**
  - **Erlang/OTP:** 0 / 0
  - **Python:** 0 / 0
  - **Rust:** 1 / 0
  - **Go:** 17 / 0
  - **Node.js:** 0 / 0
  - **C11:** 716 / 18
- **`unsafe` blocks / FFI (`dlopen`/plugin):**
  - **Alien:** **0 / 0**
  - **Erlang/OTP:** 0 / 0
  - **Python:** 0 / 0
  - **Rust:** 2 / 9
  - **Go:** 0 / 1
  - **Node.js:** 0 / 0
  - **C11:** ALL* / 4
- **Signed `int64_t` overflow UB sites:**
  - **Alien:** **0**
  - **Erlang/OTP:** 0
  - **Python:** 0
  - **Rust:** 0
  - **Go:** 0
  - **Node.js:** 0
  - **C11:** 230
- **Dynamic `exec`/`eval`:**
  - **Alien:** **0**
  - **Erlang/OTP:** 2
  - **Python:** 1
  - **Rust:** 0
  - **Go:** 2
  - **Node.js:** 1
  - **C11:** 0
- **Total counted hazards:**
  - **Alien:** **0**
  - **Erlang/OTP:** 2
  - **Python:** 106
  - **Rust:** 146
  - **Go:** 342
  - **Node.js:** 526
  - **C11:** 968
- **GC managed:**
  - **Alien:** **YES**
  - **Erlang/OTP:** YES
  - **Python:** YES
  - **Rust:** no
  - **Go:** YES
  - **Node.js:** YES
  - **C11:** no
- **Compiler pure enforcement:**
  - **Alien:** **YES**
  - **Erlang/OTP:** no
  - **Python:** no
  - **Rust:** no
  - **Go:** no
  - **Node.js:** no
  - **C11:** no
- **Direct 1-to-1 Lean 4 extraction:**
  - **Alien:** **YES (`5.23 ms`)**
  - **Erlang/OTP:** no
  - **Python:** no
  - **Rust:** no *(Charon/Aeneas)*
  - **Go:** no
  - **Node.js:** no
  - **C11:** no *(CompCert/VST)*

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

- **Mechanical AST -> Lean 4 extraction:**
  - **Alien:** **5.23 ms** *(72 module-specific LOC auto-extracted + 2,453 LOC in shared `AlienPrelude.lean`)*
  - **C11 Machine Model:** manual
  - **Ratio (C11 / Alien):** automated
- **Handwritten Lean 4 proof/model LOC:**
  - **Alien:** **103 LOC** *(77 code LOC)*
  - **C11 Machine Model:** 524 LOC *(433 code LOC)*
  - **Ratio (C11 / Alien):** **5.09x** *(5.62x code)*
- **Total Lean LOC (including dependencies):**
  - **Alien:** 2,628 LOC
  - **C11 Machine Model:** 524 LOC
  - **Ratio (C11 / Alien):** 0.20x
- **Lean kernel check (cold):**
  - **Alien:** 33,405 ms = 30,634 ms shared prelude + 651 ms extracted module (warm) + 2,120 ms proofs
  - **C11 Machine Model:** 2,786 ms
- **Side-condition hypotheses (7 thms):**
  - **Alien:** **1** *(`k1 != k2` only)*
  - **C11 Machine Model:** 53 *(ptr/alias/frame/UB)*
  - **Ratio (C11 / Alien):** **53.0x**
- **Kernel result (`#print axioms`):**
  - **Alien:** **7/7 PASS (+1 cor.) (`0 sorry`)**
  - **C11 Machine Model:** 7/7 PASS (`0 sorry`)
  - **Ratio (C11 / Alien):** exact parity

In addition to the 7 benchmark theorems, `make verify` kernel-checks **518 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

</details>

---

## 7. Token Efficiency, Code & Binary Footprint

### 7.1 Agent Token Efficiency & Code Compactness

Pure S-expressions, 1-token polymorphic defaults, GC (eliminating ownership/lifetime boilerplate), and hygienic macros give Alien the lowest estimated LLM token cost, non-comment LOC, code byte size, and gzip entropy across all 7 implementations ([`bench/mini_alien.aln`](../bench/mini_alien.aln)).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/tokens-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/tokens-1-light.svg"><img src="assets/bench/lang/tokens-1-light.svg" alt="Agent Token Efficiency: Est. LLM Tokens" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/tokens-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/tokens-2-light.svg"><img src="assets/bench/lang/tokens-2-light.svg" alt="Agent Token Efficiency: Non-Comment Code LOC" width="390"></picture>
</p>

<details>
<summary>Full 7-language token efficiency & code compactness table</summary>

<!-- BENCH:TOKEN_TABLE:START -->
- **Python (`mini_alien.py`):**
  - **Code LOC:** 1,356
  - **Code Bytes:** 49.3 KB
  - **Est. LLM Tokens (`chars/4`):** 12,326
  - **Lex Tokens:** 10,383
  - **Gzip Entropy:** 10.4 KB
  - **Ratio vs Alien:** 0.95x
- **Alien (`mini_alien.aln`):**
  - **Code LOC:** **1,254**
  - **Code Bytes:** **51.9 KB**
  - **Est. LLM Tokens (`chars/4`):** **12,971**
  - **Lex Tokens:** 13,621
  - **Gzip Entropy:** **9.7 KB**
  - **Ratio vs Alien:** **1.00x**
- **Erlang (`mini_alien.erl`):**
  - **Code LOC:** 1,498
  - **Code Bytes:** 62.1 KB
  - **Est. LLM Tokens (`chars/4`):** 15,538
  - **Lex Tokens:** 17,412
  - **Gzip Entropy:** 11.0 KB
  - **Ratio vs Alien:** 1.20x
- **Node.js (`mini_alien.js`):**
  - **Code LOC:** 1,754
  - **Code Bytes:** 70.2 KB
  - **Est. LLM Tokens (`chars/4`):** 17,548
  - **Lex Tokens:** 18,900
  - **Gzip Entropy:** 15.6 KB
  - **Ratio vs Alien:** 1.35x
- **Go (`mini_alien.go`):**
  - **Code LOC:** 2,969
  - **Code Bytes:** 73.0 KB
  - **Est. LLM Tokens (`chars/4`):** 18,258
  - **Lex Tokens:** 20,058
  - **Gzip Entropy:** 17.5 KB
  - **Ratio vs Alien:** 1.41x
- **Rust (`mini_alien.rs`):**
  - **Code LOC:** 2,327
  - **Code Bytes:** 88.3 KB
  - **Est. LLM Tokens (`chars/4`):** 22,070
  - **Lex Tokens:** 17,546
  - **Gzip Entropy:** 15.0 KB
  - **Ratio vs Alien:** 1.70x
- **C11 (`mini_alien.c`):**
  - **Code LOC:** 2,558
  - **Code Bytes:** 90.2 KB
  - **Est. LLM Tokens (`chars/4`):** 22,546
  - **Lex Tokens:** 20,880
  - **Gzip Entropy:** 17.9 KB
  - **Ratio vs Alien:** 1.74x

*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. Note that S-expression parentheses are counted individually in `Lex Tokens` (where Python (`mini_alien.py`) is lowest).*
<!-- BENCH:TOKEN_TABLE:END -->

</details>

### 7.2 Code & Compiled Binary Footprint

Alien compiles to compact, standalone static zero-libc native ELF64 executables (`303.6-312.3 KB`): `18.6x` smaller than Go (`5.65 MB`) and `35.5x` smaller than Rust (`10.78 MB`), behind only dynamically linked C (`68.9 KB`).

Erlang's `38 KB` `.beam` artifact is bytecode requiring the full BEAM VM rather than a standalone native binary.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/code-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/code-1-light.svg"><img src="assets/bench/lang/code-1-light.svg" alt="Source Size: Total LOC and Est. Tokens" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/code-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/code-2-light.svg"><img src="assets/bench/lang/code-2-light.svg" alt="Standalone Native Binary Size" width="390"></picture>
</p>

<details>
<summary>Full 7-language compile time, source & binary footprint table</summary>

<!-- BENCH:CODE_TABLE:START -->
- **Alien (`-O1`):**
  - **Compile (med):** **58.24 ms**
  - **Compile (min):** 54.69 ms
  - **Binary / Bytecode:** **303.6 KB**
  - **Deps / Runtime:** **static (0 libc)**
  - **Source LOC:** **1,414**
  - **Source Bytes:** **57.4 KB**
  - **Est. LLM Tokens:** **~14,353**
- **Alien (`-O2`):**
  - **Compile (med):** **157.44 ms**
  - **Compile (min):** 155.20 ms
  - **Binary / Bytecode:** **312.3 KB**
  - **Deps / Runtime:** **static (0 libc)**
  - **Source LOC:** **1,414**
  - **Source Bytes:** **57.4 KB**
  - **Est. LLM Tokens:** **~14,353**
- **Go (`go1.27.3`):**
  - **Compile (med):** 80.02 ms
  - **Compile (min):** 72.84 ms
  - **Binary / Bytecode:** 5.65 MB
  - **Deps / Runtime:** dynamic (1 libs)
  - **Source LOC:** 3,182
  - **Source Bytes:** 76.1 KB
  - **Est. LLM Tokens:** ~19,025
- **Erlang (`erlc`, BEAM OTP 26):**
  - **Compile (med):** 1,009.56 ms
  - **Compile (min):** 983.78 ms
  - **Binary / Bytecode:** 38.0 KB (.beam)
  - **Deps / Runtime:** BEAM OTP 26 (VM required)
  - **Source LOC:** 1,642
  - **Source Bytes:** 65.3 KB
  - **Est. LLM Tokens:** ~16,336
- **C11 (`gcc -O0`):**
  - **Compile (med):** 209.01 ms
  - **Compile (min):** 199.13 ms
  - **Binary / Bytecode:** 71.1 KB
  - **Deps / Runtime:** dynamic (1 libs)
  - **Source LOC:** 2,839
  - **Source Bytes:** 94.2 KB
  - **Est. LLM Tokens:** ~23,562
- **C11 (`gcc -O2`):**
  - **Compile (med):** 1,080.18 ms
  - **Compile (min):** 1,068.26 ms
  - **Binary / Bytecode:** 68.9 KB
  - **Deps / Runtime:** dynamic (1 libs)
  - **Source LOC:** 2,839
  - **Source Bytes:** 94.2 KB
  - **Est. LLM Tokens:** ~23,562
- **Rust (`rustc -O0`):**
  - **Compile (med):** 586.93 ms
  - **Compile (min):** 567.93 ms
  - **Binary / Bytecode:** 11.22 MB
  - **Deps / Runtime:** dynamic (2 libs)
  - **Source LOC:** 2,458
  - **Source Bytes:** 90.3 KB
  - **Est. LLM Tokens:** ~22,587
- **Rust (`rustc -O`):**
  - **Compile (med):** 2,626.39 ms
  - **Compile (min):** 2,524.84 ms
  - **Binary / Bytecode:** 10.78 MB
  - **Deps / Runtime:** dynamic (2 libs)
  - **Source LOC:** 2,458
  - **Source Bytes:** 90.3 KB
  - **Est. LLM Tokens:** ~22,587
- **Node.js (v24.19.0):**
  - **Compile (med):** n/a
  - **Compile (min):** n/a
  - **Binary / Bytecode:** n/a
  - **Deps / Runtime:** Node.js v24.19.0
  - **Source LOC:** 1,899
  - **Source Bytes:** 72.7 KB
  - **Est. LLM Tokens:** ~18,167
- **Python (CPython 3.14.10):**
  - **Compile (med):** n/a
  - **Compile (min):** n/a
  - **Binary / Bytecode:** n/a
  - **Deps / Runtime:** CPython 3.14.10
  - **Source LOC:** 1,641
  - **Source Bytes:** 52.8 KB
  - **Est. LLM Tokens:** ~13,197
<!-- BENCH:CODE_TABLE:END -->

</details>

---

## 8. AlienBrowser Benchmarks (AML vs Legacy & 5-Engine Scorecard)

The [Linux benchmarks](../bench/browser/README.md) use a 200-card page and a `1280x720` RGBA surface on AMD EPYC Genoa. The five-engine scorecard covers 12 interleaved rounds. A separate 60-run test compares binary and text AML with HTML inside AlienBrowser.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-1-light.svg"><img src="assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-2-light.svg"><img src="assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-3-light.svg"><img src="assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-4-light.svg"><img src="assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactivity" width="390"></picture>
</p>

- **[Five-engine Linux medians](../bench/browser/results.json):** Alien paints the 720p page in **108 us** with a reused buffer or `245 us` with fresh allocation. A full-fidelity dirty tile takes **7 us**. Comparable full-page and tile timings:
  - C11: `232 us` and `29 us`.
  - Rust: `242 us` and `32 us`.
  - Bun JSC: `1,341 us` and `106 us`.
  - Node V8: `1,720 us` and `207 us`.
- **Binary AML vs HTML in AlienBrowser:** The runner checks identical commands and pixels before timing. Each stage is timed separately.
  - First visible frame: **139 us** vs `155 us` (**1.12x faster**). Binary AML finished first in 59 of 60 pairs.
  - Scope: a fresh document from memory in a warm process. Only visible content is drawn. This excludes network fetch, startup and full session loading.
  - Decode or parse and audit: `20 us` vs `34 us`, including CSS processing and a grid adapter on the HTML path.
  - Grid layout: `17 us` vs `16 us` (same layout engine).
  - Reused-buffer paint: `87 us` vs `90 us` (parity).
  - Gzipped page: `796 B` vs `929 B` (**14.3% smaller**). The page repeats one card 200 times, which suits the
    `.amlb` v3 format. See the [benchmark guide](../bench/browser/README.md) for less repetitive pages.
  - Text AML parse and audit: `75 us` vs `34 us` for HTML, slower in all 60 pairs (**Active WIP (optimization in progress)**).
- **Tab recycle:** The 20-domain AlienOS reference model recycles an idle slot in `9 us` and drains a loaded slot in `15 us`. Process and VM teardown are different operations.
- **Sandboxed reactive updates (12-round scorecard):** The native C and Rust loops are not sandboxed.
  - AlienBrowser: `54 ns` for `AMLV1` vs `86 ns` for `JBC`.
  - Node V8: `289 ns`.
  - Bun JSC: `488 ns`.
- **Earlier device tests:** The [virtual Apple M4 Pro comparison](../bench/browser/README.md) measures time to first render against `WKWebView`, not the Linux AML-vs-HTML workload.
- **Live Loopback QUIC HTTP/3 -> First Pixel** (`.amlb` v2 5.7 KB):
  - **AlienBrowser (`-O2`):** **3.27 ms** (`3,083 us` H3 + `191 us` frame = `3,274 us`, H3 loopback snapshot)
  - **Result:** Full fresh Ed25519 QUIC/TLS 1.3 handshake + pinned key + 720p frame
- **`AMLP1` update (60-run test):** The **7 us** estimate adds two separate measurements, not one end-to-end update.
  - Apply a `30 B` heading patch and update layout: `1 us`.
  - Repaint one dirty tile after a click: `6 us`.
- **8 Stripped Zero-Import Wasm32 Profiles & Native Mobile AOT:**
  - **[Wasm32 modules](../bench/browser/results.json)** (`gzip -9 -n`, zero imports, excluding fonts and demo content):
    - Lean Web: `308.3 KiB`.
    - Cold shell logic (`alien_browser_shell.wasm`, loaded beside Lean Web): `94.7 KiB` (`403.0 KiB` combined cold Wasm32).
    - Image decoder: `274.5 KiB`.
    - JavaScript worker: `274.7 KiB`.
    - Media and tools: `517.5 KiB`.
    - Full: `1,069.7 KiB`.
    - Slim: `134.3 KiB`.
    - Core: `68.5 KiB`.
    - Provenance: Lean Web and cold shell were measured for [`daffc20f88`](https://github.com/alienlang/alien/commit/daffc20f884d1d5286f4ecc961a7fe4f49cd4b61). The other six sizes are from an earlier build. Later browser source changes are not included.
  - **Earlier Native Mobile AOT (`--release --aot-only --a11y-strict`, `lint-a11y = 0`):** Direct iOS `arm64` Mach-O **37,454 B** (`14,390 B` gz9, **-19.4%** raw / **-21.9%** gz9 smaller than `46,464 B` / `18,417 B` gz9 Apple Clang `-O2`), Android `AArch64` ELF64 **43,320 B** (`14,913 B` gz9), Wasm32 AOT **14,386 B** (`6,306 B` gz9), `app.c` **179,571 B** (`17,750 B` gz9); portable bytecode `app.ambc` (`--release --a11y-strict`) **11,659 B** (`5,740 B` gz9)
  - The [earlier simulator smoke test](../bench/browser/README.md) checked cold boot and lazy loading on a different build. Its transfer sizes are not the module sizes above.


## 9. Additional A/B Harnesses

- **Freestanding Typed Alien-S (`--target x86-64-none -O2 --verify-ir` vs GCC 15.2 / Clang 23.1 / Rust 1.99 `#![no_std]` `-O3`, 9 interleaved rounds on AMD EPYC Genoa, 15/15 `#1` clean sweep, bit-exact parity; [`results.json`](../bench/alien_s/results.json), [`bench/alien_s/README.md`](../bench/alien_s/README.md)):**
  - `eq_bytes` (256 B): **11.35 ns** (**1.47x** GCC `16.68 ns`, **1.42x** Clang `16.17 ns`, **1.85x** Rust `20.95 ns`).
  - `cmp_bytes` (256 B): **16.57 ns** (**1.19x** GCC `19.66 ns`, **1.04x** Clang `17.24 ns`, **1.37x** Rust `22.64 ns`).
  - `find_byte` (256 B): **24.08 ns** (**1.25x** GCC `30.09 ns`, **1.26x** Clang `30.27 ns`, **1.30x** Rust `31.30 ns`).
  - `scan_dec_exp` (10 B batch): **5.86 ns** (**1.08x** GCC `6.30 ns`, **1.23x** Clang `7.19 ns`, **1.27x** Rust `7.47 ns`).
  - `crc32c_sw` (256 B, zero LUT): **1,344.86 ns** (**2.23x** GCC `3,004.65 ns`, **1.21x** Clang `1,628.52 ns`, **1.13x** Rust `1,518.88 ns`).
  - Compiled `.text` footprint: **1,295 B** on `x86-64-none -O2` (`0` undefined symbols, smaller than Rust `1,355 B` with `2` panic relocations) and **1,260 B** on `aarch64-none -O2` (GCC `1,243 B`, Clang `995 B`).

- **Live Multi-Pillar Wasm32 Playground ([`bench/playground/results.json`](../bench/playground/results.json), [Live Playground](https://alienlang.github.io/alien/playground/)):**
  - **Footprint:** 7 zero-import `--verify-ir` Wasm32 binaries totaling **0.98 MiB** gz9 (`2.67 MiB` raw, `10.75 MiB` init RAM; eager cold shell **515.9 KiB** gz9)
  - **In-browser OLAP & ML (Node v24 / Bun 1.3.11):** 40K star join **9.59 / 9.60 ms**, 40K CTE+Window **7.11 / 10.79 ms**, 48-row DCNv2+MLP AdamW step **2.90 / 4.38 ms**, and Mini-GPT INT8 **606.1 / 511.5 tok/s**
  - **Verification:** **34** Lean 4.36.0 proofs and iOS 27.0 Mobile Safari / Apple WebKit zero-error checks
- **Are We Fast Yet (11 of 14 AWFY Benchmarks, 8 Runtimes + Reproducible 14/14 Fairness Audit; [`bench/awfy/results.json`](../bench/awfy/results.json), [`bench/awfy/fairness_results.json`](../bench/awfy/fairness_results.json), [`bench/awfy/run_fairness.aln`](../bench/awfy/run_fairness.aln), [`bench/awfy/README.md`](../bench/awfy/README.md)):**
  - **Overall 11-benchmark geometric mean (#1 across all 8 runtimes, 9 rotated CPU-44 rounds on `136f3d5da`, `dirty: false`, bit-exact; schema stores medians only):** **1.46x** (`1.459x`) C (`clang 23.1 -O3`), **1.53x** (`1.527x`) C++ (`clang++ 23.1 -O3`), **1.86x** (`1.862x`) Rust (`rustc 1.100 -O`), **2.21x** (`2.210x`) Go, **2.54x** (`2.542x`) OCaml (`ocamlopt 5.5.2 +flambda -O3`), **3.11x** (`3.113x`) Node V8, and **3.39x** (`3.387x`) Bun JSC.
  - **14/14 Genoa Fairness Audit (`bench/awfy/fairness_results.json`, CPU 6, 15 rotated rounds on `f7ce41626a`):**
    - **14/14 AWFY Geomean:** **1.744x** vs `clang 23.1.3 -O3` (**13/14 `#1`**) and **1.663x** vs `gcc 15.2.1 -O3` (**13/14 `#1`**); **1.483x** vs Clang (**12/13 `#1`**) and **1.529x** vs GCC (**12/13 `#1`**) on 13/14 excluding `Permute` with zeroed bump-arena C `Storage`.
    - **11/14 Classic & Scalar-7 Geomean:** **1.975x** vs Clang (**11/11 `#1`**) and **1.884x** vs GCC (**11/11 `#1`**); **1.535x** vs Clang (**7/7 `#1`**) and **1.487x** vs GCC (**7/7 `#1`**) on the 7 scalar non-SIMD non-allocating kernels.
    - **Per-kernel highlights & controls (full table in [`fairness_results.json`](../bench/awfy/fairness_results.json)):**
      - `DeltaBlue` (closed as `#1` vs all 4 C arms): **4.954 ms** (`1.043x` Clang `5.168`, `1.021x` GCC `5.060`, `1.052x` Clang-nat `5.211`, `1.014x` GCC-nat `5.023`).
      - `#1` vs all 4 C arms: `Json` **3.828 ms** (`1.471x` Clang / `1.277x` GCC), `Queens` **4.048 ms** (`1.298x` / `1.339x`), `Richards` **2.895 ms** (`1.118x` / `1.109x`), `Bounce` **4.243 ms** (`1.891x` / `2.646x`), `CD` **14.099 ms** (`1.254x` / `1.121x`), `PermuteNoFold` **5.173 ms** (**3.15x** Clang `16.307` / **1.44x** GCC `7.458`).
      - `Storage` allocator fairness: `with-arena` **11.834 ms** (**#1** vs all 4 C arenas: **1.24x** unzeroed Clang `14.712 ms`, **1.29x** unzeroed GCC `15.275 ms`); default nursery **15.024 ms** (**1.23x** zeroed Clang `18.448 ms`, **5.53x** `malloc` Clang `83.082 ms`).
      - Microbenchmarks: `int_loop_50m` explicit 61-bit `fx` **36.794 ms** (**2.10x** Clang `77.235` / **2.31x** GCC `85.115`; default BigInt-checked `+`/`*` **85.294 ms** trails both due to overflow checks, distinct semantics); `arr_xform_1m_x100` (`!i32-vec`) **5.834 ms** (**2.76x** portable Clang `16.097` / **3.75x** portable GCC `21.896`; trails `-march=native` `5.748` / `5.190 ms`, `Active WIP`).
    - **Sole AWFY `Active WIP`:** `Havlak` (`6.779 ms` vs unchecked Clang `4.943 ms` [`0.729x`], GCC `5.517 ms` [`0.814x`], Clang-nat `4.790 ms` [`0.707x`], GCC-nat `6.122 ms` [`0.903x`]; under `perf stat`, Alien `6.781 ms` also trails bounds-checked Clang `5.570 ms` and bounds-checked GCC `5.950 ms`).
  - **11 of 11 `#1` across the checked-in 8-runtime Clang matrix (`bench/awfy/results.json`; `clang 23.1 -O3`, C++, Rust, OCaml 5.5.2 Flambda, Go, Node V8, and Bun JSC):**
    - `Storage`: **36.05 ms** (**2.90x** C `104.42 ms`, **5.39x** C++ `194.38 ms`, **9.87x** Rust `356.00 ms`, **4.73x** OCaml `170.37 ms`, **11.63x** Go `419.13 ms`; Genoa fairness audit: Alien `with-arena` **11.834 ms** beats unzeroed C bump-arena `14.712-15.275 ms` by **1.24x-1.29x** and default nursery **15.024 ms** beats zeroed C bump-arena Clang `18.448 ms` by **1.23x**)
    - `Mandelbrot`: **14.04 ms** (**3.33x** C `46.70 ms`, **3.37x** C++ `47.24 ms`, **3.34x** Rust `46.89 ms`, **3.32x** OCaml `46.60 ms`, **3.34x** Go `46.90 ms`)
    - `NBody`: **11.92 ms** (**1.64x** C `19.61 ms`, **1.63x** C++ `19.39 ms`, **1.21x** Rust `14.43 ms`, **1.71x** OCaml `20.42 ms`, **1.72x** Go `20.56 ms`)
    - `Sieve`: **17.91 ms** (**1.80x** C `32.23 ms`, **1.15x** C++ `20.61 ms`, **1.17x** Rust `20.88 ms`, **3.12x** OCaml `55.78 ms`, **2.08x** Go `37.32 ms`)
    - `Permute`: **12.85 ms** (**1.28x** C `16.39 ms`, **1.30x** C++ `16.64 ms`, **1.30x** Rust `16.75 ms`, **2.08x** OCaml `26.71 ms`, **1.72x** Go `22.07 ms`)
    - `Towers`: **10.45 ms** (**1.19x** C `12.46 ms`, **1.19x** C++ `12.45 ms`, **2.36x** Rust `24.63 ms`, **2.75x** OCaml `28.70 ms`, **1.50x** Go `15.65 ms`)
    - `List`: **18.66 ms** (**1.13x** C `21.11 ms`, **1.14x** C++ `21.23 ms`, **1.80x** Rust `33.49 ms`, **1.87x** OCaml `34.92 ms`, **1.21x** Go `22.53 ms`)
    - `Bounce`: **12.28 ms** (**1.12x** C `13.80 ms`, **1.12x** C++ `13.69 ms`, **1.15x** Rust `14.07 ms`, **1.88x** OCaml `23.10 ms`, **2.04x** Go `25.04 ms`)
    - `Queens`: **6.08 ms** (**1.09x** C `6.65 ms`, **1.24x** C++ `7.56 ms`, **1.37x** Rust `8.35 ms`, **2.57x** OCaml `15.59 ms`, **2.12x** Go `12.90 ms`)
    - `DeltaBlue`: **6.12 ms** (**1.04x** C `6.37 ms`, **1.22x** C++ `7.48 ms`, **1.64x** Rust `10.05 ms`, **3.18x** OCaml `19.46 ms`, **2.74x** Go `16.79 ms`)
    - `Richards`: **3.58 ms** (**1.02x** C `3.64 ms`, **1.04x** C++ `3.74 ms`, **1.41x** Rust `5.04 ms`, **2.09x** OCaml `7.49 ms`, **1.19x** Go `4.27 ms`)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/awfy-geomean-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/awfy-geomean-light.svg"><img src="assets/bench/lang/awfy-geomean-light.svg" alt="Are We Fast Yet 11-Benchmark 8-Language Geomean" width="49%"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/lang/awfy-kernels-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/lang/awfy-kernels-light.svg"><img src="assets/bench/lang/awfy-kernels-light.svg" alt="Are We Fast Yet Highlight Kernels" width="49%"></picture>
</p>

- **Embedded & Freestanding Safety-Critical Benchmarks ([`bench/embedded/results.json`](../bench/embedded/results.json), [`bench/embedded/README.md`](../bench/embedded/README.md)):**
  - **Native freestanding x86-64 (`--lib --freestanding -O2`, `966-2,766 B` `.text`, `0` undef syms vs Clang 23.1.3 `-O3` & Rust 1.99.1 `no_std`, `4/4 #1`, 7 rotated rounds):**
    - `dsp_ring_fold`: **110.1 ms** (**1.08x** Clang `118.5 ms`, **1.08x** Rust `118.4 ms`)
    - `interlock_step`: **44.1 ms** (**1.15x** Clang `50.8 ms`, **1.16x** Rust `51.0 ms`)
    - `crc8_pack_verify`: **182.1 ms** (**1.14x** Clang `207.7 ms`, **1.13x** Rust `206.2 ms`)
    - `power_duty_admit`: **30.7 ms** (**1.04x** Clang `31.9 ms`, **1.36x** Rust `41.7 ms`)
  - **Wasm32 1-page (`64 KiB` RAM) MCU footprint (`min=1, max=1`, `0` imports, `0` EH tag, 100% 61-bit overflow trap safety):**
    - **Matched per-kernel 1-page MCU (`-Os --wasm-embedded --wasm-minimal-abi --wasm-max-pages 1`, `0`
      globals, `0` data segments):** `interlock_fsm` **`310 B`** (`228 B` gz9; **#1: 1.26x smaller than
      Clang `-Oz`** `391 B` / `241 B` gz9); `dsp_signal` **`166 B`** (`159 B` gz9; **1.64x smaller than
      Clang `-O3`** `273 B`; `-Oz` `134 B` / `142 B` gz9); `power_budget` **`225 B`** (`206 B` gz9;
      Clang `-O3`/`-Oz` `204 B` / `202 B` gz9); `crc8_frame` **`366 B`** (`255 B` gz9; **3.51x smaller than
      Clang `-O3`** `1,286 B`; `-Oz` `284 B` / `224 B` gz9).
    - **Matched full-kit 1-page MCU** (exact same 3-4 kit exports vs
      [`c_fullkit.c`](../bench/embedded/c_fullkit.c)): `dsp_signal` **`282 B`** (`231 B` gz9;
      ABI-v1 `-Os` `840 B`, `-O2` `1,123 B`) vs Clang `-O3` `348 B` / `-Oz` `209 B`; `power_budget`
      **`328 B`** (`262 B` gz9; ABI-v1 `-Os` `886 B`, `-O2` `1,003 B`) vs `284 B`; `crc8_frame` **`669 B`**
      (`389 B` gz9; ABI-v1 `-Os` `1,227 B`, `-O2` `2,277 B`) vs `-O3` `1,584 B` / `-Oz` `389 B`;
      `interlock_fsm` **`789 B`** (`502 B` gz9; ABI-v1 `-Os` `1,347 B`, `-O2` `1,877 B`) vs `-O3` `1,298 B`
      / `-Oz` `726 B`. Combined 4-kernel [`c_kernels.c`](../bench/embedded/c_kernels.c) is `2,364 B` (`-O3`)
      / `1,218 B` (`-Oz`). Remaining `-Oz` gap on `crc8_frame` and full-kit modules remains **Active WIP**.
  - **Wasm32 V8 throughput (`Node.js v24.19.0`, 7 rotated rounds; `3/4 #1` + `1` measured 61-bit/ABI guard ceiling; SVG bars plot `-O2` speed profile, with 1-page `--wasm-embedded` alongside):**
    - `wasm_dsp_ring_fold` (`#1`): `-O2` **22.1 ms** (**1.30x** Clang `-O3` `28.8 ms`, **1.53x** `-Oz` `33.9 ms`); 1-page **22.0 ms** (**1.31x** `-O3`, **1.54x** `-Oz`)
    - `wasm_crc8_pack_verify` (`#1`): `-O2` **24.2 ms** (**1.26x** Clang `-O3` `30.5 ms`, **1.32x** `-Oz` `32.0 ms`); 1-page **24.2 ms** (**1.26x** `-O3`, **1.32x** `-Oz`)
    - `wasm_interlock_step` (`#1`): `-O2` **19.8 ms** (**1.08x** Clang `-O3` `21.3 ms`, **1.09x** `-Oz` `21.5 ms`); 1-page **19.7 ms** (**1.08x** `-O3`, **1.10x** `-Oz`)
    - `wasm_power_duty_admit` (**measured 61-bit/ABI guard ceiling**): `-O2` **10.5 ms** (`0.97x` `-O3` `10.2 ms`, `0.96x` `-Oz` `10.1 ms`, `+0.33/+0.44 ns/pair`); 1-page **10.5 ms** (`+0.27/+0.38 ns/pair`). V8 TurboFan compiles Alien's pair to `47 + 50 = 97` x86-64 instructions (5x 61-bit fixnum range checks + `$g_leaf_err` `alien_last_error()` guard + cold trap blocks) vs Clang `-O3`'s `30 + 25 = 55` unchecked instructions.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/embedded/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/embedded/embedded-native-light.svg"><img src="assets/bench/embedded/embedded-native-light.svg" alt="Embedded Native Freestanding Benchmarks" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/embedded/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/embedded/embedded-wasm-light.svg"><img src="assets/bench/embedded/embedded-wasm-light.svg" alt="Embedded Wasm32 MCU Benchmarks" width="390"></picture>
</p>

- **Native Unboxed 64-Bit Wrapping `u64` ALU (`-O2 --verify-ir` portable binary with runtime CPUID-gated EVEX `vpmullq`/`vprolq` vs GCC 15.2.1 / Clang 23.1.3 `-std=c++20 -O3 -march=x86-64-v3`, 7 forward/reverse interleaved trials on AMD EPYC Genoa pinned core 172, `loadavg_start: 62.1`, pre-`u64` baseline run separately with 3 trials, exact checksum parity, **6/6 #1**; [`results.json`](../bench/u64/results.json), [Design](designs/compiler/alien-u64-design.md)):**
  - `SplitMix64` (100M iters): **23.873 ms** (`0.259 ms` IQR; `42.53x` vs pre-`u64`, **2.86x** GCC `68.283 ms`, **2.56x** Clang `61.122 ms`).
  - `TwangMix64` (100M iters): **478.435 ms** (`1.216 ms` IQR; `2.60x` vs pre-`u64`, **1.21x** GCC `579.678 ms`, **1.14x** Clang `545.586 ms`).
  - `MurmurHash64A` (64 MiB): **11.549 ms** (`0.196 ms` IQR; `8.57x` vs pre-`u64`, **1.04x** GCC `12.004 ms`, **1.03x** Clang `11.919 ms`).
  - `xxHash64` (64 MiB): **4.013 ms** (`0.472 ms` IQR; `24.74x` vs pre-`u64`, **1.07x** GCC `4.278 ms`, **1.07x** Clang `4.275 ms`; built-in `bytes-xxh64` `3.913 ms`).
  - `128-bit mul-accumulate` (100M iters): **44.353 ms** (`0.116 ms` IQR; `29.29x` vs pre-`u64`, **1.38x** GCC `61.100 ms`, **1.08x** Clang `47.835 ms`).
  - Two-accumulator `pair` loop (20M iters): **1.386 ms** (`0.096 ms` IQR; **3.24x** GCC `4.489 ms`, **1.73x** Clang `2.393 ms`).

Interleaved harnesses compare two compiler builds, or Alien against other languages, on focused workloads; each benchmark prints a checksum, digest prefix or certified answer so the results can be compared:

- **[`bench/audio_rt/run_bench.aln`](../bench/audio_rt/run_bench.aln)**:
  - *Measures*: Real-time audio DSP kernels (biquad, SVF, 64-voice synth, compressor/limiter) vs matched C++17 scalar/SIMD and pinned JUCE 8.0.6 across Linux x86-64, V8/JSC Wasm32 SIMD128, and Apple Silicon M4 Pro with 0-ULP parity ([`bench/audio_rt/README.md`](../bench/audio_rt/README.md)).
  - *Usage*: `bench/audio_rt/run_bench.aln --iters 15000 --warmup 2000 --rounds 3`
- **[`bench/playground/run_bench.aln`](../bench/playground/run_bench.aln)**:
  - *Measures*: Sizes, initial memory and cold and warm latency of the AlienPic playground's compiler, backend, warehouse, ML, language model and kernel modules on Node or Bun ([playground guide](../examples/alienpic/playground/README.md)).
  - *Usage*: `bench/playground/run_bench.aln [--engine node|bun] [--merge FILE] [--out FILE] <dist-dir>`
- **[`bench/f64_bench_run.aln`](../bench/f64_bench_run.aln)**:
  - *Measures*: Ryu `f64` printing, Eisel-Lemire parsing, and shortest round-trips ([`bench/f64_bench.aln`](../bench/f64_bench.aln)).
  - *Usage*: `bench/f64_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]`
- **[`bench/hmac_bench_run.aln`](../bench/hmac_bench_run.aln)**:
  - *Measures*: SHA-256/HMAC-SHA256 on 64 MiB bulk data and 300,000 small messages ([`bench/hmac_bench.aln`](../bench/hmac_bench.aln)).
  - *Usage*: `bench/hmac_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]`
- **[`bench/map_key_prepare.aln`](../bench/map_key_prepare.aln)**:
  - *Measures*: One `map-keys` call over keys that share an `n`-node graph.
  - *Usage*: compile it, then run `--call bench-deep --args '(8192)'`
- **[`bench/sat/run.aln`](https://github.com/alienlang/alien-sci/blob/main/bench/sat/run.aln)**:
  - *Measures*: Pure CDCL SAT ([`sat`](https://github.com/alienlang/alien-sci/blob/main/lib/sat.aln)) vs C
    `-O3`, Rust, Go, Node.js and Python implementations of the same search (identical conflict, decision and
    propagation counts) on 21 default instances or 41 curated `--phase120` instances (40 seeded
    120-variable/510-clause 3-SAT instances plus `PHP(7,6)`, recorded in
    [`bench/sat/results.json`](https://github.com/alienlang/alien-sci/blob/main/bench/sat/results.json));
    `--combinatorial` runs the separate DLX exact-cover suite (12-Queens and 50 AI Escargot Sudokus).
  - Every answer is certified before timing ([`bench/sat/README.md`](https://github.com/alienlang/alien-sci/blob/main/bench/sat/README.md)).
  - *Usage*: `bench/sat/run.aln [--phase120] [--combinatorial] [--reps N] [--pin CPU] [--quick] [--baseline-rev REV]`
- **[`bench/sat/differential.aln`](https://github.com/alienlang/alien-sci/blob/main/bench/sat/differential.aln)**:
  - *Measures*: `sat` soundness across 1,013 instances at `-O1`, `-O2`, GC64K and AArch64 against the C comparator (optionally ASan+UBSan), the legacy API and a baseline revision, plus hostile DIMACS/DRAT fuzzing.
  - *Usage*: `bench/sat/differential.aln [--count N] [--sanitize] [--baseline-rev REV] [--fuzz N]`
- **[`bench/slp_multistore_bench.aln`](../bench/slp_multistore_bench.aln)**:
  - *Measures*: SLP loops that store two to four vectors per iteration (in-place complex multiply, a three-vector rotation, four outputs from one source, a 4x-unrolled two-vector update) and a one-store stencil whose invariant coefficient is the first operand (the commuted hoisted broadcast), over 4096-element `f64-vec`s.
  - Prints kernel time only (the copies that restore unique vectors between repetitions are not timed) and the checksum bits, so two compiler builds can be compared directly.
  - *Usage*: compile it with `build/alien -O2`, then run `--call main -- <cmul|rot3|four|unr2|bcast> [reps]`
- **[`bench/strbuf_hoist_bench_run.aln`](../bench/strbuf_hoist_bench_run.aln)**:
  - *Measures*: `strbuf-push-byte!` and `strbuf-push-u56!` masking loops into fresh builders and a bulk append, each over 64 MiB of output from 64 KiB or 1 MiB payloads, ending in the consumed-builder `strbuf-to-str` ([`bench/strbuf_hoist_bench.aln`](../bench/strbuf_hoist_bench.aln)).
  - Reports kernel time, `--gc-stats` `ALLOC_BYTES`, and (with `perf`) user-mode instructions per arm; checksums cross-checked.
  - *Usage*: `PIN=4 bench/strbuf_hoist_bench_run.aln [--reps N] [--compiler PATH] [--against PATH]`
- **[`bench/word_bench_run.aln`](../bench/word_bench_run.aln)**:
  - *Measures*: One build comparing `bytes-u56-at` word scan, `strbuf-push-u56!` word append, and `fxmulhi` multiply chain against former idioms and `gcc -O2` ([`bench/word_bench.aln`](../bench/word_bench.aln), [`bench/word_bench.c`](../bench/word_bench.c)); kernel time only, checksums cross-checked.
  - *Usage*: `PIN=4 bench/word_bench_run.aln [--reps N] [--compiler PATH]`

---

## 10. Reproducing & Auto-Updating

`make bench` and `make verify` refresh the charts and guides when they write full results. The ACR concurrency runner does the same when Node.js runs and the output is the canonical JSON file. Set `UPDATE_BENCH_DOCS=0` to skip automatic updates.

For Alien-ML, after `./bench/ml/run_bench.aln` successfully writes `--out-json`, if that path resolves to `<repo>/bench/ml/results/cpu/results.json` and `UPDATE_BENCH_DOCS` is not `0`, it runs `tools/scripts/update-bench-docs.aln --root <repo>`; otherwise it prints a skip message:

```bash
make all                                                               # Build self-hosted compiler + all 18 native tools
export PATH="$PWD/build:$PATH"                                         # Let the script launchers find alien-run
make bench                                                             # Workloads 1-4 across 7 languages (writes bench/results.json + updates charts/docs)
./bench/acr/conc_bench/run_conc_bench.aln                              # 6-language ACR concurrency suite (writes bench/acr/conc_bench/results.json + updates charts/docs)
./bench/ml/run_bench.aln --threads 8 --iters 20 --warmup 5 --out-json bench/ml/results/cpu/results.json --with-infer # Alien-ML CPU + quantized inference (matched 8-thread CPU run; updates docs if path resolves to <repo>/bench/ml/results/cpu/results.json)
make verify                                                            # Workload 5 Lean 4 proofs (writes verif_results.json + updates charts/docs)
make update-bench-docs                                                 # Regenerate the charts and Markdown summaries
```

Check whether committed charts and tables match the latest JSON data (pure Alien, zero Python):

```bash
PATH="$PWD/build:$PATH" ./tools/scripts/update-bench-docs.aln --check
```

Pass `UPDATE_BENCH_DOCS=0` to run benchmark scripts without modifying docs:
[`./bench/run_bench.aln`](../bench/run_bench.aln), [`./bench/acr/conc_bench/run_conc_bench.aln`](../bench/acr/conc_bench/run_conc_bench.aln), [`./bench/ml/run_bench.aln`](../bench/ml/run_bench.aln), or [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln).
