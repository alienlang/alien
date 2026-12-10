<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lockup-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lockup-light.svg">
    <img alt="Alien (Agent Language: Immutable, Effect-safe, Native)" src="docs/assets/alien-lockup-light.svg" width="520">
  </picture>
</p>

# The Alien Stack

**Our mission is to unlock extreme performance and efficiency across the software ecosystem while improving correctness and trust.**

Alien is one pure, native, formally verifiable language across systems, databases, web, mobile, browser, ML, analytics, and operating systems.
Its simple syntax lets AI agents write succinct, fast-compiling code without sacrificing readability for human reviewers, who can read Alien code rendered in their favorite syntax (see [examples](docs/rendered)). Its immutable defaults enable automatic extraction of [Lean](https://lean-lang.org/)-style contracts to machine-check memory safety, races, overflow, injection, and invariants across **every input** with zero unproven gaps.

> Learn **[Why Formal Verification?](docs/verification-and-security.md#why-formal-verification-and-why-lean-4)** and inspect **[real bugs caught in this repo](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**.

For updates follow [@yarivs](http://x.com/yarivs).

### The 8 Pillars at a Glance

Explore the Alien Stack at a glance: click any pillar icon or link below to jump straight to its code sample, benchmarks, and docs.

<!-- README-ICON-TABLE:START -->
<table>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#1-language"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-logo-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-logo.svg"><img src="docs/assets/alien-logo.svg" alt="1. Language" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#1-language">1. Language</a></strong> (<a href="docs/language-intro.md">Intro</a> · <a href="docs/language-guide.md">Guide</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A pure, zero-libc native language for fast, provably correct code across 10 targets.<br>
      • <strong>9.2x-58.1x</strong> faster compiles (~40 ms), <strong>1.3x-5.6x</strong> faster than C/Rust, <strong>679.6k req/s</strong> HTTP/1.1, <strong>0</strong> static hazards.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#2-web-alienweb"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-icon.svg"><img src="docs/assets/alien-web-icon.svg" alt="2. Web (AlienWeb)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#2-web-alienweb">2. Web (AlienWeb)</a></strong> (<a href="docs/ALIEN-WEB-GUIDE.md">Web</a> · <a href="docs/ALIEN-MVC-GUIDE.md">MVC</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A zero-C, green-actor web stack and compile-time full-stack MVC framework.<br>
      • <strong>58.1k req/s</strong> full-stack SSR (11.6x Go, 1.71x Bun), <strong>169.5k req/s</strong> MVCC writes (1.16x Go), <strong>5/5 #1</strong> TechEmpower, <strong>623.1k RPC/s</strong> & <strong>4/4</strong> core sweep vs C, <strong>925</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#3-mobile-alientouch"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-touch-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-touch-icon.svg"><img src="docs/assets/alien-touch-icon.svg" alt="3. Mobile (AlienTouch)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#3-mobile-alientouch">3. Mobile (AlienTouch)</a></strong> (<a href="docs/TOUCH.md">Guide</a> · <a href="https://alienlang.github.io/alien/alienpic/">AlienPic Demo</a> · <a href="https://alienlang.github.io/alien/touch/">Wasm Demo</a> · <a href="docs/assets/touch-iteration-combined.gif">Live GIF</a>)<br>
      • A cross-platform native UI engine for 120 Hz iOS, Android, and Web apps.<br>
      • <strong>0.15 ms</strong> iOS / <strong>0.28 ms</strong> Android frames (56x/30x under 120 Hz), <strong>333x-4,613x</strong> faster live edits, <strong>375</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#4-machine-learning-alien-ml"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-icon.svg"><img src="docs/assets/alien-ml-icon.svg" alt="4. Machine Learning (Alien-ML)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#4-machine-learning-alien-ml">4. Machine Learning (Alien-ML)</a></strong> (<a href="docs/ML-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A unified ML stack with pure autodiff, direct PTX GPU kernels, and LLM serving.<br>
      • Up to <strong>4.18x</strong> PyTorch on A100 Llama-3, <strong>1.54x</strong> 70B spec decode (113.9 tok/s), <strong>1.65x-1.67x</strong> 8xA100 EP=8 MoE, <strong>352</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#5-database-aliendb"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-icon.svg"><img src="docs/assets/alien-db-icon.svg" alt="5. Database (AlienDB)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#5-database-aliendb">5. Database (AlienDB)</a></strong> (<a href="docs/ALIEN-DB-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • An embedded-to-distributed AlienQL database scaling from mobile apps to Raft clusters.<br>
      • <strong>14,323 TPS</strong> durable TPCB (1.6x-1.7x Postgres), <strong>3.72x</strong> RocksDB 10M WAL ingest, <strong>82.75 KiB</strong> Wasm (176x Node / 174x Bun PK lookups vs sql.js), <strong>424</strong> sealed Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#6-data-warehouse-aliendw"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-warehouse-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-warehouse-icon.svg"><img src="docs/assets/alien-warehouse-icon.svg" alt="6. Data Warehouse (AlienDW)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#6-data-warehouse-aliendw">6. Data Warehouse (AlienDW)</a></strong> (<a href="docs/ALIEN-DW-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A columnar lakehouse and GPU OLAP engine with zero-C Parquet and edge Wasm.<br>
      • Faster 22-query TPC-H than DuckDB (<strong>489 ms</strong> vs 1,258 ms), up to <strong>60x</strong> ClickBench vs ClickHouse, <strong>10B-row</strong> 8xA100 GPU in 1.98 s, <strong>150</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#7-operating-system-alienos"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-icon.svg"><img src="docs/assets/alien-os-icon.svg" alt="7. Operating System (AlienOS)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#7-operating-system-alienos">7. Operating System (AlienOS)</a></strong> (<a href="docs/ALIEN-OS-API.md">API</a> · <a href="docs/ALIEN-OS-FORMAL.md">Formal</a> · <a href="https://alienlang.github.io/alien/os/">Live Wasm Demo</a>)<br>
      • An early-stage capability microkernel aiming to be the fastest, most secure OS.<br>
      • <strong>1,000</strong> KVM domains in 23.7 ms (6.18x Linux), <strong>10.1x</strong> faster IPC than Linux, <strong>1.43x</strong> C11 NVMe HAL leaf, <strong>2,127</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#8-browser-alienbrowser"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-browser-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-browser-icon.svg"><img src="docs/assets/alien-browser-icon.svg" alt="8. Browser (AlienBrowser)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#8-browser-alienbrowser">8. Browser (AlienBrowser)</a></strong> (<a href="docs/ALIEN-BROWSER-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/browser/">Live Wasm Demo</a>)<br>
      • An early-stage capability-isolated browser aiming to be the fastest, most secure browser.<br>
      • <strong>98 us</strong> 720p render (2.27x C11, 16.6x V8), <strong>191 us</strong> cold load (3.02x sub-ms HTML5+CSS4), <strong>7 us</strong> idle / <strong>91 us</strong> loaded tab recycle, <strong>543</strong> public Lean proofs.
    </td>
  </tr>
</table>
<!-- README-ICON-TABLE:END -->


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

- **Fast Compilation & Native Speed:**
  - Compiles **9.2x-58.1x faster** than C `-O2` / Rust `-O` (**~40 ms** cold)
  - Beats C `-O2` (**1.3x-2.8x**), Rust `-O` (**2.0x-5.6x**), Go, Node, Erlang, and Python on [Mini-Alien runtime](docs/benchmarks.md#3-runtime-comparison)
- **Zero Syntax Overhead & Lowest Token Cost:**
  - **1.5x–1.9x fewer LLM tokens** (**12.0k** vs 18.3k–22.5k) than Go, Rust, and C
  - **2.0x–2.5x fewer LOC** than Go, Rust, and C
- **Lock-Free Parallelism & Green Actors (`--acr` · [ACR](docs/ACR.md) · [Benchmarks](bench/acr/conc_bench/README.md)):**
  - **679.6k req/s** HTTP/1.1 keep-alive (**1.11x** C `epoll`; Rust `std` leads at `758.4k`)
  - **0.61 KB/actor** at 50k actors (**37.37 ms** fan-out)
  - **71.0 ns/hop** ping-pong & **95.5 ns/hop** 1,000-actor ring
  - Beats Go **2.0x-3.2x**, Erlang **2.8x-7.4x**, and Node **1.6x-6.9x**
- **Compact Standalone Native Binaries:**
  - Emits **363-371 KB** static zero-libc ELF64 executables with no VM or runtime dependencies ([binary footprint](docs/benchmarks.md#72-code--compiled-binary-footprint)).
  - **15x** smaller than Go (`5.65 MB`) and **29x** smaller than Rust (`10.84 MB`), second only to dynamic C (`65 KB`).
- **Machine-Checked Safety & Self-Hosting:**
  - **0** static hazards (vs **146** Rust, **968** C11) via `--verify-native` and automatic proofs ([bugs caught](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)).
  - **195-module** compiler (**175** core + **20** ACR) targeting **[10 platforms](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** at a [Stage-2 == Stage-3 fixed point](docs/language-intro.md#quickstart).
- **Built-in Cryptography:**
  - Zero-dependency post-quantum stack (complete NIST triad: FIPS 203 ML-KEM, FIPS 204 ML-DSA, FIPS 205 SLH-DSA, plus TLS 1.3 and `SecretSlot` non-moving key slabs) with **27** Lean 4 `0 sorry` crypto proof files ([Cryptography](docs/CRYPTOGRAPHY.md)).
  - **Faster or equal to both OpenSSL 3.5.9 and Go 1.27.3 on all 16/16 workloads** (up to **3.46x** OpenSSL and **4.73x** Go across PQC, ECC, AEAD, and hashes) plus **22.6x** OpenSSL on 16 KiB RFC 8452 AES-256-GCM-SIV (**7,743 MB/s**) ([benchmarks](bench/crypto/README.md)).
  - **4,344 / 3,902 MB/s** AES-128/256-GCM, **1,598 MB/s** ChaCha20-Poly1305 (AVX-512 IFMA), **1,423 / 727 / 499 MB/s** SHA-256 / SHA-512 / SHA3-256 (SHA-NI & AVX-512VL).
  - Constant-time checked across x86-64 and AArch64 (`1,004` + `20` IR/MIR taint checks, `160` `--ct-leaf` machine-code leaf checks), for your own code too: `alien-ir-verify --file app.aln --ct-check-all` ([example](examples/crypto_ct_verified.aln)).
  - *Not yet externally audited or FIPS 140-3 validated ([Audit Scope](docs/CRYPTO-AUDIT-SCOPE.md)).*

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-compile-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-compile-light.svg"><img src="docs/assets/bench/lang-compile-light.svg" alt="Compile Time (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/lang-parse-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/lang-parse-light.svg"><img src="docs/assets/bench/lang-parse-light.svg" alt="Runtime: parse-audit (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/conc-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/conc-2-light.svg"><img src="docs/assets/bench/conc-2-light.svg" alt="Concurrency: HTTP/1.1 Keep-Alive (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/crypto-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/crypto-1-light.svg"><img src="docs/assets/bench/crypto-1-light.svg" alt="Crypto: Post-Quantum ML-KEM-768 and ML-DSA-65 vs OpenSSL and Go (ops/s)" width="390"></picture>
</p>

> **Macros:** Compile times are measured post-expansion (cached by content hash), so benchmarks never reward hand-unrolled code; no Mini-Alien baseline defines custom macros.

<details>
<summary>Full 7-language headline breakdown</summary>

<!-- BENCH:HEADLINE_TABLE:START -->
- **Cold Compile:** **Alien -O1 / -O2 39.6 / 104.1 ms**
  - C -O0 / -O2: 185.5 / 962.1 ms · Rust -O0 / -O: 484.4 / 2,303.8 ms · Go (go1.27.3): 72.0 ms · Erlang (BEAM OTP 27): 797.6 ms
- **Runtime: parse-audit (2.95M nodes):** **Alien -O1 / -O2 292.7 / 152.4 ms**
  - C: 426.1 / 196.4 ms · Rust: 1,447.9 / 353.0 ms · Go: 176.3 ms · Node.js (v22): 454.6 ms · Erlang: 960.0 ms · Python (CPython 3.14): 2,286.9 ms
- **Runtime: eval-symbolic (50k TCO + HAMT):** **Alien -O1 / -O2 10.1 / 9.5 ms**
  - C: 22.2 / 12.3 ms · Rust: 72.9 / 18.7 ms · Go: 22.4 ms · Node.js: 159.0 ms · Erlang: 127.1 ms · Python: 327.1 ms
- **Runtime: parallel-batch (72 files, 6.13M nodes):** **Alien -O1 / -O2 27.8 / 25.0 ms**
  - C: 190.3 / 68.6 ms · Rust: 467.4 / 140.6 ms · Go: 80.3 ms · Node.js: 322.3 ms · Erlang: 396.1 ms · Python: 1,018.0 ms
- **Runtime: live-codegen (20 fns x 50k)<sup>1</sup>:** **Alien 26.6 ms** *(1-shot 38.5 ms)*
  - C: 703.4 / 707.1 ms · Rust: 2,714.2 / 2,697.3 ms · Go: 9,723.8 ms · Node.js: 110.2 ms · Erlang: 273.8 ms · Python: 132.9 ms
- **Lean 4 Verify (7 thms / hyps / hazards):** **Alien 103 LOC / 1 / 0**
  - C: 524 LOC / 53 / 968 · Rust: manual / 146 · Go: no verifier / 342 · Node.js: no verifier / 526 · Erlang: no verifier / 2 · Python: no verifier / 106
- **Code Tokens / LOC / Binary:** **Alien 12.0k tok / 1,177 LOC / 363–371 KB static ELF64** *(compact native vs Go/Rust; 2nd only to C+libc)*
  - C: 22.5k tok / 2,558 LOC / 65 KB (dynamic libc) · Rust: 22.1k tok / 2,327 LOC / 10.84 MB · Go: 18.3k tok / 2,969 LOC / 5.65 MB · Node.js: 17.5k tok / 1,754 LOC · Erlang: 15.5k tok / 1,498 LOC / 38 KB (.beam + BEAM VM) · Python: 12.3k tok / 1,356 LOC
<!-- BENCH:HEADLINE_TABLE:END -->

<sup>1</sup> *`live-codegen` measures dynamic-codegen latency rather than AOT compiler throughput: Alien uses its W^X JIT, Erlang `compile:forms`, Node `new Function`, Python `exec`, and C/Rust/Go fork external compilers.*

</details>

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

**Deep links:** [Language Intro](docs/language-intro.md) · [Language Guide](docs/language-guide.md) · [10 Targets & FFI](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant) · [Concurrency & ACR](docs/concurrency-guide.md) ·
[Cryptography & Benchmarks](docs/CRYPTOGRAPHY.md) · [Why Verification & Caught Bugs](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification) · [All Benchmarks](docs/benchmarks.md) · [Compiler Internals](docs/internals.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-banner-light.svg">
    <img src="docs/assets/alien-web-banner-light.svg" alt="AlienWeb: Native HTTP/1.1, HTTP/2, HTTP/3 and Typed RPC" width="440">
  </picture>
</p>

## 2. Web (AlienWeb)

**AlienWeb (`lib/web/`)** is a zero-C, green-actor web stack combining HTTP/1.1, native TLS 1.3 + HTTP/2/3, typed binary RPC (`ALNR` v1 + `wasm32`), live CDC views, and XSS-immune `SafeHtml`.

- **Full-stack with AlienDB & [AlienMVC](docs/ALIEN-MVC-GUIDE.md) ([MVC benchmarks](bench/web/mvc/README.md)):**
  - **58** AlienMVC modules with SSE/WebSocket live views and `wasm32` browser RPC
  - **143** public Lean 4 MVC proofs ([`AlienMvcSafety.lean`](bench/verify/mvc/AlienMvcSafety.lean))
  - Full-stack board app in **211 LOC** (**2.4x-2.5x** smaller than Go/Raw)
  - **58.1k req/s** full-stack SSR (**11.6x** Go, **1.71x** Bun; **4.1x** lower RAM & **8.3x** lower p99 than Bun at `40.0 MB`)
  - **168.9k req/s** Bearer JSON (**1.30x** Bun, **2.57x** Go; `397 us` p99 at `31.0 MB`)
  - **169.5k req/s** MVCC writes (**1.16x** Go at **2.14x** lower p99, `433 us`)
  - **270.8k req/s** `422` SSR re-renders (**2.51x** Bun, **2.65x** Go; `276 us` p99 at `22.0 MB`)
- **TechEmpower-style 5-endpoint HTTP + AlienDB suite (5/5 #1, [benchmarks](bench/web/techempower/README.md)):**
  - `/json` **357.9k req/s** (**1.60x** Bun, **2.47x** Go), `/db` **276.7k** (**1.45x** Bun), `/fortunes` **215.4k** (**1.90x** Bun, **4.21x** Go), `/queries` **174.8k** (**1.43x** Bun), `/updates` **151.9k** (**1.33x** Bun & Go)
- **Core API, RPC, SSR, CDC & TLS 1.3 throughput ([benchmarks](bench/web/README.md)):**
  - **567.0k req/s** JSON API (**1.03x** C, **2.62x** Go, **5.01x** Node)
  - **623.1k RPC/s** typed binary RPC (**1.11x** C, **1.27x** Go)
  - **123.8k pages/s** escaped SSR (**1.40x** C, **19.1x** Go; **103.1k** at default 16 KiB nursery, **1.17x** C)
  - **580.7k req/s** HTTP + 10k KV (**1.14x** C in `RUNS=5` sweep; **630.4k** vs C `653.3k` in sustained 320k A/B)
  - **773.5k patches/s** live CDC (**44%** lower p99 than Go)
  - **105k-114k req/s** direct MVCC reader leases (**30%** less RAM than Go)
  - Native TLS 1.3 + HTTP/2 (**1.28x** Go at **2.64x** less RAM)
- **Injection-proof & verified:**
  - Closed `SafeHtml` tree (zero raw-HTML escape hatch, URL allowlists) covering escaping, smuggling, TLS 1.3, RPC, CDC, and auth.
  - **925 public proofs** (**153** in [`AlienWebSafety.lean`](bench/verify/web/AlienWebSafety.lean) + **194** in [transport/webhook/mailer proofs](bench/verify/web/AlienWebWave6Safety.lean) + **235** in [compression/cache/rate-limit/OpenAPI proofs](bench/verify/web/AlienWebWave7Safety.lean) + **49** in [HEAD/range/Early Hints proofs](bench/verify/web/AlienWebWave75Safety.lean) + **294** in [AlienLive/auth/admin/client/Brotli proofs](bench/verify/web/AlienWebWave8Safety.lean)).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/mvc-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/mvc-1-light.svg"><img src="docs/assets/bench/mvc-1-light.svg" alt="AlienMVC M1: Full-Stack SSR Index (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/mvc-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/mvc-3-light.svg"><img src="docs/assets/bench/mvc-3-light.svg" alt="AlienMVC M3: Form POST MVCC Create (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/te-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/te-1-light.svg"><img src="docs/assets/bench/te-1-light.svg" alt="TechEmpower: /json (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/te-5-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/te-5-light.svg"><img src="docs/assets/bench/te-5-light.svg" alt="TechEmpower: /updates (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/web-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/web-2-light.svg"><img src="docs/assets/bench/web-2-light.svg" alt="AlienWeb W3: Typed Binary RPC (RPC/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/web-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/web-3-light.svg"><img src="docs/assets/bench/web-3-light.svg" alt="AlienWeb W4: Escaped SSR HTML (pages/s)" width="390"></picture>
</p>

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

## 3. Mobile (AlienTouch)

**AlienTouch (`lib/touch/`, `ext/touch/`)** is a cross-platform native UI engine compiling one pure, statically checked Alien app to native iOS UIKit, Android Views, and Web/PWA with sub-millisecond 120 Hz frames and instant stateful hot reload.

- **iOS 26 (`AlienPic` 10K-photo app on iPhone 17 Pro, vs Apple SwiftUI):**
  - **119.5 ms** zero-VM AOT cold start (**1.49x** faster than SwiftUI `178.1 ms`)
  - **19.4 MiB** peak RAM (**60.6%** less than SwiftUI `49.2 MiB`)
  - **0.15 ms** gesture p50 (**56x** under the **8.33 ms** 120 Hz budget) with **0.00%** jank (vs `0.83%` SwiftUI)
  - **0.29 ms** 10K scroll frame time
  - **9.1 ms** live stateful edits (**333x** faster than warm `swiftc` at `3.02 s`; **0.76 ms** warm reload)
- **Android 15 (`AlienPic` 10K-photo app on SDK 35, vs Android SDK):**
  - **203 ms** cold start (**3.64x** faster than native Android `738 ms`)
  - **56.1 MiB** peak RAM (**37.9%** less than native Android `90.3 MiB`)
  - **0.28 ms** gesture p50 (**30x** under the **8.33 ms** 120 Hz budget)
  - **0.45 ms** 10K scroll frame time
  - **1.3 ms** live stateful edits (**4,613x** faster than Android SDK at `5.91 s`, preserving zoom and likes)
  - **89.8 KB** zero-VM ARM64 native core (`171.3 KB` with all `AlienPic` AOT code)
- **Scale, tooling & formal safety:**
  - **67.9 KiB** (`69,516 B` gz9) cold Web/PWA UI shell (`alien_touch_core.wasm` + `alienpic.aot.wasm` `37.6 KB` raw / `13.2 KB` gz9 + slim minified ESM glue)
  - **0.46 ms** incremental edits even at **25,000 LOC** (**186.5x** faster than cold) with automatic state migration
  - One pure `--strict-types --caps none` codebase across iOS UIKit, Android Views, and Web/PWA (`wasm32`) with zero JS bridge
  - 120 Hz animations, flexbox wrap/RTL & variable-height 10K `LazyList`, swipe/sheet/pull primitives, 3-platform embedded `AlienDB Mobile` (`ADML v1` + HLC LWW sync + BM25 search via `touch.bridge.db.v1`), all-pillar `AlienPic Studio` (`ml_mobile` Llama-3.2/Qwen3/SmolLM2 BPE native + Wasm32 SIMD128 parity + `db_mobile` `ADMF`/`ADMV` HNSW+RRF + `audio_rt` C11/Wasm32/Direct-AArch64-NEON 3-way 0-ULP DSP, `0 B` core bloat), CLI `doctor`/`bench`/`replay`/`a11y-lint --strict`, and live DevTools with deterministic gesture replay
  - **375** public (**386** total) zero-sorry Lean 4 proofs ([Architecture & Guide](docs/TOUCH.md), [Direct ARM64 AOT](docs/TOUCH-WAVE3.md))

![AlienPic vs Native iOS & Android: Combined 1:1 Real-Time Capture](docs/assets/touch-iteration-combined.gif)

**Start here:** **[AlienTouch Guide & Architecture](docs/TOUCH.md)** · **[AlienPic Live Demo](https://alienlang.github.io/alien/alienpic/)** · **[Wasm Showcase](https://alienlang.github.io/alien/touch/)** · **[Examples & CLI](examples/touch/README.md)**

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

**Deep links:** [Architecture & Protocols](docs/TOUCH.md) · [Direct ARM64 AOT](docs/TOUCH-WAVE3.md) · [Examples & `touch_cli.aln`](examples/touch/README.md) · [AlienPic 10K-Photo App](examples/alienpic/README.md) · [Mobile Benchmarks](bench/touch/)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-banner-light.svg">
    <img src="docs/assets/alien-ml-banner-light.svg" alt="Alien-ML: Pure Autodiff, Direct PTX GPU and LLM Serving" width="440">
  </picture>
</p>

## 4. Machine Learning (Alien-ML)

**Alien-ML (`lib/ml/`, 279 modules; `ext/ml/`)** unifies pure models, higher-order autodiff, direct PTX 7.x GPU kernels (zero LLVM/CUDA SDK), Metal/Vulkan compute, distributed training, and LLM serving with zero core bloat.

- **Single-GPU Llama-3 1B/3B/8B, Gemma-4-31B NVFP4 & GPT-OSS-120B MXFP4 inference (A100-80GB):**
  - Faster than PyTorch `gpt-fast` across 60 Llama-3 configs (**0** PyTorch wins, 7 ties within 3%; full numerical parity): **1.03x-1.28x** BF16, **1.03x-1.45x** FP32, **1.11x-2.18x** W8A16, **1.19x-4.18x** W4A16.
  - Real pretrained `Gemma-4-31B-IT` NVFP4 ([results](bench/ml/results_msl_gemma4_31b_nvfp4_oss.json)): **1.68x** geomean faster (**1.12x-2.00x**, **0** PyTorch wins) than PyTorch `CUDAGraph` at **1.95x** less VRAM (`29.3` vs `57.2 GiB`, exact greedy text parity).
  - Real pretrained `GPT-OSS-120B` MXFP4 `128E top-4` ([results](bench/ml/results_msl_gpt_oss_120b_mxfp4_oss.json)): **1.90x** geomean faster (**1.72x-2.23x**, **0** PyTorch+Triton wins; `136.1 tok/s` `B=1` / `829.2 tok/s` `B=32` in `61.7 GiB` VRAM).
- **Multi-GPU 70B live serving, RL, speculative decoding & whole-model training:**
  - Live 4xA100-80GB HTTP/SSE serving of `Llama-3.3-70B-Instruct` AWQ vs vLLM `0.34.0` & SGLang `1.0.0` ([results](bench/ml/results_msl_4gpu_live_serving_oss.json)): **19.1 s** cold start (**4.82x** vLLM / **6.46x** SGLang) at **49.45 GiB/GPU** (**-30%** VRAM), **1.03x-1.16x** higher throughput vs vLLM (**1.02x-1.07x** vs SGLang) across `C=1/8/32`, **2.01x / 1.54x** faster `C=8` prefix-cache TTFT, and **16.95x / 22.42x** lower `C=32` worst-request max ITL stall (`125.8 ms`)
  - **1.49x** avg speedup (**1.41x-1.61x**, **0** PyTorch wins) on 8xA100-40GB TP8 `BF16` Llama-3 70B (`51.1 tok/s` `B=1` / `500.1 tok/s` `B=32`; [results](bench/ml/results_8gpu_70b_oss.json)) and **1.29x** avg (**1.13x-1.48x**) on 4xA100-80GB TP4 ([results](bench/ml/results_4gpu_70b_oss.json))
  - **1.46x** avg speedup (**1.41x-1.50x**, **0** PyTorch wins) on 8xA100-40GB `BF16` FSDP8 Llama-3 1B/3B/8B pre-training ([results](bench/ml/results_8gpu_train_oss.json)) and **2.36x** avg (**2.00x-2.67x**, **0** PyTorch wins) on 8xA100 16K-128K Ring Attention FA2 context-parallel training ([results](bench/ml/results_msl_8gpu_cp_ring_oss.json))
  - **1.65x-1.67x** faster Qwen3-30B-A3B Sparse MoE training on 8xA100 EP=8 ([results](bench/ml/results_msl_8gpu_ep8_moe_train_oss.json)) and **1.46x-1.68x** on 4xA100 EP=4 ([results](bench/ml/results_msl_4gpu_ep_moe_train_oss.json))
  - **1.54x** geomean faster 4xA100 Llama-3.3-70B lossless speculative decoding (**113.9 tok/s**, **0** PyTorch wins; [results](bench/ml/results_msl_4gpu_70b_spec_oss.json))
  - **1.33x** avg speedup on 4xA100 70B DPO/GRPO ([results](bench/ml/results_msl_4gpu_70b_grpo_oss.json)) and **1.52x** avg (**1.63x** peak, **1.78x** rollout) on 70B Long-CoT Reasoning RL at **2.79x** less VRAM ([results](bench/ml/results_msl_4gpu_70b_reasoning_rl_oss.json))
  - **1.05x-3.70x** faster Llama-3 8B inference on 4xA100 TP2/TP4
  - **1.005x** on 16-layer DP4 FSDP training on 4xA100
  - Parity-verified GPT pre-training faster than PyTorch 2.17 (**1.007x**) and JAX 0.12.1 (**1.057x**; [results](bench/ml/results_a100_train.json)), plus paired 500-step real-corpus `BF16` training **1.27x** steady-state (**3.17x** cold-to-500, `0.0015` final loss diff; [results](bench/ml/results_msl_real_weights_convergence_oss.json))
- **RecSys, multimodal & tabular A100 GPU kernels:**
  - Fused RecSys (A100-40GB vs best-of-6 PyTorch; [results](bench/ml/results_a100_recsys.json), `43/43` parity): **4.97x** Sparse MoE v2 `BF16` (**3.37x** `F16`), **1.21x** 4-layer Jagged HSTU, **1.06x-1.99x** `B=4096` DLRM, and **8.90x-12.83x** sparse-Adagrad DLRM train (`17` wins, `8` ties, `18` PyTorch wins)
  - Multimodal (`BF16` vs PyTorch `torch.compile`; [results](bench/ml/results_a100_multimodal_oss.json)): Whisper Large v3 (`1.55B`, **11.5x-22.7x**), Qwen3-VL-8B ViT (**1.13x-1.77x**), and Flux.1-Schnell (`12B`, **1.07x-1.20x**)
  - Fused GPU `PLE` & atom indicators (A100-40GB, `B=4096`; [results](bench/ml/results_a100_tabular.json)): **3.36x** (`FP32`, `153.7 us`), **7.44x** (`BF16`, `115.6 us`), and **6.99x** (`BF16` + atoms, `125.3 us`) faster than PyTorch 2.8 Eager
  - `Flash-NODE` & `NODE` oblivious decision trees (A100-40GB, 1 CUDA Graph; [results](bench/ml/results_a100_tabular.json)): **3.77x-6.36x** faster per step (`622.9-1,150.9 us` vs `3,964-4,598 us` PyTorch 2.8 Eager)
  - Fused GPU oblivious GBDT (A100-40GB, 14 pure PTX kernels; [results](bench/ml/results_a100_gbdt_oblivious.json)): **3.05x-34.44x** faster 1-CUDA-Graph depth-6 tree train vs PyTorch 2.8 CG (`61.4 ms/tree` on 5M rows x 128 feats) and **20.13x-57.60x** faster branchless 100-tree infer vs CG (**55.72x-417.04x** vs Eager, `1.15 ms` on 1M rows, **0** PyTorch wins)
  - Low-rank `DCN-V2` cross & TensorCore `Bilinear-FM` (A100-40GB, `B=4096`; [results](bench/ml/results_a100_recsys_cross.json)): **1.05x-5.01x** faster than PyTorch 2.8 Eager across all 7 configs, beating Manual CUDAGraph on `DCN-V2` fwd (**1.35x**), `BFM` `BF16` train (**1.40x**, `124.2 us`), and `BFM` `FP32` train (**1.26x**; **0** PyTorch wins on `BFM`)
  - Fused FP8 `E4M3FN` quant/transpose/dequant (A100-40GB; [results](bench/ml/results_a100_fp8_quant_fused.json)): **4.31x-6.57x** faster than PyTorch 2.8 Manual CUDAGraph (**4.46x-6.79x** vs Eager, up to **939 GB/s**, **0** PyTorch wins across all 8 configs)
  - Fused Residual+Bias+LayerNorm/RMSNorm+SiLU (A100-40GB; [results](bench/ml/results_a100_recsys_fused_ln.json)): **1.24x-5.06x** faster than PyTorch 2.8 Manual CUDAGraph (**1.63x-5.24x** vs Eager, **0** PyTorch wins across all 7 configs)
  - Fused multi-task `BCE` & `Focal` loss+grad (A100-40GB; [results](bench/ml/results_a100_recsys_loss.json)): **2.00x-3.35x** faster than PyTorch 2.8 Manual CUDAGraph (**14.61x-31.44x** vs Eager) across all 6 configs (`28.7-35.8 us`, **0** PyTorch wins)
  - Variable-length listwise `Self-Attn` & `PMA Cross-Attn` (A100-40GB; [results](bench/ml/results_a100_listwise_attn.json)): **1.22x-1.87x** faster than PyTorch 2.8 Manual CUDAGraph (**1.24x-1.97x** vs Eager) across all 8 configs (**0** PyTorch wins)
  - End-to-end 4-kernel RecSys ranking pipeline (`PLE` + `DCN-V2` + `Listwise Attn` + `8-task BCE` in 1 CUDA Graph; [results](bench/ml/results_a100_recsys_e2e.json)): **86.2 us** serving (`B=16`, up to **1.50M req/s** / **29.9M cands/s** at `B=256`, **1.28x-1.49x** vs PT CG / **3.55x-6.76x** vs Eager) and **534.6-856.1 us** training (**1.00x-1.20x** vs PT CG / **2.99x-4.49x** vs Eager)
  - Fused multi-table jagged `EmbeddingBag` + sparse Adagrad (A100-40GB; [results](bench/ml/results_a100_recsys_sparse_emb.json)): **3.46x-15.71x** faster than PyTorch 2.8 Manual CUDAGraph (**5.42x-58.01x** vs Eager) across all 7 configs (`20.9-59.0 us` `T=26/64` `BF16` fwd, **0** PyTorch wins)
  - Fused multi-task `MMoE` softmax gate + combine (A100-40GB; [results](bench/ml/results_a100_recsys_mmoe.json)): **1.18x-3.51x** faster than PyTorch 2.8 Manual CUDAGraph (**1.32x-3.59x** vs Eager) across all 8 configs (`63.2-73.7 us` fwd, `173.5-212.0 us` train, **0** PyTorch wins)
  - Full-stack 6-kernel RecSys pipeline (`T=26 EmbeddingBag` + `PLE` + `2L DCN-V2` + `Listwise Attn` + `8x6 MMoE` + `8-task BCE` in 1 CUDA Graph; [results](bench/ml/results_a100_recsys_fullstack.json)): **145.4 us** serving (`B=16`, up to **605k req/s** at `B=256`, **1.73x-1.98x** vs PT CG / **3.99x-11.57x** vs Eager) and **1.20-1.97 ms** training (**2.72x-4.23x** vs PT CG / **6.07x-8.77x** vs Eager, **0** PyTorch wins)
- **CPU LLM serving & training:**
  - **1.07x-2.70x** faster single-stream Llama-3 serving than PyTorch on CPU (`BF16`, `Q8_VNNI`, `Q4_G32` at **70.0 tok/s**)
  - Up to **1.95x** faster `B=4` batched Llama-3 serving than PyTorch on CPU
  - **1.08x-4.27x** faster GGUF decode/prefill than `llama.cpp` (`Q4_0` at ~half RSS)
  - **3.01x** faster MiniGPT training on CPU
  - **2.79x** faster GPT-2 decode on CPU
- **Pure models to PTX, Metal & Vulkan:**
  - `nn`, higher-order `autograd`, GPT-2/Llama-3/Qwen, LoRA/QLoRA, `.safetensors`, DDP/FSDP/TP4, and Metal/Vulkan compute.
  - Direct PTX 7.x `deftile` GPU kernels (**83** PTX modules / **445** zero-spill kernels on `sm_80`/`sm_90`) with zero LLVM or CUDA SDK.
- **Machine-checked GPU safety:**
  - **352 proofs** (**209** extracted + **143** hand-modeled, **0 `sorry`**; [Verification](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates)).
  - Static SIMT barrier/bank-conflict checks and `:donate` linear buffer ownership.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-1-light.svg"><img src="docs/assets/bench/ml-a100-1-light.svg" alt="Alien-ML A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-2-light.svg"><img src="docs/assets/bench/ml-a100-2-light.svg" alt="Alien-ML A100-80GB: Prefill S=512 (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-3-light.svg"><img src="docs/assets/bench/ml-a100-3-light.svg" alt="Alien-ML A100-80GB: Batched Decode B=8 (ms/step)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-4-light.svg"><img src="docs/assets/bench/ml-a100-4-light.svg" alt="Alien-ML 4xA100: Multi-GPU TP and FSDP Training (ms)" width="390"></picture>
</p>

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

**Deep links:** [60-Second Quickstart](docs/ML-GUIDE.md#60-second-quickstart) · [PyTorch Developers](docs/ML-GUIDE.md#track-1-for-pytorch-developers) · [GPU Kernel Hackers](docs/ML-GUIDE.md#track-2-for-gpu-kernel-hackers) ·
[Distributed Training](docs/ML-GUIDE.md#track-3-for-distributed-systems-engineers) · [Verification & Caught Bugs](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates) ·
[Quantized Inference](docs/ML-GUIDE.md#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) · [CPU ANN](docs/ML-ANN.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-banner-light.svg">
    <img src="docs/assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

## 5. Database (AlienDB)

**AlienDB (`lib/db/`, 63 modules, 39,365 LOC: 27 core/lite + 36 opt-in)** scales from a zero-runtime embedded library (**82.75 KiB** gzip lite `wasm32`, `84,741 B` gz / `200,607 B` raw, `16`-page `1.0 MiB` startup, `3.97x` smaller than `sql.js`; or **200.2 KiB** gzip arm64 C-ABI) to multi-process `ALNR` TCP/mTLS clusters with 2PC, quorum replication, rolling membership, and HA Raft.
It executes **AlienQL (AQL)** natively over B+Tree, 4 KiB pager, columnar, HNSW, BM25, and `JSONB`/GIN storage (SQL is render-only for export).

- **Transactional, cluster & bulk-ingest throughput ([full tables](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)):**
  - **14,323 TPS** durable TPCB with `fsync` (**1.6x-1.7x** PostgreSQL 17.2)
  - **262.9k** async point ops/s on an 8-shard cluster (quiet-window ALNR)
  - **6,330** `fsync` 2PC transfers/s on an 8-shard cluster (**4,604** ops/s on 2x3 quorum)
  - **3.72x** faster 10M-row WAL-logged load than RocksDB (**2,897** vs `10,770 ms`)
  - **1.40x** faster 10M-row no-WAL bulk ingest than LMDB (**2,119** vs `2,964 ms`, durable at `fdatasync` checkpoints)
  - **8.3x-17.2x** faster embedded PK lookups than LMDB/SQLite/RocksDB
  - **7.7x** faster 1M columnar aggregation than DuckDB
  - **55x** faster BM25 full-text search than FTS5
  - **1.39x** faster vector search than `hnswlib`
  - **2.2x** faster `JSONB` queries than SQLite
  - **176x** (Node) / **174x** (Bun) faster Wasm PK lookups than `sql.js`
  - **4.46x** (Node) / **4.42x** (Bun) faster 100-row Wasm WAL commit persist than a `sql.js` export (`44.7x` fewer bytes)
  - **8.7x-13.2x** faster Wasm WAL cold reloads from `ADBW` v3 binary snapshots
- **Machine-checked safety & crash resilience:**
  - **434 public proofs**, **0 `sorry`**:
    - **356** sealed Lean 4.36.0 model theorems ([`AlienDbSafety.lean`](bench/verify/db/AlienDbSafety.lean))
    - **68** theorems over real `alien-lean`-extracted library code across 11 shipped modules, with a zero-drift extraction gate ([`AlienDbExtractedProof.lean`](bench/verify/db/AlienDbExtractedProof.lean))
    - **10** `--verify` contracts
  - Covers MVCC/SI, WAL, 2PC, Cahill SSI, PITR, shard splits, group commit, quorum, optimizer, branch merges, Wasm WAL, live HTAP deltas, online vacuum, distributed joins, change streams, and encrypted backups.
  - **12,100** chaos-swarm trials (zero lingering processes, real `strace` `EIO`/`ENOSPC`/`kill` faults, plus live `kill -9` Raft/2PC/Jepsen runs)
  - **4,000+** fuzz seeds
  - **62/62** CI test suites (`make test-db`)
- **Engine capabilities:**
  - Cost-based `aql_opt` query optimizer
  - Live Zero-ETL HTAP into AlienDW (**309 us** 100-mut apply, **5.04 ms** E2E / **47.4x** faster than full rebuild; **2.87 ms** 4-shard 50k E2E)
  - Online vacuum (**78.7%** smaller file after deleting 80% of rows)
  - Copy-on-write `branch` forks with time travel and 3-way merge
  - Encrypted backups via ChaCha20-Poly1305 or AES-256-GCM-SIV (**~150 MB/s**)
  - HNSW/SQ8 vector search, BM25 full-text, and `JSONB`/GIN indexing
  - Exactly-once multi-shard change streams (**132 us** p50, **702 us** p99, **51,668 events/s**)
- **Built for anything from mobile apps to web-scale services:**
  - **Mobile & browser core (27-module lite profile, crash-safe browser Wasm WAL):**
    - **82.75 KiB** gzip `wasm32` (`84,741 B` gz / `200,607 B` raw, `16`-page `1.0 MiB` startup, `3.97x` smaller than `sql.js`) via native `--wasm-strip` (zero JS glue)
    - **200.2 KiB** gzip arm64 C-ABI
  - **Opt-in extensions:** **36** modular extensions (`embed_wasm_wal`, `pager_vacuum`, `dw_htap_delta`, `dw_dist_htap`, `backup_enc`, `acr_dist_aql_join`, `acr_dist_stream`, `ai_memory`, `jsonb_gin`, `aql_multi`).
  - **Web-scale clusters:** Sharded `ALNR` TCP/mTLS with 2PC, Raft, rolling membership, online split/merge, distributed AQL (**6,085 q/s** copart agg, **6,885 q/s** SIDX range, **430 q/s** BJOIN on 8 shards), and live change streams.
  - **Dogfooded apps:** [`examples/db/`](examples/db/README.md) ships an AlienWeb notes service (on-disk `pager_schema` rows, live reactive stats, encrypted backups) and an offline-first Wasm ledger for Node and Bun, both run in CI.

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
  - **Pager 10M rows / 16 MiB (WAL-logged load):** AlienDB **2,897 ms** vs RocksDB `10,770 ms`
  - **Pager 10M rows / 16 MiB (no-WAL load):** AlienDB **2,119 ms** (opt-in no-WAL) vs LMDB `2,964 ms` (`MDB_NOSYNC`, 9 paired rounds, all 9 won)
- **Vector, Full-Text & JSONB**
  - **HNSW (10k x 128-d top-10):** AlienDB **23,528 QPS** vs `hnswlib` `16,866 QPS`
  - **BM25 (1-term top-10, 20k docs):** AlienDB **312,379 QPS** vs SQLite3 FTS5 `5,682 QPS`
  - **JSONB GIN `@>` (10k docs, general):** AlienDB **734 ns** vs SQLite3 `1,636 ns` (`json_tree`)
  - **JSONB GIN `@>` (10k docs, composite):** AlienDB **341 ns** vs SQLite3 `508 ns`
  - **JSONB path-expression equality (10k docs):** AlienDB **317 ns** vs SQLite3 3.54.1 `705 ns`
- **Distributed RPC & Edge `wasm32`**
  - **`ALNR` RPC TPCB (16 clients, `fdatasync`):** AlienDB **14,323 TPS** vs PostgreSQL 17.2 `8,992` (PL/pgSQL) / `8,358` (SQL)
  - **`wasm32` 50k PK lookups (Node 24, 16 MiB nursery):** AlienDB **2.83 ms** vs `sql.js` `499.23 ms` (`176x`)

*Identical datasets, 3- to 9-run medians. Other honest tradeoffs: the no-WAL mode is durable only at checkpoints (like LMDB with `MDB_NOSYNC`), the inline mmap modes use `618-621 MiB` VmHWM vs `168 MiB` for the pool, and with the 4 MiB Wasm nursery the Node packed build trails `sql.js` (`16.39` vs `9.54 ms`) (see the User Guide).*

</details>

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

**Deep links:** [60-Second Quickstart](docs/ALIEN-DB-GUIDE.md#1-60-second-quickstart) · [Schema & Query DSL](docs/ALIEN-DB-GUIDE.md#3-schema--query-dsl-dbdsl) ·
[MVCC & Durability](docs/ALIEN-DB-GUIDE.md#5-durability-tiers-wal-checkpoints--crash-recovery-dbstorage-dbwal) ·
[Distributed Clusters](docs/ALIEN-DB-GUIDE.md#7-distributed-clusters-multi-process-alnr-tcp-raft--change-streams-dbacr_dist_alnr-dbacr_raft_tcp) ·
[AlienQL Engine](docs/ALIEN-DB-GUIDE.md#8-alienql-aql-query-engine-distributed-aql--sql-rendering) · [Embedded Mobile C-ABI](docs/ALIEN-DB-GUIDE.md#9-embedded-mobile--c-abi---lib-for-ios-macos-android-linux) ·
[Full DB Benchmarks](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-dw-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-dw-banner-light.svg">
    <img src="docs/assets/alien-dw-banner-light.svg" alt="AlienDW: Columnar Lakehouse, AlienQL and GPU OLAP" width="440">
  </picture>
</p>

## 6. Data Warehouse (AlienDW)

**AlienDW (`lib/dw/`)** is an **AlienQL (`AQL`)-only** columnar lakehouse (`ALNDW1`/`ALNDWC1`) with staged & vectorized queries, disk-spilling external operators, and statically verified Alien PTX/CUDA kernels for GPU OLAP, columnar decoding, and dense and jagged tensor preprocessing.
It integrates natively with zero-C direct-on-disk `io_uring` Parquet pushdown, Arrow/Iceberg v2, live AlienDB HTAP delta-stripes, and zero-copy 8xA100 GPU VRAM feature-store handoff into Alien-ML DDP.

- **End-to-end CPU & 8xA100 GPU analytics ([full results](docs/ALIEN-DW-GUIDE.md#scale-out-alienql-direct-on-parquet-io_uring-streaming-spill--8x-a100-gpu-benchmarks)):**
  - Full 22-query TPC-H SF1 in **489 ms** (**2.57x** faster than DuckDB `1,258 ms` and **1.35x** faster than DataFusion `660 ms`)
  - ClickBench 1M in **0.003-0.95 ms** (up to **60x** faster than ClickHouse)
  - **2.0x-56x** faster Core 1M OLAP queries (**9.33 ms** ASOF vs DuckDB `187.7 ms`, **0.87 ms** Top-20 T=8 vs DuckDB `5.10 ms`)
  - Direct-on-disk `io_uring` Parquet predicate and projection pushdown (**20.50 ms** 6M-row Snappy group-by vs DuckDB `24.84 ms`)
  - Out-of-core disk-spilling HashAgg in **2.4x** less RAM than DuckDB without OOM
  - **10B-row (480 GB)** 8xA100 GPU analytics in **1.98 s** (**5.06B rows/s**) with zero-copy GPU VRAM handoff into Alien-ML
- **Verified optimizer & lakehouse:**
  - **150** public (**159** total) [Lean 4 optimizer proofs](bench/verify/dw/DwOptProofs.lean) covering query rewrites, pruning, storage, GPU slab alignment, bit-unpack straddling, and jagged CSR bounds
  - **2,500** 4-oracle DuckDB fuzz trials
  - **33** core test suites (**88** multi-mode & AArch64 package checks + `test-dw-stream` ALDW C ABI suite)
- **Clean AQL perimeter, `<85 KiB` edge Wasm & open-format interop:**
  - `alien-dw` CLI/REPL, `ALNR`/HTTP AQL server, SQL export-only rendering, W^X UDF JIT, and multimodal BM25 + HNSW + TSDB
  - **Compact stripped deployment profiles:**
    - **`83.2 KiB` raw / `38.5 KiB` gz** `AlienDW-Lite` Wasm (`--wasm-strip`, **>420x** smaller than ~35 MiB DuckDB-Wasm)
    - **`1.64 MiB` raw / `663 KiB` gz** full Wasm binary (`--wasm-strip`)
    - **`154 KiB`** AArch64 C-ABI library (`alndw_lite.o`) and **`7.20 MiB` raw / `2.14 MiB` gz** standalone `alien-dw` CLI
  - Bidirectional Parquet, Arrow, Iceberg v2, and pure zero-C Nimble-compatible columnar/jagged stream interop, plus single-slab GPU batch export, async ALDW streaming C ABI, and **26** verified PTX kernels

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-1-light.svg"><img src="docs/assets/bench/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-2-light.svg"><img src="docs/assets/bench/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-3-light.svg"><img src="docs/assets/bench/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/dw-4-light.svg"><img src="docs/assets/bench/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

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

**AlienOS (`lib/os*.aln`, 133 modules)** is an early-stage, three-layer capability microkernel and SDK aiming to become the world's fastest, most secure operating system: freestanding **Layer-0** `Alien-S`, **Layer-1** hardware MMU/IOMMU domains, and **Layer-2** MIR-verified SIPs under `--strict-unpriv`.

- **End-to-end KVM density, IPC & Ring-0 kernel speed ([Ring-0 KVM](bench/alien_os/kvm/README.md) · [density](bench/alien_os/density/README.md)):**
  - Launches **1,000** isolated KVM domains in **23.7 ms** (**6.18x** faster than Linux `146.1 ms`)
  - **203.5 us** warm KVM reset (**1.96x** `posix_spawn`, **7.40x** `unshare`)
  - Hardware-isolated CR3+PCID IPC **10.1x** faster than Linux
  - Ring-0 `/dev/kvm` syscalls and SMP/`virtio-net` paths up to **8.4%** faster than bare-metal GCC `-O3`
  - Typed Alien-S HW-HAL leaves beat or track fair C11 `-O3`: **38.22 ns** NVMe 4K QD1 (**1.15x** vs `43.90 ns`), **0.26 us** ACPI 8-table walk (**1.19x** vs `0.31 us`), **1.75 ns** TimePage seqlock (`1.69 ns` C11), and **13.05 us** FDT 64 KiB (`10.80 us` SWAR C11; [HAL JSON](bench/alien_os/alienhal_results.json))
  - Compact ACR domains use **1.83x-3.39x** less memory than Go (Go still leads 4-worker full-batch sweeps)
- **Zero ambient authority & portable Wasm32 kernel:**
  - Apps compile under `--caps none` with explicit typed capabilities (`DirCap`, `FileCap`, linear IPC frames)
  - Runs identically across the reference kernel, scoped POSIX adapter, and a **384 KiB** (**149 KiB** gz, **1 MiB** initial memory) zero-import Wasm32 browser kernel
- **Formally verified & hardened:**
  - **2,175 public (2,437 total)** Init-only Lean 4.36.0 AlienOS proofs (`0 sorry`)
  - **215** public (**389** total) Layer-0 microkernel proofs ([Formal Proofs](docs/ALIEN-OS-FORMAL.md)) and **227** public (**258** total) extracted S1, unified_x64, and SMP proofs ([Extracted & SMP Proofs](docs/ALIEN-OS-FORMAL-EXTRACT.md))
  - **1,674** public decision-kernel and wrapper state-machine proofs across AlienFS, Boot, HW-HAL, Desktop, and AlienNet
  - **106** extracted Layer-0 declarations (**0 `sorry`**)
  - **1,668** negative MIR exploit tests (`1,055` x86-64 + `613` AArch64)
  - **200k-step** differential fuzzer

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-1-light.svg"><img src="docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-3-light.svg"><img src="docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-1-light.svg"><img src="docs/assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-3-light.svg"><img src="docs/assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
</p>

**Start here:** **[Live Wasm Microkernel](https://alienlang.github.io/alien/os/)** · **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** · **[x86-64 KVM Boot](docs/ALIEN-OS-BOOT.md)** · **[SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md)** · **[Lean 4 Proofs](docs/ALIEN-OS-FORMAL.md)** · **[Design](docs/ALIEN-OS-DESIGN.md)**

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
use os as os;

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
It runs across **AlienOS**, native CLI/desktop hosts, **AlienTouch** shared UI, and zero-server `wasm32-web` embedding with zero `!dyn` closures and zero ambient authority.

- **End-to-end rendering, cold load & tab isolation ([full benchmarks](bench/browser/README.md)):**
  - **98 us** full-fidelity 720p page render (**10,204 FPS**: **2.27x** C11 `-O3`, **2.85x** Rust `-O3`, **13.5x** Bun JSC, **16.6x** Node V8)
  - **9 us** dirty-tile repaint (**111,111 FPS**: **1.22x** faster than C11/Rust flat `11 us`, **3.33x-23.7x** faster than full-fidelity C11/Rust/Bun/Node)
  - **191 us** cold `.amlb` v2 first frame (**3.02x** faster than HTML5+CSS4) & **1 us** `AMLP1` patch+relayout (`10 us` E2E)
  - **12.8x** faster AML parse+audit (`35 us` `.amlb` vs `449 us` Legacy HTML5+CSS4; `.aml` text `414 us`) and **27 us** 2D Grid layout
  - **3.27 ms** live QUIC HTTP/3 fetch-to-pixel (`3,083 us` H3 + `191 us` frame)
  - **7 us** idle-slot AlienOS `os_ref` 20-domain tab recycle (0 queued frames) and **91 us** loaded-queue drained recycle (2 queued outbound IPC frames, `2.02x` faster via cap-table identity reuse & empty-queue short-circuiting; C11 `125 us` / Rust `378 us` / Bun `124 us` / Node `509 us` measure OS process/VM teardown)
  - Sandboxed `AMLV1` (`57 ns`, **5.21x** V8 & **8.42x** JSC) and Legacy JS `JBC` (`70 ns`, **4.24x** V8 & **6.86x** JSC; **3,000x** over `210 us` AST) both beating Node V8 (`297 ns`) & Bun JSC (`480 ns`)
- **Real-world web engine, HiDPI TrueType typography & multi-tab shell:**
  - Forgiving HTML5 + CSS4 (`display: grid`, flexbox, `min()`/`max()`/`clamp()`, `transform`, `<progress>`/`<meter>`, external `<link rel="stylesheet">`, `margin: 0 auto`, shadows, gradients, `opacity`) + inline `<svg>` / `<img>` (PNG/GIF/WebP/BMP/SVG) + interactive `<form>`/`<input>` + fuel-metered JS DOM engine (`Promise`, `Map`/`Set`, `Object.entries`/`assign`, `insertBefore`, `JSON`, `Array`/`String` methods, event handlers) + native zero-WebView AlienTouch iOS/Android app (`examples/alien_browser/mobile/`, direct `arm64` Mach-O `35,922 B` / `14,290 B` gz9, `-22.7%` smaller than Apple Clang `-O2` `46,464 B`, `lint-a11y = 0`).
  - Native Retina HiDPI anti-aliased TrueType rendering (`sans`, `bold`, `mono`), Unicode 16.0.0 BiDi, PNG/JPEG/GIF/WebP/SVG/PDF codecs, decompression-bomb-safe RFC 7932 `br` (Brotli) / `zstd` / `gzip` / `deflate`, BM25 Omnibox, AlienFS `AOSOPFS1` crash-atomic A/B OPFS/IDB persistence, 4-peer Merkle storage sync, opt-in lazy Reader AI, read-only DevTools, Fetch CORS/CORP, W3C SRI `sha256`, CSP3, partitioned storage, and DNS-rebind IP-pinned TLS 1.3 / HTTP/2 / HTTP/3 networking.
  - Zero-import in-tab Wasm32 byte-slice sandbox (`CAP_WASM`) and bidirectional `AML <-> AlienTouch` UI bridge.
- **Formally verified, fuzz-hardened & live zero-import Wasm32 browser:**
  - **543** public / **564** total Lean 4.36.0 `0 sorry` theorems (`57` extracted from `verify_sec.aln` + `486` public / `507` total in [`verify_sec_theorems.lean`](lib/browser/verify_sec_theorems.lean))
  - **934** adversarial security assertions (`-O2` and `-O1 --check-contracts`)
  - **8.0M** hostile + differential fuzz trials
  - **82-page** offline corpus (authored V14 fixtures + real-world captures)
  - **19** unified E2E gates
  - [Live URL-loading Retina Wasm32 browser](https://alienlang.github.io/alien/browser/) (**`2.23 MiB` / `887.1 KiB` gz9** sub-900 KiB Lean Web cold boot, **`-57.7%` cold gz** vs Full, with `0` cold JS & `0` cold media fetches; iOS 27.0 iPhone 18 Pro Simulator Mobile Safari localhost smoke run `?v=14.0`: `42 ms` cold / `3 ms` warm boot, `19 ms` lazy JS boot, `27 ms` render) and **`439.6 KiB`** (`179.7 KiB` gz9, `11.7x` gz smaller than `5.28 MiB` / `2.05 MiB` gz9 47-export Full) Ultra-Slim Core (`6` stripped zero-import profiles in [`examples/alien_browser/`](examples/alien_browser/README.md))

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-1-light.svg"><img src="docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-2-light.svg"><img src="docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-3-light.svg"><img src="docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/browser/browser-4-light.svg"><img src="docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactivity" width="390"></picture>
</p>

**Start here:** **[Live Wasm Browser](https://alienlang.github.io/alien/browser/)** · **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md)** · **[Demos & Source](examples/alien_browser/README.md)**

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
- **[AlienDB Mobile User Guide](docs/ALIEN-DB-MOBILE-GUIDE.md):** Local-first mobile & Web OPFS database (`lib/db_mobile/`, 38 pure modules; `ext/db_mobile/`), instant BM25/vector search vs SQLite3 FTS5, Merkle LWW sync, and 27 public / 121 total Lean 4 proofs.
- **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md):** Native HTTP/1.1, TLS 1.3 + HTTP/2, `ALNR` v1 RPC, `SafeHtml`, WebSockets/SSE, `wasm32` RPC, and live CDC.
- **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md):** Compile-time MVC (`lib/mvc/`, 58 modules) across Web, AlienTouch, Desktop, and AlienOS (143 Lean proofs).
- **[AlienTouch Guide](docs/TOUCH.md):** Native iOS UIKit, Android View, and Web/PWA UI (`lib/touch/`), `AMBC v1` hot reload, AOT, and [`AlienPic`](examples/alienpic/README.md).
- **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md):** Capability-isolated AML & Legacy browser (`lib/browser/`, 66 modules; [Design](docs/ALIEN-BROWSER-DESIGN.md)), AlienFS OPFS A/B persistence, ADML v1 WAL & ADMC v1 Merkle sync, BM25 Omnibox, sub-900 KiB 3-tier lazy Wasm32 (`887 KiB` cold gz), CORS/SRI, pinned TLS 1.3 pool, and 543 Lean proofs.
- **[Alien-ML User Guide](docs/ML-GUIDE.md):** Pure `nn`/`autograd`, direct PTX 7.x & `deftile` GPU kernels, DDP/FSDP/TP training, quantized serving, and 352 proofs.
- **[AlienDW User Guide](docs/ALIEN-DW-GUIDE.md):** AlienQL lakehouse (`lib/dw/`), `io_uring` Parquet, `AlienDW-Lite` Wasm, GPU kernels, and Lean proofs.
- **[AlienOS App API & SDK](docs/ALIEN-OS-API.md):** Capability OS SDK (`--caps none`), [KVM boot](docs/ALIEN-OS-BOOT.md), [SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md), [215 Lean proofs](docs/ALIEN-OS-FORMAL.md), [Design](docs/ALIEN-OS-DESIGN.md).

**Verification, Security & Internals**
- **[Verified Privacy Guide](docs/ALIEN-PRIVACY-GUIDE.md):** Progressive L0-L4 privacy policies, durable erasure, consent withdrawal, and extracted Lean 4 certificates.
- **[Verification & Security](docs/verification-and-security.md):** Plain-English formal verification, caught bugs, `--verify-native`, Lean 4 extraction, capabilities, and sandboxes.
- **[Cryptography](docs/CRYPTOGRAPHY.md):** Zero-dependency `crypto` (FIPS 203 ML-KEM, FIPS 204 ML-DSA, FIPS 205 SLH-DSA, TLS 1.3, X.509, `SecretSlot`) and misuse-resistant [`crypto_safe`](docs/CRYPTOGRAPHY.md#misuse-resistant-by-construction-crypto_safe).
  - Verified with Lean 4 proofs, OpenSSL differential checks, and CT-taint analysis; not yet externally audited or FIPS 140-3 validated ([Audit Scope](docs/CRYPTO-AUDIT-SCOPE.md)).
- **[Multi-Target & C-ABI](docs/MULTI-TARGET.md):** All 10 native & Wasm targets (`ELF64`, `Mach-O 64`, `COFF64`, `.wasm`/WASI), FFI v2, C99 headers, XCFrameworks, and AARs.
- **[Benchmarks & Charts](docs/benchmarks.md):** Auto-updated 7-language, 6-language concurrency, Alien-ML, stack, verification, token, and binary-footprint benchmarks.
- **[Debug Info (`-g`)](docs/DEBUG-INFO.md):** DWARF 4 line tables, statement lines, CFI unwind tables, formal parameters, and `.symtab` for `gdb`/`perf`.
- **[Compiler Internals](docs/internals.md):** 195-module compiler (`175` core + `20` ACR), [AIR Spec](docs/AIR.md), `-O1`/`-O2` passes, adaptive GC, Alien-S runtime, and known issues.

---

## Repository Layout

- [`src/`](src/): 195 Stage-0 compiler sources (`175` core + `20` ACR `xa_acr_*.aln`) + assembled [`xa_compiler_all.aln`](src/xa_compiler_all.aln).
  - Frontend, AIR, Alien-S runtime/PAL, object writers, x86-64/AArch64/`wasm32` backends, and stdlib.
- [`tools/`](tools/): 15 self-hosted native tools (`alien`, `alien-link`, `alien-opt`, `alien-lean`, `alien-verify`, `alien-fmt`, `alien-ir-verify`, `alien-render`).
  - Plus `alien-eval`, `alien-air-eval`, `alien-fuzz`, `alien-test`, `alien-run`, `alien-runner`, `alien-mvc`.
  - Also holds [`tools/scripts/`](tools/scripts/), [`tools/aln/`](tools/aln/README.md), sharded tool sources, [`tools/ci/`](tools/ci/), and the C11 bootstrapper ([`tools/bootstrap/`](tools/bootstrap/)).
- [`lib/`](lib/): Core libraries ([`macros.aln`](lib/macros.aln), [`result.aln`](lib/result.aln), [`result_io.aln`](lib/result_io.aln)) and 53 ACR modules (`lib/acr_*.aln`).
  - [`lib/`](lib/README.md) (`1,600+` `.aln` modules): [`db/`](lib/db/), [`db_mobile/`](lib/db_mobile/), [`web/`](lib/web/), [`mvc/`](lib/mvc/), [`touch/`](lib/touch/), [`ml/`](lib/ml/), [`ml_mobile/`](lib/ml_mobile/), [`audio_rt/`](lib/audio_rt/), [`dw/`](lib/dw/), [`browser/`](lib/browser/), [`privacy/`](lib/privacy/).
- [`ext/`](ext/): Native and web host runtime adapters for Alien-ML (`ext/ml/`, `ext/ml_mobile/`), AlienTouch (`ext/touch/`), AlienDB Mobile (`ext/db_mobile/`), and real-time audio (`ext/audio_rt/`, [`ext/audio_rt/web/`](ext/audio_rt/web/README.md)).
- [`examples/`](examples/): 6 core demos (`make examples`), 17 Alien-ML, 11 AlienTouch, AlienWeb, AlienOS (`examples/alien_os/`), and real-time audio ([`examples/audio_rt/`](examples/audio_rt/README.md)).
  - Plus AlienBrowser ([`examples/alien_browser/`](examples/alien_browser/README.md)) and [`AlienPic`](examples/alienpic/README.md) (`examples/alienpic/`).
- [`docs/`](docs/): Stack guides, references, architecture specs, benchmark SVG/GIF assets ([`docs/assets/`](docs/assets/)), and rendered views ([`docs/rendered/`](docs/rendered/)).
- [`bench/`](bench/): 7-language Mini-Alien (`make bench`), 6-language ACR concurrency (`bench/acr/`), and proof suites (`bench/verify/`).
  - Stack suites: `bench/db/`, `bench/db_mobile/`, `bench/web/`, `bench/touch/`, `bench/media/`, `bench/ml/`, `bench/dw/`, `bench/alien_os/`, [`bench/browser/`](bench/browser/README.md), [`bench/audio_rt/`](bench/audio_rt/README.md).
- [`tests/`](tests/): 24-phase compiler/runtime suite (`tests/regress/`) and per-pillar test, fuzz, and chaos suites.
  - Subsystem suites including `tests/{acr,audio_rt,browser,compiler,crypto,db,db_mobile,dw,media,ml,ml_mobile,multi_target,mvc,touch,web}/`.
- [`AGENTS.md`](AGENTS.md): Compiler invariants, coding best practices, file/function size caps, documentation routing, and review policy.
