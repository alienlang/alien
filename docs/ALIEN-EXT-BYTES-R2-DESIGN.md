<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2: Pinned Read-Only Host Memory Byte Views (`ext-bytes`) and POSIX `mmap` Segment Backing (Design)

- **Status**: draft v5, under design review.
- **Scope**: Runtime Request R2 from [`docs/ALIEN-DB-MOBILE-DESIGN.md`](ALIEN-DB-MOBILE-DESIGN.md) (section 6.13, gate G-R2 in section 15.2). Covers:
  - the general-purpose `ext-bytes` runtime value and privileged runtime leaf lowering across x86-64, AArch64, and `wasm32` (`src/xa_air*.aln`, `src/xa_comp_*.aln`, `src/xa_be_*.aln`, `src/xa_acr_par.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_runtime_core.aln`);
  - the per-thread (TC-owned) host mapping table (`TC+73728..73759`), process-wide runtime VA reservation accounting, R1 direct-handle host migration and legacy chunked load in `ext/db_mobile/core/adm_core.c`, POSIX read-only `mmap` adapter in `ext/db_mobile/core/adm_store_posix.c`, and bounded `<= 1 MiB` Web OPFS chunked reads in `ext/db_mobile/web/{opfs_adapter,worker}.mjs`;
  - zero-copy in-place `ADMS v1` CRC32C verification, `RowSegView` / `SearchSegView` wiring, and paired `ADMF` + `ADMD` production search recovery in `lib/db_mobile/{segment,recover,step_open,step_state,step_search,step_local,engine,ffi_lib,row_seg_view,search,search_seg,search_view,sync_persist,seal,sim}.aln` with **zero changes to `ADMN v1` or `ADMS v1` on-disk formats**;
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
- **Per-thread (TC-owned) mapping table at mechanically verified free offsets `TC+73728..73759`**: each Alien thread context (`TC`) owns four private fields lazily initialized on first registration (`ext-bytes-owner-id`, `ext-bytes-tab-ptr`, `ext-bytes-tab-cap`, `ext-bytes-live-cnt`) and its own private mapping table (up to 4,096 slots). Slot generations are drawn from a process-global monotonic non-wrapping 48-bit counter `rt_ext_bytes_next_gen` (eliminating token ABA across detach/reattach). Every host-mapped read checks `desc.owner_id == TC.owner_id` FIRST before touching any table memory: zero cross-thread table reads, zero locks or atomics on reads, zero AArch64 publication hazards, and zero cross-thread tag collisions. Sticky `TC.owner_id != 0` (`TC+73728`) gates the deep pre-scan so threads that never registered pay 1 load while stale/revoked host descriptors can never bypass pre-scan after `live_cnt` drops to `0`.
- **Revocation Epoch Invariant (`TC.ffi_depth == 0`), Single-Owner Runtime VA Accounting, and Cross-TC Page-Rounded Release Overlap**: `alien_ext_bytes_register`, `ffi-ext-bytes-wrap`, `revoke`, `force_revoke_tag`, and `force_revoke_thread` reject `par-pool` workers (`non-main == 2`), ACR green actors (`TC+122888 != 0`), AND runtime-owned actor threads (`TC+70072 != 0`), so `TC.ffi_depth == 0` genuinely guarantees zero active Alien frames on `tc`. `MUNMAP` registrations require page-aligned bases and reject overlaps across page-rounded release footprints against all `LIVE`, `REVOKED_UNMAP_FAILED`, and permanently quarantined entries across **all** TCs in the process (including against `NONE` registrations) under `rt_ext_bytes_va_lock` (zero hot-path read cost). Process-wide VA reservation lives in the Alien runtime (`rt_ext_bytes_va_reserved` / `rt_ext_bytes_va_cap`, statically initialized in `.data` to `512 MiB` so `0` unambiguously means disabled), is reserved **before `mmap`**, refunds atomically strictly on confirmed `munmap` success, and moves any failed terminal `munmap` into permanent process-wide quarantine.
- **Dedicated non-polymorphic API + audited privileged runtime leaves**: `ext-bytes` has its own dedicated pure (`--caps none`) API (`ext-bytes-p`, `ext-bytes-from-str`, `ext-bytes-len`, `ext-bytes-u8-at`, `ext-bytes-u16-at`, `ext-bytes-u32-at`, `ext-bytes-i64-at`, `ext-bytes-u64-at`, `ext-bytes-slice`, `ext-bytes-to-str`, `ext-bytes-crc32c`, `ext-bytes-eq`, `ext-bytes-eq-str-at`, `ext-bytes-cmp-str-range`). Existing polymorphic builtins (`len`, `byte`, `char-code-at`, `bytes-*-at`, `equal`, `rt_val_hash`) are **not** extended to accept `ext-bytes`. Every `ext-bytes-*` op lowers to a dedicated privileged runtime leaf (`call.rt`) with exact per-entrypoint safepoint classification (non-allocating leaves marked `nogc`; allocating leaves GC-capable with full caller + leaf rooting), emitting zero privileged ops in user AIR, zero new AIR opcodes, and literally `0 B` Wasm32 bloat on non-`ext-bytes` programs.
- **R1-direct-only host `mmap` + unchanged `ADMN v1` and `ADMS v1`**: host `mmap` is enabled only in R1 direct-handle mode (with migrating `adm_core.c` onto R1 direct handles delivered as prerequisite wiring in Wave R2-2); legacy `adm_serve_loop` strictly keeps `mmap_enabled = false` and uses `OP-LOAD-CHUNK` (`<= 1 MiB` chunks) for large files. `ADMN v1` and `ADMS v1` remain 100% unchanged, `recover.aln` verifies both the stored 4-byte `ADMS v1` trailer and `SegEntry.crc32c` in place over the mapped `ext-bytes`, checkpoint release waits on an explicit engine `eligible-for-release` fence after snapshot rebase, and production search recovery pairs verified `ADMF` views with `ADMD` deletion companions inside `SearchIndex`.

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

- Tier-1 in-process sandbox mode (`sandbox == 2`; Tier-2 OS-isolated workers also run under this runtime mode, see [`docs/verification-and-security.md`](verification-and-security.md) (`:905-930`) and [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:1175-1176`)),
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
  - **C Host Caller Ownership Contract**: every `[base, base + len)` passed to `alien_ext_bytes_register` MUST be a live, immutable, exclusively owned backing range that the host does not mutate or release until `alien_ext_bytes_revoke` / `force_revoke_*` returns `0`. For `unmap_mode = 1` (`EXT_BYTES_UNMAP_MUNMAP`), this exclusivity contract covers the **entire page-rounded release footprint `[base, align_up(base + len, os_page_size))` across ALL threads/TCs in the process, including against `EXT_BYTES_UNMAP_NONE` registrations** (so no `munmap` can ever unmap a trailing partial page shared with any other slot on any thread).
  - **Single-Owner Process VA Cap, Pre-`mmap` Reservation, and Cross-TC Footprint Lock (`rt_ext_bytes_va_lock`)**: the Alien runtime owns the single authoritative process-wide VA accounting state: `rt_ext_bytes_va_reserved` (`.bss`, `0`), `rt_ext_bytes_va_cap` (statically initialized in `.data` to **`536870912` (`512 MiB`)** on x86-64 and AArch64; `0` is NEVER overloaded as "uninitialized" and unambiguously means `mmap` disabled), and a cold-path spinlock `rt_ext_bytes_va_lock` guarding the VA counters, a lightweight process-wide active-footprint table `(tc_owner_id, slot_idx, foot_lo, foot_hi, unmap_mode)`, and permanent quarantine records `(foot_lo, foot_hi, va_charged)`. `rt_ext_bytes_va_lock` is acquired ONLY on cold `va_reserve` / `va_release` / `quarantine_raw` / `register` / `revoke` / `tc_free` transitions (**zero locks and zero atomics on hot reads**).
    - `int32_t alien_ext_bytes_set_va_cap(uint64_t cap_bytes)` updates `rt_ext_bytes_va_cap` under `rt_ext_bytes_va_lock` (setting `0` immediately disables new `MUNMAP` / `va_reserve` admissions without affecting existing mappings).
    - `int32_t alien_ext_bytes_va_reserve(uint64_t page_rounded_len)` reserves `page_rounded_len` against `rt_ext_bytes_va_cap` **before calling `mmap`** (returning `EXT_BYTES_ERR_VA_CAP` if `rt_ext_bytes_va_reserved + page_rounded_len > rt_ext_bytes_va_cap` or `rt_ext_bytes_va_cap == 0`).
    - `int32_t alien_ext_bytes_va_release(uint64_t page_rounded_len)` releases a pre-reserved `page_rounded_len` ONLY when `mmap` failed or cleanup `munmap` returned `0`.
    - `void alien_ext_bytes_quarantine_raw(const void *base, uint64_t page_rounded_len)` permanently records `(base, base + page_rounded_len, page_rounded_len)` in the process-wide quarantine table under `rt_ext_bytes_va_lock` when cleanup `munmap` fails after a rejected registration, keeping `page_rounded_len` permanently charged against `rt_ext_bytes_va_reserved` and permanently excluded from future overlaps.
  - `int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint32_t flags)`:
    - Operates ONLY on `tc`'s own slot table (with process-wide VA + footprint exclusion under `rt_ext_bytes_va_lock`). Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, `base == NULL`, `len == 0`, `len > EXT_BYTES_MAX_LEN`, unknown `flags` (only `0` or `EXT_BYTES_REG_VA_RESERVED = 1` are valid; `EXT_BYTES_REG_VA_RESERVED` requires `unmap_mode == 1` and transfers a prior `alien_ext_bytes_va_reserve(va_charged)` into slot ownership), or `unmap_mode` not in `{0, 1}` (`0 = EXT_BYTES_UNMAP_NONE` host-managed buffer, `1 = EXT_BYTES_UNMAP_MUNMAP` fixed non-reentrant `rt_pal_munmap_raw(base, len)`).
    - **Page alignment, page-rounded release footprint, and strict `< 2^64` representability**:
      - Queries runtime OS page size `os_page_size` (via PAL `rt_pal_page_size` / `sysconf(_SC_PAGESIZE)`, covering both 4 KiB and 16 KiB Android/Apple pages; power of 2 `>= 4096`).
      - When `unmap_mode == 1` (`EXT_BYTES_UNMAP_MUNMAP`): requires page-aligned `base` (`((uintptr_t)base & (os_page_size - 1)) == 0`, else rejects with `EXT_BYTES_ERR_ALIGN`). Computes the page-rounded release length `va_charged = align_up(len, os_page_size)` and requires strict `< 2^64` representability `va_charged <= UINT64_MAX - (uintptr_t)base` (rejecting both wraparound AND `(uintptr_t)base + va_charged == 2^64`). The slot's release footprint is `[base, base + va_charged)`.
      - When `unmap_mode == 0` (`EXT_BYTES_UNMAP_NONE`): sets `va_charged = 0`, requires strict `< 2^64` representability `len <= UINT64_MAX - (uintptr_t)base` (so every materialized address in `[base, base + len]`, including empty-at-end slices, is `< 2^64`), and uses exact release footprint `[base, base + len)`.
    - **Process-wide cross-TC release-footprint overlap rejection and VA admission (under `rt_ext_bytes_va_lock`)**:
      - Checks the process-wide active-footprint table (covering all `LIVE`, `REVOKED_UNMAP_FAILED`, and permanently quarantined entries across ALL TCs in the process) and rejects with `EXT_BYTES_ERR_OVERLAP` if:
        - a new `MUNMAP` registration's page-rounded footprint `[base, base + va_charged)` overlaps ANY `LIVE`, `REVOKED_UNMAP_FAILED`, or quarantined entry in ANY TC (whether `MUNMAP` or `NONE`), OR
        - a new `NONE` registration's `[base, base + len)` overlaps ANY `MUNMAP` or quarantined entry's page-rounded footprint in ANY TC, OR overlaps any `LIVE`/`REVOKED_UNMAP_FAILED` entry on the same TC.
      - When `unmap_mode == 1`: if `EXT_BYTES_REG_VA_RESERVED` is set, consumes the caller's pre-reserved `va_charged` (and leaves it reserved on failure so the caller releases it only after `munmap == 0` or quarantines it on `munmap != 0`); otherwise reserves `va_charged` against `rt_ext_bytes_va_cap` (`rt_ext_bytes_va_reserved + va_charged <= rt_ext_bytes_va_cap`, returning `EXT_BYTES_ERR_VA_CAP` if exceeded and rolling back if any later step fails before publication).
      - Inserts `(TC.owner_id, slot_idx, foot_lo, foot_hi, unmap_mode)` into the process-wide active-footprint table before publishing the slot.
    - **Lazy `owner_id` and table allocation**: if `TC+73728` (`ext-bytes-owner-id`) is `0`, assigns a unique nonzero 64-bit `owner_id` from process-global atomic counter `rt_ext_bytes_next_owner_id` (failing closed permanently with `EXT_BYTES_ERR_OWNER_EXHAUSTED` at `UINT64_MAX`, never wrapping). Lazily allocates `TC+73736` (`ext-bytes-tab-ptr`, initial 64 slots = 4 KiB via `rt_pal_mmap_anon_raw`, doubling up to `EXT_BYTES_THREAD_MAX_SLOTS = 4096` slots = 256 KiB).
    - **Process-global monotonic 48-bit generation**: allocates a fresh generation `gen` from process-global atomic counter `rt_ext_bytes_next_gen` (statically initialized in `.data` to `1`, mirroring R1's `rt_ffi_handle_next_gen` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:1217-1219`)), failing closed permanently with `EXT_BYTES_ERR_GEN_EXHAUSTED` at `2^48 - 1` (never wraps). Because every registration across the entire process receives a globally unique `gen`, a stale C token retained across `detach` + `reattach` on the same OS thread can **never** match a new registration.
    - Claims a `FREE` slot, writes `base_ptr`, `map_len`, `pin_count = 1`, `owner_tag`, `unmap_mode`, `va_charged`, `state_gen = (gen << 8) | 1`, increments `TC.ext_bytes_live_cnt`, and returns canonical `slot_tok = (gen << 12) | slot_idx > 0` (or negative error code `EXT_BYTES_ERR_*`).
  - `int32_t alien_ext_bytes_pin(int64_t slot_tok)` / `int32_t alien_ext_bytes_unpin(int64_t slot_tok)`:
    - Reject `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`. Validate canonical `slot_tok` against `tc`'s own table (`slot_idx < cap`, `state_gen == (gen << 8) | 1`). Checked `pin_count` arithmetic rejects overflow at `UINT64_MAX` and underflow at `0`.
  - `int32_t alien_ext_bytes_revoke(int64_t slot_tok)`:
    - Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, or `TC.ffi_depth != 0` (`EXT_BYTES_ERR_ACTIVE_FRAME`).
    - Validates canonical `slot_tok` in `tc`'s own table:
      - If `state == 1` (`LIVE`): requires `pin_count == 0` (`EXT_BYTES_ERR_PINNED` otherwise) and transitions `state_gen` to `REVOKED` (`(gen << 8) | 2`, immediately making all descriptors unreadable).
      - If `state == 3` (`REVOKED_UNMAP_FAILED`, matching `gen`): retries the unmap transition directly.
      - Otherwise returns `EXT_BYTES_ERR_INVALID_SLOT`.
    - If `unmap_mode == 1`, calls fixed non-reentrant `rc = rt_pal_munmap_raw(base_ptr, map_len)` ([`src/xa_air_rt_pal.aln`](../src/xa_air_rt_pal.aln) (`:315-324`)):
      - **On `rc == 0` (or `unmap_mode == 0`)**: under `rt_ext_bytes_va_lock`, removes the slot's entry from the process-wide active-footprint table and refunds `va_charged` from `rt_ext_bytes_va_reserved`; then transitions `state_gen` to `FREE` (`(gen << 8) | 0`), clears `base_ptr`/`map_len`/`unmap_mode`/`owner_tag`/`va_charged`, decrements `TC.ext_bytes_live_cnt`, and returns `0`.
      - **On `rc != 0` (PAL `munmap` failed)**: transitions `state_gen` to `REVOKED_UNMAP_FAILED` (`(gen << 8) | 3`). The slot remains **unreadable** (`state != 1`), keeps `base_ptr`/`map_len`/`va_charged`/`owner_tag`/`gen` intact, does **not** refund `va_charged`, keeps its entry in the process-wide active-footprint table, does **not** return the slot to `FREE`, does **not** decrement `TC.ext_bytes_live_cnt` (so `detach` stays busy and cross-TC overlap checks keep protecting the range), and returns `EXT_BYTES_ERR_UNMAP_FAILED`. Callers MUST NOT `unlinkat` or release storage-reserve credit for a segment whose revoke returned `EXT_BYTES_ERR_UNMAP_FAILED`; during normal checkpoint operation they retain `(slot_tok, file_name)` and may retry `alien_ext_bytes_revoke(slot_tok)` on the DB thread.
  - `int32_t alien_ext_bytes_force_revoke_tag(uint64_t owner_tag, uint32_t flags)`:
    - Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, `TC.ffi_depth != 0` (`EXT_BYTES_ERR_ACTIVE_FRAME`), or unknown `flags` (`0` = retryable, `EXT_BYTES_REVOKE_QUARANTINE = 1` = terminal fail-closed quarantine on failed `munmap`).
    - Attempts revocation on every `LIVE` or `REVOKED_UNMAP_FAILED` slot in `tc`'s table matching `owner_tag` regardless of leftover `pin_count`, running the exact `LIVE -> REVOKED -> (optional rt_pal_munmap_raw) -> FREE | REVOKED_UNMAP_FAILED` sequence. When `flags == EXT_BYTES_REVOKE_QUARANTINE` and `rt_pal_munmap_raw != 0`, moves the failed slot's `(foot_lo, foot_hi, va_charged)` into a permanent process-wide quarantine record under `rt_ext_bytes_va_lock` (keeping `va_charged` permanently charged and `[foot_lo, foot_hi)` permanently in the cross-TC overlap table), then frees the TC slot and decrements `TC.ext_bytes_live_cnt` so terminal teardown/detach can complete without losing accounting or overlap protection. Returns `0` iff every matching slot unmapped cleanly; otherwise returns `EXT_BYTES_ERR_UNMAP_FAILED`.
  - `int32_t alien_ext_bytes_force_revoke_thread(uint32_t flags)`:
    - Rejects `tc == 0`, `non-main == 2`, `TC+122888 != 0`, `TC+70072 != 0`, `TC.ffi_depth != 0` (`EXT_BYTES_ERR_ACTIVE_FRAME`), or unknown `flags` (`0` or `EXT_BYTES_REVOKE_QUARANTINE = 1`).
    - Attempts revocation on every `LIVE` or `REVOKED_UNMAP_FAILED` slot in `tc`'s table regardless of `owner_tag` or `pin_count` (applying the same `EXT_BYTES_REVOKE_QUARANTINE` semantics on terminal paths), returning `0` iff all slots unmapped cleanly else `EXT_BYTES_ERR_UNMAP_FAILED`.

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

R2 therefore allocates the four contiguous 8-byte `ext-bytes` TC fields at **`TC+73728..73759`**, updates `rt_acr_madvise_pages` in [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:555`) to start at `(+ tc 73760)` specifically so the Phase-0 TC-offset overlap lint stays strictly disjoint, registers all four named slots in `xa-air-tc-slot-info-lo` ([`src/xa_air.aln`](../src/xa_air.aln) (`:685`)) and [`docs/AIR.md`](AIR.md), and adds a **Phase-0 TC-offset overlap lint** rejecting any overlapping raw `(+ tc N)` or named TC slot range:

- **`TC+73728` (`ext-bytes-owner-id`, `u64`)**: `0` at TC creation; lazily assigned a unique, never-reused 64-bit thread incarnation ID on the first `alien_ext_bytes_register` on this `TC` and **never cleared until `TC` teardown**. Serves as both the owner-first read check AND the **sticky single-load fast-path gate (`TC+73728 != 0`)** for `rt_ext_bytes_prescan_no_host` (section 3.3): threads that never registered pay 1 load (`0` walk), while stale/revoked host descriptors can never bypass pre-scan after `live_cnt` drops to `0`.
- **`TC+73736` (`ext-bytes-tab-ptr`, `u64`)**: pointer to this thread's private slot table (`0` until first `alien_ext_bytes_register`).
- **`TC+73744` (`ext-bytes-tab-cap`, `u64`)**: current capacity (`0`, or power of 2 in `64..4096`).
- **`TC+73752` (`ext-bytes-live-cnt`, `u64`)**: count of unreleased (`LIVE` + `REVOKED_UNMAP_FAILED`) slots currently owned by this `TC` (`0` at TC creation; used for the `rt_lib_thread_detach` busy check and teardown, NOT as the pre-scan gate).

TC lifecycle behavior for `TC+73728..73759`:

- **Initialization**: zero-filled by anonymous `mmap` (`rt_lib_alloc_tc_raw` / `rt_alloc_tc`).
- **ACR green-actor reuse**: green actors cannot register `ext-bytes` (`TC+122888 != 0`), so all four words remain `0`; `rt_acr_madvise_pages` starts at `(+ tc 73760)` to keep the Phase-0 TC-offset overlap lint strictly disjoint.
- **Teardown (`rt_lib_tc_free`)**: revokes and unmaps any residual `LIVE` or `REVOKED_UNMAP_FAILED` slots (calling fixed non-reentrant `rt_pal_munmap_raw` when `unmap_mode == 1`). On `rc == 0` (or `unmap_mode == 0`), under `rt_ext_bytes_va_lock`, removes the slot's entry from the process-wide active-footprint table and refunds `va_charged` from `rt_ext_bytes_va_reserved`. On `rc != 0`, moves `(foot_lo, foot_hi, va_charged)` into a **permanent process-wide quarantine record** under `rt_ext_bytes_va_lock` so `va_charged` stays permanently charged against `rt_ext_bytes_va_reserved` and `[foot_lo, foot_hi)` stays permanently recorded in the cross-TC overlap table for the life of the process. Only after every slot is either cleanly freed or permanently quarantined does `rt_lib_tc_free` unmap `ext-bytes-tab-ptr` and zero all four words before unmapping `tc`.

Each 64-byte slot in `TC.ext_bytes_tab_ptr` holds:

- `+0`: `state_gen` (`(gen << 8) | state`, `state in {0=FREE, 1=LIVE, 2=REVOKED, 3=REVOKED_UNMAP_FAILED}`, `gen` drawn from process-global `rt_ext_bytes_next_gen`).
- `+8`: `base_ptr` (`u64`).
- `+16`: `map_len` (`u64`).
- `+24`: `pin_count` (`u64`).
- `+32`: `owner_tag` (`u64`, database incarnation tag local to this thread).
- `+40`: `unmap_mode` (`u64`, `0 = EXT_BYTES_UNMAP_NONE`, `1 = EXT_BYTES_UNMAP_MUNMAP`).
- `+48`: `va_charged` (`u64`, page-rounded `align_up(map_len, os_page_size)` when `unmap_mode == 1`, `0` when `unmap_mode == 0`).
- `+56..+63`: zero padding to 64 bytes.

Because only the owning thread ever allocates, reads, updates, or frees `TC.ext_bytes_tab_ptr`:

- **Zero cross-thread table reads**: if any other thread holds a descriptor with `desc.owner_id != TC.owner_id`, the integer compare traps `ext-bytes: wrong-thread` immediately before any table memory is addressed (and on threads that never registered a mapping, `TC.owner_id == 0` while every host descriptor has `desc.owner_id >= 1`, so the check always fails closed).
- **Zero locks and zero atomics on reads and slot mutations**: no global spinlock, no AArch64 acquire/release publication race between `register` and `read`, and no possibility of thread B revoking thread A's `owner_tag`.
- **Per-thread capacity scales cleanly**: growing up to 4,096 slots per thread supports up to 9 full 448-segment databases simultaneously on one DB thread without any global table contention.

### 3.3 Pre-Scan Isolation, Revocation Epoch, and R1-Direct-Only Lifecycle (`adm_core.c`)

Four invariants make every read race-free, corruption-free, and leak-free by construction:

- **Invariant E1 (Deep Transitive Pre-Scan Gated on Sticky `TC.owner_id != 0`, Off-Heap Visited Set, Pre-Acquisition)**:
  - A shared runtime helper `rt_ext_bytes_prescan_no_host(root)` checks the sticky **`load(TC+73728) != 0` (`TC.ext_bytes_owner_id != 0`) FIRST** (one integer load; **zero cost** on every thread that has never registered a host mapping). Because `TC.ext_bytes_owner_id` is assigned lazily on first registration and never cleared until `TC` teardown, stale/revoked host-mapped descriptors (`sub == 64 && backing_val == nil`) can **never** bypass pre-scan after `TC.ext_bytes_live_cnt` drops back to `0`.
  - When `TC.ext_bytes_owner_id != 0`, `rt_ext_bytes_prescan_no_host` performs a cycle-safe, linear-time deep transitive walk of all mutable-heap objects reachable from `root` using an **off-heap worklist** (stack buffer growing into anonymous `mmap`, matching `rt_w1s_freeze_val` at [`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1815-1839,1925-1927`)) and an **off-heap visited hash set** (never mutating any heap object header!). It frees both off-heap buffers cleanly before returning or trapping if it encounters any host-mapped `ext-bytes` (`sub == 64 && backing_val == nil`), running **before any lock acquisition, resource allocation, forwarding write, copy, or scheduling decision**:
    - `rt_w1s_freeze_val` ([`src/xa_air_rt_w1_sys_gc_b.aln`](../src/xa_air_rt_w1_sys_gc_b.aln) (`:1940`)): runs `rt_ext_bytes_prescan_no_host(v)` **before** acquiring `rt_perm_lock` or writing ANY forwarding header `(or dst 1)`. Result: zero deadlock and **zero partial forwarding state** even on catchable `xa-try` traps for compound graphs like `(list 1 host-eb)` or stale revoked descriptors.
    - **Outer-entrypoint pre-scan before resource acquisition**:
      - `rt_w2p_encode_impl` ([`src/xa_air_rt_w2_par_lock.aln`](../src/xa_air_rt_w2_par_lock.aln) (`:1762-1783`)): runs `rt_ext_bytes_prescan_no_host` **before** allocating any wire message buffer (or returns an error status through the existing free path before trapping), so repeated caught rejections leak zero wire messages.
      - Actor `spawn` ([`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) (`:1248-1273,1340-1374`)): runs `rt_ext_bytes_prescan_no_host` on the closure/captures **before** allocating destination actor TC/heap (or returns an error status from `rt_w2p_copy_capture` through the existing cleanup/free path before trapping), so repeated caught rejections leak zero TCs or heaps.
      - **ACR wire send (`rt_acr_wire_encode`, [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:1002-1015`))**: runs `rt_ext_bytes_prescan_no_host` **before** calling `rt_acr_msg_alloc` (or propagates a non-trapping error status through the existing message-free path before trapping), so caught rejections leak zero ACR messages.
      - **ACR spawn ([`src/xa_acr_runtime.aln`](../src/xa_acr_runtime.aln) (`:1805-1858,1531-1560`))**: runs `rt_ext_bytes_prescan_no_host` **before** acquiring spawn resources (actor region, TC, `rt_acr_desc_alloc`, `rt_acr_copy_capture`), or propagates a non-trapping error status (`cap_b < 0`) through the existing cleanup path at `:1543-1560` before trapping, so caught rejections leak zero ACR actors, regions, or TCs.
      - **Isolated sandbox request ([`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) (`:1179-1186`))**: runs `rt_ext_bytes_prescan_no_host` **before** `mmap`ping `ipc_buf` (`4,198,400` B), or returns a non-trapping error status from `rt_w2s_iso_encode_into` so the existing `munmap(ipc_buf, 4198400)` cleanup runs before returning/trapping, so caught rejections leak zero IPC buffers.
      - `rt_w2p_xf_val` ([`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln) (`:391-405` and nested inline child fast path `:478-517` reached via `src/xa_air_rt_w2_par_pool.aln:1013-1024`)), `rt_w2p_copy_capture` (`src/xa_air_rt_w2_par.aln:988-1027`), `rt_w2p_enc_val` (`src/xa_air_rt_w2_par_lock.aln:1603-1735`), `rt_w2s_iso_enc_val` ([`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) (`:273-377`)), `rt_w2s_jev_rec` ([`src/xa_air_rt_w2_sb_iso.aln`](../src/xa_air_rt_w2_sb_iso.aln) (`:1220-1240`)), and ACR capture copier ([`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:2735-2755`)): run `rt_ext_bytes_prescan_no_host` before copying or encoding any graph (and route kind `64` through the slow path on both root and nested `<= 64 B` fast paths so heap-backed `ext-bytes` relocates `+8` cleanly).
    - **Stock AND ACR parallel entrypoints**: BOTH the stock pool entrypoints (`rt_b_par_run`, `rt_b_pmap`, `rt_b_pmap_vec`, `rt_b_pfold`, `rt_b_future` in [`src/xa_air_rt_w2_par_pool.aln`](../src/xa_air_rt_w2_par_pool.aln) (`:1978-1985,2050-2060,2123-2126,2307-2349`)) AND the ACR parallel entrypoints (`rt_acr_future`, `rt_acr_pmap_vec`, `rt_acr_pmap`, `rt_acr_pfold`, `rt_acr_par_run` in [`src/xa_acr_par.aln`](../src/xa_acr_par.aln) (`:346,484,550,599-671,700-710,817`)) run `rt_ext_bytes_prescan_no_host` on **every task root** (all closures, input collections, AND `pfold`'s separate `init` argument) **before** selecting small-input inline vs worker-dispatch execution. Result: 100% deterministic rejection across serial, pool, and ACR schedules for both live and stale host-mapped views at zero cost on threads that never registered a mapping.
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
    - On **open failure** at any step before commit: `adm_core.c` immediately calls `alien_ext_bytes_force_revoke_tag(db_incarnation_tag, EXT_BYTES_REVOKE_QUARANTINE)` on the DB thread (`TC.ffi_depth == 0`) before releasing the edition lock. On `0`, every segment is unmapped and its VA reservation refunded. On `EXT_BYTES_ERR_UNMAP_FAILED`, each failed slot's `(foot_lo, foot_hi, va_charged)` is moved into permanent process-wide quarantine under `rt_ext_bytes_va_lock` (never refunding `va_charged`, keeping `[foot_lo, foot_hi)` permanently in the cross-TC overlap table, and freeing the TC slot); `adm_core.c` does **not** `unlinkat` any quarantined file or credit storage reserve and returns `ADM_ERR_UNMAP_FAILED`.
    - On **checkpoint obsolescence (`eligible-for-release` fence)**: durable manifest publication alone is NOT a release fence for old segment backings because `engine-pub-snap`, `engine-dur-snap`, `engine-staged-head-snap`, **all snapshots queued in `engine-staged` and `engine-pub-unflushed`** ([`lib/db_mobile/engine.aln`](../lib/db_mobile/engine.aln) (`:143-159,848-855,951-984,1337-1342`)), live `SearchIndex` views, and retained user snapshots may still reference old `RowSegView` / `SearchSegView` backings ([`lib/db_mobile/engine.aln`](../lib/db_mobile/engine.aln) (`:120-133,1315-1342`)). Instead, the engine returns an explicit **`eligible-for-release`** segment-name list ONLY after ALL THREE hold: (a) `engine-pub-snap`, `engine-dur-snap`, `engine-staged-head-snap`, and live `SearchIndex` views have been rebased onto the new checkpoint's backings, (b) `engine-staged` and `engine-pub-unflushed` have been drained or rebased so no later append or flush acknowledgement can ever reinstate a snapshot referencing a revoked backing, AND (c) zero retained user snapshots or live subscriptions pin any segment in the old layout. (Row checkpoints at [`lib/db_mobile/step_core.aln`](../lib/db_mobile/step_core.aln) (`:617-655`) leave retained `ADMF`/`ADMD` search segments untouched and do not emit them in `eligible-for-release`; see section 6.3.) `adm_core.c` calls `alien_ext_bytes_unpin` + `alien_ext_bytes_revoke` (`TC.ffi_depth == 0`) **strictly on names reported in `eligible-for-release`**, and calls `unlinkat` + storage-reserve deletion credit **strictly when `alien_ext_bytes_revoke` returns `0`**. If `revoke` returns `EXT_BYTES_ERR_UNMAP_FAILED` on normal checkpoint retry, the slot remains `REVOKED_UNMAP_FAILED` in the DB thread's table, `adm_core.c` retains the `(slot_tok, file_name)` entry, skips `unlinkat` and storage-reserve credit, and may retry `alien_ext_bytes_revoke(slot_tok)` on the DB thread. Segments still pinned by retained user snapshots stay mapped and un-unlinked until the last pinning snapshot closes and the engine emits them in `eligible-for-release`.
    - On **close or contained trap (terminal paths)**: `adm_core.c` immediately calls `alien_ext_bytes_force_revoke_tag(db_incarnation_tag, EXT_BYTES_REVOKE_QUARANTINE)` on the DB thread (`TC.ffi_depth == 0`), strictly before releasing the edition lock or calling `alien_lib_thread_detach()`. On `EXT_BYTES_ERR_UNMAP_FAILED`, the runtime moves each failed slot's `(foot_lo, foot_hi, va_charged)` into permanent process-wide quarantine under `rt_ext_bytes_va_lock` (keeping `va_charged` permanently charged and `[foot_lo, foot_hi)` permanently in the cross-TC overlap table, while freeing the TC slot so detach/close cannot deadlock), and `adm_core.c` skips `unlinkat` and storage-reserve credit (returning `ADM_ERR_UNMAP_FAILED` on close, or recording quarantine on trap-drain, matching [`ext/db_mobile/core/adm_core.c`](../ext/db_mobile/core/adm_core.c) (`:595-605,1562-1571,2560-2588`)).
  - **Detach busy check**: `rt_lib_thread_detach` ([`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:555-562`)) returns `-1` (busy) if `TC+73752 != 0` (`ext-bytes-live-cnt != 0`, covering both `LIVE` and non-quarantined `REVOKED_UNMAP_FAILED` slots), matching R1 handles (`TC+73696` / `TC+73704`).
  - **Implicit pthread-exit defense in depth**: `rt_lib_tc_free(tc)` ([`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) (`:216-264`), called by `rt_lib_tc_destroy` pthread-key destructor) revokes and unmaps any residual `LIVE` or `REVOKED_UNMAP_FAILED` slots in `tc->ext_bytes_tab_ptr` via fixed non-reentrant `rt_pal_munmap_raw` (when `unmap_mode == 1`). On `rc == 0` (or `unmap_mode == 0`), it removes the footprint entry and refunds `va_charged` under `rt_ext_bytes_va_lock`; on `rc != 0`, it moves `(foot_lo, foot_hi, va_charged)` into permanent process-wide quarantine under `rt_ext_bytes_va_lock` so the dying TC's slot table can be safely unmapped without losing either the permanent VA charge or cross-TC overlap exclusion. It then unmaps `tc->ext_bytes_tab_ptr` and zeroes `TC+73728..73759` **before** freeing `tc`'s heaps or unmapping `tc`.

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
  10. [`src/xa_air_rt_w2_par.aln`](../src/xa_air_rt_w2_par.aln) (`:988-1027,1248-1273,1340-1374`) (`rt_w2p_copy_capture` and actor `spawn`): run `rt_ext_bytes_prescan_no_host` BEFORE allocating destination actor TC/heap (or return an error status through the existing cleanup/free path before trapping) so caught rejections leak zero TCs; trace and relocate `+8` for heap-backed `ext-bytes`.
  11. [`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln) (`:54-63`) (`rt_w2p_xf_fields`), `:391-405` (`rt_w2p_xf_val` root `<= 64 B` fast path), `:478-517` (`rt_w2p_xf_pack_loop` nested inline child `<= 64 B` fast path, reached by the pool path at [`src/xa_air_rt_w2_par_pool.aln`](../src/xa_air_rt_w2_par_pool.aln) (`:1013-1024`)), and `:923` (unpack): pre-scan rejects host-mapped `ext-bytes` before packing; both root and nested `<= 64 B` fast paths route kind `64` to the pointer-tracing path so heap-backed `ext-bytes` relocates `+8` cleanly.
  12. [`src/xa_air_rt_w2_par_lock.aln`](../src/xa_air_rt_w2_par_lock.aln) (`:1603-1735,1762-1783`) (`rt_w2p_enc_val` and `rt_w2p_encode_impl`, remote wire encode): run `rt_ext_bytes_prescan_no_host` BEFORE allocating the wire message buffer (or return an error status through the existing free path before trapping) so caught rejections leak zero wire messages; encode or reject heap-backed `ext-bytes` cleanly.
  13. [`src/xa_air_rt_w2_sb.aln`](../src/xa_air_rt_w2_sb.aln) (`:273-377,1179-1186`) (`rt_w2s_iso_enc_val` and outer isolated sandbox request): run `rt_ext_bytes_prescan_no_host` BEFORE `mmap`ping `ipc_buf` (`:1179-1186`) (or return a non-trapping failure from `rt_w2s_iso_encode_into` so the existing `munmap(ipc_buf, 4198400)` cleanup runs before trapping); handle heap-backed `ext-bytes`.
  14. [`src/xa_air_rt_w2_sb_iso.aln`](../src/xa_air_rt_w2_sb_iso.aln) (`:1220-1240`) (`rt_w2s_jev_rec` / `rt_jit_evacuate_val`): pre-scan rejects host-mapped `ext-bytes`; evacuate heap-backed `ext-bytes` via `rt_w2s_jev_tagbox1`.
  15. [`src/xa_acr_runtime_core.aln`](../src/xa_acr_runtime_core.aln) (`:1002-1015,2735-2755`) (`rt_acr_wire_encode` and ACR capture copier) and [`src/xa_acr_runtime.aln`](../src/xa_acr_runtime.aln) (`:1531-1560,1805-1858`) (ACR spawn): run `rt_ext_bytes_prescan_no_host` BEFORE calling `rt_acr_msg_alloc` (`rt_acr_wire_encode`) and BEFORE acquiring spawn resources in ACR spawn (or propagate a non-trapping error status through each existing cleanup/free path before trapping); trace `+8` for heap-backed `ext-bytes`.
  16. [`src/xa_acr_par.aln`](../src/xa_acr_par.aln) (`:346,484,550,599-671,700-710,817`) (`rt_acr_future`, `rt_acr_pmap_vec`, `rt_acr_pmap`, `rt_acr_pfold`, `rt_acr_par_run`): run `rt_ext_bytes_prescan_no_host` on closures, collections, AND `pfold`'s `init` BEFORE the small-input inline vs worker-dispatch split.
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
  - Three statically initialized 8-byte `.data` globals (`rt_ext_bytes_next_owner_id = 1`, `rt_ext_bytes_next_gen = 1`, and `rt_ext_bytes_va_cap = 536870912` (`512 MiB`)) and `.bss` globals (`rt_ext_bytes_va_reserved = 0`, `rt_ext_bytes_va_lock = 0`, and process-wide footprint/quarantine table metadata) are emitted alongside `rt_mmap_tab` in [`src/xa_comp_mod_mir.aln`](../src/xa_comp_mod_mir.aln) (`:1576`). Because `rt_ext_bytes_va_cap` is initialized statically in `.data` to `512 MiB`, `0` is never overloaded as "uninitialized" and unambiguously means `mmap` disabled via `alien_ext_bytes_set_va_cap(0)`. No static global slot table is emitted.
  - Unaligned little-endian `i16`/`i32`/`i64` loads execute in one instruction.
  - Runtime leaves compile into `src/xa_air_rt_x64_tmpl_data.aln` and `src/xa_air_rt_x64_tmpl_pal.aln` via `make templates`.
- **AArch64 (Linux, Android, iOS, macOS)**:
  - Identical static `.data` globals (`rt_ext_bytes_next_owner_id = 1`, `rt_ext_bytes_next_gen = 1`, `rt_ext_bytes_va_cap = 536870912`) and `.bss` globals (`rt_ext_bytes_va_reserved`, `rt_ext_bytes_va_lock`, process-wide footprint/quarantine metadata) are emitted in [`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:305`), guaranteeing identical `va_cap = 0` semantics across x86-64 and AArch64.
  - Unaligned little-endian `ldrh`/`ldr w`/`ldr x` are architectural on ARMv8-A normal memory (`PROT_READ` mappings).
  - Tag-folded descriptor offsets (`+3`, `+11`, `+19`, `+27`, `+35`) fit within AArch64's signed 9-bit `ldur` range (`-256..+255`).
  - `rt_crc32c_raw` uses the existing AArch64 hardware CRC32 path ([`src/xa_be_a64_prog_a.aln`](../src/xa_be_a64_prog_a.aln) (`:193-205,2746-2786`)) with portable `rt_crc32c_sw` fallback.
- **`wasm32` (`wasm32-unknown-unknown`, `wasm32-wasi`)**:
  - **Literally `0 B` delta when unused**: BOTH the dedicated `ext-bytes` leaves AND all kind-64 arms in shared Wasm32 runtime routines (`rt_val_hash`, `rt_type_name`, `rt_print`, `rt_wasm_retguard` at [`src/xa_be_wasm.aln`](../src/xa_be_wasm.aln) (`:429-459`), and Wasm32 GC/arena/remset scanners `rt_w1s_arena_evac_val`, `rt_w1s_evac_slots`, `rt_w1s_remset_ptr_obj_p`, `rt_w1s_gc_scan_obj_2gen`, `rt_w1s_gc_scan_obj_minor`) are gated behind `"has-ext-bytes"` in [`src/xa_be_wasm_vec.aln`](../src/xa_be_wasm_vec.aln) (`:653`), [`src/xa_be_wasm_diet.aln`](../src/xa_be_wasm_diet.aln) (`:582-624,863,966`), and [`src/xa_be_wasm.aln`](../src/xa_be_wasm.aln) (and copying-loop bitmask constants are specialized on `"has-ext-bytes"` with zero extra branches). A non-`ext-bytes` Wasm32 program exercising hashing, printing, allocation/GC, and guarded tail calls emits literally **`0 B`** stripped raw and gzip delta (ratcheted in Wave R2-1).
  - Host-table code and `rt_ext_bytes_{next_owner_id,next_gen,va_reserved,va_cap}` are never emitted on `wasm32`.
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
4. **Reserve page-rounded VA BEFORE calling `mmap`**: compute `va_charged = align_up(st.st_size, os_page_size)` and call `alien_ext_bytes_va_reserve(va_charged)` against the single-owner runtime VA cap (`rt_ext_bytes_va_reserved` / `rt_ext_bytes_va_cap`, statically initialized in `.data` to `536870912` (`512 MiB`) on 64-bit native, configured via `alien_ext_bytes_set_va_cap` where `0` unambiguously disables `mmap`; disabled on 32-bit targets or when `mmap_enabled = false`). If `alien_ext_bytes_va_reserve` returns `EXT_BYTES_ERR_VA_CAP`, close `fd`, release the transient FD slot, and fall back to chunked `pread` without ever calling `mmap` (so concurrent opens can never exceed `rt_ext_bytes_va_cap`). `adm_store_posix.c` never maintains a parallel C VA counter.
5. **Map and close FD immediately**:
   - `base = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0)`.
   - `close(fd)` immediately (regardless of `mmap` success or failure) and release the transient FD slot. Mapped segments retain **0 file descriptors** against the 23-fd budget.
   - If `mmap` fails (`MAP_FAILED`), call `alien_ext_bytes_va_release(va_charged)` and fall back to chunked `pread`.
   - `madvise(base, st.st_size, MADV_RANDOM)` for `ADRS v2` row segments and `MADV_NORMAL` for `ADMF v1` search segments.
6. **Register on the DB thread (consuming pre-reserved VA + alignment + cross-TC footprint overlap check)**: call `alien_ext_bytes_register(base, (size_t)st.st_size, db_incarnation_tag, EXT_BYTES_UNMAP_MUNMAP, EXT_BYTES_REG_VA_RESERVED)` on the owning DB thread. Inside `register`, the runtime verifies page alignment, checks page-rounded release-footprint overlap against all `LIVE`, `REVOKED_UNMAP_FAILED`, and permanently quarantined entries across ALL TCs under `rt_ext_bytes_va_lock`, consumes the pre-reserved `va_charged` ownership, and publishes the slot; `adm_core.c` records `slot_tok` in the handle's mapping list.
7. **Complete cleanup or permanent quarantine on rejected registration**: if `alien_ext_bytes_register` fails (for example `EXT_BYTES_ERR_OVERLAP`, `EXT_BYTES_ERR_ALIGN`, or slot/gen exhaustion), `register` leaves the pre-reserved `va_charged` intact because `base` is still mapped. `adm_core.c` calls `rc = munmap(base, st.st_size)`:
   - on `rc == 0`: calls `alien_ext_bytes_va_release(va_charged)` to refund the pre-reserved VA;
   - on `rc != 0`: calls `alien_ext_bytes_quarantine_raw(base, va_charged)` so `(base, base + va_charged, va_charged)` stays permanently charged against `rt_ext_bytes_va_reserved` and permanently recorded in the cross-TC overlap table for the life of the process.
8. **Single backing-aware admission ledger, separate plaintext vs sealed ceilings, and honest chunked fallback**:
   - **Separate on-disk file ceilings**:
     - Plaintext `ADMS v1`: `ADMS_MAX_FILE_BYTES = 67,108,948` bytes (`84 + 64 MiB`).
     - Sealed `ADME v1`: `ADME-MAX-SEG-BYTES = 67,371,192` bytes (`67,108,948` B plaintext + up to `262,244` B ADME header/chunk-tag overhead in [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) (`:95-118`)). Sealed files NEVER take the `mmap` host-register path; they stream through bounded chunked transfer and 64 KiB chunk decryption.
   - **Mapped path (separate heap-resident vs logical bytes)**: charges page-rounded VA (`va_charged`) against `rt_ext_bytes_va_cap` AND charges only heap-resident descriptor + parsed header metadata (`row-seg-heap-bytes`) against `manifest-heap-budget` while keeping full logical row bytes (`row-seg-logical-bytes`) separate for checkpoint and compaction size estimates in [`lib/db_mobile/engine.aln`](../lib/db_mobile/engine.aln) (`:305-311,336-351,1644-1667,1719-1726`) and [`lib/db_mobile/row_seg_view.aln`](../lib/db_mobile/row_seg_view.aln) (`:209-221`).
   - **Unified bounded chunked heap fallback (R1 direct, legacy native `adm_serve_loop`, AND Web)**: when `mmap_enabled = false`, `mmap` returns `ENOMEM`/`EINVAL`, `va_reserve` returns `EXT_BYTES_ERR_VA_CAP`, `register` returns table full, the file is sealed `ADME v1`, legacy `adm_serve_loop` is used, or running on `wasm32` / Web:
     - Legal plaintext files up to `ADMS_MAX_FILE_BYTES` (`67,108,948` B) and sealed files up to `ADME-MAX-SEG-BYTES` (`67,371,192` B) are streamed in fixed `<= 1 MiB` chunks via `adm_load_chunk_r1` (R1 direct native) or **`OP-LOAD-CHUNK`** (used by BOTH Web AND legacy native `adm_serve_loop`, removing the 16 MiB `OP-LOAD` rejection at [`ext/db_mobile/core/adm_core.c`](../ext/db_mobile/core/adm_core.c) (`:1383-1413`)).
     - **Bounded Web OPFS reads**: [`ext/db_mobile/web/opfs_adapter.mjs`](../ext/db_mobile/web/opfs_adapter.mjs) (`:735-765`) and [`ext/db_mobile/web/worker.mjs`](../ext/db_mobile/web/worker.mjs) (`:884-894`) read `<= 1 MiB` slices directly via `syncHandle.read(buf, {at: off})` before each `OP-LOAD-CHUNK` instead of allocating a whole-file `Uint8Array`, keeping Web host staging bounded to `<= 1 MiB` (no 3rd whole-file copy).
     - **Honest fallback peak reservation (plaintext vs sealed)**:
       - Plaintext chunked fallback reserves **`2 * file_size + chunk_size`** against `manifest-heap-budget` (accounting for the `<= 1 MiB` transfer chunk, the `!strbuf` accumulation buffer, AND the copying finalization at [`src/xa_air_rt_w1_data_bytes.aln`](../src/xa_air_rt_w1_data_bytes.aln) (`:1308-1323`) / [`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln) (`:2168-2220`)), then releases `file_size + chunk_size` once finalized and retains `file_size`.
       - Sealed `ADME v1` chunked recovery ([`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) (`:1114-1126,1135-1155`)) holds the assembled ciphertext string live while decrypting into a plaintext `!strbuf` whose copying finish ([`src/xa_air_rt_w1_data_bytes.aln`](../src/xa_air_rt_w1_data_bytes.aln) (`:1308-1323`)) can leave the ciphertext string, plaintext `!strbuf`, and final plaintext string live simultaneously. Sealed recovery therefore reserves **`3 * file_size + chunk_size`** against `manifest-heap-budget`, then releases `2 * file_size + chunk_size` once decrypted and retains the plaintext `file_size`.
   - If neither VA nor `manifest-heap-budget` can admit the segment, open revokes all already-registered mappings on the handle (using `EXT_BYTES_REVOKE_QUARANTINE` if any unmap fails) and returns typed `ADM_ERR_CAPACITY_EXCEEDED` (or `ADM_ERR_UNMAP_FAILED` if cleanup unmap failed) without mutating, publishing, or deleting any files.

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
  - On `mmap_enabled = false`, VA/slot cap fallback, sealed `ADME v1`, legacy `adm_serve_loop`, or `wasm32` / Web: legal plaintext segments up to `ADMS_MAX_FILE_BYTES = 67,108,948` B (reserving `2 * file_size + chunk_size` peak against `manifest-heap-budget`) and legal sealed `ADME v1` segments up to `ADME-MAX-SEG-BYTES = 67,371,192` B (reserving `3 * file_size + chunk_size` peak against `manifest-heap-budget` to cover the assembled ciphertext string + plaintext `!strbuf` + copying finalization in `seal.aln:1114-1155` / `xa_air_rt_w1_data_bytes.aln:1308-1323`) are streamed in `<= 1 MiB` chunks (`adm_load_chunk_r1` on R1 direct native, and **`OP-LOAD-CHUNK`** defined in `step_open.aln` / `step_codec.aln` for BOTH Web AND legacy native `adm_serve_loop`), assembled into a single `str` bounded by `expected_length`, and wrapped via `(ext-bytes-from-str bs)` into `loaded-segs`, avoiding the `16 MiB` `OP-LOAD` message cap.

### 6.3 In-Place Zero-Copy `ADMS v1` Verification, View Decoding, and Paired `ADMF` + `ADMD` Production Search Recovery

- **Exact three-way `ADMS v1` verification in `recover.aln` (`verify-one-seg`, [`lib/db_mobile/recover.aln`](../lib/db_mobile/recover.aln) (`:368-395`)) and `segment.aln` (`adms-decode-ext`)**:
  - Before replay or publication, verify ALL THREE invariants directly in place over the `ext-bytes` (allocating **0 bytes** of segment data in the GC heap):
    1. **Header-derived exact length**: `header_payload_len + 84 == (ext-bytes-len raw)` (and `== (sg/segentry-length se)`).
    2. **Stored 4-byte trailer match**: `computed_crc = (ext-bytes-crc32c 0 raw 0 (- n 4)) == (ext-bytes-u32-at raw (- n 4))` (catching trailer-only bit flips even when payload and manifest CRC match!).
    3. **Manifest binding**: `computed_crc == (sg/segentry-crc32c se)`.
  - Any mismatch fails open with `RecSegmentCorrupt` before replay or publication.
  - `adms-decode-ext` returns a zero-copy payload view via `(ext-bytes-slice raw 80 (- n 84))` instead of `(sub raw 80 (- n 4))`.
- **Complete segment consumer migration**:
  - Migrate all segment-byte consumers to `ext-bytes`: `lib/db_mobile/{segment,recover,step_open,step_state,step_search,step_local,engine,row_seg_view,search,search_seg,search_view,sync_persist,seal,sim}.aln`.
  - `step_local.aln` (`local-on-reconstruct` at `:675`) updates its `smap` callback signature to `(map str ext-bytes)`, and `sim.aln` (`:163-265,629-714`) wraps its `fmap` entries via `ext-bytes-from-str`.
  - `RowSegView` (`row_seg_view.aln`) and `SearchSegView` (`search_seg.aln` / `search_view.aln`) store `ext-bytes` instead of `str`, read all headers, PKs, offsets, term blocks, postings, and pref12 tables via `ext-bytes-*` leaves, and retain **100% of existing P5 global PK monotonicity (`scan-pks-strict-asc`), offset monotonicity (`scan-offs-mono`), and ADMF cross-section consistency checks** on open.
  - `engine.aln` (`eng-load-row-segment`, `finish-load-row-seg`, `check-and-build-heap`) uses `ext-bytes`, separates `row-seg-heap-bytes` (for `manifest-heap-budget`) from `row-seg-logical-bytes` (for checkpoint/compaction estimates), and emits `eligible-for-release` segment names only after rebasing `engine-pub-snap`, `engine-dur-snap`, `engine-staged-head-snap`, and `SearchIndex` onto the new checkpoint, draining or rebasing all queued snapshots in `engine-staged` and `engine-pub-unflushed` (`engine.aln:143-159,848-855,951-984,1337-1342`), and confirming zero retained user snapshots pin the old layout (Invariant E4).
  - `sync_persist.aln` (`:450`) and `seal.aln` (`:1194`) read segment payloads through `ext-bytes` (with sealed `ADME v1` staying heap-backed via `ext-bytes-from-str`).
- **Paired `ADMF` + `ADMD` production search recovery hook (`step_open.aln` / `step_search.aln` / `search.aln` / `search_seg.aln`)**:
  - **Authoritative `SearchDef` binding**: because `ADMF v1` headers ([`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln) (`:628-651`)) store `tid`, `def-version`, `nfields`, and flags rather than field column selections, field weights, or static rank column/direction, the authoritative `SearchDef` is supplied by the application's table/search registration schema at open ([`lib/db_mobile/step_search.aln`](../lib/db_mobile/step_search.aln) (`:88-123`)). During `OP-OPEN-END` ([`lib/db_mobile/step_open.aln`](../lib/db_mobile/step_open.aln) (`:526-528,636-638`)), the search profile recovery hook strictly binds that supplied `SearchDef` against BOTH the manifest's `StructEntry.def-version` ([`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln) (`:81`)) AND each persisted `ADMF v1` header's `tid`, `def-version`, and `nfields` before passing it into `search-index-reopen-ext` ([`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln) (`:1985-1993`)). Any missing `SearchDef` or version/field-count mismatch fails closed with `schema-mismatch` / `index-unavailable` (never synthesizing a default/unweighted `SearchDef` from `ADMF` alone).
  - During `OP-OPEN-END`, the search profile recovery hook in `step_search.aln` dispatches each search segment in `loaded-segs` **by `seg_kind`**:
    1. **`SEG-KIND-SEARCH` (`ADMF v1`)**: decoded via strict `search-seg-unwrap-adms-ext` -> `search-seg-open-view-ext` (validating outer `ADMS v1` envelope, inner `ADMF v1` cross-section structure, and `tid` / `def-version` / `nfields` match against the bound `SearchDef`; any invalid inner structure fails open!).
    2. **`SEG-KIND-SEARCH-DEL` (`ADMD v1`)**: decoded via strict `search-del-unwrap-adms-ext` -> `search-del-decode-ext` ([`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln) (`:1921-1941`)), then paired with its verified `SearchSegView` by reusing the existing **`search-seg-attach-del`** ([`lib/db_mobile/search_seg.aln`](../lib/db_mobile/search_seg.aln) (`:1720-1731`)) to produce a `SearchSegAttached` (reusing its `tid`, `def-version`, `seg-id`, `doc-count`, and per-term posting-adjustment validation instead of duplicating pairing logic).
  - **Extended `SearchSeg` representation (preserving `SegMat` and `SegCompact`)**: extend the `SearchSeg` ADT at [`lib/db_mobile/search.aln`](../lib/db_mobile/search.aln) (`:104-107`) (`(data SearchSeg (SegMat ...) (SegCompact ...))`, alongside `struct SearchIndex` at `:219-222`) with `(SegMapped (att SearchSegAttached))`, reusing `SearchSegAttached` from `search-seg-attach-del`.
  - **Replay and production query execution**: post-checkpoint `ADML` replay tokenizes replayed rows using the bound authoritative `SearchDef` ([`lib/db_mobile/search.aln`](../lib/db_mobile/search.aln) (`:703-712`)), updates tombstones on `SegMapped` entries (for deletes/updates of docs in mapped segments), and inserts new/updated documents into `SearchIndex.delta` (`SearchDelta`), matching eager segments. Production search queries ([`lib/db_mobile/step_search.aln`](../lib/db_mobile/step_search.aln) (`:282-308`), reading `searchstate-indexes`) read `SegMapped` entries directly via `ext-bytes-*` leaves while honoring both `ADMD` and replay tombstones and the bound `SearchDef` weights/static-rank spec, with zero heap copy of posting lists.
  - **Row checkpoint vs search-maintenance release lifecycle**: row checkpoints ([`lib/db_mobile/step_core.aln`](../lib/db_mobile/step_core.aln) (`:617-655`)) emit new row segments (and optional register segments) while leaving retained `ADMF`/`ADMD` search segments untouched and **never** adding them to `eligible-for-release`. Mapped search segments enter `eligible-for-release` **only** after a search-maintenance flush/merge/re-index checkpoint ([`lib/db_mobile/step_search.aln`](../lib/db_mobile/step_search.aln) (`:184-199`)) writes the replacement `ADMF`/`ADMD` pair, installs and rebases `SearchIndex` onto the new pair, drains/rebases `engine-staged` and `engine-pub-unflushed`, and confirms zero retained user snapshots pin the old pair (Invariant E4).

---

## 7. Formal Verification Plan (Lean 4) and Safety Argument

### 7.1 Safety Argument Summary

- **Memory safety**: pure `--caps none` code can obtain an `ext-bytes` only via `ext-bytes-from-str` (GC-traced immutable `str`) or `ffi-ext-bytes-wrap` (validated against the calling host-owned thread's own `TC.ext_bytes_tab_ptr`). Registration requires exclusive non-overlapping ownership and strict `< 2^64` address representability. Every read runs inside an audited runtime leaf that checks `desc.owner_id == TC.owner_id`, checks slot liveness/generation, and checks overflow-safe bounds before dereferencing memory.
- **GC and verifier soundness**: kind `64` has one traced `val` slot (`+8`) registered in all 16 runtime scanner/pre-scan sites (section 3.4), zero finalizers, zero privileged ops in user AIR, exact per-entrypoint `nogc` vs GC-capable safepoint classification (section 4.3), and zero derived raw `ptr` values live across safepoints (AIR Rule P1).
- **Integrity**: every required `ADMS v1` segment passes exact header-length, stored 4-byte trailer, and manifest `SegEntry.crc32c` verification in place, plus full P5 structural validation (including strict inner `ADMF v1` validation during production search recovery), before open succeeds.

### 7.2 New Lean 4 Proof Obligations

Added to [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (Init-only, `0 sorry`, 100% `#print axioms` audited, wired into `make verify-db-mobile` and `make verify`):

- **`ext_bytes_bounds_u64_no_overflow`**:
  - Proved over `UInt64` / `BitVec 64` (matching the exact emitted unsigned compare sequence).
  - Given registration invariant `base_ptr + sub_off + byte_len < 2^64` (strict representability!) and `byte_len <= EXT_BYTES_MAX_LEN`, proves:
    - for any fixed-width read `W in {1, 2, 4, 8}`, the guard `off >= 0 && byte_len >= W && off <= byte_len - W` implies `off + W <= byte_len` AND `base_ptr + sub_off + off + W < 2^64` with zero 64-bit wraparound;
    - for any slice `[off, off + n)`, the guard `off >= 0 && n >= 0 && n <= byte_len && off <= byte_len - n` admits valid full-length (`off = 0, n = byte_len`) and empty-at-end (`off = byte_len, n = 0`) slices, and every materialized address `base_ptr + sub_off + off` (including `off = byte_len`) is strictly `< 2^64` with zero wraparound; nested slice composition stays within `[0, v.byte_len]`.
- **`ext_bytes_owner_epoch_safety`**:
  - Models the multi-thread per-TC mapping tables plus process-wide VA/footprint/quarantine state (`owner_id` non-wrapping fail-closed monotonic allocator, process-global non-wrapping 48-bit `next_gen` counter, process-global `va_reserved` / `va_cap` with `va_cap == 0` meaning disabled, process-wide active-footprint table across all TCs, permanent quarantine set `Q` of `(foot_lo, foot_hi, va_charged)`, `os_page_size` power of 2 `>= 4096`, `runtime_owned_actor == 0`, `ffi_depth : Nat`, slots with `state in {FREE, LIVE, REVOKED, REVOKED_UNMAP_FAILED}`, `pin_count : Nat`, `unmap_mode in {NONE, MUNMAP}`, `va_charged : Nat`, and release footprint `footprint(slot) = [base, align_up(base + len, os_page_size))` for `MUNMAP` and `[base, base + len)` for `NONE`) with transitions:
    - `va_reserve(bytes)` / `va_release(bytes)` / `quarantine_raw(base, bytes)` (pre-`mmap` reservation, refund on `mmap` failure or cleanup `munmap == 0`, permanent quarantine on cleanup `munmap != 0`)
    - `register(T, base, len, tag, unmap_mode, va_pre_reserved)` (requires `runtime_owned_actor == 0`; for `MUNMAP` requires `(base & (os_page_size - 1)) == 0` and `align_up(base + len, os_page_size) < 2^64` and VA admission; for `NONE` requires `base + len < 2^64`; enforces **cross-TC footprint disjointness**: a `MUNMAP` slot's `[base, align_up(base + len, os_page_size))` is disjoint from `footprint(s)` for ALL `LIVE` and `REVOKED_UNMAP_FAILED` slots `s` on **ANY** thread `T'` (whether `MUNMAP` or `NONE`) AND all quarantine records `q in Q`, and a `NONE` slot's `[base, base + len)` is disjoint from every `MUNMAP` slot's page-rounded footprint on ANY thread `T'`, every `q in Q`, and every `LIVE`/`REVOKED_UNMAP_FAILED` slot on `T`; fail-closed on `owner_id` or `next_gen` exhaustion)
    - `pin(T, tok)` / `unpin(T, tok)` (checked arithmetic)
    - `read(T, desc)` (active export frame on host-owned thread: `runtime_owned_actor == 0 && ffi_depth(T) >= 1`)
    - `revoke_begin(T, tok)` (`LIVE -> REVOKED`, requires `ffi_depth(T) == 0 && pin_count == 0`) -> `revoke_unmap_ok(T, tok)` (confirmed `munmap == 0` or `NONE`: removes active-footprint entry, refunds `va_charged`, `REVOKED -> FREE`) OR `revoke_unmap_failed(T, tok)` (`munmap != 0`: `REVOKED -> REVOKED_UNMAP_FAILED`, keeps slot unreadable, tracked, VA-charged, and cross-TC footprint-protected)
    - `revoke_retry(T, tok)` (`REVOKED_UNMAP_FAILED -> FREE` on `munmap == 0` with footprint removal + `va_charged` refund, or stays `REVOKED_UNMAP_FAILED` on `munmap != 0`)
    - `force_revoke_tag(T, tag, flags)` / `force_revoke_thread(T, flags)` / `tc_teardown(T)` (requires `ffi_depth(T) == 0`; on `munmap == 0`, removes footprint entry and refunds `va_charged`; on `munmap != 0` with `EXT_BYTES_REVOKE_QUARANTINE` or `tc_teardown`, moves `(foot_lo, foot_hi, va_charged)` into permanent quarantine `Q` so `va_charged` stays permanently in `va_reserved` and `[foot_lo, foot_hi)` stays permanently excluded across all TCs before freeing the slot / TC table)
  - Proves:
    - **Zero cross-thread access**: no `read(T', desc)` on any thread `T' != T` ever accesses `T`'s table or dereferences `desc.base_ptr`.
    - **Zero token ABA across detach/reattach**: no stale token from a detached TC ever matches a fresh registration on a reattached TC (global monotonic `next_gen`).
    - **Zero use-after-unmap and process-wide cross-TC page-footprint disjointness**: every `read(T, desc)` that dereferences `base_ptr` occurs strictly between `register(T, s, g)` and `revoke_begin` of `(T, s, g)` on the same thread `T`; no `MUNMAP` release on any thread `T` (including its trailing partial OS page) can ever unmap any byte belonging to any other `LIVE` slot on **any** thread `T'` (whether `MUNMAP` or `NONE`); once `revoke_begin` runs (whether `munmap` succeeds, enters `REVOKED_UNMAP_FAILED`, or enters permanent quarantine `Q`), no stale descriptor `(s, g)` ever passes `state_gen == (g << 8) | 1`.
    - **Single-owner VA conservation**: `va_reserved` equals the exact sum of `va_charged` across all `LIVE`, `REVOKED`, and `REVOKED_UNMAP_FAILED` slots across all TCs plus all pending pre-`mmap` reservations plus all permanent quarantine records `q in Q`, never exceeds `va_cap` (when `va_cap` is not lowered below current usage), never underflows, and refunds completely when all slots unmap cleanly (including across `tc_teardown`).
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

- **Wave R2-1: Compiler, Per-Thread Runtime `ext-bytes` Core, All 16 GC/Transfer/ACR Sites, Pre-Scan, and Lean Proofs**:
  - Add kind `64` (`ext-bytes`) to `src/xa_air.aln`, `src/xa_comp_types.aln`, `rt_tail_guard` (x86-64, AArch64, `wasm32`), and all 16 GC/arena/remset/freeze/transfer/capture/sandbox/ACR sites listed in section 3.4, plus both Phase-0 lint checks (kind-64 coverage + TC-offset overlap check).
  - Allocate `TC+73728..73759` (`ext-bytes-owner-id`, `ext-bytes-tab-ptr`, `ext-bytes-tab-cap`, `ext-bytes-live-cnt`) in `xa-air-tc-slot-info-lo` (`src/xa_air.aln`) and `docs/AIR.md`, updating `rt_acr_madvise_pages` in `src/xa_acr_runtime_core.aln:555` to start at `(+ tc 73760)` so the TC-offset overlap lint stays disjoint.
  - Implement non-wrapping `rt_ext_bytes_next_owner_id`, 48-bit `rt_ext_bytes_next_gen`, and single-owner `rt_ext_bytes_va_reserved` / `rt_ext_bytes_va_cap` (statically initialized in `.data` to `536870912` on x86-64 and AArch64 so `0` unambiguously means disabled) + `rt_ext_bytes_va_lock` + process-wide active-footprint & permanent quarantine tables (`alien_ext_bytes_set_va_cap`, `alien_ext_bytes_va_reserve`, `alien_ext_bytes_va_release`, `alien_ext_bytes_quarantine_raw`); `(attrs noguard no-tc)` C-ABI routines (`alien_ext_bytes_register` with page-alignment + cross-TC page-rounded release-footprint overlap check + strict `< 2^64` check + `EXT_BYTES_REG_VA_RESERVED` + `unmap_mode in {0,1}`, `_pin`, `_unpin`, `_revoke` with `REVOKED_UNMAP_FAILED` / retry handling, `_force_revoke_tag(..., flags)` and `_force_revoke_thread(flags)` with `EXT_BYTES_REVOKE_QUARANTINE`, all rejecting `TC+70072 != 0`); `rt_lib_thread_detach` busy check; `rt_lib_tc_free` cleanup with `va_charged` refund on `rc == 0` and permanent quarantine on `rc != 0`; `ffi-ext-bytes-wrap` (compile-time error on `wasm32`); `rt_ext_bytes_prescan_no_host` gated on sticky `TC.ext_bytes_owner_id != 0` (`TC+73728`) with off-heap worklist and off-heap visited hash set (zero header writes, freed before trap) placed BEFORE resource acquisition in `rt_w2p_encode_impl`, actor `spawn`, ACR wire send (`rt_acr_wire_encode`), ACR spawn (`src/xa_acr_runtime.aln:1805-1858,1531-1560`), isolated sandbox request (`src/xa_air_rt_w2_sb.aln:1179-1186`), and across all stock AND ACR (`src/xa_acr_par.aln`) parallel entrypoints; and dedicated runtime leaves in `src/xa_air_rt_w1_data_ext_bytes.aln` with exact per-entrypoint `nogc` vs GC-capable safepoint classification.
  - Gate ALL `ext-bytes` leaves AND kind-64 arms in shared Wasm32 routines (`rt_val_hash`, `rt_type_name`, `rt_print`, `rt_wasm_retguard`, Wasm32 GC scanners) behind `"has-ext-bytes"` in `src/xa_be_wasm_vec.aln`, `src/xa_be_wasm_diet.aln`, and `src/xa_be_wasm.aln`; enforce `-O2` AST CSE invalidation across `!ffi` / `extern-c` calls in `src/xa_comp_o2.aln`.
  - Regenerate x86-64 template shards (`make templates`) and verify Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K` parity, `xa-air-verify-mod`, `alien-ir-verify`, `qemu-aarch64`, and `wasm32` (`0 B` stripped raw/gzip delta on a non-`ext-bytes` program exercising hashing, printing, GC, and guarded tail calls).
  - Land Lean 4 theorems `ext_bytes_bounds_u64_no_overflow` and `ext_bytes_owner_epoch_safety` (modeling cross-TC page-rounded release footprints, pre-`mmap` VA reservation, `REVOKED_UNMAP_FAILED`, permanent quarantine `Q`, and single-owner `va_reserved` conservation) in `bench/verify/db_mobile/DbMobileProofs.lean`.
  - Named tests:
    - symbol interning (`string->symbol`, `parse-lisp`) + multicore transition (`rt_w2p_enable_multicore`) while a host mapping is live (verifying `TC+73728..73759` remain intact);
    - minor/major GC & `with-arena` evacuation with `ext-bytes` (and nested sub-slices) as sole reference to a movable `str`;
    - forced GC inside EACH of the 6 GC-capable entrypoints (`from-str`, `slice`, `to-str`, `i64-at` BigInt, `u64-at` BigInt, `ffi-ext-bytes-wrap`) with a separate movable caller root surviving across the call;
    - global freeze rejection of `(list 1 host-eb)` inside `xa-try`, catching the trap, inspecting the original list, running minor + major GC, and performing a subsequent valid freeze;
    - **sticky `TC.owner_id != 0` stale-descriptor pre-scan test**: register, wrap, revoke ALL slots (`live_cnt == 0`), then attempt freeze, `pmap`, actor `send`, and wire/sandbox encode with the stale descriptor under forced-serial and forced-pool schedules (verifying 100% deterministic rejection);
    - **same-TC and two-TC page-rounded footprint overlap & alignment test**: register two disjoint logical spans on the same OS page both within one TC AND across two TCs (`TC_A` `MUNMAP` + `TC_B` `NONE` and `TC_A` `NONE` + `TC_B` `MUNMAP`, on both 4 KiB and 16 KiB page sizes) verifying `EXT_BYTES_ERR_OVERLAP`, plus unaligned `MUNMAP` base rejected with `EXT_BYTES_ERR_ALIGN`;
    - **ACR parallel pre-scan test**: run `par-let`, `pmap`, `pmap-vec`, `pfold` (including `init`), and `future` under `--acr --lib` for both small-input inline AND worker-dispatched execution;
    - **caught-rejection leak & nested transfer packer tests**: repeated caught rejections in `rt_w2p_encode_impl`, stock actor `spawn`, **ACR wire send (`rt_acr_wire_encode`)**, **ACR spawn**, and **isolated sandbox request (`src/xa_air_rt_w2_sb.aln:1179-1186`)** verifying zero leaked wire messages, TCs, actor regions, or IPC `mmap` buffers, PLUS a separate test demonstrably reaching the nested transfer packer (`src/xa_air_rt_w2_par_pool.aln:1013-1024` / `src/xa_air_rt_w2_par_tcp.aln:478-517`);
    - **`va_cap = 0` and injected PAL `munmap` / terminal quarantine tests**: verify `alien_ext_bytes_set_va_cap(0)` immediately disables `va_reserve` and `MUNMAP` registration; verify `REVOKED_UNMAP_FAILED` keeps the slot unreadable, does not refund `va_reserved`, returns `EXT_BYTES_ERR_UNMAP_FAILED`, preserves cross-TC overlap protection, and succeeds on retry once `munmap` clears; verify terminal `EXT_BYTES_REVOKE_QUARANTINE` AND injected `munmap` failure on `rt_lib_tc_free` (pthread-exit) move `(foot_lo, foot_hi, va_charged)` into permanent quarantine (keeping `va_charged` permanently charged and `[foot_lo, foot_hi)` permanently overlap-protected while freeing the dying TC's slot table);
    - **repeated pthread-exit VA refund test**: spawn and exit DB threads with residual `MUNMAP` slots and verify both that mappings are unmapped AND that `rt_ext_bytes_va_reserved` is fully refunded so a new DB thread can reserve the full VA cap;
    - 2-level nested host view inside stock `par-let`/`pmap`/`pfold` (including `pfold`'s separate `init`) under both forced-serial and forced-pool schedules;
    - runtime-owned actor thread (`TC+70072 != 0`) rejection on register/wrap/revoke;
    - detach + reattach token non-ABA test, wrong-thread trap (zero table read), `TC.ffi_depth != 0` revoke rejection, stale generation trap after slot reuse, checked pin overflow/underflow, `rt_val_hash` map-key rejection, `rt_tail_guard` `-> ext-bytes`, `-O1 == -O2` read/revoke/read differential test across calls, `ext-bytes-eq-str-at` negative-offset trap + empty-needle-at-end test, and `alien_lib_thread_detach` busy check.
- **Wave R2-2: R1 Direct-Handle Migration, POSIX `mmap` Host Adapter, Unified Chunked Fallback, and `!ffi` <-> Pure `step-load-ext`**:
  - Migrate `ext/db_mobile/core/adm_core.c` onto R1 direct handles (`adm_open_r1` / `adm_step_r1` / `adm_close_r1`), keeping legacy `adm_serve_loop` strictly at `mmap_enabled = false`.
  - Implement paginated `(name, seg_kind, expected_length)` manifest-metadata streaming (removing the 128-name cap for full 448-segment support), `adm_load_ext_r1` (`mmap` path), and unified bounded chunked attachment (`adm_load_chunk_r1` on R1 direct native; `OP-LOAD-CHUNK` for BOTH Web AND legacy native `adm_serve_loop`, plus bounded `<= 1 MiB` `syncHandle.read(buf, {at: off})` in `ext/db_mobile/web/{opfs_adapter,worker}.mjs`) supporting plaintext files up to `ADMS_MAX_FILE_BYTES = 67,108,948` B (`2 * file_size + chunk_size` peak heap admission) and sealed `ADME v1` files up to `ADME-MAX-SEG-BYTES = 67,371,192` B (`3 * file_size + chunk_size` peak heap admission).
  - Implement `mmap` segment mapping (compile-time `O_NOFOLLOW != 0`, `O_NONBLOCK` + authoritative `fstat`, shared 23-fd transient accounting, pre-`mmap` `alien_ext_bytes_va_reserve`, immediate `close(fd)`, `EXT_BYTES_REG_VA_RESERVED` registration, backing-aware admission ledger separating `row-seg-heap-bytes` from `row-seg-logical-bytes`, automatic bounded chunked fallback, cleanup `munmap` + `va_release` / `quarantine_raw` on rejected registration, terminal `EXT_BYTES_REVOKE_QUARANTINE` on failed-open/close/trap-drain, and S6 `revoke`/`munmap` before `unlinkat` gated on `eligible-for-release` and `rc == 0`) in `ext/db_mobile/core/adm_store_posix.c` and `adm_core.c` under `-Wall -Wextra -Werror` and `make test-sanitizers` (ASan, UBSan, Valgrind).
  - Wire `CoreState.loaded-segs` (`(map str ext-bytes)`), pure `step-load-ext`, three-way in-place `ext-bytes-crc32c` + stored 4-byte trailer + exact header length check in `recover.aln`, and zero-copy `adms-decode-ext` in `segment.aln`.
  - Named tests: named FIFO rejection (non-blocking), symlink rejection (`O_NOFOLLOW`), partial-failure cleanup (`mmap` succeeds, `register` fails with both `munmap == 0` VA refund AND injected `munmap != 0` permanent quarantine), concurrent opens racing at the VA cap (never exceeding `va_cap`) plus `va_cap = 0` fallback, trailer-only bit-flip corruption regression (fails open before replay/publication), 4 KiB and 16 KiB VA-cap exhaustion and two-database 448-segment fallback tests, **separate injected `munmap` failure tests on checkpoint retry, failed-open, close, trap-drain, and thread exit** (verifying `unlinkat` and storage-reserve credit are skipped, `ADM_ERR_UNMAP_FAILED` is returned on failed-open/close, and permanent quarantine preserves VA charge + overlap protection), long-session N-checkpoint S6 revoke-before-unlink test, 23-fd budget verification with 448 mapped segments, **budget-boundary tests forcing copying finish near `manifest-heap-budget` on both plaintext (`2 * file_size + chunk_size`) and sealed `ADME v1` (`3 * file_size + chunk_size`) segments**, maximum-size legal plaintext (`67,108,948` B) AND maximum-size legal sealed (`67,371,192` B) chunked fallback parity in R1 direct, legacy `adm_serve_loop`, and Web modes, and failed-open + trap-drain + repeated pthread-exit zero-leak tests under ASan/UBSan/Valgrind.
- **Wave R2-3: Complete Segment Consumer & Paired `ADMF`+`ADMD` Search Recovery Wiring, Matched Benchmarks, and Doc Sync**:
  - Migrate all remaining segment consumers (`row_seg_view.aln`, `search.aln`, `search_seg.aln`, `search_view.aln`, `step_search.aln`, `step_local.aln`, `engine.aln`, `sync_persist.aln`, `seal.aln`, `sim.aln`) to `ext-bytes` while keeping 100% of P5 global monotonicity and ADMF/ADMD consistency checks, wire the `eligible-for-release` checkpoint fence in `engine.aln` (including draining/rebasing `engine-staged` and `engine-pub-unflushed`), and wire paired `ADMF` + `ADMD` production search recovery (`step_open.aln` / `step_search.aln` / `search.aln` binding the authoritative `SearchDef` against `StructEntry.def-version` and `ADMF` headers, dispatching `SEG-KIND-SEARCH` to `search-seg-unwrap-adms-ext` -> `search-seg-open-view-ext` and `SEG-KIND-SEARCH-DEL` to `search-del-unwrap-adms-ext` -> `search-del-decode-ext`, pairing via existing `search-seg-attach-del` into `SearchSeg` `SegMapped (att SearchSegAttached)` entries, and releasing old search segments only after search-maintenance rebase).
  - Named tests:
    - native reopen whose first search reads the installed mapped `SearchSegView` with `RssAnon` invariant to segment size;
    - reopen with a valid `ADMF` + `ADMD` deletion companion + post-checkpoint `ADML` replay delete, verifying deleted hits stay deleted on the first search;
    - **production checkpoint + reopen with non-default field weights and static rank column**, followed by replayed insert/update and matched result ordering (plus `schema-mismatch` / `index-unavailable` fail-closed test on `SearchDef` version or field-count mismatch);
    - **queued-commit checkpoint fence test**: execute checkpoint, complete a queued append/flush acknowledgement from `engine-staged` / `engine-pub-unflushed`, then execute point lookup and search on the same open handle (verifying zero `ext-bytes: revoked` traps);
    - point lookup AND search on the SAME open handle immediately after a checkpoint (without reopening) AND with a retained user snapshot pinning the old segment, verifying zero `ext-bytes: revoked` traps and deferred `unlinkat` until snapshot release;
    - manifest- and envelope-CRC-valid `ADMF v1` with invalid inner structure fails open.
  - Run `make check`, `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and the new 4-arm matched isolated-process reopen + W2/W3/W5/W6 benchmarks (`Alien mmap=on`, `Alien mmap=off`, `SQLite3 mmap_size=0`, `SQLite3 mmap_size=512 MiB`, warm and eviction-advised cold with `mincore()` verification).
  - Update `bench/db_mobile/results*.json`, charts, and user docs per `AGENTS.md` Rule 13.
