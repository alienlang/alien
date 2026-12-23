<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-os-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../assets/alien-os-icon.svg">
    <img src="../../assets/alien-os-icon.svg" alt="AlienOS icon" width="44">
  </picture>
</p>

# AlienOS: Capability-Actor Microkernel Architecture, Typed Alien-S Evolution, MIR Verifier Hardening & Wasm32 Prototype Design

- **Status**: Approved v2.1 (Iterated to unanimous cross-model convergence)
- **Scope**:
  - Architectural blueprint for a clean-slate operating system running on a full Alien stack (Layer 0 bare-metal `Alien-S` microkernel, Layer 1 hardware-isolated actor domains, Layer 2 optional verified-MIR Software-Isolated Processes).
  - Proposed Phase S1 **Typed Alien-S** compiler upgrades (`src/xa_air_rt_expand.aln`, `src/xa_air_rt.aln`, `src/xa_air_rt_link.aln`, `src/xa_be_a64_abi.aln`, `docs/alien-s.md`, `tests/alien_s/`, `tests/alien_s_*`) directly useful for Alien's own native runtime and low-level systems work.
  - Proposed Phase V1 **`alien-ir-verify` MIR verifier** soundness upgrades (`tools/ir_verify/`, `src/xa_comp_mod_mprelude.aln`, `docs/internals.md`) closing two documented open boundaries: jump-table index bounds (`xjtbl_*`) and unprivileged `call.rt` allowlist + argument provenance checks.
  - Runnable prototype (`examples/alien_os/` + `tests/alien_s_os_selftest.aln`) combining hosted native `Alien-S` Layer-0 kernel primitives (verified on x86-64 and AArch64) with a pure-Alien capability/actor microkernel model and a zero-server interactive **`--target wasm32-web`** browser + Node.js demo.
- **App API & SDK**: The capability-injected two-tier application interface (Tier 1 `os`, Tier 2 `os_sys` over the 15 Layer-0 syscalls of section 2.2), the portable reference microkernel driver, the stateful kernel-service ABI and the host adapter are specified in [`docs/os.md`](../../os.md); the sample apps `app-cat`, `app-pipe` and `app-monitor` run in the shell and Wasm demo of section 5 via `apps` and `run <app> [args]`.
- **Hardware KVM Guests & Formal Verification**: Bare-metal x86-64 KVM execution (checked S2 MMIO/fences, 8/16-bit checked MMIO & privileged ISA intrinsics, plus freestanding KVM boot, SMP+Net, unified, and microkernel guests) and formal proofs live in [`docs/os-boot.md`](../../os-boot.md) (Ring-3 ELF64 + AlienFS + warm replay), [`docs/designs/os/alien-os-smp-net.md`](alien-os-smp-net.md) (1-4 vCPU SMP + VirtIO-Net), [`examples/alien_os/unified_x64/README.md`](../../../examples/alien_os/unified_x64/README.md) (unified 1-4 vCPU preemptive SMP + XSAVE + ELF64 spawn + IRQ-driven VirtIO-Blk/Net/GPU 2D/Input + 32-slot generation-bearing `CapHandle`), [`bench/alien_os/kvm/README.md`](../../../bench/alien_os/kvm/README.md) (K1 Ring-0 syscall microkernel), [`bench/alien_os/kvm_md/README.md`](../../../bench/alien_os/kvm_md/README.md) (K3 multi-domain HW-MMU microkernel), [`bench/alien_os/density/README.md`](../../../bench/alien_os/density/README.md) (K4 1,000-domain density KVM + ACR/Go), [`docs/os-formal.md`](../../os-formal.md) (Init-only Lean 4.36.0 proofs: 38/38 headline invariants, 215 public / 389 total theorems, 0 `sorry`), and [`docs/designs/os/alien-os-formal-extract.md`](alien-os-formal-extract.md) (extracted S1 refinement & SMP proofs).
- **Verified OS Subsystems**: Companion designs and Lean-checked decision kernels built on the shared `lib/os_sys.aln` spine live in [`docs/designs/os/alien-fs-proven-access-design.md`](alien-fs-proven-access-design.md) (AlienFS CoW log & `AOSP1` proven access, `make verify-alienfs`), [`docs/designs/os/alien-os-hw-hal-design.md`](alien-os-hw-hal-design.md) (HW-HAL `AOSH1` device access, FDT/ACPI parsers & `DevOutcome` ABI, `make verify-alienhal` / `make test-os-hal`), [`docs/designs/os/alien-os-boot-pkg-keystore-design.md`](alien-os-boot-pkg-keystore-design.md) (measured boot, `AOSC` dual-mirror boot control, packages & keystore, `make verify-alienboot`), [`docs/designs/os/alien-os-desktop-shell-design.md`](alien-os-desktop-shell-design.md) (`AOSD1` desktop decision kernel & domain range 14..17, `make verify-os-ui` / `make test-os-desktop`), and [`docs/designs/os/alien-os-networking-design.md`](alien-os-networking-design.md) (AlienNet `AOSN1` proven egress & L2/L3/DNS codecs, `make verify-aliennet`).
- **Core Alien Impact**: No runtime regressions on existing Alien programs (to be measured before merge); zero new external dependencies; strict Wave R0 file/function size caps (`max-waivers 0`); exact Stage-2 == Stage-3 fixed point preserved.

---

## 1. Motivation, Architectural Thesis, Threat Model & Non-Goals

### 1.1 Architectural Thesis

Building a POSIX-style monolithic kernel in high-level Alien would fight the language at every turn (61-bit tagged fixnums, generational copying GC, safepoints, heap-boxed structs, and hosted OS PAL assumptions). Building a **clean-slate capability + actor microkernel OS** on a **two-tier `Alien-S` + `Alien` stack** instead aligns with Alien's core properties:

1. **Full-stack native toolchain ownership**: Alien compiles directly through `AIR-H -> AIR-L -> x86-64 / AArch64 / Wasm32` with its own direct assembler and zero LLVM/GCC/libc runtime dependencies. The OS project controls calling conventions, trap frames, per-CPU registers, and bare-metal image layouts directly.
2. **Existing two-language systems/application split**:
   - **Typed `Alien-S`** (`src/xa_air_rt_expand.aln`, `docs/alien-s.md`) lowers directly to `noguard` `AIR-L` routines with unboxed 64-bit scalars, zero GC, zero implicit allocation, and automatic difference-constraint bounds-check elimination.
   - **High-level Alien** provides gradual/strict static typing (`--strict-types`), ADTs, traits, linear/unique `!T` values (FBIP), static effect/capability tracking (`!io`, `!ffi`, `!pure`, `!e`), ACR isolated-heap green actors with supervision trees, and formal verification (`alien-verify`, Lean 4 `--verify`, `alien-ir-verify`).
3. **Domain + actor composition matches microkernel OS structure**:
   - Hardware MMU/IOMMU domains isolate mutually distrusting subsystems (drivers, filesystems, apps), while ACR green actors provide cheap per-actor isolated heaps and supervision trees inside each domain.
   - Linear `!T` buffers turn Alien's existing Linux `MREMAP_DONTUNMAP` zero-copy move into a first-class OS page-ownership transfer syscall with compile-time use-after-move prevention.
4. **Existing pure-Alien vertical stack**: Cryptography/TLS/QUIC (`crypto`, `acr_tls`, `acr_quic`), transactional storage/SQL/WAL (`db`), HTTP/2/3 (`acr_http`), UI engine (`touch`), DWARF debug info (`-g`), and embedded JIT/sandboxing (`xa-jit-sandbox`) mean a full Alien OS userspace does not start from zero.

### 1.2 Threat Model

**In Scope**:
- Faulty or compromised device drivers (crashing, leaking memory, issuing rogue DMA, or attempting out-of-bounds buffer access).
- Mutually distrusting user domains attempting unauthorized syscalls, capability forgery, capability escalation, or use-after-move on transferred IPC buffers.
- Adversarial or miscompiled unprivileged x86-64 MIR attempting to jump outside a switch jump table (`xjtbl_*`), invoke privileged internal runtime/PAL routines (`rt_pal_*`, `rt_gc_run`, `rt_w1s_*`, `rt_acr_reactor_*`), or pass forged frame/TC/code-label pointers to runtime entry points.
- Memory-safety bugs in low-level `Alien-S` kernel/runtime leaves (slice OOB, negative-index offset bypasses, read-only slice mutation, or accidental allocation/GC safepoints inside leaf routines).

**Explicit Non-Goals**:
- POSIX binary compatibility, `fork()` semantics, or emulating Linux `/proc` / `ioctl` interfaces.
- Running high-level GC-managed Alien directly inside Ring-0/EL1 interrupt service routines (ISRs) or physical frame allocators.
- Dropping hardware MMU / IOMMU isolation on Day 1: language-only Software-Isolated Processes (SIPs) are strictly gated on Layer 2 after closing the entire verifier TCB.
- General physical hardware bring-up (ACPI/PCI enumeration, bare-metal board firmware) and first-class freestanding compiler targets (`*-none`), atomic slice ops, and ISR calling conventions (tracked as follow-up work; see the Hardware KVM Guests links above for the shipped x86-64 `/dev/kvm` guests).
- Physical/hardware side channels (power DPA, EM, speculative execution beyond architectural isolation) and CompCert-level verified compilation of all optimizer passes.

---

## 2. Three-Layer AlienOS Architecture

**AlienOS 3-Layer Capability-Actor Microkernel** (`x86-64` · `AArch64` · `Wasm32` · zero `libc`):

<blockquote>

**`LAYER 2` · Verified-MIR SIPs (Future, Optional)**

- **Trust boundary:** Shared trust domains gated on a closed `alien-ir-verify` TCB and sound `--strict-types` / effect checking.
- **Fast path:** Optional in-address-space linear `!T` channel handoff with zero copies and no cross-address-space TLB shootdown.

</blockquote>

<blockquote>

**`LAYER 1` · Hardware-Isolated MMU + IOMMU Domains (ACR)**

- **Isolation:** One hardware MMU/IOMMU address space per domain hosting one or more ACR green actors.
- **Services:** Init & Supervisor (`cap` / restart), Drivers (`UART`, Timer, `Net`), Storage (`RamFS`, `AlienDB`), and Shell & UI (`os`, `touch`).
- **Transport:** Cross-domain Layer-0 IPC descriptor rings over the AlienOS PAL (`~15` syscalls) with zero-copy linear `!u8-vec` / `!dma-buf` page transfer (TLB + IOMMU sync).

</blockquote>

<blockquote>

**`LAYER 0` · Bare-Metal Typed `Alien-S` Microkernel (`~10-25 KLOC`, Zero GC)**

- **Core primitives:** Unboxed 64-bit scalars with static bounds checks, boot, physical frame bitmap allocator, MMU/IOMMU page tables, and IRQ/Timer handling.
- **Context & capabilities:** Per-CPU trap/context switch (`x86-64` `swapgs` / `AArch64` `TPIDR_EL0` & `TPIDR_EL1`), object & capability tables (`64`-bit monotonic epochs, attenuation), pinned non-GC DMA slabs, and bounded IPC descriptor rings.

</blockquote>

<blockquote>

**`VERIFICATION & WASM32` · Hardening & Browser Kernel**

- **Verification & safety:** `alien-ir-verify` (`xjtbl` bounds + `call.rt` allowlist & provenance), Lean 4 proofs, static `!io`/`!ffi` capabilities, and deterministic `Stage-2 == Stage-3` builds.
- **Wasm32 browser kernel:** Same microkernel model compiled to `wasm32-web` (zero-server browser & Node.js) through `AIR-H -> AIR-L -> x86-64 / AArch64 / Wasm32`.

</blockquote>

### 2.1 Layer 0: Tiny Bare-Metal `Alien-S` Microkernel
- Written in **Typed `Alien-S`** plus minimal target-specific ISA/trap shims (`iretq`/`eret`, `cr3`/`ttbr`, `swapgs` on x86-64 / `TPIDR_EL0` & `TPIDR_EL1` on AArch64, port/MSR access).
- **Zero GC, zero heap allocation on trap paths, `noguard` leaves, statically bounded call depth**: no `val` tags, no BigInt promotion, no `xa-try` unwinding.
- **Core Kernel Objects (4 primitives)**:
  1. **Physical Frame Allocator**: Bitmap-backed 4 KiB page allocator using `ctz`/`clz` on 64-bit words; tracks owning `domain_id`, pin/DMA refcount, and linear transfer state per frame.
  2. **Address Space & IOMMU Domain**: Hardware page tables (`PTE` 64-bit bitfields with `R/W/X/USER/NX/DMA` flags) and pinned, physically contiguous non-GC DMA slabs (`!dma-buf`).
  3. **Object Table & Capability Table (Explicit Lineage & ABA-Free Epochs)**:
     - Authoritative **64-bit monotonic epochs** live in a kernel `ObjectTable` (indexed by `obj_id`, storing `obj_epoch:u64`, `kind:u16`, `state:u16`, `owner_dom:u32`). Epoch saturation (`UINT64_MAX`) permanently retires the object and fails closed (preventing ABA stale-handle resurrection).
     - Each domain's `CapTable` holds fixed-layout slots (`CapSlot`: `obj_id:u64`, `obj_epoch:u64`, `rights:u32`, `slot_epoch:u32`, `kind:u16`, `flags:u16`).
     - **Derivation** creates a new slot pointing to the same `(obj_id, obj_epoch)` with monotonically attenuated rights (`child_rights = parent_rights & mask`, requiring `GRANT` on the parent).
     - **Revocation semantics (two explicit O(1) operations)**:
       - *Per-object revoke-all*: increments `ObjectTable[obj_id].obj_epoch` (O(1)), immediately invalidating the root capability and all derived capabilities to that object on their next lookup (`cap.obj_epoch != obj.obj_epoch`).
       - *Per-slot revoke*: clears a single `CapSlot` and bumps `slot_epoch` (saturating fail-closed at `UINT32_MAX` by permanently retiring the slot), invalidating only that handle without affecting siblings.
       - *Selective subtree revocation* (Capability Derivation Tree / CDT) is intentionally omitted from Layer 0 v1 to keep revocation O(1) and bounded-memory; it can be layered on later if needed.
  4. **Zero-Copy Linear IPC Ring**: Bounded power-of-two ring (`IpcRingHdr` + `IpcDesc`). Sending a linear page across domains:
     - Unmaps the page from the sender's MMU page table (and IOMMU if DMA-mapped),
     - Executes SMP CPU **TLB shootdown** + **IOMMU IOTLB invalidation** and waits for **outstanding DMA quiescence** (pin refcount == 0),
     - Only then maps the page into the receiver's address space and publishes the descriptor on the receiver's ring.
     - Any subsequent sender virtual access faults in the MMU; the kernel page-fault handler recognizes the domain's moved-tombstone PTE marker and translates the fault into a clean domain-visible `ERR_MOVED` trap (while well-typed Alien user code also rejects use-after-move statically via `!T` uniqueness).

### 2.2 Layer 1: Hardware-Isolated Actor Domains & Cross-Domain Transport
- **Domain vs. Actor boundary (explicit separation)**:
  - A **Domain** is a hardware MMU/IOMMU protection boundary with its own address space, `CapTable`, and resource quotas.
  - Inside a single Domain, Alien's existing **ACR runtime** (`src/xa_acr_runtime*.aln`) runs its normal shared-memory worker threads, TCs, per-actor isolated heaps, mailboxes, and supervision trees (backed by a thin ~15-syscall **AlienOS PAL** replacing Linux/Apple/Windows syscalls in `src/xa_air_rt_pal*.aln`: `os_mem_alloc_pages`, `os_mem_unmap`, `os_dma_alloc_pinned`, `os_cap_derive`, `os_cap_revoke`, `os_cap_inspect`, `os_ipc_send_move`, `os_ipc_recv`, `os_ipc_wait`, `os_domain_spawn`, `os_domain_kill`, `os_irq_register`, `os_irq_ack`, `os_clock_ns`, `os_yield`).
  - **Cross-domain communication** does NOT share ACR worker queues or TCs; it crosses through Layer 0's `IpcRing` endpoints, surfaced inside ACR as typed proxy `(pid M)` channels whose messages travel over `os_ipc_send_move` / `os_ipc_recv`.
- **Crash isolation & safe reclamation**: When a driver or service domain faults (trap, OOM, fuel exhaustion, bad capability, invalid DMA), Layer 0 halts its threads, quiesces/cancels its IOMMU DMA mappings, performs SMP TLB/IOTLB shootdown, revokes its capability slots, reclaims its physical frames, and delivers a typed exit notification to the parent supervisor domain, which spawns a fresh instance while sibling domains continue uninterrupted.

### 2.3 Layer 2: Verified-MIR SIPs (Explicit Readiness Gate)
Co-locating mutually distrusting services in one address space (eliminating cross-address-space TLB shootdowns on IPC; actual latency to be benchmarked once built) is ONLY permitted once **all four** readiness criteria hold:
1. `alien-ir-verify` enforces a closed unprivileged MIR TCB (strict capability-indexed `rt_*` allowlist, verified argument/window provenance, verified jump-table bounds bound to emitted table bytes, and closed frame/TC/memory provenance).
2. `--strict-types` closes gradual/effect leaks into capability-bearing types (no `any`/`!dyn` laundering, typed `spawn`/`self`/`recv`, typed `get`).
3. Deterministic fuel/stack/memory budgets enforced across back-edges and allocations.
4. Formally verified kernel/runtime boundary routines (`alien-verify` / Lean 4 `0 sorry`).

---

## 3. Proposed Typed `Alien-S` Upgrades (Phase S1: This PR; Phase S2: Roadmap)

Phase S1 fulfills the roadmap in [`docs/alien-s.md`](../../alien-s.md) (`clz`/`umulh`, plain-data struct layouts, and typed leaf calls with explicit no-allocation boundaries), lowers through `AIR-L` on **both x86-64 and AArch64**, passes `xa-air-verify-mod-opts` (`noguard`, zero `val`/GC/caps), and directly benefits Alien's native runtime as well as OS primitives.

### 3.1 Phase S1 Specification (`src/xa_air_rt_expand.aln`, `src/xa_air_rt.aln`, `src/xa_air_rt_link.aln`, `src/xa_be_a64_abi.aln`)

#### S1.1 Total 64-bit ALU Intrinsics & Hardware Prerequisites
Add seven total, non-trapping `i64` operations to `xa-air-rt-s-expr-type` (all backed by existing `AIR-L` ops in `src/xa_air_rt.aln` and both backends):
- **Baseline-ISA, ISR-safe (no FP/SIMD registers, no optional CPUID bits)**:
  - Existing `(ctz x)` (already in `docs/alien-s.md`, returning `64` for `0`; baseline `bsf` + zero check on x86-64, `rbit` + `clz` on AArch64) and new `(clz x)` (returning `64` for `0`; baseline `bsr` + `cmove 127` + `xor 63` on x86-64, `clz` on AArch64, requiring no `LZCNT`/`TZCNT`).
  - `(bswap64 x)` -> 64-bit byte-order reversal (lowers to `l.bswap` i64: `bswap` on x64, `rev` on AArch64).
  - `(bit-not x)` -> 64-bit bitwise complement (lowers to `(xor x -1)`).
  - `(neg x)` -> 64-bit wrapping two's-complement negation (lowers to `l.neg`).
  - `(umulh a b)` / `(mulh a b)` -> high 64 bits of unsigned/signed 64x64->128 product (lowers to `l.umulh` / `l.mulh`: `mul`/`imul` on x64, `umulh`/`smulh` on AArch64).
- **Non-ISR-safe / CPU-prerequisite op (explicitly documented)**:
  - `(popcnt x)` -> population count (`0..64`; lowers to `l.popcnt`). On x86-64 this emits `popcnt` (`op 69`, requiring CPUID `ECX[23]` `POPCNT` support); on AArch64 (`src/xa_be_a64_isel_b.aln`) it requires enabled FP/SIMD access and uses `v31` (`fmov`/`cnt.8b`/`addv.8b`). Therefore `popcnt` is classified as **normal-context only** (not ISR-safe without FP/SIMD save or a SWAR fallback in Phase S2).

#### S1.2 Checked Multi-Width Little-Endian Slice Loads & Stores with BCE
Generalize `xa-air-rt-s-check-mode` (`src/xa_air_rt_expand.aln`), `xa-air-rt-s-idx-specs` (`src/xa_air_rt.aln`), and the runtime shaker (`src/xa_air_rt_link.aln:735`) to widths `w in {1, 2, 4, 8}`:
- **Loads (on `(slice u8)` or `(slice u8 mut)`)**:
  - `(load-u16 s i)` -> zero-extended 16-bit LE read (`i64` in `0..65535`); checks `len >= 2` and `0 <= i <= len - 2`.
  - `(load-u32 s i)` -> zero-extended 32-bit LE read (`i64` in `0..4294967295`); checks `len >= 4` and `0 <= i <= len - 4`.
  - `(load-u64 s i)` -> 64-bit LE read (`i64` bit pattern); checks `len >= 8` and `0 <= i <= len - 8`.
  - *x86-64 zero-extension verification*: Because `op 143` (`movsx-rm16`) sign-extends `i16` loads in `xa-be-x64-load-i16-safe`, `load-u16` explicitly emits `(zext i64 (load i16 ...))` (masking with `0xFFFF` on x86-64 / `ldrh` on AArch64) and is tested with `0x8000` (`32768`) and `0xFFFF` (`65535`) on both targets (and `0x80000000` / `0xFFFFFFFF` for `load-u32`).
- **Stores (on `(slice u8 mut)` only; rejected on read-only `(slice u8)`)**:
  - `(put! s i v)`: `w=1`, checks `0 <= v <= 255` (traps `bounds` otherwise).
  - `(put-u16! s i v)`: `w=2`, checks `0 <= v <= 65535` (traps `bounds` otherwise).
  - `(put-u32! s i v)`: `w=4`, checks `0 <= v <= 4294967295` (traps `bounds` otherwise).
  - `(put-u64! s i v)`: `w=8`, accepts any 64-bit `i64` bit pattern.
- **Overflow-safe index guard rule** (generalizing `"sub8"` in `xa-air-rt-s-guards-loop` to `("subk" len k)` for any `k >= 2`):
  1. When `has-end` (`mode` in `{"both", "end"}`) and `k > 1`: trap `bounds` if `len < k` (signed), compute `lim = len - k` (non-negative, no wrap), trap `bounds` if `idx u> lim` (unsigned: simultaneously rejects negative `idx` and `idx > len - k`).
  2. When `mode == "neg"`: trap `bounds` if `idx < 0`.
  3. When `mode == "none"`: omit index guards (retaining value-range guard for `put!`/`put-u16!`/`put-u32!`).
- **Required compiler integration hooks (explicitly in scope)**:
  - Update `xa-air-rt-s-flow-syms` and `xa-air-rt-s-rel-pass` (`src/xa_air_rt_expand.aln`) so all new ops (`load-u16`, `load-u32`, `put-u16!`, `put-u32!`, `put-u64!`, `field-get`, `field-put!`) seed the relevance analysis for BCE.
  - Update `xa-air-rt-raw-scan-body` (`src/xa_air_rt_link.aln:735`) to retain `rt_prim_oob` for the new checked wrappers (`xa-s-load-w`, `xa-s-put-w`, `xa-s-field-load`, `xa-s-field-put`) and verify with a checked-only tree-shaking test.

#### S1.3 Plain-Data Fixed-Layout Structs over Normal-Memory Slices (`struct-layout`)
Deterministic fixed-layout record descriptors over normal-RAM/wire/IPC byte slices inside a Typed Alien-S module (`xa-air-rt-s-expand-mod`):
```lisp
(struct-layout CapSlot
  (obj-id     u64)   ;; offset 0,  size 8
  (obj-epoch  u64)   ;; offset 8,  size 8
  (rights     u32)   ;; offset 16, size 4
  (slot-epoch u32)   ;; offset 20, size 4
  (kind       u16)   ;; offset 24, size 2
  (flags      u16))  ;; offset 26, size 2 -> natural align 8, padded sizeof = 32

(struct-layout :packed RawHdr
  (tag u8)           ;; offset 0, size 1
  (len u32))         ;; offset 1, size 4 -> align 1, sizeof = 5
```
- **Scope note**: `:packed` and unaligned slice accesses target **normal RAM, wire formats, and IPC rings only** -- NEVER AArch64 Device/MMIO memory (which faults on unaligned accesses and requires Phase S2 volatile aligned slice views).
- Supported field types: `u8` (1B), `u16` (2B), `u32` (4B), `u64` / `i64` (8B).
- Layout rules: natural alignment by default (total `sizeof` rounded up to max field align), alignment `1` under `:packed`; reject duplicate struct names, duplicate field names, empty structs, unknown field types, or total `sizeof > 65536` bytes (guaranteeing `offset + w` always stays far below `2^31` for `xa-air-rt-s-small-p` and `imm32` displacements).
- Surface forms:
  - `(sizeof StructName)` and `(offsetof StructName field)` -> compile-time `i64` constants.
  - `(field-get StructName field slice base-off)` and `(field-put! StructName field mut-slice base-off val)`:
    - **Negative-`base-off` and overflow-safe bounds check**: Run `xa-air-rt-s-check-mode` on **`base-off`** with effective byte span `span = offset + w` (NOT on `(+ base-off offset)`!).
    - When Bellman-Ford bounds facts prove non-wrapping `0 <= base-off` and `base-off <= len - span` (e.g., via `len >= sizeof && 0 <= base-off && base-off <= len - sizeof` -- note: never via wrapping `base + sizeof <= len`), `mode` is `'none` and all index checks are elided.
    - Otherwise, check `base-off` BEFORE adding `offset` (under `both`/`end`: `len < span` then `base-off u> len - span`; under `neg`: `base-off < 0`). This closes the negative-`base-off` bypass (where `base-off = -4`, `offset = 8` would otherwise pass `(+ -4 8) >= 0`). Only inside the guarded continuation is the address `(+ base-off offset)` loaded/stored.

#### S1.4 Typed Leaf Calls (`call-leaf`) with No-GC / Acyclic DAG Enforcement
Allow a Typed Alien-S module (`xa-air-rt-s-expand-mod forms`) to declare `struct-layout` and `def` leaves that call each other via `(call-leaf callee arg...)`:
- **Static checks at expansion time**:
  - `callee` must be a `def` declared in the same Typed Alien-S module.
  - Leaf names must reject collisions with reserved runtime/assembler prefixes (`rt_`, `_`, `xa_`, `m4b_`, `acr_`, `xfn_`, `main`, `alien_`) and duplicate names within the module.
  - Exact arity & type match: `i64` takes `i64`; `(slice u8)` accepts `(slice u8)` or `(slice u8 mut)`; `(slice u8 mut)` accepts only `(slice u8 mut)`.
  - **ABI register cap**: Flattened ABI parameters per `def` are capped at `<= 6` `i64` words (always register-passed on both x86-64 System V and AArch64 AAPCS64, with zero stack-argument ABI edge cases).
  - **Aliasing discipline (honest contract)**: Reject passing the same slice parameter variable twice to one `call-leaf` when either target parameter is `mut` as a **caller-hygiene lint**. Distinct `(slice u8 mut)` parameters passed by an external caller MAY still overlap in memory; Typed Alien-S does **not** assume or emit `noalias` optimizations based on `mut`.
  - **Call-graph acyclicity (DAG check)**: Reject direct or mutual recursion cycles among `noguard` leaves via topological/DFS cycle check at module expansion time, guaranteeing statically bounded stack depth.
- **Lowering & Backend `nogc` Classification (Both x86-64 and AArch64)**:
  - Store `base` in the slice binding (`(list ptr len mut base)`) and pass `(base, len)` cleanly at `call-leaf` sites.
  - Lower `call-leaf` to AIR `call.rt` emitted via `xa-air-rt-emit1-attrs` with `(list (list "nogc" t))` (zero GC/caps effects), so `src/xa_be_a64_abi.aln:1668` sets `nogc-call-p = t` (`safepoint-p = nil`) while preserving full caller-saved ABI clobbers on both x86-64 and AArch64 without altering ordinary user `call` semantics.
  - Assert in tests on **both** x86-64 and AArch64 that lowered `call-leaf` instructions have `safepoint-p = nil`, `noguard`, zero `val` types, and zero GC/caps effects.

### 3.2 Phase S2 Status & Roadmap (Bare-Metal Enablement)
- **Shipped**: [Checked volatile MMIO accessors and hardware fences](../../alien-s.md#checked-mmio-and-hardware-fences) on byte slices lowering to `l.load.vol` / `l.store.vol` and `l.fence`; freestanding x86-64 KVM microkernel and boot images built from Typed Alien-S leaves ([`docs/os-boot.md`](../../os-boot.md), [`docs/designs/os/alien-os-smp-net.md`](alien-os-smp-net.md), K1/K3/K4 under `bench/alien_os/`); and Init-only Lean 4.36.0 proofs of 38/38 headline invariants across Layer-0, hardware paths, the SDK, and the Layer-1 snapshot validator ([`docs/os-formal.md`](../../os-formal.md)).
- **Remaining follow-up work**: first-class freestanding compiler targets (`--target x86_64-none`, `--target aarch64-none`) with linker layout control and zero hosted runtime/CLI linkage; atomic slice ops (`cas-u64!`, `load-acq-u64`, `store-rel-u64`) and a SWAR ISR-safe `popcnt` fallback; privileged ISA intrinsics & interrupt-handler `attrs (isr)` calling convention (`iretq`/`eret`, `-mno-red-zone`, explicit FP/SIMD save, `swapgs`/`TPIDR_EL1`); and a direct Lean 4 extractor frontend for Typed Alien-S modules.

---

## 4. Proposed Verifier Hardening (Phase V1: This PR; Phase V2: Roadmap)

Phase V1 closes two concrete open soundness boundaries in `alien-ir-verify` ([`docs/internals.md`](../../internals.md)) inside new modular shards (`tools/ir_verify/xa_irv_mir_policy.aln` and `tools/ir_verify/xa_irv_tests_policy.aln`) with surgical hooks in existing files to minimize conflict surface with active peer work.

### 4.1 V1.1 Jump-Table Ordered Slot Manifest & Index-Bounds Verification (`xjtbl_*`)

**Current Gap** ([`docs/internals.md`](../../internals.md), `src/xa_comp_mod_mprelude.aln:1863`):
- `xa-dump-air-mir-extract-jtbls` deduplicates `.data` targets, discarding exact table slot count (`span`).
- `alien-ir-verify` does not verify `0 <= unsigned(idx) < span` before `(44 dst base idx)` + `(60 dst)`, and 5-element dumps without jump-table metadata fall back to all `xjta_*` arms.

**Fix (Grounded in Verified `src/xa_ir_asm.aln` Opcodes)**:
1. **Emit full ordered slot list in MIR dumps (`src/xa_comp_mod_mprelude.aln`)**:
   - Update `xa-dump-air-mir-extract-jtbls` to emit `(jtbl-lbl slot_0 slot_1 ... slot_{K-1})` preserving **every** `.data` `op 47` (`quad-label`) slot in exact emission order (duplicates included).
   - Derive `span = len(slots)` directly from the ordered slot list (no separate forged integer field).
   - *Explicit TCB disclosure*: V1.1 verifies the MIR instruction stream against the dump's emitted ordered table manifest; the dump serializer (`xa-dump-air-mir-fns-loop`) and direct ELF assembler remain in the TCB until binary-level verification binds `.data` bytes directly.
2. **Fail closed on missing/empty jump-table metadata**:
   - Any recognized `xjtbl_*` dispatch in `xav-amir-block-succs` MUST have non-empty ordered slot metadata (`has-jtbl-meta == t`, `span >= 1`); 5-element dumps without metadata fail closed on any `xjtbl_*` dispatch (removing the conservative fallback bypass).
3. **Intra-procedural unsigned upper-bound tracking (`ubnds`) in `fpm` keys `40..55`**:
   - Store per-GPR exclusive unsigned upper bounds (`0 <= unsigned(r) < U`, `U > 0`) in `fpm` keys `40 + r` (`r in 0..15`), automatically integrated into `xav-amir-mk-st`, `xav-amir-st-merge` (keep `max(U1, U2)` if bounded on both incoming edges; drop if either side is unbounded), and `xav-amir-st-eq-p`.
   - **Exact opcode transfers verified against `src/xa_ir_asm.aln`**:
     - `op 4` (`mov-ri`, `0 <= imm < 2^31`): `ubnds[dst] = imm + 1`.
     - `op 24` (`sub-rr dst dst`), `op 27` (`xor-rr dst dst`), `op 163` (`xor-rr32 dst dst`): `ubnds[dst] = 1`.
     - `op 1` (`mov-rr dst src`): copy `ubnds[src]` to `ubnds[dst]`.
     - `op 31` (`and-ri dst mask`, `0 <= mask < 2^31`): `ubnds[dst] = mask + 1` (bit-mask upper bound: `x & M <= M < M + 1`).
     - `op 35` (`shr-ri dst k`, logical right shift; `k` masked mod 64, `33 <= (k mod 64) <= 63`): `ubnds[dst] = 1 << (64 - (k mod 64))`.
     - `op 141` (`movzx-rb dst`, zero-extend low byte): `ubnds[dst] = 256`.
     - `op 13` (`test-ri`) and `op 10` (`cmp-ri`): **flag-only, NEVER modify `ubnds`**.
     - `op 34` (`shl-ri`), `op 36` (`sar-ri`, arithmetic sign-extending right shift!), `op 37` (`imul-rr`), and **every other GPR-writing op** via fail-closed `xav-gpr-write-superset`: clear `ubnds` for all written GPRs.
     - `op 9` (`call`), `op 59` (`call-r`): clear caller-saved GPRs in `ubnds`; `op 53` (`syscall`): clear caller-saved GPRs (incl. `rax`, `rcx`, `r11`); catch-handler entry edges: clear all `ubnds`.
   - **Adjacent `cmp-ri` + unsigned `jcc` branch edge refinement**:
     - Fires ONLY when block `[s, e)` ends with `ins1 = (10 r K)` (`0 <= K < 2^31`) at `e - 2` immediately followed by `ins0 = (5|6 cc tgt)` at `e - 1` (zero intervening instructions), AND `taken_blk != fall_blk`:
       - `cc == "ae"` (`jae`, requires `K >= 1`): **fallthrough edge** refines `ubnds[r] = min(old, K)` (for `K = 0`, `unsigned(r) < 0` is unreachable; omit refinement so `U > 0` holds).
       - `cc == "a"` (`ja`): **fallthrough edge** refines `ubnds[r] = min(old, K + 1)`.
       - `cc == "b"` (`jb`, requires `K >= 1`): **taken edge** refines `ubnds[r] = min(old, K)`.
       - `cc == "be"` (`jbe`): **taken edge** refines `ubnds[r] = min(old, K + 1)`.
       - `cc == "e"` (`je`): **taken edge** refines `ubnds[r] = min(old, K + 1)`.
       - **Signed branches (`"l"`, `"le"`, `"g"`, `"ge"`) NEVER refine `ubnds`** (negative signed values are `>= 2^63` unsigned).
   - **Finite lattice termination guarantee**: Every `ubnds` value is drawn solely from the finite set of constants present in the function (`1`, `256`, `imm+1`, `mask+1`, `K`, `K+1`, `1 << (64-k)`); no `add`/`sub` arithmetic updates `ubnds`, so every CFG merge terminates in strictly bounded steps.
   - **Pre-step enforcement at the matched `(44 dst base idx)` load**: Check `ubnds[idx] <= span` **before** stepping the `(44 dst base idx)` instruction matched by `xav-amir-jtbl-find-mov` (since `xa-be-x64-emit-switch-jtbl-tmp` reloads `t0` before `(60 11)`). Audit the full repo corpus to ensure every legitimate `xa-be-x64-switch-masked-p` switch passes (and tighten `xa-be-x64-switch-masked-p` if any unmodeled narrow-load case exists).

### 4.2 V1.2 Two-Tier `call.rt` Allowlist & Intra-Procedural Argument Provenance

**Current Gap** ([`docs/internals.md`](../../internals.md), `tools/ir_verify/xa_irv_mir.aln:418`):
- Unprivileged MIR uses only a small denylist (`xav-amir-internal-unwind-p` + `xav-amir-rt-data-lbl-p`), allowing arbitrary direct calls to internal PAL/GC/allocator/scheduler helpers (`rt_pal_mmap`, `rt_pal_mprotect`, `rt_pal_read`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`, `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_perm_*`).
- `call` / `jmp` / `call-r` / `jmp-r` do not check whether argument registers pass leaked TC pointers, local code labels, exact rip-relative labels, or unauthorized frame pointers.

**Fix (`tools/ir_verify/xa_irv_mir_policy.aln`)**:
1. **Two-tier explicit `rt_*` allowlist (eliminating the open-ended denylist)**:
   - **Tier A (Default compiler-MIR policy, `alien-ir-verify`)**: Allows ONLY the explicit, audited set of `rt_*` entrypoints legitimately emitted by `src/xa_air_lower*.aln`, `src/xa_be_x64*.aln`, and `src/xa_acr_pass.aln` (plus trap labels `xav-trap-label-p`). Rejects all raw PAL syscall wrappers (`rt_pal_*`), GC/allocator internals (`rt_gc_run`, `rt_old_alloc`, `rt_perm_*`), runtime worker/scheduler internals (`rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`, `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_clone_thread`, etc.) on `call` (`op 9`), `jmp` (`op 7`/`8`), and conditional tail `jcc` (`op 5`/`6`).
   - **Tier B (Strict capability-free unprivileged policy, `--strict-unpriv`)**: Derived from the compiler's zero-capability (`caps == 0`) builtin set (`src/xa_comp_caps*.aln` / `xa-builtin-info` pure entries). Rejects:
     1. Direct calls/jumps to raw-memory FFI (`rt_ffi_*`, `rt_fbip_ffi_*`, `rt_b_sys_fd_*_ptr`), JIT/code-emission (`rt_b_xa_jit_*`, `rt_b_write_elf_raw`, `rt_b_mmap_file`), and all effectful I/O, filesystem, process, network, and actor runtime calls (`!io`, `!fs`, `!net`, `!exec`, `!actors`, `!ffi`, `!jit`);
     2. Materializing (`lea-rip` / `op 47`) any effectful static builtin closure `rt_clo_*` (e.g., `rt_clo_write_file`, `rt_clo_sys_exec`, `rt_clo_ffi_*`), closing the indirect-closure bypass through `rt_call_clo`/`rt_b_apply`/`rt_b_funcall` for self-contained pure MIR modules (explicitly noting that if a host passes an effectful closure in as an argument from outside the verified module, Tier B cannot prevent invoking an opaque caller-supplied closure without inter-procedural capability typing).
   - Both tiers are cross-checked against the compiler's runtime emission tables and verified with a full corpus sweep across `tools/`, `tests/`, `lib/`, `examples/` (`-O1`, `-O2`, `air-m4b`) to confirm 0 false rejections on legitimate compiler output.
2. **Intra-procedural argument provenance checks (with exact compiler exceptions)**:
   - Checked across direct `call` (`op 9`), tail `jmp` (`op 7`/`8`), conditional tail `jcc` (`op 5`/`6`), AND indirect `call-r` (`op 59`) / tail `jmp-r` (`op 60`).
   - **Live register coverage**:
     - Standard SysV args (`rdi=7, rsi=6, rdx=2, rcx=1, r8=8, r9=9`) narrowed by each `rt_*` helper's known argument mask (derived from runtime signatures; conservative full mask `rdi..r9` for variadic/indirect calls).
     - Closure register `r10` on closure calls (`rt_call_clo`, `rt_call_clo_vec`, `rt_tail_guard`, `call-r`, `jmp-r`) and `rax` + `r11` on `rt_tail_guard`.
     - (Note: writes to `gs:[512..8704)` extra-args are already checked for frame/TC/local-label escapes on store by `xav-amir-escape-err` / `xav-amir-tc-escape-err` / `xav-amir-llbl-escape-err`.)
   - **Provenance rules**:
     - **TC pointers (`fpm` keys `16..31`)**: Forbidden in all checked argument registers, with ONE exact compiler exception: `rt_arena_unwind_to` (`src/xa_be_x64_term.aln:1547`) receiving the verified catch-record pointer in `rsi` and saved frame in `rdi` (already structurally matched by `tools/ir_verify/xa_irv_mir_step.aln:911`).
     - **Local code labels (`fpm` key `36`)**: Always forbidden in all checked argument registers (and `r10`, `r11`, `rax` for `rt_tail_guard`).
     - **Exact rip-relative labels (`fpm` key `37`)**: Forbidden in all checked argument registers EXCEPT the two already-audited compiler entries: `rt_alloc_clo` taking a verified function entry in `rdi` (`(fn_ptr, arity, nenv, self_val)` per `src/xa_air_rt_w1_sys.aln:135`), and `rt_tail_guard` taking `rt_b_apply`/`rt_b_funcall` or a function entry in `r11`.
     - **Frame pointers (`fpm` keys `0..15`)**: Forbidden in all checked `rt_*` argument registers EXCEPT:
       1. `rt_arena_unwind_to` (`rdi` saved frame, as above);
       2. The exact small set of compiler-emitted staged-argument array helpers, each with explicit `(base_reg, count_reg)` ABI pairs audited against `src/xa_air_rt*.aln` and `src/xa_comp_mod_tramp.aln`: `rt_call_clo` (`base=rdx`, `count=rsi`; note `rt_call_clo_vec` takes a tagged vector in `rsi`, NOT a frame array), `rt_b_vec` / `rt_b_list` / `rt_b_cat` (`base=rsi`, `count=rdi` or exact verified ABI per helper), and any variadic builtin verified in the corpus audit (NOT `rt_alloc_clo`). For each such helper, `base_reg` MUST hold an exact known frame offset `rbp + off` inside the counted GC-slot window (`off >= -8*(nslots+1)` and `off < -8`), AND when `count_reg` holds a proven constant/upper bound `N` (from `ubnds`), the entire non-wrapping footprint `[off .. off + 8*N)` MUST lie strictly below `-8` (never overlapping `[rbp-8..+inf)` or uninitialized slots). Where `N` is dynamically computed outside `ubnds`, that residual intra-procedural count bound is disclosed as open in `docs/internals.md`.
   - **Honest scope statement**: Provenance remains intra-procedural (matching [`docs/internals.md`](../../internals.md)): pointers reloaded from heap/globals or passed across user `xfn_*` call boundaries remain out of scope for V1 and tracked under Phase V2.

### 4.3 Phase V2 Roadmap (Future SIP Readiness)
- `alien-ir-verify --verify-elf-mir` binds all code and ordered jump-table slots for the [closed packed x86-64 ELF profile](../../cli-and-tooling.md#packed-elf-to-mir-binding). The dump serializer is not trusted for these bytes; the native encoder is. Normal runtime-linked executables are outside this profile.
- The x86-64 MIR verifier computes live-on-entry and multi-value summaries across user calls, rejects tracked frame, thread-context and local code pointers at checked returns, and rejects staged arrays without a proven count and frame window. Positive ABI guarantees for all values crossing a SIP boundary, including references read back from general memory, remain open.
- Binding is a file check, not an admission decision. Shared-address-space execution still requires the resource and runtime-boundary guarantees in [Layer 2 readiness](#23-layer-2-verified-mir-sips-explicit-readiness-gate).
- Close `--strict-types` gradual boundaries (`spawn`/`self`/`recv` typed protocols, `get` returning `(? V)` instead of `any`, `match` ADT effect propagation).
- Direct Lean 4 extraction of Typed `Alien-S` modules to bridge binary leaves with the shipped Init-only Lean 4.36.0 Layer-0 and SDK proof suite ([`docs/os-formal.md`](../../os-formal.md), 38/38 headline invariants, 0 `sorry`).

---

## 5. Prototype & Interactive Wasm32 Demo Design

### 5.1 Part A: Hosted Native `Alien-S` Layer-0 Microkernel Primitives (`tests/alien_s_os_selftest.aln`) & KVM Microkernel Harnesses
Written in **Typed `Alien-S`** exercising every S1 feature (`struct-layout`, `clz`/`ctz`/`bswap64`/`umulh`/`bit-not`/`neg`, `load-u16`/`u32`/`u64`, `put-u16!`/`u32!`/`u64!`, `call-leaf`), AIR-verified (`noguard`, `safepoint-p = nil`, zero `val`/GC/caps), and executed natively on **both x86-64 and AArch64 (`qemu-aarch64`)**:
1. **Physical Frame Bitmap Allocator** (`phys_alloc_frame`, `phys_free_frame`): 64-bit bitmap over `(slice u8 mut)` using `load-u64`, `put-u64!`, `ctz`, `bit-not`, returning frame index or `-1` on OOM. Both leaves bound the scan by the signed whole-word count `sar(len, 3)`, so short, partial and negative lengths (including `INT64_MIN`) never reach a bitmap access.
2. **64-bit Page Table Entry Codec** (`pte_encode`, `pte_phys`, `pte_check`): full 64-bit PTE manipulation including bit-63 NX and 52-bit physical frame addresses with zero BigInt boxing.
3. **Object + Capability Table Engine** (`ObjEntry` + `CapSlot` fixed-layout structs + `obj_get_epoch`, `obj_init`, `obj_revoke_all`, `cap_mint`, `cap_check`, `cap_derive`, `cap_revoke_slot` via `call-leaf`): enforces overflow-free `id`/`slot` bounds checks (`sar (len objs) 4` / `sar (len caps) 5`) before byte-offset scaling, monotonic `obj_init` non-resurrection (fresh slot starts at epoch 1, re-init bumps `epoch + 1` invalidating old caps, retired `< 0` or saturated `INT64_MAX` slots fail closed `-2` and stay retired), forged `-1`/zero/negative epoch rejection in `cap_check` before the authoritative lookup (a selected-epoch guard maps a rights failure to epoch `0` and rejects every non-positive result; Lean 4 T19 proves it accepts exactly when every required right is held and the positive slot epoch equals the object's), monotonic right attenuation, and O(1) object-epoch and single-slot revocation.
4. **Zero-Copy IPC Ring** (`IpcRingHdr` + `IpcDesc` fixed-layout structs + `ipc_ring_push`, `ipc_ring_pop` via `call-leaf`): bounded power-of-two ring with 32-bit modular distance (`used = (tail - head) & 0xffffffff`), modulo-`2^32` counter wraparound, and fail-closed rejection (`ipc_ring_push` rejects full or corrupted rings with `used > mask`; `ipc_ring_pop` rejects empty or corrupted rings with `used == 0 || used > mask + 1`).
5. **Hardening probes & `--strict-unpriv` MIR gates** ([`tests/alien_s/run_alien_s_os_selftest.aln`](../../../tests/alien_s/run_alien_s_os_selftest.aln)): executes `os_hardening_e2e` on both x86-64 and AArch64 and verifies **31/31** AArch64 functions (19 kernel + 11 p1c + 1 bounded) and **13/13** standalone x86-64 leaves (12 leaves + 1 bounded) under `build/alien-ir-verify --strict-unpriv`.

These shared Layer-0 leaves also run inside three real x86-64 `/dev/kvm` microkernel harnesses and the SMP + VirtIO-Net guest:
- **K1 Ring-0 syscall microkernel** ([`bench/alien_os/kvm/README.md`](../../../bench/alien_os/kvm/README.md)): CPUID NX gate + `EFER.NXE`, 4 KiB `G_PT0` NULL page `0x0000` unmap, hardware W^X RO code PDEs 2..5, separate RW+NX Ring-3 stack PDE 9, explicit PML4/PDPT/PD zeroing, strict pre-`/dev/kvm` ELF64/PHDR & offset parsing, fail-closed `KVM_EXIT_IO` policy, 32 `cld; clac` IDT stubs with live Ring-3 AC/DF & UMIP witnesses, symmetric `leaf_security_checks`, **28/28** x86-64 & **28/28** AArch64 MIR `--strict-unpriv`, and 5/5 functional wins (`< 1.000x`) vs bare-metal GCC `-O3` (`cap_check` `0.870x`, `frame_alloc_free` `0.959x`, `pte_map` `0.876x`, `ipc_send_recv` `0.979x`, `cap_mint_check_revoke` `0.992x` in the [historical W12-4 confirmation run](../../../bench/alien_os/README.md#w12-4-layer-0-leaf-tightening-historical-snapshot)).
- **K3 multi-domain HW-MMU microkernel** ([`bench/alien_os/kvm_md/README.md`](../../../bench/alien_os/kvm_md/README.md)): two-vCPU `CR3`+PCID IPC, zero-before-PTE demand paging with strict user/not-present/data `#PF` filtering, full 512-PTE respawn teardown + OOM rollback + slot/endpoint epoch bump, VirtIO-MMIO 1.2 state machine with DMA aperture confinement and 9 hostile doorbell probes, unsigned wrapping ring counters, and guaranteed LAPIC EOI.
- **K4 1,000-domain density KVM harness** ([`bench/alien_os/density/README.md`](../../../bench/alien_os/density/README.md)): `K4_PT0` NULL page unmap + W^X supervisor code vs data/stack/RPC/24 MiB heap, READY-barrier 512-PTE + 16-PDE + `memcmp` integrity audit, RAM-bounded `sar`-BCE `k4_write_pte`, single-use `k4_saved_rsp` + Ring-3 CS check, and **9/9** x86-64 & **9/9** AArch64 MIR `--strict-unpriv` wired into `kvm_build.aln` and `run_density_bench.aln`.
- **SMP + VirtIO-Net guest** ([`docs/designs/os/alien-os-smp-net.md`](alien-os-smp-net.md)): links the shared S1 capability leaves (`pte_encode`, `obj_init`, `obj_revoke_all`, `cap_mint`, `cap_check`, `cap_revoke_slot`) into a 1-4 vCPU preemptive scheduler, TLB shootdown and virtio-net stack with **45/45** x86-64 & **45/45** AArch64 MIR `--strict-unpriv`. Its C `-O3` twin ([`net_c.c`](../../../examples/alien_os/smp_net_x64/net_c.c)) applies the same retirement, saturation and positive-epoch checks, and [`leaf_security_test.aln`](../../../examples/alien_os/smp_net_x64/leaf_security_test.aln) requires both twins to reject retired-object resurrection, `INT64_MAX` wraparound, forged `-1`/zero/negative epochs, missing rights, short or negative slices and corrupted rings with byte-identical results (or matching traps), backed by a seeded differential fuzz. Alien-S still wins all 7 direct-call leaf workloads against the hardened twin in uncommitted local 31-round runs (`0.936x` geomean; the committed [`smp_net_results.json`](../../../bench/alien_os/results/smp_net_results.json) capture predates the hardening).

Measured status of the Layer-0, SDK, boot and VFS paths. The Layer-0 and SDK figures come from the pinned snapshot described in [`bench/alien_os/README.md`](../../../bench/alien_os/README.md#current-refreshed-snapshot-resultsjson); the boot figures come from the committed standalone warm KVM capture recorded in [`docs/os-boot.md`](../../os-boot.md#warm-vm-reset---bench-and---bench-warm), and the VFS figures are single-CPU before/after medians from the VFS hardening work, not yet in a committed results file:
- **Layer-0 snapshot** ([`results.json`](../../../bench/alien_os/results/results.json), 35 of 41 arms measured, 7 pinned rounds): x86-64 two-ring IPC beats GCC `-O3` (`6.69 vs 7.04 ns/op`, `-5.0%`), x86-64 CapSlot sits inside the parity band (`7.27 vs 7.25 ns/op`, `+0.27%`, `Active WIP (optimization in progress)`), and x86-64 Frame is `3.13 vs 2.84 ns/op` (`Active WIP (optimization in progress)`). All three AArch64 arms under QEMU user mode beat Clang `-O3` (`-1.70%` to `-4.57%`).
- **Reference SDK simulator**: the 100-cycle crash, reclaim and rehydration workload takes **0.724 ms** native and **7.416 ms** on Wasm32 (down from `0.816 / 12.007 ms` in W12-4 and `1.522 / 30.531 ms` in Wave 9).
- **Boot image** ([`examples/alien_os/boot_x64/`](../../../examples/alien_os/boot_x64/README.md)): **33/33** kernel and **3/3** user leaves pass `--strict-unpriv` on both x86-64 and AArch64 with zero exclusions. Splitting the hot `.data`/`.bss` from a dirty-logged `.bss.cold` segment, an Invariant-TSC-gated single-ioctl TSC rewind, `pvh-packed-com1`, and a conditional segment-register flush bring the committed standalone full-state warm KVM reset ([`bench/alien_os/warm_kvm/results.json`](../../../bench/alien_os/warm_kvm/results.json), CPUs `24,25`, 31 runs) to **17.5 us** restore-only median and **154.1 us** pre-banner to banner (`222.9 us` ready to `ps`, `2.94 ms` cold KVM boot), with all 37 RAM, vCPU/54-MSR and disk SHA-256 witness rounds clean (0 leaks). The boot suite ([`tests/os/run_os_boot_test.aln`](../../../tests/os/run_os_boot_test.aln)) enforces the 33/33 and 3/3 MIR counts and fails closed without the verifier.
- **Pure VFS** ([`bench/alien_os/vfs.aln`](../../../bench/alien_os/vfs.aln), digests `38400 2269`): a single-pass segment scan, an ancestor-skip bound and affine map builds cut 50 manifest boots plus 1,500 CAS rewrites from 1.388 to 1.138 ms native `-O2` and from 38.288 to 23.573 ms on Node WASI (single-CPU before/after medians; a native re-run on CPU 24 measured about 1.16 ms with the same digests).

### 5.2 Part B: Pure-Alien Layer-1 Microkernel Model & Services (`examples/alien_os/`)
Modular pure-Alien (`--caps none` functional core, Wave R0 compliant, `<= 2,000` LOC/file, `<= 150` LOC/fn):
- `examples/alien_os/os_kernel.aln` (`--caps none`):
  - Pure functional state machine (`OsState -> Cmd -> (OsState, Output)`): domains, supervision tree, `ObjectTable` (64-bit monotonic epochs) + `CapTable` (attenuation, per-object revoke-all, per-slot revoke), physical frame ownership table (linear transfer + moved-tombstone `ERR_MOVED` trap on use-after-move), IPC ring log, `os_vfs`-backed RamFS files (canonical paths, list-only root, file/dir non-overlap, 64 KiB / 256-file / 512 KiB quotas), virtual UART console, tick counter, 9-digit snapshot ID ceilings (`< 10^9`), and UTF-8-safe 256 B audit log (`utf8-safe-cut`).
  - Fault-injection & supervisor recovery (`crash <svc>` -> reclaims crashed domain's frames & caps, increments restart counter, respawns fresh service while sibling services stay alive).
- `examples/alien_os/os_shell.aln` (`--caps none`):
  - Pure command parser/evaluator (`help`, `status`, `ps`, `caps`, `grant <cap> <to-dom> <mask>`, `revoke-obj <obj>`, `revoke-slot <cap>`, `frames`, `ipc-send <src> <dst> <msg>`, `uam-demo`, `ls`, `cat <path>`, `write <path> <text>`, `crash <svc>`, `tick [n]`, `mir-demo <case>`, `reset`). `uam-demo` stops and rolls back cleanly on any step failure.
  - `mir-demo` is explicitly labeled in UI and docs as an **educational simulation of the V1 MIR policy rules** (separate from the real native `alien-ir-verify` binary tested in CI).
  - `apps` and `run <app> [args]` run compact built-in capability-checked `app-cat`, `app-pipe`, and `app-monitor` apps directly over `os_kernel` + `os_vfs` with loader-derived capabilities only, while [`examples/alien_os/os_apps.aln`](../../../examples/alien_os/os_apps.aln) and [`examples/alien_os/os_app_driver.aln`](../../../examples/alien_os/os_app_driver.aln) provide the full Tier 1 App SDK conformance driver tested in `test_os_apps.aln` (see [`docs/os.md`](../../os.md) section 11).

### 5.3 Part C: Zero-Server Interactive Wasm32 Demo (`examples/alien_os/os_wasm.aln` + `web/`)
- Compiled directly via Alien's native zero-dependency Wasm backend (`build/alien --target wasm32-web -O2 --lib-dir lib --lib-dir examples/alien_os --file examples/alien_os/os_wasm.aln --out-obj alien_os.wasm`).
- **Idempotent snapshot ABI**: `os_wasm.aln` is a thin `!ffi` adapter over pure `--caps none` `os_kernel` + `os_shell`. Every Wasm entrypoint (`os_boot_json`, `os_step_json`) takes `(state_json, cmd)` as input bytes and returns `{state, output}` bytes with **zero hidden mutable global state**, making host buffer-resize retries (`playground_engine.mjs:105`) completely idempotent, and rejects null output pointers with nonzero capacity (`-1`) while keeping zero-capacity size probes.
- `examples/alien_os/build_os_wasm.aln`: Executable `.aln` build script (`#!/usr/bin/env alien-run`) compiling `alien_os.wasm`, assembling `dist/alien-os-demo/`, and also generating a standalone single-file portable HTML artifact (`dist/alien-os-demo/alien_os_standalone.html` with inlined base64 `.wasm` + JS + CSS) for instant browser viewing.
- `examples/alien_os/test_os_wasm.aln` and `tests/os/os_wasm_live_test.aln`: Executable **Alien `.aln` test harnesses** (`#!/usr/bin/env alien-run`, per Alien-First Scripting Rule) that preflight `node` (printing `[SKIP]` if absent), compile `alien_os.wasm`, and verify boot, capability attenuation, per-object & per-slot revocation, linear IPC transfer, `ERR_MOVED` use-after-move trap, driver crash + supervisor recovery, RamFS persistence, null-buffer/resize guards, and live Wasm GC-pressure stress (zero-cons affine `os-vec-push` cuts forced GCs by 39.5% on the 40-iteration workload, `68,802 -> 41,606`, after which `tests/os/os_wasm_live_test.aln` scaled up to 60 iterations, up to 80 allowed, to keep forced GCs above the `>= 60,000` stress floor at `63,120-68,807` forced GCs).

---

## 6. Wave R0 Size Plan, File Ownership & Verification Gates

### 6.1 Modular File Plan (`max-waivers 0` in `tools/size_ratchet.sexp`)

- **Design & Docs**
  - **Files:** `docs/designs/os/alien-os-design.md`, `docs/alien-s.md`, `docs/internals.md`
  - **Cap:** N/A
  - **Current / Target LOC:** Synced `#L` links, zero em dashes, zero Meta strings
- **Typed Alien-S (S1)**
  - **Files:** `src/xa_air_rt_expand.aln`, `src/xa_air_rt.aln`, `src/xa_air_rt_link.aln`, `src/xa_be_a64_abi.aln`
  - **Cap:** 3,000 LOC / 150 fn
  - **Current / Target LOC:** `xa_air_rt_expand.aln`: 839 -> ~1,250; `xa_air_rt.aln`: 2,381 -> ~2,470; `xa_air_rt_link.aln`: +~5; `xa_be_a64_abi.aln`: +~5
- **MIR Verifier (V1)**
  - **Files:** `tools/ir_verify/xa_irv_mir_policy.aln` (NEW), `tools/ir_verify/xa_irv_tests_policy.aln` (NEW), minimal hooks in `xa_irv_mir.aln`, `xa_irv_mir_step.aln`, `xa_irv_selftest.aln`, `src/xa_comp_mod_mprelude.aln`, `Makefile` (`IR_VERIFY_MODULES`)
  - **Cap:** 3,000 LOC / 150 fn
  - **Current / Target LOC:** New shards <= 700 LOC each; surgical hooks avoid peer merge conflicts
- **Native Alien-S OS Tests**
  - **Files:** `tests/alien_s_os_selftest.aln`, `tests/alien_s/run_alien_s_os_selftest.aln`, `tests/alien_s/alien_s_typed_selftest.aln`
  - **Cap:** 3,000 / 2,000 LOC
  - **Current / Target LOC:** Runs on x86-64 AND AArch64 (`qemu-aarch64`)
- **S1 Differential Fuzz**
  - **Files:** `tests/alien_s_s1_fuzz_test.aln`, `tests/run_alien_s_s1_fuzz.aln`, `tests/alien_s_s1_fuzz_ref.c`
  - **Cap:** 3,000 LOC
  - **Current / Target LOC:** o0/opt/fast-RA ELFs on x86-64 AND AArch64 vs a C oracle (`gcc -O2` + `clang` ASan/UBSan)
- **S2/P1c Differential Fuzz**
  - **Files:** `tests/alien_s/alien_s_s2_p1c_fuzz.aln`, `tests/alien_s/run_alien_s_s2_p1c_fuzz.aln`
  - **Cap:** 3,000 LOC
  - **Current / Target LOC:** 2,048 generated leaves x 16 inputs, o0/opt/fast/peep ELFs on x86-64 AND AArch64 vs generated `gcc -O2` and ASan/UBSan C oracles; strict MMIO access counts, transitive sync call effects, `S2P1C_MUTANT` mutation-score mode
- **AlienOS Prototype + Wasm Demo**
  - **Files:** `examples/alien_os/{os_kernel,os_shell,os_wasm,build_os_wasm,test_os_native,test_os_wasm}.aln`, `examples/alien_os/web/{index.html,os_demo.mjs,os_demo.css}`
  - **Cap:** 2,000 LOC / 150 fn
  - **Current / Target LOC:** Pure `--caps none` core; thin `!ffi` Wasm adapter; Alien-First test driver

### 6.2 Mandatory Verification Gates
1. **Exact fixed point & templates**: `make -B assemble && NO_CACHE=1 make compiler` (Stage-2 == Stage-3 byte-identical) + `make templates && make NO_CACHE=1 templates-check` + `NO_CACHE=1 make tools`.
2. **Stage-0 & Wave R0**: `./build/alien-test --only 0` (Stage-0 compliance, zero-waiver file/fn size caps, module list parity).
3. **Full compiler/parity regression gates**: `build/alien-test` (`-O1 == -O2 == GC64K` parity, AArch64 via `qemu-aarch64` with explicit `[SKIP]` if absent), `make examples`, and `make verify` (preflighting `lean`, reporting `[SKIP]` honestly if `lean` is absent on the host).
4. **MIR verifier gates**: `./build/alien-ir-verify --self-test` + full corpus MIR sweep (`tools/`, `tests/`, `lib/`, `examples/` at `-O1`, `-O2`, `air-m4b`, proving 0 false rejects) + negative PoC suite (`test`-then-dispatch, `sar`-then-dispatch, signed `jge` jump-table guard, missing metadata, `rt_pal_mprotect` / `rt_gc_run` call, `--strict-unpriv` rejecting `rt_ffi_*`, leaked TC/frame/local-label args on direct & indirect calls and `rt_tail_guard` `r10`/`rax`, out-of-window `rt_b_vec` array footprint, closure-environment entry, capture-extent, `rt_alloc_clo` arity and AArch64 `movk` marker laundering -- each verified to fail closed; `--self-test` currently rejects all 1,058 x86-64 negative exploit fixtures and 874 AArch64 negatives).
5. **Typed Alien-S gates (x86-64 & AArch64)**: `./build/alien-run tests/alien_s/run_alien_s_selftest.aln`, `./build/alien-run tests/alien_s/run_alien_s_num_selftest.aln`, `./build/alien-run tests/alien_s/run_alien_s_os_selftest.aln` (incl. `load-u16` `0x8000`/`0xFFFF` zero-ext, negative `base-off` `field-get` trap, checked-only tree-shaking retaining `rt_prim_oob`, `call-leaf` DAG rejection + `safepoint-p = nil` check on both targets), and `./build/alien-run --lib-dir lib tests/run_alien_s_s1_fuzz.aln` (deterministic differential fuzz of every S1 feature, including generated random leaves, against the C reference; `S1_FUZZ_SEED` / `S1_FUZZ_SCALE` widen it).
6. **Prototype & Wasm32 demo gates**: `./build/alien-run --lib-dir lib examples/alien_os/test_os_native.aln`, `./build/alien-run --lib-dir lib examples/alien_os/build_os_wasm.aln`, `./build/alien-run --lib-dir lib examples/alien_os/test_os_wasm.aln` (verifying real compiled `.wasm` binary + standalone HTML bundle integrity).
7. **Hygiene, docs & review**: `./build/alien-fmt --check`, `make render-src`, `./tools/scripts/sync-doc-links.aln --check`, `IP_HITS=0`, benchmark sanity check confirming zero performance regression, and independent cross-model adversarial review (Opus <-> Neon) before merge.

---

## 7. Open Risks & Mitigations

- **`call.rt` allowlist false-rejects an obscure legitimate `rt_*` routine in `-O2` or ACR MIR**
  - **Mitigation:** Derive allowlist from all `rt_*` literals in `src/xa_air_lower*.aln`, `src/xa_be_x64*.aln`, and `src/xa_acr_pass.aln` AND sweep every dumpable repo `.aln` file (`-O1`, `-O2`, `air-m4b`) confirming 0 regressions.
- **`xa-be-x64-switch-masked-p` emits an unmodeled instruction before `xjtbl_*` (e.g. spill/reload or `movsx`)**
  - **Mitigation:** Sweep every `xjtbl_*` function in the repo corpus; if any masked switch lacks a provable `ubnds[idx] <= span`, either model that exact safe pattern or tighten `xa-be-x64-switch-masked-p` so backend and verifier agree.
- **`call-leaf` on AArch64 acquires `safepoint-p = t` if lowered as plain `call`**
  - **Mitigation:** Lower `call-leaf` as `call.rt` with `(nogc t)` and zero GC effects, and assert `safepoint-p = nil` on both x86-64 and AArch64 in self-tests.
- **Peer merges in `tools/ir_verify/` (`alien crypto` CT-taint, `alien perf` op 183) cause rebase conflicts**
  - **Mitigation:** Isolate V1 policy & tests in new files `xa_irv_mir_policy.aln` and `xa_irv_tests_policy.aln` with minimal hooks in existing files, and rebase onto latest `origin/main` before merging.

---

## Building Userspace Apps on AlienOS with AlienMVC

Userspace applications on AlienOS can adopt **[Universal AlienMVC (`mvc.os`)](../../mvc.md#95-alienos-capability-isolated-domains-mvcos)** to share pure `--caps none` domain schemas, AlienDB state snapshots, `Changeset` validators, and `defui-view` screens with Web, AlienTouch, and Native Desktop targets while preserving strict capability isolation across disjoint `app` and `compositor` domains. See the **[Alien App Builder Guide](../../app-builder.md)**, **[AlienOS App API](../../os.md#building-capability-isolated-alienos-apps-with-alienmvc-mvcos)**, and **[Universal AlienPic on AlienOS](../../../examples/alienpic/mvc/alienos_app.aln)**.
