<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2: Pinned Read-Only Host Memory Byte Views (`ext-bytes`) and POSIX `mmap` Segment Backing (Design)

- **Status**: draft v2, under design review.
- **Scope**: Runtime Request R2 from [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) (section 6.13, gate G-R2 in section 15.2). Covers:
  - the general-purpose `ext-bytes` runtime value and privileged runtime leaf lowering across x86-64, AArch64, and `wasm32` (`src/xa_air*.aln`, `src/xa_comp_*.aln`, `src/xa_be_*.aln`);
  - the per-thread (TC-owned) host mapping table (`TC.ext_bytes_tab_ptr`) and POSIX read-only `mmap` adapter in `ext/db_mobile/core/`;
  - zero-copy in-place `ADMS v1` CRC32C verification and `RowSegView` / `SearchSegView` wiring in `lib/db_mobile/{segment,recover,step_open,step_state,ffi_lib,ffi_serve_native,row_seg_view,search_seg}.aln` with **zero changes to `ADMN v1` or `ADMS v1` on-disk formats**;
  - Lean 4 proof obligations in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean).
- **Review gate**: follows [`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md). No compiler, runtime, C11, or `lib/db_mobile/` implementation starts until unanimous three-way panel approval (or maintainer decision after escalation) lands on `main`.

## Contents

1. [Summary, Goals, and Non-Goals](#1-summary-goals-and-non-goals)
2. [Heap Representation, Type System, and Dedicated API](#2-heap-representation-type-system-and-dedicated-api)
3. [Ownership, Per-Thread Table, GC Inventory, and Revocation Epoch](#3-ownership-per-thread-table-gc-inventory-and-revocation-epoch)
4. [AIR, MIR, Runtime Leaf Lowering, and Target Parity](#4-air-mir-runtime-leaf-lowering-and-target-parity)
5. [OS and POSIX `mmap` Safety Contract](#5-os-and-posix-mmap-safety-contract)
6. [Zero-Copy `ADMS v1` Recovery and Engine Boundary](#6-zero-copy-adms-v1-recovery-and-engine-boundary)
7. [Formal Verification Plan (Lean 4) and Safety Argument](#7-formal-verification-plan-lean-4-and-safety-argument)
8. [Benchmark Methodology, Experimental Hypotheses, and Wave Plan](#8-benchmark-methodology-experimental-hypotheses-and-wave-plan)

---

## 1. Summary, Goals, and Non-Goals

### 1.1 Motivation and Existing Measurements

AlienDB Mobile reads immutable `ADRS v2` row segments ([`lib/db_mobile/row_seg_view.aln`](../lib/db_mobile/row_seg_view.aln)) and `ADMF v1` search segments ([`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln)) without deserializing rows or posting lists into heap maps. Today, however, `adm_core.c` reads every required segment file into a heap buffer via `pread` and copies it into an Alien `str` across `OP-LOAD`, and `adms-decode` copies the payload again via `(sub raw 80 (- n 4))`. That forces every immutable segment byte into dirty anonymous GC heap memory (and up to 2x transient memory during copying GC).

Existing Linux x86-64 benchmarks ([`bench/db_mobile/results.json`](../bench/db_mobile/results.json) and [`bench/db_mobile/results_w3w4.json`](../bench/db_mobile/results_w3w4.json)) record the current whole-process baselines, whose scopes differ from a pure file-backed reopen:

- **100k-record `alien_dbm_bench.aln` whole-process peak (`VmHWM`)**:
  - AlienDB Mobile: **245.8 MiB** (`251,736 KiB`), measured once at process exit after W1 in-memory bulk load of 100k docs, W2 queries, ADMF encoding, and the W3 in-memory HAMT microbench.
  - SQLite3 WAL + FTS5: **8.8 MiB** (`9,040 KiB`) for build+query; **4.0 MiB** (`4,052 KiB`) for separate-process `sqlite_reopen` (`1.386 ms`).
  - Note: Alien's recorded W5 `14.50 ms` times an in-process `search-seg-open-view` of an already-in-memory ADMF `str` plus one `pref12-top200` query, not a separate-process file-backed reopen.
- **W3 durable OLTP reopen (`bench_w3_durable.c`, 10k seed + 1k batch + single commits, `durability=full`, warm page cache)**:
  - AlienDB Mobile: **24.323 ms**, `VmHWM` **19.6 MiB** (`read` + `OP-LOAD` copy into GC heap + recovery).
  - SQLite3 WAL `full` (`PRAGMA mmap_size = 0`): **0.386 ms**, `VmHWM` **4.2 MiB**.

Section 8.1 defines a matched, isolated-process file-backed reopen and query benchmark so R2's actual memory and latency impact is measured apples-to-apples against SQLite3.

### 1.2 Summary of the Design

Runtime Request R2 introduces `ext-bytes`, a first-class, immutable, read-only byte-view value engineered to be **correct by construction**:

- **Unified 48-byte heap descriptor (tag 5, header kind 64)**: holds one GC-traced backing slot (`nil` for native host-mapped views, or an immutable heap `str` for `wasm32`, sealed `ADME v1`, and non-mmap fallback), a base address or sub-offset, an exact byte length, a packed `(expected_gen << 12) | slot_idx` word, and a unique never-reused 64-bit `owner_id`.
- **Per-thread (TC-owned) mapping table**: each Alien thread context (`TC`) owns its own private mapping table (`TC.ext_bytes_tab_ptr`, `TC.ext_bytes_tab_cap`, up to 4,096 slots) and a unique, never-reused 64-bit `TC.owner_id`. Every host-mapped read checks `desc.owner_id == TC.owner_id` FIRST before touching any table memory. Consequence: zero cross-thread reads of table memory, zero locks or atomics on reads, zero AArch64 acquire/release publication hazards, and zero cross-thread tag collisions.
- **Revocation Epoch Invariant (`TC.ffi_depth == 0`)**: `alien_ext_bytes_revoke`, `alien_ext_bytes_force_revoke_tag`, and `alien_ext_bytes_force_revoke_thread` run ONLY on the owning thread when `TC.ffi_depth == 0` (zero active Alien frames on `tc`) and invoke `unmap_cb` strictly between `REVOKED` and `FREE` with generation incremented. No Alien read can ever overlap `munmap` or see a mid-frame revocation.
- **Dedicated non-polymorphic API + audited privileged runtime leaves**: `ext-bytes` has its own dedicated pure (`--caps none`) API (`ext-bytes-p`, `ext-bytes-from-str`, `ext-bytes-len`, `ext-bytes-u8-at`, `ext-bytes-u16-at`, `ext-bytes-u32-at`, `ext-bytes-i64-at`, `ext-bytes-u64-at`, `ext-bytes-slice`, `ext-bytes-to-str`, `ext-bytes-crc32c`, `ext-bytes-eq`, `ext-bytes-eq-str-at`, `ext-bytes-cmp-str-range`). Existing polymorphic builtins (`len`, `byte`, `char-code-at`, `bytes-*-at`, `equal`, `rt_val_hash`) are **not** extended to accept `ext-bytes`. All `ext-bytes-*` ops lower to dedicated `nogc` privileged runtime leaves (`call.rt`), emitting zero privileged ops in user AIR and zero new AIR opcodes, with `0 B` Wasm32 bloat on programs that do not use `ext-bytes`.
- **Unchanged `ADMN v1` and `ADMS v1` formats**: R2 keeps `ADMN v1` and `ADMS v1` 100% unchanged and preserves 100% of open-time whole-segment CRC32C verification and P5 global PK/offset monotonicity checks. `recover.aln` verifies each `ADMS v1` segment's CRC32C directly in place over the `mmap`'d `ext-bytes` using `ext-bytes-crc32c` (zero heap copy of segment bytes), and `adms-decode-ext` returns a zero-copy `ext-bytes-slice` payload view.

### 1.3 Goals

- **G1 Memory safety without copying**: let `--caps none --strict-types` Alien code read immutable host-mapped `ADMS v1` segment files directly with zero heap copy of backing bytes, zero use-after-unmap, and overflow-safe bounds checking.
- **G2 Copying-GC and verifier soundness**: keep raw host pointers out of GC-scanned roots and out of live registers across safepoints (AIR rules R1-R4, P1 in [`docs/AIR.md`](AIR.md)), update every GC/arena/remset/freeze/transfer/capture/sandbox/ACR scanner for kind `64`, and pass `xa-air-verify-mod` and `alien-ir-verify` with zero verifier weakenings.
- **G3 Cross-target code sharing and zero Wasm32 bloat**: run identical `RowSegView` and `SearchSegView` code across x86-64, AArch64 (Linux, Android, iOS, macOS), and `wasm32` (heap-backed fallback), with `-O1 == -O2 == GC64K` parity and `0 B` stripped Wasm32 delta when `ext-bytes` is unused.
- **G4 Eliminate segment heap copies and dirty anonymous RSS**: keep immutable `ADRS v2` and `ADMF v1` segment bytes in clean, OS-reclaimable file-backed mappings instead of dirty anonymous GC heap.
- **G5 Bounded fd and VA budgets**: close each segment's file descriptor immediately after `mmap` (0 retained fds against the 23-fd budget of [`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 3.3) and bound total mapped virtual address space with deterministic fallback to bounded `pread`.

### 1.4 Non-Goals

- **No `ADMS v2` or lazy partial-CRC open in R2**: R2 keeps `ADMN v1` and `ADMS v1` unchanged and preserves full open-time segment CRC32C and P5 structural validation. If future >50 MiB workloads require sub-millisecond lazy chunked CRC open, that belongs in a separate future `ADMN v2` / `ADMS v2` format design addendum with its own explicit integrity contract.
- **No writable `mmap`**: `ext-bytes` is strictly read-only (`PROT_READ | MAP_PRIVATE`). Writes stay on explicit `pwrite`/`fdatasync`/`F_FULLFSYNC`.
- **No arbitrary pointer dereference from pure code**: `--caps none` code can only read an `ext-bytes` supplied across the `!ffi` / host boundary or wrapped from an immutable `str` via `ext-bytes-from-str`.
- **No in-place reading of sealed `ADME v1` segments**: encrypted segments stay strictly on the existing chunk-decrypted heap path in [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) (`ext-bytes-from-str`).
- **No `SIGBUS` catching via `sigsetjmp`/`longjmp`**: external uncoordinated truncation or in-place file modification bypassing advisory `flock` is an explicit OS fault boundary (section 5.3).
- **No cross-thread sharing of host-mapped `ext-bytes`**: host-mapped views are strictly confined to their registering OS thread's `TC.owner_id`.
- **No replacement of `fd-mmap-ro`**: the existing Linux `!fs` handle API in [`src/xa_air_rt_w1_uring.aln`](../src/xa_air_rt_w1_uring.aln) (`rt_mmap_tab`) remains unchanged.

---

## 2. Heap Representation, Type System, and Dedicated API

### 2.1 Exact Heap Object Layout

In [`src/xa_air.aln`](../src/xa_air.aln) (`xa-air-kind-info-lo`, line 643) and [`docs/AIR.md`](AIR.md) Appendix A, heap header kinds are multiples of 8 in `8..248`. Kind **`64`** is unassigned across all compiler, GC, and runtime modules.

An `ext-bytes` value is a **48-byte (6-word), immutable, tag-5 boxed heap object** of header kind **`64`**:

- **Tagged `val` representation**: `obj_addr | 5` (tag 5 = boxed other).
- **Word +0 (tagged offset `-5`)**: `header = (48 << 8) | 64` (`0x3040`; total size 48 bytes, kind 64, flags 0; bit 0 reserved for GC forwarding).
- **Word +8 (tagged offset `+3`, GC-traced `val`)**: `backing_val`:
  - `nil` (immediate `7`) for a native host-mapped view;
  - an immutable heap `str` (tag 2) for a heap-backed view (used on `wasm32`, on native `mmap_enabled = false` or VA-cap fallback, for decrypted `ADME v1` segments, and for pure `--caps none` unit tests).
- **Word +16 (tagged offset `+11`, untraced `i64`)**: `base_or_off`:
  - when `backing_val == nil`: raw host virtual address of byte 0 of this view (`slot.base_ptr + sub_off`);
  - when `backing_val != nil`: byte offset `sub_off >= 0` into `backing_val`'s payload.
- **Word +24 (tagged offset `+19`, untraced `i64`)**: `byte_len`:
  - exact byte length of this view, with invariant `0 <= byte_len <= EXT_BYTES_MAX_LEN` (`2^30 = 1,073,741,824` bytes; `<= backing_val.len - sub_off` when heap-backed; `<= slot.map_len - sub_off` when host-mapped).
- **Word +32 (tagged offset `+27`, untraced `i64`)**: `slot_and_gen`:
  - `0` when heap-backed (`backing_val != nil`);
  - `(expected_gen << 12) | slot_idx` when host-mapped (`backing_val == nil`), where `slot_idx` is in `0 .. 4095` (12 bits) and `expected_gen` is a nonzero 48-bit monotonic generation in `1 .. 2^48 - 1`. Because `12 + 48 = 60` bits, the canonical token `(gen << 12) | slot_idx` is always a positive 61-bit signed Alien fixnum (`1 .. 2^60 - 1`) with zero BigInt promotion.
- **Word +40 (tagged offset `+35`, untraced `i64`)**: `owner_id`:
  - `0` when heap-backed;
  - nonzero unique 64-bit `TC.owner_id` of the registering thread when host-mapped.

Kind `64` has **exactly one traced `val` slot at `+8`**, identical in shape to `symbol` (24), `cell` (40), `raw-f64-struct` (120), `raw-i64-struct` (152), `future` (176), and `slice` (200). Section 3.4 enumerates every single runtime scanner that must register kind `64`.

### 2.2 Type System, Generic Runtime Behavior, and `rt_tail_guard`

- **Static type**: `ext-bytes` is a built-in primitive type in [`src/xa_comp_types.aln`](../src/xa_comp_types.aln) (disjoint from `str`, `slice`, and `u8-vec`), accepted by `--strict-types`.
- **Runtime predicate**: `(ext-bytes-p x) -> bool` (pure) returns `t` iff `(tag x == 5) && (kind x == 64)`. `(stringp x)` returns `nil` on `ext-bytes`.
- **No polymorphic extension of existing byte/string builtins**: `len`, `byte`, `char-code-at`, `sub`, `slice`, `bytes-u16-at`, `bytes-u32-at`, `bytes-i64-at`, `bytes-u64-at`, `bytes-f32-at`, `bytes-f64-at`, `bytes-crc32c`, and `crc32c-str` are **not** modified to accept `ext-bytes`. Existing `str` inline fast paths, Wasm32 diet routines, and `-O2` CSE allowlists remain 100% untouched.
- **Generic runtime routines on kind `64`**:
  - `(eq a b)`: descriptor pointer identity (zero dereference, never traps).
  - `(equal a b)`: identity-only for `ext-bytes` (returns `t` iff `(eq a b)`, never dereferences `base_ptr`, never traps on revoked views, and adds zero branches to `rt_equal_slow` / `rt_w1d_eq_self_fast`). Byte-content equality uses dedicated `(ext-bytes-eq a b)`.
  - **HAMT map keys (`rt_val_hash`)**: `ext-bytes` is **disallowed as a HAMT map key**. `rt_val_hash` traps cleanly with `ext-bytes: not-hashable` on kind `64`, so a revocable view can never be stored as a map key and can never trap during unrelated map lookups or rehashes.
  - `rt_type_name`: returns `"ext-bytes"`.
  - `rt_print` / `format-sexp` / `str`: formats `#<ext-bytes len=N>` using only `desc.byte_len` (zero dereference of `base_ptr`, never traps on revoked views).
  - `rt_tail_guard` ([`src/xa_air_rt_link.aln`](../src/xa_air_rt_link.aln) (`:2045-2267`), [`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:1584-1672`), [`src/xa_be_wasm.aln`](../src/xa_be_wasm.aln) (`:429`)): adds return-guard support for `-> ext-bytes` (tag 5, kind 64) so guarded tail calls returning `ext-bytes` keep O(1) stack across x86-64, AArch64, and `wasm32`.

### 2.3 Dedicated Pure API (`--caps none`) and Exact Check Order

Every `ext-bytes-*` read, slice, conversion, comparison, and checksum operation is **pure** (`caps = 0`, valid under `--caps none --strict-types`) and enforces the **same deterministic check order**:

1. **Type check**: verify `ext-bytes` operand (tag 5, kind 64) and fixnum offset/length arguments (`rt_err_type` / `rt_err_not_num`).
2. **Owner and liveness check FIRST** (when `backing_val == nil`):
   - Check `desc.owner_id == TC.owner_id`. On mismatch: trap `ext-bytes: wrong-thread` **without reading any table memory**.
   - Unpack `slot_idx = slot_and_gen & 4095`, `expected_gen = slot_and_gen >> 12`. Check `TC.ext_bytes_tab_ptr != 0 && slot_idx < TC.ext_bytes_tab_cap` and `slot.state_gen == ((expected_gen << 8) | 1)`. On mismatch: trap `ext-bytes: revoked`.
3. **Overflow-safe bounds check SECOND** (section 4.2): negative offsets/lengths are always rejected (`rt_prim_oob`; never rebased like `byte`/`char-code-at`).
4. **Sandbox fuel charge** (for variable-length operations when `sandbox == 2`): charge proportional to byte length (per 4 KiB chunk) before scanning/copying.
5. **Memory access / return**.

Exact pure signatures:

- `(ext-bytes-p x) -> bool`: runtime type predicate.
- `(ext-bytes-from-str (s str)) -> ext-bytes`: O(1) zero-copy heap-backed wrapper (`backing_val = s`, `base_or_off = 0`, `byte_len = (len s)`, `slot_and_gen = 0`, `owner_id = 0`). Traps `ext-bytes: length-exceeds-max` if `(len s) > EXT_BYTES_MAX_LEN` (`2^30`).
- `(ext-bytes-len (v ext-bytes)) -> i64`: checks owner and liveness first, then returns `byte_len`.
- `(ext-bytes-u8-at (v ext-bytes) (off i64)) -> i64`: unsigned byte `[0..255]`.
- `(ext-bytes-u16-at (v ext-bytes) (off i64)) -> i64`: little-endian unsigned 16-bit integer.
- `(ext-bytes-u32-at (v ext-bytes) (off i64)) -> i64`: little-endian unsigned 32-bit integer.
- `(ext-bytes-i64-at (v ext-bytes) (off i64)) -> int`: little-endian signed 64-bit integer (fixnum if in signed 61-bit range `[-2^60, 2^60 - 1]`, else BigInt, matching `bytes-i64-at` in [`src/xa_air_rt_w1_data_bytes.aln`](../src/xa_air_rt_w1_data_bytes.aln) (`:129-168`)).
- `(ext-bytes-u64-at (v ext-bytes) (off i64)) -> int`: little-endian unsigned 64-bit integer (fixnum if `< 2^60`, else BigInt, matching `bytes-u64-at`).
- `(ext-bytes-slice (v ext-bytes) (off i64) (n i64)) -> ext-bytes`: zero-copy 48-byte sub-view sharing `backing_val`, `slot_and_gen`, and `owner_id`, with `base_or_off = v.base_or_off + off` and `byte_len = n` (valid for full-length `[0, byte_len)` and empty-at-end `[byte_len, 0)`).
- `(ext-bytes-to-str (v ext-bytes) (off i64) (n i64)) -> str`: allocates an immutable `str` of length `n` and copies `n` bytes (used only to materialize returned column values or schema headers).
- `(ext-bytes-crc32c (seed i64) (v ext-bytes) (off i64) (n i64)) -> i64`: Castagnoli CRC32C over `[off, off + n)` calling the existing `rt_crc32c_raw` leaf in [`src/xa_air_rt_w1_fd.aln`](../src/xa_air_rt_w1_fd.aln) (`:355-387`) (SSE4.2 hardware leaf `rt_crc32c_hw` on x86-64 when `rt_has_sse42 == 1`, portable slicing-by-4 `rt_crc32c_sw` fallback on AArch64 and non-SSE4.2 x86-64; charges sandbox fuel per 4 KiB chunk when `sandbox == 2`).
- `(ext-bytes-eq (a ext-bytes) (b ext-bytes)) -> bool`: checks owner and liveness on **both** `a` and `b` first (even when `(eq a b)`), then compares `byte_len` and byte contents (with sandbox fuel charging when `sandbox == 2`).
- `(ext-bytes-eq-str-at (v ext-bytes) (off i64) (s str)) -> bool`: zero-allocation equality of `v[off .. off + (len s))` against `s` (returns `nil` if `off < 0` or `(len s) > byte_len - off` after owner/liveness check).
- `(ext-bytes-cmp-str-range (v ext-bytes) (off i64) (n i64) (key str)) -> i64`: zero-allocation lexicographic byte comparison of `v[off .. off + n)` against `key`, returning `-1`, `0`, or `1` (used by `SearchSegView` term-dictionary binary search).

### 2.4 Host `!ffi` Construction and C ABI

Host-mapped view construction requires **`!ffi`** (rejected in Tier-2 `sandbox == 2`, `par-pool` workers where `non-main == 2`, and ACR green actors where `TC+122888 != 0`, matching `rt_ffi_handle_new` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:1176-1209`)):

- `(ffi-ext-bytes-wrap (slot-tok i64)) -> ext-bytes !ffi`:
  - Validates `slot_tok > 0`, unpacks `slot_idx = slot_tok & 4095` and `gen = slot_tok >> 12`, verifies `gen in 1 .. 2^48 - 1`, `TC.ext_bytes_tab_ptr != 0`, `slot_idx < TC.ext_bytes_tab_cap`, and `slot.state_gen == ((gen << 8) | 1)` in **the calling thread's own `TC` table**.
  - Allocates a 48-byte host-mapped `ext-bytes` descriptor with `backing_val = nil`, `base_or_off = slot.base_ptr`, `byte_len = slot.map_len`, `slot_and_gen = slot_tok`, `owner_id = TC.owner_id`.
  - **Compile-time error on `wasm32`**: `(ffi-ext-bytes-wrap ...)` is rejected during compilation when targeting `wasm32`.
- **Host C ABI** (exported by `--lib` native objects; all routines are `(attrs noguard no-tc)` and obtain `tc = pthread_getspecific(rt_lib_tc_key)` on host `gs:`/`x28`, matching `rt_lib_thread_detach` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:544-575`)):
  - `int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, void (*unmap_cb)(void *, size_t), uint32_t flags)`:
    - Operates ONLY on `tc`'s own table. Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `base == NULL`, `len == 0`, `len > EXT_BYTES_MAX_LEN`, `(uintptr_t)base + len < (uintptr_t)base` (address-wrap check), or unknown `flags != 0`.
    - Lazily allocates `tc->ext_bytes_tab_ptr` (initial 64 slots = 4 KiB via `rt_pal_mmap_anon_raw`, doubling up to `EXT_BYTES_THREAD_MAX_SLOTS = 4096` slots = 256 KiB; new slots initialize with `gen = 1, state = FREE`).
    - Claims a `FREE` slot, sets `base_ptr`, `map_len`, `pin_count = 1`, `owner_tag`, `unmap_cb`, `state_gen = (gen << 8) | 1`, increments `TC.ext_bytes_live_cnt`, and returns canonical `slot_tok = (gen << 12) | slot_idx > 0` (or negative error code `ADM_EXT_ERR_*`).
  - `int32_t alien_ext_bytes_pin(int64_t slot_tok)` / `int32_t alien_ext_bytes_unpin(int64_t slot_tok)`:
    - Validate canonical `slot_tok` against `tc`'s own table (`slot_idx < cap`, `state_gen == (gen << 8) | 1`). Checked `pin_count` arithmetic rejects overflow at `UINT64_MAX` and underflow at `0`.
  - `int32_t alien_ext_bytes_revoke(int64_t slot_tok)`:
    - **Revocation Epoch check**: rejects with `ADM_EXT_ERR_ACTIVE_FRAME` if `TC.ffi_depth != 0` (`load(TC+70040) != 0`).
    - Validates canonical `slot_tok` in `tc`'s own table and requires `pin_count == 0` (returns `ADM_EXT_ERR_PINNED` otherwise).
    - Transitions `state_gen` to `REVOKED` (`(gen << 8) | 2`), invokes `unmap_cb(base_ptr, map_len)` (or `rt_pal_munmap_raw(base_ptr, map_len)` if `unmap_cb == NULL`) strictly between `REVOKED` and `FREE`, increments `gen` (setting `state = RETIRED` (`3`) if `gen == 2^48 - 1`, else `state = FREE` (`0`)), clears `base_ptr`/`map_len`/`unmap_cb`, and decrements `TC.ext_bytes_live_cnt`.
  - `int32_t alien_ext_bytes_force_revoke_tag(uint64_t owner_tag)`:
    - Operates ONLY on `tc`'s own table; rejects with `ADM_EXT_ERR_ACTIVE_FRAME` if `TC.ffi_depth != 0`.
    - Revokes and unmaps every `LIVE` slot in `tc`'s table matching `owner_tag` regardless of leftover `pin_count`, following the exact `LIVE -> REVOKED -> unmap_cb -> gen++ -> FREE/RETIRED` transition.
  - `int32_t alien_ext_bytes_force_revoke_thread(void)`:
    - Operates ONLY on `tc`'s own table; rejects with `ADM_EXT_ERR_ACTIVE_FRAME` if `TC.ffi_depth != 0`.
    - Revokes and unmaps every `LIVE` slot in `tc`'s table regardless of `owner_tag` or `pin_count`.

---

## 3. Ownership, Per-Thread Table, GC Inventory, and Revocation Epoch

### 3.1 Why GC Finalizers Are Rejected

Alien's garbage collector ([`src/xa_air_rt_core.aln`](../src/xa_air_rt_core.aln), [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln), [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln)) is a two-generation **copying** collector. Dead nursery objects are abandoned without visitation, and surviving objects are copied to to-space. Relying on GC timing to `munmap` segment mappings would retain virtual address space unpredictably and race with segment deletion (storage contract S6 in [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 6.10). **GC never owns or unmaps host memory**; it only moves the 48-byte `ext-bytes` descriptor.

### 3.2 Per-Thread (TC-Owned) Mapping Table and Unique `TC.owner_id`

Instead of a process-global table, each Alien thread context (`TC`, 128 KiB, allocated by `rt_lib_alloc_tc_raw` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:279`)) owns four private fields in the free TC region immediately following the R1 handle table (`TC+72704..73712`):

- **`TC+73712` (`ext_bytes_owner_id`, `u64`)**: unique, never-reused 64-bit thread incarnation ID assigned at TC creation via atomic `xadd` on process-global `rt_ext_bytes_next_owner_id` (initialized to `1`). Even if a freed `TC` virtual address is later reused by `mmap`, its `owner_id` is strictly greater and never collides with any prior `TC`.
- **`TC+73720` (`ext_bytes_tab_ptr`, `u64`)**: pointer to this thread's private slot table (`0` until first `alien_ext_bytes_register` on this thread).
- **`TC+73728` (`ext_bytes_tab_cap`, `u64`)**: current capacity (`0`, or power of 2 in `64..4096`).
- **`TC+73736` (`ext_bytes_live_cnt`, `u64`)**: count of `LIVE` slots currently owned by this `TC`.

Each 64-byte slot in `TC.ext_bytes_tab_ptr` holds:

- `+0`: `state_gen` (`(gen << 8) | state`, `state in {0=FREE, 1=LIVE, 2=REVOKED, 3=RETIRED}`, initial `gen = 1`).
- `+8`: `base_ptr` (`u64`).
- `+16`: `map_len` (`u64`).
- `+24`: `pin_count` (`u64`).
- `+32`: `owner_tag` (`u64`, database incarnation tag local to this thread).
- `+40`: `unmap_cb` (`u64`, saved `void (*)(void *, size_t)` callback or `0`).
- `+48..+63`: zero padding to 64 bytes.

Because only the owning thread ever allocates, reads, updates, or frees `TC.ext_bytes_tab_ptr`:

- **Zero cross-thread table reads**: if any other thread holds a descriptor with `desc.owner_id != TC.owner_id`, the integer compare traps `ext-bytes: wrong-thread` immediately before any table memory is addressed.
- **Zero locks and zero atomics on reads and mutations**: no global spinlock, no AArch64 acquire/release publication race between `register` and `read`, and no possibility of thread B revoking thread A's `owner_tag`.
- **Per-thread capacity scales cleanly**: growing up to 4,096 slots per thread supports up to 9 full 448-segment databases simultaneously on one DB thread without any global table contention.

### 3.3 Revocation Epoch Invariant and Lifecycle Cleanup (`adm_core.c`)

Four invariants make every read race-free and leak-free by construction:

- **Invariant E1 (No Cross-Thread Escape, Deterministic `par-let` Rejection)**:
  - Every cross-thread transfer, freeze, capture, wire-encode, sandbox-iso, and ACR capture path rejects host-mapped `ext-bytes` (`backing_val == nil`), as enumerated in section 3.4.
  - `rt_b_par_run` ([`src/xa_air_rt_w2_par_pool.aln`](../src/xa_air_rt_w2_par_pool.aln) (`:2307-2349`)), `rt_b_pmap`, `rt_b_pmap_vec`, `rt_b_pfold`, and `rt_b_future` scan captured closure environments and input collections for host-mapped `ext-bytes` **before** selecting serial vs pool-worker execution, trapping deterministically with `ext-bytes: cannot capture host-mapped view in parallel task` on both serial and pool schedules.
- **Invariant E2 (Owner-First Check)**:
  - Every host-mapped read checks `desc.owner_id == TC.owner_id` before indexing `TC.ext_bytes_tab_ptr`.
- **Invariant E3 (Revocation Epoch Invariant: `TC.ffi_depth == 0`)**:
  - `alien_ext_bytes_revoke`, `alien_ext_bytes_force_revoke_tag`, and `alien_ext_bytes_force_revoke_thread` require `TC.ffi_depth == 0` (`load(TC+70040) == 0`). Therefore no mapping can ever be revoked or unmapped while any Alien frame is active on `tc`.
  - Consequence 1: a read and `munmap` can never execute concurrently or reentrantly.
  - Consequence 2: within any single Alien call, a live `ext-bytes` cannot become revoked mid-call, guaranteeing `-O1 == -O2` parity by construction (reinforced by excluding all `ext-bytes-*` from `-O2` AST CSE in section 4.1).
  - Consequence 3: if a stale descriptor survives in the Alien heap across calls and a later call attempts to read it after revocation, `slot.state_gen` has `state != 1` or a strictly greater `gen`, so the read traps cleanly with `ext-bytes: revoked`.
- **Invariant E4 (Complete Cleanup Across R1 Direct-Handle, Legacy Serve-Loop, Trap, and Implicit Thread Exit)**:
  - **R1 direct-handle mode (`adm_open_r1` / `adm_step_r1` / `adm_close_r1` in [`lib/db_mobile/ffi_lib.aln`](../lib/db_mobile/ffi_lib.aln))**: every Alien call returns to C with `TC.ffi_depth == 0`. `adm_core.c` performs `mmap` + `alien_ext_bytes_register` before `adm_load_ext_r1` and performs `alien_ext_bytes_revoke` (which calls `munmap` before `unlinkat`) on the DB thread between calls when `TC.ffi_depth == 0`. On trap or close, `adm_core.c` calls `alien_ext_bytes_force_revoke_tag(db_incarnation_tag)` on the DB thread while `TC.ffi_depth == 0`, strictly before `alien_lib_thread_detach()`.
  - **Legacy `adm_serve_loop` mode ([`ext/db_mobile/core/adm_core.c`](../ext/db_mobile/core/adm_core.c) (`:486-503`), [`lib/db_mobile/ffi_serve_native.aln`](../lib/db_mobile/ffi_serve_native.aln))**: `mmap` + `alien_ext_bytes_register` runs on `db_thread_main` inside a dedicated `ADM_CMD_LOAD_EXT` dispatch command at the top-level serve-loop boundary (never nested inside a pure query). Because `serve_loop` holds `TC.ffi_depth == 1` until it returns, obsolete segments unpinned during a long-lived serve loop are queued on the host's deferred-revoke list and unmapped when `serve_loop` exits (deployments needing immediate mid-session per-checkpoint unmap use R1 direct-handle mode). On normal shutdown or trap exit of `serve_loop`, `db_thread_main` executes `alien_ext_bytes_force_revoke_thread()` strictly **after** `serve_loop` returns (`TC.ffi_depth == 0`) and **before** calling `alien_lib_thread_detach()`.
  - **Detach busy check**: `rt_lib_thread_detach` ([`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:555-562`)) returns `-1` (busy) if `TC+73736 != 0` (`ext_bytes_live_cnt != 0`), matching R1 handles (`TC+73696` / `TC+73704`).
  - **Implicit pthread-exit defense in depth**: `rt_lib_tc_free(tc)` ([`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:216-264`), called by `rt_lib_tc_destroy` pthread-key destructor) revokes and unmaps any residual `LIVE` slots in `tc->ext_bytes_tab_ptr` via their saved `unmap_cb` (or `rt_pal_munmap_raw`), unmaps `tc->ext_bytes_tab_ptr`, and zeroes the TC fields **before** freeing `tc`'s heaps or unmapping `tc`.

### 3.4 Complete GC, Arena, Remset, Freeze, Transfer, Capture, Sandbox, and ACR Site Inventory

Every single runtime site that enumerates single-slot (`+8`) or pointer-bearing kinds MUST be updated for kind **`64`** (bit `64 / 8 = 8`, mask bit `1 << 8 = 256`):

- **Bitmask sites**:
  1. `38305832 -> 38306088` (one-slot kinds at `+8`):
     - [`src/xa_air_rt_core.aln`](../src/xa_air_rt_core.aln) (`:745`) (`rt_gc_scan_obj`)
     - [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1885`) (`rt_w1s_freeze_val_nolock`)
     - [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:2087`) (`rt_w1s_fwd_obj`)
  2. `577282104 -> 577282360` (pointer-bearing kinds in hot 2-gen copying GC loops):
     - [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln) (`:134`) (`rt_w1s_gc_scan_major_loop`)
     - [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:123`) (`rt_w1s_gc_scan_minor_loop`)
     - [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1018`) (`rt_w1s_gc_scan_major_loop_sbin`)
  3. `577282106 -> 577282362` (pointer-bearing kinds in perm-heap freezer):
     - [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1812`) (`rt_w1s_freeze_copy_nolock`)
- **Explicit kind lists and graph walkers**:
  4. [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln) (`:727`) (`rt_w1s_arena_evac_val`): trace `+8` (`backing_val`).
  5. [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln) (`:807`) (`rt_w1s_evac_slots`): return `[p+8, p+16)` for kind `64`.
  6. [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln) (`:874`) (`rt_w1s_remset_ptr_obj_p`): return `1` for kind `64`.
  7. [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1097`) (`rt_w1s_gc_scan_obj_2gen`): trace `+8`.
  8. [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1239`) (`rt_w1s_gc_scan_obj_minor`): trace `+8`.
  9. [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1752-1935`) (`rt_w1s_freeze_copy_nolock` / `rt_w1s_freeze_val_nolock`): **lock-safe rejection of host-mapped `ext-bytes`**. Before writing any forwarding pointer, if `sub == 64 && backing_val == nil`, `rt_w1s_freeze_copy_nolock` returns error status `3`. `rt_w1s_freeze_val_nolock` handles `u<= root_st 3` / `u<= est 3` by clearing `tc+432` bit 0 and releasing `rt_perm_lock` BEFORE trapping with `ext-bytes: cannot freeze host-mapped view` (zero deadlock, zero partial forwarding state). Host-mapped `ext-bytes` cannot be frozen into global constants; heap-backed `ext-bytes` freezes normally by freezing `+8`.
  10. [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) (`:988-1027`) (`rt_w2p_copy_capture`, actor `spawn`): reject host-mapped `ext-bytes`; trace and relocate `+8` for heap-backed `ext-bytes`.
  11. [`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln) (`:54-63`) (`rt_w2p_xf_fields`), `:391-405` (`rt_w2p_xf_val` small-object `<= 64 B` fast path routes kind `64` to `rt_w2p_xf_val_slow` alongside kinds `40`, `144`, `176`), `:444-473` & `:923` (`rt_w2p_xf_pack_loop` / unpack): reject host-mapped `ext-bytes` before packing; trace and relocate `+8` for heap-backed `ext-bytes`.
  12. [`src/xa_air_rt_w2_par_lock.aln`](../src/xa_air_rt_w2_par_lock.aln) (`:1603-1735`) (`rt_w2p_enc_val`, remote wire encode): reject host-mapped `ext-bytes` as unserializable; encode or reject heap-backed `ext-bytes` cleanly.
  13. [`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) (`:273-377`) (`rt_w2s_iso_enc_val`, isolated sandbox IPC): reject host-mapped `ext-bytes`; handle heap-backed `ext-bytes`.
  14. [`src/xa_air_rt_w2_sb_iso.aln`](../src/xa_air_rt_w2_sb_iso.aln) (`:1220-1240`) (`rt_w2s_jev_rec` / `rt_jit_evacuate_val`): reject host-mapped `ext-bytes`; evacuate heap-backed `ext-bytes` via `rt_w2s_jev_tagbox1`.
  15. [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:2735-2755`) (ACR green-actor capture copier): reject host-mapped `ext-bytes`; trace `+8` for heap-backed `ext-bytes`.
- **Phase-0 mechanical lint**: Wave R2-1 adds a Phase-0 check in `tools/xa_run_tests.aln` verifying that every single-slot GC, arena, freeze, transfer, capture, sandbox, and ACR kind list includes kind `64`.

---

## 4. AIR, MIR, Runtime Leaf Lowering, and Target Parity

### 4.1 Zero New AIR Opcodes, Zero Privileged Ops in User AIR, Zero `-O2` CSE Hazards

- **Zero new AIR-H or AIR-L opcodes**: `xa-air-kind-info-lo` in [`src/xa_air.aln`](../src/xa_air.aln) (`:643`) adds one entry for `"ext-bytes"` (`'(64 5 -5 35 nil)`).
- **Dedicated audited privileged runtime leaves (`call.rt`)**: user AIR **never** emits `l.sym.addr`, `l.i64.to.ptr`, or `l.tc.load base`. Every `ext-bytes-*` builtin lowers to a dedicated runtime leaf via standard `call.rt`:
  - `rt_ext_bytes_from_str`, `rt_ext_bytes_len`, `rt_ext_bytes_u8_at`, `rt_ext_bytes_u16_at`, `rt_ext_bytes_u32_at`, `rt_ext_bytes_i64_at`, `rt_ext_bytes_u64_at`, `rt_ext_bytes_slice`, `rt_ext_bytes_to_str`, `rt_ext_bytes_crc32c`, `rt_ext_bytes_eq`, `rt_ext_bytes_eq_str_at`, `rt_ext_bytes_cmp_str_range`.
- **Unmodified unprivileged verification**: because user AIR contains only ordinary `call.rt` calls, `--caps none` user modules pass `xa-air-verify-mod` ([`src/xa_air_verify.aln`](../src/xa_air_verify.aln)) and `alien-ir-verify` ([`tools/ir_verify/xa_irv_air.aln`](../tools/ir_verify/xa_irv_air.aln)) with **zero verifier weakenings**. The runtime leaves themselves live in the privileged runtime (`src/xa_air_rt_w1_data_ext_bytes.aln`) and are verified by `xa-air-verify-mod-opts`.
- **`-O2` AST CSE and AIR GVN safety**:
  - None of `ext-bytes-*` appear on `xa-o2-cse-bi1-p` or `xa-o2-cse-bi2-p` in [`src/xa_comp_o2.aln`](../src/xa_comp_o2.aln) (`:1876-1907`).
  - `xa-o2-cse-op-ok-p` ([`src/xa_comp_o2.aln`](../src/xa_comp_o2.aln) (`:1910-1940`)) invalidates CSE of pure user-defined functions across any `!ffi` or `extern-c` call.
  - Combined with the Revocation Epoch Invariant (`TC.ffi_depth == 0`), `-O1 == -O2` value and error parity holds by construction.

### 4.2 Overflow-Safe Bounds Arithmetic

Every fixed-width read of width `W in {1, 2, 4, 8}` at signed fixnum offset `off` checks:

1. `off >= 0` (signed compare; negative offsets trap `rt_prim_oob`).
2. `byte_len >= W` (prevents underflow of `byte_len - W`).
3. `off <= byte_len - W` (unsigned compare after `off >= 0` and `byte_len >= W`).

Every range operation `[off, off + n)` (`ext-bytes-slice`, `ext-bytes-to-str`, `ext-bytes-crc32c`, `ext-bytes-cmp-str-range`) checks:

1. `off >= 0` and `n >= 0`.
2. `n <= byte_len`.
3. `off <= byte_len - n`.

No `off + W` or `off + n` sum is ever compared against `byte_len`, eliminating 64-bit integer wraparound by construction (proved over `UInt64` / `BitVec 64` in section 7.2).

### 4.3 GC Rooting and AIR Rule P1 Inside the Runtime Leaves

- **Non-allocating leaves (`attrs noguard`, zero safepoints)**: `rt_ext_bytes_len`, `rt_ext_bytes_u8_at`, `rt_ext_bytes_u16_at`, `rt_ext_bytes_u32_at`, `rt_ext_bytes_crc32c`, `rt_ext_bytes_eq`, `rt_ext_bytes_eq_str_at`, `rt_ext_bytes_cmp_str_range`, and the in-fixnum fast paths of `rt_ext_bytes_i64_at` / `rt_ext_bytes_u64_at` perform zero allocations and zero safepoints while any raw pointer (`base_or_off` or `TC.ext_bytes_tab_ptr`) is live.
- **Allocating leaves (`slice`, `to-str`, out-of-fixnum BigInt boxing for `i64`/`u64`)**:
  - `i64`/`u64` BigInt boxing loads the raw 64-bit integer first, drops all derived pointers, and passes only the raw `i64` word to `rt_w1d_i64_to_val` / `rt_w1d_alloc_big2`.
  - `rt_ext_bytes_slice` and `rt_ext_bytes_to_str` perform the owner/liveness and bounds checks first, allocate the 48-byte descriptor or destination `str` while keeping only the GC-rooted `val` `v` live across the allocation, and reload `backing_val` / `base_or_off` from `v` after allocation (so if GC moved `v` or `v.backing_val`, the post-allocation copy uses the relocated address).
  - Satisfies AIR Rule P1 automatically under `xa-air-verify-mod-opts`.

### 4.4 Per-Target Lowering (x86-64, AArch64, `wasm32`)

- **x86-64**:
  - Only one 8-byte `.bss` global (`rt_ext_bytes_next_owner_id`, initialized to `1` on startup / lazy CAS if `0`) is emitted alongside `rt_mmap_tab` in [`src/xa_comp_mod_mir.aln`](../src/xa_comp_mod_mir.aln) (`:1576`). No static global mapping table is emitted.
  - Unaligned little-endian `i16`/`i32`/`i64` loads execute in one instruction.
  - Runtime leaves compile into `src/xa_air_rt_x64_tmpl_data.aln` and `src/xa_air_rt_x64_tmpl_pal.aln` via `make templates`.
- **AArch64 (Linux, Android, iOS, macOS)**:
  - `rt_ext_bytes_next_owner_id` sits in `.bss` ([`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:305`)).
  - Unaligned little-endian `ldrh`/`ldr w`/`ldr x` are architectural on ARMv8-A normal memory (`PROT_READ` mappings).
  - Tag-folded descriptor offsets (`+3`, `+11`, `+19`, `+27`, `+35`) fit within AArch64's signed 9-bit `ldur` range (`-256..+255`).
- **`wasm32` (`wasm32-unknown-unknown`, `wasm32-wasi`)**:
  - **Zero native bloat**: `ext-bytes` runtime leaves are gated behind `"has-ext-bytes"` in [`src/xa_be_wasm_vec.aln`](../src/xa_be_wasm_vec.aln) (`:653`) and [`src/xa_be_wasm_diet.aln`](../src/xa_be_wasm_diet.aln) (`:582-624,863,966`) (mirroring `"has-slice"`). Programs that do not use `ext-bytes` pay **`0 B`** stripped raw and gzip delta (ratcheted by a Wave R2-1 test).
  - Host-table code and `rt_ext_bytes_next_owner_id` are never emitted on `wasm32`.
  - `(ffi-ext-bytes-wrap ...)` is a **compile-time error** on `wasm32`.
  - All `ext-bytes` values on `wasm32` are heap-backed (`backing_val != nil`), created via `ext-bytes-from-str` or `ext-bytes-slice`.

---

## 5. OS and POSIX `mmap` Safety Contract

### 5.1 Immutability Precondition

Only **immutable, finalized, directory-locked `ADMS v1` segment files** (`seg-<c>-<n>.adms` of kind `SEG-KIND-ROWS` or `SEG-KIND-SEARCH`, listed in the active durable `ADMN v1` manifest) may be `mmap`ped by `ext/db_mobile/core/adm_store_posix.c`:

- Active `ADML` logs, `manifest.0`/`manifest.1`, `genesis.adms`, and in-progress checkpoint files are **never** `mmap`ped.
- Every segment file lives inside the edition directory protected by the database's exclusive `flock(name_fd, LOCK_EX | LOCK_NB)` and process-wide mutex registry ([`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 6.3).
- Sealed `ADME v1` segments are **never** `mmap`ped; they remain on the bounded `pread` + 64 KiB chunk-decryption path in [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln).

### 5.2 Safe Mapping Sequence, VA Cap, and Automatic Fallback

When `adm_store_posix.c` maps an immutable `ADMS v1` segment file `name` inside `ed_fd`:

1. **Compile-time `O_NOFOLLOW` requirement**: on POSIX `mmap` targets, `adm_store_posix.c` requires real `O_NOFOLLOW != 0` (`#if !defined(O_NOFOLLOW) || (O_NOFOLLOW == 0) #error ... #endif`), removing the silent `0` fallback at [`ext/db_mobile/core/adm_store_posix.c`](../ext/db_mobile/core/adm_store_posix.c) (`:48-49`) for mmap builds.
2. **Non-blocking type-safe open**: open with `openat(ed_fd, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)` so opening a hostile FIFO never blocks before `fstat`. Account for the 1 transient FD against the 23-fd budget.
3. **Authoritative `fstat(fd, &st)`**:
   - verify `S_ISREG(st.st_mode)`;
   - verify `st.st_size >= 84` (`ADMS_MIN_BYTES`) and `st.st_size <= 84 + 67,108,864` (`ADMS_MAX_FILE_BYTES`);
   - verify `(uint64_t)st.st_size == expected_manifest_length` (`SegEntry.length`).
4. **VA cap and per-DB reservation**: reserve page-rounded VA (`round_up(st.st_size, sysconf(_SC_PAGESIZE))`, tested on both 4 KiB and 16 KiB page systems) against the process-wide VA cap (default **512 MiB** on 64-bit native, configurable; disabled on 32-bit targets or when `mmap_enabled = false`), accounting for concurrent live databases and overlapping checkpoint layouts.
5. **Map and close FD immediately**:
   - `base = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0)`.
   - `close(fd)` immediately (regardless of `mmap` success or failure). Mapped segments retain **0 file descriptors** against the 23-fd budget.
   - `madvise(base, st.st_size, MADV_RANDOM)` for `ADRS v2` row segments and `MADV_NORMAL` for `ADMF v1` search segments.
6. **Register on the DB thread**: call `alien_ext_bytes_register(base, (size_t)st.st_size, db_incarnation_tag, adm_posix_unmap_cb, 0)` on the owning DB thread.
7. **Complete cleanup on any partial error**: if `fstat`, VA reservation, `mmap`, or `alien_ext_bytes_register` fails, release the VA reservation, close `fd` (if open), and call `munmap(base, st.st_size)` (if mapped).
8. **Automatic bounded fallback**: if `mmap_enabled = false`, `mmap` fails with `ENOMEM`/`EINVAL`, the VA cap is saturated, or the thread's 4,096-slot table is full, `adm_core.c` falls back to bounded `pread` + `ext-bytes-from-str` (charging `st.st_size` against `manifest-heap-budget`). If neither VA nor `manifest-heap-budget` can admit the segment, open returns typed `ADM_ERR_CAPACITY_EXCEEDED` without publishing or deleting any files.

### 5.3 Honest OS Fault Boundary (`SIGBUS` and External In-Place Writes)

POSIX `mmap(PROT_READ, MAP_PRIVATE)` has two fundamental OS fault-boundary properties that apply equally to SQLite (`PRAGMA mmap_size`) and LMDB on Linux, Android, and Apple platforms:

- **External truncation / media read error (`SIGBUS`)**: if an uncoordinated external process (ignoring advisory `flock`) truncates a mapped segment file beneath a live mapping, or if the storage device suffers an unrecoverable read error while paging in a clean page, the OS kernel delivers `SIGBUS` and terminates the process. R2 does **not** install a `sigsetjmp`/`longjmp` `SIGBUS` handler.
- **External uncoordinated in-place `pwrite`**: on Linux and Darwin, an uncoordinated external write to the underlying file (bypassing advisory `flock`, including via aliased file descriptors or hard links) can become visible in unmodified `MAP_PRIVATE` pages after open-time CRC32C verification. Therefore, R2's integrity guarantee holds against cooperating processes respecting `flock` and storage media; external uncoordinated writes lie in the same OS fault boundary as truncation.
- **Memory safety preserved even under external mutation**: every `RowSegView` and `SearchSegView` decode continues to enforce all P5 bounds checks on every access (`ext-bytes` bounds + `ADRS`/`ADMF` structural bounds), so external byte mutation can never cause an out-of-bounds read or memory corruption.
- **Opt-out**: deployments requiring immunity from `SIGBUS` (for example, unreliable external SD cards) set `mmap_enabled = false` at open to use the `pread` + `ext-bytes-from-str` path.

### 5.4 Memory Accounting: Linux `VmHWM`, `RssAnon`, `RssFile`, and Apple `phys_footprint`

- Today, reading a segment into a heap `str` allocates dirty anonymous pages (plus up to 2x transient copying-GC overhead during major collection). Dirty anonymous pages cannot be reclaimed on mobile devices without swap.
- With `mmap(PROT_READ, MAP_PRIVATE)`, mapped segment pages are **clean file-backed page-cache pages**: shared with the OS page cache and evictable by the kernel under memory pressure.
- On **Linux / Android**: `/proc/self/status` `VmHWM` tracks lifetime peak total RSS (including faulted `RssFile`), whereas `RssAnon` and `RssFile` are point-in-time sampled counters. Benchmarks therefore report both `VmHWM` and named-point sampled `RssAnon` / `RssFile` identically for Alien and SQLite3 (section 8.1).
- On **Apple iOS / macOS**: `task_info(TASK_VM_INFO)` `phys_footprint` excludes clean read-only file-backed pages; any Apple footprint claim requires matched physical-device runs.

---

## 6. Zero-Copy `ADMS v1` Recovery and Engine Boundary

### 6.1 Keeping `ADMN v1` and `ADMS v1` 100% Unchanged

R2 makes **zero changes** to the `ADMN v1` manifest format or the `ADMS v1` segment format ([`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln)):

- `SegEntry.length` remains exact `ADMS v1` file length (`84 <= len <= 84 + 67,108,864`).
- `SegEntry.crc32c` remains the Castagnoli CRC32C over bytes `[0 .. len - 4)`.
- Existing `ADMS v1` readers, writers, sealed `ADME v1` segments (`lib/db_mobile/seal.aln`), and Lean theorem `p5_adms_segment_decoder_safe` ([`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (`:3298-3304`)) remain 100% valid with zero downgrade or migration risk.

### 6.2 Exact `!ffi` <-> Pure Engine Attachment Boundary

To keep the engine core strictly pure (`--caps none`) while injecting host-mapped `ext-bytes` segments cleanly:

- **`CoreState.loaded-segs`** ([`lib/db_mobile/step_state.aln`](../lib/db_mobile/step_state.aln) (`:86`)) changes type from `(map str str)` to `(map str ext-bytes)`.
- **Existing `OP-LOAD` (heap `str` path, used on `wasm32`, sealed `ADME v1`, and non-mmap fallback)**: `handle-load` in [`lib/db_mobile/step_open.aln`](../lib/db_mobile/step_open.aln) (`:456`) wraps incoming `bs` via `(ext-bytes-from-str bs)` and charges `(len bs)` against `manifest-heap-budget`. For large non-mmap segments (up to 64 MiB), `adm_core.c` transfers the `pread` buffer via a dedicated host-buffer read entrypoint (`adm_load_heap_r1`) rather than hitting the 16 MiB `ADM_ADMQ_MAX_BYTES` message cap.
- **New native `mmap` attachment path**:
  - In **R1 direct-handle mode** (`lib/db_mobile/ffi_lib.aln`): export `adm_load_ext_r1(h, name_ptr, name_len, slot_tok, finalize_flag)` (a thin `!ffi` wrapper that reads `name` via `ffi-read-str`, calls `(ffi-ext-bytes-wrap slot-tok)` to construct the `ext-bytes` descriptor, and invokes pure `--caps none` `(step-load-ext state name eb finalize)`).
  - In **legacy `adm_serve_loop` mode** (`lib/db_mobile/ffi_serve_native.aln`): add command `ADM_CMD_LOAD_EXT` at the top-level serve-loop boundary, performing the exact same `(ffi-ext-bytes-wrap slot-tok)` -> pure `step-load-ext` handoff.
- **Budget accounting in `step-load-ext`**: host-mapped `ext-bytes` segments charge only their 48-byte descriptor overhead against `manifest-heap-budget` (their backing bytes are bounded by the host VA cap in section 5.2).

### 6.3 In-Place Zero-Copy `ADMS v1` Verification and View Decoding

- **`recover.aln` (`verify-one-seg`, [`lib/db_mobile/recover.aln`](../lib/db_mobile/recover.aln) (`:368-395`))**:
  - Verifies `(ext-bytes-len b) == (sg/segentry-length se)` and `(ext-bytes-crc32c 0 b 0 (- n 4)) == (sg/segentry-crc32c se)` **directly in place over the `mmap`'d `ext-bytes`**, allocating **0 bytes** of segment data in the GC heap!
  - Preserves 100% of [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 6.7's open-time integrity contract: any single-bit corruption anywhere in any required segment fails open with `RecSegmentCorrupt` before replay or publication.
- **`segment.aln` (`adms-decode-ext`)**:
  - Decodes the 80-byte `ADMS v1` header via `ext-bytes-*` reads and returns a zero-copy payload view via `(ext-bytes-slice raw 80 (- n 84))` instead of `(sub raw 80 (- n 4))`.
- **`RowSegView` (`lib/db_mobile/row_seg_view.aln`) and `SearchSegView` (`lib/db_mobile/search_seg.aln`)**:
  - Store `ext-bytes` instead of `str` and read all headers, PKs, offsets, term blocks, postings, and pref12 tables via `ext-bytes-*` leaves.
  - Retain **100% of existing P5 global PK monotonicity (`scan-pks-strict-asc`), offset monotonicity (`scan-offs-mono`), and ADMF cross-section consistency checks** on open.

---

## 7. Formal Verification Plan (Lean 4) and Safety Argument

### 7.1 Safety Argument Summary

- **Memory safety**: pure `--caps none` code can obtain an `ext-bytes` only via `ext-bytes-from-str` (GC-traced immutable `str`) or `ffi-ext-bytes-wrap` (validated against the calling thread's own `TC.ext_bytes_tab_ptr`). Every read runs inside an audited runtime leaf that checks `desc.owner_id == TC.owner_id`, checks slot liveness/generation, and checks overflow-safe bounds before dereferencing memory.
- **GC and verifier soundness**: kind `64` has one traced `val` slot (`+8`) registered in all 15 runtime scanner sites (section 3.4), zero finalizers, zero privileged ops in user AIR, and zero derived raw `ptr` values live across safepoints (AIR Rule P1).
- **Integrity**: every required `ADMS v1` segment passes full whole-file CRC32C verification in place against `ADMN v1` `SegEntry.crc32c` and full P5 structural validation before open succeeds.

### 7.2 New Lean 4 Proof Obligations

Added to [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (Init-only, `0 sorry`, 100% `#print axioms` audited, wired into `make verify-db-mobile` and `make verify`):

- **`ext_bytes_bounds_u64_no_overflow`**:
  - Proved over `UInt64` / `BitVec 64` (matching the exact emitted unsigned compare sequence).
  - Given registration invariant `base_ptr + sub_off + byte_len <= 2^64` and `byte_len <= EXT_BYTES_MAX_LEN`, proves:
    - for any fixed-width read `W in {1, 2, 4, 8}`, the guard `off >= 0 && byte_len >= W && off <= byte_len - W` implies `off + W <= byte_len` AND `base_ptr + sub_off + off + W <= 2^64` with zero 64-bit wraparound;
    - for any slice `[off, off + n)`, the guard `off >= 0 && n >= 0 && n <= byte_len && off <= byte_len - n` admits valid full-length (`off = 0, n = byte_len`) and empty-at-end (`off = byte_len, n = 0`) slices, and nested slice composition stays within `[0, v.byte_len]` with zero wraparound.
- **`ext_bytes_owner_epoch_safety`**:
  - Models the per-thread TC mapping table (`owner_id` strictly monotonic and never reused across threads, `ffi_depth : Nat`, slots with `state in {FREE, LIVE, REVOKED, RETIRED}`, monotonic 48-bit `gen >= 1`, `pin_count : Nat`) with transitions:
    - `register(T, base, len, tag)`
    - `pin(T, tok)` / `unpin(T, tok)` (checked arithmetic)
    - `read(T, desc)` (active Alien frame: `ffi_depth(T) >= 1`)
    - `revoke(T, tok)` (requires `ffi_depth(T) == 0 && pin_count == 0`)
    - `force_revoke_tag(T, tag)` (requires `ffi_depth(T) == 0`)
    - `force_revoke_thread(T)` (requires `ffi_depth(T) == 0`)
  - Proves:
    - **Zero cross-thread access**: no `read(T', desc)` on any thread `T' != T` ever accesses `T`'s table or dereferences `desc.base_ptr`.
    - **Zero use-after-unmap**: every `read(T, desc)` that dereferences `base_ptr` occurs strictly between `register(T, s, g)` and the first `revoke` / `force_revoke_*` of `(T, s, g)` on the same thread `T`; once revoked, no stale descriptor `(s, g)` ever passes the `state_gen == (g << 8) | 1` check, even after slot `s` is reused with `g' > g`.
- **Explicit proof boundary**: Lean 4 proves the 64-bit bounds/address arithmetic and the per-thread owner/epoch state machine. Copying-GC forwarding, `with-arena` evacuation, `-O1 == -O2` parity, and POSIX `mmap`/`munmap` behavior are verified by `xa-air-verify-mod`, `alien-ir-verify`, C11 ASan/UBSan/Valgrind (`make test-sanitizers`), and the Wave R2-1/R2-2/R2-3 runtime tests.

---

## 8. Benchmark Methodology, Experimental Hypotheses, and Wave Plan

### 8.1 Matched Measurement Plan

Wave R2-3 adds a dedicated **isolated-process file-backed reopen + first-query benchmark** on Linux x86-64 (quiet host, >= 5 runs, medians of per-run percentiles, matched corpus and query log per [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 12.4) and functional parity on AArch64 (`qemu-aarch64` / physical hardware when attached, labeled explicitly):

- **Matched reopen + first-query workload (100k docs, `ADRS v2` + `ADMF v1` in `ADMS v1` vs SQLite3 WAL + FTS5)**:
  - Each run spawns a fresh isolated process for AlienDB Mobile and a fresh isolated process for SQLite3 opening the same pre-built 100k-record database on disk, executing the matched first query (point lookup + `pref12-top200`), and exiting.
  - **Page-cache control**: separately measure and label:
    - **Warm page-cache reopen** (files recently read/written, matching existing `bench_w3_durable.c`);
    - **Cold page-cache reopen** (issuing `posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED)` on both engines' database files before spawning the fresh process).
  - **SQLite3 `PRAGMA mmap_size` disclosure and matching**: run SQLite3 in **both** configurations: default `PRAGMA mmap_size = 0` AND matched `PRAGMA mmap_size = 536870912` (512 MiB).
- **Matched memory counters** (reported identically for BOTH Alien and SQLite3 from `/proc/self/status`):
  - `VmHWM` (lifetime peak total RSS including faulted file pages);
  - Named-point sampled `RssAnon` and `RssFile` at three fixed points: (1) immediately after `open`, (2) after first query, (3) after 100 queries.
  - Never compare sampled `RssAnon` of one engine against `VmHWM` of the other. On Apple hardware, report `phys_footprint` separately and only from physical-device runs.
- **Hot-path regression check (W2 & W3)**:
  - Measure W2 search-as-you-type (`p50`/`p99`) and W3 OLTP point/range latency with `ext-bytes` runtime leaves vs heap `str`, verifying bit-identical `match_hash`, `srank_hash`, `point_hash`, and `range_hash`.
- **Fallback and Wasm32 parity**:
  - Run the full correctness and differential suite with `mmap_enabled = false` and on `wasm32-wasi` (Node/Bun), plus ratchet stripped `wasm32` raw and gzip binary size delta (`0 B` on programs not using `ext-bytes`).

### 8.2 Experimental Hypotheses (No Pre-Measurement Claims)

All performance and footprint figures will be measured and reported honestly in Wave R2-3. The architectural hypotheses being tested are:

- **Anonymous heap (`RssAnon`)**: eliminating the `pread` -> `str` -> `sub` copies of immutable `ADRS v2` and `ADMF v1` segments is expected to remove segment-size scaling from Alien's `RssAnon` during reopen and query, moving segment pages into evictable `RssFile`.
- **Reopen latency**: replacing `pread` + GC heap allocation + `sub` copy with `mmap` + in-place hardware CRC32C is expected to reduce reopen latency on `ADMS v1` segments while preserving 100% open-time integrity. (Note: because `ADMS v1` still CRCs the whole segment on open, open latency scales linearly with segment bytes at CRC32C bandwidth; sub-millisecond lazy open on >50 MiB segments is explicitly out of scope for R2 and deferred to any future `ADMS v2` addendum.)
- **Hot-path overhead**: `call.rt` `nogc` leaf overhead vs inline `str` loads will be measured directly on W2/W3; if any hot loop shows measurable call overhead, a future follow-up can evaluate a verified typed AIR-L op without changing the public API or safety contract.

### 8.3 Delivery Wave Plan

- **Wave R2-1: Compiler, Per-Thread Runtime `ext-bytes` Core, All 15 GC/Transfer Sites, and Lean Proofs**:
  - Add kind `64` (`ext-bytes`) to `src/xa_air.aln`, `src/xa_comp_types.aln`, `rt_tail_guard` (x86-64, AArch64, `wasm32`), and all 15 GC/arena/remset/freeze/transfer/capture/sandbox/ACR sites listed in section 3.4, plus the Phase-0 kind-64 lint check.
  - Implement per-thread TC fields (`TC+73712..73744`), `rt_ext_bytes_next_owner_id`, `(attrs noguard no-tc)` C-ABI routines (`alien_ext_bytes_register`, `_pin`, `_unpin`, `_revoke`, `_force_revoke_tag`, `_force_revoke_thread`), `rt_lib_thread_detach` busy check, `rt_lib_tc_free` cleanup, `ffi-ext-bytes-wrap` (compile-time error on `wasm32`), and dedicated `nogc` runtime leaves in `src/xa_air_rt_w1_data_ext_bytes.aln`.
  - Gate `wasm32` behind `"has-ext-bytes"` in `src/xa_be_wasm_vec.aln` and `src/xa_be_wasm_diet.aln`; enforce `-O2` AST CSE invalidation across `!ffi` / `extern-c` calls in `src/xa_comp_o2.aln`; enforce deterministic pre-schedule `par-let`/`pmap`/`pfold`/`future` rejection.
  - Regenerate x86-64 template shards (`make templates`) and verify Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K` parity, `xa-air-verify-mod`, `alien-ir-verify`, `qemu-aarch64`, and `wasm32` (`0 B` stripped raw/gzip delta on non-`ext-bytes` programs).
  - Land Lean 4 theorems `ext_bytes_bounds_u64_no_overflow` and `ext_bytes_owner_epoch_safety` in `bench/verify/db_mobile/DbMobileProofs.lean`.
  - Named tests: minor/major GC & `with-arena` evacuation with `ext-bytes` (and nested sub-slices) as sole reference to a movable `str`; lock-safe global freeze rejection followed by a second valid freeze; actor `send`/`spawn`/ACR/sandbox-iso rejection of host-mapped views and safe relocation of heap-backed views; forced serial vs pool `par-let` deterministic rejection; wrong-thread trap (zero table read), `TC.ffi_depth != 0` revoke rejection, stale generation trap after slot reuse, checked pin overflow/underflow, `rt_val_hash` map-key rejection, `rt_tail_guard` `-> ext-bytes` test, `-O1 == -O2` read/revoke/read differential test across calls, and `alien_lib_thread_detach` busy check.
- **Wave R2-2: POSIX `mmap` Host Adapter, Safe Open/Fallback, and `!ffi` <-> Pure `step-load-ext`**:
  - Implement `mmap` segment mapping (compile-time `O_NOFOLLOW != 0`, `O_NONBLOCK` + authoritative `fstat`, immediate `close(fd)`, VA cap + per-DB reservation, automatic bounded `pread` fallback, full partial-error cleanup) in `ext/db_mobile/core/adm_store_posix.c` and `adm_core.c` under `-Wall -Wextra -Werror` and `make test-sanitizers` (ASan, UBSan, Valgrind).
  - Wire both R1 direct-handle mode (`adm_load_ext_r1` + immediate `ffi_depth == 0` revoke) and legacy `adm_serve_loop` mode (`ADM_CMD_LOAD_EXT` + `force_revoke_thread` after loop exit before `thread_detach`).
  - Wire `CoreState.loaded-segs` (`(map str ext-bytes)`), pure `step-load-ext`, in-place `ext-bytes-crc32c` in `recover.aln`, and zero-copy `adms-decode-ext` in `segment.aln`.
  - Named tests: named FIFO rejection (non-blocking), symlink rejection (`O_NOFOLLOW`), partial-failure cleanup (`mmap` succeeds, `register` fails), 4 KiB and 16 KiB VA-cap exhaustion and two-database 448-segment fallback tests (settle exact page-rounding cap tuning in Wave R2-2), 23-fd budget verification with 448 mapped segments, `mmap_enabled = false` fallback parity (including >16 MiB segments), and trap-drain + implicit pthread-exit zero-leak tests under ASan/UBSan/Valgrind.
- **Wave R2-3: `RowSegView` / `SearchSegView` Wiring, Matched Benchmarks, and Doc Sync**:
  - Migrate `RowSegView` (`lib/db_mobile/row_seg_view.aln`) and `SearchSegView` (`lib/db_mobile/search_seg.aln`) to `ext-bytes` while keeping 100% of P5 global monotonicity and ADMF consistency checks.
  - Run `make check`, `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and the new matched isolated-process reopen + W2/W3/W5/W6 benchmarks (`mmap_size = 0` and `512 MiB` on SQLite3, warm and `POSIX_FADV_DONTNEED` cold).
  - Update `bench/db_mobile/results*.json`, charts, and user docs per `AGENTS.md` Rule 13.
