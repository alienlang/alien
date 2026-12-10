<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2: Pinned Read-Only Host Memory Byte Views (`ext-bytes`) and POSIX `mmap` Segment Backing (Design)

- **Status**: draft v1, under design review.
- **Scope**: Runtime Request R2 from [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) (section 6.13, gate G-R2 in section 15.2). Covers:
  - the general-purpose `ext-bytes` runtime value and compiler lowering across x86-64, AArch64, and `wasm32` (`src/xa_air*.aln`, `src/xa_comp_*.aln`, `src/xa_be_*.aln`);
  - the POSIX read-only `mmap` host mapping table in `ext/db_mobile/core/`;
  - the backward-compatible `ADMS v2` 64 KiB block-CRC32C envelope extension for lazy segment verification in `lib/db_mobile/{segment,row_seg_view,search_seg}.aln`;
  - Lean 4 proof obligations in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean).
- **Review gate**: follows [`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md). No compiler, runtime, C11, or `lib/db_mobile/` implementation starts until unanimous three-way panel approval (or maintainer decision after escalation) lands on `main`.

## Contents

1. [Summary, Goals, and Non-Goals](#1-summary-goals-and-non-goals)
2. [Heap Representation, Type System, and Capabilities](#2-heap-representation-type-system-and-capabilities)
3. [Ownership, Copying-GC Safety, and Revocation Contract](#3-ownership-copying-gc-safety-and-revocation-contract)
4. [AIR, MIR, Backend Lowering, and GC Invariants](#4-air-mir-backend-lowering-and-gc-invariants)
5. [OS and POSIX `mmap` Safety Contract](#5-os-and-posix-mmap-safety-contract)
6. [Lazy Per-Block CRC32C Verification (`ADMS v2`)](#6-lazy-per-block-crc32c-verification-adms-v2)
7. [Formal Verification Plan (Lean 4) and Safety Argument](#7-formal-verification-plan-lean-4-and-safety-argument)
8. [Benchmark Methodology, Honest Expected Outcomes, and Wave Plan](#8-benchmark-methodology-honest-expected-outcomes-and-wave-plan)

---

## 1. Summary, Goals, and Non-Goals

### 1.1 Motivation (Measured Live Baselines)

AlienDB Mobile already reads immutable `ADRS v2` row segments ([`lib/db_mobile/row_seg_view.aln`](../lib/db_mobile/row_seg_view.aln)) and `ADMF v1` search segments ([`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln)) in place without deserializing rows or posting lists into heap maps. However, because Alien's pure byte readers currently operate only on GC-managed heap `str` values and `ADMS v1` uses a single whole-file trailing CRC32C, opening a segment still copies the entire file into the managed GC heap and scans every byte eagerly.

Live measurements on Linux x86-64 ([`bench/db_mobile/results.json`](../bench/db_mobile/results.json) and [`bench/db_mobile/results_w3w4.json`](../bench/db_mobile/results_w3w4.json)) show the exact cost:

- **100k-record peak memory (`VmHWM`)**:
  - AlienDB Mobile: **245.8 MiB** (`251,736 KiB`)
  - SQLite3 WAL + FTS5: **8.8 MiB** (`9,040 KiB`; reopen **4.0 MiB**, `4,052 KiB`)
- **100k-record W5 open time (`ADMF` open-view)**:
  - AlienDB Mobile: **14.50 ms** (full validation **4,085.99 ms**)
  - SQLite3 WAL + FTS5: **1.39 ms** (`1.386 ms`)
- **W3 durable OLTP reopen time (10k seed + 1k batch + single commits, `durability=full`)**:
  - AlienDB Mobile: **24.32 ms** (`24.323 ms`, `VmHWM` **19.6 MiB**)
  - SQLite3 WAL `full`: **0.39 ms** (`0.386 ms`, `VmHWM` **4.2 MiB**)

### 1.2 Summary of the Design

Runtime Request R2 introduces `ext-bytes`, a first-class, immutable, read-only byte-view value:

- **Unified 48-byte heap descriptor (tag 5, header kind 64)**: holds one GC-traced backing slot (`nil` for native host-mapped views, or an immutable heap `str` for Wasm32, sealed `ADME v1`, and `mmap_enabled = false` fallback), a base address or sub-offset, an exact byte length, a mapping-table slot index, and a 48-bit monotonic generation token.
- **No GC finalizers**: copying GC (`rt_gc_copy`) moves descriptors freely without ever touching host memory or running `munmap`. Host mappings live in a fixed-capacity, generation-checked, thread-confined runtime table (`rt_ext_bytes_tab`) and are unmapped only at an explicit host-side quiescent fence once `pin_count == 0`.
- **100% pure reads under `--caps none`**: constructing a host-mapped `ext-bytes` requires `!ffi` (or the C host API); reading bytes, words, lengths, sub-slices, and CRC32C checksums is pure (`caps = 0`) and cannot forge pointers or bypass bounds checks.
- **Zero-regression `str` fast paths**: `ext-bytes` is a distinct primitive type (`ext-bytes?`), so existing `str`-specialized inline lowering in [`src/xa_comp_word.aln`](../src/xa_comp_word.aln) stays untouched. Dedicated `ext-bytes-*` builtins lower inline on x86-64, AArch64, and `wasm32`, while polymorphic `bytes-*-at`, `len`, and `crc32c-str` also accept `ext-bytes` via their slow-path dispatch.
- **Lazy 64 KiB block-CRC32C (`ADMS v2`)**: appends a compact per-64 KiB block-CRC table and footer CRC32C to the `ADMS` envelope (keeping `ADMS v1` 100% readable). Open verifies only `< 8 KiB` (80-byte header + block-CRC table + footer CRC), while every 64 KiB block is CRC32C-verified once on first touch before any byte in that block is interpreted.

### 1.3 Goals

- **G1 Memory safety without copying**: let `--caps none --strict-types` Alien code read immutable host-mapped segment files directly with zero heap copy of the backing bytes, zero use-after-unmap, and overflow-safe bounds checking.
- **G2 Copying-GC soundness**: keep raw host pointers out of GC-scanned roots and out of live registers across safepoints (AIR rules R1-R4, P1 in [`docs/AIR.md`](AIR.md)).
- **G3 Cross-target code sharing**: run 100% identical `RowSegView` and `SearchSegView` code across x86-64, AArch64 (Linux, Android, iOS, macOS), and `wasm32` (heap-backed fallback), with `-O1 == -O2 == GC64K` parity.
- **G4 Sub-millisecond open and dramatic RSS reduction**: touch `< 64 KiB` on segment open via `ADMS v2` lazy block CRC32C, keeping cold pages clean and OS-reclaimable instead of dirty anonymous GC heap.
- **G5 Bounded fd and VA budgets**: close each segment's file descriptor immediately after `mmap` (adding 0 open fds to the 23-fd budget of [`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 3.3) and bound total mapped virtual address space.

### 1.4 Non-Goals

- **No writable `mmap`**: `ext-bytes` is strictly read-only (`PROT_READ | MAP_PRIVATE`). Writes stay on explicit `pwrite`/`fdatasync`/`F_FULLFSYNC` per [`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md).
- **No arbitrary pointer dereference from pure code**: `--caps none` code can only read an `ext-bytes` value supplied across the `!ffi` / host boundary (or wrapped from an existing immutable `str` via `ext-bytes-from-str`). It can never construct an `ext-bytes` from an integer address.
- **No in-place reading of sealed `ADME v1` segments**: per [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 10, encrypted segments decrypt 64 KiB chunks into heap buffers and wrap them as heap-backed `ext-bytes` (never mapped plaintext on disk).
- **No `SIGBUS` catching via `sigsetjmp`/`longjmp`**: POSIX `mmap` cannot safely catch asynchronous `SIGBUS` across arbitrary Alien/C frames; external truncation outside the database's `flock` is an explicit documented OS fault boundary (section 5.3).
- **No cross-thread sharing of host-mapped `ext-bytes`**: host-mapped views are strictly thread-confined to their registering OS thread (matching R1 `ffi-handle-*` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln)).
- **No replacement of `fd-mmap-ro`**: the existing Linux `!fs` handle API in [`src/xa_air_rt_w1_uring.aln`](../src/xa_air_rt_w1_uring.aln) (`rt_mmap_tab`, `rt_b_fd_mmap_ro`) remains unchanged for standalone CLI/system scripts.

---

## 2. Heap Representation, Type System, and Capabilities

### 2.1 Exact Heap Object Layout

In [`src/xa_air.aln`](../src/xa_air.aln) (`xa-air-kind-info-lo` and `xa-air-kind-info-hi`) and [`docs/AIR.md`](AIR.md) Appendix A, heap header kinds are multiples of 8 in `8..248`. Kind **`64`** is currently unused across all compiler, GC, and runtime modules (verified by grep over `src/xa_air*.aln`).

An `ext-bytes` value is a **48-byte (6-word), immutable, tag-5 boxed heap object** of header kind **`64`**:

- **Tagged `val` representation**: `obj_addr | 5` (tag 5 = boxed other).
- **Word +0 (offset `-5` from tagged `val`)**: `header = (48 << 8) | 64` (`0x3040`; total size 48 bytes, kind 64, flags 0; bit 0 reserved for GC forwarding, bit 2 never set).
- **Word +8 (offset `+3` from tagged `val`, GC-traced)**: `backing_val` (`val`):
  - `nil` (immediate `7`) for a native host-mapped view (`slot_idx >= 0`);
  - an immutable heap `str` (tag 2) for a heap-backed view (`slot_idx == -1`), used on `wasm32`, on native `mmap_enabled = false` fallback, for decrypted `ADME v1` chunks, and for pure `--caps none` unit tests.
- **Word +16 (offset `+11` from tagged `val`, untraced `i64`)**: `base_or_off`:
  - when `backing_val == nil`: raw host virtual address of byte 0 of this view (`slot.base_ptr + sub_off`);
  - when `backing_val != nil`: byte offset `sub_off >= 0` into `backing_val`'s payload.
- **Word +24 (offset `+19` from tagged `val`, untraced `i64`)**: `byte_len`:
  - exact byte length of this view, with invariant `0 <= byte_len <= EXT_BYTES_MAX_LEN` (`2^30 = 1,073,741,824` bytes on 64-bit native; `<= backing_val.len - sub_off` when heap-backed; `<= slot.map_len - sub_off` when host-mapped).
- **Word +32 (offset `+27` from tagged `val`, untraced `i64`)**: `slot_idx`:
  - `-1` when heap-backed;
  - `0 .. EXT_BYTES_MAX_SLOTS - 1` (`EXT_BYTES_MAX_SLOTS = 512`) when host-mapped.
- **Word +40 (offset `+35` from tagged `val`, untraced `i64`)**: `expected_gen`:
  - `0` when heap-backed;
  - nonzero 48-bit monotonic generation token (`1 .. 2^48 - 1`) copied from `rt_ext_bytes_tab[slot_idx]` at view creation.

Why this single 48-byte layout works identically across all 10 targets:

- **One GC scan rule**: kind `64` has **exactly one traced `val` field at `+8`**, identical to `symbol` (24), `cell` (40), `raw-f64-struct` (120), `raw-i64-struct` (152), `future` (176), and `slice` (200). Adding kind `64` to [`src/xa_air_rt_core.aln`](../src/xa_air_rt_core.aln) (`rt_gc_scan_obj`) and [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln) (`rt_w1s_gc_scan_obj_2gen`, `rt_w1s_gc_scan_obj_minor`) is a 1-bit update to the single-traced-slot bitmask (`38305832 | (1 << 8) = 38306088`). When `backing_val == nil` (native host-mapped), `rt_gc_copy` skips immediate `7` in one branch.
- **`with-arena` evacuation**: `rt_w1s_arena_evac_copy` copies the 48-byte descriptor and evacuates only `+8` (`backing_val`). For host-mapped views, `backing_val == nil` and `base_or_off` points outside the arena, so evacuation is exact and never dangles.
- **Zero-copy sub-slicing**: `(ext-bytes-slice v off len)` allocates only a 48-byte descriptor sharing `backing_val`, `slot_idx`, and `expected_gen`, with `base_or_off = v.base_or_off + off` and `byte_len = len` after overflow-safe bounds verification. No backing bytes are copied.

### 2.2 Type System, Predicates, and Value Semantics

- **Static type**: `ext-bytes` is a built-in primitive type in [`src/xa_comp_types.aln`](../src/xa_comp_types.aln) (disjoint from `str`, `slice`, and `u8-vec`), accepted by `--strict-types`.
- **Runtime predicate**: `(ext-bytes? x) -> bool` (pure) returns `t` iff `(tag x == 5) && (kind x == 64)`. `(stringp x)` returns `nil` on `ext-bytes`, so every existing `str` assumption (inline payload at `+14`, trailing NUL byte) is preserved without change.
- **`type-of` / formatting**: `rt_type_name` returns `"ext-bytes"`. `format-sexp` / `str` formats `#<ext-bytes len=N>` (never dumping raw file bytes).
- **Equality and hashing**:
  - `(eq a b)` tests descriptor pointer identity.
  - `(equal a b)` returns `t` iff both are `ext-bytes` with identical `byte_len` and identical byte contents (after validating both views are live and thread-owned; traps if either is revoked; charges sandbox fuel when `sandbox == 2`). An `ext-bytes` is never `equal` to a `str`.
  - `rt_val_hash` hashes `ext-bytes` by byte content (matching `equal` -> same hash), with the same liveness/ownership check and sandbox fuel charging.

### 2.3 Public API and Capability Contract

All **read, slice, copy, wrap-from-str, and checksum** operations are **100% pure** (`caps = 0`, valid under `--caps none --strict-types`):

- `(ext-bytes? x) -> bool`: runtime type predicate.
- `(ext-bytes-from-str (s str)) -> ext-bytes`: wraps an immutable heap `str` in a 48-byte heap-backed `ext-bytes` descriptor (`backing_val = s`, `base_or_off = 0`, `byte_len = (len s)`, `slot_idx = -1`, `expected_gen = 0`) in O(1) time with zero byte copy.
- `(ext-bytes-len (v ext-bytes)) -> i64`: returns `byte_len` (note: does not dereference `base_ptr`; still checks liveness/ownership on host-mapped views so revoked views never silently report lengths).
- `(ext-bytes-u8-at (v ext-bytes) (off i64)) -> i64`: unsigned byte `[0..255]`.
- `(ext-bytes-u16-at (v ext-bytes) (off i64)) -> i64`: little-endian unsigned 16-bit integer.
- `(ext-bytes-u32-at (v ext-bytes) (off i64)) -> i64`: little-endian unsigned 32-bit integer.
- `(ext-bytes-i64-at (v ext-bytes) (off i64)) -> int`: little-endian signed 64-bit integer (fixnum if in signed 61-bit range, else BigInt, matching `bytes-i64-at`).
- `(ext-bytes-u64-at (v ext-bytes) (off i64)) -> int`: little-endian unsigned 64-bit integer (fixnum if `< 2^60`, else BigInt, matching `bytes-u64-at`).
- `(ext-bytes-f32-at (v ext-bytes) (off i64)) -> f64`, `(ext-bytes-f64-at (v ext-bytes) (off i64)) -> f64`: little-endian IEEE-754 float loads (matching `bytes-f32-at` / `bytes-f64-at`).
- `(ext-bytes-slice (v ext-bytes) (off i64) (n i64)) -> ext-bytes`: zero-copy sub-view; traps with `bounds` unless `0 <= off`, `0 <= n`, `n <= v.byte_len`, and `off <= v.byte_len - n`. For host-mapped views, checks liveness/ownership first.
- `(ext-bytes-copy-str (v ext-bytes) (off i64) (n i64)) -> str`: copies `n` bytes into a fresh immutable heap `str` (used only when materializing a returned column value or schema header); bounds-checked and liveness-checked before allocation.
- `(ext-bytes-crc32c (seed i64) (v ext-bytes) (off i64) (n i64)) -> i64`: hardware-accelerated Castagnoli CRC32C (`rt_crc32c_raw`, SSE4.2 / ARMv8 CRC32 / slicing-by-8 fallback) over `[off, off + n)` without copying bytes.
- `(ext-bytes-eq-at (v ext-bytes) (off i64) (s str)) -> bool`: compares `v[off .. off + (len s))` against `s` in place without allocation (used for magic/prefix checks in `RowSegView` and `SearchSegView`).
- `(ext-bytes-cmp-range (v ext-bytes) (off i64) (n i64) (key str)) -> i64`: lexicographic byte comparison returning `-1`, `0`, or `1` without allocation (used for binary-searching front-coded term dictionaries in `SearchSegView`).
- **Polymorphic compatibility**: existing `len`, `char-code-at`/`byte`, `bytes-u16-at`, `bytes-u32-at`, `bytes-i64-at`, `bytes-u64-at`, `bytes-f32-at`, `bytes-f64-at`, `crc32c-str`, and `bytes-crc32c` ALSO accept `ext-bytes` in their runtime fallback routines (when static/AIR-H facts do not prove `(kind string)`), trapping with the exact same error kinds on out-of-bounds or revoked views.

Host-mapped view construction and lifecycle management require **`!ffi`** (and are rejected in Tier-2 `sandbox == 2`, ACR green actors, and `par-pool` workers, matching R1 `ffi-handle-*`):

- `(ffi-ext-bytes-wrap (slot-tok i64)) -> ext-bytes !ffi`: validates a host-registered mapping token `slot_tok = (gen << 10) | slot_idx` (checked against `rt_ext_bytes_tab[slot_idx]` for `LIVE` state, matching `gen`, and `owner_tid == current_tc`), and allocates a 48-byte host-mapped `ext-bytes` descriptor. Never accepts a raw pointer from Alien code.
- **Host C ABI** (exported by `--lib` native objects, declared in the generated C header):
  - `int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t flags)`: called on the owning DB thread after `mmap`; validates `base != NULL`, `len > 0 && len <= EXT_BYTES_MAX_LEN`, `(uintptr_t)base + len` does not wrap, and `current_tc` is an attached non-worker library thread; allocates a free slot in `rt_ext_bytes_tab`, sets `owner_tid = current_tc`, `owner_tag`, `pin_count = 1`, `state_gen = (gen << 8) | 1`, and returns `slot_tok > 0` (or negative error code).
  - `int32_t alien_ext_bytes_pin(int64_t slot_tok)`: increments `pin_count` on the owning thread (fails if not `LIVE` or wrong thread).
  - `int32_t alien_ext_bytes_unpin(int64_t slot_tok)`: decrements `pin_count` on the owning thread (fails if `pin_count == 0` or wrong thread).
  - `int32_t alien_ext_bytes_revoke(int64_t slot_tok, void **out_base, size_t *out_len)`: called on the owning thread; requires `pin_count == 0` (returns `ADM_EXT_ERR_PINNED` otherwise), atomically transitions `state_gen` to `REVOKED` (`(gen << 8) | 2`) with `store.rel`, returns `base`/`len` so the caller performs `munmap(base, len)`, then increments `gen` (retiring the slot permanently if `gen == 2^48 - 1`) and clears `state` to `FREE` (`0`).
  - `int32_t alien_ext_bytes_force_revoke_tag(uint64_t owner_tag, void (*unmap_cb)(void *, size_t))`: trap/close cleanup helper called on the owning DB thread strictly **after** the retiring database's R1 handle is freed (`ffi-handle-free`), revoking and unmapping every slot tagged with `owner_tag` regardless of leftover `pin_count` so a trapped database never leaks mappings.

---

## 3. Ownership, Copying-GC Safety, and Revocation Contract

### 3.1 Why GC Finalizers Are Rejected

Alien's garbage collector ([`src/xa_air_rt_core.aln`](../src/xa_air_rt_core.aln), [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln)) is a two-generation **copying** collector:

- Dead nursery objects are abandoned without visitation; the collector never runs per-object destructors on dead young objects.
- Surviving objects are copied (`memcpy`) to a new address with a forwarding pointer written over word `+0`.
- Even major GC sweeps only weak symbols and explicit transfer-leaf tables; relying on GC timing to `munmap` 64 MiB segment mappings would retain dead virtual address space unpredictably and race with segment deletion (storage contract S6 in [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 6.10).

Therefore, **GC never owns or unmaps host memory**. Copying GC only moves the 48-byte `ext-bytes` descriptor.

### 3.2 Host-Owned Mapping Table (`rt_ext_bytes_tab`)

The runtime maintains a fixed-capacity static `.bss` table `rt_ext_bytes_tab` of **512 slots**, each **64 bytes** (one cache line, 32 KiB total; zero dynamic allocation, zero heap fragmentation):

- **Slot `+0` (`state_gen`, `u64`)**: `(gen << 8) | state`, where `state` is `0` (`FREE`), `1` (`LIVE`), `2` (`REVOKED`), or `3` (`RETIRED`, when 48-bit `gen` reaches `2^48 - 1`).
- **Slot `+8` (`base_ptr`, `u64`)**: host base address of the mapping.
- **Slot `+16` (`map_len`, `u64`)**: exact byte length of the mapping.
- **Slot `+24` (`owner_tid`, `u64`)**: owning thread's `tc` base pointer (`gs:0` on x86-64, `x28` on AArch64).
- **Slot `+32` (`pin_count`, `u64`)**: explicit host/engine pin count (`>= 1` while registered and active; must reach `0` before `alien_ext_bytes_revoke` succeeds).
- **Slot `+40` (`owner_tag`, `u64`)**: per-database-handle incarnation tag for trap/close bulk revocation.
- **Slot `+48..+63`**: reserved / zero padding to 64 bytes.

A global spinlock `rt_ext_bytes_lock` protects **only** slot allocation (`register`) and slot release (`revoke` / `force_revoke_tag`). **Hot reads acquire zero locks and perform zero atomic RMWs.**

### 3.3 Why Reads Are Race-Free Without Locks

Four invariants compose to eliminate every use-after-unmap and TOCTOU race by construction:

- **Invariant E1 (No Cross-Thread Escape)**:
  - `rt_w1s_freeze_val` (used by actor `spawn`/send and cross-thread constant freezing) rejects any `ext-bytes` with `slot_idx >= 0` (trapping with `ext-bytes: cannot freeze host-mapped view`). Heap-backed `ext-bytes` (`slot_idx == -1`) freezes normally by freezing `backing_val`.
  - `alien_ext_bytes_register` and `ffi-ext-bytes-wrap` reject ACR green actors (`tc->non_main == 2`) and `par-pool` workers, matching R1 `rt_ffi_handle_new`.
- **Invariant E2 (Same-Thread Ownership Check on Every Read)**:
  - On every read of a host-mapped `ext-bytes`, the runtime loads `slot.state_gen` and `slot.owner_tid` (both in the same 64-byte cache line) and checks:
    `slot.state_gen == ((expected_gen << 8) | 1)` AND `slot.owner_tid == current_tc`.
  - If a parent thread ever passes a host-mapped `ext-bytes` into a `par-let` / `pmap` worker (which shares read-only access to the parent heap without freezing), the worker's `current_tc != owner_tid`, so the check deterministically traps (`ext-bytes: wrong thread`) before dereferencing `base_ptr`.
- **Invariant E3 (Same-Thread Quiescent Revocation)**:
  - `alien_ext_bytes_revoke` checks `slot.owner_tid == current_tc` and `slot.pin_count == 0`. Because both `adm_exec` (which executes Alien reads) and `alien_ext_bytes_revoke` (which performs `munmap`) run synchronously on the same DB thread, a read and a `munmap` can **never** execute concurrently on the same slot.
  - If a stale `ext-bytes` descriptor survives in the Alien heap after `alien_ext_bytes_revoke` returns and a subsequent `adm_exec` tries to read it, `slot.state_gen` either has `state != 1` or a strictly greater `gen`, so the read traps cleanly with `ext-bytes: revoked` without touching the unmapped address.
  - On thread detach (`alien_lib_thread_detach`), just as with R1 handles ([`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 5.3), detach returns `-1` (busy) while any slot owned by `current_tc` remains `LIVE`.
- **Invariant E4 (Explicit Snapshot & Checkpoint Pinning)**:
  - In AlienDB Mobile, `adm_core.c` maps each immutable segment file listed in the active manifest (or retained by a pinned checkpoint snapshot) with `pin_count = 1`, passing its `slot_tok` to the engine via `ADMQ` load/attach requests.
  - A segment's `pin_count` is decremented only when the engine's `ADMR` response explicitly retires that segment after a quiescent layout installation or checkpoint publication (parent design sections 6.3, 6.6 step 4, and 6.10 S6) **and** zero retained snapshots reference it.
  - `adm_store_posix.c` calls `alien_ext_bytes_revoke` + `munmap` strictly before `unlinkat` of any obsolete segment file.

---

## 4. AIR, MIR, Backend Lowering, and GC Invariants

### 4.1 Minimal IR Surface

R2 requires **zero new AIR-H opcodes** and **zero new AIR-L opcodes**:

- `xa-air-kind-info-lo` in [`src/xa_air.aln`](../src/xa_air.aln) adds one entry: `(equal name "ext-bytes") '(64 5 -5 35 nil)` (kind 64, tag 5, min-off `-5`, max-off `35`, fixed size 48 bytes).
- `ext-bytes-*` builtins lower through the existing `xa-comp-word.aln` / `xa-air-h2l` inline lowering path (just like `bytes-u32-at` and `u8-vec-u32-at`) to standard AIR-L ops (`l.load`, `l.loadx`, `l.ult`, `l.sub`, `l.add`, `l.eq`, `l.ne`, `l.tc.load`, `call.rt`).
- Because zero new AIR opcodes are added, `src/xa_air_verify.aln`, `tools/xa_air_eval.aln`, `tools/xa_ir_verify.aln`, and the x86-64/AArch64/Wasm32 MIR instruction selectors require no opcode table expansion (only kind-64 recognition in `xa-air-kind-info` and `rt_gc_scan_obj`, plus ABI arity entries for the `rt_b_ext_bytes_*` slow-path routines).

### 4.2 Overflow-Safe Bounds Arithmetic

Every `ext-bytes` read of width `W` bytes (`W in {1, 2, 4, 8}`) at signed fixnum offset `off` checks:

1. `off >= 0` (signed check; negative offsets trap `bounds`, never rebased like `char-code-at`).
2. `byte_len >= W` (prevents underflow of `byte_len - W`).
3. `off <= byte_len - W` (written as unsigned compare after `off >= 0` and `byte_len >= W`, or equivalently `(u< off (l.sub byte_len (- W 1)))` when `byte_len >= W`).

Every slice or range operation `[off, off + n)` (including `ext-bytes-slice`, `ext-bytes-copy-str`, `ext-bytes-crc32c`, `ext-bytes-cmp-range`) checks:

1. `off >= 0` and `n >= 0`.
2. `n <= byte_len`.
3. `off <= byte_len - n`.

**No `off + W` or `off + n` addition is ever compared against `byte_len`**, eliminating 64-bit integer wraparound by construction (proved in Lean 4 theorem `ext_bytes_bounds_no_overflow`, section 7).

### 4.3 Inline Fast Path and GC Rooting (AIR Rules R1-R4, P1)

For a proven `(kind ext-bytes)` operand `v` and width `W in {1, 2, 4, 8}` (the hot path of `RowSegView` and `SearchSegView`), H-to-L lowering emits a compact non-allocating inline sequence:

1. Load `backing = [v + 3]` (`val`), `base_or_off = [v + 11]` (`i64`), `byte_len = [v + 19]` (`i64`).
2. Check overflow-safe bounds on `off`, `W`, `byte_len` (branch to cold `trap bounds`).
3. Branch on `backing == nil` (`7`):
   - **Host-mapped arm (`backing == nil`)**:
     - Load `slot_idx = [v + 27]` (`i64`), `exp_gen = [v + 35]` (`i64`).
     - Compute `slot_ptr = &rt_ext_bytes_tab + (slot_idx << 6)`.
     - Load `state_gen = [slot_ptr + 0]`, `owner_tid = [slot_ptr + 24]`.
     - Check `state_gen == ((exp_gen << 8) | 1)` and `owner_tid == (l.tc.load base)`; on mismatch, jump to cold `rt_err_ext_bytes_revoked` / `rt_err_ext_bytes_thread`.
     - Load width-`W` word from `(i64->ptr (base_or_off + off))` and tag as fixnum (or jump to cold BigInt boxer for `i64`/`u64` outside 61-bit fixnum range).
   - **Heap-backed arm (`backing != nil`)**:
     - Load width-`W` word from `(l.loadx T backing (base_or_off + off) 1 14)` (standard tag-2 string payload offset `+14`).

**GC Rooting & Rule P1 Compliance**:

- For `u8`, `u16`, `u32`, `f32`, `f64` (unboxed), and in-fixnum `i64`/`u64`: the inline fast path contains **zero allocations and zero safepoints**. Raw `base_or_off` and `slot_ptr` have lifetimes strictly inside a single safepoint-free leaf region, satisfying AIR rule P1.
- For `i64`/`u64` outside the 61-bit fixnum range (cold BigInt allocation path) and `ext-bytes-copy-str`: the cold path passes the loaded raw `i64` word (not any derived `ptr`) to `rt_w1d_i64_to_val` / `rt_w1d_alloc_big2`, or passes the GC-rooted `val` `v` to `rt_b_ext_bytes_copy_str` (which re-validates `slot_ptr` and reloads `base_or_off` after allocating the destination `str`!).
- **Rule P1 invariant**: no `ptr` derived from `base_or_off` or `backing` is ever live across an allocation or safepoint, verified automatically by `xa-air-verify-mod` and `alien-ir-verify`.

### 4.4 Per-Target Lowering (x86-64, AArch64, `wasm32`)

- **x86-64**:
  - `rt_ext_bytes_tab` sits in `.bss` (32 KiB, 64-byte aligned, emitted in `src/xa_comp_mod.aln` alongside `rt_mmap_tab`).
  - Unaligned little-endian `i16`/`i32`/`i64` loads execute in one instruction on x86-64.
  - `rt_ext_bytes_*` routines are compiled into the `src/xa_air_rt_x64_tmpl_data.aln` / `src/xa_air_rt_x64_tmpl_pal.aln` template shards via `make templates`.
- **AArch64 (Linux, Android, iOS, macOS)**:
  - `rt_ext_bytes_tab` sits in `.bss` (`src/xa_be_a64_prog_a.aln`).
  - Unaligned little-endian `ldrh`/`ldr w`/`ldr x` are baseline architectural on ARMv8-A normal memory (`PROT_READ` file mappings).
  - Tag-folded descriptor loads (`+3`, `+11`, `+19`, `+27`, `+35`) fit within AArch64's signed 9-bit `ldur` range (`-256..+255`), requiring zero extra address arithmetic.
- **`wasm32` (`wasm32-unknown-unknown`, `wasm32-wasi`)**:
  - No POSIX `mmap` exists on `wasm32`. `rt_ext_bytes_tab` is **not emitted** on `wasm32` (0 bytes of static `.data`/`.bss` overhead; `ffi-ext-bytes-wrap` is rejected at link/compile time or traps `unsupported-platform` on `wasm32`, and `xa-be-wasm-layout-data-shaken` drops all unreachable host-table code).
  - On `wasm32`, every `ext-bytes` is heap-backed (`backing_val != nil`, `slot_idx == -1`), created via `ext-bytes-from-str` or `ext-bytes-slice`.
  - The `wasm32` inline lowering folds the `backing == nil` check directly to the heap-backed arm (or traps if `nil`), so `RowSegView` and `SearchSegView` run 100% identically on `wasm32` with zero dead native-table bloat.

---

## 5. OS and POSIX `mmap` Safety Contract

### 5.1 Immutability Precondition

Only **immutable, finalized, directory-locked segment files** (`seg-<c>-<n>.adms` of kind `SEG-KIND-ROWS` or `SEG-KIND-SEARCH`, listed in the active durable `ADMN` manifest) may ever be `mmap`ped by `ext/db_mobile/core/adm_store_posix.c`:

- Active `ADML` logs, `manifest.0`/`manifest.1`, and in-progress checkpoint files are **never** `mmap`ped.
- Every segment file lives inside the edition directory protected by the database's exclusive `flock(name_fd, LOCK_EX | LOCK_NB)` and process-wide mutex registry ([`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 6.3).
- Sealed `ADME v1` segments are **never** `mmap`ped for direct reading; they are read via bounded `pread` into heap buffers and decrypted per 64 KiB chunk.

### 5.2 Safe Mapping Sequence and Zero-FD-Budget Overhead

When `adm_store_posix.c` maps an immutable segment file `name` inside `ed_fd`:

1. Open with `openat(ed_fd, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW)`.
2. Call `fstat(fd, &st)`:
   - verify `S_ISREG(st.st_mode)` (reject symlinks, directories, FIFOs, devices);
   - verify `st.st_size >= ADMS_MIN_BYTES` (84) and `st.st_size <= ADMS_MAX_FILE_BYTES` (64 MiB + header + block-CRC footer);
   - verify `(uint64_t)st.st_size == expected_manifest_length` (the exact byte length recorded in `ADMN` `SegEntry.length`).
3. Check the process/database virtual-address cap (default: **512 MiB** on 64-bit native; **disabled / heap fallback** on 32-bit platforms or when `mmap_enabled = false`).
4. Map with `mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0)`.
5. **Close `fd` immediately** (`close(fd)`) after `mmap` succeeds. Per POSIX, the mapping holds its own kernel vnode/file reference until `munmap`, so **mapped segments consume 0 file descriptors** against the 23-fd budget of [`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 3.3.
6. Advise the kernel conservatively:
   - `madvise(base, min(st.st_size, 65536), MADV_WILLNEED)` for the header/directory page(s) only (never prefault the entire file);
   - `madvise(base, st.st_size, MADV_RANDOM)` for `ADRS v2` row segments (point lookups) and `MADV_NORMAL` for `ADMF` search segments.
7. Register `(base, st.st_size, db_incarnation_tag)` via `alien_ext_bytes_register` on the DB thread.

### 5.3 `SIGBUS` and External Truncation Honesty

POSIX `mmap` has one fundamental OS property that must be stated plainly:

- If a hostile or buggy **external process** (ignoring the database's `flock`) truncates a mapped segment file beneath a live `MAP_PRIVATE` mapping, or if the underlying flash/filesystem suffers an unrecoverable I/O read error while paging in a clean file page, the OS kernel delivers **`SIGBUS`**, which terminates the process.
- **No `sigsetjmp`/`longjmp` recovery**: catching `SIGBUS` in a signal handler and jumping across arbitrary Alien/C frames is unsound (it can corrupt thread-context state, leak locks, or violate async-signal-safety). This design does **not** install a `SIGBUS` handler.
- This is the exact documented contract of SQLite (`PRAGMA mmap_size`) and LMDB on Linux, iOS, and Android.
- **Fail-safe runtime fallback**: apps or platforms that cannot tolerate `SIGBUS` (for example, databases on unreliable external SD cards, 32-bit targets, or tests exercising fault injection) set `mmap_enabled = false` at open (or fall back automatically if `mmap` returns `ENOMEM`/`EINVAL`), in which case `adm_store_posix.c` reads segments via `pread` into heap `str` and wraps them with `ext-bytes-from-str`.

### 5.4 Memory Accounting: Linux `VmHWM`, Android RSS, and iOS Jetsam (`phys_footprint`)

- **Clean file-backed pages vs dirty anonymous heap**:
  - Today, reading a 64 MiB segment into a heap `str` allocates **64 MiB of dirty anonymous pages** (plus up to 2x transient copying-GC overhead during major collection = ~128+ MiB `VmHWM`!). Dirty anonymous pages cannot be reclaimed on mobile devices without swap (iOS and most Android configurations have no disk swap).
  - With `mmap(PROT_READ, MAP_PRIVATE)`, mapped segment pages are **clean file-backed page-cache pages**. Unread pages are never faulted in (0 bytes RSS). Faulted pages are shared with the OS page cache and are **evictable by the kernel under memory pressure** without killing the app.
  - On **Linux / Android**: clean file-backed pages count toward `RssFile` (and `VmRSS` / `VmHWM` only for pages actually faulted in), **not** `RssAnon` or `PssDirty`. With `ADMS v2` lazy verification, a cold open faults `< 64 KiB` of file pages instead of the whole database.
  - On **iOS (Jetsam `phys_footprint`)**: Apple's `task_info(TASK_VM_INFO)` `phys_footprint` explicitly excludes clean read-only file-backed pages, so `ext-bytes` removes immutable segment data from Jetsam pressure almost completely! (Note: `VmHWM` on Linux still counts faulted `RssFile`, so benchmarks report `VmHWM`, `RssAnon`, and `RssFile` separately per section 8.1.)
  - On memory-pressure notifications (iOS `didReceiveMemoryWarning` / Android `onTrimMemory`), the host shell may call `madvise(base, len, MADV_DONTNEED)` on idle `ADRS`/`ADMF` mappings (note: on Linux `MADV_DONTNEED` on file-backed `MAP_PRIVATE` discards page-table entries so clean pages are re-faulted from page cache on next touch without corrupting data; on Apple Darwin, `madvise(..., MADV_FREE_REUSABLE)` is used only for anonymous memory, while clean file-backed pages are already reclaimed automatically by the Mach VM pager, so Darwin does not call `MADV_DONTNEED` on file mappings).

---

## 6. Lazy Per-Block CRC32C Verification (`ADMS v2`)

### 6.1 Why `ADMS v1` Forces Full-File Reads on Open

In [`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln) (`adms-decode`), `ADMS v1` lays out `[80-byte header][payload][4-byte whole-file CRC32C]`, and [`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln) (`search-seg-open-view`) additionally computes a whole-file CRC32C over the `ADMF v1` payload. Opening a 50 MiB segment therefore reads and checksums all 50 MiB upfront, faulting every OS page into RAM even if the app only runs one point lookup.

### 6.2 `ADMS v2` Block-CRC32C Envelope Layout (Backward-Compatible)

`ADMS v1` remains 100% readable (eager whole-file CRC32C). New checkpoints of `SEG-KIND-ROWS` and `SEG-KIND-SEARCH` write **`ADMS v2`** (`version = 2` in the existing 80-byte `ADMS` header; zero changes to `ADMN v1` manifest format):

- **Block size**: `ADMS_BLOCK_BYTES = 65536` (64 KiB, matching `ADME v1`'s chunk size and a multiple of both 4 KiB and 16 KiB OS page sizes).
- **Layout**:
  - `header[0 .. 80)`: identical 80-byte `ADMS` header with `version = 2` (offsets `0..79`, storing `payload_len`, `kind`, `schema_fp`, `schema_version`, `owner_id`, `def_version`, `cut_lsn`, `checkpoint_id`).
  - `payload[80 .. 80 + payload_len)`: unchanged `ADRS v2` or `ADMF v1` payload bytes.
  - `block_crcs[footer_off .. footer_off + nblocks * 4)`: array of `nblocks` little-endian `u32` Castagnoli CRC32C values, where:
    - `body_bytes = 80 + payload_len`;
    - `nblocks = ceil(body_bytes / 65536) = (body_bytes + 65535) >> 16`;
    - `block_crcs[b]` is `crc32c(0, file[b * 65536 .. min((b + 1) * 65536, body_bytes)))`.
  - `footer_crc32c[total_len - 4 .. total_len)`: little-endian `u32` Castagnoli CRC32C over `header[0 .. 80)` followed by `block_crcs[0 .. nblocks * 4)`.
- **Total file length**: `80 + payload_len + nblocks * 4 + 4`.
  - For a maximum-size 64 MiB payload (`67,108,864` bytes): `body_bytes = 67,108,944`, `nblocks = 1,025`, `block_crcs` = **4,100 bytes** (0.006% storage overhead!).
- **Manifest binding**: `ADMN v1` `SegEntry.length` stores `total_len` and `SegEntry.crc32c` stores `footer_crc32c`, binding the header, payload length, and every block's CRC32C without bumping `ADMN` version.

### 6.3 Lazy Open and Verified-Block Bitmap

Each opened `ADMS v2` view (`RowSegView` or `SearchSegView`) owns a small mutable/thread-confined **verified-block bitmap** (`!u8-vec` of `ceil(nblocks / 8)` bytes):

- **Size**: 1 bit per 64 KiB block:
  - 64 MiB segment (`ADMS-MAX-PAYLOAD-BYTES`, `1,025` blocks): **129 bytes**;
  - 100 MiB segment (`1,600` blocks, if cap is raised later): **200 bytes**.
- **On open (`adms-v2-open-lazy`)**:
  1. Check `len >= 88` (`80 + 4 + 4`), magic `"ADMS"`, `version == 2`, `payload_len <= ADMS-MAX-PAYLOAD-BYTES`, and exact `total_len == 80 + payload_len + nblocks * 4 + 4`.
  2. Compute `crc32c` over `header[0 .. 80)` chained with `block_crcs[0 .. nblocks * 4)` via `ext-bytes-crc32c`, and verify equality with `footer_crc32c` and with `SegEntry.crc32c`.
  3. Verify block `0` (`file[0 .. min(65536, body_bytes))`) and mark bit `0` in the bitmap.
  4. Total bytes touched on open: **<= 70 KiB** (typically `< 8 KiB` for small headers + footer), completing in **`< 0.4 ms`**!
- **On every read of payload range `[off, off + len)` (`adms-v2-ensure-verified`)**:
  1. If `len == 0`, return `Ok`.
  2. Compute `file_lo = 80 + off`, `file_hi = 80 + off + len - 1`, `b_lo = file_lo >> 16`, `b_hi = file_hi >> 16`.
  3. For each block `b` from `b_lo` to `b_hi`:
     - If bit `b` is already set in the bitmap, skip (1-byte bit test, O(1)).
     - Otherwise compute `ext-bytes-crc32c(0, seg_view, b * 65536, block_len(b))` and compare against `block_crcs[b]`.
     - On mismatch: **fail closed** with `SegBadCrc` / `CodecBadPayload` before returning any byte from block `b`!
     - On match: set bit `b` in the bitmap.
- **RowSegView and SearchSegView lazy open**:
  - `RowSegView`: `row-seg-open-view-lazy` validates the 24-byte `ADRS v2` header, `ADSC` schema, and `nt * 24`-byte table directory (verifying their covering blocks via `adms-v2-ensure-verified`). Instead of eagerly scanning all `nrows` PKs and offsets on open (`scan-pks-strict-asc` / `scan-offs-mono`), `bsearch-exact` and `row-seg-get` already verify local PK monotonicity and `data-start <= o_i <= o_{i+1} <= data-end` on every accessed row, after calling `adms-v2-ensure-verified` on every touched PK, offset, and row-byte span.
  - `SearchSegView`: `search-seg-open-view-lazy` validates the 88-byte `ADMF v1` header and section bounds (in block 0) and skips the redundant whole-file `ADMF` CRC scan when opened from a verified `ADMS v2` envelope (every doc-table, block-index, term-block, postings, and pref12 read calls `adms-v2-ensure-verified` on its accessed byte span before decoding).
- **Full-file scrub**: `OP-MAINTAIN` verify mode (and `row-seg-open-view` / `search-seg-open` strict validation) iterates `b = 0 .. nblocks - 1` to verify every block and structural invariant on demand.
- **Pure state threading**: because Alien's engine core is pure (`step : (EngineState, Request) -> (EngineState, Response)`), the verified-block bitmap is a compact immutable `u8-vec` (updated via FBIP `!u8-vec` or copy-on-first-touch of a 129-byte vector, at most `nblocks` updates over the lifetime of a segment) stored in `RowSegView` / `SearchSegView` and threaded through `EngineState` (or returned alongside query results).

---

## 7. Formal Verification Plan (Lean 4) and Safety Argument

### 7.1 Safety Argument Summary

- **Memory safety**: pure code can only obtain an `ext-bytes` via `ext-bytes-from-str` (backed by a GC-traced immutable `str`) or `ffi-ext-bytes-wrap` (backed by a host-validated slot in `rt_ext_bytes_tab`). Every read checks overflow-safe bounds (section 4.2) and same-thread live generation (invariants E1-E3, section 3.3) before touching memory.
- **GC soundness**: `ext-bytes` has one traced `val` slot (`+8`), zero raw pointers in GC-scanned slots, zero finalizers, and zero derived `ptr` values live across safepoints (AIR rule P1, checked by `xa-air-verify-mod` and `alien-ir-verify`).
- **Integrity**: every byte read from an `ADMS v2` segment lies in one or more 64 KiB blocks whose Castagnoli CRC32C matched `block_crcs[b]`, which itself matched `footer_crc32c` and the durable `ADMN` manifest's `SegEntry.crc32c`.

### 7.2 New Lean 4 Proof Obligations

Added to [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (Init-only, `0 sorry`, 100% `#print axioms` audited, wired into `make verify-db-mobile` and `make verify`):

- **`ext_bytes_bounds_no_overflow`**: for all 64-bit integers `byte_len`, `off`, `width` (or `n`) with `0 <= byte_len <= EXT_BYTES_MAX_LEN`, the overflow-safe guard `0 <= off && 0 <= width && width <= byte_len && off <= byte_len - width` implies `off + width <= byte_len` in mathematical `Nat` with zero `i64`/`u64` wraparound, and for nested sub-slices `(v.slice(off1, len1)).slice(off2, len2)`, the composed range `[off1 + off2, off1 + off2 + len2)` lies strictly within `[0, v.byte_len)`.
- **`ext_bytes_pin_liveness`**: in a state-machine model of `rt_ext_bytes_tab` (states `FREE`, `LIVE`, `REVOKED`, `RETIRED`, monotonic 48-bit `gen`, `pin_count`, `owner_tid`), no `revoke`/`munmap` transition is enabled while any active snapshot or query holds a pin (`pin_count > 0`); once `revoke` runs, every descriptor carrying an older `(slot_idx, expected_gen)` fails the `state_gen == (expected_gen << 8) | 1` check on every subsequent read, even after the slot is reallocated with a newer `gen' > expected_gen`.
- **`lazy_block_crc_complete`**: for any `ADMS v2` segment with `body_bytes = 80 + payload_len`, any valid payload range `[off, off + len)` (`len > 0`, `off + len <= payload_len`), and any byte index `k` with `80 + off <= k < 80 + off + len`, the block index `b = k / 65536` satisfies `b_lo <= b <= b_hi < nblocks`, so after `adms-v2-ensure-verified` succeeds, byte `k` is covered by a verified block CRC32C bound to `footer_crc32c`.

---

## 8. Benchmark Methodology, Honest Expected Outcomes, and Wave Plan

### 8.1 Measurement Plan

Every benchmark runs on Linux x86-64 (quiet host, >= 5 runs, medians of per-run percentiles, matched corpus and query log per [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 12.4) and AArch64 (`qemu-aarch64` for functional parity; physical Apple Silicon / Android 15 when attached, labeled accordingly):

- **Memory breakdown (W6)**: report **all three** counters from `/proc/self/status` for each isolated process:
  - `VmHWM` (peak total RSS including faulted file pages);
  - `RssAnon` (peak dirty anonymous heap memory);
  - `RssFile` (clean reclaimable file-backed page-cache pages).
  - On Apple platforms, report lifetime peak `phys_footprint` via `task_info(TASK_VM_INFO)` (which excludes clean read-only file-backed mappings; explicitly labeled alongside Linux counters and never conflated).
- **Cold/warm open latency (W5 & W3 reopen)**:
  - 100k-record W5 open (`ADRS v2` + `ADMF v1` inside `ADMS v2` with `ext-bytes` + `mmap`) vs SQLite3 WAL + FTS5 (`1.39 ms` baseline).
  - W3 durable OLTP reopen vs SQLite3 WAL `full` (`0.39 ms` baseline).
- **Hot-path search & OLTP regression check (W2 & W3)**:
  - Verify `ext-bytes` inline reads cause zero regression (target `<= 5%` variance, exact bit-identical `match_hash`, `srank_hash`, `point_hash`, `range_hash`) on W2 search-as-you-type (`p50`/`p99`) and W3 point/range reads vs heap `str`.
- **Fallback parity**: run the same correctness and differential suite with `mmap_enabled = false` and on `wasm32-wasi` (Node/Bun).

### 8.2 Honest Expected Outcomes

- **100k `VmHWM` / `RssAnon`**: expected to drop from **245.8 MiB** toward **10-30 MiB** `RssAnon` (exact value measured in Wave R2-3 after wiring `RowSegView` + `SearchSegView`, since only active deltas, small bitmaps, and query transients remain in the GC heap).
- **100k W5 open and W3 reopen**: expected to drop from **14.50 ms** and **24.32 ms** to **`< 1.0 ms`** (touching `< 64 KiB` on open instead of copying and CRC-scanning tens of MiB).
- **Wasm32**: `wasm32` has no POSIX `mmap`, so Wasm32 keeps heap-backed `ext-bytes` via `ext-bytes-from-str`; Wasm32 still benefits from `ADMS v2` lazy block CRC on open when chunks are paged, and pays zero binary-size bloat for native `mmap` code.
- **Sealed `ADME v1`**: encrypted segments continue decrypting 64 KiB chunks into heap buffers; `ext-bytes` does not change encrypted-segment RSS.
- **No pre-measurement headline claims**: all numbers above are projections; published docs and charts will report only measured Wave R2-3 results.

### 8.3 Delivery Wave Plan

- **Wave R2-1: Compiler & Runtime `ext-bytes` Core + Lean Bounds/Pin Proofs**:
  - Add kind `64` (`ext-bytes`) to `src/xa_air.aln`, `src/xa_comp_types.aln`, `src/xa_air_rt_core.aln`, `src/xa_air_rt_w1_sys_gc.aln`, and `src/xa_comp_word.aln` (inline fast paths + polymorphic slow-path support).
  - Implement `rt_ext_bytes_tab` and host C ABI (`alien_ext_bytes_register`, `_pin`, `_unpin`, `_revoke`, `_force_revoke_tag`) + `ffi-ext-bytes-wrap` on x86-64 and AArch64; heap-backed-only lowering on `wasm32`.
  - Regenerate x86-64 template shards (`make templates`) and verify Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K` parity, `alien-ir-verify`, `qemu-aarch64`, and `wasm32` under Node/Bun.
  - Land Lean 4 theorems `ext_bytes_bounds_no_overflow` and `ext_bytes_pin_liveness` in `bench/verify/db_mobile/DbMobileProofs.lean`.
  - Tests: GC stress across forced minor/major collections and `with-arena` evacuation, wrong-thread and `par-let` trap rejection, freeze rejection, stale/revoked generation rejection, overflow boundary offsets (`INT64_MAX`, negative, `len - W + 1`), and `alien_lib_thread_detach` busy check.
- **Wave R2-2: POSIX `mmap` Host Adapter + `ADMS v2` Lazy 64 KiB Block CRC32C**:
  - Add `mmap` segment mapping (with immediate `close(fd)`, `fstat` regular-file + exact-length check, VA cap, `mmap_enabled = false` fallback, and trap-drain `force_revoke_tag`) to `ext/db_mobile/core/adm_store_posix.c` and `adm_core.c` under `-Wall -Wextra -Werror` and `make test-sanitizers` (ASan, UBSan, Valgrind).
  - Implement `ADMS v2` block-CRC32C encoder, lazy opener, verified-block bitmap, and `adms-v2-ensure-verified` in `lib/db_mobile/segment.aln` (preserving 100% `ADMS v1` read compatibility).
  - Land Lean 4 theorem `lazy_block_crc_complete` in `bench/verify/db_mobile/DbMobileProofs.lean`.
  - Tests: single-bit corruption in header, footer, block 0, middle block, and final partial block (all caught fail-closed before interpretation), 23-fd budget verification with 448 mapped segments, `mmap_enabled = false` fallback parity, and trap-drain zero-leak test under ASan/UBSan.
- **Wave R2-3: `RowSegView` / `SearchSegView` Wiring, Benchmarks, and Doc Sync**:
  - Migrate `RowSegView` (`lib/db_mobile/row_seg_view.aln`) and `SearchSegView` (`lib/db_mobile/search_seg.aln`) to `ext-bytes` + `ADMS v2` lazy block verification (with `ext-bytes-from-str` on Wasm32, sealed `ADME v1`, and pure unit tests).
  - Run `make check`, `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and W2/W3/W5/W6 benchmarks (`bench/db_mobile/run_bench.aln`, `bench/db_mobile/run_w3w4_bench.aln`); update `bench/db_mobile/results*.json`, charts, and user docs per `AGENTS.md` Rule 13.
