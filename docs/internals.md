# Alien Compiler & Runtime Internals

This document is the engineering reference for Alien's self-hosted compiler, optimization tiers, memory and concurrency runtimes, extended performance measurements, the **Alien-S** unsafe systems dialect, the portable **AIR** backend, and current known issues / open work.

For user-facing documentation, see the [Docs Index](README.md), [Language Guide](language-guide.md), [Concurrency Guide](concurrency-guide.md), [ACR Reference](ACR.md), [API & Builtins Reference](api-reference.md), [CLI & Tooling](cli-and-tooling.md), [Verification & Security](verification-and-security.md), and [Benchmarks & Charts](benchmarks.md).

## Table of Contents

1. [Compiler Architecture & Self-Hosting](#compiler-architecture--self-hosting)
   - [34-Module Source Layout (`src/`)](#34-module-source-layout-src)
   - [Bootstrap & Stage-2 == Stage-3 Fixed Point](#bootstrap--stage-2--stage-3-fixed-point)
   - [Typechecker & Frontend Pipeline](#typechecker--frontend-pipeline)
   - [Direct x86-64 Machine Code Generation](#direct-x86-64-machine-code-generation)
   - [Deterministic 4-Chunk Parallel Codegen](#deterministic-4-chunk-parallel-codegen)
2. [Optimization Tiers (`-O1` vs `-O2`)](#optimization-tiers--o1-vs--o2)
   - [`-O1` (Default Fast Agent Loop)](#-o1-default-fast-agent-loop)
   - [`-O2` (Opt-In Optimizing Tier)](#-o2-opt-in-optimizing-tier)
   - [Semantic Preservation & Differential Verification](#semantic-preservation--differential-verification)
3. [Memory Model, Adaptive 2-Gen GC & Symbol Table](#memory-model-adaptive-2-gen-gc--symbol-table)
   - [Strict Immutability & Const-Frozen Globals](#strict-immutability--const-frozen-globals)
   - [Adaptive 2-Generation Cheney GC & Per-Thread Nurseries](#adaptive-2-generation-cheney-gc--per-thread-nurseries)
   - [Scoped `(with-arena ...)`, Shared Binaries & Persistent Collections](#scoped-with-arena--shared-binaries--persistent-collections)
   - [16K Lock-Free SWAR Symbol Table](#16k-lock-free-swar-symbol-table)
   - [Nestable `xa-try` Runtime Internals](#nestable-xa-try-runtime-internals)
4. [Concurrency Architecture & Opt-In Green-Actor Runtime (ACR)](#concurrency-architecture--opt-in-green-actor-runtime-acr)
   - [Zero-Copy Borrowed Fork-Join Parallelism](#zero-copy-borrowed-fork-join-parallelism)
   - [Native Linux `clone` Actors & Remote TCP Transport](#native-linux-clone-actors--remote-tcp-transport)
   - [Opt-In M:N Green-Actor Runtime (ACR: `--acr`)](#opt-in-mn-green-actor-runtime-acr---acr)
5. [Additional Measured Performance](#additional-measured-performance)
6. [Alien-S: Unsafe Systems Dialect (Milestone 1)](#alien-s-unsafe-systems-dialect-milestone-1)
   - [Purpose & Usage](#purpose--usage)
   - [Statement & IR Op Inventory](#statement--ir-op-inventory)
   - [Scope & What the Frontend Enforces](#scope--what-the-frontend-enforces)
   - [What the Frontend Does Not Check](#what-the-frontend-does-not-check)
   - [Pre-Lowered Shipped Artifact & Compile Cost](#pre-lowered-shipped-artifact--compile-cost)
   - [Ported Routines, SHA-256 Milestones & Self-Test](#ported-routines-sha-256-milestones--self-test)
7. [Portable AIR Backend & Multi-Target Status](#portable-air-backend--multi-target-status)
8. [Known Issues & Open Work](#known-issues--open-work)
   - [Correctness & Parity (Open)](#correctness--parity-open)
   - [Intentional, Documented Divergences](#intentional-documented-divergences)
   - [Recently Resolved on `main`](#recently-resolved-on-main)
   - [Test-Coverage Gaps](#test-coverage-gaps)
   - [AIR Retirement Plan (`AIR.md` Milestone M6)](#air-retirement-plan-airmd-milestone-m6)

---

## Compiler Architecture & Self-Hosting

Alien compiles pure S-expression ASTs directly into standalone, static, zero-libc Linux ELF64 executables, strict W^X in-process JIT machine code, and kernel-checked Lean 4 proofs. The entire compiler ([`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln)) and all 14 native tools in [`tools/`](../tools/) (the CLI [`xa_cli.aln`](../tools/xa_cli.aln), parallel HMAC-SHA256-authenticated `XAO7`/`XSG8`/`XPL2`/`XIF1` linker [`xa_xao_linker.aln`](../tools/xa_xao_linker.aln), proof-carrying parallel E-graph optimizer [`xa_opt.aln`](../tools/xa_opt.aln), Lean 4 extractor [`xa_lean.aln`](../tools/xa_lean.aln), native certifying formal verifier [`xa_verify.aln`](../tools/xa_verify.aln), comment-preserving formatter [`xa_fmt.aln`](../tools/xa_fmt.aln), live CFG/GC-root IR verifier + encoder cross-checker [`xa_ir_verify.aln`](../tools/xa_ir_verify.aln), human code-review & compact renderer [`xa_render.aln`](../tools/xa_render.aln), reference interpreter [`xa_eval_ext.aln`](../tools/xa_eval_ext.aln), AIR interpreter [`xa_air_eval.aln`](../tools/xa_air_eval.aln), differential fuzzer [`xa_fuzz.aln`](../tools/xa_fuzz.aln), 24-phase self-test harness [`xa_self_test.aln`](../tools/xa_self_test.aln), executable script runner [`xa_run.aln`](../tools/xa_run.aln), and parallel test/examples/verify runner [`xa_run_tests.aln`](../tools/xa_run_tests.aln)) are written in pure-by-default Alien itself (zero mutable variables, dogfooding `!map`, [`with-arena`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), and [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency)).

Compiled Alien binaries and the compiler itself require **only the Linux kernel**. Day-to-day developer tooling (incremental XAO cache, script/test runners) additionally assumes a POSIX shell and standard coreutils/findutils. There are exactly two exceptions in the entire repo: the one-time cold `make bootstrap` needs a C11 compiler + `libm`, and `make verify` ([`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)) needs only `lean` (zero `python3`; failing closed without `lean`). See [CLI & Tooling](cli-and-tooling.md) for the full dependency matrix.

<a id="23-module-source-layout-src"></a>

### 34-Module Source Layout (`src/`)

The compiler source is organized into **34 modular `.aln` files** (23 core modules and 11 opt-in ACR modules) listed in `COMPILER_MODULES` in [`../Makefile`](../Makefile) and concatenated in dependency order into [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln) via `make assemble` or `build/alien --assemble src`. All compiler modules must remain **Stage-0 compliant** (`def`, `let`/`let*`, `->>`, `cond`, zero non-tail direct self-recursion, `xa-` namespace prefix, no sibling collisions) so they remain cold-bootstrappable through [`bootstrap/stage0_vm.c`](../bootstrap/stage0_vm.c).

The table describes the 23 core modules. See the [ACR runtime layout](ACR.md#1-zero-stock-cost--repository-layout) for the opt-in modules.

| Role | Module | Lines | Responsibility |
|---|---|---:|---|
| **Legacy x86-64 IR & Assembler** | [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln) | 6,020 | x86-64 IR (`opcodes 0..176`), Alien-S milestone-1 frontend (`xa-sys-*`), 4-way radix trie, hash-AVL, GAS emitter, Direct ELF64 & W^X JIT streaming assembler |
| **Legacy x86-64 Runtime** | [`src/xa_rt_gc_io.aln`](../src/xa_rt_gc_io.aln) | 13,920 | Zero-libc Linux syscalls, `gs:` TLS, const-frozen 2-gen Cheney GC, weak-symbol GC, 16K keyed-wymix symbol table, native parser, W^X JIT & REPL |
| | [`src/xa_rt_num.aln`](../src/xa_rt_num.aln) | 2,782 | Exact 61-bit fixnum + base-2^32 BigInt engine + unchecked `fx*` & bitwise ops |
| | [`src/xa_rt_prims.aln`](../src/xa_rt_prims.aln) | 18,351 | Pairs, bulk lists/reverse, structural `equal`/hash, flat vectors, persistent 32-way HAMT maps, SSE2/L1-LUT byte scanners, zero-copy slices, packed vectors, builtin descriptors, and pre-lowered Alien-S region (`xa-sys-lowered-*`) |
| | [`src/xa_rt_actors.aln`](../src/xa_rt_actors.aln) | 10,540 | Native `clone` actors, lock-free MPSC mailboxes, `futex` blocking, binary codec, 5-class transfer pool, zero-copy `>= 4 KB` binaries & authenticated loopback TCP |
| **Embedded Standard Library** | [`src/xa_stdlib.aln`](../src/xa_stdlib.aln) | 1,359 | 100% tail-recursive Lisp parser ([`parse-lisp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)), `format-sexp`, 88-column `format-program`, canonical [`map-keys`](api-reference.md#persistent-32-way-hamt-maps-map) sort ([`xa-std-sort-keys`](../src/xa_stdlib.aln#L1327) with tiny-list and undecorated 4-run string merge fast paths), persistent `pvec-*` |
| | [`src/xa_stdlib_embed.aln`](../src/xa_stdlib_embed.aln) | 402 | Embedded stdlib S-expression AST serialized for standalone ELF64/XAO linking (with `bytes-u32-at` 4-byte prefix skip in [`xa-std-cmp-str-u32`](../src/xa_stdlib.aln#L918)) |
| **Portable AIR Core & Lowering** | [`src/xa_air.aln`](../src/xa_air.aln) | 8,301 | Target-neutral AIR-H / AIR-L data structures, op tables, verifier, parser & canonical printer |
| | [`src/xa_air_lower.aln`](../src/xa_air_lower.aln) | 12,307 | AST -> AIR-H lowering (`xa-air-l-*` / `xa-air-lower-*`), including full `(pvec T)` runtime guards and [`rt_tail_guard`](../src/xa_air_rt.aln#L6751) TCO classification |
| **Portable AIR Runtime (Alien-S v2)** | [`src/xa_air_rt.aln`](../src/xa_air_rt.aln) | 7,373 | Alien-S v2 privileged IR compiler, Typed Alien-S expander (`xa-air-rt-s-*`), shared [`rt_tail_guard`](../src/xa_air_rt.aln#L6751), and core portable runtime (M4a) |
| | [`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln) | 2,841 | M4b Wave 1 numerics: BigInt (incl. 2-limb u64 format & 18-digit chunk parse), IEEE-754 `f64`, Ryu shortest-decimal printer & Eisel-Lemire parser |
| | [`src/xa_air_rt_w1_data.aln`](../src/xa_air_rt_w1_data.aln) | 10,736 | M4b Wave 1 data structures, slices, packed vectors (AVX2/SSE2 x86-64 & 128-bit AArch64 NEON SIMD + FMA/4-chunk `f64-vec` parity), bytes & SHA-256/HMAC-SHA256 |
| | [`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln) | 5,833 | M4b Wave 1 closures, HOFs, arenas, 2-gen/remset GC upgrades, 16K keyed-wymix symbol table, OS/file/`AF_UNIX` syscalls (`statx -> newfstatat` fallback), CLI driver flags (`--aln-manifest`, REPL, `--profile*`, `--compile-daemon`), & native S-exp parser/formatter |
| | [`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) | 3,194 | M4b Wave 2 sandbox, fuel metering, `seccomp-bpf` & portable W^X JIT |
| | [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) | 6,763 | M4b Wave 2 concurrency, 5-class transfer pool, work-stealing pool, futures, actors, monitors & distributed TCP |
| | [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) | 1,412 | 100% (`835/835`) preassembled x86-64 templates of all portable runtime routines (one flat string table, incl. 15 AVX2/SSE2 SIMD routines, 36 data-carrying routines, and `-O2` GC-slot variants) that `air-m4b` x86-64 compiles link instead of lowering each routine; regenerated by `make air-m4b-templates` |
| **Portable AIR Opt & Regalloc** | [`src/xa_air_opt.aln`](../src/xa_air_opt.aln) | 6,745 | Target-neutral AIR-H & AIR-L optimization passes (`xa-air-opt-*`) |
| | [`src/xa_air_ra.aln`](../src/xa_air_ra.aln) | 6,947 | Shared AIR MIR register allocator, liveness analysis & parallel-copy resolver (`xa-air-ra-*`) |
| **Target Backend Kits** | [`src/xa_be_x64.aln`](../src/xa_be_x64.aln) | 15,267 | x86-64 AIR-L backend kit (MIR builder, instruction selection, AVX2/SSE2 SIMD, RA, frame, x86-64 AIR W^X JIT + `PT_NOTE`, emitter, checker) |
| | [`src/xa_be_a64.aln`](../src/xa_be_a64.aln) | 18,246 | AArch64 AIR-L backend kit (encoder, 128-bit NEON SIMD, [`rt_tail_guard`](../src/xa_be_a64.aln#L16191), ELF64/`PT_NOTE` emitter, MIR, instruction selection, frame, emitter, checker) |
| **Frontend & Module Driver** | [`src/xa_comp_analysis.aln`](../src/xa_comp_analysis.aln) | 30,263 | Module/context structs, builtin table, `struct`/`data`/`match` expansion, free-var/purity/caps/uniqueness/leaf/inlining/shake/fixparam & `-O2` AST analyses |
| | [`src/xa_comp_expr.aln`](../src/xa_comp_expr.aln) | 14,471 | Legacy x86-64 expression codegen: `values`/`mv-let`, O(1) `case` jump tables, inline `fx*`/vec/map/pid, TCO & register-`let` |
| | [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln) | 14,400 | Function/module/`XAO7`/streaming ELF64 & W^X JIT compiler entrypoints, portable daemon ([`xa-unix-daemon-serve-air`](../src/xa_comp_mod.aln#L6397)), and AIR driver hooks |

*(Assembled file: [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln), ~229.3k lines / ~10.99 MB. Incremental dev builds of the modular compiler are also supported via `make compiler-fast`, which invokes `build/alien-link` with per-module `.xao` caching.)*

### Bootstrap & Stage-2 == Stage-3 Fixed Point

On a fresh Linux x86-64 host with no prebuilt `build/alien-compiler`, a single cold bootstrap builds the full self-hosted chain:

```text
bootstrap/stage0_vm.c  (C11 + libm, one-time)
        │  make bootstrap
        ▼
  Stage-1 native ELF64   (built by Stage-0 VM from src/xa_compiler_all.aln)
        │  compiles src/xa_compiler_all.aln
        ▼
  Stage-2 native ELF64   ──┐
        │  compiles        ├─► cmp stage2 stage3  ==  EXACT BYTE-FOR-BYTE FIXED POINT
        ▼                  │
  Stage-3 native ELF64   ──┘
```

- `make compiler` (`build/alien-compiler`) always verifies `cmp stage2 stage3` on cache miss and stores the SHA-256-checked binary in `.build_cache/` (`NO_CACHE=1` forces full re-verification).
- After Stage-1 exists, `gcc`, `as`, `ld`, `libc`, and Python are never used to compile the compiler or tools.
- **Stage-0 C VM & Phase 0 full typing/effect syntax**: Both [`bootstrap/stage0_vm.c`](../bootstrap/stage0_vm.c) and Phase 0 of `alien-test` support `(type ...)` aliases, explicit function-level type and effect parameters `(def (name a b !e) ...)`, 3-arg `(fn (A ...) R eff)`, nullable `(? T)`, fixed-arity `(tuple ...)`, parameterized `(future T)`, `(values ...)`, typed `lambda` (params + `-> RetType`) and typed `bind`/`mv-let` binders (rejecting `!` unique annotations on `lambda`/`bind`), parameterized containers (`(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(!vec T)`, `(!map K V)`), and typed `let`/`let*` annotations so compiler modules ([`src/`](../src/)) can adopt them while remaining cold-bootstrappable.

### Typechecker & Frontend Pipeline

Alien's frontend ([`src/xa_comp_analysis.aln`](../src/xa_comp_analysis.aln), [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln), [`src/xa_air_lower.aln`](../src/xa_air_lower.aln)) pairs gradual or strict offline unification checking with unconditionally enforced runtime guards across all three backends:

- **Type alias expansion (`xa-ta-*`)**: Runs **before [`xa-mac-collect-structs`](../src/xa_comp_analysis.aln#L3101)**, validating alias headers, rejecting direct/mutual cycles and arity mismatches, and expanding `(type ...)` references across `struct`, `data`, `def`, `lambda`, `bind`/`mv-let`, and `let`/`let*`/`par-let` annotations before macro/struct expansion.
- **Declaration and expression validation**: The frontend rejects duplicate `struct` or `data` type names and collisions between them. Dotted lists are valid data, but an application or `recv-match` clause list must have a proper argument list. The macro and validation passes diagnose malformed syntax before code generation.
- **Unified generic, nullable, tuple, future, multi-value & effect checker (`xa-gtyp-*`)**: Runs unification-based checking ([`xa-gtyp-check-mod`](../src/xa_comp_analysis.aln#L20328)) over parameterized containers (`(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(pair A B)`, `(!vec T)`, `(!map K V)`), nullable `(? T)` (collapsing `(? (? T))`) with flow-sensitive predicate narrowing (`xa-gtyp-narrow-env-loop` / `xa-gtyp-narrow-pred-type`), fixed-arity heterogeneous `(tuple T1 T2 ...)` with constant-index checking and compile-time bounds rejection, parameterized `(future T)` with `(force f)` unwrapping and `(futurep x)` narrowing, statically checked `(values T1 T2 ...)` with typed `bind`/`mv-let`, optional typed `lambda` (contravariant params, covariant return, inline shadow-proof `__xa_b_*` runtime guards), generic `struct`/`data` declarations, explicit function-level type/effect parameters (`?gfntp:`), and effect-annotated/effect-polymorphic 3-arg `(fn (A ...) R eff)` without `!dyn`.
- **Bidirectional `(fn ...)` & heterogeneous container tracking**: Checks higher-order calls and `lambda` arguments bidirectionally against `(fn (A ...) R [eff])` signatures, and tracks statically heterogeneous list/vector literals as `("h" C)` so gradual interop with bare `list`/`vec` stays sound without silently unifying conflicting element types into a homogeneous `(list T)`/`(vec T)`.
- **Runtime guards (`opt:*`, `tup:N`, `future`, `pvec`) across all backends**:
  - `opt:<inner>` guards short-circuit `nil` (tag `7`) and run the inner guard on non-`nil` values; `tup:<N>` checks `vecp` (tag `5`, subtag `104`) plus exact `vec-len == N`; `future` checks tag `5`, subtag `176` (`futurep`); `pvec` validates the 5-slot `'__pvec` invariants.
  - Emitted consistently across legacy x86-64 ([`xa-emit-type-guard-core`](../src/xa_comp_mod.aln#L335), [`xa-emit-type-guard-nonopt`](../src/xa_comp_mod.aln#L281), [`xa-emit-tg-pvec`](../src/xa_comp_mod.aln#L98) in [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln)), AIR x86-64 ([`xa-air-l-emit-one-retguard`](../src/xa_air_lower.aln#L2092), [`xa-air-l-emit-tup-retguard`](../src/xa_air_lower.aln#L1988), [`xa-air-l-cmod-struct-guard-expr`](../src/xa_air_lower.aln#L6846) in [`src/xa_air_lower.aln`](../src/xa_air_lower.aln) + [`xa-air-struct-guard-expr`](../src/xa_comp_mod.aln#L9622) in [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln)), AArch64 ([`src/xa_be_a64.aln`](../src/xa_be_a64.aln)), and `alien-eval` ([`tools/xa_eval_ext.aln`](../tools/xa_eval_ext.aln)).
- **`--no-typecheck` (`cflags` slot 6) & `--strict-types` (`cflags` slot 8)**:
  - [`xa-cflags-with-tc`](../src/xa_comp_mod.aln#L1762) (and [`xa-cflags-with-no-tc`](../src/xa_comp_mod.aln#L1795)) manages `cflags` slot 6 (`no-tc`) and slot 8 (`strict-tc`) while preserving slots `0..5` and slot 7 (`pend`). Setting both slot 6 and slot 8 raises `CLI error: --strict-types cannot be combined with --no-typecheck`. `--strict-types` is also whitelisted in portable AIR [`rt_cli_is_bool_flag`](../src/xa_air_rt_w1_sys.aln#L5204) ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)).
  - `--no-typecheck` ([`xa-cmod-no-typecheck-p`](../src/xa_comp_mod.aln#L1801)) skips offline type-inference rounds ([`xa-typ-infer-round`](../src/xa_comp_analysis.aln#L14786)), `XIF1` type merges, static typechecking ([`xa-typ-chk-defuns`](../src/xa_comp_analysis.aln#L20383), [`xa-gtyp-check-mod`](../src/xa_comp_analysis.aln#L20328), [`xa-o2-precheck-types`](../src/xa_comp_mod.aln#L3425)), and `-O2` `$f64` unboxed ABI attachment ([`xa-o2-attach-f64abi`](../src/xa_comp_analysis.aln#L30260)), while keeping syntax, arity, `!T` uniqueness, `--caps`, and all runtime guards enabled.
  - `--strict-types` ([`xa-cmod-strict-types-p`](../src/xa_comp_mod.aln#L1805)) enables `xa-strict-check-mod` (forbidding unannotated user defs, explicit `any`/`t`, bare containers/generics/`fn`/`future`/`tuple`, and unconstrained untyped lambdas).
- **Cross-module `XIF1` effect-polymorphic stubs & `XSG8` cache**: [`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln) validates and serializes effect-polymorphic `def` stubs (`(def (name a b !e) ... !e)`) and 3-arg `(fn (A ...) R eff)` types in `XIF1` ([`xal-xif-valid-stub-p`](../tools/xa_xao_linker.aln#L5801), header-fingerprint invalidation on effect changes while skipping body-only edits), backed by the 11-slot HMAC-authenticated `XSG8` signature cache.

### Direct x86-64 Machine Code Generation

The legacy x86-64 backend emits machine code directly into ELF64 segments or W^X JIT buffers without invoking an external assembler or linker:

- **IR Opcode Set (`0..176`)**:
  - Core & scalar opcodes `0..134`: GPR ALU/memory/control flow, `cmovcc`, `imul-rri`, `bsf`, SSE2 byte-scan (`pcmpeqb`/`por`/`pmovmskb`/`punpcklqdq`), full `xmm0..xmm15` scalar `f64`/`f32`, 128-bit SSE2 packed `movupd`/`addpd`/`mulpd`/`unpcklpd`/`unpckhpd`, and runtime **CPUID+XGETBV-gated 256-bit AVX2+FMA3** 4-wide `f64`, 8-wide `f32`/`i32`, and 32-wide `u8` SIMD (`vmovupd`/`vaddpd`/`vmulpd`/`vfmadd231pd`/`vmovups`/`vaddps`/`vmulps`/`vfmadd231ps`/`vmovdqu`/`vpaddd`/`vpmulld`/`vpcmpeqb`/`vpmovmskb`/`vpbroadcastb`/`vcvtps2pd`/`vzeroupper`).
  - SHA-256 / bit-ops `135..139`: `mov-rm32` (`135`), `mov-mr32` (`136`), `ror-ri32` (`137`), `bswap32` (`138`), `bsr-rr` (`139`).
  - R5 backend extensions `140..150` (slots `146, 147, 149` unused): `setcc` (`140`), `movzx-rb` (`141`), `mov-mi64` (`142`), `movsx-rm16` (`143`), `mov-mr16` (`144`), `movsx-rr` (`145`), `lea-sib` (`148`), `mov-gsi64` (`150`).
  - SSE/SSSE3 & SHA-NI `151..160`: `movdqu-mx` (`151`), `movdqa-xx` (`152`), `punpckhqdq-xx` (`153`), `paddd-xx` (`154`), `pshufd-xxi` (`155`), `pshufb-xx` (`156`), `palignr-xxi` (`157`), `sha256rnds2-xx` (`158`), `sha256msg1-xx` (`159`), `sha256msg2-xx` (`160`).
  - VEX.L=0 scalar FMA & 32-bit zeroing `161..163`: `vfmadd231sd-xxx` (`161`), `vfmadd231ss-xxx` (`162`), `xor-rr32` (`163`).
  - AIR portable SIMD `164..176`: `vmovapd-yy` (`164`), `vbroadcastsd-yx` (`165`), `vbroadcastss-yx` (`166`), `vcvtps2pd-yx` (`167`), `pxor-xx` (`168`), `addps-xx` (`169`), `mulps-xx` (`170`), `vpmovsxdq-ym` (`171`), `vpaddq-yyy` (`172`), `vpmovsxdq-yx` (`173`), `vpor-yyy` (`174`), `vfmadd213pd-yyy` (`175`), `vfmadd213ps-yyy` (`176`).
- **Encoding Verification**: **`0` `(bad)` opcodes** across emitted binaries, cross-checked against `objdump` (`9,541/9,541` exact ELF64 vs GAS matches when installed) and size-verified (`9,569` checks) by `alien-ir-verify --check-encoder`.

### Deterministic 4-Chunk Parallel Codegen

For large modules (**`>= 160` defuns**), the compiler automatically partitions per-function codegen, IR peephole optimization, and assembly across **4 deterministic chunks** using zero-copy [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency):

- Yields **`1.24x–1.38x`** faster self-hosting.
- Preserves an exact byte-for-byte **`Stage-2 == Stage-3` fixed point** across 1, 2, and 4 cores as well as the single-threaded Stage-0 VM.

---

## Optimization Tiers (`-O1` vs `-O2`)

### `-O1` (Default Fast Agent Loop)

`-O1` is the default tier, tuned to keep the AI-agent edit -> compile -> run loop sub-second while still producing competitive native code:

- **Cold compile**: `~128–153 ms` (min/median on `mini_alien.aln` in [`../bench/results.json`](../bench/results.json)).
- **Warm daemon (`--fast`)**: **`29.2 ms`** via the pure-Alien `AF_UNIX` compile daemon (supports `-O1`/`-O2`/`--shake`/`--caps`/`--check-contracts`/`--trace`).
- **Warm eval RPC (`--eval-fast`)**: **`0.7 ms`** strict W^X RPC.

### `-O2` (Opt-In Optimizing Tier)

`-O2` enables the full suite of purity-driven, inter-procedural, representation, FBIP, loop, and SIMD optimizations while keeping compile times low via:

- **Fast O(AST) precheck & single-pass pipeline reuse**: replaces the earlier discarded pre-validation codegen pass (`-23%` `-O2` compile CPU time), skips redundant post-rewrite capability/type re-checks once the un-rewritten module is validated (preserving exact `-O1 == -O2` soundness), skips `$f64` ABI construction during precheck, and reuses prechecked fixparams/types verbatim when `-O2` AST rewriting makes zero changes.
- **Cached per-function analysis & unified FBIP/BCE passes**: builds `(boxed cset mset)` once per function across precheck, `totaltbl`, `noalloc`, rewriting, FBIP, and BCE; unifies all four FBIP candidate seeders (`cons`, `vec`, `map`, `rev`) behind a single-pass 5-bit op-mask pre-filter with hoisted builtin-shadow seeding and single-pass union caller pre-filtering; uses two-pass self-excluding monotonic upper-bound pre-filtering in `totaltbl` to drop permanently-trapping and self-recursive functions before least-fixpoint rounds; ships compact `stub-funs` (retaining only inlineable ctor/accessor/predicate shapes) plus precomputed `noalloc` single-return status across 4/8/16 parallel `-O2` rewrite workers with in-worker `mres` updates; skips unrelated functions in fixparam, FBIP, and BCE call-site scanners via O(AST) symbol-table mention checks; ignores `called`-only flips and zero-fact callees during BCE fixpoint iteration; and threads `let*` env snapshots directly into simplification without recomputing [`xa-o2-letstar-prep`](../src/xa_comp_analysis.aln#L24699).
- **Zero-`/bin/sh` native CLI wrapper ([`tools/xa_cli.aln`](../tools/xa_cli.aln)) & batched-preflight incremental linker ([`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln))**: `xa_cli` resolves `/proc/self/exe`, `getcwd(2)`, canonical `realpath`, symlink/regular-file checks, `--lib-dir` module probing, and output-vs-input alias checks directly via native `sys-readlink`/`sys-lstat`/`sys-stat`/`sys-getcwd` syscalls (falling back to shell `test -ef` only when distinct canonical paths share identical `(size, mtime, mode)` for hard-link parity), eliminating all `/bin/sh` forks on standard builds. `xa_xao_linker` uses native path canonicalization and alias checks, collapses cache/key/output-ancestor validation into a single `/bin/sh` + single `/usr/bin/stat` preflight (with `/proc/self/status` UID lookup, `sys-readdir` conditional reaping, private-output zero-fork publishing, and bit-for-bit verified persistent `_compiler_<key>.bin` snapshots), keys macro-free `.xif` interfaces on header fingerprints so body-only edits skip `xa-xao-iface`, overlaps `_stdlib` with XIF extraction on cold builds, reuses authenticated `.xif`/`.xao2` bytes across plan/load, and thresholds actor-pool parallelism for small manifests and links.

| Category | `-O2` Passes & Techniques |
|---|---|
| **Purity-Driven AST & Inter-Procedural** | Cross-call total-function dead-code elimination (DCE); `eq`-safe dominating pure-call & pure-read common subexpression elimination (CSE); `'barrier`-guarded pure-call & pure-read self-TCO loop-invariant code motion (LICM); Lisp-1 shadow-aware AST optimizations; flow-sensitive, inter-procedural `def-` loop-range + refinement/offset bounds-check elimination (BCE). |
| **Calling Conventions, Dispatch & Inlining** | Dual unchecked internal `$u` entry points; shrink-wrapped 2-level prologues; lightweight non-allocating frame prologues (`noalloc`); zero-frame self-TCO leaf loops; unboxed cross-call `$f64` `def-` ABI; zero-TLS exact `bind`/`mv-let`; call-count-guided & 1-level peel inlining; O(1) perfect-hash symbol `case` jump tables (name length + up to 3 sampled bytes, clamped offsets for mixed-length sets); inline depth-1 HAMT symbol root probe; inline empty-map/raw HAMT fast-path. |
| **Scalarization, Escape & Allocation** | Unboxed `RAW_F64_STRUCT` / `RAW_I64_STRUCT`; Escape analysis & Scalar Replacement of Aggregates (SRA) for `cons`, `vec`, `struct`, and `data`; inline `vec` construction up to 12 elements; batched 2-cons allocation; shadow-checked escape-eliminated slices; inline `bytes-skip-ws` fast paths (alongside L1-LUT byte scanners). |
| **Affine Uniqueness (`!T`) & FBIP** | Explicit affine uniqueness (`!vec`, `!map`, `!i64-vec`, `!f64-vec`, `!f32-vec`, `!i32-vec`, `!u8-vec`) enforced at compile time (`XIF1`) and cross-`.xao2` link time (`UNIQ_EXPORT`/`UNIQ_CHECKED`), unlocking zero-branch `rt_fbip_*` in-place mutation and `-O2` inline nursery fast paths for FBIP `i64-vec-set`/`put` (with cold fallback for tenured/OOB/negative indices); plus statically-proven **Functional But In-Place (FBIP)** reuse for list spines, [`rt_fbip_reverse`](../src/xa_rt_prims.aln#L821), flat vectors (`207x` on `i64-vec` fill), packed `f32`/`i32`/`u8-vec`, and 32-way HAMT maps (`10.1x` on `50k` HAMT updates). |
| **Loops, Registers & Peephole** | Generalized GPR LICM; self-TCO floating-point LICM (`xmm12..xmm15`) + **4x counting-loop unrolling & inversion**; call-free loop GPR allocation (`r8`/`r9`/`r11` + `rbx`/`r14`/`r15`), dead-before-call `let*` scratch register allocation, intra-`let*` and tail-position `savedenv` dead-scratch reuse, and call-free analysis across direct non-inlined tail calls and tail `(values ...)`; direct binary ALU targeting (`rax`/`rsi` zero-trampoline evaluation with [`xa-cg-pair-args-alu`](../src/xa_comp_expr.aln#L598), commutative reg-reg `fx+`/`fxand`/`fxor`/`fxxor` on both `r1`/`r2` operands, direct `fx-` and `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` comparisons, and zero-spill reserved `r10`/`r9`/`r11` compound `fx*` tree evaluation including `-O2` `bytes-u32-at`, typed `u8-vec`/`i32-vec`, and terminal typed `i64-vec` loads); `-O2` zero-call inline `bytes-u32-at` (constant-offset direct `[rs+k+14]` and callee-saved-base compound-offset paths, fixnum-typed and call-free) plus inline `bytes-u64-at`/`bytes-i64-at` (with cold BigInt boxing) and `bytes-skip-ws` EOF fast path; `-O2` zero-call inline cold negative-index wraparound for typed `u8-vec-ref`/`i32-vec-ref`/`i64-vec-ref` and direct-trap `jo` [`rt_err_not_num`](../src/xa_rt_num.aln#L1869) fixnum specialization for terminal typed `i64-vec` indexing inside `fx*` ops (eliminating cold [`rt_i64_to_val`](../src/xa_rt_prims.aln#L8616) calls and redundant `test reg, 7` checks while preserving exact BigInt error parity and left-to-right trap order); zero-spill atom-first pair/3-arg evaluation ([`xa-cg-atom-pure-p`](../src/xa_comp_expr.aln#L317), [`xa-cg-load3-args`](../src/xa_comp_expr.aln#L8075)); XMM-clean SSE2 two-byte `string-find`, 32B-unrolled SSE2 `bytes-find-byte` (with typed `_raw` entry & overlapping tail), 32B/16B SSE2 `string-eq-at`/`slice-eq`/[`rt_str_range_eq`](../src/xa_rt_prims.aln#L9652), XMM-clean GPR overlapping [`rt_memcpy_fast`](../src/xa_rt_gc_io.aln#L2586) and [`rt_eqb_str`](../src/xa_rt_prims.aln#L4772), frameless zero-copy/nursery-bump [`rt_b_substring`](../src/xa_rt_gc_io.aln#L2985) and [`rt_b_string_join`](../src/xa_rt_gc_io.aln#L3648) (hoisted sandbox check, 0/1-elem zero-copy, zero-sep skip, inline 1..8B copy), 8B/4B QWORD FNV-1a with avalanche in [`rt_val_hash`](../src/xa_rt_prims.aln#L6090), frameless nursery HAMT constructors ([`rt_hnode_insert`](../src/xa_rt_prims.aln#L6830)/`replace`/`mk1`/`mk2`, [`rt_map_alloc`](../src/xa_rt_prims.aln#L6702)), and nursery-fast-path 32B-unrolled `i64-vec-make` (all preserving single-check R3-3 sandbox fuel metering); direct typed `slice-len` payload loading; 3-instruction roundtrip move folding & identity elimination; consecutive immediate ALU (`and-ri`, `add-ri`, `sub-ri`, `shl-ri`, `sar-ri`) folding; 2-pass IR peephole & jump-threading with stack-slot store-to-load forwarding (also at `-O1`). |
| **SIMD & Auto-Parallel Vectors** | 4x-unrolled 256-bit AVX2+FMA3 kernels (`4.64–5.52 ms` on `10k x 2,000` `f64-vec-dot`, **`5.1x` faster than `gcc -O2`**); **automatic deterministic 4-chunk pool parallelization for `>= 128 KB` SIMD vectors** across **16 kernels** (`1.96x` on `262k` `f64-vec-dot`, bit-for-bit identical across 1/4 cores and sandbox). |

### Semantic Preservation & Differential Verification

Every `-O2` optimization has **zero impact on pure-by-default semantics or Lean 4 verifiability**:

- Differentially verified for exact value and error parity (`-O1 == -O2 == GC64K`) across Phases 8–21 of `alien-test`.
- Continuously checked by the pure-Alien differential fuzzer with live Lean 4 oracle (`alien-fuzz --lean-oracle`).

---

## Memory Model, Adaptive 2-Gen GC & Symbol Table

### Strict Immutability & Const-Frozen Globals

Alien has no mutable variables, no mutable globals, and no heap write barriers. Because user values are strictly immutable:

- There are **zero mutable globals** and **zero heap write barriers** anywhere in compiled code.
- Post-initialization constant globals are moved into **immortal read-only memory** (`0` static const roots scanned during GC).

### Adaptive 2-Generation Cheney GC & Per-Thread Nurseries

Each execution context owns a private `gs:` TLS heap (eliminating global stop-the-world GC pauses across actors):

- **Main thread**: demand-paged **`32 MB`** nursery (backed by an adaptive old generation via Cheney copying collection).
- **Fork-join pool workers**: **`8 MB -> 16 MB`** nursery with **zero-GC per-job pure pool-worker arena reset** between independent tasks.
- **Native actors**: lean **`256 KB`** private `gs:` TLS nursery per actor.
- **Stack red-zone guards**: `gs:[504]` limit checks paired with `PROT_NONE` guard pages. The main thread limit is derived from `RLIMIT_STACK` (capped at `1 GiB`), and actor/pool stacks use `2 MiB` limits; overflowing raises `LispError: Stack overflow` with backtrace and exit code `1` instead of `SIGSEGV`.

### Scoped `(with-arena ...)`, Shared Binaries & Persistent Collections

- **Scoped pure [`(with-arena ...)`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)**: maintains a **64-deep TLS bump-allocation stack**. Exiting the scope performs **Cheney evacuation** of the live return value into the enclosing region while discarding all intermediate allocations in O(1), with safe permanent symbol interning, a dirty-write guard, unwind safety, and cumulative sandbox `max_bytes` accounting (nursery + oldgen + `with-arena`).
- **Arena region growth**: the main-thread nursery is mapped inside a `MAP_NORESERVE` reservation of 4x its size ([`rt_nur_rsv_base`](../src/xa_rt_gc_io.aln#L30)/[`rt_nur_rsv_end`](../src/xa_rt_gc_io.aln#L31); skipped under a finite `RLIMIT_AS`/`RLIMIT_DATA`). When the nursery runs out while a [`with-arena`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) frame is open (outside the sandbox), [`rt_alloc_slow`](../src/xa_rt_gc_io.aln#L10419) raises the young-space end (`TLS[24]`, `r13`) by one nursery size instead of collecting, so scopes whose temporaries stay live (e.g. parse-then-walk) are never copied and keep their allocation-order locality. Young-range checks use `TLS[24]`; the outermost scope's normal exit and every non-sandbox GC shrink the nursery back to `base + TLS[32]` (error unwinds leave it to the next GC).
- **Zero-copy ref-counted binaries (`SHARED_BIN`)**: binaries `>= 4 KB` are reference-counted so actor sends and slices avoid copying large payloads.
- **Immutable [`mmap-file`](api-reference.md#os-filesystem--process-syscalls) snapshots**: map regular files directly as read-only byte views (empty or `st_size == 0` files such as `/proc/...` fall back to reading to EOF; any other non-regular file raises `mmap-file: not a regular file`).
- **Persistent collections**: built-in 32-way HAMT maps (hardware `popcnt` with startup CPUID guard, zero-alloc no-op `put`, `-O2` inline empty-map/raw fast-path), persistent 32-way `pvec` vectors (`O(log32 N)`), flat immutable vectors `#(...)`, packed `i64-vec`/`f64-vec`/`f32-vec`/`i32-vec`/`u8-vec`, and zero-copy `slice`.

### 16K Lock-Free SWAR Symbol Table

- Symbol interning ([`rt_intern_buf`](../src/xa_rt_gc_io.aln#L2390)) uses a **lock-free read-only `16,384`-bucket** hash table on both the legacy and portable runtimes with **8-byte SWAR ASCII-lowercase** comparison and per-process **keyed `wymix`** hashing ([`rt_hash_seed`](../src/xa_rt_gc_io.aln#L12) seeded from `getrandom` for HashDoS resistance).
- Remote actor wire decoding enforces an **8 MiB remote-symbol quota** so untrusted or malformed peers cannot exhaust symbol table memory.

### Nestable `xa-try` Runtime Internals

Outside sandboxes, [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) is arbitrarily nestable (`TC+320 == 3`) across all three compiled runtimes (legacy x86-64 in [`src/xa_rt_gc_io.aln`](../src/xa_rt_gc_io.aln), AIR x86-64 in [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln), and AArch64 in [`src/xa_be_a64.aln`](../src/xa_be_a64.aln)), coordinated with the portable sandbox/unwind layer ([`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln)):

- **Per-frame TLS save/restore**: Each [`rt_b_xa_try`](../src/xa_rt_gc_io.aln#L11757) frame stack-saves and restores the enclosing unwind and runtime slots on both normal return and error catch: `TC+320` (active trap/sandbox mode), `TC+344..392` (host `fp`/`sp`, unwind target [`rt_try_catch`](../src/xa_rt_gc_io.aln#L11850), and callee-saved register slots), `TC+208`/`TC+224` (`catch-return` barrier chain), `TC+496` (capability mask), `TC+504` (stack red-zone limit), `TC+63400` (sandbox `map-keys` sorter pointer), `TC+63408` (per-try JIT arena chain stop pointer), `TC+65496` (arena stack top, unwound on error via [`rt_arena_unwind_to`](../src/xa_rt_gc_io.aln#L13468)), and `TC+65528` / `TC+69656..69696` (evacuation budget & parallel-job tracking).
- **GC-safe callee-saved root reload**: Because allocations or Cheney collections may run inside the [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) thunk before an error unwinds, the catch path reloads GC-updated callee-saved roots from the rooted [`rt_b_xa_try`](../src/xa_rt_gc_io.aln#L11757) stack frame rather than relying on stale pre-call register copies.
- **Actor selective-receive stash preservation (`TLS[65480]`)**: When an error inside [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) unwinds and unmaps dying 32 MiB JIT arenas up to the saved `TC+63408` stop marker, any live actor selective-receive stash rooted in `TLS[65480]` is evacuated out of the expiring arena before unmapping so outer [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes) state is never lost or left dangling.
- **Sandbox boundary**: Entering [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) when `TC+320` indicates an active sandbox (neither `0` nor `3`) immediately fails closed with `"xa-try is not available inside a sandbox"`.

---

## Concurrency Architecture & Opt-In Green-Actor Runtime (ACR)

### Zero-Copy Borrowed Fork-Join Parallelism

Pure-by-default semantics unlock **zero-copy borrowed fork-join parallelism**:

- Workers directly borrow read-only inputs with **zero `mmap`/`munmap` for `<= 126` items**.
- Caller scratch-heap swap + [`with-arena`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) frame isolation keep worker allocations isolated while returning results cleanly to the caller.
- Traps in parallel workers are reconciled with **deterministic lowest-index trap capture**.
- **Primitives**:
  - [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes): powers `parallel-batch` (`2.30x` faster than `rustc -O`).
  - [`par-let`](api-reference.md#zero-capability-pure-concurrency): zero-annotation structured concurrency with 2-level nested divide-and-conquer, `!T` unique bindings, and direct Lean 4 extraction.
  - [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency): chunked parallel map over vectors (also drives the compiler's own 4-chunk parallel codegen and `alien-opt`'s per-defun E-graph saturation).
  - [`pfold`](api-reference.md#zero-capability-pure-concurrency): deterministic parallel fold (**`3.14x`** on 4 vCPUs). For `(pfold f c e xs)` with `n = len(xs)`: `n = 0` returns `e`; otherwise `K = clamp(n / 32, 1, 4096)` chunks `[floor(j*n/K), floor((j+1)*n/K))` are each folded left from `e` as `c(acc, f(x))`, and the chunk results are folded left with `c`. Because this reduction tree depends only on `n` (never on CPU count or thread scheduling), the result is bit-identical on every machine and in `alien-eval` for any combiner, and equals the plain left fold `c(...c(c(e, f(x0)), f(x1))..., f(xn-1))` whenever `n < 64` or `c` is associative with identity `e`.
  - [`future`](api-reference.md#zero-capability-pure-concurrency) / [`force`](api-reference.md#zero-capability-pure-concurrency) / `futurep`: lazy async tasks with deterministic sandbox fallback.
- **`catch-return` barrier invariant**: a task body ([`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency), [`pfold`](api-reference.md#zero-capability-pure-concurrency), [`par-let`](api-reference.md#zero-capability-pure-concurrency), [`future`](api-reference.md#zero-capability-pure-concurrency)) is a hard barrier for `catch-return`: `return-val` inside a task body cannot exit an enclosing `catch-return` and raises `return-val outside catch-return` in every mode. The barrier does not count toward the `1709`-level `catch-return` nesting limit.

### Native Linux `clone` Actors & Remote TCP Transport

- **OS-thread actors**: spawned directly via Linux `clone` with lean `256 KB` private `gs:` TLS heaps (zero global STW pause) and `PROT_NONE` stack guard pages.
- **Lock-free mailboxes**: MPSC queues using `lock cmpxchg`/`xchg` paired with `futex` blocking for `recv`, `recv-timeout`, and selective **[`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes)** (GC-rooted FIFO stash, `:when` guards, monotonic `:after`), plus `monitor` and zero-copy ref-counted `>= 4 KB` binaries.
- **Selective-receive stash envelopes (`TLS[65480]`)**: The stash is a proper list of per-message envelopes `(msg . nil)`, one fresh cons per message, which `recv-match` (the shared front-end expansion in `src/xa_comp_analysis.aln` and `alien-eval`) creates when it first stashes a mailbox message or exposes it to a `:when` guard, and then carries unchanged through every skip, rebuild and unwind. `recv` / `recv-timeout` pop the head envelope and return its message (legacy `xa-rt-act-emit-stash-hit-onto`, portable `rt_b_recv` / `rt_b_recv_timeout`), and `rt_b_recv_stash_put` rejects any element that is not a pair. Before a guard runs, the stash holds the skipped envelopes, then the peeked one, then the rest; afterwards `recv-match` reconciles the stash purely by envelope identity (`eq` on envelopes), so a guard's nested `recv`, `recv-match` or `xa-try` can never make equal (`eq` symbols, fixnums, `nil`) messages stand in for one another: survivors of the skipped prefix stay tested, a consumed peeked message is "stolen" (a truthy guard still fires its arm, a falsy one skips the remaining arms), and everything after it, including messages newly stashed by the guard, is still untested.
- **Deadlock-free subprocesses**: `pipe2(O_CLOEXEC)` concurrent [`sys-exec`](api-reference.md#os-filesystem--process-syscalls).
- **Authenticated loopback TCP**: [`node-listen`](api-reference.md#os-thread-actors--distributed-tcp-nodes) binds `127.0.0.1` by default with mandatory `ALIEN_NODE_COOKIE` mutual HMAC-SHA256 challenge-response (including packed `f32`/`i32`/`u8-vec` wire tags `16..18`), bounded/recoverable remote decoding (`SO_RCVTIMEO` + depth/cursor/symbol quotas), and sandboxed remote code shipping ([`xa-jit-sandbox`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4), caps `none`). See [Verification & Security](verification-and-security.md) for the full transport threat model.

<a id="future-massive-concurrency-server-runtime"></a>
### Opt-In M:N Green-Actor Runtime (ACR: `--acr`)

Alien keeps lean native OS-thread (`clone`) actors as the default so CLI tools, scripts, and pure fork-join workloads pay zero scheduler or preemption overhead. For massively concurrent server workloads, **ACR (Alien Concurrent Runtime)** has graduated into a **first-party opt-in runtime** invoked via `build/alien --acr` (or `--runtime=acr`, supporting both `--target x86-64-linux` and `--target aarch64-linux`):

- **Zero stock cost**: Default builds without `--acr` never invoke ACR codegen or runtime lowering. [Eligible single-file x86-64 builds](ACR.md#1-zero-stock-cost--repository-layout) can delegate to stock `air-m4b`.
- **Core architecture**: M:N preemptive reduction scheduling (default budget `2000`), private actor heaps and guarded stacks, ref-counted actor descriptors, off-stack TC clearing and pooling, and zero-syscall context switches on AArch64 and x86-64 with FSGSBASE. The dirty pool handles file, stdin, and subprocess I/O; one `epoll` reactor handles TCP/UDP/Unix sockets. Structured parallelism runs on the same green-actor scheduler.
- **Documentation & gates**: See the **[ACR Runtime Reference](ACR.md)** for per-TC offsets, compiler pass details, and benchmarks (`make test-acr`, `make test-acr-a64`, `make bench-acr`), and the **[Concurrency Guide](concurrency-guide.md)** for usage patterns and guidance on choosing stock vs. ACR.

---

## Additional Measured Performance

*(Linux x86-64; see [Benchmarks & Charts](benchmarks.md#6-additional-measured-performance-linux-x86-64) for SVG charts and auto-updated Mini-Alien / Lean 4 tables, and [`../bench/BENCHMARK.md`](../bench/BENCHMARK.md) for full methodology, hardware notes, and optimization history.)*

| Benchmark | Baseline | Alien Native ELF64 | Speedup |
|---|---:|---:|---:|
| Real workloads vs `gcc -O2` (5/5 won) | `0.109`–`37.6 ms` | **`0.043`–`8.90 ms`** | **`2.28x`–`5.65x`** |
| Compile speed vs `gcc -O2` | `2.0`–`15.8 s` | **`24.0`–`45.7 ms`** | **`44x`–`213x`** |
| Live in-process W^X `(xa-jit-call ...)` | N/A | **`0.605 ms / call`** | strict W^X |
| 2k-key lookup (10k ops) | `89.4 ms` (`assoc`) | **`< 1.9 ms`** (32-way HAMT) | **`47x+`** |
| 130-field update (50k ops) | `84.1 ms` (list) | **`6.555 ms`** (`vec-set`) | **`12.8x`** |
| 67-way dispatch (2M ops) | `56.8 ms` (`cond`) | **`17.73 ms`** (`case` O(1)) | **`3.20x`** |
| Multicore GC-heavy (4M allocs, `--pure`) | `32.1 ms` (1 core) | **`14.17 ms`** (2 cores) | **`2.26x`** |
| 10,000-msg MPSC+futex ring (64KB GC) | N/A | **`47.1 ms`** (`212k+ msg/s`) | lock-free |
| 2-Proc TCP + Remote `(xa-jit-call)` (pre-hardening; the example now authenticates and uses `xa-jit-sandbox`) | N/A | **`13.2 ms`** end-to-end | horizontal JIT |
| 76-Module Warm `.xao` Link (`11.5 MB` ELF) | `1,429–1,885 ms` (Py) | **`220 ms`** (`alien-link`) | **`6.5x`–`8.6x`** |
| Stage-2 Self-Host (`3,204` defuns, `5.2 MB`) | `~450 s` (VM) | **`~500 ms`** | **`~900x`** |
| Full 19-Phase Verification Suite | `~450 s` (Py) | **`~140 s`** (`alien-test`) | **`~3.2x`** |
| Single-File `parse_audit` (`4.22 MB`, `398k` nodes) | `69.1 ms` C-O2 / `136.4 ms` Rust | **`61.9 ms`** (min `56.2 ms`) | **beats C-O2 & 2.2x Rust** |
| Unboxed `vec3` + LICM + 4x Unroll (`2M`) | `2.80 ms` C-O2 | **`2.97 ms`** (min `2.86 ms`) | **matches C-O2** |
| 256-bit AVX2+FMA `f64-vec-dot` (`10k x 2k`) | `28.2 ms` C-O2 / `7.21 ms` C-O3 | **`4.64–5.52 ms`** | **`5.1x` / `1.3x+`** |
| 4x AVX2+FMA FBIP `axpy` (`10k x 2k`) | `13.8 ms` C-O2 / `4.91 ms` C-O3 | **`5.20 ms`** (min `4.76 ms`) | **`2.65x` vs C-O2** |
| Flat-Vector FBIP `i64-vec` fill (`5,000`) | `30.90 ms` (`-O1`) | **`0.149 ms`** (`-O2`, 0 GC) | **`207x`** |
| HAMT FBIP `map-put` (`50k` updates / `20k` ins) | `30.1 / 11.8 ms` (`-O1`) | **`2.97 / 4.63 ms`** (`-O2`) | **`10.1x` / `2.54x`** |
| Multicore `parallel_batch` (`56` files, 4c) | `86.9 ms` C-O2 / `193.3 ms` Rust | **`79.8 ms`** (min `75.0 ms`) | **beats C-O2 & 2.4x Rust** |
| Pure-Alien `AF_UNIX` Daemon (`--fast` / `--eval-fast`) | `~83 ms` cold | **`29.2 ms` / `0.7 ms`** | zero-fork RPC |

---

## Alien-S: Unsafe Systems Dialect (Milestone 1)

The portable runtime also has a [typed Alien-S subset](ALIEN-S.md) with unboxed values and borrowed byte slices. It lowers through AIR-L without naming registers. The legacy x86-64 authoring path below still provides exact instruction emission.

### Purpose & Usage

The legacy runtime routines in `src/xa_rt_*.aln` are emitted as `xa-asm` instruction lists. **Alien-S** is a small *unsafe, non-GC'd, word-only* dialect that lowers to exactly those instruction lists (same opcodes in [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln), no new backend, no change to the emitted ELF), so runtime routines can be written readably without changing a byte of output.

It lives in [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln) (`xa-sys-*`, Stage-0 compliant, cold-bootstrappable) and is invoked as `(`[`xa-sys-fn-onto`](../src/xa_rt_prims.aln#L3903)` NAME PARAMS BODY ACC)`, a step inside `(xa-asm acc ...)` (`ACC` is last; quote `PARAMS`/`BODY`, or use a quasiquote for computed names):

```lisp
(xa-sys-fn-onto "rt_b_car" '((p rdi))            ; locals are bound to EXPLICIT registers (no register allocator)
  '((result rax)                                  ; ABI attributes: (result r) (clobbers r...) (may-gc)
    (cmp p 7) (jump-if eq "rt_ret_nil")
    (set rax p) (and rax 7) (cmp rax 1) (jump-if ne "rt_err_pair")
    (set rax (load64 p 7)) (ret)))
```

### Statement & IR Op Inventory

- **Data movement & memory**: `set` (register, integer in `[-2^63, 2^64)`, `load64`/`load8`/`load32`, `lea`, `tls`, `sym`, `sym-val`), `store64`/`store8`/`store32`/`tls-store`, indexed `load64x`/`load8x`/`load32x`/`store64x`/`store8x`/`store32x`, `mov32`, `cmov`, `rep-movsb`.
- **Arithmetic, bitwise & system**: `add`, `sub`, `and`, `or`, `xor`, `shl`, `shr`, `sar`, `mul`, `mul3` (3-operand `imul r, s, imm32`), `adc`, `sbb`, `cmp`, `test`, `neg`, `not`, `shl-cl`, `shr-cl`, `sar-cl`, `mul-wide`, `imul-wide`, `div`, `idiv`, `cqo`, `syscall`, `push`, `pop`.
- **Atomics**: `lock-xadd`, `lock-xchg`, `lock-cmpxchg` (`lock op [P+OFF], V`; `cmpxchg` compares with and writes `rax`).
- **SHA-256 IR additions**: `load32` (`mov r32,[m]`), `store32` (`mov [m],r32`), `ror32` (`ror r32,imm`; a left rotate is `ror32` by `32-n`), and `bswap32` (`bswap r32`). There is still **no** IR op for `rol`/`ror` by `cl`, 64-bit rotate/`bswap`, or 16-bit loads in Alien-S milestone 1.
- **Control flow & frames**: `jump`, `jump-if` (including `sign`/`nosign` and `ovf`; `ovf` is only valid in `jump-if`, not in `if`/`while`/`break-if` conditions, which compare with `cmp` first, and not as a `cmov` condition), `call`, `tail-call`, `call-r`, `jump-r`, `(jump-r r fatal)` (an unchecked noreturn assertion, the only indirect jump allowed in a frame), `label`, `entry`, `ret`, `prologue`, `epilogue`, `epilogue-tail`, leaf frame `frame-enter`/`frame-leave`, `alloca`, `falls-into`.
- **Structured control flow**: `if`, `while`, `loop`, `break`, `continue`, `break-if` (generated labels `NAME.L<n>` from a per-routine counter, so output is deterministic).
- **Escape hatch & aliases**: `(raw (mov-rr 0 1))` for the whitelist of straight-line IR ops; `heap-ptr` aliases `r12` and `heap-limit` aliases `r13`.

### Scope & What the Frontend Enforces

**Scope**: Alien-S is an authoring discipline for **trusted compiler source**, acting as a lint that catches the classes of mistakes found in review. It is **not** a security boundary against hostile input and does not verify the emitted machine code.

What the frontend **enforces** (each item has regression tests in [`xa-sys-selftest`](../tests/alien_s_selftest.aln#L5921); nothing else is claimed):

- **Operand range checks**: every operand of every op, `raw` included, is range-checked (registers `0..15`, shift counts `0..63`, displacements and `cmp`/arithmetic immediates 32-bit, `mov-ri` constants in `[-2^63, 2^64)`, no floats).
- **Targets & labels**: every call/jump target must be a known runtime ABI, an `(extern ...)` declared at top level before its first use, or a label of the routine. Local labels start with `NAME.`, with no duplicates and no `NAME.L<digits>` (generated labels cannot be jumped to). Routine names may not contain `.`, and a routine may not redefine a label already emitted.
- **GC & ABI call-graph checks**: a call or jump to a GC-capable routine (an explicit table, any global `rt_alloc*`/`rt_gc*`/`*_alloc*` name, `(extern x gc)`, and every indirect `call-r`/`jump-r` unless written `nogc`, which is an unchecked assertion) from a routine not marked `(may-gc)` is rejected. The `nogc`/`fatal` ABI entries (tables and every `(extern x nogc|fatal)` in a registered routine; [`xa-sys-fn-onto`](../src/xa_rt_prims.aln#L3903) refuses unregistered routines) are **machine-checked** against the emitted runtime call graph by [`xa-sys-selftest`](../tests/alien_s_selftest.aln#L5921), where `call-r`/`jmp-r` count as reaching the allocator; [`rt_fatal`](../src/xa_rt_gc_io.aln#L10518) and [`rt_sb_unwind_cstr`](../src/xa_rt_gc_io.aln#L10942) are axiomatic noreturn roots.
- **Callee-saved clobbers**: writes to callee-saved registers (`rbx`, `rsp`, `rbp`, `r12`–`r15`) not listed in `(clobbers ...)`, including through `raw`, are rejected.
- **Per-path stack discipline & `rsp`/`rbp` restrictions**: `push`/`pop` depth must be `0` at `ret`, external jumps, tail-calls, and epilogues. A `jump` or `jump-if` to a local label records the depth it arrives with, and every path into that label (jumps, fall-through, backward jumps) must agree (so a value pushed before a forward jump may be popped after the merge); `if` arms and loop exits must agree (unreachable arms are ignored). `rsp` (and `rbp` in a prologued routine) may appear only as a destination, a memory base, or a compare operand, so no op can copy or combine it into another register; stores with base `rsp` and `lea` of `rsp` are rejected.
- **Reachability**: a statement after a terminator (`ret`, `jump`, `tail-call`, `epilogue`, `epilogue-tail`, `jump-r`, `break`, `continue`, or a call to a `fatal` routine) is rejected until the next label, and a routine whose end is reachable is rejected.
- **Frame rules**: `prologue` may appear once at top level, preceded only by straight-line frameless code (no `label`/`entry`, no push outstanding, no jump, call, or address-of a label of this routine, no write to a callee-saved register without `(clobbers ...)`, and no memory access through `rbp`, which would hit the caller's frame; a cap check or argument test may come first), never after an `entry`. A jump to a machine-checked `fatal` ABI routine (e.g. [`rt_io_err`](../src/xa_rt_gc_io.aln#L4205), [`rt_prim_oob`](../src/xa_rt_prims.aln#L901)) is allowed from inside a frame since it never returns. `rbp` is never written; direct `rbp`-relative accesses (sys and raw) must hit local slots `-40 .. -(8*(N+1)+RAW)`. `ret` and any jump to a non-local target are rejected in a prologued routine (use `epilogue` / `epilogue-tail T` with `T` outside the routine). Because existing hand assembly does not 16-byte align frames, raw bytes need only be a multiple of 8.

### What the Frontend Does Not Check

- That a `(may-gc)` routine spills and reloads its own live pointers around a GC-capable call.
- That caller-saved registers are not live across a call.
- Implicit register effects (`mul`/`div`/`cqo` write `rax`/`rdx`, `syscall` writes `rax rcx r11`, shifts read `cl`, `div` reads `rdx:rax`; these are recorded but do not drive any check).
- That argument registers hold what the callee expects (parameter registers and `(result r)` are documentation plus local-name aliases, with distinct registers required).
- Pointers derived with `(lea rbp ..)` and then moved through another register.
- A routine that writes `rsp` directly (it requires `(clobbers rsp)` and is then on its own).
- A label collision with a hand-written routine emitted later (caught only by the selftest's duplicate-label check).
- Memory safety or machine-code correctness (only the push/pop depth rules above are checked).
- Note: `raw` rejects calls, jumps, labels, `call-r`/`jmp-r`, and every op outside the straight-line whitelist.

### Pre-Lowered Shipped Artifact & Compile Cost

The shipped compiler emits the **pre-lowered** instruction lists rather than running the Alien-S frontend on every compile:

- `make lowered` ([`tests/alien_s_gen_lowered.sh`](../tests/alien_s_gen_lowered.sh) + `make assemble`) lowers every registry group with the live frontend (full lint) into the generated `xa-sys-lowered-*` region at the end of [`src/xa_rt_prims.aln`](../src/xa_rt_prims.aln).
- `make lowered-vm` regenerates the same artifact via the cold C Stage-0 VM (~0.5 s); `make lowered-check` verifies `native == C VM == committed`.
- The one-time generation takes seconds; per-invocation compiles do zero Alien-S lowering. [`./tests/run_alien_s_selftest.aln`](../tests/run_alien_s_selftest.aln) fails if the committed artifact is stale or differs from fresh live lowering.

### Ported Routines, SHA-256 Milestones & Self-Test

All ported routines live in one registry ([`xa-sys-ported-routines`](../src/xa_rt_prims.aln#L47)):

- **Core pairs, predicates, lists & vectors**: [`rt_b_cons`](../src/xa_rt_prims.aln#L49), [`rt_cons_slow`](../src/xa_rt_prims.aln#L63), [`rt_b_car`](../src/xa_rt_prims.aln#L79), [`rt_b_cdr`](../src/xa_rt_prims.aln#L90), [`rt_ret_nil`](../src/xa_rt_prims.aln#L101), [`rt_ret_t`](../src/xa_rt_prims.aln#L102), [`rt_err_pair`](../src/xa_rt_prims.aln#L103), the `cxr` family, [`rt_b_null`](../src/xa_rt_prims.aln#L108)/`rt_b_not`, `rt_b_pairp`/`symbolp`/`stringp`/`numberp`/`functionp`, [`rt_b_eq`](../src/xa_rt_prims.aln#L117), [`rt_b_length`](../src/xa_rt_prims.aln#L118), [`rt_b_member`](../src/xa_rt_prims.aln#L167), plus (1:1 and byte-identical) [`rt_b_list`](../src/xa_rt_prims.aln#L726)/[`rt_bl_slow`](../src/xa_rt_prims.aln#L761), [`rt_b_reverse`](../src/xa_rt_prims.aln#L781)/`rt_rev_slow`, [`rt_fbip_reverse`](../src/xa_rt_prims.aln#L821)/`rt_frev_copy`, [`rt_b_nth`](../src/xa_rt_prims.aln#L850), [`rt_b_elt`](../src/xa_rt_prims.aln#L877), [`rt_prim_oob`](../src/xa_rt_prims.aln#L901), [`rt_vec_rem_chk`](../src/xa_rt_prims.aln#L902), [`rt_b_vec_ref`](../src/xa_rt_prims.aln#L931), [`rt_b_vec_len`](../src/xa_rt_prims.aln#L963), [`rt_b_vecp`](../src/xa_rt_prims.aln#L987) (fast path and slow path are separate routines because only straight-line frameless code may precede `prologue`).
- **SHA-256 / HMAC-SHA256 & node auth**: [`rt_nsec_sha_init`](../src/xa_rt_prims.aln#L216)/`sha_block`/`sha_update`/`sha_final`/`hmac`/`ct_eq`, the `sha256` / `hmac-sha256` builtins, and the `nsec`/handshake routines ([`rt_nsec_env_get`](../src/xa_rt_prims.aln#L1004), cookie, bind address, MAC, [`rt_nsec_server_hs`](../src/xa_rt_prims.aln#L1129)/`client_hs`, [`rt_hs_reg`](../src/xa_rt_prims.aln#L1375)/[`rt_hs_rel`](../src/xa_rt_prims.aln#L1462); negative-auth tests in [`tests/act_auth_check.sh`](../tests/act_auth_check.sh) [Python] and [`tests/node_auth_check.sh`](../tests/node_auth_check.sh) [bash + `hmac-sha256` builtin, no Python, proving a wrong cookie and a 1-bit-flipped MAC are rejected]).
- **Float printing/parsing**: [`rt_ryu`](../src/xa_rt_prims.aln#L3142) (Ryu shortest-decimal printer) and [`rt_el_scan`](../src/xa_rt_prims.aln#L2789) (Eisel-Lemire parser), 1:1 ([`bench/f64_bench_run.aln`](../bench/f64_bench_run.aln), edge cases in [`tests/regress/f64_edge_parse.aln`](../tests/regress/f64_edge_parse.aln)).
- **Cold syscall wrappers**: [`rt_b_sys_argv`](../src/xa_rt_prims.aln#L1512)/`stat`/`mkdir`/`rename`/`unlink`/`time_ns`/`readdir`/`exec`, [`rt_os_close_gt2`](../src/xa_rt_prims.aln#L1770)/`mmap_buf`/`grow_buf`, [`rt_sexec_try_pfx`](../src/xa_rt_prims.aln#L1852), [`rt_b_unix_write`](../src/xa_rt_prims.aln#L2729)/`close`/`write_bounded` (groups `os-cold`, `ux-write-*`; regress `cold_sys_exec`, `cold_sys_fs`, `cold_unix_write`).

**Milestone 1 / 2a / 2b SHA-256 notes**:

- Milestone 1 and the 1:1 SHA-256/HMAC port (Milestone 2a) emit bytes identical to the old hand assembly; only eight internal label names in [`rt_b_length`](../src/xa_rt_prims.aln#L118) and [`rt_b_member`](../src/xa_rt_prims.aln#L167) changed, so those oracles are compared modulo consistent local-label renaming ([`xa-sys-eq-mod-labels`](../tests/alien_s_selftest.aln#L4005)).
- The shipped SHA-256 core (**Milestone 2b**) is digest-identical but intentionally **not** byte-identical: [`rt_nsec_sha_block`](../src/xa_rt_actors.aln#L5718) and [`rt_nsec_sha_final`](../src/xa_rt_prims.aln#L441) use `ror32`/`load32`/`bswap32`/`store32` (all other SHA/HMAC routines match the 1:1 port). The 1:1 port stays as the selftest baseline, and the shipped group must equal it plus exactly three documented rewrites (rotate, big-endian load, big-endian store).
- **Measured SHA-256/HMAC speedup ([`bench/hmac_bench_run.aln`](../bench/hmac_bench_run.aln))**: on 64 MiB in 1 MiB chunks / 300,000 small MACs (pinned, interleaved), median wall time is **~29% faster on bulk** and **~16% faster on small messages** (independent reproduction; the author's own runs measured 26% / 23%).

**Self-test ([`tests/alien_s_selftest.aln`](../tests/alien_s_selftest.aln))**: run via [`./tests/run_alien_s_selftest.aln`](../tests/run_alien_s_selftest.aln) (the `alien-s-selftest` step of `build/alien-runner` / [`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln)), appended to compiler source and run in a scratch binary (never shipped). Asserts exact equivalence against hand-written reference lists (`xa-sys-ref-*`), mutant detection, deterministic lowering with unique generated labels, machine-checked `nogc`/`fatal` call-graph claims, and **~200 negative cases** (non-`may-gc` allocation, bad register, unknown op, unbalanced `if`, `raw` escapes, push/ret and `rsp`/`rbp` stack tricks, frame and label misuse, out-of-range immediates, duplicate routine definitions).

---

## Portable AIR Backend & Multi-Target Status

**AIR** (Alien Intermediate Representation; full specification in [`AIR.md`](AIR.md)) is Alien's target-neutral SSA IR designed to replace the x86-64-coupled legacy IR ([`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln)) and share the frontend, optimizer, register allocator, runtime, and GC across multiple architectures:

```text
.aln source ──► AST (macros, xa_opt, caps, uniqueness, Lean, -O2 AST rewrites)
                  │
                  ▼  src/xa_air_lower.aln
                AIR-H (high-level ALIEN semantics + pinned type/range/uniqueness facts)
                  │  src/xa_air_opt.aln (H passes + legalize)
                  ▼
Alien-S v2 ──►  AIR-L (portable machine words, explicit traps/safepoints/effects)
(src/xa_air_rt*)  │
                  ├──► x86-64 kit  (src/xa_be_x64.aln) ──► shared MIR RA (src/xa_air_ra.aln) ──► ELF64
                  └──► AArch64 kit (src/xa_be_a64.aln) ──► shared MIR RA (src/xa_air_ra.aln) ──► ELF64
```

- **Targets & modes**:
  - `--backend air`: AIR codegen linked with the legacy x86-64 runtime.
  - `--backend air-m4a` / `--backend air-m4b`: AIR codegen linked with the **portable Alien-S v2 runtime** (`src/xa_air_rt*.aln`, Wave 1 + Wave 2).
  - `--target aarch64-linux`: full AArch64 ELF64 cross-compilation using [`src/xa_be_a64.aln`](../src/xa_be_a64.aln) + the portable runtime (tested under `qemu-aarch64` when present).
- **Separate compilation**: `XAO7` (carrying `BTBL` backtrace symbol tables) and caches (`XSG8`/`XIF1`/`XPL2`) carry an explicit target-architecture tag so x86-64 and AArch64 artifacts cannot be mixed, and `alien-link --backend air-m4b` (`--target x86_64-linux-air`) links x86-64 portable AIR objects.
- **Portable dispatch, RA & allocation**: AIR lowering ([`src/xa_air_lower.aln`](../src/xa_air_lower.aln)) emits portable O(1) multiplicative perfect-hash symbol `case` dispatch and dense jump-table / balanced-BST integer `case` dispatch for both x86-64 and AArch64; the shared MIR allocator ([`src/xa_air_ra.aln`](../src/xa_air_ra.aln)) uses hole-aware call/safepoint crossing, edge-copy coalescing hints, and a post-RA soundness checker; and x86-64 `l.alloc` ([`src/xa_be_x64.aln`](../src/xa_be_x64.aln)) uses a cold-safepoint fast path (`rax`/`rcx` hot clobber only, with RA-planned out-of-line slow-path register saves).
- **Self-test targets**: `make air-m2-selftest`, `make air-m3-selftest`, `make air-m4a-selftest`, `make air-m4b-selftest`, `make air-m4b-jit-selftest`, `make air-m4b-templates-check`, `make air-m5a-selftest`, `make air-m5b-selftest`, `make air-m6-selftest`, `make air-m6-selfhost`, `make legacy-callgraph-check`, plus phase 23 of `alien-test` ([`tests/regress/`](../tests/regress/) across `air`, `air-o2`, `m4b`, `a64`).
- **AIR under a 64 KiB nursery**: phase 23 runs the AIR and AArch64 modes only at the default heap, and `alien-fuzz` compares `-O1`/`-O2`/GC64K on the legacy ELF backend only, so collection-heavy AIR paths need their own coverage. [`../tests/opus1_r5_air_gc_fuzz.aln`](../tests/opus1_r5_air_gc_fuzz.aln) (`[COMPILER=...] ./tests/opus1_r5_air_gc_fuzz.aln [--seed N] [--count K]`) generates random allocation-heavy programs and requires byte-identical output from `elf -O1` (reference), `elf -O2`, `air-m4b`, `air-m4b -O2`, `aarch64` and `aarch64 -O2`, each at the default heap and again under `--gc-size 65536` (AArch64 through `qemu-aarch64` when present). The `opus1_r5_gc64k_*` regress cases cover the same gap inside phase 23 by re-executing themselves with `--gc-size 65536`.

---

## Known Issues & Open Work

Status verified against `main` through `d279d36` (2026-12-03). IDs refer to the 2026-12-02/03 adversarial reviews.

[`../tests/regress/KNOWN_AIR_DIVERGENCES`](../tests/regress/KNOWN_AIR_DIVERGENCES) is the exact machine-checked list of regress divergences on the AIR/AArch64 modes (`alien-test` phase 23 reports listed entries as `[KNOWN]`, never `PASS`, and **fails** the phase with `[FIXED-KNOWN]` as soon as a listed case starts passing so the fixing commit must delete its entry). Only **2 entries** remain, both for `INTENTIONAL-futures-in-messages` (all 12 `BE-4/OPT-7` entries are resolved).

### Correctness & Parity (Open)

- **Tail calls from `struct`/`data`/`pvec` (or multi-value) return-guarded functions to unverified callees**: [`rt_tail_guard`](../src/xa_air_rt.aln#L6751) (Port-W3 `7470df0`) gives O(1)-stack tail calls across all backends (`elf`, `air`, `air-m4b`, `aarch64-linux`) for all primitive return guards (`-> any`, `-> i64`, `-> f64`, `-> str`, `-> list`, `-> vec`, `-> map`, packed vectors, etc.), including dynamic `funcall`/`apply` and multi-value callees, and direct mutual `struct`/`data`/`pvec` tail recursion sharing the same guard also runs in O(1) stack. Only tail calls from a `struct`/`data`/`pvec` (or multi-value) return-guarded function to a callee that does not statically prove the same guard (for example, an opaque closure via `funcall`/`apply`) still check the return value after the call and grow the stack on every backend.
- **Leaked futures on the default backend (legacy runtime)**: a [`future`](api-reference.md#zero-capability-pure-concurrency) dropped without ever being forced retains its 4 KiB block and result message for the life of the process; errored futures and futures shared with another thread are also never freed (forced, unshared futures have been freed since 2026-12-02). The portable runtime reclaims all of them.

### Intentional, Documented Divergences

- **Futures in actor messages**: allowed on the portable runtime (`--backend air-m4b`, `--target aarch64-linux`), rejected with `Unserializable message value` on the default backend and `--backend air`, and rejected everywhere for remote TCP messages (2 [`KNOWN_AIR_DIVERGENCES`](../tests/regress/KNOWN_AIR_DIVERGENCES) entries: `adv5_rtsys4_future_in_message` on `m4b`/`a64`, tagged `INTENTIONAL-futures-in-messages`).
- **Pointer identity & handle ordering**: `eq` on bignums, strings, floats, and other heap values is implementation-defined (use `equal`); [`map-keys`](api-reference.md#persistent-32-way-hamt-maps-map) relative order among closures (`#<fn>`), futures (`#<future>`), or distinct `NaN` keys is unspecified (every other key kind, including `f64-vec`, `f32-vec`, `i32-vec`, and `u8-vec`, has a strict total order; see [Language Guide](language-guide.md#canonical-map-keys-order)).

### Recently Resolved on `main`

| Finding / Item | Resolution | Commits & Regression Tests |
|---|---|---|
| **`M4b-CaseAndRA` + `ExpAndRun`: O(1) AIR `case` dispatch, hole-aware RA, cold-safepoint `l.alloc` & 14 `exp`/`xa_run` fixes** | Added portable O(1) symbol `case` PHF and dense jump-table / balanced-BST fixnum `case` dispatch across x86-64 & AArch64 ([`src/xa_air_lower.aln`](../src/xa_air_lower.aln)), hole-aware RA call/safepoint/clobber crossing + edge-copy coalescing + post-RA soundness checker ([`src/xa_air_ra.aln`](../src/xa_air_ra.aln)), cold-safepoint `l.alloc` (`rax`/`rcx` hot clobber only with RA-planned out-of-line slow-path register saves), copy+load peephole, and masked direct jump-table indexing ([`src/xa_be_x64.aln`](../src/xa_be_x64.aln)), shrinking [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) from `539,583` to `521,447` B (`-18.1 KB`); plus all 14 [`lib/exp`](../lib/exp/) and [`tools/xa_run.aln`](../tools/xa_run.aln) security/perf fixes ([`xar-which`](../tools/xa_run.aln#L904) CWD hijack, `BASH_FUNC_`/`SHELLOPTS`/40-hop symlink-chain hardening, `jsonrpc` depth-128/129 & 4300-digit BigInt IDs, `jsonl` trailing-LF recovery, `json` UTF-8 dedup, `sse` O(K log K) merge sort, `fs_safe` trailing-slash guard, raw stdout/stderr). | `9ec5a7c` (`case_mixed_int`, `case_sym_edge`, `case_sym_phf_large`, `case_tail_mv`, [`xa-be-x64-adj-evict-selftest`](../src/xa_be_x64.aln#L13595), [`xa-be-x64-jtbl-mask-selftest`](../src/xa_be_x64.aln#L13613), `exp_jsonrpc_regress_test`, `exp_sse_regress_test`) |
| **Streaming reader, experimental JSON & XAO7** | The merge measured up to **4.6x** the old Lisp reader's throughput, up to **31.4%** less time on AIR-M4b for experimental JSON, and **12.67%** less time on a warm 23-module AIR link. These are point-in-time comparisons, not current timings. | `2078d63` (`make test-exp`, `alien-link --self-test`) |
| **Fix-NeonTypes-LinkerAndTypes + AIR `(pvec T)` guards** | Phase-2 `XIF1` refinement + `XSG8` signature cache for cross-unit type aliases and generic structs, full AIR `(pvec T)` parameter & return runtime guards (`KNOWN_AIR_DIVERGENCES` stays at 2), `vecp`/`pairp` narrowing, call-graph return-inference fixpoint, and `xa-try` thunk checking (+47 regress suites). | `d279d36` (`alien-link --self-test`, Phase 23 `592/592`) |
| **AArch64 NEON SIMD + Verifier Soundness F1–F5** | Added 128-bit AArch64 NEON lowering for AIR `v.*` ops & vector/byte-scan kernels (`1.5x–7.0x` speedup, 94 LLVM-verified encodings, 100% byte-identical x86-64 output); fixed Lean guarded `or` lowering, `aUtdInt` unvalidated arithmetic, unvalidated struct patterns, and portable AIR list `length`/`nth` sandbox fuel (`179.7 s -> 0.92 s` DoS stop). | `6021014` ([`tests/air_m5a_neon/neon_exec.aln`](../tests/air_m5a_neon/neon_exec.aln), `run_air_m5a_selftest`) |
| **Compiler/GC/6-Arg Self-TCO/IO/Verifier Audit Wave** | 18 fixes (+37 regress suites): `-O2` 4–6 arg self-TCO register clobber, old-space trim after major GC, bounded major-GC to-space, `proc-wait` drain, exact-16 MiB `read-line`, nested `else` binding vs top-level catch-all, and asymmetric `or`-pattern fail-closed rejection. | `58cd664` (`Phases 0/15/17/23`) |
| **`XAO7` `BTBL` Backtraces + AIR `statx` Fallbacks & Tool Soundness** | Upgraded XAO binary format to `XAO7` with `BTBL` backtrace symbol tables & non-user barriers across `elf`, `air-m4b`, and `aarch64-linux`; added all 11 portable AIR `statx -> newfstatat` fallbacks; fixed `alien-opt` dotted imports, `alien-ir-verify` `or`/MIR `h.catch-ret` checks, and `alien-air-eval` (`86/86`). | `e0bdc52` (`alien-link --self-test`, `alien-air-eval`, `alien-ir-verify`) |
| **5-Class Transfer Pool, Keyed-Wymix Symtab, MV Contracts & Lean 512** | Added 5-class transfer pool, HashDoS-resistant keyed-`wymix` symbol interning (`df40a87`, `e6c37ab`), MV `--check-contracts` ensures, `fs_safe` `xa-try` stat probes (`!fs-ro !try`), and Lean 4 `-O2` `mov-mi64`/`mov-rm32` models reaching **512** kernel-checked theorems (`0 sorry`). | `df40a87`, `dd6d571`, `e6c37ab` (`make verify`, `test-exp`, `p5_neon_cgap_r3*`) |
| **100% (`835/835`) M4b Templates, Portable SIMD & M4b User-Code Speedups** | Preassembled all `835/835` portable x86-64 runtime routines into [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) (`-62%` `air-m4b` compile insns) + added `bytes-*` builtins to [`stage0_vm.c`](../bootstrap/stage0_vm.c) for exact legacy-free `air-m4b` Stage-1 == Stage-2 == Stage-3 cold bootstrap; added portable AVX2/SSE2 SIMD (`0.51x–0.85x` vs legacy, opcodes `164..176`) and inline AIR fast paths (`-47.5%` M4b compiler speed). | `30198ef`, `9512205`, `bc965f5` (`air-m4b-templates-check`, `p_simd_kernels`, `run_air_m4b_selftest`) |
| **M6 Legacy-Free Self-Host, x86-64 AIR W^X JIT, Portable Features & Zero Legacy Call-Graph Edges** | Landed exact legacy-free `air-m4b` Stage-2 == Stage-3 fixed point (`air-m6-selfhost`), portable `--profile`/`--profile-json`/`--trace`/`--check-contracts`/`--aln-manifest`/REPL/`--compile-daemon`, x86-64 AIR W^X JIT + `PT_NOTE` + live AArch64 `--jit-aln` (`air-m4b-jit-selftest`), portable `--fast --backend air-m4b` daemon ([`xa-unix-daemon-serve-air`](../src/xa_comp_mod.aln#L6397)), x86-64 AIR XAO linking, and zero references from portable/AIR code into legacy files (`legacy-callgraph-check --live`). | `8300add`, `f7b72c5`, `ffa71c6` (`air-m6-selftest`, `air-m6-selfhost`, `air-m4b-jit-selftest`, `legacy-callgraph-check`) |
| **Port-W3: O(1)-Stack `rt_tail_guard`, Mutual Struct/ADT/pvec TCO & AIR Unbound-Var Parity** | Moved [`rt_tail_guard`](../src/xa_air_rt.aln#L6751) into portable [`src/xa_air_rt.aln`](../src/xa_air_rt.aln) (and AArch64 [`src/xa_be_a64.aln`](../src/xa_be_a64.aln) [`rt_tail_guard`](../src/xa_be_a64.aln#L16191)), enabled O(1)-stack mutual struct/ADT/pvec TCO and primitive `-> T` `funcall`/`apply`/MV tail calls across all backends, and aligned AIR compile-time unbound-variable (`Unbound variable: X`) & arity diagnostics with legacy `elf`. | `7470df0` (`w3_*` regress suites, `run_air_m4b_selftest`) |
| **`P5` + `Codex-Perf`: AIR x64/A64 codegen peephole & frame trim + XAO/eval perf** | MIR-to-IR peephole, frame trimming, bool-join threading, 2-insn `test + jcc` fusion, SIB/register-offset addressing, and fast MIR emit across x86-64 & AArch64 (`-1.01 MiB` / `-8.2%` AIR compiler binary, `-15%`–`-27%` runtime cycles, `-13%` compile cycles, `0` bad opcodes); plus batched XAO alias checks (`-17.4%` warm link) and `alien-eval` fast paths (`-18.8%` `eval-symbolic`). | `f35fa03`, P5 merge (`xa-be-{x64,a64}-selftest`, `alien-ir-verify --self-test`) |
| **`W5`: AIR compile-time, RSS & portable-runtime perf + `bench/air_perf_gate.aln`** | Persistent-LCA O(\|Δ\|) H-opt fact maps, compact shared RA clobber vectors, single-pass fused parallel `air-m4b`, fast SWAR symbol table + `weak-sym-dirty` GC sweep, SWAR `parse-lisp`/`slice-to-symbol`, cutting `air-m4b` self-compile from `3.53× -> 1.45×` (`-1.75 GB` RSS) and `parse-audit` to `0.80–0.86×` vs legacy; added [`bench/air_perf_gate.aln`](../bench/air_perf_gate.aln). | W5 merge ([`bench/air_perf_gate.aln`](../bench/air_perf_gate.aln)) |
| **`BE-4`: Portable/AIR backtraces & sandbox fuel `< 0` parity (W2)** | Implemented portable [`rt_print_backtrace`](../src/xa_air_rt.aln#L3184), in-bounds `[cur+8]` `BTBL` symbol table (incl. lifted lambda attribution), frameless cold trap frames on x86-64/AArch64, `parse-lisp` newline parity, `prev_fp` delta cap, and aligned [`rt_sandbox_tick`](../src/xa_air_rt_w2_sb.aln#L456) to `< 0`. Cleared **all 12 `BE-4/OPT-7` entries** from `KNOWN_AIR_DIVERGENCES`. | W2 merge (`w2_air_backtraces`, `w2_air_inline_trap_bt`, `w2_air_bt_rev_fixes`, `w2_air_bt_jit_poison`, `w2_air_bt_fp_cap`, `w2_sandbox_fuel_boundary`) |
| **P1–P4 Performance Wave** | `alien-verify` 28–91× faster, `alien-opt` 1.3–1.8×, `alien-lean` 1.6–3.2×, `alien-test` ~1.8× (Phase 23 176s → 66.6s w/ live `qemu-aarch64`), `alien-render` 3.4–3.9×, `alien-fmt` 2.0× macro discovery, frontend/assembler -27% self-compile wall, portable runtime 5.0× `parallel-batch` & 3.7× lock-free SWAR symbol interning (both beating legacy). | `02f2722`, `5a6b4be` |
| **`DF-8`: `f64-vec-sum` / `f64-vec-dot` / `f64-vec-axpy` FMA & 4-chunk parity** | Added `l.fma` (`fma`/`f32-fma`) to AIR / Alien-S v2, runtime [`rt_has_avx2_fma`](../src/xa_be_a64.aln#L3148) feature detection on `air-m4b` (and `1` on AArch64), matching 4-chunk + 16-acc/4-lane FMA reduction kernels in [`src/xa_air_rt_w1_data.aln`](../src/xa_air_rt_w1_data.aln), and fused `f64-vec-axpy` delegation in `alien-eval`. | `c33ff61`, `8bd40c4` (`w4_f64vec_order`, `w4_f64vec_axpy_fma`) |
| **`DF-10`: Lenient type checks in `bytes-concat`, `string-join`, `slice-eq`** | Replaced silent `""`/`nil` returns on non-list, improper-list, non-string, and non-slice arguments with strict type errors across legacy, portable AIR, and `alien-eval`. | `c33ff61` (`w4_df10_*`) |
| **`DF-11`: `--jit-aln` `(parse-lisp nil)`** | Switched [`xa-std-parse-lisp`](../src/xa_stdlib.aln#L573) from `(len src)` to `(string-length src)` so non-string inputs consistently raise `Expected string` across AOT, `--jit-aln`, and `alien-eval`. | `e47e2e2` (`w1_df11_parse_lisp_nil`) |
| **`alien-eval` error-message wording parity** | Aligned [`tools/xa_eval_ext.aln`](../tools/xa_eval_ext.aln) diagnostics with compiled code (apply limit, `string-append`/`cat`, arity messages, `-`/`fx-`, packed vector element & improper-list errors, `vec-len`/`pmap-vec`/`xa-try`). | `e47e2e2`, `8bd40c4` (`w1_eval_error_wording_parity`, `w1w4_rev_fixes`) |
| **`alien-link` / `--xao-cache` output alias guard** | Added [`xal-output-cache-alias`](../tools/xa_xao_linker.aln#L7679) in [`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln) rejecting `--out-elf` paths (existing or not yet created, including symlinks, dangling symlinks, and trailing slashes) that alias the XAO cache key file, plan file, cache directory, or private staging directory. | `e47e2e2`, `8bd40c4` ([`xal-st-alias-expect-hit`](../tools/xa_xao_linker.aln#L9497) self-tests) |
| **W8: AIR/AArch64 TCP/actor coverage, `alien-ir-verify --air`, and deterministic symbol hash test** | Extended [`act_tcp_check`](../tests/act_tcp_check.sh), [`act_auth_check`](../tests/act_auth_check.sh), [`node_auth_check`](../tests/node_auth_check.sh), [`act2_oom_check.aln`](../tests/act2_oom_check.aln), and `build/alien-runner` ([`tools/xa_run_tests.aln`](../tools/xa_run_tests.aln)) to `air-m4b` + live AArch64 (fixing 4 portable TCP/actor bugs in [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln)), added AIR-H/AIR-L/MIR CFG verification (`alien-ir-verify --air` / `--air-file`, now 63+ negative AIR faults), and added deterministic `rt2_symbol_intern_hash_safety` across all 8 modes. | `dbcee75`, `e0bdc52` (`rt2_symbol_intern_hash_safety`, `alien-ir-verify --self-test`) |
| **`P4-AIR`: Portable AIR (`air-m4b`) & AArch64 compile-time and runtime optimizer** | Eliminated full CFG/idom recomputation in `xa-air-opt-l-tag-cse` (single-pred map + RPO reuse across `l-sr`/`prune`/`tag-cse`/`dce`), inlined 0/1-dst `valtbl` rebuild, added wrapping `i64` `l.add`/`l.sub` immediate reassociation; converted RA records and `a64-frame`/`ctx` to flat `vec` + pre-resolved `xloc-map` + hoisted targets + streaming AArch64 fused shaker refs; added non-overlapping edge-copy coalescing hints, backward-`acc` + multi-label branch inversion, dead-move & cached-reload re-feeding, `mov+add/sub->lea`, consecutive `add/sub` folding, `mov 0->xor` across `align16`, and zero-spill `r11` SIB `l.loadx`/`l.storex` fast paths. | `f73a1c9` (`p4_air_add_sub_reassoc`, `p4_air_peep_branch_mov`, `p4_air_tag_cse_spred`) |

### Test-Coverage Gaps

- The Lean "live IR" gate ([`bench/verify/`](../bench/verify/)) covers only the legacy code generator; AIR-H/AIR-L/MIR CFG, SSA, P1, and R1–R4 invariants are machine-checked by `alien-ir-verify --air` (and `--self-test`), and AIR lowering / instruction selection is differentially tested but not formally proved in Lean.
- Live x86-64 `air-m4b` JIT, sandbox, and zero-legacy `defmacro` self-host runs are now gated by `make air-m4b-jit-selftest` ([`tests/run_air_m4b_jit_selftest.aln`](../tests/run_air_m4b_jit_selftest.aln), 78 checks), while [`examples/remote_jit_tcp.aln`](../examples/remote_jit_tcp.aln) in `make examples` still invokes the default `elf` backend. `rt2_symbol_intern_hash_pattern` is skipped on AArch64 (timing-based self-check under `qemu`), while its deterministic companion `rt2_symbol_intern_hash_safety` runs on all 8 modes including `a64`.

### AIR Retirement Plan (`AIR.md` Milestone M6)

All portable AIR feature parity, JIT, SIMD, template, decoupling, and legacy-free self-hosting prerequisites have landed on `main`; the remaining work is Phase C tool retargeting, flipping the default backend to `air-m4b`, and deleting the legacy x86-64 backend:

- **Completed on `main`**:
  1. **Automated performance & compile-time gate**: [`bench/air_perf_gate.aln`](../bench/air_perf_gate.aln) (W5), plus 100% (`835/835`) preassembled x86-64 M4b runtime templates ([`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln), `-62%` compile insns), portable AVX2/SSE2 SIMD (`0.51x–0.85x` vs legacy), 128-bit AArch64 NEON SIMD (`1.5x–7.0x`), and inline AIR user-code fast paths (`-47.5%` M4b compiler speed).
  2. **Zero legacy call-graph edges**: All shared helpers moved out of [`src/xa_comp_expr.aln`](../src/xa_comp_expr.aln) and `src/xa_rt_*.aln`; gated statically and live by `make legacy-callgraph-check` ([`tests/legacy_callgraph_check.aln`](../tests/legacy_callgraph_check.aln) `--live`).
  3. **x86-64 AIR W^X JIT & live AArch64 `--jit-aln`**: Implemented with register-free far veneers, ELF `PT_NOTE` capability markers (`M4B_X64_JIT_V01` / `A64_AIR_JIT_V01`), zero-legacy `defmacro` self-hosting, and `make air-m4b-jit-selftest` (78 checks).
  4. **Portable-runtime feature parity**: `--profile`, `--profile-json`, `ALIEN_PROFILE_JSON=1`, `--trace`, `--check-contracts`, `--aln-manifest`, REPL, `--format-program`, `--compile-daemon`, and the portable warm daemon (`--backend air-m4b --daemon-start` / `--fast`, [`xa-unix-daemon-serve-air`](../src/xa_comp_mod.aln#L6397)) all work across `air-m4b` and `aarch64-linux` (`make air-m6-selftest`).
  5. **x86-64 AIR `XAO7` separate compilation**: `alien-link --backend air-m4b` (`--target x86_64-linux-air`) and `alien --xao-cache --backend air-m4b` emit and link `XAO7` objects with `BTBL` backtraces.
  6. **Legacy-free AIR self-host & C Stage-0 bootstrap**: `make air-m6-selfhost` proves exact `air-m4b` Stage-2 == Stage-3 fixed point, and [`bootstrap/stage0_vm.c`](../bootstrap/stage0_vm.c) `--bootstrap-entry` [`xa-compile-air-m4b-elf-packed`](../src/xa_comp_mod.aln#L14584) proves exact cold Stage-1 == Stage-2 == Stage-3 fixed point.
- **Remaining before flipping default & deleting legacy (~55k legacy lines)**:
  1. Retarget the Phase C tool call sites tracked in [`declared-tool-legacy`](../tests/legacy_callgraph_check.aln#L78) inside [`../tests/legacy_callgraph_check.aln`](../tests/legacy_callgraph_check.aln) (`alien`, `alien-link`, `alien-fuzz`, `alien-opt`, `alien-ir-verify`, `alien-test`, and [`Makefile`](../Makefile) default build/bootstrap rules) to `air-m4b`.
  2. Confirm final [`bench/air_perf_gate.aln`](../bench/air_perf_gate.aln) `--check` parity, flip the default CLI/Makefile/Stage-0 bootstrap backend from `elf` to `air-m4b`, and delete [`src/xa_comp_expr.aln`](../src/xa_comp_expr.aln), `src/xa_rt_*.aln`, and legacy-only definitions in [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln), [`src/xa_comp_analysis.aln`](../src/xa_comp_analysis.aln), and [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln).
