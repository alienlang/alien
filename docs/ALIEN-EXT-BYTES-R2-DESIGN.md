<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2: Pinned Read-Only Host Memory Byte Views (`ext-bytes`) and POSIX `mmap` Segment Backing (Design)

- **Status**: draft v3, under design review.
- **Scope**: Runtime Request R2 from [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) (section 6.13, gate G-R2 in section 15.2). Covers:
  - the general-purpose `ext-bytes` runtime value and privileged runtime leaf lowering across x86-64, AArch64, and `wasm32` (`src/xa_air*.aln`, `src/xa_comp_*.aln`, `src/xa_be_*.aln`);
  - the per-thread (TC-owned) host mapping table (`TC+73728..73759`), R1 direct-handle host migration in `ext/db_mobile/core/adm_core.c`, and POSIX read-only `mmap` adapter in `ext/db_mobile/core/adm_store_posix.c`;
  - zero-copy in-place `ADMS v1` CRC32C verification, `RowSegView` / `SearchSegView` wiring, and production search recovery in `lib/db_mobile/{segment,recover,step_open,step_state,step_search,engine,ffi_lib,row_seg_view,search_seg,search_view,sync_persist,seal}.aln` with **zero changes to `ADMN v1` or `ADMS v1` on-disk formats**;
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
  - AlienDB Mobile: **24.323 ms**, whole-run `VmHWM` **19.6 MiB** (`20,036 KiB`, sampled at the end of a single process that ran writes, checkpoint, and reopen at [`bench/db_mobile/bench_w3_durable.c`](../bench/db_mobile/bench_w3_durable.c) (`:472-520,686-745`)).
  - SQLite3 WAL `full` (`PRAGMA mmap_size = 0`): **0.386 ms**, whole-run `VmHWM` **4.2 MiB** (sampled under the same whole-run write + checkpoint + reopen process).

Section 8.1 defines a matched, isolated-process file-backed reopen and query benchmark (including an Alien `mmap_enabled = false` control arm) so R2's actual memory and latency impact is measured apples-to-apples against SQLite3.

### 1.2 Summary of the Design

Runtime Request R2 introduces `ext-bytes`, a first-class, immutable, read-only byte-view value engineered to be **correct by construction**:

- **Unified 48-byte heap descriptor (tag 5, header kind 64)**: holds one GC-traced backing slot (`nil` for native host-mapped views, or an immutable heap `str` for `wasm32`, sealed `ADME v1`, and non-mmap fallback), a base address or sub-offset, an exact byte length, a packed `(expected_gen << 12) | slot_idx` word, and a unique never-reused 64-bit `owner_id`.
- **Per-thread (TC-owned) mapping table at mechanically verified free offsets `TC+73728..73759`**: each Alien thread context (`TC`) owns four private fields lazily initialized on first registration (`ext-bytes-owner-id`, `ext-bytes-tab-ptr`, `ext-bytes-tab-cap`, `ext-bytes-live-cnt`) and its own private mapping table (up to 4,096 slots). Slot generations are drawn from a process-global monotonic non-wrapping 48-bit counter `rt_ext_bytes_next_gen` (eliminating token ABA across detach/reattach). Every host-mapped read checks `desc.owner_id == TC.owner_id` FIRST before touching any table memory: zero cross-thread table reads, zero locks or atomics on reads, zero AArch64 publication hazards, and zero cross-thread tag collisions.
- **Revocation Epoch Invariant (`TC.ffi_depth == 0`) + Fixed Non-Reentrant Release**: `alien_ext_bytes_register`, `ffi-ext-bytes-wrap`, `revoke`, `force_revoke_tag`, and `force_revoke_thread` reject `par-pool` workers (`non-main == 2`), ACR green actors (`TC+122888 != 0`), AND runtime-owned actor threads (`TC+70072 != 0`), so `TC.ffi_depth == 0` genuinely guarantees zero active Alien frames on `tc`. Revocation uses a fixed non-reentrant `unmap_mode` (`0 = host-managed`, `1 = PAL munmap`), with zero arbitrary C callbacks, zero table-growth reentrancy, and strict overlap rejection on registration.
- **Dedicated non-polymorphic API + audited privileged runtime leaves**: `ext-bytes` has its own dedicated pure (`--caps none`) API (`ext-bytes-p`, `ext-bytes-from-str`, `ext-bytes-len`, `ext-bytes-u8-at`, `ext-bytes-u16-at`, `ext-bytes-u32-at`, `ext-bytes-i64-at`, `ext-bytes-u64-at`, `ext-bytes-slice`, `ext-bytes-to-str`, `ext-bytes-crc32c`, `ext-bytes-eq`, `ext-bytes-eq-str-at`, `ext-bytes-cmp-str-range`). Existing polymorphic builtins (`len`, `byte`, `char-code-at`, `bytes-*-at`, `equal`, `rt_val_hash`) are **not** extended to accept `ext-bytes`. Every `ext-bytes-*` op lowers to a dedicated privileged runtime leaf (`call.rt`) with exact per-entrypoint safepoint classification (non-allocating leaves marked `nogc`; allocating leaves GC-capable with full caller + leaf rooting), emitting zero privileged ops in user AIR, zero new AIR opcodes, and literally `0 B` Wasm32 bloat on non-`ext-bytes` programs.
- **R1-direct-only host `mmap` + unchanged `ADMN v1` and `ADMS v1`**: host `mmap` is enabled only in R1 direct-handle mode (with migrating `adm_core.c` onto R1 direct handles delivered as prerequisite wiring in Wave R2-2); legacy `adm_serve_loop` strictly keeps `mmap_enabled = false`. `ADMN v1` and `ADMS v1` remain 100% unchanged, `recover.aln` verifies both the stored 4-byte `ADMS v1` trailer and `SegEntry.crc32c` in place over the mapped `ext-bytes`, and production search recovery validates and installs mapped `SearchSegView`s directly into search state.

### 1.3 Goals

- **G1 Memory safety without copying**: let `--caps none --strict-types` Alien code read immutable host-mapped `ADMS v1` segment files directly with zero heap copy of backing bytes, zero use-after-unmap, and overflow-safe bounds checking.
- **G2 Copying-GC and verifier soundness**: keep raw host pointers out of GC-scanned roots and out of live registers across safepoints (AIR rules R1-R4, P1 in [`docs/AIR.md`](AIR.md)), update every GC/arena/remset/freeze/transfer/capture/sandbox/ACR scanner for kind `64`, and pass `xa-air-verify-mod` and `alien-ir-verify` with zero verifier weakenings.
- **G3 Cross-target code sharing and zero Wasm32 bloat**: run identical `RowSegView` and `SearchSegView` code across x86-64, AArch64 (Linux, Android, iOS, macOS), and `wasm32` (heap-backed fallback), with `-O1 == -O2 == GC64K` parity and literally `0 B` stripped Wasm32 raw and gzip delta when `ext-bytes` is unused.
- **G4 Eliminate segment heap copies and dirty anonymous RSS**: keep immutable `ADRS v2` and `ADMF v1` segment bytes in clean, OS-reclaimable file-backed mappings instead of dirty anonymous GC heap.
- **G5 Bounded fd and VA budgets**: close each segment's file descriptor immediately after `mmap` (0 retained fds against the 23-fd budget of [`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 3.3) and bound total mapped virtual address space with deterministic chunked fallback to bounded `pread`.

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
  - when `backing_val == nil`: raw host virtual address of byte 0 of this view (`slot.base_ptr + sub_off`), strictly `< 2^64` even for empty-at-end slices;
  - when `backing_val != nil`: byte offset `sub_off >= 0` into `backing_val`'s payload.
- **Word +24 (tagged offset `+19`, untraced `i64`)**: `byte_len`:
  - exact byte length of this view, with invariant `0 <= byte_len <= EXT_BYTES_MAX_LEN` (`2^30 = 1,073,741,824` bytes; `<= backing_val.len - sub_off` when heap-backed; `<= slot.map_len - sub_off` when host-mapped).
- **Word +32 (tagged offset `+27`, untraced `i64`)**: `slot_and_gen`:
  - `0` when heap-backed (`backing_val != nil`);
  - `(expected_gen << 12) | slot_idx` when host-mapped (`backing_val == nil`), where `slot_idx` is in `0 .. 4095` (12 bits) and `expected_gen` is a nonzero process-global monotonic 48-bit generation in `1 .. 2^48 - 1`. Because `12 + 48 = 60` bits, the canonical token `(gen << 12) | slot_idx` is always a positive 61-bit signed Alien fixnum (`1 .. 2^60 - 1`) with zero BigInt promotion.
- **Word +40 (tagged offset `+35`, untraced `i64`)**: `owner_id`:
  - `0` when heap-backed;
  - nonzero unique never-reused 64-bit `TC.owner_id` of the registering thread when host-mapped.

Kind `64` has **exactly one traced `val` slot at `+8`**, identical in shape to `symbol` (24), `cell` (40), `raw-f64-struct` (120), `raw-i64-struct` (152), `future` (176), and `slice` (200). Section 3.4 enumerates every single runtime scanner that must register kind `64`.

### 2.2 Type System, Generic Runtime Behavior, and `rt_tail_guard`

- **Static type**: `ext-bytes` is a built-in primitive type in [`src/xa_comp_types.aln`](../src/xa_comp_types.aln) (disjoint from `str`, `slice`, and `u8-vec`), accepted by `--strict-types`.
- **Runtime predicate**: `(ext-bytes-p x) -> bool` (pure) returns `t` iff `(tag x == 5) && (kind x == 64)`. `(stringp x)` returns `nil` on `ext-bytes`.
- **No polymorphic extension of existing byte/string builtins**: `len`, `byte`, `char-code-at`, `sub`, `slice`, `bytes-u16-at`, `bytes-u32-at`, `bytes-i64-at`, `bytes-u64-at`, `bytes-f32-at`, `bytes-f64-at`, `bytes-crc32c`, and `crc32c-str` are **not** modified to accept `ext-bytes`. Existing `str` inline fast paths, Wasm32 diet routines, and `-O2` CSE allowlists remain 100% untouched.
- **Generic runtime routines on kind `64`** (gated behind `"has-ext-bytes"` on `wasm32` per section 4.4):
  - `(eq a b)`: descriptor pointer identity (zero dereference, never traps).
  - `(equal a b)`: identity-only for `ext-bytes` (returns `t` iff `(eq a b)`, never dereferences `base_ptr`, never traps on revoked views, and adds zero branches to `rt_equal_slow` / `rt_w1d_eq_self_fast`). Byte-content equality uses dedicated `(ext-bytes-eq a b)`.
  - **HAMT map keys (`rt_val_hash`)**: `ext-bytes` is **disallowed as a HAMT map key**. `rt_val_hash` traps cleanly with `ext-bytes: not-hashable` on kind `64`, so a revocable view can never be stored as a map key and can never trap during unrelated map lookups or rehashes.
  - `rt_type_name`: returns `"ext-bytes"`.
  - `rt_print` / `format-sexp` / `str`: formats `#<ext-bytes len=N>` using only `desc.byte_len` (zero dereference of `base_ptr`, never traps on revoked views).
  - `rt_tail_guard` ([`src/xa_air_rt_link.aln`](../src/xa_air_rt_link.aln) (`:2045-2267`), [`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:1584-1672`), [`src/xa_be_wasm.aln`](../src/xa_be_wasm.aln) (`:429-459`)): adds return-guard support for `-> ext-bytes` (tag 5, kind 64) so guarded tail calls returning `ext-bytes` keep O(1) stack across x86-64, AArch64, and `wasm32`.

### 2.3 Dedicated Pure API (`--caps none`) and Exact Check Order

Every `ext-bytes-*` read, slice, conversion, comparison, and checksum operation is **pure** (`caps = 0`, valid under `--caps none --strict-types`) and enforces the **same deterministic check order**:

1. **Type check**: verify `ext-bytes` operand (tag 5, kind 64) and fixnum offset/length arguments (`rt_err_type` / `rt_err_not_num`).
2. **Owner and liveness check FIRST** (when `backing_val == nil`):
   - Check `desc.owner_id == TC.owner_id` (loaded from `TC+73728`). On mismatch: trap `ext-bytes: wrong-thread` **without reading any table memory**.
   - Unpack `slot_idx = slot_and_gen & 4095`, `expected_gen = slot_and_gen >> 12`. Check `TC.ext_bytes_tab_ptr != 0 && slot_idx < TC.ext_bytes_tab_cap` and `slot.state_gen == ((expected_gen << 8) | 1)`. On mismatch: trap `ext-bytes: revoked`.
3. **Overflow-safe bounds check SECOND** (section 4.2): negative offsets/lengths are **uniformly** rejected with `rt_prim_oob` across every `ext-bytes-*` operation (never rebased like `byte`/`char-code-at`).
4. **Sandbox fuel charge** (for variable-length operations when `sandbox == 2`): charged explicitly inside each wrapper (`ext-bytes-crc32c`, `ext-bytes-eq`, `ext-bytes-eq-str-at`, `ext-bytes-cmp-str-range`, `ext-bytes-to-str`) proportional to byte length (per 4 KiB chunk) before scanning or copying.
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
- `(ext-bytes-crc32c (seed i64) (v ext-bytes) (off i64) (n i64)) -> i64`: Castagnoli CRC32C over `[off, off + n)`. Charges sandbox fuel explicitly inside `rt_ext_bytes_crc32c` (per 4 KiB chunk when `sandbox == 2`, because `rt_crc32c_raw` at [`src/xa_air_rt_w1_fd.aln`](../src/xa_air_rt_w1_fd.aln) (`:376-387`) does not charge fuel), then calls `rt_crc32c_raw` (which dispatches to SSE4.2 hardware CRC32C on x86-64 when `rt_has_sse42 == 1`, AArch64 hardware CRC32 at [`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:193-205,2746-2786`), or portable slicing-by-4 `rt_crc32c_sw`).
- `(ext-bytes-eq (a ext-bytes) (b ext-bytes)) -> bool`: checks owner and liveness on **both** `a` and `b` first (even when `(eq a b)`), charges sandbox fuel when `sandbox == 2`, and compares `byte_len` and byte contents.
- `(ext-bytes-eq-str-at (v ext-bytes) (off i64) (s str)) -> bool`: checks owner and liveness first; rejects `off < 0` with `rt_prim_oob` (uniform with every other `ext-bytes-*` op); checks `off > byte_len` **before** subtraction (returning `nil` if `off > byte_len` or `(len s) > byte_len - off`); returns `t` for an empty needle `""` when `0 <= off <= byte_len` (including `off == byte_len`); otherwise charges sandbox fuel (when `sandbox == 2`) and compares `v[off .. off + (len s))` against `s` with zero allocation.
- `(ext-bytes-cmp-str-range (v ext-bytes) (off i64) (n i64) (key str)) -> i64`: zero-allocation lexicographic byte comparison of `v[off .. off + n)` against `key`, returning `-1`, `0`, or `1` (used by `SearchSegView` term-dictionary binary search).

### 2.4 Host `!ffi` Construction and C ABI

Host-mapped view construction and table management require **`!ffi`** and are rejected on:

- Tier-2 sandboxes (`sandbox == 2`),
- `par-pool` workers (`non-main == 2`),
- ACR green actors (`TC+122888 != 0`), AND
- runtime-owned actor threads (`TC+70072 != 0`, set by `rt_lib_thr_key_set` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:585-595`)).

Excluding `TC+70072 != 0` ensures that only host-owned `--lib` threads (which execute Alien code exclusively inside `export-c` frames where `TC.ffi_depth >= 1`) can register or wrap host mappings, so `TC.ffi_depth == 0` genuinely guarantees zero active Alien frames on `tc`.

- `(ffi-ext-bytes-wrap (slot-tok i64)) -> ext-bytes !ffi`:
  - Rejects `sandbox == 2`, `non-main == 2`, `TC+122888 != 0`, or `TC+70072 != 0`.
  - Validates `slot_tok > 0`, unpacks `slot_idx = slot_tok & 4095` and `gen = slot_tok >> 12`, verifies `gen in 1 .. 2^48 - 1`, `TC.ext_bytes_tab_ptr != 0`, `slot_idx < TC.ext_bytes_tab_cap`, and `slot.state_gen == ((gen << 8) | 1)` in **the calling thread's own `TC` table**.
  - Allocates a 48-byte host-mapped `ext-bytes` descriptor with `backing_val = nil`, `base_or_off = slot.base_ptr`, `byte_len = slot.map_len`, `slot_and_gen = slot_tok`, `owner_id = TC.owner_id`.
  - **Compile-time error on `wasm32`**: `(ffi-ext-bytes-wrap ...)` is rejected during compilation when targeting `wasm32`.
- **Host C ABI** (exported by `--lib` native objects; all routines are `(attrs noguard no-tc)` and obtain `tc = pthread_getspecific(rt_lib_tc_key)` on host `gs:`/`x28`, matching `rt_lib_thread_detach` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:544-575`)):
  - **C Host Caller Ownership Contract**: every `[base, base + len)` passed to `alien_ext_bytes_register` MUST be a live, immutable, exclusively owned backing range that the host does not mutate or release until `alien_ext_bytes_revoke` / `force_revoke_*` returns `0` (and must never be registered simultaneously on two threads with `unmap_mode = 1`).
  - `int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint32_t flags)`:
    - Operates ONLY on `tc`'s own table. Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, `base == NULL`, `len == 0`, `len > EXT_BYTES_MAX_LEN`, `flags != 0`, or `unmap_mode` not in `{0, 1}` (`0 = EXT_BYTES_UNMAP_NONE` host-managed buffer, `1 = EXT_BYTES_UNMAP_MUNMAP` fixed non-reentrant `rt_pal_munmap_raw(base, len)`).
    - **Strict `< 2^64` representability check**: requires `len <= UINT64_MAX - (uintptr_t)base` (rejecting both wraparound AND `(uintptr_t)base + len == 2^64`), guaranteeing that every materialized address in `[base, base + len]` (including an empty-at-end slice at `base + len`) is strictly representable `< 2^64` with zero wraparound.
    - **Overlap rejection**: scans all `LIVE` slots in `tc`'s own table and rejects with `EXT_BYTES_ERR_OVERLAP` if `[base, base + len)` overlaps any existing `LIVE` slot `[s.base_ptr, s.base_ptr + s.map_len)`.
    - **Lazy `owner_id` and table allocation**: if `TC+73728` (`ext-bytes-owner-id`) is `0`, assigns a unique nonzero 64-bit `owner_id` from process-global atomic counter `rt_ext_bytes_next_owner_id` (failing closed permanently with `EXT_BYTES_ERR_OWNER_EXHAUSTED` at `UINT64_MAX`, never wrapping). Lazily allocates `TC+73736` (`ext-bytes-tab-ptr`, initial 64 slots = 4 KiB via `rt_pal_mmap_anon_raw`, doubling up to `EXT_BYTES_THREAD_MAX_SLOTS = 4096` slots = 256 KiB).
    - **Process-global monotonic 48-bit generation**: allocates a fresh generation `gen` from process-global atomic counter `rt_ext_bytes_next_gen` (initialized to `1`, mirroring R1's `rt_ffi_handle_next_gen` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:1217-1219`)), failing closed permanently with `EXT_BYTES_ERR_GEN_EXHAUSTED` at `2^48 - 1` (never wraps). Because every registration across the entire process receives a globally unique `gen`, a stale C token retained across `detach` + `reattach` on the same OS thread can **never** match a new registration!
    - Claims a `FREE` slot, writes `base_ptr`, `map_len`, `pin_count = 1`, `owner_tag`, `unmap_mode`, `state_gen = (gen << 8) | 1`, increments `TC.ext_bytes_live_cnt`, and returns canonical `slot_tok = (gen << 12) | slot_idx > 0` (or negative error code `EXT_BYTES_ERR_*`).
  - `int32_t alien_ext_bytes_pin(int64_t slot_tok)` / `int32_t alien_ext_bytes_unpin(int64_t slot_tok)`:
    - Reject `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`. Validate canonical `slot_tok` against `tc`'s own table (`slot_idx < cap`, `state_gen == (gen << 8) | 1`). Checked `pin_count` arithmetic rejects overflow at `UINT64_MAX` and underflow at `0`.
  - `int32_t alien_ext_bytes_revoke(int64_t slot_tok)`:
    - Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, or `TC.ffi_depth != 0` (`EXT_BYTES_ERR_ACTIVE_FRAME`).
    - Validates canonical `slot_tok` in `tc`'s own table and requires `pin_count == 0` (`EXT_BYTES_ERR_PINNED` otherwise).
    - Transitions `state_gen` to `REVOKED` (`(gen << 8) | 2`), executes fixed non-reentrant `rt_pal_munmap_raw(base_ptr, map_len)` if `unmap_mode == 1` (zero arbitrary C callbacks, zero table mutation or reentry possible), transitions `state_gen` to `FREE` (`(gen << 8) | 0`), clears `base_ptr`/`map_len`/`unmap_mode`/`owner_tag`, and decrements `TC.ext_bytes_live_cnt`. (Next registration into this slot will obtain a strictly greater `gen'` from `rt_ext_bytes_next_gen`.)
  - `int32_t alien_ext_bytes_force_revoke_tag(uint64_t owner_tag)`:
    - Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, or `TC.ffi_depth != 0` (`EXT_BYTES_ERR_ACTIVE_FRAME`).
    - Revokes every `LIVE` slot in `tc`'s table matching `owner_tag` regardless of leftover `pin_count`, running the exact `LIVE -> REVOKED -> (optional rt_pal_munmap_raw) -> FREE` sequence.
  - `int32_t alien_ext_bytes_force_revoke_thread(void)`:
    - Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, or `TC.ffi_depth != 0` (`EXT_BYTES_ERR_ACTIVE_FRAME`).
    - Revokes every `LIVE` slot in `tc`'s table regardless of `owner_tag` or `pin_count`.

---

## 3. Ownership, Per-Thread Table, GC Inventory, and Revocation Epoch

### 3.1 Why GC Finalizers Are Rejected

Alien's garbage collector ([`src/xa_air_rt_core.aln`](../src/xa_air_rt_core.aln), [`src/xa_air_rt_w1_sys_gc.aln`](../src/xa_air_rt_w1_sys_gc.aln), [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln)) is a two-generation **copying** collector. Dead nursery objects are abandoned without visitation, and surviving objects are copied to to-space. Relying on GC timing to `munmap` segment mappings would retain virtual address space unpredictably and race with segment deletion (storage contract S6 in [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 6.10). **GC never owns or unmaps host memory**; it only moves the 48-byte `ext-bytes` descriptor.

### 3.2 Per-Thread (TC-Owned) Mapping Table at Mechanically Verified Free Offsets (`TC+73728..73759`)

A mechanical grep across all `src/xa_*.aln` modules and [`docs/AIR.md`](AIR.md) confirms the live TC layout around `TC+72704..81920`:

- `TC+72704..73711`: R1 library handle table (`62 x 16 B` slots + `TC+73696` live bitmask + `TC+73704` busy bitmask).
- `TC+73712` and `TC+73720`: live L1 symbol intern-cache epochs (`c1` and `c2`, read/written in [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) (`:378,554-615`) and invalidated in [`src/xa_air_rt_w2_par_lock.aln`](../src/xa_air_rt_w2_par_lock.aln) (`:472-473`)).
- `TC+73728..81919` (8,192 bytes): **completely unused** across all `src/xa_*.aln` modules except [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:555`), which calls `rt_acr_madvise_pages (+ tc 73728) (+ tc 122880) pg` on pooled ACR green-actor TCs.
- `TC+81920..114687`: L1 symbol intern caches (`1..7B` at `81920`, `8..16B` at `98304`).

R2 therefore allocates the four contiguous 8-byte `ext-bytes` TC fields at **`TC+73728..73759`**, updates `rt_acr_madvise_pages` in [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:555`) to start at `(+ tc 73760)`, registers all four named slots in `xa-air-tc-slot-info-lo` ([`src/xa_air.aln`](../src/xa_air.aln) (`:685`)) and [`docs/AIR.md`](AIR.md), and adds a **Phase-0 TC-offset overlap lint** rejecting any overlapping raw `(+ tc N)` or named TC slot range:

- **`TC+73728` (`ext-bytes-owner-id`, `u64`)**: `0` at TC creation; lazily assigned a unique, never-reused 64-bit thread incarnation ID on the first `alien_ext_bytes_register` on this `TC` (zero overhead on TCs that never map segments).
- **`TC+73736` (`ext-bytes-tab-ptr`, `u64`)**: pointer to this thread's private slot table (`0` until first `alien_ext_bytes_register`).
- **`TC+73744` (`ext-bytes-tab-cap`, `u64`)**: current capacity (`0`, or power of 2 in `64..4096`).
- **`TC+73752` (`ext-bytes-live-cnt`, `u64`)**: count of `LIVE` slots currently owned by this `TC` (`0` at TC creation; also serves as the single-load fast-path gate for pre-scan in section 3.3).

TC lifecycle behavior for `TC+73728..73759`:

- **Initialization**: zero-filled by anonymous `mmap` (`rt_lib_alloc_tc_raw` / `rt_alloc_tc`).
- **ACR green-actor reuse**: green actors cannot register `ext-bytes` (`TC+122888 != 0`), so all four words remain `0`; `rt_acr_madvise_pages` starts at `(+ tc 73760)`.
- **Teardown (`rt_lib_tc_free`)**: revokes and unmaps any residual `LIVE` slots (fixed non-reentrant `rt_pal_munmap_raw` when `unmap_mode == 1`), unmaps `ext-bytes-tab-ptr`, and zeroes all four words before unmapping `tc`.

Each 64-byte slot in `TC.ext_bytes_tab_ptr` holds:

- `+0`: `state_gen` (`(gen << 8) | state`, `state in {0=FREE, 1=LIVE, 2=REVOKED}`, `gen` drawn from process-global `rt_ext_bytes_next_gen`).
- `+8`: `base_ptr` (`u64`).
- `+16`: `map_len` (`u64`).
- `+24`: `pin_count` (`u64`).
- `+32`: `owner_tag` (`u64`, database incarnation tag local to this thread).
- `+40`: `unmap_mode` (`u64`, `0 = EXT_BYTES_UNMAP_NONE`, `1 = EXT_BYTES_UNMAP_MUNMAP`).
- `+48..+63`: zero padding to 64 bytes.

Because only the owning thread ever allocates, reads, updates, or frees `TC.ext_bytes_tab_ptr`:

- **Zero cross-thread table reads**: if any other thread holds a descriptor with `desc.owner_id != TC.owner_id`, the integer compare traps `ext-bytes: wrong-thread` immediately before any table memory is addressed (and on threads that never registered a mapping, `TC.owner_id == 0` while every host descriptor has `desc.owner_id >= 1`, so the check always fails closed).
- **Zero locks and zero atomics on reads and slot mutations**: no global spinlock, no AArch64 acquire/release publication race between `register` and `read`, and no possibility of thread B revoking thread A's `owner_tag`.
- **Per-thread capacity scales cleanly**: growing up to 4,096 slots per thread supports up to 9 full 448-segment databases simultaneously on one DB thread without any global table contention.

### 3.3 Pre-Scan Isolation, Revocation Epoch, and R1-Direct-Only Lifecycle (`adm_core.c`)

Four invariants make every read race-free, corruption-free, and leak-free by construction:

- **Invariant E1 (Deep Transitive Pre-Scan Gated on `TC.ext_bytes_live_cnt != 0`)**:
  - A shared runtime helper `rt_ext_bytes_prescan_no_host(root)` checks **`load(TC+73752) != 0` FIRST** (one integer load; **zero cost** on every thread with no live host mappings).
  - When `TC.ext_bytes_live_cnt != 0`, it performs a cycle-safe deep transitive walk of all mutable-heap objects reachable from `root` and traps cleanly if it encounters any host-mapped `ext-bytes` (`sub == 64 && backing_val == nil`) **before any lock acquisition, forwarding write, copy, or scheduling decision**:
    - `rt_w1s_freeze_val` ([`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1940`)): runs `rt_ext_bytes_prescan_no_host(v)` **before** acquiring `rt_perm_lock` or writing ANY forwarding header `(or dst 1)`. Result: zero deadlock and **zero partial forwarding state** even on catchable `xa-try` traps for compound graphs like `(list 1 host-eb)`!
    - `rt_w2p_xf_val` ([`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln) (`:391-405` and nested inline child fast path `:478-517`)), `rt_w2p_copy_capture` ([`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) (`:988-1027`)), `rt_w2p_enc_val` ([`src/xa_air_rt_w2_par_lock.aln`](../src/xa_air_rt_w2_par_lock.aln) (`:1603-1735`)), `rt_w2s_iso_enc_val` ([`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) (`:273-377`)), `rt_w2s_jev_rec` ([`src/xa_air_rt_w2_sb_iso.aln`](../src/xa_air_rt_w2_sb_iso.aln) (`:1220-1240`)), and ACR capture copier ([`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:2735-2755`)): run `rt_ext_bytes_prescan_no_host` before copying or encoding any graph (and route kind `64` through the slow path on both root and nested `<= 64 B` fast paths so heap-backed `ext-bytes` relocates `+8` cleanly).
    - `rt_b_par_run` ([`src/xa_air_rt_w2_par_pool.aln`](../src/xa_air_rt_w2_par_pool.aln) (`:2307-2349`)), `rt_b_pmap`, `rt_b_pmap_vec`, `rt_b_pfold`, and `rt_b_future`: run `rt_ext_bytes_prescan_no_host` on **every task root** (all closures, input collections, AND `pfold`'s separate `init` argument at [`src/xa_air_rt_w2_par_pool.aln`](../src/xa_air_rt_w2_par_pool.aln) (`:1978-1985,2050-2060,2123-2126`)) **before** selecting serial vs pool execution. Result: 100% deterministic rejection across serial and pool schedules at zero cost when no host mappings are live.
- **Invariant E2 (Owner-First Check)**:
  - Every host-mapped read checks `desc.owner_id == TC.owner_id` (`TC+73728`) before indexing `TC.ext_bytes_tab_ptr` (`TC+73736`).
- **Invariant E3 (Revocation Epoch Invariant: `TC.ffi_depth == 0` on Host-Owned Threads Only)**:
  - Because `register`, `ffi-ext-bytes-wrap`, `revoke`, `force_revoke_tag`, and `force_revoke_thread` reject `non-main == 2`, `TC+122888 != 0`, AND `TC+70072 != 0` (runtime-owned actor threads), every thread that can ever hold a live host mapping executes Alien code exclusively inside `export-c` frames where `TC.ffi_depth >= 1`.
  - Requiring `TC.ffi_depth == 0` (`load(TC+70040) == 0`) on every revocation guarantees:
    1. A read and `rt_pal_munmap_raw` can never execute concurrently or reentrantly.
    2. Within any single Alien call, a live `ext-bytes` cannot become revoked mid-call, guaranteeing `-O1 == -O2` parity by construction (reinforced by excluding all `ext-bytes-*` from `-O2` AST CSE in section 4.1).
    3. Any stale descriptor surviving in the Alien heap across calls sees `state != 1` or a strictly greater `gen'` on its next read and traps cleanly with `ext-bytes: revoked`.
- **Invariant E4 (R1-Direct-Only Host `mmap`, Complete Per-Handle Cleanup, and Implicit Exit Defense in Depth)**:
  - **Host `mmap` is enabled ONLY in R1 direct-handle mode**: migrating `ext/db_mobile/core/adm_core.c` onto R1 direct handles (`adm_open_r1` / `adm_step_r1` / `adm_close_r1`) is prerequisite wiring delivered in Wave R2-2. Legacy `adm_serve_loop` strictly keeps `mmap_enabled = false` (bounded `pread` heap fallback), eliminating legacy deferred-revocation VA/slot leaks, failed-open / close leaks on shared serve loops, and S6 unlink-while-mapped ambiguities.
  - **Per-handle ownership & S6 compliance in R1 direct mode**: every Alien call returns to C with `TC.ffi_depth == 0`. `adm_core.c` records every registered `slot_tok` in the open/DB handle's mapping list immediately upon `alien_ext_bytes_register` success:
    - On **open failure** at any step before commit: `adm_core.c` immediately calls `alien_ext_bytes_force_revoke_tag(db_incarnation_tag)` on the DB thread (`TC.ffi_depth == 0`), releasing VA reservations and unmapping every registered segment before releasing the edition lock.
    - On **checkpoint obsolescence**: once a new checkpoint is durable and published, `adm_core.c` revokes obsolete segment slots via `alien_ext_bytes_revoke` (`TC.ffi_depth == 0`, calling `rt_pal_munmap_raw`) **strictly before** `unlinkat` (preserving S6 `munmap` before `unlinkat` and immediate storage-reserve deletion credit).
    - On **close or contained trap**: `adm_core.c` immediately calls `alien_ext_bytes_force_revoke_tag(db_incarnation_tag)` on the DB thread (`TC.ffi_depth == 0`), strictly before releasing the edition lock or calling `alien_lib_thread_detach()`.
  - **Detach busy check**: `rt_lib_thread_detach` ([`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:555-562`)) returns `-1` (busy) if `TC+73752 != 0` (`ext-bytes-live-cnt != 0`), matching R1 handles (`TC+73696` / `TC+73704`).
  - **Implicit pthread-exit defense in depth**: `rt_lib_tc_free(tc)` ([`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:216-264`), called by `rt_lib_tc_destroy` pthread-key destructor) revokes and unmaps any residual `LIVE` slots in `tc->ext_bytes_tab_ptr` via fixed non-reentrant `rt_pal_munmap_raw` (when `unmap_mode == 1`), unmaps `tc->ext_bytes_tab_ptr`, and zeroes `TC+73728..73759` **before** freeing `tc`'s heaps or unmapping `tc`.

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
  9. [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1752-1965`) (`rt_w1s_freeze_val`): run `rt_ext_bytes_prescan_no_host(v)` **before** acquiring `rt_perm_lock` or writing ANY forwarding header `(or dst 1)`. Host-mapped `ext-bytes` traps cleanly with `ext-bytes: cannot freeze host-mapped view` leaving zero partial forwarding state; heap-backed `ext-bytes` freezes normally by freezing `+8`.
  10. [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) (`:988-1027`) (`rt_w2p_copy_capture`, actor `spawn`): pre-scan rejects host-mapped `ext-bytes`; trace and relocate `+8` for heap-backed `ext-bytes`.
  11. [`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln) (`:54-63`) (`rt_w2p_xf_fields`), `:391-405` (`rt_w2p_xf_val` root `<= 64 B` fast path), `:478-517` (`rt_w2p_xf_pack_loop` nested inline child `<= 64 B` fast path), and `:923` (unpack): pre-scan rejects host-mapped `ext-bytes` before packing; both root and nested `<= 64 B` fast paths route kind `64` to the pointer-tracing path so heap-backed `ext-bytes` relocates `+8` cleanly.
  12. [`src/xa_air_rt_w2_par_lock.aln`](../src/xa_air_rt_w2_par_lock.aln) (`:1603-1735`) (`rt_w2p_enc_val`, remote wire encode): pre-scan rejects host-mapped `ext-bytes` as unserializable; encode or reject heap-backed `ext-bytes` cleanly.
  13. [`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) (`:273-377`) (`rt_w2s_iso_enc_val`, isolated sandbox IPC): pre-scan rejects host-mapped `ext-bytes`; handle heap-backed `ext-bytes`.
  14. [`src/xa_air_rt_w2_sb_iso.aln`](../src/xa_air_rt_w2_sb_iso.aln) (`:1220-1240`) (`rt_w2s_jev_rec` / `rt_jit_evacuate_val`): pre-scan rejects host-mapped `ext-bytes`; evacuate heap-backed `ext-bytes` via `rt_w2s_jev_tagbox1`.
  15. [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:2735-2755`) (ACR green-actor capture copier): pre-scan rejects host-mapped `ext-bytes`; trace `+8` for heap-backed `ext-bytes`.
- **Phase-0 mechanical lints**: Wave R2-1 adds two Phase-0 checks in `tools/xa_run_tests.aln`:
  - verifying that every single-slot GC, arena, freeze, transfer, capture, sandbox, and ACR kind list includes kind `64`;
  - verifying that no raw `(+ tc N)` or named `xa-air-tc-slot-info` slot ranges overlap across `src/xa_*.aln`.

---

## 4. AIR, MIR, Runtime Leaf Lowering, and Target Parity

### 4.1 Zero New AIR Opcodes, Zero Privileged Ops in User AIR, Zero `-O2` CSE Hazards

- **Zero new AIR-H or AIR-L opcodes**: `xa-air-kind-info-lo` in [`src/xa_air.aln`](../src/xa_air.aln) (`:643`) adds one entry for `"ext-bytes"` (`'(64 5 -5 35 nil)`).
- **Dedicated audited privileged runtime leaves (`call.rt`)**: user AIR **never** emits `l.sym.addr`, `l.i64.to.ptr`, or `l.tc.load base`. Every `ext-bytes-*` builtin lowers to a dedicated runtime leaf via standard `call.rt` with exact per-entrypoint safepoint classification (section 4.3):
  - `rt_ext_bytes_from_str`, `rt_ext_bytes_len`, `rt_ext_bytes_u8_at`, `rt_ext_bytes_u16_at`, `rt_ext_bytes_u32_at`, `rt_ext_bytes_i64_at`, `rt_ext_bytes_u64_at`, `rt_ext_bytes_slice`, `rt_ext_bytes_to_str`, `rt_ext_bytes_crc32c`, `rt_ext_bytes_eq`, `rt_ext_bytes_eq_str_at`, `rt_ext_bytes_cmp_str_range`, `rt_ffi_ext_bytes_wrap`.
- **Unmodified unprivileged verification**: because user AIR contains only ordinary `call.rt` calls, `--caps none` user modules pass `xa-air-verify-mod` ([`src/xa_air_verify.aln`](../src/xa_air_verify.aln)) and `alien-ir-verify` ([`tools/ir_verify/xa_irv_air.aln`](../tools/ir_verify/xa_irv_air.aln)) with **zero verifier weakenings**. The runtime leaves themselves live in the privileged runtime (`src/xa_air_rt_w1_data_ext_bytes.aln`) and are verified by `xa-air-verify-mod-opts`.
- **`-O2` AST CSE and AIR GVN safety**:
  - None of `ext-bytes-*` appear on `xa-o2-cse-bi1-p` or `xa-o2-cse-bi2-p` in [`src/xa_comp_o2.aln`](../src/xa_comp_o2.aln) (`:1876-1907`).
  - `xa-o2-cse-op-ok-p` ([`src/xa_comp_o2.aln`](../src/xa_comp_o2.aln) (`:1910-1940`)) invalidates CSE of pure user-defined functions across any `!ffi` or `extern-c` call.
  - Combined with the Revocation Epoch Invariant (`TC.ffi_depth == 0` on host-owned threads only), `-O1 == -O2` value and error parity holds by construction.

### 4.2 Overflow-Safe Bounds Arithmetic

Every fixed-width read of width `W in {1, 2, 4, 8}` at signed fixnum offset `off` checks:

1. `off >= 0` (signed compare; negative offsets trap `rt_prim_oob`).
2. `byte_len >= W` (prevents underflow of `byte_len - W`).
3. `off <= byte_len - W` (unsigned compare after `off >= 0` and `byte_len >= W`).

Every range operation `[off, off + n)` (`ext-bytes-slice`, `ext-bytes-to-str`, `ext-bytes-crc32c`, `ext-bytes-cmp-str-range`) checks:

1. `off >= 0` and `n >= 0`.
2. `n <= byte_len`.
3. `off <= byte_len - n`.

For `ext-bytes-eq-str-at`: checks `off >= 0` (trapping `rt_prim_oob` if negative), then checks `off <= byte_len` **before** computing `byte_len - off`, returning `nil` if `off > byte_len` or `(len s) > byte_len - off` (and returning `t` for an empty needle at `off == byte_len`).

No `off + W` or `off + n` sum is ever compared against `byte_len`, eliminating 64-bit integer wraparound by construction (proved over `UInt64` / `BitVec 64` in section 7.2).

### 4.3 Exact Per-Entrypoint GC / Safepoint Classification and AIR Rule P1

Callers in AIR register allocation ([`src/xa_air_ra.aln`](../src/xa_air_ra.aln) (`:1115-1126`)) omit GC root save/restore around a `call.rt` **only** when the call is explicitly marked `nogc`. Therefore, R2 strictly separates every `ext-bytes` entrypoint into two disjoint classes:

- **Provably non-allocating (`nogc`, zero safepoints in caller and leaf)**:
  - `ext-bytes-p` (inline tag+kind check),
  - `rt_ext_bytes_len`,
  - `rt_ext_bytes_u8_at`,
  - `rt_ext_bytes_u16_at`,
  - `rt_ext_bytes_u32_at`,
  - `rt_ext_bytes_eq`,
  - `rt_ext_bytes_eq_str_at`,
  - `rt_ext_bytes_cmp_str_range`,
  - `rt_ext_bytes_crc32c`.
  - None of these allocate or trigger GC on any branch; raw pointers (`base_or_off`, `TC.ext_bytes_tab_ptr`) are never live across any safepoint.
- **GC-capable (NOT `nogc`; full safepoint GC rooting in BOTH caller AND runtime leaf)**:
  - `rt_ext_bytes_from_str` (allocates 48-byte descriptor),
  - `rt_ext_bytes_slice` (allocates 48-byte descriptor),
  - `rt_ext_bytes_to_str` (allocates destination `str`),
  - `rt_ext_bytes_i64_at` (may allocate BigInt outside signed 61-bit range),
  - `rt_ext_bytes_u64_at` (may allocate BigInt at `>= 2^60`),
  - `rt_ffi_ext_bytes_wrap` (allocates 48-byte descriptor).
  - Inside each GC-capable leaf, AIR Rule P1 is strictly enforced:
    - `rt_ext_bytes_i64_at` / `rt_ext_bytes_u64_at` load the raw 64-bit integer first, drop all derived pointers, and pass only the raw `i64` word to `rt_w1d_i64_to_val` / `rt_w1d_alloc_big2`.
    - `rt_ext_bytes_slice` and `rt_ext_bytes_to_str` perform owner/liveness and bounds checks first, allocate while keeping only the GC-rooted `val` `v` live across the allocation, and reload `backing_val` / `base_or_off` from `v` after allocation so any GC relocation of `v` or `v.backing_val` is respected.
    - All six entrypoints emit full safepoint metadata in callers so every live caller root survives a forced GC inside any of them.

### 4.4 Per-Target Lowering (x86-64, AArch64, `wasm32`)

- **x86-64**:
  - Two 8-byte `.bss` globals (`rt_ext_bytes_next_owner_id` and `rt_ext_bytes_next_gen`, lazily initialized to `1` on startup/CAS if `0`) are emitted alongside `rt_mmap_tab` in [`src/xa_comp_mod_mir.aln`](../src/xa_comp_mod_mir.aln) (`:1576`). No static global mapping table is emitted.
  - Unaligned little-endian `i16`/`i32`/`i64` loads execute in one instruction.
  - Runtime leaves compile into `src/xa_air_rt_x64_tmpl_data.aln` and `src/xa_air_rt_x64_tmpl_pal.aln` via `make templates`.
- **AArch64 (Linux, Android, iOS, macOS)**:
  - `rt_ext_bytes_next_owner_id` and `rt_ext_bytes_next_gen` sit in `.bss` ([`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:305`)).
  - Unaligned little-endian `ldrh`/`ldr w`/`ldr x` are architectural on ARMv8-A normal memory (`PROT_READ` mappings).
  - Tag-folded descriptor offsets (`+3`, `+11`, `+19`, `+27`, `+35`) fit within AArch64's signed 9-bit `ldur` range (`-256..+255`).
  - `rt_crc32c_raw` uses the existing AArch64 hardware CRC32 path ([`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:193-205,2746-2786`)) with portable `rt_crc32c_sw` fallback.
- **`wasm32` (`wasm32-unknown-unknown`, `wasm32-wasi`)**:
  - **Literally `0 B` delta when unused**: BOTH the dedicated `ext-bytes` leaves AND all kind-64 arms in shared Wasm32 runtime routines (`rt_val_hash`, `rt_type_name`, `rt_print`, `rt_wasm_retguard` at [`src/xa_be_wasm.aln`](../src/xa_be_wasm.aln) (`:429-459`), and Wasm32 GC/arena/remset scanners `rt_w1s_arena_evac_val`, `rt_w1s_evac_slots`, `rt_w1s_remset_ptr_obj_p`, `rt_w1s_gc_scan_obj_2gen`, `rt_w1s_gc_scan_obj_minor`) are gated behind `"has-ext-bytes"` in [`src/xa_be_wasm_vec.aln`](../src/xa_be_wasm_vec.aln) (`:653`), [`src/xa_be_wasm_diet.aln`](../src/xa_be_wasm_diet.aln) (`:582-624,863,966`), and [`src/xa_be_wasm.aln`](../src/xa_be_wasm.aln) (and copying-loop bitmask constants are specialized on `"has-ext-bytes"` with zero extra branches). A non-`ext-bytes` Wasm32 program exercising hashing, printing, allocation/GC, and guarded tail calls emits literally **`0 B`** stripped raw and gzip delta (ratcheted in Wave R2-1).
  - Host-table code and `rt_ext_bytes_next_{owner_id,gen}` are never emitted on `wasm32`.
  - `(ffi-ext-bytes-wrap ...)` is a **compile-time error** on `wasm32`.
  - All `ext-bytes` values on `wasm32` are heap-backed (`backing_val != nil`), created via `ext-bytes-from-str` or `ext-bytes-slice`.

---

## 5. OS and POSIX `mmap` Safety Contract

### 5.1 Immutability Precondition

Only **immutable, finalized, directory-locked `ADMS v1` segment files** (`seg-<c>-<n>.adms` of kind `SEG-KIND-ROWS` or `SEG-KIND-SEARCH`, listed in the active durable `ADMN v1` manifest) may be `mmap`ped by `ext/db_mobile/core/adm_store_posix.c` (and only in R1 direct-handle mode):

- Active `ADML` logs, `manifest.0`/`manifest.1`, `genesis.adms`, and in-progress checkpoint files are **never** `mmap`ped.
- Every segment file lives inside the edition directory protected by the database's exclusive `flock(name_fd, LOCK_EX | LOCK_NB)` and process-wide mutex registry ([`docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md`](ALIEN-DB-MOBILE-STORAGE-DESIGN.md) section 6.3).
- Sealed `ADME v1` segments are **never** `mmap`ped; they remain on the bounded `pread` + 64 KiB chunk-decryption path in [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln).

### 5.2 Safe Mapping Sequence, Backing-Aware Admission Ledger, and Bounded Chunked Fallback

When `adm_store_posix.c` maps an immutable `ADMS v1` segment file `name` (with authoritative `(seg_kind, expected_length)` from the selected manifest) inside `ed_fd`:

1. **Compile-time `O_NOFOLLOW` requirement**: on POSIX `mmap` targets, `adm_store_posix.c` requires real `O_NOFOLLOW != 0` (`#if !defined(O_NOFOLLOW) || (O_NOFOLLOW == 0) #error ... #endif`), removing the silent `0` fallback at [`ext/db_mobile/core/adm_store_posix.c`](../ext/db_mobile/core/adm_store_posix.c) (`:48-49`) for mmap builds.
2. **Non-blocking type-safe open inside shared 23-fd budget**: reserve 1 transient FD from the existing shared 23-fd allowance in `adm_store_posix.c`, then open with `openat(ed_fd, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)` so opening a hostile FIFO never blocks before `fstat`.
3. **Authoritative `fstat(fd, &st)`**:
   - verify `S_ISREG(st.st_mode)`;
   - verify `st.st_size >= 84` (`ADMS_MIN_BYTES`) and `st.st_size <= 84 + 67,108,864` (`ADMS_MAX_FILE_BYTES`);
   - verify `(uint64_t)st.st_size == expected_manifest_length` (`SegEntry.length`).
4. **VA cap and per-DB reservation**: reserve page-rounded VA (`round_up(st.st_size, sysconf(_SC_PAGESIZE))`, tested on both 4 KiB and 16 KiB page systems) against the process-wide VA cap (`EXT_BYTES_PROCESS_VA_CAP`, default **512 MiB** on 64-bit native, configurable; disabled on 32-bit targets or when `mmap_enabled = false`), accounting for concurrent live databases and overlapping checkpoint layouts.
5. **Map and close FD immediately**:
   - `base = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0)`.
   - `close(fd)` immediately (regardless of `mmap` success or failure) and release the transient FD slot. Mapped segments retain **0 file descriptors** against the 23-fd budget.
   - `madvise(base, st.st_size, MADV_RANDOM)` for `ADRS v2` row segments and `MADV_NORMAL` for `ADMF v1` search segments.
6. **Register on the DB thread**: call `alien_ext_bytes_register(base, (size_t)st.st_size, db_incarnation_tag, EXT_BYTES_UNMAP_MUNMAP, 0)` on the owning DB thread and record `slot_tok` in the handle's mapping list.
7. **Complete cleanup on any partial error**: if `fstat`, VA reservation, `mmap`, or `alien_ext_bytes_register` fails, release the VA reservation, close `fd` (if open) and release its transient FD slot, and call `munmap(base, st.st_size)` (if mapped).
8. **Single backing-aware admission ledger and automatic bounded chunked fallback**:
   - **Mapped path**: charges page-rounded VA against `EXT_BYTES_PROCESS_VA_CAP` AND charges only descriptor + view index metadata overhead (48 B descriptor + parsed table/index headers) against `manifest-heap-budget` (updating [`lib/db_mobile/engine.aln`](../lib/db_mobile/engine.aln) (`:1665-1671,1719-1726`) so mapped segments are not double-charged their full file length in `manifest-heap-budget`).
   - **Heap fallback** (`mmap_enabled = false`, `mmap` returns `ENOMEM`/`EINVAL`, VA cap saturated, 4,096-slot table full, sealed `ADME v1`, or `wasm32` / Web): delivers legal segments up to `ADMS_MAX_FILE_BYTES` (`67,108,948` bytes) via bounded chunked attachment (`adm_load_chunk_r1` on native or `OP-LOAD-CHUNK` on Web, using a fixed `<= 1 MiB` staging chunk so segments `> 16 MiB` never hit the `16 MiB` `OP-LOAD` message cap). Peak heap admission reserves simultaneous staging + destination bytes (`chunk_size + file_size` for chunked load, or `2 * file_size` for any whole-file `pread` path) against `manifest-heap-budget`, then retains `file_size` once staging is freed.
   - If neither VA nor `manifest-heap-budget` can admit the segment, open revokes all already-registered mappings on the handle and returns typed `ADM_ERR_CAPACITY_EXCEEDED` without mutating, publishing, or deleting any files.

### 5.3 Honest OS Fault Boundary (`SIGBUS` and External In-Place Writes)

POSIX `mmap(PROT_READ, MAP_PRIVATE)` has two fundamental OS fault-boundary properties that apply equally to SQLite (`PRAGMA mmap_size`) and LMDB on Linux, Android, and Apple platforms:

- **External truncation / media read error (`SIGBUS`)**: if an uncoordinated external process (ignoring advisory `flock`) truncates a mapped segment file beneath a live mapping, or if the storage device suffers an unrecoverable read error while paging in a clean page, the OS kernel delivers `SIGBUS` and terminates the process. R2 does **not** install a `sigsetjmp`/`longjmp` `SIGBUS` handler.
- **External uncoordinated in-place `pwrite`**: on Linux and Darwin, an uncoordinated external write to the underlying file (bypassing advisory `flock`, including via aliased file descriptors or hard links) can become visible in unmodified `MAP_PRIVATE` pages after open-time CRC32C verification. Therefore, R2's integrity guarantee holds against cooperating processes respecting `flock` and storage media; external uncoordinated writes lie in the same OS fault boundary as truncation.
- **Memory safety preserved even under external mutation**: every `RowSegView` and `SearchSegView` decode continues to enforce all P5 bounds checks on every access (`ext-bytes` bounds + `ADRS`/`ADMF` structural bounds), so external byte mutation can never cause an out-of-bounds read or memory corruption.
- **Opt-out**: deployments requiring immunity from `SIGBUS` (for example, unreliable external SD cards) set `mmap_enabled = false` at open to use the bounded chunked `pread` + `ext-bytes-from-str` path.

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
- `SegEntry.crc32c` remains the Castagnoli CRC32C over bytes `[0 .. len - 4)`, matching the stored 4-byte little-endian trailer at bytes `[len - 4 .. len)`.
- Existing `ADMS v1` readers, writers, sealed `ADME v1` segments (`lib/db_mobile/seal.aln`), and Lean theorem `p5_adms_segment_decoder_safe` ([`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (`:3298-3304`)) remain 100% valid with zero downgrade or migration risk.

### 6.2 Manifest-Metadata Streaming and `!ffi` <-> Pure Attachment Protocol

To keep the engine core strictly pure (`--caps none`), remove the 128-name host limit, and support all `ADMN-MAX-SEGS = 448` segments up to `64 MiB` on both `mmap` and fallback paths:

- **Paginated manifest-metadata discovery**: `OP-OPEN-BEGIN` / `OP-OPEN-INSPECT` ([`lib/db_mobile/step_open.aln`](../lib/db_mobile/step_open.aln) (`:259-298`)) returns paginated required-file metadata records `(name, seg_kind, expected_length)` instead of a capped 128-name list, and `adm_core.c` removes the 128-name cap (`ext/db_mobile/core/adm_core.c:1276-1307`), streaming all up to 448 required segments with authoritative kind and expected length from the selected manifest.
- **`CoreState.loaded-segs`** ([`lib/db_mobile/step_state.aln`](../lib/db_mobile/step_state.aln) (`:86`)) changes type from `(map str str)` to `(map str ext-bytes)`.
- **Native R1 direct-handle `mmap` attachment (`adm_load_ext_r1`)**:
  - Export `adm_load_ext_r1(h, name_ptr, name_len, slot_tok)` in [`lib/db_mobile/ffi_lib.aln`](../lib/db_mobile/ffi_lib.aln): a thin `!ffi` wrapper that reads `name` via `ffi-read-str`, calls `(ffi-ext-bytes-wrap slot-tok)` to construct the `ext-bytes` descriptor, and invokes pure `--caps none` `(step-load-ext state name eb)`.
- **Bounded chunked heap fallback (`adm_load_chunk_r1` / `OP-LOAD-CHUNK`)**:
  - On `mmap_enabled = false`, VA/slot cap fallback, sealed `ADME v1`, legacy `adm_serve_loop`, or `wasm32` / Web: legal segments up to `ADMS_MAX_FILE_BYTES = 67,108,948` are streamed in `<= 1 MiB` chunks (`adm_load_chunk_r1` on native, `OP-LOAD-CHUNK` on Web), assembled into a single `str` bounded by `expected_length`, and wrapped via `(ext-bytes-from-str bs)` into `loaded-segs`, avoiding the `16 MiB` `OP-LOAD` message cap.

### 6.3 In-Place Zero-Copy `ADMS v1` Verification, View Decoding, and Production Search Recovery

- **Exact three-way `ADMS v1` verification in `recover.aln` (`verify-one-seg`, [`lib/db_mobile/recover.aln`](../lib/db_mobile/recover.aln) (`:368-395`)) and `segment.aln` (`adms-decode-ext`)**:
  - Before replay or publication, verify ALL THREE invariants directly in place over the `ext-bytes` (allocating **0 bytes** of segment data in the GC heap):
    1. **Header-derived exact length**: `header_payload_len + 84 == (ext-bytes-len raw)` (and `== (sg/segentry-length se)`).
    2. **Stored 4-byte trailer match**: `computed_crc = (ext-bytes-crc32c 0 raw 0 (- n 4)) == (ext-bytes-u32-at raw (- n 4))` (catching trailer-only bit flips even when payload and manifest CRC match!).
    3. **Manifest binding**: `computed_crc == (sg/segentry-crc32c se)`.
  - Any mismatch fails open with `RecSegmentCorrupt` before replay or publication.
  - `adms-decode-ext` returns a zero-copy payload view via `(ext-bytes-slice raw 80 (- n 84))` instead of `(sub raw 80 (- n 4))`.
- **Complete segment consumer migration**:
  - Migrate all segment-byte consumers to `ext-bytes`: `lib/db_mobile/{segment,recover,step_open,step_state,step_search,engine,row_seg_view,search_seg,search_view,sync_persist,seal}.aln`.
  - `RowSegView` (`row_seg_view.aln`) and `SearchSegView` (`search_seg.aln` / `search_view.aln`) store `ext-bytes` instead of `str`, read all headers, PKs, offsets, term blocks, postings, and pref12 tables via `ext-bytes-*` leaves, and retain **100% of existing P5 global PK monotonicity (`scan-pks-strict-asc`), offset monotonicity (`scan-offs-mono`), and ADMF cross-section consistency checks** on open.
  - `engine.aln` (`eng-load-row-segment`, `finish-load-row-seg`, `check-and-build-heap`) uses `ext-bytes` and the backing-aware heap ledger (section 5.2).
  - `sync_persist.aln` (`:450`) and `seal.aln` (`:1194`) read segment payloads through `ext-bytes` (with sealed `ADME v1` staying heap-backed via `ext-bytes-from-str`).
- **Production search recovery hook (`step_open.aln` / `step_search.aln`)**:
  - During `OP-OPEN-END` ([`lib/db_mobile/step_open.aln`](../lib/db_mobile/step_open.aln) (`:526-528,636-638`)), the search profile recovery hook in `step_search.aln` iterates every `SEG-KIND-SEARCH` (`ADMF v1`) and `SEG-KIND-SEARCH-DEL` (`ADMD v1`) entry in `loaded-segs`:
    1. Calls strict `search-seg-unwrap-adms-ext` -> `search-seg-open-view-ext` (validating outer `ADMS v1` envelope, inner `ADMF v1` cross-section structure, and `owner_id == tid` / `def_version` match; any invalid inner structure fails open!).
    2. Installs the verified mapped `SearchSegView` directly into the search state's retained segment views (combining with `SEG-KIND-SEARCH-DEL` tombstones and log replay so the very first search query after reopen reads the installed mapped `SearchSegView` directly with zero heap copy).
    3. Keeps the mapped segment pinned in `loaded-segs` until a subsequent checkpoint supersedes it (triggering S6 `revoke` -> `munmap` -> `unlinkat`) or the database handle closes.

---

## 7. Formal Verification Plan (Lean 4) and Safety Argument

### 7.1 Safety Argument Summary

- **Memory safety**: pure `--caps none` code can obtain an `ext-bytes` only via `ext-bytes-from-str` (GC-traced immutable `str`) or `ffi-ext-bytes-wrap` (validated against the calling host-owned thread's own `TC.ext_bytes_tab_ptr`). Registration requires exclusive non-overlapping ownership and strict `< 2^64` address representability. Every read runs inside an audited runtime leaf that checks `desc.owner_id == TC.owner_id`, checks slot liveness/generation, and checks overflow-safe bounds before dereferencing memory.
- **GC and verifier soundness**: kind `64` has one traced `val` slot (`+8`) registered in all 15 runtime scanner sites (section 3.4), zero finalizers, zero privileged ops in user AIR, exact per-entrypoint `nogc` vs GC-capable safepoint classification (section 4.3), and zero derived raw `ptr` values live across safepoints (AIR Rule P1).
- **Integrity**: every required `ADMS v1` segment passes exact header-length, stored 4-byte trailer, and manifest `SegEntry.crc32c` verification in place, plus full P5 structural validation (including strict inner `ADMF v1` validation during production search recovery), before open succeeds.

### 7.2 New Lean 4 Proof Obligations

Added to [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (Init-only, `0 sorry`, 100% `#print axioms` audited, wired into `make verify-db-mobile` and `make verify`):

- **`ext_bytes_bounds_u64_no_overflow`**:
  - Proved over `UInt64` / `BitVec 64` (matching the exact emitted unsigned compare sequence).
  - Given registration invariant `base_ptr + sub_off + byte_len < 2^64` (strict representability!) and `byte_len <= EXT_BYTES_MAX_LEN`, proves:
    - for any fixed-width read `W in {1, 2, 4, 8}`, the guard `off >= 0 && byte_len >= W && off <= byte_len - W` implies `off + W <= byte_len` AND `base_ptr + sub_off + off + W < 2^64` with zero 64-bit wraparound;
    - for any slice `[off, off + n)`, the guard `off >= 0 && n >= 0 && n <= byte_len && off <= byte_len - n` admits valid full-length (`off = 0, n = byte_len`) and empty-at-end (`off = byte_len, n = 0`) slices, and every materialized address `base_ptr + sub_off + off` (including `off = byte_len`) is strictly `< 2^64` with zero wraparound; nested slice composition stays within `[0, v.byte_len]`.
- **`ext_bytes_owner_epoch_safety`**:
  - Models the per-thread TC mapping table (`owner_id` non-wrapping fail-closed monotonic allocator, process-global non-wrapping 48-bit `next_gen` counter, `runtime_owned_actor == 0`, `ffi_depth : Nat`, slots with `state in {FREE, LIVE, REVOKED}`, `pin_count : Nat`, and pairwise-disjoint `LIVE` backing ranges `[base, base + len)`) with transitions:
    - `register(T, base, len, tag, unmap_mode)` (requires `runtime_owned_actor == 0`, `base + len < 2^64`, disjoint from all `LIVE` ranges on `T`, fail-closed on `owner_id` or `next_gen` exhaustion)
    - `pin(T, tok)` / `unpin(T, tok)` (checked arithmetic)
    - `read(T, desc)` (active export frame on host-owned thread: `runtime_owned_actor == 0 && ffi_depth(T) >= 1`)
    - `revoke_begin(T, tok)` (`LIVE -> REVOKED`, requires `ffi_depth(T) == 0 && pin_count == 0`) -> `revoke_unmap_finish(T, tok)` (fixed non-reentrant `munmap` if `unmap_mode == 1`, `REVOKED -> FREE`)
    - `force_revoke_tag(T, tag)` / `force_revoke_thread(T)` / `tc_teardown(T)` (requires `ffi_depth(T) == 0`, fixed non-reentrant release)
  - Proves:
    - **Zero cross-thread access**: no `read(T', desc)` on any thread `T' != T` ever accesses `T`'s table or dereferences `desc.base_ptr`.
    - **Zero token ABA across detach/reattach**: no stale token from a detached TC ever matches a fresh registration on a reattached TC (global monotonic `next_gen`).
    - **Zero use-after-unmap and zero overlapping-slot unmap**: every `read(T, desc)` that dereferences `base_ptr` occurs strictly between `register(T, s, g)` and `revoke_begin` of `(T, s, g)` on the same thread `T`; no other slot can unmap any byte of `[base, base + len)` while `(T, s, g)` is `LIVE`; once revoked, no stale descriptor `(s, g)` ever passes `state_gen == (g << 8) | 1`.
- **Explicit proof boundary**: Lean 4 proves the 64-bit bounds/address arithmetic and the per-thread owner/epoch/disjoint-range state machine. Copying-GC forwarding, `with-arena` evacuation, `-O1 == -O2` parity, and POSIX `mmap`/`munmap` behavior are verified by `xa-air-verify-mod`, `alien-ir-verify`, C11 ASan/UBSan/Valgrind (`make test-sanitizers`), and the Wave R2-1/R2-2/R2-3 runtime tests.

---

## 8. Benchmark Methodology, Experimental Hypotheses, and Wave Plan

### 8.1 Matched Measurement Plan

Wave R2-3 adds a dedicated **isolated-process file-backed reopen + query benchmark** on Linux x86-64 (quiet host, >= 5 runs, medians of per-run percentiles, matched corpus and query log per [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) section 12.4) and functional parity on AArch64 (`qemu-aarch64` / physical hardware when attached, labeled explicitly):

- **Four matched arms (100k docs, `ADRS v2` + `ADMF v1` in `ADMS v1` vs SQLite3 WAL + FTS5)**:
  1. **AlienDB Mobile (`mmap_enabled = true`, R1 direct handle)**: primary R2 configuration.
  2. **AlienDB Mobile (`mmap_enabled = false`, R1 direct handle)**: identical control arm isolating R2's exact impact.
  3. **SQLite3 WAL + FTS5 (`PRAGMA mmap_size = 0`, `PRAGMA cache_size = -2000`)**: default SQLite configuration.
  4. **SQLite3 WAL + FTS5 (`PRAGMA mmap_size = 536870912`, `PRAGMA cache_size = -2000`)**: matched 512 MiB mmap SQLite configuration.
- **Isolated-process lifecycle and 3 named sample points**:
  - Each run spawns a fresh isolated process opening the pre-built 100k-record database on disk, samples `/proc/self/status` (`VmHWM`, `RssAnon`, `RssFile`) at three fixed points in that same process: (1) immediately after `open`, (2) after the 1st query (point lookup + `pref12-top200`), and (3) after 100 matched queries, and then exits.
- **Page-cache control**: separately measure and label:
  - **Warm page-cache reopen** (files recently read/written);
  - **Eviction-advised cold reopen**: flush clean pages via `fdatasync`, issue `posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED)` on all database files before spawning the fresh process, and confirm zero resident pages via `mincore()` where supported (skipping or explicitly labeling any run where `mincore()` reports residual pages or is unsupported).
- **Matched memory counter discipline**:
  - Never compare sampled `RssAnon` of one engine against `VmHWM` of the other. On Apple hardware, report `phys_footprint` separately and only from physical-device runs.
- **Hot-path regression check (W2 & W3)**:
  - Measure W2 search-as-you-type (`p50`/`p99`) and W3 OLTP point/range latency with `ext-bytes` runtime leaves vs heap `str`, verifying bit-identical `match_hash`, `srank_hash`, `point_hash`, and `range_hash`.
- **Fallback and Wasm32 parity**:
  - Run the full correctness and differential suite with `mmap_enabled = false` and on `wasm32-wasi` (Node/Bun), plus ratchet stripped `wasm32` raw and gzip binary size delta (`0 B` on non-`ext-bytes` programs exercising hashing, printing, GC, and guarded tail calls).

### 8.2 Experimental Hypotheses (No Pre-Measurement Claims)

All performance and footprint figures will be measured and reported honestly in Wave R2-3. The architectural hypotheses being tested are:

- **Anonymous heap (`RssAnon`)**: eliminating the `pread` -> `str` -> `sub` copies of immutable `ADRS v2` and `ADMF v1` segments is expected to remove segment-size scaling from Alien's `RssAnon` during reopen and query, moving segment pages into evictable `RssFile`.
- **Reopen latency**: replacing `pread` + GC heap allocation + `sub` copy with `mmap` + in-place hardware CRC32C is expected to reduce reopen latency on `ADMS v1` segments while preserving 100% open-time integrity. (Note: because `ADMS v1` still CRCs the whole segment on open, open latency scales linearly with segment bytes at CRC32C bandwidth; sub-millisecond lazy open on >50 MiB segments is explicitly out of scope for R2 and deferred to any future `ADMS v2` addendum.)
- **Hot-path overhead**: `call.rt` leaf overhead vs inline `str` loads will be measured directly on W2/W3; if any hot loop shows measurable call overhead, a future follow-up can evaluate a verified typed AIR-L op without changing the public API or safety contract.

### 8.3 Delivery Wave Plan

- **Wave R2-1: Compiler, Per-Thread Runtime `ext-bytes` Core, All 15 GC/Transfer Sites, Pre-Scan, and Lean Proofs**:
  - Add kind `64` (`ext-bytes`) to `src/xa_air.aln`, `src/xa_comp_types.aln`, `rt_tail_guard` (x86-64, AArch64, `wasm32`), and all 15 GC/arena/remset/freeze/transfer/capture/sandbox/ACR sites listed in section 3.4, plus both Phase-0 lint checks (kind-64 coverage + TC-offset overlap check).
  - Allocate `TC+73728..73759` (`ext-bytes-owner-id`, `ext-bytes-tab-ptr`, `ext-bytes-tab-cap`, `ext-bytes-live-cnt`) in `xa-air-tc-slot-info-lo` (`src/xa_air.aln`) and `docs/AIR.md`, updating `rt_acr_madvise_pages` in `src/xa_acr_runtime_core.aln:555` to start at `(+ tc 73760)`.
  - Implement non-wrapping `rt_ext_bytes_next_owner_id` and 48-bit `rt_ext_bytes_next_gen`, `(attrs noguard no-tc)` C-ABI routines (`alien_ext_bytes_register` with overlap check + strict `< 2^64` check + `unmap_mode in {0,1}`, `_pin`, `_unpin`, `_revoke`, `_force_revoke_tag`, `_force_revoke_thread`, all rejecting `TC+70072 != 0`), `rt_lib_thread_detach` busy check, `rt_lib_tc_free` cleanup, `ffi-ext-bytes-wrap` (compile-time error on `wasm32`), `rt_ext_bytes_prescan_no_host` gated on `TC.ext_bytes_live_cnt != 0`, and dedicated runtime leaves in `src/xa_air_rt_w1_data_ext_bytes.aln` with exact per-entrypoint `nogc` vs GC-capable safepoint classification.
  - Gate ALL `ext-bytes` leaves AND kind-64 arms in shared Wasm32 routines (`rt_val_hash`, `rt_type_name`, `rt_print`, `rt_wasm_retguard`, Wasm32 GC scanners) behind `"has-ext-bytes"` in `src/xa_be_wasm_vec.aln`, `src/xa_be_wasm_diet.aln`, and `src/xa_be_wasm.aln`; enforce `-O2` AST CSE invalidation across `!ffi` / `extern-c` calls in `src/xa_comp_o2.aln`.
  - Regenerate x86-64 template shards (`make templates`) and verify Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K` parity, `xa-air-verify-mod`, `alien-ir-verify`, `qemu-aarch64`, and `wasm32` (`0 B` stripped raw/gzip delta on a non-`ext-bytes` program exercising hashing, printing, GC, and guarded tail calls).
  - Land Lean 4 theorems `ext_bytes_bounds_u64_no_overflow` and `ext_bytes_owner_epoch_safety` in `bench/verify/db_mobile/DbMobileProofs.lean`.
  - Named tests:
    - symbol interning (`string->symbol`, `parse-lisp`) + multicore transition (`rt_w2p_enable_multicore`) while a host mapping is live (verifying `TC+73728..73759` remain intact);
    - minor/major GC & `with-arena` evacuation with `ext-bytes` (and nested sub-slices) as sole reference to a movable `str`;
    - forced GC inside EACH of the 6 GC-capable entrypoints (`from-str`, `slice`, `to-str`, `i64-at` BigInt, `u64-at` BigInt, `ffi-ext-bytes-wrap`) with a separate movable caller root surviving across the call;
    - global freeze rejection of `(list 1 host-eb)` inside `xa-try`, catching the trap, inspecting the original list, running minor + major GC, and performing a subsequent valid freeze;
    - 2-level nested host view inside `par-let`/`pmap`/`pfold` (including in `pfold`'s separate `init` argument) under both forced-serial and forced-pool schedules;
    - actor `send` (hitting nested `<= 64 B` fast path), `spawn`, ACR, and sandbox-iso rejection of host-mapped views and safe relocation of heap-backed views;
    - runtime-owned actor thread (`TC+70072 != 0`) rejection on register/wrap/revoke;
    - overlapping range registration rejection (`EXT_BYTES_ERR_OVERLAP`), detach + reattach token non-ABA test, wrong-thread trap (zero table read), `TC.ffi_depth != 0` revoke rejection, stale generation trap after slot reuse, checked pin overflow/underflow, `rt_val_hash` map-key rejection, `rt_tail_guard` `-> ext-bytes`, `-O1 == -O2` read/revoke/read differential test across calls, `ext-bytes-eq-str-at` negative-offset trap + empty-needle-at-end test, and `alien_lib_thread_detach` busy check.
- **Wave R2-2: R1 Direct-Handle Migration, POSIX `mmap` Host Adapter, Chunked Fallback, and `!ffi` <-> Pure `step-load-ext`**:
  - Migrate `ext/db_mobile/core/adm_core.c` onto R1 direct handles (`adm_open_r1` / `adm_step_r1` / `adm_close_r1`), keeping legacy `adm_serve_loop` strictly at `mmap_enabled = false`.
  - Implement paginated `(name, seg_kind, expected_length)` manifest-metadata streaming (removing the 128-name cap for full 448-segment support), `adm_load_ext_r1` (`mmap` path), and bounded chunked attachment (`adm_load_chunk_r1` / `OP-LOAD-CHUNK`) for segments up to `ADMS_MAX_FILE_BYTES` (`67,108,948` bytes).
  - Implement `mmap` segment mapping (compile-time `O_NOFOLLOW != 0`, `O_NONBLOCK` + authoritative `fstat`, shared 23-fd transient accounting, immediate `close(fd)`, VA cap + backing-aware admission ledger, automatic bounded chunked fallback, full partial-error cleanup, and S6 `revoke`/`munmap` before `unlinkat`) in `ext/db_mobile/core/adm_store_posix.c` and `adm_core.c` under `-Wall -Wextra -Werror` and `make test-sanitizers` (ASan, UBSan, Valgrind).
  - Wire `CoreState.loaded-segs` (`(map str ext-bytes)`), pure `step-load-ext`, three-way in-place `ext-bytes-crc32c` + stored 4-byte trailer + exact header length check in `recover.aln`, and zero-copy `adms-decode-ext` in `segment.aln`.
  - Named tests: named FIFO rejection (non-blocking), symlink rejection (`O_NOFOLLOW`), partial-failure cleanup (`mmap` succeeds, `register` fails), trailer-only bit-flip corruption regression (fails open before replay/publication), 4 KiB and 16 KiB VA-cap exhaustion and two-database 448-segment fallback tests (settle exact page-rounding cap tuning in Wave R2-2), long-session N-checkpoint S6 revoke-before-unlink test, 23-fd budget verification with 448 mapped segments, `mmap_enabled = false` chunked fallback parity (including >16 MiB segments), and failed-open + trap-drain + implicit pthread-exit zero-leak tests under ASan/UBSan/Valgrind.
- **Wave R2-3: Complete Segment Consumer & Production Search Recovery Wiring, Matched Benchmarks, and Doc Sync**:
  - Migrate all remaining segment consumers (`row_seg_view.aln`, `search_seg.aln`, `search_view.aln`, `step_search.aln`, `engine.aln`, `sync_persist.aln`, `seal.aln`) to `ext-bytes` while keeping 100% of P5 global monotonicity and ADMF consistency checks, and wire the production search recovery hook (`step_open.aln` / `step_search.aln` calling strict `search-seg-unwrap-adms-ext` -> `search-seg-open-view-ext` to validate and install mapped `SearchSegView`s).
  - Named tests: native reopen whose first search reads the installed mapped `SearchSegView` with `RssAnon` invariant to segment size; manifest- and envelope-CRC-valid `ADMF v1` with invalid inner structure fails open.
  - Run `make check`, `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and the new 4-arm matched isolated-process reopen + W2/W3/W5/W6 benchmarks (`Alien mmap=on`, `Alien mmap=off`, `SQLite3 mmap_size=0`, `SQLite3 mmap_size=512 MiB`, warm and eviction-advised cold with `mincore()` verification).
  - Update `bench/db_mobile/results*.json`, charts, and user docs per `AGENTS.md` Rule 13.
