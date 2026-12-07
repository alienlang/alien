<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lockup-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lockup-light.svg">
    <img alt="Alien (Agent Language: Immutable, Effect-safe, Native)" src="docs/assets/alien-lockup-light.svg" width="520">
  </picture>
</p>

# The Alien Stack

**One pure, native, formally verifiable language across systems, databases, web, mobile, browser, ML, analytics, and operating systems, with automatic rendering into TypeScript, Python, Swift, Kotlin, SQL, Rust, Go, C++20, and Erlang so humans never have to read Lisp.**

<p align="center">
  <a href="#1-language"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-core-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-core-light.svg"><img src="docs/assets/stack/tile-core-light.svg" alt="Alien Language: AIR and Proofs" width="168"></picture></a>
  <a href="#2-database-aliendb"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-db-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-db-light.svg"><img src="docs/assets/stack/tile-db-light.svg" alt="AlienDB: AQL and Vector" width="168"></picture></a>
  <a href="#3-web-alienweb"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-web-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-web-light.svg"><img src="docs/assets/stack/tile-web-light.svg" alt="AlienWeb: HTTP and RPC" width="168"></picture></a>
  <a href="#4-mobile-alientouch"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-touch-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-touch-light.svg"><img src="docs/assets/stack/tile-touch-light.svg" alt="AlienTouch: iOS and Android" width="168"></picture></a>
  <br>
  <a href="docs/ALIEN-BROWSER-DESIGN.md"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-browser-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-browser-light.svg"><img src="docs/assets/stack/tile-browser-light.svg" alt="AlienBrowser: AML and Sandbox" width="168"></picture></a>
  <a href="#5-machine-learning-alien-ml"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-ml-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-ml-light.svg"><img src="docs/assets/stack/tile-ml-light.svg" alt="Alien-ML: PTX and LLMs" width="168"></picture></a>
  <a href="#6-data-warehouse-aliendw"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-dw-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-dw-light.svg"><img src="docs/assets/stack/tile-dw-light.svg" alt="AlienDW: OLAP and GPU" width="168"></picture></a>
  <a href="#7-operating-system-alienos"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/tile-os-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/tile-os-light.svg"><img src="docs/assets/stack/tile-os-light.svg" alt="AlienOS: Microkernel" width="168"></picture></a>
  <br>
  <a href="#1-language"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/stack/foundation-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/stack/foundation-light.svg"><img src="docs/assets/stack/foundation-light.svg" alt="10 Native and Wasm Targets, Direct PTX, Zero libc, Lean 4 Proofs, 9-Language Views" width="684"></picture></a>
</p>

For updates follow [@yarivs](http://x.com/yarivs).

| Pillar | What it replaces | Headline performance | Intro & Docs |
|---|---|---|---|
| **[1. Language](#1-language)** | C/C++, Rust, Go, Erlang, Python, Node.js | 19.3x-60.9x faster compiles (~34 ms cold); beats C `-O2`, Rust `-O`, Go, Node; [six-language ACR benchmarks](bench/acr/conc_bench/README.md) | [Language Intro](docs/language-intro.md) · [Guide](docs/language-guide.md) |
| **[2. Database (AlienDB)](#2-database-aliendb)** | SQLite, LMDB, RocksDB, Valkey, hnswlib, FTS5 | 8.3x LMDB & 12.9x SQLite PK; HNSW beats C++ `hnswlib` (23.5k uniform / 69.8k clustered QPS); BM25 1.5x-55x FTS5; 1M pager beats LMDB 4/4 & SQLite 4/4; AlienQL-only engine with distributed AQL and Cahill cross-shard SSI | [AlienDB Guide](docs/ALIEN-DB-GUIDE.md) |
| **[3. Web (AlienWeb & AlienMVC)](#3-web-alienweb)** | Go `net/http`, Node.js, Nginx, gRPC | 474.6k req/s JSON API (2.21x Go, 3.66x Node); 574.8k RPC/s (beats C); 110.4k pages/s escaped SSR (1.23x C, 18.0x Go); TLS 1.3 + HTTP/2 1.28x Go; AlienMVC full-stack board in 211 LOC (2.5x smaller than Raw AlienWeb, 2.4x than Go), 53.9k req/s `422` SSR | [AlienWeb Guide](docs/ALIEN-WEB-GUIDE.md) · [AlienMVC Guide](docs/ALIEN-MVC-GUIDE.md) |
| **[4. Mobile (AlienTouch)](#4-mobile-alientouch)** | SwiftUI, Android SDK/Compose, React Native | 0.17 ms iOS / 0.33 ms Android frames; 106x faster iOS & 234x faster Android live edits with preserved state | [AlienTouch Guide](docs/EXP-TOUCH.md) · [Examples](examples/touch/README.md) |
| **[5. Machine Learning (Alien-ML)](#5-machine-learning-alien-ml)** | PyTorch, Triton, CUDA C++, NCCL glue | 53/7/0 (0 PyTorch wins) on A100-80GB 60-cell Llama-3 inference; 140/144 (97.2%) on 192-vCPU Genoa CPU; 1.05x-3.70x 4xA100 TP2/TP4 | [Alien-ML Guide](docs/ML-GUIDE.md) |
| **[6. Data Warehouse (AlienDW)](#6-data-warehouse-aliendw)** | DuckDB, ClickHouse, Polars, DataFusion | AlienQL (`AQL`)-only: beats DuckDB/ClickHouse/Polars/DataFusion on Core 1M, ClickBench 1M & TPC-H SF1 (1.08 ms Q6, 13.8 ms Q1); 850 ms disk spill @ 108 MB RSS (DuckDB OOM); 1B-row 8xA100 Q6 in 1.86 ms & 11.7x zero-copy GPU VRAM OLAP->ML | [AlienDW Guide](docs/ALIEN-DW-GUIDE.md) |
| **[7. Operating System (AlienOS)](#7-operating-system-alienos)** | C microkernels, Go/Node IPC glue, POSIX ambient authority | 5/5 `/dev/kvm` Ring-0 syscalls match/beat C `-O3`; multi-domain CR3+PCID IPC 10.1x (0.99x C) & fault+respawn 106x Linux; 1,000 domains in 1.18 ms (118x Linux); 865 us warm / 2.57 ms cold KVM boot | [AlienOS API](docs/ALIEN-OS-API.md) · [Boot](docs/ALIEN-OS-BOOT.md) · [Design](docs/ALIEN-OS-DESIGN.md) |

> **Try the Full Alien Stack Live in Your Browser (Zero Server):** Launch the **[AlienPic Full-Stack Wasm Playground](https://yariv.github.io/alien/playground/)**, running real **Alien-UI**, **AlienWeb**, **AlienDB** (MVCC + AlienGraph + WAL), **AlienDW** (columnar `ALNDW1` SQL analytics up to 50K events), **Alien-ML** (live in-browser `DCNv2` + 2-head Virality training & real-time feed re-ranking), and an on-demand quantized **Mini-GPT** agentic assistant 100% client-side in WebAssembly ([Playground README](examples/alienpic/playground/README.md) · [Design Doc](docs/ALIENPIC-PLAYGROUND-DESIGN.md)).

> **Effortless Bug Prevention Across the Stack:** Because Alien is pure and immutable by default, adding a short contract to a function gives you strong, machine-checked prevention for whole classes of bugs that slip through other languages (memory corruption, data races, integer overflow, SQL and HTML injection, out-of-bounds indexing, and broken business invariants) across **every possible input**, not just the cases a unit test happened to try. Proofs are checked automatically by a small proof kernel with zero unproven gaps, and you never have to learn formal-methods tooling to benefit. Learn more in **[Why Formal Verification?](docs/verification-and-security.md#why-formal-verification-and-why-lean-4)** and inspect **[real bugs already caught in this repository](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**.

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lang-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lang-banner-light.svg">
    <img src="docs/assets/alien-lang-banner-light.svg" alt="Alien Language: Pure, Native, Self-Hosted and Verifiable" width="440">
  </picture>
</p>

## 1. Language

Alien is a pure-by-default, zero-libc native language compiling pure S-expression ASTs through one portable SSA compiler (**AIR**) straight to **[10 targets](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** across x86-64, AArch64, and WebAssembly (`wasm32`) with no external assembler, linker, or libc. Green actors, gradual-to-strict static types, machine-checked bug prevention, and 9-language code rendering come built in.

<!-- BENCH:HIGHLIGHTS_SPEED:START -->
- **Fast Compilation & Native Speed**: Compiles **7.5x–38.4x faster** than C `-O2` / Rust `-O` (~61 ms cold); in steady-state runtime, `-O2` beats `rustc -O` by up to **6.33x**, Node.js by up to **9.85x**, Go by up to **3.32x**, and `gcc -O2` by up to **2.90x** ([compile & runtime benchmarks](#1-language)).
<!-- BENCH:HIGHLIGHTS_SPEED:END -->
<!-- BENCH:HIGHLIGHTS_TOKENS:START -->
- **Zero Syntax Overhead & Lowest Token Cost**: Pure S-expression ASTs eliminate parser ceremony and ownership boilerplate, using **1.5x–1.9x fewer LLM tokens** than Node.js, Go, Rust, and C11 (fewest of all 7 benchmarked languages, including Python) and keeping cold compiles around **~61 ms** ([token charts](docs/benchmarks.md#7-token-efficiency-code--binary-footprint), [compile benchmarks](#1-language)).
<!-- BENCH:HIGHLIGHTS_TOKENS:END -->
<!-- BENCH:HIGHLIGHTS_CONC:START -->
- **Lock-Free Parallelism & Green Actors (`--acr`)**: Wins **5/5** concurrency benchmarks across 6 languages (**61.4 ns/hop** ping-pong, **469.6k req/s** HTTP/1.1 keep-alive, **50,000** live actors at **1.59 KB/actor**), unifying zero-copy fork-join (`par-let`/`pmap`/`pfold`), distributed actors, and opt-in ACR networking (TLS 1.3, HTTP/1.1/2/3, QUIC, WebSocket, gRPC, Raft, CRDTs; [Concurrency Guide](docs/concurrency-guide.md), [concurrency benchmarks](#1-language)).
<!-- BENCH:HIGHLIGHTS_CONC:END -->
- **Machine-Checked Safety, 10 Targets & Deterministic Self-Hosting**: Zero static verification hazards (vs 146 in Rust and 968 in C11) with built-in `--verify-native` and automatic mathematical proofs with zero unproven gaps ([real bugs caught](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)), compiling to [10 targets](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant) with a self-hosted 174-module compiler (`154` core + `20` opt-in ACR) certified at a byte-identical [Stage-2 == Stage-3 deterministic build](docs/language-intro.md#quickstart).

The headline ACR win count covers the four actor workloads and repeated-request HTTP/1.1. Across all six workloads, Alien led five; C led the unique-request-ID variant.

**Start here:** **[Language Intro & Walkthroughs](docs/language-intro.md)** (full examples, execution/checking continuum, compiler architecture, and Quickstart).

**Alien** (verified with `build/alien --verify-native --caps none`):

```lisp
(data (Option a)
  (None)
  (Some (val a)))

;; Extracts a positive payload, falling back to a non-negative default.
(def unwrap-positive ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))
  (match opt
    (None fallback)
    ((Some v) :when (> v 0) v)
    ((Some _) fallback)))

;; Debits an account without ever going negative or exceeding the starting balance.
(def debit-safe ((balance i64 (>= balance 0)) (spend i64 (>= spend 0)))
    -> (i64 (and (>= result 0) (<= result balance)))
  (if (> spend balance) 0 (- balance spend)))
```

**Rendered TypeScript** (live output of `build/alien-render --lang ts`):

```ts
// [Alien pure view (ts) | 2 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

export type Option<A> = { tag: "None" } | { tag: "Some"; val: A };
export function None<A>(): Option<A> { return { tag: "None" }; }
export function Some<A>(val: A): Option<A> { return { tag: "Some", val }; }

/** Extracts a positive payload, falling back to a non-negative default. */
/** @requires (fallback >= 0n) @ensures (result >= 0n) */
export function unwrapPositive(opt: Option<bigint>, fallback: bigint): bigint {
  const __xar_m = opt;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
    return fallback;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
    const v = __xar_m.val;
    if ((v > 0n)) {
      return v;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
    return fallback;
  }
  return null;
}

/** Debits an account without ever going negative or exceeding the starting balance. */
/** @requires (balance >= 0n) @requires (spend >= 0n) @ensures ((result >= 0n) && (result <= balance)) */
export function debitSafe(balance: bigint, spend: bigint): bigint {
  if ((spend > balance)) {
    return 0n;
  } else {
    return (balance - spend);
  }
}
```

> **Macros:** compile times are measured after macro expansion, which Alien caches by content hash, so the benchmark never rewards hand-unrolled or bloated code; no Mini-Alien implementation defines macros (Alien and every baseline; C keeps only the standard `_POSIX_C_SOURCE` feature-test define and Rust calls only standard-library macros such as `println!`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-compile-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-compile-light.svg"><img src="docs/assets/bench/lang-compile-light.svg" alt="Compile Time (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-parse-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-parse-light.svg"><img src="docs/assets/bench/lang-parse-light.svg" alt="Runtime: parse-audit (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-eval-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-eval-light.svg"><img src="docs/assets/bench/lang-eval-light.svg" alt="Runtime: eval-symbolic (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-parallel-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-parallel-light.svg"><img src="docs/assets/bench/lang-parallel-light.svg" alt="Runtime: parallel-batch (ms)" width="390"></picture>
</p>

<!-- BENCH:STEADY_SUMMARY:START -->
In runtime comparison on the `2.19M`-node corpus, Alien `-O2` beats `rustc -O` by **2.53x** on `parse-audit` (`116.1` vs `294.0 ms`) and **6.33x** on `parallel-batch` (`24.5` vs `155.2 ms`, zero-copy `pmap` + `with-arena`), beats Go by **2.50x** on `eval-symbolic` (`9.2` vs `23.0 ms`), beats Node.js by **2.4x–9.8x**, Erlang/BEAM by **6.5x–18.0x**, and Python by **19.7x–47.4x**, and beats `gcc -O2` (`150.4` / `71.2 ms`), while compiling **7.5x–38.4x faster** than C `-O2` / Rust `-O`, **1.2x** faster than Go (`-O1`), and **7.8x–13.3x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

**ACR benchmarks:** [Six-language concurrency and HTTP/1.1](bench/acr/conc_bench/README.md) · [Four-language protocol and scale suite](bench/acr/proto_bench/README.md).

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
On `W=4` workers (median of 5 runs, zero external packages, verified identical checksums), Alien ACR (`--acr -O2`) leads `pingpong` at **61.4 ns/hop** (**2.51x** faster than Go, **3.20x** faster than Node.js, **3.62x** faster than Erlang, **139x** faster than C pthreads, and **146x** faster than Rust `std`, at `1.35 MB` VmHWM), delivers **469.6k req/s** on HTTP/1.1 keep-alive (**5.29x** Node.js, **2.75x** Go `net/http`, and **2.47x** Erlang with full actor-per-connection isolation), beats Erlang on both `ring` (`130.9` vs `351.6 ns/hop`, **2.55x** faster than Node.js, **1.39x** faster than Go) and `churn` (`0.51` vs `3.32 us/actor`, **45.9x–74.2x** faster than C/Rust), and scales to `50,000` simultaneously live actors on 4 workers (where C/Rust hit OS-thread limits at `1,000`, while Go, Node.js, and Erlang use `2.79`, `3.65`, and `3.91 KB/actor` vs Alien's `1.59 KB/actor` guarded stacks).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

On `b429e9642`, all **180 concurrency samples** and **140 protocol samples** matched their expected checksums, with no failures or skips. Alien led throughput on repeated-request HTTP/1.1; C led the unique-request-ID variant at **451,741.5 req/s**, versus Alien's **427,213.5 req/s**.

Alien reached **183,055.27 req/s** on keep-alive HTTPS, **1,682.19 req/s** with a full TLS 1.3 handshake per request (with the default client offering hybrid `X25519MLKEM768` + `X25519` key shares since `b3dbaf3d0`; negotiated group not recorded), and **99,443.60 calls/s** on gRPC over TLS. At 500,000 live actors it used **1.59 KiB/actor**. The scorecards above include the full Wave 10 comparisons.

The [ACR runners](docs/ACR.md#test-gates-make-test-acr-make-test-acr-a64) configure **619 x86-64** and **150 AArch64** top-level checks. These are configured cases, not pass totals. See the [ACR Lean README](bench/verify/acr/README.md) for proof coverage.

<details>
<summary>Full 7-language headline table</summary>

<!-- BENCH:HEADLINE_TABLE:START -->
| Metric (Compile & Runtime Separate) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Go (`go1.27.3`) | Node.js (v24) | Erlang (BEAM OTP 26) | Python (CPython 3.12) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Cold Compile** | **61.4 / 104.4 ms** | 157.3 / 780.0 ms | 503.2 / 2,359.2 ms | 76.2 ms | n/a | 815.3 ms | n/a |
| **Runtime:** `parse-audit` (`2.19M` nodes) | **197.7 / 116.1 ms** | 343.1 / 150.4 ms | 1,089.9 / 294.0 ms | 139.8 ms | 283.9 ms | 751.3 ms | 2,283.1 ms |
| **Runtime:** `eval-symbolic` (`50k` TCO + HAMT) | **10.1 / 9.2 ms** | 21.8 / 12.9 ms | 74.0 / 18.8 ms | 23.0 ms | 86.1 ms | 165.7 ms | 374.0 ms |
| **Runtime:** `parallel-batch` (`72` files, `6.13M` nodes) | **28.6 / 24.5 ms** | 207.5 / 71.2 ms | 502.0 / 155.2 ms | 81.5 ms | 241.4 ms | 413.1 ms | 1,162.4 ms |
| **Runtime:** `live-codegen` (`20` fns x `50k`)<sup>1</sup> | **20.9 ms** *(1-shot 29.3)* | 685.0 / 723.0 ms | 3,030.0 / 3,097.9 ms | 6,555.2 ms | 50.2 ms | 273.1 ms | 138.2 ms |
| **Lean 4 Verify** (7 thms / hyps / hazards) | **103 LOC / 1 / 0** | 514 LOC / 53 / 968 | manual / 146 | no verifier / 342 | no verifier / 526 | no verifier / 2 | no verifier / 106 |
| **Code Tokens / LOC / Binary** | **12.0k tok / 1,177 LOC / 355–381 KB** | 22.5k tok / 2,558 LOC / 66 KB | 22.1k tok / 2,327 LOC / 10.78 MB | 18.3k tok / 2,969 LOC / 5.65 MB | 17.5k tok / 1,754 LOC | 15.5k tok / 1,498 LOC / 38 KB | 12.3k tok / 1,356 LOC |
<!-- BENCH:HEADLINE_TABLE:END -->

<sup>1</sup> *`live-codegen` is not a like-for-like compiler comparison: Alien uses its in-process W^X JIT (compile time of the host binary excluded from steady-state), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Node.js uses `new Function`, Python uses `exec`, and C/Rust/Go fork `cc`/`rustc`/`go build -buildmode=plugin`; it measures dynamic-codegen latency rather than general compiler throughput.*

</details>

**Deep links:** [Language Intro](docs/language-intro.md) · [Language Guide](docs/language-guide.md) · [10 Targets & FFI](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant) · [Concurrency & ACR](docs/concurrency-guide.md) · [Why Verification & Caught Bugs](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification) · [All Benchmarks](docs/benchmarks.md) · [Compiler Internals](docs/internals.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-banner-light.svg">
    <img src="docs/assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

## 2. Database (AlienDB)

**AlienDB (`lib/exp/db/`, 40 modules)** lets you start small as an embedded local library (`214 KiB` reactive / `263 KiB` full Mach-O arm64 `.o` with zero external runtime) and scale out to elastic online-splitting multi-shard clusters with HA Raft and cross-shard 2PC. Typed schemas and verified transactions compile directly to native packed B+Tree, 4 KiB buffer-pool pager, HAMT, SIMD columnar, SIMD HNSW/BQ1/PQ8 vector, BM25 full-text, and binary `JSONB`/GIN loops. AlienDB executes **AlienQL (AQL)** only: typed DSL queries plus the composable `exp.db.aql` engine (composite indexes, joins, windows, aggregates, materialized views, multimodal search) and the distributed `exp.db.acr_dist_aql` cluster, served natively over the typed binary `ALNR` v1 RPC (`exp.db.acr_alnr_srv`) or embedded as a pure `wasm32` library (`exp.db.embed_wasm`). There is no SQL execution engine and no PostgreSQL wire protocol; SQL is kept for rendering only (`exp.db.sql_render` emits parameterized PostgreSQL / SQLite SQL for external databases and exports).

- **Head-to-head speed across 7 databases, vector search, full-text, larger-than-RAM & mobile hardware:** Beats LMDB (**8.3x**) and SQLite3 (**12.9x**) on 500k PK lookups; runs 1M-row columnar aggregations in **1.03 ms** (**7.7x** DuckDB, **31.1x** SQLite3); beats C++ `-O3 -march=native` `hnswlib` v0.8.0 on **both** Uniform (**23,528 vs 16,866 QPS**, **956 vs 1,274 ms** build) and Clustered (**69,799 vs 48,470 QPS**, **307 vs 380 ms** build) 10k x 128-d HNSW plus 100k x 128-d 1/4/8-core (`vec-shared-pool` zero-copy `67.6 MB`: **111.5k vs 83.5k QPS** clustered, **76.1k vs 62.0k QPS** uniform) and 32x-compressed BQ1 (**25.1k QPS** raw); beats SQLite 3.46.1 FTS5 on **both** index build (**1.51x**) and BM25 queries (**12.9x-55.0x**, up to **312k QPS**) plus Hybrid HNSW+BM25 RRF (**12.3k QPS**), JSONB GIN (**162x** vs unindexed) and a JSONB path-expression index (**317 ns** equality vs SQLite 3.54.1 `705 ns`, **2.22x**); sweeps **RocksDB, LMDB AND SQLite3 4/4** on 1M-row fixed-16 MiB-pool OLTP (`exp.db.pager`, median of 5: `pager-put-batch` Load **786.6 ms** vs RocksDB `892.4 ms`, Point Get **411.9 ms** vs LMDB `807.3 ms`, Range Scan **9.9 ms** vs LMDB `27.6 ms`, `pager-update-batch` Update **118.5 ms** vs RocksDB `176.5 ms`) and scales variable-schema `exp.db.pager_schema` tables to **10M rows** in a 16 MiB pool (`168 MiB` VmHWM: load **1.73x**, gets **1.81x**, scan **3.6x** RocksDB); the native `ALNR` v1 RPC beats PostgreSQL 17.2 6-RTT SQL **8/8** and 1-RTT PL/pgSQL **6/8** TPCB configurations (**12,995 vs 9,040 TPS** at 16 clients with `fdatasync`); the pure `wasm32` AQL library ships in `230 KB` gzip (vs `360 KB` `sql.js`) with **80.7x** faster 50k PK lookups; and runs natively on Apple M4 Pro (**13.2x** SQLite3, `214 KiB` reactive `.o`) and Android 15 AArch64 (`460 KiB` static ELF: **696 ms** 1M gets, **16.2 ms** scan, **47.0 ms** 1M bulk load, **260.6k QPS** BM25, **36.5k QPS** JSONB GIN, **8.6k QPS** Hybrid RRF).
- **Machine-checked safety & crash resilience:** **182 machine-checked public proofs** with zero unproven gaps (10 mechanically extracted transaction contracts + **172 sealed public theorems** [67 private lemmas, 0 `sorry`, 0 custom axioms, Lean 4.36.0] in [`AlienDbSafety.lean`](bench/verify/db/AlienDbSafety.lean) covering MVCC/SI, WAL, AlienGraph, 2PC, Tier 2.5 mmap/LZ4, Cahill et al. True SSI, distributed SSI and range merges, broadcast joins, B*-tree sibling redistribution, PITR recovery, online shard-split linearizability, and transactional `LISTEN`/`NOTIFY`), the **1,600/1,600** Cycle 6 AQL property and chaos swarm (`cidx`, `aql`, `acr_dist_aql` SSI / split / merge, adversarial pager / WAL / JSONB / FTS / HNSW), 600 corruption and 500 SSI chaos schedules, **4,700+ seed** differential/codec/wire/SSI/JSONB/FTS/Tier 2.5/mmap/uring fuzzing, 48-check bulk-load + 45-check mutation-tested `pager` crash/corruption suites, online hot backup + continuous `DiskDb` WAL archiving + Point-in-Time Recovery (`pitr.aln`), 100 `ChaosDisk` crash seeds, live 3-process `SIGKILL` TCP Raft failover, and Jepsen online shard split + HA Raft-per-shard 2PC chaos.
- **Distributed AlienQL, PITR, Tier 2.5 & HTAP:** range-partitioned ACR shard actors (`acr_dist_aql`) with one-hop point operations, scatter-gather ranges and aggregate pushdown, exact distributed vector and global BM25 top-k, co-located and broadcast joins, Cahill cross-shard `SERIALIZABLE` over pinned snapshots, and online split / merge / auto-rebalance; plus online PITR hot backup & vacuum (`pitr.aln`), automatic Tier 2.5 cold `ACOL` mmap spill (`1.03 ms` over 2M cold rows in `3.2 MB` heap), Zero-ETL AlienDW HTAP (**72x-83x** handoff), and 5-target `--lib` cross-compilation.
- **AlienQL engine & scale:** hash and sort-merge joins (`-0.0 == +0.0`, NULL keys never match), IEEE-754-ordered NUL-free composite B+Tree indexes (`exp.db.cidx`), overflow-checked aggregates, window functions, materialized views, 1M-vector compact quantization (`133.5 MiB` SQ8 index, Recall@10 `0.9665`) with adaptive filtered HNSW (**29.8k QPS** at 1% vs `hnswlib` `451`), `pager-put-batch` / `pager-update-batch` write batches, larger-than-RAM variable-schema tables with up to 7 disk secondary indexes (`exp.db.pager_schema`), actor WAL group commit behind the `ALNR` server, all 40 modules building under `--strict-types -O2`, and zero-clang AArch64 AOT.

**Start here:** **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md)**

**Alien** (pure `--caps none` typed schema, SIMD query, and verified transaction):

```lisp
(import exp.db.dsl :as dsl)
(import exp.db.sql_render :as sr)

;; Typed table: emits struct Account, schema, row codec, and index metadata.
(dsl/deftable Account
  (:id 1) (:version 1) (:sync raft)
  (:pk id i64)
  (:col owner str)
  (:col balance i64 (>= balance 0))
  (:index idx_owner owner))

;; Compiles a 4x-unrolled SIMD filtered-SUM scan + parameterized SQL AST.
(dsl/defquery-sum-ge q-sum-rich Account "balance")

;; Pure transaction with machine-checked conservation (zero overdrafts or overflow).
(dsl/deftxn transfer-balance
    ((src i64 (and (>= src 0) (<= src 500000000000000000)))
     (dst i64 (and (>= dst 0) (<= dst 500000000000000000)))
     (amt i64 (and (>= amt 0) (<= amt src))))
    -> (i64 (= result (+ src dst)))
  (+ (- src amt) (+ dst amt)))
```

**Rendered PostgreSQL SQL** (live output of `sr/db-render-ddl` + `sr/db-render-query` with `DialectPostgres`):

```sql
-- AlienDB: table account v1
CREATE TABLE account (
  id BIGINT PRIMARY KEY NOT NULL,
  owner TEXT NOT NULL,
  balance BIGINT NOT NULL CHECK (balance >= 0)
);
CREATE INDEX idx_owner ON account USING hash (owner);

-- AlienDB: q-sum-rich
SELECT SUM(balance) FROM account WHERE balance >= $1;
```

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-1-light.svg"><img src="docs/assets/bench/db-1-light.svg" alt="AlienDB: 500k PK Lookup (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-2-light.svg"><img src="docs/assets/bench/db-2-light.svg" alt="AlienDB: 50k Secondary Index (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-3-light.svg"><img src="docs/assets/bench/db-3-light.svg" alt="AlienDB: 1M Columnar Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-4-light.svg"><img src="docs/assets/bench/db-4-light.svg" alt="AlienDB: 50k Bulk Load (ms)" width="390"></picture>
</p>

**AlienQL vs open-source engines** (identical datasets with verified checksums; 3- or 5-run medians from the [User Guide](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware) tables, which name each run):

| Workload | AlienDB (AlienQL) | SQLite3 | LMDB | RocksDB | Other |
|---|---:|---:|---:|---:|---|
| W1: 500k PK lookups | **17.48 ms** | 225.45 ms | 145.14 ms | 300.74 ms | LevelDB 258.52, Valkey 283.45 ms |
| W2: 50k secondary lookups | **5.55 ms** | 43.18 ms | 31.86 ms | 70.88 ms | LevelDB 55.59 ms |
| W3: 1M-row filtered aggregation | **1.03 ms** | 32.07 ms | 5.53 ms | 54.78 ms | DuckDB 7.96 ms |
| Pager 1M rows / 16 MiB: 1M gets | **411.9 ms** | 1,513.4 ms | 807.3 ms | 3,018.2 ms | -- |
| Pager 1M: 200k random updates | **118.5 ms** | 1,073.2 ms | 589.5 ms | 176.5 ms | -- |
| Pager 10M rows / 16 MiB: load | 6,220 ms | -- | **2,657 ms** (`646 MiB` mmap) | 10,738 ms | -- |
| HNSW 10k x 128-d top-10 | **23,528 QPS** | -- | -- | -- | `hnswlib` 16,866 QPS |
| BM25 1-term top-10 (20k docs) | **312,379 QPS** | 5,682 QPS (FTS5) | -- | -- | -- |
| JSONB GIN `@>` (1,000 q) | 25.29 ms | **7.57 ms** (expr idx) / 4,105 ms | -- | -- | -- |
| JSONB path-expression equality (10k docs) | **317 ns** | 705 ns (3.54.1) | -- | -- | -- |
| `ALNR` RPC TPCB, 16 clients, `fdatasync` | **12,995 TPS** | -- | -- | -- | PostgreSQL 17.2: 9,040 (PL/pgSQL) / 8,702 (SQL) |
| `wasm32` 50k PK lookups (Node 24) | **5.88 ms** | -- | -- | -- | `sql.js`: 473.95 ms |

AlienQL wins every row except two: JSONB `@>` against a SQLite3 expression index that only covers the indexed paths, and the 10M-row pager load, where LMDB maps the whole `646 MiB` file while AlienDB stays in a 16 MiB pool (LMDB also leads 10M gets and scans, and RocksDB leads 10M secondary-index lookups). PostgreSQL 17.2 PL/pgSQL beats `ALNR` at 8 clients, `sql.js` builds a mutable 10k-row table faster, and LevelDB's buffered WAL commit beats AlienDB's (see the User Guide).

**Deep links:** [60-Second Quickstart](docs/ALIEN-DB-GUIDE.md#1-60-second-quickstart) · [Schema & Query DSL](docs/ALIEN-DB-GUIDE.md#3-schema--query-dsl-expdbdsl) · [MVCC & Durability](docs/ALIEN-DB-GUIDE.md#5-durability-tiers-wal-checkpoints--crash-recovery-expdbstorage-expdbwal) · [Distributed Raft](docs/ALIEN-DB-GUIDE.md#7-distributed-acr-shards-cdc-3-process-tcp-raft--crdts-expdbacr_shard-expdbacr_raft_tcp) · [AlienQL Engine](docs/ALIEN-DB-GUIDE.md#8-alienql-aql-query-engine-distributed-aql--sql-rendering) · [Embedded Mobile C-ABI](docs/ALIEN-DB-GUIDE.md#9-embedded-mobile--c-abi---lib-for-ios-macos-android-linux) · [Full DB Benchmarks](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-banner-light.svg">
    <img src="docs/assets/alien-web-banner-light.svg" alt="AlienWeb: Native HTTP/1.1, HTTP/2, HTTP/3 and Typed RPC" width="440">
  </picture>
</p>

## 3. Web (AlienWeb)

**AlienWeb (`lib/exp/web/`)** is a pure-Alien web stack on green actors combining multi-acceptor HTTP/1.1, native TLS 1.3 + HTTP/2 and HTTP/3 over QUIC, typed binary RPC (`ALNR` v1 + browser `wasm32` client), commit-atomic live CDC views, and XSS-immune `SafeHtml`, needing no C libraries or reverse proxy.

- **Native throughput against C, Rust, Go & Node.js:** **474.6k req/s** dynamic JSON API (**2.21x** Go, **3.66x** Node; 571.1k req/s and **1.01x** Rust in the 14-stack run), **574.8k RPC/s** typed binary RPC (beating C by 4.1%, **1.17x** Go, **2.27x** Node), **110.4k pages/s** escaped 100-row SSR HTML (**1.23x** C, **18.0x** Go, **7.34x** Node), **498.8k req/s** HTTP + 10k KV, TLS 1.3 + HTTP/2 at **1.28x** Go with **2.64x** less RAM, and **773.5k patches/s** live CDC fan-out to 5,000 subscriber actors (**1.02x** Go, 44% lower p99).
- **Injection-proof & formally verified:** Closed `SafeHtml` tree and streaming `SafeHtmlBuilder` with no raw-HTML escape hatch and strict URL scheme allowlists, backed by **153 machine-checked safety proofs** across 13 models (zero unproven gaps) in [`AlienWebSafety.lean`](bench/verify/web/AlienWebSafety.lean) covering escaping, HTTP/1.1 smuggling resistance, TLS 1.3, RPC flow control, CDC watermarks, MVCC leases, JWT/PKCE auth, and multipart uploads.
- **Full-stack with zero glue & compile-time AlienMVC (`exp.mvc`):** Direct in-process AlienDB MVCC reader leases (`105k to 114k req/s` end-to-end, 30% less RAM than Go), commit-atomic SSE/WebSocket live views, verified static asset bundles, `wasm32-web` browser RPC with automatic dev hot reload, and the 17-module **[AlienMVC](docs/ALIEN-MVC-GUIDE.md)** compile-time MVC framework (`defmodel`, `defview`, `defcontroller`, `defroutes`, `defapp`, `alien-mvc` CLI, 128 public Lean 4.36.0 theorems over abstract state-transition models in [`AlienMvcSafety.lean`](bench/verify/mvc/AlienMvcSafety.lean)). On the matched 6-arm Multi-User Board benchmark ([`bench/web/mvc/`](bench/web/mvc/README.md)), AlienMVC cuts app code to **211 LOC** (**2.5x** smaller than Raw AlienWeb's 530 LOC, **2.4x** smaller than Go's 509 LOC), reaches **53.9k req/s** on `422` SSR re-renders (beating Go 1.25x, Node.js 2.53x, Python 2.67x) and **3.5k req/s** on 50-post/100-comment SSR index (1.25x Go), while trailing Bun/Node/Go on M2 JSON (`10.5k req/s`) and M3 DB writes (`9.1k req/s`). Verified via `make test-web` and `make test-mvc`.

**Start here:** **[Alien App Builder Guide](docs/ALIEN-APP-BUILDER-GUIDE.md)** · **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md)** · **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md)** · **[4-Platform AlienPic MVC Sample](examples/alienpic/mvc/README.md)**

**Alien** (checked with `--strict-types --caps none`):

```lisp
(import result :as res)
(import exp.web.types :as web)
(import exp.web.router :as route)
(import exp.web.html :as html)

;; Renders an XSS-safe HTML greeting (all dynamic text is escaped by construction).
(def greet-page ((name str)) -> web/WebResp
  (web/resp-html-safe 200 nil
    (html/html-render-safe
      (html/h-el 'h1 nil (list (html/h-text (cat "Hello, " name)))))))

;; Dispatches matched routes to escaped HTML or a digit-checked JSON API.
(def handle-hit ((m route/RouteMatch)) -> web/WebResp
  (if (fx= (route/routematch-id m) 1)
    (greet-page "<AlienWeb>")
    (web/resp-json 200 (cat "{\"id\":\"" (cdr (at (route/routematch-params m) 0)) "\"}"))))

;; Compiles static and typed-parameter routes once at startup.
(def app-routes () -> (res/Result route/Router web/WebErr)
  (route/router-build
    (list (route/make-routespec "GET" "/" 1)
          (route/make-routespec "GET" "/api/users/:id<i64>" 2))))
```

**Rendered Python** (live output of `build/alien-render --lang py`, semantics helpers elided):

```python
# [Alien pure view (python) | 3 fns, 0 structs | 0 effectful]
import result as res
import exp.web.types as web
import exp.web.router as route
import exp.web.html as html

# Renders an XSS-safe HTML greeting (all dynamic text is escaped by construction).
def greet_page(name: str) -> web.Webresp:
    return web.resp_html_safe(
        200,
        None,
        html.html_render_safe(html.h_el(sym("h1"), None, [html.h_text(("Hello, " + name))]))
    )

# Dispatches matched routes to escaped HTML or a digit-checked JSON API.
def handle_hit(m: route.Routematch) -> web.Webresp:
    if al_num_eq(route.routematch_id(m), 1):
        return greet_page("<AlienWeb>")
    else:
        return web.resp_json(200, ("{\"id\":\"" + tail(al_at(route.routematch_params(m), 0)) + "\"}"))

# Compiles static and typed-parameter routes once at startup.
def app_routes() -> res.Result[route.Router, web.Weberr]:
    return route.router_build([route.make_routespec("GET", "/", 1), route.make_routespec("GET", "/api/users/:id<i64>", 2)])
```

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/web-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/web-1-light.svg"><img src="docs/assets/bench/web-1-light.svg" alt="AlienWeb W1: Dynamic JSON API (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/web-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/web-2-light.svg"><img src="docs/assets/bench/web-2-light.svg" alt="AlienWeb W3: Typed Binary RPC (RPC/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/web-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/web-3-light.svg"><img src="docs/assets/bench/web-3-light.svg" alt="AlienWeb W4: Escaped SSR HTML (pages/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/web-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/web-4-light.svg"><img src="docs/assets/bench/web-4-light.svg" alt="AlienWeb W8a: HTTP + 10k KV (req/s)" width="390"></picture>
</p>

**Deep links:** [Quickstart](docs/ALIEN-WEB-GUIDE.md#quick-start-http11-json-and-html) · [Typed Routing](docs/ALIEN-WEB-GUIDE.md#typed-routing-and-canonical-paths) · [Safe HTML](docs/ALIEN-WEB-GUIDE.md#safe-server-rendered-html) · [TLS 1.3 & HTTP/2](docs/ALIEN-WEB-GUIDE.md#native-tls-13-and-http2) · [Typed RPC & `wasm32`](docs/ALIEN-WEB-GUIDE.md#pure-alien-typed-rpc) · [AlienMVC Guide](docs/ALIEN-MVC-GUIDE.md) · [MVC Benchmarks](bench/web/mvc/README.md) · [14-Stack & Core Benchmarks](bench/web/README.md) · [TechEmpower-Style Suite](bench/web/techempower/README.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-touch-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-touch-banner-light.svg">
    <img src="docs/assets/alien-touch-banner-light.svg" alt="AlienTouch: Native iOS UIKit, Android Views and Web/PWA" width="440">
  </picture>
</p>

## 4. Mobile (AlienTouch)

**AlienTouch (`lib/exp/touch/`, `ext/touch/`)** is a cross-platform native UI engine compiling one pure, statically checked Alien app to native iOS UIKit, Android Views, and Web/PWA with sub-millisecond frames and instant stateful hot reload.

- **Sub-millisecond 120 Hz frames & instant live edits:** **0.17 ms** iOS / **0.33 ms** Android p50 touch-to-frame (**49x** / **25x** under the 8.33 ms 120 Hz budget), and **106x faster** live edits than warm `swiftc` (**25.9 ms** vs 2.79 s) and **234x faster** than Android SDK (**25.6 ms** vs 5.98 s) while preserving zoom, scroll, and interaction state.
- **Compact, deterministic & safe:** `<= 512 KiB` fixed widget slab, deterministic integer fixed-point flexbox layout, zero JS bridge, checked pure frontend (`--strict-types --caps none`), and fuel-bounded verified bytecode (`AMBC v1`, zero W^X JIT) alongside freestanding native AOT C11 and Direct Native ARM64 AOT (`lib/exp/touch/aot_arm64.aln`, Mach-O/ELF64), with [Wave 3](docs/EXP-TOUCH-WAVE3.md) widgets and platform services.
- **One codebase across 3 platforms:** Targets native iOS UIKit (`arm64-apple-ios17.0`), Android Views (`aarch64-linux-android29`), and Web/PWA (`wasm32-unknown-unknown`) via one contiguous binary patch buffer (`AMBP v1`) per frame.

**Start here:** **[AlienTouch Guide & Architecture](docs/EXP-TOUCH.md)** · **[Examples & CLI](examples/touch/README.md)**

**Alien** ([`examples/touch/counter.aln`](examples/touch/counter.aln), verbatim):

```lisp
;;; Run through exp.touch's checked frontend, not the general Alien CLI.
(struct State (count i64))

;; Start the counter at zero on a fresh app instance.
(def init () -> State (make-State 0))

;; Increment only on the counter button's committed tap binding.
(def update ((s State) (ev Event))
  (cons (if (= (ev-handler-id ev) 1)
          (make-State (+ (State-count s) 1))
          s)
        nil))

;; Keep widget identities stable so a tap updates the label without remounting.
(def view ((s State))
  (let ((st (make-style -1 -1 0 536870911 0 536870911 16 16 16 16 16 0 1 -1 3 0 255))
        (button-style (make-style 1536 704 0 536870911 0 536870911 0 0 0 0 0 0 0 -1 0 0 255)))
    (v-vstack 1 st
      (vec (v-text 2 (default-style) (str-cat "Count: " (int->str (State-count s))))
           (v-button 3 button-style "Increment" 1)))))
```

**Rendered Swift** (live output of `build/alien-render --lang swift examples/touch/counter.aln`):

```swift
// Generated by alien-render --lang swift
// [Alien pure view (swift) | 3 fns, 1 structs | 0 effectful]

/// Run through exp.touch's checked frontend, not the general Alien CLI.
struct State {
    let count: Int64
}

/// Start the counter at zero on a fresh app instance.
func `init`() -> State {
    return State(count: 0)
}

/// Increment only on the counter button's committed tap binding.
func update(_ s: State, _ ev: Event) -> Any? {
    return ((evHandlerId(ev) == 1 ? State(count: s.count + 1) : s), nil)
}

/// Keep widget identities stable so a tap updates the label without remounting.
func view(_ s: State) -> Any? {
    let st = makeStyle(-1, -1, 0, 536870911, 0, 536870911, 16, 16, 16, 16, 16, 0, 1, -1, 3, 0, 255)
    let buttonStyle = makeStyle(1536, 704, 0, 536870911, 0, 536870911, 0, 0, 0, 0, 0, 0, 0, -1, 0, 0, 255)
    return vVstack(
        1,
        st,
        [vText(2, defaultStyle(), "Count: " + String(s.count)), vButton(3, buttonStyle, "Increment", 1)]
    )
}
```

**Rendered Kotlin** (live output of `build/alien-render --lang kotlin examples/touch/counter.aln`):

```kotlin
// Generated by alien-render --lang kotlin
// [Alien pure view (kotlin) | 3 fns, 1 structs | 0 effectful]

// Run through exp.touch's checked frontend, not the general Alien CLI.
data class State(val count: Long)

// Start the counter at zero on a fresh app instance.
fun init(): State {
    return State(0L)
}

// Increment only on the counter button's committed tap binding.
fun update(s: State, ev: Event): Any? {
    return Pair(if (evHandlerId(ev) == 1L) State(s.count + 1L) else s, null)
}

// Keep widget identities stable so a tap updates the label without remounting.
fun view(s: State): Any? {
    val st = makeStyle(
        -1L,
        -1L,
        0L,
        536870911L,
        0L,
        536870911L,
        16L,
        16L,
        16L,
        16L,
        16L,
        0L,
        1L,
        -1L,
        3L,
        0L,
        255L
    )
    val buttonStyle = makeStyle(
        1536L,
        704L,
        0L,
        536870911L,
        0L,
        536870911L,
        0L,
        0L,
        0L,
        0L,
        0L,
        0L,
        0L,
        -1L,
        0L,
        0L,
        255L
    )
    return vVstack(
        1L,
        st,
        listOf(
            vText(2L, defaultStyle(), "Count: " + s.count.toString()),
            vButton(3L, buttonStyle, "Increment", 1L)
        )
    )
}
```

![AlienPic vs Native iOS & Android: Combined 1:1 Real-Time Capture](docs/assets/touch-iteration-combined.gif)

| Live Device Capture (`AlienPic`, 10K Feed / 240 Alien Photos) | Touch->Frame (Pinch/Pan/Heart) | Fast 10K Scroll | 1-Line Live Edit Mid-Zoom vs. Native | State After Edit |
|---|---:|---:|---:|---|
| **iOS (`iPhone 17 Pro / iOS 26.2`, UIKit + SF Symbols)** | **0.17 ms** p50 (`0.98 ms` max, 49x under 120Hz) | **0.27 ms** p50 | **25.9 ms** vs. **2.79 s** warm `swiftc` (**106x faster**) | **2.4x zoom & likes kept** (SwiftUI wiped) |
| **Android (`Android 15 SDK 35`, Material 3 + View)** | **0.33 ms** p50 (`1.56 ms` max, 25x under 120Hz) | **0.51 ms** p50 | **25.6 ms** (`33.8 ms` adb) vs. **5.98 s** SDK (**234x faster**) | **2.4x zoom & likes kept** (Android wiped) |

**Deep links:** [Architecture & Protocols](docs/EXP-TOUCH.md) · [Wave 3 & Direct ARM64 AOT](docs/EXP-TOUCH-WAVE3.md) · [Examples & `touch_cli.aln`](examples/touch/README.md) · [AlienPic 10K-Photo App](examples/alienpic/README.md) · [Mobile Benchmarks](bench/touch/)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-banner-light.svg">
    <img src="docs/assets/alien-ml-banner-light.svg" alt="Alien-ML: Pure Autodiff, Direct PTX GPU and LLM Serving" width="440">
  </picture>
</p>

## 5. Machine Learning (Alien-ML)

**Alien-ML (`lib/exp/ml/`, 134 modules; `ext/ml/`)** is a unified ML stack for pure models, higher-order autodiff, direct PTX 7.x GPU kernels (zero LLVM or compile-time CUDA SDK), Metal & Vulkan compute backends, distributed training, and quantized LLM serving in one language, adding zero bytes to core Alien.

<!-- BENCH:ML_HEADLINE:START -->
**vs PyTorch 2.5.1 (CPU):** 1.36x faster single GEMM, 1.17x faster batch-8 GEMM, 2.67x faster eager RMSNorm+GELU block, 3.50x faster fused block, 1.50x faster GPT-2 KV decode, 1.80x faster MiniGPT train step, 708x faster cold graph-plan compile ([details](#5-machine-learning-alien-ml)).
<!-- BENCH:ML_HEADLINE:END -->

- **A100-80GB Single-GPU & Multi-GPU Performance:** On NVIDIA A100-SXM4-80GB 60-cell Llama-3 inference (`1B`/`3B`/`8B`, `BF16`/`W8A16`/`W4A16`/strict IEEE `FP32`), Alien-ML scores **53 wins / 7 ties / 0 PyTorch wins** (**35/1/0** decode, **18/6/0** prefill; `15/0/0` sweeps in both `W8A16` and `W4A16`, `13/2/0` `BF16`, `10/5/0` `FP32`; `7/7` parity PASS, `0` leaked handles) against PyTorch `gpt-fast` (`torch.compile` + CUDA Graphs + Triton + FlashAttn-2 + cuBLAS 13.5.1). On 4xA100-40GB PCIe, Alien-ML sweeps TP2/TP4 Llama-3 8B (**1.05x-3.70x**, 10/10 wins), matches full-math 16-layer DP4 FSDP (**1.005x**), speeds up small BF16 AllReduce (**1.15x-3.19x** vs `symm_mem` and **1.36x-8.59x** vs NCCL, while PyTorch holds a `<4%` edge on several large NCCL sizes, `11/18` cells), and speeds up zero-copy DLPack CPU offload (**1.07x-4.02x** vs matched/strongest PyTorch arms). *(Single-GPU A100 training optimization and BF16 parity remain in progress: in `bench/ml/results_a100_train.json`, PyTorch `max-autotune-no-cudagraphs` currently leads 4/8 cells at `0.85x-0.94x`.)*
- **Scale CPU & Core Training/Fusion Performance:** On 192-vCPU AMD EPYC-Genoa Llama-3 (`1B`/`3B`, `8T`/`16T`), Alien-ML wins **140/144 cells (`97.2%`)** against PyTorch oneDNN and `torch.compile` with **100% clean sweeps** across all `BF16`, `Q8_VNNI`, `Q4_G32`, and `B=4` continuous-batching cells (4 remaining losses: `3B 8T q8_0` FP32-act TTFT where `Q8_VNNI` wins `2.18x`, and 3 `FP32` `B=1` decode cells within `2.5%-12.8%`), while beating PyTorch `2.5.1+cpu` on all 9 core CPU comparisons (`1.17x-3.50x`, `708x-42,900x` graph compilation), beating `llama.cpp` on AVX2/VNNI GGUF `Q4_0`/`Q8_0` decode, and beating FAISS on CPU ANN retrieval ([CPU ANN](docs/ML-ANN.md)).
- **One pure AST, models to PTX, Metal & Vulkan:** `nn`, higher-order `autograd`, GPT-2/Llama-3/Qwen, LoRA/QLoRA, `.safetensors` checkpoints, DDP/ZeRO-1/FSDP/1D-TP, Wave 3.1/4 CUDA serving + Llama-3 8B/70B TP4, zero-copy DLPack CPU offload, Metal and Vulkan compute backends, and certifying Triton-like `deftile` GPU kernels (**80** PTX modules / **372** kernels with `0` register spills on `sm_80`/`sm_90`).
- **Machine-checked GPU & memory safety:** **352 machine-checked proofs** (**209** extracted across 10 pure modules + **143** hand-modeled in `bench/verify/ml/*.lean`, zero unproven gaps), static SIMT barrier uniformity and 32-bank shared-memory conflict checking (which caught real 32-way FlashAttention bank conflicts before silicon), and linear `:donate` buffer ownership ([Verification](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates)).

**Start here:** **[Alien-ML User Guide](docs/ML-GUIDE.md)**

**Alien** (pure `--caps none` model block & reverse-mode AD from [`examples/ml/guide/guide_02_autograd.aln`](examples/ml/guide/guide_02_autograd.aln)):

```lisp
(import exp.ml.ops :as F)
(import exp.ml.nn :as nn)
(import exp.ml.autograd :as ag)

;; Pure forward pass: RMSNorm -> SwiGLU -> residual -> MSE loss (immutable PyTrees).
(def block-loss (params x target)
  (let* ((mlp (get params "mlp"))
         (h (nn/rmsnorm-fwd (get params "norm") 1e-5 x))
         (out (F/t-add x (nn/swiglu-fwd (get mlp "w_gate") (get mlp "w_up") (get mlp "w_down") h)))
         (diff (F/t-sub out target)))
    (F/t-mean (F/t-mul diff diff) nil nil)))

;; Pure reverse-mode autodiff over nested PyTrees (zero .grad mutation).
(def loss-and-grads (params x target)
  (ag/value-and-grad (lambda (p) (block-loss p x target)) params))
```

**Rendered Python** (live output of `build/alien-render --lang py`):

```python
# [Alien pure view (python) | 2 fns, 0 structs | 0 effectful]

import exp.ml.ops as f

import exp.ml.nn as nn

import exp.ml.autograd as ag

# Pure forward pass: RMSNorm -> SwiGLU -> residual -> MSE loss (immutable PyTrees).
def block_loss(params, x, target):
    mlp = params.get("mlp")
    h = nn.rmsnorm_fwd(params.get("norm"), 1.0e-5, x)
    out = f.t_add(x, nn.swiglu_fwd(mlp.get("w_gate"), mlp.get("w_up"), mlp.get("w_down"), h))
    diff = f.t_sub(out, target)
    return f.t_mean(f.t_mul(diff, diff), None, None)

# Pure reverse-mode autodiff over nested PyTrees (zero .grad mutation).
def loss_and_grads(params, x, target):
    return ag.value_and_grad((lambda p: block_loss(p, x, target)), params)
```

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-1-light.svg"><img src="docs/assets/bench/ml-1-light.svg" alt="Alien-ML vs PyTorch CPU: Core Ops and Training (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-2-light.svg"><img src="docs/assets/bench/ml-2-light.svg" alt="Alien-ML vs PyTorch CPU: Graph Plan Compile (ms)" width="390"></picture>
</p>

<!-- BENCH:ML_BENCH_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, `0` leaked handles), Alien-ML compiles graph plans **708x–42,900x faster** than PyTorch `2.5.1+cpu` (`0.044`–`0.124 ms` vs `80.3`–`5,329 ms`), runs the MiniGPT training step **1.80x faster** (`4.40` vs `7.92 ms`), runs fused RMSNorm+GELU **3.50x faster** (`0.024` vs `0.083 ms`), and runs `256x256` single GEMM **1.36x faster** (`488` vs `358 GF/s`).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-1-light.svg"><img src="docs/assets/bench/ml-a100-1-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-2-light.svg"><img src="docs/assets/bench/ml-a100-2-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Prefill S=512 (ms)" width="390"></picture>
</p>

**Deep links:** [60-Second Quickstart](docs/ML-GUIDE.md#60-second-quickstart) · [PyTorch Developers](docs/ML-GUIDE.md#track-1-for-pytorch-developers) · [GPU Kernel Hackers](docs/ML-GUIDE.md#track-2-for-gpu-kernel-hackers) · [Distributed Training](docs/ML-GUIDE.md#track-3-for-distributed-systems-engineers) · [Verification & Caught Bugs](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates) · [Quantized Inference](docs/ML-GUIDE.md#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) · [CPU ANN](docs/ML-ANN.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-dw-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-dw-banner-light.svg">
    <img src="docs/assets/alien-dw-banner-light.svg" alt="AlienDW: Columnar Lakehouse, Full SQL and GPU OLAP" width="440">
  </picture>
</p>

## 6. Data Warehouse (AlienDW)

**AlienDW (`lib/exp/dw/`, 40 modules)** is an **AlienQL (`AQL`)-only** native columnar analytical engine and distributed lakehouse (`ALNDW1` / `ALNDWC1` format) with compile-time staged queries (`defquery-*`), homoiconic dynamic AlienQL (`exp.dw.aql`) on a fused vectorized & multi-core physical engine (`exp.dw.aql_exec_*`), parameterized SQL rendering strictly for external export (`exp.dw.sql_render`), W^X sandboxed native UDFs (`exp.dw.udf_jit`), streaming disk-spilling external HashAgg & Grace Join (`exp.dw.exec_spill`), native Arrow IPC/Parquet/Iceberg v2 interop, multi-node Raft/S3/Arrow Flight scale-out, **11 statically-verified Alien PTX/CUDA GPU OLAP & ML kernels**, zero-ETL live HTAP ingestion from AlienDB, and **zero-copy GPU VRAM feature handoff into Alien-ML (`exp.dw.gpu_ml_bridge`)**.

- **Beats DuckDB, ClickHouse (`chdb`), Polars & DataFusion bit-exact across Core OLAP, ClickBench, TPC-H, Disk Spill & GPU:** **0.16–0.24 ms** Q1 1M, **0.003–6.32 ms** ClickBench 1M (up to **60x** ClickHouse), **1.08 ms** TPC-H SF1 Q6 & **13.82 ms** Q1 (**2.3x** DuckDB), **850.0 ms @ 107.7 MB RSS** streaming 8M-row/3M-group disk spill (where DuckDB 1.4.5 OOMs at 48–128 MB), **1.86 ms** for **1,000,000,000 rows** on 8x NVIDIA A100 GPUs (**537B rows/s**), and **6.88 ms** zero-copy GPU VRAM OLAP→Alien-ML feature pack + 10-epoch SGD training (**11.7x** faster than PCIe CPU bounce).
- **Machine-checked optimizer & lakehouse verification:** **66 / 66 zero-sorry Lean 4.36.0 theorems** (zone-map pruning, 3VL rewrites, right-side `JoinInner` pushdown, per-stripe conjunct simplification, aggregate CSE, aggregation monoids, Bloom semi-joins, ASOF causality, MVCC stripe reclamation, Raft catalog CAS, Van Herk sliding windows, Iceberg v2 transforms & delete causality, Grace/HashAgg spill partitioning, dense star-join DirectArray bounds, wire framing, and GPU radix striping) plus 21/21 test suites and wire fuzzing ([Optimizer Proofs](bench/verify/dw/DwOptProofs.lean)).
- **Clean AQL-only perimeter with full open-format interop:** Standalone `alien-dw` AlienQL CLI/REPL (`tools/dw/alien_dw.aln`), authenticated `ALNR` binary RPC & HTTP `/query/aql` (`exp.dw.server_wire`), SQL strictly for parameterized export rendering (`exp.dw.sql_render`), bidirectional Parquet / Arrow IPC / Apache Iceberg v2 verified with PyArrow, DuckDB & ClickHouse, multimodal BM25 + HNSW + Gorilla TSDB, zero-clang AArch64 AOT, and zero-ETL AlienDB/Alien-ML bridges.

**Start here:** **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md)**

**Alien** (pure `-O2 --strict-types --caps none` staged table & grouped aggregation from [`docs/ALIEN-DW-GUIDE.md`](docs/ALIEN-DW-GUIDE.md#2-quick-example-typed-table-staged-aggregation--alienql-on-one-table)):

```lisp
(import exp.dw.schema :as s)
(import exp.dw.query_dsl :as dsl)

;; Compile-time typed columnar table + staged grouped aggregation (-O2 packed loops, 0 SQL parse).
(dsl/deftable sales-schema "sales"
  (("id" (s/DwI64) nil)
   ("region" (s/DwI32) nil)
   ("amount" (s/DwF64) nil))
  (0))

(dsl/defquery-direct-group rev-by-region sales-schema 1 2 4)
```

**Dynamic AlienQL (`AQL`)** (executed bit-for-bit identically on the same `sales` `DwTable` via `exp.dw.aql/dw-aql-query`; parameterized SQL can be rendered strictly for external export via `exp.dw.sql_render/dw-render-query`):

```lisp
(query :from sales
       :group (region)
       :select ((as (count *) cnt) (as (sum amount) total))
       :order ((asc region)))
```

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-1-light.svg"><img src="docs/assets/bench/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-2-light.svg"><img src="docs/assets/bench/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-3-light.svg"><img src="docs/assets/bench/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-4-light.svg"><img src="docs/assets/bench/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

*All Wave 1-7 AlienQL, ClickBench, TPC-H SF1/SF10, disk-spill, multimodal, distributed, Iceberg v2, zero-copy GPU VRAM OLAP→ML, and 1-billion-row 8x A100 GPU benchmark suites are checked in ([full results](docs/ALIEN-DW-GUIDE.md#multi-wave-scale-out-alienql-coreclickbenchtpc-h-streaming-disk-spill--zero-copy-gpu-olapml-benchmarks-waves-2-7)).*

**Deep links:** [AlienDW User Guide](docs/ALIEN-DW-GUIDE.md) · [Architecture](docs/ALIEN-DW-DESIGN.md#1-executive-summary--core-philosophy) · [`ALNDW1` Storage & MVCC](docs/ALIEN-DW-DESIGN.md#4-storage-format-alndw1--crash-safe-mvcc-catalog-alndwc1) · [Staged Query Engine](docs/ALIEN-DW-DESIGN.md#5-query-compilation-execution-engine--verified-optimizer) · [Optimizer Proofs](bench/verify/dw/DwOptProofs.lean) · [1M-Row Benchmark Suite](bench/dw/bench_dw.aln)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-banner-light.svg">
    <img src="docs/assets/alien-os-banner-light.svg" alt="AlienOS: Three-Layer Capability Microkernel and SDK" width="440">
  </picture>
</p>

## 7. Operating System (AlienOS)

**AlienOS (`lib/exp/os*.aln`, 8 modules; `examples/alien_os/`)** is a capability-injected, three-layer microkernel OS architecture and SDK: **Layer 0** freestanding Typed `Alien-S` kernel primitives (zero GC, zero safepoints, bounds-checked slices), **Layer 1** hardware MMU/IOMMU isolated ACR domains, and **Layer 2** statically verified Software-Isolated Processes (SIPs) backed by the capability-free MIR verifier (`alien-ir-verify --strict-unpriv`).

- **Hardware Ring-0/Ring-3, Multi-Domain MMU & Density Speed:** On AMD EPYC Genoa x86-64, Alien ACR beats Go channels on IPC (**142.0 ns** vs `373.3 ns`, **2.63x**) and 4-CPU fan-out (**10.10M** vs `6.81M` req/s, **1.48x**), and Layer-0 Alien-S beats GCC `-O3` on two-ring IPC (`6.82` vs `7.50 ns`, **9.1% faster**) and frame alloc/free (`3.10` vs `3.25 ns`, **4.6% faster**; [results](bench/alien_os/results.json)). Under real hardware `/dev/kvm`: all **5/5** Ring-0 `SYSCALL`/`SYSRET` handlers match or beat bare-metal C `-O3` (`pte_map` **11% faster**, `ipc_send_recv` **4% faster**; [KVM results](bench/alien_os/kvm_results.json)); multi-domain hardware-MMU CR3+PCID IPC runs in **353.6 cyc** (`0.99x` C, **10.1x** Linux `pipe2`), `#PF` demand paging is **4.8x** Linux `mmap` (`1.00x` C), Ring-3 `#PF`/`#GP` fault + respawn is **106x** Linux `fork+SIGSEGV+waitpid` (`1.01x` C), polled SMP IPC is **4.3% faster than C `-O3`** (`0.96x`), and VirtIO-MMIO I/O is **1.75x-5.16x** faster than `O_DIRECT` ([multi-domain results](bench/alien_os/kvm_md_results.json)). In 1,000-domain density sweeps ([density results](bench/alien_os/density_results.json)), AlienOS L2/ACR launches 1,000 domains in **1.18 ms** (**118x** Linux, `2.34 MiB` PSS), serves 4-stage RPC at **2.66M req/s** (**83x** Linux; L1 KVM **262.9K req/s**, **8.23x** Linux), and recovers 100-domain fault storms in **1.14 ms** L2 (**26.9x** Linux) / **1.97 ms** L1 KVM (**15.6x** Linux).
- **Zero Ambient Authority by Construction:** Tier-1 user-space apps (`exp.os`) compile strictly under `--caps none`: they receive only explicit typed capabilities (`DirCap`, `FileCap`, `TxCap`/`RxCap`, `FrameCap`, `ClockCap`, `ConsoleCap`) in an `AppCtx` bag, attenuate rights (`os-attenuate-ro`), move linear IPC frames with kernel-enforced use-after-move trapping (`ERR_MOVED`), and run identically on the pure reference microkernel (`exp.os_ref`), the zero-import Wasm32 live browser kernel (`examples/alien_os/os_wasm_live.aln`), and the scoped POSIX host adapter (`exp.os_host`).
- **Standalone Bootable x86-64 Kernel & Zero-Import Wasm32 Kernel:** Boots as a freestanding Xen PVH / Multiboot2 x86-64 ELF (`examples/alien_os/boot_x64/`) with Phase S2 `virtio-mmio` block persistence in **865 us** median warm KVM reset (`1.12 ms` to interactive `ps` vs `1.26 ms` Linux `unshare`; **2.57 ms** cold KVM boot to banner; [Boot Guide](docs/ALIEN-OS-BOOT.md)), and also compiles into a `745 KB` zero-import stateful Wasm32 browser kernel (`examples/alien_os/os_wasm_live.aln`, powering 10 isolated domains in the [AlienPic Playground](examples/alienpic/playground/README.md)) with 3 pure SDK apps (`app-cat`, `app-pipe`, `app-monitor`), 960 negative MIR exploit tests (`714` x86-64 + `246` AArch64), 16/16 bounds/range trap probes, and a 200k-step differential syscall fuzzer.

**Start here:** **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** · **[Bare-Metal x86-64 Boot Guide](docs/ALIEN-OS-BOOT.md)** · **[Three-Layer Architecture Design](docs/ALIEN-OS-DESIGN.md)** · **[Runnable Prototype & Wasm32 Demo](examples/alien_os/README.md)**

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-arch-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-arch.svg">
    <img src="docs/assets/alien-os-arch.svg" alt="AlienOS three-layer capability microkernel architecture" width="680">
  </picture>
</p>

**Alien** (pure `--caps none` capability-injected app: attenuates `root` to read-only, prints `etc/motd`, and verifies the kernel rejects writes):

```lisp
(import exp.os :as os)

;; Chain one kernel request, exiting with code 1 on capability denial.
(def- step-ok ((req os/OsReq) (k (fn (any) os/OsProg))) -> os/OsProg
  (os/os-do req (lambda ((r os/OsRes)) -> os/OsProg
    (if (os/osres-ok r) (funcall k (os/osres-val r)) (os/os-exit 1 (os/osres-err r))))))

;; Pure capability-injected AlienOS app (--caps none, zero ambient authority).
(def read-motd ((ctx os/AppCtx)) -> os/OsProg
  (let ((root (os/os-bag-dir ctx "root"))
        (con  (os/os-bag-console ctx "console")))
    (cond
      ((null root) (os/os-exit 1 "missing root DirCap"))
      ((null con)  (os/os-exit 1 "missing ConsoleCap"))
      (t
       (step-ok (os/os-attenuate-ro root) (lambda (ro)
         (step-ok (os/os-open-at ro "etc/motd" 1) (lambda (f)
           (step-ok (os/os-read f) (lambda (txt)
             (step-ok (os/os-println con txt) (lambda (_p)
               (os/os-do (os/os-write f "tamper") (lambda ((w os/OsRes)) -> os/OsProg
                 (if (os/osres-ok w)
                   (os/os-exit 2 "unexpected write on RO handle")
                   (os/os-exit 0 (cat "RO write denied: " (os/osres-err w))))))))))))))))))
```

**Rendered Rust** (`build/alien-render --lang rust`, semantics helper prelude elided):

```rust
use exp::os as os;

/// Chain one kernel request, exiting with code 1 on capability denial.
// local
fn step_ok(req: os::Osreq, k: impl Fn(Val) -> os::Osprog) -> os::Osprog {
    os::os_do(
        req,
        (|r: os::Osres| -> os::Osprog {
            if al_truthy(&(os::osres_ok(r))) {
                k(os::osres_val(r))
            } else {
                os::os_exit(1, os::osres_err(r))
            }
        })
    )
}

/// Pure capability-injected AlienOS app (--caps none, zero ambient authority).
pub fn read_motd(ctx: os::Appctx) -> os::Osprog {
    let root = os::os_bag_dir(ctx, "root");
    let con = os::os_bag_console(ctx, "console");
    if root.is_none() {
        os::os_exit(1, "missing root DirCap")
    } else if con.is_none() {
        os::os_exit(1, "missing ConsoleCap")
    } else {
        step_ok(os::os_attenuate_ro(root), (|ro| {
            step_ok(os::os_open_at(ro, "etc/motd", 1), (|f| {
                step_ok(os::os_read(f), (|txt| {
                    step_ok(os::os_println(con, txt), (|_p| {
                        os::os_do(
                            os::os_write(f, "tamper"),
                            (|w: os::Osres| -> os::Osprog {
                                if al_truthy(&(os::osres_ok(w))) {
                                    os::os_exit(2, "unexpected write on RO handle")
                                } else {
                                    os::os_exit(0, concat("RO write denied: ", os::osres_err(w)))
                                }
                            })
                        )
                    }))
                }))
            }))
        }))
    }
}
```

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-1-light.svg"><img src="docs/assets/bench/os-1-light.svg" alt="AlienOS: Scheduled IPC Ping-Pong" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-2-light.svg"><img src="docs/assets/bench/os-2-light.svg" alt="AlienOS: 4-Worker Fan-Out / Fan-In" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-3-light.svg"><img src="docs/assets/bench/os-3-light.svg" alt="AlienOS: Crash and Replacement" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-4-light.svg"><img src="docs/assets/bench/os-4-light.svg" alt="AlienOS: Layer-0 Primitives vs C -O3" width="390"></picture>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-1-light.svg"><img src="docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-2-light.svg"><img src="docs/assets/bench/os-kvm-2-light.svg" alt="AlienOS KVM HW-MMU: Demand Page Fault" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-3-light.svg"><img src="docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-4-light.svg"><img src="docs/assets/bench/os-kvm-4-light.svg" alt="AlienOS KVM HW-MMU: Cross-Core Poll IPC" width="390"></picture>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-1-light.svg"><img src="docs/assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-2-light.svg"><img src="docs/assets/bench/os-den-2-light.svg" alt="AlienOS: 1,000 Domains Live PSS Footprint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-3-light.svg"><img src="docs/assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-4-light.svg"><img src="docs/assets/bench/os-den-4-light.svg" alt="AlienOS: 100-Domain Fault Storm Recovery" width="390"></picture>
</p>

| Bare-Metal `/dev/kvm` Ring-3 -> Ring-0 `SYSCALL`/`SYSRET` (200k iters x 27 pooled rounds) | Alien-S (Ring 0) | Bare-Metal C `-O3` (Ring 0) | vs. C `-O3` | Host Linux Syscall Context\* |
|---|---:|---:|---:|---:|
| **Null `SYSCALL`/`SYSRET`** (`hw_floor`: `46.1` cyc) | 52.5 cyc (`33.9 ns`) | 52.3 cyc (`33.8 ns`) | **1.00x** | `getpid`: 90.7 cyc |
| **`pte_map`** (64-bit page-table entry map) | **47.8 cyc** (`30.9 ns`) | 53.6 cyc (`34.6 ns`) | **11% faster** | `mprotect` 4 KiB: 644.9 cyc |
| **`ipc_send_recv`** (bounded ring send + receive) | **96.0 cyc** (`62.0 ns`) | 99.9 cyc (`64.6 ns`) | **4% faster** | `eventfd` w+r: 248.5 cyc |
| **`frame_alloc_free`** (bitmap frame allocator) | **109.1 cyc** (`70.5 ns`) | 109.6 cyc (`70.8 ns`) | **0.99x (faster)** | `mmap`+`munmap`: 3,017.6 cyc |
| **`cap_mint_check_revoke`** | **142.3 cyc** (`91.9 ns`) | 143.0 cyc (`92.4 ns`) | **0.99x (faster)** | — |
| **`cap_check`** (capability lookup & rights check) | **52.6 cyc** (`34.0 ns`) | 52.7 cyc (`34.0 ns`) | **1.00x (parity)** | `fcntl(F_GETFD)`: 106.5 cyc |

*\*Honest isolation-layer note: Alien-S and bare-metal C run identical Ring-0 handlers behind the exact same `SYSCALL`/`SYSRET` entry stub and bounds checks (`bench/alien_os/kvm/README.md`). Host Linux syscalls (`getpid`, `fcntl`, `mprotect`, `eventfd`, `mmap`/`munmap`) traverse a full general-purpose kernel and are shown for context rather than as equivalent minimal stubs; similarly, ACR actor heaps, Linux processes (`fork`/`waitpid`), and Node Workers represent distinct isolation boundaries.*

**Deep links:** [AlienOS App API & SDK](docs/ALIEN-OS-API.md) · [Bare-Metal x86-64 Boot](docs/ALIEN-OS-BOOT.md) · [Three-Layer Architecture](docs/ALIEN-OS-DESIGN.md#2-three-layer-alienos-architecture) · [Typed Alien-S Layer-0 Primitives](docs/ALIEN-S.md) · [Stateful Wasm32 Kernel](examples/alien_os/os_wasm_live.aln) · [IPC & Scheduler Benchmarks](bench/alien_os/README.md) · [Ring-0 `/dev/kvm`](bench/alien_os/kvm/README.md) · [Multi-Domain MMU `/dev/kvm`](bench/alien_os/kvm_md/README.md) · [1,000-Domain Density](bench/alien_os/density/README.md) · [1,000-Domain Density & Fault-Storm Benchmarks](bench/alien_os/density/README.md)

---

## Quickstart

On a machine with a prebuilt `build/alien-compiler` (or run `make bootstrap` once on a fresh Linux x86-64 or macOS Apple Silicon host):

```bash
make all          # Build self-hosted alien-compiler (Stage-2 == Stage-3 fixed point) + all 15 native tools
make examples     # Compile & run the 6 core examples
make test         # Run all 24 test phases + tool self-tests (zero Python)
make check        # Full gate: test + examples + formal proof verification
```

*Every build certifies a **Stage-2 == Stage-3 fixed point**: the compiler compiles itself twice and both binaries are byte-identical, proving deterministic, self-consistent self-hosting.* See **[Language Intro: Quickstart](docs/language-intro.md#quickstart)** for everyday commands, cross-compilation across all 10 targets, and developer tools (`alien-lsp`, `alien-flamegraph`, `alien-prop`).

---

## Documentation

| Guide | What's Inside |
|---|---|
| **[Language Intro](docs/language-intro.md)** | Full language walkthroughs, execution/checking continuum, AIR compiler overview, and complete Quickstart |
| **[Language Guide](docs/language-guide.md)** | Syntax, gradual & strict static typing, ADTs, multi-parameter traits & associated types, structural records (`record`), affine `!T`, arenas, hygienic macros, 3-layer error handling, and coding best practices |
| **[API & Builtins Reference](docs/api-reference.md)** | Canonical builtins, embedded stdlib helpers, persistent collections, packed SIMD vectors, concurrency/actors, macros, `Option`/`Result`, and `lib/exp/` |
| **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md)** | Embedded & distributed database (`lib/exp/db/`): schema/query DSL, AlienQL engine, MVCC/SI, WAL durability, 3-process Raft, distributed AQL, mobile `--lib`, and benchmarks |
| **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md)** | Native HTTP/1.1, TLS 1.3 + HTTP/2, `ALNR` v1 typed RPC, `SafeHtml`, WebSockets/SSE, `wasm32` browser RPC, live CDC, and MVCC leases |
| **[AlienTouch Guide](docs/EXP-TOUCH.md)** | Native iOS UIKit, Android View, and Web/PWA UI engine (`lib/exp/touch/`): checked frontend, `AMBC v1` hot-reload VM, freestanding AOT C11, and [`AlienPic`](examples/alienpic/README.md) |
| **[Alien-ML User Guide](docs/ML-GUIDE.md)** | Pure `nn`/`autograd`, direct PTX 7.x & `deftile` GPU kernels, DDP/FSDP/TP distributed training, quantized LLM serving, and 158 proofs |
| **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md)** | Columnar lakehouse (`lib/exp/dw/`, 37 modules): `ALNDW1`/Arrow/Parquet/Iceberg v2, full SQL-99 + PGWire v3.0, 1B-row multi-GPU PTX OLAP, multimodal BM25+HNSW+TSDB, and 60 Lean proofs |
| **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** | Zero-ambient-authority capability OS SDK (`lib/exp/os*.aln`, `--caps none`), linear IPC, capability-gated VFS, [bare-metal x86-64 KVM boot](docs/ALIEN-OS-BOOT.md), stateful Wasm32 kernel, and [three-layer design](docs/ALIEN-OS-DESIGN.md) |
| **[Verification & Security](docs/verification-and-security.md)** | Plain-English guide to formal verification, real bugs caught, `--verify-native`, Lean 4 extraction, E-graph `--opt`, capabilities, and W^X / `seccomp-bpf` sandboxes |
| **[Cryptography](docs/CRYPTOGRAPHY.md)** | Zero-dependency crypto stack (`exp.crypto`, TLS 1.3, X.509, SCRAM-SHA-256), RFC enforcement, constant-time assurance matrix, and explicit security disclaimers ([external audit scope](docs/CRYPTO-AUDIT-SCOPE.md)) |
| **[Multi-Target & C-ABI](docs/MULTI-TARGET.md)** | All 10 native & WebAssembly targets (`ELF64`, `Mach-O 64`, `COFF64`, `.wasm`/WASI), FFI v2, C99 headers, XCFrameworks, and Android AARs |
| **[Concurrency & ACR](docs/concurrency-guide.md)** | Pure fork-join (`par-let`, `pmap`, `pfold`), stock OS-thread actors, and `--acr` M:N green actors ([ACR Reference](docs/ACR.md)) |
| **[Benchmarks & Charts](docs/benchmarks.md)** | Auto-updated 7-language, 6-language concurrency, Alien-ML, stack, verification, token, and binary-footprint charts & tables |
| **[CLI & Tooling](docs/cli-and-tooling.md)** | All `alien` CLI flags, warm daemon, `.xao` linker, 9-language `alien-render`, `alien-fmt`, LSP, flamegraph profiler, and property tester |
| **[Debug Info (`-g`)](docs/DEBUG-INFO.md)** | DWARF 4 line tables, statement lines, CFI unwind tables, formal parameters, and `.symtab` for `gdb`, `addr2line`, and `perf` |
| **[Compiler Internals](docs/internals.md)** | 172-module compiler layout (`152` core + `20` ACR), AIR pipeline ([AIR Spec](docs/AIR.md)), `-O1`/`-O2` passes, adaptive GC, Alien-S runtime, and known issues |

---

## Repository Layout

- [`src/`](src/): 174 modular Stage-0 Alien compiler sources (`154` core + `20` opt-in ACR `xa_acr_*.aln` modules: frontend, AIR lowering/optimizer/register allocator, portable Alien-S runtime & OS PAL, `ELF64`/`Mach-O`/`COFF`/`Wasm` object writers, x86-64/AArch64/`wasm32` backends, and embedded stdlib) + assembled [`xa_compiler_all.aln`](src/xa_compiler_all.aln).
- [`tools/`](tools/): 15 self-hosted native tools (`alien`, `alien-link`, `alien-opt`, `alien-lean`, `alien-verify`, `alien-fmt`, `alien-ir-verify`, `alien-render`, `alien-eval`, `alien-air-eval`, `alien-fuzz`, `alien-test`, `alien-run`, `alien-runner`, `alien-mvc`), Alien tooling scripts under [`tools/scripts/`](tools/scripts/), sharded tool sources, CI workflows ([`tools/ci/`](tools/ci/)), and the one-time Stage-0 C11 bootstrapper ([`tools/bootstrap/`](tools/bootstrap/)).
- [`lib/`](lib/): Core libraries ([`macros.aln`](lib/macros.aln), [`result.aln`](lib/result.aln), [`result_io.aln`](lib/result_io.aln)), 47 ACR green-actor networking and distributed modules (`lib/acr_*.aln`), and opt-in stack packages under [`lib/exp/`](lib/exp/README.md) (`520+` top-level utility modules plus [`db/`](lib/exp/db/), [`web/`](lib/exp/web/), [`mvc/`](lib/exp/mvc/), [`mobile/`](lib/exp/touch/), [`ml/`](lib/exp/ml/), [`dw/`](lib/exp/dw/), and [`browser/`](lib/exp/browser/)).
- [`ext/`](ext/): Native host runtime adapters for Alien-ML (`ext/ml/`) and AlienTouch (`ext/touch/`).
- [`examples/`](examples/): 6 core demos (`make examples`), 16 Alien-ML examples (`examples/ml/`), 8 AlienTouch examples (`examples/touch/`), AlienWeb examples (`examples/web/`), the AlienOS microkernel prototype (`examples/alien_os/`), and the [`AlienPic`](examples/alienpic/README.md) cross-platform app (`examples/alienpic/`).
- [`docs/`](docs/): Stack user guides, references, architecture specs, benchmark SVG/GIF assets ([`docs/assets/`](docs/assets/)), and auto-generated multi-language source views ([`docs/rendered/`](docs/rendered/)).
- [`bench/`](bench/): 7-language Mini-Alien suite (`make bench`), 6-language ACR concurrency suite (`bench/acr/`), stack suites (`bench/db/`, `bench/web/`, `bench/touch/`, `bench/ml/`, `bench/dw/`, `bench/alien_os/`), and machine-checked proof suites (`bench/verify/`).
- [`tests/`](tests/): 24-phase compiler/runtime regression suite (`tests/regress/`) and per-pillar/subsystem test, fuzz, and chaos suites (`tests/{acr,compiler,crypto,db,web,mobile,ml,dw,multi_target}/`).
- [`AGENTS.md`](AGENTS.md): Compiler invariants, coding best practices, file/function size caps, documentation routing, and review policy.
