# Typed Alien-S Phase 3, S3-8: OS Kernel, Hardware Bring-Up, and Audio/DSP Unlockers

Status: draft v4 (pending final review).

## 1. At a Glance

- **Goal:** give Typed Alien-S (`.als`) the last compiler and MIR-verifier primitives that the remaining convertible C
  and assembly in [`examples/alien_os/`](../../../examples/alien_os/README.md) and `ext/audio_rt/` needs.
- **Result for AlienOS:** all 12 assembly files (`1,480` lines), both remaining kernel and service C units (`109`
  lines), and the 11 `.inc` files they include (`2,355` lines) become deletable. What stays is 4 benchmark-baseline
  files (`1,106` lines).
- **Result for audio:** 21 of 35 files (`3,776` of `6,886` lines) become deletable. Another 12 also need Typed Alien-S
  objects for Windows x64, which is outside this design. Two stay C.
- **Cost ceiling:** 11 new x86-64 opcodes (`478..488`), 11 new AArch64 mnemonics, 0 new Wasm32 opcodes, and `+0 B` for
  every program that does not use a new form.
- **Safety stance:** every privileged form needs `--allow-priv-isa` on both the compiler and `alien-ir-verify`. Entry
  and exit code is a fixed template that the verifier matches byte for byte or instruction for instruction. There is
  no inline assembly and no general 16-bit or 32-bit code generator.
- **Two findings that shape the design:**
  - The PCM conversions in S3-8e delete no C in `ext/audio_rt/`, because no file there converts between `i16` and
    `f32`. Their value is speed: the scalar leaf they replace is about `19x` slower (Section 7.3).
  - Truncating `f32` to `i16` is possible with no new opcode, but takes `2.3x` as long as `cvttps2dq` / `vcvttps2dq`,
    so this design spends those opcodes (along with baseline SSE2 `punpcklwd`/`punpckhwd` and VEX `vpackssdw` so every
    SSE2 and AVX2 lowering is exact and penalty-free).

The sub-waves are:

- **S3-8a:** array fields, field alignment, relocated pointer tables, and externally defined objects.
- **S3-8b:** writable and context-switching `hw-isr`, `SYSCALL` entry, and AArch64 `SVC`/`ERET` entry.
- **S3-8c:** stackless entry, stack pivots, segment reload, Ring-0 context resume, and 16/32-bit x86 boot stubs.
- **S3-8d:** FPU, SSE/AVX, and NEON state transfer without `CPUID` on the hot path.
- **S3-8e:** native vector PCM conversions.
- **S3-8f:** the shared budget, module map, proof obligations, landing order, and deletion inventory (Sections 8 to
  12).

## 2. Scope and Grounding

This design extends [`alien-s-phase3-zero-c.md`](alien-s-phase3-zero-c.md). That document leaves first-stack setup,
stack pivots, far segment reloads, frame-rewriting trap entry, `SYSCALL` entry, and real-mode stubs outside its
boundary as retained assembly. S3-8 moves that boundary.

### 2.1 Contracts It Builds On

Landed on `main`:

- **S3-2 (landed):** `static-buf`, `static-data`, `static-i64`, `static-u32`, and compiler-owned private static words.
- **S3-6 (landed):** `(attrs hw-isr)`, `(attrs fpu-state-transfer)`, `x64-iretq-enter!`, `x64-sysretq-enter!`,
  control-register and EL1 system-register intrinsics, and multi-segment `--out-elf`.
- **S3-7 (landed):** sub-word atomics and explicit C11 memory orders.

Pending prerequisite waves (not yet on `main`; S3-8 sub-waves depend on them as listed in Section 11):

- **S3-1 (pending wave):** `alloca-fixed`, `:borrowed` parameters, struct pointers, `leaf-addr`, `extern-c`, and
  `call-fn-ptr`.
- **S3-3b (pending wave):** portable `v128` lane operations (x86-64 opcodes `447..454`).
- **S3-3 (pending wave):** wide SIMD, `isa-dispatch`, `with-fp-ctrl`, and `--allow-isa` (x86-64 opcodes `455..477`,
  ending in `stmxcsr` and `ldmxcsr`).
- **Flat EL1 support (pending wave):** `CPACR_EL1`, `VBAR_EL1`, `CurrentEL`, `def-reset-entry`, and `def-el1-vectors`.

### 2.2 What the Remaining Files Need

Each blocker below comes from a file in the repository, and most are stated in that file's own comments.

- **Frame rewriting:** [`smp_entry.S`](../../../examples/alien_os/smp_net_x64/smp_entry.S) replaces the whole
  22-quadword trap frame, including `CS`, and decides `SWAPGS` separately on entry and exit.
- **Page-table switch in a trap:** [`desktop_hw_entry.S`](../../../examples/alien_os/desktop_hw/desktop_hw_entry.S)
  reloads `CR3`, `DS`, and `ES` on every Ring-3 entry and exit.
- **`SYSCALL` entry:** [`user_entry.S`](../../../examples/alien_os/boot_x64/ring3/user_entry.S) switches to a per-CPU
  stack before any register is free.
- **Resume a saved kernel context:** `desktop_hw_entry.S` and `user_entry.S` enter Ring 3 and later return to the
  caller of that entry from inside a trap.
- **First stack and scrub:** [`stage1_kvm_entry.S`](../../../examples/alien_os/boot_stage1/stage1_kvm_entry.S) sets
  the first stack, clears `.bss`, then moves to the kernel stack, wipes Stage-1 memory, and clears registers.
- **32-bit and 16-bit code:** `smp_entry.S` and [`boot_entry.S`](../../../examples/alien_os/boot_x64/boot_entry.S)
  hold PVH and Multiboot2 entries. `smp_entry.S` also holds the application-processor (AP) startup stub.
- **AArch64 exception entry:** [`entry_a64.S`](../../../examples/alien_os/unified_a64/entry_a64.S) needs a full EL0
  frame, `ERET`, a high-half jump with no data access, and a user copy that survives a fault.
- **Array fields:** [`adsp_auv3_abi.aln`](../../../ext/audio_rt/apple/adsp_auv3_abi.aln) and
  [`adsp_auv3_lifecycle_leaf_s.als`](../../../ext/audio_rt/apple/adsp_auv3_lifecycle_leaf_s.als) (replacing the removed `adsp_auv3.h`),
  [`adsp_clap_adapter.c`](../../../ext/audio_rt/clap/adsp_clap_adapter.c), and the capstone kernel structs in
  [`kabi_kernel.aln`](../../../examples/alien_os/unified_x64/kabi_kernel.aln).
- **Field alignment:** [`adsp_fifo_leaf_s.als`](../../../ext/audio_rt/native/adsp_fifo_leaf_s.als) puts two indices on separate 128-byte
  lines.
- **Pointer tables:** [`kcapstone.c`](../../../examples/alien_os/unified_x64/kcapstone.c) and `smp_entry.S` define
  constant tables of code and data addresses, which need relocations.

### 2.3 Hand-Encoded Alien Sources

[`x64_entry_emit.aln`](../../../examples/alien_os/unified_x64/x64_entry_emit.aln) already produces the unified
kernel's entry code without an assembler, by writing instruction bytes from Alien. It counts as Alien source, so it is
not a deletion target. S3-8b to S3-8d let most of it move to `.als`, where the verifier can check it. That move is
optional follow-up work and no gate here depends on it.

### 2.4 Non-Goals

- Typed Alien-S objects for Windows x64 (Section 12.3 lists the files that wait for them).
- Defining C-variadic functions or using `va_list`.
- `XSETBV`, `STAC`, nested interrupts, and `SWAPGS` decisions made without the saved `CS`.
- Returning from NMI, double-fault, or machine-check handlers (vectors `2`, `8`, `18`), or returning to interrupted
  Ring-0 code from `#DB` (vector `1`). Those entries are fatal (or, for Ring-0 `#DB` on a `SYSCALL`-entry trap, unwind
  only via `kctx-resume!`).
- A general inline-assembly form, or general 16-bit and 32-bit code generation.

## 3. S3-8a: Array Fields and Linked Data

### 3.1 Declaration

```lisp
;; The voice block that adsp_auv3.h declares: 792 bytes, 8-byte aligned.
(struct-layout AuVoiceBlock
  (active_voice_mask u64)            ; @0
  (pending_note_off_mask u64)        ; @8
  (voice_key (array i16 64))         ; @16
  (voice_ch  (array i16 64))         ; @144
  (voice_age (array u64 64))         ; @272
  (age_counter u64))                 ; @784

;; The single-producer ring header of adsp_fifo.h: 384 bytes, 128-byte aligned.
(struct-layout SpscFifo
  (buf (ptr f32 mut)) (cap_frames u32) (chans u32) (mask u32)
  (wr_idx u32 :align 128)            ; @128
  (rd_idx u32 :align 128))           ; @256
```

- **`(field (array T N))`:** `T` is any scalar field type, `c-ptr`, a typed pointer, a `c-fn`, or a struct declared
  earlier. `N` is a compile-time integer with `1 <= N <= 16777216`. An array of arrays is rejected; wrap the inner
  array in a struct.
- **`(field T :align A)`:** `A` is a power of two in `1..4096` and may only raise the natural alignment. It is
  rejected in `:packed` layouts.
- **Layout rules match C:**
  - The stride is `sizeof(T)`, including the tail padding of a nested struct.
  - The field alignment is `alignof(T)`, or `1` in a `:packed` layout.
  - The struct alignment is the largest field alignment, and the size is rounded up to it.
  - Sizes are computed in arbitrary-precision integers before the limit check, so no product can wrap.
- **Size limit:** the limit rises from `65,536` bytes to `16 MiB`. `adsp_auv3_active_ctx` is `83,344` bytes, and the
  kernel's Stage-1 workspace is `398,248` bytes. The per-leaf stack limit stays `65,536` bytes, so large layouts live
  in caller memory or static storage.
- **Queries:** `sizeof` and `offsetof` work as before. `(alignof S)`, `(countof S f)`, and `(elem-sizeof S f)` are new
  and fold to constants.

### 3.2 Element Access

- **`(field-at S f src off idx)`** and **`(field-at-put! S f dst off idx val)`:** `src` is a byte slice.
- **`(field-at S f p idx)`** and **`(field-at-put! S f p idx val)`:** `p` is a non-null `(ptr S [mut])`.
- **`(field-slice name S f src off)`:** binds the whole array as a borrowed subslice.
  - `u8` arrays give `(slice u8 [mut])`. `f32` and `f64` arrays give typed slices and need `--allow-fp-simd`.
  - Other element types use `field-at`, or `slice-sub` when raw bytes are enough.
- **Atomics:** the S3-7 slice forms work at `(+ (offsetof S f) (* idx w))`. No new atomic form is added.

Rules:

- **Two independent checks.** An access traps unless `0 <= idx < N` and the whole array lies in the slice: `0 <= off
  <= len - (offsetof(S, f) + N * stride)`, after checking that `len` is at least that extent.
  - Checking the whole array, not one element, makes the slice check loop-invariant, so it is done once.
  - The index check stops an overrun into the next field, which a slice check alone would accept.
- **No wraparound:** `idx` is below `N` before it is scaled, and `N * stride` is at most `16 MiB`.
- **Value rules** match `field-get` and `field-put!`: sub-word loads extend by signedness, and out-of-range narrow
  stores trap. Direct access to an `f32` or `f64` element uses its IEEE bits, as S3-1 does for scalar fields.
- **Typed pointer and callback elements** (`(array (ptr T [mut]) N)`, `(array (c-fn ...) N)`) read back as their
  own typed value through a `(ptr S [mut])` (no `i64` cast; `(call-fn-ptr (field-at S f p i) ...)` infers its
  callback signature like a plain `c-fn` `field-get`) and store a value of that type (the constant `0` stores
  null; a `(ptr void mut)` element also takes any `i64` address word, like a single `(ptr void mut)` field; a
  `c-ptr` element through a struct pointer takes an `i64` word or a `c-ptr` / `(ptr void mut)` value and
  refuses a typed pointer such as `(ptr u8 mut)`, just like a single `c-ptr` field -- only raw bytes take any
  pointer value, by its address word). Bare `(array c-fn N)` is intentionally stricter than a single bare
  `c-fn` field: every accessor refuses a bare array element (`field-at` and `field-at-put!`, in both
  struct-pointer and raw-bytes forms, with the opaque-address diagnostic), whereas a single bare `c-fn` field
  reads as a number where an `i64` is expected and takes an `i64` through raw bytes.
  Through raw bytes an `i64` address word stores into any signature-bearing or typed element, exactly like single-field
  `field-put!`; a typed non-void or callback value through raw bytes is rejected (a `(ptr void mut)` or `c-ptr` element takes pointer values by address word there, exactly like single-field `field-put!`). Slice reads of signature-bearing `c-fn`,
  non-void pointer, and read-only `(ptr void)` elements stay rejected (raw bytes cannot forge them).
  `(field-at ...)` does yield an `i64` number for `(ptr void mut)` and `c-ptr` elements; a typed non-void
  pointer never yields a number directly, so take `ptr-addr` explicitly for an address word (or test for null with `ptr-null?`, which yields `bool`, not a number).
- **Struct elements** cannot be loaded or stored whole. Combine `(elem-sizeof S f)` with an accessor of the inner
  layout.
- **Constant indices** out of range are compile errors.

### 3.3 Header and Signature Output

- `--emit-struct-defs` writes `T name[N];`, `_Alignas(A)` for C11, `alignas(A)` for C++, and the existing size and
  offset assertions. A C99 build of a layout with `:align` uses the compiler's `aligned` attribute.
- **Signature hashing:** an `xa_leafsig_*` companion covers parameter kinds. Once a leaf can take `(ptr S)`, two
  modules could agree on the name `S` and disagree on its layout. S3-8a closes that gap:
  - Every `(ptr S)` token in a signature carries the first 16 hex digits of the SHA-256 of the layout of `S`.
  - The hashed text lists packing, size, alignment, and each field's name, offset, type, and count, in order.
  - A nested struct contributes its own digest. A pointer inside a field contributes only the pointee's name, which
    keeps self-referential layouts finite.
  - Digests are computed once per struct, so the pass is linear in the number of fields.
  - Signatures without struct pointers keep their current bytes.

### 3.4 Relocated Pointer Tables

`(const-ptr-table Name (ref ...))` emits a read-only table of 64-bit words. It is available on x86-64 and AArch64.

- Each `ref` is one of:
  - an integer or `null`;
  - `(isr-addr f)`, or `(leaf-addr f)` under its existing permission;
  - `(static-addr s [off])`, `(const-addr t)`, `(blob-addr b)`, or `(blob-end b)`;
  - `(link-addr s [off])` for an external object of Section 3.5;
  - `(leaf-offset f g [addend])`, the constant distance from leaf `g` to leaf `f`, which needs no relocation.
- Entries use `R_X86_64_64` or `R_AARCH64_ABS64`. `--out-elf` resolves them and leaves no relocation.
- Freestanding targets place the table in `.rodata.ptrs`. Hosted targets use `.data.rel.ro`, so a position-independent
  executable never needs a text relocation.
- `(table-ref t i)` returns a raw word. It is not a pointer and cannot be dereferenced or called.

### 3.5 Externally Defined Objects

The capstone kernel header declares 20 shared objects, such as `doms` and `g_tickets`, that other object files define.

- **`(extern-object name T [:count N] [:align A] [mut])`:** declares an object of `N * sizeof(T)` bytes and binds
  `name` as a borrowed slice of exactly that length.
- **`(link-addr name)`:** returns the address as a `u64` for page-table and descriptor code.
- **`(link-range name lo hi [mut])`:** binds the slice between two linker symbols, such as `__bss_start` and
  `__bss_end`. It traps if `hi < lo`.
- **Permission:** each name must appear in `--allow-extern-object <sym:size:align[:mut],...>`. The verifier takes that
  list from its own command line and never from the source file.
- **Size agreement:** the importer references a hidden companion `xa_dsig_<sym>_<hash>` over size, alignment, layout
  digest, and access, through an unreachable branch that no linker may discard. A definer with a different layout fails to
  link, and so does a `mut` importer of an object exported without `:mut`. Linker-script symbols have no companion; they are
  trusted, and so must be listed explicitly.
- **Mixing statics with separate objects:** a module with static storage may call an `extern-leaf` and pass it a
  static slice only through a `:borrowed` parameter. All other uses stay rejected. Kernel builds that compile their
  leaves into one module do not need this.

### 3.6 Tests

- Compare size, alignment, and every offset with `clang` and `gcc` in C11 and C++20 for `AuVoiceBlock` (`792`),
  `SpscFifo` (`384`), `adsp_os_media_ring` (`15,744`), `dom` (`1,256`), and `s1_ws` (`398,248`).
- Repeat with 4-byte pointers on `wasm32-none`.
- Traps: index `-1`, `N`, and `2^63 - 1`; an offset one byte too large; a short slice; a null pointer.
- Link failures: a changed count, element type, alignment, or field order.
- Forged MIR: a removed index check, a check against `N + 1`, an index overwritten between check and use, and a test
  that removes both the array-access metadata row and the index guard (which must fail on `(ptr S)` for unannotated
  variable-offset access, and must fail on untyped `(slice u8)` unless an enclosing slice-bounds proof covers the raw
  indexed offset).

## 4. S3-8b: Trap, Interrupt, and System-Call Entry

### 4.1 One Trap Frame

Both SMP kernels already use the same 22-quadword frame. S3-8b makes it a predeclared layout, `TrapFrame` (`176`
bytes):

- `r15` to `r8` at `0..56`, then `rbp`, `rdi`, `rsi`, `rdx`, `rcx`, `rbx`, and `rax` at `64..112`;
- `vector` at `120` and `error` at `128`;
- `rip`, `cs`, `rflags`, `rsp`, and `ss` at `136..168`.

The CPU aligns the stack to 16 bytes and pushes 5 words, or 6 with an error code. The stub completes the 22, so the
handler starts with a 16-byte aligned stack.

The handler receives the frame as an ordinary `(slice u8 mut)` of length `176`:

- Every read and write uses `field-get` and `field-put!` with the existing bounds rules.
- A slice cannot be stored or returned, so the frame cannot outlive the trap.
- The handler may pass the frame to other leaves. No new pointer class is needed.

The existing `(attrs hw-isr)` and `(attrs hw-isr-err)` forms keep their frame, their read-only hardware words, and
their exact bytes.

### 4.2 Writable `hw-isr`

```lisp
(def trap_dispatch ((frame (slice u8 mut))) -> i64
  (attrs (hw-isr :sel (8 16 51 43) :gs cs :idle-stack cpu_idle_rsp))
  (if (= (field-get TrapFrame vector frame 0) 48)
    (return (call-leaf sched_step frame)))
  (return (call-leaf fault_step frame (x64-rdcr2))))

;; One stub per returning vector, plus a table of their addresses.
(def-trap-table isr_tbl trap_dispatch (0 3 4 5 6 7 9 10 11 12 13 14 48 64 65 255))

;; Vector 1 (#DB) runs on an IST stack and splits on saved CS: Ring-3 #DB takes SWAPGS; Ring-0 #DB never touches GS or returns to Ring 0.
(def db_dispatch ((frame (slice u8 mut))) -> i64
  (attrs (hw-isr :db-ist :sel (8 16 51 43) :gs cs :idle-stack cpu_idle_rsp))
  (return (call-leaf fault_step frame 0)))

(def-trap-table db_tbl db_dispatch (1))

;; Strictly fatal SWAPGS-window vectors (2=NMI, 8=#DF, 18=#MC) use a separate -> never handler on IST stacks.
(def fatal_dispatch ((frame (slice u8))) -> never
  (attrs (hw-isr :gs none))
  (call-leaf panic_and_halt frame)
  (halt-forever!))

(def-trap-table fatal_tbl fatal_dispatch (2 8 18))
```

When converting `smp_entry.S`, vectors `2`, `8`, and `18` route to the separate `-> never`, `:gs none` fatal handler,
while vector `1` (`#DB`) uses the `:db-ist` split handler below so Ring-3 `#DB` isolates and kills only the offending
domain rather than halting the kernel.

Options of `(attrs (hw-isr ...))`:

- **`:sel (kcs kss ucs uss)`:** the only selectors the exit path accepts. Every handler that can
  return needs it.
- **`:gs cs`:** run `SWAPGS` when the saved `CS` has a nonzero privilege level, on entry and again on exit, each
  followed by `LFENCE` where the two paths join (never elided by optimization). **`:gs none`** never touches `GS`.
  Vectors `2` (NMI), `8` (`#DF`), and `18` (`#MC`) are strictly rejected with `:gs cs` or returning handlers because
  any of them can interrupt Ring 0 across multiple `SWAPGS` windows where saved `CS` alone cannot determine GS state;
  those three vectors must use `-> never` with `:gs none` on dedicated IST stacks.
- **`:db-ist` (vector `1` `#DB` split on an IST stack):** vector `1` is rejected on a plain `:gs cs` handler and
  requires either `-> never` with `:gs none` or `:db-ist` on an IST stack, which splits strictly on `(saved_cs & 3)`:
  - **From Ring 3 (`(saved_cs & 3) == 3`, e.g. user `POPFQ` setting `TF` or `INT1` `0xF1`):** `GS` state is
    unambiguous, so the stub runs the normal `SWAPGS; LFENCE` path and checked return or reschedule, killing only the
    offending user domain (matching `smp_kernel_leaves.aln` line 354 and `guest_aln_user_fault_vec`).
  - **From Ring 0 (`(saved_cs & 3) == 0`):** the stub never touches `GS` and never executes a returning `IRETQ` to
    interrupted Ring-0 code (closing all three `SWAPGS` windows: `SYSCALL` entry, exit `SWAPGS -> SYSRETQ/IRETQ`, and
    `MOV SS; INT n` stub entry). The Ring-0 branch allows only a fatal stop (`halt-forever!`) or `kctx-resume!` (so
    `guest_aln_fault_classify` can retire a user program that traps `#DB` on `SYSCALL` entry).
- **`:cr3 (kernel user)`:** two `static-i64` words. Entry loads the first after saving registers. Exit loads the
  second only when it returns to Ring 3.
- **`:data (kernel user)`:** reload `DS` and `ES` with constant selectors on entry and on a Ring-3 exit.
- **`-> never` as the return type:** no exit code is emitted (Section 5.1). Fatal and non-resuming handlers use it.
- **`:kernel-return idle`** (the default) or **`any`:** which Ring-0 code the exit may resume (Section 4.3).
- **`:idle-stack sym`** (optional with `:kernel-return idle`): names a per-CPU static slot (indexed by verified CPU ID
  or per-CPU `GS`/`TPIDR_EL1` offset) checked against the restored kernel `RSP`/`SP_EL1`. The verifier enforces a
  single-writer init-only rule on `sym`: written only during boot initialization before traps or interrupts are
  enabled, and read-only thereafter.
- **`:allow-user-cli`** (optional, off by default): permits Ring-3 exits with `RFLAGS.IF == 0` for rare diagnostic
  guests. Without it, every Ring-3 exit requires `RFLAGS.IF == 1`.

Entry always clears `DF`. It clears `AC` with `CLAC` under `--smap`, and otherwise with `PUSHFQ`, `AND`, `POPFQ`,
because `CLAC` faults on CPUs without SMAP.

`def-trap-table` emits one short stub per vector. Each pushes a zero where the CPU pushes no error code, pushes the
vector, and jumps to the shared body. Vectors `8`, `10` to `14`, `17`, `21`, `29`, and `30` carry a hardware error
code; the compiler and the verifier each hold that list. An optional `:other` stub reports vector `256`.

**The exit path validates the frame.** A handler may have replaced any word, so the epilogue checks what it is about
to load. For a Ring-3 return it requires all of the following, and otherwise executes `UD2`:

- `cs` and `ss` equal the declared user selectors;
- `rip` and `rsp` are in the canonical low half;
- `rflags` has bit 1 set, has `IF` (bit 9) set unless `:allow-user-cli` is declared, and has `IOPL`, `NT`, `VM`,
  `VIF`, and `VIP` clear.

For a Ring-0 return it requires the kernel selectors, the same reserved-flag rule (`bit 1 == 1`, `IOPL`/`NT`/`VM`/
`VIF`/`VIP` clear), and the `:kernel-return` rule:

- Under `:kernel-return idle`, checking `RIP` alone is not enough because a writable handler could also tamper with
  the saved Ring-0 `RSP` or GPRs. The epilogue accepts only two Ring-0 targets:
  - Resuming inside `(x64-idle-wait!)`: verifies `RIP` lies inside `(x64-idle-wait!)` AND binds the restored Ring-0
    `RSP` either to the declared `:idle-stack sym` slot or -- strictly when the trap originated in Ring 0 (never
    Ring 3) -- to the pre-trap Ring-0 `RSP` saved by the stub, trapping on mismatch. `(x64-idle-wait!)` is modeled as
    clobbering all other GPRs across the interrupt boundary so no caller- or callee-saved local survives in registers
    across an idle wakeup.
  - Entering a declared idle trampoline **`(def-idle-trampoline name ...)`** (Section 5.1, a `stackless -> never`
    trampoline that resets the per-CPU stack and enters the idle loop via `stack-enter!`): requires **`RFLAGS.IF == 0`**
    on the `IRETQ` frame so interrupts remain masked until the idle loop reaches `(x64-idle-wait!)`.
- Under `:kernel-return any`, the handler is trusted with arbitrary Ring-0 `RIP`, `RSP`, and GPR restoration (listed
  explicitly in Section 10's trusted boundary).

This is a deliberate choice over tracking every store to the frame: one fixed check at the exit covers every way a
frame can change, including a bug in a callee. A handler that takes a read-only `(slice u8)` cannot change the frame,
so it has no checks.

### 4.3 Which Code May Run Inside a Trap

- The stub saves every general register, so the handler may call any integer-only leaf in the module. FP and SIMD stay
  banned, with one exception: `(attrs fpu-state-transfer)` leaves, which a context switch needs.
- `extern-c` calls, foreign trap targets, `STI`, and nested interrupts stay banned.
- **Plain statics.** S3-2 allows only `:atomic` statics to be shared between interrupt handlers and other code.
  Kernels also keep plain state that is protected by running with interrupts masked. S3-8b supports that with one
  rule:
  - `(x64-idle-wait!)` emits `STI`, `HLT`, `CLI` as a unit (clobbering all GPRs).
  - `(a64-idle-wait!)` emits the race-free ARM sequence `dsb sy; wfi; msr daifclr, #2; isb; msr daifset, #2`, extending
    `a64_idle_el1` ([`a64_kcore_spec.aln`](../../../examples/alien_os/unified_a64/a64_kcore_spec.aln) lines 874-893,
    with helpers at lines 50-57) with a leading `dsb sy` before `wfi`. Prior stores complete before `WFI`, IRQs remain
    masked from the scheduler's runnable check through `WFI` (since `WFI` wakes on a masked pending IRQ, avoiding the
    lost-wakeup race), and `msr daifclr, #2; isb` opens the single unmasked window where the IRQ is taken before
    `msr daifset, #2` re-masks IRQs on fallthrough.
  - If a module shares a plain static with a writable `hw-isr` or `el1-entry`, those are the only forms in the module
    that may unmask interrupts. `x64-sti` and `a64-daifclr!` are rejected.
  - Both idle forms are full compiler barriers for statics, so no cached static value or GPR survives them.
  - With `:kernel-return idle`, an x86-64 exit resumes Ring-0 code only inside `(x64-idle-wait!)` (with the verified
    Ring-0 `RSP` rule of Section 4.2) or at a `def-idle-trampoline` (with `RFLAGS.IF == 0`), an AArch64 exit resumes
    EL1 code only inside the post-`daifclr` window of `(a64-idle-wait!)` or at a `def-idle-trampoline` (with
    `SPSR_EL1.I == 1`, Section 4.6), and checked context unwinds use `kctx-resume!` (Section 5.5). A fault anywhere else
    in the kernel can run the handler, but can never return to the code it interrupted.
  - `:kernel-return any` is rejected in a module that shares a plain static with a handler.

### 4.4 `SYSCALL` Entry

`(attrs (syscall-entry :kstack K :ustack U :vector V :sel (kcs kss ucs uss) [:cr3 (k u)]))` marks the `LSTAR` target.
`K` and `U` are constant offsets of two words in the per-CPU `GS` area. `V` is the constant the handler sees as its
vector.

Entry, in order:

- `SWAPGS`, immediately followed by `LFENCE` before the first GS-relative memory access (speculative `SWAPGS`
  mitigation, matching `user_entry.S`), then save `RSP` to `gs:[U]` and load `RSP` from `gs:[K]`;
- reserve 176 bytes and store all 15 registers at their frame offsets;
- fill `rip` from `RCX`, `rflags` from `R11`, `rsp` from `gs:[U]`, the constant selectors, a zero error word, and `V`;
- clear `DF` and `AC`, then call the body with the frame.

The body returns `1` to ask for `SYSRETQ`, or `0` for `IRETQ`.

- Before `SYSRETQ` the stub applies the Ring-3 checks of Section 4.2 (including `RFLAGS.IF == 1` unless
  `:allow-user-cli` is declared). `RIP` must be canonical, because `SYSRETQ` with a non-canonical `RCX` faults in
  Ring 0 on the user stack.
- If a check fails on the fast path, the stub falls back to the `IRETQ` path, which checks again and traps.

The order needs no free register before the stack switch, and every instruction already has an opcode. The kernel must
still program `STAR`, `LSTAR`, and `FMASK` (with `IF`, `DF`, `TF`, and `AC` masked), bind NMI, `#DF`, and `#MC`
(vectors `2`, `8`, `18`) to `-> never`, `:gs none` handlers on dedicated IST stacks, and bind `#DB` (vector `1`) on a
dedicated IST stack using either `-> never`, `:gs none` or `:db-ist` (Section 4.2). Those are documented preconditions.

### 4.5 User-Side System Calls

- **Secondary results:** `(let-mv ((r0 i64) (r1 i64) [(r2 i64) [(r3 i64) [(r4 i64)]]]) (x64-syscall-mv nr a0 ... a5)
  body...)` returns up to 5 words in `(RAX, RDX, R8, R9, R10)`, matching `cap_sys_recv` (`msg`, `out_rdx`, `out_page`,
  `out_src_gen`, `out_rtok`) in `x64_uapp_rt.o`. `(a64-svc-mv nr a0 ... a3)` returns up to 5 words in
  `(X0, X1, X2, X3, X4)`, matching `el1-entry :ret svc`.
- **Software interrupt:** `(x64-int-syscall vec nr a0)` emits `INT vec` for a constant `vec` in `32..255`, with `nr`
  in `RAX`. The desktop guest uses vector `0x80`.
- All of these need `--allow-syscall` and keep the full register clobber sets of the existing forms.

### 4.6 AArch64 Exceptions

The predeclared `A64TrapFrame` (`272` bytes) holds `x0` to `x30` at `0..240`, `sp_el0` at `248`, `elr` at `256`, and
`spsr` at `264`. This is the frame `entry_a64.S` builds.

`(attrs (el1-entry :from el0 :ret all [:kernel-return idle|any] [:idle-stack sym] [:pan on|off]
[:allow-el0-daif-mask]))` marks a handler with parameters `((frame (slice u8 mut)) (esr u64))`.

- **`:from el0`** and **`:from el1`** name the level the exception came from.
- **`:ret all`** restores every register, for interrupts.
- **`:ret svc`** restores `x0` to `x4` and `x19` to `x30`, and clears `x5` to `x18`, so kernel values never leak
  through a system call.
- **`-> never`** and **`:kernel-return`** behave as on x86-64. Crucially, `:kernel-return` is enforced on **every**
  `el1-entry` exit whose target `spsr` selects EL1, including `:from el0` handlers such as `a64_handle_el0_sync` that
  rewrite `ELR_EL1` and `SPSR_EL1` to transition into the EL1 idle path when a user domain yields or terminates.
- **Exit check:**
  - A return to EL0 requires `spsr` to select EL0t in AArch64 state (`M == 0`), `elr` to be in the canonical low half,
    and IRQ unmasked (`SPSR.I == 0`, with `DAIF == 0` by default unless `:allow-el0-daif-mask` is declared).
  - A return to EL1 requires EL1h with its own stack pointer (`M == 5`), requires `SPSR.PAN == 1` (bit 22) whenever
    PAN is enabled (`:pan on`, the default; `:pan off` opts out for CPUs without `FEAT_PAN`), and enforces
    `:kernel-return`. Under `:kernel-return idle`, the target `elr` must lie either:
    - inside the post-`daifclr` window of `(a64-idle-wait!)` (with the verified per-CPU EL1 stack rule, checking
      `:idle-stack sym` or -- strictly when `:from el1` -- the pre-trap `SP_EL1`), OR
    - at a declared `(def-idle-trampoline name ...)` (such as `a64_idle_el1_trampoline`, which resets `SP_EL1` and
      transfers via `stack-enter!` so stale exception frames never accumulate), in which case **`SPSR_EL1.I == 1`** is
      required so IRQs remain masked until `(a64-idle-wait!)` runs. When converting `a64_handle_el0_sync`
      (`a64_kcore_spec.aln` lines 945-947), its trampoline `SPSR` updates from `0x00400005` (`I=0`) to `0x00400085`
      (`I=1`, `PAN=1`, `EL1h`).
  - A failed check executes `BRK`.
- **`(a64-eret-enter! pc sp-el0 :el1-sp top [:allow-el0-daif-mask])`:** the first entry to a user domain. It resets
  the EL1 stack, sets `SPSR_EL1` to EL0t with `DAIF == 0` (unless `:allow-el0-daif-mask` is declared), checks that `pc`
  lies in the canonical low half, clears `x0` to `x30`, and executes `ERET`. It never returns.
- **Vectors:** `def-el1-vectors` slots also accept `el1-entry` handlers and the stackless leaves of Section 5.1. A
  fatal slot can thus select a clean stack without touching the old one.

New system registers are `ID_AA64MMFR1_EL1` (read-only) and `CNTKCTL_EL1`. `(a64-pan-set!)` sets `PSTATE.PAN`, and
`(a64-spsel1!)` selects the EL1 stack pointer. The kernel must confirm through `ID_AA64MMFR1_EL1` that the CPU has PAN
first.

### 4.7 Tests

- Compare entry and exit bytes with GNU `as` and `clang` output for every option combination.
- Round trips under KVM: timer preemption between two domains, a page fault with `CR2`, `INT 0x80` with a page-table
  switch, and `SYSCALL` through both exits.
- `DF` and `AC` set by user code must be clear in every handler, on CPUs with and without SMAP.
- Each exit check gets one frame that violates only that rule (including `RFLAGS.IF == 0` on Ring-3 return,
  `SPSR.I == 1` on EL0 return, `SPSR.PAN == 0` on EL1 return, unmasked IRQs `RFLAGS.IF == 1` / `SPSR_EL1.I == 0` on
  `def-idle-trampoline` return, tampered Ring-0 `RSP` under `:kernel-return idle`, and EL0-to-EL1 return outside the
  idle window or trampoline).
- Verify forged MIR rejecting removal of `LFENCE` after `SWAPGS`, rejecting `:gs cs` / returning handlers on vectors
  `2`, `8`, and `18`, rejecting plain `:gs cs` or Ring-0 `SWAPGS`/return on vector `1` (`#DB`), and verifying
  5-register `x64-syscall-mv` round trips.
- Run Ring-3 `#DB` isolation tests (user `POPFQ` setting `TF` and `INT1` `0xF1`) confirming that `:db-ist` kills only
  the offending user domain and leaves the kernel and sibling domains unaffected.
- AArch64 runs under `qemu-system-aarch64`, including register scrubbing after `SVC`.
- **Cost gate:** a trap round trip and a `SYSCALL` round trip must each stay within 2% of the assembly they replace,
  using the median of paired runs.

## 5. S3-8c: Entry, Stack Pivots, and Context Resume

### 5.1 Stackless Leaves and `stack-enter!`

```lisp
;; Runs after the AP stub: read this CPU's id, choose its stack, and never return.
(def ap_entry ((lapic (slice u8))) -> never
  (attrs stackless)
  (let ((id i64 (shr (mmio-load-u32 lapic 32) 24)))
    (if (or (= id 0) (>= id 4)) (halt-forever!))
    (stack-enter! (stack-top kstacks (* (+ id 1) 16384)) ap_main id)))
```

- **`(attrs stackless)`** marks a leaf that may run before a stack exists.
  - It has no frame, spill, call, or stack instruction before its final transfer.
  - If the body needs more registers than the target has, compilation fails. It never spills.
  - It may use integer operations, checked slices, MMIO, and privileged intrinsics. Checked traps must be inline.
  - Parameters arrive in the C argument registers. The boot stubs of Section 5.6 can pass constants there.
- **`(def-idle-trampoline name () -> never body...)`** declares a zero-parameter `stackless` idle trampoline that
  reloads the per-CPU kernel stack and transfers to the idle loop via `stack-enter!`. Its entry symbol is the sole
  trampoline target accepted by `:kernel-return idle` (with `RFLAGS.IF == 0` on x86-64 and `SPSR_EL1.I == 1` on
  AArch64).
- **`-> never`** is a new return type for a leaf that contains no return instruction. Its body ends in an endless
  loop, a trap, or one of the transfers in this section. The verifier checks this.
- **`(stack-enter! top leaf args...)`** ends such a leaf.
  - It loads the stack pointer, clears every register that is not an argument, and transfers to `leaf`.
  - On x86-64 it first writes a zero return address, so the callee sees normal C stack alignment.
  - `leaf` must be declared `-> never`. For an `extern-leaf`, that promise is part of the trusted link contract.
  - `:current` in place of `top` keeps a loader-provided stack, for Linux processes and EL0 programs.
- **Stack tops:** `(stack-top buf off)` requires `0 < off <= len` and 16-byte alignment. `(stack-at addr)` takes a raw
  address and is a trusted form.
- **`(halt-forever!)`** masks interrupts and loops on `HLT` or `WFE`.

### 5.2 Scrub and Hand-Off

`(scrub-enter! top entry buf args...)` replaces the Stage-1 trampoline. In order, it:

- traps unless `buf` is 8-byte aligned, overlaps neither the leaf's own code nor the 4 KiB below `top`, and `entry`
  does not lie inside `[buf, buf + len)`;
- moves to the new stack;
- zeroes the entire `buf` range: on x86-64, `len >> 3` qwords with `REP STOSQ` followed by the `len & 7` tail bytes
  with `REP STOSB` and `MFENCE`; on AArch64, 16-byte chunks with paired `STP XZR, XZR` followed by the `len & 15` tail
  bytes with `STRB WZR` and `DSB SY`;
- loads `entry` into the single designated transfer-target register (`r10` on x86-64, `x16` on AArch64), clears every
  other register that is not an argument, and jumps indirectly to that register (`jmp r10` / `br x16`).

The overlap, `entry`-in-`buf`, and tail-byte checks are new. The assembly relies on a comment and a linker script to
keep the trampoline outside the wiped range. The leaf goes in its own section through the existing `--section` option.

### 5.3 Turning On the AArch64 MMU

`(a64-mmu-enter! sctlr va-offset top leaf args...)` writes `SCTLR_EL1`, executes `ISB`, branches to its own high-half
alias, sets the stack to `top + va-offset`, and calls `leaf`. Between the `SCTLR_EL1` write and the branch there is no
data access and no use of the stack. The verifier matches that exact sequence.

### 5.4 Segment Reload

`(x64-load-segs! code data)` reloads `CS` with a far return and `SS`, `DS`, and `ES` with moves, then loads `0` into
`FS` and `GS`. Both selectors are constants with privilege level 0.

- It is a full compiler barrier.
- Loading a null selector into `GS` zeroes `IA32_GS_BASE` on Intel CPUs, so the form is rejected after a `GS`-base
  write in the same leaf and in any trap handler. Conversely, AMD CPUs preserve `IA32_GS_BASE` across `mov $0, %gs`;
  whenever clearing the hidden `GS` base must hold across all x86-64 CPUs, the kernel must explicitly write `0` to
  `IA32_GS_BASE` with `WRMSR`.

### 5.5 Saving and Resuming a Kernel Context

Two guests (`desktop_hw_entry.S` and `user_entry.S`) enter Ring 3 from a normal call and come back to that call's
caller from a later trap. S3-8c gives this a checked form.

- **Architecture-specific opaque `KCtx` (3-state lifecycle: `0 = free`, `1 = armed`, `2 = busy`):** `KCtx` is a
  predeclared opaque layout owned exclusively by the compiler (ordinary `field-get`, `field-put!`, and raw byte-slice
  writes to a `KCtx` are rejected, preventing source code from forging saved `rsp`, `resume_pc`, `rflags`, or `state`):
  - **x86-64 (`96` bytes, 8-byte aligned):** `rsp`, `rbp`, `rbx`, `r12` to `r15`, `rflags`, `kernel_cr3`, `user_cr3`,
    `state`, and `resume_pc`. The first 80 bytes match the desktop guest's existing layout (`g_r3_ctx`). A checked setter
    `(kctx-set-cr3! ctx kcr3 ucr3)` writes only `kernel_cr3` and `user_cr3`.
  - **AArch64 (`112` bytes, 16-byte aligned):** `x19` to `x30` (`96` bytes, where `x30` holds `resume_pc`), `sp` (`8`
    bytes), and `state` (`8` bytes).
- **Checked full-frame Ring-3 entry:** **`(x64-frame-enter! frame :sel (kcs ucs uss) [:data (kdata udata)]
  [:allow-user-cli])`** takes a `TrapFrame` `(slice u8)` of length `176`, applies the full Section 4.2 Ring-3 exit
  checks (`cs == ucs`, `ss == uss`, canonical low-half `rip` and `rsp`, and `rflags` including `IF == 1` unless
  `:allow-user-cli` is declared), loads `udata` into `DS` and `ES` when `:data` is declared, restores all 15 GPRs from
  `frame`, pushes the template's 5-word `IRETQ` frame, and executes `IRETQ`. It never returns. This unlocks
  `os_enter_user` in `user_entry.S`.
- **Compatibility with standalone S3-6 transfers:** standalone S3-6 `x64-iretq-enter!` and `x64-sysretq-enter!` remain
  byte-for-byte unchanged, preserving existing callers such as `boot_probe_enter`
  ([`boot_entry_s.als`](../../../examples/alien_os/boot_x64/boot_entry_s.als) lines 3-4, which enters with `RFLAGS = 2`
  and `IF == 0`) and the `+0 B` unchanged-object guarantee. Inside `kctx-run!` (and on `x64-frame-enter!`), S3-8
  attaches `:sel (kcs ucs uss)` and optional `:allow-user-cli` and emits the full Section 4.2 Ring-3 exit checks before
  every x86-64 transfer (`x64-frame-enter!`, `x64-iretq-enter!`, and `x64-sysretq-enter!`, where `SYSRETQ` uses
  `IA32_STAR` selectors and still checks canonical low-half `RIP`/`RSP` and `RFLAGS`).
- **`(return (kctx-run! ctx transfer :sel (kcs ucs uss) [:arg0 val] [:data (kdata udata)] [:allow-user-cli]))`**
  executes the lock-free 3-state save protocol:
  - atomically transitions `state` from `0` (`free`) to `2` (`busy`) with acquire CAS (`LOCK CMPXCHG` on x86-64;
    `LDAXR`/`STLXR` or `CASAL` on AArch64), trapping if `state != 0`;
  - saves the leaf's entry `RSP + 8` (the caller's stack pointer above the return-address slot), entry callee-saved
    GPR values, `resume_pc` (the return address pushed by the caller of the leaf; `x30` on AArch64), and masked
    `RFLAGS` (x86-64), so `kctx-resume!` jumps directly to `resume_pc`;
  - publishes the complete snapshot with an atomic **release-store `state: 2 -> 1`** (`armed`), so no concurrent
    `kctx-resume!` can observe partial or stale fields;
  - optionally loads `user_cr3` (when nonzero on x86-64), loads `udata` into `DS` and `ES` when `:data` is declared,
    runs the full Section 4.2 Ring-3/EL0 exit checks on `transfer`, and executes `transfer`, which must be
    `x64-iretq-enter!`, `x64-sysretq-enter!`, `x64-frame-enter!`, or `a64-eret-enter!`.
  - With `x64-iretq-enter!`, `x64-sysretq-enter!`, or `a64-eret-enter!`, optional `:arg0 val` passes one argument word
    in `RDI` (x86-64) or `X0` (AArch64) while zeroing every other GPR (unlocking `dhw_enter_ring3` in
    `desktop_hw_entry.S`). With `x64-frame-enter!`, all 15 GPRs come from the checked `TrapFrame`.
  - `kctx-run!` is legal only as the whole return expression, so no local value has to survive.
- **`(kctx-resume! ctx value [:gs swap] [:data (kdata udata)] [:clear-fs-gs])`** never returns to its own caller. It
  executes the matching lock-free 3-state restore protocol:
  - requires interrupts masked (`CLI` or verified `IF == 0` on x86-64; `DAIF.I == 1` on AArch64) before pivoting the
    stack;
  - atomically transitions `state` from `1` (`armed`) to `2` (`busy`) with acquire CAS (`LOCK CMPXCHG` on x86-64;
    `LDAXR`/`STLXR` or `CASAL` on AArch64), trapping if `state != 1`;
  - while holding `state == 2`, restores `kernel_cr3` if nonzero (x86-64), reloads `DS`, `ES`, and `SS` with constant
    kernel selector `kdata` when `:data (kdata udata)` is declared, balances `SWAPGS` when `:gs swap` is declared,
    loads `0` into `FS` and `GS` after any `:gs swap` when `:clear-fs-gs` is declared (matching `os_leave_user`;
    rejected if the module relies on a live kernel `GS` base across resume without reloading `IA32_GS_BASE`), and loads
    **all** saved `KCtx` fields into registers -- including target `RSP` and `resume_pc` into dedicated scratch
    registers (`rax` and `rcx` on x86-64 with `value` held in `r11` and masked `rflags` in `rdx`; `x16` and `x17` on
    AArch64);
  - executes an atomic **release-store `state: 2 -> 0`** (`free`) AFTER every `KCtx` field has been loaded into
    registers and BEFORE switching stack, so no concurrent `kctx-run!` can overwrite fields while `kctx-resume!` is
    still reading `ctx`;
  - completes the x86-64 unwind in exact order: `mov rsp, rax` (onto the resumed caller stack, where the 8-byte slot
    freed by `kctx-run!`'s call return address guarantees 8-byte headroom below `rsp`), `push rdx; popfq` (restoring
    masked `rflags` with `DF`/`AC` clear on the resumed stack), `mov rax, r11`, `jmp rcx` (and on AArch64:
    `mov sp, x16; br x17` with `value` in `x0`).
- **Provenance and trust boundary:** the compiler and verifier enforce `KCtx` opacity within the verified module, the
  lock-free 3-state acquire/release protocol, full Ring-3 exit checks on every x86-64 transfer inside `kctx-run!`,
  `DF`/`AC` clearing, and selector restoration. The saved stack stays valid because the saving leaf cannot return by
  any other path while the context is armed. Trusted preconditions (Section 10) are that a `KCtx` is resumed only from
  a trap or fault taken after its `kctx-run!` transfer has left Ring 0 / EL1 (never concurrently from another CPU while
  the saving CPU is still executing the transfer on that saved stack, unless a separate transfer stack is used), that
  external/unverified code or DMA does not alias the `KCtx` storage, that `kernel_cr3` and `user_cr3` name valid page
  tables, and that the trap stack (TSS `RSP0`/IST) does not overlap the saved kernel stack.

### 5.6 The 16-Bit and 32-Bit x86 Stubs

The compiler emits these stubs from fixed templates. A declaration only fills in named holes.

```lisp
(def-x86-boot32 boot32
  (protocols pvh)
  (info-range 0x1000 0x6fc0)
  (stack bsp_boot_stack 1024) (save-info boot_info)
  (tables kernel_pml4 4)
  (link kernel_pml4 0 kernel_pdpt 3) (link kernel_pdpt 0 kernel_pd 3) (link kernel_pdpt 24 kernel_pd_mmio 3)
  (fill kernel_pd 0x183 512) (fill kernel_pd_mmio 0xc000009b 512)
  (cr4 0xa0) (efer 0x900) (cr0 0x8001002b)
  (reject "bad boot info")
  (enter boot64))

(def-x86-ap-stub ap_stub
  (page 0x8000) (stack ap_boot_stack 1024) (share boot32) (enter ap_entry 0xfee00000 4096))
```

- **`def-x86-boot32`** emits the PVH note, the Multiboot2 header, or both, and then the 32-bit code. That code loads a
  flat descriptor table, sets a stack and known flags, checks the boot information, clears and fills the page tables,
  enables long mode, clears `FS` and `GS`, and jumps to a stackless 64-bit leaf. On bad input it prints the message on
  COM1 and halts. With both protocols, `(save-magic name)` records which loader ran.
  - **GDT handoff (`boot_entry.S`):** by default `def-x86-boot32` emits a minimal bootstrap GDT (null, 32-bit code,
    64-bit code, Ring-0 data) and lets `kernel_main` install its runtime GDT (including `SYSCALL`/`SYSRET` user
    selectors and the 64-bit TSS descriptor) via `x64-lgdt!` and `x64-load-segs!`. Alternatively, an optional
    `(gdt sym)` hole names a module-defined `static-data` descriptor table whose first 4 entries match the bootstrap
    selectors (`0x08` 32-bit code, `0x10` Ring-0 data, `0x18` 64-bit code) so `kernel_main` can populate the TSS slot
    in place without reloading the GDT.
- **`def-x86-ap-stub`** emits one page: real-mode entry, a descriptor table with the Accessed bits already set, the
  switch to 32-bit mode, and the shared long-mode code.
- **Limits:**
  - The page must be below 1 MiB, 4 KiB aligned, and at most 4,096 bytes long. It is mapped read and execute only.
  - `(fill ...)` uses 2 MiB steps and at most 512 entries. `(link ...)` writes one entry.
  - `CR0` must include paging, protection, and write-protect. `EFER` must include long mode.
  - Every address hole is a 32-bit link-time address, and the stub's descriptor pointer is a 16-bit one.
- **Permission:** both forms need `--allow-boot-stubs` in addition to `--allow-priv-isa`.

### 5.7 User Copies That May Fault

`(a64-copy-from-user! dst d-off user-va n :window (lo hi)) -> i64` copies with `LDTRB`, which uses EL0 permissions.

- `lo` and `hi` are constants, and the range check cannot wrap.
- A Data Abort from current EL (`ESR_EL1.EC == 0x25`, bits `[31:26]`) at the single `LDTRB` instruction resumes at a
  cleanup label, clears the whole destination range, reasserts `PSTATE.PAN = 1` when PAN is enabled, and returns `-14`.
- The compiler emits the copy, the cleanup, and the handler's check of both `ESR_EL1.EC == 0x25` and `ELR_EL1` against
  that single load address. `def-el1-vectors` connects them with `(cur-spx-sync (user-copy-fixup fatal_leaf))`. Every
  other synchronous exception (any non-`0x25` `EC` or any other `ELR_EL1`) goes to `fatal_leaf`.
- **Single-site cap:** at most one `a64-copy-from-user!` site is allowed per module (a second site is a compile error),
  matching the single-address fixup check in `entry_a64.S` and Section 10 C7.

No remaining x86-64 file needs a counterpart, so x86-64 rejects the form.

### 5.8 Fault Probes

The boot and SMP guests run tiny Ring-3 programs that fault on purpose, and tests depend on the exact instruction.
`(def-fault-probe name step...)` emits a straight line of these steps and nothing else:

- `(load va)` loads the 64-bit word at constant address `va` into the implicit `RAX` accumulator;
- `(store va)` stores the implicit `RAX` accumulator (initialized to `0` if no prior `(load va)` ran) to constant
  address `va` (matching `u_probe` in `smp_entry.S` lines 253-256);
- `(inc va)` increments the 64-bit word at constant address `va`;
- `cli`, `hlt`, `ud2`, `(sgdt va)`, `set-df`, and `set-ac`;
- a final `spin` or `again`, which jump to the last step or to the first.

Only `set-ac` touches the stack, with one push and one pop. A probe has no stack frame and cannot be called. Only
`const-ptr-table` and link symbols can name it.

### 5.9 Tests

- Boot each converted guest under KVM with 1 to 4 CPUs, and the AArch64 kernel under `qemu-system-aarch64`.
- Start with every register and flag dirty. Check the documented state at the first compiled leaf.
- After a scrub, read back the whole range and all non-argument registers (except the transfer-target register),
  testing lengths `1`, `7`, `8`, `9`, `15`, `16`, and `17`, plus a negative test with `entry` inside `[buf, buf + len)`.
- Resume a context twice, re-arm an already-armed context, resume an unarmed one, and run explicit concurrency race
  tests: competing-resume, **save-vs-resume** (resumes observing `state != 1`, i.e. `0` or `2`, trapping cleanly
  without reading partial fields), and **resume-vs-rearm** (`kctx-resume!` reading fields while another CPU attempts
  `kctx-run!`).
- Fault a user copy at the first, middle, and last byte, and verify a non-`0x25` synchronous exception at the same or
  another address reaches `fatal_leaf`.
- Change each template hole and each fixed byte in turn. The verifier must reject every change that the declaration
  does not explain.

## 6. S3-8d: FPU and Vector State Transfer

S3-6 already provides `x64-fxsave64!`, `x64-fxrstor64!`, `x64-xsave64!`, and `x64-xrstor64!`. Two gaps remain.

### 6.1 A Cached CPU Profile

The S3-6 forms ask the CPU for its limits on every call. An `x64-xsave64!` leaf executes `CPUID` twice and `XGETBV`
once. A restore also runs a scratch `FXSAVE64` to learn the valid `MXCSR` bits. `CPUID` exits to the hypervisor in a
virtual machine, so [`x64_entry_emit.aln`](../../../examples/alien_os/unified_x64/x64_entry_emit.aln) avoids these
leaves on its context-switch path.

- **`(x64-fpu-probe!)`** runs once per boot, after the kernel sets `CR4.OSXSAVE` and `XCR0`. It writes three private
  words: the enabled component mask, the save-area size, and the valid `MXCSR` mask.
- **Same ownership rule as S3-3:** the words are compiler-owned and local, source code cannot name them, and exactly
  one leaf writes each.
- Save and restore leaves then read the words. A zero mask means the probe has not run, and traps.
- All other checks stay: length, 64-byte alignment, component mask, header words, and `MXCSR` bits.
- **Preconditions:** all CPUs report the same features, and `XCR0` does not change after the probe.
- Flat `--out-bin` images have no writable data and keep the S3-6 behavior.
- **The unified kernel now uses this.** Its boot CPU probes once, after it sets `XCR0` and checks the save
  size, and every CPU gets the same `CR4` and `XCR0` from that code. A CPU without a component would fault
  on its own `XSETBV`, so it does not need a profile of its own. The FXSAVE fallback lives in a second
  module, though. The probe traps when XSAVE or OSXSAVE is missing, and a transfer in the probe's module
  traps until the probe has run, so one module would break exactly the CPUs the fallback serves. A kernel
  that wants to keep both paths together needs a probe that records "no XSAVE" instead of trapping.

### 6.2 NEON State

- **`(a64-fpsimd-save! buf)`** and **`(a64-fpsimd-restore! buf)`** transfer `q0` to `q31`, `FPSR`, and `FPCR`.
- The buffer holds 528 bytes and must be 16-byte aligned. Registers use `STP` and `LDP` of `q` pairs.
- Restore traps if a reserved `FPCR` bit is set.
- The leaf needs `(attrs fpu-state-transfer)`, and `CPACR_EL1` must allow FP access.
- **Calling convention:** a restoring leaf overwrites `d8` to `d15`, which AAPCS64 callers keep live. In-module callers
  save them. Its leaf-signature hash names the convention, so an ordinary `extern-leaf` import in another module does not
  link, and the C header declares the leaf as data. Callers of a leaf that only saves pay nothing.

### 6.3 Control Words Alone

Two encoded wrapper objects, [`a64_fp_obj.aln`](../../../lib/audio_rt/a64_mods/a64_fp_obj.aln) and the x86-64 test
wrapper [`oracle_x64_fp.aln`](../../../tests/audio_rt/bridges/oracle_x64_fp.aln), which replaced the C headers
`adsp_fp_a64.h` and `adsp_oracle_x64.h`, wrap a call to separately compiled kernels in a clean FP environment. `with-fp-ctrl` cannot do
that, because it bans calls.

- **Admission (`--allow-fp-simd`, hosted and freestanding):** `fp-env-enter!` and `fp-env-leave!` are gated under
  `--allow-fp-simd` on hosted and freestanding `x86-64-*` and `aarch64-*` targets (and rejected on `wasm32-none`).
  They do **not** require `(attrs fpu-state-transfer)` or `--allow-priv-isa`, which remain freestanding-only. Both are
  modeled as ordered FP-control effect barriers so `-O2` LICM, CSE, and constant folding move no FP operation across
  them while calls remain legal between `enter` and `leave`.
- **`(fp-env-enter! save)`** and **`(fp-env-leave! save)`** operate on a 24-byte 8-byte-aligned save buffer:
  - **x86-64:** `fp-env-enter!` reads `MXCSR` with `STMXCSR`, stores it, and writes `0x1F80` (`LDMXCSR`) only when
    `(saved & 0xFFC0) != 0x1F80`. `fp-env-leave!` validates `saved` against either (a) the hardware-authenticated
    `MXCSR_MASK` from an unprivileged user-mode stack `FXSAVE64` with the architectural zero-mask fallback `0x0000FFBF`
    (matching [`xa_be_x64_priv.aln`](../../../src/be/x64/xa_be_x64_priv.aln) lines 98-112), or (b) the conservative
    static mask `0x0000FFBF` on the fast path, falling back to user-mode stack `FXSAVE64` whenever bit 6 (DAZ) is set
    in `saved` to authenticate hardware DAZ support instead of trapping on DAZ-capable audio hosts (never using static
    `0x0000FFFF` and never using the Ring-0 `x64-fpu-probe!`). Any unsupported or reserved bit traps before `LDMXCSR`.
  - **AArch64:** `fp-env-enter!` reads `FPCR` and `FPSR`, clears only `ADSP_A64_FPCR_CLEAR_MASK` (bits `0, 1, 2, 8..13,
    15, 19, 22..26`) while preserving every other `FPCR` bit, skips `MSR FPCR` when unchanged, and records the
    `fpcr_changed` flag in `save`. `fp-env-leave!` traps on reserved `FPCR` bits, writes `FPCR` only when
    `fpcr_changed` is nonzero, and unconditionally restores `FPSR` (matching `a64_fp_obj.aln`).
- **CPUID/XCR0 probes of the x86-64 oracles:** `adsp_x64_has_usable_fma()` and `adsp_x64_has_usable_avx2_fma()` did
  not need a new S3-8d primitive, and `oracle_x64_fp.aln` encodes them. Leaves use S3-3's cached `isa-dispatch` (whose cold probe already checks
  `CPUID` leaf 1 `ECX` `AVX|FMA|OSXSAVE`, `XGETBV(0) & 6 == 6`, and leaf 7 `EBX[5]` `AVX2`).
- **What exists today does not cover either header.** The AArch64 system-register allowlist in
  [`xa_fs_s3_priv.aln`](../../../src/comp/xa_fs_s3_priv.aln) has no `FPCR` or `FPSR`, so `(a64-mrs FPCR)` fails even on
  `aarch64-none --allow-priv-isa`. `(x64-cpuid ...)` does compile on `x86-64-none --allow-priv-isa`, but that flag
  rejects every hosted target, and there is no surface `XGETBV` form at all: the `x64-xgetbv0` ISA kind appears only
  inside the `x64-xsave64!` and `x64-xrstor64!` expansions, which trap instead of returning `0` when `XSAVE` is
  missing. Nothing in `src/` names `STMXCSR`, `LDMXCSR`, `with-fp-ctrl`, `fp-env-enter!`, or `isa-dispatch` yet.
  The freestanding `(attrs fpu-state-transfer)` `FXSAVE64`/`FXRSTOR64` pair is not a substitute either, because it
  is call-free, restricted to `x86-64-none`, needs a 512-byte area, and restores all of `x87` and `XMM` to change one
  control word. Linking such an object into a hosted oracle would only route around the target gate.

### 6.4 Tests

- Assert zero `CPUID` instructions in save and restore leaves, and one probe writer per word.
- Round-trip `x87`, `XMM`, `YMM`, and `ZMM` state through a buffer that starts filled with `0xa5`, for every legal
  mask.
- Reject a tampered header, reserved `MXCSR` or `FPCR` bits, a short or misaligned buffer, and a missing probe.
- Preempt two domains that hold live vector state, on both architectures.
- Verify hosted `fp-env-enter!`/`fp-env-leave!` compiles and passes `alien-ir-verify` under `--allow-fp-simd` without
  `--allow-priv-isa`, preserves non-clear AArch64 `FPCR` bits while skipping `MSR FPCR` when unchanged, traps on
  reserved `MXCSR`/`FPCR` bits, passes a `0x1FC0` (DAZ) save/restore on a DAZ-capable x86-64 host via `FXSAVE64`
  authentication, and rejects a forged `0x1FC0` save against `0x0000FFBF` when DAZ is unsupported.

## 7. S3-8e: PCM Conversions

### 7.1 Forms

- **`(v128-f32-to-i16-sat lo hi)`:** converts 8 `f32` samples to 8 `i16` samples, truncating toward zero.
- **`(v128-f32-to-i16-sat lo hi :rne)`:** the same, rounding to nearest with ties to even.
- **`(let-mv ((lo v128) (hi v128)) (v128-i16-to-f32 x) body...)`:** converts 8 `i16` samples to `f32`. It is exact.
- **`(v256-f32-to-i16-sat x [:rne])`** and **`(v256-i16-to-f32 x)`:** the 8-lane AVX2 versions, split into halves
  elsewhere.

**One meaning on every target:** NaN becomes `0`, values at or above `32767` become `32767`, and values at or below
`-32768` become `-32768`. Scaling by `32767` or `32768` is the caller's choice and stays a separate multiply.

Both rounding modes are needed. Truncation is what a C cast and NEON `fcvtzs` do. The existing PCM encoder in
[`rt_tts_leaves.aln`](../../../ext/ml/kernels/rt_cuda_mods/rt_tts_leaves.aln) specifies ties to even.

### 7.2 Lowering

- **AArch64:** `fcvtzs` (`v-fcvtzs-s4`) or `fcvtns` (`v-fcvtns-s4`), then `sqxtn` (`v-sqxtn-h4`) and `sqxtn2`
  (`v-sqxtn2-h8`). The reverse is `sxtl` (`v-sxtl-s4`) and `sxtl2` (`v-sxtl2-s4`), then `scvtf` (`v-scvtf-s4`). NaN
  and saturation need no extra code.
- **x86-64 SSE2, truncating:** clear NaN lanes with ordered `cmpps-xxi` (imm `0`) and `pand-xx`, clamp the top to
  `32767.0` with `minps-xx`, then `cvttps2dq-xx` (`484`) and `packssdw-xx` (`222`). Large negative values convert to
  `-2^31`, which `packssdw` saturates to `-32768`.
- **x86-64 SSE2, `:rne`, no new conversion opcode:** clear NaN lanes (`cmpps-xxi` + `pand-xx`), clamp both ends
  (`minps-xx` / `maxps-xx`), add `12582912.0` (`addps-xx`), subtract the integer `0x4B400000` (`psubd-xx`), then
  `packssdw-xx`. Adding `1.5 * 2^23` leaves the rounded integer in the low mantissa bits.
- **x86-64 SSE2, `i16` to `f32`:** flip the sign bit with `pxor-xx` (`0x8000`), interleave low and high halves with
  `0x4B00` using `punpcklwd-xx` (`486`) and `punpckhwd-xx` (`487`), and subtract `8421376.0` with `subps-xx`. Each
  interleave builds `8388608 + (x + 32768)`, so the subtraction is exact on baseline SSE2 without SSE4.1 `pmovsxwd`.
- **x86-64 AVX2, `v256-f32-to-i16-sat`:** clear NaN lanes with existing integer AVX2 opcodes (`vpand-yyy` with
  `0x7FFFFFFF`, `vpcmpgtd-yyy` testing `0x7F800001 > abs_bits`, and `vpand-yyy`, avoiding any `vcmpps-yyy` opcode),
  then either clamp top with `vminps-yyy` and convert with `vcvttps2dq-yy` (`485`) (truncating) or clamp both ends with
  `vminps-yyy`/`vmaxps-yyy`, `vaddps-yyy` `12582912.0`, and `vpsubd-yyy` `0x4B400000` (`:rne`). Extract the upper
  128-bit lane with `vextracti128-xyi` (`258`) and pack all 8 lanes cleanly into one `xmm` with `vpackssdw-xxx` (`488`,
  VEX.128, zero AVX-SSE transition penalty and zero dirty upper YMM bits).
- **x86-64 AVX2, `v256-i16-to-f32`, zero new opcodes:** duplicate the 128-bit input into both YMM lanes with
  `vinserti128-yyxi` (`257`), unpack low 4 and high 4 `i16` lanes into 32-bit dwords with `vpshufb-yyy` (`387`), flip
  bit 15 with `vpxor-yyy` (`0x00008000`), set the exponent with `vpor-yyy` (`0x4B000000`), and subtract `8421376.0`
  with `vsubps-yyy` (`321`). Every instruction is already in `src/ir/xa_ir_asm.aln` and stays 100% VEX-encoded.
- **Wasm32:** `i32x4.trunc_sat_f32x4_s` and `i16x8.narrow_i32x4_s`, with `f32x4.nearest` first for `:rne`. The reverse
  is `i32x4.extend_low_i16x8_s`, its high twin, and `f32x4.convert_i32x4_s`.

The two forms that add a constant assume the default rounding mode, so they are rejected inside `with-fp-ctrl`. The
truncating form is allowed there. Uniform constants come from register splats, and the 4-distinct-qword `vpshufb-yyy`
shuffle mask for `v256-i16-to-f32` is constructed in registers via `vmovq-xr`, `vpunpcklqdq-yyy`, and
`vinserti128-yyxi`, with no constant pool.

### 7.3 Evidence

These results come from throwaway C intrinsics prototypes, built at `-O2` with `gcc` for SSE2 and `clang` for AArch64.
They show that the sequences are correct. They are not measurements of compiler output.

- **Correctness of `f32` to `i16`:** both rounding modes match a scalar reference on all `2^32` inputs.
- **Cross-target equality:** x86-64 and NEON (under `qemu-aarch64`) produce the same results on all `2^32` inputs. The
  x86-64 results do not change with flush-to-zero and denormals-are-zero set.
- **Correctness of `i16` to `f32`:** all 65,536 inputs match a C cast bit for bit.
- **Truncation, one new opcode against none:** `184.3 ns` against `427.0 ns` for 1,024 samples, or `2.3x`. Both were
  pinned to one core of an AMD EPYC Genoa.
- **The real consumer:** `tts_as_wav_encode` rounds in integer code, one sample at a time.
  - It takes `6,865.8 ns` for 1,024 samples, compiled by Typed Alien-S at `-O2`.
  - A vector version with the same clamp, scale, and ties-to-even rule takes `362.1 ns`, or `19x` faster.
  - The two agree bit for bit on all `2^32` inputs.

### 7.4 Tests

- Exhaustive `f32` and `i16` sweeps on x86-64 and `qemu-aarch64`, and on Wasm32 under Node.js.
- Extractable scalar reference bodies that pass `make verify-hw-leaves`.
- `tts_as_wav_encode` rewritten with `:rne`, byte-identical to its current output, and at least `10x` faster.

## 8. S3-8f: Opcode and Mnemonic Budget

### 8.1 x86-64

S3-3 ends at `477`. S3-8 adds 11 opcodes (`478..488`, verified collision-free against `src/ir/xa_ir_asm.aln`, whose
current ceiling on `main` is `446`). The mnemonic is normative. If an earlier wave lands with a different ceiling, the
block moves as a whole and stays contiguous.

- **`478` `popfq`** (S3-8b): `9D`. Loads known flags and clears `AC` without SMAP.
- **`479` `mov-sr`** (S3-8b): `8E /r`. Loads `DS`, `ES`, `SS`, `FS`, or `GS`. `CS` is rejected.
- **`480` `int-i8`** (S3-8b): `CD ib`, with `ib` in `32..255`.
- **`481` `lretq`** (S3-8c): `48 CB`.
- **`482` `std`** (S3-8c): `FD`, in fault probes only.
- **`483` `sgdt-m`** (S3-8c): `0F 01 /0`, in fault probes only.
- **`484` `cvttps2dq-xx`** (S3-8e): `F3 0F 5B /r` (baseline SSE2).
- **`485` `vcvttps2dq-yy`** (S3-8e): `VEX.256.F3.0F 5B /r`, only in leaves that declare `avx2`.
- **`486` `punpcklwd-xx`** (S3-8e): `66 0F 61 /r` (baseline SSE2).
- **`487` `punpckhwd-xx`** (S3-8e): `66 0F 69 /r` (baseline SSE2).
- **`488` `vpackssdw-xxx`** (S3-8e): `VEX.128.66.0F 6B /r`, only in leaves that declare `avx2`.

S3-8a and S3-8d add none. The 16-bit and 32-bit stub bytes are template data and have no opcode IDs.

Everything else uses existing opcodes, including `swapgs`, `iretq`, `sysretq`, `cld`, `clac`, `sti`, `cli`, `hlt`,
`pushfq`, the control-register moves, the `gs:` load and store, `rep stosq`, `rep stosb`, `fxsave64`, `xsave64`,
`xgetbv`, `packssdw-xx`, `cmpps-xxi`, `vpand-yyy`, `vpcmpgtd-yyy`, `vinserti128-yyxi`, `vextracti128-xyi`, and
`vpshufb-yyy`.

### 8.2 AArch64 and Wasm32

- **AArch64 mnemonics (11 total):**
  - S3-8b (3): `eret`, `msr-spsel`, `msr-pan`.
  - S3-8c (1): `ldtrb`.
  - S3-8e (7): `v-fcvtzs-s4`, `v-fcvtns-s4`, `v-scvtf-s4`, `v-sxtl-s4`, `v-sxtl2-s4`, `v-sqxtn-h4`, `v-sqxtn2-h8`.
- **AArch64 system registers:** `ID_AA64MMFR1_EL1` and `CNTKCTL_EL1`.
- **Wasm32:** the SIMD128 instructions of Section 7.2 must be on the freestanding verifier's list. They are standard
  instructions, not new encodings.

### 8.3 New Permission Flags

Both the compiler and `alien-ir-verify` take these flags, and both reject the matching forms without them:

- `--allow-extern-object <list>` for Section 3.5.
- `--allow-boot-stubs` for Section 5.6. It also requires `--allow-priv-isa`.

All other S3-8 forms use existing flags: `--allow-priv-isa`, `--allow-syscall`, `--allow-static-mut`,
`--allow-fp-simd`, and `--allow-isa`.

## 9. Module Map

New code goes into new files of at most 2,900 lines. Files near the 3,000-line cap get dispatch lines only. All new
names are proposed.

- **Compiler, `src/comp/`:**
  - `xa_fs_s3_array.aln` (S3-8a): array layout, `field-at`, pointer tables, external objects, layout digests.
  - `xa_fs_s3_trap.aln` (S3-8b): attribute parsing, trap tables, and entry checks shared by both targets.
  - `xa_fs_s3_pivot.aln` (S3-8c): stackless leaves, `stack-enter!`, `KCtx`, user copies, and fault probes.
  - `xa_fs_s3_boot32.aln` (S3-8c): stub declarations and template bytes.
  - Existing [`xa_fs_s3_priv.aln`](../../../src/comp/xa_fs_s3_priv.aln) gains the S3-8d forms.
  - Existing [`xa_fs_s3_p3.aln`](../../../src/comp/xa_fs_s3_p3.aln) routes field types and header output.
  - S3-8e extends the vector-form module that S3-3b adds.
- **x86-64 backend, `src/be/x64/`:** `xa_be_x64_trap.aln` holds entry, exit, pivot, and resume templates. Existing
  [`xa_be_x64_priv.aln`](../../../src/be/x64/xa_be_x64_priv.aln) dispatches to it.
- **AArch64 backend, `src/be/a64/`:** `xa_be_a64_trap.aln` holds EL0 and EL1 entry, `ERET`, the MMU transfer, and the
  user copy.
- **Encoders, `src/ir/`:** [`xa_ir_asm_enc_p3.aln`](../../../src/ir/xa_ir_asm_enc_p3.aln) gains opcodes `478..488`.
  [`xa_ir_asm.aln`](../../../src/ir/xa_ir_asm.aln) gains names only.
- **Verifier, `tools/ir_verify/`:**
  - `xa_irv_fs_array.aln` (S3-8a), `xa_irv_fs_trap.aln` (S3-8b), `xa_irv_fs_pivot.aln` (S3-8c), and
    `xa_irv_fs_boot32.aln` (S3-8c).
  - Existing [`xa_irv_fs_priv.aln`](../../../tools/ir_verify/xa_irv_fs_priv.aln) gains the S3-8d profile rules.
  - The verifier's templates and tables are written separately from the compiler's. Sharing them would make the
    comparison prove nothing.

Every new compiler file is added to all `COMPILER_MODULES` lists, and every verifier file to `IR_VERIFY_MODULES`.

## 10. Verifier Proof Obligations

All checks run on the final MIR, or on object bytes, using only command-line policy. A missing permission, an unknown
form, or an unproven condition is a rejection. Each pass is linear in instructions plus control-flow edges, or uses
the existing worklist analyses.

**Arrays and linked data (S3-8a)**

- **A1, index bound:** an unsigned comparison with the constant `N` controls every path to an indexed array access,
  and the index register does not change in between.
- **A2, extent:** the slice check covers the whole array extent (`offsetof(S, f) + N * stride`).
- **A3, typed-pointer binding and narrow slice contract:** the compiler lists each array access with its offset, count,
  and stride; that metadata never grants unverified memory access.
  - On typed `(ptr S [mut])` parameters (whose layout digest is already bound in the MIR signature), the verifier
    rejects any unannotated variable-offset access inside `S`: deleting both the metadata row and the index guard fails
    verification.
  - On untyped byte slices `(slice u8 [mut])`, standalone MIR verification enforces **enclosing slice bounds** (every
    access, whether listed or not, must lie within `[0, len)`), while intra-struct array-index isolation (`idx < N`
    against a neighboring field inside the same slice) relies on compiler+metadata corroboration (every declared row
    must satisfy A1).
- **A4, tables:** each pointer-table relocation matches a declared entry, and the section is read-only.
- **A5, external objects:** each imported object matches the command-line size, alignment, and mutability.

**Entry and exit (S3-8b)**

- **B1, exact templates:** the entry and every exit match the verifier's own template for the declared options,
  including mandatory `LFENCE` immediately after every `SWAPGS` (on both `hw-isr :gs cs` and `syscall-entry`).
- **B2, no other exit:** the body contains no `RET`, `IRETQ`, `SYSRETQ`, or `ERET` outside a matched exit.
- **B3, `GS` parity and `SWAPGS`-window vectors:** the number of `SWAPGS` on every path agrees with the privilege level
  at each exit, halt, and resume, and parity agrees at every control-flow join. Vectors `2`, `8`, and `18` are strictly
  rejected with `:gs cs` or returning handlers. Vector `1` (`#DB`) requires either `-> never`, `:gs none` or `:db-ist`
  (where the `(saved_cs & 3) == 0` Ring-0 branch executes zero `SWAPGS` and zero returning `IRETQ`, allowing only
  `halt-forever!` or `kctx-resume!`).
- **B4, no early stack use:** a `SYSCALL` entry touches no memory through `RSP` before `SWAPGS`, `LFENCE`, and loading
  the kernel stack.
- **B5, exit checks present:** the full frame checks of Section 4.2 or 4.6 (including `RFLAGS.IF == 1` / `SPSR.I == 0`
  on user returns unless annotated, `RFLAGS.IF == 0` / `SPSR_EL1.I == 1` on `def-idle-trampoline` returns,
  `SPSR.PAN == 1` on EL1 returns when PAN is enabled, `:kernel-return` on every EL1 target including `:from el0` exits,
  and Ring-0 `RSP` binding against the init-only `:idle-stack sym` slot or pre-trap Ring-0 `RSP` under `:kernel-return
  idle`) precede every handler return, `x64-frame-enter!`, and every x86-64 Ring-3 transfer inside `kctx-run!`
  (`x64-frame-enter!`, `x64-iretq-enter!`, and `x64-sysretq-enter!`), and no store follows them except the template's
  own 5-word `IRETQ` frame pushes (`ss`, `rsp`, `rflags`, `cs`, `rip`).
- **B6, closed calls:** handlers reach only integer leaves of the same module and state-transfer leaves.
- **B7, interrupt discipline:** a module that shares a plain static with a handler unmasks interrupts only inside
  `(x64-idle-wait!)` or `(a64-idle-wait!)` (`dsb sy; wfi; msr daifclr, #2; isb; msr daifset, #2`), its `:idle-stack
  sym` slot has only boot-init writes before traps/IRQs are enabled, and its handlers resume kernel code only inside
  the idle-wait window, at a declared `def-idle-trampoline` (with IRQs masked), or via `kctx-resume!`.
- **B8, scrubbing:** after an AArch64 system call, `x5` to `x18` are zero at `ERET`.

**Pivots and stubs (S3-8c)**

- **C1, stackless:** no instruction reads or writes the stack pointer before the final transfer.
- **C2, clean transfer:** every non-argument register is zero at the jump (exempting only the single designated
  transfer-target register, `r10` on x86-64 or `x16` on AArch64, on indirect `scrub-enter!` jumps), and only the zero
  return address is written.
- **C3, scrub separation and tail bytes:** code-overlap, stack-overlap, and `entry`-in-`buf` checks control the wipe,
  both bulk and tail-byte loops cover all `len` bytes, and no memory access follows the wipe.
- **C4, MMU window:** no data access occurs between the `SCTLR_EL1` write and the high-half branch.
- **C5, opaque 3-state lock-free `KCtx`:** `KCtx` has no ordinary `field-put!` or raw byte-slice writes; `kctx-run!`
  executes acquire CAS `state: 0 -> 2` (trapping on failure), writes entry `RSP + 8`, entry callee-saved GPRs, and
  `resume_pc`, and publishes with release-store `state: 2 -> 1`; `kctx-resume!` requires interrupts masked before
  pivoting `rsp`/`sp`, executes acquire CAS `state: 1 -> 2` (trapping on failure), loads all saved fields including
  `RSP`/`SP` and `resume_pc` into dedicated scratch registers (`rax`/`rcx` with masked `rflags` in `rdx` and `value` in
  `r11` on x86-64; `x16`/`x17` on AArch64), executes release-store `state: 2 -> 0` strictly after the final read from
  `ctx` and before `mov rsp, rax; push rdx; popfq; mov rax, r11; jmp rcx` (or `mov sp, x16; br x17`), clears `DF`/`AC`,
  and reloads declared selectors.
- **C6, stubs:** the verifier rebuilds each stub from its declaration and compares bytes, relocations, section flags,
  and page limits with the object file.
- **C7, one fault site and `EC == 0x25`:** a module has at most one `a64-copy-from-user!` site with one `LDTRB`, and
  the `user-copy-fixup` vector verifies both `ESR_EL1.EC == 0x25` and `ELR_EL1` equality with that single load address
  before redirecting to cleanup.
- **C8, probes:** opcodes `std` and `sgdt-m` appear only in declared probes, which contain only the listed steps.

**State transfer and conversions (S3-8d, S3-8e)**

- **D1, single writer:** each profile word has one store, inside the probe, fed by `CPUID`, `XGETBV`, or the probe's
  own `FXSAVE64` buffer. A store to a profile word in unreachable code is rejected. The probe also zeroes the
  `MXCSR_MASK` field before `FXSAVE64`; the verifier trusts the compiler for that, because every x86-64 CPU writes the
  field.
- **D2, guarded transfer:** the length, alignment, mask, and reserved-bit checks control every save and restore (with
  hosted `fp-env-leave!` using either user-mode stack `FXSAVE64` `MXCSR_MASK` with `0x0000FFBF` zero-mask fallback or
  conservative static `0x0000FFBF` with `FXSAVE64` fallback whenever DAZ bit 6 is set, never static `0x0000FFFF`, and
  AArch64 preserving non-clear `FPCR` bits), and every state word and `q`-pair access is bound to the guarded buffer
  at its exact offset and width.
  - One dataflow over symbolic values checks both architectures. A fact belongs to a value, not to a register, so copies,
    spills, joins, and loops keep it, and overwriting a register or slot cannot leave a stale one.
  - Any instruction that writes the stack pointer in a way the analysis does not model drops every fact about the stack.
  - Buffers may be parameters, static rows, local buffers, or slices of them with constant or checked offsets.
  - An AArch64 transfer that has started must move all 16 `q` pairs, `FPSR`, and `FPCR` on every path to a return.
- **D3, constant-time boundary (fail closed):** Level B constant-time verification (`--ct-check`) intentionally fails
  closed on FPU state transfer and FP-control instructions (`stmxcsr`, `ldmxcsr`, `fxsave64`, `xsave64`, and AArch64
  FPCR/FPSR `mrs`/`msr`), rather than propagating hidden FP status/control taint. Constant-time cryptographic kernels
  do not use these forms.
- **E1, ISA tags:** `vcvttps2dq-yy` and `vpackssdw-xxx` appear only in leaves whose declared tags include `avx2`.

**Trusted and not proven:** descriptor-table contents, model-specific register setup, interrupt-stack assignment (TSS
`RSP0`/IST non-overlap with saved `KCtx` stacks), `KCtx` post-publication lifetime (resuming a `KCtx` only from a trap
or fault taken after its `kctx-run!` transfer has left Ring 0 / EL1, never concurrently from another CPU while the
saving CPU still uses that stack unless a separate transfer stack is used), external or DMA non-aliasing of `KCtx`
memory, page tables (including `kernel_cr3`/`user_cr3`), `:kernel-return any` handlers, linker-script symbols, raw
`stack-at` addresses, and the hardware itself. Boot tests exercise these. `alien-lean --alien-s` rejects every form in
S3-8b to S3-8d. The S3-8a accessors extract as slice accesses.

## 11. Landing Order and Gates

- **S3-8a** needs S3-1. It lands first because the kernel and most audio conversions need it.
- **S3-8b** needs S3-6 and, for its AArch64 half, flat EL1 support.
- **S3-8c** needs S3-8b for `KCtx` and vector slots, and S3-8a for linker symbols.
- **S3-8d** needs S3-2 and S3-3's private profile words. It can run in parallel with S3-8b and S3-8c.
- **S3-8e** needs S3-3b and S3-3. It is independent of the others.

Each sub-wave has one primary suite under `tests/multi_target/freestanding/` (proposed), wired into
[`tools/xa_run_tests.aln`](../../../tools/xa_run_tests.aln):

- `alien_s_s3_struct_array_test.aln`, with `alien_s_s3_struct_array_flow_test.aln` and `alien_s_s3_struct_array_fuzz_test.aln`
  for the [verifier's abstract domain](alien-s-struct-array-verifier-domain.md)
- `alien_s_s3_trap_entry_test.aln`
- `alien_s_s3_stack_pivot_test.aln`
- `alien_s_s3_fpu_state_test.aln`
- `alien_s_s3_pcm_convert_test.aln`

Every sub-wave must also pass:

- the landing gates of the parent design, Section 4.2;
- `+0 B` on [`hello_pure.aln`](../../../examples/hello_pure.aln) and on every existing freestanding object that uses
  no new form;
- at least one forged-MIR or forged-object test per obligation in Section 10, each failing for its own reason;
- encoder comparison with GNU `as` for x86-64 and `clang` for AArch64, over low, high, `rsp`-class, and `rbp`-class
  registers;
- one real conversion in the same change, so no primitive lands without a user;
- for boot and trap code, no growth in the final guest image beyond 1%, and the 2% cost gate of Section 4.7.

A C or assembly file is deleted only in the change that passes its existing test suite with the `.als` replacement.

## 12. File Inventory

This covers every tracked `.c`, `.h`, and `.S` file in the two trees on live `origin/main` (`a7901124ba`): 18 files
(`2,695` lines) in `examples/alien_os/` and 35 files (`6,886` lines) in `ext/audio_rt/`. Reproduce it with:

```sh
git ls-files examples/alien_os ext/audio_rt | grep -E '\.(c|h|S|s)$' | xargs wc -l
```

### 12.1 AlienOS: Deletable After S3-8

Assembly, 12 files and `1,480` lines, which is all of it:

- `boot_stage1/stage1_kvm_entry.S` (79): S3-8a for `.bss` bounds, S3-8c.
- `boot_x64/boot_entry.S` (288): S3-8a, S3-8b, S3-8c.
- `boot_x64/boot_probe.S` (10): S3-8c.
- `boot_x64/ring3/user_entry.S` (107): S3-8b, S3-8c.
- `boot_x64/ring3/user_start.S` (7): S3-8c.
- `boot_x64/user_images.S` (12): S3-8c fault probes.
- `desktop_hw/desktop_hw_entry.S` (195): S3-8b, S3-8c.
- `embedded/freestanding/start_a64.S` (19): S3-8c.
- `embedded/freestanding/start_x64.S` (18): S3-8c.
- `smp_net_x64/smp_entry.S` (341): S3-8a, S3-8b, S3-8c.
- `unified_a64/entry_a64.S` (397): S3-8a, S3-8b, S3-8c.
- `unified_a64/user_a64_start.S` (7): S3-8c.

C, 1 file and `73` lines, plus the code it includes:

- `unified_x64/kcapstone.c` (73): S3-8a, with S3-7 atomics.
- Included files, 5 and `1,628` lines, which the command above does not count:
  - `unified_x64/kcapstone_afs.inc` (579).
  - `unified_x64/capstone_ktest/`: `kcapstone_fs_tests.inc` (395), `kcapstone_w1_tests.inc` (287),
    `kcapstone_w2_tests.inc` (18), and `kcapstone_w3_tests.inc` (349).

Two conversions change a frame layout that `.aln` code also reads. The desktop dispatcher moves from its 160-byte
frame to `TrapFrame`, and the boot guest's saved user registers move to `TrapFrame` order. Those readers change in the
same commit.

### 12.2 AlienOS: Not Blocked by the Compiler

One file here needs nothing from S3-8, and it stays C on purpose.

- **The rival baseline, `smp_net_x64/net_c.c` (773 lines). It stays C, because C is what it measures.** The same
  kernel glue links against this twin and against the Alien-S blob, and the leaf benchmark and the security parity
  probe both compare the two, so converting it would delete the comparison.
- **The host baselines are not in this class, and they have moved.** `net_linux` measures Linux loopback and
  socketpair round trips and `linux_baseline` measures a raw syscall and `sched_yield`; neither measures C, so both
  now make the same calls from Alien, with the measured loops in Typed Alien-S leaves. The twin's layout header is
  rendered into the work directory from `smp_net_abi.aln` instead of being checked in.

### 12.3 Audio

**Deletable after S3-8a with S3-1, 3 files and `411` lines:**

- `android/`: `adsp_aaudio_duplex.c` (162). The core's and the host adapter's C files are gone, since a Typed Alien-S
  module can call the NDK and pass it callbacks. Both public headers are generated for each build by
  [`emit_adsp_aaudio_h.aln`](../../../ext/audio_rt/android/emit_adsp_aaudio_h.aln) and
  [`emit_adsp_aaudio_duplex_h.aln`](../../../ext/audio_rt/android/emit_adsp_aaudio_duplex_h.aln).
- `apple/`: `adsp_coreaudio_core.c` (140). `adsp_auv3_render_c.c` (159) and `adsp_coreaudio_duplex.c` (95) are gone,
  `adsp_coreaudio.h` (173) and `adsp_coreaudio_duplex.h` (99) are generated by
  [`adsp_coreaudio_abi.aln`](../../../ext/audio_rt/apple/adsp_coreaudio_abi.aln), and `adsp_auv3.h` is generated for
  each build by [`adsp_auv3_abi.aln`](../../../ext/audio_rt/apple/adsp_auv3_abi.aln) with its lifecycle entry points
  in [`adsp_auv3_lifecycle_leaf_s.als`](../../../ext/audio_rt/apple/adsp_auv3_lifecycle_leaf_s.als). The host adapter's
  C file is gone, since a Typed Alien-S module can call AudioToolbox and pass it the render callback.
- `linux/`: nothing. The periodic harness was here, but it is a development tool rather than a stream host, so it
  moved to hosted Alien ([`adsp_linux_periodic.aln`](../../../ext/audio_rt/linux/adsp_linux_periodic.aln)), which
  already has C function-pointer calls and threads.
- `native/`: nothing. The media gate's C file is gone, since typed C callbacks let the Typed
  Alien-S leaves run the embedder's hooks and kernel themselves, and `--emit-struct-defs` writes its header. The leaf
  headers that used to sit here are gone already, because each build generates them with `--emit-header` beside the
  object it links.
- Shared headers: `adsp_abi.h` is generated structurally by [`adsp_abi_gen.aln`](../../../ext/audio_rt/adsp_abi_gen.aln).
  `adsp_oracle_x64.h` and `adsp_fp_a64.h` are gone, since both FP wrappers are encoded objects now, so neither needed S3-8d.

Conditions:

- The Oboe C++ host and the AUv3 Objective-C wrapper still include some of these headers. Builds generate them with
  `--emit-struct-defs`, plus a small Alien generator for constants, as
  [`kabi_render.aln`](../../../examples/alien_os/unified_x64/kabi_render.aln) does for the kernel.
- The Oboe host itself, [`adsp_oboe_host.hpp`](../../../ext/audio_rt/android/adsp_oboe_host.hpp), stays C++ for the
  same reason the AUv3 wrapper stays Objective-C. It derives from `oboe::AudioStreamDataCallback` and
  `oboe::AudioStreamErrorCallback`, overrides their virtuals, and calls methods on `oboe::AudioStream`, and Typed
  Alien-S has no C++ classes, no vtables, and not yet even `extern-fn` or function-pointer calls. The comparator arm
  therefore also keeps its render call, the `adsp_aa_*` and gate calls, and the `__atomic_*` gate and counters in C++,
  where the sanitizers can see them. Its pure parts already run in Alien-S: the comparator validates callbacks with
  `adsp_aa_validate_cb` and zeroes output with `adsp_aa_zero_u32`. Those are thin exported wrappers in the AAudio
  core around `adsp_s_sh_aa_validate_cb` and `adsp_s_sh_zero_u32`, the same leaves the core itself uses, so both arms
  share one validator instead of carrying a C++ copy. The wrappers matter because the leaves are hidden: inline code
  in a public header cannot reference a hidden symbol across a shared-library boundary, and it should not depend on
  where a private leaf header happens to sit either. Crossing that boundary cannot wait for the audio thread, so the
  comparator constructor runs each wrapper, and the frame-range recorder beside them, once on the control thread. A
  lazily linked application has then resolved every call the callback makes before the first callback arrives.
  Zero frames, a zero count, and null stats make those constructor calls no-ops, and a volatile sink keeps the
  optimizer from discarding them. Linking with `-Wl,-z,now` is still worth doing, because it also covers libc and
  the render function's own dependencies, but the host no longer depends on the application doing so.
- The host files call AAudio, CoreAudio, and pthread through `extern-c`. Each needs a run on its real platform before
  the C version is deleted.
- The hosted route doesn't extend to the other files. A hosted module carries a garbage-collected runtime, which must
  not run on an AAudio, CoreAudio or plugin host's audio thread, and `call-c-fn` is rejected under `--freestanding`.

**Also need Typed Alien-S objects for Windows x64, 8 files and `2,335` lines:**

- `native/`: `adsp_gate.c` (120), `adsp_gate.h` (309),
  `adsp_swap_rack.c` (185), and `adsp_swap_rack.h` (348). (`adsp_fifo.c` deleted; `adsp_fifo.h` deleted and
  generated by `emit_adsp_fifo_h.aln`.)
- `clap/`: `adsp_clap_adapter.c` (549) and `adsp_clap_adapter.h` (412).
- `windows/`: `adsp_wasapi.c` (188) and `adsp_wasapi.h` (224).

Each shim header holds C copies of the Alien-S leaves its C file calls on `_WIN32`, behind
`ADSP_WIN32_INLINE_LEAVES`, and the WASAPI code depends on them.
S3-8a covers everything else these files need, so POSIX builds can switch first. The C must stay until Windows objects
exist.

**Stays C, 1 file and `156` lines:**

- `linux/adsp_rt_interpose.c` (156). `linux/adsp_rt_interpose_s.als` is the
  interposer now. Alien-S leaves have no unwind tables, so the C file must define every function that can be a
  cancellation point, or a canceled thread would skip its destructors. It must also define variadic functions such as
  `printf` and glibc's names with a leading underscore, and it holds a constructor and initial-exec thread-local storage
  in a shared library.

**S3-8e deletes none of these files,** because none of them converts `i16` samples.

## 13. Decisions and Alternatives

- **Inline assembly:** rejected. It would remove these files quickly, but the verifier could check nothing inside it.
- **A 16-bit and 32-bit code generator:** rejected. It needs new register models, encoders, and proofs for a few
  hundred lines of code that rarely change. Templates give an exact comparison instead.
- **Tracking writes to the trap frame:** rejected. It would need rules for every store in every callee. One exit check
  is smaller and covers more.
- **A new frame pointer type:** rejected. A 176-byte slice already has the bounds and no-escape rules the frame needs.
- **Truncation without an opcode:** rejected on the measurement in Section 7.3.
- **Dropping truncation and keeping ties to even:** rejected. Code that ports a C cast needs exact truncation, and
  NEON provides it in one instruction.
- **Claiming the Windows files as unlocked:** rejected. Their C fallbacks are still the only working path there.

## 14. Risks

- **Exit checks cost too much on the trap path.** Test: the 2% gate in S3-8b. If it fails, hot handlers take a
  read-only frame, which needs no checks, and only context switches keep them.
- **A template is wrong in both the compiler and the verifier.** Test: comparison with GNU `as` output, and boots on
  KVM and QEMU. Matching templates alone are not evidence of correctness.
- **The boot stubs prove too narrow for a new guest.** Then the new layout needs a reviewed template change. That is
  the intended cost.
- **Stackless leaves run out of registers.** Compilation fails with the name of the leaf. Moving work after
  `stack-enter!` is the fix.
