# AIR: the ALIEN Intermediate Representation

Status: **implemented on `main`** (spec v0.4 + M0–M5b and M6 legacy-free `air-m4b` self-host, x86-64 AIR W^X JIT, AArch64 NEON SIMD, 100% M4b x86-64 runtime templates, `XAO7`/`XSG8` linking, and zero legacy call-graph edges landed through 2026-12-03; see Section 13 and [Internals: AIR Retirement Plan](internals.md#air-retirement-plan-airmd-milestone-m6) for remaining Phase C tool retargeting and default flip).
Spec history: v0.2–v0.4 fold in four design reviews (Appendix C).

AIR is a fresh, target-neutral IR between the ALIEN front
end and machine code. It is designed from first principles
for ALIEN (immutable, pure-by-default, tagged values,
precise copying GC, guaranteed tail calls, actors), and it
deliberately **keeps the ideas that made the x86-64 backend
fast**, re-expressed so every target gets them.

Targets in scope: `x86-64-linux` (parity with today),
`aarch64-linux` (first new target). The design must make a
third target (e.g. `riscv64-linux`) a "backend kit" job.

---

## 0. Why, in one page

Historically, the legacy "IR" in [`src/xa_ir_asm.aln`](../src/xa_ir_asm.aln) is x86-64 itself:
139 original opcodes (since expanded to `0..176` with R5, SHA-NI, scalar FMA,
and AIR SIMD extensions) that map 1:1 to x86 encodings, physical
registers, 2-address form, flags + `jcc`, `gs:` TLS. The legacy
front end emits raw opcode numbers (`(list 2 10 4 0)`) and
the legacy runtime is ~27K hand-written x86 instructions.

The `arm64` branch (77 commits, ~3.4K lines + 109 tests)
shows the cost of porting without an IR: it re-implements
typing, control flow, GC rooting and primitives per target,
covers only a single-file, single-threaded subset (no
closures, actors, floats, bignums, maps, modules, `-O2`,
Lean), and keeps drifting from `main`.

With AIR, a target only supplies: encoder, instruction
selection rules, register file + ABI, object format,
syscall table, TLS/atomics mapping (~3–8K lines). Front
end, optimizer, runtime logic, GC and proofs are shared.

---

## 1. Design principles

1. **ALIEN is functional, so SSA is free.** User code has
   no `setq`/`defvar`/`while`: `let` is an SSA value, an
   `if` join is a block parameter, a self tail call is a
   jump to the loop header. The one compiler-internal
   mutable macro ([`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes), which expands to
   `__xa_setq`/`__xa_while`) is rewritten to a tail-
   recursive loop before AIR (§3.3), so no mem2reg is
   needed; captured/boxed locals stay cells, and
   non-local exits ([`catch-return`](language-guide.md#conditionals-branching--non-local-return-catch-return)/[`return-val`](language-guide.md#conditionals-branching--non-local-return-catch-return), [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15))
   are modelled explicitly (§3.3, §5.6).
2. **One IR, two levels.** `H` ops speak ALIEN semantics
   ([`cons`](api-reference.md#pairs--lists-15), generic `+`, checked [`car`](api-reference.md#pairs--lists-15)); `L` ops speak
   portable machine words (`load`, `add.ovf`, `alloc`).
   Same data structure, verifier, printer, interpreter.
3. **The data model is part of the IR.** Tags, header
   word and GC protocol are fixed by this spec, not by a
   backend (they are already target-neutral; §4).
4. **Nothing implicit.** Traps, effects, safepoints,
   memory ordering, overflow, shift, division and
   conversion semantics are explicit and fully defined.
   No target behaviour leaks (§5.3).
5. **Facts travel with values, pinned to their proofs.**
   Type/range/uniqueness facts live on SSA values so guard
   elision, BCE, unboxing and FBIP are IR passes. A fact
   can never move above the check that justifies it (§4.2).
6. **Backends are small and declarative.** Isel is
   S-expr rewrite tables producing MIR with explicit
   register constraints; constraint-driven MIR register
   allocation, frame layout and spilling are shared (§7.3).
7. **Stage-0 friendly.** Build-once vectors, persistent
   side tables, worklists instead of recursion,
   deterministic order (Stage-2 == Stage-3 must hold).
8. **One Reader.** The text form is plain S-expressions
   read by the builtin [`parse-lisp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15).

---

## 2. Pipeline

```
 .aln source
   │  macros, xa_opt (e-graph), caps, uniqueness,
   │  Lean extract, xa_verify, AST -O2 rewrites
   ▼            (all unchanged, source level)
 AST ──lower──▶ AIR-H ──H passes──▶ AIR-H'
   (incl. --trace/--profile)         │ legalize
  Alien-S runtime routines ──────▶ AIR-L ──L passes
                                     │
             ┌───────────────────────┤ per target
             ▼                       ▼
        x64 isel (vreg MIR)     a64 isel (vreg MIR)
        shared MIR regalloc     shared MIR regalloc
        x64 MIR (pregs)         a64 MIR (pregs)
        peephole/relax          far-branch widen
        encode                  encode
        ELF/XAO/JIT             ELF/XAO/JIT
```

- Source-level layers stay where they are: the Lean model
  and [`xa_verify`](../tools/xa_verify.aln) are about **source** semantics; the
  caps/uniqueness checkers already work on the AST.
- Phase 1 keeps the AST `-O2` rewriter
  ([`xa-o2-transform-mod`](../src/xa_comp_analysis.aln#L29352)) in front of AIR.
- `--trace <fn|*>` and `--profile`/`--profile-json` run
  as an H-level instrumentation pass before lowering
  (`--trace` disables leaf frames, exact-MV and inlining;
  `--profile` wraps all exits using `l.cycles`: `rdtsc`
  on x64, fixed-frequency `cntvct_el0` ticks on A64).
- **Interprocedural facts are computed once, before the
  parallel split** (effects, safepoints, `call.u`
  legality, rep signatures, IPA BCE). Per-function
  lowering, opt, isel and allocation then run in today's
  deterministic 4-chunk [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency) codegen with per-
  function value/label ids.
- **Separate compilation (`.xao2`/`XAO7`).** External
  module calls default conservatively to `may-safepoint`,
  `div`, `trap`, `write` unless verified summaries
  (`noalloc`/`total`/`$u`/`$f64`) are exported in
  `XIF`/`XAO`. `XAO7` (with `BTBL` backtrace tables) and caches
  (`XSG8`/`XIF1`/`XPL2`) carry an explicit target-arch tag so
  x64 and a64 artifacts can never be mixed.
- Typed Alien-S for portable runtime leaf routines expands to `routine`
  forms before AIR-L lowering; see [Typed Alien-S](ALIEN-S.md). On x86-64
  `air-m4b`, all 835/835 portable runtime routines (including Typed Alien-S
  leaves) are preassembled into [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) via
  `make air-m4b-templates`; per-target AArch64 pre-lowered tables remain
  a future optimization, and the legacy x86 `make lowered` path is unchanged.

---

## 3. Structure and text form

### 3.1 Module, function, block

```lisp
(func sum-list ((xs val) (acc val)) -> (val)
  (attrs (effects alloc trap div) (caps))
  (block entry ((xs val) (acc val))
    (= c (h.null? xs))
    (br c done step))
  (block done ()
    (ret acc))
  (block step ()
    (= p  (h.refine xs (kind pair)))  ; pinned here
    (= tl (h.cdr p))                  ; no check left
    (= hd (h.car p))
    (= s  (h.add acc hd))             ; generic +
    (jump entry tl s)))
```

(`null?` false ⇒ pair or other; this example assumes the
type inference proved `xs` is a list.)

- A function is a list of basic blocks; the first is the
  entry and its parameters are the function parameters.
- Each block has typed parameters (no phi nodes),
  straight-line instructions, one terminator.
- Instruction: `(= DST (OP ARG...))`, multi-result
  `(= (D1 D2) (OP ...))`, or `(OP ...)` with no result.
- Immediates: `(i 42)`, `(f #x3ff0000000000000)`,
  `nil`, `t`, `(data LABEL)`. Heap constants (`(sym
  foo)`, `(str "s")`, quoted data) are allowed as code
  immediates **only** when they live in static/perm
  memory; otherwise they are loaded from a scanned module
  root (JIT symbols can move or be swept).
- Block attrs: `(cold)`, `(loop-header)`, `(handler)`.
- Optional `(src ID)` on any instruction maps back to the
  source form (errors, opt certs, contracts).

### 3.2 In-memory representation (Stage-0)

- [`vec-set`](api-reference.md#flat-vectors--vec--fixed-arity-tuples-tuple-t1-t2-) copies in [`stage0_vm.c`](../bootstrap/stage0_vm.c) and is only in-place
  natively under FBIP, so AIR **never updates vectors per
  instruction**. Each pass builds new instruction vectors
  once (from lists) and keeps mutable-looking state in
  persistent side tables (AVL/HAMT, as the compiler does
  today).
- Values are dense per-function fixnum ids with a side
  table `id -> (type facts def-site)`.
- Passes are worklist loops; no non-tail recursion.
- All iteration is in id/block order, never hash order.
- M1 gate: a measured prototype of lowering + liveness +
  linear scan on the compiler's own largest functions,
  under both the native compiler and [`stage0_vm.c`](../bootstrap/stage0_vm.c).

### 3.3 SSA construction

- `let`, `if`, `cond`, `case`, `and`/`or`, self tail
  calls: direct (values, block params, loop jumps).
- **Internal mutable locals eliminated before AIR:**
  [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes) is rewritten to expand into a plain
  tail-recursive loop rather than `__xa_setq`/`__xa_while`,
  so AIR needs **no mem2reg pass**. Captured/boxed locals
  stay heap cells.
- **Non-local exits:** [`catch-return`](language-guide.md#conditionals-branching--non-local-return-catch-return)/[`return-val`](language-guide.md#conditionals-branching--non-local-return-catch-return) is
  **dynamically scoped across functions** (and forwards
  multiple values, §5.6). Inside a lexically enclosing
  `h.catch` region, every call and every `h.catch-ret`
  has an abnormal edge to that region's handler block,
  and calls in the region are **not** tail calls (as
  [`xa-catch-sub-tail`](../src/xa_comp_expr.aln#L4143) already enforces). An unenclosed
  `h.catch-ret` (in a helper function) is a `noreturn`
  terminator that unwinds dynamically via TC `catch-top`.
  [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) is a `call.rt` that takes a thunk (§5.6).

---

## 4. Value model (fixed by the spec)

Kept from x86 unchanged; every target uses it.

| Tag | Meaning |
|---|---|
| 0 | fixnum `n<<3` (61-bit) |
| 1 | pair |
| 2 | string |
| 3 | symbol (`t` = interned) |
| 4 | closure |
| 5 | boxed other (kind) |
| 6 | BigInt |
| 7 | immediate (`nil`=7) |

- **Heap pointer** = address + tag. Fields use tag-folded
  displacements: `car = [p+7]`, `cdr = [p+15]`,
  `header = [v-5]`, `vec[i] = [v+11+8i]`. AIR exposes
  these as `(l.load T base OFF)` / `(l.loadx ...)` where
  `base` is a `val`. Backends lower them to their native
  addressing modes:
  - **x86-64**: folds directly into ModRM/SIB
    (`[p+7]`, `[v-5]`, `[v+11+8i]`).
  - **aarch64**: scaled `ldr` only accepts non-negative
    multiples of 8, so small tagged offsets (`-256..+255`)
    use unscaled **`ldur`/`stur`**, offsets `>255` untag
    (`sub tmp, v, #tag`) then scaled `ldr`, and indexed
    `l.loadx` adds the displacement first
    (`add tmp, v, #11; ldr d, [tmp, i, lsl #3]`).
    AArch64 atomics take `[Xn]` only (zero offset).
- **Header word** = `size<<8 | kind`, kind a multiple of
  8 (Appendix A).
- **Forwarding**: header replaced by the new tagged
  pointer; `header & 7 != 0` means forwarded.
- **Generations and freezing by address range**: nursery,
  old, perm (frozen constants, symbols) and static data
  are told apart by address, so headers have no GC bits.
- A word is **GC-safe** if its tag is 0 or 7, or it is a
  valid tagged pointer, or it points outside every heap.
  (Verified: [`rt_gc_copy`](../src/xa_air_rt.aln#L3521) and [`rt_rem_slot`](../src/xa_air_rt_w1_sys.aln#L559) both skip
  tags 0 and 7.)

### 4.1 AIR representation types

| Type | Meaning |
|---|---|
| `val` | tagged word, GC-traced |
| `i64` `i32` `i16` `i8` | raw integers |
| `f64` `f32` | raw floats |
| `ptr` | raw address, untraced |
| `b1` | condition |
| `(v T N)` | SIMD vector |

- `val` is the only traced type and is always GC-safe.
- `ptr` covers interior/derived pointers, mmap memory,
  stack addresses and code. **Rule P1:** a `ptr` derived
  from a `val` (or from `l.alloc`) must not be live across
  a safepoint (§6.1). The verifier enforces it (this is
  the bug class Alien-S leaves "NOT checked").
- Raw values must never be stored where the GC scans
  (GC slots, root registers, scanned TC areas).
- `b1` is produced by compares and consumed by `br`,
  `select`, `l.zext`; backends fuse compare + branch.
- `i8/i16/i32` appear at loads/stores and in a few
  32-bit ops (`rotr32`, `bswap32` for SHA-256); general
  arithmetic is on `i64`.

### 4.2 Facts

| Fact | Dyn-checkable | Used by |
|---|---|---|
| `(kind K)` `(tag T)` | yes | guard elision |
| `fix` | yes | inline fx ops |
| `(range LO HI)` | yes | BCE, ovf |
| `(len-of V)` | yes | BCE |
| `nonzero` | yes | div check |
| `immutable` | no | load CSE |
| `unique` | no | FBIP reuse |
| `young` | no | barrier skip |
| `noescape` | no | SRA |

Rules:

- **Pinned refinement.** Flow-sensitive facts are
  introduced only by `(= x1 (h.refine x F))` placed at
  the start of the successor block of the justifying
  check edge. `h.refine` is **pinned**: no pass may move
  it out of that block. Every op whose safety depends on
  the fact takes `x1` (not `x`) as operand, so data
  dependence keeps it below the check. LICM may hoist a
  fact-dependent op only together with a hoistable copy
  of its check.
- **`young`** means "allocated in this function by a
  constant-size `l.alloc` ≤ `YOUNG_MAX` (32 KiB, half
  the 64 KiB minimum nursery; the runtime asserts
  `nursery-size >= 65536` on every thread kind: main,
  actor, and pool scratch heaps, so `nursery_size/2`
  never falls below `YOUNG_MAX`), with no safepoint and
  no arena boundary since". Coalescing keeps the merged
  size ≤ `YOUNG_MAX` or drops `young`. Every safepoint
  and arena enter/exit kills it (minor GC promotes all
  survivors; large allocs go to old gen). The verifier
  recomputes it; it is never imported.
- **`unique`** (from `!T` and the AST `lintbl` analyses)
  permits *attempting* reuse only: the reuse op still
  performs today's dynamic floor check (object above
  max(nursery start, arena floor), clamped by [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)),
  falling back to a copy. Never granted to constants,
  static or perm objects.
- **`immutable`** makes field loads (`l.load.imm`)
  CSE-able across ordinary writes (§5.5). Because ALIEN
  values are immutable except at FBIP reuse, AIR needs no
  alias analysis to keep this sound: **every** reuse op
  and **every** call passing a `!T` argument is a hard
  scheduling barrier for all `l.load.imm` (no `l.load.imm`
  may move below any consuming op). Objects allocated
  from `h.const`/perm are always `immutable`.
- Every fact producer is justified by a dominating check,
  a type rule, or an imported AST proof, and is a
  review target.

---

## 5. Operations

### 5.1 AIR-H (ALIEN semantics)

Constants and checks:

| Op | Notes |
|---|---|
| `h.const` | literal / quoted data |
| `h.is K x` | tag/kind test → `b1` |
| `h.check K x` | → refined x, or trap |
| `h.refine x F` | pinned fact (§4.2) |

Numbers:

| Op | Notes |
|---|---|
| `h.add/sub/mul` | generic, BigInt promote |
| `h.div/mod` | floored, trap `div0` |
| `h.fx.add/sub/mul` | wrap at 61 bits |
| `h.fx.and/or/xor` | fixnum bitwise |
| `h.fx.shl/shr` | count mod 64 |
| `h.lt/le/eq/...` | numeric compare |
| `h.f64.box/unbox` | rep change |

Data (each has a defined trap set):

| Op | Notes |
|---|---|
| `h.cons/car/cdr` | checked access |
| `h.vec.new/ref/len` | bounds-checked |
| `h.vec.set` | copy, or reuse (§4.2) |
| `h.str.len/byte/cat` | byte strings |
| `h.map.get/put` | HAMT (root probe inline) |
| `h.struct.new/get` | incl. raw f64/i64 |
| `h.clo.new` | closure + captures |
| `h.eq` / `h.equal` | identity / structural |

Reuse ops (`h.vec.set` with reuse, `h.map.put` reuse,
FBIP reverse) **consume** their input: the verifier
rejects any use of the input value after the op, and the
op has a `write` effect on that object.

Calls and control (H and L share these):

| Op | Notes |
|---|---|
| `call F args` | multi-result |
| `call.u F args` | unchecked `$u` entry |
| `call.clo c args` | closure call |
| `call.rt R args` | runtime ABI call |
| `tailcall*` | guaranteed, terminator |
| `h.mv.call` | dynamic-arity values |
| `h.catch` / `h.catch-ret` | [`catch-return`](language-guide.md#conditionals-branching--non-local-return-catch-return) region |
| `h.case` | dense/symbol switch |
| `h.fuel` | sandbox fuel tick |

Everything else (actors, [`par-let`](api-reference.md#zero-capability-pure-concurrency), [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), arenas,
[`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), I/O, [`sha256`](api-reference.md#6-cryptography-2)) is `call.rt` to a runtime
routine with an ABI descriptor (§7.4) and an effect mask.

### 5.2 AIR-L (portable machine)

Integer (all on `i64` unless typed):

| Op | Notes |
|---|---|
| `l.add/sub/mul` | wrapping |
| `l.add/sub/mul.ovf` | → `(res b1)` |
| `l.add.c/sub.c` | unsigned carry |
| `l.and/or/xor/not/neg` | |
| `l.shl/shr/sar` | count mod 64 |
| `l.sdiv/udiv/srem/urem` | §5.3 |
| `l.mulh/umulh` | high half |
| `l.eq/ne/lt/le/...` | signed + `ult` etc. |
| `l.select c a b` | branchless |
| `l.zext/sext/trunc` | width change |

Memory:

| Op | Notes |
|---|---|
| `l.load T b OFF` | `b` is `val` or `ptr` |
| `l.load.imm T b OFF` | immutable field |
| `l.load.vol T b OFF` | never merged/hoisted |
| `l.store T b OFF v` | plain store |
| `l.loadx/storex` | `b + i*scale` |
| `l.store.wb o OFF v` | barrier store (§6.4) |
| `l.alloc N HDR` | bump + header (§6.3) |
| `l.alloc.fill N HDR v` | pre-filled |
| `l.tag p T` | `ptr` → `val` |
| `l.addr v` | `val` → `ptr` (P1) |
| `l.memcpy/memset` | |
| `l.tc.load/store S` | thread ctx slot |

Atomics (§8): `l.load.acq`, `l.load.sc`, `l.store.rel`,
`l.store.sc`, `l.cas`, `l.xchg`, `l.xadd` (each with an
ordering), `l.fence`, `l.spin-hint`.

Floats: `l.fadd/fsub/fmul/fdiv/fsqrt/fma/fcmp`,
`l.cvt.*` (i64↔f64, f32↔f64), `l.bitcast`.

Bits and CPU: `l.popcnt/clz/ctz/bswap/rotr32`,
`l.cycles`, `l.cpu.has FEATURE`, `l.sys NAME args`.

SIMD (optional, legalized): `v.load/store/add/mul/fma/
broadcast/cmpeq/movemask/reduce` over `(v T N)`, split
to the widest supported width or scalar loops; feature
variants via `l.cpu.has` dispatch (§7.6).

Terminators: `jump B args`, `br c B1 B2`,
`switch v (k B)... default`, `ret vals`, `tailcall*`,
`trap KIND`, `unreachable`.

### 5.3 Defined semantics (no target leakage)

| Case | AIR result |
|---|---|
| shift count | masked mod 64 |
| `fx` ops | wrap at 61 bits |
| `sdiv x 0` | trap `div0` |
| `sdiv MIN -1` | MIN (srem 0) |
| f64→i64 NaN/range | MIN |
| `clz/ctz 0` | 64 |
| `fma` | always fused |
| unaligned plain | allowed |
| unaligned atomic | forbidden |

- `l.add.ovf` = signed overflow (x86 `jo`, A64 `adds`
  + `b.vs`). A64 has no multiply overflow flag:
  `mul.ovf` = `mul` + `smulh` + compare with `asr #63`.
  Unsigned carry: `l.add.c`/`l.sub.c` (A64's inverted
  borrow is the backend's job).
- Division: distinguish the three layers cleanly:
  - `h.div` (generic): promotes `-2^60 / -1` (`2^60`,
    exceeds 61-bit fixnum) to BigInt ([`rt_div2`](../src/xa_air_rt_w1_num.aln#L834));
  - `h.fx.div`: floored 61-bit fixnum division, wraps at
    61 bits (`-2^60 / -1` wraps to `-2^60`);
  - `l.sdiv` (raw `i64`): `MIN / -1 -> MIN` (`srem 0`).
    x86 must guard `MIN/-1` (`idiv` faults); A64 must
    guard `0` (`sdiv` returns 0). `nonzero` and range
    facts remove the guards.
- f64→i64 `MIN` matches x86 `cvttsd2si`, which returns
  `INT64_MIN` for `NaN`, `±Inf`, `>= 2^63` and `< -2^63`.
  [`rt_b_int`](../src/xa_air_rt_w1_num.aln#L1335) ([`src/xa_rt_num.aln`](../src/xa_rt_num.aln)) relies on `INT64_MIN`
  as the overflow sentinel to promote large floats to
  BigInt, so A64 (`fcvtzs` gives `0` on `NaN` and
  `INT64_MAX` on `>= 2^63`) MUST remap both `NaN` and
  `>= 2^63` to `INT64_MIN`. `clz/ctz 0 = 64` matches A64
  `clz` and x86 `lzcnt`/`tzcnt`; x86 without them
  (`bsr`/`bsf`) gets a zero fixup. `fma` without FMA3
  uses a correctly-rounded software fallback.
- Floats are IEEE-754, round-to-nearest. The sign of a
  default NaN differs by target and is observable only
  via `l.bitcast`. Printing canonicalises NaN, and
  bitcast of computed NaNs is excluded from cross-target
  differential tests.
- Atomics and shared words must be naturally aligned
  (A64 `ldar`/`cas` fault; x86 split-lock `#AC`).
- Loads/stores to `val` bases must stay within the
  object (the verifier checks constant offsets against
  known kinds).
- The Lean model's [`aFxDiv`](../tools/xa_lean.aln#L3364) returns 0 for `b = 0`, while
  AIR traps. This is consistent with Lean's partial-
  correctness policy (a trap produces no result), and is
  documented as intentional.

### 5.4 Traps

- Kinds: `type`, `bounds`, `div0`, `arity`, `overflow`,
  `cap`, `stack`, `fuel`, `oom`, `user`.
- `h.check`, checked data ops and divisions have an
  implicit edge to a **trap stub**. In AIR-L these become
  `(br c trap-block ok)` with `(cold)` trap blocks ending
  in `(trap KIND args)`, lowered to the `rt_err_*` stubs
  (x86 keeps today's direct `jcc` into register-specific
  stubs like `rt_err_*_r7`).
- A trap may be deleted only by proving it cannot fire.
  Two different traps may not be reordered, and side
  effects may not move across a trap.
- Every non-tail call (including frameless `$f64`
  functions, which emit [`xa-emit-prologue-stack-guard`](../src/xa_comp_mod.aln#L615))
  may trap `stack` (prologue check against `stack-limit`).

### 5.5 Effects and memory ordering

| Effect | Meaning |
|---|---|
| `read` / `write` | mutable memory |
| `alloc` | allocates |
| `move` | may move/free objects |
| `hp` | writes hp/hl/floor |
| `trap` | may raise |
| `div` | may not terminate |
| `sync` | atomic / fence |
| `noreturn` | never returns |
| `caps MASK` | §5.6 |

- Function effects are the union over the body plus
  callees (call-graph fixpoint, computed before the
  parallel split).
- **Memory order.** All ops with `read`, `write`,
  `sync`, `alloc`, `move` or `hp`, plus all calls, are
  ordered by an implicit memory token in each block
  (MemorySSA-lite). `l.load` may be merged with an
  earlier load only if no ordered op that may write sits
  between them. `l.tc.load` is never merged across a
  call. `l.load.imm` (fields of `immutable` objects) is
  free of the token. `l.load.vol` is never merged or
  hoisted (spin loops, futex words).
- **DCE** needs ¬write ∧ ¬trap ∧ ¬sync ∧ ¬div. A call
  is removable only if the callee is proven total (reuse
  the AST total-function certificates).
- **CSE/GVN** needs ¬write ∧ ¬alloc ∧ ¬sync ∧ ¬move,
  plus the memory rule above. Allocations are never
  merged (identity, `unique`).
- **LICM** needs the CSE conditions plus: the op cannot
  trap (or its check is hoisted with it), and it is not
  `alloc`. Moving an allocation for any reason drops
  `unique` and `young`.
- **Allocation coalescing** may not cross `move`, `hp`,
  `trap` (a coalesced bump could trip sandbox
  `mem_budget` before an earlier trap), or a safepoint.

### 5.6 Capabilities, try, fuel

- Caps: `io fs-ro fs-rw net exec actors jit try dyn`,
  using today's lattice (`fs` = `fs-ro|fs-rw`, and
  `fs-rw` grants `fs-ro`; [`xa-cap-allowed-p`](../src/xa_comp_analysis.aln#L13123)), not a
  plain bit subset. `dyn` attaches to effectful indirect
  calls.
- Caps stay attached to `call.rt`/`l.sys` even after a
  portable runtime body is inlined. Runtime code is an
  explicitly privileged module.
- The AIR verifier re-checks caps containment after
  optimization **in addition to** the source checkers
  ([`xa-check-fn-caps-mod`](../src/xa_comp_analysis.aln#L32087), [`xa-check-caps-mod`](../src/xa_comp_analysis.aln#L13327)) and the
  runtime mask at TC `caps-mask`. A violation reports
  the `(src ID)` location as a normal compile error.
- [`catch-return`](language-guide.md#conditionals-branching--non-local-return-catch-return)/[`return-val`](language-guide.md#conditionals-branching--non-local-return-catch-return): dynamically scoped across
  functions. `h.catch` opens a region whose handler is
  entered from abnormal edges (§3.3): every call in the
  region and any enclosed `h.catch-ret`. An unenclosed
  `h.catch-ret` is a `noreturn` terminator that jumps to
  [`rt_unwind_return`](../src/xa_rt_prims.aln#L5532) via TC `catch-top`. The handler edge
  is a safepoint with `move` + `hp` effects, because
  unwinding also unwinds arenas ([`rt_arena_unwind_to`](../src/xa_air_rt_w1_sys.aln#L615)).
  Both `h.catch` and `h.catch-ret` forward **multiple
  values** (`h.catch-ret` rewrites `mv-marker` to the
  target record's `sp`, and a tail-position `h.catch`
  adjusts `mv-marker` to the caller's post-return `sp`,
  matching [`xa-cg-catch-finish`](../src/xa_comp_expr.aln#L4146)).
- At region entry the `h.catch` frame saves **every
  callee-saved register** (root registers into GC slots,
  `rawsave`/`fpsave` into the raw area) and restores them
  on the handler edge. Unwound callees may have clobbered
  them without running their epilogues. (x86 does this
  today for `rbx/r14/r15`.) Values live into the handler
  are spilled the same way: `val`s to GC slots, raw and
  float values to the raw area.
- `hp`/`hl` are never restored from the catch record;
  the sandbox unwinder restores the lowered `hl`.
- The runtime `caps-mask` check is a plain bit subset
  (`and; cmp`; `fs-rw` does not include `fs-ro`). That is
  stricter than the static lattice, not a hole, so the
  two checks are not interchangeable.
- [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) is `call.rt` [`rt_b_xa_try`](../src/xa_rt_gc_io.aln#L11757) with a thunk. It
  saves and restores its TC slots, the JIT state and the
  FBIP floor clamp, and catches runtime traps. On A64,
  `rt_b_xa_try` and [`rt_sb_unwind_common`](../src/xa_rt_gc_io.aln#L10953) must save and
  restore `rawsave` (`x23–x25`) and `fpsave` (`d8–d15`)
  in the frame's raw area alongside the 4 root registers
  in GC slots. Effects: `hp`, `move`, `try` cap.
- **Fuel & pre-fuel compile DoS:** in sandbox compiles,
  H lowering inserts `h.fuel` at every function entry and
  loop back edge; loop passes (unroll, TCO→loop, inlining)
  must keep the per-iteration charge identically at `-O1`
  and `-O2`. Because [`xa-jit-compile-sandbox`](../src/xa_comp_mod.aln#L3711) runs
  **before fuel applies**, sandbox mode caps AIR basic
  blocks, SSA values and liveness iterations (or uses a
  guaranteed `O(N)` single-pass local allocator and skips
  fixpoint passes) so hostile 10K-element CFGs cannot
  cause super-linear compile-time DoS.

---

## 6. GC model

### 6.1 Safepoints

- **A safepoint is any op that may move or free objects
  or write hp/hl**: `l.alloc` slow paths, calls to
  routines that may GC, arena exit ([`rt_arena_exit`](../src/xa_air_rt_w1_sys.aln#L1194)
  evacuates and resets `r12` without calling [`rt_gc`](../src/xa_rt_gc_io.aln#L944)),
  [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) and sandbox entry/exit.
- **Arena exit** takes **all** result values
  `(v0..vk -> v0'..vk')`: it evacuates every result (or
  skips arena reset when `k > 1`, without relying on the
  dynamic `mv-marker`, so static exact-MV works inside
  [`with-arena`](language-guide.md#scoped-pure-bump-arenas-with-arena)). It kills every other `val` defined
  inside the arena region, and no load (including
  token-free `l.load.imm`) may move across an arena exit
  or unwind edge.
- **Arena-exit scrubbing rule (mandatory):** killing an
  SSA value stops user reads but does NOT stop a later GC
  from scanning stale pointers left in dead GC slots or
  root registers after `hp` is rewound. Right before
  [`rt_arena_exit`](../src/xa_air_rt_w1_sys.aln#L1194), frame/RA lowering MUST write `nil`
  (`7`) to every GC slot and root register that may hold
  a dead arena value (matching today's
  [`xa-cg-arena-clear-slots`](../src/xa_comp_expr.aln#L923) + [`xa-cg-arena-clear-regs`](../src/xa_comp_expr.aln#L929)).
- No asynchronous safepoints: actors are kernel threads
  with private heaps, and nothing preempts mid-function.
- **Two call-graph summaries** (fixpoint before parallel
  split):
  1. *Frame-live safepoint* (non-tail calls + allocs +
     arena exit): decides whether this function needs a
     counted frame. Pure tail-dispatchers stay `noalloc`.
  2. *Total callee effects* (includes tail-callees):
     consumed by callers of this function.
  Hand-written runtime routines keep declared ABI claims
  (machine-checked as today) until ported; external
  `.xao` calls default conservatively (§2).

### 6.2 Roots: the counted-slot frame protocol

Kept from x86, because it is precise **without stack
maps** and the GC walker is tiny:

- A GC-visible frame has a frame-pointer link, a header
  word `N` at `[fp-8]`, then `N` GC slots
  (`[fp-8(k+1)]`), then an unscanned raw area. Slots
  start as `nil`.
- The GC walks the frame-pointer chain from [`rt_gc`](../src/xa_rt_gc_io.aln#L944)'s
  caller to `fp = 0` and scans each frame's `N` slots.
- **R1:** at a safepoint, every live `val` is in a GC
  slot or a **root register**, never in scratch.
- **R2:** GC slots and root registers always hold
  GC-safe words.
- **R3:** after a safepoint, `val`s are reloaded from
  their slots, since objects move.
- **R4 (root-register save rule):** a frame that writes
  a root register saves the caller's value into one of
  its **GC slots** and restores it from that slot in the
  epilogue, so a GC updates it. x86 does this today
  (slots 1–3 = `rbx/r14/r15`). A64 needs 4 slots and must
  **not** use AAPCS `stp` into the raw area. Routines
  that call [`rt_gc`](../src/xa_rt_gc_io.aln#L944) save every root register this way.
  Frameless functions never write root registers.
- Raw values live across a safepoint go to the raw area
  or to `rawsave`/`fpsave` registers, never GC slots.
- A function with no safepoint gets no counted frame
  (today's `noalloc` and leaf frames, now derived). Such
  a frame may save root registers in its raw area, since
  no GC can run while it is live. Every frame that links
  `fp` must have a valid `N` (including `(impl ...)`
  bodies).

The register allocator and frame builder implement R1–R4;
the front end never thinks about them.

### 6.3 Allocation

- `(= p (l.alloc N HDR))` bumps `hp` by `N`, compares
  against the pinned `hl` (never a TC slot: the sandbox
  lowers `hl`), takes a cold slow path ([`rt_alloc`](../src/xa_air_rt.aln#L3488), a
  safepoint) on overflow, writes the header, and returns
  a `ptr`.
- The object is initialised by plain stores and tagged
  with `l.tag` **before the next safepoint** (P1), and
  every `val` field must hold a GC-safe word by then
  (otherwise use `l.alloc.fill`); the verifier checks
  both. The initialising stores may skip the barrier only
  if `p` is `young` (constant `N` ≤ `YOUNG_MAX`); a
  large or variable-size allocation may come from old
  gen, so it uses `l.alloc.fill` and `l.store.wb` for
  `val` fields.
- `l.alloc.fill N HDR v`: because `v` is a `val` stored
  into the new object *after* the allocation slow path,
  `v` must survive GC. Either lower `l.alloc.fill` to
  `call.rt rt_alloc_fill(N, HDR, v)` (callee roots `v` in
  its own GC slot) or expand it in AIR-L before RA so `v`
  is explicitly live across the slow-path safepoint and
  reloaded before the fill loop.
- `hp`/`hl` are pinned registers on every target (x86
  `r12`/`r13`), so the fast path is 3–5 instructions.
- **Cold-safepoint `l.alloc` (x86-64)**: plain `l.alloc`
  carries MIR flag `256` (`cold-safepoint`). Its inline
  bump fast path clobbers only `rax`/`rcx` (`r11` stays
  reserved), keeping other caller-saved registers live
  across allocations on the hot path. The out-of-line
  [`rt_alloc`](../src/xa_air_rt.aln#L3488) slow path saves every caller-saved register
  live across the safepoint into RA-planned save slots
  ([`xa-air-ra-res-save-plan`](../src/xa_air_ra.aln#L3374): counted GC slots for `val`,
  raw slots otherwise), calls `rt_alloc`, reloads those
  registers, and resets GC save slots to `nil` (`7`).
- **Coalescing** (L pass) merges consecutive constant
  allocs with no safepoint/`move`/`hp`/`trap` between
  into one bump (today's batched cons fast paths).

### 6.4 Write barrier

- The language is immutable, so barriers are needed only
  for in-place stores (inline FBIP self-stores, runtime
  routines) and non-young initialisation (§6.3).
- `l.store.wb obj OFF v` = today's [`rt_rem_slot`](../src/xa_air_rt_w1_sys.aln#L559): store,
  set the arena dirty bit if needed (this check runs
  **before** the slot-in-nursery test), then record the
  slot address if `obj` is outside the nursery and `v`
  is a nursery pointer.
- Elided only when `v` is known not to be a heap pointer,
  or when `obj` is `young` (which already excludes arena
  boundaries). Runtime FBIP routines today copy rather
  than write old objects; keep that.
- Never `wb` a nursery pointer into perm memory (shared
  across threads).

### 6.5 Thread context

- Each thread owns a **thread context** block (TC), the
  current `gs:` area, with named slots (Appendix B keeps
  today's offsets, so x86 stays ABI-compatible).
- AIR code names slots: `(l.tc.load catch-top)`.
- x86: `gs:[off]`. A64: **pinned `x28` + off** (decided;
  TC is hit constantly and the runtime installs no signal
  handlers, only `SIGPIPE -> SIG_IGN`). Offsets above the
  `ldr` immediate range (catch records, arena stack,
  65472+) use a materialised offset via reserved temp
  `x16`/`x17` (§7.3). The thread entry stub sets `x28`
  and `x29 = 0` (`clone` copies the parent's registers)
  and mirrors the TC base into `TPIDR_EL0` for debuggers.

---

## 7. Calls, ABI and register allocation

### 7.1 Abstract calling convention

- **Results:** up to 8, parameterized by `MV_REG_COUNT`:
  x86 uses `MV_REG_COUNT = 4` (`rax rdx rcx r8`) + TC
  `mv-roots` (val only); A64 uses `MV_REG_COUNT = 8`
  (`x0–x7`, no TC `mv-roots` needed). Raw results past
  the register count are boxed. Runtime helpers that
  inspect MV results parameterize over `MV_REG_COUNT`.
  Known arity is static (today's `-O2` exact-MV path
  becomes the default, except when `--trace` is active);
  `h.mv.call` keeps the dynamic protocol. Its marker is
  "the caller's `sp` after return" (x86 `rsp+8`, A64
  `sp`).
- **Extra args** past the register limit go to the TC
  extra-arg area (`[tc+512+8i]`, count at `extra-argc`),
  which is GC-scanned and already portable. Their stores
  are part of the call op, emitted after every argument
  is evaluated, so no nested call can overwrite them.
  The callee copies them into GC slots and zeroes the
  count in its prologue, before any call. **Every target
  uses this TC area** (no stack arguments), which is what
  makes guaranteed tail calls with extra args simple.
  Raw extra args are always boxed (the area is scanned).
- **Closures, variadics (`&rest`) and [`apply`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15):** the
  closure is a hidden first argument (x86 `r10`, code
  `r11`; A64 `x9`/`x10`). For variadic calls (`arity ==
  -1`), indirect slow-path `rt_call_clo`, and `apply` /
  [`rt_apply_tp`](../src/xa_air_rt_w1_sys.aln#L293), the caller stages evaluated args in a
  contiguous counted-GC-slot array (or TC `extra-args`)
  and passes `(argc, argv_ptr)` in arg0/arg1; the
  dispatch stub is `nogc` until it jumps to the target.
- `tailcall`, `tailcall.clo`, `tailcall.rt` are
  **guaranteed**: the verifier requires tail position
  outside `catch` **and arena** regions (today's
  [`xa-catch-sub-tail`](../src/xa_comp_expr.aln#L4143) covers both), and every backend
  implements them without stack growth, including with
  extra args.

### 7.2 Entries and representations

- **Checked / unchecked entries:** checked `F` (guards)
  and unchecked `F$u`. `call.u` is legal only when
  argument facts prove the guards. Param guards and
  retguard come from the AST signatures.
- **Rep signatures:** raw `f64`/`i64` params/results
  (today's `$f64` dual-entry ABI generalised). The
  compiler emits a boxed wrapper entry.

### 7.3 Register allocation (shared MIR allocator)

Isel runs **before** register allocation and produces
target MIR with virtual registers (no longer strict SSA,
because x86-64 has 2-address ops and implicit flags).
The shared allocator is therefore a **constraint-driven
linear scan on post-isel MIR** over a block linearisation
(reverse post-order, cold blocks last), with live
intervals from a backward liveness worklist.

- **MIR operand-constraint interface** (target-supplied
  per MIR op):
  - `Use(vreg, class|fixed)`
  - `Def(vreg, class|fixed|tied-to-use-i)` (2-address)
  - `EarlyDef(vreg, class)` (clobbered before inputs end)
  - `Clobber(preg-set)` (`syscall`, `idiv`, `call.rt`)
  - `FlagDef` / `FlagUse` (CPU flags live range)
- **Flag liveness invariant:** no flag-clobbering op
  (spill offset arithmetic, parallel-copy `add`/`xor`)
  may be inserted between `FlagDef` and `FlagUse`.
- **Reserved reload/cycle temps:** each target reserves
  intra-instruction scratch registers never assigned by
  RA, used for spill loads/stores, large-offset
  materialization (>32 KiB TC/frame on A64), and
  parallel-copy cycle breaking:
  - A64: `x16`, `x17` (also veneer temps; never live
    across instructions).
  - x64: memory operands for spills where legal, plus
    one temp register (`r11` outside `call.clo` staging).
- Register classes, supplied by the target:

| Class | Holds |
|---|---|
| `root` | callee-saved, `val` only |
| `rawsave` | callee-saved, raw |
| `scratch` | caller-saved, any |
| `fp` / `fpsave` | floats |
| `pinned` | `hp` `hl` `tc` |
| `reserved` | reload/cycle/veneer temps |

- At a safepoint or call, live `val`s must be in `root`
  registers or GC slots, and live raws in `rawsave`/
  `fpsave` or the raw area (except across cold-safepoint
  `l.alloc`, whose out-of-line slow path spills and
  reloads live caller-saved registers per the RA save
  plan; see §6.3). Spill slots are typed. SIMD values
  always spill around calls (only the low 64 bits of A64
  `d8–d15` are callee-saved).
- **Hole-aware crossing & post-RA checking**: rather than
  treating every vreg whose linear span `[s, e]` covers a
  call, safepoint, or clobber as crossing it (including
  dead holes such as an opposite branch arm), the full
  linear-scan allocator ([`src/xa_air_ra.aln`](../src/xa_air_ra.aln)) computes
  hole-aware crossed positions ([`xa-air-ra-xp-context`](../src/xa_air_ra.aln#L2507):
  positions where the vreg has a later use in that block
  or is live-out). The post-RA soundness checker
  ([`xa-air-ra-check-result`](../src/xa_air_ra.aln#L6129)) validates every allocation
  against hole-aware crossings and cold-safepoint save
  plans.
- Before `arena.exit`, RA/frame lowering scrubs every
  dead GC slot and root register that may hold an arena
  pointer to `nil` (§6.1).
- Block-parameter edges are deconstructed into parallel
  copies on MIR edges, resolved with topological peel +
  cycle break ([`xa-self-pick-peel`](../src/xa_comp_expr.aln#L4867) + reserved temp).
  Edge-copy partner maps (`ein`/`eout`) supply
  copy-coalescing hints to linear scan, preferring
  adjacent copy sources ending at the block-parameter
  boundary and protecting adjacent register ownership
  against conflicting evictions.
- Hints carried over from today's allocator: frequency-
  ordered params, loop-carried values first, call-free
  loops may use `scratch`, float loop state pinned.
- Huge functions and [`xa-jit-compile-sandbox`](../src/xa_comp_mod.aln#L3711) (§5.6)
  may use a guaranteed `O(N)` single-pass local
  allocator to stay within compile-time and DoS budgets.

### 7.4 Runtime ABI descriptors

During migration (M2–M4), AIR-compiled code calls a
hand-written x86 runtime whose routines have bespoke
conventions. Each `call.rt` target therefore has a
**per-routine descriptor**, not just a class:

- input and output registers (e.g. [`rt_fbip_*`](../src/xa_rt_prims.aln#L11591) take
  `rdi/rsi/rdx`; [`rt_call_clo`](../src/xa_rt_prims.aln#L5297) takes `rdx = rsp`);
- clobber set (small for fast-path helpers like
  [`rt_cons_slow`](../src/xa_air_rt.aln#L3995), [`rt_f64_box`](../src/xa_air_rt.aln#L5532); xmm preserved);
- GC class: `gc`, `nogc`, `fatal`, plus `move`/`hp`;
- entry kind: `call` or `jmp` (tail). Traps lower to
  `(cold)` blocks ending in `(trap KIND args)` → `mov`
  args + `jmp rt_err_*`; an optional x64 peephole
  collapses `jcc cold; ...; cold: jmp stub` directly to
  `jcc stub` when args are already in place;
- frame expectations (e.g. [`rt_apply_tp`](../src/xa_air_rt_w1_sys.aln#L293) tears down
  the caller's frame; catch records save `rbp/rsp`);
- call-outs into AIR code (closure calls, pool workers,
  JIT entry): root registers must hold GC-safe words at
  the call-out, and thread/JIT entry stubs zero them,
  since R4 will save them into GC slots.

Ported Alien-S v2 routines get descriptors derived
automatically; the hand-written table shrinks to zero
by M4.

### 7.5 Target register maps

x86-64, kept compatible with today's runtime:

| Role | Register |
|---|---|
| args | rdi rsi rdx rcx r8 r9 |
| results | rax rdx rcx r8 |
| closure / code | r10 / r11 |
| hp / hl | r12 / r13 |
| tc | `gs:` base |
| root | rbx r14 r15 |
| fp link | rbp |
| scratch | rax rcx rdx rsi rdi r8–r11 |
| fp args | xmm0–7 |
| fp loop | xmm8–15 (caller-saved) |

aarch64 (new; informed by the `arm64` branch):

| Role | Register |
|---|---|
| args/results | x0–x7 |
| syscall nr / scratch | x8 |
| closure / code | x9 / x10 |
| scratch | x11–x15 |
| veneer | x16 x17 (never live) |
| platform | x18 (unused) |
| root | x19–x22 |
| rawsave | x23–x25 |
| hl / hp | x26 / x27 |
| tc | x28 |
| fp link / lr | x29 / x30 |
| fp args | d0–d7 |
| fpsave | d8–d15 (low 64) |

- A64 frames keep `sp` 16-byte aligned. Frame record
  `[fp]=prev fp, [fp+8]=lr`; `N` at `[fp-8]`; GC slots
  below (4 of them hold the root registers, per R4).
- A64 has more callee-saved registers, so float loop
  state survives calls (x86 cannot do this).
- JIT code calling the runtime may exceed `bl`'s
  ±128 MiB reach and uses `x16`/`x17` trampolines.

### 7.6 Target-specific routine bodies

```lisp
(routine rt_f64vec_dot ((a val) (b val)) -> (f64)
  (impl x86-64 (needs avx2 fma) ...)  ; ymm + vfmadd
  (impl aarch64 (needs neon) ...)
  (impl portable ...))                ; scalar AIR-L
```

The runtime picks an impl at startup (`l.cpu.has`) or
at build time. The portable impl is the oracle that
differential tests compare the others against.

---

## 8. Memory model and atomics

Plain accesses are unordered between threads (like C11
relaxed, but with no tearing of aligned words).

| AIR | x86-64 | aarch64 |
|---|---|---|
| load.acq | mov | ldar |
| load.sc | mov | ldar |
| store.rel | mov | stlr |
| store.sc | xchg | stlr |
| cas.acqrel | lock cmpxchg | casal / LL-SC |
| xadd.acqrel | lock xadd | ldaddal / LL-SC |
| xchg.acqrel | xchg | swpal / LL-SC |
| fence.sc | mfence | dmb ish |
| spin-hint | pause | yield |

- `load.sc` is never `ldapr`. An acq_rel RMW is **not**
  a StoreLoad fence on A64: where x86 code uses a `lock`
  op as a full fence (Dekker/futex-waiter patterns), the
  port writes RMW + `fence.sc`.
- A64 baseline is ARMv8.0 (LL/SC loops). LSE is chosen
  when `AT_HWCAP` (read from auxv at `_start`) reports it.
- **TSO dependencies to make explicit** when porting
  (each becomes an ordered AIR op):
  1. spinlock unlock (plain store) → `store.rel`
  2. mailbox push CAS → release; drain xchg → acquire
  3. pool job generation/descriptor reads → `load.acq`
  4. double-checked init (pool init,
     [`rt_multicore_active`](../src/xa_be_a64.aln#L3160), [`rt_const_frozen`](../src/xa_be_a64.aln#L3148)) → acq/rel
  5. future/result publish before counter bump or futex
     wake → release; joiner → acquire
  6. refcount decrement → acq_rel before free
  7. `lock` ops used as full fences near futex
     wait/wake → RMW + `fence.sc`
  8. symbol interning: [`rt_int_new`](../src/xa_rt_gc_io.aln#L2090) inserts under
     [`rt_sym_lock`](../src/xa_be_a64.aln#L3137) while [`rt_int_fast_walk`](../src/xa_rt_gc_io.aln#L2398) reads
     lock-free → `store.rel` publish and `load.acq`
     (`ldar`) reads (never `load.vol`, which does not
     guarantee optimizer dependency preservation)
  9. perm-heap objects ([`rt_perm_alloc`](../src/xa_air_rt_w2_par.aln#L295),
     [`rt_freeze_val`](../src/xa_rt_gc_io.aln#L1792) for [`spawn`](api-reference.md#os-thread-actors--distributed-tcp-nodes)) published to other
     threads → release/acquire
  10. JIT code handed to another thread: the consumer
      runs `isb` (or `membarrier` SYNC_CORE) before
      executing it
  11. error/sandbox lock release
      ([`xa-rt-emit-sb-unlock-locks-onto`](../src/xa_rt_gc_io.aln#L10569)) unlocks
      [`rt_perm_lock`](../src/xa_be_a64.aln#L3139), [`rt_sym_lock`](../src/xa_be_a64.aln#L3137) and both pool locks
      (`+40`, `+2176`) with plain stores → `store.rel`;
      also audit [`rt_pool_enter_steal`](../src/xa_rt_actors.aln#L6476) scratch-heap
      publication (`[pool+56]`) during M4
- JIT on A64: after writing code, `dc cvau` / `dsb ish` /
  `ic ivau` / `dsb ish` / `isb` over the range (line
  sizes from `CTR_EL0`), then the W^X `mprotect`.

---

## 9. Runtime in Alien-S v2

Alien-S already gives the runtime structured control
flow, typed loads/stores and checked ABI claims, but it
names **x86 registers** and leaves spilling around GC
calls unchecked. v2 keeps the syntax and lowers to
AIR-L:

- Locals are typed virtual registers:
  `((p ptr) (n i64) (x val))`. No register names.
- `(may-gc)`, `(clobbers ...)`, `(result reg)` go away:
  GC-ness is computed, and the allocator spills `val`s
  around safepoints (R1–R4) and rejects live `ptr`s (P1).
- `heap-ptr`/`heap-limit`/`(tls off)` become `l.alloc`,
  `(tc-load SLOT)`, `(tc-store SLOT v)`.
- `(syscall)` becomes `(sys NAME args...)` (§9.1).
- `raw` x86 ops are allowed only inside
  `(impl x86-64 ...)`.
- The collector itself ([`rt_gc`](../src/xa_rt_gc_io.aln#L944), copy/scan loops) runs
  with no `val` locals (raw `ptr`/`i64` only) in an
  N=0 frame, as today.
- **Pre-lowered artifacts (`make lowered` & `make air-m4b-templates`).**
  The legacy x86-64 runtime ships pre-lowered tables (`make lowered`,
  verified against live lowering by [`tests/run_alien_s_selftest.aln`](../tests/run_alien_s_selftest.aln)).
  On the portable x86-64 `air-m4b` backend, [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln)
  (`make air-m4b-templates`, checked by `make air-m4b-templates-check`)
  ships 100% (`835/835`) preassembled x86-64 templates covering every
  portable runtime routine (including [Typed Alien-S](ALIEN-S.md) leaves
  and `-O2` GC-slot variants), so normal `air-m4b` compiles and cold C-VM
  bootstraps do not re-lower the runtime. Per-target AArch64 pre-lowered
  tables remain a future optimization.
- **Oracle rule change.** [AGENTS.md](../AGENTS.md) currently requires
  byte-identical Alien-S ports. After register
  allocation that is impossible, so before M4 the rule
  becomes: the old hand-written list stays as the
  oracle, the port must match it behaviourally on the
  runtime self-tests and differential suite, and a
  mutant must be caught. The [AGENTS.md](../AGENTS.md) edit is part of
  M4.

### 9.1 System interface (a porting task)

The runtime currently uses x86-only syscalls. Porting
replaces them with the asm-generic set, which also
exists on x86-64:

| x86 today | portable |
|---|---|
| open | openat |
| stat / lstat | newfstatat / statx |
| poll | ppoll |
| dup2 | dup3 (or fcntl) |
| fork | clone(SIGCHLD) |
| rename | renameat2 |
| mkdir / unlink | mkdirat / unlinkat |
| chmod | fchmodat |
| arch_prctl | per-target TLS stub |

- `l.sys` abstracts names, **argument order** (`clone`
  tls/child_tid order differs on arm64/riscv) and
  **struct layouts** (`struct stat`: `st_mode` at 24 on
  x86, 16 in generic). `dup3` fails when old == new.
- Flag values: CLOEXEC/NONBLOCK/CREAT/TRUNC match;
  `O_DIRECTORY`/`O_NOFOLLOW` differ, so they come from
  the target table.
- seccomp: `AUDIT_ARCH` (x86 `0xC000003E`, A64
  `0xC00000B7`), syscall numbers **and** argument checks
  in the whitelist come from the target table.

---

## 10. Passes

| Today | AIR home |
|---|---|
| type-guard elision, narrowing | H: pinned refine |
| BCE (IPA, seeded) | H: range facts |
| `$u` entries, param guards | H: `call.u` |
| f64 unboxing, `$f64` ABI | H: rep selection |
| FBIP [`rt_fbip_*`](../src/xa_air_rt_w1_data.aln#L3314) | H: reuse ops (§4.2) |
| exact MV, MV leaf finish | H: static arity |
| dense case jump tables | H→L: `switch` / balanced BST ([`xa-air-l-emit-case-plan`](../src/xa_air_lower.aln#L4429)) |
| symbol PHF / by-length | H→L: portable PHF `switch` + `h.eq` slot check ([`xa-air-l-symcase-emit`](../src/xa_air_lower.aln#L4201)) |
| inline HAMT root probe | H→L: `h.map.get` |
| magic div/mod + floor fixup | L: strength red. |
| self-TCO, param peel | H: loop + par-copy |
| LICM (GPR + xmm12–15) | H/L: LICM (§5.5) |
| 4x loop unroll + inversion | L: loop pass |
| cold paths | L: `(cold)` blocks |
| bool / if-atom cmov | L: `l.select` |
| batched cons | L: coalescing |
| barrier skip | L: `young` (§6.4) |
| noalloc frames, leaf fns | derived (§6.2) |
| `push 7` slot init | backend frame |
| shrink-wrapping | H: split (below) |
| jump threading, DCE | L: CFG cleanup |
| peephole, branch relax | backend |
| 4-chunk parallel codegen | kept (§2) |
| `--trace` / `--profile` | H: instrumentation |

- **Portable O(1) `case` dispatch** ([`src/xa_air_lower.aln`](../src/xa_air_lower.aln),
  [`xa-air-l-emit-case-plan`](../src/xa_air_lower.aln#L4429)): lowers `case` portably for
  both x86-64 and AArch64 by tag-partitioning the
  scrutinee into (1) O(1) multiplicative perfect-hash
  symbol dispatch (name length + 0–3 sampled ASCII bytes,
  clamped offsets for mixed-length sets, power-of-two
  table size up to 256 -> dense `switch` + exact `h.eq`
  slot verification, with non-PHF symbols falling through
  to a short chain), (2) unboxed fixnum dispatch via
  dense `switch` jump tables or O(log n) balanced binary
  search trees ([`xa-air-l-case-fx-emit-bst`](../src/xa_air_lower.aln#L4308)), and (3) a
  linear fallback chain for remaining keys. On x86-64,
  `switch` indices proven masked into `[0, span)` by a
  preceding `l.and` that clears the result type's sign
  bit elide their jump-table bounds check.
- **Shrink-wrapping** today is AST-planned body
  duplication (light path, then `.LswH` heavy path with
  the full prologue). In AIR it is a function-entry
  split: the light region must contain no safepoint and
  write no root register; the heavy region builds the
  counted frame. With counted frames, partial frames are
  not allowed.
- The x86 peephole (incl. `[rbp-off]` store-to-load
  forwarding) was tuned to today's codegen idioms. Its
  rules carry over, but their value must be re-measured
  on allocator output.
- AST `-O2` rewrites (CSE, copy-prop, total-DCE, SRA,
  slice deforestation, inline/peel, const-fold) stay on
  the AST in phase 1.
- `-O1 == -O2 == GC64K` parity remains a gate.

---

## 11. Backend kit (what a target supplies)

| Piece | Est. lines |
|---|---|
| MIR opcode set + encoder | 800–1500 |
| isel rewrite rules | 600–1200 |
| register file + ABI | 200–400 |
| frame / prologue / tailcall | 300–600 |
| branch range / far forms | 200–400 |
| object (ELF, XAO relocs, JIT) | 300–700 |
| syscall / TLS / atomics map | 200–400 |
| optional SIMD impls | as needed |

- **x86-64** reuses most of its tail. The 139-op
  instruction list becomes x64 MIR (with vregs until
  allocation), and the branch relaxation, ELF, streaming,
  GAS and JIT emitters and the [`xa_ir_verify`](../tools/xa_ir_verify.aln) encoder
  cross-check carry over.
- **aarch64** reuses the `arm64` branch's assembler
  (`xa-a64-layout`, `xa-a64-encode`), far-branch widening
  (`adrp`+`add`, inverted `b.cond`+`b`), ELF header
  (`EM_AARCH64`), the [`stage0_vm.c`](../bootstrap/stage0_vm.c) `--emit-elf` bridge, and
  its 109 tests as a conformance suite.
- **XAO linker ([`tools/xa_xao_linker.aln`](../tools/xa_xao_linker.aln)):** object
  magic/header upgraded to arch-tagged `XAO7` (with `BTBL` backtrace
  tables, plus `XSG8`/`XIF1`/`XPL2` caches), typed relocation records
  for A64 split-instruction `ADRP`+`ADD_LO12` and `CALL26`/`JUMP26`/`ABS64`,
  and range-extension veneers in the linker if `.text` exceeds ±128 MiB.

Isel rules are data (producing MIR + constraints), e.g.:

```lisp
(rule (l.add.ovf a b)  x86-64
  ((mov-rr d a) (add-rr d b)) (flag o))
(rule (l.add.ovf a b)  aarch64
  ((adds d a b)) (flag vs))
(rule (l.load i64 b off) aarch64
  (imm9-signed off)  ((ldur d b off)))   ; tagged +7/-5/+11
(rule (l.load i64 b off) aarch64
  (imm12-scaled off) ((ldr  d b off)))   ; untagged ptr
```

---

## 12. Verification

- **AIR verifier** (target-neutral; after every pass in
  debug mode, always before isel):
  - SSA dominance, block-param arity/types, terminators,
    tail position (none inside `catch`/arena regions);
  - P1, alloc→tag with full GC-safe init and no
    safepoint between, `wb` for non-young `val` stores,
    no use after a reuse op or of arena-region values
    after arena exit;
  - `h.refine` pinned to its check edge; `young`
    recomputed and compared;
  - caps containment, effect summaries, trap kinds;
  - constant offsets within known object kinds;
  - atomics aligned with legal orderings.
- **MIR checker** (per target): ABI, frame balance,
  R1–R4 after allocation, arena-exit dead-slot/root
  scrubbing (§6.1), flag-liveness preservation and
  reserved-temp discipline (§7.3), pinned registers never
  written, valid `N` for every linked frame. The x86 part
  is today's [`xa_ir_verify`](../tools/xa_ir_verify.aln) dataflow, rebased onto MIR.
- **AIR interpreter** ([`tools/xa_air_eval.aln`](../tools/xa_air_eval.aln)) runs
  **both AIR-H and AIR-L**. Differential runs:
  interpreter on AIR-H (independent of H→L lowering) vs
  x86 vs aarch64 (`qemu-aarch64`), plus old backend vs
  new during migration. [`xa_fuzz`](../tools/xa_fuzz.aln) feeds all of them. A
  checking mode asserts the dynamically checkable facts
  (§4.2 table); `unique`/`young`/`noescape`/`immutable`
  are verified statically only.
- **Lean:** the source model is unchanged. A later AIR-H
  semantics with source→AIR translation validation would
  cover lowering only; isel, allocation and the runtime
  stay trusted (checked by MIR checker and differential
  testing, not proved). The doc claims no more than that.

---

## 13. Migration plan

Each milestone ends with adversarial review, `make
check`, the Stage-2 == Stage-3 fixed point, and Lean.

| # | Milestone | Status on `main` |
|---|---|---|
| M0 | spec, data structs, printer, verifier | Done |
| M1 | interpreter, AST→AIR-H, RA + Stage-0 bench | Done |
| M2 | x64 backend from AIR (`--backend air`) | Done (`make air-m2-selftest`) |
| M3 | full language on AIR, perf parity | Done (`make air-m3-selftest`, [`bench/air_perf_gate.aln`](../bench/air_perf_gate.aln)) |
| M4a | minimal portable runtime (core + GC) | Done (`make air-m4a-selftest`) |
| M5a | aarch64 backend kit + 109 `arm64` tests + 128-bit NEON SIMD | Done (`make air-m5a-selftest`) |
| M4b | full runtime in Alien-S v2 (actors/I/O/num/SIMD/100% x64 templates) | Done (`make air-m4b-selftest`, `make air-m4b-templates-check`) |
| M5b | full suite + `XAO7` + JIT on aarch64 | Done (`make air-m5b-selftest`, `make air-m4b-jit-selftest`) |
| M6 | legacy-free self-host, flip default, retire old backend | In progress: legacy-free `air-m4b` Stage-2 == Stage-3 (`make air-m6-selfhost`), cold [`stage0_vm.c`](../bootstrap/stage0_vm.c) `--bootstrap-entry`, x86-64 AIR JIT, portable features (`make air-m6-selftest`), x64 AIR `XAO7`, and zero legacy call-graph edges (`make legacy-callgraph-check`) landed; Phase C tool retargeting, default flip, and legacy deletion remain |

- **M0–M1** change no shipped output. M1 includes the
  measured compile-time prototype (§3.2) **including cold
  bootstrap time and memory under [`stage0_vm.c`](../bootstrap/stage0_vm.c)**
  (`S0_MAX_DEPTH` / copying [`vec-set`](api-reference.md#flat-vectors--vec--fixed-arity-tuples-tuple-t1-t2-)).
- **M2–M3:** the old backend is the oracle, and AIR code
  talks to the hand-written runtime through §7.4
  descriptors. Gates: suite matches on both backends;
  [`bench/`](../bench/) ≤5% slower per benchmark (or justified);
  self-compile ≤1.5× today, measured with parallel
  codegen and also on [`xa-jit-compile-sandbox`](../src/xa_comp_mod.aln#L3711) (with
  hostile worst-case DoS inputs); the fixed point holds
  with AIR compiling itself.

`--backend air-m4a` retains the minimal runtime for core-only programs. When
an emitted reference needs a runtime symbol outside that core, the compile
uses the full portable x86-64 runtime instead.

- **M4a → M5a (early ARM64 validation):** instead of
  blocking ARM64 behind all ~27K runtime instructions,
  port the core runtime subset first (fixnums, pairs,
  strings, vecs, symbols, GC), then harvest the `arm64`
  branch's assembler/ELF/tests and run all 109 `arm64`
  tests on AIR-A64 under `qemu-aarch64` (installed by
  [`scripts/setup-deps.sh`](../scripts/setup-deps.sh), optional and `[SKIP]`ped when
  absent). This proves the AIR→A64 pipeline end-to-end
  early.
- **M4b → M5b:** port the remaining runtime (actors,
  TCP, seccomp, bignums, floats/SIMD, I/O) with the TSO
  list (§8) and syscall table (§9.1); keep hot routines
  as `(impl x86-64 ...)` / `(impl aarch64 ...)` bodies
  (preassembled for x86-64 `air-m4b` in [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln), §2); extend
  [`xa_xao_linker.aln`](../tools/xa_xao_linker.aln) (`XAO7`/`XSG8`) and run the full test suite on A64.
- **M6:** retarget remaining Phase C tool entrypoints ([`tests/legacy_callgraph_check.aln`](../tests/legacy_callgraph_check.aln)), flip default to `air-m4b`, and delete the direct x86 emission paths.

Shipped AIR/runtime/backend compiler modules (23 total modules in
[`Makefile`](../Makefile) `COMPILER_MODULES`, all Stage-0, every function `xa-`
prefixed, cold-bootstrappable via [`stage0_vm.c`](../bootstrap/stage0_vm.c)):
[`xa_air.aln`](../src/xa_air.aln) (data, printer, verifier),
[`xa_air_lower.aln`](../src/xa_air_lower.aln) (AST→H, H→L),
[`xa_air_rt.aln`](../src/xa_air_rt.aln) + [`xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln), [`xa_air_rt_w1_data.aln`](../src/xa_air_rt_w1_data.aln), [`xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln) +
[`xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln), [`xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) + [`xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) (portable runtime & 100% x64 templates),
[`xa_air_opt.aln`](../src/xa_air_opt.aln),
[`xa_air_ra.aln`](../src/xa_air_ra.aln) (liveness, linear scan, frames),
[`xa_be_x64.aln`](../src/xa_be_x64.aln), [`xa_be_a64.aln`](../src/xa_be_a64.aln).

---

## 14. Risks and open questions

- **Compile speed.** SSA, liveness and linear scan cost
  more than direct emission; Stage-0 data structures
  make it worse (§3.2). M1 measures before committing.
- **Performance parity.** The greedy lexical allocator
  plus hand-tuned runtime is a high bar; `(impl ...)`
  bodies and allocator hints mitigate it; gate at M3.
- **Fact soundness.** An unjustified `unique`/`young`/
  `range` fact silently miscompiles. Pinned refines, the
  `young` recomputation, consume-on-reuse and the
  checking interpreter are the defences; every fact
  producer is a review target.
- **Two ABIs during migration.** AIR code and the
  hand-written runtime must agree through §7.4 until M4
  ends; descriptor mistakes are a review focus.
- **Open:** whether AST `-O2` passes move to AIR later;
  whether cross-module `noalloc`/`total`/`$u`/`$f64`
  summaries should be exported in `XIF`/`XAO` or left
  conservative. (Decided in v0.4: A64 TC uses pinned
  `x28` + `TPIDR_EL0` mirror; [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes) is rewritten
  as a tail-recursive loop before AIR.)

---

## Appendix A: Header kinds

| Kind | Object |
|---|---|
| 8 | pair (24 B) |
| 16 | string (+8 len, +16 bytes) |
| 24 | symbol (name, hash, chain) |
| 32 | closure |
| 40 | cell (runtime only) |
| 48 | BigInt (sign, nlimbs, u32 limbs) |
| 56 | f64-vec |
| 72 | pid |
| 88 | f32-vec |
| 104 | vec (structs/ADTs too) |
| 120 | raw-f64 struct |
| 136 | i64-vec |
| 152 | raw-i64 struct |
| 168 | map (count, HAMT root) |
| 176 | future |
| 184 | i32-vec |
| 200 | slice (base, off, len) |
| 216 | boxed f64 |
| 232 | HAMT node |
| 248 | u8-vec |

## Appendix B: Thread context slots

x86 offsets stay as they are (layout comment in
[`src/xa_rt_gc_io.aln`](../src/xa_rt_gc_io.aln) near the TLS init). Selected:

| Slot | x86 off |
|---|---|
| `base` | 0 |
| `nursery-start/end/size` | 16/24/32 |
| `old-start/end/bump` | 40/48/56 |
| `remset-buf/count/cap` | 120/128/136 |
| `extra-argc` | 200 |
| `catch-top` | 208 |
| `mv-count/marker` | 216/224 |
| `mv-roots` * | 232–263 |
| `jit-roots` * | 280–295, 480–495 |
| `sandbox` | 320–392 |
| `jit-chain` * | 400 |
| `caps-mask` | 496 |
| `stack-limit` | 504 |
| `extra-args` * | 512–8703 |
| `catch-records` | 8704– |
| `arena-stack` | 63424 |
| `sb-stack-limit` | 65472 |
| `root-stash` * | 65480 |
| `arena-base/depth` | 65488/65496 |
| misc | 65504–65528 |

`*` = scanned by the GC (extra args only up to
`extra-argc`). Raw data must never be stored in scanned
slots.

## Appendix C: Review log (v0.1 → v0.2)

Two independent read-only adversarial reviews
(compiler/optimizer and runtime/GC/ABI). Every valid
CRITICAL/HIGH/MEDIUM finding is resolved above:

- SSA not free (`__xa_setq`, non-local exits) → §1, §3.3
- `refine` hoistable above its check → pinned, §4.2
- FBIP breaks "pure reads CSE-able"; TC loads → memory
  token, consume-on-reuse, `load.imm`/`load.vol`, §5.5
- `young` unsound across GC / large alloc / arenas →
  §4.2, §6.3, §6.4
- missing root-register save rule → R4, §6.2
- `unique` dropped dynamic floor check → §4.2
- LICM/coalescing vs alloc, arena exit, hp → §5.5, §6.1
- divergence/stack in DCE → `div` effect, §5.4
- runtime ABI too varied for 4 classes → §7.4
- try/catch handler state, hp/hl, tail calls → §5.6
- INT_MIN/-1, f64→i64, clz(0), fma, NaN → §5.3
- raw reps in scanned TC areas; extra-arg timing;
  result count → §7.1
- syscalls not asm-generic; arg order; struct layout →
  §9.1
- TSO list incomplete; `load.sc`; RMW≠fence → §8
- caps lattice, privileged runtime, source errors → §5.6
- fuel accounting under loop passes → §5.6
- Stage-0 vector updates, parallel codegen → §2, §3.2
- proof/interpreter overclaims → §12
- Alien-S byte-identity rule → §9
- missing x86 optimizations → §10
- heap constants as immediates → §3.1
- A64 TC offsets, thread stub, d8–d15, `bl` reach →
  §6.5, §7.3, §7.5

Rejected: "tag 0 is not GC-safe in [`rt_gc_copy`](../src/xa_rt_gc_io.aln#L885)". The
routine starts with `test rdi,7; je rt_gcc_ret`, so
fixnums are skipped ([`src/xa_rt_gc_io.aln`](../src/xa_rt_gc_io.aln),
[`xa-rt-emit-gc-copy-onto`](../src/xa_rt_gc_io.aln#L883)).

Round 3 (re-review of v0.2), all resolved in v0.3:

- catch edge must restore all callee-saved regs → §5.6
- no tail calls inside arena regions → §7.1, §12
- arena exit kills region values; no load crosses it
  → §6.1
- [`return-val`](language-guide.md#conditionals-branching--non-local-return-catch-return) is an abnormal-edge source; handler edge
  is a `move`+`hp` safepoint → §3.3, §5.6
- `young` bound is static `YOUNG_MAX`; coalescing
  respects it → §4.2
- full GC-safe init before the next safepoint → §6.3
- runtime call-outs keep root regs GC-safe → §7.4
- TC extra-arg area on every target → §7.1
- `immutable` per function; consume ops are barriers
  → §4.2
- N=0 frames may save roots in the raw area → §6.2
- A64 closure/code regs, x8; x86 clz fixup; caps-mask
  note; raw extra args boxed → §7.5, §5.3, §5.6, §7.1

Round 4 (independent review of v0.3), resolved in v0.4:

- arena exit must scrub dead GC slots/root regs to `nil`
  and take all MV results `(v0..vk -> v0'..vk')` → §6.1,
  §7.3, §12
- post-isel MIR is not SSA: defined MIR operand
  constraints (`Use`/`Def`/`Tied`/`Fixed`/`Clobber`/
  `FlagDef`/`FlagUse`), flag liveness, and reserved
  reload/cycle temps (`x16`/`x17`, `r11`) → §1, §2, §7.3
- separate compilation (`.xao2` architecture tag, extern
  effect defaults, A64 split relocs/veneers; see §2 for the current `XAO7` format) + Stage-0
  bootstrap budget + `origin/main` `make lowered`
  pre-lowered runtime workflow → §2, §9, §11, §13
- A64 tagged field offsets use `ldur`/`stur` (`-256..255`)
  + untag fallback + `add; ldr` for indexed loads → §4,
  §11
- dynamic cross-function [`catch-return`](language-guide.md#conditionals-branching--non-local-return-catch-return) + MV forwarding +
  A64 [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) unwind saving `rawsave`/`fpsave` → §3.3,
  §5.6
- pre-fuel DoS bounds in [`xa-jit-compile-sandbox`](../src/xa_comp_mod.aln#L3711) → §5.6,
  §7.3, §13
- `l.alloc.fill` rooting of `v`, coalescing barrier at
  `trap`, `nursery-size >= 65536` assertion → §4.2, §5.5,
  §6.3
- [`rt_sb_unlock_locks`](../src/xa_air_rt_w2_sb.aln#L173) `store.rel` in TSO list; `load.acq`
  (not `load.vol`) for symbol walks → §8
- `l.load.imm` barrier on all consuming ops (no alias
  analysis needed); split frame-live safepoint vs total
  callee effects; frameless `$f64` stack trap → §4.2,
  §5.4, §6.1
- M4a→M5a early ARM64 validation milestone; variadic
  closures/[`apply`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) + `MV_REG_COUNT`; `--trace`/`--profile`
  H-level pass; drop `jcc` entry kind; `h.div`/`h.fx.div`/
  `l.sdiv` and [`rt_b_int`](../src/xa_air_rt_w1_num.aln#L1335) `INT64_MIN` sentinel → §2,
  §5.3, §7.1, §7.4, §10, §13
- resolved §14 open questions (`x28` pinned, [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes)
  tail-recursive loop) → §1, §3.3, §6.5, §14
