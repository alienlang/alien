# Alien Compiler & Runtime Internals

This document is the engineering reference for Alien's self-hosted compiler: the module layout, the AIR pipeline and native backends, optimization tiers, the memory and concurrency runtimes (including the opt-in ACR green-actor runtime), runtime authoring in Alien-S, and current known issues / open work.

For user-facing documentation, see the [Docs Index](README.md), [Language Guide](language-guide.md), [Concurrency Guide](concurrency-guide.md), [ACR Reference](ACR.md), [API & Builtins Reference](api-reference.md), [CLI & Tooling](cli-and-tooling.md), [Verification & Security](verification-and-security.md), and [Benchmarks & Charts](benchmarks.md). The IR itself is specified in [AIR](AIR.md).

## Table of Contents

1. [Compiler Architecture & Self-Hosting](#compiler-architecture--self-hosting)
   - [40-Module Source Layout (`src/`)](#40-module-source-layout-src)
   - [Bootstrap & Stage-2 == Stage-3 Fixed Point](#bootstrap--stage-2--stage-3-fixed-point)
   - [Typechecker & Frontend Pipeline](#typechecker--frontend-pipeline)
   - [Toolchain Support: Traits & Constrained Generics (`alien-render`, `alien-fmt`)](#toolchain-support-traits--constrained-generics-alien-render-alien-fmt)
   - [AIR Pipeline & Native Backends](#air-pipeline--native-backends)
   - [Deterministic Parallel Codegen](#deterministic-parallel-codegen)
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
5. [Runtime Authoring: Alien-S v2 & Typed Alien-S](#runtime-authoring-alien-s-v2--typed-alien-s)
6. [Known Issues & Open Work](#known-issues--open-work)
   - [Correctness & Parity (Open)](#correctness--parity-open)
   - [Intentional, Documented Behaviors](#intentional-documented-behaviors)
   - [Test-Coverage Gaps](#test-coverage-gaps)

---

## Compiler Architecture & Self-Hosting

Alien compiles pure S-expression ASTs through one portable SSA pipeline (AIR) into standalone, static, zero-libc Linux ELF64 executables for x86-64 and AArch64, `XAO7` objects for incremental builds, strict W^X in-process JIT code, and (through the source-level tools) kernel-checked Lean 4 proofs. The entire compiler ([`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln)) and all 14 native tools in [`tools/`](../tools/) (the CLI [`xa_cli.aln`](../tools/xa_cli.aln), parallel HMAC-SHA256-authenticated `XAO7`/`XSG8`/`XPL2`/`XIF1` linker [`xa_xao_linker.aln`](../tools/xa_xao_linker.aln), proof-carrying parallel E-graph optimizer [`xa_opt.aln`](../tools/xa_opt.aln), Lean 4 extractor [`xa_lean.aln`](../tools/xa_lean.aln), native certifying formal verifier [`xa_verify.aln`](../tools/xa_verify.aln), comment-preserving formatter [`xa_fmt.aln`](../tools/xa_fmt.aln), AIR/MIR CFG verifier and encoder cross-checker [`xa_ir_verify.aln`](../tools/xa_ir_verify.aln), human code-review & compact renderer [`xa_render.aln`](../tools/xa_render.aln), reference interpreter [`xa_eval_ext.aln`](../tools/xa_eval_ext.aln), AIR interpreter [`xa_air_eval.aln`](../tools/xa_air_eval.aln), differential fuzzer [`xa_fuzz.aln`](../tools/xa_fuzz.aln), self-test harness [`xa_self_test.aln`](../tools/xa_self_test.aln), executable script runner [`xa_run.aln`](../tools/xa_run.aln), and parallel test/examples/verify runner [`xa_run_tests.aln`](../tools/xa_run_tests.aln)) are written in pure-by-default Alien itself (zero mutable variables, dogfooding `!map`, [`with-arena`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), and [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency)).

Compiled Alien binaries and the compiler itself require **only the Linux kernel**. Day-to-day developer tooling (incremental XAO cache, script/test runners) additionally assumes a POSIX shell and standard coreutils/findutils. There are exactly two exceptions in the entire repo: the one-time cold `make bootstrap` needs a C11 compiler + `libm`, and `make verify` ([`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)) needs only `lean` (zero `python3`; failing closed without `lean`). See [CLI & Tooling](cli-and-tooling.md) for the full dependency matrix.

### 40-Module Source Layout (`src/`)

The compiler source is organized into **40 modular `.aln` files** (29 core modules plus 11 opt-in ACR modules) listed in `COMPILER_MODULES` in [`../Makefile`](../Makefile) and concatenated in dependency order (the order below) into [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln) via `make assemble` (or `build/alien --assemble src`). All compiler modules must remain **Stage-0 compliant** (`def`, `let`/`let*`, `->>`, `cond`, zero non-tail direct self-recursion, `xa-` namespace prefix, no sibling collisions) so they remain cold-bootstrappable through [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c).

| Role | Module | Responsibility |
|---|---|---|
| **x86-64 Encoder** | [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln) | x86-64 instruction set (opcodes `0..176`), direct ELF64 and W^X JIT streaming assembler, `-O2` running GC-slot counts (`xa-gcd-run`), radix-trie and hash-AVL helpers |
| **Embedded Standard Library** | [`src/xa_stdlib.aln`](../src/xa_stdlib.aln) | 100% tail-recursive Lisp parser ([`parse-lisp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)), `format-sexp`, 88-column `format-program`, canonical [`map-keys`](api-reference.md#persistent-32-way-hamt-maps-map) sort ([`xa-std-sort-keys`](../src/xa_stdlib.aln#L1528)), persistent `pvec-*` |
| | [`src/xa_stdlib_embed.aln`](../src/xa_stdlib_embed.aln) | Embedded stdlib S-expression AST serialized for standalone ELF64/XAO linking |
| **AIR Core, Lowering & FFI ABI** | [`src/xa_air.aln`](../src/xa_air.aln) | AIR-H / AIR-L data structures, op/type/effect/trap tables (`call.ext`/`call.ext.raw`), 10-bit capability mask (`0..1023`), header kinds and TC slots, parser, canonical printer, verifier |
| | [`src/xa_air_lower.aln`](../src/xa_air_lower.aln) | AST -> AIR-H lowering (continuation machine), closed-world `def-` guard elision and the unboxed `f64` internal calling convention, `(pvec T)`, struct and ADT guards, [`rt_tail_guard`](../src/xa_air_rt.aln#L7039) classification, interprocedural effect fixpoint, and AIR-H -> AIR-L legalization (including vector shape facts) |
| | [`src/xa_ffi_abi.aln`](../src/xa_ffi_abi.aln) | `(export-c ...)` / `(extern-c ...)` parsing, closed v1 FFI type and ABI validation, `--lib-prefix` collision checks, and deterministic C99/C++ `--emit-header` generation |
| **Portable Runtime & OS PAL (Alien-S v2)** | [`src/xa_air_rt.aln`](../src/xa_air_rt.aln) | Alien-S v2 privileged compiler, hierarchical `(impl ...)` target-chain dispatch, Typed Alien-S expander (`xa-air-rt-s-*`), and the core runtime (pairs, strings, vectors, symbols, copying GC, `rt_tail_guard`) |
| | [`src/xa_air_rt_pal.aln`](../src/xa_air_rt_pal.aln) | OS Platform Abstraction Layer (`rt_pal_*` for Linux static syscalls, Linux `--lib` pthreads, and Apple `libSystem` public ABI), FFI marshaling and `ffi-*` builtins, and linearizable `--lib` lifecycle routines |
| | [`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln) | BigInt (including 2-limb u64 format and 18-digit chunk parsing), IEEE-754 `f64`, Ryu shortest-decimal printer, Eisel-Lemire parser |
| | [`src/xa_air_rt_w1_data.aln`](../src/xa_air_rt_w1_data.aln) | HAMT maps, slices, packed vectors (AVX2/SSE2 and 128-bit NEON kernels, FMA 4-chunk `f64-vec` reductions), bytes, SHA-256/HMAC-SHA256 |
| | [`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln) | Closures, HOFs, arenas, 2-generation GC with remembered set, 16K keyed-wymix symbol table, OS/file/`AF_UNIX` syscalls (`statx -> newfstatat` fallback), CLI driver flags, native S-expression parser/formatter |
| | [`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) | Sandbox, fuel metering, `seccomp-bpf`, W^X JIT |
| | [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) | Work-stealing pool, futures, actors, monitors, 5-class transfer pool, distributed TCP |
| | [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) | Reader and shard list for the preassembled x86-64 runtime templates (format, decoder, packed record index) |
| | `src/xa_air_rt_x64_tmpl_{core,num,data,sys,sb,par,pal}.aln` | Generated tables of preassembled x86-64 templates (including `-O2` GC-slot variants), one self-contained shard per portable runtime source module, linked by x86-64 compiles instead of lowering each routine |
| **AIR Optimizer & Register Allocator** | [`src/xa_air_opt.aln`](../src/xa_air_opt.aln) | Target-neutral AIR-H and AIR-L optimization passes (`xa-air-opt-*`) |
| | [`src/xa_air_ra.aln`](../src/xa_air_ra.aln) | Shared MIR register allocator: liveness, hole-aware linear scan, parallel-copy resolver, frame layout and scrub plans, `O(N)` sandbox allocator, post-RA checker (`xa-air-ra-*`) |
| **Target Backend Kits** | [`src/xa_be_x64.aln`](../src/xa_be_x64.aln) | x86-64 kit: MIR builder, instruction selection (AVX2/SSE2 SIMD), frames, streaming peephole, emitter, checker, W^X JIT |
| | [`src/xa_be_a64.aln`](../src/xa_be_a64.aln) | AArch64 kit: ARMv8-A encoder, ELF64 writer, MIR builder, instruction selection (128-bit NEON SIMD), frames, emitter, checker, standalone program builder, W^X JIT |
| **Frontend & Module Driver** | [`src/xa_comp_analysis.aln`](../src/xa_comp_analysis.aln) | Module/context structs, builtin table, `struct`/`data`/`match` expansion, type aliases, gradual typechecker, free-var/purity/caps/uniqueness/leaf/inlining/shake/fixparam analyses, and `-O2` AST rewrites |
| | [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln) | Compiler entrypoints (ELF64, `XAO7`, W^X JIT, sandbox), the AIR driver (frontend prep, lowering, optimization, parallel codegen, runtime selection and linking), x86-64 runtime trampolines, and the warm compile daemon |
| **Opt-In ACR Runtime (`--acr`)** | `src/xa_acr_driver.aln` | ACR compiler bridge: manifest records, native relocation and static-data driver for ACR builds |
| | `src/xa_acr_x64_switch.aln` | x86-64 green-context switch (`rt_acr_ctx_switch`), saved-frame layout and fresh-context entry trampoline |
| | `src/xa_acr_a64_switch.aln` | AArch64 green-context switch (`rt_acr_a64_ctx_switch`, TC pinned in `x28`) |
| | `src/xa_acr_links.aln` | Links, exit trapping and exit signals for supervision trees |
| | `src/xa_acr_runtime.aln` | M:N preemptive scheduler: per-actor heaps and guarded stacks, work-stealing, `(stack, TC)` pooling, mailboxes and builtin closures |
| | `src/xa_acr_dirty_io.aln` | Bounded dirty I/O worker pool for blocking filesystem builtins |
| | `src/xa_acr_reactor.aln` | Single `epoll` + `eventfd2` reactor thread for non-blocking Unix-domain, IPv4/IPv6 TCP and UDP socket I/O |
| | `src/xa_acr_par.aln` | Structured parallelism on green actors: `future`, `force`, `pmap`, `pmap-vec`, `pfold`, `par-run` and `par-let` run as ACR actors instead of stock OS worker threads |
| | `src/xa_acr_pass.aln` | AIR-L audit, actor rewrite, preemption poll insertion, and the post-RA x86-64 machine-CFG preemption verifier |
| | `src/xa_acr_compile.aln` | x86-64 ACR compile pipeline |
| | `src/xa_acr_compile_a64.aln` | AArch64 ACR compile pipeline |

*(Incremental dev builds of the modular compiler are also supported via `make compiler-fast`, which invokes `build/alien-link` with per-module `.xao` caching.)*

### Bootstrap & Stage-2 == Stage-3 Fixed Point

On a fresh Linux x86-64 host with no prebuilt `build/alien-compiler`, a single cold bootstrap builds the full self-hosted chain:

```text
tools/bootstrap/stage0_vm.c  (C11 + libm, one-time)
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
- The Stage-0 VM runs the same AIR pipeline as the native compiler. Because x86-64 runtime routines come preassembled from the [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) shards, the VM never re-lowers the runtime.
- After Stage-1 exists, `gcc`, `as`, `ld`, `libc`, and Python are never used to compile the compiler or tools.
- **Stage-0 compliance gate (`alien-test` Phase 0)**: scans every compiler defun and checks that the 40 modules concatenate to exactly `src/xa_compiler_all.aln` (`40-mod==all`) and that the embedded stdlib matches its source (`stdlib==embed`), with zero non-tail direct self-recursion, every definition in the `xa-` namespace, and no name collisions with the tool sources in `tools/`.
- **Macro expansion under Stage-0**: the compiler's own `defmacro`s expand through the same sandboxed walker during the cold bootstrap. [`xa-umac-scratch-caps`](../src/xa_comp_mod.aln#L6196) passes the non-forgeable `xa-macro-scratch-caps` vector (its only effect: the scratch compile drops `--strict-types`) on native hosts and `"none"` on the Stage-0 VM, whose interpreted `xa-jit-sandbox` accepts only caps strings and never type-checks; [`xa-umac-stage0-host-p`](../src/xa_comp_mod.aln#L6191) tells them apart by the VM's 2-slot `xa-jit-sandbox-stats` results.
- **Stage-0 C VM & Phase 0 full typing/effect syntax**: Both [`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c) and Phase 0 of `alien-test` support `(type ...)` aliases, explicit function-level type and effect parameters `(def (name a b !e) ...)`, 3-arg `(fn (A ...) R eff)`, nullable `(? T)`, fixed-arity `(tuple ...)`, parameterized `(future T)`, `(values ...)`, typed `lambda` (params + `-> RetType`) and typed `bind`/`mv-let` binders (rejecting `!` unique annotations on `lambda`/`bind`), parameterized containers (`(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(!vec T)`, `(!map K V)`), and typed `let`/`let*` annotations so compiler modules ([`src/`](../src/)) can adopt them while remaining cold-bootstrappable.

### Typechecker & Frontend Pipeline

Alien's frontend ([`src/xa_comp_analysis.aln`](../src/xa_comp_analysis.aln), [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln), [`src/xa_air_lower.aln`](../src/xa_air_lower.aln)) pairs gradual or strict offline unification checking with unconditionally enforced runtime guards on both targets:

- **Type alias expansion (`xa-ta-*`)**: Runs **before [`xa-mac-collect-structs`](../src/xa_comp_analysis.aln#L3509)**, validating alias headers, rejecting direct/mutual cycles and arity mismatches, and expanding `(type ...)` references across `struct`, `data`, `def`, `lambda`, `bind`/`mv-let`, and `let`/`let*`/`par-let` annotations before macro/struct expansion.
- **Declaration and expression validation**: The frontend rejects duplicate `struct` or `data` type names and collisions between them. Dotted lists are valid data, but an application or `recv-match` clause list must have a proper argument list. The macro and validation passes diagnose malformed syntax before code generation.
- **Unified generic, nullable, tuple, future, multi-value & effect checker (`xa-gtyp-*`)**: Runs unification-based checking ([`xa-gtyp-check-mod-lim`](../src/xa_comp_analysis.aln#L25589)) over parameterized containers (`(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(pair A B)`, `(!vec T)`, `(!map K V)`), nullable `(? T)` (collapsing `(? (? T))`) with flow-sensitive predicate narrowing (`xa-gtyp-narrow-env-loop` / `xa-gtyp-narrow-pred-type`), fixed-arity heterogeneous `(tuple T1 T2 ...)` with constant-index checking and compile-time bounds rejection, parameterized `(future T)` with `(force f)` unwrapping and `(futurep x)` narrowing, statically checked `(values T1 T2 ...)` with typed `bind`/`mv-let`, optional typed `lambda` (contravariant params, covariant return, inline shadow-proof `__xa_b_*` runtime guards), generic `struct`/`data` declarations, explicit function-level type/effect parameters (`?gfntp:`), and effect-annotated/effect-polymorphic 3-arg `(fn (A ...) R eff)` without `!dyn`.
- **Bidirectional `(fn ...)` & heterogeneous container tracking**: Checks higher-order calls and `lambda` arguments bidirectionally against `(fn (A ...) R [eff])` signatures, and tracks statically heterogeneous list/vector literals as `("h" C)` so gradual interop with bare `list`/`vec` stays sound without silently unifying conflicting element types into a homogeneous `(list T)`/`(vec T)`.
- **Runtime guards (`opt:*`, `tup:N`, `future`, `pvec`, closed unions) on both targets**:
  - `opt:<inner>` guards short-circuit `nil` (tag `7`) and run the inner guard on non-`nil` values; `tup:<N>` checks `vecp` (tag `5`, subtag `104`) plus exact `vec-len == N`; `future` checks tag `5`, subtag `176` (`futurep`); `pvec` validates the 5-slot `'__pvec` invariants.
  - Closed unions `(or T1 T2 ...)` are represented in the compiler as the `(cons 'or ...)` type form (a list headed by the `'or` symbol whose tail holds the alternative member types) and participate in flow-sensitive predicate narrowing alongside `(? T)`. During lowering, each `(cons 'or ...)` parameter or return annotation lowers to a disjunctive tagged runtime membership guard that checks each alternative's tag/predicate guard in order, succeeding as soon as one alternative matches and raising a type error otherwise. Typed actor handles `(pid M)` check `send` payloads statically against `M` and lower to the runtime `pidp` guard; typed `&rest (xs (list T))` binds the variadic tail as a proper list checked against `(list T)`.
  - Effect parameters on `struct`, `data`, and `type` headers (`(struct (Router !e) ...)`, applied as `(Router !io)`) are separated from value type parameters by the same partition the effect-polymorphic `def` header uses, and the effect argument is erased before lowering: it has no value representation, so `(Router !io)` and `(Router !pure)` share one layout and one guard. A length-indexed vector annotation (`(vec T N)`, `(f64-vec N)` .. `(u8-vec N)`) likewise keeps the unindexed representation and contributes the declared `N` as the AIR `(len-of V)` fact that `-O2` bounds-check elimination consumes.
  - Lowered once by AIR ([`xa-air-l-emit-one-retguard`](../src/xa_air_lower.aln#L2321), [`xa-air-l-emit-tup-retguard`](../src/xa_air_lower.aln#L2104), [`xa-air-l-cmod-struct-guard-expr`](../src/xa_air_lower.aln#L7608) in [`src/xa_air_lower.aln`](../src/xa_air_lower.aln)), so x86-64 and AArch64 enforce identical checks, and mirrored by `alien-eval` ([`tools/xa_eval_ext.aln`](../tools/xa_eval_ext.aln)). Closed-world `def-` functions drop guards that every call site provably satisfies.
- **`--no-typecheck` (`cflags` slot 6) & `--strict-types` (`cflags` slot 8)**:
  - [`xa-cflags-with-tc`](../src/xa_comp_mod.aln#L126) manages `cflags` slot 6 (`no-tc`) and slot 8 (`strict-tc`) while preserving slots `0..5` and slot 7 (`pend`). Setting both slot 6 and slot 8 raises `CLI error: --strict-types cannot be combined with --no-typecheck`. `--strict-types` is also whitelisted in portable AIR [`rt_cli_is_bool_flag`](../src/xa_air_rt_w1_sys.aln#L6181) ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)).
  - `--no-typecheck` ([`xa-cmod-no-typecheck-p`](../src/xa_comp_mod.aln#L171)) skips offline type-inference rounds ([`xa-typ-infer-round`](../src/xa_comp_analysis.aln#L17481)), `XIF1` type merges, static typechecking ([`xa-typ-chk-defuns`](../src/xa_comp_analysis.aln#L25636), the `xa-gtyp-*` checker, and the `-O2` type precheck), and the `-O2` `f64` dual-entry signature table ([`xa-o2-attach-f64abi`](../src/xa_comp_analysis.aln#L34780)); it also turns off closed-world `def-` guard elision and the unboxed `f64` internal calling convention, while keeping syntax, arity, `!T` uniqueness, `--caps`, and all runtime guards enabled.
  - `--strict-types` ([`xa-cmod-strict-types-p`](../src/xa_comp_mod.aln#L175)) enables `xa-strict-check-mod` (forbidding unannotated user defs, explicit `any`/`t`, bare containers/generics/`fn`/`future`/`tuple`, and unconstrained untyped lambdas). Only the compiler-tagged, capability-free scratch compile for macro expansion drops the strict flag. Strict checking still runs on the resulting program after expansion, including macro-generated definitions.
- **Cross-module `XIF1` effect-polymorphic stubs & `XSG8` cache**: [`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln) validates and serializes effect-polymorphic `def` stubs (`(def (name a b !e) ... !e)`) and 3-arg `(fn (A ...) R eff)` types in `XIF1` ([`xal-xif-valid-stub-p`](../tools/xa_xao_linker.aln#L6129), header-fingerprint invalidation on effect changes while skipping body-only edits), backed by the 11-slot HMAC-authenticated `XSG8` signature cache.
- **Lightweight traits & static monomorphization (`trait`, `impl`)**: The frontend checks `trait` declarations (one type variable, body-free method headers), `impl` blocks (one concrete type, complete matching `def` members), and constrained generic headers (`(a Ord)`, `(a Eq Ord)`, composable with unconstrained type variables and effect variables `!e`). Call sites resolve required `impl` methods statically and monomorphize each concrete instantiation into direct calls, so no runtime dictionaries or vtables are emitted and trait values are never first class. The one exception is the cold bootstrap: the Stage-0 C VM ([`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c)) lowers each `impl` member to its `__xat_impl_<trait>_<type>_<method>` global and binds the bare method name to a synthesized forwarder that dispatches on the runtime type of its first argument ([`s0_impl_emit_dispatcher`](../tools/bootstrap/stage0_vm.c#L8939)), which is enough to run the compiler's own sources under the VM. Every compiler-produced binary, including Stage-1, uses full static monomorphization instead, so no dispatch forwarder survives into compiled code or into the verified Lean 4 model.

### Toolchain Support: Traits & Constrained Generics (`alien-render`, `alien-fmt`)

The whole Alien toolchain handles `trait`, `impl`, and constrained generic headers consistently across compilation, formatting (`alien-fmt`), multi-target rendering (`alien-render` across all 8 targets), and verification / Lean 4 extraction of monomorphized instances.

#### 8-Target `alien-render` Mapping

For human code review, `alien-render` maps `trait`, `impl`, and constrained generic functions into each target's idiomatic abstraction. The table below illustrates the idiomatic shape produced per target (using `Ord`, `(impl (Ord i64) ...)`, and `max-of` as the running example, rather than a byte-exact output specification):

| Target | Idiomatic Shape for `trait`, `impl`, and Constrained Generics |
|---|---|
| **Python** | `class Ord[A](Protocol)` with method stubs; `impl` methods emitted as module-level functions bound into `class Ord_i64` via `staticmethod`; constrained header `def max_of[A: Ord](x: A, y: A) -> A`. |
| **JavaScript** | JSDoc `@typedef` with `@template` and one `@property` per trait method; `impl` rendered as a frozen object `const Ord_i64 = Object.freeze({...})`. |
| **TypeScript** | `export interface Ord<A = unknown>`; `impl` rendered as `const Ord_i64: Ord<bigint>`; constrained header `export function maxOf<A extends Ord>(x: A, y: A): A`. |
| **Rust** | `pub trait Ord { fn cmp(x: Self, y: Self) -> i64; }`; `impl Ord for i64 { ... }`; `pub fn max_of<A: Ord + Clone>(x: A, y: A) -> A`, with trait method calls inside a constrained generic rendered through the bound as `A::cmp(x.clone(), y.clone())`, plus a generic `pub fn cmp<A: Ord>(x: A, y: A) -> i64` forwarder for bare calls. |
| **Go** | `type Ord[A any] interface { cmp(x A, y A) int64 }`; an `impl` dictionary `type OrdI64 struct{}` carrying the trait methods plus a `var _ Ord[int64] = OrdI64{}` conformance check; constrained header `func maxOf[A Ord[A]](x A, y A) A`. Go has no overloading, so a method with several impls gets one forwarder taking `any` and asserting each impl's own types. |
| **Erlang** | Trait rendered as a commented `-callback` block; `impl` methods rendered as prefixed functions (`ord_i64_cmp/2`), with a direct forwarder when one impl provides a method and guard-dispatching clauses when several do. |
| **C++20** | `template <typename A> concept Ord = requires(A x, A y) { { cmp(x, y) } -> std::convertible_to<int64_t>; };`, preceded by the hoisted impl prototypes the concept and later templates look up; `impl` methods rendered as overloaded free functions; constrained header `template <Ord A> A max_of(A x, A y)` (several constraints move to a trailing `requires (Eq<A> && Ord<A>)` clause). |
| **Compact Alien** | Round-trips `trait`, `impl`, and constrained generic `def` forms verbatim (the source-backed path keeps the declaration casing, the AST path the parsed lowercase names). |

Two target-specific details follow from the languages themselves. A bare trait-method call, meaning one outside any constrained generic, resolves through a generated forwarder: a direct alias or thin function where a single impl provides the method, a dispatch on the implementing argument's runtime type where several do (Python, JavaScript, TypeScript, Go, Erlang), and a trait-bounded generic function in Rust. C++20 needs no forwarder at all, because each impl is already a plain overload. Rust also moves arguments while Alien values stay usable after a call, so a Rust constrained generic carries an extra `Clone` bound and clones the identifier arguments it passes through that bound.

#### Formatter (`alien-fmt`) Guarantees

- **Clean, idempotent formatting**: `alien-fmt` formats `trait` declarations, `impl` blocks (including their nested `def` methods), and constrained generic headers (`(def (max-of (a Ord) (b Show) !e) ...)`) cleanly and idempotently (re-formatting formatted output produces identical source).
- **No macro false folding**: `alien-fmt` recognizes `trait`, `impl`, and constrained generic headers as first-class language forms and never falsely folds or discovers macros out of them.

### AIR Pipeline & Native Backends

Every compile, including the runtime itself, flows through AIR ([full specification](AIR.md)):

```text
.aln source ──► AST (reader, macros, typechecker, uniqueness, caps, -O2 AST rewrites)
                  │  src/xa_air_lower.aln
                  ▼
                AIR-H (Alien semantics + pinned type/range/uniqueness facts)
                  │  src/xa_air_opt.aln (H passes), then legalize
                  ▼
Alien-S v2 ──►  AIR-L (portable machine words, explicit traps/safepoints/effects)
(src/xa_air_rt*)  │  src/xa_air_opt.aln (L passes)
                  ├──► x86-64 kit  (src/xa_be_x64.aln) ─► shared RA (src/xa_air_ra.aln) ─► src/xa_ir_asm.aln ─► ELF64 / XAO7 / JIT
                  └──► AArch64 kit (src/xa_be_a64.aln) ─► shared RA (src/xa_air_ra.aln) ─► ARMv8-A encoder ─► ELF64 / XAO7 / JIT
```

- **Targets**: `--target x86-64-linux` (default; `x86_64-linux` is accepted too) and `--target aarch64-linux` (cross-compiled from any host; binaries run natively on AArch64 or under `qemu-aarch64`, which the CLI uses automatically for `--run`).
- **x86-64 encoding**: the x86-64 kit lowers MIR to an instruction IR that [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln) encodes directly into ELF64 segments, `XAO7` objects or W^X JIT buffers, with no external assembler or linker. The instruction set (opcodes `0..176`) covers GPR ALU/memory/control flow, `cmovcc`, `setcc`, SIB addressing, `gs:`-relative TC access, full `xmm0..xmm15` scalar `f64`/`f32`, 128-bit SSE2/SSSE3 packed ops, SHA-NI rounds, 32-bit rotate/byte-swap for SHA-256, scalar FMA, and runtime **CPUID+XGETBV-gated 256-bit AVX2+FMA3** 4-wide `f64`, 8-wide `f32`/`i32`, and 32-wide `u8` SIMD.
- **Encoding verification**: `alien-ir-verify --check-encoder` size-checks every opcode and, when GNU `as` and `objdump` are installed, cross-checks the direct encoder against them (zero `(bad)` opcodes).
- **AArch64**: the AArch64 kit has its own ARMv8-A encoder and 2-segment ELF64 writer, 128-bit NEON SIMD, far-branch widening, and instruction-cache maintenance for the W^X JIT.
- **Portable dispatch, register allocation & allocation fast paths**: AIR lowering emits O(1) multiplicative perfect-hash symbol `case` dispatch and dense jump-table / balanced-BST integer `case` dispatch for both targets; the shared allocator uses hole-aware call/safepoint crossing, edge-copy coalescing hints, and a post-RA soundness checker; and x86-64 `l.alloc` uses a cold-safepoint fast path (only `rax`/`rcx` clobbered on the hot path, with RA-planned register saves on the out-of-line slow path).
- **Separate compilation**: `XAO7` (carrying `BTBL` backtrace symbol tables) and the `XSG8`/`XIF1`/`XPL2` caches carry an explicit target-architecture tag so x86-64 and AArch64 artifacts cannot be mixed.

### Deterministic Parallel Codegen

- **x86-64**: modules with **`>= 64` functions** (outside sandbox and `--caps` builds) are split into **4 chunks** (8 at `>= 160` functions). Each [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency) worker lowers its slice to AIR, specializes known closures, selects instructions and allocates registers with a disjoint label range; the parent merges chunks in a fixed order and selects the reachable runtime templates.
- **AArch64**: the same fused per-chunk pipeline (AST -> AIR-H -> AIR-L -> AArch64) runs outside sandbox builds on **4** `pmap-vec` workers at **`>= 64` functions** (8 at `>= 160`).
- Output is byte-identical across core counts and under the single-threaded Stage-0 VM, so the **`Stage-2 == Stage-3` fixed point** holds.

---

## Optimization Tiers (`-O1` vs `-O2`)

### `-O1` (Default Fast Agent Loop)

`-O1` is the default tier, tuned to keep the AI-agent edit -> compile -> run loop short while still producing competitive native code. Every `-O1` compile runs the full AIR pipeline:

- **Lowering**: closed-world `def-` guard elision (including nullable, tuple and future kinds when proven) and the unboxed `f64` internal calling convention ([AIR §7.2](AIR.md#72-entries-and-representations); both off under `--trace` and `--no-typecheck`), and ADT parameter guards lowered to direct branches.
- **AIR-H**: bounded inlining, fact propagation and check elision, availability-based GVN, passthrough and fact-based jump threading, read-only PRE on eligible joins after CFG changes, constant folding, unreachable-block pruning, DCE, and further fact rounds while threading, folding or pruning changes the CFG (type tests on a join left with one predecessor then fold, through any cascade of such joins).
- **Legalization**: inline fixnum fast paths with cold generic slow paths, unboxed loop-carried `f64` block parameters, boxing elision, and vector shape facts (CSE of length and constant-index reads; unchecked reads for proven plain boxed vectors with in-bounds indices).
- **AIR-L**: strength reduction, jump threading, CFG/parameter simplification, GVN, repeated-condition diamond fusion, DCE, allocation coalescing.
- **Backend**: hole-aware linear-scan allocation with packed liveness fast paths, frameless leaf functions, the x86-64 streaming peephole, and AArch64 fused compare-and-branch, select formation, loop layout and frame optimizations. See [AIR §10](AIR.md#10-passes) for the pass guards.
- **Warm loops**: `--fast` routes compiles through the persistent `AF_UNIX` compile daemon (supporting `-O1`/`-O2`/`--shake`/`--caps`/`--check-contracts`/`--trace`), and `--eval-fast` evaluates snippets over zero-fork W^X RPC. Measured latencies are in [Benchmarks & Charts](benchmarks.md).

### `-O2` (Opt-In Optimizing Tier)

`-O2` adds the purity-driven AST rewriter in front of AIR, plus target-level extras, while keeping compile times low:

- **Fast `O(AST)` precheck & single-pass pipeline reuse**: validates the un-rewritten module once (preserving exact `-O1 == -O2` soundness), skips redundant post-rewrite capability/type re-checks, and reuses prechecked fixparams/types verbatim when rewriting makes zero changes.
- **Cached per-function analysis & unified FBIP/BCE passes**: builds `(boxed cset mset)` once per function across precheck, `totaltbl`, `noalloc`, rewriting, FBIP, and BCE; unifies all four FBIP candidate seeders (`cons`, `vec`, `map`, `rev`) behind a single-pass op-mask pre-filter; uses self-excluding monotonic upper-bound pre-filtering in `totaltbl` before least-fixpoint rounds; rewrites functions on 4/8/16 parallel workers; and skips unrelated functions in fixparam, FBIP, and BCE call-site scanners via `O(AST)` symbol mention checks.

| Category | `-O2` Passes & Techniques |
|---|---|
| **Purity-Driven AST & Inter-Procedural** | Constant folding and short-circuit simplification; dominating pure-call and pure-read common subexpression elimination (CSE); copy propagation; cross-call total-function dead-code elimination (DCE); Lisp-1 shadow-aware rewriting; flow-sensitive, inter-procedural `def-` loop-range and refinement bounds-check elimination (BCE). |
| **Inlining & Specialization** | Call-count-guided and 1-level self-recursive peel inlining on the AST; known-closure specialization on AIR-H (direct calls for closures whose target is known); on x86-64, AIR-level inlining of small private helpers, kept only when the binary grows by at most 1%; `mv-let` of a matching `values` lowered to a plain `let`. |
| **Scalarization, Escape & Allocation** | Escape analysis and Scalar Replacement of Aggregates (SRA) for `cons`, `vec`, `struct`, and `data`; escape-eliminated slices (slice fusion); unboxed `RAW_F64_STRUCT` / `RAW_I64_STRUCT` fields; allocation coalescing into single bumps. |
| **Affine Uniqueness (`!T`) & FBIP** | Explicit affine uniqueness (`!vec`, `!map`, `!i64-vec`, `!f64-vec`, `!f32-vec`, `!i32-vec`, `!u8-vec`) enforced at compile time (`XIF1`) and cross-`.xao2` link time (`UNIQ_EXPORT`/`UNIQ_CHECKED`); statically proven **Functional But In-Place (FBIP)** reuse ops (`h.vec.set.reuse`, `h.map.put.reuse`, `h.rev.reuse`) for flat and packed vectors, 32-way HAMT maps, and list reversal, with a dynamic heap-range check that falls back to a copy. Packed vector sets can also reuse allocated old space of the current heap outside arenas and sandboxes, since their raw lanes cannot contain GC pointers. |
| **Frames & Registers** | Running GC-slot counts on x86-64 counted frames (`xa-gcd-run`: nil-fill only the slots a safepoint needs instead of the whole frame), on top of the `-O1` backend. |
| **SIMD Vectors** | 256-bit AVX2+FMA3 (x86-64) and 128-bit NEON (AArch64) runtime kernels with an SSE2 fallback, selected per target by `(impl ...)` routine arms and startup CPU feature flags; reductions over `>= 128 KB` vectors (`f64-vec-sum`/`-dot`, `f32-vec-sum`/`-dot`) use a fixed 4-chunk summation order, so results are deterministic. (The kernels are runtime builtins, available at every tier.) |

### Semantic Preservation & Differential Verification

Every `-O2` optimization has **zero impact on pure-by-default semantics or Lean 4 verifiability**:

- Differentially verified for exact value and error parity (`-O1 == -O2 == GC64K`) across the `alien-test` regression phases, on x86-64 and AArch64.
- Continuously checked by the pure-Alien differential fuzzer with live Lean 4 oracle (`alien-fuzz --lean-oracle`) and by the AIR interpreter (`alien-air-eval`).
- Collection-heavy paths are stress-tested by [`tests/opus1_r5_air_gc_fuzz.aln`](../tests/opus1_r5_air_gc_fuzz.aln), which generates random allocation-heavy programs and requires byte-identical output at `-O1` and `-O2` on x86-64 and AArch64 (AArch64 through `qemu-aarch64` when present), each at the default heap and again under `--gc-size 65536`; the `opus1_r5_gc64k_*` regress cases re-run themselves under `--gc-size 65536`.

---

## Memory Model, Adaptive 2-Gen GC & Symbol Table

### Strict Immutability & Const-Frozen Globals

Alien has no mutable variables and no mutable globals. Because user values are strictly immutable:

- Lowered user code emits **zero heap write barriers**; the few runtime routines that store into possibly-old objects use the `l.store.wb` barrier (`rt_rem_slot`).
- Post-initialization constant globals are moved into **immortal read-only memory** (`0` static const roots scanned during GC).

### Adaptive 2-Generation Cheney GC & Per-Thread Nurseries

Each thread owns a private heap and **thread context** (TC: the `gs:` base on x86-64, pinned `x28` on AArch64), eliminating global stop-the-world GC pauses across actors:

- **Main thread**: demand-paged **`32 MiB`** nursery (backed by an adaptive old generation via Cheney copying collection; `--gc-size` overrides it).
- **Fork-join pool workers**: **`16 MiB`** nursery (capped by `--gc-size`) with a zero-GC per-job scratch-heap reset between independent tasks.
- **Native actors**: **`2 MiB`** private nursery per actor (capped by `--gc-size`).
- **Stack red-zone guards**: TC `stack-limit` (offset `504`) checks paired with `PROT_NONE` guard pages. The main thread limit is derived from `RLIMIT_STACK` (capped at `1 GiB`), and actor/pool stacks use `2 MiB` mappings; overflowing raises `LispError: Stack overflow` with backtrace and exit code `1` instead of `SIGSEGV`.

### Scoped `(with-arena ...)`, Shared Binaries & Persistent Collections

- **Scoped pure [`(with-arena ...)`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)**: maintains a **64-deep TC bump-allocation stack**. Exiting the scope performs **Cheney evacuation** of the live return value into the enclosing region while discarding all intermediate allocations in O(1), with safe permanent symbol interning, a dirty-write guard, unwind safety, and cumulative sandbox `max_bytes` accounting (nursery + old generation + [`with-arena`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)).
- **Arena region growth**: the main-thread nursery is mapped inside a `MAP_NORESERVE` reservation of 4x its size ([`rt_nur_rsv_base`](../src/xa_be_a64.aln#L19885)/[`rt_nur_rsv_end`](../src/xa_be_a64.aln#L19886); skipped under a finite `RLIMIT_AS`/`RLIMIT_DATA`). When the nursery runs out while a `with-arena` frame is open (outside the sandbox), [`rt_alloc_slow`](../src/xa_air_rt.aln#L3657) raises the young-space end (TC `nursery-end`, mirrored in the pinned heap-limit register) by one nursery size instead of collecting, so scopes whose temporaries stay live (e.g. parse-then-walk) are never copied and keep their allocation-order locality. Young-range checks use TC `nursery-end`; the outermost scope's normal exit and every non-sandbox GC shrink the nursery back to `base + nursery-size` (error unwinds leave it to the next GC).
- **Zero-copy ref-counted binaries (`SHARED_BIN`)**: binaries `>= 4 KB` are reference-counted so actor sends and slices avoid copying large payloads.
- **Immutable file snapshots ([`read-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`mmap-file`](api-reference.md#os-filesystem--process-syscalls))**: both copy a regular file of `st_size` bytes into a GC-managed heap string with `read()`, so no live mapping exists and a file truncated concurrently can never raise `SIGBUS` (a short read keeps the bytes actually read). Empty or `st_size == 0` files such as `/proc/...` fall back to reading to EOF; any other non-regular file raises `mmap-file: not a regular file` for `mmap-file`, while `read-file` streams pipes and devices to EOF (64 MiB cap).
- **Old-generation snapshot pre-tenuring**: on the main heap, before the first major GC, [`rt_w1s_file_str_storage`](../src/xa_air_rt_w1_sys.aln#L3470) places a snapshot of 64 KiB up to the nursery size directly in the old generation while old-gen occupancy stays within 1.5x the nursery (capped at 48 MiB), so a retained batch of snapshots is never copied out of the nursery. Snapshots that die young then stay until the first major GC, so a read-and-discard loop can peak up to that budget above its nursery-only footprint. The path is skipped for nurseries under 4 MiB, sandboxes and `xa-try` thunks (TC `sandbox` != 0), open `with-arena` scopes, pool, actor and `--lib` heaps, and processes without the nursery reservation (finite `RLIMIT_AS`/`RLIMIT_DATA`, sandbox workers).
- **Persistent collections**: built-in 32-way HAMT maps (hardware `popcnt`, zero-alloc no-op `put`, inline empty-map/raw fast paths), persistent 32-way `pvec` vectors (`O(log32 N)`), flat immutable vectors `#(...)`, packed `i64-vec`/`f64-vec`/`f32-vec`/`i32-vec`/`u8-vec`, and zero-copy `slice`.

### 16K Lock-Free SWAR Symbol Table

- Symbol interning ([`rt_intern_buf`](../src/xa_air_rt.aln#L5627)) uses a **lock-free read-only `16,384`-bucket** hash table with **8-byte SWAR ASCII-lowercase** comparison and per-process **keyed `wymix`** hashing ([`rt_hash_seed`](../src/xa_be_a64.aln#L19893) seeded from `getrandom` for HashDoS resistance). Inserts run under `rt_sym_lock` and publish with release stores, so lock-free lookups on AArch64 see fully initialized symbols ([AIR §8](AIR.md#8-memory-model-and-atomics)).
- Remote actor wire decoding enforces an **8 MiB remote-symbol quota** so untrusted or malformed peers cannot exhaust symbol table memory.

### Nestable `xa-try` Runtime Internals

Outside sandboxes, [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) is arbitrarily nestable (`TC+320 == 3`) on both targets (the x86-64 unwind trampoline in [`src/xa_comp_mod.aln`](../src/xa_comp_mod.aln), AArch64 in [`src/xa_be_a64.aln`](../src/xa_be_a64.aln)), coordinated with the runtime's sandbox/unwind layer ([`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln)):

- **Per-frame TC save/restore**: Each [`rt_b_xa_try`](../src/xa_be_a64.aln#L21556) frame stack-saves and restores the enclosing unwind and runtime slots on both normal return and error catch: `TC+320` (active trap/sandbox mode), `TC+344..392` (host `fp`/`sp`, unwind target [`rt_try_catch`](../src/xa_be_a64.aln#L21762), and callee-saved register slots), `TC+208`/`TC+224` (`catch-return` barrier chain), `TC+496` (capability mask), `TC+504` (stack red-zone limit), `TC+63400` (sandbox [`map-keys`](api-reference.md#persistent-32-way-hamt-maps-map) sorter pointer), `TC+63408` (per-try JIT arena chain stop pointer), `TC+65496` (arena stack top, unwound on error via [`rt_arena_unwind_to`](../src/xa_air_rt.aln#L3556)), and `TC+65528` / `TC+69656..69696` (evacuation budget & parallel-job tracking).
- **GC-safe callee-saved root reload**: Because allocations or Cheney collections may run inside the `xa-try` thunk before an error unwinds, the catch path reloads GC-updated callee-saved roots from the rooted `rt_b_xa_try` stack frame rather than relying on stale pre-call register copies.
- **Actor selective-receive stash preservation (`TC+65480`)**: When an error inside `xa-try` unwinds and unmaps dying JIT arenas up to the saved `TC+63408` stop marker, any live actor selective-receive stash rooted in `TC+65480` is evacuated out of the expiring arena before unmapping so outer [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes) state is never lost or left dangling.
- **Sandbox boundary**: Entering `xa-try` when `TC+320` indicates an active sandbox (neither `0` nor `3`) immediately fails closed with `"xa-try is not available inside a sandbox"`.

---

## Concurrency Architecture & Opt-In Green-Actor Runtime (ACR)

### Zero-Copy Borrowed Fork-Join Parallelism

Pure-by-default semantics unlock **zero-copy borrowed fork-join parallelism**:

- Workers directly borrow read-only inputs with **zero `mmap`/`munmap` for `<= 126` items**.
- Caller scratch-heap swap + [`with-arena`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) frame isolation keep worker allocations isolated while returning results cleanly to the caller.
- Traps in parallel workers are reconciled with **deterministic lowest-index trap capture**.
- **Primitives**:
  - [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes): parallel map over lists (powers the `parallel-batch` benchmark).
  - [`par-let`](api-reference.md#zero-capability-pure-concurrency): zero-annotation structured concurrency with 2-level nested divide-and-conquer, `!T` unique bindings, and direct Lean 4 extraction.
  - [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency): chunked parallel map over vectors (also drives the compiler's own parallel codegen and `alien-opt`'s per-defun E-graph saturation).
  - [`pfold`](api-reference.md#zero-capability-pure-concurrency): deterministic parallel fold. For `(pfold f c e xs)` with `n = len(xs)`: `n = 0` returns `e`; otherwise `K = clamp(n / 32, 1, 4096)` chunks `[floor(j*n/K), floor((j+1)*n/K))` are each folded left from `e` as `c(acc, f(x))`, and the chunk results are folded left with `c`. Because this reduction tree depends only on `n` (never on CPU count or thread scheduling), the result is bit-identical on every machine and in `alien-eval` for any combiner, and equals the plain left fold `c(...c(c(e, f(x0)), f(x1))..., f(xn-1))` whenever `n < 64` or `c` is associative with identity `e`.
  - [`future`](api-reference.md#zero-capability-pure-concurrency) / [`force`](api-reference.md#zero-capability-pure-concurrency) / `futurep`: lazy async tasks with deterministic sandbox fallback.
- **`catch-return` barrier invariant**: a task body (`pmap`, `pmap-vec`, `pfold`, `par-let`, `future`) is a hard barrier for `catch-return`: `return-val` inside a task body cannot exit an enclosing `catch-return` and raises `return-val outside catch-return` in every mode. The barrier does not count toward the `1709`-level `catch-return` nesting limit.

### Native Linux `clone` Actors & Remote TCP Transport

- **OS-thread actors**: spawned directly via Linux `clone`, each with a private 2 MiB nursery, its own 128 KiB thread context (zero global STW pause), and a 2 MiB stack with a `PROT_NONE` guard page.
- **Lock-free mailboxes**: MPSC queues built on CAS/exchange atomics (`lock cmpxchg`/`xchg` on x86-64, LL/SC or LSE on AArch64) paired with `futex` blocking for `recv`, `recv-timeout`, and selective **[`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes)** (GC-rooted FIFO stash, `:when` guards, monotonic `:after`), plus `monitor` and zero-copy ref-counted `>= 4 KB` binaries.
- **Selective-receive stash envelopes (TC slot `65480`)**: The stash is a proper list of per-message envelopes `(msg . nil)`, one fresh cons per message, which `recv-match` (the shared front-end expansion in `src/xa_comp_analysis.aln` and `alien-eval`) creates when it first stashes a mailbox message or exposes it to a `:when` guard, and then carries unchanged through every skip, rebuild and unwind. `recv` / `recv-timeout` pop the head envelope and return its message (`rt_b_recv` / `rt_b_recv_timeout`), and `rt_b_recv_stash_put` rejects any element that is not a pair. Before a guard runs, the stash holds the skipped envelopes, then the peeked one, then the rest; afterwards `recv-match` reconciles the stash purely by envelope identity (`eq` on envelopes), so a guard's nested `recv`, `recv-match` or `xa-try` can never make equal (`eq` symbols, fixnums, `nil`) messages stand in for one another: survivors of the skipped prefix stay tested, a consumed peeked message is "stolen" (a truthy guard still fires its arm, a falsy one skips the remaining arms), and everything after it, including messages newly stashed by the guard, is still untested.
- **Deadlock-free subprocesses**: `pipe2(O_CLOEXEC)` concurrent [`sys-exec`](api-reference.md#os-filesystem--process-syscalls).
- **Authenticated loopback TCP**: [`node-listen`](api-reference.md#os-thread-actors--distributed-tcp-nodes) binds `127.0.0.1` by default with mandatory `ALIEN_NODE_COOKIE` mutual HMAC-SHA256 challenge-response (including packed `f32`/`i32`/`u8-vec` wire tags `16..18`), bounded/recoverable remote decoding (`SO_RCVTIMEO` + depth/cursor/symbol quotas), and sandboxed remote code shipping ([`xa-jit-sandbox`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4), caps `none`). See [Verification & Security](verification-and-security.md) for the full transport threat model.

### Opt-In M:N Green-Actor Runtime (ACR: `--acr`)

Lean native OS-thread (`clone`) actors are the default, so CLI tools, scripts, and pure fork-join workloads pay zero scheduler or preemption overhead. For massively concurrent server workloads, **ACR (Alien Concurrent Runtime)** is a **first-party opt-in runtime** selected with `build/alien --acr` (or `--runtime=acr`) on both `--target x86-64-linux` and `--target aarch64-linux`. Because actors communicate only through immutable messages (`spawn`, `send`, `recv`, `recv-timeout`, [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes), `monitor`, `self`), existing actor programs run on it with little or no code rewrite.

- **Zero stock cost**: Default builds without `--acr` never invoke ACR codegen or runtime lowering. [Eligible single-file x86-64 builds](ACR.md#1-zero-stock-cost--repository-layout) can delegate to stock compilation.
- **Core architecture**: M:N preemptive reduction scheduling (default budget `2000`), private actor heaps and guarded stacks, ref-counted actor descriptors, off-stack TC clearing and pooling, and zero-syscall context switches on AArch64 and x86-64 with FSGSBASE. The dirty pool handles file, stdin, and subprocess I/O; one `epoll` reactor handles TCP/UDP/Unix sockets. Structured parallelism runs on the same green-actor scheduler.
- **Documentation & gates**: See the **[ACR Runtime Reference](ACR.md)** for per-TC offsets, compiler pass details, and benchmarks (`make test-acr`, `make test-acr-a64`, `make bench-acr`), and the **[Concurrency Guide](concurrency-guide.md)** for usage patterns and guidance on choosing stock vs. ACR.

---

## Runtime Authoring: Alien-S v2 & Typed Alien-S

The runtime is written in two layers that both lower to AIR-L ([AIR §9](AIR.md#9-the-runtime-in-alien-s-v2)):

- **Alien-S v2** (`src/xa_air_rt*.aln`, compiled by [`src/xa_air_rt.aln`](../src/xa_air_rt.aln)): a privileged, unsafe dialect with typed virtual-register locals (`i64`, `f64`, `ptr`, `val`), explicit loads/stores, `(sys NAME args...)` system calls, TC slot access, and explicit tail calls. It never names machine registers: the shared allocator spills `val`s around safepoints and rejects raw pointers live across them, so GC rooting is computed rather than hand-annotated.
- **Typed Alien-S** ([guide](ALIEN-S.md)): a no-GC typed subset (`i64`, borrowed `(slice u8)` / `(slice u8 mut)`, bitwise/shift ops, checked `at`/`put!` with automatic bounds-check elision) that `xa-air-rt-s-expand` turns into ordinary `routine` forms, for leaf routines that should read like Alien.
- **x86-64 template table**: [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) reads the generated shards `src/xa_air_rt_x64_tmpl_{core,num,data,sys,sb,par,pal}.aln`, which hold every runtime routine preassembled for x86-64, so normal static `--out-elf` compiles and the cold C-VM bootstrap do not re-lower the runtime. One self-contained shard per portable runtime source module (its own dictionary, pool and records) keeps a change to one runtime module out of the other shards, so parallel branches never conflict over the table. The region between a shard's `BEGIN GENERATED` / `END GENERATED` markers is generated from the live backend by `make templates`, which rewrites only the shards whose bytes changed (`make templates-check` verifies they are fresh). Never edit or merge one by hand; regenerate after any change to the runtime, the AIR pipeline, or the x86-64 kit (the runtime self-tests fail while a shard is stale). Relocatable `--out-obj` compiles on x86-64 (and all AArch64/Apple compiles) lower the reachable runtime routines and OS PAL ([`src/xa_air_rt_pal.aln`](../src/xa_air_rt_pal.aln)) live through AIR-L so relocations and `--lib` TLS/FFI hooks are emitted cleanly into `.o` via [`src/xa_obj_elf.aln`](../src/xa_obj_elf.aln) or [`src/xa_obj_macho.aln`](../src/xa_obj_macho.aln) (see [Multi-Target & C-ABI Guide](MULTI-TARGET.md)).
- **Trust boundary**: both layers are authoring disciplines for **trusted compiler source**, not sandboxes for hostile input. Runtime modules pass the AIR verifier with privileged ops allowed, and the AIR interpreter plus differential tests check behaviour across both targets.

---

## Known Issues & Open Work

### Correctness & Parity (Open)

- **`equal` on maps past the 512-level nesting cap in `alien-eval`**: AOT map equality defers an undecided key lookup (a compound key nested past 512 levels whose hashed prefix matches) and a `NaN` reachable only past the cap until every other entry is checked. `alien-eval` raises at such a key lookup (after every scalar-keyed entry) and treats a map holding any `NaN` as unequal at once, so the two differ only when such a map also has another, definitely unequal entry, or when its `NaN` lies past the cap.
- **Trusted memory, `call.rt` arguments, and value promises in AIR-L** (shared by `xa-air-verify-str` and `alien-ir-verify`): memory is untyped and its contents are trusted (a word stored with one `(type T)` and reloaded with another is not tracked); `call.rt` arguments are not type-checked against per-runtime-helper signatures (for example, `(call.rt (sym rt_b_cons) x_i64 nil)` is accepted and places a raw word into a GC-scanned cons cell); and the compiler's value promises are trusted too: both backends move the operand of an `l.fix.word` carrying `(attr tag0 t)` into the val unmasked, and lowering derives those promises from heap layout (object header fields), runtime return contracts and facts, which neither verifier models. Unprivileged AIR-L that abuses them can still forge a val.

- **Tail calls from `struct`/`data`/`pvec` (or multi-value) return-guarded functions to unverified callees**: [`rt_tail_guard`](../src/xa_air_rt.aln#L7039) gives O(1)-stack tail calls on both targets for all primitive return guards (`-> any`, `-> i64`, `-> f64`, `-> str`, `-> list`, `-> vec`, `-> map`, packed vectors, etc.), including dynamic `funcall`/`apply` and multi-value callees, and direct mutual `struct`/`data`/`pvec` tail recursion sharing the same guard also runs in O(1) stack. Only tail calls from a `struct`/`data`/`pvec` (or multi-value) return-guarded function to a callee that does not statically prove the same guard (for example, an opaque closure via `funcall`/`apply`) still check the return value after the call and grow the stack.

### Intentional, Documented Behaviors

- **A local or user-defined `map` does not shadow the `(map k v ...)` constructor in compiled code**: the macro rewriter expands an even-argument `(map ...)` call into the HAMT constructor before name resolution, so `(let ((map f)) (map 1 2))` or a top-level `(def map ...)` builds a map in native code while `alien-eval` calls the binding. First-class uses (`(funcall map ...)`, `(apply map ...)`, passing `map`) agree on every backend.

- **Futures in actor messages**: local `send`/`spawn` accept futures (bare or nested); remote TCP messages reject them with `Unserializable message value`.
- **Pointer identity & handle ordering**: `eq` on bignums, strings, floats, and other heap values is implementation-defined (use `equal`); [`map-keys`](api-reference.md#persistent-32-way-hamt-maps-map) relative order among closures (`#<fn>`), futures (`#<future>`), or distinct `NaN` keys is unspecified (every other key kind, including `f64-vec`, `f32-vec`, `i32-vec`, and `u8-vec`, has a strict total order; see [Language Guide](language-guide.md#canonical-map-keys-order)).

### Test-Coverage Gaps

- AIR lowering, instruction selection, and register allocation are machine-checked (the AIR verifier, `alien-ir-verify`, the post-RA checker) and differentially tested on both targets, but not formally proved in Lean; the Lean suites model source semantics, optimizer laws, and selected runtime/security invariants.
- **`alien-ir-verify` value-kind model**: closed: header-untag laundering of words that never hold an Alien value (R2-03: frame header and caller-frame words, unframed unaligned or return-address-overlapping `[rsp+off]` loads, loads through `rbp`/`rsp`-derived pointer copies via `mov`/`lea`/`add`/`sub`/`cmovcc`/`lea-sib`/bitwise ops tracked in `fp-map`, never-written frame slots outside running-count frames, non-value or unaligned thread-context words, and loaded heap-object header words are now raw in the AIR MIR checker, so they can neither be untagged into a "tagged" header size nor rooted), immediate-multiplier `imul` soundness (`any * odd_imm` is raw; 64-bit BigInt immediates handled via `mod`), per-table `.data` jump-table verification in `xa-air-mir-dump` (with conservative all-arms fallback when metadata is absent), and conditional tail `jcc` R3 checking. Precision without new trust: a fixnum guard (or a 64-bit `test r, r`/`cmp r, 0` zero-equality branch on its `ZF=1` edge) retags the registers it proves (never `rsp`/`rbp`/`r12`/`r13` or frame- and allocation-derived copies, in both `vk` and `aux.fx`); a tagged proven fixnum survives an 8-byte frame spill (`'fx` slots, met only with `'fx`), and a guard on a fresh reload proves a slot that held a tagged value; a must pre-pass (meet = intersection, identity at address-taken blocks) carries register copies and `sete` fixnum-test flags across joins into guard edges; same-block `lea`-rip provenance survives independent instructions before a static tag; the Rule P1 worklist budget scales with the block count and the number of `ptr` names; and a macro-only dump (empty AIR modules, no MIR) passes. Open: a load through any other raw base (a heap field address, or a thread-context or catch-record word that can hold neither a stack address nor a TC pointer) or a reload of a running-count frame slot left unscanned across a GC call stays "any" rather than raw; and `ret` does not check `rax` for a raw word although callers treat a non-`$f64` user function's result as tagged.
- **`alien-ir-verify` frame-address provenance**: closed: a frame address (`rsp`, `rbp` and every register derived from them) keeps its provenance through copies, `lea` and immediate arithmetic, `lock cmpxchg` (preserving `rax` rawness and provenance when it may remain unchanged), joins and every other ALU op (`xor`/`sub`/`or`/`and`/`adc`/`sbb` on either operand, `imul`, shifts, partial moves, and the destination-preserving `setcc`, which writes only the low byte, and `bsf`/`bsr`, which keep the destination for a zero source, unless an adjacent `movzx` of the `setcc` byte or `cmove` after `bsf`/`bsr` overwrites the old value: the result is a frame address of unknown offset); every frame check (stack bounds, the `[rbp-8..+inf)` header and return address, saved callee-saved slots, R2 float writes into GC slots, running-count header stores, slot reads, and uncounted GC-slot address checks across `lea`, `add`, `sub`, `mov`, `cmovcc`, and GC calls) resolves the access base through it; an indexed store with a frame-derived base or index and a store at an unknown frame offset are rejected; a frame address never leaves the register file (stores of any width, including `gs:`, rip-relative, indexed and atomic ones, `push`, GPR-to-XMM moves, `rep movs`, syscall arguments) except for the prologue `push rbp`, the `h.catch.enter` save of exactly `rbp` and `rsp` into the free catch record (an exact `'cslot`, see the thread-context bullet below), and the multi-value marker `gs:[224]` set to the caller's post-return `rsp`; and loads that may read a stack address through the thread context (`gs:[224]`, the xa-try / Tier-1 sandbox unwind record `gs:[344..400)` from which `rt_sb_longjmp` restores `rbp`, `rsp`, `rbx`, `r14` and `r15`, `gs:[504]`, `gs:[65472]`, `gs:[70056]`, both catch-record stacks `[8704..63392)` and `[66624..69632)` (the closure call barrier's overflow records), bytes past the 128 KiB block, the saved `rbp`/`rsp` of a catch record through `'cslot`, `'ctop` or `'cprev`, and any load through a TC pointer of unknown offset) yield `'raw` frame addresses. A catch handler is entered with `rbx`, `r14` and `r15` as the thrower left them (the unwind restores only `rbp` and `rsp`), so they reach it raw, dirty (restored before `ret`) and as frame and TC pointers of unknown offset. Open (the provenance is intra-procedural): a frame address read back from general memory is untracked (the saved `rbp`, the caller's frame, stale bytes a callee left below `rsp`), as is one handed across a call or return in a register (argument and callee-saved registers can bring a caller's frame address, such as a staged argument array, and a callee can leave `rsp + 8`, the caller's stack top, in a scratch register), and information carried only by flags or branches.
- **`alien-ir-verify` thread-context provenance**: closed: a pointer into the thread-context (TC) block keeps an exact offset from its base (the TC base `gs:[0]`, the innermost catch record `gs:[208]`, the free catch-record slot `'cslot`, which is `gs:[208] + 32` or, only on the zero edge of a `gs:[208]` test (where `gs:[208] + 32` is no slot), `gs:[0] + 8704`, or the previous record `[ctop+0]`) through copies, `lea`, immediate `add`/`sub`, `cmovcc` and joins, the same way frame addresses do. Every other ALU result, a join with an untracked or different value, an indexed `lea`, and a load that may read a TC pointer word (the self-pointer `gs:[0]`, the catch chain `gs:[208]`, a record's prev link in either catch-record stack, or bytes past the block, partial and unaligned reads included) give a TC pointer of unknown offset. A store through a TC pointer is checked at its exact offset and fails closed when the offset is unknown, and direct `gs:` stores are checked the same way: unprivileged code may write only extra-argc `gs:[200]` (an immediate count in 0..1024, since every collection scans `gs:[512 .. 512 + 8*count)` as roots), mv-count and mv-marker `gs:[216..232)` (forgetting the multi-value proofs, through the TC base too), mv-roots `gs:[232..264)`, the sandbox fuel `gs:[328]`, extra-args `gs:[512..8704)` and, as direct stores of exactly `r12`/`r13`, the FFI heap pointer and limit `gs:[70016]`/`gs:[70024]`; never `gs:[0]`, `gs:[208]` (but for the rules below), the GC heap words, the sandbox state and unwind record `gs:[320..512)`, the capability mask, the stack limits, either catch-record stack, an active record or bytes outside the 128 KiB block. The free record takes only the four `h.catch.enter` fields (the exact catch chain top as prev link, `rbp`, `rsp`, and as handler a local code label that a rip-relative `lea` materialized in the same block, which gets a catch edge), and only once the free slot is proven inside the catch-record stack (the chain is empty, or the depth check `cmp slot, tcb + 63392` then `jae` passed). Every call, syscall or `gs:[208]` write turns pointers relative to the old chain top (`'ctop`, `'cslot`, `'cprev`) into TC pointers of unknown offset, ends the emptiness and bounds proofs and forgets which fields of the free record were written. An indexed store with a TC base or index is rejected, and a TC pointer never leaves the register file (stores of any width, `push`, GPR-to-XMM moves, XMM loads of TC pointer words, `rep movs`, syscall arguments) except for the record's prev link and a catch record installed as `gs:[208]`; `gs:[208]` takes only an exact `'cprev`, 0, or an exact `'cslot` whose four fields were all written since `gs:[208]` last changed and whose saved `rsp` is the `rsp` at its handler's rip-relative `lea`, the state the handler's catch edge is verified in. Open (intra-procedural, as for frame addresses): a TC pointer handed across a call or return in a register, or read back from memory other than the TC words above, is untracked, and catch records are not balanced across `ret` or a tail jump (a function may return with one of its own records still installed in `gs:[208]`).
- `rt2_symbol_intern_hash_pattern` is skipped on AArch64 (a timing-based self-check under `qemu`), while its deterministic companion `rt2_symbol_intern_hash_safety` runs in every mode.
