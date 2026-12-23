# Mini-Alien Benchmark Methodology

Head-to-head benchmark implementing the **exact same 4-workload Mini-Alien core** (S-expression parser and static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and 20-function dynamic live codegen) plus **Workload 5: Formal Verifiability with Lean 4**, across **7 languages and 10 execution arms**: Alien (`-O1` / `-O2`), C11 (`gcc -O0` / `-O2`), Rust (`rustc -O0` / `-O`), Go, Erlang/OTP, Node.js (V8), and Python.

Current numbers, charts, and summaries live in **[Benchmarks & Charts](../docs/benchmarks.md)**, generated from the machine-readable results of the latest full run ([`results.json`](results.json), [`verify/verif_results.json`](verify/verif_results.json)). The exact workload contract (CLI, output formats, node-counting rules) is in [`SPEC.md`](SPEC.md).

---

## Workloads

- **1:**
  - **Workload:** `parse-audit`
  - **Input:** the assembled compiler `build/xa_compiler_all.aln`
  - **Exact output line:** `AUDIT defuns=<D> forms=<F> nodes=<N> issues=<I>`
- **2:**
  - **Workload:** `eval-symbolic`
  - **Input:** [`workload_eval.aln`](workload_eval.aln) (50k-deep TCO, closures, persistent maps)
  - **Exact output line:** `EVAL <sexp>`
- **3:**
  - **Workload:** `parallel-batch`
  - **Input:** frozen 18-file corpus ([`corpus.tar.gz`](corpus.tar.gz), [`corpus.sha256`](corpus.sha256)) extracted to `build/bench_corpus/`, repeated 4 times (72 jobs) on 4 OS-level workers
  - **Exact output line:** `PAR files=72 defuns=<D> forms=<F> nodes=<N>`
- **4:**
  - **Workload:** `live-codegen`
  - **Input:** 20 generated functions x 50,000 iterations
  - **Exact output line:** `CODEGEN n=20 checksum=<C>`
- **5:**
  - **Workload:** Lean 4 verifiability
  - **Input:** `mini_alien.*` sources plus the [`verify/`](verify/) proof suites
  - **Exact output line:** theorem counts, hypotheses, static hazards

## Execution Arms & Fairness

- **Alien**: `-O1` and `-O2` builds from `build/alien-compiler`, emitted as static zero-libc ELF64 binaries through the AIR pipeline, using 1-token defaults with gradual type hints, 32-way HAMT maps, `pmap`, scoped `with-arena`, and the in-process W^X JIT (`xa-jit-call`) for `live-codegen`.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, a persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses a symbol interner, a rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Go uses native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`; Erlang uses BEAM persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`; Node.js uses flat typed-array arenas, FNV-1a byte interning, a persistent 32-way HAMT, `worker_threads` with `SharedArrayBuffer`/`Atomics`, and `new Function` (running the resolved `process.execPath` binary directly to avoid shell wrapper overhead); Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`.
- **Bit-for-bit output parity**: every arm must print exactly the same stdout as the first arm on every workload, or the run fails with `PARITY MISMATCH`.

## Measurement Protocol (`bench/run_bench.aln`)

- **Cold compile**: median and minimum of 3 cold builds per compiled arm, plus binary size and `ldd` dependency classification (`static (0 libc)` vs dynamic).
- **Steady-state runtime**: median of 5 runs for `parse-audit`, `eval-symbolic`, and `parallel-batch`, and of 3 runs for `live-codegen`.
- **Code footprint**: comments are stripped before measuring non-comment LOC, code bytes, estimated LLM tokens (`chars/4`), lexical tokens, and `gzip -9` entropy.
- **Verifiability** (`make verify`, `bench/verify/run_verify.aln`): a static verification-surface audit of all 7 implementations (mutable globals, mutation sites, raw pointer operations, `unsafe`/FFI, signed-overflow UB sites, dynamic `eval`) and live Lean 4 kernel proofs of the same 7 universally quantified theorems for mechanically extracted Alien versus a handwritten C11 machine model.
- **Results**: full runs write `bench/results.json` and regenerate all **16 managed outputs** (**12 SVG charts** under `docs/assets/charts/bench-*.svg` plus **4 Markdown docs**: `README.md`, `docs/benchmarks.md`, `docs/concurrency-guide.md`, and `docs/ml.md`) via `tools/scripts/update-bench-docs.aln` (skipped with `UPDATE_BENCH_DOCS=0`); runs with skipped optional arms write `bench/results.partial.json` instead. Missing optional toolchains are reported as `[SKIP]`.

> **`live-codegen` methodology (read before quoting the speedup):** the Alien arm is an in-process W^X JIT: the 20 generated functions are compiled and executed inside one already-running Alien process, and the figure excludes Alien's own compiler start-up/compile time (`1-shot` = the single `--jit-aln` invocation). Erlang compiles forms in-VM, Node.js compiles functions in-process via V8 (`new Function`), Python uses `exec`, and the C, Rust, and Go arms fork a compiler (`cc`/`rustc`/`go build`) for the generated functions and then load the result. The ratio therefore measures *dynamic code generation latency* (JIT vs. fork+exec of an AOT compiler), not compiler speed or generated-code quality, and should not be read as "Alien is Nx faster than C/Rust" in general. Node.js and Python have no AOT compile step (`n/a`).

---

## Honest Trade-Off Analysis

- **Where Alien is strongest**:
  - **Steady-state Mini-Alien performance**: in `bench/results.json`, Alien `-O2` leads every Mini-Alien workload (`parse-audit`, `eval-symbolic`, `parallel-batch`, and `live-codegen`), combining scoped `with-arena` bump allocation, 32-way HAMT, `pmap`, and in-process W^X JIT.
  - **Cold compilation speed** with zero external toolchain dependencies (no assembler, linker, or libc).
  - **Live runtime codegen** through the in-process W^X JIT, versus fork+exec of an AOT compiler in C, Rust, and Go.
  - **Formal verifiability**: mechanical AST -> Lean 4 extraction, far less handwritten proof code, a single side-condition hypothesis, and `0` static hazards.
  - **Agent token cost**: the most compact implementation by LOC, bytes, estimated LLM tokens, and gzip entropy.
- **Where C / Rust (`gcc -O2` / `rustc -O`) retain trade-off advantages**: smaller dynamic executables on tiny single-file programs, mature cross-platform hardware/ecosystem bindings, and lower raw memory or syscall overhead on select low-level server/runtime paths (documented in each stack benchmark suite below), at the cost of slower cold compilation, larger source/token footprints, and far higher verification effort.
- **Where Python wins**: zero compile step on throwaway scripts whose runtime is tiny and where third-party ecosystem libraries matter more than throughput or formal verifiability.

---

## Other Benchmark Suites

In addition to the 7-language Mini-Alien core here, specialized suites under `bench/` measure each subsystem against matched open-source baselines:

- **ACR Concurrency & HTTP/1.1 (6 languages)**: [`bench/acr/conc_bench/`](acr/conc_bench/)
- **Alien-ML (CPU, NVIDIA A100-80GB, 4xA100 Multi-GPU & GGUF `llama.cpp`)**: [`bench/ml/`](ml/)
- **AlienDB (7 Databases, AlienGraph, SIMD Vector HNSW/BQ1/PQ8, BM25 FTS/JSONB & 16 MiB Pager)**: [`bench/db/`](db/)
- **AlienWeb (Core, 14-Stack & Extended HTTP/2, HTTP/3, CDC, Wasm RPC)**: [`bench/web/README.md`](web/README.md)
- **AlienWeb TechEmpower-Style 5-Endpoint HTTP + AlienDB Suite**: [`bench/web/techempower/README.md`](web/techempower/README.md)
- **AlienTouch (VM/AOT/Direct ARM64 & Live iOS 26.2 / Android 15 Iteration Captures)**: [`bench/touch/`](touch/)
- **AlienDW (OLAP Q1-Q10, 20M Out-of-Core, Arrow/Parquet, Distributed Raft/S3/TCP, 22-Query TPC-H, Multimodal & Single/Multi-GPU A100 OLAP)**: [`bench/dw/`](dw/)
- **Extension Library Cross-Language Benchmarks (JSON, Regex, SHA-256/HMAC, Base64, DEFLATE, CSV, URL, Unicode)**: [`bench/xlang/README.md`](xlang/README.md)

---

## Reproduce

```bash
make all
make bench    # Workloads 1-4 (7 languages: Alien vs C vs Rust vs Go vs Erlang vs Node.js vs Python)
make verify   # Workload 5 (alien-lean extraction + Lean 4 kernel proofs + audit)
```
