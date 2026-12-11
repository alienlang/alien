<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lockup-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lockup-light.svg">
    <img alt="Alien (Agent Language: Immutable, Effect-safe, Native)" src="docs/assets/alien-lockup-light.svg" width="520">
  </picture>
</p>

# The Alien Stack

**Our mission is to unlock extreme performance and efficiency across the software ecosystem while improving verifiability and trust.**

Alien is one pure, native, formally verifiable language across systems, databases, web, mobile, browser, ML, analytics, and operating systems.
Its simple syntax lets AI agents write succinct, fast-compiling code without sacrificing readability for human reviewers, who can read Alien code rendered in their favorite syntax (see [examples](docs/rendered)).
Its immutable defaults enable automatic extraction of [Lean](https://lean-lang.org/)-style contracts to machine-check memory safety, races, overflow, injection, and invariants across **every input** with zero unproven gaps.

> Learn **[Why Formal Verification?](docs/verification-and-security.md#why-formal-verification-and-why-lean-4)** and inspect **[real bugs caught in this repo](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**.

For updates follow [@yarivs](http://x.com/yarivs).

### The 9 Pillars at a Glance

Explore the Alien Stack at a glance: click any pillar icon or link below to jump straight to its code sample, benchmarks, and docs.

<!-- README-ICON-TABLE:START -->
<table>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#1-language"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-logo-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-logo.svg"><img src="docs/assets/alien-logo.svg" alt="1. Language" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#1-language">1. Language</a></strong> (<a href="docs/language-intro.md">Intro</a> · <a href="docs/language-guide.md">Guide</a> · <a href="docs/WHY-ALIEN-IS-FAST.md">Why It's Fast</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A pure, zero-libc native language for fast, provably correct code across 10 targets.<br>
      • <strong>9.2x-58.1x</strong> faster compiles (~40 ms), <strong>1.3x-5.6x</strong> faster than C/Rust, <strong>679.6k req/s</strong> HTTP/1.1, <strong>0</strong> static hazards.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#2-machine-learning-alien-ml"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-icon.svg"><img src="docs/assets/alien-ml-icon.svg" alt="2. Machine Learning (Alien-ML)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#2-machine-learning-alien-ml">2. Machine Learning (Alien-ML)</a></strong> (<a href="docs/ML-GUIDE.md">Guide</a> · <a href="docs/RECSYS.md">RecSys</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A unified ML stack with pure autodiff, direct PTX GPU kernels, and LLM serving.<br>
      • Up to <strong>4.18x</strong> PyTorch on A100 Llama-3, <strong>695x-14,590x</strong> faster graph compilation vs <code>torch.compile</code>, <strong>1.54x</strong> 8xA100 70B TP8, <strong>4.52x-6.03x</strong> faster live 70B &amp; <strong>3.95x-4.62x</strong> faster 235B MoE cold start vs vLLM/SGLang (<strong>#1</strong> on 37/38 live HTTP/SSE metrics per model, <strong>1.44x-2.97x</strong> faster <code>C=32</code> TTFT p50 &amp; <strong>11.0x-25.5x</strong> lower stall), <strong>508</strong> Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#3-mobile-alientouch"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-touch-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-touch-icon.svg"><img src="docs/assets/alien-touch-icon.svg" alt="3. Mobile (AlienTouch)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#3-mobile-alientouch">3. Mobile (AlienTouch)</a></strong> (<a href="docs/TOUCH.md">Guide</a> · <a href="docs/MEDIA-GUIDE.md">Media</a> · <a href="https://alienlang.github.io/alien/alienpic/">AlienPic Demo</a> · <a href="https://alienlang.github.io/alien/media/">Media Studio</a> · <a href="https://alienlang.github.io/alien/touch/">Wasm Demo</a> · <a href="docs/assets/touch-iteration-combined.gif">Touch GIF</a> · <a href="docs/assets/alien-media-showcase.gif">Media GIF</a>)<br>
      • A cross-platform native UI engine for 120 Hz iOS, Android, and Web apps.<br>
      • <strong>0.024 ms</strong> iOS / <strong>0.28 ms</strong> Android frames (343x/30x under 120 Hz), <strong>266x-4,613x</strong> faster live edits, <strong>475</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#4-games-aliengames"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-games-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-games-icon.svg"><img src="docs/assets/alien-games-icon.svg" alt="4. Games (AlienGames)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#4-games-aliengames">4. Games (AlienGames)</a></strong> (<a href="docs/ALIEN-GAMES-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/games/">Live Arcade</a> · <a href="docs/assets/alien-games-showcase.gif">Live GIF</a>)<br>
      • A pure, deterministic 2D &amp; 3D Wasm32 &amp; mobile game SDK with sub-frame live coding.<br>
      • <strong>1.26x</strong> JS &amp; <strong>1.52x</strong> Go on 6.5k-entity Wasm32 (both Node &amp; Bun), <strong>1.08x</strong> JS on 200-circle Node, <strong>26.0x</strong> smaller Wasm than Go, <strong>130</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#5-web-alienweb"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-icon.svg"><img src="docs/assets/alien-web-icon.svg" alt="5. Web (AlienWeb)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#5-web-alienweb">5. Web (AlienWeb)</a></strong> (<a href="docs/ALIEN-WEB-GUIDE.md">Web</a> · <a href="docs/ALIEN-MVC-GUIDE.md">MVC</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A zero-C, green-actor web stack and compile-time full-stack MVC framework.<br>
      • <strong>58.1k req/s</strong> full-stack SSR (11.6x Go, 1.71x Bun), <strong>169.5k req/s</strong> MVCC writes (1.16x Go), <strong>1.33x-4.21x</strong> TechEmpower vs Bun/Go, <strong>623.1k RPC/s</strong> (1.11x C), <strong>925</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#6-database-aliendb"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-icon.svg"><img src="docs/assets/alien-db-icon.svg" alt="6. Database (AlienDB)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#6-database-aliendb">6. Database (AlienDB)</a></strong> (<a href="docs/ALIEN-DB-GUIDE.md">Guide</a> · <a href="docs/ALIEN-DB-MOBILE-GUIDE.md">Mobile</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a> · <a href="docs/assets/alien-db-mobile-showcase.gif">Mobile GIF</a>)<br>
      • An embedded-to-distributed AlienQL database scaling from mobile apps to Raft clusters.<br>
      • <strong>14,323 TPS</strong> durable TPCB (1.6x-1.7x Postgres), <strong>3.72x</strong> RocksDB 10M WAL ingest, <strong>82.75 KiB</strong> Wasm (176x Node / 174x Bun PK lookups vs sql.js), <strong>434</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#7-data-warehouse-aliendw"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-warehouse-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-warehouse-icon.svg"><img src="docs/assets/alien-warehouse-icon.svg" alt="7. Data Warehouse (AlienDW)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#7-data-warehouse-aliendw">7. Data Warehouse (AlienDW)</a></strong> (<a href="docs/ALIEN-DW-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/playground/">Live Playground</a>)<br>
      • A columnar lakehouse and GPU OLAP engine with zero-C Parquet and edge Wasm.<br>
      • Faster 22-query TPC-H than DuckDB (<strong>489 ms</strong> vs 1,258 ms), up to <strong>60x</strong> ClickBench vs ClickHouse, <strong>10B-row</strong> 8xA100 GPU in 1.98 s, <strong>150</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#8-operating-system-alienos"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-os-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-os-icon.svg"><img src="docs/assets/alien-os-icon.svg" alt="8. Operating System (AlienOS)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#8-operating-system-alienos">8. Operating System (AlienOS)</a></strong> (<a href="docs/ALIEN-OS-DESKTOP-GUIDE.md">Desktop Guide</a> · <a href="docs/ALIEN-OS-WIRELESS-GUIDE.md">Wireless Guide</a> · <a href="docs/ALIEN-OS-API.md">API</a> · <a href="docs/ALIEN-OS-FORMAL.md">Formal</a> · <a href="https://alienlang.github.io/alien/desktop/">Live Desktop Demo</a> · <a href="https://alienlang.github.io/alien/os/">Live Microkernel</a> · <a href="docs/assets/alien-os-desktop-showcase.gif">Desktop GIF</a> · <a href="docs/assets/alien-os-wireless-showcase.gif">Wireless GIF</a>)<br>
      • An early-stage capability OS spanning microkernels, mobile, and desktop, aiming to be the fastest, most secure OS.<br>
      • <strong>1,000</strong> KVM domains in 23.7 ms (6.18x Linux), <strong>10.1x</strong> faster IPC than Linux, <strong>1.15x</strong> C11 NVMe HAL leaf, <strong>3,209</strong> public Lean proofs.
    </td>
  </tr>
  <tr>
    <td align="center" valign="middle" width="64">
      <a href="#9-browser-alienbrowser"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-browser-icon-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-browser-icon.svg"><img src="docs/assets/alien-browser-icon.svg" alt="9. Browser (AlienBrowser)" width="48" height="48"></picture></a>
    </td>
    <td valign="middle">
      <strong><a href="#9-browser-alienbrowser">9. Browser (AlienBrowser)</a></strong> (<a href="docs/ALIEN-BROWSER-GUIDE.md">Guide</a> · <a href="https://alienlang.github.io/alien/browser/">Live Wasm Demo</a> · <a href="docs/assets/alien-browser-showcase.gif">Live GIF</a>)<br>
      • An early-stage capability-isolated browser aiming to be the fastest, most secure browser.<br>
      • <strong>98 us</strong> 720p render (2.27x C11, 16.6x V8), <strong>191 us</strong> cold load (<strong>72/72</strong> cold &amp; <strong>71/72</strong> warm wins vs Apple WebKit on M4 Pro), <strong>395.8 KiB</strong> cold Wasm32, <strong>850</strong> public Lean proofs.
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
  - **218-module** compiler (**198** core + **20** ACR) targeting **[10 platforms](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant)** at a [Stage-2 == Stage-3 fixed point](docs/language-intro.md#quickstart) (compiles itself twice into byte-identical binaries).
- **Built-in Cryptography:**
  - Zero-dependency post-quantum stack (NIST FIPS 203 ML-KEM, FIPS 204 ML-DSA, FIPS 205 SLH-DSA, TLS 1.3, and `SecretSlot` non-moving key slabs) with **27** Lean 4 `0 sorry` proof files ([Cryptography](docs/CRYPTOGRAPHY.md)).
  - Faster than or at parity with OpenSSL 3.5.9 (up to **3.46x**) and Go 1.27.3 (up to **4.73x**) across PQC, ECC, AEAD, and hashes ([benchmarks](bench/crypto/README.md)).
  - **7,743 MB/s** 16 KiB RFC 8452 AES-256-GCM-SIV (**22.6x** faster than OpenSSL 3.5.9).
  - **4,344 MB/s** AES-128-GCM, **3,902 MB/s** AES-256-GCM, and **1,598 MB/s** ChaCha20-Poly1305.
  - Constant-time checked across x86-64 and AArch64 IR, MIR, and machine code, including user apps via `alien-ir-verify --ct-check-all` ([example](examples/crypto_ct_verified.aln)).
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

**Deep links:** [Language Intro](docs/language-intro.md) · [Language Guide](docs/language-guide.md) · [Why Alien Is Fast](docs/WHY-ALIEN-IS-FAST.md) · [10 Targets & FFI](docs/MULTI-TARGET.md#1-supported-targets--default-static-invariant) · [Concurrency & ACR](docs/concurrency-guide.md) ·
[Cryptography & Benchmarks](docs/CRYPTOGRAPHY.md) · [Why Verification & Caught Bugs](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification) · [All Benchmarks](docs/benchmarks.md) · [Compiler Internals](docs/internals.md)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-ml-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-ml-banner-light.svg">
    <img src="docs/assets/alien-ml-banner-light.svg" alt="Alien-ML: Pure Autodiff, Direct PTX GPU and LLM Serving" width="440">
  </picture>
</p>

## 2. Machine Learning (Alien-ML)

**Alien-ML (`lib/ml/`, 311 modules; `ext/ml/`)** unifies pure models, higher-order autodiff, direct PTX 7.x GPU kernels (zero LLVM/CUDA SDK), Metal/Vulkan compute, distributed training, and LLM serving with zero core bloat.

- **Single-GPU LLM & frontier FP4 inference (A100-80GB, full numerical parity):**
  - **1.03x-4.18x** faster Llama-3 1B/3B/8B than PyTorch `gpt-fast` across BF16, FP32, W8A16, and W4A16
  - **1.69x** faster real-weight `Gemma-4-31B` NVFP4 than PyTorch `CUDAGraph` at **1.95x** less VRAM ([results](bench/ml/results_msl_gemma4_31b_nvfp4_oss.json))
  - **2.06x** faster real-weight `GPT-OSS-120B` MXFP4 (`155.9 tok/s` `B=1`) than PyTorch + Triton ([results](bench/ml/results_msl_gpt_oss_120b_mxfp4_oss.json))
- **Multi-GPU 70B live serving, training & RL (4x/8xA100, 2xH100 NV18 & 4xB300):**
  - Live 2xH100 NV18 `sm_90a` vs PyTorch `2.11` (**0** PyTorch wins across all 14 serving/training configs): **1.15x-1.29x** faster 70B TP2 decode (`1,682 tok/s` FP8 `B=32`), **1.04x-1.22x** 8B FSDP2 training, and **665 TF** BF16 / **751 TF** FP8 FA3 ([results](bench/ml/results_msl_2xh100_sm90a_oss.json))
  - Live 4x NVIDIA B300 277 GiB `sm_103` + Grace aarch64 (native `tcgen05` FA4 `Br=256` ping-pong + 3-WG TMA-reduce bwd + NVLink-5 `multimem` + GQA-16 TC split-K) vs PyTorch `2.9` Inductor + CUDA Graphs + cuDNN `9.12` ([results](bench/ml/results_msl_4xgb300_blackwell_oss.json)):
    - **1.96x-2.02x** faster TP4 70B `BF16` decode (**3,135 tok/s** `B=32`), **1.35x-1.37x** faster TP4 405B `BF16` decode, and **1.46x** faster 8B DP4 training (`187.4` vs `274.1 ms`, `111` vs `175 GiB`)
    - **1.73x-2.79x** faster 70B and **1.28x-2.16x** faster 405B single-GPU NVFP4 serving (`405B` resident on one GPU; **1.34x** `B=8` decode, **1.18x** geomean across 38 scored cells, **21/38** wins, **15/15** serving wins)
    - PyTorch leads cuDNN `9.12` attention (`0.81x-0.85x` BF16 FA4 at `917-1,396 TF` vs `1,081-1,714 TF` `CUDNN_ATTENTION`; FP8 FA4 `1,478 TF` / `0.93x` unscored), ring-CP4 training (`0.77x-0.98x`), standalone `16-512 KiB` all-reduce (`0.90x-0.94x`), and `BF16` (`0.97x-1.00x`), `FP8` (`0.90x-0.99x`), and `NVFP4` `8192x28672` (`0.95x`) GEMMs (while Alien wins `NVFP4` `4096^3`/`8192^3` `1.06x`/`1.00x`, `MXFP4` `8192^3`/`8192x28672` `1.08x`/`1.03x` up to **7,908 TF**, and `M=1` `NVFP4` GEMV `1.26x`)
  - Live 4xA100 HTTP/SSE serving vs vLLM & SGLang ([70B AWQ](bench/ml/results_msl_4gpu_live_serving_oss.json) · [235B MoE](bench/ml/results_msl_4gpu_235b_live_serving_oss.json), **#1 on 37/38** metrics per model):
    - **4.52x-6.03x** faster 70B cold start (**20.6 s**, **49.3 GiB/GPU** footprint vs `70.3-71.4 GiB` baseline reservations) and **3.95x-4.62x** faster 235B cold start (**41.2 s**, **38.1 GiB/GPU** footprint vs `71.0-71.3 GiB`; warm JIT/compile caches across all engines)
    - **1.14x-1.52x** higher throughput across all `C=1/8/32` tiers (**78.0 / 314.0 / 353.9 tok/s** 235B; **56.1 / 278.5 / 277.4 tok/s** 70B), **1.02x-1.19x** lower `C=32` TPOT p50 (**61.2 ms** 235B; **76.1 ms** 70B), and **1.24x-1.45x** lower `C=32` E2EL
    - **1.46x-2.07x** faster `C=1/8` TTFT p50 (**263.1 / 270.9 ms** 235B; **380.3 / 375.0 ms** 70B), **1.44x-2.97x** faster `C=32` TTFT p50 (**2,848 ms** 235B; **2,752 ms** 70B), and **1.02x-1.13x** faster `C=32` TTFT p99 (**6,282 ms** 235B; **10,116 ms** 70B; 235B uses FCFS `mix-budget=192`, trading higher median TTFT than selectable `--pf-mode aged-srpf` for `#1` TTFT p99 and TPOT)
    - **11.0x-25.5x** lower `C=32` worst-request max ITL stall (**112.0 / 110.6 ms** p50; **36.5x / 63.4x** lower ITL p99.9 vs SGLang `4,092 / 7,043 ms`; SGLang leads only `C=32` raw ITL p99 at `75.4 / 77.8 ms` vs `109.9 / 107.7 ms` [`0.69x / 0.72x`], reflecting chunked-prefill mixed-step scheduling vs SGLang's `<1%` multi-second prefill stalls)
  - **1.54x** faster 8xA100 TP8 `BF16` Llama-3 70B (**557.8 tok/s** `B=32`; [results](bench/ml/results_8gpu_70b_oss.json))
  - **1.54x** faster 4xA100 70B lossless speculative decoding (**113.9 tok/s**; [results](bench/ml/results_msl_4gpu_70b_spec_oss.json))
  - **1.42x** faster 8xA100 FSDP8 pre-training ([results](bench/ml/results_8gpu_train_oss.json))
  - **1.27x** faster paired 500-step real-corpus `BF16` training (**3.17x** cold-to-500; [results](bench/ml/results_msl_real_weights_convergence_oss.json))
  - **2.40x** faster 8xA100 16K-128K Ring Attention context-parallel training ([results](bench/ml/results_msl_8gpu_cp_ring_oss.json))
  - **1.65x-1.67x** faster 8xA100 EP=8 Sparse MoE training ([results](bench/ml/results_msl_8gpu_ep8_moe_train_oss.json))
  - **1.59x** faster BF16-matched 4xA100 70B GRPO RL (**1.43x-1.47x** DPO) at **1.45x** less peak VRAM (**1.73x** QLoRA; [results](bench/ml/results_msl_4gpu_70b_grpo_oss.json))
  - **1.52x** faster 4xA100 70B Long-CoT Reasoning RL at **2.79x** less VRAM ([results](bench/ml/results_msl_4gpu_70b_reasoning_rl_oss.json))
- **End-to-end RecSys, tabular/GBDT & multimodal (A100/H100/B300 · [full 88-chart scorecard](docs/benchmarks.md#54-nvidia-a100-40gb-recsys--16-bit-sequence-op-benchmarks)):**
  - **145.4 us** 6-kernel (`605k req/s`, **1.73x-1.98x** serve / **2.72x-4.23x** train) and **218.0 us** 9-module HSTU+SwiGLU+AdamW (**1.82x-2.13x** serve / **1.35x-1.43x** train) RecSys pipelines ([6-kernel](bench/ml/results_a100_recsys_fullstack.json) · [9-module](bench/ml/results_a100_recsys_fullstack_v2.json))
  - **1.15x-2.78x** faster fused `B=4096` DLRM, **1.10x-1.22x** Jagged HSTU, **1.22x-1.33x** Sparse MoE, **1.17x** `ln_dwdb`, **1.13x-1.42x** interleaved DLRM/HSTU infer & HSTU train, and **8.69x-12.59x** faster sparse-Adagrad DLRM training vs best-of-6 PyTorch `torch.compile+CUDAGraph` (**0** PyTorch wins across all `43` cells, `43/43` faster in raw latency, `43/43` parity PASS; [results](bench/ml/results_a100_recsys.json))
  - **3.05x-218.22x** faster GPU GBDT training (oblivious, leaf-wise `48.2 ms/tree` at 5M rows, and `T=4/8` multi-task) and **11.60x-73.60x** faster 100-tree inference ([oblivious](bench/ml/results_a100_gbdt_oblivious.json) · [leaf-wise](bench/ml/results_a100_gbdt_hist_leafwise.json) · [multi-task](bench/ml/results_a100_gbdt_multitask.json))
  - **11.8x-22.2x** faster Whisper Large v3, **1.13x-1.82x** Qwen3-VL ViT, and **1.07x-1.29x** Flux.1-Schnell ([results](bench/ml/results_a100_multimodal_oss.json))
  - Fused RecSys (`HSTU`, `EmbeddingBag`, `MMoE`, `DCN-V2`), tabular (`PLE`/`Flash-NODE`), `QKV+RoPE`, `SwiGLU`, `AdamW`, FP8 quant, and norm kernels beat PyTorch 2.8 Manual CUDAGraph by **1.2x-15.7x** ([all kernel benchmarks](docs/benchmarks.md#55-multi-gpu-70b-live-serving-rl-speculative-decoding-sparse-moe-ep4ep8--multimodal-scorecards))
- **Graph compilation & cold-start speed vs PyTorch `torch.compile`:**
  - **14,590x** faster fused RMSNorm+GELU graph compile (**0.117 ms** vs PyTorch `torch.compile` `1,711 ms`, `29 -> 1` fused launch; [results](bench/ml/results.json))
  - **695x** faster first cold graph plan (**0.086 ms** vs PyTorch `59.6 ms`) and **1,686x** faster median graph plan (**0.031 ms** vs `52.8 ms`; **2,438x-2,500x** faster than `jax.jit` `71.9-73.0 ms` and **31.8x-50.6x** faster than ONNX Runtime `0.94-1.48 ms`, [CPU framework results](bench/ml/results_cpu_oss_frameworks.json))
  - **3.17x** faster A100 500-step real-corpus `BF16` training from cold start (`llama-6L-105M`: **6.90 s** total vs PyTorch `21.88 s`, where `torch.compile` warmup alone takes `10.37 s`; [results](bench/ml/results_msl_real_weights_convergence_oss.json))
  - **4.52x-6.03x** faster live 4xA100 70B cold start (**20.6 s** vs vLLM `92.9 s` / SGLang `124.0 s`) and **3.95x-4.62x** faster 235B MoE cold start (**41.2 s** vs `162.6-190.4 s`, warm JIT/compile caches)
- **CPU LLM serving & training:**
  - **1.07x-2.70x** faster single-stream Llama-3 serving than PyTorch (**70.0 tok/s** `Q4_G32`)
  - **1.08x-4.27x** faster GGUF inference than `llama.cpp` at roughly half the RAM
  - **3.01x** faster MiniGPT training on CPU
  - **2.79x** faster GPT-2 decode on CPU
- **Pure models to PTX, Metal & Vulkan + machine-checked safety:**
  - Pure `nn`, higher-order `autograd`, `.safetensors`, LoRA/QLoRA, DDP/FSDP/TP, Metal/Vulkan, and **1,380** direct zero-spill PTX kernels
  - **508** Lean 4 GPU/ML proofs (**209** extracted + **299** hand-modeled, **0 `sorry`**; [Verification](docs/ML-GUIDE.md#full-stack-verifiability-and-turnkey-proof-certificates))

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-1-light.svg"><img src="docs/assets/bench/ml-a100-1-light.svg" alt="Alien-ML A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-2-light.svg"><img src="docs/assets/bench/ml-a100-2-light.svg" alt="Alien-ML A100-80GB: Prefill S=512 (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-3-light.svg"><img src="docs/assets/bench/ml-a100-3-light.svg" alt="Alien-ML A100-80GB: Batched Decode B=8 (ms/step)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/ml-a100-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/ml-a100-4-light.svg"><img src="docs/assets/bench/ml-a100-4-light.svg" alt="Alien-ML 4xA100: Multi-GPU TP and FSDP Training (ms)" width="390"></picture>
</p>

**Start here:** **[Alien-ML User Guide](docs/ML-GUIDE.md)** · **[Alien-ML RecSys Guide](docs/RECSYS.md)**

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
[Distributed Training](docs/ML-GUIDE.md#track-3-for-distributed-systems-engineers) · [Verification & Caught Bugs](docs/ML-GUIDE.md#full-stack-verifiability-and-turnkey-proof-certificates) ·
[Quantized Inference](docs/ML-GUIDE.md#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) · [RecSys Guide](docs/RECSYS.md) · [CPU ANN](docs/ML-ANN.md)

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
  - **0.024 ms** gesture p50 (`24.3 us`, `0.24 ms` max, **343x** under the **8.33 ms** 120 Hz budget) with **0.00%** jank (vs `0.83%` SwiftUI)
  - **0.21 ms** 10K scroll frame time (`208.6 us` p50, `2.72 ms` max = **0.00%** 120 Hz jank)
  - **5.58 ms** live stateful edits (**266x** faster than `1.48 s` warm SwiftUI rebuild + install + launch, preserving zoom and likes)
- **Android 15 (`AlienPic` 10K-photo app on SDK 35, vs Android SDK):**
  - **203 ms** cold start (**3.64x** faster than native Android `738 ms`)
  - **56.1 MiB** peak RAM (**37.9%** less than native Android `90.3 MiB`)
  - **0.28 ms** gesture p50 (**30x** under the **8.33 ms** 120 Hz budget)
  - **0.45 ms** 10K scroll frame time
  - **1.3 ms** live stateful edits (**4,613x** faster than Android SDK at `5.91 s`, preserving zoom and likes)
  - **89.8 KB** zero-VM ARM64 native core (`171.3 KB` with all `AlienPic` AOT code)
- **Scale, tooling & formal safety:**
  - **64.54 KiB** (`66,090 B` gz9) cold Web/PWA UI shell (`30.03 KiB` AOT-only core, zero JS framework or bridge)
  - **0.46 ms** incremental edits even at **25,000 LOC** (**186.5x** faster than cold) with automatic state migration
  - One pure `--strict-types --caps none` codebase across iOS UIKit, Android Views, and Web/PWA (`wasm32`)
  - Built-in 120 Hz animations, flexbox/RTL, 10K `LazyList`, gestures, embedded `AlienDB Mobile` search/sync, and live DevTools with deterministic gesture replay
  - Opt-in on-device LLM (`ml_mobile`), vector search (`db_mobile`), pure zero-dependency image codecs & 3D LUT camera pipeline ([Mobile Media Guide](docs/MEDIA-GUIDE.md), [Live Media Studio](https://alienlang.github.io/alien/media/), `82` public / `169` total Lean 4 proofs), and real-time DSP (`audio_rt`) with **0 B** core UI bloat
  - **475** public (**504** total) zero-sorry Lean 4 proofs ([Quickstart & Shipping Guide](docs/TOUCH-QUICKSTART.md), [Architecture & Guide](docs/TOUCH.md), [Direct ARM64 AOT](docs/TOUCH-WAVE3.md))

![AlienPic vs Native iOS & Android: Combined 1:1 Real-Time Capture](docs/assets/touch-iteration-combined.gif)

**Start here:** **[AlienTouch Guide & Architecture](docs/TOUCH.md)** · **[Mobile Media Guide](docs/MEDIA-GUIDE.md)** · **[AlienPic Live Demo](https://alienlang.github.io/alien/alienpic/)** · **[Wasm Showcase](https://alienlang.github.io/alien/touch/)** · **[Examples & CLI](examples/touch/README.md)**

<p align="center">
  <img src="docs/assets/alien-media-showcase.gif" alt="Alien Mobile Media Studio: live EXIF-6 decode, D4 auto-orient, 3D LUT grading, and multi-format re-encode" width="640"><br>
  <em><strong>Alien Mobile Media:</strong> pure zero-dependency PNG, WebP (VP8/VP8L), JPEG, GIF, BMP, EXIF D4 auto-orient, and 3D LUT camera pipeline across C11, SwiftPM, Android 15 JNI, and zero-import Wasm32 (<a href="docs/MEDIA-GUIDE.md">Media Guide</a> · <a href="https://alienlang.github.io/alien/media/">Live Wasm32 Media Studio</a> · <a href="examples/media/studio/README.md">Studio Docs</a>).</em>
</p>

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
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-games-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-games-banner.svg">
    <img src="docs/assets/alien-games-banner.svg" alt="AlienGames: Mobile-First WebAssembly SDK and Live-Code Arcade" width="440">
  </picture>
</p>

## 4. Games (AlienGames)

**AlienGames (`lib/game/`, 37 modules; `ext/game/`)** is a pure, deterministic 2D & 3D game SDK for WebAssembly (installable offline Mobile PWA with PNG icons, Gamepad API & WebGL2 context recovery), iOS (native UIKit/Metal Z32 HDR + dynamic point lighting + `AVAudioEngine`), and Android (`GLES3` + `AudioTrack` + `JNI`) with zero external toolchains, off-thread `AudioWorklet` synthesis, zero-server rollback P2P netcode, and sub-2 ms reactive live code mutation.

- **Zero-import Wasm32 performance & footprint ([benchmarks](docs/benchmarks.md#stack-charts-nvidia-a100-gpu-aliendb-alienweb--aliendw), [raw JSON](bench/games/results.json)):**
  - **9.08 ms** Node V8 (`30.26 us/tick`, **#1**: **1.26x** faster than JS `11.42 ms`, **1.52x** faster than Go Wasm `13.81 ms`) / **9.33 ms** Bun JSC (`31.11 us/tick`, **#1**: **1.26x** faster than JS `11.75 ms`, **1.48x** faster than Go) across `6,512` entities x 300 ticks
  - **13.14 ms** (`43.80 us/tick`) on 200-circle pairwise collision in Node V8 (**#1**: **1.08x** faster than JS `14.14 ms`, **1.34x** faster than Go Wasm `17.67 ms`, `380x` under 60 Hz budget) and **14.00 ms** (`46.67 us/tick`, **1.26x** faster than Go) in Bun JSC
  - **22.4 KiB** gz9 benchmark kernel (**26.02x** smaller than Go Wasm `583.2 KiB`), **8.5 KiB** gz9 web host, and **40.3-52.6 KiB** gz9 across all 9 live 2D & 3D arcade titles (*Void Sentinel 3D* `40.3 KiB`, *Plasma Rift* 2D `45.0 KiB`, *Aether Drift 3D* `46.0 KiB`, *Kepler Dash* `47.0 KiB`, *Hyperion 3D v2* `47.1 KiB`, *Nebula Drop* `48.7 KiB`, *Titan Defense* `49.1 KiB`, *Swarm of Gliese* `50.5 KiB`, *Saucer Breaker* `52.6 KiB`)
- **Reactive live coding, hardware Z-buffered 3D, rollback netcode, native Metal/JNI hosts & verification:**
  - **1.72 ms** p50 live `.aln` -> audited Wasm 1.0 mid-gameplay hot-reload (`0.22 ms` compile, `2.81 ms` max, `100%` within `16.67 ms`) via a **35.4 KiB** gz9 zero-import `AGMP v2` compiler supporting reactive `when`/`unless`/`cond`/`pulse`/`lerp` and named live telemetry (`(tel tick/score/combo/wave/rings)`), Live `.aln` Studio auto-sliders, 60 Hz step-time/heap sparkline & replay scrubber, live `AudioWorklet` synth patching, serverless Chaos Director, and shareable `?agmp=` / `?replay=` Ghost Racing links
  - Unified WebGL2 16-bit hardware Z-buffer + dynamic point-light + HDR-bloom renderer (`11.3 KiB` gz9, `prefers-reduced-motion` + `webglcontextrestored` recovery), off-thread `AudioWorklet` `audio_rt` 64-voice synth (`3.7 KiB` gz9), installable offline Mobile PWA (`manifest.webmanifest`, PNG `180/192/512` icons, `sw.js`), Gamepad API, 7-game Ed25519 `live-remote`, playable 2D & 3D Rollback P2P Lab, cross-ISA bit-exact `x86-64 == Wasm32` lockstep, and multi-game native `arm64` Apple Metal Z32 HDR + `AVAudioEngine` iOS `.app` & Android `GLES3`/`AudioTrack` `JNI` hosts
  - **130** public (**137** total) `0 sorry` Lean 4 proofs over 19 extracted guard kernels (`G-P1..G-P18`), 20,000-case `AGMP v1/v2` reactive fuzzer, 2,000-program `AGMP v2` Wasm 1.0 == reference differential oracle & `-Werror` Android JNI+GLES3 lifecycle suite ([proofs](bench/verify/game/GameProofs.lean))

![AlienGames: Live 60 Hz Zero-Import Wasm32 2D & 3D Showcase](docs/assets/alien-games-showcase.gif)

*Live 60 Hz Wasm32 capture (`640x400`, rendered by [`render_showcase_gif.aln`](examples/games/render_showcase_gif.aln)) running Flagship 2D **Plasma Rift** and Flagship 3D **Hyperion 3D v2** side by side with a live mid-gameplay `AGMP` `.aln` hot-reload (`GEN 0 -> GEN 1` in `1.8 ms`, zero state reset, zero Wasm imports; see also [Aether Drift 3D GIF](docs/assets/alien-games-3d-aether-drift.gif) and [Void Sentinel 3D Z-buffer GIF](docs/assets/alien-games-3d-void-sentinel.gif)).*

**Start here:** **[AlienGames User Guide](docs/ALIEN-GAMES-GUIDE.md)** · **[Play 9 Live 2D & 3D Games (Offline PWA)](https://alienlang.github.io/alien/games/)** · **[Void Sentinel 3D](https://alienlang.github.io/alien/games/void_sentinel_3d/)** · **[Aether Drift 3D](https://alienlang.github.io/alien/games/aether_drift_3d/)** · **[Hyperion 3D](https://alienlang.github.io/alien/games/hyperion_3d/)** · **[Plasma Rift (2D)](https://alienlang.github.io/alien/games/plasma_rift/)** · **[Live .aln Studio](https://alienlang.github.io/alien/games/studio/)** · **[Rollback P2P Lab](https://alienlang.github.io/alien/games/rollback-lab/)** · **[Game Examples](examples/games/)**

**Alien** (pure fixed-timestep accumulator from [`lib/game/core_step.aln`](lib/game/core_step.aln), extracted into Lean 4):

```lisp
(def ag-step-count ((accum i64) (dt-us i64) (fixed-dt i64) (max-sub i64)) -> i64
  (if (or (fx< accum 0) (fx< dt-us 0) (fx<= fixed-dt 0) (fx<= max-sub 0))
    0
    (let ((raw (fx/ (fx+ accum dt-us) fixed-dt)))
      (if (fx> raw max-sub) max-sub raw))))

(def ag-next-accum ((accum i64) (dt-us i64) (fixed-dt i64) (max-sub i64)) -> i64
  (if (or (fx< accum 0) (fx< dt-us 0) (fx<= fixed-dt 0) (fx<= max-sub 0))
    0
    (let* ((total (fx+ accum dt-us))
           (steps (ag-step-count accum dt-us fixed-dt max-sub))
           (rem (fx- total (fx* steps fixed-dt))))
      (if (fx>= rem fixed-dt) (fx- fixed-dt 1) rem))))
```

**Rendered TypeScript** (live output of `build/alien-render --lang typescript`, semantics helpers elided):

```ts
export function agStepCount(accum: bigint, dtUs: bigint, fixedDt: bigint, maxSub: bigint): bigint {
  if (((accum < 0n) || (dtUs < 0n) || (fixedDt <= 0n) || (maxSub <= 0n))) {
    return 0n;
  } else {
    const raw = al_wrap(al_div(al_wrap((accum + dtUs)), fixedDt));
    if ((raw > maxSub)) {
      return maxSub;
    } else {
      return raw;
    }
  }
}

export function agNextAccum(accum: bigint, dtUs: bigint, fixedDt: bigint, maxSub: bigint): bigint {
  if (((accum < 0n) || (dtUs < 0n) || (fixedDt <= 0n) || (maxSub <= 0n))) {
    return 0n;
  } else {
    const total = al_wrap((accum + dtUs));
    const steps = agStepCount(accum, dtUs, fixedDt, maxSub);
    const rem = al_wrap((total - al_wrap((steps * fixedDt))));
    if ((rem >= fixedDt)) {
      return al_wrap((fixedDt - 1n));
    } else {
      return rem;
    }
  }
}
```

**Deep links:** [User Guide](docs/ALIEN-GAMES-GUIDE.md) · [Architecture & Design](docs/ALIEN-GAMES-DESIGN.md) · [Live 9-Game 2D & 3D Showcase](https://alienlang.github.io/alien/games/) · [Benchmarks (`G1`-`G4`)](bench/games/results.json) · [Lean 4 Proofs](bench/verify/game/GameProofs.lean)

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-banner-light.svg">
    <img src="docs/assets/alien-web-banner-light.svg" alt="AlienWeb: Native HTTP/1.1, HTTP/2, HTTP/3 and Typed RPC" width="440">
  </picture>
</p>

## 5. Web (AlienWeb)

**AlienWeb (`lib/web/`)** is a zero-C, green-actor web stack combining HTTP/1.1, native TLS 1.3 + HTTP/2/3, typed binary RPC (`ALNR` v1 + `wasm32`), live CDC views, and XSS-immune `SafeHtml`.

- **Full-stack with AlienDB & [AlienMVC](docs/ALIEN-MVC-GUIDE.md) ([MVC benchmarks](bench/web/mvc/README.md)):**
  - **58** AlienMVC modules with SSE/WebSocket live views and `wasm32` browser RPC
  - **143** public Lean 4 MVC proofs ([`AlienMvcSafety.lean`](bench/verify/mvc/AlienMvcSafety.lean))
  - Full-stack board app in **211 LOC** (**2.4x-2.5x** smaller than Go/Raw)
  - **58.1k req/s** full-stack SSR (**11.6x** Go, **1.71x** Bun; **4.1x** lower RAM & **8.3x** lower p99 than Bun at `40.0 MB`)
  - **168.9k req/s** Bearer JSON (**1.30x** Bun, **2.57x** Go; `397 us` p99 at `31.0 MB`)
  - **169.5k req/s** MVCC writes (**1.16x** Go at **2.14x** lower p99, `433 us`)
  - **270.8k req/s** `422` SSR re-renders (**2.51x** Bun, **2.65x** Go; `276 us` p99 at `22.0 MB`)
- **TechEmpower-style 5-endpoint HTTP + AlienDB suite ([benchmarks](bench/web/techempower/README.md)):**
  - **357.9k req/s** `/json` (**1.60x** Bun, **2.47x** Go)
  - **276.7k req/s** `/db` (**1.45x** Bun)
  - **215.4k req/s** `/fortunes` (**1.90x** Bun, **4.21x** Go)
  - **174.8k req/s** `/queries` (**1.43x** Bun)
  - **151.9k req/s** `/updates` (**1.33x** Bun & Go)
- **Core API, RPC, SSR, CDC & TLS 1.3 throughput ([benchmarks](bench/web/README.md)):**
  - **567.0k req/s** JSON API (**1.03x** C, **2.62x** Go, **5.01x** Node)
  - **623.1k RPC/s** typed binary RPC (**1.11x** C, **1.27x** Go)
  - **123.8k pages/s** escaped SSR (**1.40x** C, **19.1x** Go)
  - **580.7k req/s** HTTP + 10k KV (**1.14x** C in sweep; `630.4k` vs C `653.3k` sustained)
  - **773.5k patches/s** live CDC (**44%** lower p99 than Go)
  - **105k-114k req/s** direct MVCC reader leases (**30%** less RAM than Go)
  - Native TLS 1.3 + HTTP/2 (**1.28x** Go at **2.64x** less RAM)
- **Injection-proof & verified:**
  - Closed `SafeHtml` tree (zero raw-HTML escape hatch, URL allowlists) covering escaping, smuggling, TLS 1.3, RPC, CDC, and auth.
  - **925 public Lean 4 proofs** covering escaping, smuggling, TLS 1.3, HTTP/2, RPC, CDC, caching, rate limits, and auth ([Proof Inventory](docs/verification-and-security.md#complete-lean-4-verification-inventory)).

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
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-banner-light.svg">
    <img src="docs/assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

## 6. Database (AlienDB)

**AlienDB (`lib/db/`, 63 modules: 27 core/lite + 36 opt-in)** scales from an **82.75 KiB** gzipped embedded Wasm library to multi-process `ALNR` TCP/mTLS clusters with 2PC, quorum replication, rolling membership, and HA Raft.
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
  - Cost-based `aql_opt` query optimizer, copy-on-write `branch` forks with time travel, and online vacuum (**78.7%** smaller after 80% deletes)
  - Live Zero-ETL HTAP into AlienDW (**5.04 ms** E2E, **47.4x** faster than full rebuild)
  - Encrypted backups via ChaCha20-Poly1305 or AES-256-GCM-SIV (**~150 MB/s**)
  - HNSW/SQ8 vector search, BM25 full-text, `JSONB`/GIN indexing, and exactly-once change streams (**51.7k events/s**)
- **Built for anything from mobile apps to web-scale services:**
  - **Mobile & browser core (27-module lite profile, crash-safe Wasm WAL):**
    - **82.75 KiB** gzipped `wasm32` (`3.97x` smaller than `sql.js`, `1.0 MiB` startup, zero JS glue)
    - **200.2 KiB** gzipped arm64 C-ABI
  - **Opt-in extensions:** **36** modular extensions (Wasm WAL, online vacuum, HTAP deltas, encrypted backups, distributed joins, change streams, and AI memory)
  - **Web-scale clusters:** Sharded `ALNR` TCP/mTLS with 2PC, Raft, rolling membership, online split/merge, and distributed AQL (**6.1k-6.9k q/s** on 8 shards)
  - **Dogfooded apps:** [`examples/db/`](examples/db/README.md) ships an AlienWeb notes service and an offline-first Wasm ledger for Node and Bun, both run in CI.

<p align="center">
  <img src="docs/assets/alien-db-mobile-showcase.gif" alt="AlienDB Mobile live interactive showcase: BM25 prefix search, Wave P2-1b SIMD HNSW vector search, SQL INNER JOIN + multi-column GROUP BY, ADME v1 online DEK rotation, and verified benchmark summary" width="640"><br>
  <sub><em>AlienDB Mobile live showcase: BM25 prefix search, Wave P2-1b certified <code>ADMH v1</code> SIMD HNSW, opt-in SQL join + <code>GROUP BY</code>, <code>ADME v1</code> online DEK rotation, and 50 Lean 4 proofs (<a href="docs/ALIEN-DB-MOBILE-GUIDE.md">Mobile Guide</a>).</em></sub>
</p>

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

## 7. Data Warehouse (AlienDW)

**AlienDW (`lib/dw/`)** is an **AlienQL (`AQL`)-only** columnar lakehouse with staged vectorized queries, disk-spilling external operators, and verified PTX/CUDA kernels for GPU OLAP.
It integrates natively with zero-C `io_uring` Parquet pushdown, Arrow/Iceberg v2, live AlienDB HTAP deltas, and zero-copy 8xA100 VRAM handoff into Alien-ML.

- **End-to-end CPU & 8xA100 GPU analytics ([full results](docs/ALIEN-DW-GUIDE.md#scale-out-alienql-direct-on-parquet-io_uring-streaming-spill--8x-a100-gpu-benchmarks)):**
  - Full 22-query TPC-H SF1 in **489 ms** (**2.57x** faster than DuckDB `1,258 ms`, **1.35x** DataFusion `660 ms`)
  - ClickBench 1M in **0.003-0.95 ms** (up to **60x** faster than ClickHouse)
  - **2.0x-56x** faster Core 1M OLAP queries than DuckDB (including **20x** faster ASOF joins)
  - Direct-on-disk `io_uring` Parquet pushdown (**20.50 ms** 6M-row group-by vs DuckDB `24.84 ms`)
  - Out-of-core disk-spilling HashAgg in **2.4x** less RAM than DuckDB without OOM
  - **10B-row (480 GB)** 8xA100 GPU analytics in **1.98 s** (**5.06B rows/s**) with zero-copy GPU VRAM handoff into Alien-ML
- **Verified optimizer & lakehouse:**
  - **150** public (**159** total) [Lean 4 optimizer proofs](bench/verify/dw/DwOptProofs.lean) covering query rewrites, pruning, storage, and GPU slab/CSR safety
  - **2,500** 4-oracle DuckDB fuzz trials and **33** core test suites
- **Clean AQL perimeter, `<40 KiB` edge Wasm & open-format interop:**
  - `alien-dw` CLI/REPL, `ALNR`/HTTP AQL server, SQL export-only rendering, W^X UDF JIT, and multimodal BM25 + HNSW + TSDB
  - **Compact stripped deployment profiles:**
    - **38.5 KiB** gz (`83.2 KiB` raw) `AlienDW-Lite` Wasm (**>420x** smaller than ~35 MiB DuckDB-Wasm)
    - **663 KiB** gz (`1.64 MiB` raw) full Wasm binary
    - **154 KiB** AArch64 C-ABI library and **2.14 MiB** gz standalone `alien-dw` CLI
  - Bidirectional Parquet, Arrow, Iceberg v2, and Nimble-compatible columnar streams, plus **26** verified PTX kernels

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

## 8. Operating System (AlienOS)

**AlienOS (`lib/os*.aln`, 268 modules)** is an early-stage, three-layer capability operating system and SDK spanning microkernels, mobile, and desktop, aiming to become the world's fastest, most secure OS.
It pairs freestanding **Layer-0** `Alien-S` with **Layer-1** hardware MMU/IOMMU domains and **Layer-2** MIR-verified SIPs under `--strict-unpriv`.

- **End-to-end KVM density, IPC & Ring-0 kernel speed ([Ring-0 KVM](bench/alien_os/kvm/README.md) · [density](bench/alien_os/density/README.md)):**
  - Launches **1,000** isolated KVM domains in **23.7 ms** (**6.18x** faster than Linux `146.1 ms`)
  - **203.5 us** warm KVM reset (**1.96x** `posix_spawn`, **7.40x** `unshare`)
  - Hardware-isolated CR3+PCID IPC **10.1x** faster than Linux
  - Ring-0 `/dev/kvm` syscalls and SMP/`virtio-net` paths up to **8.4%** faster than bare-metal GCC `-O3`
  - Typed Alien-S HW-HAL leaves beat C11 `-O3` on NVMe 4K QD1 (**1.21x**, `38.69 ns`), ACPI walk (**1.10x**, `0.30 us`), and 64 KiB FDT scan (**1.09x**, `11.75 us`) while matching C11 on TimePage (`2.08` vs `2.04 ns`) ([HAL results](bench/alien_os/alienhal_results.json))
  - Compact ACR domains use **1.83x-3.39x** less memory than Go (Go still leads 4-worker full-batch sweeps)
- **Zero ambient authority & portable Wasm32 kernel:**
  - Apps compile under `--caps none` with explicit typed capabilities (`DirCap`, `FileCap`, linear IPC frames)
  - Runs identically across the reference kernel, scoped POSIX adapter, and a **244.7 KiB** (**96.2 KiB** gz, **1 MiB** initial memory) zero-import Wasm32 browser kernel
  - **Interactive Desktop Shell ([Live Desktop Demo](https://alienlang.github.io/alien/desktop/), [Desktop Guide](docs/ALIEN-OS-DESKTOP-GUIDE.md), `examples/alien_os/desktop/`, `examples/alien_os/desktop_hw/`):** zero-import Wasm32 desktop kernel hosting live compiled TC1 app Workers (`AlienFiles`, `AlienPic`, `AlienBrowser` with commit-only `SUB` and lazy V16 HTML5 engine, `Inspector` with live Attack Lab), TCB Launcher/Consent/SAK overlays, and a live `1280x800` bare-metal `/dev/kvm` target running freestanding compiled Alien Ring-0 decision kernels with Ring-3 CR3 isolation, LAPIC preemption, VirtIO-Blk persistence, TPM 2.0 CRB NV anti-rollback, and VirtIO-Input pointer confinement
  - **AlienKey Credential Vault & Blind Agent Auth ([v1 Design](docs/ALIEN-OS-VAULT-DESIGN.md) · [v2 Design](docs/ALIEN-OS-VAULT-V2-DESIGN.md) · [v2.1 PQ Design](docs/ALIEN-OS-VAULT-V2-PQ-DESIGN.md) · [results](bench/alien_os/alienvault_results.json)):** split zero-import Wasm32 (`vaultd.wasm` `128.6 KiB`, `vaultd_v2.wasm` `207.0 KiB`, `vaultd_pq.wasm` `156.1 KiB`, `alien_key.wasm` `9.7 KiB` gz9; interactive CRUD/Edit/CSV+`.aosvltbk1` File Import/RK1 Kit/Audit Head/WebAuthn+SSH + awaited OPFS reload verified live on iOS 26.2 Mobile Safari + standalone `tools/alienkey.aln` CLI) with TCB-consented blind auth over live `X25519MLKEM768` TLS 1.3, Blind SSH Agent (**1.68x** OpenSSL, `Ed25519 + ML-DSA-65`, Root 15), WebAuthn `create()` + `get()` (`UV=1` `flags=0x05`/`0x45`, **1.03x** OpenSSL), `AOSVLTSYNC1` sync (**1.57x** OpenSSL), and `AOSVLTSYNC2` hybrid `ML-KEM-768 + ML-DSA-65` PQ sync (**1.12x** faster FIPS 204 dual sig at `1.26 ms`, **2.48x** faster 19 MiB `Argon2id` at `15.57 ms` / `70.85 ms` Wasm32, and **2.34x** faster RFC 8452 `AES-256-GCM-SIV` at `2.08 us` than OpenSSL `3.5.9`; `5.12 ns/root` across 18 roots; **184** public / **225** total Lean 4.36.0 proofs across 15 files incl. `OsVaultStateSafety`, `OsVaultV2StateSafety`, `OsVaultPqSafety` & `OsVaultExtSafety`, `0` secret bytes exposed to agents)
  - **AlienOS Wireless Networking ([Wireless Guide](docs/ALIEN-OS-WIRELESS-GUIDE.md) · [v3 Spec](docs/ALIEN-OS-WIRELESS-DESIGN.md) · [v4 Spec](docs/ALIEN-OS-WIRELESS-V4-DESIGN.md) · [Wasm32 Lab](examples/alien_os/wireless_lab/wireless_lab_wasm.aln) · [Desktop Bridge](examples/alien_os/desktop/web/desktop_wireless_bridge.mjs) · [results](bench/alien_os/aliennet_wireless_results.json)):** modern-only FullMAC Wi-Fi (WPA3-SAE-H2E, AKM 24 Group 20 GCMP-256, 802.11r FT-SAE fast roam, IPv6/IPv4 OWE, PMF), BLE 5.x (up to 4 concurrent slots, LESC Numeric Comparison, AlienKey Vault bonding seam, GATT Robust Caching), IEEE 802.15.4 + 6LoWPAN (CCM*, RFC 6282), LTE/5G WWAN (USB MBIM NTB16/32), Wi-Fi <-> WWAN/OWE failover (`DualStackIfcTable`), and pure `--caps none` CT `C-WL1..C-WL6` crypto (`lib/crypto_wl.aln` + `lib/crypto_wl_ecc.aln`, **20/20** x86-64 `--ct-check-all` PASS, `HMAC-SHA-384` `2.67 us` **1.26x faster** than OpenSSL `3.5.9`) with `0 B` wired/Wasm closure, `CRYPTO_HITS = 0`, **61.0 KiB** gz9 (**156 KiB** raw) zero-import 8-scenario Wasm32 lab wired lazily into `/desktop/`, one-way terminal RFKILL, and **203** public (**294** total) Lean 4.36.0 proofs (**1.04-1.38 ns** across all 14 v3+v4 decision kernels beating C11/Rust, `24.5 ns` EAPOL-M3, `168.2 ns` 4x1500 B NTB32, `257.7 ns` `AOSWL1 v2`)
- **Formally verified & hardened:**
  - **3,209 public (3,972 total)** Init-only Lean 4.36.0 AlienOS proofs (`0 sorry`, plus **64 public / 108 total** V2 `AOSW2` composed Whole-OS proofs in `bench/verify/whole_v2/`, **87 public / 166 total** V3 `AOSW3` proofs in `bench/verify/whole_v3/`, and **50 public / 113 total** V4 `AOSW4` 20-kernel/56-root/40-bit proofs in `bench/verify/whole_v4/`)
  - **215** public (**389** total) Layer-0 microkernel proofs ([Formal Proofs](docs/ALIEN-OS-FORMAL.md)) and **227** public (**258** total) extracted S1, unified_x64, and SMP proofs ([Extracted & SMP Proofs](docs/ALIEN-OS-FORMAL-EXTRACT.md))
  - **2,767** public decision-kernel, stateful Boot/Keystore/Init/post-v1 (**616** public / **631** total), wrapper, protocol, media, compositor, session, V2 shell, and end-to-end desktop (**573** public / **750** total), Capstone bridge (**100** public / **120** total), and composed whole-OS proofs across AlienFS, Boot, HW-HAL, Desktop, AlienNet & Wireless, and the Whole-OS layer
  - **106** extracted Layer-0 declarations (**0 `sorry`**)
  - **1,687** negative MIR exploit tests (`1,055` x86-64 + `632` AArch64)
  - **200k-step** differential fuzzer

![AlienOS Desktop Shell: Interactive T3-Wasm Capture](docs/assets/alien-os-desktop-showcase.gif)

*Live compiled `T3-Wasm` kernel capture (`640x400`, 24 frames, rendered by [`render_showcase_gif.aln`](examples/alien_os/desktop/render_showcase_gif.aln)) showing AlienOS Desktop Shell V2: TCB Launcher, window drag and authoritative WM 2.0 `x=4`/`x=642` Snap-Left/Snap-Right tiling (`AlienFiles` + `AlienBrowser` with atomic `dom=100` `SUB` sync), `AlienTerm` (`dom=4`), TCB Camera & Mic Consent with dual live `CAM` + `MIC` strip indicators, `SecInspector`, and SAK System Menu lock teardown.*

![AlienOS Wireless v3+v4 Lab: Zero-Import Wasm32 Showcase](docs/assets/alien-os-wireless-showcase.gif)

*Reproducible pure-Alien storyboard (`640x400`, rendered by [`render_showcase_gif.aln`](examples/alien_os/wireless_lab/render_showcase_gif.aln)) executing the live `--caps none` AlienOS Wireless v3+v4 stack across Wi-Fi WPA3-SAE-H2E/OWE, BLE 5.x LESC + ATT `0x12` fence, 802.15.4 6LoWPAN 1,280 B reassembly, WWAN MBIM NTB32, v4 4-slot BLE / AKM 24 / FT-SAE / Wi-Fi <-> WWAN failover, and sticky one-way terminal RFKILL.*

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-1-light.svg"><img src="docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-kvm-3-light.svg"><img src="docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-1-light.svg"><img src="docs/assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="docs/assets/bench/os-den-3-light.svg"><img src="docs/assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
</p>

**Start here:** **[Live Desktop Demo](https://alienlang.github.io/alien/desktop/)** · **[Desktop User Guide](docs/ALIEN-OS-DESKTOP-GUIDE.md)** · **[Live Wasm Microkernel](https://alienlang.github.io/alien/os/)** · **[AlienOS App API & SDK](docs/ALIEN-OS-API.md)** · **[x86-64 KVM Boot](docs/ALIEN-OS-BOOT.md)** · **[SMP + VirtIO-Net](docs/ALIEN-OS-SMP-NET.md)** · **[Lean 4 Proofs](docs/ALIEN-OS-FORMAL.md)** · **[Design](docs/ALIEN-OS-DESIGN.md)**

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

## 9. Browser (AlienBrowser)

**AlienBrowser (`lib/browser/`)** is an early-stage, pure-Alien, capability-isolated web and **AML (Alien Markup Language)** browser platform aiming to become the world's fastest, most secure browser.
It runs across **AlienOS**, native CLI/desktop hosts, **AlienTouch** shared UI, and zero-server `wasm32-web` embedding with zero `!dyn` closures and zero ambient authority.

<p align="center">
  <img src="docs/assets/alien-browser-showcase.gif" alt="AlienBrowser Obsidian Bioluminescence and Glacial Porcelain live-rendered showcase GIF" width="640"><br>
  <em>Live-rendered AlienBrowser showcase (Obsidian Bioluminescence dark &amp; Glacial Porcelain light themes, smooth scrolling, real JS-DOM click execution, and Shield Inspector; rendered natively via AlienBrowser's engine with measured render timings in <code>examples/alien_browser/render_showcase_gif.aln</code>).</em>
</p>

- **End-to-end rendering, cold load & tab isolation ([full benchmarks](bench/browser/README.md)):**
  - **98 us** full-fidelity 720p page render (**10,204 FPS**: **2.27x** C11 `-O3`, **2.85x** Rust `-O3`, **13.5x** Bun JSC, **16.6x** Node V8)
  - **9 us** dirty-tile repaint (**1.22x** faster than flat C11/Rust, **3.33x-23.7x** full-fidelity rivals)
  - **191 us** cold `.amlb` first frame (**1.69x** faster than `323 us` HTML5+CSS4 after 4.14x legacy parser acceleration) and **1 us** incremental relayout (`10 us` E2E)
  - **3.57x** faster AML parse+audit than Legacy HTML5+CSS4 (`35 us` vs `125 us`)
  - **3.27x-3.34x** faster cold TTFR (`65.6-68.3 ms` vs `215.7-223.4 ms`) and **1.91x-2.13x** faster warm TTFR (`3.99-4.20 ms` vs `7.79-8.96 ms`) than Apple `WKWebView` on Apple M4 Pro
  - **3.27 ms** live QUIC HTTP/3 fetch-to-pixel
  - **7 us** idle / **91 us** loaded AlienOS tab recycle (vs `124-509 us` OS process/VM teardown in C/Rust/Bun/Node)
  - Sandboxed `AMLV1` (**57 ns**, **5.21x** V8 / **8.42x** JSC) and Legacy JS `JBC` (**70 ns**, **4.24x** V8 / **6.86x** JSC)
- **Real-world web engine, HiDPI typography & zero-WebView apps:**
  - Forgiving HTML5 + CSS4 (2D Grid with `repeat(auto-fit/auto-fill, minmax)`, Flexbox, bounded inner scroll + scrollport `position: sticky`, 2D affine transforms, dual-channel isolated filters, `@media`/`@supports`, nested `var()`, gradients, shadows), inline SVG/images, forms, async Promise/rAF JS-DOM, and capability-isolated `CAP_CANVAS` 2D with irreversible cross-origin taint isolation
  - Retina HiDPI TrueType typography, Unicode 16.0.0 BiDi, live Web Audio PCM playback, and pure-Alien PNG/JPEG/GIF/WebP/SVG/PDF + Brotli/Zstd/gzip codecs
  - Crash-atomic AlienFS OPFS storage, 4-peer Merkle sync, BM25 Omnibox, CORS/SRI/CSP3, and DNS-rebind IP-pinned TLS 1.3 / HTTP/2 / HTTP/3
  - Zero-import in-tab Wasm32 sandbox (`CAP_WASM`), `AML <-> AlienTouch` UI bridge, and native zero-WebView iOS/Android app (`14.1 KiB` gz9 ARM64 Mach-O, **20%** smaller than Clang `-O2`)
- **Formally verified, fuzz-hardened & live zero-import Wasm32 browser:**
  - **850** public (**871** total) Lean 4.36.0 `0 sorry` theorems ([security proofs](lib/browser/verify_sec_theorems.lean))
  - **1,629** adversarial security assertions and **25.0M** differential fuzz trials across a **180-page** corpus (**24/24** gates)
  - [Live URL-loading Retina Wasm32 browser](https://alienlang.github.io/alien/browser/) (**395.8 KiB** gz9 universal Safari/Chrome/Firefox cold boot, **72.8%** smaller than Full, dedicated **64 MiB** `alien_browser_imgdec.wasm` (`311.3 KiB` gz9) image-decode sandbox, zero cold ImgDec/JS/media/AI fetches)
  - **159.2 KiB** gz9 Ultra-Slim Core (**11.6x** smaller than Full across 6 zero-import profiles; [demos](examples/alien_browser/README.md))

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
make all          # Build self-hosted alien-compiler (Stage-2 == Stage-3 fixed point) + all 16 native tools
make examples     # Compile & run the 6 core examples
make test         # Run all 24 test phases + tool self-tests (zero Python)
make check        # Full gate: test + examples + formal proof verification
```

---

## Documentation

**Core Language**
- **[Language Intro](docs/language-intro.md):** Walkthroughs, execution/checking continuum, AIR overview, and full Quickstart.
- **[Language Guide](docs/language-guide.md):** Syntax, static typing, ADTs, traits, records, affine `!T`, arenas, macros, and best practices.
- **[Why Alien Is Fast](docs/WHY-ALIEN-IS-FAST.md):** End-to-end survey of Alien's speed across language philosophies, the zero-dependency AIR/MIR compiler & direct backends, ACR concurrency, zero-GC stdlib, all 9 vertical pillars, and AI-driven performance-engineering methodologies.
- **[API & Builtins Reference](docs/api-reference.md):** Canonical builtins, stdlib helpers, collections, SIMD vectors, actors, and `lib/`.
- **[CLI & Tooling](docs/cli-and-tooling.md):** CLI flags, warm daemon, `.xao` linker, 9-language `alien-render`, `alien-fmt`, LSP, flamegraph, and property tester.
- **[Concurrency & ACR](docs/concurrency-guide.md):** Pure fork-join (`par-let`, `pmap`, `pfold`), OS-thread actors, and `--acr` green actors ([ACR Reference](docs/ACR.md)).

**Stack Pillars**
- **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md):** Embedded & distributed AlienQL database (`lib/db/`), MVCC/SI, WAL, Raft, mobile `--lib`, and benchmarks.
- **[AlienDB Mobile User Guide](docs/ALIEN-DB-MOBILE-GUIDE.md):** Local-first mobile & Web OPFS database (`lib/db_mobile/`, 55 modules; `ext/db_mobile/`), R2 `ext-bytes` POSIX `mmap` zero-copy `ADRS v2` (`ADMS v2` 64 KiB lazy block-CRC, `1.08 ms` warm / `4.83 ms` evicted 100k reopen, `940 KiB` anon RAM), search, & `ADMH v1` HNSW vector views (`1.98 ms` warm open, `3.88 ms` SIMD-certified open, `0.161 ms` p50 certified SIMD ANN, `2.1 MiB` 10k×384-dim anon RAM), BM25 + HNSW vector search, Merkle sync, opt-in SQL join/migrations, end-to-end `ADME v1` encryption with online DEK rotation & Option 6B key wipe, [Showcase GIF](docs/assets/alien-db-mobile-showcase.gif), and 50 public Lean proofs.
- **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md):** Native HTTP/1.1, TLS 1.3 + HTTP/2, `ALNR` v1 RPC, `SafeHtml`, WebSockets/SSE, `wasm32` RPC, and live CDC.
- **[AlienMVC User Guide](docs/ALIEN-MVC-GUIDE.md):** Compile-time MVC (`lib/mvc/`, 58 modules) across Web, AlienTouch, Desktop, and AlienOS (143 Lean proofs).
- **[AlienTouch Guide](docs/TOUCH.md):** Native iOS UIKit, Android View, and Web/PWA UI (`lib/touch/`), `AMBC v1` hot reload, AOT, and [`AlienPic`](examples/alienpic/README.md).
- **[Alien Mobile Media Guide](docs/MEDIA-GUIDE.md):** Pure zero-dependency PNG, WebP (VP8/VP8L/ANIM), Baseline JPEG, GIF, BMP, EXIF D4 auto-orient, 3D LUT camera grading, C11 / SwiftPM / Android 15 JNI / zero-import Wasm32 SDK (`ext/media_mobile/`), `82` public (`169` total) Lean 4 proofs, [Live Media Studio](https://alienlang.github.io/alien/media/), and [Showcase GIF](docs/assets/alien-media-showcase.gif).
- **[AlienAudio DSP Guide](docs/AUDIO-DSP.md):** Zero-alloc real-time audio DSP (`lib/audio_rt/`), freestanding C11, direct x86-64 AVX2/FMA & Win64 COFF, direct AArch64 NEON, Wasm32 SIMD128, WebRTC-parity voice stack (**7.05x** faster than WebRTC 1.3 AEC3), pure-Alien RFC 6716 Opus codec, `237` Lean proofs, [Live DSP Studio](https://alienlang.github.io/alien/audio/), and [Showcase GIF](docs/assets/alien-audio-dsp-showcase.gif).
- **[AlienGames User Guide](docs/ALIEN-GAMES-GUIDE.md):** Deterministic 2D & 3D Wasm32 & iOS/Android game SDK (`lib/game/`), zero-import `33.8 KiB` gz9 live compiler (`1.72 ms` p50 hot-reload), `26.6x` smaller Wasm than Go, `130` public Lean proofs, and [Live 9-Game Showcase](https://alienlang.github.io/alien/games/).
- **[AlienBrowser User Guide](docs/ALIEN-BROWSER-GUIDE.md):** Capability-isolated AML & Legacy browser (`lib/browser/`, 99 modules; [Design](docs/ALIEN-BROWSER-DESIGN.md)), live CSS V18 LUT-DDA gradients/1-pass multi-shadows/circular `border-radius`/animations, live Unicode 15.1 BiDi/RTL, ES6 + Event Loop JS-DOM, native `acr_tls` `wss://`/SSE, live exact-host WebAuthn `create()`/`get()` & Ed25519 COSE `UV=1` fixture, `395.8 KiB` cold Wasm32 + `311.3 KiB` `64 MiB` image sandbox, and 850 Lean proofs.
- **[Alien-ML User Guide](docs/ML-GUIDE.md):** Pure `nn`/`autograd`, direct PTX 7.x & `deftile` GPU kernels, DDP/FSDP/TP training, quantized serving, and 508 proofs ([RecSys Guide](docs/RECSYS.md)).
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
- **[Compiler Internals](docs/internals.md):** 218-module compiler (`198` core + `20` ACR), [AIR Spec](docs/AIR.md), `-O1`/`-O2` passes, adaptive GC, Alien-S runtime, and known issues.

---

## Repository Layout

- [`src/`](src/): 218 Stage-0 compiler sources (`198` core + `20` ACR `xa_acr_*.aln`) + assembled [`xa_compiler_all.aln`](src/xa_compiler_all.aln).
  - Frontend, AIR, Alien-S runtime/PAL, object writers, x86-64/AArch64/`wasm32` backends, and stdlib.
- [`tools/`](tools/): 16 self-hosted native tools (`alien`, `alien-link`, `alien-opt`, `alien-lean`, `alien-verify`, `alien-fmt`, `alien-ir-verify`, `alien-render`).
  - Plus `alien-eval`, `alien-air-eval`, `alien-fuzz`, `alien-test`, `alien-run`, `alien-runner`, `alien-mvc`, `alien-pkg`.
  - Also holds [`tools/scripts/`](tools/scripts/), [`tools/aln/`](tools/aln/README.md), sharded tool sources, [`tools/ci/`](tools/ci/), and the C11 bootstrapper ([`tools/bootstrap/`](tools/bootstrap/)).
- [`lib/`](lib/): Core libraries ([`macros.aln`](lib/macros.aln), [`result.aln`](lib/result.aln), [`result_io.aln`](lib/result_io.aln)) and 55 ACR modules (`lib/acr_*.aln`).
  - [`lib/`](lib/README.md) (`2,000+` `.aln` modules): [`db/`](lib/db/), [`db_mobile/`](lib/db_mobile/), [`web/`](lib/web/), [`mvc/`](lib/mvc/), [`touch/`](lib/touch/), [`ml/`](lib/ml/), [`ml_mobile/`](lib/ml_mobile/), [`audio_rt/`](lib/audio_rt/), [`game/`](lib/game/), [`dw/`](lib/dw/), [`browser/`](lib/browser/), [`privacy/`](lib/privacy/).
- [`ext/`](ext/): Native and web host runtime adapters for Alien-ML (`ext/ml/`, `ext/ml_mobile/`), AlienTouch (`ext/touch/`), AlienDB Mobile (`ext/db_mobile/`), Mobile Media (`ext/media_mobile/`), real-time audio (`ext/audio_rt/`, [`ext/audio_rt/web/`](ext/audio_rt/web/README.md)), and AlienGames (`ext/game/`).
- [`examples/`](examples/): 6 core demos (`make examples`), 18 Alien-ML, 11 AlienTouch, AlienWeb, AlienOS (`examples/alien_os/`), real-time audio ([`examples/audio_rt/`](examples/audio_rt/README.md)), and AlienGames (`examples/games/`).
  - Plus AlienBrowser ([`examples/alien_browser/`](examples/alien_browser/README.md)) and [`AlienPic`](examples/alienpic/README.md) (`examples/alienpic/`).
- [`docs/`](docs/): Stack guides, references, architecture specs, benchmark SVG/GIF assets ([`docs/assets/`](docs/assets/)), and rendered views ([`docs/rendered/`](docs/rendered/)).
- [`bench/`](bench/): 7-language Mini-Alien (`make bench`), 6-language ACR concurrency (`bench/acr/`), and proof suites (`bench/verify/`).
  - Stack suites: `bench/db/`, `bench/db_mobile/`, `bench/web/`, `bench/touch/`, `bench/media/`, `bench/ml/`, `bench/ml_mobile/`, `bench/dw/`, `bench/alien_os/`, [`bench/browser/`](bench/browser/README.md), [`bench/audio_rt/`](bench/audio_rt/README.md), `bench/games/`.
- [`tests/`](tests/): 24-phase compiler/runtime suite (`tests/regress/`) and per-pillar test, fuzz, and chaos suites.
  - Subsystem suites including `tests/{acr,audio_rt,browser,compiler,crypto,db,db_mobile,dw,game,media,ml,ml_mobile,multi_target,mvc,touch,web}/`.
- [`AGENTS.md`](AGENTS.md): Compiler invariants, coding best practices, file/function size caps, documentation routing, and review policy.
