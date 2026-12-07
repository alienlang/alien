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
Its simple core lets AI agents write succinct, fast-compiling code without sacrificing readability for human reviewers, who can read Alien code rendered in their favorite syntax via `alien-render`.

For updates follow [@yarivs](http://x.com/yarivs).

### Try It in Your Browser

Before you dive in, check out our browser-based demos (zero server, running client-side in WebAssembly):

- **[Full-Stack Dev Playground](https://yariv.github.io/alien/playground/)** ([source](examples/alienpic/playground/README.md)): Zero-server Wasm IDE with AlienOS, AlienTouch UI, AlienDB, AlienDW, Alien-ML training, and Mini-GPT.
- **[AlienPic Photo App](https://yariv.github.io/alien/alienpic/)** ([source](examples/alienpic/README.md)): 10,000-photo editorial app compiled to Wasm from the same pure bytecode as native iOS and Android.
- **[AlienBrowser Playground](https://yariv.github.io/alien/browser/)** ([source](examples/alien_browser/README.md#2-live-interactive-webassembly-browser-playground-web--browser_wasmaln)): Zero-import Wasm32 canvas browser (`2.47 MB`, 15 exports) with live hit-testing, 256x256 dirty-tile heatmap, Safe Reader Mode, multi-tab shell, and zero-cap PDF.
- **[AlienOS Web Microkernel](https://yariv.github.io/alien/os/)** ([source](examples/alien_os/README.md)): Zero-import Wasm32 capability microkernel (`538 KiB`) with live processes, capabilities, IPC, VFS, and interactive shell running 100% client-side.
- **[AlienTouch Direct-Wasm32 Showcase](https://yariv.github.io/alien/touch/)** ([source](examples/touch/README.md)): Standalone Direct-Wasm32-AOT interactive apps (`counter`, `pulse_feed`, `studio`) compiled directly to compact `.wasm` binaries in the browser.

### The 8 Pillars at a Glance

Explore the Alien Stack at a glance: click any mini-banner or deep link below to jump straight to that pillar's code sample, benchmarks, and docs.

<p>
  <a href="#1-language">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lang-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lang-mini-banner-light.svg">
      <img src="docs/assets/alien-lang-mini-banner-light.svg" alt="1. Alien Language: Pure Native Compiler" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** C/C++, Rust, Go, Erlang, Python, Node.js ([Details, code & benchmarks](#1-language) · [Intro](docs/language-intro.md) · [Guide](docs/language-guide.md))
- **Highlights:**
  - **10.5x-56.6x** faster compiles (**~41 ms** cold, **1.8x** Go); **1.3x-5.9x** faster native speed than C `-O2` & Rust `-O`.
  - **355-384 KB** static binaries (**15x** smaller than Go, **28x** smaller than Rust); **0** static hazards (vs **146** Rust, **968** C11).
  - Built-in provably correct post-quantum crypto (**1.3x-2.6x** OpenSSL, new & hardening); [six-language ACR benchmarks](bench/acr/conc_bench/README.md).

<p>
  <a href="#2-database-aliendb">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-mini-banner-light.svg">
      <img src="docs/assets/alien-db-mini-banner-light.svg" alt="2. AlienDB: Embedded and Distributed DB" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** SQLite, LMDB, RocksDB, Valkey, `hnswlib`, FTS5 ([Details, code & benchmarks](#2-database-aliendb) · [Guide](docs/ALIEN-DB-GUIDE.md))
- **Highlights:**
  - AlienQL-only embedded & distributed engine; **1.6x-1.7x** PostgreSQL 17.2 TPCB throughput (**14,323 TPS** with `fsync`).
  - **2.5x-17x** faster embedded lookups & scans than RocksDB/SQLite3/LMDB (**7.7x** DuckDB on 1M agg, **48x-66x** `sql.js` in Wasm).
  - **89.8 KiB** gzip lite Wasm and **316** public proofs (**306** Lean 4.36.0).

<p>
  <a href="#3-web-alienweb">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-mini-banner-light.svg">
      <img src="docs/assets/alien-web-mini-banner-light.svg" alt="3. Alien Web: Green-Actor Web and MVC" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** Go `net/http`, Node.js, Nginx, gRPC ([Details, code & benchmarks](#3-web-alienweb) · [Web Guide](docs/ALIEN-WEB-GUIDE.md) · [MVC Guide](docs/ALIEN-MVC-GUIDE.md))
- **Highlights:**
  - **474.6k req/s** JSON API (**2.21x** Go, **3.66x** Node) and **574.8k RPC/s** (**4.1%** faster than C, **1.17x** Go).
  - **110.4k pages/s** SSR (**1.23x** C, **18.0x** Go); AlienMVC app in **211 LOC** (**2.4x-2.5x** smaller than Go/Raw).

<p>
  <a href="#4-mobile-alientouch">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-touch-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-touch-mini-banner-light.svg">
      <img src="docs/assets/alien-touch-mini-banner-light.svg" alt="4. Alien Touch: 120 Hz Native Mobile and Web UI" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** SwiftUI, Android SDK/Compose, React Native ([Details, code & live GIF](#4-mobile-alientouch) · [Guide](docs/TOUCH.md) · [Examples](examples/touch/README.md))
- **Highlights:**
  - **0.11 ms** iOS / **0.25 ms** Android frames (**78x** / **34x** under the **8.33 ms** 120 Hz budget).
  - **232.5x** faster iOS edit-to-patch (`64.4x` incl. poll) & **1,009x** faster Android live edits over `adb` (**4,792x** edit-to-patch) with preserved state.

<p>
  <a href="#5-machine-learning-alien-ml">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-mini-banner-light.svg">
      <img src="docs/assets/alien-ml-mini-banner-light.svg" alt="5. Alien-ML: Verified CPU and GPU ML Stack" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** PyTorch, Triton, CUDA C++, NCCL glue ([Details, code & benchmarks](#5-machine-learning-alien-ml) · [Guide](docs/ML-GUIDE.md))
- **Highlights:**
  - Up to **4.18x** faster than PyTorch `gpt-fast` on A100-80GB Llama-3 inference (**0** PyTorch wins); **1.05x-3.70x** on 4xA100 TP2/TP4.
  - **1.75x-2.58x** faster CPU GEMM/training/KV decode, **589x-14,495x** faster graph compile, and **352** Lean proofs.

<p>
  <a href="#6-data-warehouse-aliendw">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-dw-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-dw-mini-banner-light.svg">
      <img src="docs/assets/alien-dw-mini-banner-light.svg" alt="6. AlienDW: Columnar Lakehouse and GPU OLAP" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** DuckDB, ClickHouse, Polars, DataFusion ([Details, code & benchmarks](#6-data-warehouse-aliendw) · [Guide](docs/ALIEN-DW-GUIDE.md))
- **Highlights:**
  - AlienQL-only lakehouse: **2.0x-56x** faster Core OLAP and **3.6x-460x** faster Parquet metadata (**0.227 ms**).
  - Faster 22-query TPC-H SF1 than DuckDB (**1,180 ms** vs `1,258 ms`); **85.9 KiB** `AlienDW-Lite` Wasm (**>400x** smaller than DuckDB-Wasm).
  - **10B-row (480 GB)** 8xA100 OOV in **1.98 s** (**5.06B rows/s**); **132** audited (**134** public) Lean proofs.

<p>
  <a href="#7-operating-system-alienos">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-mini-banner-light.svg">
      <img src="docs/assets/alien-os-mini-banner-light.svg" alt="7. AlienOS: Capability Microkernel" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** C microkernels, Go/Node IPC glue, POSIX ambient authority ([Details, code & benchmarks](#7-operating-system-alienos) · [API](docs/ALIEN-OS-API.md) · [Boot](docs/ALIEN-OS-BOOT.md) · [Formal](docs/ALIEN-OS-FORMAL.md))
- **Highlights:**
  - Early-stage capability microkernel: up to **8.4%** faster `/dev/kvm` Ring-0 syscalls than GCC `-O3` (**0.916x-0.998x**); CR3+PCID IPC **10.1x** Linux.
  - **1,000** KVM domains ready in **23.7 ms** (**6.18x** Linux `146.1 ms`); **203.5 us** warm KVM reset (**1.96x** `posix_spawn`, **7.40x** `unshare`).
  - **204** public Lean 4 proofs.

<p>
  <a href="#8-browser-alienbrowser">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-browser-mini-banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-browser-mini-banner-light.svg">
      <img src="docs/assets/alien-browser-mini-banner-light.svg" alt="8. Alien Browser: Capability-Isolated Browser" width="320">
    </picture>
  </a>
</p>

- **Alternative to:** Chromium/Blink, WebKit, ambient-authority JS runtimes ([Details, code & benchmarks](#8-browser-alienbrowser) · [Guide](docs/ALIEN-BROWSER-GUIDE.md) · [Benchmarks](bench/browser/README.md) · [Demos](examples/alien_browser/README.md))
- **Highlights:**
  - Early-stage capability-isolated AML + Legacy Web engine; **168 us** 720p paint (**5,952 FPS**, **1.36x** C11 `-O3`, **1.73x** Rust `-O3`, **10.0x** V8).
  - **13 us** dirty-tile (**2.23x-16.2x** faster), **354 us** cold first frame (**3.32x** faster than HTML5+CSS4), **167** public Lean 4 proofs.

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
- **Fast Compilation & Native Speed**: Compiles **10.5x–56.6x faster** than C `-O2` / Rust `-O` (**~41 ms** cold); beats C `-O2`, Rust `-O` (**1.9x–5.9x**), Go, Node, Erlang, and Python on [Mini-Alien runtime](#1-language).
<!-- BENCH:HIGHLIGHTS_SPEED:END -->
<!-- BENCH:HIGHLIGHTS_TOKENS:START -->
- **Zero Syntax Overhead & Lowest Token Cost**: Pure S-expression ASTs use **1.5x–1.9x fewer LLM tokens** (**12.0k** vs 18.3k–22.5k) and **2.0x–2.5x fewer LOC** than Go, Rust, and C with **~41 ms** cold compiles.
<!-- BENCH:HIGHLIGHTS_TOKENS:END -->
<!-- BENCH:HIGHLIGHTS_CONC:START -->
- **Lock-Free Parallelism & Green Actors (`--acr`)**: **71.5 ns/hop** ping-pong, **658.3k req/s** HTTP/1.1, and **0.89 KB/actor** at 50k actors (beats Go **1.3x–3.2x**, Erlang **2.8x–8.4x**, and Node **1.3x–5.4x**; [ACR](docs/ACR.md) · [Benchmarks](bench/acr/conc_bench/README.md)).
<!-- BENCH:HIGHLIGHTS_CONC:END -->
- **Compact Standalone Native Binaries:**
  - Emits **355-384 KB** static zero-libc ELF64 executables with no VM or runtime dependencies ([binary footprint](docs/benchmarks.md#72-code--compiled-binary-footprint)).
  - **15x** smaller than Go (`5.65 MB`) and **28x** smaller than Rust (`10.78 MB`), second only to dynamic C (`66 KB`).
- **Machine-Checked Safety & Self-Hosting:**
  - **0** static hazards (vs **146** Rust, **968** C11) via `--verify-native` and automatic proofs ([bugs caught](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)).
  - **187-module** compiler (**167** core + **20** ACR) targeting **[10 platforms](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** at a [Stage-2 == Stage-3 fixed point](docs/language-intro.md#quickstart).
- **Built-in Cryptography (new & still hardening):**
  - Zero-dependency post-quantum stack (ML-KEM-768, ML-DSA-65, TLS 1.3) with **1,000+** Lean 4 `0 sorry` proofs ([Cryptography](docs/CRYPTOGRAPHY.md)).
  - Constant-time checked; *not yet externally audited or FIPS 140-3 validated ([Audit Scope](docs/CRYPTO-AUDIT-SCOPE.md)).*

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

<!-- BENCH:STEADY_SUMMARY:START -->
- **Compiled rivals (2.60M-node corpus):** Alien `-O2` beats `rustc -O` by **1.9x–5.9x** (**25.6 ms** vs 149.6 ms on `parallel-batch`), `gcc -O2` by **1.3x–2.7x**, and Go by **1.2x–3.4x**.
- **Managed & dynamic rivals:** Beats Node.js by **2.2x–9.4x**, Erlang/BEAM by **6.5x–16.6x**, and Python by **19.5x–45.6x** across steady-state workloads.
- **Cold compile speed:** Compiles **10.5x–56.6x faster** than C `-O2` / Rust `-O`, **1.8x faster** than Go (`-O1`), and **11.9x–21.3x faster** than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->
- **Concurrency (`--acr`):** **71.5 ns/hop** ping-pong, **658.3k req/s** HTTP/1.1 (**#1** over C/Rust/Go/Erlang/Node), **0.89 KB/actor** (**1.3x-3.2x** Go, **2.8x-8.4x** Erlang; [ACR](bench/acr/conc_bench/README.md)).
- **Built-in Crypto (1-core):** **1.3x-2.6x** faster than OpenSSL 3.5.9 and up to **4.4x** Go on ML-KEM/ML-DSA; **1,449 MB/s** SHA-256 ([crypto](bench/crypto/README.md)).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-compile-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-compile-light.svg"><img src="docs/assets/bench/lang-compile-light.svg" alt="Compile Time (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-parse-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-parse-light.svg"><img src="docs/assets/bench/lang-parse-light.svg" alt="Runtime: parse-audit (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/conc-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/conc-1-light.svg"><img src="docs/assets/bench/conc-1-light.svg" alt="Concurrency: Actor Ping-Pong (ns/hop)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/crypto-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/crypto-1-light.svg"><img src="docs/assets/bench/crypto-1-light.svg" alt="Crypto: Post-Quantum ML-KEM-768 and ML-DSA-65 vs OpenSSL and Go (ops/s)" width="390"></picture>
</p>

<details>
<summary>Full 7-language headline breakdown</summary>

<!-- BENCH:HEADLINE_TABLE:START -->
- **Cold Compile:** **Alien -O1 / -O2 41.1 / 73.2 ms**
  - C -O0 / -O2: 158.9 / 770.7 ms · Rust -O0 / -O: 540.8 / 2,328.7 ms · Go (go1.27.3): 74.3 ms · Erlang (BEAM OTP 26): 873.8 ms
- **Runtime: parse-audit (2.60M nodes):** **Alien -O1 / -O2 224.8 / 143.6 ms**
  - C: 423.0 / 179.7 ms · Rust: 1,345.0 / 348.6 ms · Go: 173.5 ms · Node.js (v24): 315.0 ms · Erlang: 938.3 ms · Python (CPython 3.12): 2,805.3 ms
- **Runtime: eval-symbolic (50k TCO + HAMT):** **Alien -O1 / -O2 10.4 / 9.8 ms**
  - C: 22.3 / 12.9 ms · Rust: 73.1 / 19.0 ms · Go: 21.3 ms · Node.js: 89.3 ms · Erlang: 162.4 ms · Python: 376.0 ms
- **Runtime: parallel-batch (72 files, 6.13M nodes):** **Alien -O1 / -O2 29.0 / 25.6 ms**
  - C: 205.8 / 69.6 ms · Rust: 506.1 / 149.6 ms · Go: 86.8 ms · Node.js: 239.8 ms · Erlang: 406.6 ms · Python: 1,164.8 ms
- **Runtime: live-codegen (20 fns x 50k)<sup>1</sup>:** **Alien 25.0 ms** *(1-shot 34.6 ms)*
  - C: 686.7 / 682.4 ms · Rust: 3,075.5 / 3,068.3 ms · Go: 6,631.0 ms · Node.js: 47.0 ms · Erlang: 287.9 ms · Python: 136.9 ms
- **Lean 4 Verify (7 thms / hyps / hazards):** **Alien 103 LOC / 1 / 0**
  - C: 514 LOC / 53 / 968 · Rust: manual / 146 · Go: no verifier / 342 · Node.js: no verifier / 526 · Erlang: no verifier / 2 · Python: no verifier / 106
- **Code Tokens / LOC / Binary:** **Alien 12.0k tok / 1,177 LOC / 355–384 KB static ELF64** *(compact native vs Go/Rust; 2nd only to C+libc)*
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

**AlienDB (`lib/db/`, 70 modules, 45,710 LOC)** scales from a zero-runtime embedded library (**89.8 KiB** gzip lite `wasm32` with zero JS glue, under a 100 KiB cap, or a **191.0 KiB** gzip arm64 lite C-ABI object) to multi-process `ALNR` TCP/mTLS clusters with 2PC, quorum replication, rolling membership and HA Raft.
It executes **AlienQL (AQL)** natively over B+Tree, 4 KiB pager, columnar, HNSW, BM25, and `JSONB`/GIN storage (SQL is render-only for export).

- **Machine-checked safety & crash resilience:**
  - **316 public proofs** (**10** extracted + **306** sealed Lean 4.36.0 theorems, **0 `sorry`**; [`AlienDbSafety.lean`](bench/verify/db/AlienDbSafety.lean)).
  - Covers MVCC/SI, WAL, 2PC, Cahill SSI, PITR, shard splits, group commit, quorum, optimizer plans, branch merges, the pager write buffer, the Wasm WAL, rolling membership, distributed AQL merges, and live HTAP deltas.
  - Stress-tested across **9,100** trials in four chaos swarms (the latest: **3,000** passing trials, zero lingering processes), **4,700+** fuzz seeds, and live `kill -9` Raft/2PC/Jepsen runs.
- **Engine capabilities:**
  - Cost-based `aql_opt` optimizer (**515.6x** over a bad join order) and live Zero-ETL HTAP into AlienDW (**53.4x** faster than a full rebuild for 100 mutations).
  - **7.36 ns** O(1) copy-on-write `branch` forks (at **100k** rows) with time travel and 3-way merge.
  - HNSW/SQ8 vector search, BM25 full-text, `JSONB`/GIN, and live push streams (**1.53x-2.40x** PostgreSQL `LISTEN/NOTIFY`).
- **Built for anything from mobile apps to web-scale services:**
  - **Mobile & browser core:** **25-module** lite profile (**89.8 KiB** gzip `wasm32`; **191.0 KiB** gzip arm64 C-ABI).
  - **Opt-in extensions:** **45** modular extensions (`embed_wasm_wal`, `wasm_release`, `dw_htap_delta`, `dw_dist_htap`, `backup_enc`, `acr_dist_aql_alnr`, `ai_memory`, `jsonb_gin`, `aql_multi`).
  - **Web-scale clusters:** Sharded multi-process `ALNR` TCP/mTLS clusters with 2PC, Raft, online split/merge, snapshot-stream rejoin, and distributed AQL pushdown (**10.2x-15.2x** on 8 shards).

**Start here:** **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md)**

**Alien** (pure `--caps none` typed schema, SIMD query, and verified transaction):

```lisp
(import db.dsl :as dsl)
(import db.sql_render :as sr)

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

**Rendered PostgreSQL SQL** (live output of `sr/db-render-ddl` + `sr/db-render-query` with `DialectPostgres`, plus equivalent checked `transfer_balance` function):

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

-- AlienDB: transfer-balance (equivalent checked PostgreSQL function)
CREATE FUNCTION transfer_balance(src BIGINT, dst BIGINT, amt BIGINT)
RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE
  result BIGINT;
BEGIN
  IF src IS NULL OR NOT (src BETWEEN 0 AND 500000000000000000) THEN
    RAISE EXCEPTION 'precondition failed: src';
  END IF;
  IF dst IS NULL OR NOT (dst BETWEEN 0 AND 500000000000000000) THEN
    RAISE EXCEPTION 'precondition failed: dst';
  END IF;
  IF amt IS NULL OR NOT (amt BETWEEN 0 AND src) THEN
    RAISE EXCEPTION 'precondition failed: amt';
  END IF;
  result := (src - amt) + (dst + amt);
  IF NOT (result = src + dst) THEN
    RAISE EXCEPTION 'postcondition failed: conservation';
  END IF;
  RETURN result;
END;
$$;
```

- **Embedded OLTP, pager & WAL:**
  - **8.3x-17.2x** faster 500k PK lookups (**17.48 ms**) and **7.7x** faster 1M columnar agg than DuckDB (**1.03 ms**).
  - **3.5x** faster 10M WAL-logged load than RocksDB (**3,119** vs `10,908 ms`) and **1.26x** faster 1M single-row puts (**721.8** vs `906.5 ms`).
  - Opt-in no-WAL bulk ingest edges LMDB on 10M loads (**2,616** vs `2,709 ms` pooled; LMDB leads the full run `2,780` vs `2,798 ms`).
  - **1.11x-1.27x** faster durable WAL commits than LevelDB.
- **Search, JSONB, RPC & Wasm ([full tables](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)):**
  - **2.23x-2.34x** faster JSONB `@>` than SQLite (**734 ns**), **55x** faster BM25 than FTS5, and **1.39x** faster vector search than `hnswlib`.
  - **1.59x-1.71x** PostgreSQL 17.2 TPCB (**14,323 TPS** with `fsync`) and **48x-66x** faster Wasm PK lookups than `sql.js` (faster across all 5 workloads on Node and Bun).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-1-light.svg"><img src="docs/assets/bench/db-1-light.svg" alt="AlienDB: 500k PK Lookup (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-2-light.svg"><img src="docs/assets/bench/db-2-light.svg" alt="AlienDB: 50k Secondary Index (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-3-light.svg"><img src="docs/assets/bench/db-3-light.svg" alt="AlienDB: 1M Columnar Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/db-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/db-4-light.svg"><img src="docs/assets/bench/db-4-light.svg" alt="AlienDB: 50k Bulk Load (ms)" width="390"></picture>
</p>

<details>
<summary>Full 12-workload AlienQL vs open-source engines breakdown</summary>

- **Core Embedded & Columnar (W1-W3)**
  - **W1 (500k PK lookups):** AlienDB **17.48 ms** vs LMDB `145.14 ms`, SQLite3 `225.45 ms`, LevelDB `258.52 ms`, Valkey `283.45 ms`, RocksDB `300.74 ms`
  - **W2 (50k secondary lookups):** AlienDB **5.55 ms** vs LMDB `31.86 ms`, SQLite3 `43.18 ms`, LevelDB `55.59 ms`, RocksDB `70.88 ms`
  - **W3 (1M-row filtered aggregation):** AlienDB **1.03 ms** vs LMDB `5.53 ms`, DuckDB `7.96 ms`, SQLite3 `32.07 ms`, RocksDB `54.78 ms`
- **Bounded 16 MiB Pager (1M & 10M Rows)**
  - **Pager 1M rows / 16 MiB (single-row load):** AlienDB **721.8 ms** (write buffer) vs RocksDB `906.5 ms`, LMDB `1,823.5 ms`, SQLite3 `2,173.5 ms`
  - **Pager 1M rows / 16 MiB (1M gets):** AlienDB **441.5 ms** (batch path) vs LMDB `825.5 ms`, SQLite3 `1,679.3 ms`, RocksDB `3,977.1 ms`
  - **Pager 1M (200k random updates):** AlienDB **131.0 ms** vs RocksDB `193.1 ms`, LMDB `579.0 ms`, SQLite3 `1,295.6 ms`
  - **Pager 10M rows / 16 MiB (load):** AlienDB **3,119 ms** WAL-logged pool vs RocksDB `10,908 ms`; opt-in no-WAL **2,616 ms** vs LMDB `2,709 ms` (24 pooled rounds)
- **Vector, Full-Text & JSONB**
  - **HNSW (10k x 128-d top-10):** AlienDB **23,528 QPS** vs `hnswlib` `16,866 QPS`
  - **BM25 (1-term top-10, 20k docs):** AlienDB **312,379 QPS** vs SQLite3 FTS5 `5,682 QPS`
  - **JSONB GIN `@>` (10k docs):** AlienDB **734 ns** general GIN vs SQLite3 `1,636 ns` (`json_tree`), **341 ns** composite vs `508 ns`
  - **JSONB path-expression equality (10k docs):** AlienDB **317 ns** vs SQLite3 3.54.1 `705 ns`
- **Distributed RPC & Edge `wasm32`**
  - **`ALNR` RPC TPCB (16 clients, `fdatasync`):** AlienDB **14,323 TPS** vs PostgreSQL 17.2 `8,992` (PL/pgSQL) / `8,358` (SQL)
  - **`wasm32` 50k PK lookups (Node 24, 16 MiB nursery):** AlienDB **10.00 ms** vs `sql.js` `481.48 ms`

*Identical datasets, 3- to 7-run medians. Other honest tradeoffs: LMDB leads the opt-in no-WAL 10M load in the full 7-arm run (`2,780` vs `2,798 ms`), the inline mmap modes use `620-622 MiB` VmHWM vs `170 MiB` for the pool, and with the default Wasm nursery the Node packed build trails `sql.js` (`20.4` vs `12.2 ms`) (see the User Guide).*

</details>

**Deep links:** [60-Second Quickstart](docs/ALIEN-DB-GUIDE.md#1-60-second-quickstart) · [Schema & Query DSL](docs/ALIEN-DB-GUIDE.md#3-schema--query-dsl-dbdsl) ·
[MVCC & Durability](docs/ALIEN-DB-GUIDE.md#5-durability-tiers-wal-checkpoints--crash-recovery-dbstorage-dbwal) ·
[Distributed Raft](docs/ALIEN-DB-GUIDE.md#7-distributed-acr-shards-cdc-3-process-tcp-raft--crdts-dbacr_shard-dbacr_raft_tcp) ·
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

**AlienWeb (`lib/web/`)** is a zero-C, green-actor web stack combining HTTP/1.1, native TLS 1.3 + HTTP/2/3, typed binary RPC (`ALNR` v1 + `wasm32`), live CDC views, and XSS-immune `SafeHtml`.

- **Injection-proof & verified:**
  - Closed `SafeHtml` tree (zero raw-HTML escape hatch, URL allowlists) covering escaping, smuggling, TLS 1.3, RPC, CDC, and auth.
  - **582 public proofs** (**153** in [`AlienWebSafety.lean`](bench/verify/web/AlienWebSafety.lean) + **194** in [transport/webhook/mailer proofs](bench/verify/web/AlienWebWave6Safety.lean) + **235** in [compression/cache/rate-limit/OpenAPI proofs](bench/verify/web/AlienWebWave7Safety.lean)).
- **Full-stack with AlienDB & [AlienMVC](docs/ALIEN-MVC-GUIDE.md):**
  - Direct in-process MVCC reader leases, native TLS 1.3 + HTTP/2/3, SSE/WebSocket live views, and `wasm32` browser RPC.
  - **45** compile-time AlienMVC modules (`mvc`) with **143** public Lean proofs ([`AlienMvcSafety.lean`](bench/verify/mvc/AlienMvcSafety.lean)).
  - Cuts the matched full-stack board app to **211 LOC** (**2.4x-2.5x** smaller than Go/Raw; verified via `make test-web` and `make test-mvc`).

**Start here:** **[Alien App Builder Guide](docs/ALIEN-APP-BUILDER-GUIDE.md)** · **[Verified Privacy Guide](docs/ALIEN-PRIVACY-GUIDE.md)** · **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md)** · **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md)** · **[4-Platform AlienPic MVC Sample](examples/alienpic/mvc/README.md)**

**Alien** (checked with `--strict-types --caps none`):

```lisp
(import result :as res)
(import web.types :as web)
(import web.router :as route)
(import web.html :as html)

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
import web.types as web
import web.router as route
import web.html as html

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

- **HTTP, RPC, SSR & CDC ([benchmarks](bench/web/README.md)):**
  - **474.6k req/s** JSON API (**2.21x** Go, **3.66x** Node) and **574.8k RPC/s** (**4.1%** faster than C, **1.17x** Go).
  - **110.4k pages/s** escaped SSR (**1.23x** C, **18.0x** Go) and **773.5k patches/s** CDC (**44%** lower p99 than Go).
  - Direct MVCC reader leases (**105k-114k req/s**, **30%** less RAM than Go) and TLS 1.3 + H2 (**1.28x** Go at **2.64x** less RAM).
- **Full-stack AlienMVC ([MVC benchmarks](bench/web/mvc/README.md)):**
  - **SSR index:** **33.2k req/s** (**6.91x** Go; **5.8x** lower RSS & p99 than Bun at `26.7 MB` / `1.61 ms`).
  - **Bearer JSON:** **152.1k req/s** (**1.18x** Bun, **2.37x** Go; `386 us` p99).
  - **Validation SSR (`422`):** **212.1k req/s** (**2.15x** Go, **1.94x** Bun; `357 us` p99).
  - **MVCC writes:** **122.0k req/s** (`466 us` p99, **1.93x** lower p99 than Go).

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

**AlienTouch (`lib/touch/`, `ext/touch/`)** is a cross-platform native UI engine compiling one pure, statically checked Alien app to native iOS UIKit, Android Views, and Web/PWA with sub-millisecond frames and instant stateful hot reload.

- **One codebase across 3 platforms:**
  - Targets native iOS UIKit (`arm64-apple-ios17.0`), Android Views (`aarch64-linux-android29`), and Web/PWA (`wasm32`).
  - Drives every platform through one contiguous binary patch buffer (`AMBP v1`) per frame.
- **Compact, deterministic & safe:**
  - **<= 512 KiB** widget slab, integer fixed-point flexbox, zero JS bridge, and checked `--strict-types --caps none` frontend.
  - Fuel-bounded `AMBC v1` bytecode for instant stateful hot reload (zero W^X JIT), plus C11 and [Direct ARM64 AOT](docs/TOUCH-WAVE3.md).

**Start here:** **[AlienTouch Guide & Architecture](docs/TOUCH.md)** · **[Examples & CLI](examples/touch/README.md)**

**Alien** ([`examples/touch/counter.aln`](examples/touch/counter.aln), verbatim):

```lisp
;;; Run through touch's checked frontend, not the general Alien CLI.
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

/// Run through touch's checked frontend, not the general Alien CLI.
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

// Run through touch's checked frontend, not the general Alien CLI.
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

- **iOS 26.2 (`AlienPic`, iPhone 17 Pro):**
  - **0.11 ms** gesture p50 (`106.8 us`, **78x** under the **8.33 ms** 120 Hz budget; `0.73 ms` max) and **0.28 ms** 10K-photo scroll.
  - **13.42 ms** edit-to-patch (`48.42 ms` poll-inclusive; **232.5x** / **64.4x** faster than warm `swiftc` at `3.12 s`; preserves zoom & likes).
- **Android 15 (`AlienPic`, SDK 35):**
  - **0.25 ms** gesture p50 (`245.5 us`, **34x** under the **8.33 ms** 120 Hz budget; `1.09 ms` max) and **0.54 ms** 10K-photo scroll.
  - **2.19 ms** edit-to-patch (**10.4 ms** over `adb`, **1,009x faster** than Android SDK at `10.50 s`; preserves zoom & likes).

![AlienPic vs Native iOS & Android: Combined 1:1 Real-Time Capture](docs/assets/touch-iteration-combined.gif)

**Deep links:** [Architecture & Protocols](docs/TOUCH.md) · [Direct ARM64 AOT](docs/TOUCH-WAVE3.md) · [Examples & `touch_cli.aln`](examples/touch/README.md) · [AlienPic 10K-Photo App](examples/alienpic/README.md) · [Mobile Benchmarks](bench/touch/)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-banner-light.svg">
    <img src="docs/assets/alien-ml-banner-light.svg" alt="Alien-ML: Pure Autodiff, Direct PTX GPU and LLM Serving" width="440">
  </picture>
</p>

## 5. Machine Learning (Alien-ML)

**Alien-ML (`lib/ml/`, 196 modules; `ext/ml/`)** unifies pure models, higher-order autodiff, direct PTX 7.x GPU kernels (zero LLVM/CUDA SDK), Metal/Vulkan compute, distributed training, and LLM serving with zero core bloat.

- **Pure models to PTX, Metal & Vulkan:**
  - `nn`, higher-order `autograd`, GPT-2/Llama-3/Qwen, LoRA/QLoRA, `.safetensors`, DDP/FSDP/TP4, and Metal/Vulkan compute.
  - Direct PTX 7.x `deftile` GPU kernels (**83** PTX modules / **445** zero-spill kernels on `sm_80`/`sm_90`) with zero LLVM or CUDA SDK.
- **Machine-checked GPU safety:**
  - **352 proofs** (**209** extracted + **143** hand-modeled, **0 `sorry`**; [Verification](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates)).
  - Static SIMT barrier/bank-conflict checks and `:donate` linear buffer ownership.

**Start here:** **[Alien-ML User Guide](docs/ML-GUIDE.md)**

**Alien** (pure `--caps none` model block & reverse-mode AD from [`examples/ml/guide/guide_02_autograd.aln`](examples/ml/guide/guide_02_autograd.aln)):

```lisp
(import ml.ops :as F)
(import ml.nn :as nn)
(import ml.autograd :as ag)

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

import ml.ops as f

import ml.nn as nn

import ml.autograd as ag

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

<!-- BENCH:ML_HEADLINE:START -->
**vs PyTorch 2.15.0 (CPU):** **1.75x–2.58x faster** across GEMM, fused blocks, KV decode & MiniGPT; **589x–14,495x faster** graph compile ([details](#5-machine-learning-alien-ml)).
<!-- BENCH:ML_HEADLINE:END -->

<!-- BENCH:ML_BENCH_SUMMARY:START -->
- **Graph compile (AMD EPYC-Genoa Processor, 8 threads, 0 leaked handles):** Compiles graph plans **589x–14,495x faster** than PyTorch `2.15.0+cpu` (**0.028–0.117 ms** vs 62.1–1,697 ms).
- **GEMM & fused blocks:** Runs `256x256` GEMM **2.58x faster** (**1,053 GF/s** vs 407 GF/s) and fused RMSNorm+GELU **2.42x faster** (**0.014 ms** vs 0.033 ms).
- **Training & KV decode:** Runs MiniGPT training step **2.57x faster** (**1.72 ms** vs 4.42 ms) and GPT-2 KV decode **2.36x faster** (**0.103 ms/tok** vs 0.242 ms/tok).
<!-- BENCH:ML_BENCH_SUMMARY:END -->
- **NVIDIA A100 single- & multi-GPU:**
  - **A100-80GB Llama-3 (1B/3B/8B):** Faster than PyTorch `gpt-fast` across 60 configs (**0** PyTorch wins, 7 ties within 3%; full parity).
  - **Precision speedups:** **1.03x-1.28x** BF16, **1.03x-1.45x** FP32, **1.11x-2.18x** W8A16, and **1.19x-4.18x** W4A16.
  - **4xA100-40GB multi-GPU:** **1.05x-3.70x** TP2/TP4 Llama-3 8B, matches 16-layer DP4 FSDP (**1.005x**), and **1.07x-4.02x** DLPack offload.
  - **Collective AllReduce:** **1.15x-8.59x** faster on small BF16 AllReduce vs NCCL/`symm_mem` (large NCCL `>512 KB` within **<4%**).
  - **Pre-training:** Parity-verified `gpt-f32` win (**1.007x** PyTorch 2.17, **1.057x** JAX 0.12.1; BF16 parity in progress, [results](bench/ml/results_a100_train.json)).
- **CPU & quantized serving (192-vCPU Genoa):**
  - **1.07x-2.70x** faster than PyTorch oneDNN/`torch.compile` on Llama-3 (`BF16`, `Q8_VNNI`, `Q4_G32` at **70.0 tok/s**; `B=4` up to **1.95x**).
  - **1.08x-4.27x** faster than `llama.cpp` on GGUF decode/prefill (`Q4_0` at ~half the RSS) and faster than FAISS on [CPU ANN](docs/ML-ANN.md).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-1-light.svg"><img src="docs/assets/bench/ml-1-light.svg" alt="Alien-ML vs PyTorch CPU: Core Ops and Training (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-inf-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-inf-1-light.svg"><img src="docs/assets/bench/ml-inf-1-light.svg" alt="Alien-ML: Quantized Decode by Mode (tok/s)" width="390"></picture>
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

**AlienDW (`lib/dw/`, 48 modules)** is an **AlienQL (`AQL`)-only** columnar lakehouse (`ALNDW1`/`ALNDWC1`) with staged & vectorized queries, disk-spilling external operators, and **22 statically-verified Alien PTX/CUDA GPU OLAP & ML kernels**.
It integrates natively with zero-C direct-on-disk `io_uring` Parquet pushdown, Arrow/Iceberg v2, live AlienDB HTAP delta-stripes, and zero-copy 8xA100 GPU VRAM feature-store handoff into Alien-ML DDP.

- **Verified optimizer & lakehouse:**
  - **132 `#print axioms`-audited (134 public / 138 total)** zero-sorry Lean 4.36.0 theorems ([`DwOptProofs.lean`](bench/verify/dw/DwOptProofs.lean)).
  - Covers zone maps, 3VL, pushdown, bitset/direct joins, zero-DOM Thrift, Iceberg v2, HTAP delta-stripes, spill, and GPU striping.
  - Backed by **2,500** 4-oracle DuckDB fuzz trials and **24** test suites.
- **Clean AQL perimeter, `<90 KiB` edge Wasm & open-format interop:**
  - `alien-dw` CLI/REPL, `ALNR`/HTTP AQL server, SQL export-only rendering, W^X UDF JIT, and multimodal BM25 + HNSW + TSDB.
  - **`85.9 KiB` raw / `39.5 KiB` gz `AlienDW-Lite`** (`embed_lite_wasm.aln`, **>400x** smaller than ~35 MiB DuckDB-Wasm), `2.76 MiB` full Wasm, `224 KiB` arm64 C-ABI.
  - Bidirectional Parquet, Arrow, and Iceberg v2 interop with zero-C direct-on-disk `io_uring` pushdown. The [6M-row Snappy group-by sweep](docs/benchmarks.md#stack-charts-nvidia-a100-gpu-aliendb-alienweb--aliendw) took **33.51 ms** with bit-exact results.

**Start here:** **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md)**

**Alien** (pure `-O2 --strict-types --caps none` staged table & grouped aggregation from [`docs/ALIEN-DW-GUIDE.md`](docs/ALIEN-DW-GUIDE.md#2-quick-example-typed-table-staged-aggregation--alienql-on-one-table)):

```lisp
(import dw.schema :as s)
(import dw.query_dsl :as dsl)

;; Compile-time typed columnar table + staged grouped aggregation (-O2 packed loops, 0 SQL parse).
(dsl/deftable sales-schema "sales"
  (("id" (s/DwI64) nil)
   ("region" (s/DwI32) nil)
   ("amount" (s/DwF64) nil))
  (0))

(dsl/defquery-direct-group rev-by-region sales-schema 1 2 4)
```

**Dynamic AlienQL (`AQL`)** (executed bit-for-bit identically on the same `sales` `DwTable` via `dw.aql/dw-aql-query`):

```lisp
(query :from sales
       :group (region)
       :select ((as (count *) cnt) (as (sum amount) total))
       :order ((asc region)))
```

**Rendered SQL export** (strictly for external export via `dw.sql_render/dw-render-query`):

```sql
SELECT region, COUNT(*) AS cnt, SUM(amount) AS total
FROM sales
GROUP BY region
ORDER BY region ASC;
```

- **CPU OLAP & Parquet (`io_uring`):**
  - **2.0x-56x** faster Core OLAP (**0.16-0.24 ms** Q1) and up to **60x** faster ClickBench than ClickHouse.
  - Faster 22-query TPC-H SF1 than DuckDB (**1,180 ms** vs `1,258 ms`).
  - **1.6x-460x** faster direct-on-disk Parquet scans (**0.227 ms** footer metadata, **2.03 ms** 5%-pruned).
- **Disk spill & 8xA100 GPU ([full results](docs/ALIEN-DW-GUIDE.md#multi-wave-scale-out-alienql-coreclickbenchtpc-h-direct-on-parquet-io_uring-streaming-spill--8x-a100-gpu-benchmarks-waves-2-9)):**
  - **850 ms @ 108 MB RSS** external HashAgg (**2.4x** less RAM than DuckDB, which OOMs at `48-128 MB`).
  - **1B-row** Q6 in **1.86 ms** and **10B-row (480 GB)** OOV in **1.98 s** (**5.06B rows/s**).
  - **11.7x** faster zero-copy GPU VRAM OLAP-to-ML handoff into Alien-ML DDP.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-1-light.svg"><img src="docs/assets/bench/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-2-light.svg"><img src="docs/assets/bench/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-3-light.svg"><img src="docs/assets/bench/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-4-light.svg"><img src="docs/assets/bench/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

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

**AlienOS (`lib/os*.aln`, 9 modules)** is an early-stage, three-layer capability microkernel and SDK aiming to become the world's fastest, most secure operating system: freestanding **Layer-0** `Alien-S`, **Layer-1** hardware MMU/IOMMU domains, and **Layer-2** MIR-verified SIPs under `--strict-unpriv`.

- **Zero ambient authority & portable Wasm32 kernel:**
  - Apps compile under `--caps none` with explicit typed capabilities (`DirCap`, `FileCap`, linear IPC frames).
  - Runs identically across the reference kernel, scoped POSIX adapter, and a **464 KB** zero-import Wasm32 browser kernel.
- **Formally verified & hardened:**
  - **204 public (330 total)** Init-only Lean 4.36.0 microkernel proofs + **178** extracted S1 refinement & SMP proofs ([Extracted & SMP Proofs](docs/ALIEN-OS-FORMAL-EXTRACT.md)) + **106** extracted declarations (**0 `sorry`**; [Formal Proofs](docs/ALIEN-OS-FORMAL.md)).
  - Hardened by **1,412** negative MIR exploit tests and a **200k-step** differential fuzzer.

**Start here:** **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** · **[x86-64 KVM Boot](docs/ALIEN-OS-BOOT.md)** · **[SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md)** · **[Lean 4 Proofs](docs/ALIEN-OS-FORMAL.md)** · **[Design](docs/ALIEN-OS-DESIGN.md)**

**Alien** (pure `--caps none` capability-injected app: attenuates `root` to read-only, prints `etc/motd`, and verifies the kernel rejects writes):

```lisp
(import os :as os)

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

- **Ring-0 `/dev/kvm` & IPC ([Ring-0 KVM](bench/alien_os/kvm/README.md) · [all benchmarks](docs/benchmarks.md#stack-charts-nvidia-a100-gpu-aliendb-alienweb--aliendw)):**
  - Ring-0 syscalls run up to **8.4% faster** than bare-metal GCC `-O3` (**0.916x-0.998x** latency).
  - SMP + `virtio-net` leaves average **6.7% faster** than GCC `-O3` (**0.933x** geomean), and CR3+PCID IPC is **10.1x** faster than Linux.
- **1,000-domain density & warm reset ([density benchmarks](bench/alien_os/density/README.md)):**
  - **1,000** KVM domains launch **6.18x** faster than Linux processes (**23.7 ms** vs `146.1 ms`).
  - Dirty-page warm KVM resets in **203.5 us** (**1.96x** `posix_spawn`, **7.40x** `unshare`).
  - Compact ACR uses **1.83x-3.39x** less memory than Go (Go leads 4-worker full-batch sweeps, `0.512` vs `0.684 ms`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-1-light.svg"><img src="docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-3-light.svg"><img src="docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-1-light.svg"><img src="docs/assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-3-light.svg"><img src="docs/assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
</p>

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

**AlienBrowser (`lib/browser/`)** is an early-stage, pure-Alien, capability-isolated web and **AML (Alien Markup Language)** browser platform aiming to become the world's fastest, most secure browser.
It runs across **AlienOS**, native CLI/desktop hosts, **AlienTouch** shared UI (`touch_bridge.aln`), and zero-server `wasm32-web` embedding, with **39** core browser modules compiling under `--caps none` (**38** under `--caps none --strict-types`, plus `os_browser.aln` over `os_ref`) with zero `!dyn` closures and zero ambient authority.

- **Multi-Tab Shell, Partitioned Storage & `AMLP1` Live Patches:**
  - **Multi-tab shell (`browser_shell.aln`):** Pure 8-slot AlienOS pool with monotonic generation counters (`DRAIN_SLOT` on close/crash/cross-origin nav).
  - **Browser chrome:** Hard-clipped omnibox anti-spoofing, A11y focus, Find-in-Page, toggleable Reader Mode, CSP3, and `DownloadLedger`.
  - **Partitioned storage (`storage.aln`):** `(top-site, frame-origin)` KV (`CAP_STORAGE`, PSL quotas), URL-checked bookmarks/history, `ALST1` VFS snapshots.
  - **Live patches (`aml_patch.aln`):** `30 B` CRC-32 `AMLP1` binary DOM/state diffs over WS/H3/SSE with capability non-escalation and whole-tree CSP3.
- **AML-Native (`.amlb` v2), Unicode Text Engine & Bounded Legacy Web:**
  - **Dual document tiers:** S-expression `.aml`, fused `.amlb` v2 (`5.7 KB` raw), and fail-closed HTML5 + CSS4 (`flex-wrap`, `sticky`, `@media`, safe forms).
  - **Unicode 16.0.0 text (`text_engine.aln`):** UAX #14 line breaking, UAX #29 grapheme caret/word selection, and UAX #9 BiDi runs.
  - **Compiled Legacy JS (`js_compile.aln`, `js_vm.aln`):** Fuel-metered `JBC` with `OP-LOOP-ADD1` loop fusion, bounded Arrays, and `CAP_STORAGE` `localStorage`.
  - **Zero-overdraw paint & net:** Band compositor (`paint_band.aln`), culled `DisplayList` + `TileGrid`, live H2/H3 QUIC/WS, and `web.aml` dual-serve.
- **Formally Verified & Fuzz-Hardened:**
  - **167 public Lean 4.36.0 `0 sorry` theorems** (**12** extracted from `verify_sec.aln` + **155** in [`verify_sec_theorems.lean`](lib/browser/verify_sec_theorems.lean)).
  - **247** security assertions, **2,000,000** fuzz trials, **20-page** offline corpus, and **14** E2E gates across H2/H3/WS, Shell/VFS, MVC, and AlienTouch.
  - Ships **15-export** Full and **1.04 MB (`410 KB` gz)** Slim `wasm32-web` profiles ([`examples/alien_browser/`](examples/alien_browser/README.md)).

**Start here:** **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md)** · **[Interactive Demos](examples/alien_browser/README.md)**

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

- **Rendering & dirty-tile paint (200-card 720p):**
  - **168 us** full-fidelity paint (**5,952 FPS**, **1.36x** C11 `-O3`, **1.73x** Rust `-O3`, **10.0x** Node V8).
  - **13 us** dirty-tile repaint (**2.23x-16.2x** faster across all 4 engines).
- **Isolation & reactive updates:**
  - **33 us** 20-domain tab recycle (**3.64x-15.9x** faster than Bun, C `fork`, Rust, and Node).
  - **155 ns** sandboxed `AMLV1` reactive updates (**1.87x** Node V8, **2.01x** Bun JSC).
- **Cold load & live patches ([full benchmarks](bench/browser/README.md)):**
  - **354 us** `.amlb` v2 cold 720p frame (**3.32x** faster load and **12.4x** faster parse than Legacy HTML5+CSS4).
  - **6 us** `30 B` `AMLP1` patch + incremental relayout (**19 us** E2E with dirty-tile repaint).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-1-light.svg"><img src="docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-2-light.svg"><img src="docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-3-light.svg"><img src="docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-4-light.svg"><img src="docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactive Update" width="390"></picture>
</p>

**Deep links:** [AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md) · [Architecture Spec](docs/ALIEN-BROWSER-DESIGN.md) · [AML vs Legacy & 5-Engine Benchmarks](bench/browser/README.md) ·
[Interactive Wasm32 & AlienMVC Demos](examples/alien_browser/README.md) · [Lean 4 Security Proofs](lib/browser/verify_sec_theorems.lean)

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
- **[API & Builtins Reference](docs/api-reference.md):** Canonical builtins, stdlib helpers, collections, SIMD vectors, actors, and `lib/`.
- **[CLI & Tooling](docs/cli-and-tooling.md):** CLI flags, warm daemon, `.xao` linker, 9-language `alien-render`, `alien-fmt`, LSP, flamegraph, and property tester.
- **[Concurrency & ACR](docs/concurrency-guide.md):** Pure fork-join (`par-let`, `pmap`, `pfold`), OS-thread actors, and `--acr` green actors ([ACR Reference](docs/ACR.md)).

**Stack Pillars**
- **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md):** Embedded & distributed AlienQL database (`lib/db/`), MVCC/SI, WAL, Raft, mobile `--lib`, and benchmarks.
- **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md):** Native HTTP/1.1, TLS 1.3 + HTTP/2, `ALNR` v1 RPC, `SafeHtml`, WebSockets/SSE, `wasm32` RPC, and live CDC.
- **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md):** Compile-time MVC (`lib/mvc/`, 45 modules) across Web, AlienTouch, Desktop, and AlienOS (143 Lean proofs).
- **[AlienTouch Guide](docs/TOUCH.md):** Native iOS UIKit, Android View, and Web/PWA UI (`lib/touch/`), `AMBC v1` hot reload, AOT, and [`AlienPic`](examples/alienpic/README.md).
- **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md):** Capability-isolated AML & Legacy browser (`lib/browser/`, 40 modules; [Design](docs/ALIEN-BROWSER-DESIGN.md)), multi-tab shell, and 167 Lean proofs.
- **[Alien-ML User Guide](docs/ML-GUIDE.md):** Pure `nn`/`autograd`, direct PTX 7.x & `deftile` GPU kernels, DDP/FSDP/TP training, quantized serving, and 352 proofs.
- **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md):** AlienQL lakehouse (`lib/dw/`, 48 modules), `io_uring` Parquet, `AlienDW-Lite` Wasm, 22 PTX kernels, 132 audited (134 public) Lean proofs.
- **[AlienOS App API & SDK](docs/ALIEN-OS-API.md):** Capability OS SDK (`--caps none`), [KVM boot](docs/ALIEN-OS-BOOT.md), [SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md), [204 Lean proofs](docs/ALIEN-OS-FORMAL.md), [Design](docs/ALIEN-OS-DESIGN.md).

**Verification, Security & Internals**
- **[Verified Privacy Guide](docs/ALIEN-PRIVACY-GUIDE.md):** Progressive L0-L4 privacy policies, durable erasure, consent withdrawal, and extracted Lean 4 certificates.
- **[Verification & Security](docs/verification-and-security.md):** Plain-English formal verification, caught bugs, `--verify-native`, Lean 4 extraction, capabilities, and sandboxes.
- **[Cryptography](docs/CRYPTOGRAPHY.md):** Zero-dependency `crypto` (ML-KEM-768, ML-DSA-65, TLS 1.3, X.509) and misuse-resistant [`crypto_safe`](docs/CRYPTOGRAPHY.md#misuse-resistant-by-construction-crypto_safe).
  - Verified with Lean 4 proofs, OpenSSL differential checks, and CT-taint analysis; not yet externally audited or FIPS 140-3 validated ([Audit Scope](docs/CRYPTO-AUDIT-SCOPE.md)).
- **[Multi-Target & C-ABI](docs/MULTI-TARGET.md):** All 10 native & Wasm targets (`ELF64`, `Mach-O 64`, `COFF64`, `.wasm`/WASI), FFI v2, C99 headers, XCFrameworks, and AARs.
- **[Benchmarks & Charts](docs/benchmarks.md):** Auto-updated 7-language, 6-language concurrency, Alien-ML, stack, verification, token, and binary-footprint benchmarks.
- **[Debug Info (`-g`)](docs/DEBUG-INFO.md):** DWARF 4 line tables, statement lines, CFI unwind tables, formal parameters, and `.symtab` for `gdb`/`perf`.
- **[Compiler Internals](docs/internals.md):** 187-module compiler (`167` core + `20` ACR), [AIR Spec](docs/AIR.md), `-O1`/`-O2` passes, adaptive GC, Alien-S runtime, and known issues.

---

## Repository Layout

- [`src/`](src/): 187 Stage-0 compiler sources (`167` core + `20` ACR `xa_acr_*.aln`) + assembled [`xa_compiler_all.aln`](src/xa_compiler_all.aln).
  - Frontend, AIR, Alien-S runtime/PAL, object writers, x86-64/AArch64/`wasm32` backends, and stdlib.
- [`tools/`](tools/): 15 self-hosted native tools (`alien`, `alien-link`, `alien-opt`, `alien-lean`, `alien-verify`, `alien-fmt`, `alien-ir-verify`, `alien-render`).
  - Plus `alien-eval`, `alien-air-eval`, `alien-fuzz`, `alien-test`, `alien-run`, `alien-runner`, `alien-mvc`.
  - Also holds [`tools/scripts/`](tools/scripts/), sharded tool sources, [`tools/ci/`](tools/ci/), and the C11 bootstrapper ([`tools/bootstrap/`](tools/bootstrap/)).
- [`lib/`](lib/): Core libraries ([`macros.aln`](lib/macros.aln), [`result.aln`](lib/result.aln), [`result_io.aln`](lib/result_io.aln)) and 53 ACR modules (`lib/acr_*.aln`).
  - [`lib/`](lib/README.md) (`1,341` `.aln` modules): [`db/`](lib/db/), [`web/`](lib/web/), [`mvc/`](lib/mvc/), [`touch/`](lib/touch/), [`ml/`](lib/ml/), [`dw/`](lib/dw/), [`browser/`](lib/browser/).
- [`ext/`](ext/): Native host runtime adapters for Alien-ML (`ext/ml/`) and AlienTouch (`ext/touch/`).
- [`examples/`](examples/): 6 core demos (`make examples`), 16 Alien-ML, 9 AlienTouch, AlienWeb, and AlienOS (`examples/alien_os/`).
  - Plus AlienBrowser ([`examples/alien_browser/`](examples/alien_browser/README.md)) and [`AlienPic`](examples/alienpic/README.md) (`examples/alienpic/`).
- [`docs/`](docs/): Stack guides, references, architecture specs, benchmark SVG/GIF assets ([`docs/assets/`](docs/assets/)), and rendered views ([`docs/rendered/`](docs/rendered/)).
- [`bench/`](bench/): 7-language Mini-Alien (`make bench`), 6-language ACR concurrency (`bench/acr/`), and proof suites (`bench/verify/`).
  - Stack suites: `bench/db/`, `bench/web/`, `bench/touch/`, `bench/ml/`, `bench/dw/`, `bench/alien_os/`, [`bench/browser/`](bench/browser/README.md).
- [`tests/`](tests/): 24-phase compiler/runtime suite (`tests/regress/`) and per-pillar test, fuzz, and chaos suites.
  - Subsystem suites under `tests/{acr,browser,compiler,crypto,db,dw,ml,multi_target,mvc,touch,web}/`.
- [`AGENTS.md`](AGENTS.md): Compiler invariants, coding best practices, file/function size caps, documentation routing, and review policy.
