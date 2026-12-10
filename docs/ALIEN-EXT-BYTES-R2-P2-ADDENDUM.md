<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2 Phase 2 Addendum: Zero-Copy `ADMH v1` Vector `mmap` Views and `ADMS v2` 64 KiB Block-CRC Lazy-Verified Cold Reopen

- **Status**: draft v1, under 3-way adversarial design review ([`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md)).
- **Parent design**: [`docs/ALIEN-EXT-BYTES-R2-DESIGN.md`](ALIEN-EXT-BYTES-R2-DESIGN.md) (approved v15; Waves R2-1 through R2-3 landed).
- **Scope**:
  - **Part 1 (`VectorSegView`)**: zero-copy `ext-bytes` POSIX `mmap` views over existing `ADMH v1` persistent HNSW vector snapshots (`lib/db_mobile/vector_seg_view.aln`, `lib/db_mobile/{vector_seg,vector,step_full,step_open,profile_full_native}.aln`, `ext/db_mobile/core/{adm_core,adm_store_posix}.c`).
  - **Part 2 (`ADMS v2`)**: opt-in 64 KiB block-CRC32C segment envelope (`ADMS v2` + `ADMB` footer) enabling `< 2 ms` cold evicted reopen while enforcing 100% per-64 KiB block CRC32C verification before any byte is read (`lib/db_mobile/{segment,recover,row_seg_view,search_attach,engine,step_state,step_open,step_core,step_local,ffi_lib}.aln`, `ext/db_mobile/core/{adm_core.h,adm_core.c,adm_store_posix.c}`).
  - **Formal verification**: five new Init-only Lean 4 proof obligations (`0 sorry`, `0 axiom`) in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean).
  - **Benchmarks & tests**: isolated-process 4-arm reopen additions to [`bench/db_mobile/bench_r2_reopen.c`](../bench/db_mobile/bench_r2_reopen.c) plus full corruption, lifecycle, sanitizer, AArch64, and Wasm32 tests.
- **Review gate**: follows [`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md). No implementation starts until 3-way panel approval (or Neon decision authority) lands on `main`.

## Contents

1. [Goals, Non-Goals, and Compatibility Contract](#1-goals-non-goals-and-compatibility-contract)
2. [Part 1: `ADMH v1` Zero-Copy HNSW Vector `ext-bytes` `mmap` View (`VectorSegView`)](#2-part-1-admh-v1-zero-copy-hnsw-vector-ext-bytes-mmap-view-vectorsegview)
3. [Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen](#3-part-2-opt-in-adms-v2-64-kib-block-crc32c-lazy-verified-cold-reopen)
4. [Formal Verification Plan (Lean 4)](#4-formal-verification-plan-lean-4)
5. [Benchmark Methodology, Test Matrix, and Wave Plan](#5-benchmark-methodology-test-matrix-and-wave-plan)

---

## 1. Goals, Non-Goals, and Compatibility Contract

### 1.1 Motivation and Verified Baselines

R2 Wave 1 eliminated dirty anonymous heap copies for `ADRS v2` row segments (`rows_100k_evicted` `open_anon_kib` fell from `22,108 KiB` to `924 KiB`, a `23.9x` reduction in [`bench/db_mobile/results_r2_mmap.json`](../bench/db_mobile/results_r2_mmap.json)), leaving two measured Phase 2 gaps:

- **Eager full-file CRC32C on evicted `ADMS v1` segments**: in [`bench/db_mobile/results_r2_mmap.json`](../bench/db_mobile/results_r2_mmap.json) (`rows_100k_evicted`, `mincore_res = 0`), `alien_mmap_on` takes **`81.834 ms`** to reopen `9.5 MiB` of evicted `ADRS v2` data (vs `8.793 ms` warm and SQLite3's **`1.827 ms`** with `mmap_size = 512 MiB` / **`2.620 ms`** with `mmap_size = 0`) because `ADMS v1` verifies one whole-file CRC32C and `RowSegView` runs eager `O(nrows)` PK/offset scans on open.
- **Heap-materialized `ADMH v1` HNSW vector snapshots**: in [`bench/db_mobile/results_w7_vector.json`](../bench/db_mobile/results_w7_vector.json) (`dim_384`, 10k vectors, `admv_bytes = 16,590,438 B` = `15.82 MiB`), `admv_file_reopen_ms` is **`52.613 ms`** (`37.206 ms` in-memory `admv-decode`) because `admv-decode` copies the raw `ADMH` file into a GC `str`, unpacks `n_nodes * padded_rw(dim)` floats into a new `f32-vec` slab, expands CSR adjacency lists into an `i32-vec` graph, and builds a 10k-entry `pk-to-ord` HAMT. (The recorded `peak_vmhwm_kb = 489,516 KiB` = `478.0 MiB` in [`bench/db_mobile/bench_w7_vector.aln`](../bench/db_mobile/bench_w7_vector.aln) comes from a single process holding corpus build, flat oracle, live HNSW, serialized bytes, and two decoded copies simultaneously; Section 5.1 adds a matched isolated-process `mmap_on` vs `mmap_off` reopen benchmark so memory savings are measured apples-to-apples.)

### 1.2 Concrete Performance and Memory Targets

All targets are experimental hypotheses verified on quiet Linux x86-64 hosts under the isolated-process protocol of Section 5.1:

- **`ADMH v1` `mmap` 10k x 384-dim (`VectorSegView`)**:
  - isolated-process `peak_vmhwm_kb` **`< 25 MiB`** (`< 25,600 KiB`, with dirty `RssAnon < 4 MiB`, vs `489,516 KiB` whole-process W7 baseline, `> 19x` reduction, and `> 2.5x` lower `VmHWM` / `> 10x` lower `RssAnon` than isolated-process heap `admv-decode`);
  - cold reopen **`< 3 ms`** (down from `52.613 ms` file reopen: warm standalone `ADMH v1` via in-place hardware CRC32C, AND evicted `ADMS v2`-wrapped `SEG-KIND-VECTOR` via lazy block-CRC);
  - **bit-identical** ANN top-k PKs, f64 scores, and `recall_at_10` (`0.9900` on the W7 384-dim corpus) vs `AdmvIndex`.
- **`ADMS v2` 64 KiB block-CRC lazy-verified cold reopen**:
  - `rows_100k_evicted_lazy_v2` (`mincore_res == 0`) cold reopen **`< 2 ms`** (down from `81.834 ms`, matching SQLite3's `1.827-2.620 ms`) with `open_anon_kib < 1,200 KiB` and bit-identical `parity_hash = "cafaa6c8eb0726bb"`;
  - `search_100k_evicted_lazy_v2` (`ADMF v1` inside `ADMS v2`, `mincore_res == 0`) cold reopen **`< 2 ms`** with bit-identical `pref12-top200` and BM25 parity hashes;
  - **100% per-64 KiB block CRC32C verification** before any byte in a block is read, failing closed with `EngBadPayload` on any bit flip.

### 1.3 Strict Backward Compatibility, Crypto, and Compiler Scope

- **Zero migration for all existing formats**: existing `ADMN v1`, `ADMS v1`, `ADRS v2`, `ADMF v1`, `ADMD v1`, `ADMH v1`, and `ADME v1` files open cleanly without migration.
  - `ADMN v1` wire layout is **100% unchanged** (`SegEntry.length` is already `u60`; `SegEntry.crc32c` is already `u32`). Only the validation ceiling in `lib/db_mobile/segment.aln` (`ADMS-V2-MAX-FILE-BYTES = 67,113,060`) widens by `4,112 B` to accommodate `ADMS v2`'s trailing `ADMB` footer on a max-size 64 MiB payload.
  - `ADMS v2` emission is strictly **opt-in** (`seg_format = 2`; default remains `ADMS v1` so databases never silently break older v1-only readers).
- **Zero crypto changes**: [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) and all cryptographic modules are **completely untouched** (`CRYPTO_HITS = 0`; `alien crypto` owns crypto).
- **Zero new AIR opcodes; optional minimal general-purpose SIMD/scalar leaves justified**:
  - **Wave P2-1a and Wave P2-2 require zero compiler or runtime changes**: they reuse R2 Wave 1 `ext-bytes` (kind `64`), per-TC table (`TC+73728..73759`), `ExtBytesRegistry`, and all 14 existing `rt_ext_bytes_*` leaves ([`src/xa_air_rt_w1_data_siv.aln`](../src/xa_air_rt_w1_data_siv.aln)) as-is.
  - **Distance-evaluation trade-off for `ADMH v1` (`VectorSegView`)**:
    - Pure `ext-bytes-u32-at` + `bits->f64` per lane is **rejected** for the hot loop because any IEEE-754 `f64` value with `|x| >= 2^-767` has bit representation `>= 2^60`, forcing a BigInt heap allocation on every lane (384 BigInt allocations per visited candidate = `~192,000` BigInts per 500-node query).
    - **Wave P2-1a baseline (zero runtime changes)**: for each visited node `u`, materialize its single `dim * 4` byte row (`1,536 B` for 384-dim) via `(ext-bytes-to-str raw row-off (* dim 4))` -> `(bytes-to-f32-vec ...)` -> `vc/vec-scalar-dist`. Zero BigInts, bit-identical scores, `< 25 MiB` `VmHWM` (`~1.5 MiB` transient nursery per query), `~0.25-0.40 ms` per query.
    - **Wave P2-1b optional optimization (two tiny general-purpose `ext-bytes` leaves, zero new AIR opcodes, `0 B` Wasm32 delta when unused)**: add `(ext-bytes-f32-dot-at (v ext-bytes) (byte-off i64) (q f32-vec) (dim i64)) -> f64` and `(ext-bytes-f32-l2-at (v ext-bytes) (byte-off i64) (q f32-vec) (dim i64)) -> f64` in `src/xa_air_rt_w1_data_siv.aln` (gated behind `"has-ext-bytes"` on `wasm32` per R2 Section 4.4). Both enforce exact R2 check order (type -> owner/liveness -> overflow-safe bounds `byte_off >= 0 && dim >= 0 && dim <= (f32-vec-len q) && dim <= 2^28 && dim * 4 <= byte_len && byte_off <= byte_len - dim * 4` -> sandbox fuel when `sandbox == 2`), drop all raw pointers before `rt_f64_box` (GC-capable, AIR Rule P1), and accumulate in **exact left-to-right `f64` order** matching `vc/vec-scalar-dist` ([`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln) (`:281-314`)) bit-for-bit across x86-64, AArch64, and `wasm32` with **zero heap copy per visited node** (`~120 ns` / 384-dim row -> `~0.08-0.12 ms` ANN p50, matching or beating heap `AdmvIndex`'s `0.119 ms`).

### 1.4 Non-Goals

- No change to `ADMH v1` on-disk layout (vectors remain contiguous f32/f64, CSR graph remains `levels`/`l0_off`/`l0_nbr`/`up_off`/`up_nbr`).
- No `ADMS v2` double-wrapping of sealed `ADME v1` segments (`ADME v1` already provides 64 KiB AEAD chunk authentication).
- No `sigsetjmp`/`longjmp` `SIGBUS` handler (R2 Section 5.3 OS fault boundary unchanged).
- No cross-thread sharing of host-mapped `ext-bytes` or mutable global verification bitsets.
- No cryptographic claim for CRC32C (`ADMS v2` detects accidental corruption and storage bit-rot; active adversaries require `ADME v1`).

---

## 2. Part 1: `ADMH v1` Zero-Copy HNSW Vector `ext-bytes` `mmap` View (`VectorSegView`)

### 2.1 Exact Reuse of `ADMH v1` Binary Layout

`VectorSegView` (in new pure module `lib/db_mobile/vector_seg_view.aln`, keeping `lib/db_mobile/vector_seg.aln` below the 2,000 LOC cap) reads the exact existing `ADMH v1` binary format emitted by `admv-encode` / `admh-encode` ([`lib/db_mobile/vector_seg.aln`](../lib/db_mobile/vector_seg.aln) (`:522-650`)):

- **80-byte aligned header (`0..80`, 20 LE `u32` words)**:
  - `+0`: magic `"ADMH"` (`4 B`), `+4`: `version = 1`, `+8`: `tid`, `+12`: `col_id`, `+16`: `dim` (`1..4096`), `+20`: `metric` (`0=L2, 1=cosine, 2=dot`), `+24`: `M` (`2..255`), `+28`: `ef_con` (`1..65536`), `+32`: `max_level` (`i32`, `-1` if `n_nodes == 0`, else `0..64`), `+36`: `entry_point` (`i32`, `-1` if `n_nodes == 0`, else `0..n_nodes-1`), `+40`: `n_nodes`, `+44`: `n_live` (`0..n_nodes`), `+48`: `vec_off` (`80`), `+52`: `graph_off`, `+56`: `pk_off`, `+60`: `tomb_off`, `+64`: `flags` (`0=f32, 1=f64`), `+68`: `prng_state`, `+72`: `total_upper_layers`, `+76`: `reserved` (`0`).
- **Vector section (`vec_off .. graph_off`)**: `n_nodes * dim` contiguous canonical IEEE-754 f32 (`flags=0`, `4 B/lane`) or f64 (`flags=1`, `8 B/lane`) lanes, zero-padded to `graph_off = align8(vec_off + n_nodes * dim * lane_bytes)`.
- **CSR graph section (`graph_off .. pk_off`)**:
  - `levels`: `n_nodes` `u8` bytes at `graph_off`, zero-padded to `lvl_pad = align4(n_nodes)`;
  - `l0_off`: `(n_nodes + 1)` LE `u32` at `l0_off_pos = graph_off + lvl_pad`, with `l0_off[0] == 0` and `e0 = l0_off[n_nodes] <= n_nodes * 2 * M`;
  - `l0_nbr`: `e0` LE `u32` at `l0_nbr_pos = l0_off_pos + (n_nodes + 1) * 4`;
  - `up_off`: `(total_upper_layers + 1)` LE `u32` at `up_off_pos = l0_nbr_pos + e0 * 4`, with `up_off[0] == 0` and `eu = up_off[total_upper_layers] <= total_upper_layers * M`;
  - `up_nbr`: `eu` LE `u32` at `up_nbr_pos = up_off_pos + (total_upper_layers + 1) * 4`, zero-padded to `pk_off = align8(up_nbr_pos + eu * 4)`.
- **PK mapping section (`pk_off .. tomb_off`)**:
  - `node_pks`: `n_nodes` 24-byte records `(pk:i61_le, tok_a:i61_le, tok_b:i61_le)` at `pk_off`;
  - `sorted_pk_ord`: `n_nodes` 12-byte records `(pk:i61_le, ord:u32)` strictly ascending by `pk` at `sorted_pk_off = pk_off + n_nodes * 24`;
  - zero-padded to `tomb_off = align8(pk_off + n_nodes * 36)`.
- **Tombstone bitmap (`tomb_off .. body_len`) + trailing CRC32C (`body_len .. body_len + 4`)**:
  - `tbytes = (n_nodes + 7) >> 3` bytes (unused trailing bits in last byte must be `0`), followed by 4-byte LE Castagnoli CRC32C over `[0 .. body_len)`.

### 2.2 O(1) Header, Section-Bounds Validation, and Compact `up-base` Index on Open

`admh-open-view-ext(raw, host-mapped, vblk-spec, vblk-bm, open-verify)` validates the snapshot without copying vector slabs, CSR neighbor arrays, PK tables, or building a `pk-to-ord` HAMT:

1. **Integrity verification mode**:
   - **Standalone `ADMH v1` (`vblk-spec == nil`) or `ADMS v2` with `openVerify = full`**: computes `(ext-bytes-crc32c 0 raw 0 (- n 4))` in place (hardware SSE4.2 / AArch64 CRC32) and requires equality with `(ext-bytes-u32-at raw (- n 4))`.
   - **`ADMS v2`-wrapped `SEG-KIND-VECTOR` with `openVerify = lazy-block`**: `ADMS v2`'s manifest-bound `ADMB` block-CRC table covers every 64 KiB block of the `ADMH v1` payload; open verifies only the blocks touched by steps 2-4 below (typically `<= 4` blocks = `<= 256 KiB` -> `< 3 ms` even completely evicted), and every subsequent vector, CSR, PK, or tombstone read verifies its overlapping 64 KiB block(s) before dereference.
2. **Header & overflow-free section-bounds checks (O(1))**:
   - Require `n >= 84`, `"ADMH"` magic, `version == 1`, `reserved == 0`, valid `metric`, `1 <= dim <= 4096`, `2 <= M <= 255`, `1 <= ef_con <= 65536`, `flags in {0, 1}`, `0 <= n_live <= n_nodes`, `vec_off == 80`.
   - If `n_nodes == 0`: require `max_level == -1`, `entry_point == -1`, `total_upper_layers == 0`.
   - If `n_nodes > 0`: require `0 <= max_level <= 64`, `0 <= entry_point < n_nodes`, `0 <= total_upper_layers <= checked_mul(n_nodes, max_level)`.
   - Checked u60 section equations: `align8(80 + n_nodes * dim * lane_bytes) == graph_off`, `graph_off <= pk_off`, `align8(pk_off + n_nodes * 36) == tomb_off`, `tomb_off + ((n_nodes + 7) >> 3) + 4 == n`, plus `n_nodes * padded_rw(dim) <= 16,777,216` and `checked_graph_lanes(n_nodes, M, total_upper_layers) <= 16,777,216`.
3. **CSR sub-section endpoints (O(1))**:
   - Compute `l0_off_pos = graph_off + align4(n_nodes)`, `l0_nbr_pos = l0_off_pos + (n_nodes + 1) * 4`; verify `l0_nbr_pos <= pk_off`, `l0_off[0] == 0`, `e0 = l0_off[n_nodes] <= n_nodes * 2 * M`.
   - Compute `up_off_pos = l0_nbr_pos + e0 * 4`, `up_nbr_pos = up_off_pos + (total_upper_layers + 1) * 4`; verify `up_nbr_pos <= pk_off`, `up_off[0] == 0`, `eu = up_off[total_upper_layers] <= total_upper_layers * M`, and `align8(up_nbr_pos + eu * 4) == pk_off`.
   - Verify zero padding in `[vec_end..graph_off)`, `[graph_off+n_nodes..l0_off_pos)`, `[up_nbr_pos+eu*4..pk_off)`, `[pk_off+n_nodes*36..tomb_off)` (in `full` mode; checked lazily on block verification in `lazy-block` mode).
4. **Compact `up-base` prefix-sum index (only `4 * n_nodes` B = `40 KiB` for 10k nodes)**:
   - Because `ADMH v1` stores `levels[0..n_nodes)` (`1 B/node`) rather than per-node offsets into `up_off`, open scans `levels[0..n_nodes)` (`10 KiB` = 1 block for 10k nodes, `~15 us`) once to verify `levels[u] <= max_level`, `sum(levels) == total_upper_layers`, `max(levels) == max_level`, and `levels[entry_point] == max_level`, while filling `up-base : i32-vec` (`up-base[u] = sum_{i < u} levels[i]`) for O(1) upper-layer CSR indexing.
   - In `full` mode, open also validates `tomb_off` trailing unused bits and tombstone count `n_nodes - tcnt == n_live`, CSR offset/neighbor invariants, and canonical f32/f64 lanes in place over `ext-bytes` (zero slab copy). In `lazy-block` mode, CSR offsets/neighbors, vector lanes, PKs, and tombstones are validated fail-closed on every access.

### 2.3 Zero-Copy Distance Evaluation and CSR Graph Traversal

`VectorSegView` stores only the 48-byte `ext-bytes` descriptor, `AdmvHeader`, the precomputed validated offsets (`l0-off-pos`, `l0-nbr-pos`, `e0`, `up-off-pos`, `up-nbr-pos`, `eu`, `sorted-pk-off`, `tomb-bytes`), `up-base : i32-vec`, `host-mapped : bool`, optional `VerifiedBlockSpec`, and `lazy-mode : bool`:

- **Zero heap copy of vectors or CSR adjacency lists**: for 10k x 384-dim (`16.59 MiB`), `VectorSegView`'s heap footprint is **`~41 KiB`** (`40 KiB` `up-base` + `< 1 KiB` header/offsets/block-CRCs), a **`> 400x` reduction** in resident heap metadata vs copying the `15.7 MiB` padded `f32-vec` slab + CSR graph + `pk-to-ord` HAMT.
- **Distance evaluation (`L2`, `cosine`, `dot`)**:
  - For canonical `flags = 0` (`f32`), node `u` (`0 <= u < n_nodes`) starts at `row_off = 80 + u * dim * 4`.
  - Under `lazy-block`, `vblk-ensure-range` first verifies all 64 KiB blocks covering `[row_off, row_off + dim * 4)`.
  - Distance matches `vc/vec-scalar-dist` bit-for-bit:
    - `MetricL2`: `sum_{j=0}^{dim-1} (q[j] - v[u,j])^2` (using `ext-bytes-f32-l2-at` in Wave P2-1b, or Wave P2-1a single-row `ext-bytes-to-str` + `bytes-to-f32-vec` + `vc/vec-scalar-dist`);
    - `MetricIP`: `canon_zero(-dot(q, v[u]))` (using `ext-bytes-f32-dot-at`);
    - `MetricCosine`: `canon_zero(1.0 - dot(q, v[u]))` over pre-normalized canonical lanes.
  - For `flags = 1` (`f64`, rare diagnostic snapshots): decodes the single visited row via `ext-bytes-to-str` + `bytes-to-f64-vec` and demotes each lane identically to `demote-f64-to-flat` (`vector_seg.aln:969-990`) before scoring.
  - Under `lazy-block` (forged-CRC defense), each touched row validates canonical lane bits (`bits != 0x80000000 && (bits & 0x7FFFFFFF) <= 0x4E800000`, plus cosine unit-norm tolerance `0.999999 <= n2 <= 1.000001` for `dim >= 2` or `== 1.0` for `dim == 1`) fail-closed with `VecBadSegment`.
- **Fail-closed CSR graph traversal**:
  - Upper layers `l = max_level` down to `1`: greedy descent reading `blk = up_base[u] + (l - 1)`, `o0 = u32(up_off_pos + blk * 4)`, `o1 = u32(up_off_pos + (blk + 1) * 4)`, requiring `0 <= o0 <= o1 <= eu` and `o1 - o0 <= M`, iterating `k in [o0, o1)` with `v = u32(up_nbr_pos + k * 4)`, requiring `0 <= v < n_nodes`, `v != u`, and `levels[v] >= l` (else `VecBadSegment`).
  - Layer 0: beam search (`ef_search`) using a compact reusable visited bitset (`ceil(n_nodes / 8)` bytes = **`1.25 KiB`** for 10k nodes, zero per-query giant allocations!), reading `o0 = u32(l0_off_pos + u * 4)`, `o1 = u32(l0_off_pos + (u + 1) * 4)`, requiring `0 <= o0 <= o1 <= e0` and `o1 - o0 <= 2 * M`, and checking `0 <= v < n_nodes && v != u` on every neighbor `v = u32(l0_nbr_pos + k * 4)`.
  - Tombstone & filter checks: skip ordinal `u` if base tombstone bit `((u8(tomb_off + (u >> 3)) >> (u & 7)) & 1) == 1`, or `(has tombstones-overlay u)`, or `(not (null allowed)) && (not (has allowed pk_u))` where `pk_u` is read directly from `node_pks[u]` at `pk_off + u * 24`.
- **O(log N) PK lookup without `pk-to-ord` HAMT**:
  - `vseg-find-pk(view, pk)` runs lazy-monotonicity-checked binary search over `sorted_pk_ord[0..n_nodes)` at `sorted_pk_off + mid * 12`, validating `ord < n_nodes` and `node_pks[ord].pk == pk` fail-closed with `VecBadSegment`.

### 2.4 Composition with `G-HNSW` Incremental Delta Overlay

`AdmvViewIndex` (and `VecShard` via sum type `VecShardBacking = (ShardHeap ...) | (ShardMapped VectorSegView (map i64 bool))`) composes the immutable `VectorSegView` cleanly with `G-HNSW` mutations:

- **Immutable base**: `VectorSegView` (`ext-bytes` vectors, CSR graph, PK tables, base tombstone bitmap).
- **Copy-on-write tombstone overlay**: `tombstones-overlay : (map i64 bool)` starts empty (`0 B`). Deleting a base ordinal `u` inserts `(u -> t)` into `tombstones-overlay` in O(1) without copying the `ext-bytes` bitmap or graph. Effective tombstoned predicate: `base_tomb(u) || (has tombstones-overlay u)`.
- **Incremental delta overlay**: reuses `AdmvDelta` (`64`-entry persistent chunks in [`lib/db_mobile/vector_seg.aln`](../lib/db_mobile/vector_seg.aln) (`:74-80`)). `insert(pk, raw, tok)` canonicalizes `raw`, checks `delta` and `vseg-find-pk(view, pk)` to tombstone any superseded base ordinal in `tombstones-overlay`, and pushes into `delta`.
- **Search**: executes HNSW traversal over `VectorSegView` (skipping base + overlay tombstones and applying `allowed`), scans live `delta` entries, merges with canonical `(score ASC, pk ASC)` ordering, and returns top-k.
- **Compaction / re-emission**: `admv-compact` / `admv-encode` streams all live base ordinals from `VectorSegView` + live `delta` entries into a fresh `ADMH v1` snapshot (wrapped in `ADMS v1` or `ADMS v2` `SEG-KIND-VECTOR` on checkpoint), retiring the old `VectorSegView` through the `eligible-for-release` fence.

### 2.5 Host Lifecycle, Revocation, and Fallback

- **`adm_store_handle_mmap_segment`** ([`ext/db_mobile/core/adm_store_posix.c`](../ext/db_mobile/core/adm_store_posix.c) (`:2391-2436`)): widens allowed `mmap` segment kinds to include `ADM_SEG_KIND_VECTOR` (`6`, using `MADV_RANDOM` for random HNSW probes) and accepts `ADMS v2` lengths up to `ADM_ADMS_V2_MAX_FILE_BYTES = 67,113,060`.
- **Manifest-tracked `SEG-KIND-VECTOR` open & checkpoint**: attaches via existing `adm_load_ext_r1` / `adm_ckpt_attach_ext_r1` under `h->db_incarnation_tag`, recorded in `h->mapped_segs` (`ADM_MAX_SEG_META = 448`) and guarded by `ExtBytesRegistry` (single-owner VA cap, linear `res_id`, cross-TC footprint exclusion).
- **Standalone `OP-MAINTAIN` action `26` (`reopen-seg`)**: adds native R1 direct FFI export `adm_vec_reopen_ext_r1(h, sid, tid, max_bytes, name_ptr, name_len, slot_tok, dst, cap)` in `lib/db_mobile/profile_full_native.aln` + `lib/db_mobile/ffi_ext_native.aln` (excluded from `wasm32`) so host-mapped standalone `ADMH v1` files register under `h->db_incarnation_tag` and `h->mapped_segs` identically to manifest segments. Existing ADMQ `[26, sid, max-bytes, admv-bytes, tid?]` stays 100% supported via `ext-bytes-from-str`.
- **Atomic rebase + `eligible-for-release` fence before unlink**: on checkpoint superseding a `SEG-KIND-VECTOR` segment, `action 24` (rebuild), or `action 27` (drop), `FullState` atomically rebases `FullState.vectors` (and confirms zero retained snapshots pin the old `VectorSegView`) BEFORE emitting the old segment name in `eligible-for-release`. `adm_core.c` calls `alien_ext_bytes_unpin` + `alien_ext_bytes_revoke` at `TC.ffi_depth == 0` strictly BEFORE `unlinkat`, and quarantines `(db_name, edition_id)` on `EXT_BYTES_ERR_UNMAP_FAILED` (R2 Invariant E4).
- **Deterministic fallback**: on `wasm32` (`has-ext-bytes = false` / heap-backed), `mmap_override = 2`, sealed `ADME v1`, legacy `adm_serve_loop`, or `EXT_BYTES_ERR_VA_CAP`, falls back transparently to bounded chunked load + `ext-bytes-from-str` `VectorSegView` (or heap `AdmvIndex`) with identical API and bit-identical ANN outputs.

---

## 3. Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen

### 3.1 Format Decision: `ADMS v2` vs `ADMS v1` + `SEG-FLAG-BLOCK-CRC`

We compare the two candidate wire formats:

- **Rejected (`ADMS v1` + `SEG-FLAG-BLOCK-CRC` in header byte 9)**: overloads `version = 1` reserved zero padding byte `9`. Older v1 readers reject it with `SegBadPadding` instead of `SegBadVersion`, silently overloads `SegEntry.crc32c` semantics on `version = 1`, and creates ambiguous length checks (`84 + payload_len` vs variable footer).
- **Selected (Canonical `ADMS v2`)**: magic `"ADMS"`, **`version = 2`** (`u32` LE at bytes `4..8`), unchanged 80-byte header fields, raw payload, and trailing `ADMB` block-CRC32C footer covered by a header+footer `meta_crc32c`.
  - **Fail-closed on older readers**: every existing `ADMS v1` reader checks `(fx= (bytes-u32-at raw 4) 1)` ([`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln) (`:641,679`)) and immediately rejects `ADMS v2` with `SegBadVersion` (`code 3`) without misinterpreting trailing block CRCs.
  - **Clean dual-version reader**: v2 readers transparently read BOTH `ADMS v1` (full-file CRC on open, 100% unchanged) and `ADMS v2` (header + `ADMB` table verified in `< 50 us` on open, then each 64 KiB block verified on first read in `lazy-block` mode, or all blocks eagerly verified in `full` mode).

### 3.2 Canonical `ADMS v2` Wire Layout and Manifest Binding

All multi-byte integers are little-endian:

- **Fixed 80-byte Header (`0 .. 80`)**: identical to `ADMS v1` except `version = 2`:
  - `+0..+4`: magic `"ADMS"`
  - `+4..+8`: `version = 2` (`u32`)
  - `+8`: `kind` (`u8`, `1..6`)
  - `+9..+12`: reserved padding (`3` bytes, must be `0x00, 0x00, 0x00`)
  - `+12..+44`: `schema_fp` (`32 B`)
  - `+44..+48`: `schema_version` (`u32`, `>= 1`)
  - `+48..+52`: `owner_id` (`u32`)
  - `+52..+56`: `def_version` (`u32`)
  - `+56..+64`: `cut_lsn` (`u60` in `u64`)
  - `+64..+72`: `payload_len` (`u60` in `u64`, `0 <= payload_len <= 67,108,864`)
  - `+72..+80`: `checkpoint_id` (`u60` in `u64`)
- **Payload (`80 .. footer_off`, where `footer_off = 80 + payload_len`)**:
  - Partitioned into `n_blocks = (payload_len + 65535) >> 16` contiguous blocks (`0 <= n_blocks <= 1024`; `n_blocks = 0` iff `payload_len == 0`).
  - Block `b` (`0 <= b < n_blocks`) spans exact payload bytes `[b * 65536, min((b + 1) * 65536, payload_len))`, i.e., file bytes `[80 + b * 65536, 80 + min((b + 1) * 65536, payload_len))`.
- **Trailing `ADMB` Block-CRC Footer (`footer_off .. file_len`, size `20 + 4 * n_blocks` bytes)**:
  - `footer_off + 0..+4`: magic `"ADMB"` (`4 B`)
  - `footer_off + 4..+8`: `block_size = 65536` (`u32`, must equal `65536`)
  - `footer_off + 8..+12`: `n_blocks` (`u32`, must equal `(payload_len + 65535) >> 16`)
  - `footer_off + 12..+16`: `reserved = 0` (`u32`, must be `0`)
  - `footer_off + 16 .. footer_off + 16 + 4 * n_blocks`: `block_crcs[0 .. n_blocks - 1]` (`u32` LE), where `block_crcs[b] = CRC32C(0, payload[b * 65536 .. min((b + 1) * 65536, payload_len)))`
  - `file_len - 4 .. file_len`: **`meta_crc32c`** (`u32` LE) = **`CRC32C(CRC32C(0, file[0..80)), file[footer_off .. file_len - 4))`**
- **Exact file size bounds**:
  - `ADMS-V2-MIN-BYTES = 100` (`payload_len = 0, n_blocks = 0`).
  - `file_len = 100 + payload_len + 4 * n_blocks`.
  - `ADMS-V2-MAX-FILE-BYTES = 67,113,060` (`100 + 67,108,864 + 4,096`; `0.006%` overhead at 64 MiB, `~660 B` at 10 MiB).
- **Manifest binding (`ADMN v1` unchanged) and version-dispatched codecs**:
  - `SegEntry.length == file_len`.
  - `SegEntry.crc32c == meta_crc32c` for `ADMS v2` (and remains whole-file CRC32C for `ADMS v1`).
  - `adms-encode-v2` emits `ADMS v2`; `adms-header-decode-ext`, `adms-decode-ext`, `verify-one-seg-ext` (`recover.aln:368-395`), and `row-seg-validate-ckpt-ext` (`row_seg_view.aln:632-655`) dispatch cleanly on `version in {1, 2}` (using `84 + payload_len` for v1 and `100 + payload_len + 4 * n_blocks` for v2, and verifying `meta_crc32c` + all block CRCs on freshly written v2 checkpoint replacements).
  - On open, `verify-one-seg-ext` verifies `file_len == SegEntry.length`, computes `meta_crc32c` over **only** `file[0..80)` + `file[footer_off .. file_len - 4)` (`<= 4,192 B` total, `< 10 us`), and requires `computed == stored_trailer_u32 == SegEntry.crc32c`! Any bit flip in the 80-byte header, `ADMB` header, or ANY `block_crcs[b]` entry fails open immediately with `RecSegmentCorrupt`.
  - `genesis.adms`, `SEG-KIND-REGISTERS` (`ADRG`), and `SEG-KIND-SEARCH-DEL` (`ADMD`) are small heap-decoded segments and remain `ADMS v1` (always fully verified on open). `ADMS v2` is used for `SEG-KIND-ROWS` (`ADRS v2`), `SEG-KIND-SEARCH` (`ADMF v1`), and `SEG-KIND-VECTOR` (`ADMH v1`).

### 3.3 `openVerify` Mode Contract and Public API

- **C API (`ext/db_mobile/core/adm_core.h`)**: append two trailing zero-defaulted fields to `AdmOpenOpts` (preserving source and zero-init compatibility):
  - `int32_t open_verify;`
    - `0 = ADM_OPEN_VERIFY_DEFAULT`: `full` on `ADMS v1` AND `full` on `ADMS v2` (zero silent weakening for existing callers!).
    - `1 = ADM_OPEN_VERIFY_FULL`: forces eager full verification on both `ADMS v1` and `ADMS v2` (verifies all `n_blocks` block CRCs + full eager P5 global PK/offset scans on open).
    - `2 = ADM_OPEN_VERIFY_LAZY_BLOCK`: enables lazy per-64 KiB block-CRC verification on `ADMS v2` segments; **`ADMS v1` segments STILL unconditionally run full eager verification**.
    - Any other value fails closed with `ADM_ERR_BAD_ARG`.
  - `int32_t seg_format_override;` (`0` = default `ADMS v1`, `1` = force `ADMS v1`, `2` = opt-in `ADMS v2` on checkpoints; unknown values fail closed with `ADM_ERR_BAD_ARG`).
- **ADMQ wire (`OP-OPEN-BEGIN`)**: accepts either the existing 7-element list (defaults `open_verify = full`) or an 8-element list appending `open_verify` (`0/1 = full`, `2 = lazy-block`), rejecting invalid arities/values with `STATUS-BAD-REQUEST`.
- **Web / iOS / Android SDK parity**: `openVerify?: 'full' | 'lazy-block'` and `segFormat?: 1 | 2` surface identically in Swift/Kotlin/Web open options, forwarding the exact `OP-OPEN-BEGIN` tag.

### 3.4 Per-Block Verification Bitmap (`verified_blocks`) in Pure Functional Alien

Because Alien enforces `--caps none --pure` immutability across `RowSegView`, `SearchSegView`, `VectorSegView`, and `DbSnap`, the verified-block cache is designed to be **100% pure, race-free, thread-confined, and zero-allocation on cache hit**:

- **Immutable per-segment `VerifiedBlockSpec` (inside `RowSegView` / `SearchSegView` / `VectorSegView`)**:
  - Created on `ADMS v2` `lazy-block` open (`nil` for `ADMS v1` or `openVerify = full`, adding 1 nil check and zero overhead to eager views).
  - Holds: `seg-key : str` (unique immutable S1 filename `seg-<c>-<n>.adms`), `payload-len : i64`, `n-blocks : i64` (`<= 1024`), and `block-crcs : str` (`4 * n_blocks` bytes `<= 4,096 B`, copied ONCE from the `meta_crc32c`-verified `ADMB` footer on open so `block_crcs` is immutable on the Alien heap and immune to post-open footer page eviction).
- **Per-handle `verified-blocks` cache (inside `CoreState.r2 : R2ExtState`)**:
  - Type: `verified-blocks : (map str u8-vec)` mapping each active lazy `seg-key` to its packed bitset `u8-vec` of length `ceil(n_blocks / 8)` bytes (`1 bit / 64 KiB = 2 B per MiB`; **`20 B`** for a 10 MiB segment, **`<= 128 B`** for a 64 MiB segment, `<= 56 KiB` worst-case across 448 max-size segments).
  - **Verification rule (`vblk-ensure-range(payload, spec, bm, off, len)`)**:
    - For any non-empty read `[off, off + len)` (`len > 0`, `0 <= off`, `off + len <= payload_len`):
      - Compute `b_lo = off >> 16`, `b_hi = (off + len - 1) >> 16`.
      - For each `b` from `b_lo` to `b_hi`:
        - Check bit `b`: `(not (fx= (fxand (u8-vec-ref bm (fxshr b 3)) (fxshl 1 (fxand b 7))) 0))`.
        - **Cache hit (`== 1`)**: O(1) pure load, **zero allocation**, continue.
        - **Cache miss (`== 0`)**:
          1. Compute `blk_off = b << 16`, `blk_len = min(65536, payload_len - blk_off)`.
          2. Compute `got = (ext-bytes-crc32c 0 payload blk_off blk_len)` in place (hardware SSE4.2 / AArch64 CRC32).
          3. Read `want = (bytes-u32-at block-crcs (b << 2))`.
          4. **On `got != want`**: immediately return `(res/Err EngBadPayload)` (or `CodecBadPayload` / `SsegBadCrc` / `VecBadSegment`) **WITHOUT setting bit `b`** (and never poisoning unrelated blocks; any future read touching block `b` re-checks and fails closed identically).
          5. **On `got == want`**: set bit `b` via `(u8-vec-set bm (fxshr b 3) ...)` (`<= 128 B` copy, occurring **at most `n_blocks <= 1,024` times in the entire lifetime of the segment**!), mark `dirty = true`, and continue.
- **Zero-allocation warm fast path on `r1-adm-get-pk` / `r1-adm-range-pk`**:
  - Inside `ADMQ` (`r1-adm-step` / `r1-adm-exec-into`), `CoreState` is already returned and stored back into the R1 handle slot via `ffi-handle-put`.
  - Inside read-only direct `r1-adm-get-pk` and `r1-adm-range-pk` ([`lib/db_mobile/ffi_lib.aln`](../lib/db_mobile/ffi_lib.aln) (`:199-265`)):
    - On a **warm cache hit** (`dirty == false`, 99.9%+ of queries): `r1-adm-get-pk` / `r1-adm-range-pk` stay on their exact zero-allocation `ffi-handle-get` fast path (`0` slot swaps, `0` extra allocations).
    - On a **cold block miss** (`dirty == true`, at most `n_blocks` times ever): `r1-adm-get-pk` / `r1-adm-range-pk` commits the updated `u8-vec` into `CoreState.r2.verified-blocks` via `ffi-handle-take` -> `ffi-handle-put` before returning the response.
- **Concurrency, thread-confinement, snapshot sharing, and zero-leak cleanup**:
  - `CoreState` lives inside the per-thread R1 handle (`TC+72704..73711`), serialized by `h->op_mu` on native and `_enqueue` on Web: **zero concurrent readers, zero locks, zero atomics, zero `--pure` violations**, and **100% target-identical on x86-64, AArch64, and `wasm32`**.
  - Because `verified-blocks` is keyed by immutable `seg-key` (`seg-<c>-<n>.adms`), retained older `DbSnap` snapshots and the live `pub-snap` automatically share verified-block bits for the same segment.
  - When `seg-key` enters `eligible-for-release` (zero pinning snapshots or queues), `CoreState.r2` deletes `seg-key` from `verified-blocks`, releasing the `<= 128 B` `u8-vec` cleanly; handle close drops `CoreState` and frees all entries with zero leaks.

### 3.5 Critical Security & Soundness Analysis: P5 PK Monotonicity under Lazy Verification

Under `ADMS v1` (and `ADMS v2` with `openVerify = full`), `row-seg-open-view-ext` ([`lib/db_mobile/row_seg_view.aln`](../lib/db_mobile/row_seg_view.aln) (`:301-355`)) runs `scan-pks-strict-asc` (`800 KiB` for 100k rows) and `scan-offs-mono` (`400 KiB` for 100k rows) on open, which would defeat `< 2 ms` cold evicted reopen.

- **Exact O(tables) `ADRS v2` lazy open checks**:
  - `row-seg-open-view-ext` in `lazy-block` mode reads **ONLY block 0** (24-byte `ADRS v2` header + `ADSC` schema + `nt * 24 B` table directory) and checks every `RowSegDirValid` structural invariant ([`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (`:5563`)): ascending valid `tid`s in `mts`, `nrows <= MAX-TABLE-ROWS`, overflow-free contiguous packing (`pk_off == prev_end`, `offs_off == pk_off + nrows * 8`, `dstart == offs_off + (nrows + 1) * 4 <= end_off <= tot_len`, `end_off - dstart >= nrows * 2`), and final `prev_end == tot_len`.
  - It skips `scan-pks-strict-asc`, `scan-offs-mono`, and open-time reads of `offs[0]` / `offs[nrows]`, because `read-row-span` already verifies `dstart <= o0 <= o1 <= end_off <= rlen` on every row decode!
  - **Total cold evicted disk I/O on 100k-row reopen**: `ADMS v2` header + block 0 (`<= 64 KiB`) + `ADMB` footer (`<= 4.1 KiB`) = **`~68 KiB`** (`~140x` less I/O than `9.5 MiB`).
  - Similarly, for `SEG-KIND-SEARCH` (`ADMF v1` inside `ADMS v2`), `search-seg-unwrap-adms-ext-lazy` calls `search-seg-open-view-ext-lazy` ([`lib/db_mobile/search_attach.aln`](../lib/db_mobile/search_attach.aln) (`:622-659`)), which verifies ONLY block 0 (the 88-byte `ADMF v1` header and all `SearchSegViewValid` section equations at `DbMobileProofs.lean:5641`), skips the inner whole-payload `ADMF` CRC (`search_attach.aln:628`) and eager `verify-doc-table`/`verify-pref12`/`verify-term-blocks`, binds `SearchSegView.crc` to the manifest-verified `meta_crc32c` (touching zero trailing payload blocks on open), and verifies every doc-table, term-block, posting, and pref12 block on demand via `vblk-ensure-range`. For paired `ADMD v1` attachment (`search_attach.aln:1343-1354`): when `deleted_count == 0`, attachment already completes in O(1) with 0 `ADMF` block touches; when `deleted_count > 0` in `lazy-block` mode, `search-seg-attach-del-lazy` verifies header bindings (`tid`, `def-version`, `target-seg-id`, `doc-count`) and `ADMD` bitmap/adjustment invariants in O(`|ADMD|`) on open while deferring per-term `dc(t) == adj(t)` checks to term access and checkpoint merge (`openVerify = full` runs eager `search-seg-view-check-del-complete` on open).
- **Per-bisect local monotonicity + range-boundary + neighbor invariant**:
  - Every `bsearch-exact` and `bsearch-lower` probe on `[lo, hi]` with inherited strict bounds `(has-lo, lo-pk)` and `(has-hi, hi-pk)`:
    1. Verifies the 64 KiB block(s) covering `[pk_off + mid * 8, pk_off + mid * 8 + 8)` via `vblk-ensure-range` (fail-closed `CodecBadPayload` / `EngBadPayload` on CRC mismatch).
    2. Reads canonical `i61` `mpk` at `mid` (rejecting non-canonical top-4-bit encodings).
    3. Enforces **strict local pivot ordering**: `(not has-lo || lo-pk < mpk) && (not has-hi || mpk < hi-pk)` (and on step 0, optional endpoint bracket check `pk(lo) <= mpk <= pk(hi)` when `lo < mid < hi`, failing closed with `CodecBadPayload` / `EngBadPayload` on any inversion).
    4. Enforces **immediate neighbor checks at termination**:
       - `bsearch-exact` found at `mid`: verifies `mid == 0 || pk(mid - 1) < pk(mid)` and `mid + 1 == nrows || pk(mid) < pk(mid + 1)` (0 extra page faults except on a 64 KiB block boundary).
       - `bsearch-exact` not found (`lo > hi`): invariants guarantee `hi == lo - 1`, `(hi < 0 || pk(hi) < target)`, `(lo >= nrows || target < pk(lo))`, and `(hi < 0 || lo >= nrows || pk(hi) < pk(lo))`.
       - `bsearch-lower` terminated at `lo`: verifies `(lo == 0 || pk(lo - 1) < target)` and `(lo == nrows || target <= pk(lo))` and `(lo == 0 || lo == nrows || pk(lo - 1) < pk(lo))`.
    5. **Guaranteed termination and bounds safety**: interval width shrinks by at least half per step (`<= ceil(log2(nrows)) + 1` steps), never crashes, and never produces an out-of-bounds offset (proved in Section 4, theorem 4).
- **Explicit threat-model distinction (`lazy-block` vs `full`)**:
  - Against **accidental corruption / bit-rot**: 100% of touched blocks are CRC32C-verified before read; corruption in an untouched block is deferred until that block is read (by a query, range scan, full scan, or checkpoint merge).
  - Against a **forged-CRC active adversary** (rewriting both payload blocks AND `ADMB` CRCs AND manifest `SegEntry.crc32c`): in `lazy-block` mode, a non-monotonic PK permutation inside an untouched subtree could misroute a point lookup to `NotFound` without tripping `EngBadPayload`, whereas `openVerify = full` runs the global `O(nrows)` scan upfront and rejects the segment on open. Full scans (`row-seg-materialize-table`) and checkpoints (`row-seg-encode-merged`) still verify every block and global strict PK monotonicity before emitting new segments; cryptographic defense against active tampering uses `ADME v1` (`seal.aln`).

### 3.6 Interaction with `ADME v1` Sealed Mode and `SIGBUS` / Truncation

- **`ADME v1` sealed mode**: `ADME v1` ([`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln)) already authenticates per-64 KiB chunks via ChaCha20-Poly1305. Sealed mode NEVER emits `ADMS v2` and NEVER uses lazy `mmap`; sealed segments always wrap inner `ADMS v1` and decrypt through `seal.aln` as designed. If a caller passes `ADM_OPEN_VERIFY_LAZY_BLOCK` on a sealed DB, sealed decryption runs unchanged.
- **`SIGBUS` / truncated backing file**: R2 Sections 5.1-5.3 remain 100% in force (`O_NOFOLLOW != 0`, `S_ISREG`, `fstat` exact size check, immediate `close(fd)`, exclusive `flock(name_fd, LOCK_EX | LOCK_NB)`, process-wide mutex registry, zero `sigsetjmp`/`longjmp` handler). Because `F_SEAL_SHRINK` applies only to Linux `memfd` and not regular filesystem files, POSIX disk segments rely on exclusive `flock` + immutable write-closed segment files. `ADMS v2` adds zero new `SIGBUS` surface beyond R2 v1 (the sole timing difference is that an uncoordinated external truncation bypassing `flock` after open faults on first read of the truncated block rather than during open, identical to SQLite `PRAGMA mmap_size` and LMDB); deployments requiring `SIGBUS` immunity set `mmap_override = 2`.

---

## 4. Formal Verification Plan (Lean 4)

Five new public Init-only theorems (`0 sorry`, `0 axiom`, 100% `#print axioms` audited, wired into `make verify-db-mobile` and `make verify`, raising [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) from 33 to 38 public theorems):

1. **`admh_mmap_section_bounds_no_overflow`**:
   - Models `decAdmhOpenView` on a raw byte buffer of length `bufLen` with registration precondition `base.toNat + bufLen < 2^64`.
   - Proves every validated `ADMH v1` section (`vec`, `levels`, `l0_off`, `l0_nbr`, `up_off`, `up_nbr`, `node_pks`, `sorted_pk_ord`, `tomb`, and trailing CRC32C) is strictly in bounds of `bufLen`, mutually disjoint, 4/8-byte aligned as specified, and free of 64-bit address wraparound.
2. **`admh_csr_neighbor_in_bounds`**:
   - Given `AdmhLayoutValid bufLen h`, any node `u < h.n_nodes`, any layer `l <= levels[u]`, and any CSR slice `[o0, o1)` passing the runtime degree/endpoint guard (`o0 <= o1 <= e0`, `o1 - o0 <= 2*M` at layer 0; `o0 <= o1 <= eu`, `o1 - o0 <= M` at layer `l >= 1`), proves every CSR neighbor read is in bounds of `[l0_nbr_pos, up_off_pos)` / `[up_nbr_pos, pk_off) <= bufLen`, and for every guarded neighbor `v < h.n_nodes`, its vector row `[80 + v * dim * lane_bytes, 80 + (v + 1) * dim * lane_bytes)`, `node_pks[v]`, and `tomb[v / 8]` lie strictly in bounds of `bufLen`.
3. **`adms_v2_block_range_cover_sound`**:
   - For any `payload_len > 0` (`n_blocks = (payload_len + 65535) / 65536`) and any valid read span `[off, off + len)` with `len > 0` and `off + len <= payload_len`, proves `b_lo = off / 65536 <= b_hi = (off + len - 1) / 65536 < n_blocks`, every byte `i in [off, off + len)` belongs to some block `b in [b_lo, b_hi]` and lies inside block `b`'s CRC-covered slice `[b * 65536, min((b + 1) * 65536, payload_len))`, and every footer lookup `footer_off + 16 + b * 4 + 4 <= file_len - 4` is strictly in bounds.
4. **`adms_v2_lazy_bisect_terminates_and_bounds_safe`**:
   - Models `bsearch_exact_lazy` and `bsearch_lower_lazy` on a `RowSegDirValid` table with explicit step counter and local pivot + neighbor checks.
   - Proves: (a) termination in `<= Nat.log2 nrows + 2` (`<= ceil(log2(nrows)) + 1`) steps for all `nrows >= 1`; (b) every PK read (including neighbor checks `mid - 1` / `mid + 1`) is strictly inside `[pk_off, row_offs_off) <= bufLen`; (c) any returned found index satisfies `idx < nrows` and `read_pk(idx) = target`; (d) any encountered monotonicity violation returns `Err CodecBadPayload`.
5. **`ckpt_rebase_before_release_fence_safe`**:
   - Extends `ext_bytes_owner_epoch_safety` with multi-kind mapped segment ownership (`ROWS`, `SEARCH`, `SEARCH-DEL`, `VECTOR` including standalone `ADMH` `action 26`), active snapshot roots (`pub_snap`, `dur_snap`, `staged_head_snap`, `staged`, `pub_unflushed`, `user_snaps`, `vectors`), and `eligible_for_release`.
   - Proves that no segment enters `eligible_for_release` while referenced by any live snapshot, queue, search view, or vector sidecar, and that every `revoke` + `unlinkat` executes strictly after `eligible_for_release` and `ffi_depth == 0`, ruling out use-after-revoke across row, search, and `ADMH` vector lifecycles.

---

## 5. Benchmark Methodology, Test Matrix, and Wave Plan

### 5.1 Matched Isolated-Process Benchmark Additions (`bench/db_mobile/bench_r2_reopen.c`)

All benchmarks run in fresh isolated processes (quiet host, `>= 5` trials, medians reported, `mincore()` confirming `mincore_res == 0` on evicted runs), sampling `/proc/self/status` (`VmHWM`, `RssAnon`, `RssFile`) at `(1) after open`, `(2) after q1`, and `(3) after q100` (or `q50` for vectors):

- **`rows_100k_evicted_lazy_v2` (and `rows_100k_warm_lazy_v2`)**:
  - 4 arms: `alien_v2_lazy_mmap_on` (`ADMS v2` + `ADM_OPEN_VERIFY_LAZY_BLOCK`), `alien_v2_full_mmap_on` (`ADMS v2` + `ADM_OPEN_VERIFY_FULL`), `sqlite3_mmap_0`, `sqlite3_mmap_512m`.
  - Exact 64-bit FNV-1a parity hash across all 100 matched point lookups (`"cafaa6c8eb0726bb"`).
- **`search_100k_evicted_lazy_v2` (and `search_100k_warm_lazy_v2`)**:
  - 4 arms: `alien_v2_lazy_mmap_on` (`ADMF v1` in `ADMS v2` + `LAZY_BLOCK`), `alien_v2_full_mmap_on` (`ADMF v1` in `ADMS v2` + `FULL`), `sqlite3_fts5_mmap_0`, `sqlite3_fts5_mmap_512m`.
  - Matched `pref12-top200` and BM25 query parity hashes across 100 queries on the 100k-doc corpus.
- **`vector_10k_384d_mmap` (isolated-process `evicted` + `warm`)**:
  - 3 matched Alien arms on the W7 10k x 384-dim cosine corpus (`M=16`, `ef_con=100`, `ef_search=64`, 50 queries):
    1. `alien_admh_v2_lazy_mmap` (`ADMH v1` inside `ADMS v2` `SEG-KIND-VECTOR`, `mmap` + `LAZY_BLOCK`);
    2. `alien_admh_v1_eager_mmap` (standalone `ADMH v1` `mmap` via `adm_vec_reopen_ext_r1`);
    3. `alien_admh_heap_decode` (control arm: `mmap_override = 2`, heap `admv-decode`).
  - Asserts bit-identical 64-bit FNV-1a parity hash over all `50 x 10` `(pk, f64_bits(score))` hits and `recall_at_10 == 0.9900`.

### 5.2 Negative, Corruption, Lifecycle, and Cross-Target Test Matrix

Wired into `tests/db_mobile/run_db_mobile_tests.aln` and `make test-sanitizers`:

- **`ADMS v2` corruption & format tests**:
  - 1-bit flip in block `0` -> rejected at `open()` in both `lazy-block` and `full` (`RecSegmentCorrupt`).
  - 1-bit flip in middle block `b_mid` -> `full` rejects at `open()`; `lazy-block` opens, reads from untouched blocks succeed, ANY read touching `b_mid` fails closed with `EngBadPayload` WITHOUT setting bit `b_mid` (subsequent reads keep failing closed).
  - 1-bit flip in last partial block `n_blocks - 1` (`payload_len % 65536 != 0`) -> fails closed on first read touching the tail block.
  - 1-bit flip in `ADMB` `block_crcs[b]` -> rejected immediately at `open()` via `meta_crc32c` mismatch (`RecSegmentCorrupt`).
  - 1-bit flip in `ADMS v2` 80-byte header -> rejected immediately at `open()` via `meta_crc32c` mismatch.
  - Torn/truncated `ADMS v2` file (inside payload, inside `ADMB` header, inside `block_crcs`, missing `meta_crc32c`, wrong `block_size != 65536`, wrong `n_blocks`, non-zero `reserved`) -> fail closed on open.
  - Older `ADMS v1` decoder given `ADMS v2` bytes -> fails closed with `SegBadVersion`.
  - `ADMS v1` file opened with `ADM_OPEN_VERIFY_LAZY_BLOCK` -> still rejects a middle-block 1-bit flip upfront at `open()`.
  - `payload_len == 0` (`n_blocks == 0`) empty `ADMS v2` round-trip and verification.
- **Lazy P5 monotonicity tests (forged valid block CRCs)**:
  - Non-monotonic PK in an untouched block -> `full` rejects on open; `lazy-block` opens, full scan / checkpoint merge rejects with `CodecBadPayload`.
  - Non-monotonic PK at a touched bisect pivot or immediate neighbor -> lookup terminates in `<= ceil(log2(N)) + 1` steps and fails closed with `EngBadPayload`.
- **`ADMH v1` `VectorSegView` corruption & lifecycle tests**:
  - Corrupt CSR neighbor ID `>= n_nodes`, negative/wrapped u32, self-loop `v == u`, upper-layer neighbor `levels[v] < layer`, degree `> 2*M` / `M`, non-monotonic `l0_off`/`up_off`, bad `levels` sum -> all fail closed with `VecBadSegment` and zero OOB reads.
  - Corrupt f32 lane (`NaN`, `+Inf`, `-0.0`, `|x| > 2^30`, non-unit cosine norm) -> fails closed with `VecBadSegment`.
  - `G-HNSW` overlay parity: `mmap` `VectorSegView` + `admv-insert` + `admv-delete` + filtered search + hybrid RRF + `admv-compact` bit-identical to `AdmvIndex`.
  - Host lifecycle: `adm_vec_reopen_ext_r1` + `SEG-KIND-VECTOR` checkpoint rebase -> `eligible-for-release` -> `revoke` before `unlinkat` -> `adm_db_close`, plus `EXT_BYTES_ERR_UNMAP_FAILED` quarantine test, `mmap_override = 2` fallback, and VA-cap fallback under ASan/UBSan/Valgrind (`make test-sanitizers`).
- **Target & optimization parity**:
  - `-O1 == -O2 == GC64K` parity on x86-64 and AArch64 (`qemu-aarch64`).
  - Wasm32 parity: heap-backed `VectorSegView` and `ADMS v2` pass under Node/WASI; literally **`0 B`** stripped raw/gzip Wasm32 delta on non-`ext-bytes` programs (including if Wave P2-1b leaves are added).

### 5.3 Delivery Wave Plan

- **Wave P2-1a (`ADMH v1` `VectorSegView`, zero runtime changes)**: implement `lib/db_mobile/vector_seg_view.aln`, wire `VecShardBacking` / `FullState` / `adm_vec_reopen_ext_r1` / `SEG-KIND-VECTOR` `mmap` in `adm_core.c` and `adm_store_posix.c`, add Lean proofs `admh_mmap_section_bounds_no_overflow`, `admh_csr_neighbor_in_bounds`, and `ckpt_rebase_before_release_fence_safe`.
- **Wave P2-1b (Optional `ext-bytes-f32-{dot,l2}-at` leaves)**: add the two general-purpose `ext-bytes` f32 distance leaves in `src/xa_air_rt_w1_data_siv.aln` (`make templates`, `"has-ext-bytes"` Wasm32 gate, Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K`, AArch64 parity) if Wave P2-1a ANN p50 exceeds `0.15 ms` on 10k x 384-dim.
- **Wave P2-2 (`ADMS v2` 64 KiB block-CRC + lazy-verified reopen)**: implement `ADMS v2` codec in `segment.aln` + `recover.aln`, `VerifiedBlockSpec` + `CoreState.r2.verified-blocks` in `step_state.aln`/`row_seg_view.aln`/`search_attach.aln`/`vector_seg_view.aln`/`ffi_lib.aln`, `AdmOpenOpts.{open_verify,seg_format_override}` in `adm_core.{h,c}`, and Lean proofs `adms_v2_block_range_cover_sound` and `adms_v2_lazy_bisect_terminates_and_bounds_safe`.
- **Wave P2-3 (Benchmarks, sanitizers, and docs sync)**: extend `bench/db_mobile/bench_r2_reopen.c`, run quiet isolated-process benchmarks, update `bench/db_mobile/results_r2_mmap.json` and `results_w7_vector.json`, pass `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and sync guides/SVGs via `make update-bench-docs`.
