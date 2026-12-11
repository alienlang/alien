# Typed Alien-S: a no-GC subset for native code

Alien-S is intended to feel like Alien at the source level and like C at the memory boundary: typed, unboxed values; no garbage collector or implicit allocations; no need to know registers or instruction encodings. This prototype is a **trusted runtime authoring interface**, not a new CLI or a sandbox for untrusted code.

```lisp
(def count-zero ((bytes (slice u8))) -> i64
  (let* ((i i64 0)
         (count i64 0))
    (while (< i (len bytes))
      (if (= (at bytes i) 0)
        (set! count (+ count 1)))
      (set! i (+ i 1)))
    (return count)))
```

- Parameters are `i64`, read-only `(slice u8)`, or opt-in writable `(slice u8 mut)`; locals and the single return are `i64`. Both slice forms are borrowed views with the same two-word internal ABI: an address word followed by a signed byte count. Passing a slice does not copy bytes or allocate, and it is not an Alien `slice` object.
- `let` binds scalar locals in parallel (evaluating all initializers in the enclosing scope and rejecting duplicate names in one binding list); `let*` binds sequentially; `set!` updates a scalar binding local to the routine. `if`, `while`, `break` (inside `while`), `progn`, and `return` control execution. An expression `if` has two `i64` branches.
- `+`, `-`, `*` use 64-bit wrapping arithmetic, with no BigInt promotion; `umulh` and `mulh` return the high 64 bits of unsigned and signed 64x64->128 products; `bit-and`, `bit-or`, `bit-xor`, and unary `bit-not` / `neg` are 64-bit bitwise and two's-complement operations; `shl`, `shr` (logical), and `sar` (arithmetic) are 64-bit shifts with the count masked modulo 64 (`0..63`); `(ctz x)` and `(clz x)` count trailing/leading zero bits (`64` for `0`, using baseline x86-64 `bsf`/`bsr` with no `TZCNT`/`LZCNT` required); `(bswap64 x)` reverses byte order; `(popcnt x)` counts set bits (`0..64`, requiring CPUID `POPCNT` on x86-64 and enabled FP/SIMD on AArch64, so it is normal-context only and not ISR-safe); `(popcnt-swar x)` computes the same 64-bit Hamming weight branchlessly using pure integer ALU operations with zero CPUID `POPCNT` and zero FP/SIMD usage (100% ISR-safe on both x86-64 and AArch64); signed comparisons (`=`, `!=`, `<`, `<=`, `>`, `>=`), unsigned comparisons (`u<`, `u<=`, `u>`, `u>=`), and short-circuit boolean connectives (`and`, `or`, `not`) produce `bool`. An `i64` literal must fit in 64 signed bits. Conditions are boolean expressions, not integer truthiness. Identifiers are nonempty symbols other than `nil` and `t`; the `xa-s-` prefix is reserved for generated names.
- `(len bytes)` reads the supplied length. `(at bytes i)` checks `0 <= i < len` and zero-extends the byte to `i64`. `(load-u16 bytes i)`, `(load-u32 bytes i)`, and `(load-u64 bytes i)` read unaligned little-endian 2-, 4-, and 8-byte words (`load-u16`/`load-u32` zero-extend to `i64`; `load-u64` returns a raw `i64` bit pattern), each checking `len >= w` and `0 <= i <= len - w` without wraparound. `(at-unchecked bytes i)` omits the check and is only for code that already establishes the bound. `(put! dst i val)`, `(put-u16! dst i val)`, `(put-u32! dst i val)`, and `(put-u64! dst i val)` require a `(slice u8 mut)` parameter, check the `w`-byte index range, and for sub-64-bit widths check `0 <= val < 2^(8*w)` before storing; read-only `(slice u8)` parameters reject all `put*!` forms at expansion time.
- Failed access checks trap with `bounds`, including attempts to access a slice with a negative length. For `at`, `load-u16`/`u32`/`u64`, `put*!`, and struct `field-get`/`field-put!`, the expander tracks difference-constraint bounds facts across `if`, `and`/`or`, `let`/`let*`, `set!`, and `while` invariants (including `(sizeof S)`, `(offsetof S f)`, and `sar`-scaled entry-count bounds such as `(< slot 0) (>= slot (sar (len table) 5))` for overflow-free struct/PTE indexing) and automatically elides proven lower and/or upper index checks while retaining sub-64-bit `put*!` value checks. Successful checked accesses can establish bounds for later accesses, and common non-wrapping index arithmetic can establish nonnegativity. The caller must provide a valid buffer of at least the claimed length and keep it alive for the entire call. Bounds checks cannot validate an arbitrary address or prevent a dangling borrow.
- Multi-leaf modules expanded via [`xa-air-rt-s-expand-mod`](../src/xa_air_rt_expand.aln) add fixed-layout plain-data structs over normal-memory slices (`(struct-layout [:packed] Name (field u8|u16|u32|u64|i64) ...)`, `sizeof <= 65536`, `(sizeof Name)`, `(offsetof Name field)`, `(field-get Name field slice base-off)`, `(field-put! Name field mut-slice base-off val)` checking `base-off` against `offset + width` before adding `offset`) and acyclic non-GC leaf calls (`(call-leaf callee args...)` capped at 6 flattened ABI words, permitting `(slice u8 mut) -> (slice u8)` narrowing, rejecting direct/mutual recursion cycles, reserved prefixes, and same-variable double-`mut` passes, and lowering to `call.rt` with `(nogc t)` and zero MIR safepoints on both x86-64 and AArch64; see [`tests/run_alien_s_os_selftest.aln`](../tests/run_alien_s_os_selftest.aln); [`tests/run_alien_s_s1_fuzz.aln`](../tests/run_alien_s_s1_fuzz.aln) differentially fuzzes every S1 form, trap boundary and bounds-check elision on both targets against a C reference, and [`tests/run_alien_s_s2_p1c_fuzz.aln`](../tests/run_alien_s_s2_p1c_fuzz.aln) does the same for 2,048 generated leaves aimed at checked MMIO, I/O fences across call-leaf chains, loop versioning and hoisting, read-modify-write, proven-nonzero `tzcnt` and eager conditions). No allocation, tagged values, raw pointer casts, or inline assembly are permitted in this typed subset; every routine remains a `noguard` leaf with no GC safepoint on the normal path. Module leaves use a raw, single-result ABI (`no-tc`) and do not update Alien's multiple-value thread state. Standalone runtime leaves retain the runtime ABI. The runtime's lower-level Alien-S v2 `routine` forms handle allocation, tag operations, and target-specific intrinsics.
- Leaf code generation: a checked field access with a variable base forms `ptr + base` once and folds the field offset into the memory operand (the address is reused along the guard chain that dominates it); an in-range literal stored to a narrow field needs no value guard; and an index proven nonnegative with a small upper bound needs only the single guard `len < idx + width`. On x86-64, [`xa-be-x64-leaf-call-p`](../src/xa_be_x64_api_b.aln) treats a `call-leaf` site as a call-graph edge, so callers of no-heap-regs leaves also unlock `r12`/`r13`. A leaf compiled earlier in the same module records the caller-saved registers its final code can write ([`xa-be-x64-ipra-ir-mask`](../src/xa_be_x64_api_b.aln)). Later calls to it then clobber only those registers, its argument registers, `rax`, and the flags. Any unaudited instruction, FP/SIMD write, or unknown call target falls back to the full caller-saved set. Leaves called from inside the module start on a 32-byte boundary (`align32`): a small hot leaf starting at 48 mod 64 starves the front end.
- Loops and conditions: an outermost `while` whose remaining guards would disappear if a slice length were known to be nonnegative is versioned as `(if (< len 0) slow fast)`. The slow copy keeps every guard (a negative length still traps on access), and the fast copy runs with the extra fact, so no check is weakened. Loop-invariant `+ - * shl shr sar xor` terms of a loop test are computed once before the loop, and `and` conjuncts the bounds facts already prove (such as `(>= off 0)` for an index that only grows from 0) are dropped from `if` and `while` tests. `(if c (return a)) (return b)` with literal results, and `(if c a b)` with one literal 0 and the other 1 or a power of two, evaluate c eagerly as 0/1 bits (`zext` of each comparison combined with bitwise `and`/`or`, De Morgan for negation) when c has at most four comparisons of literals, locals or one total ALU operation on them (no slice access or call), so the result has no branch.

## Checked MMIO and hardware fences

On x86-64 and AArch64, typed leaves can access a caller-supplied device mapping through a byte slice. Use these explicit MMIO operations, not the normal-memory `at`, `load-u*`, `put*!`, or struct field operations:

- **`(mmio-load-u8 regs off)`:** Zero-extended `i64` (`0..255`, 1-byte access)
- **`(mmio-load-u16 regs off)`:** Zero-extended `i64` (`0..65535`, 2-byte aligned)
- **`(mmio-load-u32 regs off)`:** Zero-extended `i64` (`0..4294967295`, 4-byte aligned)
- **`(mmio-load-u64 regs off)`:** Raw `i64` bit pattern (8-byte aligned)
- **`(mmio-put-u8! regs off val)`:** Store unsigned `0..255` (1-byte volatile store)
- **`(mmio-put-u16! regs off val)`:** Store unsigned `0..65535` (2-byte aligned volatile store)
- **`(mmio-put-u32! regs off val)`:** Store unsigned `0..4294967295` (4-byte aligned volatile store)
- **`(mmio-put-u64! regs off val)`:** Store any `i64` bit pattern (8-byte aligned volatile store)

Loads accept `(slice u8)` or `(slice u8 mut)`; writes require `(slice u8 mut)`. Offsets and lengths are **bytes**. Both the mapping base and `off` must be multiples of the register width, and `len >= width` and `0 <= off <= len - width` must hold. Misalignment, an out-of-range offset, or an out-of-range `u32` value traps with `bounds` before that register is touched. For example, offset 4 is aligned for a 32-bit register but not a 64-bit register. A valid access emits one little-endian, exact-width volatile operation (`l.load.vol` or `l.store.vol`), even if its result is ignored or the same register was just accessed. The compiler cannot merge, eliminate, or hoist the access. Volatility does not itself provide hardware ordering or make an access an atomic read-modify-write.

- **`(fence-acq)`:**
  - **x86-64:** `lfence`
  - **AArch64:** `dmb oshld`
- **`(fence-rel)`:**
  - **x86-64:** `sfence`
  - **AArch64:** `dmb osh`
- **`(fence-seq)`:**
  - **x86-64:** `mfence`
  - **AArch64:** `dsb sy`

These are hardware and compiler barriers. Use acquire after a device read before consuming data and release to order publication stores before a notification store. On x86-64, `fence-rel` (`sfence`) orders stores only, including write-combining stores. Regular write-back loads already stay ordered before later stores under x86-64 TSO; `sfence` itself does not order loads. Use `fence-seq` (`mfence`) when the protocol needs a full load/store barrier, for example with earlier loads from write-combining memory. On AArch64, `dmb oshld` orders prior loads and `dmb osh` orders prior loads and stores at Outer Shareable scope. Use `dsb sy` for Full System scope or when the core must wait for prior memory accesses to complete.

No fence configures memory attributes, performs cache maintenance, or substitutes for a device-specific readback. The caller must supply a live device mapping with suitable memory attributes and use only widths and directions the device supports. The checked path is `noguard`, allocation-free and has no GC safepoints. `call-leaf` carries synchronization effects only for callees that perform MMIO or fences directly or through another leaf.

```lisp
(def notify-queue ((regs (slice u8 mut)) (queue i64)) -> i64
  (fence-rel)
  (mmio-put-u32! regs 80 queue) ;; virtio-mmio QueueNotify register, byte offset 0x50
  (return 0))
```

## Checked 64-bit Atomic Slice Operations and ISR Leaves

Typed Alien-S S2 adds checked, naturally 8-byte-aligned 64-bit atomic operations over byte slices on x86-64 and AArch64:

- `(atomic-load-acq-u64 s off)` -> `(slice u8)` or `(slice u8 mut)`: acquire 64-bit load (`mov` + compiler barrier on x86-64 TSO; `ldar` on AArch64).
- `(atomic-store-rel-u64! s off val)` -> `(slice u8 mut)`: release 64-bit store (`mov` + compiler barrier on x86-64 TSO; `stlr` on AArch64).
- `(atomic-cas-u64! s off expected desired)` -> `(slice u8 mut)`: seq-cst compare-and-swap returning the previous 64-bit word (`lock cmpxchg` on x86-64; baseline ARMv8.0 `ldaxr`/`stlxr` retry loop on AArch64).
- `(atomic-xadd-u64! s off delta)` -> `(slice u8 mut)`: seq-cst atomic fetch-add returning the previous 64-bit word (`lock xadd` on x86-64; baseline ARMv8.0 `ldaxr`/`add`/`stlxr` retry loop on AArch64).

Every atomic slice operation checks that both the slice base and `off` are 8-byte aligned and that `len >= 8` and `0 <= off <= len - 8`, trapping with `bounds` fail-closed on misalignment or OOB; a literal or constant-folded misaligned `off` compiles and traps the same way (an unproven access uses a computed `base + off` address). Proven difference-constraint bounds and 8-byte alignment facts are reused across subsequent accesses. All four operations carry synchronization effects (propagated transitively across `call-leaf`), remain `noguard` with zero GC safepoints, and retain `rt_prim_oob` in the shaker.

Interrupt-safe leaves declare `(attrs isr)` directly after `-> i64`:

```lisp
(def irq_tick ((counters (slice u8 mut)) (mask i64)) -> i64 (attrs isr)
  (let ((bits i64 (popcnt-swar mask)))
    (return (atomic-xadd-u64! counters 0 bits))))
```

- At expansion time, `(attrs isr)` leaves statically reject non-ISR-safe `(popcnt x)` (use `(popcnt-swar x)`) and reject `call-leaf` calls to non-`isr` leaves.
- On the normal, non-trapping path on both x86-64 and AArch64, `(attrs isr)` leaves emit zero red-zone dependency, preserve all clobbered general-purpose registers (every GPR except the return register `rax`/`x0`, never touching platform register `x18` on AArch64), and use only integer ALU instructions (zero FP/SIMD on the normal path; bounds or alignment traps still transfer to the non-returning `rt_prim_oob` runtime trap).
- Verified on x86-64 and AArch64 (`qemu-aarch64`) by [`tests/run_alien_s_s2_atomics_test.aln`](../tests/run_alien_s_s2_atomics_test.aln), covering alignment/OOB traps, 4-thread spinlock/xadd contention, GPR preservation, `popcnt-swar` parity, disassembly hygiene, and `alien-ir-verify --strict-unpriv`.

## Privileged and ISA Intrinsics (D4a)

Typed Alien-S provides architecture-gated privileged and hardware ISA intrinsics for freestanding OS kernels and hardware abstraction layers. Every intrinsic lowers to the single privileged AIR-L opcode `l.isa` (`eff = read|write|sync`, `flags = mem-ordered|volatile|privileged`, zero GC safepoints), propagates synchronization effects across `call-leaf`, is excluded from constant loop unrolling, and fails closed on non-privileged AIR modules, wrong-architecture targets, and `wasm32`.

Multi-result intrinsics are bound with `(let-mv ((name1 i64) ...) <mv-intrinsic> body...)`, binding all outputs in parallel as `i64` locals.

### x86-64 Intrinsics

- **Port I/O** (`port` in `dx`, low 16 bits; reads zero-extend to `i64`):
  - `(x64-in8 port)` -> `i64` (`in al, dx`), `(x64-in16 port)` -> `i64` (`in ax, dx`), `(x64-in32 port)` -> `i64` (`in eax, dx`).
  - `(x64-out8! port val)` (`out dx, al`), `(x64-out16! port val)` (`out dx, ax`), `(x64-out32! port val)` (`out dx, eax`).
- **Model-Specific Registers**:
  - `(x64-rdmsr msr)` -> `i64` (`rdmsr`, returning `(edx << 32) | eax`).
  - `(x64-wrmsr! msr val)` (`wrmsr`, writing `eax = low32(val)`, `edx = high32(val)`).
- **Timestamp Counter & Halt**:
  - `(x64-rdtsc)` -> `i64` (`rdtsc`, returning `(edx << 32) | eax`).
  - `(x64-hlt)` (`hlt`).
- **CPUID** (preserves caller `rbx`):
  - `(let-mv ((eax i64) (ebx i64) (ecx i64) (edx i64)) (x64-cpuid leaf subleaf) ...)` (all four outputs zero-extended 32-bit values).
- **Hardware RNG with Carry Flag**:
  - `(let-mv ((val i64) (ok i64)) (x64-rdrand) ...)` and `(let-mv ((val i64) (ok i64)) (x64-rdseed) ...)`: `ok` is `1` when `CF = 1` (valid entropy) and `0` when `CF = 0` (retry required; `val` is guaranteed `0` when `ok = 0`).

### AArch64 Intrinsics

- **Allowlisted System Registers** (`(a64-mrs REG)` -> `i64` and `(a64-msr! REG val)`): compile-time and AIR-verifier fail-closed allowlist (case-insensitive symbol/name matching; any unlisted register or invalid read/write direction is rejected):
  - **Read-only (`mrs` only)**: `CNTVCT_EL0`, `CNTFRQ_EL0`, `MPIDR_EL1`, `ID_AA64ISAR0_EL1`, `RNDR`, `RNDRRS`, `ICC_IAR0_EL1`, `ICC_IAR1_EL1`, `ICC_HPPIR0_EL1`, `ICC_HPPIR1_EL1`, `ICC_RPR_EL1`.
  - **Write-only (`msr` only)**: `ICC_EOIR0_EL1`, `ICC_EOIR1_EL1`, `ICC_DIR_EL1`, `ICC_SGI1R_EL1`, `ICC_ASGI1R_EL1`, `ICC_SGI0R_EL1`.
  - **Read-write (`mrs` and `msr`)**: `CNTV_CTL_EL0`, `CNTV_CVAL_EL0`, `CNTV_TVAL_EL0`, `ICC_PMR_EL1`, `ICC_BPR0_EL1`, `ICC_BPR1_EL1`, `ICC_CTLR_EL1`, `ICC_SRE_EL1`, `ICC_IGRPEN0_EL1`, `ICC_IGRPEN1_EL1`.
- **Hardware RNG with Validity Flag**:
  - `(let-mv ((val i64) (ok i64)) (a64-rndr) ...)` and `(let-mv ((val i64) (ok i64)) (a64-rndrrs) ...)`: reads `RNDR`/`RNDRRS` and sets `ok = 1` when `Z = 0` (valid) or `ok = 0` when `Z = 1` (`val = 0`).
- **Hypervisor and Secure Monitor Calls (SMCCC `x0..x3` -> `x0..x3`)**:
  - `(let-mv ((r0 i64) (r1 i64) (r2 i64) (r3 i64)) (a64-hvc0 a0 a1 a2 a3) ...)` (`hvc #0`).
  - `(let-mv ((r0 i64) (r1 i64) (r2 i64) (r3 i64)) (a64-smc0 a0 a1 a2 a3) ...)` (`smc #0`).
- **Wait, Cache Maintenance by VA, and Explicit Barriers**:
  - `(a64-wfi)` (`wfi`).
  - `(a64-dc-cvac addr)` (`dc cvac`), `(a64-dc-civac addr)` (`dc civac`), `(a64-dc-ivac addr)` (`dc ivac`), `(a64-ic-ivau addr)` (`ic ivau`).
  - `(a64-dsb-sy)` (`dsb sy`), `(a64-dsb-ish)` (`dsb ish`), `(a64-dsb-ishst)` (`dsb ishst`), `(a64-isb)` (`isb`).

Verified on x86-64 and AArch64 (`qemu-aarch64`) by [`tests/run_alien_s_s2_mmio_test.aln`](../tests/run_alien_s_s2_mmio_test.aln).

## How Alien builds with it

```text
Alien source → AIR-H ─── legalize ──┐
                                    ├─ AIR-L → register allocation / ASM → ELF
Typed Alien-S → runtime `routine` ──┘
```

[`xa-air-rt-s-expand`](../src/xa_air_rt_expand.aln#L2189) converts the quoted typed body to the existing portable runtime DSL, enforcing the surface subset and splitting slice parameters into ABI words. The normal runtime lowerer produces AIR-L; the existing x86-64 and AArch64 backends then select instructions and allocate registers. There is no second backend, and no requirement to produce or reparse Alien-S text while compiling ordinary Alien. Keeping the paths separate also keeps Alien's GC, boxing, and effect semantics out of typed leaf routines.

Typed Alien-S runtime leaves:

- [`src/xa_air_rt_w1_data.aln`](../src/xa_air_rt_w1_data.aln): [`rt_w1d_cmp_bytes`](../src/xa_air_rt_w1_data_hamt_a.aln#L25) (unsigned lexicographic byte comparator for `map-keys` strings, symbols via [`rt_w1d_cmp_str`](../src/xa_air_rt_w1_data_hamt_b.aln#L1758), and slices), [`rt_w1d_eq_bytes_raw`](../src/xa_air_rt_w1_data_hamt_a.aln#L76) (shared across [`rt_w1d_slice_eq_range`](../src/xa_air_rt_w1_data_hamt_b.aln#L2459), [`rt_b_slice_eq`](../src/xa_air_rt_w1_data_str.aln#L142), [`rt_str_range_eq`](../src/xa_air_rt_w1_data_str.aln#L253), and [`rt_b_string_eq_at`](../src/xa_air_rt_w1_data_str.aln#L388)), and [`rt_w1d_find_byte_raw`](../src/xa_air_rt_w1_data_pvec.aln#L24) (called by [`rt_b_u8_vec_find`](../src/xa_air_rt_w1_data_pvec.aln#L2162)).
- [`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln): [`rt_w1n_scan_dec_exp`](../src/xa_air_rt_w1_num.aln#L215) (shared by [`rt_el_scan`](../src/xa_air_rt_w1_num.aln#L1320) and [`rt_f64_parse_exact`](../src/xa_air_rt_w1_num.aln#L1518)).

[`rt_w1n_parse_fixnum_fast`](../src/xa_air_rt_w1_num.aln#L175) (shared by [`rt_cstr_to_num`](../src/xa_air_rt_w1_num_big.aln#L1450) and [`rt_b_string_to_number`](../src/xa_air_rt_w1_num_big.aln#L1471)) is a hand-tuned Alien-S v2 `routine` that scans a bounded `(buf, n)` byte span with raw loads, so it is outside the typed subset. [`tests/run_alien_s_num_selftest.aln`](../tests/run_alien_s_num_selftest.aln) checks both numeric leaves for AIR validity, `noguard`, no GC/caps/`val`, and native x86-64/AArch64 results.

On x86-64, all runtime routines (including these Typed Alien-S leaves) are preassembled into the generated template shards read by [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) (regenerate them with `make templates` after changing them, and check them with `make templates-check`); on AArch64 (`--target aarch64-linux`), runtime lowering runs as part of compilation.

## Verification Coverage (Layer-0 & KVM Microkernels)

Typed Alien-S Layer-0 OS modules are verified across both execution and machine-IR gates:

- **Layer-0 self-test** ([`tests/run_alien_s_os_selftest.aln`](../tests/run_alien_s_os_selftest.aln)): executes `os_kernel_e2e`, `os_hardening_e2e` (overflow-free `sar` bounds, branchless forged `-1`/zero/negative epoch rejection, monotonic `obj_init` non-resurrection, and 32-bit modular IPC ring wraparound/corruption rejection), and trap-boundary probes on x86-64 and AArch64 (`qemu-aarch64`), and verifies **31/31** x86-64 and **31/31** AArch64 functions (19 kernel + 11 p1c + 1 bounded) under `build/alien-ir-verify --strict-unpriv`.
- **KVM microkernel leaf suites under `alien-ir-verify --strict-unpriv`**:
  - **K1 Ring-0 syscall microkernel** ([`bench/alien_os/kvm/README.md`](../bench/alien_os/kvm/README.md)): **28/28** x86-64 and **28/28** AArch64 wired directly into `kvm_build.aln` and `tests/run_os_kvm_test.aln`.
  - **K4 1,000-domain density KVM** ([`bench/alien_os/density/README.md`](../bench/alien_os/density/README.md)): **9/9** x86-64 and **9/9** AArch64 wired directly into `kvm_build.aln` and `run_density_bench.aln` (including RAM-bounded `sar`-BCE `k4_write_pte`).
  - **SMP + VirtIO-Net guest** ([`docs/ALIEN-OS-SMP-NET.md`](ALIEN-OS-SMP-NET.md)): **45/45** x86-64 and **45/45** AArch64 verified with zero stubbing.

Next: first-class freestanding bare-metal compiler targets (`x86_64-none` / `aarch64-none`) and direct Lean 4 extraction for Typed Alien-S modules (see [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md), [`docs/ALIEN-OS-BOOT.md`](ALIEN-OS-BOOT.md), and [`docs/ALIEN-OS-FORMAL.md`](ALIEN-OS-FORMAL.md)).
