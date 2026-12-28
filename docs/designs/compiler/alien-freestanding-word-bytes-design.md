# Freestanding Word Types and Checked Byte Views Design

Status: Approved.

## 1. At a Glance

- **Goal:** let regular `.aln` replace scalar Typed Alien-S leaves without a large code-size penalty.
- **Problem:** on three real kernels at `-Os`, bounds-checked freestanding `.aln` emits `2.9x` to `5.4x` the
  `.text` of the Typed Alien-S twin.
- **Proposal, three parts that only work together:**
  - compile-time-only word types `u64` and `s64`, always raw in registers in freestanding native builds (hosted builds
    and `alien-eval` may erase them to `int`, Section 4.1);
  - checked byte views, read-only `bytes-view` and writable `mut-bytes`, held as a raw `(base, len)` pair;
  - contification: a private loop with one return continuation becomes blocks of its caller.
- **Cost ceiling:** `+0` AIR opcodes, `+0` heap kinds, and no `while`, `set!` or early `return` in regular Alien.
- **First step is a blocking spike (S2.2a).** ML planning and the mobile codec must reach `<= 1.35x` at `-Os` on x86-64
  and AArch64, through the real freestanding `.aln` pipeline. No product code is written before that.
- **Final gate:** every kernel at `<= 1.5x` of Typed Alien-S in `-Os` size, `-O2` size and `-O2` instructions, on both
  targets.
- **Main risk:** the gate depends on contification. With entry checks at `-Os`, the estimate is `1.43x` to `2.17x`
  without it and `1.15x` to `1.24x` with it (Section 2.3).

This design reopens Option B of [`alien-u64-design.md`](alien-u64-design.md). Section 3 lists what changed.

## 2. Problem and Measured Evidence

### 2.1 Method

- Compiler: `main` at `ff0366ea8ab`, plus one unlanded change to macro-expansion speed that does not touch codegen.
  - v1 recorded `80b680ef728`. The freestanding sizes in Section 2.2 and all proxies were measured again for v2, and no
    v1 size changed. The hosted sizes were not measured again.
- Sizes are the `.text` section only. On Wasm32 they are the code section.
- **ML planning:** `mlops_copy_strided_plan`, from
  [`rt_ops_plan_leaves.aln`](../../../ext/ml/kernels/rt_ops_plan_leaves.aln).
- **ML formats:** UTF-8 validation and header-length parsing, from
  [`rt_safetensors_parse_leaves.aln`](../../../ext/ml/kernels/rt_cuda_mods/rt_safetensors_parse_leaves.aln).
- **Mobile codec:** `am_codec_s_scan`, from [`am_codec_leaf_s.aln`](../../../ext/touch/core/am_codec_leaf_s.aln).
- **8-byte sum:** a one-loop micro-kernel. It is a stress case, not a gate kernel.
- Each `.aln` twin was hand-ported to tail loops over `c-ptr` with an explicit bounds check on every access.
- x86-64 twins matched Typed Alien-S on 300,000 byte-kernel and 20,000 planning inputs, at both `-O2` and `-Os`.
- AArch64 objects were measured for size only. They were not executed.
- The twins and proxies are throwaway spikes. Wave S2.2a checks in the gate inputs with a runner, so the gate is
  reproducible.

### 2.2 Code Size

Freestanding `.aln` against Typed Alien-S, x86-64:

- ML planning `-O2`: `11,829 B` against `999 B`, **`11.8x`**.
- ML planning `-Os`: `4,031 B` against `925 B`, **`4.4x`**.
- ML formats `-O2`: `2,547 B` against `657 B`, **`3.9x`**.
- ML formats `-Os`: `1,974 B` against `673 B`, **`2.9x`**.
- Mobile codec `-O2`: `2,022 B` against `288 B`, **`7.0x`**.
- Mobile codec `-Os`: `1,394 B` against `256 B`, **`5.4x`**.
- 8-byte sum `-O2`: `1,995 B` against `53 B`, **`37.6x`**.
- 8-byte sum `-Os`: `768 B` against `51 B`, **`15.1x`**.

Freestanding `.aln` against Typed Alien-S, AArch64 at `-Os`:

- ML planning: `3,372 B` against `676 B`, **`5.0x`**.
- ML formats: `1,992 B` against `644 B`, **`3.1x`**.
- Mobile codec: `1,416 B` against `272 B`, **`5.2x`**.

Freestanding `.aln` against Typed Alien-S, AArch64 at `-O2`:

- ML planning: `6,796 B` against `672 B`, **`10.1x`**.
- ML formats: `2,144 B` against `672 B`, **`3.2x`**.
- Mobile codec: `1,696 B` against `268 B`, **`6.3x`**.

Hosted `--lib` is not an alternative for these leaves, because each object carries the managed runtime:

- The same three `c-ptr` kernels are `64x` to `87x` at `-O2` and `55x` to `72x` at `-Os`.
- The mobile codec written with today's checked `c-bytes-view` is `186x` at `-O2` (`53,541 B`).

### 2.3 Where the Bytes Go

- **Box and tag helpers are the smaller part.** They take this share of x86-64 `-Os` `.text`:
  - ML planning: `24%`.
  - ML formats: `35%`.
  - Mobile codec: `50%`.
- With every helper deleted, the remaining code would still be `3.3x`, `1.9x` and `2.7x` respectively.
- The rest, read from the disassembly:
  - **Tagged immediates.** `c == 47` compares against `0x178`, which needs a 4-byte immediate instead of 1 byte.
  - **Managed frames without a collector.** One planning loop pushes a frame header and five `nil` slots.
  - **Emulated signed compares.** Without a signed compare, each one flips both sign bits, using a
    10-byte `movabs` constant.
  - **Small helpers left as calls.** The planning module keeps 22 calls to two one-line access helpers.
  - **State passed between loops.** 121 of 324 instructions in the largest planning loop touch the stack.
- **Proxies isolate the last cause.** They are Typed Alien-S sources with raw words, in two shapes:
  - **split:** the same functions as the `.aln` twin. This estimates word types and views without contification.
  - **merged:** the function shape of the Typed Alien-S twin. This estimates the result with full contification.
- Both shapes below include the entry checks of Section 4.2, with one shared cold exit that returns an error code.

Proxies with entry checks against the Typed Alien-S twin at `-Os`:

- **Mobile codec, split:**
  - x86-64: `406 B` against `256 B`, **`1.59x`**. Without entry checks it was `1.34x`.
  - AArch64: `388 B` against `272 B`, **`1.43x`**. Without entry checks it was `1.31x`.
- **Mobile codec, merged:**
  - x86-64: `310 B`, `1.21x`.
  - AArch64: `312 B`, `1.15x`.
- **ML planning, split:**
  - x86-64: `1,800 B` against `925 B`, **`1.95x`**. Without entry checks it was `1.73x`.
  - AArch64: `1,468 B` against `676 B`, **`2.17x`**. Without entry checks it was `1.97x`.
- **ML planning, merged:**
  - x86-64: `1,131 B`, `1.22x`.
  - AArch64: `808 B`, `1.20x`.
- **ML formats, merged:** the twin already has the function split of its `.aln` form.
  - x86-64: `822 B` against `673 B`, `1.22x`.
  - AArch64: `796 B` against `644 B`, `1.24x`.

The same proxies at `-O2`:

- **Split:** `1.91x` and `2.25x` on x86-64, `1.87x` and `2.27x` on AArch64, for the codec and planning respectively.
- **Merged:** `1.15x` to `1.26x` over the three kernels and both targets.

What they show:

- Without contification, planning misses `1.5x` on both targets and the codec misses it on x86-64. Neither reaches the
  `1.35x` spike limit on either target. Both kernels need contification and cheap entry checks.
- In the merged proxies, entry checks cost about `52 B` per view on x86-64 and `33 B` to `40 B` on AArch64.
- **These are estimates, not bounds.** Three limits apply:
  - the proxies go through the Typed Alien-S optimizer, not the regular `.aln` pipeline;
  - Typed Alien-S does not expose a slice base, so each proxy takes it as an extra argument;
  - the entry-check variants were measured for size only. The variants without entry checks matched the twin on 600,000
    byte-kernel and 100,000 planning inputs on x86-64.
- **Wasm32 at `-Os`, for information:**
  - split: codec `1.24x`, planning `1.61x`;
  - merged: codec `1.13x`, planning `1.12x`, formats `1.23x`.

### 2.4 Speed

User-mode instructions on x86-64 at `-O2`, including a small shared harness:

- Mobile codec: `27.8` per byte in freestanding `.aln`, `28.1` in Typed Alien-S. This is parity.
- UTF-8 validation: `3.5` per byte against `1.5`, **`2.3x`**.
- ML planning: `3,844` per call against `794`, **`4.8x`**.
- Mobile codec, hosted with `c-bytes-view`: `99` per byte against `28`. Every access revalidates the view descriptor.

### 2.5 Correctness Hazard: the 32-Box Trap

- A word `>= 2^60` that the unboxing pass leaves tagged takes a 32-byte slot in a 1,024-byte per-call scratch area.
- The 33rd such word in one call executes `ud2` (`brk` on AArch64). A controlled test passes with 32 words and traps
  with 33. Small words never trap.
- The 8-byte sum traps on ordinary data: 32 ASCII words at `-O2`, 35 at `-Os`. A trap that depends on input values and
  optimization level is not acceptable in a parser.
- The three gate kernels did not trap in the tests above, but nothing warns an author when a change makes them trap.

### 2.6 Root Causes in the Compiler

- **Representation is recovered, not specified.** `xa-fsc-unbox-cptr-mod-cmod`
  ([`xa_be_leaf_a64.aln`](../../../src/be/xa_be_leaf_a64.aln)) runs on AIR-L after boxing. One tagged use keeps the
  whole connected value web tagged. An earlier spike fixed two such patterns and moved the real kernels by only `0%` to
  `8%`.
- **Leftover boxes are legal.** `xa-fsc-rw-box-mod` ([`xa_comp_mod_tramp.aln`](../../../src/xa_comp_mod_tramp.aln))
  rewrites them to `rt_fs_u64_to_val`, which owns the trap.
- **Checked views are rejected.** `--lib --freestanding` refuses `c-bytes-view` and `c-mut-bytes` exports, so authors
  fall back to raw `c-ptr`.
- **Missing operations:** signed 64-bit compare, signed high multiply, a `u64` view read, and `mut-bytes-slice`. In
  freestanding code, `<` on two `int` values is rejected because it calls `rt_b_lt`.
- **Missing targets:** `x86-64-none`, `aarch64-none`, `aarch64-apple-none` and `wasm32-none` accept only Typed Alien-S.
  Regular `.aln` also cannot use `--freestanding` on Wasm32, which Touch on the web needs.

### 2.7 Evidence from the Hosted ML Daemon

The [hosted daemon prototype](../ml/daemon-control-plane-aln-proto.md) measured a different boundary: regular hosted
`.aln` on an `AF_UNIX` stream in front of the native ML library. It was a no-go.

- Median latency: `+4.9%`.
- Throughput: `-6.9%`.
- Steady RSS: `+3,348 KiB`.
- Deployed size: `+779,680 B`.

It names two missing interfaces: typed flag setters, so a parsed request is not formatted and parsed again, and bounded
raw-byte reads on generation-checked Unix handles. Neither is freestanding codegen. Section 4.5 covers them as a
separate lane that does not affect the gate.

## 3. Reopening Option B of the `u64` Design

[`alien-u64-design.md`](alien-u64-design.md) rejected Option B, a new boxed heap kind plus a distinct scalar type,
because it would touch 30+ modules "for zero extra loop speed (same raw `i64` vregs)".

- **Still rejected:** the boxed heap kind, and its GC, equality, printing and reader support.
- **Reopened:** the distinct scalar type, as a compile-time property only.
- **New evidence:**
  - That evaluation looked at loop speed. It did not measure freestanding `.text`, which is `2.9x` to `5.4x` here.
  - Its fallback, a heap BigInt, does not exist in freestanding code. The fallback there is the 32-box trap.
  - The "same raw vregs" premise does not hold after `--freestanding` lowering. Two of three kernels execute `2.3x` and
    `4.8x` the instructions.
- **Unchanged:** the 25 `u64` builtins keep their names, values, traps and `int` typing when no operand is a word.

## 4. Design

### 4.1 Word Types `u64` and `s64`

**Meaning**

- `u64` is the integers in `[0, 2^64)`. `s64` is the integers in `[-2^63, 2^63)`. The name `i64` is taken: in regular
  Alien it is a 61-bit fixnum.
- **Erasure:** a word is semantically the exact `int` in its domain. `alien-eval`, `alien-lean` and hosted builds may
  represent it as `int`. This gives one semantics and no new runtime value.
- **Erasure needs signed operations of their own.** An erased `-1` does not record that it was an `s64`, so `u64+` on it
  would return `2^64 - 1`. That is outside the `s64` domain. The `s64` operations wrap into `[-2^63, 2^63)` instead.
- **Freestanding representation:** always one raw 64-bit register or spill slot. There is no fallback. If a word would
  need a tag, compilation fails and names the function and the expression.

**Conversions**

- `(to-u64 x)` is `x mod 2^64`, in `[0, 2^64)`.
- `(to-s64 x)` is `((x + 2^63) mod 2^64) - 2^63`, in `[-2^63, 2^63)`.
- Both are total and accept `i64`, `int` or either word type. In freestanding code, an `int` operand that the compiler
  cannot keep raw is a compile error.
- `(word->i64-checked w)` returns a 61-bit fixnum and **traps** if `w` is out of range. The name shows the trap.
- `(word->int w)` returns the exact integer. It is hosted only, because it may box.
- There is no implicit conversion. `u64`, `s64`, `i64` and `int` are mutually unrelated in the type checker.

**`u64` operations** (existing builtins, now also typed on `u64`)

- `u64+`, `u64-`, `u64*`, `u64-mulhi`, `u64-and`, `u64-or` and `u64-xor` take two `u64` and return `u64`.
- `u64-not` and `u64-bswap` take one `u64` and return `u64`.
- `u64-shl`, `u64-shr`, `u64-sar`, `u64-rotl` and `u64-rotr` take a `u64` and a count, and return `u64`.
- `u64-div` and `u64-rem` return `u64` and trap on a zero divisor.
- `u64-add-carry` and `u64-sub-borrow` return `u64` `0` or `1` for word operands, so a carry chain needs no conversion.
- `u64=`, `u64<`, `u64<=`, `u64>` and `u64>=` return `bool`.
- The existing coercions `(u64 x)` and `(u64->i64 x)` stay `int` operations and reject words.

**`s64` operations** (new)

- `s64+`, `s64-`, `s64*`, `s64-and`, `s64-or`, `s64-xor` and `s64-mulh` take two `s64` and return `s64`.
- `s64-not` takes one `s64` and returns `s64`.
- `s64-shl` and `s64-sar` take an `s64` and a count, and return `s64`.
- `s64=`, `s64<`, `s64<=`, `s64>` and `s64>=` return `bool`.
- Every result is the exact integer result passed through `to-s64`. `s64-mulh` is `floor(a * b / 2^64)`, and `s64-sar`
  is `floor(a / 2^k)`.
- They accept only `s64` operands and literals (except shift counts on `s64-shl`/`s64-sar`, which also accept `i64`).
  Signed division is not part of S2.2.

**Rules for both**

- **Shift and rotate counts** follow the no-mixed-words rule and are taken modulo 64 (so `64` shifts by `0`, and `-1`
  by `63`):
  - `u64-shl`, `u64-shr`, `u64-sar`, `u64-rotl` and `u64-rotr` on a `u64` accept an `i64` or a `u64` count, and
    **reject `s64`**;
  - `s64-shl` and `s64-sar` on an `s64` accept an `i64` or an `s64` count, and **reject `u64`**;
  - plain integer literals in the count position default unambiguously to `i64` (covering `0..63`, `64`, `-1`, and all
    61-bit constants; larger counts require an explicit `u64` or `s64` expression);
  - mixed word counts such as `(u64-shl u64-val s64-cnt)` and `(s64-shl s64-val u64-cnt)` are compile-time type errors.
    The exact accepted/rejected matrix is pinned identically across the compiler, `alien-eval` and `alien-lean`.
- **Lowering uses existing opcodes.** The signed and unsigned forms of a sign-agnostic operation share one:
  - `l.add`, `l.sub`, `l.mul`, `l.and`, `l.or`, `l.xor`, `l.not`, `l.shl` and `l.eq` for both types;
  - `l.lt`, `l.le`, `l.gt`, `l.ge` and `l.mulh` for `s64`, and `l.sar` for both `s64-sar` and `u64-sar`.
- **Mixing `u64` and `s64` operands** is a type error, not a silent reinterpretation.
- **Generic comparison:** `=`, `equal`, `eq`, `<` and the other generic predicates reject words. The error names the
  typed operation to use.
- **Conditions:** a word or view is not a condition. `(if w a b)` is a type error, because `0` is true in Alien and
  false in C.

**Literals** are inferred in both directions:

- A literal takes the word type that its context expects. The context is an annotation, a parameter, or the other
  operand.
- `(u64+ w 1)` is `u64` when `w` is `u64`. `(u64+ 1 2)` with no expected word type stays `int`, as today.
- A literal outside the expected domain is a compile error.
- A hexadecimal constant `>= 2^63` is a valid `u64`. As an `s64` it is a compile error, and the source must say
  `(to-s64 0x8000000000000000)`.
- A variable never changes type this way. An `i64` variable needs `to-u64` or `to-s64`.

**Strict typing**

- `u64`, `s64`, `bytes-view` and freestanding `mut-bytes` are **not gradual**. They are incompatible with `any`, and
  with unannotated values, in both directions.
- `--no-typecheck` does not switch these rules off. A build that cannot check them rejects the module.
- Hosted `mut-bytes` keeps its gradual typing in existing code.

**Allowed positions**

- **Allowed:** parameters of `def` and `def-`, word results, `let` bindings, loop parameters, and two-armed `if` or
  `cond` with a final `t` clause. A view cannot be a function result (Section 5.1, V2).
- **Direct calls only.** A function with a word or view in its signature cannot be a first-class value, an `apply`
  target or a callback.
- **Rejected for words and views:**
  - closure captures, container elements and type arguments;
  - struct, ADT and trait fields;
  - `values` and `let-mv`;
  - one-armed `(if c w)`, and any `(and c w)` or `(or c w)`, because they can also produce `nil`;
  - `catch` and `throw` payloads.

**C-ABI**

- Export type `u64` binds to `u64`, and `i64` binds to `s64`. Existing `int` and `i64` bindings are unchanged.
- `i64` to `s64` accepts every 64-bit value, so it skips the 61-bit range check. `i64` to `i64` keeps that check.
- In `--freestanding` builds (and opted-in hosted exports that use `u64`, `s64` or `bytes-view` parameters), each view
  uses two integer parameters and counts twice toward the 16-word parameter limit. Legacy hosted `c-bytes-view` and
  `c-mut-bytes` exports without the new types keep today's hosted parameter limit (where 9 views = 18 machine arguments
  already compile); a 9-view legacy hosted fixture pins byte identity under I6.

**Compatibility**

- `(struct u64 ((v i64)))` compiles today, and so does a struct named `bytes-view`. The type names `u64`, `s64` and
  `bytes-view` become reserved, with a clear error. This is a documented exception to I6. No struct in this repository
  uses them.
- Field types in `struct-layout`, such as `(size u64)`, are a separate namespace and keep working.
- The new operation names are not reserved. A module's own definition still wins, as it does for `u64-rotl` today.
  Existing private helpers named `to-u64` keep working.

### 4.2 Checked Byte Views

**Types**

- `bytes-view` is read-only. `mut-bytes` is writable.
- `mut-bytes` narrows to `bytes-view` automatically. The reverse is a type error. Typed Alien-S has the same rule for
  `(slice u8 mut)` and `(slice u8)`.
- Exports bind `c-bytes-view` to `bytes-view` and `c-mut-bytes` to `mut-bytes`.
- Hosted code may still bind `c-bytes-view` to `mut-bytes`, with today's run-time read-only bit. Freestanding code may
  not.
- Read-only access is therefore a type property. No inference pass and no spare bit in the raw pair are needed.

**Freestanding representation**

- Each view (root or slice) is represented as an exact checked `(base, len, mode)` triple, carried in IR as two SSA
  values (`base` and `len`) plus its static `mode` (`bytes-view` or `mut-bytes`). A view parameter becomes two word
  parameters, and its `base` and `len` travel together as one pair (I3).
- A module that exports words or views emits no `alien_lib_init` family.

**Entry checks**

They run once per exported view, in parameter order, before the body:

- **All targets:** `base != 0` when `len > 0`. This check is never dropped. Without it, `(NULL, 2^59)` passes every
  `i < len` test and reaches any mapped address below `2^59`.
- **x86-64:** `len <= 2^60 - 1`, and `base + len < 2^64` as an integer sum. A sum of exactly `2^64` is rejected.
- **AArch64:** the top byte may hold a tag (TBI, MTE, HWASan), so the checks use the effective address.
  - `eff = base & 0x00ff_ffff_ffff_ffff`.
  - `eff != 0` when `len > 0`.
  - `eff + len <= 0x00ff_ffff_ffff_ffff`, again as an integer sum. This also limits `len` to `2^56 - 1`.
  - The code tests `len <= 0x00ff_ffff_ffff_ffff - eff`. A 64-bit `eff + len` could wrap and accept a huge `len`.
  - Accesses use the original tagged `base`. No access inside the view can carry into the tag byte.
- **Shared exit:** entry checks, access checks, slices, narrow stores, division and `word->i64-checked` share one cold
  trap per function. This keeps the `-Os` cost low.

**Nullable views**

Existing C callers rely on clean error returns. `am_codec_s_scan` returns `0` for `(NULL, > 0)`, the UTF-8 leaves return
`0` for a negative length, and 68 files under `ext/` call `slice-null?`. A trap there would kill the process. Two export
forms keep these contracts, using `base_eff` (`base` on x86-64, and `eff = base & 0x00ff_ffff_ffff_ffff` on AArch64,
consistent with the entry check so a tagged null with `len > 0` takes the same nullable branch rather than trapping):

- **`(c-bytes-view? err)` and `(c-mut-bytes? err)`:** the export returns the constant `err` when `base_eff == 0` and
  `len > 0`, or when `len` is negative as an `int64_t`. The compiler checks `err` against the C return type.
- **`c-bytes-view?` and `c-mut-bytes?` without a value:** in the same two cases (`base_eff == 0` with `len > 0`, or
  negative `len`) the body receives the absent view `(NULL, 0)`. This form serves optional buffers and leaves that test
  other arguments first.
- **`(bytes-view-null? v) -> bool`** is true when `base_eff == 0` (`base == 0` on x86-64; `eff == 0` on AArch64). It
  reveals one bit, not the address, so V2 still holds.
- `(NULL, 0)` (and on AArch64 any tagged zero address with `len == 0`) is a valid empty view in every form.
- All other entry failures still trap.
- In the merged codec proxy, a declared error return costs at most `4 B` more at `-Os` than the plain entry check.
- The codemod uses `err` only if no earlier test in the original can return a different value. A leaf that returns
  different codes for null and for a negative length must be expressible in one of these forms, or it does not migrate.
- Differential and boundary tests cover null bases (including AArch64 tagged nulls) and negative lengths for every view
  parameter under the two-part gate in Section 5.5: exact parity against the Typed Alien-S twin on legacy-defined inputs
  within the agreed ABI domain, and explicit expected-outcome assertions for both legacy-fault inputs and deliberate
  entry-contract rejections.

**Builtins in freestanding code**

- **Length and slices:**
  - `(mut-bytes-len v) -> i64` accepts both types.
  - `(bytes-view-slice v off n)` accepts both and returns the type it was given.
  - `(mut-bytes-slice v off n)` requires `mut-bytes`.
  - Both `off` and `n` each independently accept `i64`, `s64` or `u64` (matching access indexes). Plain integer literals
    for `off` and `n` default cleanly to `i64` without ambiguity (literals outside `i64` require an explicit `u64` or
    `s64` expression). Both operand typing and literal defaulting are pinned identically in the compiler and
    `alien-eval`.
  - Both slices trap unless `0 <= off <= len` and `0 <= n <= len - off` (negative `i64`/`s64` operands trap).
- **Reads** accept both types:
  - `mut-bytes-u8-at`, `mut-bytes-u16-at` and `mut-bytes-u32-at` return a zero-extended `i64`;
  - `mut-bytes-u64-at` returns `u64`, and `mut-bytes-s64-at` returns `s64`.
- **Writes** require `mut-bytes`:
  - `mut-bytes-set-u8!`, `mut-bytes-set-u16!` and `mut-bytes-set-u32!` take an `i64` or a word, and trap if the value
    does not fit. There is no silent truncation. A proven range, such as a mask, removes the check;
  - `mut-bytes-set-u64!` takes `u64`, and `mut-bytes-set-s64!` takes `s64`. Neither needs a range check.
- **Write result:** a write returns `v`, as in hosted code. The result is an alias of the same view, so V1 and V2 apply
  to it. In tail position of a `void` export (or a `void` private helper), the returned view is discarded automatically.
  A non-`void` function cannot end in a bare write, because returning a view violates V2; it must return a non-view
  value explicitly, such as `(progn (mut-bytes-set-u8! v i b) 0)`.
- **Byte order and alignment:** all loads and stores are little-endian and may be unaligned.
- **Indexes** may be `i64`, `s64` or `u64` (with plain integer literals defaulting cleanly to `i64`, pinned identically
  in the compiler and `alien-eval`). An access of width `w` traps unless `len >= w` and `i <= len - w`, compared
  unsigned. A negative index is a large unsigned value, so it traps.
- **Narrow reads stay raw.** A fixnum form is built only for uses that need one.
- **Rejected at compile time in freestanding code:**
  - `mut-bytes-p`, because views are never `any`;
  - `mut-bytes-i64-at` and `mut-bytes-set-i64!`, which use a possibly boxed `int`. The error names the `s64` form;
  - `mut-bytes-fill!`, `mut-bytes-copy-from!` and `mut-bytes-swizzle4!`;
  - `mut-bytes-color-conv!`, `mut-bytes-yuv420-to-rgba!` and `mut-bytes-png-unfilter-row!`.

**Hosted views**

- The new reads, writes, slices and nullable exports also work in hosted code.
- **Slice descriptor:** a hosted slice is a 48-byte object with the existing `mut-bytes` subtag 96, so there is no new
  heap kind.
  - offset 0: header, with size 48;
  - offset 8: revocation-slot index, read-only bit 64, and a new slice bit 128;
  - offset 16: parent generation;
  - offset 24: owner thread context;
  - offset 32: byte offset from the root base;
  - offset 40: slice length.
- **Slicing** checks parent liveness and owner thread, checks the range, and copies the read-only bit. A slice of a
  slice stores the combined offset from the root, so descriptors never form a chain and hold no GC pointer.
- **Every access** checks liveness and owner thread again. Revoking the root therefore revokes every slice. A slice
  takes none of the 64 revocation slots.
- **Whole-build slice-aware consumption across all hosted `mut-bytes-*` builtins:** because Alien compiles all linked
  `.aln` modules into one whole-program compilation unit, the compiler enables the slice-aware `mut-bytes` resolver
  across **every** hosted `mut-bytes-*` consumer in the linked program whenever **any** module in the build uses
  `mut-bytes-slice`, `bytes-view-slice` or `bytes-view`. A helper in another `.aln` module that only consumes
  `mut-bytes` therefore automatically gets the slice-aware resolver; across separate C or object boundaries, `export-c`
  only passes raw `(ptr, len)` pairs and never heap descriptors. Builds that do not mention any new S2.2 type or builtin
  continue using the unchanged legacy resolver (100% byte-identical under I6):
  - **Predicate:** `mut-bytes-p` returns true for both root `mut-bytes` and hosted slices (all carry subtag 96);
    `bytes-view` is strict and incompatible with `any`, so `mut-bytes-p` rejects `bytes-view` at compile time.
  - **Read-only consumers** (`mut-bytes-len`, `mut-bytes-u8/u16/u32/i64/u64/s64-at`, `bytes-view-slice`, and the source
    view parameter of `mut-bytes-copy-from!`, `mut-bytes-swizzle4!`, `mut-bytes-color-conv!`,
    `mut-bytes-yuv420-to-rgba!` and `mut-bytes-png-unfilter-row!`): accept both `mut-bytes` and `bytes-view` (root or
    slice), resolving `(root_base + slice_offset, slice_len)` after checking root liveness and owner thread.
  - **Write targets** (`mut-bytes-set-u8/u16/u32/i64/u64/s64!`, `mut-bytes-slice`, `mut-bytes-fill!`, and the
    destination view parameter of `mut-bytes-copy-from!`, `mut-bytes-swizzle4!`, `mut-bytes-color-conv!`,
    `mut-bytes-yuv420-to-rgba!` and `mut-bytes-png-unfilter-row!`): accept writable `mut-bytes` (root or writable
    slice), reject `bytes-view` at compile time, and reject read-only bit `64` at runtime.
  - **Fail-closed safety net:** the legacy resolver (used only in builds that do not mention any new S2.2 type or
    builtin) rejects any index word `>= 128`, so a slice descriptor that somehow reached it would fail closed.
  - **Required hosted slice tests:** run legacy hosted builtins (specifically `mut-bytes-fill!` and
    `mut-bytes-copy-from!`) on a live hosted slice (both same-module and cross-module where module A constructs a slice
    and passes it to a `mut-bytes`-only helper in module B), verify writes stay clamped to the slice range, verify
    `bytes-view` as a write target is rejected at compile time, and run the same legacy builtins (including the
    cross-module helper) again after revoking the root view to confirm immediate revocation failure.
- A byte-identity test (including a 9-view legacy hosted export) shows that builds without slices or new S2.2 types
  emit the exact same objects (I6).

**Hosted and freestanding differences**

- **Maximum length:** `2^30` hosted, `2^60 - 1` on freestanding x86-64, and `2^56 - 1` on freestanding AArch64.
- **C prototype:** each function has the same one in both. `c-bytes-view` is `(const uint8_t *p, size_t p_len)`, and
  `c-mut-bytes` drops the `const`.
- **Lifecycle:** hosted objects need `alien_lib_init`. Freestanding objects omit it, so moving a leaf changes the
  caller's setup.
- **Failure:** hosted code reports an Alien error. Freestanding code executes a trap instruction.

**`alien-eval` and `alien-lean`**

- `alien-eval` has no `mut-bytes` builtins today. Wave S2.2c adds both view types, every builtin above, and a test-only
  constructor that builds a view from a string, including null and absent views.
- `alien-lean` covers the word operations and the bounds formulas. It does not model views.

### 4.3 Bounds-Check Elimination

- Typed Alien-S tracks difference facts `a - b <= c` and proves two loop forms check-free (Theorems 1 and 2 in
  [`xa_air_rt_expand.aln`](../../../src/air/rt/xa_air_rt_expand.aln)). That code rewrites `while` source, so it cannot
  run on regular Alien. This design reuses the **fact rules**, not the pass.
- **Facts** come from dominating branches, earlier checks on the same view, and constant ranges.
- **An addition or subtraction adds a fact only with a proof that it does not wrap.**
- **Required loop forms:**
  - ascending loops, `i + K <= len`;
  - descending loops. `mlops_copy_strided_plan` tests `e >= 8` and then reads at `e - 8`, so the pass must carry
    `e <= e0` around the back edge;
  - constant offsets from the loop variable, `e + 32` and `e + 96`, against the check `len >= 192`.
- **The fact set is sparse and bounded.** Each block keeps at most 64 facts, and each query follows at most 8. Past a
  limit the pass drops facts, which keeps a check and never removes one.
- **Propagation is strictly bounded and jointly inductive in both optimizer and verifier.** Dataflow propagation walks
  blocks in reverse postorder with a hard cap of at most 2 fixpoint iterations (`<= 2 * |E|` edge visits). Whenever any
  fact is dropped or widened, every fact derived from it is **transitively dropped** as well (each fact is removed at
  most once, keeping work linear under the 64-fact and 8-step query caps). Retained loop-header facts must be **jointly
  inductive**: after widening, every retained loop fact is re-verified against loop entry and every incoming backedge
  using **only retained facts**; any fact that fails this inductive check (together with its transitive dependents) is
  dropped (keeping its bounds check), and the verifier (`I4`) runs the exact same inductive check and rejects any
  non-inductive loop fact.
- Scaling and correctness tests cover `N`, `2N` and `4N` blocks and accesses, a pinned descending-loop proof fixture
  (`e >= 8` with read at `e - 8` carrying `e <= e0`), an adversarial chained-loop case with shifting bounds, and two
  negative loop fixtures pinned in both optimizer and verifier: (a) a rotating 3-variable loop (`a, b, c = b, c, c + 1`)
  and (b) a two-backedge loop where a second backedge invalidates a header fact on sweep 2, verifying soundness and
  linear compile time in both optimizer and verifier.
- **Activation scope (I6):** the new BCE forms in [`xa_comp_cnt_bce.aln`](../../../src/comp/xa_comp_cnt_bce.aln) run
  **only** on `--freestanding` builds or modules that use at least one new S2.2 type or builtin (`u64`, `s64`,
  `bytes-view`, `bytes-view-slice`, `mut-bytes-slice`, `bytes-view-null?`, `mut-bytes-u64-at`, `mut-bytes-s64-at`,
  `mut-bytes-set-u64!`, `mut-bytes-set-s64!`, or nullable view exports). Existing hosted `mut-bytes` modules without
  these new types or builtins never trigger the new pass forms.
- `len` is an SSA value that no store can change, so a memory write never invalidates a bounds fact.
- Each removed check leaves a fact on the access. The verifier derives it again (Section 5.3).

### 4.4 Contification and Freestanding Frames

- **Rule:** a private function `f` is merged into its caller as blocks when both conditions hold:
  - every self-call of `f` is a tail call;
  - every other call to `f` returns to the same continuation. That means one call site, or several that are all in tail
    position of the same function.
- Without the first condition the rule is unsound. A non-tail self-call needs a new frame for each activation, and a
  jump would overwrite the live one.
- Calls become jumps with block parameters. No code is duplicated, facts from the caller stay visible, and state stays
  in registers.
- **Nested and mutual loops:** the analysis builds one dominator tree over functions and continuations, following Fluet
  and Weeks. A function merges into its immediate dominator.
  - Merging runs iteratively, bottom-up, without recursion on the call graph.
  - The cost is `O(V + E)` in functions and call edges, up to the near-constant factor of the dominator construction.
  - A mutually recursive group merges only if all its internal calls are tail calls and outside calls enter at one
    member. Otherwise the merged loop would be irreducible.
- **Excluded:** exported, address-taken and indirectly called functions, exception handlers, arenas, and certified-body
  boundaries.
- **Negative fixtures:** direct non-tail recursion, mutual non-tail recursion, and two sites with different
  continuations. Each must stay a call and give the right result.
- **Scope and order (I6):** contification runs **strictly on `--freestanding` builds** (never on hosted modules, even
  those using existing `mut-bytes`). It runs **before** bounds-check elimination, so loop facts see the caller's checks.
- The hosted pass `xa-air-opt-l-inline-ro-loop-fns` ([`xa_opt_notes.aln`](../../../src/comp/xa_opt_notes.aln)) stays
  unchanged, after the loop passes. Any hosted build in which no linked module uses new S2.2 types or builtins,
  including hosted `mut-bytes` builds, therefore keeps byte-identical objects (I6); mixed hosted builds that link a
  legacy `mut-bytes` module with a module using S2.2 slices or views may switch `mut-bytes` resolver code in the linked
  build (Section 4.2).
- **Size guard and merged-region cap:** at `-Os` the guard runs **once per disjoint contification-tree root** (maximal
  connected merge region), never per intermediate caller.
  - For each merge root, the guard performs **at most 2 backend compilations per disjoint merge region**: one for the
    **merged root**, and one for the **unmerged root plus all member functions retained by the unmerged choice**,
    keeping the smaller `.text` result.
  - To keep superlinear register-allocator liveness and interval-sorting costs strictly bounded on large merged bodies,
    contification enforces a hard merged-region size cap (`<= 2,048` AIR-L instructions and `<= 256` basic blocks per
    merge root), declining merges that would exceed either cap.
  - Merges are never tested one by one or per intermediate caller, which would cost `O(K * N)`.
  - Nested chain scaling tests at depths `K`, `2K` and `4K` measure and report actual backend compile time and work,
    verifying bounded linear scaling under the cap.
- **Frames:** a freestanding function with no `val` root emits no root count and no `nil` slots. A call-free function
  without spills has no frame.
- One-line private helpers are inlined at `-Os` when the call sequence is at least as large as the body, scoped strictly
  to `--freestanding` builds or modules using the new S2.2 types or builtins (never altering existing hosted `mut-bytes`
  modules).

### 4.5 Hosted and Daemon Boundary (Separate Lane)

- **Typed setters:** the ML library exports one C function per flag, taking the session and an integer. It enforces the
  same session guards and plan invalidation as the text command. Hosted `.aln` calls it with scalar arguments.
- **Raw reads:** `unix-read-bytes-bounded` takes a handle, a byte limit and a timeout. It checks the handle generation
  as `unix-read-line-bounded` does, returns the exact bytes received, and does not rewrite CRLF.
  - Results distinguish data, end of stream, timeout and stale handle.
  - It returns an owned string, so no view outlives the call.
- **C-ABI compatibility:** the freestanding view ABI is the hosted one. Section 4.2 lists the remaining differences.
- **Own gate:** repeat the prototype's benchmark. The daemon stays native unless latency, RSS and size match it.

### 4.6 What Stays Out of the Language

- Regular Alien gains no `while`, `set!` or early `return`.
- Wave S2.3 adds `tools/scripts/als_to_aln.aln`, a codemod from Typed Alien-S to tail loops:
  - loop variables become loop parameters, and code after an early exit moves into the other branch;
  - code reached from two branches becomes a private function, which Section 4.4 merges back without duplication;
  - Typed Alien-S `i64` becomes `s64`, and `+`, `<` and the like become `s64+` and `s64<`;
  - `(slice u8)` becomes `bytes-view`, `(slice u8 mut)` becomes `mut-bytes`, and `slice-null?` selects a nullable export
    form;
  - an unsupported form stops the conversion with a source location. Partial output is never written.
- Every converted function gets a differential test against its original before the original is deleted.
- **Scope:** the candidate ML and mobile files hold 37,896 lines in 64 files.
  - 9 files, 4,407 lines, use `v128` or atomics. They stay Typed Alien-S, in `.als` files once that extension lands.
  - 33,489 lines remain as migration candidates.

## 5. Safety Argument

### 5.1 Lifetime Theorem

**Claim:** in a freestanding module with no `!ffi` function, every access through a view happens during the export call
that received it, and inside the `[base, base + len)` range that the C caller passed.

- **V1, creation:** a view comes only from an export parameter, from a slice of a view, or from a copy. Copies are `let`
  bindings, block parameters, private call arguments, narrowing to `bytes-view`, and the result of a write.
- **V2, use:** a view can only be measured, tested for null, read, written through, sliced or passed on. No operation
  turns it into a word, a `c-ptr` or a `val`. An exported or private function cannot return one.
- **V3, storage:** there is nowhere to keep one. The freestanding audit rejects heap allocation, closures, mutable
  globals, thread-context access and host imports (`xa-fsc-audit-fns`, `xa-obj-fs-validate`). Spill slots end with their
  frame.
- **V4, control:** the module cannot start threads, register callbacks or throw. None of its code runs for this call
  after the export returns.
- **Time:** by V1, every view derives from a parameter of the current export call. By V2 to V4, none survives its
  return.
- **Space:** by induction on V1, every view (root or slice) carries its own immediate checked `(base, len)` range inside
  its parent. The entry checks cover the root, the slice check covers each step, and every access checks against that
  immediate view's exact `len` (never substituting a parent root's length). The entry checks also exclude wrapping,
  including into an AArch64 tag byte.

This is why freestanding code needs no revocation. Hosted code can store a view in the heap, so hosted revocation stays.

### 5.2 Limits of the Claim

- **C caller contract:** the memory must be live, at least `len` bytes long, and free of data races. The compiler cannot
  check this. It is the same contract as a Typed Alien-S slice.
- **`!ffi` functions are outside the claim.** Raw `ffi-*` operations can read and write any address. `ffi-write-ptr` can
  store a `c-ptr` in caller memory, so V2 forbids converting a view to a pointer.
- **Overlap:** two view parameters may alias. Bounds stay correct, but the optimizer must not assume that they are
  disjoint.
- **Changing input:** if another thread rewrites the buffer, two reads of one byte may differ. A length comes from a
  register, so bounds still hold. A parser should read a field once, then validate and use that value. I4b keeps that
  one read.
- **Pointer tags on x86-64** (LAM) are not supported. A tagged pointer there is treated as an ordinary 64-bit address.

### 5.3 AIR-L Invariants

The AIR-L verifier sees views as pairs, so it checks everything that depends on their identity:

- **I1, isolation:** no word or view component reaches a `val` operand, result or root slot, except through a conversion
  from Section 4.1.
- **I2, no boxes:** in a freestanding module that uses words or views, no function can reach a box or tag helper. The
  rule covers the **whole module** and follows the call graph, so a helper cannot box on behalf of a word function. The
  audit already keeps an allowlist (`xa-fsc-rt-allowed-p`), and this narrows it. The 32-box trap is unreachable in such
  modules.
- **I3, exact pairing:** every view use and every incoming block-parameter or call edge must carry the exact checked
  `(base, len, mode)` triple of that immediate view (whether root or slice).
  - Block parameters carry `base` and `len` together as a typed view pair, and each incoming edge must supply the
    `(base, len)` pair of the same immediate view with compatible `mode` (`mut-bytes` may narrow to `bytes-view`).
  - Value numbering may substitute `len` **only** with an SSA value proven equal (`len' == len`) to that immediate
    view's checked length, never strictly larger (such as swapping a parent root's length onto a subslice, which would
    allow an out-of-bounds read past the slice) and never strictly smaller (silent shortening).
- **I3b, checked derivation:** every view in use derives from a checked root.
  - Each root has all its entry checks on every path to its first use, or an entry check that returns `err` or an absent
    view.
  - Each slice has its containment check.
  - The verifier follows both through copies, joins and private calls.
- **I4, dominated checks:** every view access has a dominating check, or a fact that the verifier derives again without
  trusting the optimizer (within the bounded 2-iteration cap of Section 4.3, with transitive drop on widening and the
  exact same jointly inductive loop-header check against entry and every incoming backedge using only retained facts,
  rejecting any non-inductive loop fact).
- **I4b, single fetch:** each dynamic evaluation of a source read executes at most one load, and every check and
  downstream use within that evaluation shares that single loaded value (a loop body may still execute one load per
  iteration, and dead reads may execute zero). No pass may duplicate, rematerialize or fold a read into a second load
  for the same evaluation; otherwise a concurrent writer could pass a check with one value and use another.
- **I5, mode:** no store uses a view whose origin or type is `bytes-view`.
- **I6, no regression:** any hosted build in which no linked module uses the new S2.2 types or builtins (including
  existing hosted `mut-bytes` builds and legacy 9-view `c-bytes-view`/`c-mut-bytes` exports), compiled without
  `--freestanding`, emits a byte-identical object. Module-local optimizer restrictions remain separate: contification
  (`--freestanding` only), the new BCE forms, the `-Os` one-line helper rule, and the 16-word view parameter cap never
  fire on hosted modules without new S2.2 types or builtins; however, a mixed hosted build that links a legacy
  `mut-bytes` module with a module using S2.2 slices or `bytes-view` may switch `mut-bytes` resolver code across the
  linked build (Section 4.2). The one compatibility exception is the reserved type names in Section 4.1.

### 5.4 MIR Invariants and Post-AIR Trust Boundary

MIR has registers and stack slots, not views. Its verifier checks what instruction selection, register allocation and
frame layout can break:

- **M1, raw and root separation:** no register or slot that holds a raw word or view component is in a root map.
- **M2, no box helpers:** no call or relocation in the object targets a box or tag helper.
- **M3, frames:** `alien-ir-verify --strict-unpriv` accepts every frame, spill slot, saved register and stack
  adjustment.
- **M4, stack arguments:** ML planning passes 9 integer words. That is 3 on the stack on System V x86-64 and 1 on
  AArch64. The verifier checks that caller and callee agree on every `fs-stack` slot and on alignment.
- **M5, exact-width single-access lowering and S2.2 verification boundary:** AIR-L verifies `I1` to `I5` (including
  `I3b` and `I4b`), and the MIR verifier enforces `M1` to `M5`: instruction selection and MIR passes must lower each
  verified `mut-bytes-*-at` or `mut-bytes-set-*!` directly to one exact-width (`1`, `2`, `4` or `8`-byte) unaligned load
  or store preserving the exact checked address operand (`base + i`), exact width, and single-load access binding up
  through MIR, without substituting an unchecked base or displacement, widening the access width, splitting or
  duplicating the memory op, or re-loading an index or fetched value. The **final machine-code encoder** (MIR to machine
  bytes) is explicitly part of the S2.2 trusted computing base (matching the rest of the compiler; closed by Lean
  `freestandingLeaf` translation validation before S2.3 bulk migration). `M5` is enforced by MIR verification and
  explicit post-AIR mutant tests covering a widened access, a duplicated load, a re-loaded index, and a same-width
  wrong-address/displacement substitution.

The CLI attaches `--strict-unpriv` only to Typed Alien-S builds today. S2.2 attaches it to freestanding word and view
modules on both targets.

**Negative fixtures.** Each invariant needs inputs that must be rejected. At minimum:

- a word in a root slot, and a box helper two calls away from a word function;
- an enlarged `len` (including swapping a parent root's `len` onto an `(off=7, len=1)` subslice), a silently shortened
  `len`, and a block join that cross-wires `(base, len)` from two distinct views;
- a missing entry check, a missing slice check, a removed access check, and a non-inductive loop fact (rotating
  3-variable loop `a, b, c = b, c, c + 1` and two-backedge sweep-2 invalidation loop);
- a duplicated load between a check and its use in AIR-L, plus post-AIR mutant fixtures that widen a verified load/store
  width, duplicate the load, re-load an index/fetched value, or substitute a same-width wrong address/displacement in
  MIR;
- a write through a `bytes-view`, and a view returned from a function;
- a wrong `fs-stack` offset.

### 5.5 Verification Plan and Its Limits

- **Fixed point:** Stage-2 == Stage-3, byte for byte.
- **Translation validation:** `make verify-tv` and `make test-tv` stay green on x86-64 and AArch64.
  - This does **not** certify freestanding objects. `--verify-compile` rejects `--freestanding` today.
  - Until that changes, AIR-L verifies `I1` to `I5` (`I3b`, `I4b`) and MIR verifies `M1` to `M5` (with post-AIR `M5`
    mutant tests, including same-width wrong-address/displacement mutants, and differential/boundary tests), while the
    final MIR-to-bytes machine-code encoder remains explicitly in the S2.2 trusted computing base (matching the rest of
    the compiler), not certified by Lean. No document may claim otherwise.
  - `TvElfObj.lean` already has a `freestandingLeaf` object profile that later work can connect.
  - Certificates are **not** required for S2.2 or for a pilot batch of at most 3 leaves. They are required before bulk
    migration of shipped parsers, unless the maintainer waives them in writing.
- **Lean:** a small Init-only module proves the arithmetic behind 5.1. It covers the check formulas, not the compiler:
  - an access that passes the check stays in range, and a slice stays inside its parent;
  - on x86-64, the entry checks imply `base + len < 2^64`;
  - on AArch64, `eff != 0` when `len > 0` and `eff + len <= 0x00ff_ffff_ffff_ffff`, and the emitted test on `len` is
    equivalent. It follows that `base + i` keeps the tag byte for every `i < len`.
- **Differential and boundary tests:** each kernel runs natively on x86-64, under `qemu-aarch64` on AArch64, and against
  `alien-eval`, split cleanly into two distinct harnesses:
  - **Bucket (a), agreed-ABI legacy-defined parity:** exact parity against the Typed Alien-S twin on all legacy-defined
    inputs within the agreed ABI domain (valid non-wrapping buffers with `len <= 2^60 - 1` on x86-64 and
    `len <= 2^56 - 1` on AArch64, scalar words around `2^60`, `2^63` and `2^64`, lengths around every access width,
    tagged pointers on AArch64, `(NULL, 0)`, and nullable-export null or negative-length inputs where the agreed
    contract preserves the legacy error return).
  - **Bucket (b), explicit expected-outcome tests (legacy faults and deliberate entry-contract rejections):** tests
    directly against the new `.aln` contract (checked trap, declared error return, or absent view) for BOTH (i) inputs
    where the legacy Typed Alien-S leaf faulted with an unchecked `SIGSEGV` (such as `(NULL, 1)` on `stp_as_utf8_valid`,
    never counting an unchecked legacy `SIGSEGV` as equivalent to a checked trap) AND (ii) **all deliberate
    entry-contract rejections** -- such as `len >= 2^60` on x86-64 (`len >= 2^56` on AArch64), wrapping buffers with
    `base + len >= 2^64` (or `eff + len > 2^56 - 1` on AArch64), or `(NULL, > 0)` on non-nullable exports -- **even when
    a legacy leaf happened to return an early error code before reading** (for example,
    `am_codec_s_scan(&b, 1LL<<60, 0, 3) -> 0`).
  - Checked trap cases in the new `.aln` leaf (out-of-bounds slices, narrow-store overflow, division by zero, and
    `word->i64-checked` overflow) are verified as defined traps against `alien-eval` and explicit expected-trap tests.

## 6. Go/No-Go Gate and Rollout

### 6.1 S2.1: Unboxing Fixes and Diagnostics (in progress)

- Improves the existing pass and reports values that stay boxed. It helps current code and does not depend on this
  design.
- Nothing has landed yet, so this document assumes no gain from it.

### 6.2 S2.2a: Mandatory Blocking Spike

This wave decides whether the rest of S2.2 happens. No S2.2b, S2.2c or S2.2d code is written before it passes.

- **Checked in:** the three kernels, their Typed Alien-S twins, the two-part differential and expected-outcome tests
  (Section 5.5), the frozen `-O2` dynamic-instruction input corpus, and a size and instruction runner under
  `bench/freestanding_words/`. Both the twin sizes and the dynamic-instruction corpus are frozen in S2.2a.
  - For each of the three kernels, the frozen instruction corpus holds two separate deterministic input sets: (a) a
    **normal/valid hot-path set** (representative multi-dimension strided layouts for ML planning; valid ASCII and
    multi-byte UTF-8 payloads plus valid safetensors headers for ML formats; representative multi-record frame buffers
    for the mobile codec), and (b) an **error/boundary set** (invalid UTF-8 sequences, truncated headers, boundary
    lengths and early-reject inputs).
  - The runner aggregates total kernel instructions per split (after subtracting harness loop overhead) and reports the
    **normal-path ratio** and the **error-path ratio** separately for every kernel and target, so fast early exits on
    error inputs can never mask a slow hot path.
- **Throwaway:** contification, bounds-check elimination, entry checks, and as much of the word and view lowering as the
  kernels need. This stays on a scratch branch that never lands.
- **Real pipeline:** the kernels are regular `.aln` compiled by the freestanding `.aln` path. A Typed Alien-S proxy does
  not count.
- **Pass:** ML planning **and** the mobile codec at **`<= 1.35x`** of their twins at `-Os` on **both** targets, with all
  checks on:
  - ML planning: `<= 1,248 B` on x86-64 and `<= 912 B` on AArch64;
  - mobile codec: `<= 345 B` on x86-64 and `<= 367 B` on AArch64.
- It also requires zero mismatches on Bucket (a) (agreed-ABI legacy-defined parity) and all Bucket (b) explicit
  expected-outcome tests passing (both legacy-fault inputs, never equating an unchecked `SIGSEGV` with a checked trap,
  and all deliberate entry-contract rejections), natively on x86-64 and under `qemu-aarch64`.
- The spike publishes ML formats, `-O2` size and `-O2` instructions (both normal-path and error-path splits), so a later
  miss is visible early.
- **Fail:** one miss is a No-Go for S2.2b to S2.2d. The panel may review a changed design, but it may not average or
  waive the result.
- The limit is below the final `1.5x` to leave room for what the spike omits.

### 6.3 S2.2b to S2.2d and the Final Gate

Waves after S2.2a passes, each reviewed separately. The budget is net new hand-written lines in `src/`:

- **S2.2b, words:** Section 4.1 in the compiler, `alien-eval` and `alien-lean`, with I1, I2, I6, M1 and M2. Budget:
  `900` lines.
- **S2.2c, views:** Section 4.2 on hosted and freestanding targets, with I3, I3b, I4, I4b, I5, M3, M4 and M5. Budget:
  `1,500` lines.
  - Named deliverable: `bytes-view`, `mut-bytes`, all view builtins and the test constructor in `alien-eval`.
- **S2.2d, code shape:** Sections 4.3 and 4.4. Budget: `1,300` lines.
- **S2.2h, hosted lane:** Section 4.5. Independent, with its own gate and budget.
- A wave that exceeds its budget returns to the panel before it lands.

**Go** requires every kernel to pass every line below, with all bounds and entry checks on.

`-Os` size, `<= 1.5x` of the twin:

- ML planning: `<= 1,387 B` on x86-64 and `<= 1,014 B` on AArch64.
- ML formats: `<= 1,009 B` on x86-64 and `<= 966 B` on AArch64.
- Mobile codec: `<= 384 B` on x86-64 and `<= 408 B` on AArch64.

`-O2` size, `<= 1.5x` of the twin, because these leaves ship at `-O2`:

- ML planning: `<= 1,498 B` on x86-64 and `<= 1,008 B` on AArch64.
- ML formats: `<= 985 B` on x86-64 and `<= 1,008 B` on AArch64.
- Mobile codec: `<= 432 B` on x86-64 and `<= 402 B` on AArch64.

`-O2` instructions executed, relative to the twin on the frozen S2.2a corpus:

- Hard ceiling: `<= 1.5x` on **each** kernel, **each** target, and **both** corpus splits (normal/valid hot-path set
  and error/boundary set, reported separately and never pooled so fast early exits cannot mask a slow hot path). Target:
  `<= 1.25x` on the normal hot-path set.
- x86-64 counts user-mode instructions. AArch64 counts guest instructions under `qemu-aarch64`.
- The runner subtracts the cost of its own call loop from both sides. Neither the corpus nor the aggregation rule may be
  edited after S2.2a to pass the gate.

It also requires:

- zero Bucket (a) agreed-ABI legacy-defined differential mismatches, all Bucket (b) explicit expected-outcome tests
  passing (legacy-fault inputs and deliberate entry-contract rejections), zero box helpers in the three objects, and no
  trap on any valid input;
- all of Section 5.5, and `make check-perf-guard` with no raised compile-time or user-binary budget.

Rules that keep the gate honest:

- One miss is a **No-Go**. Nothing is averaged across kernels, targets or metrics.
- The `.aln` kernels move to words and views once and keep their S2.2a function split. After that, neither they nor the
  twins are edited to pass.
- If Typed Alien-S improves meanwhile, the frozen sizes decide the gate and the new ratios are published beside them.
- The Wasm32 ratio is published but does not bind. Regular `.aln` has no freestanding Wasm32 target until S2.3, so S2.2
  reports proxies. S2.3 reports real numbers before any Wasm leaf moves.

**On No-Go:** no file migrates and S2.3 does not start. Typed Alien-S stays the dialect for these leaves. S2.2b and
S2.2c stay only if removing the 32-box trap justifies their source size on its own. Otherwise they are reverted.

### 6.4 S2.3: Targets and Migration (only after Go)

- Regular `.aln` on the four `*-none` targets, starting with `wasm32-none`.
  - Typed Alien-S passes a slice there as `(i32, i64)`, but `size_t` is 32 bits on Wasm32. S2.3 must choose one view ABI
    before any Wasm leaf moves, because the choice changes the C prototype.
- `f32` parameters and `struct-layout` field access over views.
- The `als_to_aln.aln` codemod, then a pilot batch of at most 3 leaves, then bulk migration in small batches.
- Each batch must pass its differential tests and must not grow its library beyond `1.5x` of the `.text` it replaces.
- Bulk migration of shipped parsers waits for Lean certificates of freestanding objects, or for a written maintainer
  waiver.

## 7. Compile Time and Compiler Size

- Modules without word types, views or `--freestanding` pay one linear scan at most.
- Contification analysis is linear in functions plus call edges. Both optimizer and verifier BCE propagation run in
  reverse postorder with a hard 2-iteration (`<= 2 * |E|`) edge cap and bounded per-block facts (64 per block, 8 per
  query), transitively dropping dependents whenever a fact is widened and re-verifying jointly inductive loop-header
  facts (each fact removed at most once), so work is strictly `O(|V| + |E|)`. Neither rebuilds the CFG per candidate.
- The `-Os` size guard runs once per disjoint contification-tree root, performing at most 2 backend compilations per
  disjoint merge region (one merged root, one unmerged root plus retained members) and enforcing a hard merged-region
  size cap (`<= 2,048` AIR-L instructions / `<= 256` blocks per merge root, declining larger merges) so superlinear
  register-allocator liveness and interval-sorting costs remain strictly bounded; `K`/`2K`/`4K` nested-chain scaling
  tests report actual backend time and work.
- Word-typed functions skip the AIR-L unboxing search, because their representation is already known.
- No new AIR opcode. Any new source module updates `COMPILER_MODULES` and its mirrors, and stays under the line caps.

## 8. Alternatives Considered

- **Keep improving the unboxing pass.** Useful as S2.1, but a missed pattern stays silent and can still trap. The
  two-pattern spike gained at most `8%`.
- **Word types and views without contification.** With entry checks, the proxy puts ML planning at `1.95x` and `2.17x`,
  and the mobile codec at `1.59x` on x86-64. It fails the gate.
- **One set of sign-agnostic operations for both word types.** This was the v1 design. It contradicts erasure to `int`.
- **Infer read-only parameters instead of a second view type.** This was also in v1. It needs a call-graph pass, and an
  edit in one function can break an export elsewhere.
- **A boxed `u64` heap kind.** Rejected again. Freestanding code has no heap, and hosted code already has BigInt.
- **Add `while`, `set!` and `return` to regular Alien.** Makes porting a rename, but ends purity by default and weakens
  Lean extraction and parallelism for every program.
- **Use hosted `--lib`.** At `55x` or more, it does not fit small leaves.
- **Keep Typed Alien-S for all leaves.** This is the fallback on No-Go. It is sound and small, but it keeps two dialects
  for scalar code.
- **Borrow types or lifetime parameters.** More general than needed. Section 5.1 holds because freestanding code has
  nowhere to store a view.

## 9. Non-Goals

- SIMD, atomics, MMIO, interrupts, static storage and privileged instructions in regular Alien.
- Faster hosted views, or removal of hosted revocation.
- Words in containers, closures, generics or actor messages.
- Protection from a C caller that passes a wrong length or a dangling pointer.
- Moving ML daemon planning or execution into hosted Alien.

## 10. Finalized Architectural Decisions

Every design decision for S2.2 is settled; S2.2a answers the sole remaining empirical question (whether the real
freestanding `.aln` pipeline clears the gate):

- **Binding dual-target gate:** `<= 1.35x` at `-Os` in the mandatory S2.2a blocking spike (ML planning and mobile codec)
  and `<= 1.5x` across `-Os` size, `-O2` size and `-O2` instructions (with a `<= 1.25x` hot-path target and separate
  normal-path / error-path corpus reporting) on both x86-64 and AArch64.
- **Words and conversions:** separate `u64` and `s64` operations with domain-exact wrapping (`to-u64`, `to-s64`,
  `word->i64-checked`, `word->int`), strict non-gradual typing, direct calls only, and no mixed `u64`/`s64` operands
  (including shift/rotate counts).
- **Views, bounds and nullability:** distinct `bytes-view` (read-only) and `mut-bytes` (writable, narrows one-way) types
  with maximum length `2^60 - 1` on freestanding x86-64, `2^56 - 1` on freestanding AArch64 (`eff = base &
  0x00ff_ffff_ffff_ffff`), and `2^30` hosted; non-droppable null check whenever `len > 0`; shared cold trap and nullable
  exports (`c-bytes-view?` / `c-mut-bytes?`) testing `base_eff == 0` consistently on AArch64; 48-byte hosted slice
  descriptors consumed through a whole-build slice-aware resolver across all hosted `mut-bytes-*` builtins.
- **Exact pairing and post-AIR trust boundary:** AIR-L verifies `I1` to `I5` (`I3` exact immediate `(base, len, mode)`
  pairing with `len' == len` only, `I3b` checked derivation, `I4` dominated bounds, `I4b` single fetch); MIR verifies
  `M1` to `M5` (exact checked address operand, exact `1`/`2`/`4`/`8`-byte width, and single-load access binding, with
  negative and mutant fixtures including same-width wrong-address/displacement mutants), while the final MIR-to-bytes
  encoder stays explicitly in the S2.2 trusted computing base until Lean `freestandingLeaf` translation validation for
  S2.3 bulk migration.
- **Linear codegen passes and I6 isolation:** contification runs strictly on `--freestanding` before BCE with a
  root-level `-Os` size guard (at most 2 backend compilations per disjoint merge region, plus a hard merged-region size
  cap of `<= 2,048` AIR-L instructions / `<= 256` blocks per merge root); BCE propagation is capped at 2 reverse-postorder
  iterations (`<= 2 * |E|`) with transitive drop on widening and jointly inductive loop-header verification in both
  optimizer and verifier; any hosted build in which no linked module uses S2.2 features (including existing hosted
  `mut-bytes` builds and legacy 9-view exports) stays byte-identical under I6, while mixed hosted builds linking a
  legacy module with an S2.2 slice/view module may switch `mut-bytes` resolver code in the linked build (Section 4.2).
- **Lean certificate sequencing:** required before bulk migration of shipped parsers (unless waived in writing by the
  maintainer), not for S2.2 or the pilot batch of at most 3 leaves.
