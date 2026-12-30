<p>
<picture>
<source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-db-icon-dark.svg">
<source media="(prefers-color-scheme: light)" srcset="../../assets/alien-db-icon.svg">
<img src="../../assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
</picture>
</p>

# Runtime Request R2 Phase 2 Addendum: Zero-Copy `ADMH v1` Vector `mmap` Views and `ADMS v2` 64 KiB Block-CRC Lazy-Verified Cold Reopen

- **Status**: Approved (v8.1; independent reviewer + independent reviewer `APPROVE`, independent-reviewer Sol Round 8 clarifications `R8-01..04` folded under [`docs/design-review.md`](../../design-review.md)).
- **Parent design**: [`alien-ext-bytes-r2-design.md`](alien-ext-bytes-r2-design.md) (approved v15; Waves R2-1..R2-3 landed).
- **Scope**:
  - **Part 1 (`VectorSegView` for Standalone `ADMH v1`):** Zero-copy `ext-bytes` POSIX `mmap` views over existing `ADMH v1` HNSW snapshots via `adm_db_vec_{reopen_file,rebuild,drop,export_file}` (`lib/db_mobile/vector_mods/vector_seg_view.aln`), retaining legacy ADMQ `OP-MAINTAIN` actions `25`/`26`.
  - **Part 2 (`ADMS v2` for `SEG-KIND-ROWS` `ADRS v2`):** Opt-in 64 KiB plain 4-byte block-CRC32C envelope (`ADMS v2` + `ADMB` footer) + opaque `VerifiedView`/`VerifiedCache` + lazy P5 bisect eliminating eager `O(file_size)` CRC and `O(nrows)` open scans.
  - **Formal verification & benchmarks:** 7 new Init-only Lean 4 public theorems (`0 sorry`) + `SearchSegViewValid`/`decAdmfOpenView` live-layout fix in [`DbMobileProofs.lean`](../../../bench/verify/db_mobile/DbMobileProofs.lean), and matched isolated-process benchmarks in [`r2_reopen_driver.aln`](../../../bench/db_mobile/r2_reopen_driver.aln).

## Contents

1. [Goals, Non-Goals, and Compatibility Contract](#1-goals-non-goals-and-compatibility-contract)
2. [Part 1: Standalone `ADMH v1` Zero-Copy HNSW Vector `ext-bytes` `mmap` View (`VectorSegView`)](#2-part-1-standalone-admh-v1-zero-copy-hnsw-vector-ext-bytes-mmap-view-vectorsegview)
3. [Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen (`SEG-KIND-ROWS` `ADRS v2`)](#3-part-2-opt-in-adms-v2-64-kib-block-crc32c-lazy-verified-cold-reopen-seg-kind-rows-adrs-v2)
4. [Formal Verification Plan (Lean 4)](#4-formal-verification-plan-lean-4)
5. [Benchmark Methodology, Test Matrix, and Wave Plan](#5-benchmark-methodology-test-matrix-and-wave-plan)

## 1. Goals, Non-Goals, and Compatibility Contract

- **Motivation & baselines:** R2 Wave 1 cut `rows_100k_evicted` `open_anon_kib` by `23.9x` (`22,108 -> 924 KiB`, [`results_r2_mmap.json`](../../../bench/db_mobile/results_r2_mmap.json) ), leaving two bottlenecks: (1) eager whole-file CRC + `MADV_RANDOM` single-page faults ([`adm_store_posix_s.als`](../../../ext/db_mobile/core/adm_store_posix_s.als)) + `O(nrows)` scans (`81.834 ms` evicted vs SQLite `1.827-2.620 ms` ), and (2) heap-materialized
  `ADMH v1` snapshots (`15.82 MiB` 10k x 384-dim takes `43.2 MiB` `VmHWM` in [`results_w7_vector.json`](../../../bench/db_mobile/results_w7_vector.json) / [`bench_w7_vector.aln`](../../../bench/db_mobile/bench_w7_vector.aln) ).
- **Performance & parity hypotheses:**
  - `VectorSegView` (10k x 384-dim `15.82 MiB`): retained heap metadata `~42.5 KiB`, `RssAnon < 4 MiB`, warm reopen `< 3 ms` under `ADM_VEC_IMPORT_INPLACE_IMMUTABLE`, exact `vc/vec-scalar-dist` `f64` parity on shared PKs & `exact = true`, `recall_at_10 >= 0.9900`, ANN p50/p99 `<= 0.14 / 0.22 ms` (optional Wave P2-1b `lanes-certified == true`).
  - `ADMS v2` `rows_100k_evicted`: `open_ms <= 20 ms`, `open_through_q1 <= 25 ms`, cumulative `open + q1 + q100 <= 32 ms`, calibrated by Wave P2-2a `madvise` spike; 100% per-64 KiB block verification on first committed access (`STATUS-CORRUPT = 914` / `ADM_ERR_CORRUPT`).
- **Compatibility, crypto & compiler scope:**
  - Zero migration for existing `ADMN v1`/`ADMS v1`/`ADMH v1`/`ADME v1`. `ADMS v2` is opt-in (`seg_format = 2`), gated by bidirectional `ADMN-FEAT-ADMS-V2 = 0x0001` in header `r1` (`ADMS v1 <= 67,108,948 B`; `ADMS v2 SEG-KIND-ROWS <= 67,113,060 B`).
  - Zero crypto edits ([`seal.aln`](../../../lib/db_mobile/seal.aln) untouched, `CRYPTO_HITS = 0`; sealed databases stay inner `ADMS v1`).
  - Wave P2-1a and P2-2 need zero compiler/runtime changes (`rt_ext_bytes_crc32c` in [`src/air/rt/xa_air_rt_w1_data_siv.aln`](../../../src/air/rt/xa_air_rt_w1_data_siv.aln) untouched; [`src/xa_air_rt_w1_num.aln`](../../../src/xa_air_rt_w1_num.aln) explains why per-lane `bits->f64` is avoided). Optional Wave P2-1b adds two unaligned-LE general-purpose leaves (`ext-bytes-f32-{dot,l2}-at`, GC-capable AIR P1, gated strictly on `lanes-certified == true`,
    `0 B` Wasm32 delta on non-full profiles via [`src/be/wasm/xa_be_wasm_vec.aln`](../../../src/be/wasm/xa_be_wasm_vec.aln) ).
- **Deferrals:** Manifest-tracked `SEG-KIND-VECTOR` checkpoints and lazy `ADMF` search reopen ([`search_attach.aln`](../../../lib/db_mobile/search_mods/search_attach.aln)) remain deferred to future addenda. CRC32C remains non-cryptographic (use `ADME v1` for active tampering).

## 2. Part 1: Standalone `ADMH v1` Zero-Copy HNSW Vector `ext-bytes` `mmap` View (`VectorSegView`)

- **Exact `ADMH v1` layout reuse (`lib/db_mobile/vector_mods/vector_seg_view.aln` over
  [`vector_seg.aln`](../../../lib/db_mobile/vector_mods/vector_seg.aln) /
  [`admh-decode`](../../../lib/db_mobile/vector_mods/vector_seg.aln#L1384)):** 80 B header -> canonical `f32`/`f64` vector section
  -> CSR graph (`levels`, `l0_off`/`l0_nbr`, `up_off`/`up_nbr`) -> PK section (`node_pks` 24 B + strictly-ascending
  `sorted_pk_ord` 12 B) -> tombstone bitmap -> 4 B LE CRC32C trailer.
- **Fail-closed open (`admh-open-view-ext`):** Length preflight (`84..67,108,864 B`) -> in-place hardware CRC32C -> checked u60 header & section bounds + zero padding gaps -> single-pass `levels` /`up-base` (`40 KiB` `i32-vec` ), exact `tomb_off` popcount, and global `node_pks <-> sorted_pk_ord` bijection certification. Default `certify-lanes = false` validates visited CSR edges (incl. duplicate edges) & lanes lazily;
  `ADM_VEC_IMPORT_CERTIFY_LANES` (and legacy `action 26` ) certifies all lanes + CSR upfront.
- **Distance evaluation & 3-regime filtered CSR planner ([`vector.aln`](../../../lib/db_mobile/vector_mods/vector.aln)):** Separate canonical `f32` (`flags=0`) vs pre-demotion `f64` (`flags=1`) validators (enforced unconditionally on `vec-rebuild-shards` and clean export); bit-identical `vc/vec-scalar-dist` for `exact = true` and final ANN rescoring; reusable `1.25 KiB` visited bitset, bridge-node traversal through tombstoned/disallowed nodes,
  3-regime selectivity planner (`Plan 0` empty, `Plan 1` prefilter exact, `Plan 2` ACORN 2-hop, `Plan 3` widened beam), `(score ASC, pk ASC)` tie-break, and `O(log N)` `vseg-find-pk` binary search.
- **`VecSidecar` redesign & single-`ShardMapped` state machine:** `VecShardBacking = ShardHeap | ShardMapped(view, fixed_u8_overlay_bm, ov_count)`. At most 1 `ShardMapped` per sidecar (bypassing `vec-shard-cap-for-dim` for mapped shards; zero `pk-map` entries for mapped PKs; empty `ADMH v1` preserves `[0, 0]` per [`step_test.aln`](../../../tests/db_mobile/step_test.aln) ); mapped shards charge only `~42.5 KiB` fixed heap metadata (0
  growth on delete); peak `old + new` admission on replacement; inline `action 25` capped at `4,194,274 B` ([`proto.aln`](../../../lib/db_mobile/proto.aln), [`step_full.aln`](../../../lib/db_mobile/step_full.aln) , preserving legacy `ADMV` fallback) while `adm_db_vec_export_file` handles up to `64 MiB` `ADMH v1`.
- **Host C API & safe staging lifecycle ([`adm_core.h`](../../../ext/db_mobile/core/adm_core.h)):** `adm_db_vec_{reopen_file,rebuild,drop,export_file}` with flags `COPY_ON_MUTABLE (0)` (private `0400` `<edition_dir>/vec_staging/`, rejected on sealed/read-only handles, crash-orphan-reclaimed under `flock` ), `INPLACE_IMMUTABLE (1)` (also admitted on read-only handles), and `CERTIFY_LANES (2)`. Pinned `parent_dirfd` + OS-native
  non-reading ancestry check (`O_PATH` Linux/Android, `fcntl(F_GETPATH)` Apple, `fstatat("..")` fallback) + `O_NOFOLLOW` /`renameat` prevents edition overlap and pathname TOCTOU. Owner-bound commit protocol, `op_mu` -locked raw-exec guard (`act == 30` and mapped `actions 20/24/26/27` ), and strict `may_unmap` (`TC.ffi_depth == 0`) vs `may_unlink` (`FALSE` on `VEC_IMPORT_EXTERNAL` ) separation.

## 3. Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen (`SEG-KIND-ROWS` `ADRS v2`)

- **Format & bidirectional `ADMN-FEAT-ADMS-V2` ([`segment.aln`](../../../lib/db_mobile/segment.aln)):** Outer `"ADMS"` `version = 2` restricted strictly to `SEG-KIND-ROWS (2)` carrying `ADRS v2`. Feature bit `0` in `ADMN v1` header `r1` (`r1 & 1 == 1 <=> any listed seg is v2`) forces old v1 readers to fail closed (`SegBadPadding`/`SegBadVersion`) without silent slot rollback; recomputed at all 7 manifest construction sites.
- **Canonical wire layout & pre-publication readback:** 80 B header + `payload_len` partitioned into `n_blocks = (payload_len + 65535) >> 16` (`0..1024`) 64 KiB blocks + trailing `ADMB` footer (`"ADMB"`, `block_size=65536`, `n_blocks`, `entry_fmt=0`, `n_blocks x 4 B` `CRC32C(0, block)`, trailing 4 B `meta_crc32c = CRC32C(hdr || footer)` ). File size `100..67,113,060 B`; `SegEntry.crc32c == meta_crc32c`. Mandatory 3-way
  pre-publication raw-file readback verification across native `mmap`, native non-`mmap`, and Web/OPFS before `OP-WRITTEN` and manifest publish.
- **ABI-safe `AdmOpenOptsV2` & atomic `seg_format` policy:** Version/size-tagged `AdmOpenOptsV2` (`open_verify in {DEFAULT, FULL, LAZY_BLOCK}`, `seg_format_override in {0, 1, 2}` ) + `adm_db_open_with_opts2` + `adm_db_set_seg_format` (`OP-MAINTAIN` action `30` ). `Engine.seg-format` is single source of truth; atomic `ckpt_in_flight` returns `ADM_ERR_BUSY (-20)` immediately during checkpoints; raw action `30` blocked on native and Web
  (`worker.mjs` immutable `args` snapshot); switching `1 -> 2` atomically re-admits storage reserve.
- **Unforgeable `VerifiedView` + `VerifiedCache` (`lib/db_mobile/verified_view.aln`):** Sole creator of both types (zero exported raw constructors, no `vv-from-eager` ). `vv-open-eager` wraps `sg/adms-decode-ext`; `vv-open-lazy` checks `ADMB` + `meta_crc32c` (`<= 4,192 B`) and registers `(id -> VerifiedEntry(entry-raw, zeroed-bitmap))` under owner-bound `vcache` (`owner-id`, monotonic `gen-tag` ). Every lazy read checks
  `vv.owner-id == vcache.owner-id`, entry presence, AND O(1) identity-only `(equal entry-raw vv.raw)` ([`docs/api-reference.md`](../../api-reference.md)) catching forked-cache reuse. Pure `vcache` threaded across all row readers (eliminating lossy `en/tablesnap-rows`, preserving `ffi-handle-get` fast path on warm hits); field-preserving `R2ExtState` helpers + `verified-blocks` root eviction before `may_unmap`.
- **Unified status contract & degraded read-only quarantine:** Freezes `STATUS-CORRUPT = 914 -> ADM_ERR_CORRUPT (-6)` (`ADM-ABI-ERR-CORRUPT = -14`), `913 -> ADM_ERR_BUSY (-20)`, `110 -> ADM_ERR_QUOTA_FULL (-10)`, `1 -> ADM_ERR_CAPACITY_EXCEEDED (-11)` across C, Web, Swift, and Kotlin. Runtime corruption in `PHASE-READY` latches `corrupt-segs`, rejecting all subsequent writes, checkpoints, and reads touching quarantined segments (`914`).
- **Staged lazy open, exact lazy P5 bisect & `madvise` :** `row-seg-open-view-ext-lazy` verifies `[0, 24)` then `[24, rows_off)` (`~68 KiB` I/O on 100k-row table). `bsearch-exact-lazy` (`[lo, hi]`) and `bsearch-lower-lazy` (`[lo, hi)`) track tightest visited pivots `(lo-pk, hi-pk)` and verify immediate neighbors (`<= Nat.log2 nrows + 1` pivots + `<= 2` neighbor reads); checkpoints run mandatory `vv-verify-all-blocks`. Sealed
  ingress/egress forbids inner `ADMS v2`; `adm_store_posix_s.als` switches eager `ADMS v1` /`v2` to `MADV_NORMAL` and isolates lazy `madvise` hints strictly to `ADM_OPEN_VERIFY_LAZY_BLOCK`.

## 4. Formal Verification Plan (Lean 4)

Seven new Init-only public theorems (`0 sorry`, `0 axiom`, `#print axioms` audited in [`DbMobileProofs.lean`](../../../bench/verify/db_mobile/DbMobileProofs.lean), `make verify-db-mobile`) plus live-layout alignment:

1. `admh_mmap_section_bounds_no_overflow`: proves `AllReadsInBounds` on all `decAdmhOpenView` paths, disjointness, alignment, and 64-bit/32-bit address safety.
2. `admh_csr_neighbor_in_bounds`: proves CSR slice checks imply in-bounds vector, `node_pks`, and `tomb` reads for every neighbor `v`.
3. `p5_adms_v2_segment_decoder_safe`: total bounds safety of `ADMS v2` + `ADMB` decoder on any buffer.
4. `adms_v2_block_range_cover_sound`: every byte in `[off, off + len)` belongs to a verified block `b in [b_lo, b_hi] < n_blocks` with in-bounds `block_crc[b]`.
5. `adms_v2_verified_view_read_domination`: sole-minting domination for eager and lazy views plus sequential, cross-owner, and forked-cache non-aliasing.
6. `adms_v2_lazy_bisect_terminates_and_bounds_safe`: `<= Nat.log2 nrows + 1` termination, bounds safety (never reading `pk(nrows)`), and pivot/neighbor strict-monotonicity checks for both `bsearch_exact_lazy` and `bsearch_lower_lazy`.
7. `ext_bytes_lifecycle_unmap_unlink_safe`: proves `verified_blocks` eviction, zero surviving roots + `ffi_depth == 0` before `may_unmap`, `revoke == 0` before `may_unlink`, and `may_unlink == false` for `VEC_IMPORT_EXTERNAL`.
8. **Existing-model alignment:** Fixes all mismatched `decAdmfOpenView` offsets in `DbMobileProofs.lean` to match live `search_attach.aln` with a canonical `ADMF v1` differential fixture.

## 5. Benchmark Methodology, Test Matrix, and Wave Plan

- **Matched isolated-process benchmarks (`bench/db_mobile/r2_reopen_driver.aln`, `>= 5` quiet runs, `mincore_res == 0` ):** Fixes SQLite `q1_ms` materialization & `open_through_q1_ms` parity; adds 6-arm `rows_100k_{evicted,warm}_v2` (`alien_v1_mmap_{random,normal}`, `alien_v2_{full,lazy}_mmap_on`, `sqlite3_mmap_{0,512m}` ) with open-phase breakdown timers and FNV-1a parity hash `"cafaa6c8eb0726bb"`, plus 3-arm `vector_10k_384d_mmap`
  (`alien_admh_v1_{mmap,heap_view,admv_heap}`) and `600 x 384` `VecSidecar` parity fixture.
- **Negative, corruption & cross-target test matrix (`tests/db_mobile/run_db_mobile_tests.aln`, `make test-sanitizers` ):** Covers `ADMS v2` block-0/mid/tail/footer/multi-block-ADSC/hidden-delta flips, size boundaries (`100 B`..`67,113,061 B`), `ADMN-FEAT-ADMS-V2` survival & mismatch, atomic `seg_format` /`ckpt_in_flight`/Web snapshot, sealed rejection, `0` `MADV_WILLNEED` isolation, C/Swift/Kotlin/Web status maps,
  forked-cache/cross-owner `VerifiedCache`, forged-CRC bisect inversions, `ADMH v1` CSR/lane/bridge/ancestry/staging faults, and x86-64/AArch64/Wasm32 parity.
- **Waves:** Wave P2-1a (`VectorSegView`, `VecSidecar`, C APIs, zero runtime edits) -> optional Wave P2-1b (`ext-bytes-f32-{dot,l2}-at` if ANN p50 `> 0.15 ms`) -> Wave P2-2a (`madvise` phase-timing spike) -> Wave P2-2b (`ADMS v2`, `VerifiedView`/`VerifiedCache`, lazy bisect, quarantine, 7 Lean proofs + `decAdmfOpenView` fix) -> Wave P2-3 (6-arm + 3-arm benchmarks, sanitizers, doc/chart sync).
