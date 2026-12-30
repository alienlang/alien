<p>
<picture>
<source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-db-icon-dark.svg">
<source media="(prefers-color-scheme: light)" srcset="../../assets/alien-db-icon.svg">
<img src="../../assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
</picture>
</p>

# Runtime Request R2: Pinned Read-Only Host Memory Byte Views (`ext-bytes`) and POSIX `mmap` Segment Backing (Design)

- **Status**: Approved (v15 under [`docs/design-review.md`](../../design-review.md), `0 CRITICAL`).
- **Scope**: Runtime Request R2 from [`alien-db-mobile-design.md`](../db/alien-db-mobile-design.md) (Section 6, segment-backed rows & runtime request `R2`, gate `G-R2`), covering:
  - General-purpose `ext-bytes` heap value & privileged runtime leaves across x86-64, AArch64, and `wasm32`.
  - Per-thread (`TC+73728..73759`) host mapping table, process-wide VA reservation & footprint exclusion, R1 direct-handle `adm_core.c` migration, POSIX `mmap` (`adm_store_posix_s.als`), and `<= 1 MiB` chunked fallback (native + Web OPFS).
  - Zero-copy in-place `ADMS v1` CRC32C verification, `RowSegView`/`SearchSegView` wiring, paired `ADMF`+`ADMD` search recovery, and Lean 4 proofs in [`DbMobileProofs.lean`](../../../bench/verify/db_mobile/DbMobileProofs.lean).

## Contents

1. [Summary, Goals, and Non-Goals](#1-summary-goals-and-non-goals)
2. [Heap Representation, Type System, and Dedicated API](#2-heap-representation-type-system-and-dedicated-api)
3. [Ownership, Per-Thread Table, GC Inventory, and Revocation Epoch](#3-ownership-per-thread-table-gc-inventory-and-revocation-epoch)
4. [AIR, MIR, Runtime Leaf Lowering, and Target Parity](#4-air-mir-runtime-leaf-lowering-and-target-parity)
5. [OS and POSIX `mmap` Safety Contract](#5-os-and-posix-mmap-safety-contract)
6. [Zero-Copy `ADMS v1` Recovery and Engine Boundary](#6-zero-copy-adms-v1-recovery-and-engine-boundary)
7. [Formal Verification Plan (Lean 4) and Safety Argument](#7-formal-verification-plan-lean-4-and-safety-argument)
8. [Benchmark Methodology, Experimental Hypotheses, and Wave Plan](#8-benchmark-methodology-experimental-hypotheses-and-wave-plan)

## 1. Summary, Goals, and Non-Goals

- **Motivation & baseline:** Reading immutable `ADRS v2` ([`row_seg_view.aln`](../../../lib/db_mobile/row_seg_view.aln)) and `ADMF v1` ([`search_seg.aln`](../../../lib/db_mobile/search_mods/search_seg.aln)) via `pread` -> `str` -> `sub` created dirty anonymous RSS (`245.8 MiB` `VmHWM` on 100k docs vs SQLite `8.8 MiB` / `4.0 MiB` reopen in [`results.json`](../../../bench/db_mobile/results.json) ,
  [`results_w3w4.json`](../../../bench/db_mobile/results_w3w4.json) ; `24.323 ms` / `19.6 MiB` durable OLTP reopen vs SQLite `0.386 ms` / `4.2 MiB` in [`bench_w3_durable.c`](../../../bench/db_mobile/bench_w3_durable.c) ).
- **Core design:**
  - Unified 48-byte heap descriptor (tag 5, header kind `64`) holding one GC-traced backing slot (`nil` for host-mapped, immutable `str` for heap-backed).
  - Per-thread mapping table at verified free slots `TC+73728..73759` with zero locks/atomics on reads and strict `desc.owner_id == TC.owner_id` check.
  - Revocation epoch (`TC.ffi_depth == 0` on host-owned threads only), linear single-use VA reservation token `res_id`, and cross-TC page-rounded footprint exclusion (`LIVE`/`REVOKED`/`REVOKED_UNMAP_FAILED`/`QUARANTINED`).
  - Dedicated pure `--caps none` `ext-bytes-*` API (zero polymorphism on `str` builtins); R1-direct-only host `mmap` with unchanged `ADMN v1` / `ADMS v1`.
- **Goals (`G1..G5`):** Zero-copy memory-safe segment reads under `--caps none --strict-types`; AIR R1-R4/P1 copying-GC soundness ([`docs/air.md`](../../air.md)); identical code across x86-64/AArch64/Wasm32 with `0 B` Wasm32 delta when unused; clean OS-reclaimable file-backed RSS; 0 retained fds against the 23-fd budget ([`alien-db-mobile-storage-design.md`](../db/alien-db-mobile-storage-design.md)).
- **Non-Goals:** No `ADMS v2` / partial CRC (kept for addendum), no writable `mmap`, no arbitrary pointer deref from pure code, no in-place reading of sealed `ADME v1` ([`seal.aln`](../../../lib/db_mobile/seal.aln)), no `SIGBUS` `sigsetjmp`, no cross-thread host views, and no replacement of `fd-mmap-ro` ([`src/air/rt/xa_air_rt_w1_uring.aln`](../../../src/air/rt/xa_air_rt_w1_uring.aln)).

## 2. Heap Representation, Type System, and Dedicated API

- **Exact 48-byte layout (tag 5, kind `64` in [`src/air/xa_air.aln`](../../../src/air/xa_air.aln)):**
  - `+0` (`-5`): `header = (48 << 8) | 64` (`0x3040`).
  - `+8` (`+3`, GC-traced `val`): `backing_val` (`nil` = host-mapped; immutable `str` = heap-backed).
  - `+16` (`+11`, untraced `i64`): `base_or_off` (host virtual address `< 2^64`, or byte offset into `backing_val`).
  - `+24` (`+19`, untraced `i64`): `byte_len` (`0 <= byte_len <= EXT_BYTES_MAX_LEN = 2^30`).
  - `+32` (`+27`, untraced `i64`): `slot_and_gen` (`0` if heap-backed, else `(expected_gen << 12) | slot_idx` with 12-bit `slot_idx` `0..4095` and 48-bit monotonic `expected_gen`).
  - `+40` (`+35`, untraced `i64`): `owner_id` (`0` if heap-backed, else never-reused 64-bit `TC.owner_id`).
- **Type & generic runtime behavior ([`src/comp/types/xa_comp_types.aln`](../../../src/comp/types/xa_comp_types.aln)):** Built-in primitive disjoint from `str` /`slice`/`u8-vec`; `(ext-bytes-p x)` pure predicate; `(eq a b)` & `(equal a b)` use pointer identity (zero deref); `rt_val_hash` traps `ext-bytes: not-hashable`; `rt_type_name` -> `"ext-bytes"`; `rt_print` -> `#<ext-bytes len=N>`; `rt_tail_guard` supports `-> ext-bytes` on x86-64/AArch64/Wasm32
  ([`xa_air_rt_link.aln`](../../../src/air/rt/xa_air_rt_link.aln), [`xa_be_a64_prog_a.aln`](../../../src/be/a64/xa_be_a64_prog_a.aln) , [`xa_be_wasm.aln`](../../../src/be/wasm/xa_be_wasm.aln) ).
- **Dedicated pure API (`--caps none`) & fixed check order:** (1) type check -> (2) owner + slot liveness (`ext-bytes: wrong-thread` / `ext-bytes: revoked`) -> (3) overflow-safe bounds (`rt_prim_oob` on any negative offset/len) -> (4) sandbox fuel (`sandbox == 2`) -> (5) access.
  - Ops: `ext-bytes-p`, `ext-bytes-from-str`, `ext-bytes-len`, `ext-bytes-{u8,u16,u32,i64,u64}-at` (`i64`/`u64` match [`xa_air_rt_w1_data_bytes.aln`](../../../src/air/rt/xa_air_rt_w1_data_bytes.aln) fixnum/BigInt rules), `ext-bytes-slice`, `ext-bytes-to-str`, `ext-bytes-crc32c` (per-4 KiB sandbox fuel + `rt_crc32c_raw` in [`xa_air_rt_w1_fd.aln`](../../../src/air/rt/xa_air_rt_w1_fd.aln) ), `ext-bytes-eq`, `ext-bytes-eq-str-at`,
    `ext-bytes-cmp-str-range`.
- **Host `!ffi` & `--lib-prefix` C ABI ([`src/comp/xa_ffi_abi.aln`](../../../src/comp/xa_ffi_abi.aln), [`docs/multi-target.md`](../../multi-target.md)):**
  - `(ffi-ext-bytes-wrap slot-tok) -> ext-bytes !ffi` (compile-time error on `wasm32`) and all C exports reject `sandbox == 2` ([`docs/verification-and-security.md`](../../verification-and-security.md)), `par-pool` workers (`non-main == 2`), ACR green actors (`TC+122888 != 0`), and runtime-owned actor threads (`TC+70072 != 0`, [`src/xa_air_rt_pal_lib.aln`](../../../src/xa_air_rt_pal_lib.aln)).
  - Versioned 128-byte `ExtBytesRegistry` (`magic = 0x5232455854425954ULL`, `abi_version = 1`, `va_cap = 512 MiB` default, 16 B reservation entries `R`, 48 B footprint entries `F`, spinlock `va_lock`) with `registry_init`, `bind_registry`, and `disable_host_reg` for multi-library coexistence.
  - Linear VA & slot lifecycle: `set_va_cap` (grandfathers issued `res_id` ), `va_reserve` (ensures `capacity(F) >= |F| + |R| + 1` ), `va_release`, `va_quarantine_raw` (zero-alloc in-place quarantine on cleanup failure), `register` (checks alignment, `< 2^64`, cross-TC footprint overlap over `LIVE` /`REVOKED`/`REVOKED_UNMAP_FAILED`/`QUARANTINED`, lazy 64..4096-slot table), `pin` /`unpin`, `revoke` (`TC.ffi_depth == 0`,
    `pin_count == 0`, `rt_pal_munmap_raw` in [`src/air/rt/xa_air_rt_pal.aln`](../../../src/air/rt/xa_air_rt_pal.aln) , retryable `REVOKED_UNMAP_FAILED` ), `force_revoke_tag` / `force_revoke_thread` (with `EXT_BYTES_REVOKE_QUARANTINE` ).

## 3. Ownership, Per-Thread Table, GC Inventory, and Revocation Epoch

- **No GC finalizers:** Copying GC never runs finalizers; deterministic host revocation guarantees timely `munmap` and S6 unlinkability.
- **Per-thread TC slots (`TC+73728..73759`):** `ext-bytes-owner-id` (`+73728`), `ext-bytes-tab-ptr` (`+73736`), `ext-bytes-tab-cap` (`+73744`), `ext-bytes-live-cnt` (`+73752`); `rt_acr_madvise_pages` ([`src/acr/xa_acr_runtime_core.aln`](../../../src/acr/xa_acr_runtime_core.aln)) starts at `+73760`. Each 64 B slot stores `state_gen`, `base_ptr`, `map_len`, `pin_count`, `owner_tag`, `unmap_mode`, `va_charged`.
- **Four safety invariants (`E1..E4`):**
  - `E1` (Deep transitive pre-scan): `rt_ext_bytes_prescan_no_host(root)` fast-paths on sticky `TC+73728 != 0` and rejects host-mapped kind-64 before acquiring locks/allocations across freeze (`rt_w1s_freeze_val`), actor spawn/wire/transfer (`xa_air_rt_w2_par*.aln`), sandbox (`xa_air_rt_w2_sb*.aln`), ACR wire/spawn/parallel (`xa_acr_*.aln`), and stock `par-pool`.
  - `E2` (Owner-first): every read checks `desc.owner_id == TC.owner_id` before touching table memory.
  - `E3` (Revocation epoch): `TC.ffi_depth == 0` on host-owned threads forbids concurrent read+`munmap` and mid-call revocation.
  - `E4` (R1-direct-only host `mmap` & cleanup): [`adm_core.c`](../../../ext/db_mobile/core/adm_core.c) uses R1 direct handles (legacy `adm_serve_loop` keeps `mmap_enabled = false` ), revokes via `force_revoke_tag(..., EXT_BYTES_REVOKE_QUARANTINE)` on open-fail/close/trap, releases old checkpoint segments strictly via `eligible-for-release` after all snapshots/views rebase ([`engine.aln`](../../../lib/db_mobile/engine.aln),
    [`step_core.aln`](../../../lib/db_mobile/step_core.aln) ), quarantines `(db_name, edition_id)` before releasing `flock` on unmap failure, returns `-1` busy on `rt_lib_thread_detach` when `live_cnt != 0`, and cleans up residual slots in `rt_lib_tc_free`.
- **16 GC/transfer/ACR sites updated for kind `64` (bit `256`):** Bitmasks `38305832 -> 38306088` (`xa_air_rt_core.aln`, `xa_air_rt_w1_sys_gc_b.aln`), `577282104 -> 577282360` (`xa_air_rt_w1_sys_gc*.aln`), `577282106 -> 577282362`, plus explicit kind lists in arena/remset/2gen/minor/freeze/par/tcp/lock/sandbox/ACR; guarded by 2 new Phase-0 lints in `tools/xa_run_tests.aln`.

## 4. AIR, MIR, Runtime Leaf Lowering, and Target Parity

- **Zero new AIR opcodes:** User AIR emits ordinary `call.rt` calls to audited leaves in `src/xa_air_rt_w1_data_ext_bytes.aln`, keeping `--caps none` verification in [`xa_air_verify.aln`](../../../src/air/xa_air_verify.aln) and [`xa_irv_air.aln`](../../../tools/ir_verify/xa_irv_air.aln) intact. All `ext-bytes-*` are excluded from `-O2` CSE tables in [`xa_comp_o2.aln`](../../../src/comp/xa_comp_o2.aln) (which also invalidates pure-fn CSE across
  `!ffi` /`extern-c`).
- **Overflow-safe bounds:** Subtraction-form checks only (`off >= 0 && byte_len >= W && off <= byte_len - W`; range `off >= 0 && n >= 0 && n <= byte_len && off <= byte_len - n`; `eq-str-at` checks `off <= byte_len` before subtracting).
- **Exact safepoint classification ([`src/air/xa_air_ra.aln`](../../../src/air/xa_air_ra.aln)):**
  - `nogc` (0 safepoints): `ext-bytes-p`, `len`, `{u8,u16,u32}-at`, `eq`, `eq-str-at`, `cmp-str-range`, `crc32c`.
  - GC-capable (full caller & leaf rooting, AIR P1): `from-str`, `slice`, `to-str`, `{i64,u64}-at`, `ffi-ext-bytes-wrap` (re-deriving `backing_val`/`base_or_off` from rooted `v` after allocation).
- **Per-target parity:** x86-64 (template shards `data` /`pal`, `--lib-prefix` + `--emit-header` `ExtBytesRegistry` ), AArch64 (unaligned `ldrh` /`ldr`, 9-bit `ldur` offsets `+3..+35`, HW CRC32), `wasm32` (`0 B` delta when unused via `"has-ext-bytes"` gating across [`xa_be_wasm.aln`](../../../src/be/wasm/xa_be_wasm.aln) , [`xa_be_wasm_vec.aln`](../../../src/be/wasm/xa_be_wasm_vec.aln) , [`xa_be_wasm_diet.aln`](../../../src/be/wasm/xa_be_wasm_diet.aln) ;
  heap-backed only).

## 5. OS and POSIX `mmap` Safety Contract

- **Immutability precondition:** Only finalized, write-closed, directory-locked plaintext `ADRS` (`SEG-KIND-ROWS`) and `ADMF` (`SEG-KIND-SEARCH`) segments listed in the active manifest or meeting the active durability barrier are mapped. `ADRG`, `ADMD`, logs, manifests, `genesis.adms`, and sealed `ADME v1` are never mapped.
- **Safe mapping sequence ([`adm_store_posix_s.als`](../../../ext/db_mobile/core/adm_store_posix_s.als)):** (1) Compile-time `O_NOFOLLOW != 0`, (2) transient 23-fd slot + `openat(O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)`, (3) `fstat` verifying `S_ISREG` and exact `SegEntry.length` (`84..67,108,948 B`), (4) pre-`mmap` `va_reserve`, (5) `mmap(PROT_READ, MAP_PRIVATE)` + immediate `close(fd)` (0 retained fds) +
  `madvise(MADV_RANDOM / MADV_NORMAL)`, (6) DB-thread `register` consuming `res_id`, (7) `munmap` + `va_release` or `va_quarantine_raw` + edition quarantine on rejected registration.
- **Admission ledger & unified `<= 1 MiB` chunked fallback:** Separate plaintext (`67,108,948 B`) vs sealed `ADME` (`67,371,192 B`) caps; mapped segments charge `va_charged` against `va_cap` and descriptor-only bytes against `manifest-heap-budget`. Fallback (`mmap_enabled = false`, VA/table cap, `ADME`, `adm_serve_loop`, Web [`opfs_adapter.mjs`](../../../ext/db_mobile/web/opfs_adapter.mjs) /
  [`worker.mjs`](../../../ext/db_mobile/web/worker.mjs) ) streams `<= 1 MiB` chunks via `OP-LOAD-CHUNK` / `adm_load_chunk_r1`; WAL logs stream frame-by-frame via `adml-scan-chunk`.
- **Fault boundary & RSS accounting:** Uncoordinated external truncation (`SIGBUS`) or external `pwrite` bypassing `flock` is an explicit OS boundary (opt-out: `mmap_enabled = false`); P5 bounds checks preserve memory safety on every read. Linux reports `VmHWM`, `RssAnon`, and `RssFile` separately; Apple `phys_footprint` excludes clean read-only mappings.

## 6. Zero-Copy `ADMS v1` Recovery and Engine Boundary

- **Unchanged formats ([`segment.aln`](../../../lib/db_mobile/segment.aln)):** Zero changes to `ADMN v1` or `ADMS v1`; `p5_adms_segment_decoder_safe` remains intact.
- **Streaming open & attachment:** Paginated manifest metadata in [`step_open.aln`](../../../lib/db_mobile/step_open.aln) removes the 128-name cap (full `448` segments) with separate plaintext/sealed outer lengths & CRCs; `OP-OPEN-DEFS` delivers `SearchDef` s pre-replay (native `adm_db_open_opts` and Web [`index.mjs`](../../../ext/db_mobile/web/index.mjs) / [`index.d.ts`](../../../ext/db_mobile/web/index.d.ts) ); `CoreState.loaded-segs`
  ([`step_state.aln`](../../../lib/db_mobile/step_state.aln)) becomes `(map str ext-bytes)` attached via `adm_load_ext_r1` ([`ffi_lib.aln`](../../../lib/db_mobile/ffi_lib.aln)) or `OP-LOAD-CHUNK`.
- **Bounded `<= 1 MiB` checkpoint-output streaming (`OP-CHECKPOINT-READ-CHUNK` / `adm_ckpt_read_chunk_r1`):**
  - Resolves `4 MiB` `ADMR` cap ([`proto.aln`](../../../lib/db_mobile/proto.aln)) for up to `64 MiB` segments under a uniform quiescent entry guard (`engine-pub-lsn == engine-durable-frontier`), exclusive write serialization (`op_mu` / `_enqueue` across all 4 profiles incl. [`step_search.aln`](../../../lib/db_mobile/step_search.aln) and [`step_full.aln`](../../../lib/db_mobile/step_full.aln) ), immediate attempt-ID advance, and
    whole-attempt storage reservation ([`admit.aln`](../../../lib/db_mobile/admit.aln)).
  - Encodes one segment at a time with conservative pre-allocation working-set heap reserve (`ADRS`/`ADRG` `8192 + 3*est`, `ADMF` `+ 64*n_docs`, `ADMD` `+ 128*n_del`), pre-manifest durability (`fdatasync`/`F_FULLFSYNC` + dir `fsync`, or OPFS `flushFile`), and replacement backing attachment BEFORE manifest slot write (aborting cleanly pre-manifest, never deleting staged files post-manifest-start).
- **In-place CRC & paired `ADMF` +`ADMD` search recovery:** [`recover.aln`](../../../lib/db_mobile/recover.aln) verifies exact header length, stored 4-byte trailer, and `SegEntry.crc32c` directly over `ext-bytes` (`adms-decode-ext` returns zero-copy slice); sealed `ADME` checks outer length/trailer/CRC before `seal/open-adms-segment` + inner `ADMS` check. Acyclic [`search_view.aln`](../../../lib/db_mobile/search_mods/search_view.aln) (checked by
  [`xa_cli_bundle.aln`](../../../tools/alien_cli/xa_cli_bundle.aln) ) hosts `SearchSegView` /`SearchDelRec`/`SearchSegAttached`; [`search.aln`](../../../lib/db_mobile/search_mods/search.aln) adds `(SegMapped att)`; zero-pair reopen yields empty index when `live_rows_at_cut == 0` and `index-unavailable` when `> 0`; advancing row checkpoints retain `ADMF` and emit fresh cut-`L` `ADMD` + delta flush.

## 7. Formal Verification Plan (Lean 4) and Safety Argument

- **Safety argument:** Pure code only receives GC-traced or TC-validated `ext-bytes`; kind `64` is registered in all 16 runtime walkers; every `ADMS v1` segment passes full CRC + P5 bounds checks before publication.
- **Two Init-only `0 sorry` Lean 4 theorems in [`DbMobileProofs.lean`](../../../bench/verify/db_mobile/DbMobileProofs.lean) (`make verify-db-mobile`):**
  - `ext_bytes_bounds_u64_no_overflow`: proves over `UInt64`/`BitVec 64` that subtraction-form fixed-width (`1/2/4/8 B`) and slice guards prevent wraparound and preserve `< 2^64` address representability (including full-length and empty-at-end slices).
  - `ext_bytes_owner_epoch_safety` : models multi-thread per-TC tables + process-wide VA/reservation/footprint state (`set_va_cap`, `va_reserve`, `va_release`, `va_quarantine_raw`, `register`, `pin` /`unpin`, `read`, `revoke_*`, `force_revoke_*`, `tc_teardown` ), proving zero cross-thread access, zero token ABA across detach/reattach, zero use-after-unmap, process-wide cross-TC page-footprint disjointness (including in-flight
    `REVOKED` ), linear `res_id` single-consumption, `capacity(F) >= |F| + |R|`, and single-owner VA conservation.

## 8. Benchmark Methodology, Experimental Hypotheses, and Wave Plan

- **4-arm isolated-process reopen + query benchmark (100k docs, Linux x86-64, `>= 5` quiet runs):** AlienDB Mobile (`mmap_enabled = true` vs `false` control, R1 direct) vs SQLite3 WAL+FTS5 (`mmap_size = 0` vs `512 MiB`), sampling `VmHWM`, `RssAnon`, and `RssFile` at 3 fixed points under warm and `POSIX_FADV_DONTNEED` cold page cache, plus W2/W3 hot-path parity and `0 B` Wasm32 unused delta.
- **Hypotheses:** Eliminate segment-size `RssAnon` scaling, lower reopen latency via `mmap` + in-place HW CRC32C, and measure `call.rt` leaf overhead honestly.
- **3-wave delivery plan:**
  - **Wave R2-1:** Compiler/runtime kind `64`, `TC+73728..73759`, `ExtBytesRegistry`, 16 GC/transfer/ACR sites + pre-scan, Wasm32 `"has-ext-bytes"` gating, `make templates`, `Stage-2 == Stage-3`, Lean theorems, and full GC/freeze/ACR/overlap/quarantine/non-ABA test suite.
  - **Wave R2-2:** R1 direct-handle migration in `adm_core.c`, POSIX `mmap` adapter, paginated manifest streaming, `OP-OPEN-DEFS`, `<= 1 MiB` chunked fallback (native + Web OPFS), and in-place `ADMS`/`ADME` CRC verification.
  - **Wave R2-3:** Complete segment consumer migration, acyclic `search_view.aln` + paired `ADMF`+`ADMD` recovery, `<= 1 MiB` checkpoint-output streaming (incl. `5 MiB` search segment, cancellation, write-vs-flush fault, `DUR-MODE-NONE`, and Web OPFS tests), 4-arm matched benchmarks, and doc/chart sync.
