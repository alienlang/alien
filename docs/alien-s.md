<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-lang-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-lang-banner-light.svg">
    <img src="assets/alien-lang-banner-light.svg" alt="Typed Alien-S: No-GC Native Systems & Runtime Leaf Subset" width="440">
  </picture>
</p>

# Typed Alien-S: No-GC Systems & Runtime Leaf Subset

[Docs Index](README.md) · [AIR Reference](air.md) · [Compiler Internals](internals.md) · [Why Alien Is Fast](why-alien-is-fast.md) · [Dual-Body Verified Hardware Leaves](verified-hardware-leaves.md) · [AlienOS Design](designs/os/alien-os-design.md) · [Freestanding & Lean Design](designs/compiler/alien-s-freestanding-lean-design.md) · [All Benchmarks](benchmarks.md)

**Typed Alien-S** is Alien's no-GC, unboxed, bounds-checked native leaf dialect for writing runtime hot paths, freestanding Ring-0 microkernels, hardware abstraction layers (HALs), storage leaves, and interrupt handlers. It is designed to feel like Alien at the source level and like C at the memory boundary: unboxed 64-bit scalars, borrowed byte slices, automatic bounds-check elimination, zero implicit heap allocation, and zero register or instruction-encoding boilerplate.

> **Trust Boundary:** Typed Alien-S is a **trusted runtime and kernel authoring interface**, not a standalone CLI language or a sandbox for untrusted code. Bounds and alignment checks defend against logic bugs and malformed buffer data, while callers remain responsible for passing valid live memory spans and appropriate hardware mappings.

## Table of Contents

1. [Where Typed Alien-S Fits in the Alien Stack](#where-typed-alien-s-fits-in-the-alien-stack)
2. [Types, Borrowed Slices, and Calling ABI](#types-borrowed-slices-and-calling-abi)
3. [Surface Language Reference](#surface-language-reference)
4. [Multi-Leaf Modules: `struct-layout` and `call-leaf`](#multi-leaf-modules-struct-layout-and-call-leaf)
5. [Bounds-Check Elimination and Leaf Codegen](#bounds-check-elimination-and-leaf-codegen)
6. [Module-Level Static Storage, TLS, and Wasm32 Linear Memory](#module-level-static-storage-tls-and-wasm32-linear-memory)
7. [Checked MMIO and hardware fences](#checked-mmio-and-hardware-fences)
8. [Checked 64-Bit Atomic Slice Operations and ISR Leaves](#checked-64-bit-atomic-slice-operations-and-isr-leaves)
9. [Privileged and ISA Intrinsics](#privileged-and-isa-intrinsics)
10. [Real-World Leaf Patterns and Verified Performance](#real-world-leaf-patterns-and-verified-performance)
11. [Compilation Pipeline, Runtime Integration, and Verification](#compilation-pipeline-runtime-integration-and-verification)

---

## Where Typed Alien-S Fits in the Alien Stack

Alien separates high-level application code from low-level runtime, bare-metal, and GPU code through four cleanly layered dialects that share the same S-expression tooling and verification discipline:

- **Ordinary Alien ([`language-guide.md`](language-guide.md)):**
  - Pure, immutable, GC-managed language with tagged values, gradual-to-strict types, affine `!T` in-place reuse, scoped `(with-arena ...)`, capabilities, green actors, and 12 hosted native/WebAssembly/AlienOS targets (16 canonical targets total including the four freestanding targets below).
  - Best for applications, standard libraries, compilers, databases, web services, UI, and pure decision kernels.
- **Typed Alien-S (this page; [`xa_air_rt_expand.aln`](../src/air/rt/xa_air_rt_expand.aln)):**
  - No-GC, allocation-free, safepoint-free leaf subset over unboxed `i64` scalars and borrowed `(slice u8)` / `(slice u8 mut)` views, lowered directly through `AIR-L` to x86-64, AArch64, and WebAssembly 32-bit relocatable objects (including first-class freestanding bare-metal targets `x86-64-none`, `aarch64-none`, `aarch64-apple-none`, and `wasm32-none`).
  - Enforces checked memory, alignment, MMIO, and atomic access with automatic difference-constraint bounds-check elimination, verifiable under `alien-ir-verify --strict-unpriv`.
  - Best for runtime byte/string/numeric leaves, freestanding Ring-0 KVM microkernels, NVMe/ACPI/FDT/GICv3 HAL drivers, AlienFS data-plane leaves, and bare-metal verified-boot Stage-1 kernels.
- **Alien-S v2 ([`xa_air_rt.aln`](../src/air/rt/xa_air_rt.aln), [`air.md`](air.md#9-the-runtime-in-alien-s-v2)):**
  - Lower-level, unsafe privileged runtime `routine` DSL supporting `ptr`, `val`, `f64`, explicit tag/header manipulation, GC safepoints, Thread Context (`TC`) slots, and raw `(sys ...)` syscalls.
  - Typed Alien-S expands into a safe, restricted subset of Alien-S v2 `routine` forms; Alien-S v2 itself is reserved for the allocator, GC, runtime syscalls, and tagged-value intrinsics.
- **Alien-S-GPU ([`lib/ml/gpu_ir.aln`](../lib/ml/gpu_ir.aln), [`lib/ml/defkernel.aln`](../lib/ml/defkernel.aln)):**
  - Pure (`--caps none`) GPU kernel IR compiling to PTX, Metal, Vulkan, and C11 with static 32-bank shared-memory verification and 0-spill `ptxas` gating.

### Source Files: `.aln` and `.als`

Typed Alien-S source may use either extension. `.als` names the dialect in the file name; `.aln` keeps working unchanged
and needs an explicit flag. No existing file has to be renamed.

- **`.als` implies `--alien-s`** in `build/alien` when `--out-obj`, `--out-bin` or `--lean` is given, and in
  `build/alien-lean`. Passing `--alien-s` as well is allowed. A `*-none` target selects it for native compilation of
  either extension; `--lean` on a `.aln` file still needs `--alien-s`.
- **`.aln` never implies it.** Pass `--alien-s` or a `*-none` target, as before.
- **Every other mode treats both alike:** `--run`, `--out-elf` on a hosted target, `--xao-cache`, `--fmt`, `--render`,
  `alien-run`, `alien-fmt`, `alien-render`, `alien-verify`, `alien-ir-verify` and `alien-opt` read the file as they would
  a `.aln` file. A Typed Alien-S leaf given to a hosted mode therefore fails as it does today.
- **Hosted-only flags fail:** `--file leaf.als --lib --out-obj leaf.o` is an error, not a silent switch to hosted mode.
- **Editors:** `alien-lsp` checks a `.als` document with `--alien-s` and reports it clean when any supported target accepts
  it. A `.als` file that only wraps leaves in quoted hosted defs (`--quoted-def`) gets the regular check.
- **Module imports (hosted and LSP):** `(import a.b)` resolves `a/b.aln` or `a/b.als` (including topic folders under a
  marked library root) through `devtools.mod_path` for hosted compilation (`--run`, `--bin`, `--out-elf`, hosted
  `--out-obj`, `alien-run`, `alien-opt`, `alien-mvc`, `alien-tv`) and `alien-lsp`. Native `--alien-s` and freestanding
  (`*-none`) leaf builds remain standalone single-file compilations and reject `--lib-dir`. If both `m.aln` and `m.als`
  exist for the same module path (in one directory, between an exact path and a topic folder, across topic folders, or
  across library roots), lookup fails closed and names both files. The entry directory is checked first by exact path
  before any library root (so an unambiguous entry-local file wins without checking library roots), while
  `library-files` still rejects any exact-vs-topic collision inside a library root. Dotfiles such as `.als`, `dir/.als`,
  or `.hidden.als` are never treated as modules. Lookup uses exact lowercase `.aln`/`.als` names on case-sensitive filesystems (Linux);
  `library-files` rejects uppercase `.ALN`/`.ALS` and mixed-case module names so case-insensitive filesystems
  (macOS/Windows) stay collision-free.
- **Repository gates:** the size ratchet, module lists, doc link sync and LOC counters treat `.als` as Alien source with
  the `.aln` limits. Phase 0 and `devtools.mod_path`'s `library-files` reject a `foo.aln` beside a `foo.als` under
  `src/`, `tools/` or `lib/`.

[`alien_s_als_tooling_test.aln`](../tests/multi_target/alien_s_als_tooling_test.aln) compares both extensions through every tool.

```bash
build/alien --file leaf.als --out-obj leaf.o --verify-ir
build/alien --file leaf.aln --alien-s --out-obj leaf.o --verify-ir   # the same object
```

---

## Types, Borrowed Slices, and Calling ABI

Typed Alien-S intentionally keeps its type universe minimal so every value maps directly to general-purpose CPU registers with zero boxing or GC metadata:

- **Default scalar type (`i64`):**
  - Unboxed 64-bit two's-complement integer (wrapping arithmetic, no BigInt promotion); by default all local variables, intermediate expressions, and return values are `i64` (with `u64` parameter/local annotations for explicit unsigned intent).
  - Integer literals must fit within signed 64-bit range (`-2^63 .. 2^63 - 1`, or full unsigned 64-bit `0x...` hex literals).
- **32-bit integers (`i32`, `u32`) and `void`:**
  - `i32` and `u32` are valid parameter and return types of any leaf and any `extern-leaf`, exported or not. They match
    C's `int32_t` and `uint32_t`. Inside a leaf the value is an ordinary 64-bit integer.
  - The C ABIs leave the upper 32 bits of such a register or stack slot undefined, so a leaf extends each parameter on
    entry and extends its result before `ret`, and a caller extends the result of an `extern-leaf`. The compiler drops an
    extension that nothing needs.
  - `(return e)` wraps `e` to 32 bits, as a C cast does. A `call-leaf` argument must fit: a literal out of range is a
    compile error, and any other value traps.
  - Wasm32 passes these values as a native `i32`. Apple arm64 packs `i32` and `u32` arguments past the eighth integer
    register 4 bytes apart, and the compiler follows that layout. An `f32` or `f64` argument between two of them travels
    in a register and takes no stack space.
  - `-> void` declares a leaf without a result. It ends with `(return)` or by reaching its last statement, and a
    `call-leaf` to it is a statement, never a value. The leaf clears `rax` or `x0` before it returns, so no stack or
    static address leaves in that register.
- **Opt-in unboxed FP and portable `v128` SIMD (`--allow-fp-simd`, non-ISR leaves only):**
  - Enables unboxed `f32`/`f64` scalar parameters, locals, and returns (up to 8 FP params), `(slice f32|f64 [mut])` and `(ptr f32|f64 [mut])`, and portable 128-bit `v128`/`f32x4`/`f64x2`/`u8x16`/`i16x8`/`i32x4`/`i64x2` SIMD locals across x86-64 (SSE/SSE2/SSSE3), AArch64 (ARMv8 NEON), and `wasm32-none` (SIMD128), plus guarded 256-bit `v256` locals on x86-64 (AVX2 + FMA3 + F16C) and scalar `f16`/`bf16` conversions; see the opt-in `--allow-fp-simd` specification under [Freestanding Bare-Metal Targets & Direct Lean 4 Extraction](#freestanding-bare-metal-targets--direct-lean-4-extraction). On x86-64 ELF targets it also enables 512-bit [`v512` SIMD](#x86-64-v512-simd-avx-512-vnni-and-bf16).
- **Borrowed byte slices (`(slice u8)` and `(slice u8 mut)`):**
  - Valid in parameter positions only (never stored in locals or returned).
  - `(slice u8)` is read-only: any `put*!`, `field-put!`, `mmio-put-*!`, or mutating `atomic-*!` form on it is rejected at expansion time.
  - `(slice u8 mut)` opts into checked in-place writes and narrows automatically to `(slice u8)` when passed to a read-only `call-leaf` parameter.
  - Slices are borrowed views, not heap-allocated Alien `slice` objects: passing one copies zero bytes and performs zero allocation.
- **Two-word flattened ABI:**
  - Every `(slice u8)` or `(slice u8 mut)` parameter flattens into two consecutive 64-bit ABI arguments: a raw base address word (`base`) followed by a signed byte length (`len`).
  - Under `xa-air-rt-s-expand-mod`, module leaves use a raw single-result ABI (`no-tc`, compatible with C SysV x86-64 and AAPCS64 register conventions) and never touch Alien's Thread Context or multiple-value slots.
  - Every module leaf signature is capped at **16 flattened ABI words** (each `i64` or `(ptr ...)` counts as
    1 word; each `(slice u8)` / `(slice u8 mut)` flattens to 2 words `(base, len)`). Up to 6 words pass
    strictly in integer argument registers on SysV x86-64 (`rdi, rsi, rdx, rcx, r8, r9`) and up to 8 words
    on AAPCS64 (`x0..x7`), with words beyond the register count passed in order on the 16-byte-aligned
    outgoing stack (`[rsp + 8*j]` / `[sp + 8*j]`, read by the callee at `[rbp + 16 + 8*j]` /
    `[x29 + 16 + 8*j]` under the `fs-stack` Tier-2 ABI; standalone runtime leaves have no 16-word cap).
  - Target & tool scope: Typed Alien-S (`--alien-s` and `*-none`) targets x86-64 ELF (`x86-64-none`,
    `x86-64-linux`), AArch64 ELF/Mach-O (`aarch64-none`, `aarch64-linux`, `aarch64-apple-none`,
    `aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-linux-android`), Windows x64 COFF
    (`--alien-s --target x86-64-windows`, see [Windows x64 Objects](#windows-x64-objects)), and freestanding LLVM
    WebAssembly relocatable `.o` (`wasm32-none`), failing closed on hosted `wasm32-unknown-unknown` /
    `wasm32-wasi`. Direct Lean 4 extraction (`alien-lean --alien-s`) supports `i64`, `(slice u8)`, and
    `(slice u8 mut)` up to 16 flattened ABI words and fails closed on raw `(ptr ...)` parameters.
  - Standalone runtime leaves expanded via `xa-air-rt-s-expand` retain Alien's internal runtime ABI.

```lisp
;; Counts zero bytes in a borrowed buffer with zero GC, zero allocation, and elided bounds checks.
(def count-zero ((bytes (slice u8))) -> i64
  (let* ((i i64 0)
         (count i64 0))
    (while (< i (len bytes))
      (if (= (at bytes i) 0)
        (set! count (+ count 1)))
      (set! i (+ i 1)))
    (return count)))
```

---

## Surface Language Reference

The expander ([`xa_air_rt_expand.aln`](../src/air/rt/xa_air_rt_expand.aln)) is a strict **whitelist**, not a general macro system: any unrecognized form, allocation, tagged value, closure, raw pointer cast (apart from the `(values (ptr ...) ...)` return below), or inline assembly is rejected at expansion time. Identifiers must be nonempty symbols other than `nil` and `t`, and the `xa-s-` prefix is reserved for compiler-generated temporaries.

### Bindings and Control Flow

- **`(let ((x i64 init) ...) body...)`:** Binds scalar `i64` locals in parallel (all initializers evaluate in the enclosing scope; duplicate names in one binding list are rejected).
- **`(let* ((x i64 init) ...) body...)`:** Binds scalar `i64` locals sequentially.
- **`(let-mv ((r0 i64) (r1 i64) ...) <mv-isa-intrinsic> body...)`:** Binds all `i64` outputs of a multi-result ISA intrinsic in parallel.
- **`(set! x expr)`:** Mutates a scalar `i64` local in place.
- **`(if cond then [else])` and `(cond (test1 body1...) ... [(else|t fallback...)])`:** Statement conditionals (`cond` also works in expression position when ending with `(else ...)` or `(t ...)`). Conditions must be boolean expressions (`bool`), never integer truthiness.
- **`(while cond body...)`, `(break)`, and `(continue)`:** Structured loop (including empty-body spin loops `(while cond)`). `(break)` exits the innermost enclosing `while`; `(continue)` jumps to the loop condition header and propagates backedge bounds facts soundly.
- **`(local-buf name N)`:** Allocates a 16-byte-aligned, zero-initialized fixed stack byte buffer of compile-time constant size `1 <= N <= 65536` bytes (per-leaf total `<= 65536` bytes; frames exceeding 4096 bytes emit top-down 4 KiB stack-clash probes from `[fp - 4096]` down to `[sp]`) and binds `name` as a non-escaping `(slice u8 mut)` for the remainder of the enclosing block.
- **`(slice-sub name src off len)`:** Bounds-checks `0 <= off <= len(src)` and `0 <= len <= len(src) - off` without overflow and binds `name` as a borrowed subslice preserving `src`'s mutability and alias root (also accepted inside `(let ((name (slice u8 [mut]) (slice-sub src off len))) ...)`).
- **`(secure-wipe! dst)`:** Non-elidable volatile byte-zeroing loop (`l.store.vol`) over a `(slice u8 mut)` (`[0..len)`), retained across `-O2` and `-Os` even on dead `(local-buf ...)` scratch buffers.
- **`(progn stmt...)`, statement-position `(call-leaf fn args...)`, and `(return expr)`:** Sequential grouping, void leaf calls, and `i64`/`u64` routine return.

### Arithmetic, Bit Manipulation, Hardware CRC32C, and Comparisons

- **64-bit wrapping arithmetic & hex literals:** `+`, `-`, `*`, unary `(neg x)`, 64x64->128 high-word multiplies `(umulh a b)` and `(mulh a b)`, plus `0x...` / `-0x...` hex literals (including full unsigned 64-bit values up to `0xffffffffffffffff`).
- **64-bit signed truncating division and remainder (`(/ a b)`, `(mod a b)`):** Binary signed `i64` quotient and remainder truncating toward zero (exact arity 2; rejects non-`i64` operands; nonzero remainder has the sign of dividend `a` so `a = (+ (* (/ a b) b) (mod a b))` holds in wrapping 64-bit arithmetic for all `b != 0`).
  - Division or remainder by zero (`b = 0`) traps fail-closed via the `bounds` trap target (`rt_prim_oob`, honoring `--trap-mode inline|extern|sym:NAME` and modeling as `SRes.trap` in Lean 4 extraction alongside `AlienSModel.sDiv`/`sRem`).
  - Signed overflow `INT64_MIN / -1` (`-9223372036854775808 / -1`) wraps deterministically in two's
    complement to `INT64_MIN` (`-9223372036854775808`) and `(mod INT64_MIN -1)` returns `0` across native
    x86-64 (explicit guard, never hardware `#DE`), native AArch64 (`sdiv`/`msub`), freestanding
    `wasm32-none` (branch-free guard on `i64.div_s`, architectural `i64.rem_s`), `alien-air-eval`, and Lean
    4 (`BitVec.sdiv`/`BitVec.srem`). Hosted Wasm32 targets (`wasm32-unknown-unknown`, `wasm32-wasi`) are
    rejected fail-closed by `--alien-s` (use `--target wasm32-none` for freestanding Wasm32 relocatable
    `.o`).
  - Neither `/` nor `mod` is ever speculatively evaluated across short-circuit `and`/`or` or `if` branches; positive constant divisors `d > 1` strength-reduce automatically to shifts or `mulh` magic sequences, and range-proven non-negative operands refine to unsigned `l.udiv`/`l.urem` at `-O2` and `-Os`.
- **Checked 64-bit integer division & remainder (`udiv`, `urem`, `sdiv`, `srem`):** Uniformly trap `bounds` (`rt_prim_oob`, zero `rt_div_zero` undefined symbols) on `divisor == 0` across all targets and on `INT64_MIN / -1` for signed `sdiv`/`srem`, while constant non-zero divisors strength-reduce automatically at `-O2`.
- **Raw Linux system calls (opt-in):** `(linux-syscall nr [a0 ... a5]) -> i64` accepts an `i64` or `u64`
  syscall number and up to six `i64`, `u64`, or `(ptr T [mut])` arguments. A pointer is passed as an
  unchecked address word, and omitted argument registers are zeroed. `--verify-ir` rejects a struct pointer
  `(ptr S)` here, because the kernel checks no bounds. Use target-specific Linux syscall numbers and layouts. The result is the raw kernel `i64`, including `-errno` (`-4095..-1`), with no libc
  call or TLS `errno` access. For example, `(linux-syscall 39)` on x86-64 and `(linux-syscall 172)` on
  AArch64 call `getpid`.
  - Requires `--allow-syscall` with an explicit `--target x86-64-linux`, `aarch64-linux`,
    `x86-64-linux-android`, or `aarch64-linux-android`. `*-none` is not Linux. Android app seccomp can deny
    a call with `SIGSYS`.
  - A stack buffer cannot be an argument, so a structure for the kernel comes from the caller or from `mmap`.
  - The C-ABI leaves in [`linux_sys_x64.als`](../lib/os/linux_mods/linux_sys_x64.als) and
    [`linux_sys_a64.als`](../lib/os/linux_mods/linux_sys_a64.als) cover mounts, processes, credentials, files,
    descriptor passing, polling and signals under one set of `als_linux_*` names. Alien code without libc calls them
    through the typed wrappers of [`os.linux_sys_ffi`](../lib/os/linux_mods/linux_sys_ffi.aln).
- **Bare-metal scalar system calls (opt-in):** Do not use Linux syscall numbers unless the kernel actually
  implements that ABI. These forms accept the same scalar number and argument types as `linux-syscall` and
  return one `i64`.
  - `(a64-svc0 nr a0 a1 a2 a3)` requires `--target aarch64-none --allow-syscall`. It issues `svc #0` with
    `nr` in `x8`, arguments in `x0..x3`, and the result in `x0`. It clobbers `x0..x18` and discards
    secondary IPC results in `x1` and `x2`.
  - `(x64-syscall0 nr a0 [a1 ... a5])` requires `--target x86-64-none --allow-syscall`. It puts `nr` in
    `rax` and arguments in `rdi`, `rsi`, `rdx`, `r10`, `r8`, and `r9`, zero-filling omitted arguments. It
    clobbers those seven registers plus `rcx` and `r11`, returns `rax`, and discards secondary IPC results
    in `rdx` and `r8`.
- **Trust boundary:** None of the three forms is accepted on Apple, WebAssembly, or Win64, in ISR leaves,
  or by `alien-lean --alien-s`. `--verify-ir` forwards the CLI opt-in and target to the independent
  verifier, which checks register liveness across the trap. It does not validate service numbers, buffer
  lengths, pointer validity, or kernel side effects. Callers must use the actual kernel ABI, check results
  before using returned addresses or handles, and exclude calls that return on a different stack or restore
  an unrelated context.
- **Hardware Castagnoli CRC32C (fail-closed CPU-feature baseline):** `(crc32c-u8 crc b)`,
  `(crc32c-u16 crc h)`, `(crc32c-u32 crc w)`, `(crc32c-u64 crc q)` lower directly to SSE4.2 `crc32` /
  ARMv8.1 `crc32c{b,h,w,x}`, and `(crc32c-slice seed s)` runs an inline bounds-checked 8B/4B/2B/1B
  incremental Castagnoli CRC32C loop with zero external symbols. Architectural on Apple ARM64
  (`aarch64-apple-none`, `aarch64-apple-darwin`, `aarch64-apple-ios-sim`, and `aarch64-apple-ios` with
  `--minos >= 17`); generic `x86-64-none` and `aarch64-none` fail closed in both compiler and
  `alien-ir-verify` unless `--allow-crc32` is explicitly passed.
- **64-bit bitwise operations:** `bit-and`, `bit-or`, `bit-xor`, and unary `(bit-not x)`.
- **64-bit shifts (count masked modulo 64, `0..63`):** `shl`, `shr` (logical unsigned), and `sar` (arithmetic signed).
- **Bit counting and byte swapping:**
  - `(ctz x)` and `(clz x)`: trailing/leading zero counts returning `64` when `x = 0` (baseline x86-64 `bsf`/`bsr` with zero-check, requiring no `TZCNT`/`LZCNT`; `rbit`+`clz` / `clz` on AArch64).
  - `(bswap64 x)`: 64-bit byte-order reversal.
  - `(popcnt x)`: population count (`0..64`; uses hardware `POPCNT` on x86-64 and FP/SIMD `cnt` on AArch64, so it is normal-context only and rejected in `(attrs isr)` leaves).
  - `(popcnt-swar x)`: branchless 64-bit SWAR Hamming weight using pure integer ALU instructions only (zero CPUID `POPCNT`, zero FP/SIMD, 100% ISR-safe on both x86-64 and AArch64).
- **Comparisons and boolean logic (producing `bool`):**
  - Signed comparisons: `=`, `!=`, `<`, `<=`, `>`, `>=` (always signed two's-complement even on `u64`-typed parameters/locals; use `u<`, `u<=`, `u>`, `u>=` for unsigned 64-bit ordering).
  - Unsigned comparisons: `u<`, `u<=`, `u>`, `u>=`.
  - Short-circuit connectives: `and`, `or`, `not`.

### Checked Slice Loads and Stores

All multi-byte slice accesses are unaligned little-endian and fail closed with a `bounds` trap (`rt_prim_oob`) on out-of-range indices or negative slice lengths:

- **`(len s)` / `(slice-len s)`:** Returns the supplied signed byte length of `s` (or element count for a typed `const-table`).
- **`(slice-from-addr addr len)` and `(slice-addr s)` (native):** Give the view an explicit read-only type in
  a binding: `(let ((s (slice u8) (slice-from-addr addr len))) ...)`. The input address is an `i64` or `u64`
  word and the length is an element count. Float views require `--allow-fp-simd` and natural base alignment.
  Invalid literal spans are rejected at compile time. Dynamic spans trap on negative or oversized lengths,
  misalignment, null with nonzero length, or address wraparound. The caller supplies a live memory span.
  `(slice-addr s)` returns the base address bits as `u64` for caller-owned storage. The same restriction
  applies to subviews and to arguments forwarded through helper leaves. Stack buffers, module statics,
  constants and `:borrowed` parameters cannot be exposed through this form.
  The check follows each parameter through calls and recursive call cycles, so a recursive helper keeps
  private storage unless the parameter that receives it reaches `slice-addr`.
- **`(slice-null? s)`:** Returns `bool` (`t` iff the base pointer word of slice `s` is `0` / `NULL`). Accepts a borrowed `(slice u8)` or `(slice u8 mut)` parameter in a single compare instruction without exposing raw pointer addresses, allowing freestanding C-ABI leaves to fail closed on hostile `(NULL, non_zero_len)` inputs natively.
- **`(at s i)` / `(slice-ref s i)` / `(table-ref t i)`:** Checks `0 <= i < len` and returns the zero-extended byte (`0..255`), or the bounds-checked element of a read-only `const-table`.
- **`(load-u16 s i)`, `(load-u32 s i)`, `(load-u64 s i)`:** Check `len >= w` and `0 <= i <= len - w` without wraparound; `load-u16` and `load-u32` zero-extend to `i64`, while `load-u64` returns the raw 64-bit word.
- **`(put! dst i val)` / `(slice-set! dst i val)`, `(put-u16! dst i val)`, `(put-u32! dst i val)`, `(put-u64! dst i val)`:** Require a `(slice u8 mut)` binding, verify the `w`-byte index range, and for sub-64-bit widths (`1`, `2`, `4` bytes) also verify `0 <= val < 2^(8*w)` before storing.
- **`(at-unchecked s i)`:** Unchecked byte load reserved strictly for trusted runtime code that has already proven the bound externally (avoid in OS/HAL leaves; checked `at` with BCE eliminates the guard automatically when provable).

### Read-Only `.rodata` Constant Tables and Static Byte Literals

- **Module-level constant tables:** `(const-table Name (array u8|u16|u32|u64|i64 N) (v0 v1 ...))` and `(const-bytes Name "literal")` emit aligned, immutable bytes into `.rodata` (ELF64 `x86-64-none` / `aarch64-none`) and `__TEXT,__const` (Mach-O64 `aarch64-apple-none`) with PC-relative `R_X86_64_PC32` or `ADRP+ADD` (`R_AARCH64_ADR_PREL_PG_HI21`/`ADD_ABS_LO12_NC`, `ARM64_RELOC_PAGE21`/`PAGEOFF12`) addressing, zero writable `.data` relocations, and zero undefined symbols.
- **Inline static byte literals:** `(bytes "...")` evaluates to an immutable `(slice u8)` backed by deduplicated `.rodata` / `__TEXT,__const` storage and can be indexed or passed directly to read-only `call-leaf` parameters. Any mutation attempt on a constant table or `(bytes ...)` literal is rejected at compile time.

---

## Multi-Leaf Modules: `struct-layout` and `call-leaf`

Multi-leaf systems modules expanded via [`xa-air-rt-s-expand-mod`](../src/air/rt/xa_air_rt_expand.aln) add fixed-layout plain-data records and acyclic cross-leaf calls while keeping every routine allocation-free and safepoint-free:

### Fixed-Layout Plain-Data Structs (`struct-layout`), Pointers-in-Structs, and C-ABI Callbacks

- **Declaration:** `(struct-layout [:packed] Name (field ty) ...)` with `sizeof <= 65536` bytes. Without `:packed`, fields use natural C ABI alignment and tail padding; `:packed` lays out fields at byte granularity. Supported field types:
  - Primitive GPR-resident scalars: `u8` (1B), `i8` (1B signed), `u16` (2B), `i16` (2B signed), `u32` (4B), `i32` (4B signed, sign-extended on load and range-checked `[-2^31, 2^31-1]` on store), `u64` (8B), `i64` (8B), `usize`/`isize` (target pointer width: 8B on x86-64/AArch64, 4B on `wasm32-none`), `f32` (4B IEEE-754 bit pattern in GPR, zero FP/SIMD regs), and `f64` (8B IEEE-754 bit pattern in GPR, zero FP/SIMD regs).
  - Typed pointers (target pointer width: 8B on x86-64/AArch64, 4B on `wasm32-none`): `(ptr T [mut])` where `T` is any primitive scalar above, `void`, or any declared `struct-layout` name (including forward-declared and self-referential struct pointers such as `(next (ptr Node mut))`), plus `c-ptr` (mutable opaque `void *` pointer). A `c-ptr` is also an integer: arithmetic, comparisons, and `i64` arguments take one as it is, and a `c-ptr` leaf parameter, local, or result takes any `i64`. A leaf that returns `c-ptr` may return a pointer of any type, read-only ones included, but no stack address. Parameters of `extern-c` functions and callbacks still need a pointer.
  - C function-pointer callbacks (target pointer width: 8B on x86-64/AArch64, 4B on `wasm32-none`): `(c-fn ((p0 ty0) ...) -> ret-ty)`.
  - Embedded nested structs: any previously declared `struct-layout` name (accessed via `(ptr-field Outer field p [idx])`).
- **Compile-time layout queries:** `(sizeof Name)` and `(offsetof Name field)` fold to exact integer constants and feed directly into difference-constraint bounds proofs.
- **Language-guarded C/C++ struct headers (`--emit-struct-defs`):** Passing `--emit-struct-defs` with `--emit-header <path>` emits `typedef struct Name { ... } Name;` (with `#pragma pack(push, 1)` / `#pragma pack(pop)` for `:packed` layouts, `struct <Nested>` C++20-safe nested field types, and field/struct name collision rejection) plus language-guarded `sizeof` and per-field `offsetof` static assertions (`static_assert` in C++20, `_Static_assert` in C11, and `typedef char ...[(cond)?1:-1]` in strict C99).
- **A whole public C header (`header-enum`, `header-define`, `opaque-struct`, `header-decl`):** These forms describe an SDK surface the module does not define, so `--emit-header` writes the public header straight from Typed Alien-S declarations. They generate no code and no symbols, and the compiler checks them in every build. Lean extraction doesn't take these forms yet, so a proven leaf keeps its own module.
  - `(header-enum ("XS_OK" 0) ...)` writes an anonymous enum. `(header-define "XS_FLAG" u32 1)` writes a `#define` whose type (`c-int`, `u32`, `i64` or `u64`) becomes the literal suffix, across the whole range of that type in decimal or hex. A negative value keeps its parentheses, and each smallest signed value becomes an expression the literal before the minus sign can hold. A macro, the include guard included, can't take a spelling the header needs for a struct field, for its own prelude or pragmas, or for a C standard-library symbol, and neither can an opaque struct. That check reads the exact case, as the C preprocessor does, so `WIDTH` may sit beside a field called `width`. A name whose case matters is a string, just as an `extern-c` link symbol is, because a symbol reads back downcased.
  - `(opaque-struct xs_model)` writes `typedef struct xs_model xs_model;`, and `(opaque-struct "FooBar")` keeps the case a symbol couldn't carry, so references spell it `foobar` and the header writes `FooBar`. A struct field, an array of them, a callback and a leaf parameter may all point at an opaque struct, while every layout lookup still fails closed, because the type has no size and no fields. `(header-decl xs_open ((path (ptr c-char)) (out (ptr (ptr xs_model mut) mut))) -> c-int)` writes one prototype. Structures travel by pointer, `void` is a result only, and a type may nest pointers twice, which covers an out-parameter and keeps anything deeper out. `(ptr c-ptr)` already spends both levels on `void **`.
  - `c-int` and `(ptr c-char)` also work in a `struct-layout` field, an array of them, and a `c-fn` signature. Leaves read a `c-int` as `i32` and `c-char` bytes as `u8`, while the source spelling stays where the header can write it back. There's no scalar `c-char`, because the signedness of `char` isn't the same everywhere.
  - `--header-portable` drops the layout macros and assertions, so one header serves targets whose pointers aren't the same width. `--header-guard AMPK_H` picks the include guard. `--emit-modulemap <path>` writes a Clang and Swift modulemap beside the header, and the two paths have to share a directory once each one is normalized, so `./sub/t.h` pairs with `sub//module.modulemap`, and a relative path pairs with the absolute spelling of the same directory because the driver reads it against the working directory first. When the two flags travel together, neither path may carry a `..` component, since cancelling one lexically would let `lnk/../t.h` hide where a symlink really leads, so `/t.h` still doesn't pair with `module.modulemap` and a paired `lnk/../t.h` is refused outright. A header on its own keeps the old freedom, because `--emit-header ../inc/t.h` without a modulemap has no directory to agree with. `--module-name Ampk` names the module when the header stem doesn't. `--header-size-t` can't join `--header-portable`, because it asserts a 64-bit `size_t`. `--sym-prefix` never touches a declaration, and declared prototypes stay outside a hidden-visibility pragma, because another object exports them.
  - A module still needs one leaf. [`ampk_public_abi_s.als`](../ext/ml_mobile/ampk_public_abi_s.als) carries the AMPK runtime API this way, and `make build/ml_mobile/include/ampk.h` emits it with its modulemap.
- **Checked field & pointer accessors (works on slices, `local-buf`, and typed struct pointers):**
  - Slice form: `(field-get Name field slice base-off)` and `(field-put! Name field mut-slice base-off val)` operate on scalar fields only (reading or writing pointer or `c-fn` fields through raw byte slices or `local-buf` is rejected to prevent pointer forging) and validate `base-off` against `offset + width` **before** adding `offset` so integer wraparound cannot forge an in-bounds address.
  - Struct-pointer form: `(field-get Name field ptr-expr [idx])` and `(field-put! Name field mut-ptr-expr [idx] val)` evaluate `ptr-expr` once, enforce strict struct type matching, trap fail-closed on `NULL` or negative/overflowing `idx` (including unsigned 64-bit address wrap), and support direct chained dereferencing such as `(field-get Inner count (field-get Node inner cur))` and `(ptr-load-f64 (field-get Node f64s cur) i)`.
  - Pointer helpers, scoped stack allocations & locals: `(let ((cur (ptr Node mut) head)) ...)` and `(set! cur next-ptr)` bind/update local typed pointers (pointer parameters remain unassignable); `(null-ptr [ty])` produces a typed null pointer; `(ptr-add p idx)` computes null- and overflow-checked `&p[idx]`; `(ptr-field S f p [idx])` computes `&p[idx].f` preserving mutability and rejecting aligned pointers into unaligned `:packed` fields; `(ptr-cast p target-ptr-ty)` requires one side to be `c-ptr`/`(ptr void [mut])` (never typed-to-typed, never `ro`-to-`mut`, trapping on misalignment when narrowing from `void`/`c-ptr` to alignment > 1, and requiring `--allow-extern-c` to cast one of those to a pointer-bearing struct, and never casting a pointer-bearing struct to them, because that would hide its pointers from the checks on what C may write); scalar loads/stores cover `ptr-load-{u8,u16,u32,i32,u64,i64,f32,f64}` / `ptr-put-{u8,u16,u32,i32,u64,i64,f32,f64}!` (and `load-*`/`put-*!`). Leaves may also return `-> (ptr T [mut])`, `-> c-ptr`, or `-> (c-fn ...)` (never `(slice ...)`, `local-buf`, `stack-ptr`, or `stack-ptr-table`).
  - Scoped stack addresses, borrow tables & pointer ordering/diff:
    - `(alloca-fixed name (array T N)|StructType [:align A] body...)` allocates a zero-initialized scoped stack object (`1..65536` bytes combined with `local-buf`, `alloca-ptr-table`, spilled locals, and alignment padding; optional power-of-2 `:align A` in `1..64` emits dynamic stack realignment, plus 4 KiB stack-clash probing on native `x86-64` and `aarch64` targets while `wasm32-none` realigns and updates its linear-memory shadow stack pointer `__stack_pointer`) bound as a non-escaping `(stack-ptr T mut)`. Constant out-of-bounds indices (propagated through `ptr-add`, `ptr-field`, and `ptr-cast`) are rejected at compile time; dynamic indices emit explicit `0 <= idx < cnt` runtime bounds checks across x86-64, AArch64, and `wasm32-none`. Stack pointers cannot escape via `return`, `ptr-addr`, heap/struct stores, non-stack `let` bindings, or non-`:borrowed` calls; intra-module helpers accept them via `:borrowed` pointer parameters (`(p (ptr T [mut]) :borrowed)`).
    - `(slot-addr var)` yields a non-escaping `(stack-ptr T mut)` to a mutable scalar or `c-ptr` local (spilled into a zero-initialized stack slot with exact `i32`/`u32` narrowing range traps, preserving sequential `let*`, parallel `let`, and nested-scope slot isolation; rejected on read-only `(stack-ptr T)` and read-only `:borrowed` `(ptr T)` bindings).
    - `(alloca-ptr-table name N body...)` (`1 <= N <= 1024`) allocates a zero-initialized, non-escaping opaque borrow table (`void **` on C ABI, `4*N` bytes on `wasm32-none`) populated via bounds-checked `(ptr-table-set! tbl idx ptr-expr)` (rejecting inner-scope stack pointers stored into outer-scope tables and forbidding reloads back into pointers) for C driver parameter arrays. Each entry is a writable `void *`, so it must be mutable, must not point at a pointer slot or a pointer-bearing struct, and must have at least one whole element left (never one past the end).
    - `(ptr-addr< a b)` and `(ptr-addr<= a b)` return `bool` via unsigned address comparison (without exposing raw integer addresses of `stack-ptr`); `(ptr-addr-diff a b)` returns the signed byte difference (requiring the same stack allocation when either operand is a `stack-ptr`); `(ptr-diff a b)` returns the signed element difference `(a - b) / sizeof(T)` and requires both operands to share the same tracked allocation (dropped on non-matching `set!` and preserved across `if` only when both arms agree).
- **Overlap-safe byte-slice bulk operations (GPR-only, ISR-safe, zero SIMD):**
  - `(slice-memcpy! dst d-off src s-off n)`: copies `n` bytes from `(slice u8)` `src` into `(slice u8 mut)` `dst` using 8-byte + 1-byte GPR loops with overflow-safe bounds checks and runtime disjointness traps (overlapping non-zero ranges trap fail-closed).
  - `(slice-memmove! dst d-off src s-off n)`: overlap-safe forward/backward GPR copy (`DF=0`, works identically on overlapping slices and `local-buf` buffers).
  - `(slice-memset! dst d-off byte n)`: fills `n` bytes with `(byte & 255)` using 8-byte + 1-byte GPR loops.
  - `(slice-memcmp a a-off b b-off n) -> i64`: unsigned bytewise lexicographical compare returning `<0`, `0`, or `>0`.
  - All four reject non-`u8` slices fail-closed, preserve `local-buf` alloca provenance through `--verify-ir`, and enforce 32-bit `<= 2^32` address bounds on `wasm32-none`.

### Opt-In `extern-c` C Helpers and Function-Pointer Callbacks (`--allow-extern-c`)

- **Declaration, callbacks & calls:** Freestanding C-ABI object builds (`--out-obj` with explicit `--allow-extern-c`) may declare `(extern-c name ((p0 ty0) ...) -> ret-ty "c_sym" [:variadic nfixed])` (up to 64 parameters across `i64`, `u64`, `i32`, `u32`, `f32`, `f64`, `(slice u8 [mut])`, `(ptr T [mut])`, `c-ptr`, and `(c-fn ...)`; returns `void`, `i64`, `u64`, `i32`, `u32`, `f32`, `f64`, `(ptr T [mut])`, `c-ptr`, or `(c-fn ...)`) and invoke them directly via `(name args...)`, take the C-ABI address of a non-ISR module leaf via `(leaf-addr fn-name) -> (c-fn ...)` (preserving `:borrowed` parameter markers, participating in the acyclic call-graph cycle check, and rejecting typed FP slice parameters), or invoke C function pointers (from parameters, locals, `leaf-addr`, or struct fields) via `(call-fn-ptr fn-expr args...)` (supporting mixed GPR + FP arguments and stack spilling on native targets and `call_indirect` over `__indirect_function_table` on `wasm32-none`; passing a `stack-ptr` requires a `:borrowed` `c-fn` parameter). A stack object, whether a `local-buf`, an `alloca-fixed` or `slot-addr` pointer, or a pointer table, keeps a word index below 8 on AArch64 (`x0..x7`) and below 6 on the other targets that count integer registers, which keeps it out of the stack arguments of an ordinary call there. Apple variadic calls are one exception, since their tail goes on the stack by rule and the verifier tracks those words. Windows is the other: a `local-buf` may take any of the 16 positional slots of a direct C call, so the stack slots 4 to 15 carry one just as `rcx` to `r9` do, and the Win64 rules below check the whole object in either place. A slice whose base takes the last register still works, because its length may go on the stack. Mutable aliasing across slice/pointer arguments is rejected (a callback argument of unknown origin, such as a pointer loaded from a struct, counts as aliasing any other pointer argument when either is mutable, since the callback may be an Alien-S leaf; declared C functions reject only the same pointer passed twice), and slice-to-typed-pointer conversions enforce natural alignment.
- **Argument registers by target:** AArch64 passes 8 integer or pointer arguments in `x0..x7` (`w0..w7` for 32-bit values) and 8 floating-point arguments in `v0..v7`, while SysV x86-64 passes 6 integer arguments and 8 in `xmm0..xmm7`. Further scalars and pointers go on the stack in either ABI, and Apple arm64 also puts every variadic argument there. A `(c-fn ...)` type allows 16 integer words and 16 floating-point values, 32 in total. Wasm32 parameters are typed values rather than registers, though a stack object keeps the conservative six-word limit there, while Windows passes at most 16 positional arguments to a direct `extern-c` call (four registers, then stack slots 4 to 15) and has no callback lowering: `call-fn-ptr`, `leaf-addr`, a `(c-fn ...)` parameter or result, and a struct pointer in a leaf or C signature are all refused there. A local `ptr-cast` of a C-returned handle followed by `field-get`, including a COM-style vtable read, still compiles; only the indirect call is refused. Local leaves follow the same register counts, and indirect callbacks put the target in `x9` or `r10`, outside the argument registers.
- **ABI & runtime discipline:** Lowers via `call.ext.raw` (`call c_sym` / `call r10` on x86-64 SysV; `bl c_sym` / `blr x9` on AArch64 Linux & Apple Mach-O64 with automatic `_` prefix, `PAGE21`/`PAGEOFF12` relocations for `leaf-addr`, and Apple ARM64 4-byte packed `i32`/`u32` stack-spilled args matching `clang --target=arm64-apple-macos13`; typed `env.<c_sym>` imports and `R_WASM_TABLE_INDEX_SLEB` + `call_indirect` with 4-byte pointer/`c-fn` struct fields on `wasm32-none`), range-checks `i32`/`u32` arguments, sign-/zero-extends `i32`/`u32` returns, traps `bounds` on `NULL` callback pointers before indirect transfer, and enforces 16-byte stack alignment across stack-spilled calls (`> 6` x86-64 / `> 8` AArch64 GPR args or `> 8` FP args).
- **Fail-closed Ring-0 security boundary:** Rejected by default without `--allow-extern-c`, rejected inside `(attrs isr)` leaves, rejected on `--out-elf`/`--out-bin` when `(extern-c ...)` is declared, `:variadic` is rejected on `wasm32-none` and in `(c-fn ...)`, several `extern-c` declarations may name one C symbol only with the same fixed parameters, return type and `:variadic` count (each `:variadic` declaration keeps its own argument tail), `f32`/`f64` anywhere in a declaration (also inside a `c-fn` type) needs `--allow-fp-simd`, and reserved runtime/internal C symbol prefixes (`rt_`, `_rt_`, `__rt_`, `xa_`, `_xa_`, `__xa_`, `xfn_`, `_xfn_`, `xfn:`, `m4b_`, `acr_`, `alien_`, `_alien_`, `__alien_`, `xclo_`, `xstr_`, `xsym_`, `xbig_`, `xen_`, `xq_`, `xjtbl_`, `xjta_`, `xjtb_`, `xjtd_`, `xglb_`, `xbx_`, `xba_`, `xsd_`, `xpc_`, `xf64_`, `xdbg_`, `xrt_`) are rejected by the compiler and the verifier (Phase 0 keeps both lists identical and checks that they cover every prefix that a static name may not use).
- **Plain `--strict-unpriv` (without `--allow-extern-c`):** `--verify-ir` and `build/alien-ir-verify --strict-unpriv` **always reject** external C calls (MIR and AIR-only) and indirect `call-r`/`blr`. The primary memory policy is enforced by the compiler front end (`xa-fs-strict-raw-ptr-check` rejects lowered routines that dereference raw struct pointers), which permits pure bounds-checked slice accesses (including dynamic offsets loaded from slices) and type-only pointer-identity leaves. The standalone MIR check is defense in depth over compiler output, not an independent proof that arbitrary hand-written MIR is memory safe. In particular, it does not check the bounds of an access through a pointer or index that was itself loaded from memory; the compiler's own bounds checks and `xa-fs-strict-raw-ptr-check` cover those. AIR-only `--strict-unpriv` verification validates CFG/SSA/types, effects, and external-call bans (marked `[air-type-effect-only]`).
- **Pointers returned by C:** the compiler trusts a pointer result. A C function that returns its own argument, as `memcpy` does, hands back a stack address when it was given one, so do not return or store that result past the end of the buffer's scope.
- **Stack buffers in busy helpers:** a helper that forwards a `:borrowed` stack buffer must keep its accesses provably inside it, and `--verify-ir` cannot follow the borrowed pointer if the helper both spills it and passes the address of its own stack slot to a call. Move that call into its own leaf.
- **Callbacks that keep a buffer:** a `local-buf`, or any `slice-sub` of one, may reach a callback only through a `:borrowed` parameter. The compiler follows it through slice parameters of local leaves and reports the call that would let a callback keep it.
- **Callbacks with different signatures in one leaf:** the compiler moves each such call into a small leaf of its own, except one that passes a stack buffer or too many arguments. The calls that stay all pass zeros in the FP argument registers and stack words that only another callback of the leaf takes, because the machine code does not show which callback a call reaches. For the same reason `--verify-ir` refuses a leaf that uses an `f32` or `f64` callback result next to a callback without one, when both calls must stay: call them from two leaves that each own their buffer. An integer result next to a `void` callback is usable when the callbacks are parameters of the leaf, because the code then shows which parameter a call goes to. It is refused for callbacks loaded from a struct, and in rare cases when a leaf has more live values than registers.
- **Variadic calls in MIR dumps:** the `(extern-c ...)` clause ends a `:variadic` entry with its fixed parameter count and lists each extra declaration as `"sym@k"`, which its call sites use as callee name. On x86-64 the verifier requires a constant `al` in `0..8` before every variadic call that covers the call's FP arguments.
- **String bytes:** `(bytes "...")` and `const-bytes` use the ordinary string escapes, where `\0` is the digit `0`. Build NUL-terminated C strings with a `const-table` of `u8`.
- **Read-only constants as C arguments:** on native targets, a `const-cstr`, `const-bytes` or `const-table` may go to a read-only pointer parameter of a declared `extern-c` function, in a register or in a stack word (from the 7th integer argument on x86-64, the 9th on AArch64). The x86-64 verifier refuses such an address in a stack word of a callback or of a local leaf: pass it in one of the first 6 integer arguments there. On AArch64, such a stack word may share the frame with an over-aligned buffer (`:align 32` or `:align 64`) that the leaf reads or writes at a computed index: `--verify-ir` tells the two apart as long as the index stays inside the buffer.
- **Read-only constants as C arguments on Wasm32:** with `--verify-ir` on `wasm32-none`, a constant's address may not go to C or to a callback at all, neither directly nor through a local leaf. Wasm memory has no read-only pages, and an import type does not say which pointers C writes through, so nothing would keep C from changing the constant. Copy the bytes first, for example `(local-buf b 16)` and `(slice-memcpy! b 0 msg 0 (len msg))`, and pass `b` (or a `static-buf`). Without `--verify-ir` the program compiles, and C must then leave the constant alone. Reading constants in Alien-S leaves is not limited.
- **`--strict-unpriv --allow-extern-c` MIR audit:** On raw `x64-alien-s` / `a64-alien-s` dumps only, `alien-ir-verify` audits 16-byte stack alignment, zero GC/TC (`gs:`/`x28`), zero `x18` reads and writes, ISR call bans, non-escaping frame/callee-saved/code-label argument provenance, positive non-constant callback provenance (`r10`/`x9`) with copy-aware dominating non-NULL checks (including AArch64 `cmp`+`ccmp` fused checks), and target symbol hygiene. A `-v2` dump must list every external C callee in its `(extern-c ...)` clause; a call to any other external symbol is rejected, even in unreachable code. **Stack buffers in local wrappers:** a leaf may pass its stack buffer to a local callee only if that callee's own reads and writes stay inside the buffer, read no uninitialized bytes or stored frame pointers, and neither store nor return the pointer. The callee may still forward it, in a register or in any outgoing stack word, to a declared `extern-c` callee, which is trusted like a direct call. The result of such a call counts as the forwarded pointer unless its declared return type is corroborated from the CLI: `--extern-c-scalar <c_sym>` corroborates `void` / integer scalar returns (`void`, `i64`, `u64`, `i32`, `u32`), `--extern-c-fp <c_sym>` corroborates `f32`/`f64` FP returns (for `extern-c` and FP-returning `extern-leaf` callees), and `--extern-c-fp-args <spec,...>` corroborates 8-bit FP argument register masks (`xmm0..xmm7` / `v0..v7`) and exact outgoing stack-argument word counts (`0..64`) for `extern-c` symbols (`sym=mask[:nstack[:nreg]][:i|:n][:v]`, where `nreg` counts the argument GPRs, `:i` marks an integer or pointer result, `:n` marks a function without a result, `:v` marks a `:variadic` prototype and `sym@k` its `k`-th extra declaration) and order-independent indirect callback callers (`@fn=m:r:nstack`, where `r` is 0 for a pointer or any integer result, 1 for an FP result, 2 for none and 3 for an integer that is no pointer; `@fn#k=m:r:nstack` gives the signature of the callback that argument GPR `k` of `fn` holds, which must be one that `@fn=` lists and decides the result of a call that provably goes to that parameter, and `@fn#b=n` says that no stack object of `fn` is larger than `n` bytes, so that on x86-64 such a parameter can be followed through a frame word that no C function can write; omitting `:i` or `r` leaves the result kind unknown, which never counts as an integer return, and any contradiction between the dump's `(extern-c ...)` return kind and the command line is refused; heterogeneous callback functions auto-outline extra signatures into private `xacb_<fn>_<k>` trampolines and a function with several signatures lists them all, separated by `+`. The dump then assigns one to each call in `(ext-cb-sig (IDX SIG) ...)` evidence, which may name only declared signatures, and a call without that evidence gets the fail-closed merge: the union of the masks, the largest `nstack`, an FP result only if every signature has one, and where some signature of the function has no integer or pointer result, an address that was in register 0 before the call still counts after it). `build/alien` emits these flags automatically from its immutable source snapshot so a dump cannot vouch for itself; uncorroborated dumps fail closed (the argument register mask that the `(extern-c ...)` clause gives a function must match its `nreg`, and without `nreg`, the address of a static, a `const-ptr-table` or an `extern-object` may be in no argument register or stack word of an `extern-c` call, even one that C does not read; keeping `xmm0`/`v0` clobbered and assuming full `255` FP-arg masks under `--allow-fp-simd`). After any non-FP `extern-c` call, or a local call without a proven all-path FP must-def, `xmm0`/`v0` (and upper 64-bit vector lanes) hold no readable result. Likewise `rax`/`x0` holds a result only after a call with an integer or pointer result. After a call with an FP result, none, or an unknown one, an `i64` leaf may not return it, and a stack, static or code address that was in it is still there. The same holds after a local leaf that returns in an FP register or ends on such a call, and a tail branch counts as a call followed by a return. An integer or pointer result that is no corroborated scalar (`r` 3 for a callback) may be any argument of the call, as `memcpy` returns its first one: when one is the address of a stack buffer, the leaf may compare the result with null, but not return it, load or store through it, or pass it on. A result that may be a constant's address may be read through but not written through, and one that may be a leaf address neither. An argument in a stack word counts like one in a register, and an option without `nstack` counts every outgoing stack word. A static buffer may be a stack argument too, under the same bounds and `:atomic` checks as in a register. C owns that word, so a reload of it gives a static address of unknown offset. Any other static address in a frame word is refused at a call while C can reach that word: an address that C got, in a register, in a stack argument or in a pointer table, reaches every word from the stack pointer of that moment, or from the address itself if that is lower, up to the leaf's own frame end, also after the stack pointer moves up. One of unknown offset reaches the whole frame. So a leaf that gives C a buffer is refused when the compiler has to keep a static address in its frame, or in a saved register that the leaf stores there: use the static and the buffer in two leaves. A call that may or may not write `rax`/`x0`, such as a callback in a leaf that declares both an integer and a `void` one, ends every proof about the old value (an exact buffer offset, a checked callback, an equal register) but none of its restrictions. A C function that takes no argument in a register does not read a result that an earlier call left there. A leaf address that is stored in the frame and reloaded (also by an atomic or a `pop`) may be called or passed on, but not loaded or stored through. **Non-frame loaded values** are not tracked: addresses spilled to and reloaded from the function's own stack frame are tracked, while the audit neither bounds an access through a pointer or index loaded from non-frame memory nor limits which argument it may go to. The compiler's own type and bounds checks cover those. An `extern-leaf` or an indirect callback never receives a forwarded stack buffer, and only a declared `extern-c` callee may take one in a stack argument word (tracked by effective address across all own-frame bases, dynamic stack-realignment anchors, atomic RMWs, and partial stores), directly or through a wrapper: pass it in a register to local leaves (the first 6 GPR words on x86-64, 8 on AArch64). A symbol may not be both an `extern-c` entry and an allowlisted `extern-leaf`. A C callee is trusted not to write a buffer's address into another buffer it receives. Every argument register of a callback must be set after an earlier call clobbered it, and a register that a C call does not read may hold a buffer address left over from one path. **Callback provenance trust boundary:** callback targets must originate from entry parameters (registers or verified incoming Tier-2 stack-argument slots), non-frame 64-bit memory loads (such as host-populated struct vtables), verified aligned spills and reloads thereof (invalidated by any overlapping or partial write, any frame store at an unknown offset that could reach the slot, and any possibly writing local leaf that receives a frame or stack pointer; after a C call that receives one, the reloaded callback must be tested for `NULL` again), `cmov`/`csel` of two such values, dump-local `call-leaf` helpers whose control-flow-graph return summary proves the result is a callback-carrying parameter (instantiated against the caller's actual arguments, composing across helper chains) or a non-frame memory load, or calls carrying compiler-emitted `(ext-cb-ret IDX ...)` evidence that marks an `extern-c` or callback call whose declared return type is `(c-fn ...)`. The verifier rejects `ext-cb-ret` evidence that names a dump-local, runtime, or non-call instruction or an out-of-range index, and ignores it without `--allow-extern-c` (where every external and indirect call is rejected anyway). Dump-local helpers whose parameters reach an indirect call target require every dump-local caller to pass callback values in those parameters (registers and stack arguments). Return registers (`rax`/`x0`) of other opaque external or indirect calls are never granted callback provenance, and host-owned non-frame memory and `(c-fn ...)` returns of C code are trusted not to contain forged function pointers. Interprocedural callback summaries run in `O(V + E)` (callee-first Kahn order; cycles fail closed), and spill-slot fact invalidation is `O(1)` per unknown-offset store or frame-pointer call (generation-tagged facts). Verified end-to-end across x86-64 native, AArch64 (`qemu-aarch64`), and Apple Mach-O64 by [`tests/multi_target/alien_s_struct_ptr_extcall_test.aln`](../tests/multi_target/alien_s_struct_ptr_extcall_test.aln).
- **Stack words that C owns:** a C function, a callback or an `extern-leaf` may overwrite the words that carried its stack arguments. After the call the verifier knows nothing about them and refuses a read of one until the leaf stores to it again, also the reload of a saved register. The words above them keep their facts. Those words may not reach the saved frame pointer or the return address. Without a declared word count, any word of the frame may be one, so pass `--extern-c-fp-args` when you run `alien-ir-verify` by hand. `build/alien` always does.

### Acyclic Leaf Calls (`call-leaf`), Multi-Word Returns, Bounded Recursion, and Cross-Module Linking (`extern-leaf`)

- **Call form:** `(call-leaf callee arg ...)` invokes either another Typed Alien-S leaf defined in the same
  module or an external leaf declared via `(extern-leaf ...)` in a separately compiled `.o` module.
- **Multi-word scalar returns (`(values T0 T1)` and typed `let-mv`):**
  - Internal `def-` leaves may return any 2-word scalar pair `(values T0 T1)` over `{i64, u64, i32, u32, usize, isize, f32, f64, c-ptr, (ptr ...)}` across x86-64 (`rax`/`rdx`/`xmm0`/`xmm1`), AArch64 (`x0`/`x1`/`d0`/`d1`), and `wasm32-none` (emitting the `+multivalue` target feature). Callers bind results via `(let-mv ((a T0) (b T1)) (call-leaf callee ...) body...)` with strict signedness and type matching.
  - A `(ptr ...)` lane may be filled with an `i64` address.
    `(def- as-ptr ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))` turns an address that a C caller
    stored in a record back into a typed pointer, which is how the shipped touch leaves recover node and index arrays.
    The declared element type and `mut` are the author's assertion, because the compiler knows nothing about where the
    address came from: it doesn't check provenance, bounds, alignment or whether the memory is really writable, so a
    read-only span needs a helper that returns `(ptr u32)` rather than `(ptr u32 mut)`. The checks that belong to
    `(ptr ...)` itself still apply, and dereferencing 0 traps instead of reading address zero. Native targets keep all
    64 address bits, while `wasm32-none` reduces the address to 32 bits.
  - Exported native `def` leaves support homogeneous 64-bit pairs (`{i64, u64, usize, isize, c-ptr, ptr} x 2` or `(values f64 f64)`), emitting C-ABI `typedef struct <sym>_ret_t { ... v0; ... v1; } <sym>_ret_t;` in `--emit-header`. Exported `(values ...)` returns are rejected fail-closed on `wasm32-none` (use `def-` internally or out-pointer parameters at the C-ABI boundary).
- **Indirect C aggregate returns:** A public native leaf may declare `-> (c-struct Name (field type) ...)`
  for a naturally aligned C aggregate larger than 16 bytes. Write `(return e0 e1 ...)` with one expression
  per field in declaration order. The generated C99 header declares the result type and the C prototype.
  SysV AMD64 uses `rdi` for the result slot, shifts integer arguments and returns that address in `rax`.
  AAPCS64 uses `x8` for the result slot and leaves the visible arguments in their usual locations.
  SysV leaves can take up to 15 visible GPR words. AAPCS64 homogeneous floating-point aggregates and
  `call-leaf` with a C aggregate result are outside this form's supported ABI.
- **Opt-in whole-entry bounded recursion (`--allow-bounded-recursion`, `--max-stack-bytes <B>`):**
  - Without `--allow-bounded-recursion`, direct and mutual recursion cycles are rejected statically within each module.
  - With `--allow-bounded-recursion`, cyclic call-graph SCCs are accepted only when every SCC member is a non-exported `def-` carrying `(attrs (max-depth N))` (`1 <= N <= 64`, never combined with `isr`), takes a trailing immutable unshadowed `i64`/`u64` depth parameter (`<= 15` user ABI words), increments exact `(+ depth 1)` on every intra-SCC edge (verified on both source AST and lowered SSA AIR-L), enters through a single entry symbol initialized with literal `0`, never escapes via `leaf-addr`, and satisfies the whole-entry worst-case stack budget `(N + 2) * max_scc_frame + caller_prefix + downstream <= --max-stack-bytes` (default `65536`, charging `N + 2` activations to cover depths `0..N` plus the trapping activation at `N + 1`, over-alignment padding, and x86-64 external trap-call return addresses).
  - On `wasm32-none`, bounded recursion also certifies both activation depth and linear shadow-stack bytes and restores `__stack_pointer` cleanly before every Alien-emitted trap (bounds, depth, narrowing, wraparound, and division by zero), so caught Alien traps leak zero shadow-stack bytes. A private `def-` leaf with a `local-buf` whose address is placed in a `const-ptr-table` gets the same `sp-unwind` entry wrapper as an exported leaf (named by `reloc.DATA` and the Elem segment), keeping the root exact for traps through the table slot. Raw caller-supplied `(ptr ...)` addresses pointing outside Wasm linear memory trap directly inside the Wasm engine per the caller pointer contract without running Alien trap epilogues.
  - Note on `local-buf` across recursive calls: a `local-buf` pointer may remain live in a callee-saved register across a `call-leaf` (including recursive calls) when the callee does not read or escape that callee-saved register before overwriting it and every indexed access to the `local-buf` is proven disjoint from spilled callee-saved registers and depth slots; otherwise read any needed bytes into scalar locals before the call.
- **Cross-module external leaf declaration (`--out-obj` only):**
  - Direct form: `(extern-leaf name ((p1 ty1) ...) -> ret-ty)` declares an external Typed Alien-S leaf whose
    link symbol is `name`.
  - Aliased form: `(extern-leaf local-name "link_sym" ((p1 ty1) ...) -> ret-ty)` binds `local-name` to an
    explicit external link symbol `"link_sym"` (preserving exact ASCII case, e.g., when the defining module
    was compiled with `--sym-prefix`).
  - Uses the exact same type/ABI/mutability/alias rules as local `def` leaves (`<= 16` flattened GPR parameter
    words, `<= 8` FP parameter registers (Windows x64: `<= 16` positions in all),
    `i64`/`u64`/`i32`/`u32`/`usize`/`isize`/`c-ptr`/`f32`/`f64`, `(slice u8|f32|f64 [mut])`,
    `(ptr u8|u16|u32|u64|i64|f32|f64 [mut])`, and `--allow-fp-simd` gating).
  - Emits standard relocatable external symbol references (`R_X86_64_PLT32` on ELF64 x86-64, `R_AARCH64_CALL26`
    on ELF64 AArch64, and `ARM64_RELOC_BRANCH26` with `_`-prefixed `N_UNDF|N_EXT` symbols on Apple Mach-O64)
    only for external leaves actually referenced by emitted code; unused `extern-leaf` declarations emit zero
    `UND` symbols and never appear in `--emit-header`.
  - **Link-time ABI/signature enforcement (`--emit-leaf-sigs`):** Regular freestanding objects without
    `--emit-leaf-sigs` or `extern-leaf` pay +0 bytes and +0 companion symbols. Passing `--emit-leaf-sigs` on an
    exporting module (or compiling a module that declares `extern-leaf`) emits a zero-size hidden companion
    symbol `xa_leafsig_<emit_sym>_<sha256_16>` keyed by canonical parameter kinds (including element types and
    `ro`/`mut` qualifiers), the layout (field names, offsets, widths and types) of every `struct-layout` that the
    signature names or reaches through struct and pointer fields (cycles included), and return type (`.bss` offset 0 size 0 `STT_NOTYPE` `STV_HIDDEN` on ELF64 so it
    never shadows `emit_sym` in `gdb`/`llvm-symbolizer`/`llvm-objdump` or `.dynsym` while linking cleanly
    across GNU `ld.bfd`, `gold`, and `lld` in static, `-fPIE -pie`, and `-shared -Wl,-z,defs` modes; `N_PEXT`
    `N_ALT_ENTRY` on Mach-O64). Every importing module referencing an `extern-leaf` emits a linker-enforced
    dependency on that exact companion: each calling leaf ends in an unreachable trap followed by a branch to every
    companion it needs (`brk #0` + `b` with `R_AARCH64_JUMP26` or `ARM64_RELOC_BRANCH26`, `ud2` + `jmp` with
    `R_X86_64_PLT32`). On x86-64 that costs 2 bytes per calling leaf plus 5 per companion. Unlike an `R_*_NONE`
    relocation, which LLD 18 discards, a branch holds under GNU `ld.bfd`/`gold`, `lld` and
    `ld64.lld -dead_strip`. No Alien-S object contains an `R_*_NONE` relocation, and the verifier rejects one that does.
    Mismatched declarations (such as `(slice u8 mut)` vs `(slice f32 mut)`) or definers compiled without
    `--emit-leaf-sigs` fail closed at link time with an undefined `xa_leafsig_*` reference across executables,
    `-fPIE -pie`, `ar` static archives, Android NDK, and Mach-O `-dylib` on the enforcing linkers above;
    because the companion is hidden,
    `extern-leaf` definers must be linked into the same static link unit or DSO (cross-DSO imports across
    separate `.so` files do not resolve the hidden companion), and when linking ELF shared libraries (`-shared`),
    pass `-Wl,-z,defs` (`--no-undefined`) because GNU ld and lld permit undefined symbols in DSOs by default.
    The check covers the definition that the static linker sees. It assumes static linking, or a definer that
    is non-preemptible in its DSO (`--hidden`, `-Bsymbolic`, or a version script). A default-visibility leaf in
    a DSO can be interposed at load time by a symbol that has no matching companion, so the signature
    guarantee doesn't hold for it.
  - `--hidden` applies only to defined globals of the module (`STV_HIDDEN` / `N_PEXT`), leaving external `UND`
    imports linkable across separately compiled `.o` objects or static archives (`ar`).
  - Conservatively propagates synchronization effects (`sync`), preserves full ABI caller-saved register
    clobbers (never IPRA-narrowed), accepts no attribute on `extern-leaf` except an
    [AVX-512 contract](#x86-64-v512-simd-avx-512-vnni-and-bf16), forbids `(attrs isr)` leaves
    from calling external leaves, requires strict C/linker identifiers `[A-Za-z][A-Za-z0-9_]*`, rejects
    reserved namespaces (every prefix that `extern-c` refuses, any leading `_`, `l_xa_`, and `main`) plus post-`--sym-prefix` `xa_leafsig_` collisions and
    local-leaf/`.rodata`/`--trap-mode` collisions, and fails closed on `--out-elf`, `--out-bin`,
    hosted `wasm32`, and direct `--lean --alien-s` extraction.
  - **Wasm32 host imports:** on `wasm32-none`, `(extern-leaf name ["field"] (params...) -> ret :module "mod")` declares a
    function that the host supplies as `mod.field`, with any module name rather than only `env`. `:module` is required
    there and rejected on every other target. Two modules may export the same `field`. In the object, the symbol of an
    import is `mod.field`, so `wasm-ld` keeps them apart. A module may combine host imports with statics. Under
    `--verify-ir`, list each import that the object uses in `--allow-wasm-import`, as in
    `--allow-wasm-import 'touch.now:i32->f64,touch.host.log:i32,i32->'`. A second `--allow-wasm-import` adds to the list.
    The field name starts after the last dot. The verifier compares module and name separately, so this entry never admits
    a field `host.log` of module `touch`. It also refuses a host import whose symbol is not `mod.field`, and an object with
    two global symbols of one name.
  - **Reserved symbols:** no leaf may define a symbol in the namespaces listed above for imports, and what counts is the
    final name. So `(def t_gc_run ...)` compiles, but not with `--sym-prefix r`, which would make it `rt_gc_run`. The only
    exceptions are `alien_ml_NAME` and `rt_dw_NAME` through `link-name`. `alien-ir-verify` applies the same rule to the dump
    (with `--sym-prefix`) and to every global definition of the object. A Windows dump holds the final names but not where
    they come from, so there the verifier refuses a public name that ends with the leaf's own name: for `alien_ml_add`, call
    the leaf something other than `add`.
  - **Static storage next to `extern-leaf`:** on ELF64 and Mach-O64 targets a leaf may read and write the module's statics
    (`static-buf`, `static-data`, `static-i64` and the narrower words) before and after it calls an `extern-leaf`, and
    `--emit-leaf-sigs` works as well. A static may be passed to the external leaf only as a slice, through a `:borrowed` slice
    parameter. Windows COFF targets still reject a module that has both.
  - **Tier-B opt-in trust boundary (`--verify-ir` + `--allow-extern-leaf`):** Under `--verify-ir`,
    `build/alien` NEVER auto-approves `(extern-leaf ...)` declarations from the source file. The integrator
    must explicitly pass `--allow-extern-leaf <sym[:ngpr[:gpr|void|fp[:nfp]]][:bM],...>` (every allowlisted symbol is
    part of the TCB). Bit `i` of `:bM` lets GPR argument `i` be `:borrowed`, a slice or a `(ptr S)`; without it, none may. `build/alien` reads `--file` once into an immutable private snapshot (zero TOCTOU
    re-read), cross-checks every source `(extern-leaf ...)` against the caller's allowlist (failing closed on
    any unauthorized symbol, GPR/FP count mismatch, return-class mismatch, or malformed/empty/over-budget
    `--quoted-def`), and forwards exact `sym:ngpr:gpr|void|fp:nfp[:bM[:pN]]` specs to `alien-ir-verify --strict-unpriv` (`:pN` marks the
    `:borrowed` arguments that are a one-word `(ptr S)`, which has no length in the next argument), which
    enforces raw-only Alien-S gating, exact Tier-2 stack-argument slots, 16-byte framed/unframed SP alignment,
    GPR + XMM caller-saved liveness (including implicit FP call/tail-jmp args) and return-register class
    binding, closed ISR boundaries, and `.rodata`/`local-buf` non-escape across registers, Tier-2 stack slots,
    and local wrappers.
- **Compile-time safety checks:**
  - Inherits the module leaf `<= 16` flattened ABI word cap (6 register words + up to 10 ordered stack words on x86-64; 8 register words + up to 8 ordered stack words on AArch64; sibling tail-call elimination is disabled for `fs-stack` callees).
  - Allows narrowing `(slice u8 mut) -> (slice u8)` automatically, while rejecting `(slice u8) -> (slice u8 mut)`.
  - Across separately compiled `.o` modules linked via `extern-leaf`, whole-program acyclicity, no-GC behavior,
    and total cross-module stack depth are link-time trust assumptions, while `(attrs isr)` leaves stay isolated
    by the ISR-to-extern ban.
  - Rejects passing the same mutable slice variable twice as `(slice u8 mut)` in one call (preventing same-parameter mutable aliasing).
    A struct pointer and a `field-slice` of it count as one object: a call may take both only when both are read-only.
- **Lowering:** Compiles to `call.rt` with `(nogc t)` and zero MIR safepoints on both x86-64 and AArch64.
- **Size optimization (`-Os`) & frameless true leaves:** Under `-Os`, cost-gated `def-` inlining excludes recursive, address-taken, `local-buf`, and ISA-incompatible callees. Wasm32 also considers larger single-site private callees and inlines a narrowed argument only when its call-boundary check is redundant. The compiler prunes unused internal bodies, re-verifies and audits the resulting AIR, and keeps the original code if inlining grows the code section or increases native spills. Wasm32 `-Os` also reuses same-type locals with disjoint lifetimes and computes low address bits in i32 where no full-width check depends on them. Call-free, non-ISR, zero-alloca, zero-spill true leaves elide frame prologues/epilogues on x86-64 and AArch64 (preserving full frame records on all non-leaves), and AArch64 ELF inline OOB stubs fold into range-gated branches (`< 28 KiB` for `tbz`/`tbnz`, `< 900 KiB` for `b.cond`/`cbz`/`cbnz`).
- **Verification suite:**
  [`tests/multi_target/freestanding/alien_s_xmod_call_leaf_test.aln`](../tests/multi_target/freestanding/alien_s_xmod_call_leaf_test.aln)
  verifies separate compilation, linking (`ld`/`clang`/`ar`/`ld.lld`/`ld64.lld`), native x86-64 and
  `qemu-aarch64` execution, ELF64/Mach-O64 relocations and link-time ABI signature enforcement,
  `--hidden`/`--sym-prefix`/`--emit-header`/`--verify-ir`/`--allow-extern-leaf`, fail-closed
  `wasm32-none` rejection without `:module`, Win64 importer companions (plus hosted Win64 COFF `extern-c` regression), and
  exhaustive fail-closed compile-time and IR-verifier negatives.
  [`tests/multi_target/alien_s/als_s3_1b_interop_test.aln`](../tests/multi_target/alien_s/als_s3_1b_interop_test.aln)
  covers `void`, `i32`, `u32`, Wasm32 host imports and `static-addr`. It runs them live on
  x86-64, under `qemu-aarch64` (with Apple's stack layout too) and under Node, and cross-links an iOS archive.

```lisp
;; Fixed 32-byte capability slot and bounds-check-elided lookup using sar-scaled entry count.
(struct-layout CapSlot
  (obj_id u64)
  (epoch  u64)
  (rights u64)
  (flags  u64))

(def cap-slot-rights ((caps (slice u8)) (slot i64) (expect-epoch i64)) -> i64
  ;; sizeof(CapSlot) == 32 == (1 << 5); sar proves 0 <= slot*32 <= len(caps)-32 without overflow.
  (if (or (< slot 0) (>= slot (sar (len caps) 5)))
    (return -1))
  (let ((off i64 (shl slot 5)))
    (if (!= (field-get CapSlot epoch caps off) expect-epoch)
      (return -2))
    (return (field-get CapSlot rights caps off))))

(def cap-has-right ((caps (slice u8)) (slot i64) (expect-epoch i64) (need i64)) -> i64
  (let ((r i64 (call-leaf cap-slot-rights caps slot expect-epoch)))
    (if (< r 0) (return 0))
    (return (if (= (bit-and r need) need) 1 0))))
```

---

## Bounds-Check Elimination and Leaf Codegen

Typed Alien-S closes the gap with `gcc -O3` without disabling safety checks by combining a sound difference-constraint solver during expansion with specialized AIR-L and x86-64/AArch64 leaf codegen:

### Difference-Constraint Bounds Proofs (`a - b <= c`)

- The expander tracks exact mathematical-integer constraints `a - b <= c` over scalar locals, slice lengths (`xa-s-len-NAME`), and `0` (`xa-s-zero`) across `if`, `and`/`or`/`not`, `let`/`let*`, `set!`, and validated inductive `while` steps.
- Recognized idioms include `(sizeof S)`, `(offsetof S f)`, non-wrapping index arithmetic, and `sar`-scaled table entry counts such as `(>= slot (sar (len table) 5))` for 32-byte struct or page-table indexing.
- **Canonical sum atoms, 3-variable exact sum invariants, and Zero-Trip Witness
  (`src/air/opt/xa_air_opt_r8.aln`):** Tracks wrapping 64-bit sums of pipe-free locals (`xa-s-sum|a|b`) with
  the exact signed non-overflow theorem (`0 <= a`, `0 <= b`, `0 <= a +_64 b` implies `a + b <= INT64_MAX`),
  verifies exact mod-2^64 `a + b == c` loop invariants (`xa-air-rt-s-sum3-after-while`) with loop-invariant
  bounds, single-increment inner scans, and strict `let`-shadowing/scope checks, and uses post-loop
  zero-trip returns (`xa-air-rt-s-while-nonzero-trip`) to establish `1 <= bnd` and entry lower bounds.
- A successful checked access establishes bounds facts for subsequent accesses on the same slice; any unproven lower or upper check stays emitted, and sub-64-bit `put*!` value checks are retained unless storing an in-range literal.

### Loop Versioning, Inversion, Unrolling, Hoisting, and Branchless Conditions

- **Nonnegative & bounded-length loop versioning:** An outermost `while` whose remaining guards vanish when
  slice lengths lie in `[0, 2^62 - 1]` (or monotonic induction variables start `>= 0`) splits on
  `(!= (shr (or l1 ...) 62) 0)` (and `(< i 0)` for unclamped monotonic IVs). Hostile negative or
  near-`INT64_MAX` inputs stay on the fully checked slow path, while the fast arm runs guard-free.
  For module leaves whose body unconditionally reaches a checked slice access before any observable effect,
  zero-slow-loop lowering replaces the duplicate slow copy with an exact entry/wraparound `bounds` trap.
- **Bottom-tested inversion & 2x read-only scan unrolling (`xa-air-rt-s-try-invert-versioned`,
  `xa-air-rt-s-try-unroll-2x`):** Eligible loops starting at `0` with non-wrapping `<= bound - K`
  (`1 <= K <= 4096`) invert into a single pre-entry guard plus a bottom-tested loop. Small pure read-only
  early-exit stride-`K` scans (`1 <= K <= 4096`) on module leaves ending strictly in `(set! i (+ i K))`
  additionally unroll 2x (`stride = 2*K`, strictly allowlisted against calls, writes, MMIO, atomics, ISA
  intrinsics, and `i`-shadowing) before falling into the 1x cleanup loop.
- **Constant-trip & GF(2) LFSR/CRC unrolling:** Constant-bound `<= 8` loop counters seed relevance automatically so fixed-trip bit loops unroll cleanly; 1-bit shift-xor LFSR/CRC loops compose over GF(2) into a single parallel 2-accumulator XOR tree.
- **Range fusion, 1-bit case-fold, and branchless conditions:** Adjacent signed range checks `(or (< e 0) (> e K))` / `(and (>= e 0) (<= e K))` fuse bit-exactly into `(u> e K)` / `(u<= e K)` for `0 <= K <= 2^31 - 1`, 1-bit-differing constant equalities (such as `'e'`/`'E'`) fuse into a single masked compare, `(if c (- 0 x) x)` lowers to branchless `select` (`cmov`), and eager `{0, 2^k}`, `{-1, 1}`, and 3-way `(-1, 1, 0)` conditionals lower branch-free.
- **Freestanding `-O2` AIR-L optimization & constant hoisting:** Freestanding `-O2` leaves run `xa-air-opt-l-mod` (with `"loop-opt"` and `"no-loop-vec"`), hoist non-imm32 `i64` constants out of call-free natural loops and across dominating blocks, fold `mul 10 + add` into 2-cycle `lea` pairs, thread 1-2-instruction `jmp` trampolines, invert top-tested loop preheaders into fallthrough entry guards, and tail-merge duplicate return stubs.

### Backend Leaf Optimizations

- **Address-base reuse:** Checked struct accesses with a variable `base-off` compute `ptr + base` once and fold each constant field offset directly into the ModRM/SIB or `ldur`/`stur` memory operand along dominating guard chains.
- **No-heap-regs (`r12`/`r13`) propagation:** On x86-64, [`xa-be-x64-leaf-call-p`](../src/be/x64/xa_be_x64_api_b.aln) treats `call-leaf` edges as call-graph leaves so callers of NHR leaves also unlock pinned GC heap registers `r12` and `r13` (and AArch64 unlocks `x26`/`x27`).
- **Intra-module IPRA clobber masks:** Leaves compiled earlier in the same module record the exact caller-saved GPRs and XMM clobber bit (bit 16) their final code writes ([`xa-be-x64-ipra-ir-mask`](../src/be/x64/xa_be_x64_api_b.aln)), so later callers preserve all untouched caller-saved registers across `call-leaf` without spilling (any unaudited op or untracked XMM write falls back conservatively to the full caller-saved set).
- **Compact `noguard` leaf codegen & layout (`src/be/x64/xa_be_x64_isel_c.aln`, `src/be/x64/xa_be_x64_peep.aln`):** 64-bit `bt` bit-test branch fusion (`bt-rr` + `jb`/`jae`), REX-free 32-bit `mov` encoding for low GPRs, volatile-safe R2 store-to-load forwarding, bitfield/byte-store/ALU peepholes, shallow-DAG block ordering (`nb >= 80`), dead callee-saved `push`/`pop` stripping, single-`mov` trampoline tail-merging, compact loop-latch tail-duplication, and 16-byte backedge loop alignment.
- **32-byte hot-leaf alignment (`align32`):** Module-internal leaves align on 32-byte boundaries (and Ring-0 KVM handlers align on 64-byte cache lines) to avoid front-end decode starvation.
- **Wasm32 loop checks without a second loop:** A Wasm32 trap has no reason code, so a counted loop that only reads memory
  gives the same result wherever it traps. At `-O2` and `-Os`,
  [`src/comp/fs/xa_fs_s3_licm.aln`](../src/comp/fs/xa_fs_s3_licm.aln) (section 8.5) computes the last index before such a
  loop and traps right there if a NULL, constant index or 32-bit address check would fail in some iteration. The loop then
  runs with `i32` addresses and one exit test, and the engine still checks each access against the memory size. A loop
  keeps its checks when it stores, calls, exits early or contains another loop, when only some iterations read the
  address, and in modules with a trap handler or bounded recursion. At `-Os` it must also lose at least two checks per
  iteration. The error message can change from `memory access out of bounds` to `unreachable`.
  [`wasm32_simd_loop_speed_test.aln`](../tests/multi_target/wasm32/wasm32_simd_loop_speed_test.aln) counts the
  instructions of an `f32` dot product loop and compares results and traps with a model, also in a 4 GiB memory.
- **Wasm32 `-O2` and `-Os` leaf bodies:** A last pass over each finished body
  ([`src/comp/fs/xa_fs_s3_licm.aln`](../src/comp/fs/xa_fs_s3_licm.aln), section 9) keeps `usize`, `u32` and pointer
  values in `i32` locals and widens them only where an `i64` operand needs it. It splits a local that holds unrelated
  values, merges copies, and reuses parameter slots once the parameter is dead. A value qualifies only when every write
  has an unsigned bound below 2^32, so signed and 64-bit values keep their width. The pass covers SIMD128 and keeps the
  original body when the result isn't smaller, or when the body uses atomics or bulk memory, exceeds 64 KiB of code, or
  nests more than eight loops.
  [`wasm32_leaf_body_test.aln`](../tests/multi_target/wasm32/wasm32_leaf_body_test.aln) checks `-O1`, `-O2` and `-Os`
  against a BigInt model over boundary values.

---

## Module-Level Static Storage, TLS, and Wasm32 Linear Memory

Freestanding and `--alien-s` modules may declare module-level storage. Mutable declarations require
`--allow-static-mut`. Native objects can also carry immutable `static-data :ro` alongside `const-table`
and `const-bytes`.

```lisp
(static-buf page 4096 :align 4096)                        ; .bss, page aligned, (slice u8 mut) of length 4096
(static-buf ring 64 :align 64 :export)                    ; exported: STB_GLOBAL+STV_HIDDEN / N_EXT|N_PEXT
(static-data lut (array u32 4) (1 2 3 0xFFFFFFFF))        ; .data, typed table: table-ref / table-set! / len
(static-i64 hits 0 :atomic)                               ; .bss word, only static-atomic-* may touch it
(static-u32 mode 7)                                       ; .data word, static-get / static-set!
(static-i64 per-thread 0 :tls)                            ; .tbss Local-Exec TLS (hosted ELF64 Linux/Android only)

(def count ((n i64)) -> i64
  (put! page 0 1)                                         ; BCE proves (len page) == 4096
  (table-set! lut 3 (+ (table-ref lut 3) 0))              ; unsigned index + u32 value range checks
  (return (static-atomic-xadd! hits n)))
```

### Declarations

- **`(static-buf name size [:align N] [:section "s"] [:mut] [:export])`:** a mutable zero-initialized buffer
  (`:mut` changes nothing inside the module, but an exported object needs it for `mut` importers in other modules); `1 <= size <= 67108864`; `:align` is a power of two in `1..4096` (default `16`). It is
  always emitted as zero-fill storage (`SHT_NOBITS`, `SHF_ALLOC|SHF_WRITE`; Mach-O64 `__DATA,__bss` `S_ZEROFILL`;
  Wasm32 `.bss.<name>` segment), never as materialized zero bytes, and `name` is a borrowed `(slice u8 mut)` with
  compile-time length `size` and proven base alignment.
- **`(static-data name (array elem N) (v0 ...) [:align N] [:section "s"] [:mut] [:export])`:** a mutable initialized
  array; `elem` is `u8|u16|u32|u64|i64|f32|f64` (`f32`/`f64` need `--allow-fp-simd`), exactly `N` literal
  initializers, `1 <= N * sizeof(elem) <= 4194304`, default alignment `max(16, sizeof(elem))`, placed in `.data`
  (Mach-O64 `__DATA,__data`, Wasm32 `.data.<name>`). `u8` data binds as a byte slice, `f32`/`f64` data as a typed
  float slice, and `u16`/`u32`/`u64`/`i64` data as a typed table read with `(table-ref t i)` and written with
  `(table-set! t i v)` (unsigned index check against `N`, unsigned value range check for `u16`/`u32`).
- **`(static-data name type (v0 ...) :ro [:align N] [:export])`:** Immutable array or naturally aligned
  `(c-struct Name (field type) ...)` with one initializer per element or field. Floating-point fields require `--allow-fp-simd`. Address slots accept
  `(leaf-addr leaf)` or `(static-addr name)` in `u64` or `c-ptr`. Both support forward references
  within the module. The emitted object uses `.rodata.static` for literal-only ELF data and `.data.rel.ro.static`
  for ELF address slots. Mach-O uses `__TEXT,__const` and `__DATA_CONST,__const` respectively, and COFF
  uses `.rdata`. Use RELRO when linking ELF position-independent images. With `:export`, another
  object in the image can declare the matching C `extern const` object and call its function pointers.
- **`(static-i64 name init [:align N] [:atomic] [:tls] [:export])` / `(static-u32 ...)` / `(static-u16 ...)` / `(static-u8 ...)`:** one naturally aligned word or sub-word
  (`:align` may only raise the natural `8`/`4`/`2`/`1`). `init == 0` goes to `.bss` (`.tbss` with `:tls`), other values to
  `.data` (`.tdata`).
- **`:section "name"` (ELF64 only, strict allowlist):** `static-buf` may use `.bss.<name>` or `.alien.<name>`
  (zero-fill `SHT_NOBITS`), `static-data` may use `.data.<name>` or `.alien.<name>` (`SHT_PROGBITS`), with
  `[.A-Za-z0-9_-]` names of 2..64 bytes. Everything else is rejected, explicitly including `.data.rel.ro*`,
  `.bss.rel.ro*`, `.preinit_array`, `.init_array`, `.fini_array`, `.text*`, `.rodata*`, and TLS sections; one
  `.alien.<name>` section cannot mix zero-fill and initialized statics. When a module declares statics, the code
  `--section` may not live under `.data`, `.bss`, `.rodata`, `.tdata`, `.tbss`, or `.alien` (no RWE output section).
  Every emitted section is checked `!(SHF_WRITE && SHF_EXECINSTR)` before the object is published.
- **Names and visibility:** names are `[A-Za-z][A-Za-z0-9_.-]*`, may not use compiler/runtime prefixes (`rt_`,
  `xa_`, `xbx_`, `xglb_`, `xstr_`, `xsd_`, `xfn_`, `acr_`, `m4b_`, `alien_`, `_`, ...), and every static object symbol
  (module-private or exported) must differ from every leaf symbol (after `--sym-prefix`), `const-table` /
  `const-bytes` / `struct-layout` name, other static, `rt_prim_oob`, `__heap_base`, and the `--trap-mode` symbol.
  Statics are module-private (`STB_LOCAL`, non-external `N_SECT`, `WASM_SYM_BINDING_LOCAL`) unless `:export`, which
  is always non-preemptible hidden external linkage independent of `--hidden`: `STB_GLOBAL` + `STV_HIDDEN` (ELF64),
  `N_EXT|N_PEXT` (Mach-O64), `WASM_SYM_VISIBILITY_HIDDEN` (Wasm32), named with `--sym-prefix`. An exported static
  links across objects within one image; other DSOs reach it only through exported leaves, so a checked static slice
  can never be interposed by a definition with a different extent or alignment.

### Accessors, Atomics, and ISR Exclusivity

- `(static-get w)` / `(static-set! w v)` read and write a non-`:atomic` static word; `static-u8`/`static-u16`/`static-u32` stores trap on values outside `[0, 2^W - 1]`.
- `:atomic` words are exclusive: plain `static-get` / `static-set!` are rejected on them, and
  `(static-atomic-load w [:order])`, `(static-atomic-load-acq w [:order])`, `(static-atomic-store! w v [:order])`,
  `(static-atomic-store-rel! w v [:order])`, `(static-atomic-cas! w expected desired [:order])`,
  `(static-atomic-xchg! w val [:order])`, `(static-atomic-xadd! w delta [:order])`,
  `(static-atomic-fetch-or! w mask [:order])`, and `(static-atomic-fetch-and! w mask [:order])` accept
  only `:atomic` words. Sub-64-bit stores, `xchg`, and both `cas` operands trap on values outside `[0, 2^W - 1]`;
  `xadd`/`or`/`and` wrap modulo `2^W`. On AArch64, `static-atomic-load` and `static-atomic-store!` conservatively emit
  `ldar*`/`stlr*` even for `:relaxed` (so static `:atomic` word accesses are always distinguishable from plain loads
  and stores during static-data verification). Static atomics carry the `sync` effect bit through `call-leaf`; on
  `wasm32-none`, `:atomic` static words require `--allow-wasm-atomics`.
- Static buffers and `u8` data are ordinary slices: `at`, `put!`, `load-u16..64`, `put-u16..64!`, `field-get`,
  `mmio-*`, slice atomics, `slice-sub`, and `call-leaf` arguments all work, with the constant length and base
  alignment fed into difference-constraint BCE and the MMIO/atomic alignment proofs (a constant in-bounds aligned
  static access compiles to zero bounds or alignment checks). `at-unchecked` is rejected on any static-derived slice.
  At `-O2`, static storage may alias every compatible slice and pointer view regardless of mutability.
- **ISR exclusivity:** module-private plain statics are single-threaded, non-ISR state. `:tls` statics are never
  reachable from `(attrs isr)` leaves, a static referenced by both `(attrs isr)` leaves and normal leaves must be an
  `:atomic` word, and no static-derived slice (mutable or read-only, including `slice-sub` views) may be passed to an
  `(attrs isr)` callee through `call-leaf`. The hidden static-word bindings cannot be spelled in source.

### Addressing, Relocations, and Thread-Local Storage

- **x86-64 ELF64:** `lea r, [rip + sec + off]` with `R_X86_64_PC32` against the section symbol (`-4` addend) for
  every static, module-private or exported, so objects link into non-PIE, `-fPIE -pie`, and `-shared -Wl,-z,defs`
  images with zero text relocations and no GOT indirection.
- **AArch64 ELF64:** `ADRP + ADD` (`R_AARCH64_ADR_PREL_PG_HI21` + `R_AARCH64_ADD_ABS_LO12_NC`).
- **Apple ARM64 Mach-O64:** `ADRP + ADD` with `ARM64_RELOC_PAGE21` + `ARM64_RELOC_PAGEOFF12` against the static's
  symbol (resolved by MIR label to the exact symbol-table index).
- **Wasm32:** `i32.const <addr>` with a padded `R_WASM_MEMORY_ADDR_SLEB` relocation against the `.bss.<name>` /
  `.data.<name>` data symbol in `linking` v2 (`R_WASM_MEMORY_ADDR_LEB` memarg offsets for direct loads). Wasm32
  objects encode zero-fill segments as bytes, so a module's `static-buf` storage is capped at 16777216 bytes; larger heaps use
  `(wasm-heap-base)` and `(wasm-memory-grow pages)`.
- **`:tls` (Local-Exec only):** requires `--allow-tls` and `--allow-static-mut` (`--tls-model local-exec` is
  accepted and is the only model), and is accepted only on hosted ELF64 Linux/Android `--alien-s` targets
  (`x86_64-linux`, `aarch64-linux`, `aarch64-linux-android` with `--android-api 29` or newer). TLS words live in
  `.tbss`/`.tdata` (`SHF_TLS`, `STT_TLS`; AArch64 TLS sections align to at least 64 bytes so `PT_TLS` keeps Bionic's
  alignment). x86-64 reads the thread pointer with `mov r, fs:[0]` and adds the `R_X86_64_TPOFF32` offset with a
  flag-preserving `lea r, [r + disp32]`; AArch64 uses `mrs r, TPIDR_EL0` plus `ADD lsl #12` / `ADD` with
  `R_AARCH64_TLSLE_ADD_TPREL_HI12` / `R_AARCH64_TLSLE_ADD_TPREL_LO12_NC`. TLS relocations target the static's exact
  `STT_TLS` symbol. Local-Exec objects must be linked into the main executable (static, non-PIE, or PIE); `-shared`
  links fail at link time by design. TLS is rejected on `*-none` targets, Apple Mach-O64 (Darwin TLV),
  `wasm32-none`, inside `(attrs isr)` leaves, and with `--out-elf`/`--out-bin`.
- **Outputs:** static storage requires `--out-obj` (flat `--out-elf`/`--out-bin` images have no loader for
  `.bss`/`.data`). Modules without statics emit byte-identical objects whether or not the capability flags are passed.

### Wasm32 Linear-Memory Intrinsics (`--target wasm32-none`)

- `(wasm-heap-base)` returns the linker-defined `__heap_base` address (an undefined `WASM_SYM_UNDEFINED` data
  symbol, `i32` zero-extended to `i64`). `alien-ir-verify --verify-wasm-fs` admits exactly this undefined data
  symbol as a zero-addend value read and rejects direct, stack/register, local-variable, global, and call-propagated
  memory-access bases derived from it (memory-stored allocator metadata is not tracked through linear memory);
  `--verify-ir` on `wasm32-none` passes `--allow-static-mut` / `--allow-wasm-grow` through to that object audit.
- `(static-addr name)` returns the linear-memory address of a `static-buf`, `static-data` or static word, so that the host
  can read or fill it through the exported memory. Like every static it needs `--allow-static-mut`, in the compiler and in
  `alien-ir-verify`. `:atomic` statics and every other target reject it: on native targets a static address may not leave
  the code whose accesses the verifier bounds.
- `(wasm-memory-size)` emits `memory.size 0` (zero-extended pages).
- `(wasm-memory-grow pages)` requires `--allow-wasm-grow`, traps unless `0 <= pages <= 65535`, emits
  `memory.grow 0`, and sign-extends the result so a failed grow returns `-1`. Without the flag `wasm32-none` keeps
  its zero-`memory.grow` invariant.

### Verification Contract

- `--emit-mir` appends a `(sdata-table ...)` to the MIR dump. Each row records the static label, section,
  size, alignment, `rw` or `ro` access, kind, `(off N)`, `(sym "name")`, and any `(reloc N "target")` slots.
  `alien-ir-verify --strict-unpriv` validates section placement, alignment, non-overlap and exact object
  relocations. It binds every `lea-rip` or `adr-lbl` static reference to a declared row and rejects writes
  through read-only rows. Add `--allow-static-mut` for mutable rows, and `--allow-tls --tls-model local-exec`
  for TLS (`--android-api N` must specify at least 29 on Android).
- A fail-closed forward dataflow then runs over every function of the module. Registers and frame slots carry
  abstract values (untracked integer; integer interval with a value id, a power-of-two alignment, and a symbolic
  upper bound such as `off <= 64 - n`; static pointer `row + [lo, hi]`; tainted static-derived value; or frame
  address). Frame slots are keyed by their offset from the entry stack pointer, so `rsp`/`rbp` (and `sp`/`x29`)
  aliases share one slot map, and every store invalidates the tracked slots its bytes overlap. Blocks are visited in
  reverse postorder with a deduplicated dirty set, and only loop heads widen (compare-immediate and loop-invariant
  register thresholds, capped per head).
- Branch edges refine both operands of register-vs-register compares (signed, unsigned, and sign tests), `test`
  alignment guards, `tbz`/`tbnz #63`, and `subs`; signed register compares also resolve modular offsets
  `x = y + k (mod 2^64)` (`|k| < 2^63`) by intersecting existing intervals, tightening both operands, and pruning
  infeasible always-wrapping or impossible-equality edges; a compare fact dies as soon as either compared register is
  overwritten. An adjacent x86-64 `setcc r8; movzx r, r8` pair yields exactly `[0, 1]` whatever `r` held; either half
  alone keeps the taint. Every memory access whose base or index is static-derived (base+displacement, x86-64 SIB, AArch64
  register-indexed and pair forms) must be proven inside `[0, size)` with exact non-wrapping arithmetic (symbolic
  bounds cancel for `slice-sub` views). Atomics need an offset alignment and a row alignment of at least their
  width, so `(atomic-xadd-u64! b (* i 8) 1)` and runtime-guarded offsets verify; `:atomic` words admit only
  full-width offset-0 accesses (`mov` of the word's width or a `lock` / acquire / release / exclusive form).
- Static pointers never escape to untracked memory, FP/SIMD registers (GPR-to-FP moves and FP reloads of spilled
  pointers fail), unknown or indirect callees, or any caller-saved register at a `ret`; the compiler zeroes the
  caller-saved registers a static-bearing leaf wrote with a static-derived value before each `ret` (and turns such
  a leaf's x86-64 tail jumps into `call` + scrub + `ret`). Declared GPR return lanes (`rax`/`rdx`, `x0`/`x1`) hold
  results, so the compiler does not zero them; the verifier checks them for static addresses like every other
  caller-saved register. A frame that held a static pointer may not have its address escape. `lidt` and `lgdt` copy a
  10-byte descriptor into a system register, and `ldmxcsr` copies 4 bytes into `MXCSR`, so none of those bytes may come from a
  spilled static or frame address.
- Functions are summarized bottom-up in Kahn order over the acyclic call graph (live-in registers, clobbers, and
  caller-frame reads, writes, and escapes over every path; cyclic call graphs are rejected fail-closed whenever
  `(sdata-table ...)` is present, so recursive functions cannot combine with module statics even under
  `--allow-bounded-recursion`, while acyclic modules with `--allow-bounded-recursion` still verify). A call or tail call that hands static- or frame-derived
  values to an in-module callee (in registers, outgoing stack slots, or a caller frame the callee reads) re-analyzes
  the callee in exactly that context, memoized per context: the callee's own accesses, escapes, and laundering
  returns are checked against the real rows, its exit values flow back with exact provenance, and an `(attrs isr)`
  callee reached directly or transitively rejects static arguments. Static slices passed in registers, on the
  stack, or split across both must carry a length that keeps them inside the row. ISR functions may not reference
  `:tls` rows or call non-ISR functions, and only `:atomic` rows may be shared between ISR and normal functions.
  Verified static addresses are then handed to the Tier-B pass as opaque raw data words.
- At compile time the same rules apply transitively: a static-rooted slice (including `slice-sub` views) may not be
  passed into any callee parameter that reaches an `(attrs isr)` leaf or an `at-unchecked` access across the module
  call DAG.
- `--verify-ir` also passes the staged object to `alien-ir-verify --strict-unpriv --allow-static-mut --air-file <mir> --obj-file <staged.o>` (`--obj-file` requires `--strict-unpriv` with standalone `--air-file` and conflicts with `--verify-elf-mir`, `--image`, and `--ct-check`), which independently decodes the
  ELF64 or Mach-O64 object with every header, table, string, and relocation offset bounds-checked: only allowlisted
  sections with exact flags may appear (no `SHT_REL`/`RELR`/`CREL`, `SHF_EXCLUDE`, extra executable sections, or
  executable `.note.GNU-stack`; Mach-O sections limited to `__TEXT,__text`, `__TEXT,__const`, and declared
  `__DATA,__data`/`__DATA,__bss`, with no duplicates, no relocations outside `__text`, and alignment shifts of at
  most 12); zero-fill rows must be `SHT_NOBITS` / `S_ZEROFILL` and data rows `PROGBITS` with `SHF_WRITE|SHF_ALLOC`
  (plus `SHF_TLS` for TLS); each row's symbol must have the right kind (`STT_OBJECT` / `STT_TLS`), value, size,
  section, and binding (`STB_LOCAL`, or `STB_GLOBAL`+`STV_HIDDEN` / `N_EXT|N_PEXT` for `:export`), and no undeclared
  symbol may live in a static section; and every relocation against static storage must be an ISA-gated direct or
  Local-Exec form (never GOT) bound to the row's `:tls` flag, target a declared row base, sit on the expected
  instruction bytes (`lea [rip+0]`, `ADRP`/`ADD`, flag-preserving `mov fs:[0]` + `lea`, `mrs TPIDR_EL0` + `ADD`),
  pair AArch64 `HI`/`LO` halves, and match the verified MIR reference count per row. The decoder indexes sections,
  symbols, and relocations in vectors and hash maps, so its cost is linear in their total count.
  On AArch64 the relocations of each `(leaf-addr f)` must also name the start of `f`, in the order of the verified MIR.
- The freestanding object writers re-read every emitted ELF64/Mach-O64 object (header, `.text` bytes, W^X flags,
  and exact relocation tuples) before publishing it.
- `alien-lean --alien-s` rejects every static declaration fail-closed (stateful leaves are not extracted).

---

## Checked MMIO and Hardware Fences

On x86-64 and AArch64, typed leaves access caller-supplied device register mappings through byte slices using explicit volatile MMIO operations (never ordinary `at`, `load-u*`, `put*!`, or `field-get`/`field-put!`):

- **`(mmio-load-u8 regs off)`:** Zero-extended `i64` (`0..255`, 1-byte volatile load).
- **`(mmio-load-u16 regs off)`:** Zero-extended `i64` (`0..65535`, 2-byte aligned volatile load).
- **`(mmio-load-u32 regs off)`:** Zero-extended `i64` (`0..4294967295`, 4-byte aligned volatile load).
- **`(mmio-load-u64 regs off)`:** Raw 64-bit `i64` word (8-byte aligned volatile load).
- **`(mmio-put-u8! regs off val)`:** 1-byte volatile store (`0 <= val <= 255`).
- **`(mmio-put-u16! regs off val)`:** 2-byte aligned volatile store (`0 <= val <= 65535`).
- **`(mmio-put-u32! regs off val)`:** 4-byte aligned volatile store (`0 <= val <= 4294967295`).
- **`(mmio-put-u64! regs off val)`:** 8-byte aligned volatile store (any `i64` bit pattern).

Loads accept `(slice u8)` or `(slice u8 mut)`; writes require `(slice u8 mut)`. Both the slice base address
and byte offset `off` must be multiples of the register width, and `len >= width` and
`0 <= off <= len - width` must hold. Misalignment, out-of-range offsets, or out-of-range narrow store values
trap fail-closed with `bounds` **before** touching the device register. Every valid access emits exactly one
little-endian, exact-width volatile AIR-L op (`l.load.vol` / `l.store.vol`) that the compiler can never
merge, eliminate, or hoist.

### Hardware Memory Fences

- **`(fence-acq)`:** `lfence` on x86-64; `dmb oshld` on AArch64.
- **`(fence-rel)`:** `sfence` on x86-64; `dmb osh` on AArch64.
- **`(fence-seq)`:** `mfence` on x86-64; `dsb sy` on AArch64.

Use `(fence-acq)` after reading device status before consuming DMA data, and `(fence-rel)` before writing a
device doorbell. On x86-64, `sfence` orders stores (including write-combining stores); regular write-back
loads stay ordered before later stores under TSO, while `(fence-seq)` (`mfence`) provides a full load/store
barrier. On AArch64, `dmb oshld` orders prior loads and `dmb osh` orders loads and stores at Outer Shareable
scope; use `(fence-seq)` (`dsb sy`) when full-system completion is required. Synchronization effects
propagate transitively across `call-leaf` only for callees that perform MMIO, fences, atomics, or privileged
ISA ops.

```lisp
;; VirtIO-MMIO queue doorbell publication (x86-64 & AArch64).
(def notify-queue ((regs (slice u8 mut)) (queue i64)) -> i64
  (fence-rel)
  (mmio-put-u32! regs 80 queue) ;; VirtIO-MMIO QueueNotify at byte offset 0x50
  (return 0))
```

Production ARM64 GICv3 Redistributor and VirtIO-MMIO HAL drivers written entirely in Typed Alien-S live in [`examples/alien_os/unified_a64/a64_hal_leaves.aln`](../examples/alien_os/unified_a64/a64_hal_leaves.aln).

---

## Checked 64-Bit Atomic Slice Operations and ISR Leaves

Typed Alien-S provides naturally 8-byte-aligned 64-bit atomic operations over byte slices on both x86-64 and AArch64:

- **`(atomic-load-acq-u64 s off)`** (`(slice u8)` or `(slice u8 mut)`): Acquire 64-bit load (`mov` + compiler barrier on x86-64 TSO; `ldar` on AArch64).
- **`(atomic-store-rel-u64! s off val)`** (`(slice u8 mut)`): Release 64-bit store (`mov` + compiler barrier on x86-64 TSO; `stlr` on AArch64).
- **`(atomic-cas-u64! s off expected desired)`** (`(slice u8 mut)`): Seq-cst compare-and-swap returning the previous 64-bit word (`lock cmpxchg` on x86-64; baseline ARMv8.0 `ldaxr`/`stlxr` retry loop on AArch64).
- **`(atomic-xadd-u64! s off delta)`** (`(slice u8 mut)`): Seq-cst atomic fetch-add returning the previous 64-bit word (`lock xadd` on x86-64; baseline ARMv8.0 `ldaxr`/`add`/`stlxr` retry loop on AArch64).

Every 64-bit slice atomic enforces 8-byte alignment on both slice base and `off` plus `len >= 8` and `0 <= off <= len - 8`, trapping fail-closed with `bounds` on misalignment or out-of-bounds access. Proven bounds and 8-byte alignment facts reuse cleanly across subsequent operations.

### Checked 32-Bit Lock-Free Atomics and Raw Pointer Atomics

Typed Alien-S also provides six naturally 4-byte-aligned 32-bit lock-free atomics across `x86-64-none`, `aarch64-none`, `aarch64-apple-none`, and hosted `--alien-s` targets (results zero-extend to unsigned `0..0xFFFFFFFF` in `i64`):

- **`(atomic-load-acq-u32 target idx)`** (`(slice u8 [mut])` or `(ptr u32 [mut])`): Acquire 32-bit load (`mov` + compiler barrier on x86-64 TSO; `ldar w` on AArch64).
- **`(atomic-store-rel-u32! target idx val)`** (`(slice u8 mut)` or `(ptr u32 mut)`): Release 32-bit store (`mov` + compiler barrier on x86-64 TSO; `stlr w` on AArch64).
- **`(atomic-cas-u32! target idx expected desired)`** (`(slice u8 mut)` or `(ptr u32 mut)`): Seq-cst 32-bit compare-and-swap returning the previous unsigned 32-bit word (`lock cmpxchg` dword on x86-64; ARMv8.1-A `casal w` or ARMv8.0 `ldaxr`/`stlxr` on AArch64).
- **`(atomic-xadd-u32! target idx delta)`** (`(slice u8 mut)` or `(ptr u32 mut)`): Seq-cst 32-bit atomic fetch-add returning the previous unsigned 32-bit word (`lock xadd` dword on x86-64; `ldaddal w` or `ldaxr`/`add`/`stlxr` on AArch64).
- **`(atomic-fetch-or-u32! target idx mask)`** (`(slice u8 mut)` or `(ptr u32 mut)`): Seq-cst 32-bit atomic fetch-OR returning the previous unsigned 32-bit word (`lock cmpxchg` retry loop on x86-64; `ldsetal w` or `ldaxr`/`orr`/`stlxr` on AArch64).
- **`(atomic-fetch-and-u32! target idx mask)`** (`(slice u8 mut)` or `(ptr u32 mut)`): Seq-cst 32-bit atomic fetch-AND returning the previous unsigned 32-bit word (`lock cmpxchg` retry loop on x86-64; 32-bit `mvn w` + `ldclral w` or `ldaxr`/`and`/`stlxr` on AArch64).

Pointer targets, range rules, and codegen flags:

- **Raw pointer atomics:** All six `*-u32` atomics accept `(ptr u32 [mut])` and all four `*-u64` atomics
  accept `(ptr u64 [mut])` with element indexing `p[idx]` at `base + idx * sizeof(T)`. Mutating ops require
  `mut`, element width must match (`u32` vs `u64`), and every call traps fail-closed on `NULL`, misaligned
  base (`base & 3 != 0` / `base & 7 != 0`), or negative/overflowing `idx`. Slice forms enforce 4-byte/8-byte
  alignment on both slice base and byte offset `off` (rejecting misaligned literal offsets at compile time
  for `u32`, while `u64` traps at runtime) plus `0 <= off <= len - w`.
- **Unsigned u32 range-trap vs modulo-`2^32` rules:** `atomic-store-rel-u32!` (`val`) and `atomic-cas-u32!` (both `expected` and `desired`) trap fail-closed on values outside `[0, 0xFFFFFFFF]`, matching `put-u32!` and `ptr-put-u32!` so out-of-range inputs cannot silently truncate into a spurious CAS match. Arithmetic and bitmask RMW ops (`atomic-xadd-u32!`, `atomic-fetch-or-u32!`, `atomic-fetch-and-u32!`) use standard wrapping modulo-`2^32` low-32-bit semantics.
- **AArch64 LSE selection & freestanding `-Os`:** Pass `--a64-lse` or `--no-a64-lse` on AArch64 Typed Alien-S targets to force ARMv8.1-A LSE (`casal`/`ldaddal`/`ldsetal`/`mvn w` + `ldclral`) vs ARMv8.0 LL/SC (`ldaxr`/`stlxr`). Pass `-Os` to optimize freestanding codegen for size (attaching `opt-size`, eliding internal 16-byte loop alignment padding on x86-64, and setting default `--leaf-align` to `1` on x86-64 and `4` on AArch64 instead of `32`); a later `-O1` or `-O2` clears `-Os`.
- **Verification boundary:** Native codegen and post-RA MIR are verified end-to-end via `--verify-ir` (`alien-ir-verify --strict-unpriv`) and [`tests/multi_target/freestanding/alien_s_u32_atomics_test.aln`](../tests/multi_target/freestanding/alien_s_u32_atomics_test.aln). Direct Lean 4 extraction (`alien-lean --alien-s`) currently supports 64-bit slice atomics and fails closed on 32-bit atomics and `(ptr u32|u64)` atomic forms.

### Sub-Word (`u8`/`u16`) Atomics, Explicit C11 Memory Orders, and `--tsan-atomics`

Typed Alien-S provides naturally aligned `u8` (1 B), `u16` (2 B), `u32` (4 B), and `u64` (8 B) lock-free atomics across x86-64, AArch64 (ARMv8.1-A LSE and ARMv8.0 LL/SC), and Wasm32, with optional trailing C11 memory-order keywords (`:relaxed`, `:acquire`, `:release`, `:acq-rel`, `:seq-cst`):

- **Sub-word and word forms:** `atomic-load-{u8,u16,u32,u64}`, `atomic-store-{u8,u16,u32,u64}!`, `atomic-cas-{u8,u16,u32,u64}!`, `atomic-xchg-{u8,u16,u32,u64}!`, `atomic-xadd-{u8,u16,u32,u64}!`, `atomic-fetch-or-u32!`, `atomic-fetch-and-u32!`, plus backward-compatible `atomic-load-acq-{u32,u64}` (default `:acquire`) and `atomic-store-rel-{u32,u64}!` (default `:release`). All other forms default to `:seq-cst`.
- **Memory-order validation:** Loads accept `:relaxed`, `:acquire`, or `:seq-cst` (`:release` and `:acq-rel` are compile-time errors). Stores accept `:relaxed`, `:release`, or `:seq-cst` (`:acquire` and `:acq-rel` are compile-time errors). RMW ops accept all five orders. `(atomic-fence)` (default `:seq-cst`) and `(atomic-fence :acquire | :release | :acq-rel | :seq-cst)` emit C11 thread fences (`:relaxed` is rejected).
- **Order-appropriate native lowering:**
  - **x86-64:** Loads emit `movzx`/`mov`; `:relaxed` and `:release` stores emit plain `mov` (no `xchg`/`mfence`); `:seq-cst` stores emit `lock xchg`; `u8`/`u16`/`u32`/`u64` RMWs emit native `lock xadd`, `lock xchg`, and `lock cmpxchg` at the exact 8/16/32/64-bit operand width; `(atomic-fence :seq-cst)` emits a locked `xchg` on a private stack slot (a full fence for write-back memory; use `(fence-seq)` for MMIO or DMA) while weaker fences are zero-byte compiler barriers under TSO.
  - **AArch64:** Slice and pointer `:relaxed` loads/stores emit `ldr{b,h,w,x}`/`str{b,h,w,x}`, `:acquire`/`:seq-cst` loads emit `ldar{b,h,w,x}`, `:release`/`:seq-cst` stores emit `stlr{b,h,w,x}` (`static-atomic-load` and `static-atomic-store!` conservatively emit `ldar*`/`stlr*` even for `:relaxed`); ARMv8.1-A LSE emits `cas`/`ldadd`/`swp`/`ldset`/`ldclr` with exact `""`/`a`/`l`/`al` suffixes and ARMv8.0 LL/SC emits `ldxr`/`ldaxr` + `stxr`/`stlxr`, and in both lowerings only `:seq-cst` keeps the trailing `dmb ish`, because the `*al` and `ldaxr`/`stlxr` forms already provide full acquire and release ordering for `:acq-rel`. An `:acq-rel` read-modify-write still is not a full store->load fence across distinct variables, as the [AIR memory model](air.md#8-memory-model-and-atomics) explains, so code that needs that ordering, such as Dekker or futex-waiter patterns, should add an explicit `(atomic-fence :seq-cst)`. `(atomic-fence :acquire)` emits `dmb ishld` and stronger fences emit `dmb ish`.
  - **Wasm32:** Default `wasm32-none` uses a clean non-shared single-threaded linear-memory fallback (zero `0xFE` opcodes, passing `--verify-ir` without shared memory). Passing `--allow-wasm-atomics` emits native WebAssembly Threads `0xFE` linear-memory atomic opcodes (`i32.atomic.load8_u`/`load16_u`, `i32.atomic.store8`/`store16`, `i32.atomic.rmw8.{add,xchg,cmpxchg}_u`, `i32.atomic.rmw16.{add,xchg,cmpxchg}_u`, 32/64-bit equivalents, and `atomic.fence`) with `+bulk-memory` and `+atomics` target features (linking cleanly with `wasm-ld --shared-memory` without `--no-check-features`) and enables shared linear memory with an explicit maximum of at most 65536 pages. `--verify-wasm-fs --allow-wasm-atomics` still rejects every `start` section, including the `__wasm_init_memory` start function that `wasm-ld --shared-memory` can synthesize even for zero-initialized BSS. The verified alternative is a stateless module with caller-owned shared buffers and no static data or BSS segments.
- **Range, alignment, and pointer rules:** Sub-64-bit stores, `xchg`, and both `cas` operands trap fail-closed outside `[0, 2^W - 1]`; `xadd`/`fetch-or`/`fetch-and` wrap modulo `2^W`. `u8` has 1-byte alignment (always aligned); `u16`/`u32` reject misaligned literal slice offsets at compile time and check dynamic alignment at runtime (`u64` traps at runtime). Pointer forms accept `(ptr u8|u16|u32|u64 [mut])` with matching element width.
- **Optional `--tsan-atomics` instrumentation:** On `--out-obj` native ELF64 and Mach-O64 builds (rejected in `(attrs isr)` leaves, `--out-elf`/`--out-bin`, `wasm32-none`, and on non-escaping stack `(local-buf ...)` slices or subslices, which cannot pass stack pointers to external runtime hooks; pass a caller-owned slice/ptr or `static-buf` instead), `--tsan-atomics` lowers every checked atomic and fence to standard C11 ThreadSanitizer ABI hooks (`__tsan_atomic{8,16,32,64}_{load,store,fetch_add,fetch_or,fetch_and,exchange,compare_exchange_val}`, `__tsan_atomic_thread_fence`) with exact C11 `memory_order` integer codes (`0=relaxed`, `2=acquire`, `3=release`, `4=acq_rel`, `5=seq_cst`), C11 CAS failure-order mapping, and unsigned sub-word result masking. `--tsan-atomics` fails closed inside bounded recursion because the verifier cannot certify the external hooks' stack usage. Without `--tsan-atomics`, emitted objects are bit-identical with zero overhead. Verified end-to-end by [`tests/multi_target/freestanding/alien_s_s3_atomics_c11_test.aln`](../tests/multi_target/freestanding/alien_s_s3_atomics_c11_test.aln).

### Symbol Visibility (`(attrs (visibility default))`)

`--hidden` hides every exported leaf of a module. An exported `def` can name its own visibility instead, and that choice wins
over the flag. So one object can hold the public entry points of a shared library next to leaves that only the library calls.

```lisp
;; Public entry point of the shared library, even in a `--hidden` build.
(def mix_open ((rate i64)) -> i64 (attrs (visibility default))
  (return (call-leaf mix_check rate)))
;; Callable from the library's other objects, but never exported.
(def mix_check ((rate i64)) -> i64 (attrs (visibility hidden))
  (return (+ rate 1)))
```

- A leaf without the attribute follows the command line: hidden with `--hidden`, otherwise default. Its object, header and MIR dump stay
  as they were. The attribute combines with the others. Any other value, a second one, or the attribute on a `def-` is an error.
- **ELF64:** the symbol is `STB_GLOBAL` with `STV_DEFAULT` or `STV_HIDDEN`. **Mach-O64:** it is `N_EXT`, with `N_PEXT` when hidden.
- **Wasm32:** a hidden leaf has `WASM_SYM_VISIBILITY_HIDDEN` and a default one has no flag. `wasm-ld --export-dynamic` then exports only the
  default leaves, and `--export=NAME` works as before. The attribute alone exports nothing.
- **Win64:** COFF symbols have no visibility, so both kinds are plain external symbols and the object doesn't change. Only `--export-dll` exports a
  leaf from a DLL, and naming a hidden leaf there is an error.
- **Images:** `--out-elf` and `--out-bin` have no dynamic symbols, so there the attribute has no effect.
- `--emit-header` puts `__attribute__((visibility("...")))` on the declaration, for GCC and Clang outside Windows. It overrides the
  header's `visibility push(hidden)` and the caller's `-fvisibility=hidden`.
- Calls inside the module always go straight to the leaf. As with any default ELF symbol, though, a `(leaf-addr f)` in `static-data` may
  resolve to another library's definition of the same name.
- `--verify-ir` holds an ELF64 or Mach-O64 object to the declared visibility. The dump of a module that uses the attribute ends with
  `(leaf-vis ("name" "default"|"hidden") ...)`, one row per exported leaf, with the symbol as a third string when `(link-name ...)` chose it.
  `alien-ir-verify` requires each row to have a strong function symbol in the code section, under its exact name and with that visibility, and every
  other global definition to be hidden. The rows come from the compiler, so this finds an object that differs from the dump. A `--hidden` build passes
  `--hidden` on, which demands the same of a module without rows. For an `--out-elf` image only the rows are checked: each must name a function
  of the dump. The Wasm32 verifier doesn't check visibility.
- `alien-lean --alien-s` checks the attribute and then ignores it, as it doesn't change what a leaf computes.
An exported Wasm32 `def` may also carry `(attrs weak)`, which emits `BINDING_WEAK` so an embedder's strong definition wins the link instead of colliding with a freestanding fallback such as `memcpy`. Other targets and private leaves reject it.

A weak leaf isn't the implementation that will run, so the compiler keeps everything else in its module away from it. The leaf needs a direct C ABI, which rules out ISR entries and slice parameters on top of the multi-value and C-struct returns that exported Wasm leaves already can't have. No `call-leaf`, `leaf-addr`, `isr-addr`, `leaf-offset` or constant pointer table in the module may name it, and the module can't carry `--allow-bounded-recursion` or `--max-stack-bytes`, because a replacement has no certified frame and the entry wrappers of a bounded-recursion module would call the local body straight. Call a weak fallback from another module instead, through an `extern-c` declaration that the linker binds to whichever definition wins. `--emit-header` omits a weak standard-library name, since the system's own header already declares it.

`--verify-ir` needs the integrator to name exactly the weak functions with `--allow-weak <s,...>`. The independent verifier rejects a reserved binding or visibility value before it consults that list, along with weak imports, a name left over, any direct call, `ref.func`, table, element segment or address relocation that targets a weak definition, and any combination with a stack or recursion certificate.

- [`tests/multi_target/alien_s/als_leaf_visibility_test.aln`](../tests/multi_target/alien_s/als_leaf_visibility_test.aln) checks the symbol bytes
  of eight targets, forged objects and dumps, C and C++ callers under `-fvisibility=hidden -Werror`, and `dlsym` on a live `.so`.

### Interrupt-Safe Leaves (`(attrs isr)`)

Interrupt service routines declare `(attrs isr)` immediately after `-> i64`:

```lisp
;; Interrupt-safe bitmask counter update: zero red-zone, zero FP/SIMD, full GPR preservation.
(def irq_tick ((counters (slice u8 mut)) (mask i64)) -> i64 (attrs isr)
  (let ((bits i64 (popcnt-swar mask)))
    (return (atomic-xadd-u64! counters 0 bits))))
```

- Statically rejects non-ISR-safe `(popcnt x)` (requiring `(popcnt-swar x)`) and rejects `call-leaf` calls to any leaf lacking `(attrs isr)`.
- On the normal non-trapping path on both x86-64 and AArch64, emits zero red-zone dependency, preserves every clobbered GPR other than the return register (`rax`/`x0`, never touching platform register `x18` on AArch64), and uses strictly integer ALU instructions (zero FP/SIMD state clobber).
- Verified on x86-64 and AArch64 (`qemu-aarch64`) by [`tests/alien_s/run_alien_s_s2_atomics_test.aln`](../tests/alien_s/run_alien_s_s2_atomics_test.aln) (alignment/OOB traps, 4-thread spinlock/xadd contention, GPR preservation, disassembly hygiene, and `alien-ir-verify --strict-unpriv`).

---

## Privileged and ISA Intrinsics

For freestanding OS kernels and bare-metal HALs, Typed Alien-S exposes architecture-gated hardware ISA intrinsics. Every intrinsic lowers to the single privileged AIR-L opcode `l.isa` (`eff = read|write|sync`, `flags = mem-ordered|volatile|privileged`, zero GC safepoints), propagates synchronization effects across `call-leaf`, disables constant loop unrolling, and fails closed on unprivileged AIR modules, wrong architectures, and `wasm32`.

### x86-64 Intrinsics

- **Port I/O** (`port` in `dx` low 16 bits; reads zero-extend to `i64`):
  - `(x64-in8 port)`, `(x64-in16 port)`, `(x64-in32 port)` -> `i64`.
  - `(x64-out8! port val)`, `(x64-out16! port val)`, `(x64-out32! port val)`.
- **Model-Specific Registers:** `(x64-rdmsr msr)` -> `i64` (`(edx << 32) | eax`) and `(x64-wrmsr! msr val)`.
- **Timestamp Counter & Halt:** `(x64-rdtsc)` -> `i64` and `(x64-hlt)`.
- **CPUID** (preserves caller `rbx`): `(let-mv ((eax i64) (ebx i64) (ecx i64) (edx i64)) (x64-cpuid leaf subleaf) ...)` (four zero-extended 32-bit outputs).
- **Hardware RNG with Carry Flag:** `(let-mv ((val i64) (ok i64)) (x64-rdrand) ...)` and `(let-mv ((val i64) (ok i64)) (x64-rdseed) ...)` (`ok = 1` when `CF = 1`, `ok = 0` and `val = 0` on retry).

```lisp
;; Reads 64 bits of hardware entropy via RDRAND with bounded retries and writes to out[0..8).
(def read-hw-entropy ((out (slice u8 mut))) -> i64
  (if (< (len out) 8) (return -1))
  (let ((tries i64 0))
    (while (< tries 16)
      (let-mv ((val i64) (ok i64)) (x64-rdrand)
        (if (= ok 1)
          (progn
            (put-u64! out 0 val)
            (return 1))))
      (set! tries (+ tries 1)))
    (return 0)))
```

### x86-64 `v512` SIMD (AVX-512, VNNI and BF16)

With `--allow-fp-simd`, leaves for ELF x86-64 targets (`x86-64-linux`, `x86-64-linux-android`, `x86-64-none`) can use
512-bit vectors. Every other target rejects them, and so does an `(attrs isr)` leaf.

```lisp
;; Dot product: full vectors with FMA, then one masked step for the last 1 to 15 elements.
(def dot_avx512 ((a (ptr f32)) (b (ptr f32)) (n i64)) -> f32
  (attrs avx512)
  (let* ((acc f32x16 (v512-setzero-f32)) (i i64 0))
    (while (<= (+ i 16) n)
      (set! acc (v512-fmadd-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i) acc))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (set! acc (v512-fmadd-f32 (v512-maskz-loadu-f32 k a i) (v512-maskz-loadu-f32 k b i) acc))))
    (return (v512-reduce-add-f32 acc))))

(def dot ((a (ptr f32)) (b (ptr f32)) (n i64)) -> f32
  (if (cpu-has-avx512) (return (call-leaf dot_avx512 a b n)))
  (return (call-leaf dot_scalar a b n)))
```

- **Types:** `f32x16`, `f64x8`, and one integer type written `i32x16`, `i8x64` or `u8x64`. `v512` takes the type of its
  initializer. Vectors are locals only: they cross calls through memory, not as parameters or results. A lane mask
  (`mmask16`, `mmask8`, or 64 bits for bytes) is an `i64`, and bits above the lane count are ignored.
- **CPU checks:** `(cpu-has-avx512)` is true when the CPU has AVX-512F, BW, DQ and VL with AVX2 and FMA, and the OS saves
  that state. `(cpu-has-avx512-vnni)` also needs VNNI, and `(cpu-has-avx512-bf16)` also needs AVX512_BF16 (CPUID leaf 7,
  subleaf 1, EAX bit 5, which the probe reads only when leaf 7 reports that subleaf). Neither feature implies the other.
  The first check runs `cpuid` and caches the answers in private `.bss` words. On Linux and Android, `ALIEN_NO_AVX512=1`
  in the environment turns all of them off; any other value has no
  effect. `x86-64-none` has no environment.
- **Guards:** each `v512` operation must sit where a check proved the feature on every path, or in a leaf marked
  `(attrs avx512)`, `(attrs avx512-vnni)`, `(attrs avx512-bf16)`, or both features together. Calls to a marked leaf need
  the same proof, and `--emit-header` states the
  requirement for C callers, which must check the CPU themselves. Other targets, and compiles without `--allow-fp-simd`,
  refuse the attribute even on a leaf that has no `v512` operation.
- **Other modules:** an import of a marked leaf states the same contract, as in
  `(extern-leaf dot_avx512 ((a (ptr f32)) (b (ptr f32)) (n i64)) -> f32 (attrs avx512))`, and its calls need the same proof.
  The contract is part of the `xa_leafsig_*` companion that `--emit-leaf-sigs` writes, so GNU ld refuses an import that
  leaves it out. LLD ignores the companion on x86-64.
- **Memory:** `v512-{loadu,load}-{f32,f64,i512}` as `(op p [i])`, and `v512-{storeu,store}-{f32,f64,i512}!` as
  `(op p [i] v)`. The index counts elements of a typed slice or pointer, and bytes of a `u8` one. Slice bounds and NULL
  pointers trap. The aligned names compile to the unaligned instruction, so a misaligned address does not fault.
- **Masked memory:** `(v512-maskz-loadu-{f32,f64} k p [i])`, `(v512-maskz-loadu-i8 k p [i])` and
  `(v512-mask-storeu-{f32,f64}! k p [i] v)`. Only lanes with a set bit are read or written, so a tail may end at the last
  element of a slice or a page. The bounds check covers lanes up to the highest set bit, and an index whose byte offset
  would overflow traps.
- **Arithmetic:** `v512-{add,sub,mul,div,max,min}-f32`, `v512-{add,sub,mul}-f64`, `v512-{add,sub}-i32`,
  `v512-{and,or,xor}-i512`, and `v512-fmadd-{f32,f64}` (`a * b + c`, rounded once). `max` and `min` return the second
  operand for a NaN or two zeros, as `vmaxps` does.
- **Other operations:** `v512-set1-{f32,f64,i32}`, `v512-setzero-{f32,f64,i512}`, `(v512-maskz-mov-f32 k v)`, and bit casts
  `v512-cast-{f32,f64}->i512` and `v512-cast-i512->{f32,f64}`. `(v512-dpbusd-i32 acc a b)` adds four products of
  unsigned `a` bytes and signed `b` bytes to each lane, without saturation.
- **BF16:** BF16 values travel as pairs in the 512-bit integer type, so there is no 256-bit type for them. The conversions
  round to nearest, ties to even, and they turn a subnormal input into a signed zero, as `vcvtneps2bf16` does; the
  conversions don't consult the rounding mode. `(v512-cvtneps2bf16 a)` converts 16 `f32` values into the low 32 bytes and
  zeroes the rest, which a masked store with mask `255` then writes in exactly 32 bounds-checked bytes.
  `(v512-cvtne2ps2bf16 hi lo)` converts both vectors, and its second operand lands in the low half, matching
  `vcvtne2ps2bf16` and `_mm512_cvtne2ps_pbh`. `(v512-dpbf16ps acc a b)` adds the two BF16 products of each pair to an
  `f32x16` accumulator, 32 multiply-adds in one instruction. The processor decides how the intermediate products round,
  so Alien doesn't promise one vendor's answer in the last bit. The intrinsics work on registers, and the checked loads
  and stores above are how operands reach memory; there are no 128- or 256-bit forms, because Alien-S has no such type
  yet. There's also no `--x64-avx512` flag to switch any of this on, since `--allow-fp-simd` is the opt-in and a CPU check
  or a contract attribute carries the feature proof.
- **Reductions:** `v512-reduce-add-{f32,f64,i32}` and `v512-reduce-max-f32`. The FP sums add upper and lower halves, the
  same order as GCC and Clang `_mm512_reduce_add_ps`. The `i32` sum wraps and is sign-extended.
- **Registers:** 15 vectors fit in registers. More live vectors move to the stack, which costs a load or a store per use.
  So does each vector that is live across a `call-leaf`, because the caller runs `vzeroupper` first.
- **Verification:** `--verify-ir` proves the guard on each AVX-512 instruction again from the machine IR, and rejects a
  512-bit value that stays in a register across `vzeroupper` or a call. It compares the CPU probe with the exact expected
  instructions, and rejects any other use of its flag words, a flag word without the probe, and a static with its name.

[`als_v512_simd_test.aln`](../tests/multi_target/alien_s/als_v512_simd_test.aln) compares every operation with scalar C at
`-O1`, `-O2` and `-Os`, including tails that end at an unmapped page. It also ports the inner tiles of two
`ext/ml` kernels: [feature interaction](../ext/ml/rt_interact_ops.h) and [HSTU attention](../ext/ml/rt_hstu_ops.h).
[`als_v512_bf16_test.aln`](../tests/multi_target/alien_s/als_v512_bf16_test.aln) compares the conversions with an integer
reference over ties, NaNs, infinities and subnormals, runs the dot product in a masked tail, spilled kernels and a leaf
that needs VNNI as well, and refuses each feature under the other's proof.

### AArch64 NEON, DotProd and I8MM operations

These `v128` operations each compile to one AArch64 instruction under `--allow-fp-simd`, plus register copies and spills
where allocation needs them. A halfword lane in `v16..v31` also needs a broadcast before it, because lane forms only reach
`v0..v15`. They fill the gaps that quantized matrix kernels hit: summing and converting rows without leaving the vector
registers, unpacking nibbles, and multiplying 2x8 by 8x2 byte matrices.

```lisp
(def tile_i8mm ((o (ptr u8 mut)) (a (ptr u8)) (b (ptr u8)) (n i64)) -> i64 (attrs a64-i8mm)
  (let ((acc i32x4 (v128-splat-i32 0)) (i i64 0))
    (while (< i n)
      (set! acc (v128-smmla-i8->i32 acc (load-v128 a i) (load-v128 b i)))
      (set! i (+ i 16)))
    (put-v128! o 0 acc))
  (return 0))

(def tile ((o (ptr u8 mut)) (a (ptr u8)) (b (ptr u8)) (n i64)) -> i64
  (if (cpu-has-a64-i8mm) (return (call-leaf tile_i8mm o a b n)))
  (return 1))
```

- **Matrix multiply:** `(v128-smmla-i8->i32 acc a b)` reads `a` and `b` as two rows of eight signed bytes and adds the four
  row-by-row dot products to the lanes of `acc`, modulo 2^32: `a0*b0`, `a0*b1`, `a1*b0`, `a1*b1`. It is one SMMLA in a leaf
  that names I8MM, by `(attrs a64-i8mm)` or a `(cpu-has-a64-i8mm)` check, and in every leaf under `--a64-i8mm`. Any other
  leaf gets the portable form, on every target.
- **Pairwise:** `v128-addp-i16`, `v128-saddlp-{i8->i16,i16->i32}`, and `(v128-sadalp-i16->i32 acc a)`.
- **Narrowing:** `v128-narrow-{i32->i16,i16->u8}` and `(v128-shrn-u32->i16 a 1..16)` keep the low bits of each lane without
  saturating, and clear the upper half.
- **Shifts:** `(v128-u8x16-{shl,shr} a 0..7)`, `(v128-u8x16-shift a counts)`, whose signed byte counts shift left, or right
  when negative, `(v128-u8x16-sli a b 0..7)` and `(v128-u32x4-sli a b 0..31)`, which keep the low bits of `a` below the
  shifted `b`, and `(v128-u8x16-usra a b 1..8)`.
- **Multiply-accumulate:** `v128-{mla,mls}-i32`, `(v128-mla-lane-i32 acc a b 0..3)`, `v128-smlal-{lo,hi}-i16->i32`,
  `(v128-smlal-lane-{lo,hi}-i16->i32 acc a b 0..7)`, `(v128-mull-lane-{lo,hi}-i16->i32 a b 0..7)`, and
  `(v128-fmul-lane-f32 a b 0..3)`. Integer lanes wrap.
- **Permutes:** `v128-uzp{1,2}-i32` and `(v128-ext-u8 a b 0..15)`, which takes 16 bytes of `a` then `b` from that offset.
- **Other names:** `v128-addp-i32`, `v128-u32x4-shr` and `v128-i32x4-sar` are the portable `v128-i32x4-addp`,
  `v128-i32x4-lshr` and `v128-i32x4-ashr`. The operations above, apart from the matrix multiply, are errors outside AArch64
  rather than slow emulations.
- **CPU checks:** `(cpu-has-a64-dotprod)` and `(cpu-has-a64-i8mm)` read `ID_AA64ISAR0_EL1` and `ID_AA64ISAR1_EL1`. Linux and
  Android emulate that read for user code since Linux 4.11, which costs a trap, so check once outside a hot loop. Older
  kernels stop the process instead. Apple systems do not allow the read, so the compiler rejects the checks there. Query
  `hw.optional.arm.FEAT_I8MM` in the caller and use a contract.
- **Guards:** in a leaf that names I8MM, the matrix multiply must sit where the check proved the feature on every path, or the
  leaf must be marked `(attrs a64-i8mm)`. Otherwise it is an error, not a fallback, so call another leaf for the portable form.
  Calls to a leaf marked `(attrs a64-i8mm)` or `(attrs a64-dotprod)` need the same proof, imports state the same contract,
  and `--emit-header` names the requirement for C callers. The compiler checks all of this before it inlines a helper.
  A `const-ptr-table` may hold marked leaves, and the code that calls through it must check the CPU.
- **Module flags:** `--a64-i8mm` proves I8MM and `--a64-dotprod` proves DotProd in the whole module, next to any checks and
  contracts. Neither feature proves the other, so `--a64-i8mm` leaves the guards of `sdot` and `udot` in force.
- **Saved results prove nothing:** branch on the check itself, as `(if (cpu-has-a64-i8mm) ...)` does, alone or inside `and`.
  A result kept in an `i64` for a later block, such as a loop body, or read more than once proves nothing to the compiler
  or to `--verify-ir`. SMMLA behind it is an error, and dot products keep the baseline sequence. To check once for a whole
  loop, put the loop inside the `if`, or move it to a leaf with a contract as `tile` does above.
- **Dot products:** `v128-sdot-i8->i32` and `v128-udot-u8->i32` need no guard. Where DotProd is proven they become one `sdot`
  or `udot`, and elsewhere they keep the baseline sequence, so one object can hold both.
- **Verification:** `--verify-ir` proves each guard again from the machine IR, checks every operand, and decodes the same
  instructions from the staged ELF or Mach-O object, which must match in order, registers and immediates.
  The backend also stops with an error if one of its passes puts anything between a check and the branch it proves.

[`als_a64_dotprod_i8mm_test.aln`](../tests/multi_target/alien_s/als_a64_dotprod_i8mm_test.aln) compares every operation with a
scalar reference at `-O1`, `-O2` and `-Os`, with spilled operands and chained accumulators, and runs the baseline
operations on a Cortex-A53 model, which has neither extension. It also runs the portable integer lanes on x86-64 and in
Wasm, and checks at each level that the compiler and the verifier agree on saved, spilled and direct CPU checks, also in
kernels that use `f32` parameters or `f32x4` sums next to the check. It covers each combination of the module flag, contracts
and checks, helpers that `-O2` inlines, and loops whose bounds checks it hoists.

### AArch64 Intrinsics

- **Allowlisted System Registers (`(a64-mrs REG)` -> `i64`, `(a64-msr! REG val)`):** Enforced fail-closed at both expansion time and in `alien-ir-verify` (case-insensitive matching; unlisted registers or invalid directions are rejected):
  - **Read-only (`mrs` only):** `CNTVCT_EL0`, `CNTFRQ_EL0`, `MPIDR_EL1`, `ID_AA64ISAR0_EL1`, `RNDR`, `RNDRRS`, `ICC_IAR0_EL1`, `ICC_IAR1_EL1`, `ICC_HPPIR0_EL1`, `ICC_HPPIR1_EL1`, `ICC_RPR_EL1`.
  - **Write-only (`msr` only):** `ICC_EOIR0_EL1`, `ICC_EOIR1_EL1`, `ICC_DIR_EL1`, `ICC_SGI1R_EL1`, `ICC_ASGI1R_EL1`, `ICC_SGI0R_EL1`.
  - **Read-write (`mrs` and `msr`):** `CNTV_CTL_EL0`, `CNTV_CVAL_EL0`, `CNTV_TVAL_EL0`, `ICC_PMR_EL1`, `ICC_BPR0_EL1`, `ICC_BPR1_EL1`, `ICC_CTLR_EL1`, `ICC_SRE_EL1`, `ICC_IGRPEN0_EL1`, `ICC_IGRPEN1_EL1`.
- **Hardware RNG with Validity Flag:** `(let-mv ((val i64) (ok i64)) (a64-rndr) ...)` and `(let-mv ((val i64) (ok i64)) (a64-rndrrs) ...)` (`ok = 1` when `Z = 0`, else `ok = 0` and `val = 0`).
- **Hypervisor & Secure Monitor Calls (SMCCC `x0..x3` -> `x0..x3`):** `(let-mv ((r0 i64) (r1 i64) (r2 i64) (r3 i64)) (a64-hvc0 a0 a1 a2 a3) ...)` (`hvc #0`) and `a64-smc0` (`smc #0`).
- **Wait, Cache Maintenance by VA, and Explicit Barriers:** `(a64-wfi)`, `(a64-dc-cvac addr)`, `(a64-dc-civac addr)`, `(a64-dc-ivac addr)`, `(a64-ic-ivau addr)`, `(a64-dsb-sy)`, `(a64-dsb-ish)`, `(a64-dsb-ishst)`, `(a64-isb)`.

Verified on x86-64 and AArch64 (`qemu-aarch64`) by [`tests/alien_s/run_alien_s_s2_mmio_test.aln`](../tests/alien_s/run_alien_s_s2_mmio_test.aln).

---

## Real-World Leaf Patterns and Verified Performance

Typed Alien-S powers real production data-plane and bare-metal OS leaves across the repository, frequently beating matched `gcc -O3` C11 twins while keeping bounds and alignment checks enabled:

### Proven Authoring Patterns

- **8-byte SWAR zero-byte scanning ([`bench/alien_os/alienhal_s2_leaves.aln`](../bench/alien_os/alienhal_s2_leaves.aln)):** `fdt_walk_64k_s2` peels two 8-byte `load-u64` SWAR zero-byte probes (`(w - 0x0101..01) & ~w & 0x8080..80` + `(shr (ctz m) 3)`) before falling into its loop, beating fair SWAR C11 `-O3` on 64 KiB Device Tree parsing.
- **Zero-spill bitwise-fold validation ([`bench/alien_os/alienfs_s2_leaves.aln`](../bench/alien_os/alienfs_s2_leaves.aln)):** `os_acc_fs_allowed_s2` checks 43 packed `u64` provenance/lease/capability fields by folding XOR/range bits into one accumulator inside small `let` scopes (`<= 4` live registers, zero stack spills).
- **Zero-SIMD constant-time bare-metal cryptography ([`tools/crypto/mldsa65_leaf.aln`](../tools/crypto/mldsa65_leaf.aln)):** Freestanding Stage-1 `cap_mldsa65_verify` (20 `--strict-unpriv` leaves linked into `examples/alien_os/unified_x64/`) compiles with zero SSE/AVX/x87/AMX instructions so Ring-0 boot kernels never touch FPU state.

### Checked-In Benchmarks vs C11 `-O3`, Clang `-O3`, and Rust `#![no_std]` `-O3` (`AMD EPYC Genoa`, x86-64)

- **Canonical bare-metal byte-slice suite ([`bench/alien_s/results.json`](../bench/alien_s/results.json), [`bench/alien_s/README.md`](../bench/alien_s/README.md), 5/5 bit-exact parity, `--verify-ir`):**
  - `cmp_bytes` (256 B): **13.95 ns** (`18.35 GB/s`) vs Clang `14.94 ns`, GCC `16.06 ns`, Rust `20.74 ns` (**1.07x to 1.49x** faster).
  - `eq_bytes` (256 B): **10.17 ns** (`25.16 GB/s`) vs Clang `13.95 ns`, GCC `15.89 ns`, Rust `20.58 ns` (**1.37x to 2.02x** faster).
  - `find_byte` (256 B): **22.20 ns** (`11.53 GB/s`) vs Clang `26.79 ns`, GCC `26.92 ns`, Rust `28.97 ns` (**1.16x to 1.31x** faster).
  - `scan_dec_exp` (10 B batch): **5.94 ns** (`168.24 Mcalls/s`) vs Clang `6.33 ns` (**1.05x** faster), Rust `6.75 ns` (**1.14x** faster), and GCC `5.68 ns` (within 0.27 ns).
  - `crc32c_sw` (256 B, zero LUT): **1,271.98 ns** (`201.26 MB/s`) vs Rust `1,476.73 ns` (**1.16x** faster), Clang `1,583.94 ns` (**1.24x** faster), GCC `2,994.74 ns` (**2.35x** faster).
  - **Compiled `.text` footprint:** **1,295 B** on `x86-64-none -O2` (`0` undefined symbols, 60 B smaller than Rust `no_std -O3` `1,355 B` which pulls `2` panic relocations) and **1,340 B** on `aarch64-none -O2`; GCC `-O3` `1,243 B`, Clang `-O3` `995 B`.
- **Ring-0 KVM microkernel syscalls ([`bench/alien_os/kvm/results.json`](../bench/alien_os/kvm/results.json)):**
  - Beats bare-metal GCC `-O3` on all 5 functional Ring-0 workloads: `cap_check` (**49.12** vs `53.63 cyc`), `pte_map` (**48.72** vs `52.24 cyc`), `ipc_send_recv` (**97.10** vs `101.83 cyc`), `frame_alloc_free` (**109.63** vs `115.37 cyc`), and `cap_mint_check_revoke` (**140.75** vs `143.70 cyc`); the `null` round-trip control is at parity (`55.73` vs `55.78 cyc`).
  - Hardware-isolated CR3+PCID multi-domain vs Linux ([`kvm_md_results.json`](../bench/alien_os/results/kvm_md_results.json)): IPC **261.6 ns** (**9.28x** faster than Linux `pipe2`, parity with bare-metal C `261.7 ns` at `10/27` paired wins) and hardware `#PF` fault + domain respawn **914.5 ns** (**106.9x** faster than Linux `fork`+`waitpid`, `#1` vs bare-metal C `918.4 ns` at `17/27` paired wins).
- **SMP + VirtIO-Net direct leaves ([`bench/alien_os/results/smp_net_results.json`](../bench/alien_os/results/smp_net_results.json)):**
  - Beats the matched hardened C11 `-O3` twin across all 7 direct-call leaf workloads (`arp`, `http_get`, `rpc_add`, `sched_tick`, `udp_echo_64`, `udp_echo_1472`, `udp_echo_64_x32`).
- **HW-HAL data-plane leaves ([`bench/alien_os/alienhal_results.json`](../bench/alien_os/alienhal_results.json)):**
  - `nvme_4k_qd1`: **38.69 ns** p50 vs C11 `-O3` `47.00 ns` (**1.21x** faster).
  - `fdt_64k`: **11.75 us** p50 vs C11 `-O3` `12.83 us` (**1.09x** faster).
  - `acpi_walk`: **0.30 us** p50 vs C11 `-O3` `0.33 us` (**1.10x** faster).
  - `timepage_seqlock`: **2.08 ns** p50 (within 2% of C11 `-O3` `2.04 ns`, C leads).
- **AlienFS storage & access leaves ([`bench/alien_os/alienfs_results.json`](../bench/alien_os/alienfs_results.json), five median leads vs GCC `-O3`, 40 Lean 4.36.0 proofs in [`AlienFsS2Proofs.lean`](../bench/verify/alien_s/AlienFsS2Proofs.lean)):**
  - Each figure is the median p50 of five repeats. Both sides used fresh processes. The p99 verdicts varied between captures, so these are not tail-latency claims.
  - `cow_snapshot_pin`: **4.58 ns** vs C `5.03 ns` (**1.10x** faster).
  - `os_acc_fs_allowed`: **9.98 ns** vs C `10.88 ns` (**1.09x** faster).
  - `aoslog_frame_verify`: **86.61 ns** vs C `97.03 ns` (**1.12x** faster).
  - `hot_log_append`: **8.80 ns** vs C `10.20 ns` (**1.16x** faster).
  - `hot_log_read_4k`: **711.22 ns** vs C `715.97 ns` (less than 1% faster).

---

## Compilation Pipeline, Runtime Integration, and Verification

### How Typed Alien-S Lowers Through AIR-L

```text
Ordinary Alien  ──► AIR-H ─── legalize ──┐
                                         ├─► AIR-L ──► MIR / RA / ASM ──► ELF / Mach-O / KVM
Typed Alien-S   ──► Alien-S v2 `routine` ┘
```

[`xa-air-rt-s-expand`](../src/air/rt/xa_air_rt_expand.aln) (single runtime leaves) and
[`xa-air-rt-s-expand-mod`](../src/air/rt/xa_air_rt_expand.aln) (multi-leaf modules) validate the typed
surface subset, run difference-constraint BCE and loop versioning, split slice parameters into `(base, len)`
ABI words, and emit ordinary portable Alien-S v2 `routine` forms. The standard runtime lowerer
([`xa_air_rt.aln`](../src/air/rt/xa_air_rt.aln)) lowers those forms to AIR-L, and the existing x86-64 and
AArch64 backends select instructions, allocate registers, and encode machine bytes with zero separate
backend.

### Runtime Core Leaves & x86-64 Template Shards

Typed Alien-S already implements hot portable runtime routines shared across all native builds:

- **Byte & string primitives ([`xa_air_rt_w1_data.aln`](../src/air/rt/xa_air_rt_w1_data.aln)):** `rt_w1d_cmp_bytes` (unsigned lexicographic comparator for `map-keys` strings, symbols, and slices), `rt_w1d_eq_bytes_raw` (slice/string equality), and `rt_w1d_find_byte_raw` (`u8-vec-find`).
- **Numeric scanning ([`xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln)):** `rt_w1n_scan_dec_exp` (shared by Eisel-Lemire `rt_el_scan` and `rt_f64_parse_exact`; verified by [`tests/alien_s/run_alien_s_num_selftest.aln`](../tests/alien_s/run_alien_s_num_selftest.aln)).

On x86-64, all portable runtime routines (including Typed Alien-S runtime leaves) are preassembled into template shards read by [`src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln`](../src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln). After editing a runtime leaf, regenerate shards with `make templates` and check freshness with `make templates-check`; AArch64 builds lower reachable runtime routines directly during compilation.

### Machine-IR Verification (`--strict-unpriv`) and Fuzzing Gates

Every unprivileged Typed Alien-S systems module is checked mechanically by `build/alien-ir-verify --strict-unpriv` ([`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln), [`tools/ir_verify/xa_irv_mir_policy.aln`](../tools/ir_verify/xa_irv_mir_policy.aln)), which enforces:

- Zero GC safepoints, zero `val`/tagged-heap operations, zero allocation, and zero forbidden
  runtime/FFI/capability calls (external `extern-leaf` calls fail closed unless explicitly authorized via
  `--allow-extern-leaf`, and every allowlisted symbol is part of the TCB).
- Fail-closed rejection of privileged ISA opcodes (`in`/`out`, `rdmsr`/`wrmsr`, `hlt`, AArch64 system instructions) in unprivileged dumps.
- Defined bits of 32-bit C values. A module that uses `i32` or `u32` ends its dump with `(abi-table ("fn" "WORDS" RET) ...)`,
  which marks each such argument word `w`. Nothing may depend on the undefined upper half of a marked argument or of an
  external 32-bit result. No call may pass one, in a register or on the stack, and no FP/SIMD register may load one. On
  x86-64, no condition may read a CPU flag computed from one until an instruction that is known to set that flag does. Every
  `ret` must hold a value extended as `RET` says, or a fully defined one for any other integer result. The table comes from the compiler, so
  the audit checks the code against it but not the table against the source. `--verify-elf-mir` runs the same audit. The
  check is conservative: rare arithmetic whose range only the optimizer can prove is rejected.
- Frame, callee-saved register, and jump-table bounds discipline across both x86-64 and AArch64 (tested against 1,058 x86-64 and 874 AArch64 negative exploit fixtures in `alien-ir-verify --self-test`).
- For freestanding linked KVM/bare-metal images, build drivers additionally audit final linked `.alien.leaves` bytes against expected symbol maps, zero indirect calls, zero constant-pool leaks, and zero unexpected SIMD/FP opcodes.

Verified leaf & fuzz coverage across the repository:

- **Differential fuzzing against independent reference oracles (x86-64 & AArch64):**
  - [`tests/run_alien_s_s1_fuzz.aln`](../tests/run_alien_s_s1_fuzz.aln): differentially fuzzes all arithmetic, bit, slice, struct, trap-boundary, and BCE forms against the pure-Alien hosted reference interpreter [`tests/alien_s/alien_s_s1_fuzz_ref.aln`](../tests/alien_s/alien_s_s1_fuzz_ref.aln).
  - [`tests/alien_s/run_alien_s_s2_p1c_fuzz.aln`](../tests/alien_s/run_alien_s_s2_p1c_fuzz.aln): differentially fuzzes 2,048 generated leaves exercising checked MMIO, fences across `call-leaf` chains, loop versioning/hoisting, read-modify-write, proven-nonzero `tzcnt`, and eager conditions.
  - [`alien_s_v256_simd_test.aln`](../tests/multi_target/freestanding/alien_s_v256_simd_test.aln): checks every `v256` operator and `f16`/`bf16` conversion against pure-Alien scalar models under the callee-saved register guards on both dispatch paths, and the guard, flag-word and `vzeroupper` rules against damaged MIR.
  - [`tests/alien_s/run_alien_s_s2_atomics_test.aln`](../tests/alien_s/run_alien_s_s2_atomics_test.aln) and [`tests/alien_s/run_alien_s_s2_mmio_test.aln`](../tests/alien_s/run_alien_s_s2_mmio_test.aln): verify checked 64-bit atomics, `(attrs isr)` hygiene, MMIO alignment traps, and privileged x86-64/AArch64 ISA intrinsics.
- **Production `--strict-unpriv` bare-metal leaf suites (both x86-64 & AArch64):**
  - Layer-0 OS self-test ([`tests/alien_s/run_alien_s_os_selftest.aln`](../tests/alien_s/run_alien_s_os_selftest.aln)): **31/31** leaves.
  - K1 Ring-0 syscall microkernel ([`bench/alien_os/kvm/README.md`](../bench/alien_os/kvm/README.md)): **28/28** leaves.
  - K4 1,000-domain density KVM ([`bench/alien_os/density/README.md`](../bench/alien_os/density/README.md)): **9/9** leaves, plus the logic of the x86-64 guest (Ring-3 domain code without permissions and a privileged supervisor), which leaves only entry, trap and probe assembly.
  - SMP + VirtIO-Net guest ([`alien-os-smp-net.md`](designs/os/alien-os-smp-net.md)): **45/45** leaves.
  - Boot image & Stage-1 KVM ([`os-boot.md`](os-boot.md), [`stage1_kvm_leaves.aln`](../examples/alien_os/boot_stage1/stage1_kvm_leaves.aln), [`alien-os-boot-pkg-keystore-design.md`](designs/os/alien-os-boot-pkg-keystore-design.md)): **33/33** kernel + **3/3** user leaves, plus **13/13** freestanding Stage-1 TPM 2.0 CRB MMIO leaves (`149,632 B` / `~146 KiB` fixture peak RAM).
  - Hardware Desktop compositor (`examples/alien_os/desktop_hw/desktop_hw_leaves.aln`): **11/11** leaves (`5` decision + `6` compositor/strip) on x86-64 and AArch64.
  - Unified Capstone & AArch64 HAL ([`a64_hal_leaves.aln`](../examples/alien_os/unified_a64/a64_hal_leaves.aln), [`alien-os-hw-hal-design.md`](designs/os/alien-os-hw-hal-design.md)): **60/60** unprivileged + **6/6** privileged x86-64 leaves, **20/20** freestanding `cap_mldsa65_verify` PQ leaves, and **13** AArch64 GICv3/VirtIO-MMIO HAL leaves (`8` `--strict-unpriv` + `5` privileged D4a).

### Freestanding Bare-Metal Targets & Direct Lean 4 Extraction

Both freestanding bare-metal compilation and direct mechanized Lean 4 extraction are built directly into the native toolchain (full architecture and invariants in [`alien-s-freestanding-lean-design.md`](designs/compiler/alien-s-freestanding-lean-design.md)):

- **First-class freestanding & native Typed Alien-S targets (`x86-64-none`, `aarch64-none`, `aarch64-apple-none`, `wasm32-none`, and `--alien-s --target ... --out-obj`):**
  - Compile Typed Alien-S modules directly via `build/alien --target x86-64-none`, `--target aarch64-none`,
    `--target aarch64-apple-none` (ARM64 Mach-O64 `.o`),
    `--alien-s --target wasm32-none [--lib --freestanding] --out-obj <path.o>` (standard LLVM WebAssembly
    relocatable `.o` with `linking` v2 + `reloc.CODE` + per-constant `.rodata.<sym>` segments, linkable
    directly by `wasm-ld --gc-sections` alongside Clang/Rust `.o` files with `0` Wasm imports unless
    `--allow-extern-c` declares `env.<c_sym>` imports, `0` `memory.grow`, `0` GC, and exact Clang Wasm32
    C-ABI parity: pointer/`c-fn` = `i32`, slice = `(i32, i64)`, `i64`/`u64` = `i64`, `env.__stack_pointer`
    imported only when stack allocations are used), or
    `--alien-s --target aarch64-apple-{darwin,ios,ios-sim} --out-obj [--minos ...]` and
    `--alien-s --target aarch64-linux-android --out-obj [--android-api ...]` with zero hosted runtime, zero
    libc, zero TLS (`gs:` / `x28`), zero Apple/Android `x18` (both the compiler and the standalone MIR
    verifier reject `x18` reads and writes), zero external assembler/linker, and zero per-example
    compiler-concatenation glue.
  - On `wasm32-none`, leaf stack-allocating functions (no `call-leaf` or `extern-c` calls) compute their
    local frame directly from `env.__stack_pointer - fsz` without mutating `env.__stack_pointer` (matching
    Clang leaf frames: `0` bytes leaked on caught traps); non-leaf functions commit `env.__stack_pointer`
    across calls and restore it on both normal returns and direct explicit traps. Hosts that catch
    `WebAssembly.RuntimeError` from any callee (even one call level deep) inside a non-leaf stack frame or
    from unrelated Wasm engine memory faults and reuse the instance must follow standard Wasm C ABI
    stack-pointer reset semantics (saving/restoring exported `__stack_pointer` or re-instantiating, matching
    Clang non-leaf frames). All compiler-checked bounds, NULL-ptr, arithmetic, and 32-bit effective-address
    wraparound guards (for both literal and dynamic offsets) dispatch through `--trap-mode`, except that
    under `--trap-mode inline` in frames that do not commit `env.__stack_pointer`, 32-bit effective-address
    wraparound traps may defer to the WebAssembly engine's own bounds check and raise
    `"memory access out of bounds"` directly (with zero partial stores per the WebAssembly specification);
    unrelated engine-level memory faults always trap directly in the Wasm engine. A slice with a valid
    length does not implicitly check its base pointer for NULL, and linear address `0` is mapped in
    WebAssembly so dereferencing a NULL-base slice does not inherently trap; callers requiring NULL
    rejection must check `(slice-null? s)` explicitly (whereas `(ptr T)` performs explicit NULL checks
    routed through `--trap-mode`). Functions exceeding Wasm's 50,000-local engine limit fail closed at
    compile time.
  - Supports both 2-word borrowed slices (`(slice u8)` / `(slice u8 mut)`, with `len` and memory-safe
    `(slice-null? s) -> bool` null-base checks on byte slices, plus opt-in `(slice f32 [mut])` and
    `(slice f64 [mut])` under `--allow-fp-simd` across x86-64, AArch64, and `wasm32-none`; `_len` on
    `(slice f32|f64 [mut])` is an **element count** of `float`/`double` elements, NOT bytes, while
    `(slice u8 [mut])` remains a byte count) and 1-word null-checked raw C pointers
    (`(ptr u8|u16|u32|i32|u64|i64 [mut])`, plus opt-in `(ptr f32 [mut])` and `(ptr f64 [mut])` under
    `--allow-fp-simd` across x86-64, AArch64, and `wasm32-none`, plus `(ptr void|<Struct> [mut])`, `c-ptr`,
    and `(c-fn ...)`, trapping on `NULL` with zero bounds metadata beyond non-null, strictly element/struct
    matched to `ptr-load-*` / `ptr-put-*!` / `load-*` / `put-*!`, element-indexed `p[idx]` at
    `base + idx * sizeof(T)` trapping on negative or overflowing `idx`, plus `ptr-null?`, `ptr-addr`,
    `null-ptr`, `ptr-add`, `ptr-field`, `ptr-cast`, struct-hosted pointer dereferencing, and `call-leaf`
    mut-to-ro narrowing).
  - **Opt-in unboxed FP & portable `v128` SIMD (`--allow-fp-simd`):**
    - Off by default and always rejected in `(attrs isr)` leaves at both compile time and independent
      `alien-ir-verify --strict-unpriv` (even when `--allow-fp-simd` is passed).
    - Enables unboxed `f32`/`f64` scalar parameters, return types (`-> f32`, `-> f64`, up to 8 FP parameters
      (16 positions of any kind on [Windows x64](#windows-x64-objects)) uniformly across SysV AMD64 `XMM0..XMM7`, AAPCS64 `V0..V7`, and `wasm32-none`), `let`/`let*` locals,
      float literals (`0.0`, `1.5`, `-3.25`, `(f32 1.5)`, `(f64 1.5)`), arithmetic/math
      (`f32+`/`-`/`*`/`/`/`-neg`/`-abs`/`-min`/`-max`/`-sqrt` and `f64*`), NaN-safe ordered comparisons
      returning `i64` `0`/`1` (`f32-eq`/`-ne`/`-lt`/`-le`/`-gt`/`-ge` and `f64*`), conversions and bitcasts
      (`f32->f64`, `f64->f32`, `i64->f32`, `f32->i64`, `i64->f64`, `f64->i64`, `f32->bits`, `bits->f32`,
      `f64->bits`, `bits->f64`), checked scalar loads/stores (`load-f32`, `put-f32!`, `load-f64`,
      `put-f64!`, `ptr-load-f32`, `ptr-put-f32!`, `ptr-load-f64`, `ptr-put-f64!`), and C99/C++20
      `--emit-header` `float`/`double` prototypes (noting element-count `_len` for `(slice f32|f64)`).
    - Semantics notes: `f32-min`/`f32-max` and `f64-min`/`f64-max` follow `a < b ? a : b` / `a > b ? a : b`
      (matching baseline SSE2 `minss`/`maxss`/`minsd`/`maxsd` and AArch64 `fcmp+fcsel`; on NaN or
      signed-zero ties the second operand is returned); `v128-f32x4-hsum` accumulates all 4 lanes
      left-to-right in `f64` precision before narrowing to `f32`; `i64->f32` and `f32` float literals round
      through `f64` first (exact for integers `|n| <= 2^53` and binary-exact literals, with double rounding
      possible near `f32` half-ULP midpoints). On `wasm32-none`, sign and payload bits of NaN arithmetic
      results are engine- and host-defined per the WebAssembly specification (so TurboFan NaN bit patterns
      may differ from Liftoff or x86-64, whereas all non-NaN IEEE-754 results, Liftoff on x86-64 hosts,
      conversions, compares, min/max, neg/abs, and loads/stores stay bit-exact).
    - Enables portable 128-bit x86-64 (baseline SSE2 for all ops except `v128-swizzle-u8`, which requires an
      SSSE3 CPU for `pshufb`), ARMv8 NEON (AArch64 ELF64 + Mach-O64), and Wasm32 SIMD128 (`wasm32-none`)
      `v128` SIMD locals and computations (`v128`, `f32x4`, `f64x2`, `u8x16`,
      `i16x8`, `i32x4`, `i64x2`; `v128` is not supported for ABI parameters or returns and crosses C/Wasm
      boundaries via memory) with bounds-checked 16-byte `load-v128`/`put-v128!` (and explicit `-f32`/`-u8`
      variants) on `(slice u8|f32|f64 [mut])` and `(ptr u8|f32|f64 [mut])`, plus cross-target support for:
      - Lane broadcast and lane duplication: `v128-splat-{u8,i16,i32,i64,f32,f64}` and compile-time
        `v128-dup-lane-{f32,i32,i16,u8}` (`0..3`/`0..7`/`0..15`).
      - Elementwise arithmetic and bitwise ops: `v128-f32x4-{add,sub,mul,min,max,extract,hsum}` and
        `v128-u8x16-{add-sat,sub-sat,and,or,xor,min,max}`.
      - Unpack, shuffle, dynamic swizzle, saturating pack, and lane insert/extract:
        `v128-unpacklo-{f32,f64,i32,i16,u8}`, `v128-unpackhi-{f32,f64,i32,i16,u8}` (when both operands of
        `v128-unpack{lo,hi}-f64` are `f32x4`, the result preserves `f32x4` typing to support 4x4 FP32 matrix
        transpose without an extra cast; otherwise it yields `f64x2`),
        `v128-shuffle-f32` (compile-time `imm8` `0..255`), `v128-swizzle-u8` (dynamic byte permute with
        bit-exact `idx >= 16 -> 0` zero-fill across x86-64 `paddusb+pshufb` requiring SSSE3, NEON `tbl`, and
        Wasm32 `i8x16.swizzle`), `v128-pack-i32->i16` (signed saturating), `v128-pack-i16->u8` (signed `i16` to
        unsigned `u8` saturating), and `v128-insert-{f32,i32}` / `v128-extract-{f32,i32}` (`0..3`, with
        `v128-extract-i32` sign-extending to `i64`).
      - Widening multiplies: `v128-mull-{lo,hi}-{i16->i32,u8->u16,i8->i16}`.
      - ML multiply-add: `(v128-fma-f32 acc a b)` and `(v128-fma-f64 acc a b)` compute
        `acc + a * b` per lane. AArch64 `FMLA` rounds once. The x86-64 and Wasm32
        multiply and add round separately.
      - Int8 dot products: `(v128-sdot-i8->i32 acc a b)` and `(v128-udot-u8->i32 acc a b)`
        sum four adjacent signed or unsigned byte products into each `i32x4` accumulator lane,
        modulo 2^32. Portable code and baseline AArch64 require no DotProd extension.
        `--a64-dotprod` enables `SDOT` and `UDOT` in code generation and verification. For
        runtime dispatch, the host can select that object using the Linux `AT_HWCAP`
        `ASIMDDP` bit, or one leaf can use
        [`(cpu-has-a64-dotprod)`](#aarch64-neon-dotprod-and-i8mm-operations). The default `--no-a64-dotprod` keeps
        every unguarded dot product baseline-compatible.
        The compiler rejects combining the two DotProd flags.
      - Pairwise int8 dot products: `(v128-sdot-pairs-i8->i32 acc a b)` and
        `(v128-udot-pairs-u8->i32 acc a b)` add byte products `2k`, `2k+1`, `2k+8` and `2k+9` to lane `k`,
        modulo 2^32. Baseline AArch64 needs four instructions (`SMULL`, `SADALP`, `SMULL2`, `SADALP`) instead of
        the six of `v128-sdot-i8->i32`, whose lanes hold products `4k` to `4k+3`. The sum over all lanes is the
        same as long as no lane overflows, so prefer this form when only `v128-reduce-add-i32` reads the
        accumulator. With `--a64-dotprod`, `v128-sdot-i8->i32` is one instruction and is the better choice.
      - Int8 matrix product: `(v128-smmla-i8->i32 acc a b)` treats `a` and `b` as two rows of eight signed bytes and
        adds the four row dots to `acc` in the order `a0*b0`, `a0*b1`, `a1*b0`, `a1*b1`, modulo 2^32. It works on
        every target. `--a64-i8mm` selects the ARMv8.6-A `SMMLA` instruction, and the host must then check the Linux
        `AT_HWCAP2` `I8MM` bit before calling the object. A leaf with `(attrs i8mm)` does not compile without the flag.
      - Relaxed dot products, on `wasm32-none` with `--wasm-relaxed-simd` only:
        `(v128-relaxed-dot-i8-i7->i16 a b)` and `(v128-relaxed-dot-add-i8-i7->i32 acc a b)`. The result is
        engine-dependent when a byte of `b` has its top bit set. The object records the `relaxed-simd` feature, and a
        leaf with `(attrs wasm-relaxed-simd)` does not compile without the flag.
      - ML-mobile completion ops, on every target: `(v128-i32x4-shuffle a b s0 s1 s2 s3)` and
        `(v128-i64x2-shuffle a b s0 s1)` permute lanes with compile-time selectors: lane `j` of the result is lane
        `sj` of the 8-lane `a`-then-`b` concatenation (`s0`..`s3` each `0..7`; the `i64x2` selectors each `0..3`);
        `(v128-i32x4-make x0 x1 x2 x3)` and `(v128-i64x2-make x0 x1)` build vectors from scalars;
        `(v128-any-true a)` returns one when any lane is non-zero; `(v128-bitselect a b m)` selects *per bit*,
        computing `(a & m) | (b & ~m)`; `(v128-andnot a b)` computes `a & ~b`;
        `(v128-i32x4-dot-i16x8 a b)` dots adjacent *signed* `i16` pairs;
        `(v128-i32x4-extadd-pairwise-i16x8 a)` (signed) and `(v128-i16x8-extadd-pairwise-i8x16 a)` (signed)
        extend and add adjacent pairs; `(v128-pack-i16->i8 a b)` saturating-narrows `i16` to signed `i8`, and
        `(v128-pack-i32->u16 a b)` saturating-narrows `i32` to unsigned `u16`; `v128-widen-{lo,hi}-u16->u32`
        zero-extends halves; `(v128-i32x4-trunc-sat-f32x4 a)` saturating-truncates `f32` toward zero to `i32`
        (NaN to 0, out-of-range to the nearest `i32` extreme). Partial 64-bit memory uses `load-v128-zero-64`
        and `put-v128-store64-lane!`, which accept `(slice u8)`, `(slice f32)`, `(ptr u8)` and `(ptr f32)` buffers
        (the store also requires a mutable buffer, `(slice T mut)` or `(ptr T mut)`), index by element, and check
        the full 8-byte range before any load or store: a null pointer base, a negative element index, or an
        element index above the overflow-safe largest index (`2^60 - 8/size(T)`, so the scaled byte offset plus 8
        stays below `2^60`) traps with no bytes read or written. The element index is checked before it is scaled
        to bytes, so a huge index cannot wrap to a small offset. `load-v128-zero-64` zeroes the upper 64 bits
        (lanes 2..3); `put-v128-store64-lane!` stores only the low 64 bits (lanes 0..1). The relaxed alias
        `(v128-relaxed-dot-i8x16-i7x16-add acc a b)` requires `--wasm-relaxed-simd` on `wasm32-none`.
      - Integer lanes: `v128-<i8x16|i16x8|i32x4>-<add|sub|min|max|eq|gt|lt>`,
        `v128-<i16x8|i32x4>-<mul|shl|ashr|lshr>`, `v128-i32x4-addp`, unsigned `v128-<u8x16|u16x8|u32x4>-<gt|lt>` and
        `v128-<u16x8|u32x4>-<min|max>`. Arithmetic wraps, comparisons give all-ones or all-zeros lanes, and a shift
        count is a literal from 0 to the lane width minus 1.
      - Integer and float lanes: `v128-i32x4->f32x4` rounds to nearest, ties to even. `v128-f32x4->i32x4` rounds the same way,
        saturates out-of-range lanes, and gives 0 for NaN.
      - Reductions: `v128-reduce-add-f32` sums adjacent pairs before adding the two results,
        `v128-reduce-{min,max}-f32` propagate NaN, and `v128-reduce-add-i32` returns
        the exact signed sum as `i64` using AArch64 `SADDLV`. The sign and payload of a
        NaN result from a floating-point reduction or FMA may differ between targets.
      - Widening: `v128-widen-{lo,hi}-{i16->i32,u8->i16,i8->i16}` extend the selected
        half of the input. Only the `u8` operations zero-extend.
      - Packed conversions: `v128-{bf16,f16}x4->f32x4` read the low four 16-bit lanes.
        `v128-f32x4->{bf16,f16}x4` round to nearest, ties to even, and clear the high four
        lanes. BF16 narrowing preserves the NaN sign and available payload bits and sets
        the quiet bit. F16 narrowing produces the canonical quiet NaN `0x7e00`.
      - All lowered with zero `.rodata` constant pools, zero libc math calls, zero `gs:`, and zero
        `x18`/`x28`, and verified by `--verify-ir` across x86-64, AArch64, and `wasm32-none`
        (`--verify-wasm-fs`). On `wasm32-none`, `f64->i64` / `f32->i64` use guarded total truncation
        returning `INT64_MIN` on NaN, infinity, or out-of-range inputs without trapping (matching x86-64
        and AArch64 bit-for-bit).
    - `(prefetch-read buf idx)` hints that element `idx` of a slice or pointer will be read soon. It never traps and is not
      bounds-checked, so `idx` may lie past the end. It is `PRFM PLDL1KEEP` on AArch64, `PREFETCHT0` on x86-64, and nothing on
      `wasm32-none`.
    - At `-O2`, small private `def-` helpers are inlined into their callers in the same module. A helper with vector code may
      have up to 96 instructions before optimization, any other helper up to 24, and a caller without vector code takes only
      vector helpers. Functions that use a `local-buf`, take part in recursion, or have their address taken are left alone.
      On x86-64, so is a caller that would still make a call afterwards, because a call loses every vector register.
      The CPU checks for AVX2 and AVX-512 code run on the module before any helper is inlined.
    - At `-O2` (excluding `-Os`), general-purpose loop check hoisting (LICM) lifts loop-invariant pointer-NULL
      and slice-length guards plus range-proven monotonic affine bounds and index-overflow checks
      (`c0 + k * stride`, including strided `v128` loops) once into a pure, side-effect-free loop preheader
      across x86-64, AArch64, and `wasm32-none`. LICM versions each eligible innermost zero-side-effect loop
      (excluding stores, calls, atomics, volatile loads, syscalls, privileged ops, integer/FP division or
      remainder, and FP square root): when all preheader checks pass, execution enters a cloned fast loop with
      proven guards folded; any failed preheader check enters the original unmodified checked loop from
      iteration `0` with no side effects performed, preserving exact trap ordering, trap payloads, and FP
      status flags or exceptions (as well as `0`-trip safety on NULL pointers or empty slices). Hoisting is
      bounded to at most `64` blocks and `256` instructions per cloned loop, at most `64` hoisted loops per
      function, and at most `1024` cloned instructions per function; loops exceeding these limits or whose
      exit SSA cannot be repaired remain untouched, as do all loops of a function that indexes with a variable a
      `local-buf` of its own or one passed by an internal caller, because `--verify-ir` proves such an access from the
      check next to it. For the same reason a loop over a `static-buf`, a struct array (`field-at`, `field-slice`), or a
      byte slice next to one keeps its checks when its test looks ahead (`(<= (+ i 4) n)`) or its step is above 1.
      Invariant guards that dominate the loop latch and all
      loop exits may be hoisted even when a loop has early `break`/`return` exits, while guards that do not
      dominate the latch and required exits (including conditional accesses) remain in-loop. Loops that
      bounds-check a value that may be a 64-bit memory load, received directly or through an internal call,
      likewise remain in-loop because `--strict-unpriv` needs that check to dominate each access.
  - **x86-64 `v256` SIMD (`--allow-fp-simd`, AVX2 + FMA3 + F16C):**
    - **Targets:** x86-64 ELF (`x86-64-linux`, `x86-64-none`). Other targets, `x86-64-windows` included, reject every
      `v256-*` form at compile time.
    - **Types:** `let`/`let*` locals `f32x8`, `f64x4`, `i32x8`, `i64x4`, `i16x16`, `i8x32` (or `u8x32`), and `v256`, which
      takes the type of its initializer. Integer lane types convert to each other for free where one is expected; between
      `f32x8`, `f64x4` and integers use a `v256-cast-*` form. Like `v128`, they can't be parameters or returns.
    - **CPU check:** every 256-bit operation must run under a taken `(if (cpu-has-avx2-fma) ...)`, or in a leaf marked
      `(attrs avx2-fma)`. The compiler rejects anything else, and a marked leaf may only be called from guarded code or
      from another marked leaf. `(and (cpu-has-avx2-fma) ...)` and an early return on `(not (cpu-has-avx2-fma))` count as
      guards. A marked public leaf is a promise by its C caller that the CPU has AVX2, FMA and F16C.
      - `(cpu-has-avx2-fma)` reads one private word in the object, which starts at 0, so the scalar path runs until startup
        code says otherwise.
      - `(cpu-features-init! off)` sets that word once at startup from CPUID and XGETBV (AVX2, FMA, F16C and enabled YMM
        state). A nonzero `off` leaves it at 0: pass `getenv("ALIEN_NO_AVX2") != NULL` to keep the usual switch. Each object
        that reads the word needs its own init call, and a module that reads it without an init site doesn't compile.
      - `(cpu-probe-avx2-fma)` returns the live probe as `0`/`1` for a C dispatcher that keeps its own flag.
      - The word is writable storage, so such a module needs `--out-obj`. Bounded recursion may sit beside it.
    - **Loads and stores:** `(v256-loadu-{f32,f64,i256} p i)` and `(v256-storeu-{f32,f64,i256} p i v)` check all 32 bytes.
      The `f32`/`f64` forms take a `(slice|ptr f32|f64)` indexed by element, and every form takes `u8` indexed by byte; the
      `i256` forms take any element type.
    - **Constants:** `v256-set1-{f32,f64,i64,i32,i16,i8}`, `v256-setzero-{f32,f64,i256}`. Constant splats move out of loops
      that make no calls.
    - **Float:** `v256-{add,sub,mul,min,max,and,or,xor,andnot}-{f32,f64}`, `v256-fmadd-{f32,f64}` (`a * b + c`, rounded
      once), `v256-movemask-{f32,f64}`. `min` and `max` return the second operand on NaN and on zeros of either sign.
    - **Integer:** `v256-{add,sub}-{i32,i64}`, `v256-mullo-i32`, `v256-{min,max}-{i32,i16}`, `v256-cmpgt-{i64,i32,i16}`,
      `v256-{srli,slli}-{i32,i64}` (literal count), `v256-madd-i16->i32`, `v256-maddubs-u8xi8->i16`,
      `v256-{and,or,xor,andnot}-i256`, `v256-blendv-i8`, `v256-movemask-i8`. Operand order matches the `_mm256_*` intrinsic.
    - **Casts, halves and sums:** `v256-cast-{i256,f32,f64}->{i256,f32,f64}`, `v256-extractf128-{f32,f64}` and
      `v256-extracti128-i256` (literal half `0`/`1`), `v256-hsum-{f32,f64,i32}`. `v256-hsum-f32` adds the two halves, then
      `(0 + 1) + (2 + 3)`; `v256-hsum-f64` adds the halves, then `0 + 1`.
    - **Half precision:** `v256-cvtph-f32` and `v256-cvtps-ph` (F16C), `v256-bf16x8->f32x8` and `v256-f32x8->bf16x8`, each
      between an `f32x8` and a 128-bit vector of 8 half lanes. Narrowing rounds to nearest even.
    - **Boundaries:** the compiler places `vzeroupper` before returns, calls and scalar or 128-bit FP code, never where a
      256-bit value is live, loop-carried ones included. When 256-bit, 128-bit, `f32` and `f64` values together need more than
      the 16 registers, the cheapest move to stack slots of their own size, as do vectors live across a call.
    - **Independent check:** `alien-ir-verify` proves again, on the final instructions, that each AVX instruction and each
      call or jump to a marked leaf is guarded, that only the startup probe writes the flag word and its address never
      leaves the leaf, that no leaf returns, calls or jumps (conditionally or not) to other code with dirty upper halves,
      and that no 256-bit instruction reads an upper half that `vzeroupper` or a call destroyed. A 256-bit store is such a
      read, so a destroyed half never gets into memory.
    - **With `v512`:** a module may hold leaves of both widths, but one leaf can't combine `v256` or `v512` vectors with vectors
      or CPU checks of the other width. Give each width its own leaf, and let a leaf without wide vectors test
      `(cpu-has-avx512)`, then `(cpu-has-avx2-fma)`, and call the match. An AVX-512 check doesn't guard `v256` code.
  - **Scalar `f16` and `bf16` conversions (`--allow-fp-simd`, every Typed Alien-S target):** `(f16-bits->f32 h)`,
    `(f32->f16-bits x)`, `(bf16-bits->f32 h)` and `(f32->bf16-bits x)` convert between an `f32` and the low 16 bits of an
    `i64`. They round to nearest even, keep subnormals and signed zeros, and quiet NaNs with their sign and top payload bits.
    They use integer instructions only and return the same bits as the F16C and `v256` forms.

```lisp
;; Dot product with one AVX2 + FMA path and one scalar path in the same binary.
(def ml_init ((off i64)) -> i64 (cpu-features-init! off) (return 0))

(def- dot_avx2 ((a (ptr f32)) (b (ptr f32)) (n i64)) -> f32 (attrs avx2-fma)
  (let* ((s f32x8 (v256-setzero-f32)) (i i64 0))
    (while (<= i (- n 8))
      (set! s (v256-fmadd-f32 (v256-loadu-f32 a i) (v256-loadu-f32 b i) s))
      (set! i (+ i 8)))
    (let ((r f32 (v256-hsum-f32 s)))
      (while (< i n)
        (set! r (f32+ r (f32* (load-f32 a i) (load-f32 b i))))
        (set! i (+ i 1)))
      (return r))))

(def ml_dot ((a (ptr f32)) (b (ptr f32)) (n i64)) -> f32
  (if (cpu-has-avx2-fma) (return (call-leaf dot_avx2 a b n)))
  (let* ((r f32 0.0) (i i64 0))
    (while (< i n)
      (set! r (f32+ r (f32* (load-f32 a i) (load-f32 b i))))
      (set! i (+ i 1)))
    (return r)))
```

  - **Opt-in zero-GC direct C-ABI imports & callbacks (`--allow-extern-c`, `--out-obj` only):**
    - Strictly fail-closed by default: any top-level
      `(extern-c alias ((p1 ty1) ...) -> ret-ty "c_sym" [:variadic nfixed])` declaration, `(leaf-addr f)`, or
      `(call-fn-ptr ...)` call is rejected unless `--allow-extern-c` is explicitly passed AND the output is
      `--out-obj` (always rejected with `--out-elf`, `--out-bin`, or inside `(attrs isr)` leaves).
    - Emits direct zero-GC C-ABI calls (`call.ext.raw`) with zero safepoints, zero GC rooting, and zero Alien
      runtime symbol linkage (`alien_rt_*` / `rt_*` prefixes are rejected as link names). Supports
      `i32`/`u32`/`i64`/`u64`/`(ptr ...)`/`(c-fn ...)`/`local-buf`/`alloca-fixed`/`slot-addr`/
      `alloca-ptr-table`/`const-bytes` plus opt-in `f32`/`f64` (under `--allow-fp-simd`) and `void` returns,
      exact SysV AMD64 (including `al = nf` for `:variadic`), AAPCS64 (including Apple ARM64 packed/variadic
      stack args), and typed `env.<c_sym>` imports + `__indirect_function_table` `call_indirect` on
      `wasm32-none` (non-variadic), arbitrary valid C link symbols including linker `--wrap` / `__real_*`,
      and proper external relocations (`R_X86_64_PLT32`, `R_AARCH64_CALL26`, Mach-O64 `_`-prefixed
      `ARM64_RELOC_BRANCH26`/`PAGE21`/`PAGEOFF12`, and Wasm32 `IMPORT` + `WASM_SYMBOL_TABLE` + `reloc.CODE`).
    - Independently verified on native targets (`x86-64-none`, `aarch64-none`, `aarch64-apple-none`, and
      hosted native `--alien-s`) by `alien-ir-verify --strict-unpriv --allow-extern-c` (`--verify-ir`), which
      checks the declared `(extern-c ...)` allowlist and `c-fn` callback argument positions (`leaf-addr` entry
      labels permitted only in declared `c-fn` slots; local code labels always rejected), forbids tail-jumps
      and `(attrs isr)` calls to `extern-c` targets, enforces 16-byte stack alignment, prologue-only
      over-aligned realignment padding safety, borrow-table reload taint (preventing stack-pointer laundering
      through own-frame `alloca-ptr-table` reloads), argument pointer provenance (`l.alloca`/`.rodata`
      allowed; raw frame/TC/code-label/dead-arg pointers rejected), and full C-ABI caller-saved register
      clobbers across both GPRs and XMM/NEON (`xmm0..xmm15`, `x0..x18`, `v0..v31` including upper 64 bits of
      `v8..v15`). On `wasm32-none`, `alien-ir-verify --verify-wasm-fs` requires an explicit valued
      `--allow-extern-c <sym:params->results,...>` allowlist when foreign imports or tables are present.
  - Emit relocatable ELF64, Apple ARM64 Mach-O64, or LLVM Wasm32 `.o` objects (`--out-obj`), standalone
    strict-W^X callable ELF64 leaf containers (`--out-elf` with `--base-addr`, `--phys-addr`, `--rodata-addr`,
    `--rodata-phys-addr`, `--entry` on ELF64 `*-none` targets only; stateless images emit a single `RX`
    `PT_LOAD`, while modules with `.rodata` or `--embed-blob` emit page-aligned strict-W^X multi-segment `RX`
    + `R` `PT_LOAD`s with canonical 48-bit VA/PA disjointness and exact per-site PC32/ADRP displacement
    checks, verifiable byte-for-byte via `alien-ir-verify --verify-elf-mir`), position-independent flat
    machine-code binaries (`--out-bin` on native `*-none` targets only), freestanding C99/C11/C++20 headers
    (`--emit-header`, with `const uint8_t *<name>_base, int64_t <name>_len` for `(slice u8)` and
    `uint8_t *<name>_base, int64_t <name>_len` for `(slice u8 mut)`, non-callable
    `extern const uint8_t <sym>[];` declarations for `(attrs hw-isr)`/`(attrs hw-isr-err)` entries, forward
    `struct <Name>;` declarations and C function-pointer prototypes when used, opt-in `--header-size-t` on
    64-bit native targets emitting `size_t <name>_len` with `+0 B` object parity and a C11/C++11+
    `sizeof(size_t) == sizeof(int64_t)` check for `-Wconversion`/`-Wsign-conversion` callers -- callers must
    pass lengths in `0..INT64_MAX`, as values `> INT64_MAX` are reinterpreted as negative `int64_t` where
    checked element/subslice/wipe/crc accesses trap fail-closed with zero OOB reads/writes while `(len s)`
    observes a negative value and `(< i (len s))` loops run 0 times and return normally -- and a built-in
    C99/C11/C23/C++20/GNU denylist rejecting keywords, `std`, `linux`/`unix`, `<stdint.h>`/`<stddef.h>`
    including `unreachable`, standard-library functions including `<math.h>`/`<complex.h>` `f`/`l` variants,
    common standard-header macros/types such as `assert`/`EOF`/`FILE`/`INT_MAX`, and `__`; use `--sym-prefix`
    for portable collision-free exports against platform/third-party headers), deterministic JSON/S-exp
    symbol/relocation/SHA-256 manifests (`--emit-symmap`), and canonical post-RA MIR dumps (`--emit-mir` on
    x86-64/AArch64) in a single invocation. Mach-O targets (`aarch64-apple-none` and hosted
    `--alien-s --target aarch64-apple-{darwin,ios,ios-sim}`) emit Mach-O64 `.o` via `--out-obj`
    (`aarch64-apple-none` also accepts `--out-bin`; `--out-elf` is rejected on all Mach-O targets, and
    hosted `--alien-s` targets reject both `--out-bin` and `--out-elf`). `wasm32-none` emits relocatable
    Wasm32 `.o` via `--out-obj` (accepting `--lib`, `--freestanding`, `--hidden`, `--emit-header`,
    `--emit-symmap`, `--trap-mode`, `--sym-prefix`, `--quoted-def`, `--allow-fp-simd`, `--allow-extern-c`,
    `--verify-ir` (independent `alien-ir-verify --verify-wasm-fs` audit of the staged `.o`), `-O1`/`-O2`/`-Os`,
    and failing closed on `--out-elf`, `--out-bin`, `--section`, `--leaf-align`, `--header-size-t`,
    `--allow-priv-isa`, `--allow-crc32`, `--emit-mir`, MMIO, atomics, hardware I/O fences, `(attrs isr)`,
    and hosted `wasm32`/`wasm32-wasi` targets).
  - Support `--quoted-def <d1,d2,...>`, repeatable `--embed-blob <sym>=<path>` (binding `(extern-blob sym)`
    as a read-only `(slice u8)` with compile-time length, validating non-empty regular files `<= 64 MiB`,
    non-reserved symbols, zero collisions, and path-alias rejection), `--section <name>`, `--sym-prefix <pfx>`,
    `--leaf-align <1|4|16|32|64>`, `--trap-mode <inline|extern|sym:NAME>`, `--hidden` (marks public `def`
    exports `STV_HIDDEN` on ELF64, `N_PEXT` private external on Mach-O64, or `WASM_SYM_VISIBILITY_HIDDEN` on
    `wasm32-none` with `--out-obj`, while `def-` private helpers stay `STB_LOCAL` / non-external `N_SECT` /
    `WASM_SYM_BINDING_LOCAL` and are omitted from `--emit-header`), `--header-size-t` (with `--emit-header`
    on 64-bit native targets), opt-in `--allow-priv-isa`, `--smap`, `--allow-fp-simd`, `--allow-crc32`, and
    `--allow-extern-c`, and full Tier-B verification via `--verify-ir` (invoking
    `build/alien-ir-verify --target <target> --strict-unpriv [--allow-priv-isa] [--smap] [--allow-fp-simd] [--allow-crc32] [--allow-extern-c [--extern-c-scalar <c_sym>]... [--extern-c-fp <sym>]... [--extern-c-fp-args <sym[@k]=mask[:nstack[:nreg]][:n][:v]|@fn=m:r:nstack>]...]`
    on native targets, and the independent Wasm32 object verifier
    `build/alien-ir-verify --target wasm32-none --strict-unpriv --verify-wasm-fs <staged.o>` on
    `wasm32-none`, before atomic publication, supporting full 3-target (`x86-64`, `AArch64`, `Wasm32`)
    independent bounded-recursion and stack-budget certification under `--allow-bounded-recursion` and
    `--max-stack-bytes <B>` and requiring an explicit valued `--allow-extern-c <sym:sig,...>` allowlist
    for external C imports on Wasm32; see [`multi-target.md`](multi-target.md)
    and [Freestanding Wasm32 verification](cli-and-tooling.md#freestanding-wasm32-verification)).
  - **Opt-in `--allow-priv-isa` OS Boot, Hardware ISR, MMU, and FPU/XSAVE Intrinsics:**
    - **x86-64 (`--target x86-64-none --allow-priv-isa`):** `(x64-sti)`, `(x64-cli)`, `(x64-clac)`,
      `(x64-pause)`, `(x64-swapgs)`, `(x64-rdflags)`, `(x64-rdsp)`, `(x64-str)`, `(x64-ltr! sel)`,
      `(x64-lidt! desc10)` / `(x64-lgdt! desc10)` (length `>= 10`), `(x64-rdcr0/2/3/4)`, `(x64-wrcr0/3/4! v)`,
      `(x64-invlpg! va)`, trusted Ring-0->Ring-3 transitions `(x64-iretq-enter! rip cs rflags rsp ss)` and
      `(x64-sysretq-enter! rip rflags rsp)` (verifying canonical low-half `(rip >> 47) == 0` and
      `(rsp >> 47) == 0`, sanitizing `RFLAGS`, and scrubbing unused GPRs including `rbp`), verified
      ordinary-vector `(attrs hw-isr)` / `(attrs hw-isr-err)` stubs (read-only `(frame (ptr u64))` hardware
      `IRETQ` frame with read-only `hw-isr-rip`/`cs`/`rflags`/`rsp`/`ss` getters and bounded
      `hw-isr-set-gpr!` for slots `0..14`, uniform 16-byte stack alignment, 15-GPR push/pop symmetry, `cld` +
      optional `--smap` `clac`, CS.RPL-conditional `swapgs` + post-branch join `lfence` on entry and exit,
      `iretq`, `--trap-mode inline` and banned-op closure enforcement, `(isr-addr sym)`, zero `call-leaf` or
      callable C prototypes), and hardware-authenticated FPU/XSAVE transfers `(x64-fxsave64! buf)` /
      `(x64-fxrstor64! buf)` / `(x64-xsave64! buf mask)` / `(x64-xrstor64! buf mask)` restricted to call-free
      integer-only `(attrs fpu-state-transfer)` leaves with `--trap-mode inline` and transitive
      interprocedural FP/SIMD/MXCSR kill + LICM barriers across wrapper callers. With `--out-obj`, an optional
      `(x64-fpu-probe!)` site caches the enabled mask, save size, and valid MXCSR bits in private zero-initialized
      words. Run the probe after enabling XSAVE and setting XCR0, before any state transfer. Do not change XCR0 or
      share the profile across CPUs with different capabilities. With the probe present, the transfer leaves trap
      until it runs and no longer probe the CPU themselves. Flat outputs keep the original inline checks.
    - **AArch64 FPSIMD (`--allow-priv-isa`):** `(a64-fpsimd-save! buf)` and `(a64-fpsimd-restore! buf)` transfer
      `q0` through `q31`, FPSR at byte 512, and FPCR at byte 520. Use a slice of at least 528 bytes aligned to 16
      bytes, and a call-free `(attrs fpu-state-transfer)` leaf. Enable FP access before calling it. Restore rejects
      reserved FPCR bits and restores all 32 `q0..q31` registers, including `d8` through `d15`, which an ordinary
      caller expects a callee to keep. An ordinary leaf that calls a restoring leaf therefore saves and reloads `d8`
      through `d15` itself and needs `--allow-fp-simd`. A leaf that only saves changes no FP register, so its callers
      need neither. Do not call a transfer leaf from C or from another module on AArch64: call an ordinary wrapper.
      `--emit-header` declares such a leaf as data with a comment, and its `--emit-leaf-sigs` symbol names the transfer
      convention, so importing it as an ordinary `extern-leaf` fails to link.
    - **Save buffers:** every transfer form and both FP-control forms below accept a slice parameter (in registers or on
      the stack), a `static-buf`, a `local-buf`, or a `slice-sub` of one with a constant or computed offset and length.
      `alien-ir-verify` accepts them inside branches and loops, across calls, and behind your own length checks written
      with any comparison. A `local-buf` is only 16-byte aligned, so use a `static-buf` or a parameter for the 64-byte
      alignment that XSAVE needs; a misaligned buffer traps. Restores also accept an `extern-blob`. At `-O2` a leaf that
      computes a control word by adding or subtracting, stores it, and restores it in the same function may fail
      verification with a `missing dominating` guard message; pass the word in or restore it in another leaf.
    - **AArch64 EL1 (`--target aarch64-none --allow-priv-isa` only; rejected on `aarch64-apple-none`):** 12
      EL1 system registers (`SCTLR_EL1`, `TCR_EL1`, `MAIR_EL1`, `TTBR0_EL1`, `TTBR1_EL1`, `ELR_EL1`,
      `SPSR_EL1`, `SP_EL0`, `TPIDR_EL0`, `TPIDR_EL1`, read-only `ESR_EL1`/`FAR_EL1`), local and
      inner-shareable SMP TLB invalidations `(a64-tlbi-vmalle1)`, `(a64-tlbi-vmalle1is)`,
      `(a64-tlbi-vae1! va asid)`, `(a64-tlbi-vae1is! va asid)`, `(a64-daifset! imm4)`, `(a64-daifclr! imm4)`,
      and `(a64-wfe)`.
  - **FP control (`--allow-fp-simd`, hosted and freestanding x86-64 and AArch64):** Use `(fp-env-enter! save)`
    and `(fp-env-leave! save)` with a 24-byte slice aligned to 8 bytes. Enter saves the prior state and sets the
    FP controls for IEEE round-to-nearest. Leave validates and restores the saved controls and status. Keep the
    save slice intact until leave (`alien-ir-verify` may reject a leave whose slice you wrote yourself, with `missing
    dominating validated MXCSR` or `MSR FPCR missing`); use a separate slice per nested scope. The buffer rules above apply. Calls are allowed between enter and leave,
    and the optimizer does not move FP operations across them. These forms do not need `--allow-priv-isa`, do not
    work on Wasm32 or in Windows objects, fail closed under `--ct-check`, and are not modeled by `alien-lean --alien-s`.
- **Related ordinary-Alien freestanding & FFI flags (outside `--alien-s`):**
  - Ordinary Alien `--target wasm32 --lib --wasm-embedded --wasm-reloc` (canonical `wasm32-unknown-unknown`)
    emits a standard LLVM Wasm32 relocatable `.o` (`linking` v2 + `reloc.CODE`) for `wasm-ld` (complementing
    `--alien-s --target wasm32-none --out-obj` for no-GC Typed Alien-S leaves), and
    `(call-c-fn (c-fn <params> -> <ret>) ptr arg ...)` supports dynamic indirect C function-pointer calls in
    ordinary hosted `--out-obj` (`--lib --caps ffi`) modules (see [`multi-target.md`](multi-target.md) and
    [`cli-and-tooling.md`](cli-and-tooling.md)).
- **Direct mechanized Lean 4 extraction (`build/alien --lean --alien-s` and `build/alien-lean --alien-s`):**
  - Translates Typed Alien-S modules and standalone portable runtime leaves directly into Init-only Lean 4 (`AlienSModel.lean`, three-way `SRes` outcomes, `Flow`, unified stepped `IoEnv` device/ISA transaction traces, checked RAM/struct/MMIO/atomic semantics, and `(attrs isr)` discipline) with byte-exact `--check` drift detection and `--verify-lean` elaboration checks.
  - Supports `--file` + `--quoted-def`, multi-source `--source <path[:defs]>`, `--standalone-leaves`, `--roots`, `--slice-roots`, `--emit-prelude` / `--import-prelude` / `--prelude-module`, `--mmio-model <trace|ram>`, `--isa-oracle <x86-64|aarch64>` (auto-forwarded from `--target *-none` on `build/alien --lean --alien-s`), and `--model-unchecked-as-checked`. The default validates every module leaf before `--roots` shaking, so a broken dead leaf still fails; `--slice-roots` (which requires `--roots`) prunes to the roots' `call-leaf` closure and referenced layouts first, because shipped mobile leaves mix extractable planners with raw pointers, constant tables and statics the Lean model has no semantics for. Every declaration still gets checked for shape and names before anything is pruned, including `extern-leaf` link symbols and the Lean names a layout would emit, while bodies outside the closure stay unmodelled: a dropped body must hold at least one statement, each a list that starts with a symbol, and nothing inside it is checked, so it may hold code the compiler refuses, such as an unknown callee or a bad array index (see [`--slice-roots`](cli-and-tooling.md)). One registry holds every declaration name, so it refuses some spellings the native namespaces would separate, such as a layout and a leaf that share a name. Anything the closure reaches still faces the whole analyzer, and the generated header records the sliced provenance. Note: `alien-lean --alien-s` currently fails closed on 32-bit atomics (`atomic-*-u32*`) and `(ptr u32|u64)` atomic forms.
  - Backs the Init-only extracted Lean 4 proof suites under `bench/verify/alien_s/`, extending [`os-formal.md`](os-formal.md) and [`alien-os-formal-extract.md`](designs/os/alien-os-formal-extract.md).

```bash
# Compile AArch64 HAL Typed Alien-S leaves to a relocatable ELF64 object + C header + strict MIR verification
build/alien --target aarch64-none --allow-priv-isa \
  --file examples/alien_os/unified_a64/a64_hal_leaves.aln \
  --quoted-def xa-a64-hal-all-src \
  --out-obj /tmp/a64_hal.o --emit-header /tmp/a64_hal.h \
  --emit-symmap /tmp/a64_hal.json --verify-ir

# Emit the shared Init-only AlienSModel.lean prelude and extract AArch64 HAL leaves to Lean 4
build/alien --lean --alien-s --emit-prelude --out /tmp/AlienSModel.lean
build/alien --lean --alien-s --target aarch64-none \
  --file examples/alien_os/unified_a64/a64_hal_leaves.aln \
  --quoted-def xa-a64-hal-all-src --module ExtractedA64Hal \
  --import-prelude --mmio-model trace --out /tmp/ExtractedA64Hal.lean
# Verify 0-byte extraction drift against the existing file
build/alien --lean --alien-s --target aarch64-none \
  --file examples/alien_os/unified_a64/a64_hal_leaves.aln \
  --quoted-def xa-a64-hal-all-src --module ExtractedA64Hal \
  --import-prelude --mmio-model trace --out /tmp/ExtractedA64Hal.lean --check

# Extract standalone portable runtime leaves into Init-only Lean 4
build/alien --lean --alien-s --standalone-leaves --import-prelude \
  --source src/xa_air_rt_w1_data_hamt_a.aln:xa-air-rt-w1d-cmp-bytes-routine,xa-air-rt-w1d-eq-bytes-raw-portable \
  --source src/xa_air_rt_w1_data_pvec.aln:xa-air-rt-w1d-find-byte-raw-routine \
  --source src/xa_air_rt_w1_num.aln:xa-air-rt-w1n-scan-dec-exp-routine \
  --module ExtractedRuntimeLeaves --out /tmp/ExtractedRuntimeLeaves.lean
```

### Windows x64 Objects

`--alien-s --target x86-64-windows --out-obj leaf.obj` compiles leaves straight to the Microsoft x64 calling convention.
The object needs no runtime and no C compiler, and links with `link.exe` or `lld-link`.

```sh
build/alien --alien-s --target x86-64-windows -O2 --verify-ir --allow-fp-simd \
  --file leaf.als --out-obj leaf.obj --emit-header leaf.h
```

- **Calling convention:** each argument takes one position, in `rcx`, `rdx`, `r8`, `r9` or `xmm0` to `xmm3`, then on the
  stack. A slice takes two positions, and a leaf has at most 16, all of
  which may be `f32` or `f64` (other targets allow 8 of those). `rbx`, `rbp`, `rdi`, `rsi`, `r12` to `r15` and `xmm6` to
  `xmm15` keep their values.
- **Unwinding:** every function that changes the stack has `.pdata` and `.xdata` records, so debuggers and structured
  exception handlers can walk through it from any instruction. Frames of a page or more touch each page in order.
- **Traps:** a failed bounds check runs `ud2` inside its own function. With `--trap-mode extern` or `sym:NAME` it calls
  that symbol first.
- **DLL exports:** `--export-dll encode,table:data` adds linker directives for public leaves and, with `:data`, for exported
  statics. Nothing is exported by default. COFF has no hidden visibility, so `--hidden` is an error, and
  [`(attrs (visibility ...))`](#symbol-visibility-attrs-visibility-default) changes no symbol.
- **Imports:** the linker rejects an `extern-leaf` whose owner has another signature or was built without
  `--emit-leaf-sigs`. Under `--verify-ir`, list each import as `NAME:win64:SLOTS:RET:DIGEST`: one letter per argument
  position (`i` integer or pointer, `s` `f32`, `d` `f64`, or a single `-` for no arguments), one return letter (`i`, `s`,
  `d`, or `v` for `void`), and the 16-digit digest that ends the import's `xa_leafsig_` name.
- **C calls:** `--allow-extern-c` lets a leaf call a C function directly, and `--verify-ir` verifies that call.
  - A declaration has 0 to 16 positional arguments, so home space, stack arguments and alignment match a leaf call.
    Arguments and results use `i64`/`u64`, `i32`/`u32`, `f32`/`f64`, `c-ptr` (the parser's `(ptr void mut)` spelling means the same handle), `(ptr T [mut])` for `T` in
    `u8`/`u16`/`u32`/`u64`/`i32`/`i64`/`f32`/`f64`, or read-only `(ptr void)`. A result may also be `void`, and a
    `local-buf` may travel in any positional slot, including the stack slots 4 to 15.
  - The compiler refuses variadics, slices, callbacks, struct pointers, 8/16-bit integer scalars, pointers to `i8` or
    `i16`, and a pointer result beside an output pointer. Aliases of one C symbol must declare the same signature.
  - Leaf imports and C calls may share a module, and one leaf may call both, including when each needs stack arguments.
    The two keep separate policy: an import takes its digest token and its companion, while a C function takes
    `--extern-c-win64` and no companion. A symbol that's both, or that's also the `--trap-mode` symbol, is refused.
  - An output pointer is a typed `local-buf` or null. Passing on a parameter, a constant, static storage or another
    pointer gets a compiler error, and a `local-buf` can't travel as an opaque `c-ptr`. A read-only buffer or constant
    uses a read-only pointer plus an explicit length when C needs one.
  - Static storage can't sit beside `extern-c`, just as it can't sit beside an import. Split the host bridge from the
    module that owns the statics.
  - A 32-bit result defines only its low half. The compiler extends it before use, and the verifier rejects code that
    reads the rest. After a call, no pass keeps a fact about an object whose address C received, so a value C wrote
    can't still look like the zero that was there before.
  - `build/alien` passes `--extern-c-win64 SYM:SLOTS:RET` from its source snapshot. Slot codes are `i` for
    `i64`/`u64`, `I`/`U` for `i32`/`u32`, `s`/`d` for floating point, `h` for `c-ptr`, `pW` for a read-only pointer
    to `W` bytes, and `mW` for an output. `-` means no arguments, and `v` a `void` result. The dump itself never
    declares a C function. Leaf imports keep their separate digest policy, and a C symbol gets no companion or
    `/INCLUDE` directive.
  - C names use the shared C identifier rule on both sides, so `_aligned_malloc` works. The System V
    `--extern-c-scalar`, `--extern-c-fp` and `--extern-c-fp-args` flags are refused for a Windows target.
- **Verification:** `alien-ir-verify` checks the register, stack, probe and unwind rules on the final instructions. It then
  encodes every instruction again from its own table and requires the object's code to match byte for byte, along with its
  sections, symbols, relocations, sizes, exports and imports. The initial values of tables and static data are not
  compared, because the dump does not list them.
- **Undefined bits:** a register counts as defined only as far as it was written. For example, an `f32` argument defines the
  low 32 bits of its register or stack slot. Copying or spilling 8 bytes of it keeps that much defined, while comparing
  them, returning them as an `i64` or storing them through a pointer is rejected. A branch may only read status flags that
  the last instruction to change them defines.
- **Names:** a leaf or static may not have the name of a section, an import, the trap target or another symbol.
- **Buffers:** the dump lists each `local-buf` as `(offset slot-size declared-size)` in `(objs ...)`. Every access must fit
  the declared size. Only the zeros of its initialization may reach the padding after it.
- **Static addresses:** a public leaf must not return with a static address in any volatile register, including one that a
  callee left alone. Stack budgets count native Windows frames.
- **Not supported yet:**
  - struct pointers in leaf and C signatures, `:borrowed`, `field-at`, `field-at-put!`, `field-slice`, `const-ptr-table`, `extern-object`, `link-addr`,
    `link-range`, and `--emit-struct-defs` with a field `:align`: the compiler rejects each of them, and the verifier rejects a
    dump that carries their metadata. A module with static storage can't have an `extern-leaf` either. Layouts with array fields and `:align` compile, as do `sizeof`, `alignof`, `offsetof`,
    `countof` and `elem-sizeof`, so an element can be read with an ordinary checked load at a computed offset;
  - thread-local statics, `linux-syscall`, `--tsan-atomics`, privileged instructions, `(attrs isr)` leaves, `fp-env-enter!` and
    `fp-env-leave!`, and custom sections;
  - public leaves that return `(values ...)`: write through a pointer parameter instead;
  - under `--verify-ir`, a `local-buf` or read-only table passed as the seventh or a later integer or pointer word (a slice
    is two words), as on Linux. A leaf that runs out of registers and keeps such an address on the stack can also be
    rejected, sometimes where the Linux build of the same leaf is not. So can an empty slice at the very end of a `local-buf`.

The [test suite](../tests/multi_target/freestanding/alien_s_win64_coff_test.aln) builds the audio leaves at every
optimization level and checks that damaged code and objects are rejected. It also runs real traps under Wine when a MinGW
clang is installed. The [design](designs/compiler/alien-s-windows-coff.md) has the full rules and the later phases.

### Current Capabilities and Limits

Typed Alien-S is designed so that host runtime, driver, GPU-plan, and mobile-bridge C/C++ helpers can migrate into pure `.aln`, reserving C strictly for the Stage-0 bootstrapper ([`tools/bootstrap/stage0_vm.c`](../tools/bootstrap/stage0_vm.c)).

- **Module-level state:** `static-buf` / `static-data` / `static-i64` / `static-u32` / `static-u16` / `static-u8` storage with exclusive
  static atomics, Local-Exec `:tls` on hosted ELF64 Linux/Android, Wasm32 `wasm-heap-base` /
  `wasm-memory-size` / opt-in `wasm-memory-grow`, and `alien-ir-verify --strict-unpriv --allow-static-mut --air-file <mir> --obj-file <staged.o>` (see
  [Module-Level Static Storage](#module-level-static-storage-tls-and-wasm32-linear-memory)).
- **Supported in `--alien-s`:** `i64`/`u64`/`i32`/`u32`/`usize`/`isize`/`c-ptr` and `void` leaves,
  7..16 flattened ABI words, checked `(slice u8 [mut])` and `(ptr T [mut])`,
  `(slice-null? s)`, overlap-safe GPR-only byte-slice bulk ops (`slice-memcpy!`, `slice-memmove!`,
  `slice-memset!`, `slice-memcmp`), stack-allocated `local-buf`, `.rodata` constant tables / `const-bytes` /
  NUL-terminated `(const-cstr name "lit")` (ungated pure read-only data up to 65,535 bytes + trailing NUL;
  `(len name)` counts the trailing NUL and embedded NUL bytes are preserved verbatim; supported on every
  compilation target including `--verify-ir` and `wasm32-none`
  ([limits on passing one to C](#opt-in-extern-c-c-helpers-and-function-pointer-callbacks---allow-extern-c)), and accepted as a
  sibling declaration in `alien-lean --alien-s --slice-roots` matching `const-bytes`) / `(bytes ...)` / `--embed-blob` `(extern-blob sym)`,
  `struct-layout` + language-guarded `--emit-struct-defs`, acyclic
  `call-leaf`, `(values T0 T1)` multi-word scalar returns + typed `let-mv`, opt-in
  `--allow-bounded-recursion` + `--max-stack-bytes <B>` with full 3-target (`x86-64`, `AArch64`, `Wasm32`)
  independent bounded-recursion verification (`alien-ir-verify --strict-unpriv` on native targets and
  `--verify-wasm-fs` on `wasm32-none`), `-Os` cost-gated small `def-` inlining + frameless true leaves,
  signed `/` and `mod` + checked `udiv`/`urem`/`sdiv`/`srem`, hardware `crc32c*`, `secure-wipe!`, checked
  MMIO + fences + 32/64-bit atomics + `(attrs isr)`, opt-in `--allow-fp-simd` (`f32`/`f64`/`v128` and scalar `f16`/`bf16` conversions) across
  x86-64/AArch64/`wasm32-none` and `v256` on x86-64 ELF, opt-in `--allow-syscall` (`linux-syscall` on Linux/Android, `a64-svc0` on
  `aarch64-none`, `x64-syscall0` on `x86-64-none`), opt-in `--allow-priv-isa` OS boot / `(attrs hw-isr)` /
  `(attrs hw-isr-err)` + `--smap` / `(attrs fpu-state-transfer)` FXSAVE+XSAVE / AArch64 EL1 + SMP TLBI
  intrinsics, multi-segment strict-W^X `--out-elf` (`--rodata-addr`/`--rodata-phys-addr`) +
  `--verify-elf-mir`, `--emit-header` / `--header-size-t` / `--hidden`, `--verify-ir` (which invokes
  `alien-ir-verify --strict-unpriv` internally on native targets and `--verify-wasm-fs` on `wasm32-none`),
  and direct `alien-lean --alien-s` Lean 4 extraction.
- **Opt-in host C-ABI data imports and exact-case exports (`--allow-extern-c`, Wave S3-1c-pre; `--out-obj` on ELF64 x86-64/AArch64, Mach-O64 AArch64, Win64 COFF, and `wasm32-none` for data imports; off by default). A module that uses either form is rejected with `--verify-ir`, `--out-elf`, `--out-bin`, `(attrs isr)`, and `--lean`, and `link-name` is also rejected on `wasm32-none`. `extern-c` modules have their own rules for the same flag, including the direct Windows calls above, while callbacks still do not work on Windows:**
  - `(extern-data local-name ["link_sym"] [:weak])` + `(extern-addr local-name) -> i64`: PIC external data symbol address loads (`R_X86_64_GOTPCREL` on ELF64 x86-64, `R_AARCH64_ADR_GOT_PAGE` + `R_AARCH64_LD64_GOT_LO12_NC` on ELF64 AArch64, `ARM64_RELOC_GOT_LOAD_PAGE21` + `ARM64_RELOC_GOT_LOAD_PAGEOFF12` on Mach-O64 arm64, and RIP-relative `IMAGE_REL_AMD64_REL32` on Win64 COFF; on Win64 COFF, `"__imp_sym"` yields the address of the IAT import slot, requiring one extra load to dereference the imported symbol address). Wasm32 emits the address itself as an `i32.const` with `R_WASM_MEMORY_ADDR_SLEB` against an undefined data symbol, so it needs no GOT load; exactly the 25 linker-owned names in `xa-fs-linker-syms` are refused for every declaration, whether or not this module's link needs each one: the four imports the writer emits (`__linear_memory`, `__heap_base`, `__stack_pointer`, `__indirect_function_table`) plus `__data_end`, `__dso_handle`, `__global_base`, `__heap_end`, `__memory_base`, `__stack_high`, `__stack_low`, `__table_base`, `__tls_align`, `__tls_base`, `__tls_size`, `__wasm_apply_data_relocs`, `__wasm_apply_global_relocs`, `__wasm_apply_global_tls_relocs`, `__wasm_apply_tls_relocs`, `__wasm_call_ctors`, `__wasm_call_dtors`, `__wasm_first_page_end`, `__wasm_init_memory`, `__wasm_init_memory_flag`, and `__wasm_init_tls`. That list is the whole reserved set, and no other linker-flavored name is refused by it; the ELF, Mach-O and COFF writers emit no linker-owned symbol of their own and reserve none, since an authorized `:linker` external object is the form meant to name an ELF boundary. A declaration that nothing addresses emits no symbol, though it still counts as using the form, so `--verify-ir` refuses it on every target. One final name belongs to one symbol: the compiler checks the names each writer really emits in a single walk before any backend runs, so a Wasm32 host import owns only its `module.field` symbol and two modules may export one field with one signature, an exported Wasm32 table's `xpt_NAME` label reserves no symbol, and Wasm imports are checked again by `(module, field)`. The internal Wasm32 addresses get their own walk, where a raw leaf or host-import name may not equal a constant, static, table, heap-base or data-import label; exporting a table or prefixing a leaf renames only the public symbol, so neither can make a function address resolve to data, and the backend refuses any overlap between the function and data maps it built. Native labels stay in the symbol map, because a native code relocation carries one flat name for a label or an undefined symbol. Only several `extern-c` bindings over one C function may repeat a name. `:weak` is Wasm32 only: it adds `WASM_SYM_BINDING_WEAK`, and the address reads as 0 when no linked object defines the symbol, which lets one object dispatch over whichever optional tables its link selected. Link symbols match the assembler rule `[A-Za-z_.$][A-Za-z0-9_.$]*`, so `$` and `.` are allowed for Objective-C names such as `OBJC_CLASS_$_NSObject`, `OBJC_METACLASS_$_NSView`, and `_OBJC_CLASS_$_...`; empty names, whitespace, control characters, and leading digits are rejected. Leading `.` (`.text`, `.rdata`, `.Lfoo`, `.`) and leading `$` (`$`, `$x`, `$d`, `$foo`; `$` is only allowed mid-symbol) are refused, while every valid C identifier beginning with capital `L` (`LINUX_VERSION`, `Lock`, `LibraryGlobal`) is accepted. Works in both stateless (including zero-`.rodata` modules) and `--allow-static-mut` modules and fails closed on symbol collisions with raw/emitted leaves, statics, pointer tables, extern objects, and the signature and data companions a native writer emits.
  - `(attrs (link-name "ExactCaseSym"))` on exported non-ISR `def` leaves: overrides the emitted C/linker symbol name (validating `[A-Za-z][A-Za-z0-9_]*`, rejecting `main` and the reserved runtime/internal prefixes other than `alien_ml_NAME` and `rt_dw_NAME`, the public names of the ML and data warehouse libraries, `def-`, `(attrs isr)`, and raw/emitted symbol collisions; works with `--export-dll`, and with `--emit-header` when the chosen name also satisfies `--emit-header`'s non-reserved C/C++ identifier rules; a leading underscore is reserved).
  - Verified across ELF64 (live x86-64 `dlopen(RTLD_NOW)` + AArch64), Mach-O64 (`darwin`/`ios`/`none`), Win64 COFF, and Wasm32 strong, weak-present and weak-absent links in [`tests/multi_target/freestanding/alien_s_extern_data_test.aln`](../tests/multi_target/freestanding/alien_s_extern_data_test.aln).
  - Objective-C `$` symbols and hosted multi-signature `extern-c` aliases over one C symbol (for example three `objc_msgSend` bindings sharing one `UND` symbol) are covered at `-O1`, `-O2`, and `-Os` on x86-64-linux, aarch64-linux, and aarch64-apple-darwin in [`tests/multi_target/alien_s/als_osx_extern_test.aln`](../tests/multi_target/alien_s/als_osx_extern_test.aln). Duplicate `extern-c` C symbols now require only distinct Alien binding names; a second binding with the same Alien name is allowed only when the C symbol and the signature are identical, and is rejected as `duplicate extern-c binding` when the symbol or the signature differs. `extern-c`/`export-c` collisions still fail. Wasm32 requires equal signatures for duplicate `extern-c` C symbols (conflicting signatures are refused), and object/selector handles are `c-ptr`. See the hosted FFI surface in [`language-guide.md`](language-guide.md).
- **Struct array fields, `:align`, relocated pointer tables, and external objects (Wave S3-8a):**
  - `struct-layout` supports fixed-size array fields `(field (array T N))` (`1 <= N <= 16777216`, rejecting
    arrays of arrays) over scalars, `c-ptr`, `(ptr S [mut])`, `c-fn` / `(c-fn ...)`, and earlier structs,
    per-field `:align A` (power-of-two `1..4096`, raise-only, rejected in `:packed`), up to 16 MiB total
    struct size (keeping the 65,536 B per-leaf stack limit), and compile-time queries `(alignof S)`,
    `(countof S f)`, and `(elem-sizeof S f)` alongside `sizeof` and `offsetof`.
  - `--emit-struct-defs` emits language-guarded C99/C11/C++20 alignment macros (`ALIEN_S_ALIGNAS`,
    `ALIEN_S_ALIGNOF`), array declarations `T name[N];`, and `sizeof`/`alignof`/`offsetof` static assertions.
    Without `--emit-struct-defs`, `--emit-header` emits forward `struct S;` declarations for `(ptr S [mut])`
    parameters.
  - Bounds-checked array accessors `(field-at S f src off idx)`, `(field-at-put! S f dst off idx val)`, and
    `(field-slice name S f src off)` (for `u8`, and `f32`/`f64` with `--allow-fp-simd`) work on both byte
    slices and non-null `(ptr S [mut])` parameters, enforcing independent index (`0 <= idx < N`) and
    whole-array extent (`0 <= off <= len - (offsetof(S, f) + N * stride)`) checks, compile-time constant OOB
    rejection, and whole-struct element rejection. `--verify-ir` accepts `v128`, `v256` and `v512` accesses of a
    `field-slice` whose bytes all lie in the field.
  - Typed pointer and callback array elements (`(array (ptr T [mut]) N)`, `(array (c-fn ...) N)`): an element
    reads back as its own typed value through a `(ptr S [mut])` (dereference or call with no `i64` cast;
    `(call-fn-ptr (field-at S f p i) ...)` infers its callback signature like a plain `c-fn` `field-get`) and
    stores a value of that type (the constant `0` stores null; a `(ptr void mut)` element also takes any `i64`
    address word, like a single `(ptr void mut)` field; a `c-ptr` element through a struct pointer takes an
    `i64` word or a `c-ptr` / `(ptr void mut)` value and refuses a typed pointer such as `(ptr u8 mut)`, just
    like a single `c-ptr` field -- only raw bytes take any pointer value, by its address word). Bare
    `(array c-fn N)` is intentionally stricter than a single bare `c-fn` field: every accessor refuses a bare
    array element (`field-at` and `field-at-put!`, in both struct-pointer and raw-bytes forms, with the
    opaque-address diagnostic), whereas a single bare `c-fn` field reads as a number where an `i64` is
    expected and takes an `i64` through raw bytes (declare the signature to use a callback array). Through
    raw bytes an `i64` address word stores into any signature-bearing or typed element, exactly like single-field
    `field-put!`, and a typed non-void or callback value through raw bytes is rejected (a `(ptr void mut)` or `c-ptr` element takes pointer values by address word there, exactly like single-field `field-put!`). Slice reads of signature-bearing
    `c-fn`, non-void pointer, and read-only `(ptr void)` elements stay rejected (raw bytes cannot forge them).
    `(field-at ...)` does yield an `i64` number for `(ptr void mut)` and `c-ptr` elements; a typed non-void
    pointer never yields a number directly, so take `ptr-addr` explicitly for an address word (or test for null with `ptr-null?`, which yields `bool`, not a number).
    Live-covered in [`alien_s_ptr_struct_field_test.aln`](../tests/multi_target/alien_s_ptr_struct_field_test.aln)
    with a Pure Alien driver (no C source).
  - Cross-module ABI companions `xa_leafsig_<sym>_<h16>` include length-prefixed linear SHA-256 structural
    layout digests for `(ptr S [mut])` parameters while leaving non-struct signatures byte-identical.
  - `(const-ptr-table Name (ref ...) [:u32] [:export])` builds read-only relocated pointer tables on x86-64 and
    AArch64 ELF targets (`.rodata.ptrs` freestanding, `.data.rel.ro` hosted PIE with zero `TEXTREL`,
    `R_X86_64_64` / `R_AARCH64_ABS64` relocations, and zero-relocation resolved VAs in standalone `--out-elf`),
    supporting `null`/integers, `(isr-addr f)`, `(leaf-addr f)`, `(static-addr s [off])`, `(const-addr t)`,
    `(blob-addr b)`, `(blob-end b)`, `(link-addr s [off])`, and `(leaf-offset f g [addend])`. On `wasm32-none`,
    the supported entry kinds are `null`/integers, `(leaf-addr f)`, `(static-addr s [off])`, and `(const-addr t)`;
    entries lower to 8-byte `.rodata.ptrs.*` slots, or to 4-byte `.rodata.ptrs4.*` slots under `:u32`, which is
    the C pointer layout a Wasm32 caller reads and the only width `table-ref` then loads. `:u32` is refused on
    native targets, and an integer entry must fit its 4-byte slot exactly. An `:export` table carries its declared name, with `--sym-prefix` applied, while a local Wasm32 table carries the compiler-generated `xpt_NAME`. The symbol a table carries may not belong to any other symbol; an exported table's `xpt_NAME` is only a label inside the module, so it reserves no symbol, though no raw leaf name may equal it. Mach-O and Windows have no `const-ptr-table` form at all, which is why mobile code that needs a table there writes a read-only static with the same slots. Either width holds
    `R_WASM_TABLE_INDEX_I32` (`leaf-addr`) or
    `R_WASM_MEMORY_ADDR_I32` (`static-addr`/`const-addr`) `reloc.DATA` relocations, and the indirect-table
    entries are declared in a single active Elem segment at offset 1 over the imported
    `env.__indirect_function_table` (slot 0 stays null; the table minimum is at least 1 plus the total
    item count, `ref.null` included). After `wasm-ld`, C or Alien callers load a function pointer from the
    table and dispatch through `call_indirect`. A table call through the entry wrapper costs about 7.4 ns
    versus about 4.2 ns for an unwrapped direct table entry; without `--allow-bounded-recursion` a caught
    trap through a table slot restores `__stack_pointer` only through the linked module's own handlers,
    so a raw unwrapped frame can leave the stack pointer moved. Under `--allow-bounded-recursion`, a private `def-` leaf
    with a `local-buf` that a table addresses gets the same `sp-unwind` entry wrapper as an exported leaf,
    with the wrapper's function index in the Elem and `reloc.DATA`.
  - `(extern-object name ["sym"] T [:count N] [:align A] [mut] [:linker])`, `(link-addr name)`, and
    `(link-range name lo hi [mut])` (trapping if `hi < lo` unsigned) import externally defined objects and
    linker-script spans on x86-64 and AArch64 ELF `--out-obj` builds. Every symbol must be explicitly
    authorized on the CLI with `--allow-extern-object <sym:size:align[:mut][:linker],...>`; non-`:linker`
    objects emit hidden `xa_dsig_<sym>_<h16>` link-agreement companions anchored by one unreachable
    branch each (`R_X86_64_PLT32`/`R_AARCH64_JUMP26`), which every linker must resolve. The hash covers size, alignment,
    type, count, and access: a `mut` importer needs a `static-buf` or `static-data` exported with `:mut`, while a
    read-only importer links with either. Exported scalar statics always allow both, except `:tls` and `:atomic` ones, which
    an `extern-object` can't describe: they get no companion, so no importer links with them.
  - `:borrowed` slice and pointer parameters allow passing static-rooted or `:borrowed` slices across
    `extern-leaf` calls (validated via `--allow-extern-leaf <sym:ngpr:ret:nfp:bM>` and enforced transitively
    across the module call DAG). A bare `--allow-extern-leaf sym` grants no `:borrowed` argument: pass the mask, for
    example `sym:b1`, because the source's own declaration is never treated as permission.
  - `alien-ir-verify --strict-unpriv` enforces fail-closed MIR and staged-object rules A1-A5 (`(ptr S)`
    provenance from a MIR header that must agree with the metadata, call summaries that track pointers through
    arguments, returns, and clobbers, dominating index and slice-extent bounds, full memory-op dispatch,
    read-only pointer-table payload/relocation binding, and CLI `--allow-extern-object` / `xa_dsig_*`
    corroboration). A MIR dump alone cannot authenticate its own header: a leaf stripped of its header, metadata, and
    guards looks like an ordinary integer leaf. `xa_leafsig_*` and `xa_dsig_*` symbols bind signatures at link time.
    See [`alien-s-phase3-s3-8-os-unlockers.md`](designs/compiler/alien-s-phase3-s3-8-os-unlockers.md)
    and [`alien_s_s3_struct_array_test.aln`](../tests/multi_target/freestanding/alien_s_s3_struct_array_test.aln).
- **Stack and FFI extensions:** scoped `alloca-fixed` (`:align 1..64`), `slot-addr`, `:borrowed`, `alloca-ptr-table`/`ptr-table-set!`, `ptr-addr<`/`ptr-addr<=`/`ptr-addr-diff`/`ptr-diff`, `(leaf-addr f)`, unified FP `(call-fn-ptr ...)`, and 4-byte `wasm32-none` FFI.
- **Not yet supported in `--alien-s`:**
  - A slice from an integer address (`mmap` result, `argv` string), and the integer address of a slice or, on native targets, of a `static-buf` as a system-call argument. A C caller must supply both.
  - An exported `main`, and CPUID on hosted targets (`x64-cpuid` needs `--allow-priv-isa`, which only `x86-64-none` accepts).
  - A bare loader or EL0 entry point. The compiler rejects `(def _start ...)` as a reserved leaf name, rejects
    `--sym-prefix _`, and has no relocatable `_start` entry form, no symbol-alias, stackless, or interior-label
    form, and no no-return leaf attribute or call. The forms that look close do other jobs, since `--entry <leaf>`
    only names `e_entry` for a standalone `--out-elf` image and `x64-iretq-enter!` and `x64-sysretq-enter!` transfer
    from a running Ring-0 leaf. Neither gives a relocatable object the bare symbol a loader or an EL0 linker looks
    for. This is the measured floor for [`start_x64.S`](../examples/alien_os/embedded/freestanding/start_x64.S),
    [`start_a64.S`](../examples/alien_os/embedded/freestanding/start_a64.S), and
    [`user_a64_start.S`](../examples/alien_os/unified_a64/user_a64_start.S), so those files stay assembly until the
    compiler gains such a form.
    - Freestanding footprint fixture: the audit pins exact entry bytes, a sized `FUNC` `_start`, `afs_complete` at the
      last instruction inside `_start`, 6 baseline or 7 probe globals, and probe text of 27 B on x86-64 or 32 B on
      AArch64. A GNU linker alias for a compiler leaf gives a zero-size `_start` plus the leaf's own global, and the
      audit rejects it with `wrong symbol range for _start`.
    - Merging the probe, `afs_result`, and startup into one module would lose the separate probe byte provenance the
      fixture exists to check. It also misses the footprint anyway. At `-Os --section .text.start --verify-ir`, with
      `alien-ir-verify --strict-unpriv` passing, startup in one measured example takes 32 B instead of 22 B on
      x86-64 and uses 16 B of stack instead of the audited 8 B, because an ordinary leaf assumes call alignment
      rather than the loader's 16-byte aligned stack. A merged probe variant emits 29 B with a 16 B stack frame, so
      the exact bytes move with the merged shape while both shapes still miss the audit. On AArch64 it takes 44 B
      instead of 24 B and uses 32 B of stack instead of 0 B. Neither version can
      export `afs_complete` at its final spin instruction.
    - EL0 services: the current 8 B stub zeroes `x3` and tail-branches to `main` with no frame. `extern-leaf` rejects
      `main` as reserved, and renaming the service loop still leaves the link-time signature companion undefined,
      because that loop comes from the AArch64 object emitter rather than a leaf compiled with `--emit-leaf-sigs`. The
      closest leaf, which does preserve `x0` to `x2` and pass `0` in `x3`, is 32 B, or 4x the stub. Only 24 B of that
      runs, which is the call and the return, and the other 8 B is the mandatory unreachable `brk #0` and
      `R_AARCH64_JUMP26` signature stub that every AArch64 leaf calling an `extern-leaf` carries. The leaf saves
      `x29` and `x30`, uses 16 B of stack, and returns from a `bl` instead of branching, and the EL0 linker then
      rejects the image for the missing `_start`. Forging the signature companion and teaching the linker to alias
      the entry would hide the missing compiler form behind two unchecked claims, so the build does not do either.
  - Starting a thread with a raw `clone` system call, because `linux-syscall` may not return on another stack.
  - `v256` and `v512` outside x86-64 ELF, or as parameters and returns. `v256` has no gathers, masked loads or lane permutes yet, and
    `v512` no compares, permutes, gathers, shifts or other lane-width conversions (see [`v512`](#x86-64-v512-simd-avx-512-vnni-and-bf16)).
  - `v128` lane division, lane compares and selects, integer lane adds and shifts, and a free cast between lane types.
  - `const-ptr-table` (other than the `wasm32-none` subset above) and `extern-object` on Mach-O (`aarch64-apple-*`),
    Windows, and `wasm32-none` extern-object targets (rejected fail-closed).
    [Windows](#windows-x64-objects) also rejects struct pointers, `:borrowed`, and checked array access.
