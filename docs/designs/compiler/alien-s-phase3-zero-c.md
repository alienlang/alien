# Typed Alien-S Phase 3: Closing Remaining Compiler, ABI, SIMD, Static-Data, and OS-Kernel Gaps

Status: approved.

## 1. Motivation and Scope

Typed Alien-S (`--alien-s`, documented in [`docs/alien-s.md`](../../alien-s.md)) compiles zero-GC,
bounds-checked, constant-time-capable `.aln` leaves into freestanding x86-64, AArch64 (ELF64 and Apple
Mach-O64), and Wasm32 object files (`.o`), raw flat binaries (`--out-bin`), and static ELF64 kernel
images (`--out-elf`). Across the repository, non-`.aln` code outside
[`tools/bootstrap/stage0_vm.c`](../../../tools/bootstrap/stage0_vm.c), external benchmark baselines
(`bench/`), and narrow OS/UI/SDK boundary shims stays in C or assembly primarily because of six concrete
compiler and verifier gaps in Typed Alien-S.

This specification defines six general-purpose Typed Alien-S waves (`S3-1` through `S3-6`) that close
those gaps across x86-64, AArch64, and Wasm32 while preserving Typed Alien-S's fail-closed default
`--strict-unpriv` trust model and compiler and user binary budgets.

### 1.1 Pinned Repository Non-`.aln` Inventory (`origin/main` `7b1d51df60`)

Reproducible counting command (tracked files excluding `bench/` and `docs/rendered/`):

```sh
git ls-files | grep -vE '^(bench|docs/rendered)/' | grep -iE '\.(c|h|s|m|mm|cu|cuh)$' | xargs wc -l
```

At `origin/main` (`7b1d51df60`), tracked C, headers, assembly, Objective-C, and CUDA files
(`.c/.h/.S/.s/.m/.mm/.cu/.cuh`) outside `bench/` and `docs/rendered/` total **516 files / 260,071
physical lines** (adding `.cc/.cpp/.hpp` gives **523 files / 261,239 lines**;
`tools/bootstrap/stage0_vm.c` is 1 file / 13,556 lines). Directory breakdown (C/H/S/ObjC/CUDA):

- `ext/ml/`: 198 files / 174,098 lines (plus 1 `.cpp` file, 143 lines)
- `ext/touch/`: 44 files / 20,034 lines (includes iOS/Android/Web host shell shims and C layout/glyph leaves)
- `tests/`: 103 files / 16,138 lines (plus 5 `.cpp`/`.hpp` files, 840 lines; includes exempt C-ABI interop callers)
- `tools/bootstrap/`: 1 file / 13,556 lines (`stage0_vm.c`, permanent bootstrap VM)
- `ext/ml_mobile/`: 49 files / 9,106 lines
- `ext/db_mobile/`: 10 files / 8,678 lines
- `examples/alien_os/`: 59 files / 7,986 lines (43 `.c`/`.h` files = 5,412 lines including 5 KVM VMM `.c` harnesses = 804 lines; 16 `.S`/`.s` files = 2,574 lines)
- `ext/audio_rt/`: 36 files / 7,107 lines (plus 1 `.hpp` file, 185 lines)
- Other (`ext/media_mobile/` 4/1,085, `examples/ml_mobile/` 2/658, `ext/game/` 4/504, `lib/` 1/457, `ext/touch_kit/` 1/376, `examples/alien_browser/` 2/224, `examples/alienpic/` 2/64): 16 files / 3,368 lines

Exempt boundary code stays outside Typed Alien-S conversion scope: `tools/bootstrap/stage0_vm.c`, minimal
C-ABI `--lib` interop caller fixtures under `tests/`, and platform-mandated host glue (ObjC/ObjC++ UIKit
and Metal shims, Android JNI/Oboe wrappers, browser DOM/Canvas glue, `<1,500`-line `libcuda.so`/HIP
driver FFI glue, mixed-mode 32-bit x86 multiboot/real-mode stubs, first-stack/stack-pivot boot veneers in
[`examples/alien_os/boot_stage1/stage1_kvm_entry.S`](../../../examples/alien_os/boot_stage1/stage1_kvm_entry.S),
paranoid IST NMI/`#MC`/`#DB` stubs, context-switch/rewritten-frame exception veneers, and LSTAR
`syscall_entry` trampolines).

Illustrative domain blockers addressed by each wave (many multi-concern files, such as
[`ext/db_mobile/core/adm_store_posix_s.als`](../../../ext/db_mobile/core/adm_store_posix_s.als), depend on
multiple waves; exact per-file conversion ledgers live in each domain's burn-down wave):

- `S3-1`: `alloca-fixed`, `slot-addr`, bounded opaque borrow tables, FP `call-fn-ptr`, `leaf-addr`, Wasm32 `call_indirect` and `commit-sp`, over-aligned frames, and pointer ordering/difference (`ext/ml/`, `ext/audio_rt/`).
- `S3-2`: mutable `.bss`/`.data` static storage, alignment, Seq-cst atomics, Local-Exec TLS, Wasm32 linear-memory intrinsics, and the shared freestanding Wasm32 verifier foundation (`ext/touch/`, `ext/ml_mobile/`, `ext/audio_rt/`).
- `S3-3`: wide/ML SIMD (`v256`/`v512`/`f16`/`bf16`/exact dot-products), cached `isa-dispatch`, and ordered `with-fp-ctrl` (`ext/ml_mobile/`, `ext/audio_rt/`).
- `S3-4`: `--allow-syscall` Linux raw syscalls plus bare-metal `a64-svc0` and `x64-syscall0` (`ext/db_mobile/`, `examples/alien_os/`).
- `S3-5`: `-Os` cost-gated inlining, frameless true leaves, multi-word returns, bounded recursion, overlap-safe byte-slice bulk ops, and C99/C11/C++20 struct headers (`ext/touch/`, C-header-coupled kernels).
- `S3-6`: `--allow-priv-isa` 64-bit ISR/MMU/FPU/sysreg intrinsics, Lean-proven unsigned-VA/PA kernel ELF validation, multi-segment W^X `--out-elf`, and `--embed-blob` (64-bit kernel/ISR/MMU paths in `examples/alien_os/`).

### 1.2 Prerequisite Branches and Reconciled Landing Plan

Six Typed Alien-S prerequisites sit at the Phase 2 to Phase 3 boundary (`P1` and `P2` have landed on
`origin/main` at `7b1d51df60`; `P3` through `P6` remain unmerged topic branches on `origin`). Each wave
re-verifies its prerequisite contracts once those branches land on `main`:

- `P1` `4f99f0fa1d` (landed on `origin/main`): freestanding `-Os` code density on `wasm32-none` and `aarch64-none`.
- `P2` `9bc9eb7b99` (landed on `origin/main`): native scalar `f32` codegen across x86-64 and AArch64 plus Wasm32 `f32x4`/`f64x2` SIMD (advancing x86-64 opcode ceiling to `418`).
- `P3` `origin/comp/p1-alien-s-xmod-call-leaf-2db0613c` (`fdabfefae6`, unmerged): cross-module `(extern-leaf ...)` with typed verifier allowlist `--allow-extern-leaf <sym[:ngpr[:gpr|fp[:nfp]]],...>` and `--emit-leaf-sigs`.
- `P4` `origin/comp/p2-a64-flat-el1-2db0613c` (`c8cf596be1`, unmerged): AArch64 `CurrentEL`/`CPACR_EL1`/`VBAR_EL1`, `def-reset-entry`, and `def-el1-vectors`.
- `P5` `origin/comp/p1-alien-s-extern-c-obj-2db0613c` (`f423b4400e`, unmerged): zero-GC `(extern-c alias ((p ty) ...) -> ret "csym" [:variadic nfixed])` with direct alias calls `(alias a0 ...)` across ELF64, Mach-O64, and Wasm32 (includes `f32`/`f64`, variadic `al = nf`, Apple 8-byte stack variadics, rejection of unpromoted variadic `f32`, and non-variadic Wasm32 `env.<sym>` imports).
- `P6` `origin/comp/p2-alien-s-struct-ptr-extcall-2db0613c` (`cd89a288dd`, unmerged): struct-hosted pointers (`ptr-field`) and `(call-fn-ptr ...)`.

**P5/P6 declaration and invocation reconciliation:** `P5` and `P6` are sibling branches with conflicting
`extern-c` declaration and call forms. `P5` lands first and fixes both the canonical declaration grammar
`(extern-c alias ((p ty) ...) -> ret "csym" [:variadic nfixed])` and the canonical direct invocation
form `(alias a0 a1 ...)`. `P6` rebases onto `P5` adopting both forms and retiring its duplicate
symbol-first declaration and `(call-extern ...)` call syntax. Wave `S3-1` builds strictly on the
reconciled `P5` + `P6` baseline.

**Per-wave landing order on `main`** (off-`main` throwaway spikes may run in parallel during review, but
no Phase 3 code merges to `main` until this design doc is approved and merged and its listed
prerequisites are on `main`; Wave `S3-2` delivers the shared Wasm32 verifier foundation
`tools/ir_verify/xa_irv_wasm_fs.aln` (proposed), unlocking `--verify-ir` on freestanding Wasm32, and
every wave adding Wasm32 capabilities extends `xa_irv_wasm_fs.aln` before enabling them):

- `S3-4` (`--allow-syscall`): depends on `main` only (no Wasm32 capability).
- `S3-2` (static `.bss`/`.data`, Seq-cst atomics, Local-Exec TLS, Wasm32 memory, and shared `tools/ir_verify/xa_irv_wasm_fs.aln` foundation): depends on `main` only.
- `S3-6` (`--allow-priv-isa`, `hw-isr`, multi-seg W^X `--out-elf`, `--embed-blob`): depends on `P4` (`c8cf596be1`) and `S3-2` (for optional 3rd `RW` `.data`/`.bss` segment on `--out-elf` and static section plumbing).
- `S3-3` (wide/ML SIMD, cached `isa-dispatch`, `with-fp-ctrl`): depends on `P2` (landed) and `S3-2` (for `xa_irv_wasm_fs.aln` Wasm32 relaxed-SIMD/v256/v512 auditing and static section plumbing).
- `S3-1` (`alloca-fixed`, `slot-addr`, borrow tables, FP `call-fn-ptr`, `leaf-addr`, Wasm32 `call_indirect`, over-aligned frames): depends on `P2` (landed), `P5` (`f423b4400e`), reconciled `P6` (`cd89a288dd`), and `S3-2` (for `xa_irv_wasm_fs.aln` Wasm32 import/table auditing).
- `S3-5` (`-Os` inlining, frameless true leaves, multi-word returns, bounded recursion, bulk slice ops, struct headers): depends on `P1` (landed), `P3` (`fdabfefae6`), reconciled `P6` (`cd89a288dd`), and `S3-2` (for `xa_irv_wasm_fs.aln` Wasm32 stack-budget and multivalue auditing).

## 2. Global Security, Modularity, and Verification Invariants

1. **Fail-Closed Default (`--strict-unpriv` Unchanged):** Plain `--alien-s` without opt-in flags retains
   its full existing guarantees: zero GC/heap allocation, zero hidden mutable state, acyclic static call
   graph, integer-only unless `--allow-fp-simd`, zero foreign calls, zero syscalls, and zero privileged
   ISA. Every new capability requires an explicit CLI opt-in flag passed to both the compiler and the
   independent verifier (verifier CLI flags and target triple are the sole policy authority; the verifier
   never trusts self-attested module metadata flags).
2. **Capability Matrix, Compiler-Owned Profile Symbols, and Composition Rules:**
   - Existing module opt-ins (preserved unchanged): `--allow-fp-simd`, `--allow-crc32` (static HW CRC32C),
     `--allow-priv-isa` (retaining existing narrow `aarch64-apple-none` matrix at
     [`tools/xa_ir_verify.aln`](../../../tools/xa_ir_verify.aln#L267-L274) (lines 267-274); new Phase 3
     Ring-0/EL1 ops are restricted to `x86-64-none` and `aarch64-none`),
     `--allow-extern-leaf <sym[:ngpr[:gpr|fp[:nfp]]],...>` (`P3`, typed cross-module allowlist;
     cross-object acyclicity and total stack depth remain link-time trust assumptions and `P3` output
     restrictions apply), and `--allow-extern-c` (`P5`/`P6`, trusted foreign C-ABI boundary).
   - New Phase 3 module opt-ins: `--allow-static-mut` (`S3-2`), `--allow-tls` with
     `--tls-model local-exec` (`S3-2`, requires `--allow-static-mut`), `--allow-wasm-grow` (`S3-2`),
     `--allow-syscall` (`S3-4`, same trust tier as `--allow-extern-c`), `--allow-isa <list>` (`S3-3`,
     requires `--allow-fp-simd`), `--wasm-feature relaxed-simd` (`S3-3`, separate Wasm32 artifact), and
     `--allow-bounded-recursion` (`S3-5`, with optional `--max-stack-bytes <B>`).
   - **Compiler-owned CPU profile-symbol class (`S3-3` `--allow-isa` and `S3-6` `--allow-priv-isa`):**
     Cached CPU feature/XSAVE profile words use a dedicated compiler-owned `sdata` class (`STB_LOCAL`,
     never `:export`, unnameable by user source forms) authorized by `alien-ir-verify` strictly under
     `--allow-isa` or `--allow-priv-isa` (without requiring `--allow-static-mut` for user statics). The
     verifier enforces zero user aliases and **exactly one store site per profile field**, inside the
     compiler-emitted cold probe with explicit per-field provenance: CPU feature and XSAVE `XCR0`/size
     fields data-flowing directly from `cpuid` and `xgetbv`, and `profile_mxcsr_mask` data-flowing
     strictly from the probe's own compiler-allocated `fxsave64` scratch buffer bytes `28..31` (with `0`
     replaced by `0xFFBF`, never from any caller or candidate save image). Rejected on flat `--out-bin`
     (where no writable `.bss` exists; callers use the caller-supplied feature-word form instead).
   - Rejected combinations: `--allow-syscall` on Darwin/Apple, Wasm32, Win64, or inside `(attrs isr)` /
     `hw-isr`; new Phase 3 `--allow-priv-isa` ops on hosted, Apple, or Wasm32 targets; `--allow-tls` on
     Apple Mach-O64, `--out-elf`, `--out-bin`, `wasm32-none`, `(attrs isr)`/`hw-isr`, or Android
     `< API 29` (linking a Local-Exec `.o` into `-shared` fails closed at the linker); `--allow-static-mut`
     `.bss`/`.data` on flat `--out-bin`; FP/SIMD inside `(attrs isr)`/`hw-isr`.
   - `alien-lean --alien-s` proof extraction uses default-deny for every unmodeled operation and new
     capability while retaining the existing `--isa-oracle` extraction path.
3. **Target Parity (x86-64, AArch64 ELF64 + Apple Mach-O64, Wasm32):** Non-OS-privileged features ship
   across baseline x86-64 (SSE2), AArch64, and Wasm32 in the same wave, with explicit fail-closed
   diagnostics where a platform ABI lacks an equivalent (such as Wasm32 atomics/TLS, Wasm32 variadic
   `extern-c`, Wasm32 C-ABI pair returns, Wasm32 `with-fp-ctrl`, and Apple ELF TLS).
4. **Stage-0 Modularity, File-Size Caps, and Big-O Hygiene:** New compiler logic goes into new Stage-0
   sibling modules kept `<= 2,900` LOC each; existing saturated `src/` and `tools/ir_verify/` files
   (`2,917..3,000` LOC) receive dispatch-only hooks (splitting first if at `3,000` LOC) and stay strictly
   `<= 3,000` LOC. Every new analysis or verifier pass is `O(N)` or `O(N log N)` using hash-indexed
   symbol, section, and call-site maps (no `O(N^2)` linear scans or per-site CFG rebuilds).
5. **Zero Unrelated Bloat and Pareto Tradeoff Compliance:** Every wave preserves `+0 B` on
   [`examples/hello_pure.aln`](../../../examples/hello_pure.aln) (measured explicitly against
   `origin/main`) and all 7 runtime template shards (`make templates-check`), satisfies
   `Stage-2 == Stage-3` and `make stage0-verify` equality, and obeys
   [`docs/tradeoff-framework.md`](../../tradeoff-framework.md) across `-O0/-O1/-O2/-Os`, mobile AArch64,
   and Wasm32 budgets.
6. **Independent Verification Scope (Native MIR, Byte-Bound ELF, Relocatable `.o`, and Wasm32):**
   - Native `--verify-ir`
     ([`tools/alien_cli/xa_cli_freestanding.aln`](../../../tools/alien_cli/xa_cli_freestanding.aln#L477-L522) (lines 477-522))
     audits the compiler's staged MIR dump under CLI policy.
   - Closed `--out-elf` byte binding: existing `--verify-elf-mir`
     ([`tools/ir_verify/xa_irv_elf_bind.aln`](../../../tools/ir_verify/xa_irv_elf_bind.aln#L1-L67) (lines 1-67))
     binds only closed sectionless 2-load x86-64 ELFs. Wave `S3-6` extends `--verify-elf-mir` as explicit
     net-new work to apply the Lean-verified `elf64-validate-kernel-image` root to the actual staged ELF
     and bind Typed Alien-S 1/2/3-load x86-64 and AArch64 `--out-elf` executable bytes to accepted MIR
     (with mismatch and ELF-mutant negative tests).
   - Native relocatable `--out-obj` (`.o`): `--verify-ir` performs compiler-output MIR policy auditing
     paired with independent staged-object section, symbol, and relocation structural checks; instruction
     encoding from accepted MIR into `.o` `.text` bytes relies on the compiler encoder (verified
     independently by `Stage-2 == Stage-3`, byte-exact `as`/`llvm-mc` encoder tests, and
     `alien-ir-verify --self-test`, rather than full `.o` disassembly re-verification, so structural `.o`
     checks do not claim to catch same-layout `.text` byte tampering).
   - Wasm32 `--out-obj` and linked `.wasm`: audited by `tools/ir_verify/xa_irv_wasm_fs.aln` (proposed,
     delivered in `S3-2`, lifting the live Wasm32 `--verify-ir` rejection at
     [`docs/alien-s.md`](../../alien-s.md) (line 439)), built on
     [`lib/checked_mods/wasm_checked.aln`](../../../lib/checked_mods/wasm_checked.aln#L2-L5) (lines 2-5, framing validation) plus an inner instruction, import,
     table, element-segment, start-function, memory, and `linking` v2 decoder. Its trusted authority is
     strictly CLI policy (`--strict-unpriv`, `--allow-extern-c <sym:sig,...>`, `--allow-static-mut`,
     `--allow-wasm-grow`, `--wasm-feature relaxed-simd`, `--allow-bounded-recursion --max-stack-bytes`),
     never candidate module declarations. It separates typed **ABI infrastructure imports**
     (`env.__linear_memory` with validated memory limits and non-shared flag, mutable `i32`
     `env.__stack_pointer` when framed per
     [`src/be/wasm/xa_be_wasm_vec_c.aln`](../../../src/be/wasm/xa_be_wasm_vec_c.aln#L2662-L2665) (lines 2662-2665), and
     `env.__indirect_function_table` `funcref` strictly under `--allow-extern-c`) from **foreign function
     imports** validated by name, kind, and full Wasm signature against `--allow-extern-c`. It runs a
     **direct-call-graph SCC check** on decoded function bodies (rejecting direct recursion unless
     `--allow-bounded-recursion` certifies depth `<= N + 1` and shadow-stack bytes
     `<= --max-stack-bytes`), restricts all `global.set` writes to `env.__stack_pointer` strictly to
     verified balanced prologue/epilogue frame transitions, audits internal element segments,
     default-denies all indirect calls (`call_indirect` and `return_call_indirect`, cf.
     [`src/obj/xa_obj_wasm.aln`](../../../src/obj/xa_obj_wasm.aln#L2108-L2121) (lines 2108-2121)) without
     `--allow-extern-c`, default-denies all table mutations (`table.init`, `table.set`, `table.grow`,
     `table.fill`, `table.copy`) and exported mutable tables, rejects forbidden `start` functions and
     shared/atomic memories, and rejects valid objects linked into policy-invalid modules. For an
     imported `env.__indirect_function_table`, the host/linker populating external table slots is an
     explicit trusted boundary (same tier as `--allow-extern-c`).

## 3. Detailed Wave Specifications

### 3.1 Wave S3-1: Stack Addresses, Bounded Opaque Borrow Tables, FP `call-fn-ptr`, `leaf-addr`, and Wasm32 FFI

**Prerequisites:** `P2` (landed), `P5` (`f423b4400e`), reconciled `P6` (`cd89a288dd`), and `S3-2` (for
`tools/ir_verify/xa_irv_wasm_fs.aln` Wasm32 import/table auditing).

**Delta Scope (Reconciled With `P5` + `P6`):** `P5` already delivers `(extern-c alias ((p ty) ...) -> ret
"csym" [:variadic nfixed])` and direct alias calls `(alias a0 ...)` with `f32`/`f64`, variadic `al = nf`,
Apple 8-byte stack variadics, rejection of unpromoted variadic `f32`, and non-variadic Wasm32 `env.<sym>`
imports. Wave `S3-1` adds the remaining stack-address, callback, alignment, and Wasm32 indirect-call
capabilities:

- **`(alloca-fixed name (array T N) [:align A] body...)`** and **`(alloca-fixed name StructType [:align A] body...)`**:
  Allocates a zero-initialized, compile-time-sized (`1 <= byte_size <= 65536`, power-of-2 `:align` in
  `1..64`) frame slot binding `name` with compile-time `stack-local` provenance `(stack-ptr T mut)`
  carrying lexical scope, exact byte extent, and alignment, subject to the per-leaf total stack-allocation
  cap (`<= 65536` bytes combined across `local-buf`, `alloca-fixed`, and `alloca-ptr-table`, matching
  [`docs/alien-s.md`](../../alien-s.md) (line 98)). When `:align` exceeds the 16-byte ABI frame alignment
  (`32` or `64`), the prologue reserves the fixed frame and then rounds the 16-byte-aligned stack pointer
  down directly: `and rsp, -A` (with unaligned `rbp` frame anchor) on x86-64, **`mov x9, sp; and sp, x9,
  #-A`** (encoded as `add x9, sp, #0; and sp, x9, #-A`, or `sub x9, sp, #F; and sp, x9, #-A` when folding
  fixed frame `F`, with unaligned `x29` frame anchor) on AArch64, and on `wasm32-none`
  ([`src/be/wasm/xa_be_wasm_vec_c.aln`](../../../src/be/wasm/xa_be_wasm_vec_c.aln#L1885-L1901) (lines 1885-1901) and
  [`src/be/wasm/xa_be_wasm_vec_c.aln`](../../../src/be/wasm/xa_be_wasm_vec_c.aln#L2400-L2406) (lines 2400-2406)) saving
  `old_sp` in a Wasm local, forming `aligned_sp = (old_sp - fsz) & -A`, and restoring
  `env.__stack_pointer = old_sp` directly in the epilogue. Across all three targets, for every incoming
  16-byte-aligned `sp`, rounding down adds `0 .. (A - 16)` bytes of padding (exactly matching the
  `A - 16` worst-case padding charged to native frame budgets, 4 KiB stack probes, `S3-5`
  `--max-stack-bytes` certificates, and Wasm32 linear shadow-stack certificates). Native MIR tracks the
  aligned slot base in a dedicated frame-derived register distinct from `rbp`/`x29`. When a leaf calls
  `call-leaf`, `extern-c`, or `call-fn-ptr`, `local-buf` and `alloca-fixed` slots reside on the hardware
  stack frame; on `wasm32-none`, `commit-sp = t` updates and restores `env.__stack_pointer` across calls
  on normal returns and compiler-owned trap paths (a host catching either a current-frame engine fault or
  a propagated callee trap and reusing the instance must reset `__stack_pointer` or reinstantiate, per
  [`docs/alien-s.md`](../../alien-s.md) (line 432)).
- **`(slot-addr local-var) -> (stack-ptr T mut)`** and **Bounded Opaque Borrow Tables `(alloca-ptr-table name N body...)`**:
  `slot-addr` takes the address of a stack-spilled mutable scalar (`i64`, `u64`, `i32`, `u32`, `f32`,
  `f64`, `c-ptr`) or `alloca-fixed` binding, yielding `(stack-ptr T mut)`. `(alloca-ptr-table name N
  body...)` requires a positive compile-time constant `N` (`1 <= N <= 1024`), computes checked byte size
  `N * sizeof(ptr)` charged against the leaf's `65536`-byte combined stack-allocation cap, allocates a
  write-only same-frame opaque type `(stack-ptr-table N)`, and zero-initializes all `N` slots to null.
  Slots are populated solely via `(ptr-table-set! tbl idx p)` (accepting `(stack-ptr T mut)` or `c-ptr`),
  which requires a **dominating `0 <= idx < N` bounds proof** (compile-time constant check or dominating
  runtime trap check verified by `alien-ir-verify`) before forming the slot address. Every
  `(stack-ptr T mut)` stored via `ptr-table-set!` must be bound in an **enclosing or identical lexical
  scope** to `tbl` (enforced statically at compile time), guaranteeing every initialized slot remains
  live at every foreign use of `tbl` and every unwritten slot is explicitly null. Element reads, raw
  copies, and casts out of `(stack-ptr-table N)` are forbidden; the table may be passed only as a call
  argument to `extern-c` or `call-fn-ptr` under `--allow-extern-c`.
- **Strict Non-Escape by Construction:**
  A `(stack-ptr T mut)` value may only be: (1) dereferenced/indexed locally with bounds and alignment
  checks, (2) stored into a same-frame `(stack-ptr-table N)` in an inner or identical scope via
  `ptr-table-set!`, (3) passed to a local `call-leaf` parameter marked `:borrowed` (whose body enforces
  the same non-escape rules), or (4) passed to `extern-c` or `call-fn-ptr` under `--allow-extern-c`
  (trusted transitive non-retention and non-publication contract: foreign C callees must neither retain
  the pointer past return nor publish an alias through return values or out-parameters). Returning a
  `stack-local` value (scalar or `(values ...)`), storing it into any non-stack-local pointer, slice,
  struct (`field-put!`), or static (`static-set!`), passing it to `ptr-addr`, or using it past its
  lexical scope is rejected at compile time and in MIR verification.
- **Pointer Ordering vs Same-Allocation Difference:**
  - `(ptr-addr< a b) -> i64`, `(ptr-addr<= a b) -> i64`, and `(ptr-addr-diff a b) -> i64`: explicit raw
    address comparison (unsigned 64-bit native, zero-extended 32-bit Wasm32) and raw signed byte
    difference for same-type pointers.
  - `(ptr-diff a b) -> i64`: typed element difference `(a_addr - b_addr) / sizeof(T)` restricted strictly
    to two pointers proven within the same tracked slice or allocation `[base, base + len]` (including
    one-past-the-end), trapping fail-closed if `(a_addr - b_addr) % sizeof(T) != 0` or on signed 64-bit
    overflow.
- **Unified FP `call-fn-ptr`, `leaf-addr`, and Extended Clobber Sets (`--allow-extern-c`):**
  Extends `P6`'s `(call-fn-ptr ...)` to match `P5`'s unified target ABI classifier for `f32`/`f64` args
  and returns (separate caps: up to `16` GPR/pointer words + up to `16` FP scalars, total `<= 32`
  flattened args, outgoing stack `<= 256 B`; 8-byte declaration-order overflow slots on SysV x86-64 and
  Linux/Android AAPCS64; natural-alignment packing on Apple ARM64; variadic `call-fn-ptr` rejected
  fail-closed; variadic `extern-c` retains `P5`'s default-promotion rejection of unpromoted `f32`/sub-`int`
  and rejection on `wasm32-none`). Adds `(leaf-addr f) -> (c-fn ...)` across all three targets: x86-64
  `lea reg, [rip + sym]`, AArch64 `ADRP+ADD`, and Wasm32 `i32.const 0` with `R_WASM_TABLE_INDEX_SLEB`
  referencing the **function symbol** `f` (matching
  [`src/dwarf/xa_dwarf_a64.aln`](../../../src/dwarf/xa_dwarf_a64.aln#L2483-L2506) (lines 2483-2506); distinct from
  linear-memory `c-ptr`; rejected on `hw-isr`/`hw-isr-err` and `max-depth` SCC members). On
  `wasm32-none`, `(call-fn-ptr ...)` imports `env.__indirect_function_table` (`funcref`, `SYMTAB_TABLE` +
  `WASM_SYM_UNDEFINED`) and emits `call_indirect` with `R_WASM_TYPE_INDEX_LEB` (signature) and
  `R_WASM_TABLE_NUMBER_LEB` referencing the **table symbol** `env.__indirect_function_table` (with
  `wasm-ld` reserving slot `0` as null per its standard ABI, and `+reference-types` in `target_features`
  when required), slice args flatten explicitly to two scalar C params `(T* ptr, int64_t len)`, and
  `c-ptr`/`c-fn` struct fields use target 4-byte size and alignment (rejecting host 8-byte struct
  mismatches fail-closed).

**Verifier Contract (`tools/ir_verify/xa_irv_fs_p3.aln` (proposed) and `xa_irv_wasm_fs.aln` (proposed)):**

- Native MIR verifier tracks both unaligned frame-anchor offsets and dynamically aligned slot base
  registers across moves/spills, checks dominating `0 <= idx < N` proofs on `ptr-table-set!`, rejects
  returns or stores to non-frame pointers, enforces complete per-ISA caller-clobber sets (SysV x86-64:
  `rax, rcx, rdx, rsi, rdi, r8..r11` plus all active vector/mask regs `xmm0..15`, `ymm0..15`, `zmm0..31`,
  `k0..k7`; AAPCS64: `x0..x18`, `v0..v7`, `v16..v31`, and upper 64 bits of `v8..v15`, plus callee-saved
  preservation of `d8..d15`), and verifies 16-byte call alignment and `32`/`64`-byte dynamic stack
  realignment (`and rsp, -A` / `mov x9, sp; and sp, x9, #-A`) against the `A - 16` padding budget.
- `xa_irv_wasm_fs.aln` validates ABI infrastructure imports separately from `--allow-extern-c` function
  imports, checks `linking` v2 relocations (`R_WASM_FUNCTION_INDEX_LEB`, `R_WASM_TYPE_INDEX_LEB`,
  `R_WASM_TABLE_NUMBER_LEB`, `R_WASM_TABLE_INDEX_SLEB`), and rejects `call_indirect`,
  `return_call_indirect`, and all table mutations (`table.init`/`set`/`grow`/`fill`/`copy`) without
  permission.

**Gate (`tests/multi_target/alien_s_s3_ffi_stack_test.aln` (proposed), wired into [`tools/xa_run_tests.aln`](../../../tools/xa_run_tests.aln)):**

- Live native x86-64, `qemu-aarch64` Linux, Apple Mach-O64 ABI/reloc audit (interleaved GPR+FP spills
  and `P5` `:variadic` `openat`/`fcntl` stack layout verified against Clang), and Wasm32 object +
  `xa_irv_wasm_fs` round-trip (strict no-FFI framed object test, linked-module negatives for
  `return_call_indirect` and `table.init`, plus live `wasm-ld`+`node` cross-object C callback,
  null/mismatched target, and trap test when `wasm-ld` is present).
- Tests every incoming 16-byte stack residue (`0, 16, 32, 48 mod 64`) on x86-64, `qemu-aarch64`, and
  `wasm32-none` against aligned slot addresses, original-SP restoration, and stack-budget / shadow-stack
  certificates; live values across volatile (`r10`, `r11`, `xmm8..15`, `ymm0..15`, `v16..31`) and
  callee-saved (`d8..d15`) registers across FP `call-fn-ptr`; Wasm32 negative tests for unguarded direct
  recursion and arbitrary `env.__stack_pointer` mutation; `alloca-ptr-table` launch round-trip plus
  compile-time and forged-MIR negative tests for `N <= 0`, `N` overflow, out-of-bounds `idx` (`-1`, `N`),
  and every escape path (return, caller-ptr store, static store, `ptr-addr`, table reload, inner-scope
  borrow stored into outer-scope table, out-of-scope use).

### 3.2 Wave S3-2: Module-Level Mutable `.bss`/`.data` Static Storage, Seq-Cst Atomics, Local-Exec TLS, Wasm32 Memory, and Wasm32 Verifier Foundation

**Prerequisites:** `main` only (immutable `.rodata` tables continue using existing `const-table` and
`const-bytes`). Delivers the shared `tools/ir_verify/xa_irv_wasm_fs.aln` (proposed) verifier foundation.

**Surface Forms, Memory Ordering, Aliasing, and Concurrency Contract:**

- **`(static-buf name size [:align N] [:section "sec"] [:export])`**:
  Mutable zero-initialized `.bss` buffer (`1 <= size <= 67108864`, power-of-2 `:align` in `1..4096`,
  default `16`; read-only `static-buf` is rejected to prevent multi-megabyte zero bloat in `.rodata`).
  Lowers directly to a verified `(slice u8 mut)` pair `(base, const_size)` with `base % align == 0`, so
  every dynamic indexed access passes through existing overflow-safe bounds checks (`0 <= width <= len`
  before `0 <= off <= len - width`) and alignment checks.
- **`(static-data name (array elem-ty N) (v0 ...) [:align N] [:section "sec"] [:export])`**:
  Mutable initialized `.data` array (`elem-ty` in `u8|u16|u32|u64|i64|f32|f64`, with `f32`/`f64` gated by
  `--allow-fp-simd`; `1 <= byte_size <= 4194304`; exact `N` compile-time literal initializers).
- **Sound Static Aliasing Under `-O2`:** Because Typed Alien-S permits narrowing mutable slices to
  read-only slices ([`docs/alien-s.md`](../../alien-s.md) (line 433)), `-O2` alias analysis tracks storage
  origin and models `static-buf` and `static-data` as `may-alias` with **every compatible slice and
  pointer view regardless of mutability** (both mutable and read-only slices, plus compatible typed views
  of `static-data`), conservatively treating unknown slice/pointer aliases as `may-alias` across static
  writes and reads.
- **`(static-i64 name init [:align N] [:atomic] [:tls] [:export])`** and **`(static-u32 name init ...)`**:
  Scalar static (`init == 0` -> `.bss`/`.tbss`; `init != 0` -> `.data`/`.tdata`). Plain accessors
  `(static-get name)` and `(static-set! name val)` (`0..0xFFFFFFFF` checked for `u32`) are non-hoistable
  across loops and calls under `-O2` LICM/CSE. When `:atomic` is declared: natural alignment (`>= 8` for
  `i64`, `>= 4` for `u32`) is required, plain `static-get`/`static-set!` are rejected fail-closed, and
  accesses follow exact orderings matching [`docs/alien-s.md`](../../alien-s.md) (lines 261-274):
  - `(static-atomic-load-acq name)` (acquire; reuses existing slice-atomic lowering)
  - `(static-atomic-store-rel! name val)` (release; reuses existing slice-atomic lowering)
  - `(static-atomic-cas! name exp des)` and `(static-atomic-xadd! name delta)` (Seq-cst; reuses existing
    32-bit and 64-bit slice-atomic lowerings)
  - `(static-atomic-fetch-or! name mask)` and `(static-atomic-fetch-and! name mask)` (Seq-cst; 32-bit
    reuses existing `u32` atomic lowerings; **64-bit `static-i64` `fetch-or!` and `fetch-and!` are
    net-new lowerings** using `lock cmpxchg` 64-bit CAS loops on x86-64 and `ldsetal x`/`ldclral x` or
    `ldaxr`/`stlxr` 64-bit loops on AArch64)
  - **Concurrency and ISR alias contract:** module-private plain statics are single-threaded, non-ISR
    only. Any static accessed from both `(attrs isr)`/`hw-isr` and normal leaves in a module must be
    `:atomic`. To prevent bypassing this rule via slice aliasing, passing a plain (non-`:atomic`) mutable
    `static-buf`/`static-data` or any slice derived from it (mutable or read-only) into an
    `(attrs isr)`/`hw-isr` callee is rejected at compile time (tracking a `plain-static` origin tag
    through `call-leaf` parameters). For `:export` statics linked into multi-module programs or C callers,
    cross-module synchronization (external locking for plain exports, matching acquire/release/Seq-cst
    atomics for `:atomic` exports, and not passing plain-static aliases into exported ISR leaves) is an
    explicit link-time trust obligation for linked callers. Static atomics are rejected fail-closed on
    `wasm32-none` until a shared-memory Wasm threads profile is specified.
- **Explicit Object vs Link/Loader Contract for `:tls` (`--allow-tls --allow-static-mut --tls-model local-exec`):**
  - Compiler/object obligations: supported strictly on hosted ELF64 targets (`x86-64-linux`,
    `aarch64-linux`, and `aarch64-linux-android` with `--android-api >= 29`, emitting 64-byte TLS section
    alignment on arm64). Emits `STT_TLS`/`SHF_TLS` `.tbss`/`.tdata` with x86-64 `fs:` (`R_X86_64_TPOFF32`,
    new `fs:` encoders in `src/xa_ir_asm_enc_p3.aln` (proposed)) and AArch64 `mrs TPIDR_EL0`
    (`R_AARCH64_TLSLE_ADD_TPREL_HI12` + `LO12_NC`). Rejected fail-closed by both compiler and verifier CLI
    on Apple Mach-O64 (Darwin TLV descriptors deferred to a named follow-up), `--out-elf`, `--out-bin`,
    `wasm32-none`, `(attrs isr)`/`hw-isr`, and Android `< API 29`.
  - Link/loader obligations: linking a Local-Exec `.o` into a `-shared` DSO fails closed in `ld`/`lld` on
    `TPOFF32`/`TLSLE_*`; the final linked executable test verifies `PT_TLS` `p_align >= 64` on arm64 and
    live multi-thread TLS isolation.
- **Wasm32 Linear-Memory Intrinsics (`--target wasm32-none` only):**
  `(wasm-heap-base) -> i64` (`__heap_base` `i64.extend_i32_u`), `(wasm-memory-size) -> i64` (`memory.size 0`
  `i64.extend_i32_u`), and `(wasm-memory-grow pages) -> i64` (gated by `--allow-wasm-grow`, checking
  `0 <= pages <= 65535`, `memory.grow 0`, sign-extended via `i64.extend_i32_s` so OOM `-1` stays `-1`).

**Non-Preemptible Linkage, Section Hygiene, Addressing, and Verification:**

- **Custom `:section` allowlist:** Permitted only with `.data.*`, `.bss.*`, or `.alien.*` prefixes;
  rejects `.text*`, `.init*`, `.fini*`, `.plt*`, `.got*`, `.rela*`, `.symtab`, `.strtab`, `.shstrtab`,
  `.dynamic`, and any `SHF_EXECINSTR` section.
- **Non-preemptible linkage (sound extent/alignment binding):** Default is module-private (`STB_LOCAL`
  ELF64, non-external `N_SECT` Mach-O64, `WASM_SYM_BINDING_LOCAL` Wasm32). `:export` emits non-preemptible
  hidden external linkage (`STB_GLOBAL` + `STV_HIDDEN` on ELF64, `N_EXT | N_PEXT` on Mach-O64,
  `WASM_SYM_VISIBILITY_HIDDEN` on Wasm32), permitting cross-`.o` linking within an executable or `-shared
  -Wl,-z,defs` library via direct PC-relative `R_X86_64_PC32` (`-4` addend) and AArch64 `ADRP+ADD`
  (`R_AARCH64_ADR_PREL_PG_HI21` + `LO12_NC`; Mach-O `ARM64_RELOC_PAGE21` + `PAGEOFF12`) while guaranteeing
  checked static slices can never be interposed to a different definition with mismatched extent or
  alignment (cross-DSO C callers access module state through exported Alien-S leaf functions). Wasm32 code
  `i32.const 0` address loads emit 5-byte padded `R_WASM_MEMORY_ADDR_SLEB` (relocation type `4`), reserving
  `R_WASM_MEMORY_ADDR_I32` (type `5`) strictly for fixed 4-byte data fields.
- **Output mode `.bss` contract:** Flat `--out-bin` rejects `.bss`/`.data` statics fail-closed; `--out-obj`
  relies on the platform linker/CRT; on `--out-elf` (`S3-6`), the ELF loader zeroes `p_memsz - p_filesz`.
- **Two-layer verification (`O(R + S)` hash-indexed):** Compile-time AIR-L checks `--allow-static-mut` /
  `--allow-tls` / `--allow-wasm-grow`, slice bounds/alignment, `:atomic` exclusivity, ISR alias ban, and
  non-hoistability. Independent post-RA `alien-ir-verify --strict-unpriv --allow-static-mut` audits
  `(sdata-table ...)` against both the MIR (`0` `SHF_EXECINSTR` on writable sections, every `lea-rip`/
  `adrp+add` referencing a declared `rodata`/`sdata-table` symbol, slice-bounds/alignment check patterns on
  dynamic `static-buf` accesses, constant-offset bounds on scalar statics, `fs:`/`TPIDR_EL0` rejected
  without `--allow-tls`) and format-specific staged-object section, non-preemptible symbol, and relocation
  checks (ELF64 `SHT_NOBITS`/`SHT_PROGBITS` + `STV_HIDDEN`/`STB_LOCAL` + relocations, Mach-O64
  `__DATA,__bss` `S_ZEROFILL`/`__DATA,__data` + `ARM64_RELOC_PAGE21`/`PAGEOFF12`, Wasm32
  `xa_irv_wasm_fs.aln` `linking` v2 + `R_WASM_MEMORY_ADDR_SLEB`).

**Gate (`tests/multi_target/freestanding/alien_s_s3_static_data_test.aln` (proposed), wired into `tools/xa_run_tests.aln`):**

- Live native x86-64 (static, `-fPIE -pie`, `-shared -Wl,-z,defs`, negative `-shared` link test rejecting
  Local-Exec TLS `.o`), `qemu-aarch64` ELF64 (`PT_TLS` `p_align >= 64` + thread isolation), Apple Mach-O64
  section/reloc audit, and Wasm32 `R_WASM_MEMORY_ADDR_SLEB` + `xa_irv_wasm_fs` audit (including strict
  no-FFI framed object validation): `.bss` zero-init, `.data` initializers, `base % 4096 == 0` and
  `base % 64 == 0`, `-O1`/`-O2` parity test loading through a read-only slice alias after a write through
  the static's own name (both `static-buf` and typed `static-data`), 4-thread Seq-cst `:atomic` contention
  covering both 32-bit and net-new 64-bit `fetch-or!`/`fetch-and!`, ISR plain-static slice-alias
  rejection, `wasm-memory-grow` `-1` sign-extension, and forged-MIR + forged-object negative tests
  (including a valid relocation paired with an out-of-range access).

### 3.3 Wave S3-3: Wide and ML SIMD (`v256`, `v512`, `f16`/`bf16`, Exact Dot Products), Cached `isa-dispatch`, and Ordered `with-fp-ctrl`

**Prerequisites:** `P2` (`9bc9eb7b99`, landed), `S3-2` (for `xa_irv_wasm_fs.aln` Wasm32 auditing and static
section plumbing), `--allow-fp-simd`.

**Vector Types, Baseline Fallbacks, Exact Semantics, and Overflow-Safe Bounds:**

- **Types, Baseline Split-`v128` Paths, and Alignment:** `v256` (32 B: native AVX2/AVX-512 when gated by
  `avx2`/`avx512f`, **2x baseline SSE2 `v128`** on baseline x86-64, 2x NEON `v128` on AArch64, 2x SIMD128
  on Wasm32) and `v512` (64 B: native `zmm` when gated by `avx512f`, 2x `v256` under `avx2`, **4x
  baseline SSE2 `v128`** on baseline x86-64, 4x NEON `v128` on AArch64, 4x SIMD128 on Wasm32). Stack spills
  use unaligned vector moves (`vmovups`/`vmovdqu`) or dynamic 32/64-byte stack realignment (charging
  `A - 16` padding to the frame budget via `S3-1`'s `and rsp, -A` / `mov x9, sp; and sp, x9, #-A`). Every
  wide load or store proves **`0 <= width <= len`** before **`0 <= off <= len - width`** (`width` in
  `{32, 64}`).
- **Deterministic IEEE-754 Semantics:**
  - `v256`/`v512` `hsum` and `min`/`max` inherit the exact existing `v128` contract
    ([`docs/alien-s.md`](../../alien-s.md) (line 437): deterministic left-to-right `f64` accumulation for
    `hsum`; `min` is `a < b ? a : b`; `max` is `a > b ? a : b`; exact signed-zero preservation;
    engine-dependent NaN sign/payload bits permitted when both inputs are NaN).
  - **`(v*-f32x*-fma a b c)`** is strictly single-rounding IEEE-754 fused multiply-add: requires hardware
    FMA (`(attrs (isa fma))` on x86-64, baseline `fmla` on AArch64) and is rejected fail-closed on
    baseline SSE2 x86-64 and `wasm32-none` (zero unbound `rt_*` symbols and zero `-Os`/Wasm32 code bloat).
    Portable unfused/relaxed multiply-add uses **`(v*-f32x*-relaxed-madd a b c)`**, whose exact contract
    under the default RNE FP mode is **the union of the fused `rnd(a * b + c)` and unfused
    `rnd(rnd(a * b) + c)` result sets under WebAssembly's NaN propagation rules** (canonical NaN of
    either sign when a NaN is produced from non-NaN or canonical-NaN inputs such as `+0.0 * +inf + 1.0`,
    and any arithmetic NaN when an input is a non-canonical NaN; matching the WebAssembly Relaxed SIMD
    `f32x4.relaxed_madd` specification; emitted as `mul+add` on baseline targets or `f32x4.relaxed_madd`
    in separate `--wasm-feature relaxed-simd` builds, and rejected fail-closed inside `(with-fp-ctrl ...)`
    so non-default rounding never breaks Wasm equivalence).
  - **Exact 8-Bit Dot Products (bit-exact across all three architectures):**
    `(v128-sdot-i8 acc a b)` (`i8 * i8 -> i32`), `(v128-udot-u8 acc a b)` (`u8 * u8 -> u32`), and
    `(v128-usdot-u8i8 acc a b)` (`u8 * i8 -> i32`) compute exact wrapping two's-complement modulo-`2^32`
    4-product lane sums: `out[i] = (acc[i] + sum_{k=0..3} a[4i+k] * b[4i+k]) mod 2^32` for `i in 0..3`
    (no intermediate 16-bit saturation: `255*127*2 = 64770`, `(-128)*(-128)*2 = 32768`). Lowering:
    - AArch64: `(attrs (isa neon-dotprod))` emits `sdot`/`udot`; **`(attrs (isa neon-i8mm))`** emits
      `usdot` (matching Clang `+i8mm` architectural gating). Baseline AArch64 emits exact NEON widening:
      `smull`/`smull2` + `saddlp` + **`addp .4s`** + `add` (`sdot`), `umull`/`umull2` + `uaddlp` +
      **`addp .4s`** + `add` (`udot`), and **`uxtl`/`sxtl` to `i16` + `mul .8h` (exact in `i16`:
      `-32640..32385`) + `saddlp .4s, .8h` + `addp .4s` + `add .4s`** for mixed-sign `usdot`.
    - x86-64: `(attrs (isa avx512vnni avx512vl))` emits `vpdpbusd` for `usdot` only; **baseline SSE2**
      uses strictly baseline SSE2 opcodes (`punpcklbw-xx:218`, `punpckhbw-xx:219`, `psraw-xi:220`,
      `pxor-xx:168`, `pmaddwd-xx:217`, `paddd-xx:154`, plus `punpcklqdq-xx:85`/`punpckhqdq-xx:153` or
      `shufps-xxi:221` + `pshufd` to merge two 2-product sum registers into 4-product `i32x4` lanes; zero
      SSE4.1 `pmovsxbw`/`pmovzxbw` in baseline leaves).
    - Wasm32 SIMD128: `i16x8.extend_*` + `i32x4.dot_i16x8_s` (2-product sums) + shuffle-and-`i32x4.add`
      regrouping into 4-product `i32x4` lanes + `i32x4.add` into `acc`.
  - **Explicitly Named Relaxed Signed Dot and Target-Defined Hardware BF16 Dot:**
    - **`(v128-relaxed-sdot-i8i7 acc a b)`**: **signed `i8` first operand** x **`[0, 127]` second operand**
      (matching `i32x4.relaxed_dot_i8x16_i7x16_add_s`, where `(-1) * 1` sums to `-4` per lane; emitted only
      in separate `--target wasm32-none --wasm-feature relaxed-simd` builds, with exact signed fallback on
      other targets).
    - **`(v*-bf16-dot acc a b)`**: explicitly classified as a **target-defined hardware BF16 dot
      operation** (same relaxed cross-target numerical class as `v*-f32x*-relaxed-madd`, validated against
      **per-target reference oracles** in `make verify-hw-leaves`, with no cross-ISA bit-identity claim
      because Intel `vdpbf16ps` and Arm `bfdot` differ in accumulation order and rounding):
      - x86-64 (`(attrs (isa avx512bf16 avx512vl))` `vdpbf16ps` and x86-64 SSE2 reference fallback):
        two sequential FP32 FMAs with DAZ, FTZ, RNE, and signed-zero preservation
        (`acc = fma(a[2i+1], b[2i+1], acc); acc = fma(a[2i], b[2i], acc)`).
      - AArch64 (`(attrs (isa neon-bf16))` `bfdot` and AArch64 baseline reference fallback): Arm
        `BFDotAdd` pair-sum into `acc` with DAZ/FTZ, signed-zero preservation, and round-to-odd /
        default-NaN matching non-`FEAT_EBF16` `bfdot` (live `FPCR.EBF == 0` checked by the `neon-bf16`
        dispatch arm, selecting the fast arm at `EBF = 0` and falling back to the baseline reference when
        `FPCR.EBF != 0`, verified in `qemu-aarch64 -cpu max` with both `EBF = 0` and `EBF = 1`).
      - Wasm32 (`wasm32-none`): widened `f32` pair-first
        `acc + (f32(a[2i])*f32(b[2i]) + f32(a[2i+1])*f32(b[2i+1]))` with signed-zero subnormal flush
        (matching [`docs/verified-hardware-leaves.md`](../../verified-hardware-leaves.md) (lines 43-44)).
  - **Half-Precision (`f16`/`bf16`) and Shifts:**
    `(f16-bits->f32 u16)`, `(f32->f16-bits f32)` (RNE, binary16), `(v128-f16x4->f32x4)`,
    `(v128-f32x4->f16x4)`, `(v256-f16x8->f32x8)`, `(v256-f32x8->f16x8)`, `(bf16-bits->f32 u16)`,
    `(f32->bf16-bits-rne f32)`, immediate shifts `(v256-i32x8-{shl,shr,sar}-imm v imm5)`, and variable
    shifts `(v256-i32x8-{shl,shr,sar} v counts)`.

**Exact Opcode Inventory (`> 418`), Cached `isa-dispatch`, and Ordered `with-fp-ctrl`:**

- Live x86-64 opcode ceiling on `7b1d51df60` is **`418`**
  ([`src/ir/xa_ir_asm.aln`](../../../src/ir/xa_ir_asm.aln#L80) (line 80), `maxss-xx:418`). Existing YMM/ZMM opcodes
  are reused by explicit mnemonic. Net-new x86-64 opcodes start at **`419`** (YMM saturating
  `vpaddusb-yyy`/`vpsubusb-yyy`, 128-bit `vfmadd231ps-xxx`, 256-bit F16C `vcvtph2ps-yx`/`vcvtps2ph-xyi`,
  variable shifts `vpsllvd`/`vpsrlvd`/`vpsravd`, `stmxcsr`/`ldmxcsr`, and required `avx512bw`/`avx512dq`/
  `avx512vl`/`avx512vnni`/`avx512bf16` forms) in `src/xa_ir_asm_enc_p3.aln` (proposed), keeping the
  max-opcode clause in `src/ir/xa_ir_asm.aln` and updating `[X64-OPCODE-MAX]` docs.
- **Zero-CPUID Hot Path `isa-dispatch` (`--allow-isa <list>`):**
  Supported feature tags: `avx2`, `fma`, `f16c`, `sse4.1`, `avx512f`, `avx512bw`, `avx512dq`, `avx512vl`,
  `avx512vnni`, `avx512bf16` (x86-64); `neon-dotprod`, `neon-fp16`, `neon-i8mm`, `neon-bf16` (AArch64).
  To avoid per-call `CPUID` serialization and KVM VM exits, feature detection runs **once** via a cold
  probe helper (`CPUID.1:ECX.OSXSAVE` checked strictly before `XGETBV` XCR0 YMM/ZMM bits on x86-64,
  matching [`src/be/x64/xa_be_x64_isel_b.aln`](../../../src/be/x64/xa_be_x64_isel_b.aln#L829-L860) (lines 829-860)) storing into
  the compiler-owned `STB_LOCAL` profile symbol defined in Section 2 item 2 (or accepting a
  caller-supplied HWCAP feature word on AArch64 and on flat `--out-bin`). Hot callers route via
  **`(isa-dispatch ((feat ...) leaf-fast args...) ... (t leaf-base args...))`**, reading cached CPU
  capabilities from the feature word (`0` `cpuid` instructions in hot dispatch; AArch64 `neon-bf16` also
  reads live `FPCR.EBF` to verify `EBF == 0`). `alien-ir-verify --strict-unpriv
  --allow-fp-simd --allow-isa <list>` verifies the single-writer cold-probe contract on the profile
  symbol, checks encoding-level feature membership, proves **every compiler-controlled internal call,
  tail-call, or inline edge into any higher-ISA leaf (both `def-` and exported `def`)** is dominated by a
  matching `isa-dispatch` guard, and rejects `(leaf-addr ...)` on higher-ISA leaves. Trust boundary
  clarification: on x86-64 the compiler-emitted cold probe authenticates the cached feature word; on
  AArch64 caller-supplied HWCAP words, and on all targets genuinely external cross-object entry into
  exported `(attrs (isa ...))` or `extern-leaf` symbols, are explicitly documented as trusted caller
  feature-detection boundaries. On Wasm32, `+relaxed-simd` emits only in a separate
  `--wasm-feature relaxed-simd` artifact.
- **Ordered Scoped FP Control (`(with-fp-ctrl mode-bits body...)`):**
  Modeled as an ordered IR effect barrier with a mode token threaded onto in-scope FP ops so `-O2` LICM,
  CSE, and compile-time FP constant folding
  ([`src/air/opt/xa_air_opt_kb.aln`](../../../src/air/opt/xa_air_opt_kb.aln#L1868-L1878) (lines 1868-1878)) cannot hoist, sink, or
  fold mode-dependent FP expressions inside or across scope boundaries. Saves `MXCSR` (x86-64) or both
  `FPCR` and `FPSR` (AArch64), masks strictly to supported control bits (FTZ/DAZ/rounding; rejecting
  reserved bits fail-closed), forbids `call-leaf`, `extern-c`, and `call-fn-ptr` inside `body`, routes
  every in-scope trap edge (bounds/div0) through the restore epilogue before trapping, and unconditionally
  restores caller `MXCSR` or `FPCR`+`FPSR` on exit. Rejected fail-closed on `wasm32-none`.

**Gate (`tests/multi_target/alien_s_s3_simd_ml_test.aln` (proposed), wired into `tools/xa_run_tests.aln`):**

- Dual-body reference suite with extractable pure scalar `.aln` reference bodies passing
  `make verify-hw-leaves` ([`docs/agents/verification.md`](../../agents/verification.md) (line 68)) across
  baseline SSE2 x86-64, AVX2/AVX-512 x86-64, baseline + dotprod/i8mm `qemu-aarch64`, and Wasm32 (testing
  distinct `min` vs `max` operands, lane-distinct dot inputs, 32-bit dot wraparound, `i8`/`u8` extrema,
  signed `(-1) * 1 = -4` operand order on `v128-relaxed-sdot-i8i7`, exact `relaxed-madd` cancellation
  `(1 + 2^-23) * (1 - 2^-23) + (-1)` (unfused `+0.0` vs fused `-2^-46`), canonical-only NaN
  `+0.0 * +inf + 1.0`, non-canonical NaN input propagation, signed zero, subnormals,
  and per-target BF16 reference oracle tests pinning `0x0080 * 0x3f00` (with explicit fast-arm selection
  at `EBF = 0` and fallback at `EBF = 1`), negative-underflow `-0.0`,
  `acc = 1` with products `(-2^24, +2^24)`, and `acc = 2^30, a = [1.0, -2^30], b = [1.0, 1.0]`);
  `with-fp-ctrl` test evaluating identical constant expressions under two runtime rounding modes at `-O2`
  plus normal and trap restoration; hot `isa-dispatch` gate asserting `0` `cpuid` instructions; separate
  baseline vs `+relaxed-simd` Wasm32 instantiation check; and forged-MIR negative kills (unguarded
  internal call to both `def-` and exported `def` higher-ISA leaves, second writer to profile symbol,
  exported profile symbol, user alias to profile symbol).

### 3.4 Wave S3-4: Opt-In Zero-Libc Linux Syscalls (`--allow-syscall`) and Bare-Metal EL0/Ring-3 Syscalls

**Prerequisites:** `main` only.

**Trust Tier and Exact Per-ABI Contracts:**

- `--allow-syscall` sits at the same trust tier as `--allow-extern-c` (raw syscalls bypass spatial safety
  if passed unvalidated lengths/addresses; pair with checked slice wrappers such as `sys-read!`,
  `sys-pwrite`, and `sys-mmap` in a Typed Alien-S stdlib module). For dynamic syscall numbers, excluding
  non-returning or stack-switching syscalls (`vfork`, `clone` with a new stack, `rt_sigreturn`) is an
  explicit caller trust obligation under `--allow-syscall`.
- **Linux Raw Syscall:** **`(linux-syscall nr [a0 [a1 [a2 [a3 [a4 [a5]]]]]]) -> i64`** permitted only on
  explicit Linux triples (`x86-64-linux`, `aarch64-linux`, `aarch64-linux-android`,
  `x86-64-linux-android`, noting Android app seccomp `SIGSYS` policy). Returns raw kernel `i64`
  (including `-errno` `[-4095..-1]`). Omitted trailing args are zero-filled. Rejected on `*-none`,
  Darwin/Apple (use `P5` `extern-c` / `:variadic` to `libSystem`), `wasm32-*`, Win64, `(attrs isr)` /
  `hw-isr`, and `alien-lean`.
- **Bare-Metal EL0 / Ring-3 Scalar Projections (Full x86-64 + AArch64 Parity, `--allow-syscall` on `*-none`):**
  - **`(a64-svc0 nr a0 a1 a2 a3) -> i64`** on `--target aarch64-none --allow-syscall`, scalar-only
    projection of the live AlienOS AArch64 EL0 ABI
    ([`examples/alien_os/unified_a64/user_a64_start.S`](../../../examples/alien_os/unified_a64/user_a64_start.S) (lines 10-12),
    [`examples/alien_os/unified_a64/entry_a64.S`](../../../examples/alien_os/unified_a64/entry_a64.S) (line 340),
    [`examples/alien_os/unified_a64/a64_kcore_spec.aln`](../../../examples/alien_os/unified_a64/a64_kcore_spec.aln#L865-L888) (lines 865-888)):
    service number in `x8`, args in `x0..x3`, returns `x0` (discarding secondary IPC outputs `x1`/`x2`),
    full clobber set `x0..x18`.
  - **`(x64-syscall0 nr a0 a1 a2 a3 a4 a5) -> i64`** on `--target x86-64-none --allow-syscall`,
    scalar-only projection of the live AlienOS Ring-3 `syscall` ABI
    ([`examples/alien_os/unified_x64/kabi_spec.aln`](../../../examples/alien_os/unified_x64/kabi_spec.aln)):
    nr in `rax`, args in `rdi, rsi, rdx, r10, r8, r9`, returns `rax` (discarding secondary IPC outputs
    `rdx`/`r8`), full clobber set `rax, rdi, rsi, rdx, r10, r8, r9, rcx, r11`, omitted trailing args
    zero-filled. (Multi-return IPC projections remain a deferred follow-up via `let-mv`.)
- **Required Backend and RA Fixes:**
  - Fix x86-64 `l.sys` RA fixed-uses and clobbers in
    [`src/air/xa_air_ra.aln`](../../../src/air/xa_air_ra.aln#L910-L948) (lines 910-948) and
    [`src/air/xa_air_ra.aln`](../../../src/air/xa_air_ra.aln#L1048) (line 1048) to reserve and clobber
    `rax, rdi, rsi, rdx, r10, r8, r9, rcx, r11`.
  - Keep Linux AArch64 `l.sys` RA clobbers at `x0..x5, x8` in
    [`src/be/a64/xa_be_a64_abi.aln`](../../../src/be/a64/xa_be_a64_abi.aln#L1224-L1227) (lines 1224-1227) (matching the Linux
    ARM64 `svc #0` kernel ABI) and wire bare-metal `a64-svc0` in
    [`src/be/a64/xa_be_a64_abi.aln`](../../../src/be/a64/xa_be_a64_abi.aln#L1233) (line 1233) to clobber `x0..x18` (matching
    `a64-hvc0`/`a64-smc0`).
  - Add an explicit non-Linux target guard in
    [`src/be/x64/xa_be_x64_isel_c.aln`](../../../src/be/x64/xa_be_x64_isel_c.aln#L888) (line 888).
  - Update [`src/air/xa_air_verify.aln`](../../../src/air/xa_air_verify.aln#L1547-L1559) (lines 1547-1559) and
    [`src/air/xa_air_verify.aln`](../../../src/air/xa_air_verify.aln#L2554) (line 2554) to authorize numeric `l.sys`
    strictly from the driver's CLI `--allow-syscall` policy (never via in-module metadata).
- **Independent Verifier Contract (`tools/xa_ir_verify.aln` + `tools/ir_verify/xa_irv_fs_p3.aln` (proposed)):**
  CLI `--allow-syscall` and `--target` are the sole policy authority. Plain `--strict-unpriv` rejects
  `syscall` (op 53) and `svc` unconditionally. `--strict-unpriv --allow-syscall` permits `syscall` on
  Linux x86-64 and `x86-64-none` (non-ISR), permits `svc #0` (`imm == 0` strictly) on Linux AArch64 and
  `aarch64-none` (non-ISR), rejects `svc #imm` (`imm != 0`), Apple/Darwin/Wasm32/Win64, and `(attrs isr)`
  /`hw-isr`, and verifies the exact RA-aligned kill set for each ABI (`rax, rdi, rsi, rdx, r10, r8, r9,
  rcx, r11` on x86-64 `linux-syscall`/`x64-syscall0`; `x0..x5, x8` on Linux AArch64 `linux-syscall`;
  `x0..x18` on `a64-svc0`).

**Gate (`tests/multi_target/freestanding/alien_s_s3_syscall_test.aln` (proposed), wired into `tools/xa_run_tests.aln`):**

- Live native x86-64 and `qemu-aarch64` Linux execution of `getpid`, `clock_gettime`,
  `openat`/`pwrite64`/`pread64`/`fstat`/`close`, `mmap`/`munmap`, `futex`, and negative `-ENOENT` (`-2`)
  with live values held across 6-arg syscalls (`-O1`, `-O2`, `-Os`, `--verify-ir`), asserting `nm -u`
  shows `0` external libc symbols; live ABI/clobber tests for `a64-svc0` (`x8` + full `x0..x18` kill set)
  and `x64-syscall0` (full 9-reg kill set); and forged-MIR negative mutants (missing `--allow-syscall`,
  `linux-syscall` on `*-none`, Apple/Wasm32 rejection, `svc #1`, ISR rejection, live clobber violation).

### 3.5 Wave S3-5: `-Os` Inlining, Frameless True Leaves, Multi-Word Returns, Bounded Recursion, Byte-Slice Bulk Ops, and Struct Headers

**Prerequisites:** `P1` (`4f99f0fa1d`, landed), `P3` (`fdabfefae6`), reconciled `P6` (`cd89a288dd`), and
`S3-2` (for `tools/ir_verify/xa_irv_wasm_fs.aln` Wasm32 stack-budget and multivalue auditing).

1. **Cost-Gated Small `def-` Inlining (Extending Existing AIR-L Inliner):**
   Extends [`src/air/opt/xa_air_opt_airl_c.aln`](../../../src/air/opt/xa_air_opt_airl_c.aln#L1409) (line 1409) via a sibling
   helper in `src/xa_fs_s3_p3.aln` (proposed). Indexes call sites once in `O(E)`, budgets copied ops,
   excludes address-taken (`leaf-addr`) and recursive callees, never inlines across incompatible
   `(attrs (isa ...))` sets, and at `-Os` inlines only when `(sites - 1) * callee_size <= sites *
   call_cost` (aborting if spills increase or code size grows).
2. **Frameless True-Leaf Prologue Elision:**
   Restricted strictly to call-free, non-ISR leaves (`0` `call-leaf`/`extern-c`/`call-fn-ptr`,
   `local-buf`/`alloca-fixed`/`alloca-ptr-table == 0`, stack spills `== 0`, inline or tail-jump trap
   only). Non-leaf functions retain full frame records (preserving SysV 16-byte call alignment and Apple
   ARM64 `x29`/`x30` frame chains). Emits valid DWARF CFI/unwind info and extends `xav-raw-s-t2-verify-mod`.
3. **Multi-Word Scalar Returns `(values T0 T1)` With Extended `let-mv` Expansion:**
   Because live `let-mv`
   ([`src/air/rt/xa_air_rt_expand.aln`](../../../src/air/rt/xa_air_rt_expand.aln#L2790-L2808) (lines 2790-2808),
   [`docs/alien-s.md`](../../alien-s.md) (line 94)) currently accepts only `i64|u64` bindings on recognized
   multi-result ISA intrinsics, Wave `S3-5` adds **net-new typed `let-mv` expansion and verifier
   support** for `(let-mv ((a T0) (b T1)) (call-leaf ...) body...)` with per-result ABI classes (`i64`,
   `u64`, `i32`, `u32`, `f32`, `f64`, `c-ptr`). Internal `def-` leaves may return any 2-word scalar pair,
   including mixed integer/FP pairs (`rax:xmm0` on x86-64, `x0:d0`/`s0` on AArch64, `(result t0 t1)` with
   `+multivalue` on Wasm32). Exported C-ABI `def` leaves and `--emit-header` `typedef struct` are
   restricted strictly to native 64-bit targets (SysV x86-64 and AAPCS64 Linux/Apple) with homogeneous
   64-bit pairs (`{i64, u64, ptr, c-ptr}` x 2 -> `rax:rdx` / `x0:x1`, or `(f64, f64)` -> `xmm0:xmm1` /
   `d0:d1`). On `wasm32-none`, exported C-ABI `(values ...)` is rejected fail-closed (Clang lowers
   2-field C structs via a hidden `sret` pointer and Wasm pointers are 32-bit; C-ABI Wasm callers use
   explicit out-pointer params while internal `def-` leaves use `+multivalue`).
4. **Opt-In Whole-Entry Bounded Recursion (`--allow-bounded-recursion` + `--max-stack-bytes <B>`):**
   Gated by `--allow-bounded-recursion`, supporting closed, non-exported recursion SCCs (`1 <= N <= 64`),
   capping user ABI words at `<= 15`, and forbidding `(leaf-addr ...)` on SCC members. Verifies a single
   guarded entry, exact `depth + 1` flow on every recursive edge, and zero re-entrancy. On native targets,
   computes whole-entry worst-case stack use along the collapsed call graph from every certified root:
   `root_caller_prefix + wrapper_frame + (N + 1) * max_scc_frame + max_downstream_stack <= stack_budget`
   (default `64 KiB`, overridable with `--max-stack-bytes <B>` passed to both compiler and
   `alien-ir-verify --strict-unpriv --allow-bounded-recursion --max-stack-bytes <B>`), charging outgoing
   stack args, `A - 16` over-alignment padding (matching `S3-1`'s `and rsp, -A` / `mov x9, sp; and sp,
   x9, #-A`), failure/trap paths, and downstream SCCs; opaque `extern-c` / `extern-leaf` / `call-fn-ptr`
   edges are rejected inside a certified stack-budget graph unless supplied with a separately trusted
   stack bound. On `wasm32-none`
   ([`src/be/wasm/xa_be_wasm_vec_c.aln`](../../../src/be/wasm/xa_be_wasm_vec_c.aln#L2367-L2401) (lines 2367-2401)),
   `xa_irv_wasm_fs.aln` certifies **two separate bounds**: activation depth (`<= N + 1` calls across the
   SCC, noting native Wasm engine call-stack capacity is host-dependent) and linear-memory shadow-stack
   bytes (`<= --max-stack-bytes <B>` against the integrator's linear-stack reservation).
5. **Target-Width `usize`/`isize` and Overlap-Safe Byte-Slice Bulk Ops:**
   `usize`/`isize` lower to `u64`/`i64` (native) and `u32`/`i32` (`wasm32-none`; `size_t`/`ptrdiff_t` in
   `--emit-header`). `(slice-memcpy! dst d-off src s-off n)`, `(slice-memmove! dst d-off src s-off n)`,
   `(slice-memset! dst d-off byte n)`, and `(slice-memcmp a a-off b b-off n)` accept **byte slices
   `(slice u8 [mut])` strictly**, so `len`, `off`, and `n` are uniformly byte counts on every target
   ([`docs/alien-s.md`](../../alien-s.md) (line 433)). Bounds checks prove **`0 <= n <= len`** before
   computing `len - n` and checking `0 <= off <= len - n` (preventing negative-length wraparound at C
   boundaries), plus Wasm32 32-bit address non-wrap before narrowing. `slice-memcpy!` checks actual
   runtime byte-range disjointness (`dst_end <= src_start || src_end <= dst_start`, trapping on any
   overlap even across distinct C slice arguments). `slice-memmove!` handles arbitrary overlap via a
   forward GPR loop when `dst <= src` and a verified backward decrementing GPR loop (`DF = 0` untouched,
   never emitting `std`) when `dst > src`. Lowering inside `(attrs isr)` / `hw-isr` and strict no-FP modes
   is strictly GPR-only (zero SIMD).
6. **Language-Guarded `--emit-struct-defs` Headers:**
   Emits aligned/packed C struct definitions plus language-guarded layout assertions (`#ifdef __cplusplus`
   -> `static_assert(...)`; `#elif defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L` ->
   `_Static_assert(...)`; `#else` -> `typedef char <tag>[(cond) ? 1 : -1];` for strict C99).

**Gate (`tests/multi_target/freestanding/alien_s_s3_ergonomics_size_test.aln` (proposed), wired into `tools/xa_run_tests.aln`):**

- Matched before/after measurements on full shipped Wasm32 (`alien_touch_core.wasm`) and native `-Os`
  outputs plus compiler bytes and `-O0/-O1/-O2/-Os` compile time per `docs/tradeoff-framework.md`.
- Internal mixed integer/FP `(values ...)` + `let-mv` tests on x86-64, `qemu-aarch64`, and Wasm32,
  bidirectional C11/C++20 caller+callee tests for native homogeneous 64-bit exported `(values ...)`,
  Wasm32 exported `(values ...)` rejection test, strict header compilation under `clang -std=c99
  -pedantic-errors`, `clang -std=c11 -pedantic-errors`, `clang++ -std=c++20 -pedantic-errors`, and
  `g++ -std=c++20 -pedantic-errors` (including nested packed structs), independently aliased overlapping
  byte-slice tests in both directions for `memcpy!` (trap) and `memmove!` (exact), non-`u8` slice
  rejection, negative-length/zero-length/near-limit bounds tests, and whole-entry SCC stack-budget
  (including `--max-stack-bytes` verifier enforcement and Wasm32 depth/shadow-stack checks via
  `xa_irv_wasm_fs.aln`) + missing-`--allow-bounded-recursion` negative kills.

### 3.6 Wave S3-6: Extended `--allow-priv-isa` 64-Bit Kernel/ISR/MMU Intrinsics, Lean-Proven Kernel ELF Profile, Multi-Segment W^X `--out-elf`, and `--embed-blob`

**Prerequisites:** `P4` (`c8cf596be1`), `S3-2` (for optional 3rd `RW` `.data`/`.bss` segment on `--out-elf`
and static section plumbing).

**Explicit 64-Bit Retirement Boundary:**

Wave `S3-6` retires targeted 64-bit kernel assembly: standard non-IST x86-64 IRQ/exception wrappers that
do not rewrite return frames, FPU save/restore wrappers, AArch64 EL1 sysreg/MMU/SMP-TLBI helpers, and
multi-segment ELF image glue. Retained explicitly outside `S3-6` as narrow architecture shims (or future
waves): 32-bit multiboot/real-mode entries (`.code32`, far `ljmp`, segment reloads), initial stack-setup
and Ring-0 stack-pivot/wipe veneers
([`examples/alien_os/boot_stage1/stage1_kvm_entry.S`](../../../examples/alien_os/boot_stage1/stage1_kvm_entry.S) (lines 8-24),
[`examples/alien_os/boot_stage1/stage1_kvm_entry.S`](../../../examples/alien_os/boot_stage1/stage1_kvm_entry.S) (lines 39-70)),
bare LSTAR `syscall_entry` stack-switch trampolines, paranoid IST NMI/`#MC`/`#DB` vectors
([`examples/alien_os/unified_x64/x64_entry_emit.aln`](../../../examples/alien_os/unified_x64/x64_entry_emit.aln)),
context-switch/rewritten-frame `trap_dispatch` veneers
([`examples/alien_os/unified_x64/x64_entry_emit.aln`](../../../examples/alien_os/unified_x64/x64_entry_emit.aln)),
and AArch64 nested EL0 exception veneers
([`examples/alien_os/unified_a64/entry_a64.S`](../../../examples/alien_os/unified_a64/entry_a64.S) (lines 316-348)).

**x86-64 `--allow-priv-isa` Intrinsics (`--target x86-64-none --allow-priv-isa` only):**

- **Core CPU/MMU/Table ops:** `(x64-sti)`, `(x64-cli)`, `(x64-pause)` (existing op 75), `(x64-swapgs)`,
  `(x64-rdflags) -> i64`, `(x64-rdsp) -> i64`, `(x64-str) -> i64`, `(x64-ltr! sel)`, `(x64-lidt! desc10)`
  and `(x64-lgdt! desc10)` (enforcing `(len desc10) >= 10`), `(x64-rdcr0)`, `(x64-wrcr0! v)`,
  `(x64-rdcr2)`, `(x64-rdcr3)`, `(x64-wrcr3! v)`, `(x64-rdcr4)`, `(x64-wrcr4! v)`, and `(x64-invlpg! va)`.
- **Cached-Profile-Verified FPU / XSAVE State Transfer (`(attrs fpu-state-transfer)`):**
  - **Dedicated state-transfer ABI and ordered architectural effects:** To prevent register allocation,
    scheduling, or callees from corrupting the FP/vector state being saved or keeping values live across
    a restore (matching handwritten wrappers at
    [`examples/alien_os/unified_x64/x64_entry_emit.aln`](../../../examples/alien_os/unified_x64/x64_entry_emit.aln)),
    `x64-fxsave64!`, `x64-fxrstor64!`, `x64-xsave64!`, and `x64-xrstor64!` are restricted strictly to
    **machine-level call-free, integer-only leaves** marked `(attrs fpu-state-transfer)` (zero FP/vector
    values or ops, and zero `call-leaf`, `extern-c`, `call-fn-ptr`, or compiler-inserted helper calls)
    AND modeled in AIR, RA, and MIR as ordered architectural effects both inside the leaf and
    **propagated transitively up the call graph across ordinary wrapper leaves** (`fxsave64`/`xsave64`
    reading all physical x87/SSE/AVX/AVX-512/MXCSR state; `fxrstor64`/`xrstor64` killing all physical
    x87/SSE/AVX/AVX-512/MXCSR state; opaque call edges without a matching effect contract are rejected
    on transitive state-transfer paths).
  - `(x64-fxsave64! buf-mut)` / `(x64-fxrstor64! buf)`: validates `(len buf) >= 512`, 16-byte alignment,
    and before `fxrstor64` verifies `MXCSR` reserved bits (`(mxcsr & ~profile_mxcsr_mask) == 0`, where
    `profile_mxcsr_mask` is captured once in the authenticated CPU profile via cold `fxsave64`, defaulting
    `0` to `0xFFBF`, and never read from candidate save image bytes `28..31`) to prevent `#GP`.
  - `(x64-xsave64! buf-mut mask)` / `(x64-xrstor64! buf mask)`: reads the **one-time compiler-owned
    cached CPU profile** (Section 2 item 2; initialized once at boot by checking `CR4.OSXSAVE` /
    `CPUID.1:ECX.OSXSAVE` strictly before `XGETBV` and `CPUID.(EAX=0Dh,ECX=0):EBX`; `0` `cpuid`
    instructions on the hot save/restore path; assumes homogeneous SMP CPUs and static kernel `XCR0`,
    requiring re-probing if `XCR0` changes). Derives the required buffer extent and valid `XCR0` mask
    strictly from the authenticated CPU profile word with only the architectural baseline `576`-byte
    XSAVE floor (never from the candidate save image and with no fixed AVX-512 size floor, since real
    hosts vary by enabled XCR0 components such as `2440 B` at `XCR0 = 0x2e7`): traps fail-closed if
    `(mask & ~0xE7) != 0`, `(mask & ~profile_xcr0) != 0`, `(len buf) < profile_xsave_size`, or
    `(base & 63) != 0`. **`x64-xsave64!` produces a fresh standard-format snapshot by explicitly zeroing
    the entire 64-byte header (bytes `512..575`: `XSTATE_BV`, `XCOMP_BV`, and all 48 reserved header
    bytes) and writing the architectural reset value `0x00001f80` to `MXCSR` (bytes `24..27`) before
    executing `xsave64`** (because hardware `xsave64` preserves `XSTATE_BV` bits outside `mask`, leaves
    bytes `520..575` untouched, and overwrites `bytes 24..27` with live `MXCSR` only when `(mask & 6) !=
    0`, so pre-writing `0x00001f80` guarantees narrow-mask snapshots remain valid for wider restores).
    Before `xrstor64`, `x64-xrstor64!` validates standard-format header (`XCOMP_BV == 0`, reserved header
    bytes `528..575 == 0`, `(XSTATE_BV & ~profile_xcr0) == 0`) and validates `MXCSR` reserved bits
    (`(mxcsr & ~profile_mxcsr_mask) == 0`, sourced strictly from the authenticated CPU profile and never
    from candidate bytes `28..31`) **iff `(mask & 6) != 0`** (matching standard-format `XRSTOR`'s
    architectural `RFBM[1] | RFBM[2]` condition regardless of `XSTATE_BV`) to prevent Ring-0 `#GP`.
    Hardware `CR4.OSXSAVE`/XSAVE enablement and buffer stability (no concurrent mutation during
    save/restore) are documented preconditions.
- **Verified Ordinary-Vector Hardware ISR Profile (`(attrs hw-isr)` and `(attrs hw-isr-err)`):**
  - Scoped strictly to ordinary non-IST vectors (NMI, `#MC`, and `#DB` stay in the retained paranoid-GS
    stub).
  - Uniform 16-byte stack alignment on both forms: `hw-isr` pushes a dummy `0` error-code qword (matching
    `hw-isr-err`'s 6-qword hardware frame) followed by 15 GPRs + an 8-byte pad (`16` qwords = `128 B`
    pushed -> `RSP == 0 mod 16` at body entry on both forms).
  - Mandatory prologue normalization: emits and verifies `cld` (`DF = 0`), clears `RFLAGS.AC` / `clac`
    when SMAP profile is enabled, emits CS.RPL-conditional `swapgs` when `(saved_cs & 3) != 0` followed
    by **`lfence` at the post-branch join label** (mitigating CVE-2019-1125 on both the taken Ring-3
    `swapgs` path and the Ring-0 fallthrough path, with symmetric `swapgs` + post-branch `lfence` before
    `iretq`), and passes a typed `HwIsrFrame` view (read-only hardware return fields, writable
    GPR/error-code fields) plus vector ID.
  - Closed ISR call graph and hard bans: zero `call-leaf`, `leaf-addr`, or C callable prototypes targeting
    `hw-isr`/`hw-isr-err` (exposes `(isr-addr sym) -> i64` under `--allow-priv-isa` for IDT installation);
    bodies may call only `(attrs isr)` integer-only leaves (zero normal/FP/SIMD callees, zero `extern-c`
    or `syscall`, zero tail transfers to non-ISR code, zero red-zone, GPR-only bulk ops); inside
    `hw-isr`/`hw-isr-err` and their transitive `(attrs isr)` closure, **inline traps (`ud2` / `brk`) are
    required** and foreign `--trap-mode extern` / `sym:NAME` targets are rejected fail-closed; exit
    strictly via `iretq` (never `ret`).
- **Trusted Ring-0 -> Ring-3 Raw Transition Primitives:**
  `(x64-iretq-enter! rip cs rflags rsp ss)` and `(x64-sysretq-enter! rip rflags rsp)` are classified
  explicitly as trusted Ring-0 hardware transition primitives (validating canonical low-half user `rip`
  and canonical low-half user `rsp`, `(rip >> 47) == 0 && (rsp >> 47) == 0`, before switching stacks and
  sanitizing `rflags`; GDT user-descriptor validity, STAR/LSTAR/SFMASK MSR setup, and IST protection
  across the stack-switch window remain explicit trusted kernel preconditions).

**AArch64 EL1 `--allow-priv-isa` Intrinsics (`--target aarch64-none --allow-priv-isa` only):**

- Adds 11 net-new EL1 sysregs to `xa-air-a64-sysreg-info`
  ([`src/air/xa_air.aln`](../../../src/air/xa_air.aln#L2132-L2161) (lines 2132-2161)) plus strict-mode sync for
  `TTBR0_EL1` (`16640`, already hardcoded in
  [`tools/ir_verify/xa_irv_a64_frame.aln`](../../../tools/ir_verify/xa_irv_a64_frame.aln#L177-L196) (lines 177-196)),
  yielding 12 EL1 sysregs verified against `llvm-mc`: `SCTLR_EL1` (rw), `TCR_EL1` (rw), `MAIR_EL1` (rw),
  `TTBR0_EL1` (rw), `TTBR1_EL1` (rw), `ELR_EL1` (rw), `SPSR_EL1` (rw), `SP_EL0` (rw), `TPIDR_EL0` (rw),
  `TPIDR_EL1` (rw), `ESR_EL1` (ro), `FAR_EL1` (ro), synced across `xa-fs-a64-sysreg-read-ok-p`/`write-ok-p`
  and `xa_irv_a64_frame.aln`.
- Adds both local and inner-shareable SMP TLB invalidations matching live
  [`examples/alien_os/unified_a64/entry_a64.S`](../../../examples/alien_os/unified_a64/entry_a64.S) (lines 193-204)
  and
  [`examples/alien_os/unified_a64/a64_kcore_spec.aln`](../../../examples/alien_os/unified_a64/a64_kcore_spec.aln#L123-L135) (lines 123-135):
  `(a64-tlbi-vmalle1)`, `(a64-tlbi-vmalle1is)`, `(a64-tlbi-vae1! va asid)`, `(a64-tlbi-vae1is! va asid)`
  (encoding architectural operand `(asid << 48) | ((va >> 12) & 0xFFFFFFFFFFF)` from byte `va` and 16-bit
  `asid`, documenting the required `dsb ishst; tlbi ...; dsb ish; isb` barrier sequence),
  `(a64-daifset! imm4)` (const `0..15`), `(a64-daifclr! imm4)` (const `0..15`), and `(a64-wfe)`.

**Lean-Proven Kernel ELF Profile, Multi-Segment Strict-W^X `--out-elf`, and `--embed-blob`:**

- Stateless `--out-elf` images remain byte-identical (`+0 B`, 1 `RX` `PT_LOAD`).
- When `.rodata`, `--embed-blob`, or (`S3-2`) `.data`/`.bss` is present, emit 4096-byte page-aligned
  `PT_LOAD` segments (`RX` `.text`, `R` `.rodata`/blobs, `RW` `.data`/`.bss`) with optional
  `--rodata-addr` / `--data-addr` overrides. Every segment independently preserves the live per-segment
  rules at
  [`src/comp/xa_comp_mod_freestanding.aln`](../../../src/comp/xa_comp_mod_freestanding.aln#L1646-L1671) (lines 1646-1671)
  (checked page-rounded extent, canonical low/high 48-bit VA half without crossing the non-canonical hole,
  low PA range, and zero address wraparound) before pairwise VA/PA overlap and exact per-relocation-site
  signed displacement checks (`[-2^31, 2^31 - 1]` for x86-64 `PC32`, `[-4 GiB, +4 GiB)` page delta for
  AArch64 `ADRP`).
- **Lean-verified checked-codec proof plan (32-bit `(hi, lo)` limbs):** Because
  [`lib/checked_mods/elf_checked.aln`](../../../lib/checked_mods/elf_checked.aln#L4-L15) (lines 4-15),
  [`lib/checked_mods/elf_checked.aln`](../../../lib/checked_mods/elf_checked.aln#L64) (line 64),
  [`lib/checked_mods/elf_checked.aln`](../../../lib/checked_mods/elf_checked.aln#L156-L160) (lines 156-160), and
  [`lib/checked_mods/elf_checked.aln`](../../../lib/checked_mods/elf_checked.aln#L425-L436) (lines 425-436) operate in 61-bit fixnums
  (`max-fixnum = 2^60 - 1`, rejecting `p_vaddr >= 2^60` with error `-6`), `S3-6` leaves all existing roots
  and error codes unchanged and adds a separate root `elf64-validate-kernel-image` representing full
  unsigned 64-bit addresses as **32-bit `(hi, lo)` fixnum limb pairs** (mirrored identically in the Lean
  model) so high-half kernel VAs such as `0xffffffff80000000` are validated without overflow. Explicit
  Lean theorems proved for every accepted image: checked page-rounded spans with zero 64-bit wraparound,
  target-specific canonical 48-bit low/high VA range without crossing the non-canonical hole, low PA range
  (`p_paddr` non-wrap + low PA bound), 4096-byte loader page granule alignment with
  `p_offset % 4096 == p_vaddr % 4096`, **both virtual-page W^X disjointness (`0` `PF_W|PF_X`, zero shared
  page between `X` and `W`) and physical-page (`p_paddr`) disjointness** (matching the KVM loader's
  `p_paddr` writes at
  [`examples/alien_os/boot_stage1/stage1_kvm_vmm_elf.aln`](../../../examples/alien_os/boot_stage1/stage1_kvm_vmm_elf.aln#L82-L107) (lines 82-107)),
  file-backed executable entry, and `p_filesz <= p_memsz`. In the same wave, extend
  [`bench/verify/elf_checked/elf_roots.txt`](../../../bench/verify/elf_checked/elf_roots.txt),
  mechanical extraction,
  [`bench/verify/elf_checked/ElfCheckedProof.lean`](../../../bench/verify/elf_checked/ElfCheckedProof.lean),
  and
  [`bench/verify/elf_checked/mutants.sexp`](../../../bench/verify/elf_checked/mutants.sexp),
  gating on `make verify-elf-checked`. Wave `S3-6` also extends `--verify-elf-mir` to invoke
  `elf64-validate-kernel-image` on the actual staged ELF and bind Typed Alien-S 1/2/3-load x86-64 and
  AArch64 `--out-elf` executable bytes to accepted MIR.
- Repeatable `--embed-blob sym=path` binds `(extern-blob sym)` as read-only `(slice u8)` with
  compile-time length; validates regular non-empty file, `<= 64 MiB` cap, valid non-reserved symbol,
  zero symbol collisions, and path-alias rejection against output files (payloads generated at build
  time; zero checked-in binary blobs).

**Gate (`tests/multi_target/freestanding/alien_s_s3_priv_isa_test.aln` (proposed), wired into `tools/xa_run_tests.aln`):**

- Byte-for-byte opcode verification against GNU `as`/`objdump` (x86-64) and `llvm-mc`/`llvm-objdump`
  (AArch64) for every new opcode, SMP `tlbi`, and EL1 sysreg; cached-profile exact CPU-reported-size and
  dirty `0xa5`-buffer `xsave64`/`xrstor64` round-trips across full (`0xe7`), partial (`0x1` x87-only,
  `0x0`), and narrow-save-then-wide-restore (`0x1 -> 0x3/0x4/0xe7`) masks (`0` `cpuid` on hot path),
  malformed-header, tampered-bytes-`28..31` (`mxcsr_mask`), and reserved-`MXCSR` fail-closed trap tests
  for `mask = 0x2` (`XSTATE_BV = 0`), `mask = 0x4` (`XSTATE_BV = 0` and `0x4`), and `mask = 0x7`
  (`XSTATE_BV = 0x5`),
  `(attrs fpu-state-transfer)` ordering/liveness across ordinary wrapper leaves, transitive-callee, and
  FP-inside-leaf negative tests, and forged-MIR profile-symbol negative tests (second writer, exported
  word, user alias, and initializer reading `mxcsr_mask` from a candidate image); `hw-isr`/`hw-isr-err` 16-byte stack
  alignment, `cld`, post-branch `lfence` on both `swapgs` paths, outbound-call and foreign-trap bans,
  `iretq`, and `isr-addr` tests; canonical user `rip` and `rsp` trap tests for `x64-sysretq-enter!`;
  emitter AND verifier-side mutant tests for high-half `0xffffffff80000000`, `p_paddr` overlap, invalid
  rounded spans, wraparound, canonical-hole crossing, displacement boundaries, `--embed-blob`, and
  `--verify-elf-mir` byte-mismatch kills; `make verify-elf-checked`; and a live 64-bit ISR/MMU/EL1 boot
  and exception round-trip for claimed retired paths.

## 4. Implementation Architecture, Build Wiring, and Quality Gates

### 4.1 Saturated Files and Reconciled Sibling Module Plan

Live line counts at `7b1d51df60` on saturated compiler/verifier files:
[`src/be/x64/xa_be_x64_api.aln`](../../../src/be/x64/xa_be_x64_api.aln) (3,000), `tools/ir_verify/xa_irv_a64_frame.aln`
(3,000), `src/obj/xa_obj_wasm.aln` (2,999), `src/air/xa_air.aln` (2,981), `src/ir/xa_ir_asm.aln` (2,980),
[`src/ir/xa_ir_asm_enc.aln`](../../../src/ir/xa_ir_asm_enc.aln) (2,980),
[`src/be/x64/xa_be_x64_leaf.aln`](../../../src/be/x64/xa_be_x64_leaf.aln) (2,980),
[`src/obj/xa_obj_elf.aln`](../../../src/obj/xa_obj_elf.aln) (2,975), `src/comp/xa_comp_mod_freestanding.aln` (2,975),
[`src/air/rt/xa_air_rt.aln`](../../../src/air/rt/xa_air_rt.aln) (2,975),
[`src/be/a64/xa_be_a64.aln`](../../../src/be/a64/xa_be_a64.aln) (2,968), `src/be/x64/xa_be_x64_isel_c.aln` (2,945), and
`src/be/x64/xa_be_x64_isel_b.aln` (2,917). Freestanding Wasm32 object emission lives in `src/be/wasm/xa_be_wasm_vec_c.aln`
(2,838 LOC), while the other nine `src/xa_be_wasm*.aln` files sit at `2,948..2,998` LOC
(`xa_be_wasm_vec.aln` 2,948, `xa_be_wasm_vec_b.aln` 2,952, `xa_be_wasm_isel.aln` 2,969, through
`xa_be_wasm_media_leaf.aln` 2,998).

To keep every file strictly `<= 3,000` LOC (with all new sibling files `<= 2,900` LOC) and prevent
cross-wave merge conflicts, Phase 3 places new logic in dedicated sibling modules and leaves existing
saturated files with dispatch-only hooks:

- Compiler `src/` siblings (proposed; each addition synced across all 6 `COMPILER_MODULES` lists in
  [`Makefile`](../../../Makefile), [`tools/self_test/xa_st_core.aln`](../../../tools/self_test/xa_st_core.aln),
  [`tools/xa_cli.aln`](../../../tools/xa_cli.aln), `tools/xa_run_tests.aln`,
  [`tests/air/run_air_m5b_selftest.aln`](../../../tests/air/run_air_m5b_selftest.aln), and
  [`tests/alien_s/run_alien_s_num_selftest.aln`](../../../tests/alien_s/run_alien_s_num_selftest.aln),
  plus `[COMPILER-MOD-COUNT]` docs):
  - `src/xa_ir_asm_enc_p3.aln` (proposed; new x86-64 opcode encoders starting at `419` for `S3-2` `fs:`,
    `S3-3` SIMD, `S3-6` priv ISA; max-opcode clause stays in `src/ir/xa_ir_asm.aln`)
  - `src/xa_fs_s3_syscall.aln` (proposed; `S3-4`)
  - `src/xa_fs_s3_static.aln` and `src/xa_obj_fs_static.aln` (proposed; `S3-2`)
  - `src/xa_fs_s3_priv.aln` (proposed; `S3-6`)
  - `src/xa_fs_s3_p3.aln`, `src/xa_be_x64_p3.aln`, `src/xa_be_a64_p3.aln`, `src/xa_be_wasm_p3.aln`
    (proposed; `S3-1`, `S3-3`, `S3-5`)
- Independent verifier `tools/ir_verify/` siblings (proposed; wired into
  `IR_VERIFY_MODULES` ([`Makefile`](../../../Makefile), line 101), not `COMPILER_MODULES`):
  - `tools/ir_verify/xa_irv_fs_p3.aln` (proposed; native x86-64/AArch64 Phase 3 MIR and object-audit rules)
  - `tools/ir_verify/xa_irv_wasm_fs.aln` (proposed; shared Wasm32 staged object and linked module
    structural/policy verifier, delivered in `S3-2` and extended in `S3-1`, `S3-3`, and `S3-5`)

### 4.2 Per-Wave Landing Gates

Every wave landing on `main` must pass all applicable compiler gates in
[`docs/agents/compiler.md`](../../agents/compiler.md) (line 40) and
[`docs/agents/tv-for-optimizers.md`](../../agents/tv-for-optimizers.md) (lines 10-24) before merging to
`main` (under the `src/` push lock for compiler waves):

1. `Stage-2 == Stage-3` byte-exact compiler self-hosting equality plus `make stage0-verify` ([`Makefile`](../../../Makefile), line 4859, comparing the Stage-0-compiled compiler with Stages 2 and
   3).
2. `make templates-check` (zero drift across all 7 runtime template shards) plus an explicit `+0 B`
   baseline size comparison on `examples/hello_pure.aln` against `origin/main`.
3. `build/alien-ir-verify --self-test`, all new wave multi-target positive/negative suites wired into
   `tools/xa_run_tests.aln`, `make test-mt`, `make check-test-hygiene` ([`Makefile`](../../../Makefile),
   line 4525), applicable translation-validation targets (`make test-tv` at line 2442, `make test-tv-x86`
   at line 3580, and `make verify-tv-validators` at line 3588 of [`Makefile`](../../../Makefile) whenever
   touching lowering, RA, CFG transforms, instruction encoding, or ELF layout), `make verify-hw-leaves`
   (for `S3-3` hardware SIMD leaves), and `make verify-elf-checked` ([`Makefile`](../../../Makefile), line
   3013, for `S3-6` kernel ELF profile).
4. `make check-perf-guard` (full measurement across `-O0/-O1/-O2/-Os`, mobile AArch64, and Wasm32) and
   `make check-perf-guard-diff` (`0` unapproved user/mobile/Wasm32 budget raises; any compiler `.text`
   re-baseline follows `docs/tradeoff-framework.md`).
5. `./build/alien-run --lib-dir lib tools/scripts/sync-doc-links.aln --check` (`0` errors, `0` drift),
   `build/alien-fmt --check <modified-and-new-aln-files>`, `STRICT_IP_HITS=0`, `make check-pre-push`
   (including pre-push self-tests), and
   `./build/alien-run --lib-dir lib tools/scripts/check_pre_push.aln --require-ff --require-3-llm`.
6. Unanimous `3/3 APPROVE (0C/0H/0M)` independent read-only review (`independent-reviewer`, `independent-reviewer`,
   `independent-reviewer`) recorded via private review tracking (never include review trailers in public commits) trailers per [`docs/agents/review.md`](../../agents/review.md),
   plus lockstep documentation updates to `docs/alien-s.md`,
   [`docs/cli-and-tooling.md`](../../cli-and-tooling.md), [`docs/multi-target.md`](../../multi-target.md),
   [`docs/internals.md`](../../internals.md),
   [`docs/verification-and-security.md`](../../verification-and-security.md),
   [`AGENTS.md`](../../../AGENTS.md), and [`skills/alien/SKILL.md`](../../../skills/alien/SKILL.md).
