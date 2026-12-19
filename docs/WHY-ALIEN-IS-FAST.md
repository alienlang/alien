<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-lang-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-lang-banner-light.svg">
    <img src="assets/alien-lang-banner-light.svg" alt="Why Alien Is Fast: Architecture, Techniques, Philosophies, and Methodologies" width="440">
  </picture>
</p>

# Why Alien Is Fast: Architecture, Techniques, Philosophies, and Methodologies

[Docs Index](README.md) · [Language Guide](language-guide.md) · [All Benchmarks](benchmarks.md) · [Compiler Internals](internals.md) · [AIR Reference](AIR.md) · [Verification & Security](verification-and-security.md)

> **Living Snapshot Disclaimer:** Any number or statement on this page may already be obsolete by the time you read it, because Alien is constantly undergoing compiler, runtime, and full-stack optimization. Check [`benchmarks.md`](benchmarks.md) and the checked-in `bench/**/results*.json` snapshots for the latest live measurements.

> **Core Thesis:** Alien is fast because three compounding multipliers reinforce one another across every layer of the stack:
>
> 1. **Language, type system, and compiler co-design:** Strict purity, immutability, affine uniqueness (`!T`), type-directed guard elision/unboxing/monomorphization, and a self-hosted direct-to-machine-code compiler eliminate the classic managed-runtime tax.
> 2. **Full-stack vertical integration:** Eliminating serialization, FFI, GC, and process-boundary overhead from GPU ML kernels down to bare-metal OS leaves and zero-import Wasm32 apps.
> 3. **Continuous AI-driven performance engineering:** Frontier AI models excelling at low-level compiler optimization and bottleneck hunting, persistent parallel performance swarms, a Benchmark-#1 ceiling-or-win discipline, proof-backed velocity, and independent cross-model adversarial review.

Every technical mechanism, file path, symbol name, and benchmark result below is grounded directly in the live repository and its checked-in `bench/**/results*.json` snapshots (see [`benchmarks.md`](benchmarks.md) for full methodology and reproduction commands).

---

## 1. First-Principles Philosophies

### Purity and Strict Immutability Turn Safety Into Speed

Most managed runtimes pay a permanent tax for mutability: concurrent GC write barriers on every pointer store, conservative alias analysis that blocks optimization, and locks or defensive copies across threads. Alien eliminates those taxes at the language boundary:

- **Direct SSA without `mem2reg` ([`AIR.md`](AIR.md)):** Without mutable globals or `setq`/`while` loops, `let` bindings are already SSA values, `if`/`match` joins map straight to block parameters, and self-tail recursion lowers directly to loop jumps.
- **Zero heap write barriers in user code:** Lowered user code emits zero GC write barriers (`l.store.wb` appears only inside FBIP in-place mutations and runtime helpers).
- **Alias-free immutable loads (`l.load.imm`):** Immutable field loads omit AIR's implicit memory-order token, unlocking aggressive GVN, CSE, and hoisting across ordinary operations without fragile C-style alias analysis.
- **Lock-free, zero-copy parallelism (`--caps none`):** Statically enforced purity lets `pmap`, `par-let`, `pmap-vec`, and `pfold` share immutable inputs across threads with zero locks, zero mutexes, and zero defensive copies.

### Affine Uniqueness (`!T`) and Borrows (`&T`): Value Semantics With In-Place Machine Code

Immutability alone would still pay copy overhead on container updates. Alien closes that gap through **Functional-But-In-Place (FBIP)** linear ownership ([`xa_comp_o2_fbip.aln`](../src/xa_comp_o2_fbip.aln), [`xa_comp_borrow.aln`](../src/xa_comp_borrow.aln)):

- **Compile-time single ownership:** Affine containers (`!vec`, `!map`, `!strbuf`, `!u8-vec`, `!i32-vec`, `!i64-vec`, `!f32-vec`, `!f64-vec`) lower updates to destructive in-place reuse ops (`h.vec.set.reuse`, `h.map.put.reuse`, `h.rev.reuse`, `rt_fbip_strbuf_to_str`).
- **Zero GC tracing on packed scalars:** Homogeneous packed vectors store raw unboxed scalars with zero GC scanning and zero write barriers even in old space.
- **Concurrent read-only borrows (`&T`):** Carried across separate compilation units (`UNIQ_BORROW`), `&T` lets `par-let` branches read an outer `!T` concurrently without cloning while preserving in-place FBIP ownership after the join.

### One Compact Self-Hosted Compiler, Direct Machine Code, Zero External Toolchain

Alien compiles itself and user programs through a single modular self-hosted compiler (assembled into [`xa_compiler_all.aln`](../src/xa_compiler_all.aln); see [`internals.md`](internals.md) for the live module inventory) with **zero LLVM, GCC, `as`, `ld`, or `libc` dependencies**:

- **Direct multi-target emission ([`MULTI-TARGET.md`](MULTI-TARGET.md)):** One pipeline (`AST -> AIR-H -> AIR-L -> target MIR -> raw machine bytes`) emits static Linux ELF64, relocatable ELF64, Apple Mach-O 64, Win64 COFF64, WebAssembly (`wasm32`), authenticated `XAO7`/`XAO8` objects, and in-process W^X JIT buffers directly.
- **Preassembled x86-64 runtime template shards ([`xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln)):** Runtime routines link directly as preassembled machine-code shards instead of being re-lowered on every compile.
- **Cold compile speed ([`bench/results.json`](../bench/results.json), `mini_alien.aln`):**
  - Alien `-O1`: **61.83 ms** (**#1**: **1.36x** faster than Go `83.87 ms`, **2.94x** faster than `gcc -O0` `182.00 ms`, **13.65x** faster than `gcc -O2` `844.15 ms`, **40.86x** faster than `rustc -O` `2,526.67 ms`).
  - Alien `-O2`: **188.96 ms** (**4.47x** faster than `gcc -O2`, **13.37x** faster than `rustc -O`).

### Pay Only for What You Use (Zero Ambient Runtime Tax)

- **Default whole-program tree-shaking (`--shake`):** Prunes unreachable user functions, runtime routines, `.data` records, closures, and trampolines before code emission (`xa-shake-mod-opts`, `xa-air-rt-shake-scan-mod-fns`, [`xa_be_wasm_diet.aln`](../src/xa_be_wasm_diet.aln)).
- **Mechanically enforced zero-bloat closures:**
  - Hello World carries **0** crypto symbols (`HELLO_WORLD_CRYPTO_SYMS=0`).
  - Wired AlienOS builds carry **0** wireless modules.
  - Cold AlienBrowser Wasm32 (**308.7 KiB** gz9) carries **0/42** banned JS, media, PDF, or studio modules.
  - Default binaries pay **0** ACR scheduler or preemption poll overhead unless `--acr` is requested.
- **No runtime interop bridges:**
  - Alien-ML executes natively in compiled Alien plus C11/CUDA with zero Python, GIL, or PyTorch runtime bridge.
  - AlienTouch compiles straight to ARM64 and Wasm32 with zero JS bridge.
  - AlienWeb and AlienMVC talk to AlienDB in-process over ACR actors with zero TCP, SQL, or ORM serialization boundary.

### Static Semantics and Formal Verification Unlock Speed

In Alien, verification does not compete with optimization; it makes aggressive optimization safe:

- **Static types eliminate runtime checks:** Length-indexed vectors (`(vec T N)`, `(vec T (+ M N))`), closed-world `def-` helpers, and compile-time `trait`/`impl` monomorphization remove bounds checks, type guards, and vtable calls.
- **Verifiers unlock low-level compiler wins ([`verification-and-security.md`](verification-and-security.md)):**
  - `alien-ir-verify` enforces MIR and GC-rooting soundness so call-free leaves can safely unlock pinned GC heap registers (`r12`/`r13`).
  - [`gpu_bank_check.aln`](../lib/ml/gpu_bank_check.aln) statically catches and eliminates 32-way GPU shared-memory bank conflicts.
  - `alien-opt` ([`xa_opt.aln`](../tools/xa_opt.aln)) applies **53** Lean-4-proved algebraic and stream-fusion rewrite laws in parallel.
  - Thousands of machine-checked Lean 4.36.0 theorems (`0 sorry` inside Lean; live public/total inventory in [`verification-and-security.md`](verification-and-security.md#complete-lean-4-verification-inventory)) certify compiler, ACR, OS, crypto, DB, DW, ML, browser, touch, games, audio, and media invariants.
- **Architectural precision note:** Arbitrary Lean 4 `requires`/`ensures` contracts are erased before AIR lowering ([`xa_air_lower.aln`](../src/xa_air_lower.aln)) so they carry zero runtime cost in release builds (checked only under `--check-contracts`). Machine-code bounds-check elimination comes from length-indexed vector types, pinned AIR `h.refine` facts, and `-O2` counted-loop versioning.

---

## 2. Language, Compiler, Optimizer, and Direct Backends

### Compact Tagged Representation and Unboxed Data

- **61-bit tagged words with tag-folded addressing ([`xa_air.aln`](../src/xa_air.aln)):**
  - 3-bit low tags: `0` fixnum (`n<<3`), `1` pair, `2` string, `3` symbol, `4` closure, `5` boxed-other, `6` BigInt, `7` immediate.
  - Tags fold directly into x86-64 ModRM/SIB displacements (`[p+7]`, `[p+15]`, `[v+11+8i]`) and AArch64 unscaled `ldur`/`stur` offsets with zero untag instructions.
- **Unboxed structs and vectors:** `SUBTAG_RAW_F64_STRUCT` (header kind `120`), `SUBTAG_RAW_I64_STRUCT` (kind `152`), and packed vectors (`f64-vec`, `f32-vec`, `i64-vec`, `i32-vec`, `u8-vec`) keep raw scalars contiguous with zero per-element boxing.
- **Native unboxed 64-bit wrapping `u64` ALU ([`ALIEN-U64-DESIGN.md`](ALIEN-U64-DESIGN.md), [`bench/u64/results.json`](../bench/u64/results.json)):** Keeps full 64-bit wrapping accumulators unboxed in machine GPRs and 512-bit EVEX `zmm` lanes across x86-64, AArch64, and Wasm32, sweeping **6/6 #1** vs GCC 15.2.1 and Clang 23.1.3 `-O3 -march=x86-64-v3`:
  - `SplitMix64`: **24.96 ms** (**2.70x** GCC `67.38 ms`, **2.40x** Clang `59.81 ms`)
  - Two-accumulator `pair`: **1.52 ms** (**2.31x** GCC `3.50 ms`, **1.64x** Clang `2.48 ms`)
  - `xxHash64`: **4.60 ms** (**1.47x** GCC `6.76 ms`, **1.45x** Clang `6.67 ms`)
  - `128-bit mul-accumulate`: **70.17 ms** (**1.21x** GCC `84.82 ms`, **1.05x** Clang `73.72 ms`)
  - `TwangMix64` (**493.42 ms**, **1.21x** GCC / **1.14x** Clang) and `MurmurHash64A` (**11.98 ms**, **1.01x** GCC / **1.01x** Clang)
- **Closed-world `def-` functions:** Enable parameter/return guard elision, interprocedural BCE, dead-code elimination, and raw unboxed `f64` calls.

### Type System and Compiler Interplay

Alien's type system is not a separate linter bolted onto a dynamic runtime; it directly feeds facts into AIR lowering and optimization so stronger types translate straight into faster machine code ([`xa_comp_types.aln`](../src/xa_comp_types.aln), [`xa_air_lower.aln`](../src/xa_air_lower.aln)):

- **Zero-cost nominal `newtype` and effect-parameter erasure ([`xa_comp_newtype.aln`](../src/xa_comp_newtype.aln)):**
  - `newtype` wrappers are checked nominally by the typechecker and erased inside `xa-infer-types-mod-core` before codegen type tables and unboxed `f64` lowering, emitting byte-identical AIR-L to their raw underlying types.
  - Effect parameters on `struct`, `data`, and `type` (such as `(Router !io)` vs `(Router !pure)`) erase completely before lowering, preserving static effect variance at zero runtime cost.
- **Type-directed unboxed `f64` calling convention ([`xa_comp_o2_rewrite.aln`](../src/xa_comp_o2_rewrite.aln), [`xa_air_lower_dual.aln`](../src/xa_air_lower_dual.aln)):**
  - Static `f64` parameter and return types feed `xa-o2-attach-f64abi` so internal `def-` callers jump directly to raw XMM/D-register workers (`__air_lam_<name>_f64`) while exported functions expose a dual entry (raw worker plus guarded boxed wrapper).
  - Running with `--no-typecheck` explicitly turns off both closed-world guard elision and the unboxed `f64` ABI while retaining safety via runtime guards, illustrating how directly typechecking drives codegen speed.
- **Static monomorphization of traits and constrained generics ([`xa_comp_traits_mono.aln`](../src/xa_comp_traits_mono.aln)):**
  - `trait` and `impl` calls, multi-parameter traits, associated types, and constrained generic headers (`(a Ord)`) monomorphize statically into direct calls with zero runtime dictionaries and zero vtables (dynamic dispatch is strictly opt-in via `(dyn Trait)`).
- **Closed-world guard elision, self-tail bypass, and parameter-kind inference ([`xa_comp_rec.aln`](../src/xa_comp_rec.aln), [`internals.md`](internals.md)):**
  - Public entry guards enforce safety once at module boundaries, while closed-world `def-` helpers drop parameter and return guards that every call site provably satisfies.
  - Self-recursive guarded functions compile a second loop header (`xa-air-l-s1-*`) entered by self-tail calls that forward guarded struct, record, or length-indexed vector parameters unchanged, running entry checks once per outer call instead of once per iteration.
  - Closed-world hypothesis solving (`xa-cwh-solve`) infers canonical record and plain-vector kinds even for unannotated `def-` loops from their typed call sites:
    - An untyped 8-field record loop calling a typed helper drops from **164M** to **35M** instructions (**4.69x** fewer, matching the fully typed loop's `33M`).
    - A `(vec i64 N)` dot-product loop (`N = 1024`, 50k reps) drops from **1,488M** to **771M** instructions (**1.93x** fewer) by hoisting the `__xa_plain_vec_p` check out of the loop.
- **Length-indexed vectors and shared length variables driving BCE ([`xa_air_lower_tvec.aln`](../src/xa_air_lower_tvec.aln), [`xa_air_lower_h2l_flow.aln`](../src/xa_air_lower_h2l_flow.aln)):**
  - Literal lengths (`(f64-vec N)`) and shared generic length variables (`(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 ...)`) erase to one entry guard whose `len == K` or `len b == len a` edge feeds AIR facts (`(len-is K)`, `(len-class ID)`, `(range 0 MAX)` via `bcetbl`), folding `len` to constants and eliminating inner-loop bounds checks across equal-length vectors.
  - Compound linear-length guards like `(vec T (+ M N))` qualify for self-tail bypass, cutting a `(+ M N)` read loop from **2.99** to **1.21 ns/elem** (**2.47x** faster, matching raw `i64-vec`).
  - Certified `len-lin` and `shape` relations (`xa-air-wproof-certify-fns`, re-verified on AIR-L by `xa-air-wproof-l-check`) clone guard-free verified twins (`__air_u_<name>`) entered strictly from certified direct call sites.
- **Guard-to-fact handshake for unboxed structs and singleton unions:**
  - Even when a public `struct` parameter guard stays, its success edge pins a known-struct fact onto the refined SSA value so every subsequent `SUBTAG_RAW_F64_STRUCT` and `SUBTAG_RAW_I64_STRUCT` field read compiles to an unchecked, unboxed scalar load; statically rejecting `vec-set` on declared `struct`/`data` types prevents raw-struct forgery without extra runtime tags.
  - Singleton symbol unions (`(or 'get 'post 'put 'delete)`) check `case` exhaustiveness statically before lowering to O(1) multiplicative perfect-hash jump tables, and each membership check reduces to one tag test plus one interned-pointer compare.
- **Affine `!T`, borrows `&T`, and capability types steering optimization ([`xa_comp_borrow.aln`](../src/xa_comp_borrow.aln), [`xa_comp_caps_check.aln`](../src/xa_comp_caps_check.aln)):**
  - Uniqueness and borrow types directly emit FBIP destructive reuse ops (`h.vec.set.reuse`, `rt_fbip_strbuf_to_str`) and zero-copy concurrent `par-let` borrows.
  - Static capability/effect types (`--caps none`, cross-unit `XIF1` effect stubs) populate compiler purity and totality tables (`totaltbl`) for safe CSE, dead-call elimination, and lock-free parallelization.

### Two-Tier, Parallel, and Cached Compilation Pipeline

- **Two-tier compilation ([`xa_comp_o2.aln`](../src/xa_comp_o2.aln), [`xa_comp_mod_m4b.aln`](../src/xa_comp_mod_m4b.aln)):**
  - `-O1` delivers sub-40 ms cold builds while still running guard elision, unboxed `f64`, GVN, LICM, and hole-aware linear-scan RA.
  - `-O2` adds single-pass cached AST analysis, 4/8/16-worker parallel AST rewriting, and full loop, SROA, and SIMD passes.
- **Deterministic parallel per-chunk codegen ([`xa_comp_mod.aln`](../src/xa_comp_mod.aln)):** Modules with `>= 64` functions split into 4 `pmap-vec` chunks (`8` at `>= 160` functions) with disjoint label ranges, preserving the exact byte-identical **Stage-2 == Stage-3** fixed point (the compiler compiles itself twice into byte-identical binaries).
- **Two-tier Macro Expansion Cache ([`xa_comp_mod_macro.aln`](../src/xa_comp_mod_macro.aln)):** Content-hash caches Tier-1 private-macro modules and Tier-2 whole-program expansions with native SHA-256 checks and zero sandbox subprocess forks on hit.
- **Incremental `XAO7`/`XAO8` linker & `--mod-cache` ([`xa_comp_mod_xao.aln`](../src/xa_comp_mod_xao.aln), [`xa_xao_linker.aln`](../tools/xa_xao_linker.aln)):** HMAC-SHA256-authenticated per-module objects link in parallel (`alien-link`) with verified cross-unit guard-eliding entries; `--mod-cache` caches frontend and single-output builds across Linux ELF, Apple Mach-O, and Wasm32.
- **Warm `AF_UNIX` daemon (`--fast`, `--eval-fast`) & parallel E-graph optimizer ([`xa_opt.aln`](../tools/xa_opt.aln)):** Eliminates startup latency on iterative loops and accelerates equality saturation **1.88x-2.39x** via `!map`, `with-arena`, and 4-chunk `pmap-vec`.

### AIR-H and AIR-L Optimization Passes

- **Pinned `h.refine` / `vtag` facts & verified twins ([`xa_air_opt_airh.aln`](../src/xa_air_opt_airh.aln), [`xa_air_lower_h2l_flow.aln`](../src/xa_air_lower_h2l_flow.aln)):**
  - Flow-sensitive facts (`kind`, `tag`, `fix`, `range`, `len-of`, `len-lin`, `shape`, `nonzero`, `unique`, `young`) attach via pinned `h.refine` instructions that cannot float above their justifying check edge.
  - Certified `len-lin` and `shape` relations emit guard-free twin functions (`__air_u_<name>`) and drive length-indexed BCE (`xa-air-h2l-bce-eqlen`).
- **Known-bits abstract interpretation ([`xa_air_opt_kb.aln`](../src/xa_air_opt_kb.aln)):** Tracks `(src, shift, mask, lo, hi)` and literal string lengths (`slen`), eliminating constant-table bounds checks (e.g., `(byte tbl (fxand x 255))`) and collapsing redundant tagged-fixnum shift-mask chains.
- **Unboxed `f64` everywhere ([`xa_air_lower_dual.aln`](../src/xa_air_lower_dual.aln), [`xa_air_opt_licm.aln`](../src/xa_air_opt_licm.aln)):**
  - Loop-carried and join `f64` values stay in FP registers; exported `f64` functions emit dual entries (`__air_lam_<name>_f64` raw worker plus boxed wrapper).
  - Closed-world `raw-f64-v2` passes up to 32 raw `f64` args; `raw-mv` returns `2..8` typed values in GPR+FP registers.
  - `xa-air-opt-licm-sink-fn` sinks cold `f64` boxes off hot paths; `xa-air-opt-l-fminmax-fn` fuses branchless `l.fmin`/`l.fmax`.
- **Multi-round SROA, HOF specialization & IPA ([`xa_air_opt_sroa.aln`](../src/xa_air_opt_sroa.aln), [`xa_air_opt_ipa.aln`](../src/xa_air_opt_ipa.aln), [`xa_air_opt_ipa_ret.aln`](../src/xa_air_opt_ipa_ret.aln)):**
  - Up to 4 nested rounds of SROA scalarize non-escaping pairs, structs, tuples, ADTs, and phi-groups.
  - Return-value SROA (`xa-air-ipa-ret-sroa`) returns fresh pairs, structs, and `Result` values in registers.
  - Escape-free closures devirtualize, HOFs specialize per callee (`xa-air-ipa-spec-hof`), and leaf loops inline directly.
- **Availability GVN & register-pressure-budgeted LICM ([`xa_air_opt_airl_b.aln`](../src/xa_air_opt_airl_b.aln), [`xa_air_opt_licm.aln`](../src/xa_air_opt_licm.aln)):** Cold-block-aware GVN eliminates duplicate `vtag` checks, fixnum compares, and immutable byte loads; LICM hoists invariant ALU, float, length loads, and constants under an explicit `<= 8` live register budget.
- **Counted-loop BCE, writable versioning & window BCE ([`xa_air_opt_loop.aln`](../src/xa_air_opt_loop.aln), [`xa_air_opt_loop_bw.aln`](../src/xa_air_opt_loop_bw.aln), [`xa_air_opt_pwf.aln`](../src/xa_air_opt_pwf.aln)):**
  - Versions innermost counted loops behind one non-trapping range dispatch for affine indices, hoisting bounds checks, IV overflow checks, and FBIP `rt_w1d_vec_writable` probes.
  - Coalesces straight-line offset runs (`v[3i]..v[3i+2]`) into one min/max guard and threads 1-bit loop-carried writability flags across `!vec`/`!strbuf` chains.
- **Cross-target SIMD auto-vectorization & 5-type SLP ([`xa_air_opt_loop_vec.aln`](../src/xa_air_opt_loop_vec.aln), [`xa_air_opt_loop_slp.aln`](../src/xa_air_opt_loop_slp.aln)):**
  - Auto-vectorizes reductions (`v16i8`, `v2i64`, `v4i32` dot), elementwise maps (`f64`/`f32`/`i64`/`i32`/`u8`), clamp trees, and unrolled multi-store loops.
  - Emits 256-bit AVX2+FMA3 on x86-64, unconditionally legalized to 2x128-bit NEON (`ldp`/`stp q` pairing) on AArch64 and 2x128-bit SIMD128 (paired `offset=16` bounds-check fusion) on Wasm32.
- **O(1) `case` dispatch ([`xa_air_lower_plan.aln`](../src/xa_air_lower_plan.aln)):** Compiles symbol `case` into multiplicative perfect-hash tables (up to 256 slots) and fixnum `case` into dense jump tables or balanced BSTs.

### Shared Register Allocator and Multi-Target Direct Backends

- **Hole-aware linear-scan MIR RA ([`xa_air_ra.aln`](../src/xa_air_ra.aln), [`xa_air_ra_alloc.aln`](../src/xa_air_ra_alloc.aln)):** Exact lifetime holes, loop-depth-weighted spill costs, relocation before eviction, edge-weighted coalescing, lookahead chain hints, constant rematerialization, and cold-safepoint save plans that keep hot caller-saved registers live across `l.alloc` slow paths.
- **x86-64 direct encoder ([`xa_ir_asm.aln`](../src/xa_ir_asm.aln), [`xa_be_x64_peep.aln`](../src/xa_be_x64_peep.aln)):**
  - Encodes opcodes `0..386` directly to ELF64, `XAO7`-`XAO9`, or W^X JIT: scalar GPR/FP, CPUID-gated BMI2 non-destructive shifts (`shlx`/`shrx`/`sarx`), AVX2+FMA3+F16C, SHA-NI/VAES, and all four runtime CPUID+XGETBV-gated **512-bit EVEX `%zmm` AVX-512 pillars** (8-wide `f64`/`i64`, 16-wide `f32`/`i32`, and 64-wide AVX-512BW `u8` byte scanners with opmask `k1`).
  - Applies streaming peepholes, SIB FP loads, read-modify-write ops, `tzcnt`/`ror`/`bt-rr` idioms, leaf-CFG shrink-wrapping, CPUID-gated SSE4.1 `roundsd` hardware `f64-floor`/`ceil`/`trunc` (`1.03 ns/elem` matching GCC 15.2, alongside AArch64 `frint*` and Wasm32 `f64.floor`/`ceil`/`trunc`), CPUID/XGETBV-gated AVX-512VL EVEX `vpmullq`/`vprolq` (`u64` hash loops), `align32` hot leaves, `r12`/`r13` NHR register unlocking, IPRA clobber masks for Typed Alien-S leaves, and dynamic `-O2` running GC-slot counts (`xa-gcd-run`).
  - Cross-ISA vectorization and tag-elimination passes add forward `tag0` product-witness dataflow (dropping redundant `and $-8` masks in constant-seeded hash loops), 16-byte `u8-vec` range-select SIMD (up to **22.2x** faster ASCII lowercase/`u8` saturating add and **2.48x** faster ASCII validation than Clang/GCC `-O3`), and auto-vectorized `i32` constant `div`/`mod` plus multi-output civil-date loops (`v.umulhs`/`v.shr`/`v.shl` across x86-64 AVX2, AArch64 NEON, and Wasm32 SIMD128: **13.06x** faster `days_to_ymd`, beating GCC `-O3` by `6.8%` and Clang AVX2 by `2.5%`).
- **AArch64 & Apple Mach-O ([`xa_be_a64_peep.aln`](../src/xa_be_a64_peep.aln), [`xa_obj_macho.aln`](../src/xa_obj_macho.aln)):** Direct ARMv8-A encoder, `ldp`/`stp q` NEON pairing, NHR frameless call-graph fixpoint, `cbz`/`cbnz`/`csel` fusion, and ARMv8.1-A LSE atomics (`--a64-lse`).
- **WebAssembly ([`xa_be_wasm_cfg.aln`](../src/xa_be_wasm_cfg.aln), [`xa_be_wasm_diet.aln`](../src/xa_be_wasm_diet.aln), [`xa_be_wasm_vec.aln`](../src/xa_be_wasm_vec.aln), [`xa_obj_wasm.aln`](../src/xa_obj_wasm.aln)):**
  - Structured CFG lowering eliminates `$pc` `br_table` dispatchers on reducible loops and applies forward-meet bounds-check elimination.
  - `--wasm-compact` plus `--wasm-strip` diet shrinks `hello.wasm` to **3,568 B** raw (**1,962 B** gzipped).
  - Globally hash-consed 8B/cell static-quote DAGs unpack lazily into `.bss` with zero nursery churn.
  - Native `0xFD` `v128` SIMD128 lowering covers auto-vectorized loops and SIMD byte-lane media leaves.

### Runtime, Typed Alien-S, Zero-Stack-Map GC, Arenas, and SWAR Symtab

- **Typed Alien-S portable leaves ([`xa_air_rt_expand.aln`](../src/xa_air_rt_expand.aln), [`ALIEN-S.md`](ALIEN-S.md)):** No-GC raw `i64` plus borrowed `(slice u8 [mut])` leaf dialect with automatic difference-constraint BCE, loop versioning, and zero MIR safepoints, powering hot byte/string kernels (`rt_w1d_cmp_bytes`, `rt_w1d_find_byte_raw`) and bare-metal OS/HAL/FS leaves.
- **Counted-slot precise GC with pinned `hp`/`hl` registers ([`xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln)):**
  - Inline bump allocation takes 3-5 instructions using pinned registers (`r12`/`r13` x86-64, `x27`/`x26` AArch64).
  - Precise collection needs zero stack maps (each GC frame records slot count `N` at `[fp-8]`; pure leaves stay frameless `N=0`).
  - Per-thread private heaps eliminate global stop-the-world pauses.
  - Post-init globals freeze into immortal read-only memory (`0` static roots scanned); objects `>= 256 KiB` promote into non-moving Large-Object Space, backed by a bounded process-wide `>= 1 MiB` slab reuse pool (`rt_slab_pool`, `<= 32 MiB`) and zero-copy warm worker leaf handoff (`-35%` wall time on 8-core Morlet CWT and `~1.8x` faster large-object churn).
- **Scoped pure bump arenas `(with-arena ...)`:** 64-deep thread-local bump stack with `MAP_NORESERVE` nursery expansion; normal exit runs Cheney evacuation on only the live return value and rewinds `hp` in O(1), reclaiming all temporaries without running GC.
- **65,536-bucket lock-free SWAR symbol table ([`xa_air_rt_core_str.aln`](../src/xa_air_rt_core_str.aln)):** Lock-free reads with 8-byte SWAR ASCII-lowercase compares, `getrandom`-keyed `wymix` hashing, and a young-symbol bitmap so minor GC sweeps only dirty buckets (16,384 buckets on Wasm32).

### Verified Core Benchmark Evidence ([`bench/results.json`](../bench/results.json))

- **Compile time (`mini_alien.aln`):**
  - Alien `-O1`: **61.83 ms** (**#1**: **1.36x** Go `83.87 ms`, **2.94x** `gcc -O0` `182.00 ms`, **13.65x** `gcc -O2` `844.15 ms`, **40.86x** `rustc -O` `2,526.67 ms`).
  - Alien `-O2`: **188.96 ms** (**4.47x** `gcc -O2`, **13.37x** `rustc -O`).
- **Steady-state runtime (`mini_alien.*`, bit-identical output, 4/4 outright `#1` runtime workloads and 5/5 `#1` including `-O1` compile speed):**
  - `parse-audit` (4.60M AST nodes, exact `4,596,058`): **314.42 ms** (**#1**: **1.08x** Go `338.77 ms`, **1.12x** C `-O2` `353.36 ms`, **1.81x** Node `569.80 ms`, **2.39x** Rust `-O` `750.63 ms`, **6.76x** Erlang `2,125.27 ms`, **20.44x** Python `6,427.51 ms`; live regression from prior `246.71 ms`, **WIP**).
  - `eval-symbolic` (50k TCO + closures + HAMT): **11.19 ms** (**#1**: **1.56x** C `-O2` `17.47 ms`, **2.22x** Rust `-O` `24.83 ms`, **2.41x** Go `27.02 ms`, **63.87x** Python `714.67 ms`).
  - `parallel-batch` (72 files, 6.13M nodes, 4 workers): **46.40 ms** (**#1**: **1.61x** C `-O2` `74.63 ms`, **1.97x** Go `91.52 ms`, **3.53x** Rust `-O` `163.60 ms`, **5.61x** Node `260.48 ms`, **10.64x** Erlang `493.61 ms`, **31.14x** Python `1,445.01 ms`; live regression from prior `32.06 ms`, **WIP**).
  - `live-codegen`: **42.94 ms** (**#1**: **1.17x** Node `50.22 ms`, **3.81x** Python `163.64 ms`, **7.50x** Erlang `322.24 ms`, **18.27x** C `-O2` `784.34 ms`, **80.12x** Rust `-O` `3,440.48 ms`, **173.59x** Go `7,453.76 ms`).
- **Static zero-libc binary size:**
  - `mini_alien`: **302.4 KB** (`-O1`) / **315.3 KB** (`-O2`) (**18.7x** smaller than Go `5.65 MB`, **35.7x** smaller than Rust `10.78 MB`; `hello` compiles to **148.1 KB** static ELF64 with `552 B` `.bss`).
  - Bare static zero-libc CLI binary: **13.8 KB** (`x86-64`) and **9.2 KB** (`aarch64`).
- **Token compactness & formal surface (`mini_alien.*`):**
  - **12,971** code est. LLM tokens (**1.05x** Python `12,326`), smaller than Erlang (`1.20x`), Node (`1.35x`), Go (`1.41x`), Rust (`1.70x`), and C11 (`1.74x`).
  - **0** static safety hazards; **3.81 ms** Lean 4 extraction requiring **5.09x** less handwritten proof LOC and **53x** fewer hypotheses than C11.

---

- **Freestanding bare-metal `x86-64-none` leaves ([`bench/alien_s/results.json`](../bench/alien_s/results.json)):** 5 checked byte-slice kernels sweep **15/15 (100%) `#1`** against GCC 15.2 `-O3`, Clang 23.1 `-O3`, and Rust 1.99 `#![no_std]` `-O3` (**1.04x-2.23x** faster: `eq_bytes` **11.35 ns**, `cmp_bytes` **16.57 ns**, `find_byte` **24.08 ns**, `scan_dec_exp` **5.86 ns** beating GCC `6.30`, Clang `7.19`, and Rust `7.47 ns`, and zero-LUT `crc32c_sw` **1,344.86 ns** at **1,295 B** `.text` with `0` undefined symbols, `60 B` smaller than Rust `no_std` `1,355 B`).

## 3. Concurrency (`--acr`), Zero-GC Stdlib, and Built-In Cryptography

### M:N Preemptive Green Actors (`--acr`) and Zero-Copy Fork-Join

- **Zero-syscall context switches ([`xa_acr_x64_switch.aln`](../src/xa_acr_x64_switch.aln), [`xa_acr_a64_switch.aln`](../src/xa_acr_a64_switch.aln)):** Saves a 56-byte callee-saved frame and switches Thread Context via a single 5-byte `wrgsbase` (`HWCAP2_FSGSBASE`) on x86-64 or pinned `x28` on AArch64.
- **3-instruction reduction polls ([`xa_acr_pass.aln`](../src/xa_acr_pass.aln)):** Post-RA CFG verification ([`PreemptSafe.lean`](../bench/verify/acr/PreemptSafe.lean)) guarantees bounded preemption with zero poll-free cycles.
- **256-slot Split Chase-Lev work-stealing deque ([`xa_acr_compile.aln`](../src/xa_acr_compile.aln), [`xa_acr_runtime_sched.aln`](../src/xa_acr_runtime_sched.aln)):** Cache-line-separated `CL_TOP`/`CL_SPLIT`/`CL_BOT` keep up to 8 items private for fence-free local pops and zero-atomic empty checks while publishing immediately whenever any peer sleeps.
- **Direct actor-to-actor handoff & sub-KiB template-delta parking:** `runnext` LIFO direct handoff skips the scheduler stack on untimed `recv`, lock-free Treiber lanes handle fan-in, and parked actors detach their 128 KiB TC into compact template-delta images (`0.64 KiB/actor` at 50k and `0.57 KiB/actor` at 500k live actors in the separate fan-out and scale benchmarks).
- **Zero-copy messaging & `mremap` page transfers ([`acr_linear.aln`](../lib/acr_linear.aln)):** Immutable binaries `>= 4 KiB` share atomically ref-counted `SHARED_BIN` buffers; sending affine `!i64-vec`/`!f64-vec` `>= 64 KiB` transfers whole 4 KiB pages via Linux `mremap(MREMAP_MAYMOVE | MREMAP_DONTUNMAP)`.
- **Per-worker `epoll` shards & opt-in `io_uring` ([`xa_acr_uring_pbuf.aln`](../src/xa_acr_uring_pbuf.aln), [`ACR.md`](ACR.md)):**
  - Generational socket tables use asymmetric `sys_membarrier` hazard pins (zero atomic RMW on hot borrows).
  - Opt-in `SINGLE_ISSUER | DEFER_TASKRUN` `io_uring` with 256-entry provided buffer rings reaches **481.6k req/s** keep-alive HTTP (**1.087x** over `epoll`).
- **Verified concurrency results ([`conc_bench/results.json`](../bench/acr/conc_bench/results.json), [`proto_bench/results.json`](../bench/acr/proto_bench/results.json)):**
  - `pingpong`: **50.83 ns/hop** (**2.96x** Go).
  - `ring` (1,000 actors): **107.33 ns/hop** (**1.70x** Go).
  - `fanout` (50k live actors): **31.55 ms** (**2.84x** faster than Go).
  - `fanout` peak RSS: **0.64 KiB/actor** (**4.34x** less than Go).
  - `scale-500k` (500k live actors): **381.78 ms** total wall time (**2.05x** faster than Node.js, **2.11x** Go).
  - `scale-500k` peak RSS: **0.57 KiB/actor** (**2.45x** less than Node.js, **5.04x** less than Go).
  - `https` (TLS 1.3): **335,306.84 req/s** (**1.73x** Go), **13,340 KiB** peak RSS (**-17.9%** lower than Go `16,248 KiB`).
  - `https-fresh` (full TLS 1.3 handshakes): **5,764.56 req/s** (**1.36x** Go), **11,848 KiB** peak RSS (**-20.3%** lower than Go).
  - `https-psk` (resumed TLS 1.3): **8,142.26 req/s** (**1.58x** Go `5,155.71 req/s`), **11,952 KiB** peak RSS (**-20.6%** lower than Go `15,044 KiB`).
  - `grpc-tls`: **169,749.06 calls/s** (**1.72x** Go), **11,496 KiB** peak RSS (**-27.1%** lower than Go).
  - `grpc-h2c`: **197,301.15 calls/s** (**2.27x** Go), **11,584 KiB** peak RSS (**-23.3%** lower than Go).
  - `raft` (3 in-process replicas): **139,206.96 commits/s** (**1.49x** Go `93,409.31`, **1.55x** Erlang `89,721.17`), **5,224 KiB** peak RSS (**2.84x** less than Go).
  - Stock 8-core `pmap` scaling: **4.1x-7.1x**.

### Pure Zero-GC Stdlib Codecs ([`lib/`](../lib/README.md))

All core codecs compile under `--caps none --strict-types` using one zero-GC toolkit: affine `!strbuf` with inline word pushes and zero-copy freeze, inline unboxed `bytes-u16/32/56-at` reads, AVX2/SSE2/NEON byte scanners, unboxed `(values ...)` multi-value register returns, flat `!i32-vec`/`!i64-vec` arenas, and scoped `(with-arena ...)`:

- **JSON ([`json.aln`](../lib/json.aln), [`json_scan.aln`](../lib/json_scan.aln)):** AVX2/SSE2 `bytes-find-json-special` returns direct `sub` slices for unescaped UTF-8 strings, allocating a `!strbuf` only on backslash escapes.
- **WebSocket ([`websocket.aln`](../lib/websocket.aln)):** `mask-28` masks 28 octets/iteration via four 7-byte SWAR `u56` XORs in 5 registers.
- **ASN.1/DER ([`asn1.aln`](../lib/asn1.aln)):** Two-pass `Plan` computes exact lengths and DER SET sort order before emitting into one pre-sized `!strbuf`.
- **Cron ([`cron.aln`](../lib/cron.aln)):** Compiles schedules into 5 raw 6-field `i64` bitmask structs for O(1) `fxand`/`fxshl` matching.
- **CDCL SAT ([`sat.aln`](../lib/sat.aln), [`sat_arena.aln`](../lib/sat_arena.aln)):** Packs the entire solver state (watch lists, trail, EVSIDS heap, clauses, DRAT log) into one flat affine `!i32-vec` with zero bytes allocated between conflicts.
- **TSDB, Protobuf, DNS, HTTP/2, Raft & SQLite ([`tsdb.aln`](../lib/tsdb.aln), [`protobuf.aln`](../lib/protobuf.aln), [`dns.aln`](../lib/dns.aln), [`http2.aln`](../lib/http2.aln), [`raft.aln`](../lib/raft.aln), [`sqlite.aln`](../lib/sqlite.aln)):** 56-bit word-packed Gorilla bitstreams, bounded 16-entry `FieldOrder` spines, 61-bit wire fixnums, streaming zero-materialization B-tree cursor folds, and O(1) `!i64-vec` visited-page bitmaps.

### Built-In Constant-Time SIMD Cryptography ([`CRYPTOGRAPHY.md`](CRYPTOGRAPHY.md))

- **Zero OpenSSL/EVP indirection:** Eliminates OpenSSL's `EVP_*` provider dispatch, heap-allocated context structs, `OSSL_PARAM` lookups, and PLT calls by invoking CPUID-gated, tree-shaken machine-code SIMD leaves directly ([`xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`xa_comp_aead_simd_x64.aln`](../src/xa_comp_aead_simd_x64.aln), [`xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln)).
- **Non-moving `SecretSlot` slabs + zero-alloc FBIP AEAD ([`xa_air_rt_w1_data_siv.aln`](../src/xa_air_rt_w1_data_siv.aln)):** Lock-free 16-shard pre-expanded AES-GCM, TLS 1.3, and zero-frame AES-128-ECB HP key caches live in `MADV_DONTDUMP`/`MADV_WIPEONFORK` slabs with zero GC tracing, zero per-call key expansion, linear multi-core scaling, and Linux x86-64 `--lib` HW parity, feeding affine `AeadStream` into TLS 1.3, gRPC, QUIC, and Noise.
- **Hand-emitted SIMD leaves and C-ABI shims audited by `--ct-leaf` (805 suite checks: 550 ELF/object/negative + 1 JIT fuel + 254 synthetic `--ct-leaf-hex`, plus 96 unit tests in `alien-ir-verify --selftest`), alongside `--ct-check` (3,889 IR/MIR checks):**
  - 16-block ZMM VAES + Karatsuba GHASH (with fused 11/8/4-block AVX-512 tails and stitched seal flush) and Montgomery POLYVAL: **7,743 MB/s** `AES-256-GCM-SIV` (**22.6x** OpenSSL `342 MB/s`, separate pinned measurement).
  - Stitched 16-block ZMM ChaCha20 + 8-way AVX-512 IFMA Poly1305: **2,168 MB/s** (**1.33x** OpenSSL).
  - Pure 128-bit EVEX AVX-512VL Keccak in `xmm0..xmm24` (zero 512-bit downclocking, zero stack frame) + 4-lane AVX2 SHAKE + 4-lane AVX2 PQC NTT: **72.3k ops/s** ML-KEM-768 encap (**2.47x** OpenSSL, **4.96x** Go).
  - ML-DSA-65 verify: **18.7k ops/s** (**3.47x** OpenSSL, **3.95x** Go).
  - BMI2 (`mulx`) + ADX (`adcx`/`adox`) ECC field leaves + fused X25519 Montgomery ladder VM op 28: **63.4k ops/s** Ed25519 sign (**2.09x** OpenSSL), **23.5k ops/s** X25519 (**1.57x** OpenSSL, **2.08x** Go), and **1.16x-1.30x** P-256.
  - Register-resident AVX-512F Argon2id keeping the full 1,024-byte block in `zmm0..zmm15` via in-register `vshufi64x2` transposes: **2.84x** faster than OpenSSL 3.5.9 in AlienKey (`12.28` vs `34.82 ms`, part of **9/9 #1** across AlienKey) and **68.66 ms** Wasm32 unlock on Node 24.
- **Scorecard & audit scope ([`bench/crypto/results.json`](../bench/crypto/results.json), [`bench/crypto/tls_results.json`](../bench/crypto/tls_results.json), [`CRYPTO-AUDIT-SCOPE.md`](CRYPTO-AUDIT-SCOPE.md)):**
  - **Core primitives (`15/16` wins vs OpenSSL `3.5.9`):** **1.03x-3.47x** faster with SHA-NI hardware-floor parity on SHA-256 (**1,446** vs `1,445 MB/s`, `1.00x`).
  - **TLS 1.3 SansIO, QUIC 1-RTT & Noise AESGCM (`11/11` wins):** **1.06x-2.23x** faster (`3,040 MB/s` QUIC 1-RTT 1200B `1.20x`, `8,215 MB/s` QUIC 1-RTT 16KiB `1.12x`, `7,330 MB/s` Noise AESGCM `1.06x`, `2,078 ops/s` PQ mTLS `1.80x`; steady-state setup outside timing on both arms, handshake rows pair Alien's production SansIO client against a minimal bench responder vs OpenSSL full `libssl`).
  - **Protocol suite ([`bench/crypto_proto`](../bench/crypto_proto/), `6/6` wins):** **1.10x-10.70x** faster than C across 4 distinct quiet cores.
  - Faster than Go 1.27.3 on **14/15** Go-supported workloads (**1.16x-4.96x**) and at SHA-NI hardware-floor parity on SHA-256 (**1,446** vs `1,443 MB/s`, `1.00x`).
  - Verified against 89,245+ OpenSSL / reference-oracle differential checks, **32** Lean 4.36.0 proof files (**1,446** public theorems with `0 sorry` (zero skipped proof steps inside Lean)), and **7/7** live OpenSSL 3.5.9 `libssl` interop cases; built-in cryptography is not externally audited or FIPS 140-3 validated.

---

## 4. Full-Stack Vertical Wins Across Every Pillar

### Alien-ML (GPU, CPU, and Mobile; [`ML-GUIDE.md`](ML-GUIDE.md))

- **Zero Python/GIL/PyTorch runtime overhead:**
  - Static memory planning and op fusion finish in **0.032-0.155 ms** (**632x-14,264x** faster than `torch.compile` in [`bench/ml/results.json`](../bench/ml/results.json)):
    - Median plan: **0.032 ms** vs `50.7 ms` (**1,562x**); cold-first plan: **0.087 ms** vs `55.1 ms` (**632x**); fused block: **0.155 ms** vs `2,207 ms` (**14,264x**).
    - vs `jax.jit`: **2,438x-2,500x** faster (`0.0292-0.0295 ms` vs `71.9-73.0 ms` in [`bench/ml/results_cpu_oss_frameworks.json`](../bench/ml/results_cpu_oss_frameworks.json)).
  - Cold-to-500-step A100 BF16 training runs **3.17x** faster than PyTorch.
- **Direct PTX 7.x / `sm_80` / `sm_90a` / `sm_103` & `deftile` 0-spill kernels:**
  - **161** PTX modules (**1,380** kernel entries) audited at **0 B** stack and **0 B** spills across `ptxas 12.8`, `13.0`, and `nvJitLink`.
  - `deftile` auto-pads shared memory to eliminate 32-way bank conflicts ([`gpu_bank_check.aln`](../lib/ml/gpu_bank_check.aln)).
  - Hopper `sm_90a` WGMMA+TMA persistent FA3 reaches **665.4 TF** BF16 and **750.5 TF** FP8.
  - Blackwell `sm_103` native 2-CTA `cta_group::2` FA4 fwd (**1,547 TF** `S=8192` `1.017x` parity; **1,642 TF** `S=32768` `1.014x` parity) + zero-stall SS-dK 3-WG FA4 bwd (beats cuDNN `9.12` on `S=4096/8192/16384` causal chunks `1.016x-1.053x`; chunk-weighted ZigZag bwd estimates trail `+2.2%`/`+2.9%`, Active WIP).
  - Pairs with NVSwitch-5 `multimem` (`15.1-18.8 us`, **1.87x-2.33x** vs `35.2-36.6 us` NCCL in this snapshot; **1.29x-1.44x** vs fast `21.7-24.3 us` NCCL), cuBLASLt FP4 (**7,835 TF** NVFP4, **3,139 tok/s** TP4 70B decode **2.01x**), and post-alloc CP4 retention + overlapped AR sweeping **4/4** default DP4/CP4 training (**1.022x-1.83x**).
- **Zero-IPC FFI, static CUDA Graphs & full-duplex SHM DMA AllReduce:**
  - In-process `libalien_ml_rt.so` removes socket IPC; [`rt_dist_shm_dma.h`](../ext/ml/rt_dist_shm_dma.h) overlaps FSDP AllGather and ReduceScatter across 6 non-blocking PCIe streams with zero SM contention.
  - DDIO/P2P one-shot AllReduce (`<= 512 KB`) beats NCCL by **3.71x-8.59x**.
  - Zero-repack `tcmoe` W4A16/NVFP4/MXFP4 kernels avoid small-batch tile padding.
- **Verified GPU & CPU results ([`benchmarks.md`](benchmarks.md#5-alien-ml-benchmarks-vs-pytorch--quantized-inference)):**
  - A100-80GB Llama-3 inference vs PyTorch `gpt-fast`: **1.05x-4.32x** faster across all 60 cells (60 wins, 0 ties, 0 PyTorch wins).
  - A100-80GB single-GPU LLM pre-training vs PyTorch (`torch.compile` + CUDA Graph + fused AdamW; `EFFICIENT_ATTENTION` on FP32, FA2 on BF16): **1.053x** FP32 (`85.1%` MFU, `1.33x` closer to FP64 gold) and **1.089x-1.262x** BF16 across all 8 cells (`24/24` strict 5-step parity reps PASS, 0 PyTorch wins).
  - Cross-framework A100 GPU (vs JAX, ONNX Runtime, `llama.cpp`, and vLLM):
    - **Per-cell speedup range:** **1.034x-5.586x** faster
    - **Cross-framework geomean range:** **1.17x-2.06x** faster
    - **Cells won:** **111/111**
    - **Ties:** `0`
    - **Framework wins:** `0`
    - **JAX:**
      - Geomean speedup: **1.171x** faster
      - Cells won: **30/30**
    - **ONNX Runtime:**
      - Geomean speedup: **1.202x** faster
      - Cells won: **21/21**
    - **`llama.cpp`:**
      - Geomean speedup: **2.064x** faster
      - Peak per-cell speedup: **5.586x** faster
      - Cells won: **45/45**
    - **vLLM:**
      - Geomean speedup: **1.548x** faster
      - Cells won: **15/15**
    - **Capture setup:** Pairs fresh Alien-ML runs with carried-forward same-host A100 framework baselines in [`bench/ml/results_a100_oss_frameworks.json`](../bench/ml/results_a100_oss_frameworks.json) (`baseline_provenance`).
    - **Narrowest JAX margins (same-window re-runs need a JAX-equipped A100 host):**
      - Narrowest 4 JAX margins: **1.034x-1.045x**
      - Minimum margin (`1B FP32 S=128` and `8B BF16 B=8`): **1.034x** faster
  - A100 43-cell RecSys suite (`39W/4T/0L`, `43/43` faster in raw latency, `43/43` live parity PASS, up to **13.37x** faster, `0` PyTorch wins; dual-scope `A100-80GB` + retained `A100-40GB` interleaved; see [`benchmarks.md`](benchmarks.md#54-nvidia-a100-recsys--16-bit-sequence-op-benchmarks) and [`RECSYS.md`](RECSYS.md)).
  - 4xA100 live 70B & 235B MoE serving vs vLLM 0.34.0 & SGLang 1.0.0 (**#1** on 37/38 metrics per model): **3.95x-6.03x** faster cold start, **1.14x-1.52x** higher throughput, **11.0x-25.5x** lower worst-request ITL stall, and **30-46% less VRAM**.
  - 8xA100 scale-out: **1.54x** TP8 70B, **1.42x** FSDP8, **2.40x** Ring FA2, and **1.67x** EP8 MoE; 4xA100 70B GRPO RL reaches **1.59x** BF16 and **1.73x** QLoRA.
  - 192-vCPU Genoa CPU (PyTorch): up to **1.95x** faster continuous-batch Llama-3.
  - 192-vCPU Genoa CPU (`llama.cpp` `Q8_0` decode): **1.15x-1.49x** faster (`1T-16T`).
  - 192-vCPU Genoa CPU (`llama.cpp` `Q8_0` prefill): **3.05x-3.97x** faster.
  - 192-vCPU Genoa CPU (`llama.cpp` `Q8_0` memory): `~same` RSS (`1,321.0` vs `1,345.5 MiB` at `16T`).
  - 192-vCPU Genoa CPU (`llama.cpp` `Q4_0` decode): **1.06x-1.76x** faster (`1T-16T`).
  - 192-vCPU Genoa CPU (`llama.cpp` `Q4_0` prefill): **1.86x-2.05x** faster.
  - 192-vCPU Genoa CPU (`llama.cpp` `Q4_0` memory): `~half` RSS (`732.5` vs `1,420.5 MiB` at `16T`).

### AlienDW (Columnar Lakehouse; [`ALIEN-DW-GUIDE.md`](ALIEN-DW-GUIDE.md))

- **L1-sized columnar chunks & direct `io_uring` Parquet pushdown ([`format.aln`](../lib/dw/format.aln), [`parquet_scan.aln`](../lib/dw/parquet_scan.aln)):**
  - Immutable CRC32C `ALNDW1` stripes split into 2,048-row packed vectors with zone maps and 256-bit Split-Block Bloom Filters.
  - Pure zero-C `io_uring` Parquet scanning parses `63,550 B` of logical footer metadata (`65,540 B` physical `pread`: `4 B` header + `64 KiB` tail read) on the 60-RG 6M fixture (**0.28 ms**) and streams projected multi-page V1 PLAIN columns with zero extra `bytes-to-vec` copies on unfiltered Q1 (`sp <= 8`) / Q6 payload columns and `<= 384 KiB/worker` bounded accumulator storage (**5/5 `#1`** on 6M-row Parquet vs DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0.0, and `chdb` 4.5.1).
- **Staged compilation, 150 public (159 total) Lean-proved rewrites & GPU VRAM -> ML bridge:**
  - **53/53 `#1`** across Core 1M (`13/13`), TPC-H SF1 (`22/22`), ClickBench 1M (`13/13`), and Parquet 6M (`5/5`): 22-query Dynamic AlienQL TPC-H SF1 (`T=8`) completes in **331.1 ms** (**2.46x** DuckDB 2.0.1 `815.7 ms`, **3.63x** DataFusion 55.0.0 `1,201.8 ms`), and ClickBench 1M totals **4.66 ms** (**11.6x** DuckDB 2.0.1).
  - Streaming disk spill (8M rows / 3M groups): **850.0 ms** at **107.7 MB** RSS where DuckDB 1.4.5 OOMs at `48-128 MB`.
  - 26 PTX GPU SQL kernels (8xA100): **1.86 ms** for 1B-row Q6 (**537B rows/s**).
  - Out-of-VRAM 10B-row GPU scan (8xA100): **1.98 s** with zero OOM.
  - Zero-copy DLPack VRAM -> Alien-ML bridge: **11.7x** faster than PCIe host bounce.
  - `AlienDW-Lite` Wasm: **16.2 KiB** gzipped (`42.1 KiB` raw, **>800x** smaller than ~35 MiB DuckDB-Wasm).

### AlienDB and AlienDB Mobile ([`ALIEN-DB-GUIDE.md`](ALIEN-DB-GUIDE.md), [`ALIEN-DB-MOBILE-GUIDE.md`](ALIEN-DB-MOBILE-GUIDE.md))

- **AlienDB:**
  - Pure immutable MVCC/SI with cache-line B+Trees, snapshot-keyed SIMD `ColSegment`, **7.4 ns** O(1) CoW branching, 4 KiB inline-leaf verified `mmap` pager ([`pager_inline.aln`](../lib/db/pager_inline.aln), [`pager_mmap.aln`](../lib/db/pager_mmap.aln)), binary `ALNR` v1 group commit, and **434** public proofs.
  - `500k` PK lookup: **55.01 ms** (**2.9x** LMDB, **4.5x** SQLite 3.54.1, **5.7x** LevelDB, **9.1x** RocksDB).
  - `1M` columnar agg: **1.38 ms** (**5.8x** DuckDB, **6.9x** LMDB, **29.7x** SQLite).
  - `ALNR` v1 TCP `fsync` (16 clients): **14,323 TPS** (**1.59x-1.71x** PostgreSQL 17).
  - `embed_lite_wasm`: **32.6 KiB** gz (**10.09x** smaller than `sql.js`, **52.7x-149.0x** faster 50k PK batch on Node).
- **AlienDB Mobile:**
  - Zero-copy `ADRS v2` `RowSegView`/`SearchSegView` over POSIX `mmap` + `ext-bytes`: constant **O(1) 940 KiB** dirty anon RAM across 10k-100k rows (**23.5x** lower than heap-backed).
  - 100k warm reopen: **4.16 ms** full-CRC32C (**6.28x** faster than heap-backed, powered by 256-bit VPCLMULQDQ at 22 GB/s) and **0.58 ms** with `ADMS v2` 64 KiB block-CRC lazy reopen (**5.41 MiB** VmHWM, **676 KiB** anon RAM; **4.22 ms** evicted open, **7.29 ms** evicted `open+q1+q100` = **2.99x** faster than SQLite3 `mmap=0`, and **13.04x** faster evicted `q100` `1.51` vs `19.63 ms`).
  - Unboxed CSR `CompactSeg` prefix + MaxScore BM25: **35x-18,799x** faster than SQLite3 FTS5 on 100k keystrokes.
  - Direct C-API durable POSIX OLTP vs SQLite3 WAL: PK read **0.66** vs `3.42 us` (**5.18x**), 50-row range **10.11** vs `22.54 us` (**2.23x**), and 1k-row batch commit **6.92** vs `15.13 ms` (**2.19x**).
  - Persistent `ADMH-v1` HNSW: **17.4x-18.7x** faster reopen than rebuild; zero-copy `mmap` `VectorSegView` reopens in **2.14 ms** (**22.2x** faster than `admv_heap` `47.53 ms`) at **2,100 KiB** anon RAM (**39.5x** lower), and certified SIMD mode (`ext-bytes-f32-dot-batch` 4-row AVX2+FMA / NEON + exact top-k `f64` rescore) runs 10k x 384D ANN in **0.161 ms** p50 / **0.230 ms** p99 (**6.91x** faster than uncertified serial `f64`, `99.2%` Recall@10, `2,108 KiB` anon RAM).
  - Wasm32 `-O1` profiles: **189.3-395.4 KiB** gz9.

### AlienWeb and AlienMVC ([`ALIEN-WEB-GUIDE.md`](ALIEN-WEB-GUIDE.md), [`ALIEN-MVC-GUIDE.md`](ALIEN-MVC-GUIDE.md))

- **Zero-alloc HTTP/TLS/RPC/SSR:**
  - 4 `SO_REUSEPORT` ACR acceptors, direct runtime TCP hooks, unpacked exact-URL and dynamic keep-alive loops, O(1) first-byte compiled GET routing, SWAR target/header/URL validation, zero-copy `sendfile`, and compiled flat `DxPlan` HTML streaming into one `!strbuf`.
  - Dynamic JSON API & HTTP + 10k KV: **444.5k / 457.2k req/s** in short bursts (**1.05x / 1.01x** C `-O3`) and **486.0k / 489.5k req/s** sustained (**1.07x / 1.07x** C `-O3`).
  - Escaped SSR: **89.1k pages/s** default nursery (**1.25x** C `-O3`) and **104.3k pages/s** at `64 KiB` nursery (**1.47x** C `-O3`, **17.9x** Go).
  - Binary `ALNR` RPC: **454.9k RPC/s** (**1.03x** C `-O3`).
  - Pure-Alien TLS 1.3 + HTTP/2: **38.5k req/s** (**1.50x** Go); HTTP/3 + QUIC: **29.2k req/s**; Live CDC fan-out: **1.36M deliv/s** at 1k subscribers (**1.65x** Go).
- **Compile-time MVC + in-process AlienDB:**
  - `defroutes`, `defview`, `defcontroller`, and `defschema` eliminate runtime reflection, hook tables, and ORM serialization; one Writer Actor broadcasts data-only `RepoWriteOp` deltas to local Reader Actors using `AmortizedLease`.
  - TechEmpower `/json`: **454.0k req/s** (**1.55x** Bun, **2.49x** Go); `/db`: **342.4k req/s**; `/fortunes`: **346.4k req/s** (**2.51x** Bun, **6.26x** Go); `/queries?queries=20`: **299.7k req/s**; `/updates?queries=20`: **279.6k req/s** (**1.92x** Bun, **2.23x** Go).
  - Multi-user board (`M1-M4`): **Raw AlienWeb** leads every workload at **45.8k-257.1k req/s** (`1.26x-13.18x` Go, Bun, Node, and Python) via [`web.view`](../lib/web/view.aln), `web.data/DataPool`, `db.rowpack/defrowpack`, and [`web.mw`](../lib/web/mw.aln), while **AlienMVC** hits **42.2k-203.3k req/s** (`92-97%` of Raw AlienWeb on `M1-M3`) in **211 LOC**.

### AlienOS ([`ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md), [`ALIEN-OS-DESKTOP-GUIDE.md`](ALIEN-OS-DESKTOP-GUIDE.md))

- **Layer-0 freestanding Typed Alien-S Ring-0 KVM:**
  - Beats bare-metal GCC `-O3` on all 5 Ring-0 syscalls (**55.7 cyc** null, **62.7 ns** IPC).
  - Hardware-isolated CR3+PCID IPC: **228.5 ns** (**10.1x** Linux `pipe2`).
  - Hardware MMU fault + clean domain respawn: **763.8 ns** (**106.5x** Linux).
  - Warm KVM dirty-page reset: **8.98 us**; 1,000-domain KVM boot: **23.7 ms** (**6.18x** Linux).
- **Zero-syscall decision kernels & Typed Alien-S subsystem leaves:**
  - HW-HAL leaves (**4/4 `#1`** vs fair C11 `-O3`, **13/13** Section 10 targets met): TimePage seqlock (**1.41 ns**, **1.21x** vs inlined C11 `1.70 ns`), NVMe 4K QD1 (**38.58 ns**, **1.22x**), ACPI walk (**0.30 us**, **1.30x**), and 64 KiB FDT scan (**11.81 us**, **1.08x**), plus bare-metal freestanding `T0` ELF64 (`x86-64-none` **8,015 B** / `aarch64-none` **9,772 B** `.text`, `504`/`512 B` data, `136`/`256 B` stack).
  - AlienFS: **5/5** Typed Alien-S S2 leaves `<= 1.00x` vs GCC `-O3` (`cow_snapshot_pin` **4.19 vs 4.31 ns**, `os_acc_fs_allowed` **9.50 vs 9.51 ns**, `aoslog_frame_verify` **78.61 vs 87.72 ns**, `hot_log_append` **7.80 vs 7.87 ns**, `hot_log_read_4k` **670.54 vs 677.04 ns**; **40** Lean 4.36.0 proofs in [`AlienFsS2Proofs.lean`](../bench/verify/alien_s/AlienFsS2Proofs.lean)), **3/3 hosted Wasm32 gz9 footprint targets met** (`T0 +11.7 KiB <= 12 KiB`, `T1 +118.5 KiB <= 128 KiB`, `T1-Enc +148.6 KiB <= 384 KiB`; `T3-Wasm 221.1 KiB`), and **4/6** `speedup_vs_sqlite3` wins on hot 4 KiB reads (**45.1 ns**, **10.75x** SQLite3 `:memory:`), opaque O(1) `ReadView` pins (**122.2 ns**, **10.14x** SQLite3 WAL), authorized tag queries (**1.13 us**, **1.29x** SQLite3), and inline 1 KiB puts (**4.21 us**, **1.15x** SQLite3 WAL with 3x SHA-256 + Merkle + CRC-32C + dual AOSB), while SQLite3 leads unhashed `:memory:` insert (`1.76` vs `4.21 us`, `0.42x`) and volatile WAL read-mark vs durable AOSB snapshot (`1.24` vs `2.50 us`, `0.50x`); durable O(1) CoW snapshots (**2.50 us**, **14.11x** vs `different_semantics_comparisons` SQLite3 100-row copy `35.19 us`, and `100x` SHA-256 replay **0.86 ms**).
  - AlienKey (**9/9 = 100% #1**): **3.02x** faster GCM-SIV (`1.56 us`), **2.84x** faster Argon2id (`12.28 ms`), **1.86x** faster all-18-root decision kernel (`1.02 ns/root`), **1.72x** faster v2 sync (`110.57 us`), **1.67x** faster Blind SSH Agent (`108.65 us`), **1.30x** faster hybrid `ML-DSA-65 + Ed25519` (`1.19 ms`), **1.16x** faster hybrid `ML-KEM-768 + X25519` PQ wrap (`209.68 us`), **1.09x** faster two-phase blind cut (`0.212 us`), and **1.09x** faster Passkeys (`47.45 us`) vs C11 `-O3` + OpenSSL `3.5.9`; **122.0 KiB** gz9 zero-import `vaultd.wasm` (**6.2 KiB** `alien_key.wasm`).
  - Verified Boot & Packages (**5/5 matched-contract #1** vs C11 `-O3` + OpenSSL `3.5.9`): **4.71x** faster `HKDF-SHA256` subkey (`0.51` vs `2.39 us`), **1.97x** faster hybrid `SIG-HYBRID-1` verify (`174.43` vs `343.28 us`), **1.46x** faster arena-scoped `AOSA1` decode (`0.27` vs `0.39 us`), **1.03x** faster 64-service Kahn plan (`1.37` vs `1.41 us`), and **0.74 ms** 1 MiB `BlobRef` verify (`740.99` vs `743.41 us`); **107.8 KiB** gz9 zero-import `T3-Wasm` boot kernel (**5.12 ms/MiB** streamed blob verify, 12/12 targets green).
  - AlienOS Wireless (**22/22 = 100% #1** vs matched C11 `-O3` and Rust `-O3` across v3+v4 decision kernels and zero-alloc affine codecs): decision kernels **0.68-1.65 ns** (vs C11 `1.77-4.16 ns`, Rust `1.70-2.09 ns`), WPA3 EAPOL-M3 **11.22** vs `17.02 / 12.92 ns`, BLE GATT **33.45** vs `61.09 / 88.63 ns`, 6LoWPAN **133.20** vs `186.58 / 162.06 ns` (1-slot) and **135.90** vs `185.98 / 200.80 ns` (4-slot), WWAN NTB16/32 **85.13 / 86.53** vs `107.26 / 103.76 ns`, v4 4-slot BLE **209.62** vs `294.85 / 238.48 ns`, and `AOSWL1 v2` **38.13** vs `38.55 / 53.99 ns`, plus a **47.6 KiB** gz9 zero-import Wasm32 lab and **203 public / 294 total** Lean 4.36.0 proofs.
  - AlienNet v3 ([`bench/os_net/results.json`](../bench/os_net/results.json), fail-closed 3-round median pinned runs): **8.45M / 5.88M seg/s** (**6,845.7 MiB/s**) userspace IPv4/TCP ring on pre-accepted `WireRing` slot with live authority refresh, **13.26M msg/s** (**15,428.9 MiB/s**, **#1** vs C11 `13.21M` & Rust `12.58M`) 1,220 B in-broker loopback (**11.82M msg/s** 64 B = **1.07x** Rust, `0.85x` vs C11 `13.89M`, `Active WIP (optimization in progress)`), **267.7k ops/s** HTTP/1.1 12-header codec (**3.39x** faster than Go `net/http`), **2.93M ops/s** HTTP/1.1 zero-alloc response span parse (**1.46x** faster than C11 `llhttp`, **#1**), **205.6k ops/s** (**3,212.9 MiB/s**) matched HTTP/2 HPACK Huffman + 16K (`1.00x` tie vs inline C11 `nghttp2`), **7,648.5 MiB/s** 16 KiB TLS 1.3 record seal (**1.61x** faster than OpenSSL 3.5.9 BIO, **#1**), **3,756.0 MiB/s** bidirectional 16 KiB TLS 1.3 seal+open (**1.56x** faster than OpenSSL 3.5.9 BIO, **#1**), **1.452M ops/s** (**1,661.6 MiB/s**) live QUIC v1 1-RTT 1,200 B (**1.18x** faster than OpenSSL 3.5.9 EVP with exact-token full-packet SHA-256 parity PASS, **#1**), plus **139.2-148.1 KiB** gz `T3-Wasm` + JS bridge bundles (`T2-quic-h3` `5.27 MiB`); standalone HTTP/3 + static non-Huffman QPACK `265.0k ops/s` (`4,140.4 MiB/s`, unranked vs `ls-qpack` Huffman+history `305.2k`).
  - Desktop (beats C11 `-O3` on all 3 matched-contract native compositor and strip checks): 100% full-frame composition **160.06 us** native p50 (`200.20 us` p99; beats C11 `-O3` `164.55 / 631.48 us`, near V8 JS `159.03 / 200.43 us`); 10% damage blit **10.65 us** native p50 (**1.07x** faster than C11 `-O3` `11.37 us`, **1.98x** faster than V8 JS `21.13 us`) / **11.81 us** Wasm32 p50 (**1.79x** faster p50, **11.85x** tighter p99 vs V8 JS `21.13 / 145.32 us`).
  - Desktop commit, strip verify & footprint: inlined `Root6` **1 ns** native / **1.87 ns** Wasm32 (C11 [`desktop_c_ref.c`](../bench/alien_os/desktop_c_ref.c) disables inlining/IPA via `noipa` -> `9 ns`, different call contract), zero-alloc `Compact48` **11.21 us**, safe dynamic 1-row L1 TCB strip self-check **4.06 us** (beats matched C11 `-O3` 1-row ref `4.11 us`, **3.25x** faster than C11 full 204.8 KiB scratch `13.21 us`, **22.86x** faster than V8 JS `92.80 us`; `0` bounds checks, `0` runtime calls, `5` fused `test + cmove`, 32B-aligned zero-peel AVX2 `vpxor+vptest`), and **361.7 KiB** gz9 (`370,392 B`, `232.8 KiB` gz9 core fixture build) zero-import Wasm32 kernel verified live on headless Chromium and iPhone 17 Pro iOS 26.2 Mobile Safari.

### AlienBrowser ([`ALIEN-BROWSER-GUIDE.md`](ALIEN-BROWSER-GUIDE.md))

- **3-tier lazy zero-import Wasm32 & zero-overdraw rendering:**
  - Cold boot fetches only `alien_browser_web.wasm` (**308.7 KiB** gz9 / `851.9 KiB` raw, `0` imports, `0` polymorphic runtime fns, `0` JS/media/PDF bloat; dedicated 64 MiB zero-HTML5 `imgdec` sandbox **268.9 KiB** gz9).
  - Fused `.amlb` decode+audit (**35 us**) with macro-generated slicing-by-16 CRC-32; deterministic Q4 (`1/16 px`) layout with **1 us** incremental `AMLP1` patches.
  - `BandTemplate` zero-overdraw compositor + lazy `GlyphAtlas`; strip-scroll back-buffer blitting in 1 MiB scoped-arena strips + `quiesce-nursery` (**0.00 MB** soak drift); flat-register `JBC` JS loop fusion (**70 ns**).
- **Verified results ([`bench/browser/results.json`](../bench/browser/results.json)):**
  - Full-fidelity 720p paint: **98 us** (**2.27x** C11 `-O3`, **2.85x** Rust `-O3`, **16.6x** Node V8).
  - Dirty-tile repaint: **9 us** (**3.33x** C11).
  - Apple M4 Pro 72-pair ABBA shootout vs `WKWebView` (all 6/6 pages): **72/72** cold wins (**21.1x-23.2x** faster) and **72/72** warm wins (**1.80x-2.24x** faster, `4.55-5.14 ms` vs `8.60-10.53 ms`); physical Samsung Galaxy S23 (Snapdragon 8 Gen 2, Android 17 `arm64-v8a` 16 KiB-aligned Bionic PIE) renders all 6/6 720p pages in **0.369-0.930 ms** median, backed by **850 public / 871 total** Lean 4.36.0 proofs, **1,686** security assertions, **86** WPT/html5lib/Acid2/layout-snapshot checks (**25/25** unified gates), and `25.0M` fuzz trials.

### AlienTouch and AlienGames ([`TOUCH.md`](TOUCH.md), [`ALIEN-GAMES-GUIDE.md`](ALIEN-GAMES-GUIDE.md))

- **AlienTouch:**
  - Direct ARM64 codegen emits the app object without invoking Clang. The [clean compilation benchmark](../bench/touch/README.md) reports object emission separately from builds that link the UI engine or package an APK.
  - Zero-VM direct ARM64 & Wasm32 AOT with register-ABI leaf stubs: **89.8 KB** Android core, **83.7 KiB** iOS AlienPic Mach-O, and **37.5 KB** iOS AlienBrowser-on-AlienTouch Mach-O (**-19.4%** smaller than Apple Clang `-O2`).
  - Apple M4 Pro pinch turn: **9.67 us** p50 (**1.13x** faster than Clang `-O2` `10.88 us`).
  - Cold start & memory vs native SDKs: **119.5 ms** iOS (**1.49x** SwiftUI, **-60.6%** RAM) and **203 ms** Android (**3.64x** Android SDK, **-37.9%** RAM).
  - Engine W1-W5 (best Alien arm `#1` on 5/5 vs fastest V8 JIT arm, 30-run per-frame `p50`): `alien-aot-release` leads `w1`..`w4` (**111.05 / 132.64 / 9.17 / 3.26 us**) while pure-Alien `alien-native` (flat `!i64-vec` hash-table dryrun/matching, deferred leaf `VSTACK` placement, O(N) nid bucket sort, counted `AMBP` encoding) hits **130.30 us** `w1`, **149.58 us** `w2`, and **20.73 us** `w5` (`#1` overall, beating C11 AOT `21.93 us`); 120 Hz `AM_VIEW_SCROLL_VIEW` intra-frame fast scroll drops `43.99 -> 0.24 us` p50 C11 (**183.3x**) and `16.44 -> 0.99 us` avg pure Alien (**16.6x**, `0 B` slab growth).
  - Live frames & PWA footprint: **24 us** iOS / **277 us** Android gesture p50 (**0.00%** 120 Hz jank, `2.72 ms` max scroll), **64.80 KiB** (`66,357 B` gz9) cold PWA shell (**30.23 KiB** AOT-only core, including 120 Hz `AM_VIEW_SCROLL_VIEW` fast scroll; `17.48 KiB` consolidated `core-js`; `16.80 / 18.90 KiB` pure-Wasm32 core modules), and **475 public / 504 total** core/host + **35** compiler-extracted (**510** combined) Lean 4 proofs.
  - Function-level `AMBC v1`/`AMDP v1` hot reload: **0.46 ms** incremental compile at 25k LOC; **1.28 ms** Android (**4,613x** native SDK) and **8.42 ms** iOS (**287x** SwiftUI) state-preserving live edits.
- **AlienGames (4/4 = 100% #1):**
  - Two-pass branch-free + Wasm32 SIMD128 `f64x2.gt` + `i64x2.bitmask` AIR-L distance vectorization over `!f64-vec` SoA simulation, 2-param PTW + read-only PWF zero-alloc frameless twins, and polymorphic `lpres`/return-range/Cousot-threshold IPA.
  - `G1` (6,512 entities x 300 ticks): **8.75 ms** on Bun JSC (**1.29x** JS) and **8.93 ms** on Node V8 (**1.29x** JS, **1.55x** Node Go; `c11`/`rust` Wasm not run by this harness).
  - `G2A` (200 circles): **10.36 ms** on Bun JSC (**1.09x** JS, ranges overlap) and **10.61 ms** on Node V8 (**1.34x** JS, **1.71x** Node Go).
  - Footprint & live coding: **21.9 KiB** gz9 kernel (**26.58x** smaller than Go), 9 live 2D/3D games in **33.7-41.5 KiB** gz9, **29.0 KiB** gz9 zero-import `livec` Wasm compiler (**1.57 ms** p50 / `2.92 ms` max headless Node compile-to-frame hot reload), and **140 public / 148 total** Lean 4 proofs.

### AlienAudio (`audio_rt`) and Mobile Media ([`AUDIO-DSP.md`](AUDIO-DSP.md), [`MEDIA-GUIDE.md`](MEDIA-GUIDE.md))

- **AlienAudio:**
  - Bounded ADSP IR over one 128-byte cache-line-aligned prefaulted slab (0 allocs, 0 GC, 0 locks, 0 syscalls; **248 public / 248 total** Lean 4 proofs) lowered across 5 zero-ULP-parity backends (direct x86-64 AVX2/FMA, direct AArch64 NEON, direct Wasm32 SIMD128, freestanding `nm -u == 0` C11, exact reference oracle).
  - Direct x86-64 AVX2/FMA 256-bit YMM (`zero Clang`) sweeps all 4 core native median workloads vs strict bare C++ `-O3` in the recorded 7-round run, beating even bare C++ `-ffast-math` on `W1_biquad8` (**1.13 us**, **1.97x** C++ scalar / **1.77x** `-ffast-math`), `W2_svf16` (**1.30 us**, **1.26x** C++ scalar / **1.10x** `-ffast-math`), and `W3_synth64` (**19.19 us**, **1.74x** C++ SIMD / **1.51x** `-ffast-math`), plus `W6_comp_lim` (**4.53 us**, **1.16x** C++ scalar; `W6` vs `-ffast-math` `4.06 us` is WIP); direct Wasm32 SIMD128 sweeps all 4 Node V8 median workloads in the recorded 7-round run (`W1` **2.56 us** / **1.88x**, `W2` **1.95 us** / **1.17x** SIMD128, `W3` **47.42 us** / **1.02x** SIMD128, and `W6_comp_lim` **4.78** vs **6.45 us** / **1.35x**).
  - Apple M4 Pro vs JUCE 8.0.6: direct AArch64 NEON sweeps all 5 workloads (**1.05x-2.67x** JUCE), hitting **16.63 us** on `W3_synth64` (**1.07x** faster than bare `<arm_neon.h>` C++ SIMD `17.81 us`, **1.05x** JUCE `17.38 us`, **1.37x** Clang C11 `22.75 us`), with physical Android 17 (`SM-S931U1`, Snapdragon 8 Elite, **14/20** direct NEON wins vs NDK Clang) and Android 16 (`SM-S911U1`, Snapdragon 8 Gen 2) **20/20** 0-ULP pass.
  - Voice vs WebRTC 1.3: **8.58x** C11 (`9.19` vs `78.85 us/10ms`) / **6.66x** direct x86-64 (`12.09` vs `80.54 us/10ms`, `54.36` vs `29.51 dB` speech ERLE) faster AEC, **2.58x-2.61x** RNN-VAD (`F1=1.000`), and **1.91x-2.28x** full APM.
  - Neural speech denoiser & pure-Alien RFC 6716 Opus: `w8b_neural_ns` beats native C `xiph/rnnoise v0.1.1` across Linux x86-64, Wasm32, Apple M4 Pro, and Android C11 (**1.05x-3.75x**: vs `158.81 us` Linux C, **3.75x** C11 `42.30 us`, **2.96x** direct x86-64 AVX2 `53.64 us`, **2.43x** Node V8 Wasm32 SIMD128 `65.31 us`, **2.09x** Bun JSC `76.05 us`; Apple M4 Pro **1.70x** direct NEON / **2.76x** C11 vs `80.00 us` C; Android C11 **1.05x** `44.24` vs `46.39 us` C); pure-Alien Opus passes **12/12 RFC 8251** vectors, **4/4 `100.0%`** `opus_compare` DEC, and sweeps **all 6/6 audited DSP kernels #1** vs `libopus 1.5.2` AVX2 (**2.18x-5.00x** direct x86-64 AVX2: `celt_imdct_960` `1.30` vs `3.02 us` **2.32x**, `celt_mdct_960` `1.50` vs `3.27 us` **2.18x**, `pitch_xcorr` `0.52` vs `2.11 us` **4.06x**, `silk_resamp_{8,12,16}k` `0.52-0.56` vs `2.26-2.80 us` **4.35x-5.00x**; plus **6/6** direct NEON wins over Clang `-O3` on M4 Pro **1.27x-1.89x** and Android 17 Galaxy S25 **1.45x-2.31x**).
- **Mobile Media:**
  - Pure-Alien 61-bit SWAR PNG unfiltering + hand-assembled SIMD byte-lane media leaves across x86-64 AVX2 ([`xa_be_x64_media_leaf.aln`](../src/xa_be_x64_media_leaf.aln)), AArch64 NEON ([`xa_be_a64_media_leaf.aln`](../src/xa_be_a64_media_leaf.aln)), and Wasm32 `v128` ([`xa_be_wasm_media_leaf.aln`](../src/xa_be_wasm_media_leaf.aln)).
  - Exploratory 23-row codec suite vs C libraries (`publishable: false`; **23 of 23 primary arms `#1`** over every matched C/assembly rival, including an 8/8 PNG decode sweep over `Wuffs` and `libpng` despite safe zero-init):
    - **PNG encode (`libpng 1.6.59`):** **1.31x-2.34x** faster across all 4 images (`26.31` vs `34.54 ms` up to `115.74` vs `271.28 ms`) at `0.98x-0.99x` file size
    - **PNG decode (`Wuffs` & `libpng`):** **1.09x-1.78x** faster than `Wuffs` across all 8 images (`ui840_pal8` `0.823` vs `0.901 ms` `Wuffs` / `2.190 ms` `libpng`, `ui840_rgba8` `3.24` vs `4.24 ms`, `photo12mp_rgb8` `135.75` vs `207.30 ms`) and **1.66x-2.66x** faster than `libpng` on all 8
    - **WebP `VP8L` lossless (`libwebp 1.6.0`):** **1.13x-1.30x** faster decode (`photo1080_ll` `32.72` vs `40.60 ms`), **1.27x-1.57x** faster `-m 0` encode (`0.86x-0.99x` file size), and **1.60x-2.16x** faster `-m 6` encode
    - **WebP `VP8` lossy decode:** **1.02x** faster than `libwebp 1.6.0` (`photo1080_q75` **17.48** vs `17.74 ms`, `0`-diff YUV + RGBA parity vs SIMD-disabled `libwebp`)
    - **JPEG decode & encode (`libjpeg-turbo 3.1.0` AVX2):** `1.00x-1.37x` decode (`photo1080_q75` `6.663` vs `6.667 ms`, a `+0.06%` overlapping near-tie; `photo12mp_prog_q85` `159.55` vs `218.83 ms`, noisy ~22% CV run) and **1.17x-1.33x** faster optimized encode (`13.54` vs `15.87 ms`, `6.87` vs `9.11 ms`)
  - Zero-import decode-only Wasm32 SDK: **189.9 KiB** gz9 (`194,505 B`, shrunk from `486.0 KiB`), backed by **128 public / 234 total** Lean 4 proofs.

---

## 5. Development Methodologies: How Alien Gets Fast and Stays Fast

Architecture sets the performance ceiling; **development methodology determines whether you actually reach it**. Alien's speed is built and protected by five engineering methodologies woven directly into the repository.

### 1. Frontier AI Low-Level Compiler Optimization and Bottleneck Hunting

A decisive force behind Alien's speed is pairing its compact, self-hosted S-expression compiler architecture with frontier AI models that excel at low-level compiler optimization and systems bottleneck hunting:

- **End-to-end diagnosis across IR, machine code, and hardware counters:** Optimization agents read raw AIR-H/AIR-L/MIR dumps, emitted x86-64/AArch64/Wasm32 disassembly, `ptxas`/SASS register and spill reports, and `perf` / [`alien-flamegraph.aln`](../tools/scripts/alien-flamegraph.aln) profiles directly to pinpoint exact instruction-count, allocation, cache-miss, branch, and register-spill bottlenecks.
- **General-purpose compiler and runtime fixes over narrow benchmark hacks:** When profiling exposes a slowdown, agents fix the underlying compiler pass or runtime mechanism so entire classes of workloads accelerate together:
  - AIR-L GVN over `vtag`/`h.refine` facts and `fit61` `cmp`-only `shl3` strength reduction.
  - Zero-duplication GC demand-init and `-O2` dynamic GC-slot counting (`xa-gcd-run`).
  - Wasm32 structured-CFG lowering, `--wasm-compact` diet, and 8B/cell static-quote DAGs.
  - Dual-width 256-bit AVX2 -> 2x128-bit NEON and Wasm32 SIMD128 legalization.
  - Pure zero-GC stdlib codec modernization eliminating hot `rt_tail_guard` frames and boxing.
- **Compounding velocity:** Hundreds of verified compiler, runtime, PTX kernel, and stdlib optimization merges land continuously while keeping `-O1` compile speed flat, shrinking native and Wasm32 binary footprints, and preserving exact `-O1 == -O2 == GC64K` parity.

### 2. Persistent Parallel Performance and Hardening Swarms

Performance in Alien is not a one-time pre-release polish phase; it is an **ongoing, always-on swarm workflow**:

- **Continuous per-workstream optimization loops:** Dedicated long-running workstreams continuously optimize the core compiler/runtime/stdlib, ML/RecSys GPU PTX kernels, and every vertical pillar (AlienOS, AlienBrowser, AlienTouch, AlienGames, AlienDB/Mobile, AlienAudio, Cryptography, Mobile Media) alongside a continuous adversarial bug-hunting swarm and automated benchmark/docs synchronization.
- **Isolated parallel execution:** Workers run in disjoint git worktrees with explicit file ownership, push verified topic branches before merging, and coordinate cross-cutting interface changes directly so parallel progress never clobbers in-flight work.
- **Automated perf-to-scorecard feedback:** Every landed win triggers matched quiet-window re-benchmarking (`bench/**/results*.json`) and mechanical regeneration of responsive Light/Dark SVGs and Markdown scorecards (`make update-bench-docs`), keeping live ground truth visible across the entire swarm.

### 3. The "Benchmark #1 or Hit a Proven Physical Ceiling" Discipline

Alien treats performance ambition as an explicit engineering contract ([`AGENTS.md`](../AGENTS.md)):

- **Head-to-head against the fastest production baselines:** Every pillar benchmarks directly against `C/C++ -O3`, `Rust`, `Go`, `PyTorch 2.x/torch.compile/vLLM/SGLang`, `DuckDB`, `SQLite3`, `PostgreSQL`, `OpenSSL 3.5.9`, `JUCE 8.0.6`, `WebRTC 1.3`, `SwiftUI`, `Android SDK`, and `Apple WebKit` with **mandatory bit-exact or strict numerical parity checks**.
- **Every trailing cell is an optimization trigger:** No gap is excused as "fast enough for a managed language." Trailing cells trigger profiling, root-cause fixes, and Before-vs-After verification until Alien either takes `#1` or documents a concrete physical, OS, or architectural ceiling.
- **Zero gaming of baselines:** Weakening rival flags, skipping parity checks, dropping losing cases, or publishing noisy loaded-host runs is prohibited; every remaining rival lead is disclosed transparently.

### 4. Verification-Backed Velocity and Built-In Performance Tooling

Low-level compiler and kernel tuning normally stalls when subtle miscompilations or GC-rooting bugs appear. Alien keeps optimization velocity high with fast, deterministic, zero-dependency verification and profiling built directly into the repo:

- **Exact Stage-2 == Stage-3 fixed-point bootstrapping** on every compiler edit.
- **3-way differential parity (`-O1 == -O2 == GC64K`) and [`xa_fuzz.aln`](../tools/xa_fuzz.aln)** randomized allocation-heavy fuzzing.
- **Native profiling and low-level auditors:**
  - [`alien-flamegraph.aln`](../tools/scripts/alien-flamegraph.aln) for hotspot profiling.
  - [`xa_ir_verify.aln`](../tools/xa_ir_verify.aln) (`--verify-ir`) for post-RA MIR and GC-rooting soundness.
  - [`audit-all-ptx-sass.aln`](../tools/scripts/audit-all-ptx-sass.aln) enforcing `0 B` PTX register spills and [`verify-ptx-repro.aln`](../tools/scripts/verify-ptx-repro.aln).
  - `--ct-check` and `--ct-leaf` ELF constant-time cryptographic auditors.
  - `make test-sanitizers` (ASan/UBSan/TSan/Valgrind on C11 host adapters) and [`check-test-hygiene.aln`](../tools/scripts/check-test-hygiene.aln) (forbidding orphan tests and unwired Lean proofs).
- **Regression ratchets:** File/function modularity caps ([`size_ratchet.sexp`](../tools/size_ratchet.sexp)), Wasm32/mobile binary-size ratchets, macro-expansion caching (ensuring compile benchmarks never reward source bloat), and automated `--check` gates on benchmark SVGs, showcase GIFs, and documentation links ([`sync-doc-links.aln`](../tools/scripts/sync-doc-links.aln)).

### 5. Design-Doc-First Governance and Independent Cross-Model Adversarial Review

- **Multi-way adversarial design review before coding ([`DESIGN-REVIEW.md`](DESIGN-REVIEW.md)):** Every new subsystem or major redesign starts with a design doc iterated across multiple independent frontier model families until architecture, safety invariants, proof plans, and fair benchmark methodology converge.
- **Mandatory independent read-only adversarial code review ([`AGENTS.md`](../AGENTS.md)):** Every authored change and every merge to `main` is red-teamed by an independent read-only reviewer hunting for register clobbers, ABI/stack misalignment, GC rooting or write-barrier bugs, overflow/bounds edge cases, FBIP aliasing hazards, proof gaps, and unfair benchmark setups. Every valid CRITICAL, HIGH, and MEDIUM finding must be fixed and regression-tested before landing.

---

## 6. Honest Ceilings and Where Rivals Still Lead

A rigorous performance survey distinguishes deliberate safety/determinism or vendor-library ceilings from active optimization gaps currently being worked on (**WIP**):

- **Are We Fast Yet (11 kernels, 8 runtimes, [`bench/awfy/results.json`](../bench/awfy/results.json), 9 rotated CPU-44 rounds on `136f3d5da`, `dirty: false`; schema stores medians only):**
  - **Overall geomean (#1 across all 8 runtimes):** **1.46x** (`1.459x`) C11 (`clang 23.1.3 -O3`, **11/11 sweep**), **1.53x** (`1.527x`) C++ (`clang++ 23.1.3 -O3`, **11/11 sweep**), **1.86x** (`1.862x`) Rust (`rustc 1.100.1 -O`, **11/11 sweep**), **2.21x** (`2.210x`) Go (**11/11**), **2.54x** (`2.542x`) OCaml (`ocamlopt 5.5.2 +flambda -O3`, **11/11 sweep**, every kernel `>= 1.71x`), **3.11x** (`3.113x`) Node V8 (**11/11**), and **3.39x** (`3.387x`) Bun JSC (**11/11**); see [`bench/awfy/README.md`](../bench/awfy/README.md) for `-march=native` and `gcc -O3` disclosures.
  - **11 of 11 (77/77 = 100%) outright `#1` clean sweep across all 8 runtimes:** `Storage` (`36.05 ms`, **2.90x** C11 / **5.39x** C++ / **4.73x** OCaml), `Mandelbrot` (`14.04 ms`, **3.33x** C11 / **3.32x** OCaml), `NBody` (`11.92 ms`, **1.64x** C11 / **1.71x** OCaml), `Sieve` (`17.91 ms`, **1.80x** C11 / **3.12x** OCaml), `Permute` (`12.85 ms`, **1.28x** C11 / **2.08x** OCaml), `Towers` (`10.45 ms`, **1.19x** C11 / **2.75x** OCaml), `List` (`18.66 ms`, **1.13x** C11 / **1.87x** OCaml), `Bounce` (`12.28 ms`, **1.12x** C11 / **1.88x** OCaml), `Queens` (`6.08 ms`, **1.09x** C11 / **1.37x** Rust / **2.57x** OCaml), `DeltaBlue` (`6.12 ms`, **1.04x** C11 / **1.22x** C++ / **1.64x** Rust / **3.18x** OCaml), and `Richards` (`3.58 ms`, **1.02x** C11 / **1.04x** C++ / **2.09x** OCaml).
- **Irregular pointer-chasing and data-dependent indirect indices:**
  - **Core & Unicode codecs ([`bench/xlang`](../bench/xlang/README.md), 11 interleaved pinned reps, system `cc` GCC 11.5.0):** **14/14 (100%) #1 clean sweep** across all 8 core codecs (`json` **95.68 ms** = **1.96x** vs Node / **2.12x** vs C, `regex` **3.16 ms** = **3.11x** vs Go, `sha256` **3.79 ms** = **1.31x** vs Go, `hmac` **3.79 ms** = **1.24x** vs Go, `base64` **4.75 ms** = **1.41x** vs C, `deflate` **34.48 ms** = **2.43x** vs Go, `csv` **3.06 ms** = **1.04x** vs C, `url` **6.95 ms** = **1.49x** vs C) and **6/6 (100%) #1** across Unicode vs C `libicu` (`nfc` **1.93x**, `nfc-from-nfd` **1.68x**, `nfd` **1.50x**, `casefold` **1.46x**, `upper` **1.75x**, `graphemes` **6.81x**).
  - **Certified CDCL SAT ([`bench/sat`](../bench/sat/README.md)) & [`bench/u64`](../bench/u64/README.md):** Identical-search 41-instance CDCL SAT (GCC 15.2 refresh) leads all 6 languages at **95.26 ms** (**1.05x** faster than C `-O3` `99.76 ms`, **1.15x** faster than Rust `-O3` `109.12 ms`, **1.39x** faster than Go `132.70 ms`), and on AMD EPYC Genoa `bench/u64` (GCC 15.2.1 / Clang 23.1.3 `-O3 -march=x86-64-v3`, 11 unimodal interleaved trials) Alien sweeps **6/6 #1** over both GCC 15.2.1 and Clang 23.1.3: `xxh64` **4.62 ms** (**1.28x** GCC `5.92` / **1.28x** Clang `5.91` via EVEX `vpmullq`/`vprolq`), `sm64` **51.10** vs `65.83` / `57.86 ms`, `twang` **483.70** vs `587.41` / `552.64 ms`, `mul128` **69.10** vs `82.24` / `71.46 ms`, `pair` **2.22** vs `3.40` / `2.42 ms`, and `murmur` **11.717** vs `11.723` GCC / `11.724 ms` Clang.
  - **SciComp & stdlib domain suites (`bench/*/results.json`, 154 checked-in non-pillar suites; *Active WIP*):**
    - **Aggregated coverage ([`bench/stdlib_summary.json`](../bench/stdlib_summary.json), generated by [`bench/gen_stdlib_summary.aln`](../bench/gen_stdlib_summary.aln)):** Across the **147** suites included in the language-baseline aggregate (out of 154 non-pillar suites, including `zstd`, `cas`, and `tsdb`; `143` with native C/Rust/Go baselines), Alien leads **130 of 143** suites by equal-suite geomean (**1.43x** vs `min(C, Rust, Go)`, **1.52x** C [`132/143`], **1.60x** Rust, **2.51x** Go [`141/141`]) and **432 of 498** individual workloads; tracked `> 3%` trailing suites are listed under Active WIP below.
    - **Verified GCC 15.2 + C ASan/UBSan/LSan sweeps:** `poly2d` (`3/3 #1`, flipped `#1` on `overlay` `5.67` vs C `7.45 ms` [`1.31x`] / Rust `9.14 ms` [`1.61x`], `tri` `6.41` vs C `13.06 ms` [`2.04x`], `offset_obb` `22.90` vs C `67.82 ms` [`2.96x`], all 18 arms `med/min <= 1.083`), `prox_opt` (`3/3 #1`, flipped `#1` on `2d_rof` `10.24` vs C `11.87 ms` [`1.16x`] / Rust `26.65 ms` [`2.60x`], `lasso` `4.94` vs C `8.93 ms` [`1.81x`], `1d_tv_simplex` `24.37` vs Rust `44.22` / C `50.62 ms` [`1.81x`/`2.08x`], all Alien `med/min <= 1.037`), `stoch` (`5/5` decisive `#1` across 1c & 8c on distinct physical cores: `sde4d` 1c `77.01` vs Rust `89.94` [`1.17x`] / C `172.25 ms` [`2.24x`], `sde4d` 8c `13.01` vs Rust `15.59` [`1.20x`] / C `36.33 ms` [`2.79x`], `ssa200` `16.75` vs Go `26.69` / C `26.86 ms` [`1.59x`/`1.60x`], `oufpt` 1c `77.98` vs Rust `123.98` / C `140.09 ms`, `oufpt` 8c `10.19` vs C `20.59 ms` [`2.02x`]), `acoust_room` (`3/3 #1`: `rir` `0.277 ms` [`2.43x` Rust / `2.54x` C], `duct` `0.799 ms` [`1.01x` Rust `0.804 ms` / `1.26x` C `1.009 ms`], `array` `26.66 ms` [`1.54x` C]), `heat_transfer` (`3/3 #1`: `adi` `3.83` vs C `5.73 ms` [`1.50x`], `radiosity` `0.45` vs C `0.50 ms` [`1.13x`], `rating` `9.22` vs Rust `19.73` / C `20.80 ms` [`2.14x`/`2.26x`]), `physics2d` (`1/1 #1` on wall time: `lane_500` `8.93` vs Rust `14.26 ms` [`1.60x`] / C `20.52 ms` [`2.30x`]; peak RSS `2,684 KiB` vs C `1,360` / Rust `1,368` / Go `6,696` / Python `9,464 KiB`), `regcsv` (`6/6 #1` across eligible arms: `csv` `31.11` vs C `36.41 ms` [`1.17x`], `datetime` `19.80` vs C `23.01 ms` [`1.16x`], `regex-redos` narrow `#1` `1.07x` CPU vs C), `ddg` (`3/3 #1`, `1.49x-1.71x` vs C, `cotan_meyer_curvature_10242` `2,380` vs C `3,543` / Rust `3,618 us`), `tomo_radon` (`3/3 #1`, `1.16x-1.36x` vs C), `stiff_ode` (`4/4 #1`, `1.15x-1.53x` vs C), `graph_analytics` (`4/4 #1`, `1.17x-1.63x` vs C, `Triangles + k-core + Louvain` `29.09` vs `33.91 ms`), `cheb` (`3/3 #1`, `1.07x-1.84x` vs C/Rust, closed via Aberth `poly_roots`), `html5` (`3/3 #1`, `1.10x-1.62x` vs C, closed via fast-path parser), `gopt` (`1.04x-1.29x` vs C/Rust), `turbo_cycle` (`1.13x-2.23x`), `orbital` (`1.17x-1.34x`), `mplan` (`1.07x-1.30x`), `ocean_wave` (`1.15x-2.03x`), `semi_tcad` (`1.22x-1.48x`), `pelec_motor` (`1.15x-1.30x`), `sig_stats` (`1.18x-6.28x`), `survival` (`1.62x-2.53x`), `gnss_nav` (`1.33x-1.55x`), `sonar_ray` (`1.23x-1.29x`), `rf_network` (`1.20x-1.80x`), `robo` (`1.23x-1.65x`), `geodesy` (`1.46x-1.73x`), `geo`, `seis_ray`, `nlp_opt`, `bvp_colloc`, `interp_rbf`, `sdp`, `wire`, `pathfind`, `cas_poly`, `sysid`, `raft`, `ot`, and `raster`.
    - **Additional quiet-host sweeps (pending sanitizer re-verification):** `quantum` (`4/4 #1`: `sv_qft18` `18.48` vs C `21.46 ms` [`1.16x`], `sv_qft18_8c` `9.73` vs Go `20.95` / C `21.28 ms` [`2.15x`], `stab_512` `3.45` vs C `3.79 ms` [`1.10x`], `dm_noisy6` `3.44` vs C `3.69 ms` [`1.07x`]; C sanitizers skipped in this snapshot), `json_web` (`9/9 #1` on CPU 140: `json` `15.41` vs Rust `26.10` / C `50.64 ms`, `sjson` `17.09` vs Rust `26.44 ms`, `jsonl` `47.37` vs C `52.04 ms` [`1.10x`], `jsonrpc`, `sse`, `jwt-hs256`, `jwt-eddsa`, `semver`, `glob`; C sanitizers skipped), `textfmt` (`4/4 #1`, 5 reps, unpinned `cpu_affinity 0-165`, C sanitizers skipped: `yaml` `7.63` vs C `8.66 ms` [`1.14x`], `toml` `7.67` vs C `10.73 ms` [`1.40x`], `xml` `8.49` vs C `10.74 ms` [`1.26x`], `markdown` `6.97` vs C `7.72 ms` [`1.11x`]), `netarch` (`6/6 #1` on CPU 140: `dns` `1.02x` C, `asn1` `1.43x` C, `http1` `1.25x` C, `tar` `1.83x` C, `zip-store` `3.60x` C / `3.56x` Go, `zip-deflate` `3.63x` C / `3.16x` Go), `ann`, `search`, `raytrace`, `spatial`, `rope_crdt` (`rope` `1.79x` C, pure-immutable `rga` `1.09x` mutable C), `spice` (`1.09x-1.44x` C), `jsonschema` (`1.22x-1.61x` C), `linalg_fft` (`11/11 #1` over GCC 11.5 AVX2, Rust, Go & Node, `2.19x` best native, beating NumPy/OpenBLAS/PocketFFT on `fft_64k` `1.86` vs `1.92 ms`, `fft_1m` `35.03` vs `42.05 ms` [`1.20x`], `fft2_512` `5.26` vs `5.42 ms` [`1.03x`], `lu_solve_256` `0.923` vs `0.955 ms`, and `chol_256` `0.594` vs `0.888 ms` [`1.49x`], with `qr_256` within `+0.3%` near-tie `4.65` vs `4.63 ms`; trailing NumPy on `rfft_1m` `32.80` vs `24.06 ms` and `gemm_*`, **WIP (optimization in progress)**; C sanitizers skipped in this snapshot), `multigrid` (`3/3 #1`: `gmg2` `6.59x`, `amg2` `1.10x`, `gmg3` `4.71x` C), `dsp` (`5/5 #1` over C, Rust, Go & SciPy PocketFFT: `1.80x-5.24x` C, `1.30x-4.07x` SciPy), and `bzip2_xz` (`1.07x-2.00x` system CLIs).
    - **Disclosed algorithmic or comparator differences:** `combopt` (`4/4 #1`, GCC 15.2: `max-flow` `1.42` vs C `1.87 ms` [`1.32x`] and `assignment` `11.49` vs C `11.86 ms` [`1.03x`] are matched-algorithm `#1` wins, while `min-cost` `11.42` vs C `60.42 ms` [`5.29x`] uses adaptive Dijkstra/ZKW blocking-flow DFS and `milp` `0.79` vs C `1.23 ms` [`1.56x`] uses zero-alloc exact 0/1 binary search), `bio` (`3/3 #1`, GCC 15.2 + C ASan/UBSan/LSan clean: `myers` and `fastq_minimizers` are matched-algorithm `#1` wins, while `sw` uses SWAR DP in Alien vs scalar DP in C/Rust/Go), `automata` (`1.51x-6.52x` C, no Rust arm), `netflow` (3 matched wins plus warm-start heuristics), `peg` (memo-free FastPlan VM), `power_grid` (sparse AMD-LU), `cryst_xrd` (`w0` windowed recurrence; `w1` is a within-3% near-tie below), `comp_lam` (`w2` Padé `[6/6]`; `w0` is Active WIP below), `specfn`, `mvg`, `quad_nd`, `rheo_poly`, and `wavelet` (`cwt_morlet` 1c; `cwt_morlet_8c` is Active WIP below).
    - **Within-3% near-ties & Active WIP (10 within-3% / noise-margin near-tie suites with 0 rows `> 3%` behind; 31 tracked Active WIP suites with optimization in progress):**
      - **Within-3% / noise-margin near-ties (0 rows `> 3%` behind):** `control` (11 pinned rounds, GCC 15.2.1 + Clang 21.1.0 sanitizers clean: Alien medians lead by `2.8%-3.8%` on `dare` `6.26` vs C `6.47 ms`, `mpc` `7.26` vs C `7.53 ms`, `bode` `5.92` vs Rust `6.08` / C `6.14 ms`, within the `1.110-1.119` Alien `med/min` noise band, and C's fastest `dare` sample `5.558 ms` beats Alien's `5.950 ms` **WIP**), `physics3d` (`chain` `11.21` vs Rust `12.14` / C `30.17 ms` and `grains` `36.39` vs Rust `59.99` / C `129.64 ms` decisive `#1`; `pyramid` `31.93` vs Rust `32.03 ms` is a `0.3%` near-tie with overlapping sample ranges `31.17..36.73` vs `30.87..32.54 ms`), `cryst_xrd` (`w2` `3.67 ms` `#1` and `w0` `8.92 ms` disclosed windowed recurrence, C ASan/UBSan/LSan clean; `w1` `1.16 ms` sits within `+1.3%` of Rust `1.14 ms`), `query` (`diff-5pct` `0.973x` vs `gnu-diff`, within 3%; `sql`, `jsonpath`, `graphql`, `diff-20pct` `#1`), `plasma_mhd` (one workload `0.976x` vs Rust, within 3%), `cosmo_star`, `hull3d`, `optics_ray`, `proc_eng`, and `textidx`.
      - **Active WIP (optimization in progress, 31 tracked stdlib & scicomp suites):** `cp` (`1.08x` `#1` suite geomean, `sudoku` `117.85 ms` [`1.81x` C]; `queens` `5.34 ms` vs C `4.25` / Rust `4.35 ms` and `job` `3.55 ms` vs C `3.12` / Rust `3.28 ms` **WIP**), `bayes_nuts` (`smc` `#1`; `gauss1` `10.90` vs Rust `9.39 ms`, `gauss4` `5.80` vs Rust `3.28 ms`, `logit1` `55.56` vs Rust `31.27 ms`, `logit4` `22.59` vs Rust `11.42 ms`, and `advi` `9.20` vs Rust `6.35 ms` **WIP** vs Rust), `smt` (`lra` `3.24 ms` beats Go `3.53 ms`, `+1.0%` near-tie vs Rust `3.21 ms` while trailing C `3.09 ms` [`+4.8%`]; `euf` `4.70` vs C `4.23 ms` and `combined` `4.23` vs Rust `2.78 ms` **WIP**), `vib_rotor` (`frf` `#1` at `9.81 ms` vs C `10.56 ms` [`1.08x`] / Rust `16.05 ms` and `srs` `1.75 ms` `#1`; `campbell` `10.77` beats Rust `14.26 ms` while trailing C `8.90 ms` **WIP (optimization in progress)**), `graphnet` (7/10 rows **WIP**), `milp` (`knapsack` `0.033` vs Rust `0.013 ms` **WIP**, alongside disclosed solver differences), `bpe` (`encode_1c` `55.3` vs C `21.3 MB/s` [`2.59x`] `#1` and `encode_8c` `264.1` vs C `100.2 MB/s` [`2.64x`] `#1`; `decode_1c` `387.8` vs C `467.1 MB/s` **WIP**), `stats_ml` (`gbdt` flipped `#1` on both fit `166.58` vs Rust `189.86` / C `251.55 ms` and infer `13.89` vs Rust `19.01` / C `28.53 ms`, `lbfgs` `#1` `40.80` vs C `46.49 ms`, `kd` total `#1` `77.67` vs C `198.73 ms`; `kd.fit_build` `21.04` vs Go `13.90 ms` and `kmeans.fit_build` `74.52` vs C `53.78 ms` **WIP**), `mat_constit` (`w0` Ogden `2.35` vs C `3.20` / Rust `3.98 ms` `#1` and `w2` Prony `7.64` vs C `9.31 ms` `#1`, C ASan/UBSan/LSan clean; `w1` J2 `3.01` vs C `2.16` / Rust `2.37 ms` remains above prior `2.245 ms`, **WIP (optimization in progress)**), `comp_lam` (`w1` `1.51` and `w2` `4.46 ms` `#1`, C ASan/UBSan/LSan clean; `w0` `3.54` beats C `3.92 ms` [`1.11x`], trails Rust `2.76 ms` [`1.29x`] **WIP (optimization in progress)**), `dist_copula` (`copula_mle` `#1` at `457.78` vs Rust `530.25` / C `548.64 ms`, C ASan/UBSan/LSan clean; `mvn` `548.67` vs Go `519.38 ms` and `evt_mle` `376.97` vs Rust `314.16` / C `324.87 ms` **WIP**), `sparse_direct` (`eig10k` `153.97` vs C `164.36 ms` `#1`, `svds2k` `16.05` vs C `17.57 ms` `#1`, C ASan/UBSan/LSan clean; `chol64` `6.67` is a near-tie with Rust `6.73 ms` [`1.01x`] while trailing C `5.79 ms` **WIP (optimization in progress)**), `bem_hmatrix` (`solve` `2.39` vs C `5.54 ms` `2.32x` `#1` and `matvec` `3.06` vs C `4.06 ms` `1.33x` `#1`, C ASan/UBSan/LSan clean; `build` `6.63` vs C `5.60 ms` **WIP**, beats Rust `7.23 ms`), `slam` (`graph` `41.92` vs C `46.84 ms` `#1` and `pf` `18.43` vs Rust `20.08` / C `20.49 ms` `#1`, all arms `med/min <= 1.120`, C ASan/UBSan/LSan clean; `ukf` `4.41 ms` is a near-tie with Rust `4.43 ms` and trails C `4.24 ms` [`1.04x`] **WIP (optimization in progress)**), `prob` (GCC 15.2.1 + Clang 21.1.0 sanitizers clean, all 24 arms `med/min <= 1.139`: `hmm` `#1` at `89.61 ms` [`1.09x` Rust / `1.13x` C], `bn` `#1` at `5.88 ms` [`1.05x` Go `6.19` / `1.11x` Rust `6.50` / `1.11x` C `6.51 ms`]; `hmc1` `16.71 ms` beats C `17.52 ms` [`1.05x`] and Go `20.62 ms` [`1.23x`] within `+2.1%` near-tie of Rust `16.36 ms`, while `hmc4` `11.70 ms` beats Go `11.80 ms` and trails C `9.09` / Rust `9.28 ms`, **WIP (optimization in progress)**), `nfilt` (GCC 15.2.1 + Clang 21.1.0 sanitizers clean, all 18 arms `med/min <= 1.061`: `pf` `#1` at `109.87 ms` [`1.39x` C `152.76` / `1.54x` Rust `169.03 ms`]; `ukf` `11.48 ms` beats Rust `13.20 ms` while trailing GCC 15.2.1 `9.81 ms` and `imm` `4.78 ms` trails C `2.15` / Rust `4.24 ms`, **WIP (optimization in progress)**), `h2_ws` (`h2frames` `#1` `8.57` vs Rust `14.73` / C `15.33 ms`, `hpack` `64.45` within `+2.2%` of C `63.04 ms`; `ws` `98.80` vs C `87.96` / Rust `90.62 ms`, **WIP**), `autodiff` (GCC 15.2.1 + Clang 21.1.0 sanitizers clean: `hessian` `#1` at `0.91 ms` [`1.31x` C / `1.60x` Rust], `fit` flipped `#1` at `5.79 ms` [`1.33x` Rust `7.72` / `1.63x` C `9.46 ms`]; `gradient` `26.28` vs Rust `7.49` / Go `7.96` / C `8.38 ms`, **WIP (optimization in progress)**), `arrow_ipc` (`3/10` clear `#1` plus `LZ4` in-memory near-tie `17.70` vs `18.09 ms` [`1.02x`, higher RSS `438.9` vs `258.8 MiB`]: write plain `11.00` vs `19.93 ms` [`1.81x`], write LZ4 `57.90` vs `101.24 ms` [`1.75x`], and validated in-memory plain read `1.70` vs `28.81 ms` [`16.95x`]; `ZSTD` file read cut `-33.3%` from `106.30` to `70.90` vs `43.90 ms` at `261.3 MiB` RSS, `LZ4` file read `37.40` vs `28.26 ms`, `ZSTD` mem read `54.10` vs `38.76 ms`; plain file/unvalidated and remaining compressed reads remain **WIP (optimization in progress)**), `hash_sketch` (`bloom`, `cms`, `hll` **WIP**), `parquet` (`9/11` clear `#1` vs PyArrow-8c, `10/11` by median: `snappy:all` `32.99` vs `44.20 ms` [`1.34x`], `zstd:i` `15.55` vs noisy PyArrow `27.20 ms` [Alien median beats PyArrow min `16.72 ms`], `dict:all` `13.10` vs `34.30 ms` [`2.62x`]; `dict:i` `3.37` vs noisy PyArrow `4.74 ms` [Alien min `3.02` beats PyArrow min `3.27 ms`]; `zstd:all` 8c `69.02` vs `48.97 ms` plus 1c `zstd:i` `63.42` vs `34.48 ms` and `zstd:all` `325.3` vs `202.8 ms` remain **WIP (optimization in progress)**), `zstd` (pure-Alien leaf decoder reached `2,236 MB/s` `source_l3`, `2,639 MB/s` `source_l9`, `6,580 MB/s` `match_heavy`, and `608 MB/s` `int64_col` [`0.80x` C], trailing C `libzstd` `4,186` / `5,231` / `12,892` / `760 MB/s` across 9/9 workloads **WIP (optimization in progress)**), `scicomp` (`pcg_poisson200` `64.26` [`2.21x` C], `spline_100k` `2.76` [`1.84x` C], `vdp_rodas3` `1.01 ms`, and `spmv_1c` flipped `#1` at `13.82` vs C `13.95 ms` / SciPy `15.87 ms`; `quad_1000` `2.51` beats C `3.77 ms` within `+2.9%` of Rust `2.44 ms`, while `lorenz_rk45` `7.09` vs Rust `6.76 ms` [`+4.9%`] and `spmv_8c` `7.82` vs C `3.80 ms` remain **WIP (optimization in progress)**; C sanitizers skipped in this GCC 11.5.0 snapshot), `ecc` (`rs` `35.52 ms` `2.48x` `#1` and `viterbi` `15.82 ms` `1.22x` `#1`, C ASan/UBSan/LSan clean; `ldpc` `7.11 ms` beats C `16.44 ms` by `2.31x`, **WIP** `1.04x` vs Rust `6.83 ms`), `wavelet` (`dwt1d` flipped `#1` `6.67` vs Rust `7.30` / C `11.56 ms`, `cdf97_2d` `9.47 ms`, `cdf97_2d_8c` `12.09 ms`, `cwt_morlet` `13.15 ms` `#1`; `cwt_morlet_8c` `7.99` vs C `7.35` / Rust `7.47 ms`, beats Go `10.19 ms`, pure-stdlib `pmap-vec` 16 MiB snapshot ceiling documented, **WIP (optimization in progress)**; C sanitizers skipped and `results.json` omits serialized checksums, see [`bench/wavelet/README.md`](../bench/wavelet/README.md)), `quant` (`iv` trails C at 1c `68.74` vs `55.85 ms` and 8c `12.56` vs `9.34 ms` **WIP**), `audio` (FLAC decode `115.76` vs `libFLAC` `49.44 ms` [`2.34x`] and level-5 encode `301.69` vs `71.89 ms` [`4.20x`], **WIP**), `cas` (`w1` `65.0` vs C `22.3 ms` **WIP**), `delaunay` (GCC 15.2.1 + Clang 21.1.0 sanitizers clean: `triangulate_50000` flipped `#1` at `21.23` vs Rust `21.83` / C `23.38 ms`, `locate_50000` flipped `#1` at `277.28` vs Rust `359.88` [`1.30x`] / C `371.03 ms` [`1.34x`]; `lloyd_2000_x10` `14.40` beats Go `15.33 ms` while trailing C `12.43` / Rust `12.43 ms`, **WIP (optimization in progress)**), `md_thermo` (`flash` `20.12` vs C `13.74 ms` **WIP**), and `tsdb` (`compress` `9.28` vs C `5.20 ms`, `decompress` `11.69` vs C `9.14 ms` **WIP**).
  - **Resolved (Typed Alien-S leaves, `bench/alien_s/results.json`):** Sweeps **15/15 (100%) `#1`** across all 5 bare-metal kernels vs GCC 15.2 `-O3`, Clang 23.1 `-O3`, and Rust `no_std -O3`, with `scan_dec_exp` leading GCC `5.86` vs `6.30 ns` (**1.08x**), Clang `7.19 ns` (**1.23x**), and Rust `7.47 ns` (**1.27x**).
  - **Freestanding embedded & 1-page Wasm32 benchmarks ([`bench/embedded/results.json`](../bench/embedded/results.json)):**
    - Native x86-64 (`--lib --freestanding -O2`, `966-2,782 B` `.text`, `0` undef syms): leads Clang 23.1 `-O3` and Rust 1.99 `no_std` on all 4 kernels (`dsp_ring_fold` `110.0 ms`, `interlock_step` `43.8 ms`, `crc8_pack_verify` `182.5 ms`, `power_duty_admit` `31.4 ms`).
    - Wasm32 V8 throughput & 1-page MCU footprint (`64 KiB` RAM, `0` imports): both `-O2` and 1-page `--wasm-embedded` lead Clang `-O3`/`-Oz` on `wasm_dsp_ring_fold` (`22.5`/`22.5 ms`, `1.29x` `-O3`, `1.52x` `-Oz`) and `wasm_crc8_pack_verify` (`25.0`/`24.6 ms`, `1.25x`/`1.27x` `-O3`, `1.31x`/`1.33x` `-Oz`). The 2M-call boundary loops `wasm_interlock_step` (`-O2` `22.2 ms` `0.964x`/`0.968x`; 1-page `21.9 ms` `0.975x`/`0.979x`) and `wasm_power_duty_admit` (`-O2` `12.1 ms` `0.963x`/`0.957x`; 1-page `12.0 ms` `0.969x`/`0.963x`), plus full-kit 1-page footprint (`1,171-2,448 B` raw / `721-1,269 B` gz9 with helper/lifecycle exports and fixed 1-page memory vs `133-390 B` raw benchmark-only per-kernel Clang `-Oz` modules with growable memory; combined 4-kernel [`c_kernels.c`](../bench/embedded/c_kernels.c) `1,218 B` `-Oz`), remain **WIP (optimization in progress)**.
- **Scalar bit-level codecs and hand-tuned assembly libraries:**
  - **23 of 23 primary arms `#1` despite safe zero-init ([`bench/media/results.json`](../bench/media/results.json)):**
    - Beats every matched primary C/assembly rival across all 23 codec rows (`libpng`, `Wuffs`, `libwebp` lossless & lossy, and `libjpeg-turbo` AVX2), including an 8/8 PNG decode sweep over `Wuffs` (`ui840_pal8` `0.823` vs `0.901 ms` `Wuffs` / `2.190 ms` `libpng`) while still safely zero-initializing each freshly allocated output `u8-vec`.
    - Both secondary non-optimized JPEG encode arms also sweep `#1`: `jpeg-encode/photo_1920x1080_q75` `alien-fast` leads **1.37x** (`5.62` vs `7.71 ms` `libjpeg-turbo-fast`), `gray_1920x1080_q75` leads **1.49x** (`3.08` vs `4.60 ms`), and primary optimized encode leads **1.17x-1.33x** (`13.54` vs `15.87 ms`, `6.87` vs `9.11 ms`; **23/23** all-arms `#1`, `1.43x` matched-arm geomean).
- **Extreme register pressure and strict IEEE-754 determinism:**
  - On 64-voice `W3_synth64` (Apple M4 Pro), direct AArch64 NEON (`16.63 us`) beats bare `<arm_neon.h>` C++ SIMD (`17.81 us`) and JUCE (`17.38 us`) and trails only `-ffast-math` C++ (`14.50 us`), where Alien strictly compiles with `-fno-fast-math` 0-ULP semantics and inline NaN/denormal guards.
  - **Active WIP (optimization in progress):** On Apple M4 Pro `W6_comp_lim`, direct AArch64 NEON (`3.44 us`, timing the full public `_process` ABI) trails strict `-fno-fast-math` bit-exact scalar C++ (`3.22 us`, `1.07x`), whereas Alien freestanding C11 (`3.20 us`) matches it; on `W2_svf16`, direct NEON (`0.89 us`) trails bit-exact `cpp_simd` (`0.86 us`, `1.04x`).
- **Raw unsandboxed OS threads, tiny dynamic libc binaries, and subsystem gaps:**
  - **HTTP/1.1, shared 16-CPU mask (`conc_bench/results.json`):** ACR runs keep-alive throughput at **479.9k req/s** (**1.12x** Rust `std` `429.5k`, within `-0.1%` near-tie vs C `epoll` `480.4k`, **2.72x** Go `176.7k`) and varied HTTP/1.1 at **481.0k req/s** (**1.12x** Rust `std` `428.9k`, within `-2.4%` of C `epoll` `493.0k`, **2.77x** Go `173.9k`).
  - **Resolved (9/9 `#1` clean sweep, `bench/acr/proto_bench/results.json`):** ACR leads Go, Node.js, and Erlang across all 9 ranked workloads: `https` **335,307 req/s** (**1.73x** Go, p99 **358.5 us** `4.35x` lower, peak RSS **13,340 KiB** `-17.9%` vs Go `16,248 KiB`), `https-fresh` **5,765 req/s** (**1.36x** Go), `https-psk` **8,142 req/s** (**1.58x** Go `5,156 req/s`, `11,952` vs `15,044 KiB` RSS), `raft` **139,207 commits/s** (**1.49x** Go `93,409` / **1.55x** Erlang `89,721`, `5,224 KiB` RSS), `grpc-tls` (**169,749 calls/s**, **1.72x** Go), `grpc-h2c` (**197,301 calls/s**, **2.27x** Go), and `scale-100k/250k/500k` (`0.57 KiB/actor` at 500k).
  - **Core 7-language `bench/results.json` (`5/5 = 100% #1`, live regression tracked):** Cold `-O1` `compile.alien_pure` (**61.83 ms**, **1.36x** faster than Go `83.87 ms`, **13.7x** C `-O2`, **40.9x** Rust `-O`), `parse_audit` (**314.42 ms**, **1.08x** Go `338.77 ms`, **1.12x** C `-O2`, **2.39x** Rust `-O`), `parallel_batch` (**46.40 ms**, **1.61x** C `-O2`, **1.97x** Go), `eval_symbolic` (**11.19 ms**, **1.56x** C `-O2`), and `live_codegen` (**42.94 ms**, beats Node `50.22 ms`) all rank `#1` across all 7 languages. Note (**WIP (optimization in progress)**): `parse_audit` (`246.7 -> 314.4 ms`, `+27%`) and `parallel_batch` (`32.1 -> 46.4 ms`, `+45%`) slowed down on Alien relative to the prior capture while rivals stayed near baseline; compiler/runtime regression recovery is actively tracked.
  - **Resolved (`density_matched_4`, 4-vCPU, [`acr_go_results.json`](../bench/alien_os/density/acr_go_results.json)):** ACR now leads Go outright on 4-vCPU matched handoff at **131.3 us** (`ACR hot`, **1.56x** Go default `204.4 us`, **1.60x** Go `GOGC=off` `210.4 us`) and **180.4 us** (`ACR default`, **1.13x**/**1.17x** Go).
  - **4-vCPU `density_1000`:** ACR default leads Go default at **216.2 us** vs **274.6 us** (**1.27x**; within `+1.4%` of Go `GOGC=off` `213.2 us`).
  - **Compact ACR launch:** **0.789-1.088 ms** vs Go **1.501-1.723 ms** across all four density workloads.
  - **Compact ACR launch memory:** **1.86x-3.46x** less PSS than Go across those workloads.
  - **CRC-verified static AOT binary floor (architectural ceiling):** SQLite3's dynamically linked zero-CRC `sqlite3_open_v2` opens a 100k-row file in `0.38-0.38 ms` warm / `1.07-1.10 ms` evicted at `3.6 MiB` VmHWM, whereas AlienDB Mobile's `ADMS v2` block-CRC lazy reopen takes `0.58 ms` warm / `4.22 ms` evicted at `5.41 MiB` VmHWM (`676 KiB` anon RSS at open, with `~4.8 MiB` static AOT `.text` + libc/libm/libz plus upfront manifest/footer CRC32C verification; on cold `open+q1+q100` Alien beats SQLite3 `mmap=0` by **2.99x**, `7.29` vs `21.77 ms`). On `ADMH v1` vector reopen ([`bench/db_mobile/results_r2_vector.json`](../bench/db_mobile/results_r2_vector.json)), certified SIMD mode (`ext-bytes-f32-dot-batch`, `0.161 ms` p50 / `0.230 ms` p99, `2.14 ms` warm open) clears both `<= 0.40 ms` / `<= 0.55 ms` targets by >2.3x at **39.3x** lower anon RAM than `admv_heap` (`2.1` vs `82.9 MiB`), with the remaining `~20 us` gap vs in-process `admv_heap` (`0.141 ms`) coming from the C-host pthread RPC boundary (uncertified strict serial `f64` mode stays at `0.814 ms` p50 by design).
  - **Resolved:** AlienOS HW-HAL now meets **13/13** Section 10 targets in [`bench/alien_os/alienhal_results.json`](../bench/alien_os/alienhal_results.json), including **4/4 `#1` Typed Alien-S S2 leaves** vs fair C11 `-O3` (`timepage_seqlock_ns` **1.41 vs 1.70 ns** symmetrically inlined, `nvme_4k_qd1_ns` **38.58 vs 46.96 ns**, `fdt_64k_us` **11.81 vs 12.79 us**, `acpi_walk_us` **0.30 vs 0.39 us**), native `-O2` `root14_ns` (**2.30 vs 2.43 ns** C11, varying timestamp range evaluated every iteration; `root5_ns`/`root24_ns` report `0.09 ns` under `-O2` loop folding while C11 disables inlining via `noipa` at `11.20`/`2.38 ns`, different call contracts), and bare-metal freestanding `T0` ELF64 footprints on both `x86-64-none` (`8,015 B` `.text`, `504 B` data, `136 B` stack) and `aarch64-none` (`9,772 B` `.text`, `512 B` data, `256 B` stack). (AlienFS meets **3/3 hosted Wasm32 gz9 footprint targets** in [`bench/alien_os/alienfs_results.json`](../bench/alien_os/alienfs_results.json): `T0 +11.7 KiB <= 12 KiB`, `T1 +118.5 KiB <= 128 KiB`, `T1-Enc +148.6 KiB <= 384 KiB`, alongside `302 B` / `244 B` Layer-1 4-root leaf ELFs in `make test-alienfs-footprint`, **5/5 S2 leaves `<= 1.00x` vs GCC `-O3`** with **40** Lean 4.36.0 proofs in `AlienFsS2Proofs.lean`, **10/10 Native & 10/10 Wasm32** latency targets, and **4/6** `speedup_vs_sqlite3` wins while trailing only cross-durability unhashed `:memory:` insert `1.76` vs `4.21 us` and volatile WAL read-mark `1.24` vs durable AOSB snapshot `2.50 us`.)
  - **V8 linear-memory bandwidth & call-contract boundaries on AlienOS Desktop ([`bench/alien_os/desktop_results.json`](../bench/alien_os/desktop_results.json)):** All native compositor and strip-verification benchmarks beat C11 `-O3` (`comp10_us` **10.65** vs `11.37 us`, `comp100_us` **160.06** vs `164.55 us`, `strip_us` **4.06** vs `4.11 us` via 32B-aligned `u8-vec` payloads, zero-peel AVX2 `vpxor+vptest`, `and-shl3` + `cmp-select` fusion, and branchless `draw-row-ow-str!__pwf`), and `alien_os_desktop.wasm` is **361.7 KiB** gz9 (`370,392 B`); in Wasm32 `comp100_us`, V8 `TypedArray.fill/set` (`159.03 us` p50 / `200.43 us` p99) and Wasm32 `memory.fill/copy` (`168.05 us` p50 / `171.70 us` p99) sit at the V8 linear-memory bandwidth boundary. (AlienOS Wireless **22/22 #1** and Verified Boot & Packages **5/5 matched-contract #1** are closed; inlined `bpk` `roots_5` runs **3.99 ns** after 1-const-diamond `br -> l.select` if-conversion vs `noinline,noipa` C `14.13 ns` / inlined constant-folded C `0.76 ns`.)
  - **Resolved (wireless cryptography, 8/8 = 100% `#1` vs maximally pre-bound OpenSSL 3.5.9):** In [`bench/alien_os/aliennet_wl_crypto_results.json`](../bench/alien_os/aliennet_wl_crypto_results.json) ([`lib/crypto_wl.aln`](../lib/crypto_wl.aln) + [`lib/crypto_wl_ecc.aln`](../lib/crypto_wl_ecc.aln), reproduced via [`bench/alien_os/run_wl_crypto_bench.aln`](../bench/alien_os/run_wl_crypto_bench.aln), **64/64** `lib/crypto_wl.aln` + **60/60** `lib/crypto_wl_ecc.aln` dual-ISA `--ct-check-all` PASS, **8/8** full SHA-256 byte-exact parity across all 5 interleaved ABBA rounds vs OpenSSL 3.5.9), pure Alien CT wins **8/8 #1**: `AES-128-CMAC` **0.13** vs `0.14 us` (**1.08x**), `AES-128-CCM*` (fused single-expand AES-NI CBC-MAC+CTR32BE + branchless CT output mask) **0.58** vs `0.69 us` (**1.19x**), `AES-256-KW` **2.93** vs `9.08 us` (**3.10x**), `HMAC-SHA-384` (pre-bound 128-byte midstate + fused inner/outer AVX-512VL) **0.43** vs `0.51 us` (**1.19x**), `P-256 ECDH` (5-bit odd-signed affine + `T_lo` BMI2/ADX + native x86-64 half-delta `safegcd`) **56.26** vs `57.21 us` (**1.02x**), `P-384 ECDH` **262.32** vs `418.93 us` (**1.60x**), `SAE-H2E G19 PT` **42.32** vs `81.31 us` (**1.92x**), and `SAE-H2E G20 PT` **148.89** vs `203.84 us` (**1.37x**).
  - **Resolved (AlienNet v3 HTTP/1.1 span parse, TLS 1.3 16K seal/bidir, QUIC v1 1-RTT & 1,220 B loopback, `bench/os_net/results.json`):** Flipped HTTP/1.1 span parse to **#1** (**2.93M ops/s**, **1.46x** `llhttp`), TLS 1.3 16 KiB seal/bidir to **#1** (**7,648.5 / 3,756.0 MiB/s**, **1.61x / 1.56x** OpenSSL 3.5.9 BIO), QUIC v1 1-RTT 1,200 B to **#1** (**1.452M ops/s** / **1,661.6 MiB/s**, **1.18x** OpenSSL 3.5.9 EVP with exact SHA-256 parity), and 1,220 B loopback to **#1** (**13.26M msg/s** vs C11 `13.21M` & Rust `12.58M`). Remaining **WIP (optimization in progress)**: AlienNet 64 B loopback (`11.82M msg/s`, **1.07x** Rust `11.04M`, `0.85x` vs C11 `13.89M`), AlienOS Net broker admit `net_broker_admit_s0_s1` ([`bench/alien_os/aliennet_results.json`](../bench/alien_os/aliennet_results.json), pure `-O2` `2,025.66 ns` vs C11 `822.54 ns` [`0.41x`] and Rust `1,049.08 ns` [`0.52x`]), AlienFS hosted native ELF `.text` footprint targets (`footprint.{t0,t1,t1_enc}.{target_met,target_text_met}: false` while Wasm32 gz9 targets are `3/3` met), and Capstone quiet-window re-capture ([`bench/alien_os/capstone/results.json`](../bench/alien_os/capstone/results.json), `quiet_window: false` on `host` and `cap_b4_pq`).
  - **Resolved (AlienOS Net Typed Alien-S S2 leaves, `bench/alien_os/aliennet_results.json`):** General-purpose S2 DBM BCE, AIR-L R8, and x86-64 leaf codegen passes closed all three previously `> 3%` trailing leaves (**7/9 `#1` vs C11, 8/9 `#1` vs Rust, 0 rows `> 3%` behind**): `os_net_zone_v6` **2.63 ns** vs Rust `2.73 ns` (**1.04x**) / C11 `3.06 ns` (**1.16x**), `l2l3_eth_build_pad_a33` **7.45 ns** vs C11 `8.21 ns` (**1.10x**) / Rust `7.87 ns` (**1.06x**), and `os_net_policy_validate` **137.15 ns** vs Rust `175.59 ns` (**1.28x**) and within `+0.8%` of C11 `136.05 ns` (`0.99x` near-tie, down from `+10.4%`); `os_net_zone_v4` (`2.97` vs `2.98 ns` Rust, `1.00x` near-tie; `1.03x` vs C11) and `os_net_tx_chunk_ok` (`6.62` vs `6.48 ns` C11, `+2.2%` near-tie; `1.08x` vs Rust `7.16 ns`; pure `-O2` `0.70 ns`) remain within 3%.
  - **Static zero-libc floor (architectural ceiling):** Dynamically linked C (`65.7 KB`) remains smaller than static zero-libc `mini_alien` (`302.4 KB` `-O1` / `315.3 KB` `-O2`; `hello` compiles to `148.1 KB` with `552 B` `.bss`).
- **Closed-source GPU libraries and separate-compilation boundaries:**
  - **Active WIP (Blackwell `sm_103`, [`results_msl_4xgb300_blackwell_oss.json`](../bench/ml/results_msl_4xgb300_blackwell_oss.json)):**
    - **1.28x** (`1.2813x`) raw and fast-NCCL-normalized geomean (`32/38` scored median wins, `30/38` separated wins, **0** step-time/throughput or default-VRAM Active WIP across scored serving `15/15`, collective `4/4`, default training `4/4` (`3/4` separated + `128K` overlapping), and unscored 2-CTA `E4M3 FP8` FA4 `1,854 TF` / `1.170x`).
    - Default-retain CP4 VRAM now beats PyTorch on all `4/4` training cells (`116.0/69.3/85.5/64.9` vs `175.4/69.9/88.8/66.6 GiB`) via compact zero-GEMM retention, lifetime-disjoint scratch aliasing, and budgeted `a1` layer consensus; explicit `ALIEN_ML_CP_AC=1` lowers VRAM further (`110.8/62.3/68.0/47.4 GiB`).
    - Microkernel tuning Active WIP: **3** separated PyTorch leads (`BF16` `4096^3` `0.998x` / `0.15 us`, `FP8` `8192^3` `0.989x` / `3.1 us`, `BF16` FA4 `S=2048` `0.996x` / `0.5 us`) plus `3` overlapping median deficits (`FP8 4096^3` `0.994x`, `FP8 8192x28672` `0.993x`, `BF16` FA4 `S=32768` `0.991x`).
    - FA4 diagnostic Active WIP (same-run log, outside committed JSON): ZigZag bwd estimates trail cuDNN by `+7.36 ms` (`243.99` vs `236.64 ms`) at `64K` and `+19.77 ms` (`475.19` vs `455.42 ms`) at `128K` (CP4 training wins); deficits on `2048` bwd, `8192 c=0`, `16384` fwd/`c=0` bwd, `32768` fwd.
  - **Active WIP (optimization in progress: `AlienServe`, `AlienFSM`, Hopper `sm_90a`, & 4xA100 live serving):**
    - [`AlienServe`](ALIEN-SERVE.md) leads tuned `vLLM 0.35.0` and `SGLang 1.0.0` on **17/18** workloads (**6/6** Llama-3.1 BF16 up to **2,762.2 tok/s** W3 `+18.1%`, **6/6** Qwen3-8B BF16 up to **2,697.1 tok/s** W3 `+7.6%`, **5/6** Llama-3.1 AWQ up to **2,806.9 tok/s** W3 `+16.2%`), **7.8x-14.6x** faster cold start (`6.03-9.45 s`), and **4.5x-7.0x** lower host RSS (`763-932 MB`); only **1/18** (`Llama-3.1-8B-AWQ` W4 `1,396.6` vs vLLM `1,421.0 tok/s`, `-1.7%`) remains `Active WIP (optimization in progress)`.
    - [`AlienFSM`](ALIEN-FSM.md) ([`bench/ml/fsm/results.json`](../bench/ml/fsm/results.json)) leads `xgrammar` (**3.5x-9.4x**), `llguidance` (**4.3x-187x**), and `outlines-core` with `0` measurable GPU decode overhead (`1.74-1.80 us` A100 CUDA Graph); native CPU fill (`0.221-0.521 us` at `V = 151,936`) trails the hand-tuned `clang++ 23` C++20 reference (`0.160-0.211 us`, `Active WIP (optimization in progress)`).
    - Hopper `sm_90a` trailing cells in [`bench/ml/results_msl_2xh100_sm90a_oss.json`](../bench/ml/results_msl_2xh100_sm90a_oss.json) (`0.898x-0.967x` FA3/grouped-GEMM/RMSNorm) remain open optimization targets.
    - 4xA100 `http_c32_saturated` ITL p99 (`107.66` vs SGLang `77.79 ms` `0.72x` on 70B; `109.88` vs `75.35 ms` `0.69x` on 235B) trades higher ITL p99 for `25.5x`/`14.9x` better `req_max_itl_p50` and `63x`/`36x` lower p99.9.
  - **Resolved (A100 Split-K Flash-Decoding, [`results_a100_m41_flash_decode.json`](../bench/ml/results_a100_m41_flash_decode.json)):**
    - **1.07x-1.94x** faster than PyTorch 2.8 FA2 SDPA CUDA Graph (**1.10x-3.17x** Eager, up to `1,497.8 GB/s`) across all **8/8** matched dense shapes, plus **1.07x-1.79x** CG across all **3/3** paged-KV shapes (`0` ties).
  - **Vendor & boundary ceilings:** Large `> 512 KB` collectives dispatch to NCCL on both stacks (`0.96x-1.06x`), `.xao` separate-compilation boundaries disable whole-program `raw-f64-v2`/`raw-mv` specialization, and preemptive `--acr` loop polls disable writable-versioned in-place SIMD map loops.
  - **Active WIP (`ml_mobile`, [`real_model_m4pro_vm_measurements.json`](../bench/ml_mobile/real_model_m4pro_vm_measurements.json)):** Single-trial diagnostic VM capture (`VirtualMac2,1`, non-headline, compared against a prior shared-VM `llama.cpp` baseline): CPU `qwen2.5-0.5b-q8.ampk` leads on decode (`115.0`/`314.5`/`377.7` vs `112.3`/`265.2`/`289.1 tok/s` at 1/4/8T) and 8T prefill (`2,597.9` vs `2,567.0 tok/s`) while 1T/4T prefill (`347.1`/`1,307.5` vs `402.6`/`1,410.4 tok/s`) remain **WIP**; `llama-3.2-1b-q4km.ampk` leads prefill (`117.3`/`431.4`/`840.9` vs `113.3`/`413.1`/`769.8 tok/s`) and 8T decode (`216.3` vs `197.6 tok/s`), sits at `0.8%` parity on 4T decode (`134.8` vs `133.7 tok/s`), and remains **WIP** on 1T decode (`37.5` vs `42.5 tok/s`).
- **Hardware and audit milestones still pending:**
  - Physical SPI-NOR, discrete hardware TPM 2.0, Cortex-M33, physical iOS/Android `ml_mobile` AMPK comparisons against `llama.cpp`/MLX, multi-node IB RDMA, and independent external cryptographic/FIPS audits remain open workstreams.
