<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lockup-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lockup-light.svg">
    <img alt="Alien (Agent Language: Immutable, Effect-safe, Native)" src="docs/assets/alien-lockup-light.svg" width="520">
  </picture>
</p>

# The Alien Stack

**Our mission is to unlock extreme performance and efficiency across the software ecosystem while improving correctness and trust.**

Alien is one pure, native, formally verifiable language across systems, databases, web, mobile, browser, ML, analytics, and operating systems.
Its pure S-expression core lets AI agents write succinct, fast-compiling code without sacrificing readability for human reviewers, even improving it, because reviewers can view any file in familiar syntax (TypeScript, Python, Swift, Kotlin, SQL, Rust, Go, C++20, or Erlang) via `alien-render`.

For updates follow [@yarivs](http://x.com/yarivs).

- **[1. Language](#1-language)** ([Intro](docs/language-intro.md) · [Guide](docs/language-guide.md))
  - **Replaces:** C/C++, Rust, Go, Erlang, Python, Node.js
  - **Highlights:** **9.2x-49.5x** faster compiles (**~49 ms** cold, **1.4x** Go); beats C `-O2`, Rust `-O`, Go, and Node; **0** static hazards (vs **146** Rust, **968** C11); [six-language ACR benchmarks](bench/acr/conc_bench/README.md).
- **[2. Database (AlienDB)](#2-database-aliendb)** ([Guide](docs/ALIEN-DB-GUIDE.md))
  - **Replaces:** SQLite, LMDB, RocksDB, Valkey, `hnswlib`, FTS5
  - **Highlights:** AlienQL-only embedded & distributed engine; wins **11/12** workloads (**1.1x-55x** native, **80.6x** Wasm vs `sql.js`), **14,323 TPS** `ALNR` TPCB (**1.59x-1.71x** PostgreSQL 17.2), and **266** public Lean proofs.
- **[3. Web (AlienWeb & AlienMVC)](#3-web-alienweb)** ([Web Guide](docs/ALIEN-WEB-GUIDE.md) · [MVC Guide](docs/ALIEN-MVC-GUIDE.md))
  - **Replaces:** Go `net/http`, Node.js, Nginx, gRPC
  - **Highlights:** **474.6k req/s** JSON API (**2.21x** Go, **3.66x** Node), **574.8k RPC/s** (**4.1%** faster than C, **1.17x** Go), **110.4k pages/s** SSR (**1.23x** C, **18.0x** Go); AlienMVC app in **211 LOC** (**2.4x-2.5x** smaller than Go/Raw).
- **[4. Mobile (AlienTouch)](#4-mobile-alientouch)** ([Guide](docs/EXP-TOUCH.md) · [Examples](examples/touch/README.md))
  - **Replaces:** SwiftUI, Android SDK/Compose, React Native
  - **Highlights:** **0.17 ms** iOS / **0.33 ms** Android frames (**49x** / **25x** under the **8.33 ms** 120 Hz budget); **108x** faster iOS & **234x** faster Android live edits with preserved state.
- **[5. Machine Learning (Alien-ML)](#5-machine-learning-alien-ml)** ([Guide](docs/ML-GUIDE.md))
  - **Replaces:** PyTorch, Triton, CUDA C++, NCCL glue
  - **Highlights:** **53/7/0** (**0** PyTorch wins) on A100-80GB Llama-3 inference; **140/144 (97.2%)** on 192-vCPU Genoa CPU; **1.05x-3.70x** on 4xA100 TP2/TP4; **352** Lean proofs.
- **[6. Data Warehouse (AlienDW)](#6-data-warehouse-aliendw)** ([Guide](docs/ALIEN-DW-GUIDE.md))
  - **Replaces:** DuckDB, ClickHouse, Polars, DataFusion
  - **Highlights:** AlienQL-only lakehouse sweeping **5/5** direct `io_uring` Parquet & **22/22** TPC-H SF1 (**1,180 ms** vs DuckDB `1,258 ms`); **101.8 KiB** `AlienDW-Lite` Wasm (**344x** smaller than DuckDB-Wasm); **10B-row (480 GB)** 8xA100 OOV in **1.98 s** (**5.06B rows/s**); **112** audited (**114** public) Lean proofs.
- **[7. Operating System (AlienOS)](#7-operating-system-alienos)** ([API](docs/ALIEN-OS-API.md) · [Boot](docs/ALIEN-OS-BOOT.md) · [Formal](docs/ALIEN-OS-FORMAL.md) · [Design](docs/ALIEN-OS-DESIGN.md))
  - **Replaces:** C microkernels, Go/Node IPC glue, POSIX ambient authority
  - **Highlights:** **5/5** `/dev/kvm` Ring-0 workloads beat GCC `-O3` (**0.916x-0.998x**); CR3+PCID IPC **10.1x** Linux; **1,000** KVM domains ready in **24 ms** (**6.18x** Linux `146 ms`); **203.5 us** warm KVM reset (**1.96x** `posix_spawn`, **7.40x** `unshare`); **190** public Lean 4 proofs.
- **[8. Browser (AlienBrowser)](#8-browser-alienbrowser)** ([Guide](docs/ALIEN-BROWSER-GUIDE.md) · [Benchmarks](bench/browser/README.md) · [Demos](examples/alien_browser/README.md))
  - **Replaces:** Chromium/Blink, WebKit, ambient-authority JS runtimes
  - **Highlights:** Capability-isolated AML + Legacy Web engine; **165 us** 720p paint (**6,061 FPS**, **1.30x** C11 `-O3`, **1.60x** Rust `-O3`, **8.39x** V8), **13 us** dirty-tile (**#1**), **377 us** cold first frame (**3.00x** faster than HTML5+CSS4), **132** public Lean 4 proofs.

> **Try the Full Alien Stack in Your Browser (Zero Server):** Launch the **[AlienPic Wasm Playground](https://yariv.github.io/alien/playground/)** ([README](examples/alienpic/playground/README.md) · [Design](docs/ALIENPIC-PLAYGROUND-DESIGN.md)).
> Runs real Alien-UI, AlienWeb, AlienDB, AlienDW, live Alien-ML training, and quantized Mini-GPT 100% client-side in WebAssembly.

> **Effortless Bug Prevention Across the Stack:** Pure, immutable defaults let short function contracts machine-check memory safety, races, overflow, injection, and invariants across **every input** with zero unproven gaps.
> Learn **[Why Formal Verification?](docs/verification-and-security.md#why-formal-verification-and-why-lean-4)** and inspect **[real bugs caught in this repo](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**.

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lang-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lang-banner-light.svg">
    <img src="docs/assets/alien-lang-banner-light.svg" alt="Alien Language: Pure, Native, Self-Hosted and Verifiable" width="440">
  </picture>
</p>

## 1. Language

Alien is a pure, zero-libc native language compiling S-expression ASTs through **AIR** to **[10 targets](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** (x86-64, AArch64, `wasm32`).
Green actors, gradual-to-strict types, machine-checked proofs, and 9-language rendering come built in.

<!-- BENCH:HIGHLIGHTS_SPEED:START -->
- **Fast Compilation & Native Speed**: Compiles **9.2x–49.5x faster** than C `-O2` / Rust `-O` (**~49 ms** cold); beats C `-O2`, Rust `-O` (**1.9x–6.3x**), Go, Node, Erlang, and Python on [Mini-Alien runtime](#1-language).
<!-- BENCH:HIGHLIGHTS_SPEED:END -->
<!-- BENCH:HIGHLIGHTS_TOKENS:START -->
- **Zero Syntax Overhead & Lowest Token Cost**: Pure S-expression ASTs use **1.5x–1.9x fewer LLM tokens** (**12.0k** vs 18.3k–22.5k) and **2.0x–2.5x fewer LOC** than Go, Rust, and C with **~49 ms** cold compiles.
<!-- BENCH:HIGHLIGHTS_TOKENS:END -->
<!-- BENCH:HIGHLIGHTS_CONC:START -->
- **Lock-Free Parallelism & Green Actors (`--acr`)**: Wins **5/5** across 6 languages (**71.1 ns/hop** ping-pong, **603.1k req/s** HTTP/1.1; beats Go **1.3x–2.8x**, Erlang **2.6x–7.9x**, and Node **1.2x–4.8x**).
<!-- BENCH:HIGHLIGHTS_CONC:END -->
- **Full ACR suite: [5/6 primary-metric wins](bench/acr/conc_bench/README.md).** The generated line above covers four actor workloads and repeated-request HTTP/1.1. On the sixth workload, unique-request-ID HTTP/1.1, Alien beats Rust by **1.40x** and trails only C `epoll` by **3.9%** (**642.4k** vs **668.5k req/s**).
- **Machine-Checked Safety & Self-Hosting:** **0** static hazards (vs **146** in Rust, **968** in C11) via `--verify-native` and automatic proofs ([bugs caught](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)).
  - Targets **[10 platforms](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** with a **182-module** compiler (**162** core + **20** ACR) certified at a [Stage-2 == Stage-3 fixed point](docs/language-intro.md#quickstart).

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

> **Macros:** Compile times are measured post-expansion (cached by content hash), so benchmarks never reward hand-unrolled code; no Mini-Alien baseline defines custom macros.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-compile-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-compile-light.svg"><img src="docs/assets/bench/lang-compile-light.svg" alt="Compile Time (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-parse-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-parse-light.svg"><img src="docs/assets/bench/lang-parse-light.svg" alt="Runtime: parse-audit (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-eval-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-eval-light.svg"><img src="docs/assets/bench/lang-eval-light.svg" alt="Runtime: eval-symbolic (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-parallel-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-parallel-light.svg"><img src="docs/assets/bench/lang-parallel-light.svg" alt="Runtime: parallel-batch (ms)" width="390"></picture>
</p>

<!-- BENCH:STEADY_SUMMARY:START -->
- **Compiled rivals (2.55M-node corpus):** Alien `-O2` beats `rustc -O` by **1.9x–6.3x** (**24.7 ms** vs 156.2 ms on `parallel-batch`), `gcc -O2` by **1.3x–2.9x**, and Go by **1.2x–3.3x**.
- **Managed & dynamic rivals:** Beats Node.js by **2.3x–9.4x**, Erlang/BEAM by **6.6x–16.7x**, and Python by **20.1x–47.6x** across steady-state workloads.
- **Cold compile speed:** Compiles **9.2x–49.5x faster** than C `-O2` / Rust `-O`, **1.4x faster** than Go (`-O1`), and **9.6x–16.7x faster** than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

**ACR benchmarks:** [Six-language concurrency and HTTP/1.1](bench/acr/conc_bench/README.md) · [Four-language protocol and scale suite](bench/acr/proto_bench/README.md).

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
- **Ping-pong (W=4 workers, median of 5 runs, verified checksums):** Leads at **71.1 ns/hop** (**2.28x** Go, **2.18x** Node.js, **5.22x** Erlang, **91x–95x** C/Rust; **1.56 MB** VmHWM).
- **Ring & actor churn:** `ring` at **119.4 ns/hop** (**1.65x** Go, **2.33x** Node.js, **4.82x** Erlang); `churn` at **0.44 us/actor** (**7.91x** Erlang, **48.8x–52.5x** C/Rust).
- **HTTP/1.1 keep-alive:** Delivers **603.1k req/s** (**2.81x** Go `net/http`, **2.58x** Erlang, **4.76x** Node.js) with actor-per-connection isolation.
- **Fanout scale-up:** Scales to **50,000** live actors on 4 workers at **0.89 KB/actor** (vs Go 2.80, Node.js 3.58, Erlang 4.06 KB/actor; C/Rust hit OS-thread limits at 1,000).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

- **Six-language ACR concurrency (`7061532c1`, 192-CPU Genoa):** **180/180** concurrency samples passed. Alien leads **5/6** workloads; on unique-ID HTTP/1.1 it reaches **642.4k req/s** (**1.40x** Rust `459.8k`, **2.95x-5.57x** Erlang/Go/Node) and trails only C `epoll` (**668.5k req/s**) by 3.9%.
  - **Wave 12F protocol suite (`d8a53c549`):** **140/140** protocol samples passed. Alien led Raft at **85.0k commits/s**, beat Go's gRPC/TLS p99 (**0.76 vs 2.17 ms**), and used the least peak memory per actor at all three scale sizes (**0.71–0.83 KiB/actor**).
- **Test & proof coverage:** [ACR runners](docs/ACR.md#test-gates-make-test-acr-make-test-acr-a64) configure **656** x86-64 and **169** AArch64 checks (configured cases, not pass totals); see [ACR Lean proofs](bench/verify/acr/README.md).

<details>
<summary>Full 7-language headline breakdown</summary>

<!-- BENCH:HEADLINE_TABLE:START -->
- **Cold Compile:** **Alien -O1 / -O2 48.7 / 85.0 ms**
  - C -O0 / -O2: 155.3 / 778.2 ms · Rust -O0 / -O: 517.0 / 2,411.1 ms · Go (go1.27.3): 67.4 ms · Erlang (BEAM OTP 26): 814.8 ms
- **Runtime: parse-audit (2.55M nodes):** **Alien -O1 / -O2 222.2 / 134.5 ms**
  - C: 393.6 / 169.6 ms · Rust: 1,304.1 / 341.9 ms · Go: 162.2 ms · Node.js (v24): 306.3 ms · Erlang: 893.9 ms · Python (CPython 3.12): 2,704.6 ms
- **Runtime: eval-symbolic (50k TCO + HAMT):** **Alien -O1 / -O2 9.9 / 9.7 ms**
  - C: 22.1 / 12.6 ms · Rust: 73.3 / 18.5 ms · Go: 21.4 ms · Node.js: 86.5 ms · Erlang: 161.8 ms · Python: 370.3 ms
- **Runtime: parallel-batch (72 files, 6.13M nodes):** **Alien -O1 / -O2 29.7 / 24.7 ms**
  - C: 204.2 / 70.7 ms · Rust: 498.3 / 156.2 ms · Go: 81.7 ms · Node.js: 232.1 ms · Erlang: 397.6 ms · Python: 1,174.7 ms
- **Runtime: live-codegen (20 fns x 50k)<sup>1</sup>:** **Alien 22.8 ms** *(1-shot 34.5 ms)*
  - C: 647.9 / 630.2 ms · Rust: 3,008.8 / 2,962.2 ms · Go: 6,403.3 ms · Node.js: 49.2 ms · Erlang: 312.0 ms · Python: 151.4 ms
- **Lean 4 Verify (7 thms / hyps / hazards):** **Alien 103 LOC / 1 / 0**
  - C: 514 LOC / 53 / 968 · Rust: manual / 146 · Go: no verifier / 342 · Node.js: no verifier / 526 · Erlang: no verifier / 2 · Python: no verifier / 106
- **Code Tokens / LOC / Binary:** **Alien 12.0k tok / 1,177 LOC / 355–380 KB**
  - C: 22.5k tok / 2,558 LOC / 66 KB · Rust: 22.1k tok / 2,327 LOC / 10.78 MB · Go: 18.3k tok / 2,969 LOC / 5.65 MB · Node.js: 17.5k tok / 1,754 LOC · Erlang: 15.5k tok / 1,498 LOC / 38 KB · Python: 12.3k tok / 1,356 LOC
<!-- BENCH:HEADLINE_TABLE:END -->

<sup>1</sup> *`live-codegen` measures dynamic-codegen latency rather than AOT compiler throughput: Alien uses its W^X JIT, Erlang `compile:forms`, Node `new Function`, Python `exec`, and C/Rust/Go fork external compilers.*

</details>

**Deep links:** [Language Intro](docs/language-intro.md) · [Language Guide](docs/language-guide.md) · [10 Targets & FFI](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant) · [Concurrency & ACR](docs/concurrency-guide.md) ·
[Why Verification & Caught Bugs](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification) · [All Benchmarks](docs/benchmarks.md) · [Compiler Internals](docs/internals.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-banner-light.svg">
    <img src="docs/assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

## 2. Database (AlienDB)

**AlienDB (`lib/exp/db/`, 62 modules)** scales from a zero-runtime embedded library (**115.4 KiB** gzip lite `wasm32` with zero JS glue, or a **198.8 KiB** gzip arm64 lite C-ABI object) to multi-process `ALNR` TCP clusters with 2PC, quorum replication and HA Raft.
It executes **AlienQL (AQL)** natively over B+Tree, 4 KiB pager, columnar, HNSW, BM25, and `JSONB`/GIN storage (SQL is render-only for export).

- **Pay for what you use (Wave 12):** a **25-module** core / lite profile (enforced by an import-graph gate with 0 disallowed imports) plus **37** opt-in extensions such as `ai_memory`, `dw_live_bridge`, `jsonb_gin`, `aql_multi` and `acr_alnr_client`; all **62/62** modules build under `--strict-types -O2`.
  - Lite builds shrink gzip size: `embed_lite_wasm` is **38.2%** smaller than the full `embed_wasm`, and the `aql` core ELF is **47.6%** smaller than `aql_multi`.
- **Wave 12 head-to-head wins** ([full benchmarks](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)):
  - **WAL:** opt-in `wal_fast` beats LevelDB 1.23 like-for-like: `SIGKILL`-safe **2.021 ms** vs `2.561 ms` (**1.27x**) and `fdatasync` **556.2 ms** vs `615.8 ms` (**1.11x**) for 2,000 commits.
  - **Storage:** **10M** rows in a **16 MiB** pool sweep RocksDB 9.7.3 **5/5** (load **4,132 ms** vs `10,323 ms`); opt-in inline `mmap` beats LMDB 0.9.33 **4/5** at 10M; the 1M batched pager sweeps RocksDB, LMDB and SQLite3 **4/4**.
  - **JSONB:** opt-in `jsonb_gin` beats SQLite 3.54.1 **3/3** (nested `@>` **734 ns** vs `1,636 ns`, array `@>` **1,349 ns** vs `3,150 ns`, covering tuple **341 ns** vs `508 ns`).
  - **RPC & distribution:** `ALNR` v1 beats PostgreSQL 17.2 in **8/8** TPCB configs against both PL/pgSQL and SQL (**14,323 TPS** vs `8,992` / `8,358` at 16 clients with `fsync`); pipelined shard group commit lifts `fsync` 2PC **2.4x-9.9x** over Wave 11, and a keep-alive mTLS pool reaches **9,018 TPS** `fsync` at 8 clients.
  - **Edge & AI:** `wasm32` AQL runs 50k PK lookups **47.95x** faster than `sql.js` on Node and **55.26x** on Bun; `ai_memory` hits **100%** Recall@10 at **3,294 QPS**; `dw_live_bridge` applies 1,000 OLTP mutations to AlienDW in **0.675 ms** (**239x** faster than a full rebuild).
- **Machine-checked safety & crash resilience:** **266 public proofs** (**10** extracted + **256** sealed Lean 4.36.0 theorems in [`AlienDbSafety.lean`](bench/verify/db/AlienDbSafety.lean), **0 `sorry`**) covering MVCC/SI, WAL, 2PC, Cahill SSI, PITR, shard splits, group commit, quorum, optimizer plans, branch merges, `wal_fast`, `jsonb_gin` and the lite import gate.
  - Backed by the **2,500/2,500** Cycle 8 chaos swarm (including a live multi-process TCP cluster), **2,000/2,000** Cycle 7 trials, **4,700+** fuzz seeds, **100** `ChaosDisk` crash seeds, and live `kill -9` Raft, 2PC and Jepsen tests.
- **Distributed AlienQL & streams:** Multi-process `acr_dist_alnr` shards with cursor-paginated online split / merge, automatic follower rejoin and an online 2PC reaper; in-process `acr_dist_aql` with cross-shard Cahill SSI; `acr_aql_stream` push subscriptions (**1.53x-2.40x** faster than PostgreSQL 17.2 `LISTEN/NOTIFY`); PITR, Tier 2.5 spill, and Zero-ETL AlienDW HTAP.
- **Engine & scale:** Cost-based `aql_opt` optimizer (**515.6x** over a bad join order), **7.36 ns** O(1) copy-on-write `branch` forks (at **100k** rows) with time travel and 3-way merge, hash/sort-merge joins, composite indexes, **1M-vector** SQ8, and 5-target `--lib`.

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

- **Wins 11/12 workloads** against SQLite3, LMDB, RocksDB, Valkey, DuckDB, `hnswlib`, FTS5, PostgreSQL 17.2, and `sql.js` (verified checksums; [full tables](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)).
- **One honest loss in the 12-row suite:** LMDB's whole-file mmap (no WAL) leads the 10M-row load (**2,666 ms** vs `4,132 ms` in AlienDB's fixed 16 MiB pool).

<details>
<summary>Full 12-workload AlienQL vs open-source engines breakdown</summary>

- **Core Embedded & Columnar (W1-W3)**
  - **W1 (500k PK lookups):** AlienDB **17.48 ms** vs LMDB `145.14 ms`, SQLite3 `225.45 ms`, LevelDB `258.52 ms`, Valkey `283.45 ms`, RocksDB `300.74 ms`
  - **W2 (50k secondary lookups):** AlienDB **5.55 ms** vs LMDB `31.86 ms`, SQLite3 `43.18 ms`, LevelDB `55.59 ms`, RocksDB `70.88 ms`
  - **W3 (1M-row filtered aggregation):** AlienDB **1.03 ms** vs LMDB `5.53 ms`, DuckDB `7.96 ms`, SQLite3 `32.07 ms`, RocksDB `54.78 ms`
- **Bounded 16 MiB Pager (1M & 10M Rows)**
  - **Pager 1M rows / 16 MiB (1M gets):** AlienDB **428.3 ms** vs LMDB `699.1 ms`, SQLite3 `1,435.0 ms`, RocksDB `3,346.1 ms`
  - **Pager 1M (200k random updates):** AlienDB **127.3 ms** vs RocksDB `164.8 ms`, LMDB `536.9 ms`, SQLite3 `1,062.8 ms`
  - **Pager 10M rows / 16 MiB (load):** AlienDB `4,132 ms` vs LMDB **2,666 ms** (whole-file mmap, no WAL), RocksDB `10,323 ms`
- **Vector, Full-Text & JSONB**
  - **HNSW (10k x 128-d top-10):** AlienDB **23,528 QPS** vs `hnswlib` `16,866 QPS`
  - **BM25 (1-term top-10, 20k docs):** AlienDB **312,379 QPS** vs SQLite3 FTS5 `5,682 QPS`
  - **JSONB GIN `@>` & composite (10k docs):** AlienDB **734 ns** general GIN vs SQLite3 `1,636 ns` (`json_tree`), **341 ns** composite vs SQLite3 `508 ns` (covering expr idx)
  - **JSONB path-expression equality (10k docs):** AlienDB **317 ns** vs SQLite3 3.54.1 `705 ns`
- **Distributed RPC & Edge `wasm32`**
  - **`ALNR` RPC TPCB (16 clients, `fdatasync`):** AlienDB **14,323 TPS** vs PostgreSQL 17.2 `8,992` (PL/pgSQL) / `8,358` (SQL)
  - **`wasm32` 50k PK lookups (Node 24):** AlienDB **9.87 ms** vs `sql.js` `473.24 ms`

*AlienQL wins **11/12** rows (identical datasets, 3- or 5-run medians). Other honest gaps in the Wave 12 reruns: a single-row 1M `pager-put` load trails RocksDB (`991` vs `808 ms`), LMDB still wins the 10M load (`2,666` vs `5,839 ms`), and per-row `wasm32` staging trails `sql.js` on Node (`13.51` vs `12.82 ms`) while winning on Bun (see the User Guide).*

</details>

**Deep links:** [60-Second Quickstart](docs/ALIEN-DB-GUIDE.md#1-60-second-quickstart) · [Schema & Query DSL](docs/ALIEN-DB-GUIDE.md#3-schema--query-dsl-expdbdsl) ·
[MVCC & Durability](docs/ALIEN-DB-GUIDE.md#5-durability-tiers-wal-checkpoints--crash-recovery-expdbstorage-expdbwal) ·
[Distributed Raft](docs/ALIEN-DB-GUIDE.md#7-distributed-acr-shards-cdc-3-process-tcp-raft--crdts-expdbacr_shard-expdbacr_raft_tcp) ·
[AlienQL Engine](docs/ALIEN-DB-GUIDE.md#8-alienql-aql-query-engine-distributed-aql--sql-rendering) · [Embedded Mobile C-ABI](docs/ALIEN-DB-GUIDE.md#9-embedded-mobile--c-abi---lib-for-ios-macos-android-linux) ·
[Full DB Benchmarks](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-banner-light.svg">
    <img src="docs/assets/alien-web-banner-light.svg" alt="AlienWeb: Native HTTP/1.1, HTTP/2, HTTP/3 and Typed RPC" width="440">
  </picture>
</p>

## 3. Web (AlienWeb)

**AlienWeb (`lib/exp/web/`)** is a zero-C, green-actor web stack combining HTTP/1.1, native TLS 1.3 + HTTP/2/3, typed binary RPC (`ALNR` v1 + `wasm32`), live CDC views, and XSS-immune `SafeHtml`.

- **Native throughput against C, Rust, Go & Node.js** ([benchmarks](bench/web/README.md)):
  - **API & RPC:** **474.6k req/s** JSON API (**2.21x** Go, **3.66x** Node; **571.1k** / **1.01x** Rust in 14-stack run) and **574.8k RPC/s** typed binary RPC (**4.1%** faster than C, **1.17x** Go, **2.27x** Node).
  - **SSR, TLS & CDC:** **110.4k pages/s** escaped SSR (**1.23x** C, **18.0x** Go), TLS 1.3 + H2 at **1.28x** Go with **2.64x** less RAM, and **773.5k patches/s** CDC fan-out to **5,000** subscribers (**44%** lower p99 than Go).
- **Injection-proof & verified:** Closed `SafeHtml` tree (zero raw-HTML escape hatch, URL allowlists) backed by **347 public proofs** (**153** in [`AlienWebSafety.lean`](bench/verify/web/AlienWebSafety.lean) + **194** in [`AlienWebWave6Safety.lean`](bench/verify/web/AlienWebWave6Safety.lean)) covering escaping, smuggling, TLS 1.3, RPC, CDC, auth, and Wave 6 production batteries.
- **Full-stack with AlienDB & [AlienMVC](docs/ALIEN-MVC-GUIDE.md):** Direct in-process MVCC reader leases (**105k-114k req/s**, **30%** less RAM than Go), SSE/WebSocket live views, and `wasm32` browser RPC with dev hot reload.
  - Compile-time **AlienMVC** (`exp.mvc`, **40** modules, **143** public Lean proofs in [`AlienMvcSafety.lean`](bench/verify/mvc/AlienMvcSafety.lean)) cuts the matched board app to **211 LOC** (**2.4x-2.5x** smaller than Go/Raw; [`bench/web/mvc/`](bench/web/mvc/README.md)).
  - Phase 6B ranks **#1 overall** on **M1 SSR index** (**33.2k req/s**, **1.02x** Bun at **5.8x** lower RSS & **5.8x** lower p99, **6.91x** Go, **3.82x** Raw) and **M2 Bearer JSON** (**152.1k req/s**, **1.18x** Bun, **2.37x** Go, **4.59x** Raw, **386 us** #1 p99), **#1 non-Raw** on **M4 `422` SSR** (**212.1k req/s**, **1.94x** Bun, **2.15x** Go, **0.91x** Raw), and **122.0k req/s** (**466 us** #1 p99, **3.84x** Bun, **2.49x** Raw, **0.84x** Go non-MVCC slice) on **M3 MVCC writes** with **0** reconnects across **5.2M** requests; verified via `make test-web` and `make test-mvc`.

**Start here:** **[Alien App Builder Guide](docs/ALIEN-APP-BUILDER-GUIDE.md)** · **[Verified Privacy Guide](docs/ALIEN-PRIVACY-GUIDE.md)** · **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md)** · **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md)** · **[4-Platform AlienPic MVC Sample](examples/alienpic/mvc/README.md)**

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

**Deep links:** [Quickstart](docs/ALIEN-WEB-GUIDE.md#quick-start-http11-json-and-html) · [Typed Routing](docs/ALIEN-WEB-GUIDE.md#typed-routing-and-canonical-paths) · [Safe HTML](docs/ALIEN-WEB-GUIDE.md#safe-server-rendered-html) ·
[TLS 1.3 & HTTP/2](docs/ALIEN-WEB-GUIDE.md#native-tls-13-and-http2) · [Typed RPC & `wasm32`](docs/ALIEN-WEB-GUIDE.md#pure-alien-typed-rpc) · [AlienMVC Guide](docs/ALIEN-MVC-GUIDE.md) ·
[MVC Benchmarks](bench/web/mvc/README.md) · [14-Stack & Core Benchmarks](bench/web/README.md) · [TechEmpower-Style Suite](bench/web/techempower/README.md)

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

- **Sub-millisecond 120 Hz frames & instant live edits:** **0.17 ms** iOS / **0.33 ms** Android p50 touch-to-frame (**49x** / **25x** under the **8.33 ms** 120 Hz budget), with **25.9 ms** iOS (**108x** warm `swiftc`) and **25.6 ms** Android (**234x** Android SDK) live edits preserving state.
- **Compact, deterministic & safe:** **<= 512 KiB** widget slab, integer fixed-point flexbox, zero JS bridge, checked `--strict-types --caps none` frontend, fuel-bounded `AMBC v1` bytecode (zero W^X JIT), plus C11 and direct ARM64 AOT ([Wave 3](docs/EXP-TOUCH-WAVE3.md)).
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
        -1L, -1L, 0L, 536870911L, 0L, 536870911L, 16L, 16L, 16L, 16L, 16L, 0L, 1L,
        -1L, 3L, 0L, 255L
    )
    val buttonStyle = makeStyle(
        1536L, 704L, 0L, 536870911L, 0L, 536870911L, 0L, 0L, 0L, 0L, 0L, 0L, 0L,
        -1L, 0L, 0L, 255L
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

**Live Device Capture (`AlienPic`, 10K Feed / 240 Alien Photos):**

- **iOS 26.2 (iPhone 17 Pro, UIKit + SF Symbols)**
  - **Touch->Frame (Pinch/Pan/Heart):** **0.17 ms** p50 (`0.98 ms` max, **49x** under **8.33 ms** 120 Hz budget)
  - **10K Scroll:** **0.27 ms** p50 (**30.9x** under **8.33 ms** 120 Hz budget)
  - **Live edit vs native:** **25.9 ms** vs **2.79 s** warm `swiftc` (**108x faster**)
  - **State after edit:** **2.4x zoom & likes kept** (SwiftUI wiped)
- **Android 15 (SDK 35, Material 3 + View)**
  - **Touch->Frame (Pinch/Pan/Heart):** **0.33 ms** p50 (`1.56 ms` max, **25x** under **8.33 ms** 120 Hz budget)
  - **10K Scroll:** **0.51 ms** p50 (**16.3x** under **8.33 ms** 120 Hz budget)
  - **Live edit vs native:** **25.6 ms** (`33.8 ms` adb) vs **5.98 s** SDK (**234x faster**)
  - **State after edit:** **2.4x zoom & likes kept** (Android wiped)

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

**Alien-ML (`lib/exp/ml/`, 189 modules; `ext/ml/`)** unifies pure models, higher-order autodiff, direct PTX 7.x GPU kernels (zero LLVM/CUDA SDK), Metal/Vulkan compute, distributed training, and LLM serving with zero core bloat.

<!-- BENCH:ML_HEADLINE:START -->
**vs PyTorch 2.15.0 (CPU):** **1.70x–2.85x faster** across GEMM, fused blocks, KV decode & MiniGPT; **534x–18,418x faster** graph compile ([details](#5-machine-learning-alien-ml)).
<!-- BENCH:ML_HEADLINE:END -->

- **NVIDIA A100 single- & multi-GPU performance:**
  - **A100-80GB Llama-3 inference (60 cells, 1B/3B/8B):** **53 wins / 7 ties / 0 PyTorch wins** vs `gpt-fast` (`torch.compile` + CUDA Graphs + Triton + FlashAttn-2 + cuBLAS; **15/0/0** sweeps in `W8A16` & `W4A16`, **7/7** parity).
  - **4xA100-40GB multi-GPU:** Sweeps TP2/TP4 Llama-3 8B (**1.05x-3.70x**, **10/10** wins), matches 16-layer DP4 FSDP (**1.005x**), sweeps **8/8** small BF16 AllReduce cells (**1.15x-8.59x** vs NCCL/`symm_mem`; large NCCL `>512 KB` tracks within **<4%**) and DLPack CPU offload (**1.07x-4.02x**).
  - **Pre-training status ([`results_a100_train.json`](bench/ml/results_a100_train.json)):** `gpt-f32` is a parity-verified win (**1.007x** PyTorch 2.17, **1.057x** JAX 0.12.1); **7** BF16 cells still show `parity_failed` on strict 5-step checks (timing-only `1.07x-1.28x`).
- **CPU & quantized serving:** Wins **140/144 (97.2%)** Genoa Llama-3 cells vs PyTorch (**100%** sweeps in `BF16`, `Q8_VNNI`, `Q4_G32`, `B=4`), beats PyTorch on **9/9** core CPU ops (**1.70x-2.85x** steady-state, **534x-18,418x** compile), `llama.cpp` on GGUF decode, and FAISS on [CPU ANN](docs/ML-ANN.md).
- **Pure models to PTX, Metal & Vulkan:** `nn`, higher-order `autograd`, GPT-2/Llama-3/Qwen, LoRA/QLoRA, `.safetensors`, DDP/FSDP/TP4, Metal/Vulkan backends, and `deftile` GPU kernels (**83** PTX modules / **445** zero-spill kernels on `sm_80`/`sm_90`).
- **Machine-checked GPU safety:** **352 proofs** (**209** extracted + **143** hand-modeled, **0 `sorry`**), static SIMT barrier/bank-conflict checks, and `:donate` ownership ([Verification](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates)).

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
- **Graph compile (AMD EPYC-Genoa Processor, 8 threads, 0 leaked handles):** Compiles graph plans **534x–18,418x faster** than PyTorch `2.15.0+cpu` (**0.027–0.103 ms** vs 51.6–1,605 ms).
- **GEMM & fused blocks:** Runs `256x256` GEMM **1.70x faster** (**613 GF/s** vs 361 GF/s) and fused RMSNorm+GELU **1.80x faster** (**0.018 ms** vs 0.032 ms).
- **Training & KV decode:** Runs MiniGPT training step **2.85x faster** (**1.57 ms** vs 4.47 ms) and GPT-2 KV decode **2.62x faster** (**0.105 ms/tok** vs 0.274 ms/tok).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-1-light.svg"><img src="docs/assets/bench/ml-a100-1-light.svg" alt="Alien-ML A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-2-light.svg"><img src="docs/assets/bench/ml-a100-2-light.svg" alt="Alien-ML A100-80GB: Prefill S=512 (ms)" width="390"></picture>
</p>

**Deep links:** [60-Second Quickstart](docs/ML-GUIDE.md#60-second-quickstart) · [PyTorch Developers](docs/ML-GUIDE.md#track-1-for-pytorch-developers) · [GPU Kernel Hackers](docs/ML-GUIDE.md#track-2-for-gpu-kernel-hackers) ·
[Distributed Training](docs/ML-GUIDE.md#track-3-for-distributed-systems-engineers) · [Verification & Caught Bugs](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates) ·
[Quantized Inference](docs/ML-GUIDE.md#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) · [CPU ANN](docs/ML-ANN.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-dw-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-dw-banner-light.svg">
    <img src="docs/assets/alien-dw-banner-light.svg" alt="AlienDW: Columnar Lakehouse, AlienQL and GPU OLAP" width="440">
  </picture>
</p>

## 6. Data Warehouse (AlienDW)

**AlienDW (`lib/exp/dw/`, 47 modules)** is an **AlienQL (`AQL`)-only** columnar lakehouse (`ALNDW1`/`ALNDWC1`) with staged & vectorized queries, disk-spilling external operators, and **22 statically-verified Alien PTX/CUDA GPU OLAP & ML kernels**.
It integrates natively with **5/5 #1 direct-on-disk `io_uring` Parquet pushdown**, Arrow/Iceberg v2, live AlienDB HTAP delta-stripes, and zero-copy 8xA100 GPU VRAM feature-store handoff into Alien-ML DDP.

- **Beats DuckDB, ClickHouse (`chdb`), Polars & DataFusion bit-exact across CPU, Direct-on-Disk Parquet, Disk Spill & GPU:**
  - **CPU OLAP & TPC-H:** **0.16-0.24 ms** Q1 1M (**2.0x-56x** across **8/8** Core OLAP), **0.003-6.32 ms** ClickBench 1M (up to **60x** ClickHouse), and **22/22** TPC-H SF1 Dynamic AQL in **1,180 ms** (**5.0x** Wave 9A speedup, beating DuckDB 1.4.5 at `1,258 ms`).
  - **Direct-on-disk `io_uring` Parquet (5/5 #1 clean sweep, pure zero-C Alien):** **0.227 ms** footer meta, **2.03 ms** pruned 5%, **3.93 ms** Q6, **24.4 ms** Q1 Snappy, and **0.87 ms** ZSTD pruned (beating DuckDB, Polars, DataFusion & ClickHouse).
  - **Streaming disk spill:** **850 ms @ 108 MB RSS** on 8M-row/3M-group spill (**1.09x** faster & **2.4x** less RAM than DuckDB 1.4.5, which OOMs at `48-128 MB`).
  - **8xA100 GPU & VRAM->ML:** **600M-row SF100** multi-table Star-Join/CASE-Ratio + **1B-row** Q6 in **1.86 ms** (**537B rows/s**), **10B-row (480 GB, 1.5x cluster VRAM)** OOV in **1.98 s** (**5.06B rows/s**), **6.88 ms** single-GPU VRAM OLAP->ML (**11.7x** faster than PCIe bounce), and 8xA100 zero-copy VRAM feature-store -> **64M-row DDP ReLU MLP**.
- **Verified optimizer & lakehouse:** **112 `#print axioms`-audited (114 public / 118 total) zero-sorry Lean 4.36.0 theorems** (`0 sorry`; [`DwOptProofs.lean`](bench/verify/dw/DwOptProofs.lean)) across zone maps, 3VL, pushdown, bitset/direct joins, zero-DOM Thrift, Iceberg v2, HTAP delta-stripes, spill, and GPU striping, plus **2,500/2,500** 4-oracle DuckDB fuzzing and **24/24** suites.
- **Clean AQL perimeter, `<102 KiB` edge Wasm & open-format interop:** `alien-dw` CLI/REPL, `ALNR`/HTTP AQL server, **`101.8 KiB` raw / `46.1 KiB` gzip `AlienDW-Lite`** (`embed_lite_wasm.aln`, **344x smaller** than DuckDB-Wasm) + `2.76 MiB` full `AlienDW-Wasm` + `224 KiB` AArch64 `--lib` C-ABI, SQL export-only rendering, W^X UDF JIT, bidirectional Parquet/Arrow/Iceberg v2, and multimodal BM25+HNSW+TSDB.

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

*Wave 1-9 CPU, 5/5 #1 direct-on-disk Parquet, disk-spill, Iceberg v2, 101 KiB AlienDW-Lite Wasm, GPU OLAP->ML DDP, and 10B-row 8xA100 suites are checked in ([full results](docs/ALIEN-DW-GUIDE.md#multi-wave-scale-out-alienql-coreclickbenchtpc-h-direct-on-parquet-io_uring-streaming-spill--8x-a100-gpu-benchmarks-waves-2-9)).*

**Deep links:** [AlienDW User Guide](docs/ALIEN-DW-GUIDE.md) · [Architecture](docs/ALIEN-DW-DESIGN.md#1-executive-summary--core-philosophy) · [`ALNDW1` Storage & MVCC](docs/ALIEN-DW-DESIGN.md#4-storage-format-alndw1--crash-safe-mvcc-catalog-alndwc1) ·
[Staged Query Engine](docs/ALIEN-DW-DESIGN.md#5-query-compilation-execution-engine--verified-optimizer) · [Optimizer Proofs](bench/verify/dw/DwOptProofs.lean) · [1M-Row Benchmark Suite](bench/dw/bench_dw.aln)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-banner-light.svg">
    <img src="docs/assets/alien-os-banner-light.svg" alt="AlienOS: Three-Layer Capability Microkernel and SDK" width="440">
  </picture>
</p>

## 7. Operating System (AlienOS)

**AlienOS (`lib/exp/os*.aln`, 9 modules)** is a three-layer capability microkernel SDK: freestanding **Layer-0** `Alien-S`, **Layer-1** hardware MMU/IOMMU domains, and **Layer-2** MIR-verified SIPs (`--strict-unpriv`).

- **Ring-0/Ring-3, hardware-MMU & 1,000-domain density speed:**
  - **Layer-0 & ACR vs C/Go:** Beats Go on IPC (**142 ns**, **2.63x** faster) and 4-CPU fan-out (**1.48x**); Layer-0 `Alien-S` beats GCC `-O3` on two-ring IPC (**9.1%**) and frame alloc/free (**4.6%**; [results](bench/alien_os/results.json)).
  - **Hardware `/dev/kvm` Ring-0:** **5/5** functional Ring-0 workloads beat bare-metal GCC `-O3` (**0.916x-0.998x** across 5 VMM procs: `cap_check` **0.916x**, `pte_map` **0.933x**, `ipc_send_recv` **0.954x**, `cap_mint_check_revoke` **0.979x**, `frame_alloc_free` **0.998x**; `null` sits at the identical-`31 c0 c3` ceiling **0.999x**; [method and results](bench/alien_os/kvm/README.md)).
  - **Hardware `/dev/kvm` MMU:** CR3+PCID IPC hits **353.6 cyc** (**10.1x** Linux, **0.99x** C), fault+respawn **106x** Linux, and VirtIO-MMIO **1.70x-5.04x** `O_DIRECT` ([MMU](bench/alien_os/kvm_md_results.json)).
  - **1,000-domain density ([method and results](bench/alien_os/density/README.md)):** Hardware-isolated KVM domains reach READY in **23.7 ms** (**6.18x** Linux `146.1 ms`; fresh spot-check **25.28** vs `142.88 ms`, **5.65x**).
    - In the equal-width ACR vs Go matrix ([`acr_go_results.json`](bench/alien_os/density/acr_go_results.json)), **Compact ACR** uses **1.83x-3.39x** less READY PSS than Go (44/44 paired rounds), **Hot ACR** beats Go on 1w/4w matched sweeps (**1.20x/1.75x**: **0.357/0.218 ms** vs `0.427/0.383 ms`), and **Default ACR** leads 1w full batch (**0.307** vs `0.416 ms`, **1.36x**); Go still leads 4w full batch (`0.512` vs `0.684 ms`).
- **Zero ambient authority by construction:** Apps compile under `--caps none` with explicit typed capabilities (`DirCap`, `FileCap`, `TxCap`/`RxCap`, `FrameCap`, `ClockCap`, `ConsoleCap`), rights attenuation, and linear IPC frames (`ERR_MOVED`).
  - Identical app code runs across the pure reference kernel (`exp.os_ref`), zero-import Wasm32 kernel, and scoped POSIX adapter (`exp.os_host`).
- **Bootable x86-64 SMP + `virtio-net` & Wasm32 kernels:** Ring-3 ELF64 + CRC32 `AlienFS` guest restores in **203.5 us** dirty-page warm KVM (**1.96x** `posix_spawn`, **3.66x** `clone`, **7.40x** `unshare`; **761.5 us** full warm / **1.67 ms** cold; [Boot](docs/ALIEN-OS-BOOT.md)), and **7/7** SMP + `virtio-net` direct-call leaves beat GCC `-O3` (**0.933x** 31-round geomean; [SMP + Net](docs/ALIEN-OS-SMP-NET.md), [results](bench/alien_os/smp_net_results.json)).
  - **464 KB** zero-import Wasm32 kernel (**-41.5%** from `794 KB`) runs **10** isolated domains in-browser in the [Playground](examples/alienpic/playground/README.md).
- **Formally verified & hardened:** **190 public (245 total)** Init-only Lean 4.36.0 microkernel proofs + **22** pure contracts / **106** extracted declarations (**0 `sorry`**; [Formal Proofs](docs/ALIEN-OS-FORMAL.md)).
  - Backed by **1,349** negative MIR exploit tests (**997** x86-64 + **352** AArch64), **16/16** bounds trap probes, and a **200k-step** differential fuzzer.

**Start here:** **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** · **[x86-64 KVM Boot](docs/ALIEN-OS-BOOT.md)** · **[SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md)** · **[Lean 4 Proofs](docs/ALIEN-OS-FORMAL.md)** · **[Design](docs/ALIEN-OS-DESIGN.md)**

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-arch-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-arch.svg">
    <img src="docs/assets/alien-os-arch.svg" alt="AlienOS three-layer capability microkernel architecture" width="460">
  </picture>
</p>

**Alien** (pure `--caps none` capability-injected app: attenuates `root` to read-only, prints `etc/motd`, and verifies the kernel rejects writes):

```lisp
(import exp.os :as os)

;; Pure capability-injected AlienOS app (--caps none, zero ambient authority).
(def read-motd ((ctx os/AppCtx)) -> os/OsProg
  (let ((root (os/os-bag-dir ctx "root"))
        (con  (os/os-bag-console ctx "console")))
    (cond
      ((null root) (os/os-exit 1 "missing root DirCap"))
      ((null con)  (os/os-exit 1 "missing ConsoleCap"))
      (t
       (os/os-let ((ro  (os/os-attenuate-ro root))
                   (f   (os/os-open-at ro "etc/motd" 1))
                   (txt (os/os-read f))
                   (_p  (os/os-println con txt)))
         (os/os-try (w (os/os-write f "tamper"))
           (if (os/osres-ok w)
             (os/os-exit 2 "unexpected write on RO handle")
             (os/os-exit 0 (cat "RO write denied: " (os/osres-err w))))))))))
```

**Rendered Rust** (`build/alien-render --lang rust`, semantics helper prelude elided):

```rust
use exp::os as os;

/// Pure capability-injected AlienOS app (--caps none, zero ambient authority).
pub fn read_motd(ctx: os::Appctx) -> os::Osprog {
    let root = os::os_bag_dir(ctx, "root");
    let con = os::os_bag_console(ctx, "console");
    if root.is_none() {
        os::os_exit(1, "missing root DirCap")
    } else if con.is_none() {
        os::os_exit(1, "missing ConsoleCap")
    } else {
        // os-let: sequential kernel requests (exits 1 on capability denial)
        let ro = os::os_step(os::os_attenuate_ro(root));
        let f = os::os_step(os::os_open_at(ro, "etc/motd", 1));
        let txt = os::os_step(os::os_read(f));
        let _p = os::os_step(os::os_println(con, txt));
        let w = os::os_try(os::os_write(f, "tamper"));
        if al_truthy(&(os::osres_ok(w))) {
            os::os_exit(2, "unexpected write on RO handle")
        } else {
            os::os_exit(0, concat("RO write denied: ", os::osres_err(w)))
        }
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

See the [Ring-0 benchmark method](bench/alien_os/kvm/README.md) and [per-arm samples](bench/alien_os/kvm/results.json) for cycles, nanoseconds, and both C controls.
The Alien-S and C handlers do the same work behind a shared `SYSCALL`/`SYSRET` entry stub; host Linux syscalls provide context, not an equivalent isolation or workload comparison.

**Deep links:** [AlienOS App API & SDK](docs/ALIEN-OS-API.md) · [Bare-Metal x86-64 Boot](docs/ALIEN-OS-BOOT.md) · [Three-Layer Architecture](docs/ALIEN-OS-DESIGN.md#2-three-layer-alienos-architecture) ·
[Typed Alien-S Layer-0 Primitives](docs/ALIEN-S.md) · [Stateful Wasm32 Kernel](examples/alien_os/os_wasm_live.aln) · [IPC & Scheduler Benchmarks](bench/alien_os/README.md) ·
[Ring-0 `/dev/kvm`](bench/alien_os/kvm/README.md) · [Multi-Domain MMU `/dev/kvm`](bench/alien_os/kvm_md/README.md) · [SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md) · [Lean 4 Proofs](docs/ALIEN-OS-FORMAL.md) · [1,000-Domain Density Benchmarks](bench/alien_os/density/README.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-browser-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-browser-banner-light.svg">
    <img src="docs/assets/alien-browser-banner-light.svg" alt="AlienBrowser: Capability-Isolated Browser and Pure AML" width="440">
  </picture>
</p>

## 8. Browser (AlienBrowser)

**AlienBrowser (`lib/exp/browser/`)** is a pure-Alien, capability-isolated web and **AML (Alien Markup Language)** browser engine built for **AlienOS**, native CLI/desktop hosts, **AlienTouch** shared UI (`touch_bridge.aln`), and zero-server `wasm32-web` embedding.
All **35** core browser modules compile under `--caps none` (**34** under `--caps none --strict-types`, plus `os_browser.aln` over `exp.os_ref`) with zero `!dyn` closures and zero ambient authority.

- **AML-Native (`.amlb` v2) + Bounded Legacy Web over One Verified Core:**
  - **Dual document tiers:** Renders S-expression `.aml` text and compact canonical CRC-32 `.amlb` v2 binary slabs (`5.7 KB` raw: **3.5x** smaller than HTML+CSS) alongside fail-closed WHATWG HTML5 (`exp.html5`) and CSS Selectors Level 4 (`exp.css_selector`).
  - **Compiled Legacy JS & dual-serve:** Fuel-metered flat-register `JBC` JS compiler with verified `OP-LOOP-ADD1` loop fusion (`js_compile.aln`, **154x** faster than AST walk) and `js_vm` fallback; dual-serve via `lib/exp/web/aml.aln` (`Accept` + `Vary: Accept`).
- **Zero-Overdraw Band Compositor, Accessibility, CSP3, Transport & Quarantined Downloads:**
  - **Zero ambient authority & CSP3:** Explicit manifests (`(caps none)` = zero network, cookies, or storage), monotonic CSP Level 3 + `nosniff` + downgrade-safe `Referrer-Policy`, ledger-enforced one-shot `CAP_DOWNLOAD` quarantine (`csp.aln`), DNS-rebind IP pinning, first-party-only cookies (`__Host-`/`__Secure-`), and origin-partitioned HTTP cache (`ETag`/`304`).
  - **Transport, rendering & A11y:** Site-partitioned HTTP/2 (`acr_h2`) + HTTP/3 QUIC (`acr_h3`) pool (`acr_http_pool`), O(N) SSE + fail-closed WS, single-pass zero-overdraw band compositor (`paint_band.aln`) + spatial `TileGrid`, ARIA Accessibility Tree + WCAG 2.1 contrast (`a11y.aln`), Find-in-Page + Reader Mode (`reader.aln`), TrueType `GlyphAtlas`, inline `<svg>`, `Canvas2D`, and tables/z-index (`render_rich.aln`).
  - **Safe widgets & sandboxed plugins:** Native form widgets + one-shot `CAP_CLIPBOARD_W`, zero-cap PDF viewing (`exp.pdf`), and `CAP_WASM` zero-import in-tab Wasm (`exp.wasm`).
- **Formally Verified & Fuzz-Hardened:**
  - **Machine-checked proofs:** **132 public Lean 4.36.0 `0 sorry` theorems** (**12** extracted from `verify_sec.aln` + **120** in [`verify_sec_theorems.lean`](lib/exp/browser/verify_sec_theorems.lean)).
  - **Adversarial & E2E gates:** **240+** security assertions, **1,500,000** fuzz trials, **10-page** offline corpus, loopback H2 + H3 QUIC + WS + AlienMVC + AlienTouch E2E (`12/12` gates), and a **12-export** `wasm32-web` playground ([`examples/alien_browser/`](examples/alien_browser/README.md)).

**AML Page** (zero ambient authority, from [`examples/alien_browser/os_shell_browser_demo.aln`](examples/alien_browser/os_shell_browser_demo.aln)):

```lisp
(aml 1
  (head
    (title "AlienOS Shell Page")
    (caps none)
    (theme (style r (bg #0e1116) (fg #e6edf3) (pad 12px))))
  (view
    (page :style r
      (h1 "Launched from AlienOS")
      (p "Zero ambient authority."))))
```

Dual-serve `.amlb` / `.aml` / safe HTML5 from one **AlienWeb** or **AlienMVC** handler via `(waml/aml-dual-serve-response req-headers aml-doc html-fallback 1)` ([`docs/ALIEN-BROWSER-GUIDE.md`](docs/ALIEN-BROWSER-GUIDE.md#dual-serve-with-alienweb--alienmvc)).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-1-light.svg"><img src="docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-2-light.svg"><img src="docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-3-light.svg"><img src="docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-4-light.svg"><img src="docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactive Update" width="390"></picture>
</p>

**200-Card 720p Pipeline (3-round median, 192-vCPU EPYC, AlienBrowser `-O2`):**

- **Full-Fidelity 720p Paint** *(rounded + 4-side borders + 3x5 glyphs)*: **165 us** (**6,061 FPS**, **#1**)
  - **1.30x** faster than C11 `-O3` (`214 us`), **1.60x** Rust `-O3` (`264 us`), **5.68x** Bun JSC (`938 us`), and **8.39x** Node V8 (`1,384 us`).
- **Dirty-Tile Repaint** *(1/15 tile, like-for-like full fidelity)*: **13 us** (**76,923 FPS**, **#1**)
  - **2.23x** faster than C11 `-O3` (`29 us`), **2.62x** Rust `-O3` (`34 us`), **7.92x** Bun (`103 us`), and **12.8x** Node (`167 us`).
- **Tab Isolation Recycle** *(20-domain AlienOS `DRAIN_SLOT`)*: **33 us** (**#1**, **3.45x-17.8x** faster)
  - Beats Bun (`114 us`), C `fork` (`267 us`), Node (`386 us`), and Rust (`589 us`).
- **Sandboxed Reactive Update** *(`AMLV1` vs JS VMs / JBC)*: **151 ns** (**#1** vs JS VMs)
  - **1.46x** faster than Node V8 (`220 ns`) and **1.88x** faster than Bun JSC (`284 ns`); fused Legacy JBC hits **377 ns** (**154x** over AST).
- **AML (`.amlb` v2) vs Legacy Cold First Frame** *(Parse+Audit+Layout+720p)*: **377 us** (`.amlb` v2 `5.7 KB`, parse **85 us**)
  - **3.00x** faster cold load, **3.49x** smaller raw wire size, & **10.6x** faster parse than Legacy HTML5+CSS4 (`1,130 us`, `20.0 KB`, parse `902 us`).

**Deep links:** [AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md) · [Architecture Spec](docs/ALIEN-BROWSER-DESIGN.md) · [AML vs Legacy & 5-Engine Benchmarks](bench/browser/README.md) ·
[Interactive Wasm32 & AlienMVC Demos](examples/alien_browser/README.md) · [Lean 4 Security Proofs](lib/exp/browser/verify_sec_theorems.lean)

---

## Quickstart

On a machine with a prebuilt `build/alien-compiler` (or run `make bootstrap` once on a fresh Linux x86-64 or macOS Apple Silicon host):

```bash
make all          # Build self-hosted alien-compiler (Stage-2 == Stage-3 fixed point) + all 15 native tools
make examples     # Compile & run the 6 core examples
make test         # Run all 24 test phases + tool self-tests (zero Python)
make check        # Full gate: test + examples + formal proof verification
```

*Every build certifies a **Stage-2 == Stage-3 fixed point**: the compiler compiles itself twice into byte-identical binaries.*
See **[Language Intro: Quickstart](docs/language-intro.md#quickstart)** for daily commands, 10-target cross-compilation, and dev tools (`alien-lsp`, `alien-flamegraph`, `alien-prop`).

---

## Documentation

**Core Language**
- **[Language Intro](docs/language-intro.md):** Walkthroughs, execution/checking continuum, AIR overview, and full Quickstart.
- **[Language Guide](docs/language-guide.md):** Syntax, static typing, ADTs, traits, records, affine `!T`, arenas, macros, and best practices.
- **[API & Builtins Reference](docs/api-reference.md):** Canonical builtins, stdlib helpers, collections, SIMD vectors, actors, and `lib/exp/`.
- **[CLI & Tooling](docs/cli-and-tooling.md):** CLI flags, warm daemon, `.xao` linker, 9-language `alien-render`, `alien-fmt`, LSP, flamegraph, and property tester.
- **[Concurrency & ACR](docs/concurrency-guide.md):** Pure fork-join (`par-let`, `pmap`, `pfold`), OS-thread actors, and `--acr` green actors ([ACR Reference](docs/ACR.md)).

**Stack Pillars**
- **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md):** Embedded & distributed AlienQL database (`lib/exp/db/`), MVCC/SI, WAL, Raft, mobile `--lib`, and benchmarks.
- **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md):** Native HTTP/1.1, TLS 1.3 + HTTP/2, `ALNR` v1 RPC, `SafeHtml`, WebSockets/SSE, `wasm32` RPC, and live CDC.
- **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md):** Compile-time MVC (`lib/exp/mvc/`, 40 modules) across Web, AlienTouch, Desktop, and AlienOS with 143 public Lean proofs.
- **[AlienTouch Guide](docs/EXP-TOUCH.md):** Native iOS UIKit, Android View, and Web/PWA UI engine (`lib/exp/touch/`), `AMBC v1` hot reload, AOT C11/ARM64, and [`AlienPic`](examples/alienpic/README.md).
- **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md):** Capability-isolated AML & Legacy browser (`lib/exp/browser/`, 36 modules; [Design](docs/ALIEN-BROWSER-DESIGN.md)) with 165 us 720p paint (#1 vs C11/Rust), 13 us dirty-tile, `.amlb` v2, A11y/Find/Reader, CSP3, live H2/H3/WS, AlienTouch bridge, and 132 public Lean proofs.
- **[Alien-ML User Guide](docs/ML-GUIDE.md):** Pure `nn`/`autograd`, direct PTX 7.x & `deftile` GPU kernels, DDP/FSDP/TP training, quantized serving, and 352 proofs.
- **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md):** AlienQL columnar lakehouse (`lib/exp/dw/`, 47 modules), 5/5 #1 direct-on-disk Parquet, 101 KiB `AlienDW-Lite` wasm32, 22 PTX kernels (600M SF100 & 10B OOV GPU OLAP + DDP MLP), 2,500/2,500 4-oracle fuzz, and 112 audited (114 public) Lean proofs.
- **[AlienOS App API & SDK](docs/ALIEN-OS-API.md):** Zero-ambient-authority capability OS SDK (`--caps none`), [x86-64 KVM boot](docs/ALIEN-OS-BOOT.md), [SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md), [190 Lean 4 proofs](docs/ALIEN-OS-FORMAL.md), and [three-layer design](docs/ALIEN-OS-DESIGN.md).

**Verification, Security & Internals**
- **[Verified Privacy Guide](docs/ALIEN-PRIVACY-GUIDE.md):** Progressive L0-L4 privacy policies, durable erasure, consent withdrawal, and free extracted Lean 4 certificates.
- **[Verification & Security](docs/verification-and-security.md):** Plain-English formal verification, caught bugs, `--verify-native`, Lean 4 extraction, capabilities, and sandboxes.
- **[Cryptography](docs/CRYPTOGRAPHY.md):** Zero-dependency crypto (`exp.crypto`, TLS 1.3, X.509, SCRAM-SHA-256), constant-time matrix, and [external audit scope](docs/CRYPTO-AUDIT-SCOPE.md) (internally verified with Lean 4 proofs, OpenSSL differential checks and CT-taint analysis; not yet externally audited or FIPS 140-3 validated).
- **[Multi-Target & C-ABI](docs/MULTI-TARGET.md):** All 10 native & Wasm targets (`ELF64`, `Mach-O 64`, `COFF64`, `.wasm`/WASI), FFI v2, C99 headers, XCFrameworks, and AARs.
- **[Benchmarks & Charts](docs/benchmarks.md):** Auto-updated 7-language, 6-language concurrency, Alien-ML, stack, verification, token, and binary-footprint benchmarks.
- **[Debug Info (`-g`)](docs/DEBUG-INFO.md):** DWARF 4 line tables, statement lines, CFI unwind tables, formal parameters, and `.symtab` for `gdb`/`perf`.
- **[Compiler Internals](docs/internals.md):** 182-module compiler (`162` core + `20` ACR), [AIR Spec](docs/AIR.md), `-O1`/`-O2` passes, adaptive GC, Alien-S runtime, and known issues.

---

## Repository Layout

- [`src/`](src/): 182 Stage-0 compiler sources (`162` core + `20` ACR `xa_acr_*.aln`: frontend, AIR, Alien-S runtime/PAL, object writers, x86-64/AArch64/`wasm32` backends, stdlib) + assembled [`xa_compiler_all.aln`](src/xa_compiler_all.aln).
- [`tools/`](tools/): 15 self-hosted native tools (`alien`, `alien-link`, `alien-opt`, `alien-lean`, `alien-verify`, `alien-fmt`, `alien-ir-verify`, `alien-render`, `alien-eval`, `alien-air-eval`, `alien-fuzz`, `alien-test`, `alien-run`, `alien-runner`, `alien-mvc`).
  - Also holds [`tools/scripts/`](tools/scripts/), sharded tool sources, CI workflows ([`tools/ci/`](tools/ci/)), and the one-time C11 bootstrapper ([`tools/bootstrap/`](tools/bootstrap/)).
- [`lib/`](lib/): Core libraries ([`macros.aln`](lib/macros.aln), [`result.aln`](lib/result.aln), [`result_io.aln`](lib/result_io.aln)), 53 ACR modules (`lib/acr_*.aln`), and [`lib/exp/`](lib/exp/README.md) (`1,160+` `.aln` modules across `200+` documented packages).
  - Stack packages: [`db/`](lib/exp/db/), [`web/`](lib/exp/web/), [`mvc/`](lib/exp/mvc/), [`touch/`](lib/exp/touch/), [`ml/`](lib/exp/ml/), [`dw/`](lib/exp/dw/), and [`browser/`](lib/exp/browser/).
- [`ext/`](ext/): Native host runtime adapters for Alien-ML (`ext/ml/`) and AlienTouch (`ext/touch/`).
- [`examples/`](examples/): 6 core demos (`make examples`), 16 Alien-ML, 9 AlienTouch, AlienWeb, AlienOS (`examples/alien_os/`), AlienBrowser ([`examples/alien_browser/`](examples/alien_browser/README.md)), and [`AlienPic`](examples/alienpic/README.md) (`examples/alienpic/`).
- [`docs/`](docs/): Stack user guides, references, architecture specs, benchmark SVG/GIF assets ([`docs/assets/`](docs/assets/)), and auto-generated multi-language source views ([`docs/rendered/`](docs/rendered/)).
- [`bench/`](bench/): 7-language Mini-Alien suite (`make bench`), 6-language ACR concurrency suite (`bench/acr/`), stack suites (`bench/db/`, `bench/web/`, `bench/touch/`, `bench/ml/`, `bench/dw/`, `bench/alien_os/`, [`bench/browser/`](bench/browser/README.md)), and proof suites (`bench/verify/`).
- [`tests/`](tests/): 24-phase compiler/runtime regression suite (`tests/regress/`) and per-pillar/subsystem test, fuzz, and chaos suites (`tests/{acr,browser,compiler,crypto,db,dw,ml,multi_target,mvc,touch,web}/`).
- [`AGENTS.md`](AGENTS.md): Compiler invariants, coding best practices, file/function size caps, documentation routing, and review policy.
