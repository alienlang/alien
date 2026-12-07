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
Its pure S-expression core lets AI agents write succinct, fast-compiling code without sacrificing readability for human reviewers, who can read Alien code in their favorite syntax via `alien-render`.

For updates follow [@yarivs](http://x.com/yarivs).

### Try It in Your Browser

Before you dive in, check out our browser-based demos (zero server, running client-side in WebAssembly):

- **[Full-Stack Dev Playground](https://yariv.github.io/alien/playground/)** ([source](examples/alienpic/playground/README.md)): Zero-server web IDE running AlienOS, live-editable AlienTouch UI, AlienDB, AlienDW analytics, live Alien-ML training, and a quantized Mini-GPT in WebAssembly.
- **[AlienPic Photo App](https://yariv.github.io/alien/alienpic/)** ([source](examples/alienpic/README.md)): 10,000-photo editorial app compiled to WebAssembly from the exact same pure Alien bytecode used on native iOS UIKit and Android Views.
- **[AlienBrowser Playground](examples/alien_browser/README.md#2-live-interactive-webassembly-browser-playground-web--browser_wasmaln)**: Browser-in-a-browser WebAssembly canvas demo with live hit-testing, 256x256 dirty-tile heatmap, Safe Reader Mode, and zero-cap PDF viewing.
- **[AlienOS Web Microkernel](examples/alien_os/README.md)**: Interactive Wasm32 capability microkernel terminal and 4-tab visual kernel inspector (also builds as a standalone single-file HTML bundle).
- **[AlienTouch Web/PWA Host](examples/touch/README.md)**: Cross-platform AlienTouch UI demos running in the browser over the same binary patch protocol as native iOS and Android.

### The 8 Pillars

- **[1. Language](#1-language)** ([Intro](docs/language-intro.md) · [Guide](docs/language-guide.md))
  - **Replaces:** C/C++, Rust, Go, Erlang, Python, Node.js
  - **Highlights:** **9.2x-49.5x** faster compiles (**~49 ms** cold, **1.4x** Go); **1.3x-6.3x** faster native speed than C `-O2` & Rust `-O`; **355-380 KB** static binaries (**15x** smaller than Go, **28x** smaller than Rust); **0** static hazards (vs **146** Rust, **968** C11); **1.63x-2.55x** faster post-quantum crypto than OpenSSL 3.5.9 (built-in, new & still hardening); [six-language ACR benchmarks](bench/acr/conc_bench/README.md).
- **[2. Database (AlienDB)](#2-database-aliendb)** ([Guide](docs/ALIEN-DB-GUIDE.md))
  - **Replaces:** SQLite, LMDB, RocksDB, Valkey, `hnswlib`, FTS5
  - **Highlights:** AlienQL-only embedded & distributed engine; **1.6x-1.7x** PostgreSQL 17.2 TPCB throughput (**14,323 TPS** with `fsync`), **2.5x-17x** faster embedded lookups & scans than RocksDB/SQLite3/LMDB (**7.7x** DuckDB on 1M agg, **48x-55x** `sql.js` in Wasm), **115.4 KiB** gzip lite Wasm, and **266** public Lean proofs.
- **[3. Web (AlienWeb & AlienMVC)](#3-web-alienweb)** ([Web Guide](docs/ALIEN-WEB-GUIDE.md) · [MVC Guide](docs/ALIEN-MVC-GUIDE.md))
  - **Replaces:** Go `net/http`, Node.js, Nginx, gRPC
  - **Highlights:** **474.6k req/s** JSON API (**2.21x** Go, **3.66x** Node), **574.8k RPC/s** (**4.1%** faster than C, **1.17x** Go), **110.4k pages/s** SSR (**1.23x** C, **18.0x** Go); AlienMVC app in **211 LOC** (**2.4x-2.5x** smaller than Go/Raw).
- **[4. Mobile (AlienTouch)](#4-mobile-alientouch)** ([Guide](docs/EXP-TOUCH.md) · [Examples](examples/touch/README.md))
  - **Replaces:** SwiftUI, Android SDK/Compose, React Native
  - **Highlights:** **0.17 ms** iOS / **0.33 ms** Android frames (**49x** / **25x** under the **8.33 ms** 120 Hz budget); **108x** faster iOS & **234x** faster Android live edits with preserved state.
- **[5. Machine Learning (Alien-ML)](#5-machine-learning-alien-ml)** ([Guide](docs/ML-GUIDE.md))
  - **Replaces:** PyTorch, Triton, CUDA C++, NCCL glue
  - **Highlights:** Up to **4.18x** faster than PyTorch `gpt-fast` on A100-80GB Llama-3 inference (**0** PyTorch wins); **1.05x-3.70x** faster on 4xA100 TP2/TP4; **1.70x-2.85x** faster CPU GEMM/training/KV decode & **534x-18,418x** faster graph compile; **352** Lean proofs.
- **[6. Data Warehouse (AlienDW)](#6-data-warehouse-aliendw)** ([Guide](docs/ALIEN-DW-GUIDE.md))
  - **Replaces:** DuckDB, ClickHouse, Polars, DataFusion
  - **Highlights:** AlienQL-only lakehouse: **2.0x-56x** faster Core OLAP, **3.6x-460x** faster Parquet metadata (**0.227 ms**) & faster full 22-query TPC-H SF1 than DuckDB (**1,180 ms** vs `1,258 ms`); **101.8 KiB** `AlienDW-Lite` Wasm (**344x** smaller than DuckDB-Wasm); **10B-row (480 GB)** 8xA100 OOV in **1.98 s** (**5.06B rows/s**); **112** audited (**114** public) Lean proofs.
- **[7. Operating System (AlienOS)](#7-operating-system-alienos)** ([API](docs/ALIEN-OS-API.md) · [Boot](docs/ALIEN-OS-BOOT.md) · [Formal](docs/ALIEN-OS-FORMAL.md) · [Design](docs/ALIEN-OS-DESIGN.md))
  - **Replaces:** C microkernels, Go/Node IPC glue, POSIX ambient authority
  - **Highlights:** Early-stage capability microkernel: up to **8.4%** faster `/dev/kvm` Ring-0 syscalls than GCC `-O3` (**0.916x-0.998x**); CR3+PCID IPC **10.1x** Linux; **1,000** KVM domains ready in **23.7 ms** (**6.18x** Linux `146.1 ms`); **203.5 us** warm KVM reset (**1.96x** `posix_spawn`, **7.40x** `unshare`); **194** public Lean 4 proofs.
- **[8. Browser (AlienBrowser)](#8-browser-alienbrowser)** ([Guide](docs/ALIEN-BROWSER-GUIDE.md) · [Benchmarks](bench/browser/README.md) · [Demos](examples/alien_browser/README.md))
  - **Replaces:** Chromium/Blink, WebKit, ambient-authority JS runtimes
  - **Highlights:** Early-stage capability-isolated AML + Legacy Web engine; **165 us** 720p paint (**6,061 FPS**, **1.30x** C11 `-O3`, **1.60x** Rust `-O3`, **8.39x** V8), **13 us** dirty-tile (**2.23x-12.8x** faster), **377 us** cold first frame (**3.00x** faster than HTML5+CSS4), **132** public Lean 4 proofs.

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
- **Lock-Free Parallelism & Green Actors (`--acr`)**: **71.1 ns/hop** ping-pong, **603.1k req/s** HTTP/1.1, and **0.89 KB/actor** at 50k actors (beats Go **1.3x–2.8x**, Erlang **2.6x–7.9x**, and Node **1.2x–4.8x**).
<!-- BENCH:HIGHLIGHTS_CONC:END -->
- **Unique-ID HTTP/1.1 & compact static binaries:** Hits **642.4k req/s** on unique-request-ID HTTP/1.1 (**1.40x** faster than Rust `459.8k`, **2.95x-5.57x** faster than Erlang/Go/Node, within **3.9%** of C `epoll` at `668.5k req/s`; [ACR suite](bench/acr/conc_bench/README.md)), and compiles to **355-380 KB** static zero-libc native binaries (**15x** smaller than Go `5.65 MB`, **28x** smaller than Rust `10.78 MB`, second only to dynamically-linked C `66 KB`).
- **Machine-Checked Safety & Self-Hosting:** **0** static hazards (vs **146** in Rust, **968** in C11) via `--verify-native` and automatic proofs ([bugs caught](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)).
  - Targets **[10 platforms](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** with a **182-module** compiler (**162** core + **20** ACR) certified at a [Stage-2 == Stage-3 fixed point](docs/language-intro.md#quickstart).
- **Built-in Zero-Dependency Cryptography (new & still hardening):** Pure `--caps none` classical & post-quantum crypto (TLS 1.3, X25519, Ed25519, AES-GCM, ChaCha20-Poly1305, SHA-2/3, ML-KEM-768, ML-DSA-65, SLH-DSA, HPKE) with zero OpenSSL/BoringSSL dependencies across all 10 targets and **1,000+** Lean 4 `0 sorry` proofs ([Cryptography](docs/CRYPTOGRAPHY.md), [Audit Scope](docs/CRYPTO-AUDIT-SCOPE.md)).
  - **1.63x-2.55x faster** than OpenSSL 3.5.9 and **1.23x-4.35x faster** than Go 1.27.3 on post-quantum ML-KEM-768 & ML-DSA-65 verify (**64,089 ops/s** ML-KEM-768 encaps; **1.30x** OpenSSL on ML-DSA-65 sign), matching OpenSSL and Go on SHA-256 (**1,449 MB/s**).
  - *Disclaimer: Alien's cryptography stack is new and still hardening (internally verified with Lean 4 proofs, **85,647** OpenSSL differential checks, and constant-time taint analysis; not yet externally audited or FIPS 140-3 validated).*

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

- **Protocol, HTTP/1.1 & actor-memory benchmarks (192-vCPU Genoa):** Reaches **642.4k req/s** on unique-ID HTTP/1.1 (**1.40x** Rust `459.8k`, **2.95x-5.57x** Erlang/Go/Node; within **3.9%** of C `epoll` at `668.5k req/s`), **85.0k commits/s** on Raft, **2.84x** lower gRPC/TLS p99 latency than Go (**0.76 ms** vs `2.17 ms`), and the lowest peak memory per actor across all scale tiers (**0.71-0.83 KiB/actor**).
- **Test & proof coverage:** [ACR runners](docs/ACR.md#test-gates-make-test-acr-make-test-acr-a64) configure **656** x86-64 and **169** AArch64 checks; see [ACR Lean proofs](bench/verify/acr/README.md).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/crypto-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/crypto-1-light.svg"><img src="docs/assets/bench/crypto-1-light.svg" alt="Alien Crypto: Post-Quantum ML-KEM-768 and ML-DSA-65 vs OpenSSL and Go (ops/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/crypto-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/crypto-2-light.svg"><img src="docs/assets/bench/crypto-2-light.svg" alt="Alien Crypto: Classical Hashes and AEAD vs OpenSSL and Go (MB/s)" width="390"></picture>
</p>

- **Post-quantum crypto (pinned 1-core Genoa, SHA-256 digest-matched vs OpenSSL 3.5.9 & Go 1.27.3):** **1.63x-1.89x** faster than OpenSSL (**2.28x-4.35x** faster than Go) across ML-KEM-768 keygen/encaps/decaps, and **2.55x** faster than OpenSSL (**1.23x** Go) on ML-DSA-65 verify (**1.30x** OpenSSL, `0.95x` Go on ML-DSA-65 sign; [crypto benchmarks](bench/crypto/README.md)).
- **Classical hashes, AEAD & hardening status:** SHA-256 matches OpenSSL & Go (**1,449 MB/s**), SHA3-256 is **1.17x** faster than Go (**368 MB/s**), and AES-128-GCM reaches **2,264 MB/s** (~5.2 GB/s single-pass VAES seal; `0.97x` Go), while constant-time ECC & AEAD continue hardening toward OpenSSL assembly ([Cryptography](docs/CRYPTOGRAPHY.md)).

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
- **Code Tokens / LOC / Binary:** **Alien 12.0k tok / 1,177 LOC / 355–380 KB static ELF64** *(compact native vs Go/Rust; 2nd only to C+libc)*
  - C: 22.5k tok / 2,558 LOC / 66 KB (dynamic libc) · Rust: 22.1k tok / 2,327 LOC / 10.78 MB · Go: 18.3k tok / 2,969 LOC / 5.65 MB · Node.js: 17.5k tok / 1,754 LOC · Erlang: 15.5k tok / 1,498 LOC / 38 KB (.beam + BEAM VM) · Python: 12.3k tok / 1,356 LOC
<!-- BENCH:HEADLINE_TABLE:END -->

<sup>1</sup> *`live-codegen` measures dynamic-codegen latency rather than AOT compiler throughput: Alien uses its W^X JIT, Erlang `compile:forms`, Node `new Function`, Python `exec`, and C/Rust/Go fork external compilers.*

</details>

**Deep links:** [Language Intro](docs/language-intro.md) · [Language Guide](docs/language-guide.md) · [10 Targets & FFI](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant) · [Concurrency & ACR](docs/concurrency-guide.md) ·
[Cryptography & Benchmarks](docs/CRYPTOGRAPHY.md) · [Why Verification & Caught Bugs](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification) · [All Benchmarks](docs/benchmarks.md) · [Compiler Internals](docs/internals.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-banner-light.svg">
    <img src="docs/assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

## 2. Database (AlienDB)

**AlienDB (`lib/exp/db/`, 67 modules)** scales from a zero-runtime embedded library (**115.4 KiB** gzip lite `wasm32` with zero JS glue, or a **198.8 KiB** gzip arm64 lite C-ABI object) to multi-process `ALNR` TCP clusters with 2PC, quorum replication and HA Raft.
It executes **AlienQL (AQL)** natively over B+Tree, 4 KiB pager, columnar, HNSW, BM25, and `JSONB`/GIN storage (SQL is render-only for export).

- **Pay for what you use:** a **25-module** core / lite profile (enforced by an import-graph gate with 0 disallowed imports) plus **42** opt-in extensions such as `ai_memory`, `dw_live_bridge`, `jsonb_gin`, `aql_multi`, `acr_alnr_client` and the Wave 13 distributed AQL pushdown `acr_dist_aql_alnr`; every module builds under `--strict-types -O2`.
  - Lite builds shrink gzip footprint: `embed_lite_wasm` (**115.4 KiB** gzip) is **38.2%** smaller than the full `embed_wasm`, and the `aql` core ELF is **47.6%** smaller than `aql_multi`.
- **Head-to-head speed & throughput** ([full benchmarks](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)):
  - **Embedded lookups & scans:** **17.48 ms** for 500k PK lookups (**8.3x** faster than LMDB, **12.9x** SQLite3, **17.2x** RocksDB), **5.55 ms** for 50k secondary lookups (**5.7x** LMDB), and **1.03 ms** for 1M-row columnar agg (**7.7x** DuckDB, **31.1x** SQLite3).
  - **Bounded 16 MiB pager & WAL:** **2.5x** faster 10M-row load than RocksDB 9.7.3 (**4,132 ms** vs `10,323 ms`), **1.6x-7.8x** faster 1M batched gets (**428.3 ms** vs LMDB `699.1 ms` / RocksDB `3,346.1 ms`), and opt-in `wal_fast` beats LevelDB 1.23 like-for-like (**2.021 ms** vs `2.561 ms`, **1.27x** `SIGKILL`-safe; **556.2 ms** vs `615.8 ms`, **1.11x** `fdatasync`).
  - **JSONB, vector & full-text:** opt-in `jsonb_gin` runs **2.23x-2.34x** faster than SQLite 3.54.1 on nested/array `@>` (**734 ns** vs `1,636 ns`; **1,349 ns** vs `3,150 ns`) and **1.49x** faster on covering tuples (**341 ns** vs `508 ns`); HNSW hits **23,528 QPS** (**1.39x** `hnswlib`) and BM25 hits **312,379 QPS** (**55x** SQLite FTS5).
  - **Distributed `ALNR` RPC & mTLS:** **1.59x-1.71x** higher TPCB throughput than PostgreSQL 17.2 (**14,323 TPS** vs `8,992` PL/pgSQL / `8,358` SQL at 16 clients with `fsync`), up to **13,048 TPS** `fsync` 2PC with pipelined group commit, and **9,018 TPS** `fsync` over a keep-alive mTLS pool (**15,534 TPS** pipelined).
  - **Edge Wasm & AI:** `wasm32` AQL runs 50k PK lookups **48x** faster than `sql.js` on Node (**9.87 ms** vs `473.24 ms`) and **55x** on Bun; `ai_memory` hits **100%** Recall@10 at **3,294 QPS**; `dw_live_bridge` applies 1,000 OLTP mutations to AlienDW in **0.675 ms** (**239x** faster than a full rebuild).
- **Machine-checked safety & crash resilience:** **266 public proofs** (**10** extracted + **256** sealed Lean 4.36.0 theorems in [`AlienDbSafety.lean`](bench/verify/db/AlienDbSafety.lean), **0 `sorry`**) covering MVCC/SI, WAL, 2PC, Cahill SSI, PITR, shard splits, group commit, quorum, optimizer plans, branch merges, `wal_fast`, `jsonb_gin` and the lite import gate.
  - Stress-tested across **4,500** chaos-swarm trials (including live multi-process TCP clusters), **4,700+** fuzz seeds, **100** `ChaosDisk` crash seeds, and live `kill -9` Raft, 2PC and Jepsen tests.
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

- **Faster across OLTP, columnar, vector, full-text, JSONB, RPC & Wasm:** **1.6x-1.7x** PostgreSQL 17.2 TPCB, **2.5x-17x** RocksDB/SQLite3/LMDB embedded lookups & scans, **7.7x** DuckDB 1M agg, **2.2x-2.3x** SQLite3 JSONB `@>`, **55x** FTS5 BM25, and **48x-55x** `sql.js` in Wasm (verified checksums; [full tables](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)).
- **One honest tradeoff:** LMDB's whole-file mmap (without WAL) loads 10M rows faster (**2,666 ms** vs `4,132 ms` in AlienDB's fixed 16 MiB pool).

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

*Identical datasets, 3- or 5-run medians. Other honest tradeoffs: a single-row 1M `pager-put` load trails RocksDB (`991` vs `808 ms`), LMDB leads the 10M whole-file mmap load (`2,666` vs `4,132 ms` batched / `5,839 ms` unbatched), and per-row `wasm32` staging trails `sql.js` on Node (`13.51` vs `12.82 ms`) while leading on Bun (see the User Guide).*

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
- **Injection-proof & verified:** Closed `SafeHtml` tree (zero raw-HTML escape hatch, URL allowlists) backed by **347 public proofs** (**153** in [`AlienWebSafety.lean`](bench/verify/web/AlienWebSafety.lean) + **194** in [production safety proofs](bench/verify/web/AlienWebWave6Safety.lean)) covering escaping, smuggling, TLS 1.3, RPC, CDC, auth, and production batteries.
- **Full-stack with AlienDB & [AlienMVC](docs/ALIEN-MVC-GUIDE.md):** Direct in-process MVCC reader leases (**105k-114k req/s**, **30%** less RAM than Go), SSE/WebSocket live views, and `wasm32` browser RPC with dev hot reload.
  - Compile-time **AlienMVC** (`exp.mvc`, **40** modules, **143** public Lean proofs in [`AlienMvcSafety.lean`](bench/verify/mvc/AlienMvcSafety.lean)) cuts the matched board app to **211 LOC** (**2.4x-2.5x** smaller than Go/Raw; [`bench/web/mvc/`](bench/web/mvc/README.md)).
  - Full-stack MVC benchmarks hit **33.2k req/s** on SSR index (**6.91x** Go, **3.82x** Raw, **1.02x** Bun at **5.8x** lower RSS & **5.8x** lower p99), **152.1k req/s** on Bearer JSON (**1.18x** Bun, **2.37x** Go, **4.59x** Raw, **386 us** p99), **212.1k req/s** on validation SSR (**1.94x** Bun, **2.15x** Go, **0.91x** Raw), and **122.0k req/s** on MVCC writes (**466 us** p99, **3.84x** Bun, **2.49x** Raw, **0.84x** Go non-MVCC slice) with **0** reconnects across **5.2M** requests; verified via `make test-web` and `make test-mvc`.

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
- **Compact, deterministic & safe:** **<= 512 KiB** widget slab, integer fixed-point flexbox, zero JS bridge, checked `--strict-types --caps none` frontend, fuel-bounded `AMBC v1` bytecode (zero W^X JIT), plus C11 and [Direct ARM64 AOT](docs/EXP-TOUCH-WAVE3.md).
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

**Deep links:** [Architecture & Protocols](docs/EXP-TOUCH.md) · [Direct ARM64 AOT](docs/EXP-TOUCH-WAVE3.md) · [Examples & `touch_cli.aln`](examples/touch/README.md) · [AlienPic 10K-Photo App](examples/alienpic/README.md) · [Mobile Benchmarks](bench/touch/)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-banner-light.svg">
    <img src="docs/assets/alien-ml-banner-light.svg" alt="Alien-ML: Pure Autodiff, Direct PTX GPU and LLM Serving" width="440">
  </picture>
</p>

## 5. Machine Learning (Alien-ML)

**Alien-ML (`lib/exp/ml/`, 190 modules; `ext/ml/`)** unifies pure models, higher-order autodiff, direct PTX 7.x GPU kernels (zero LLVM/CUDA SDK), Metal/Vulkan compute, distributed training, and LLM serving with zero core bloat.

<!-- BENCH:ML_HEADLINE:START -->
**vs PyTorch 2.15.0 (CPU):** **1.70x–2.85x faster** across GEMM, fused blocks, KV decode & MiniGPT; **534x–18,418x faster** graph compile ([details](#5-machine-learning-alien-ml)).
<!-- BENCH:ML_HEADLINE:END -->

- **NVIDIA A100 single- & multi-GPU performance:**
  - **A100-80GB Llama-3 inference (1B/3B/8B):** Faster than PyTorch `gpt-fast` across 60 A100-80GB Llama-3 inference configs with **0** PyTorch wins (**1.03x-1.28x** on BF16 wins, **1.03x-1.45x** on FP32 wins, **1.11x-2.18x** W8A16, **1.19x-4.18x** W4A16, plus 7 ties within 3%; full parity verified).
  - **4xA100-40GB multi-GPU:** **1.05x-3.70x** faster on TP2/TP4 Llama-3 8B, matches 16-layer DP4 FSDP (**1.005x**), **1.15x-8.59x** faster on small BF16 AllReduce vs NCCL/`symm_mem` (large NCCL `>512 KB` tracks within **<4%**), and **1.07x-4.02x** faster on DLPack CPU offload.
  - **Pre-training ([`results_a100_train.json`](bench/ml/results_a100_train.json)):** `gpt-f32` is a parity-verified win (**1.007x** PyTorch 2.17, **1.057x** JAX 0.12.1); BF16 strict 5-step parity work is in progress (timing-only `1.07x-1.28x`).
- **CPU & quantized serving:** **1.07x-2.70x** faster than PyTorch oneDNN/`torch.compile` on 192-vCPU Genoa Llama-3 inference (`BF16`, `Q8_VNNI`, `Q4_G32` at **70.0 tok/s**, and `B=4` continuous batching up to **1.95x**), **1.70x-2.85x** faster core CPU GEMM/training/KV decode with **534x-18,418x** faster graph compilation, **1.08x-4.27x** faster than `llama.cpp` on GGUF decode/prefill (with `Q4_0` at ~half the RSS), and faster than FAISS on [CPU ANN](docs/ML-ANN.md).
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
It integrates natively with zero-C direct-on-disk `io_uring` Parquet pushdown, Arrow/Iceberg v2, live AlienDB HTAP delta-stripes, and zero-copy 8xA100 GPU VRAM feature-store handoff into Alien-ML DDP.

- **Faster than DuckDB, ClickHouse (`chdb`), Polars & DataFusion bit-exact across CPU, Parquet, Disk Spill & GPU:**
  - **CPU OLAP & TPC-H:** **2.0x-56x** faster Core OLAP (**0.16-0.24 ms** Q1 1M), up to **60x** faster ClickBench 1M than ClickHouse (**0.003-6.32 ms**), and faster full 22-query TPC-H SF1 Dynamic AQL than DuckDB 1.4.5 (**1,180 ms** vs `1,258 ms`).
  - **Direct-on-disk `io_uring` Parquet (pure zero-C Alien):** **3.6x-460x** faster footer metadata (**0.227 ms**), **1.6x-34.5x** faster 5%-pruned scans (**2.03 ms** vs `3.20 ms` best rival), **3.93 ms** Q6 (**1.24x-19.4x**), **24.4 ms** Q1 Snappy, and **0.87 ms** ZSTD pruned (**3.7x-141x**).
  - **Streaming disk spill:** **850 ms @ 108 MB RSS** on 8M-row/3M-group spill (**1.09x** faster & **2.4x** less RAM than DuckDB 1.4.5, which OOMs at `48-128 MB`).
  - **8xA100 GPU & VRAM->ML:** **600M-row SF100** multi-table Star-Join/CASE-Ratio + **1B-row** Q6 in **1.86 ms** (**537B rows/s**), **10B-row (480 GB, 1.5x cluster VRAM)** OOV in **1.98 s** (**5.06B rows/s**), **6.88 ms** single-GPU VRAM OLAP->ML (**11.7x** faster than PCIe bounce), and 8xA100 zero-copy VRAM feature-store -> **64M-row DDP ReLU MLP**.
- **Verified optimizer & lakehouse:** **112 `#print axioms`-audited (114 public / 118 total) zero-sorry Lean 4.36.0 theorems** (`0 sorry`; [`DwOptProofs.lean`](bench/verify/dw/DwOptProofs.lean)) across zone maps, 3VL, pushdown, bitset/direct joins, zero-DOM Thrift, Iceberg v2, HTAP delta-stripes, spill, and GPU striping, backed by **2,500** 4-oracle DuckDB fuzz trials and **24** test suites.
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

*CPU OLAP, direct-on-disk `io_uring` Parquet, disk-spill, Iceberg v2, 101.8 KiB AlienDW-Lite Wasm, GPU OLAP->ML DDP, and 10B-row 8xA100 suites are checked in ([full results](docs/ALIEN-DW-GUIDE.md#multi-wave-scale-out-alienql-coreclickbenchtpc-h-direct-on-parquet-io_uring-streaming-spill--8x-a100-gpu-benchmarks-waves-2-9)).*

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

**AlienOS (`lib/exp/os*.aln`, 9 modules)** is an early-stage, three-layer capability microkernel and SDK aiming to become the world's fastest, most secure operating system: freestanding **Layer-0** `Alien-S`, **Layer-1** hardware MMU/IOMMU domains, and **Layer-2** MIR-verified SIPs under `--strict-unpriv`.

- **Faster than C `-O3`, Linux & Go on hardware `/dev/kvm` and IPC:** Ring-0 syscalls run up to **8.4% faster** than bare-metal GCC `-O3` (**0.916x-0.998x** latency across functional syscalls), SMP + `virtio-net` leaves average **6.7% faster** than GCC `-O3` (**0.933x** geomean), CR3+PCID IPC is **10.1x** faster than Linux, 1,000 KVM domains launch **6.18x** faster than Linux processes (**23.7 ms** vs `146.1 ms`), dirty-page warm KVM resets in **203.5 us** (**1.96x** `posix_spawn`, **7.40x** `unshare`), and Compact ACR uses **1.83x-3.39x** less memory than Go (Go leads 4-worker full-batch sweeps, `0.512` vs `0.684 ms`).
- **Zero ambient authority & portable Wasm32 kernel:** Apps compile under `--caps none` with explicit typed capabilities (`DirCap`, `FileCap`, linear IPC frames) and run identically across the reference kernel, scoped POSIX adapter, and a **464 KB** zero-import Wasm32 browser kernel.
- **Formally verified & hardened:** **194 public (290 total)** Init-only Lean 4.36.0 microkernel proofs + **106** extracted declarations (**0 `sorry`**; [Formal Proofs](docs/ALIEN-OS-FORMAL.md)), **1,349** negative MIR exploit tests, and a **200k-step** differential fuzzer.

**Start here:** **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** · **[x86-64 KVM Boot](docs/ALIEN-OS-BOOT.md)** · **[SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md)** · **[Lean 4 Proofs](docs/ALIEN-OS-FORMAL.md)** · **[Design](docs/ALIEN-OS-DESIGN.md)**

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
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-1-light.svg"><img src="docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-3-light.svg"><img src="docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-1-light.svg"><img src="docs/assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-3-light.svg"><img src="docs/assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
</p>

See [all AlienOS benchmarks](docs/benchmarks.md#stack-charts-nvidia-a100-gpu-aliendb-alienweb--aliendw) and the [Ring-0 KVM method](bench/alien_os/kvm/README.md) for full cycle, nanosecond, and C/Linux/Go breakdowns.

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

**AlienBrowser (`lib/exp/browser/`)** is an early-stage, pure-Alien, capability-isolated web and **AML (Alien Markup Language)** browser platform aiming to become the world's fastest, most secure browser.
It runs across **AlienOS**, native CLI/desktop hosts, **AlienTouch** shared UI (`touch_bridge.aln`), and zero-server `wasm32-web` embedding, with **39** core browser modules compiling under `--caps none` (**38** under `--caps none --strict-types`, plus `os_browser.aln` over `exp.os_ref`) with zero `!dyn` closures and zero ambient authority.

- **Multi-Tab Browser Shell, Partitioned Storage & `AMLP1` Streaming Live Patches:**
  - **Composable Multi-Tab Shell (`browser_shell.aln`):** Pure multi-tab state machine uniting an 8-slot AlienOS pool free-list with monotonic per-slot generation counters (`DRAIN_SLOT` on close/crash/cross-origin navigation), hard-clipped chrome/omnibox anti-spoofing, A11y focus, Find-in-Page, toggleable Reader Mode, CSP3, and `DownloadLedger`.
  - **Origin-Partitioned Persistence (`storage.aln`):** Strict `(top-site, frame-origin)`-partitioned KV store (`CAP_STORAGE` + frame-site PSL quotas), URL-validated bookmarks & omnibox history, and `ALST1` CRC-32 snapshots persisted via chrome-only `exp.os_vfs` under `/browser/profiles/`.
  - **`AMLP1` Live Patches & Incremental Layout (`aml_patch.aln`, `layout.aln`):** Compact `30 B` CRC-32 binary live DOM/state diffs over WS/H3/SSE with strict capability non-escalation, post-apply whole-tree CSP3 enforcement, and O(1) pointer-eq incremental subtree relayout (`6 us` patch+relayout, `19 us` E2E w/ dirty tile).
- **AML-Native (`.amlb` v2), Unicode Text Engine & Bounded Legacy Web:**
  - **Dual document tiers & rich layout:** Renders S-expression `.aml`, fused single-pass `.amlb` v2 (`5.7 KB` raw, `74 us` parse+audit), and fail-closed WHATWG HTML5 + CSS Selectors Level 4 (`flex-wrap`, `sticky`, nested scroll, `@media`, mixed-content-safe GET/POST forms) with Unicode 16.0.0 UAX #14 line breaking, UAX #29 grapheme caret/word selection, and UAX #9 BiDi runs (`text_engine.aln`).
  - **Compiled Legacy JS & zero-overdraw paint:** Fuel-metered `JBC` JS compiler with verified `OP-LOOP-ADD1` loop fusion (`js_compile.aln`), bounded JS Array methods + `CAP_STORAGE`-mediated `localStorage` (`js_vm.aln`), zero-overdraw band compositor (`paint_band.aln`) + ink-bounds viewport-culled `DisplayList` + `TileGrid`, CSP3, live HTTP/2 + HTTP/3 QUIC + WS, and `lib/exp/web/aml.aln` dual-serve.
- **Formally Verified & Fuzz-Hardened:**
  - **Machine-checked proofs:** **167 public Lean 4.36.0 `0 sorry` theorems** (**12** extracted from `verify_sec.aln` + **155** in [`verify_sec_theorems.lean`](lib/exp/browser/verify_sec_theorems.lean)).
  - **Adversarial & E2E gates:** **247/247** security assertions, **2,000,000** fuzz trials, **20-page** offline corpus, loopback H2 + H3 QUIC + WS `AMLP1` + Multi-Tab Shell/VFS + AlienMVC + AlienTouch E2E suite (`14/14` gates), plus **15-export** Full and **1.04 MB (`410 KB` gz)** Slim `wasm32-web` profiles ([`examples/alien_browser/`](examples/alien_browser/README.md)).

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

**200-Card 720p Pipeline (3-round pinned median, 192-vCPU EPYC, AlienBrowser `-O2`):**

- **Full-Fidelity 720p Paint** *(rounded + 4-side borders + 3x5 glyphs)*: **168 us** (**5,952 FPS**)
  - **1.36x** faster than C11 `-O3` (`229 us`), **1.73x** Rust `-O3` (`290 us`), **8.17x** Bun JSC (`1,372 us`), and **10.0x** Node V8 (`1,684 us`).
- **Dirty-Tile Repaint** *(single 256x256 tile, like-for-like full fidelity)*: **13 us** (**76,923 FPS**)
  - **2.23x** faster than C11 `-O3` (`29 us`), **2.85x** Rust `-O3` (`37 us`), **8.15x** Bun (`106 us`), and **16.2x** Node (`211 us`).
- **Tab Isolation Recycle** *(20-domain AlienOS `DRAIN_SLOT`)*: **33 us** (**3.64x-15.9x** faster)
  - Beats Bun (`120 us`), C `fork` (`122 us`), Rust (`456 us`), and Node (`526 us`).
- **Sandboxed Reactive Update** *(`AMLV1` vs JS VMs / JBC)*: **155 ns**
  - **1.87x** faster than Node V8 (`290 ns`) and **2.01x** faster than Bun JSC (`311 ns`); fused Legacy JBC hits **446 ns** (**128x** over AST).
- **AML (`.amlb` v2 & `AMLP1`) vs Legacy Cold/Live Load**: **354 us** cold 720p (`.amlb` v2 `5.7 KB`, fused parse+audit **74 us**; **3.32x** faster cold load & **12.4x** faster parse than Legacy `1,177 us` / `916 us`), and **`30 B` `AMLP1` live patch -> `6 us` incremental relayout / `19 us` E2E**.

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
- **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md):** Early-stage capability-isolated AML & Legacy browser platform (`lib/exp/browser/`, 40 modules; [Design](docs/ALIEN-BROWSER-DESIGN.md)) with 168 us 720p paint (**1.36x** C11, **1.73x** Rust), 13 us dirty-tile, `30 B / 19 us` `AMLP1` live patches, multi-tab shell, partitioned storage, Unicode/BiDi text, 1.04 MB slim Wasm32, and 167 public Lean proofs.
- **[Alien-ML User Guide](docs/ML-GUIDE.md):** Pure `nn`/`autograd`, direct PTX 7.x & `deftile` GPU kernels, DDP/FSDP/TP training, quantized serving, and 352 proofs.
- **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md):** AlienQL columnar lakehouse (`lib/exp/dw/`, 47 modules), direct-on-disk `io_uring` Parquet (**0.227 ms** metadata), **101.8 KiB** `AlienDW-Lite` wasm32 (**344x** smaller than DuckDB-Wasm), 22 PTX kernels (600M SF100 & 10B OOV GPU OLAP + DDP MLP), 2,500 4-oracle fuzz trials, and 112 audited (114 public) Lean proofs.
- **[AlienOS App API & SDK](docs/ALIEN-OS-API.md):** Zero-ambient-authority capability OS SDK (`--caps none`), [x86-64 KVM boot](docs/ALIEN-OS-BOOT.md), [SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md), [194 Lean 4 proofs](docs/ALIEN-OS-FORMAL.md), and [three-layer design](docs/ALIEN-OS-DESIGN.md).

**Verification, Security & Internals**
- **[Verified Privacy Guide](docs/ALIEN-PRIVACY-GUIDE.md):** Progressive L0-L4 privacy policies, durable erasure, consent withdrawal, and free extracted Lean 4 certificates.
- **[Verification & Security](docs/verification-and-security.md):** Plain-English formal verification, caught bugs, `--verify-native`, Lean 4 extraction, capabilities, and sandboxes.
- **[Cryptography](docs/CRYPTOGRAPHY.md):** Zero-dependency crypto (`exp.crypto`, TLS 1.3, X.509, SCRAM-SHA-256), a [misuse-resistant layer](docs/CRYPTOGRAPHY.md#misuse-resistant-by-construction-expcrypto_safe) where AEAD nonce reuse and key-type confusion are compile errors (`exp.crypto_safe`, with RFC 8452 AES-256-GCM-SIV), constant-time matrix, and [external audit scope](docs/CRYPTO-AUDIT-SCOPE.md) (internally verified with Lean 4 proofs, OpenSSL differential checks and CT-taint analysis; not yet externally audited or FIPS 140-3 validated).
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
