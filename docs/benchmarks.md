# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **7 languages** (**Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, **Go**, **Node.js**, **Erlang/OTP (BEAM)**, and **Python (CPython)**) across the 4-workload **Mini-Alien** core, **6-Language ACR Concurrency & HTTP/1.1**, **Alien-ML vs. PyTorch & Quantized Inference**, **Workload 5: Lean 4 Formal Verifiability**, and **Agent Token Efficiency & Code Compactness**.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [Alien-ML Guide](ML-GUIDE.md) · [Concurrency Guide](concurrency-guide.md) · [ACR Runtime](ACR.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Compile Time](#2-compile-time)
3. [Runtime Comparison](#3-runtime-comparison)
4. [Concurrency Comparison (`--acr`, 6 Languages)](#4-concurrency-comparison---acr-6-languages)
5. [Alien-ML Benchmarks (vs. PyTorch & Quantized Inference)](#5-alien-ml-benchmarks-vs-pytorch--quantized-inference)
6. [Workload 5: Lean 4 Formal Verifiability](#6-workload-5-lean-4-formal-verifiability)
7. [Token Efficiency, Code & Binary Footprint](#7-token-efficiency-code--binary-footprint)
   - [7.1 Agent Token Efficiency & Code Compactness](#71-agent-token-efficiency--code-compactness)
   - [7.2 Code & Compiled Binary Footprint](#72-code--compiled-binary-footprint)
8. [Additional A/B Harnesses](#8-additional-ab-harnesses)
9. [Reproducing & Auto-Updating](#9-reproducing--auto-updating)

---

## 1. Overview & Methodology

> **Note:** Alien's compiler, optimizer, and runtime are undergoing active, ongoing optimization, so the numbers on this page are a point-in-time snapshot and may continue to improve as optimizations land.

All 12 charts and all tables in Sections 2–7 (plus stack charts for AlienDB, AlienWeb, AlienDW, and Alien-ML A100 GPU) are generated automatically from [`bench/results.json`](../bench/results.json), [`bench/acr/conc_bench/results.json`](../bench/acr/conc_bench/results.json), [`bench/ml/results.json`](../bench/ml/results.json), [`bench/ml/results_a100_infer.json`](../bench/ml/results_a100_infer.json), [`bench/db/results.json`](../bench/db/results.json), [`bench/web/results.json`](../bench/web/results.json), [`bench/dw/results.json`](../bench/dw/results.json), and [`bench/verify/verif_results.json`](../bench/verify/verif_results.json) by [`tools/scripts/update-bench-docs.aln`](../tools/scripts/update-bench-docs.aln) (pure Alien, zero Python; 16 managed outputs: 12 SVG charts plus 4 Markdown files).

- **Bit-for-bit output parity**: Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Go`, `Node.js`, `Erlang`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload, asserted to emit **100% identical stdout**.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Go uses native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`; Node.js uses a persistent 32-way HAMT, `node:worker_threads`, and `new Function`; Erlang uses BEAM OTP persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults with gradual type hints, 32-way HAMT, [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), scoped [`with-arena`](language-guide.md#scoped-pure-bump-arenas-with-arena), and static zero-libc ELF64 emission.
- **Full methodology**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for the measurement protocol and an honest trade-off analysis, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

## 2. Compile Time

Cold build latency across all 7 languages for the full macro-free Mini-Alien core (see [Section 7](#7-token-efficiency-code--binary-footprint) for per-language LOC and token counts). Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

> **Macros:** compile times are measured after macro expansion, which Alien caches by content hash, so the benchmark never rewards hand-unrolled or bloated code; no Mini-Alien implementation defines macros (Alien and every baseline; C keeps only the standard `_POSIX_C_SOURCE` feature-test define and Rust calls only standard-library macros such as `println!`).

![Compile Time](assets/bench-compile-time.svg)

---

## 3. Runtime Comparison

Steady-state runtime across all 7 languages on the Mini-Alien workloads. The table and summary below are regenerated from the latest full `make bench` run.

![Runtime Comparison](assets/bench-steady-state.svg)

<!-- BENCH:STEADY_TABLE:START -->
| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | Go (`go1.27.3`) | Rust `-O` | Node.js (v24) | Erlang (BEAM OTP 26) | Python (CPython 3.12) | C `-O0` / Rust `-O0` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`1,832,528` nodes) | **100.98 ms** | 152.78 ms | 131.69 ms | 128.92 ms | 265.88 ms | 282.07 ms | 743.19 ms | 2,298.74 ms | 318.1 / 1,130.7 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **12.05 ms** | 12.42 ms | 16.85 ms | 25.88 ms | 23.07 ms | 95.68 ms | 178.04 ms | 448.17 ms | 28.5 / 83.8 ms |
| `parallel-batch` (`72` files, `6,126,716` nodes, 4c) | **30.21 ms** | 33.02 ms | 75.48 ms | 89.21 ms | 169.47 ms | 260.16 ms | 482.24 ms | 1,306.53 ms | 233.1 / 613.8 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | **20.10 ms** *(1-shot 29.59)* | 716.90 ms | 14,587.83 ms | 3,266.78 ms | 47.76 ms | 320.85 ms | 169.27 ms | 707.6 / 3,311.9 ms |

Verified bit-for-bit identical stdout across all 10 execution arms (7 languages):
- `parse-audit`: `AUDIT defuns=12216 forms=12319 nodes=1832528 issues=17253`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=72 defuns=47828 forms=48888 nodes=6126716`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In runtime comparison on the `1.83M`-node corpus, Alien `-O2` beats `rustc -O` by **2.63x** on `parse-audit` (`101.0` vs `265.9 ms`) and **5.61x** on `parallel-batch` (`30.2` vs `169.5 ms`, zero-copy `pmap` + `with-arena`), beats Go by **2.15x** on `eval-symbolic` (`12.1` vs `25.9 ms`), beats Node.js by **2.8x–8.6x**, Erlang/BEAM by **7.4x–16.0x**, and Python by **22.8x–43.2x**, and beats `gcc -O2` (`131.7` / `75.5 ms`), while compiling **19.3x–60.9x faster** than C `-O2` / Rust `-O`, **1.6x–2.0x** faster than Go, and **21.9x–27.1x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` is not a like-for-like compiler comparison. Alien runs an in-process W^X JIT (host binary compile time excluded from steady-state; `1-shot` is the single `--jit-aln` invocation), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Node.js uses `new Function`, Python uses `exec`, and C, Rust, and Go fork `cc`/`rustc`/`go build -buildmode=plugin` + `dlopen` to compile the 20 generated functions. The ratio measures dynamic-codegen latency rather than general compiler throughput. Node.js and Python have no separate ahead-of-time compile step (`n/a`).*

---

### Fork/join result handoff

[`pmap_handoff.aln`](../bench/pmap_handoff.aln) times result construction and transfer, excluding validation and process startup. Its arguments are `(kind bytes-per-task batches tasks)`: `0` is a scalar, `1` is a string, `2`–`6` are `i64`, `f64`, `u8`, `i32`, and `f32` packed vectors, and `7` is a nested result. Use a fixed CPU affinity and alternate baseline and candidate runs.

```sh
build/alien -O2 --file bench/pmap_handoff.aln --bin /tmp/pmap-handoff
for bytes in 131072 262144 524288 786432 1048576 2097152 8388608; do
  taskset -c 0-7 /tmp/pmap-handoff --call main --args "(4 $bytes 32 8)"
done
build/alien -O2 --file bench/pmap_handoff_retained.aln --bin /tmp/pmap-retained
taskset -c 0-7 /tmp/pmap-retained --call main --args '(131072 400 64)'
/tmp/pmap-retained --call wire --args '(25600)'
```

The retained join keeps 25,600 results (3.125 GiB of payload) live. The `wire` case keeps the same number of distinct 8 KiB shared binaries live, isolating the hold table from the join's 1 MiB snapshot threshold.

## 4. Concurrency Comparison (`--acr`, 6 Languages)

Head-to-head comparison of Alien's opt-in [`--acr`](ACR.md) M:N green-actor runtime (`-O2`, 4 workers) against **Go**, **Erlang/BEAM**, **Node.js**, **C (`pthreads`/`epoll`)**, and **Rust (`std`)**, using standard libraries only with zero external packages and bit-for-bit verified checksums. See the [Concurrency Guide](concurrency-guide.md), [ACR Runtime Reference](ACR.md), [methodology](../bench/acr/conc_bench/README.md), and [raw JSON results](../bench/acr/conc_bench/results.json).

![Concurrency Comparison: Alien ACR vs. Go, Erlang, Node.js, C & Rust](assets/bench-concurrency.svg)

<!-- BENCH:CONCURRENCY_TABLE:START -->
| Workload | Metric | **Alien ACR** | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
|---|---|---:|---:|---:|---:|---:|---:|
| `pingpong` (`100k` rounds / `200k` hops) | ns/hop (wall ms) | **70.97** (14.19 ms) | 161.48 (32.30 ms) | 371.94 (74.39 ms) | 140.31 (28.06 ms) | 6,507.27 (1,301.45 ms) | 7,000.52 (1,400.10 ms) |
| `ring` (`N=1,000`, `M=100` / `100k` hops) | ns/hop (wall ms) | **121.66** (12.16 ms) | 185.32 (18.53 ms) | 535.96 (53.60 ms) | 262.42 (26.24 ms) | 13,251.37 (1,325.14 ms) | 13,747.94 (1,374.79 ms) |
| `fanout` (live barrier + sum `1..N`) | wall ms / VmHWM (`KB/actor`) | **76.22 ms / 76,800 KB** (1.54 KB/act, N=50k) | 95.82 ms / 136,808 KB (2.74 KB/act, N=50k) | 242.91 ms / 201,300 KB (4.03 KB/act, N=50k) | 95.41 ms / 180,304 KB (3.61 KB/act, N=50k) | 37.32 ms / 3,072 KB (3.07 KB/act, N=1k OS-limit) | 48.46 ms / 6,180 KB (6.18 KB/act, N=1k OS-limit) |
| `churn` (`N=10,000`, `batch=64`) | us/actor (wall ms) | **0.46** (4.62 ms) | 0.95 (9.47 ms) | 3.37 (33.65 ms) | 0.53 (5.29 ms) | 19.99 (199.94 ms) | 20.74 (207.39 ms) |
| `http_ka` (`64x200` = `12,800` reqs) | req/s (`p50` / `p99` us, server VmHWM) | **633,015.4** (87.9 / 234.1 us, 4,792 KB) | 206,630.1 (230.9 / 1,122.3 us, 13,928 KB) | 235,729.8 (207.2 / 485.0 us, 72,860 KB) | 129,157.4 (307.8 / 1,872.1 us, 349,972 KB) | 592,893.0 (80.0 / 233.9 us, 2,248 KB) | 518,713.1 (64.7 / 251.2 us, 3,456 KB) |

Verified bit-for-bit identical checksums across all 6 languages (`W=4` workers, median of 5 runs, stdlib-only with zero external packages, commit `2c26103e`): `pingpong=100000`, `ring=100000`, `fanout=1250025000` (`N=50,000`) / `500500` (`N=1,000` OS-limit), `churn=150055000`, `http_ka=39129600`.
<!-- BENCH:CONCURRENCY_TABLE:END -->

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
On `W=4` workers (median of 5 runs, zero external packages, verified identical checksums), Alien ACR (`--acr -O2`) leads `pingpong` at **71.0 ns/hop** (**2.28x** faster than Go, **1.98x** faster than Node.js, **5.24x** faster than Erlang, **92x** faster than C pthreads, and **99x** faster than Rust `std`, at `1.54 MB` VmHWM), delivers **633.0k req/s** on HTTP/1.1 keep-alive (**4.90x** Node.js, **3.06x** Go `net/http`, and **2.69x** Erlang with full actor-per-connection isolation), beats Erlang on both `ring` (`121.7` vs `536.0 ns/hop`, **2.16x** faster than Node.js, **1.52x** faster than Go) and `churn` (`0.46` vs `3.37 us/actor`, **43.5x–45.1x** faster than C/Rust), and scales to `50,000` simultaneously live actors on 4 workers (where C/Rust hit OS-thread limits at `1,000`, while Go, Node.js, and Erlang use `2.74`, `3.61`, and `4.03 KB/actor` vs Alien's `1.54 KB/actor` guarded stacks).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

---

## 5. Alien-ML Benchmarks (vs. PyTorch & Quantized Inference)

Measured CPU training, fused kernel, and quantized LLM inference benchmarks for Alien-ML (`exp.ml`) compared against PyTorch MKL and across `FP32`/`Q8_0`/`Q8_VNNI`/`Q4_G32` decode modes. Memory figures report two different metrics: Alien-ML `peak_bytes` is the daemon tensor-pool peak, whereas PyTorch reports full-process RSS. See the [Alien-ML User Guide](ML-GUIDE.md), raw results in [`bench/ml/results.json`](../bench/ml/results.json), and runners [`bench/ml/run_bench.aln`](../bench/ml/run_bench.aln) and [`bench/ml/bench_infer.aln`](../bench/ml/bench_infer.aln).

![Alien-ML vs. PyTorch (CPU)](assets/bench-ml.svg)

<!-- BENCH:ML_BENCH_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, `0` leaked handles), Alien-ML compiles graph plans **708x–42,900x faster** than PyTorch `2.5.1+cpu` (`0.044`–`0.124 ms` vs `80.3`–`5,329 ms`), runs the MiniGPT training step **1.80x faster** (`4.40` vs `7.92 ms`), runs fused RMSNorm+GELU **3.50x faster** (`0.024` vs `0.083 ms`), and runs `256x256` single GEMM **1.36x faster** (`488` vs `358 GF/s`).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

<!-- BENCH:ML_BENCH_TABLE:START -->
#### Alien-ML vs. PyTorch (`2.5.1+cpu`) (CPU Training, Fusion & Graph Compilation)

| Workload | **Alien-ML** | PyTorch (`2.5.1+cpu`) | Comparison | Alien-ML tensor-pool peak | PyTorch process RSS |
|---|---:|---:|---:|---:|---:|
| `gemm_f32_256` (single) | **0.069 ms (488 GF/s)** | 0.094 ms (358 GF/s) | **1.36x faster single** | 6.00 MiB | 213.8 MiB |
| `gemm_f32_256` (batch-8) | **0.477 ms (563 GF/s)** | 0.558 ms (481 GF/s) | **1.17x faster batch-8** | 6.00 MiB | 213.8 MiB |
| `fused_rmsnorm_gelu_block` (eager, unfused) | **0.093 ms** | 0.248 ms | **2.67x faster eager** | 0.44 MiB | 310.7 MiB |
| `fused_rmsnorm_gelu_block` (fused) | **0.024 ms** (29 -> 1 launches) | 0.083 ms | **3.50x faster fused** | 0.44 MiB | 310.7 MiB |
| `fused_rmsnorm_gelu_block` (graph compile) | **0.124 ms** | 5,329 ms | **42,900x faster** | 0.44 MiB | 310.7 MiB |
| `cold_compile_plan` (1st) | **0.119 ms** | 84.4 ms | **708x faster** | 0 B | 312.0 MiB |
| `cold_compile_plan` (median) | **0.044 ms** | 80.3 ms | **1,835x faster** | 0 B | 312.0 MiB |
| `gpt2_kv_decode` (16 tok) | **0.312 ms/tok (3,203 tok/s)** | 0.468 ms/tok (2,139 tok/s) | **1.50x faster** (1.36x vs recompute) | 0.54 MiB | 310.7 MiB |
| `minigpt_step_small` (64 tok/step) | **4.40 ms (14,551 tok/s)** | 7.92 ms (8,076 tok/s) | **1.80x faster** | 2.82 MiB | 269.1 MiB |

*Memory note: `Alien-ML tensor-pool peak` measures the daemon tensor-pool allocator peak, while `PyTorch process RSS` measures full-process `ru_maxrss`; they measure different quantities and are not a like-for-like comparison.*

#### Alien-ML Quantized Inference, Radix Prefix Cache & CoW Fork (`llama`, 2L / `d=128`)

| Inference Mode / Feature | Metric | Storage / Speedup | Notes |
|---|---|---:|---|
| FP32 | 0.33 ms TTFT / 0.09 ms TPOT (10,742 tok/s) | 1,152 KiB (1.00x) | Baseline weights |
| Q8_0 | 0.28 ms TTFT / 0.09 ms TPOT (10,780 tok/s) | 296 KiB (3.89x) | 74% smaller linear weights |
| Q8_VNNI | 0.27 ms TTFT / 0.08 ms TPOT (**12,960 tok/s**) | 296 KiB (3.89x) | AVX-512 VNNI int8 path |
| **Q4_G32** | 0.31 ms TTFT / 0.09 ms TPOT (11,011 tok/s) | **180 KiB (6.40x)** | 84% smaller linear weights |
| **Radix Prefix Cache** (32-tok prefix) | 1.59 ms cold -> **0.12 ms** warm TTFT | **14x faster** | 93% lower warm TTFT |
| **CoW Fork Rollouts** (4x8 tok, 23 shared) | 3.59 ms indep -> **2.34 ms** fork | **1.53x faster** | Copy-on-write KV sharing |
| Speculative Decode (Q4 draft `k=4` -> FP32) | 2.80 ms vs **2.04 ms** FP32 ref (12 tok) | 0.73x | Exact speculative-decode parity verified |

*Host: `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, commit `3fc64913`); peak inference tensor pool: `6.94 MiB`; active handles after all benchmarks: `0` (0 leaks).*
<!-- BENCH:ML_BENCH_TABLE:END -->

![Alien-ML Quantized Inference (Alien-Only Settings)](assets/bench-ml-inference.svg)

<!-- BENCH:ML_INFER_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `5` trials per mode, `0` leaked handles), in quantized inference (Alien-only settings), Alien-ML shrinks linear weights by **6.4x** with `Q4_G32` (`180 KiB` vs `1,152 KiB`), accelerates warm TTFT by **14x** with radix prefix caching (`0.12` vs `1.59 ms`), and speeds up CoW fork rollouts by **1.53x** (`2.34` vs `3.59 ms`).
<!-- BENCH:ML_INFER_SUMMARY:END -->

### Stack Charts: NVIDIA A100 GPU, AlienDB, AlienWeb & AlienDW

In addition to the core language, concurrency, and CPU ML charts above, `update-bench-docs.aln` renders four linear-scale stack charts directly from checked-in benchmark JSONs:

- **Alien-ML on NVIDIA A100-80GB** ([raw JSON](../bench/ml/results_a100_infer.json), [ML Guide](ML-GUIDE.md#phase-2-nvidia-a100-gpu-stack-157-0-spill-ptx-kernels)):

![Alien-ML vs. PyTorch on NVIDIA A100-80GB](assets/bench-ml-a100.svg)

- **AlienDB vs. 6 Open-Source Databases** ([raw JSON](../bench/db/results.json), [AlienDB Guide](ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)):

![AlienDB vs. 6 Open-Source Databases](assets/bench-db.svg)

- **AlienWeb vs. C, Go & Node.js** ([raw JSON](../bench/web/results.json), [AlienWeb Guide](ALIEN-WEB-GUIDE.md#benchmarks-and-tuning)):

![AlienWeb vs. C, Go & Node.js](assets/bench-web.svg)

- **AlienDW vs. DuckDB, Polars, DataFusion & SQLite** ([raw JSON](../bench/dw/results.json), [AlienDW Guide](ALIEN-DW-GUIDE.md#5-benchmarks)):

![AlienDW vs. DuckDB, Polars, DataFusion & SQLite](assets/bench-dw.svg)

---

## 6. Workload 5: Lean 4 Formal Verifiability

**Why measure formal verifiability?** Unit tests only verify sampled inputs; formal verification in a proof assistant like **Lean 4** mathematically proves that invariants (bounds safety, algebraic laws, security rules, termination) hold across **every possible input**, catching subtle corner cases that tests miss and giving AI-generated code an unforgeable correctness gate. This benchmark measures how much friction each language adds when trying to prove real code correct.

Pure-by-default semantics (no mutable globals, no pointer aliasing, no `unsafe` blocks, no signed-overflow UB, plus managed GC) let [`build/alien-lean`](../tools/xa_lean.aln) mechanically extract unmodified Alien source directly into kernel-checked **Lean 4** (`0 sorry`, `0 sorryAx`), eliminating the manual heap, aliasing, framing, and `int64_t` overflow hypotheses required to verify C11 code and avoiding the static mutation/pointer/unsafe/FFI hazards found in Erlang, Node.js, Python, Rust, Go, and C11. Browse concrete extracted proofs in [`bench/verify/contracts_demo.lean`](../bench/verify/contracts_demo.lean) (13 auto-proved "freebie" theorems with zero handwritten Lean) and [`bench/verify/alien_proofs.lean`](../bench/verify/alien_proofs.lean) (8 universal theorems over [`bench/verify/alien_extracted.lean`](../bench/verify/alien_extracted.lean)), or see [Why Formal Verification & Example Workflows](verification-and-security.md#why-formal-verification-and-why-lean-4).

![Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter](assets/bench-verification.svg)

<!-- BENCH:VERIF_TABLE:START -->
#### Static Verification-Surface Audit (`bench/mini_alien.*`, All 7 Languages)

| Verification-Surface Metric | **Alien** | Erlang/OTP | Python | Rust | Go | Node.js | C11 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Total LOC / Functions | **1,318 / 79** | 1,642 / 83 | 1,641 / 95 | 2,458 / 44 | 3,182 / 73 | 1,899 / 71 | 2,839 / 90 |
| Mutable globals | **0** | 0 | 2 | 0 | 6 | 2 | 0 *(1 atomic)* |
| Mutating bindings / `RefCell` | **0** | 0 | 103 mut sites | 124 `mut` + 10 `RefCell` | 316 mut sites | 523 mut sites | unmanaged |
| Raw ptr derefs / `malloc`+`free` | **0 / 0** | 0 / 0 | 0 / 0 | 1 / 0 | 17 / 0 | 0 / 0 | 716 / 18 |
| `unsafe` blocks / FFI (`dlopen`/plugin) | **0 / 0** | 0 / 0 | 0 / 0 | 2 / 9 | 0 / 1 | 0 / 0 | ALL* / 4 |
| Signed `int64_t` overflow UB sites | **0** | 0 | 0 | 0 | 0 | 0 | 230 |
| Dynamic `exec`/`eval` | **0** | 2 | 1 | 0 | 2 | 1 | 0 |
| **Total counted hazards** | **0** | 2 | 106 | 146 | 342 | 526 | 968 |
| GC managed | **YES** | YES | YES | no | YES | YES | no |
| Compiler pure enforcement | **YES** | no | no | no | no | no | no |
| Direct 1-to-1 Lean 4 extraction | **YES (`3.45 ms`)** | no | no | no *(Charon/Aeneas)* | no | no | no *(CompCert/VST)* |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

| Lean 4.36.0 Metric | **Alien** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **3.45 ms** *(1,255 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **103 LOC** *(77 code LOC)* | 514 LOC *(423 code LOC)* | **4.99x** *(5.49x code)* |
| Total Lean LOC (auto + handwritten) | 1,358 LOC | 514 LOC | 0.38x |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (+1 cor.) (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

In addition to the 7 benchmark theorems, `make verify` kernel-checks **512 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

---

## 7. Token Efficiency, Code & Binary Footprint

### 7.1 Agent Token Efficiency & Code Compactness

Pure S-expressions, 1-token polymorphic defaults, GC (eliminating ownership/lifetime boilerplate), and hygienic macros give Alien the lowest estimated LLM token cost, non-comment LOC, code byte size, and gzip entropy across all 7 implementations of `bench/mini_alien.*` ([`bench/mini_alien.aln`](../bench/mini_alien.aln)).

![Agent Token Efficiency & Code Compactness](assets/bench-tokens.svg)

<!-- BENCH:TOKEN_TABLE:START -->
| Language | Code LOC | Code Bytes | Est. LLM Tokens (`chars/4`) | Lex Tokens | Gzip Entropy | Ratio vs Alien |
|---|---:|---:|---:|---:|---:|---:|
| **Alien (`mini_alien.aln`)** | **1,177** | **47.9 KB** | **11,982** | 12,599 | **9.1 KB** | **1.00x** |
| Python (`mini_alien.py`) | 1,356 | 49.3 KB | 12,326 | 10,383 | 10.4 KB | 1.03x |
| Erlang (`mini_alien.erl`) | 1,498 | 62.1 KB | 15,538 | 17,412 | 11.0 KB | 1.30x |
| Node.js (`mini_alien.js`) | 1,754 | 70.2 KB | 17,548 | 18,900 | 15.6 KB | 1.46x |
| Go (`mini_alien.go`) | 2,969 | 73.0 KB | 18,258 | 20,058 | 17.5 KB | 1.52x |
| Rust (`mini_alien.rs`) | 2,327 | 88.3 KB | 22,070 | 17,546 | 15.0 KB | 1.84x |
| C11 (`mini_alien.c`) | 2,558 | 90.2 KB | 22,546 | 20,880 | 17.9 KB | 1.88x |

*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. Note that S-expression parentheses are counted individually in `Lex Tokens` (where Python (`mini_alien.py`) is lowest) while Alien has the fewest non-comment LOC, code bytes, estimated LLM tokens, and compressed gzip entropy across all 7 languages.*
<!-- BENCH:TOKEN_TABLE:END -->

### 7.2 Code & Compiled Binary Footprint

Total source size and compiled binary/bytecode footprint across all 7 languages. Alien emits standalone, fully static zero-libc ELF64 executables that need only the Linux kernel.

![Code & Compiled Binary Footprint (7 Languages)](assets/bench-code-and-binary.svg)

<!-- BENCH:CODE_TABLE:START -->
| Arm | Compile (med) | Compile (min) | Binary / Bytecode | Deps / Runtime | Source LOC | Source Bytes | Est. LLM Tokens |
|---|---:|---:|---:|---|---:|---:|---:|
| **Alien (`-O1`)** | **34.32 ms** | 33.60 ms | **367.4 KB** | **static (0 libc)** | **1,318** | **51.9 KB** | **~12,986** |
| **Alien (`-O2`)** | **42.39 ms** | 42.11 ms | **372.4 KB** | **static (0 libc)** | **1,318** | **51.9 KB** | **~12,986** |
| Go (`go1.27.3`) | 69.23 ms | 67.39 ms | 5.65 MB | dynamic (1 libs) | 3,182 | 76.1 KB | ~19,025 |
| Erlang (`erlc`, BEAM OTP 26) | 929.50 ms | 920.07 ms | 38.0 KB | BEAM OTP 26 | 1,642 | 65.3 KB | ~16,336 |
| C11 (`gcc -O0`) | 171.33 ms | 170.75 ms | 71.9 KB | dynamic (1 libs) | 2,839 | 94.2 KB | ~23,562 |
| C11 (`gcc -O2`) | 816.53 ms | 812.28 ms | 65.7 KB | dynamic (1 libs) | 2,839 | 94.2 KB | ~23,562 |
| Rust (`rustc -O0`) | 544.13 ms | 535.57 ms | 11.22 MB | dynamic (2 libs) | 2,458 | 90.3 KB | ~22,587 |
| Rust (`rustc -O`) | 2,090.34 ms | 2,049.70 ms | 10.78 MB | dynamic (2 libs) | 2,458 | 90.3 KB | ~22,587 |
| Node.js (v24.19.0) | n/a | n/a | n/a | Node.js v24.19.0 | 1,899 | 72.7 KB | ~18,167 |
| Python (CPython 3.12.16) | n/a | n/a | n/a | CPython 3.12.16 | 1,641 | 52.8 KB | ~13,197 |
<!-- BENCH:CODE_TABLE:END -->

---

## 8. Additional A/B Harnesses

Interleaved harnesses compare two compiler builds, or Alien against other languages, on focused workloads; each benchmark prints a checksum, digest prefix or certified answer so the results can be compared:

| Harness | Measures | Usage |
|---|---|---|
| [`bench/f64_bench_run.aln`](../bench/f64_bench_run.aln) | Ryu `f64` printing, Eisel-Lemire parsing, and shortest round-trips ([`bench/f64_bench.aln`](../bench/f64_bench.aln)) | `bench/f64_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]` |
| [`bench/hmac_bench_run.aln`](../bench/hmac_bench_run.aln) | SHA-256/HMAC-SHA256 on 64 MiB bulk data and 300,000 small messages ([`bench/hmac_bench.aln`](../bench/hmac_bench.aln)) | `bench/hmac_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]` |
| [`bench/map_key_prepare.aln`](../bench/map_key_prepare.aln) | One `map-keys` call over keys that share an `n`-node graph | compile it, then run `--call bench-deep --args '(8192)'` |
| [`bench/sat/run.aln`](../bench/sat/run.aln) | Pure CDCL SAT ([`exp.sat`](../lib/exp/README.md#expsat-sataln)) against C `-O3`, Go, Node.js and Python implementations of the same search (identical conflict, decision and propagation counts) on 21 generated instances (random 3-SAT, pigeonhole, Tseitin, mutilated chessboard, Ramsey, Sudoku, N-Queens, coloring, multiplier miters); every answer is certified before timing ([`bench/sat/README.md`](../bench/sat/README.md)) | `bench/sat/run.aln [--reps N] [--pin CPU] [--quick] [--baseline-rev REV]` |
| [`bench/sat/differential.aln`](../bench/sat/differential.aln) | `exp.sat` soundness: 1,013 instances at `-O1`, `-O2`, GC64K and AArch64 against the C comparator (optionally ASan+UBSan), the legacy API and a baseline revision, plus hostile DIMACS/DRAT fuzzing | `bench/sat/differential.aln [--count N] [--sanitize] [--baseline-rev REV] [--fuzz N]` |
| [`bench/word_bench_run.aln`](../bench/word_bench_run.aln) | One build, not two: a `bytes-u56-at` word scan, a `strbuf-push-u56!` word append and an `fxmulhi` multiply chain against their former idioms and a `gcc -O2` baseline ([`bench/word_bench.aln`](../bench/word_bench.aln), [`bench/word_bench.c`](../bench/word_bench.c)); kernel time only, checksums cross-checked | `PIN=4 bench/word_bench_run.aln [--reps N] [--compiler PATH]` |

---

## 9. Reproducing & Auto-Updating

Running `make bench`, `./bench/acr/conc_bench/run_conc_bench.sh`, or `make verify` automatically refreshes all 12 SVG charts and delimited Markdown tables whenever full results are written (unless `UPDATE_BENCH_DOCS=0`). For Alien-ML, after `./bench/ml/run_bench.aln` successfully writes `--out-json`, if that path resolves to `<repo>/bench/ml/results.json` and `UPDATE_BENCH_DOCS` is not `0`, it runs `tools/scripts/update-bench-docs.aln --root <repo>`; otherwise it prints a skip message:

```bash
make all                                                               # Build self-hosted compiler + all 14 native tools
make bench                                                             # Workloads 1-4 across 7 languages (writes bench/results.json + updates charts/docs)
./bench/acr/conc_bench/run_conc_bench.sh                               # 6-language ACR concurrency suite (writes bench/acr/conc_bench/results.json + updates charts/docs)
./bench/ml/run_bench.aln --out-json bench/ml/results.json --with-infer # Alien-ML CPU + quantized inference (writes bench/ml/results.json; updates docs if path resolves to <repo>/bench/ml/results.json)
make verify                                                            # Workload 5 Lean 4 proofs (writes verif_results.json + updates charts/docs)
make update-bench-docs                                                 # Regenerate all 16 managed outputs (12 docs/assets/bench-*.svg charts + 4 Markdown docs)
```

Check whether committed charts and tables match the latest JSON data (pure Alien, zero Python):

```bash
PATH="$PWD/build:$PATH" ./tools/scripts/update-bench-docs.aln --check
```

To run [`./bench/run_bench.aln`](../bench/run_bench.aln), [`./bench/acr/conc_bench/run_conc_bench.sh`](../bench/acr/conc_bench/run_conc_bench.sh), [`./bench/ml/run_bench.aln`](../bench/ml/run_bench.aln), or [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) without modifying documentation files, pass `UPDATE_BENCH_DOCS=0`.
