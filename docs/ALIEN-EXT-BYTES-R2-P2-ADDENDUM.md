<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2 Phase 2 Addendum: Zero-Copy `ADMH v1` Vector `mmap` Views and `ADMS v2` 64 KiB Block-CRC Lazy-Verified Cold Reopen

- **Status**: draft v2, revised to resolve every Round 1 finding from the 3-way adversarial design review ([`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md)).
- **Parent design**: [`docs/ALIEN-EXT-BYTES-R2-DESIGN.md`](ALIEN-EXT-BYTES-R2-DESIGN.md) (approved v15; Waves R2-1 through R2-3 landed).
- **Scope**:
  - **Part 1 (`VectorSegView` for Standalone `ADMH v1`)**: zero-copy `ext-bytes` POSIX `mmap` views over existing `ADMH v1` persistent HNSW vector snapshots via a dedicated host-owned import C API (`adm_db_vec_reopen_file` + `adm_vec_reopen_ext_r1`) and existing ADMQ `OP-MAINTAIN` actions `25`/`26` (`lib/db_mobile/vector_seg_view.aln`, `lib/db_mobile/{vector_seg,vector,step_full,profile_full_native,ffi_ext_native}.aln`, `ext/db_mobile/core/{adm_core.h,adm_core.c,adm_store_posix.c}`). Manifest-tracked `SEG-KIND-VECTOR` checkpoint/recovery is explicitly out of scope and deferred to a future addendum (Section 1.4).
  - **Part 2 (`ADMS v2` for `SEG-KIND-ROWS` `ADRS v2`)**: opt-in 64 KiB block-CRC32C segment envelope (`ADMS v2` + `ADMB` split-prefix/tail footer) scoped strictly to `SEG-KIND-ROWS` (`ADRS v2`), eliminating eager whole-file CRC and eager `O(nrows)` PK/offset scans on cold evicted reopen while enforcing 100% per-64 KiB block verification via a correct-by-construction `VerifiedView` wrapper (`lib/db_mobile/{verified_view,segment,recover,row_seg_view,engine,query,step_state,step_open,step_local,ffi_slot,ffi_lib}.aln`, `ext/db_mobile/core/{adm_types.h,adm_core.h,adm_core.c,adm_store_posix.c}`, `ext/db_mobile/web/worker.mjs`). Lazy `ADMF` search reopen is explicitly deferred to a future `ADMF v2` addendum (Section 1.4).
  - **Formal verification**: seven new Init-only Lean 4 public theorems (`0 sorry`, `0 axiom`) plus the live-layout fix to `SearchSegViewValid` in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean).
  - **Benchmarks & tests**: matched isolated-process reopen benchmarks in [`bench/db_mobile/bench_r2_reopen.c`](../bench/db_mobile/bench_r2_reopen.c) plus full corruption, substitution, lifecycle, ABI-compat, sanitizer, AArch64, and Wasm32/OPFS tests.
- **Review gate**: follows [`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md). No implementation starts until 3-way panel approval (or Neon decision authority) lands on `main`.

## Contents

1. [Goals, Non-Goals, and Compatibility Contract](#1-goals-non-goals-and-compatibility-contract)
2. [Part 1: Standalone `ADMH v1` Zero-Copy HNSW Vector `ext-bytes` `mmap` View (`VectorSegView`)](#2-part-1-standalone-admh-v1-zero-copy-hnsw-vector-ext-bytes-mmap-view-vectorsegview)
3. [Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen (`SEG-KIND-ROWS` `ADRS v2`)](#3-part-2-opt-in-adms-v2-64-kib-block-crc32c-lazy-verified-cold-reopen-seg-kind-rows-adrs-v2)
4. [Formal Verification Plan (Lean 4)](#4-formal-verification-plan-lean-4)
5. [Benchmark Methodology, Test Matrix, and Wave Plan](#5-benchmark-methodology-test-matrix-and-wave-plan)

---

## 1. Goals, Non-Goals, and Compatibility Contract

### 1.1 Motivation and Verified Baselines

R2 Wave 1 eliminated dirty anonymous heap copies for `ADRS v2` row segments (`rows_100k_evicted` `open_anon_kib` fell from `22,108 KiB` to `924 KiB`, a `23.9x` reduction in [`bench/db_mobile/results_r2_mmap.json`](../bench/db_mobile/results_r2_mmap.json)), leaving two measured Phase 2 gaps:

- **Eager full-file CRC32C and `O(nrows)` scans on evicted `ADMS v1` row segments**:
  - In [`bench/db_mobile/results_r2_mmap.json`](../bench/db_mobile/results_r2_mmap.json) (`workload = row_only_readonly_reopen`), `alien_mmap_on` takes **`81.834 ms`** on `rows_100k_evicted` (`9.5 MiB` `ADRS v2`, `mincore_res = 0`, vs `8.793 ms` warm) and **`14.293 ms`** on `rows_10k_evicted` (`~1 MiB`, vs `3.391 ms` warm), while SQLite3 takes `1.827 ms` (`mmap_size = 512 MiB`) / `2.620 ms` (`mmap_size = 0`) on `rows_100k_evicted` (and `3.969 ms` / `3.601 ms` on `q1`, `4.039 ms` / `39.627 ms` on `q100`).
  - Comparing `rows_10k` against `rows_100k` isolates the two cost components honestly: **`~13 ms` evicted (`~3 ms` warm)** is fixed non-segment open overhead (manifest slot reads, directory inspection, genesis/log loading, and FFI setup), whereas **`~68 ms` evicted (`~5.4 ms` warm)** is the segment-size-proportional cost of `ADMS v1` whole-file CRC32C plus eager `scan-pks-strict-asc` / `scan-offs-mono` over all 100k rows.
  - Lazy 64 KiB block-CRC targets that **`~68 ms` evicted / `~5.4 ms` warm** segment-open cost directly without claiming to erase the `~13 ms` evicted / `~3 ms` warm fixed open floor.
- **Heap-materialized standalone `ADMH v1` HNSW vector snapshots**:
  - In [`bench/db_mobile/results_w7_vector.json`](../bench/db_mobile/results_w7_vector.json) (`dim_384`, 10k vectors, `admv_bytes = 16,590,438 B` = **`15.82 MiB`**), `admv_file_reopen_ms` is **`52.613 ms`** (`37.206 ms` in-memory `admv-decode`) because `admv-decode` copies the raw `ADMH` file into a GC `str`, unpacks `n_nodes * padded_rw(dim)` floats into a new `f32-vec` slab, expands CSR adjacency lists into an `i32-vec` graph, and builds a 10k-entry `pk-to-ord` HAMT.
  - The recorded `peak_vmhwm_kb = 489,516 KiB` in [`bench/db_mobile/bench_w7_vector.aln`](../bench/db_mobile/bench_w7_vector.aln) comes from a single process holding corpus build, flat oracle, live HNSW, serialized bytes, and two decoded copies simultaneously, so it is NOT comparable to an isolated reopen process. Section 5.1 measures matched isolated-process `alien_admh_v1_mmap` vs `alien_admh_v1_heap` reopen directly.

### 1.2 Concrete Performance and Memory Hypotheses

All numbers below are experimental hypotheses verified on quiet Linux x86-64 hosts under the matched isolated-process protocol of Section 5.1:

- **Standalone `ADMH v1` `mmap` 10k x 384-dim (`VectorSegView`, `15.82 MiB` file)**:
  - Retained `VectorSegView` heap metadata **`~41 KiB`** (`40 KiB` `up-base` `i32-vec` + `< 1 KiB` header/offsets; zero `pk-map` HAMT entries for mapped shards), driving isolated-process dirty `RssAnon < 4 MiB` and `VmHWM < 25 MiB` (**`> 10x` lower `RssAnon`** and **`> 2.5x` lower `VmHWM`** than matched isolated-process heap `alien_admh_v1_heap` reopen).
  - Warm standalone `ADMH v1` reopen **`< 3 ms`** (down from `52.613 ms` heap reopen) in default CRC + structural + PK-bijection-certified mode (`~0.8 ms` hardware whole-file CRC32C + `~0.4 ms` `node_pks`/`sorted_pk_ord` certification + `~0.03 ms` `levels`/`tomb` certification). Optional full upfront 3.84M-lane certification (`ADM_VEC_IMPORT_CERTIFY_LANES`) is explicitly excluded from the `< 3 ms` target and timed separately.
  - **Bit-identical `vc/vec-scalar-dist` f64 score bits** for every shared PK, **bit-identical ordered `(pk, f64_bits(score))` top-k** on `exact = true` scans and Plan 1 prefilter scans vs heap `VecSidecar`, **bit-identical ordered ANN results** across native `mmap`, heap `ext-bytes-from-str`, Wasm32, x86-64, AArch64, and Wave P2-1a vs P2-1b, and **matched or higher ANN `recall_at_10` (`>= 0.9900`)** recomputed against the exact flat-scan oracle on the frozen 10k x 384-dim corpus.
- **`ADMS v2` 64 KiB block-CRC lazy-verified cold reopen (`SEG-KIND-ROWS` `ADRS v2`, clean-cut reopen)**:
  - Eliminates `~68 ms` evicted / `~5.4 ms` warm segment-open scan cost on `rows_100k`: hypothesis `rows_100k_evicted` `open_ms` drops from `81.834 ms` to **`~14-16 ms`** (segment-open delta **`< 2 ms`**) and `rows_100k_warm` `open_ms` drops from `8.793 ms` to **`< 4 ms`**, with `open_anon_kib < 1,200 KiB`, `open_file_kib` reduced by `> 9 MiB` on evicted open, and bit-identical `parity_hash = "cafaa6c8eb0726bb"`.
  - Cumulative **`open_ms + q1_ms`** and **`open_ms + q100_ms`** (plus `RssFile`/`RssAnon`/`VmHWM` at open, q1, and q100, and page faults) are measured and gated alongside `open_ms` across all 5 matched arms (`alien_v1_mmap_on`, `alien_v2_full_mmap_on`, `alien_v2_lazy_mmap_on`, `sqlite3_mmap_0`, `sqlite3_mmap_512m`) with equivalent SQLite/Alien materialization boundaries.
  - **100% per-64 KiB block verification on first successful access per backing generation per open handle** (conditional on stable backing bytes across subsequent OS page-ins; Section 3.4), failing closed with `STATUS-CORRUPT` / `ADM_ERR_CORRUPT` on any bit flip or valid-record substitution.

### 1.3 Backward Compatibility, Crypto, and Compiler Scope

- **Zero migration for existing files; explicit manifest feature gate for `ADMS v2`**:
  - Existing `ADMN v1`, `ADMS v1`, `ADRS v2`, `ADMF v1`, `ADMD v1`, `ADMH v1`, and `ADME v1` files open with zero migration.
  - `ADMS v2` emission is strictly **opt-in** (`seg_format = 2`; default remains `ADMS v1`).
  - Whenever a manifest lists any `ADMS v2` segment, `ADMN v1` sets feature bit `0` (`ADMN-FEAT-ADMS-V2 = 0x0001`) in header reserved `u16` `r1` (bytes `18..20`, currently `0`). Section 3.1 proves why this prevents silent rollback on old v1 readers while keeping `ADMN` byte-identical when `seg_format = 1` (zero v2 segments).
  - Version-aware file-size caps are updated consistently across every native, Alien, and Web/OPFS boundary (`ADMS v1` strictly `<= 67,108,948 B`; `ADMS v2` `SEG-KIND-ROWS` strictly `<= 67,117,156 B`; Section 3.2).
- **Zero crypto changes**: [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) and all cryptographic modules are **completely untouched** (`CRYPTO_HITS = 0`). Sealed `ADME v1` databases enforce inner `ADMS v1` only at trusted sealed ingress/egress boundaries (Section 3.6).
- **Zero new AIR opcodes; distance-evaluation trade-off and optional Wave P2-1b leaves**:
  - **Wave P2-1a and Wave P2-2 require zero compiler or runtime changes**: they reuse R2 Wave 1 `ext-bytes` (kind `64`), per-TC table (`TC+73728..73759`), `ExtBytesRegistry`, and all 14 existing `rt_ext_bytes_*` leaves ([`src/xa_air_rt_w1_data_siv.aln`](../src/xa_air_rt_w1_data_siv.aln)) unchanged.
  - **Why per-lane `ext-bytes-u32-at` + `bits->f64` is rejected for the `ADMH v1` hot loop**: although a `u32` fits in an `i61` fixnum, `bits->f64` reinterprets a 64-bit IEEE-754 binary64 pattern and does **not** widen a 32-bit binary32 word ([`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln) (`:1989-2015`)). Decoding binary32 sign/exponent/mantissa/subnormals manually in pure Alien across `384` lanes per visited node (`~192,000` lane decodes per 500-node query) is slow and error-prone.
  - **Wave P2-1a baseline (zero runtime changes, per-visited-row copy)**: for each visited node `u`, copy its single `dim * 4` byte row (`1,536 B` for 384-dim) via `(ext-bytes-to-str raw row-off (* dim 4))`, convert with `(bytes-to-f32-vec ...)`, validate canonical f32 lanes + cosine norm, and score with `vc/vec-scalar-dist`. Retained heap metadata stays `~41 KiB`; per-query transient nursery allocation is `~1.5 MiB` for 500 visited nodes (`2` transient `1,536 B` buffers per visit), targeting `~0.25-0.40 ms` per query.
  - **Wave P2-1b optional optimization (two general-purpose `ext-bytes` leaves, zero per-row copy for `flags = 0` f32)**: if Wave P2-1a ANN p50 exceeds `0.15 ms` on 10k x 384-dim, add two strictly general-purpose leaves:
    - `(ext-bytes-f32-dot-at (v ext-bytes) (byte-off i64) (q f32-vec) (dim i64)) -> f64`
    - `(ext-bytes-f32-l2-at (v ext-bytes) (byte-off i64) (q f32-vec) (dim i64)) -> f64`
    - **Exact semantics**:
      - Operand type checks (`v : ext-bytes`, `byte_off : fixnum`, `q : f32-vec`, `dim : fixnum`) run **strictly BEFORE** `rt_ext_bytes_resolve` (never touching raw pointers on mistyped operands).
      - Owner/liveness check (`rt_ext_bytes_resolve`), then overflow-safe bounds (`0 <= byte_off`, `0 <= dim <= f32-vec-len(q)`, `dim <= 2^28`, `dim * 4 <= byte_len`, `byte_off <= byte_len - dim * 4`), then sandbox fuel when `sandbox == 2`.
      - **Unaligned little-endian** 32-bit IEEE-754 loads at `base + byte_off + j * 4` (zero alignment precondition on `byte_off`; safe for odd offsets on x86-64, AArch64, and `wasm32`).
      - Exact IEEE-754 binary32-to-binary64 widening per lane (`subnormals`, `signed zero`, `NaN`/`Inf` preserved), accumulated in **exact left-to-right `f64` order** matching `vc/vec-scalar-dist` ([`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln) (`:281-314`)) bit-for-bit with **FMA contraction and SIMD reassociation explicitly prohibited** on all three targets.
      - Drop all raw pointers BEFORE `rt_f64_box` (GC-capable, AIR Rule P1).
      - **Threat-model boundary for P2-1b**: `NaN`/`Inf` lanes automatically yield non-finite `f64` and fail closed with `VecBadSegment` at the caller; accidental corruption is already caught by standalone whole-file CRC32C on open; forged-CRC `-0.0` / `|x| > 2^30` / cosine-tolerance certification uses `ADM_VEC_IMPORT_CERTIFY_LANES` on open (or Wave P2-1a per-row validation).
    - **Compiler/backend registration files** (all required in Wave P2-1b): `src/xa_comp_types.aln`, `src/xa_comp_mac.aln`, `src/xa_air_lower.aln`, `src/xa_air_verify.aln`, `src/xa_air_rt_link.aln`, `src/xa_air_rt_w1_data_siv.aln`, `src/xa_air_rt_x64_tmpl_data.aln` (via `make templates`), `src/xa_be_a64_prog_a.aln`, and `src/xa_be_wasm.aln` / `src/xa_be_wasm_vec.aln`.
    - **Wasm32 bundle-size contract**: Wasm32 supports heap-backed `ext-bytes` (`"has-ext-bytes"` is `true` for `db_mobile` Wasm32 via `ext-bytes-from-str`, [`src/xa_be_wasm_vec.aln`](../src/xa_be_wasm_vec.aln) (`:654,691`)); Wasm32 only lacks the native host-registration ABI. Gate the two P2-1b leaves on **callee reachability** (DCE) so non-`ext-bytes` programs AND `ext-bytes` programs that do not call the leaves (`profile_local`, `profile_core`, `profile_search`) pay **`0 B`** delta, and measure + ratchet the stripped raw and gzip delta on `profile_full` Wasm32 in Wave P2-1b.

### 1.4 Non-Goals and Explicit Deferrals

- **Deferred to future addenda (explicitly NOT in Phase 2)**:
  - **Manifest-tracked `SEG-KIND-VECTOR` checkpoint/recovery**: requires its own design covering `StructEntry` availability, `cut_lsn` binding, WAL replay invalidation of vector rows, recovery dispatch, multi-segment checkpoint emission/validation/rebase, and crash-recovery tests.
  - **Lazy `ADMS v2` reopen for `SEG-KIND-SEARCH` (`ADMF v1`)**: live reopen calls `mseg-reopen-stats` ([`lib/db_mobile/search_attach.aln`](../lib/db_mobile/search_attach.aln) (`:1661-1677`)) to scan all `nd` doc-table entries for `field-len-sums` and cross-segment PK uniqueness, `SearchSegView` accessors lack a `Result` error channel, and `ADMD` deletion checks span all postings. Lazy search reopen is cleanly deferred until a future `ADMF v2` addendum adds header `field-len-sums`, `SearchBadPayload`, `Result`-returning search accessors, and lazy P5 search monotonicity.
- **Unchanged architectural boundaries**:
  - No change to `ADMH v1` on-disk layout.
  - No `ADMS v2` wrapping of sealed `ADME v1` segments.
  - No `sigsetjmp`/`longjmp` `SIGBUS` handler (R2 Section 5.3 OS fault boundary unchanged).
  - No cross-thread sharing of host-mapped `ext-bytes` or mutable global verification bitsets.
  - No cryptographic claim for CRC32C (`ADMS v2` detects accidental corruption and bit-rot; active tampering requires `ADME v1`).

---

## 2. Part 1: Standalone `ADMH v1` Zero-Copy HNSW Vector `ext-bytes` `mmap` View (`VectorSegView`)

### 2.1 Exact Reuse of `ADMH v1` Binary Layout

`VectorSegView` (in new pure module `lib/db_mobile/vector_seg_view.aln`, keeping `lib/db_mobile/vector_seg.aln` below the 2,000 LOC cap) reads the exact existing `ADMH v1` binary format emitted by `admv-encode-impl` / `admv-encode` / `admh-encode` ([`lib/db_mobile/vector_seg.aln`](../lib/db_mobile/vector_seg.aln) (`:785-853`)):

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
  - `tbytes = (n_nodes + 7) >> 3` bytes (unused trailing bits in the last byte must be `0`), followed by 4-byte LE Castagnoli CRC32C over `[0 .. body_len)`. Note that `body_len` after a `1`-byte tombstone bitmap is not 4-byte aligned; the trailer is read via unaligned `ext-bytes-u32-at`.

### 2.2 Fail-Closed Open Validation and Certified Metadata (`admh-open-view-ext`)

`admh-open-view-ext(raw, host-mapped, certify-lanes)` validates a standalone `ADMH v1` snapshot in strict preflight order without copying the vector slab or CSR adjacency arrays or building a `pk-to-ord` HAMT:

1. **Length preflight BEFORE any CRC or trailer access**:
   - Require `n = (ext-bytes-len raw) >= 84` and `n <= ADM_ADMH_MAX_FILE_BYTES (67,108,864)` FIRST; any shorter or oversized buffer returns `(res/Err VecBadSegment)` immediately without touching `raw[n - 4]`.
   - Compute whole-file hardware CRC32C `(ext-bytes-crc32c 0 raw 0 (- n 4))` in place and require equality with `(ext-bytes-u32-at raw (- n 4))` (`~0.8 ms` warm on `15.82 MiB`).
2. **Header and overflow-free section-bounds checks (O(1))**:
   - Require `"ADMH"` magic, `version == 1`, `reserved == 0`, valid `metric`, `1 <= dim <= 4096`, `2 <= M <= 255`, `1 <= ef_con <= 65536`, `flags in {0, 1}`, `0 <= n_live <= n_nodes`, `vec_off == 80`.
   - **Empty-graph checked path (`n_nodes == 0`)**: require `max_level == -1`, `entry_point == -1`, `total_upper_layers == 0`, `n_live == 0`, `graph_off == 80`, `pk_off == 88`, `tomb_off == 88`, `n == 92`, `l0_off[0] == 0`, `up_off[0] == 0`, and return immediately without indexing `levels[entry_point]`.
   - **Non-empty graph (`n_nodes > 0`)**: require `0 <= max_level <= 64`, `0 <= entry_point < n_nodes`, `0 <= total_upper_layers <= checked_mul(n_nodes, max_level)`.
   - Checked u60 section equations: `align8(80 + n_nodes * dim * lane_bytes) == graph_off`, `graph_off <= pk_off`, `align8(pk_off + n_nodes * 36) == tomb_off`, `tomb_off + ((n_nodes + 7) >> 3) + 4 == n`, plus `n_nodes * padded_rw(dim) <= 16,777,216` and `checked_graph_lanes(n_nodes, M, total_upper_layers) <= 16,777,216`.
3. **CSR sub-section endpoints and padding zeros (O(1))**:
   - Compute `l0_off_pos = graph_off + align4(n_nodes)` and `l0_nbr_pos = l0_off_pos + (n_nodes + 1) * 4`; verify `l0_nbr_pos <= pk_off` BEFORE reading `l0_off[0]` and `e0 = l0_off[n_nodes]`; require `l0_off[0] == 0` and `0 <= e0 <= checked_mul(n_nodes, 2 * M)`.
   - Compute `up_off_pos = l0_nbr_pos + e0 * 4` and `up_nbr_pos = up_off_pos + (total_upper_layers + 1) * 4`; verify `up_nbr_pos <= pk_off` BEFORE reading `up_off[0]` and `eu = up_off[total_upper_layers]`; require `up_off[0] == 0`, `0 <= eu <= checked_mul(total_upper_layers, M)`, and `align8(up_nbr_pos + eu * 4) == pk_off`.
   - Verify all four padding gaps are zero bytes: `[vec_end .. graph_off)`, `[graph_off + n_nodes .. l0_off_pos)`, `[up_nbr_pos + eu * 4 .. pk_off)`, and `[pk_off + n_nodes * 36 .. tomb_off)` (at most `<= 23 B` total, O(1)).
4. **Compact `up-base` index, exact tombstone certification, and global PK/token bijection certification**:
   - **`levels` + `up-base` (`10 KiB` read, `40 KiB` `i32-vec`, `~15 us` for 10k nodes)**: scan `levels[0 .. n_nodes)` once to verify `levels[u] <= max_level`, `sum(levels) == total_upper_layers`, `max(levels) == max_level`, and (guarded by `n_nodes > 0`) `levels[entry_point] == max_level`, while filling `up-base[u] = sum_{i < u} levels[i]`.
   - **`tomb_off` exact certification (`1.25 KiB`, `~2 us` for 10k nodes)**: scan all `tbytes` bytes, verifying unused high bits in the final byte are `0` and `n_nodes - tcnt == n_live`. Thus `n_live` is **always certified** on open and safe for admission and selectivity planning.
   - **Global `node_pks` + `sorted_pk_ord` bijection certification (`360 KiB`, `~0.4 ms` for 10k nodes)**: scan `node_pks[0 .. n_nodes)` verifying canonical `i61` `(pk, tok_a, tok_b)` for every ordinal, and scan `sorted_pk_ord[0 .. n_nodes)` verifying strictly ascending canonical `i61` `pk`, `0 <= ord < n_nodes`, and `node_pks[ord].pk == pk` (zero heap HAMT allocated!). Because this runs upfront in `< 0.5 ms`, no malformed untouched branch can ever hide a duplicate PK or non-canonical token from `vec-put`, `vec-delete`, or `vseg-find-pk`.
5. **Vector lane and CSR adjacency validation modes**:
   - **Default standalone open (`certify-lanes = false`, `< 3 ms` warm)**: CSR adjacency lists (including degree, range, `v != u`, `levels[v] >= l`, and **duplicate-edge detection**) and vector lanes are validated fail-closed on every visited node/list (Section 2.3).
   - **Full upfront lane/CSR certification (`certify-lanes = true`, `ADM_VEC_IMPORT_CERTIFY_LANES`)**: additionally sweeps all `n_nodes * dim` vector lanes (with cosine unit-norm check) and all `e0 + eu` CSR edges in place over `ext-bytes` on open, rejecting any forged-CRC corrupt lane or edge before returning a handle (explicitly outside the `< 3 ms` warm target).

### 2.3 Zero-Copy Distance Evaluation, Separate f32/f64 Validators, and 3-Regime Filtered CSR Traversal

`VectorSegView` holds only the 48-byte `ext-bytes` descriptor, `AdmvHeader`, validated section offsets (`l0-off-pos`, `l0-nbr-pos`, `e0`, `up-off-pos`, `up-nbr-pos`, `eu`, `sorted-pk-off`, `tomb-bytes`), `up-base : i32-vec`, `host-mapped : bool`, `lanes-certified : bool`, and `import-id : str`:

- **Memory footprint breakdown (10k x 384-dim, `15.82 MiB` mapped file)**:
  - Mapped file bytes: `16,590,438 B` (`15.82 MiB`, clean file-backed `RssFile`, `0 B` dirty `RssAnon`).
  - Retained `VectorSegView` heap metadata: **`~41 KiB`** (`40 KiB` `up-base` + `< 1 KiB` header/offsets; `0 B` `pk-map` HAMT).
  - Per-query transient allocation: Wave P2-1a `~1.5 MiB` nursery across ~500 visited nodes (`2 x 1,536 B` row copy + `f32-vec` per visited node); Wave P2-1b **`0 B`** per-row copy for `flags = 0` (`f32`).
- **Separate `f32` (`flags = 0`) vs `f64` (`flags = 1`) canonical lane validators** (matching [`lib/db_mobile/vector_seg.aln`](../lib/db_mobile/vector_seg.aln) (`:963-1002`)):
  - **`flags = 0` (`f32`)**: for every lane `j in [0, dim)` of visited node `u` at `row_off = 80 + u * dim * 4`, check raw 32-bit LE word `bits`: reject `bits == 0x80000000` (`-0.0`) or `(bits & 0x7FFFFFFF) > 0x4E800000` (`NaN`, `Inf`, `|x| > 2^30`) with `VecBadSegment`. For `MetricCosine`, accumulate exact `f64` squared norm `n2` over canonical lanes and require `n2 == 1.0` (`dim == 1`) or `0.999999 <= n2 <= 1.000001` (`dim >= 2`).
  - **`flags = 1` (`f64`)**: decode the single visited row at `row_off = 80 + u * dim * 8` into an `f64-vec` and run **pre-demotion** validation FIRST on each original `f64` lane `x`: reject `(not (f64-finite-p x))`, `(neg-zero-p x)`, or `(f64> (f64-abs x) 2^30)` BEFORE f32 rounding (so values just over `2^30` that would round down to `2^30` in f32 are rejected!). Then demote each lane to f32, canonicalize underflow `-0.0` to `+0.0`, and run **post-demotion** `MetricCosine` unit-norm validation over the canonicalized f32 lanes.
- **Distance evaluation (`L2`, `cosine`, `dot`)**: matches `vc/vec-scalar-dist` ([`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln) (`:281-314`)) bit-for-bit (`MetricL2`: left-to-right `f64` sum of `(q[j] - v[u,j])^2`; `MetricIP`: `canon_zero(-dot(q, v[u]))`; `MetricCosine`: `canon_zero(1.0 - dot(q, v[u]))`).
- **Fail-closed CSR adjacency check (including duplicate edges)**:
  - Layer `l >= 1`: read `blk = up_base[u] + (l - 1)`, `o0 = u32(up_off_pos + blk * 4)`, `o1 = u32(up_off_pos + (blk + 1) * 4)`; require `0 <= o0 <= o1 <= eu` and `o1 - o0 <= M`. For each `k in [o0, o1)`, read `v = u32(up_nbr_pos + k * 4)`; require `0 <= v < n_nodes`, `v != u`, `levels[v] >= l`, and **`v` not equal to any earlier neighbor `up_nbr[j]` for `o0 <= j < k`** (else `VecBadSegment`).
  - Layer `0`: read `o0 = u32(l0_off_pos + u * 4)`, `o1 = u32(l0_off_pos + (u + 1) * 4)`; require `0 <= o0 <= o1 <= e0` and `o1 - o0 <= 2 * M`. For each `k in [o0, o1)`, read `v = u32(l0_nbr_pos + k * 4)`; require `0 <= v < n_nodes`, `v != u`, and **`v` not equal to any earlier neighbor `l0_nbr[j]` for `o0 <= j < k`** (else `VecBadSegment`).
- **Selectivity-aware 3-regime filtered traversal & bridge-node discipline** (mirroring production `VecSidecar` / `lib/db/vector.aln:844-861`):
  - **Exact scan (`exact = true`)**: scans every live ordinal `u in [0, n_nodes)` accepted by `allowed`, scoring with `vc/vec-scalar-dist` and sorting by canonical `(score ASC, pk ASC)` -> **bit-identical** to heap `VecSidecar`.
  - **ANN (`exact = false`)**:
    - Effective beam width `ef = imin(imax(k, ef_search), n_nodes)` and reusable visited bitset (`ceil(n_nodes / 8)` bytes = `1.25 KiB` for 10k nodes).
    - **Traversal-through / return-exclusion rule**: tombstoned (base or overlay) and filter-disallowed ordinals are **traversed through** as graph bridge nodes during upper-layer descent and layer-0 expansion, and excluded ONLY from returned candidate hits (so deleting or filtering a hub node never disconnects live regions of the graph).
    - **3-regime filtered planner** (using certified `n_live` and matched candidate count `matched`, identical regime cutoffs to `dv/hnsw-filter-plan`):
      - `Plan 0` (`matched == 0` or `k <= 0`): return empty list immediately.
      - `Plan 1` (low selectivity: `sel <= 2%`, or `sel <= 6% && matched <= 10000`, or `matched <= 4 * ef`, or `matched <= k`): prefilter exact scan over matched ordinals (bit-identical to heap `VecSidecar`!).
      - `Plan 2` (medium selectivity, `<= 30%`): ACORN-style 2-hop predicate-aware expansion (when expanding a neighbor `v` that fails the predicate, also expand `v`'s layer-0 neighbors into the candidate queue up to the `ef` budget).
      - `Plan 3` (high selectivity, `> 30%`): adaptive widened beam (`ef_sc = imin(n_nodes, imax(ef, (ef * 100) / sel_pct))`), falling back to `Plan 2` if fewer than `k` live matching hits are found.
    - **Tie-breaking**: every candidate list and final top-k sort orders strictly by `(score ASC, pk ASC)`.
- **O(log N) PK and token lookup (`vseg-find-pk`, `vseg-read-token`)**:
  - Binary search over `sorted_pk_ord[0 .. n_nodes)` at `sorted_pk_off + mid * 12` (globally certified on open), returning `(ord, tok_a, tok_b)` directly from `node_pks[ord]` at `pk_off + ord * 24` with zero heap `pk-map` or token HAMT.

### 2.4 `VecSidecar` Redesign and Single-Live-PK Mutation State Machine

`VecShard` adopts the sum type `VecShardBacking = (ShardHeap dv/HnswIndex (vec i64) (map i64 bool)) | (ShardMapped VectorSegView (map i64 bool))` with four mandatory `VecSidecar` updates in [`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln):

- **Bypass `vec-shard-cap-for-dim` for `ShardMapped`**: `vec-shard-cap-for-dim(384) = 668` ([`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln) (`:200-209`)) applies ONLY to heap-allocated `ShardHeap` shards. `vec-sidecar-from-mapped-view` accepts any validated `ADMH v1` snapshot up to `ADMV-MAX-FLAT-LANES` / `ADMV-MAX-GRAPH-LANES` (`10k x 384-dim` attaches directly as one `ShardMapped`!).
- **Zero `ShardMapped` entries in `VecSidecar.pk-map`**: `VecSidecar.pk-map` stores ONLY `delta` and `ShardHeap` PKs (`0` entries after reopening a mapped snapshot). `vec-sidecar-get`, `vec-sidecar-token`, `vec-put`, `vec-delete`, and `vec-on-row-incarnation` consult `pk-map` first, then fall back to `vseg-find-pk(view, pk)` across any `ShardMapped` (ignoring ordinals where `base_tomb(u) || (has tombstones-overlay u)`).
- **Separate heap metadata accounting**: `est-physical-bytes` charges each `ShardMapped` only its retained heap metadata (`41 KiB + 24 * |tombstones-overlay|` for 10k nodes), NOT `n_nodes * (rw * 16 + 1536)` (`78.08 MiB`). Any operation that would materialize a `ShardMapped` onto the heap (`vec-rebuild-shards` / `action 24`) checks `est-physical-bytes(dim, live_count, 0, 0) <= max-bytes` BEFORE allocating or mutating state, failing atomically with `VecCapacityExceeded` if it does not fit (and splitting into `<= vec-shard-cap-for-dim` heap shards when it does fit).
- **Single-live-PK replacement and delete state machine**:
  - Invariant: at most **one** live vector exists for any `pk` across `(delta, all ShardHeap, all ShardMapped)`.
  - `vec-delete(vs, pk)`:
    1. If `pk` is in `pk-map` (delta or `ShardHeap`), mark that slot deleted, remove `pk` from `pk-map`, and decrement `live-count` by `1`.
    2. For each `ShardMapped(view, ov)`: call `vseg-find-pk(view, pk)`. If found at ordinal `u` with `not base_tomb(u)` and `not (has ov u)`, insert `(u -> t)` into `ov` and decrement `live-count` by `1` (idempotent: already-tombstoned ordinals never double-decrement `live-count`).
  - `vec-put(vs, pk, raw, tok)`:
    1. Validate & canonicalize `raw` and check capacity BEFORE mutating state (atomic on error).
    2. Run `vec-delete(vs, pk)` first so any prior delta slot, `ShardHeap` slot, or `ShardMapped` base ordinal is tombstoned before appending the new `(pk, canon_raw, tok)` into `delta` and `pk-map` (preserving/advancing `tok` cleanly).
  - `vec-promote-delta(vs)` (`action 23`): promotes only `delta` into a fresh `ShardHeap`, keeping existing `ShardMapped` untouched.
  - `vec-rebuild-shards(vs)` (`action 24`): streams all live entries across `ShardMapped` + `ShardHeap` + `delta` into fresh `ShardHeap` shards (splitting at `vec-shard-cap-for-dim`), verifying `max-bytes` first, and returns the retired `ShardMapped` `import-id` list so the host immediately revokes the old mapping.
  - `vec-search`: merges hits across all `ShardMapped`, `ShardHeap`, and `delta` entries with canonical `(score ASC, pk ASC)` ordering and top-k truncation.

### 2.5 Host-Owned Import C API, Strict `may_unmap` vs `may_unlink`, and Preflighted Commit

- **New Public C API (`ext/db_mobile/core/adm_core.h`)**:
  - `int32_t adm_db_vec_reopen_file(AdmDbHandle *h, int64_t sid, int64_t tid, const char *path, uint64_t max_bytes, uint32_t import_flags, int64_t *out_live_count, int64_t *out_shard_count);`
  - `import_flags` bitmask:
    - `ADM_VEC_IMPORT_COPY_ON_MUTABLE = 0` (default): copies `path` into a private, read-only (`0400`), engine-owned staging file inside the handle's edition directory (`imp-<seq>-<sid>.admh`), guaranteeing immutability even if the caller mutates or deletes `path` later (requires a writable edition directory; fails closed on read-only storage).
    - `ADM_VEC_IMPORT_INPLACE_IMMUTABLE = 1`: maps `path` directly without copying, under the caller's explicit contract that `path` is finalized, write-closed, and immutable for the mapping's lifetime (zero extra disk space; works on read-only handles and read-only storage; engine NEVER unlinks `path`).
    - `ADM_VEC_IMPORT_CERTIFY_LANES = 2`: enables upfront full 3.84M-lane + all-CSR certification on open (can be ORed with `0` or `1`).
    - Unknown flag bits fail closed with `ADM_ERR_BAD_ARG`.
  - Also exposes `adm_db_vec_rebuild(AdmDbHandle *h, int64_t sid, ...)` and `adm_db_vec_drop(AdmDbHandle *h, int64_t sid)` so native callers get deterministic mapping revocation on rebuild/drop (and `adm_db_exec_raw` ALSO parses retired `import_id`s from `action 24`/`27` ADMR responses so raw-ADMQ callers never leak a mapping!).
- **Strict file-admission & immutability validation**:
  - Opens `path` with `O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK`, checks `S_ISREG(st.st_mode)` and `84 <= st.st_size <= ADM_ADMH_MAX_FILE_BYTES (67,108,864)` (rejecting symlinks, directories, FIFOs, and oversized files fail-closed), accounts for 1 transient FD against the 23-FD budget, maps `PROT_READ, MAP_PRIVATE` with best-effort `MADV_RANDOM`, and closes the FD immediately.
- **Disjoint import tracking ID & pre-reserved tracking slot**:
  - Each `h->mapped_segs` entry carries `(map_kind, seg_or_import_id, sid, slot_tok)` where `map_kind in {ADM_MAP_KIND_MANIFEST_SEG, ADM_MAP_KIND_VEC_IMPORT_COPY, ADM_MAP_KIND_VEC_IMPORT_EXTERNAL}`.
  - Standalone imports receive a unique monotonic key `vec-import-<handle_seq>-<sid>` (disjoint from manifest `seg-<c>-<n>.adms`, never passing raw caller paths through `adm_engine_file_name_valid`).
  - **Reserve-before-attach**: `adm_core.c` verifies `h->mapped_seg_count < ADM_MAX_SEG_META` and reserves the slot BEFORE calling `alien_ext_bytes_register` and `adm_vec_reopen_ext_r1`; if the table is full, it fails closed with `ADM_ERR_CAPACITY_EXCEEDED` before touching the engine. Replacing an already-mapped `sid` requires a free temporary slot so the old `slot_tok` stays pinned until the new attachment commits, then immediately revokes the old `slot_tok`.
- **Preflighted fixed-size ack eliminating the PENDING-slot loss race**:
  - `adm_vec_reopen_ext_r1(h, sid, tid, max_bytes, import_id_ptr, import_id_len, slot_tok, certify_lanes, dst, cap)` (in `lib/db_mobile/profile_full_native.aln` + `lib/db_mobile/ffi_ext_native.aln`, excluded from `wasm32`) **AND** `r1-adm-attach-ext` preflight `cap >= 512` (`ADM_ATTACH_ACK_MIN_CAP`) and `(not (ffi-ptr-null? dst))` **BEFORE** calling `attach-fn` or mutating the handle slot!
  - Because the fixed ack ADMR (`[live_count, shard_count, retired_import_ids]`) is guaranteed `<= 256 B`, a short-buffer or null-`dst` call returns `ADM-ABI-ERR-SPAN` with **zero state mutation**, eliminating any possibility of installing `new-p` into `ADM-SLOT-PENDING` while the host revokes `slot_tok`.
  - If `attach-fn` returns an error (or runtime trap), the engine state is unchanged and the host immediately calls `unpin` + `revoke` (quarantining on `ADM_EXT_BYTES_ERR_UNMAP_FAIL`).
- **Strict separation of `may_unmap` vs `may_unlink`**:
  - `ADM_MAP_KIND_MANIFEST_SEG`: `may_unmap` only after `eligible-for-release` + `TC.ffi_depth == 0`; `may_unlink` only after durable manifest publication + zero retained roots + confirmed `revoke == 0` + no uncertain publication outcome.
  - `ADM_MAP_KIND_VEC_IMPORT_COPY`: `may_unmap` after engine retires `import_id` (`action 24`, `action 27`, replace, or `adm_db_close`) at `TC.ffi_depth == 0`; `may_unlink` on the private `imp-*.admh` copy ONLY after confirmed `revoke == 0`.
  - `ADM_MAP_KIND_VEC_IMPORT_EXTERNAL`: `may_unmap` after engine retires `import_id` at `TC.ffi_depth == 0`; **`may_unlink` is ALWAYS FALSE** (the engine NEVER unlinks caller-owned files).
- **Read-only handle support & standalone ADMQ size bounds**:
  - `adm_db_vec_reopen_file` and `OP-VECTOR-SEARCH` are permitted on **read-only** handles (registering an ephemeral session `VecSidecar` without mutating `active-structs` or durable state), enabling clean read-only isolated-process vector benchmarks (`step_full.aln:148,280`). Mutating actions `20..24, 27` remain rejected with `EngReadOnly` on read-only handles.
  - Legacy ADMQ `OP-MAINTAIN` action `26` (`[26, sid, max-bytes, admv-bytes, tid?]`) stays 100% supported (wrapping `admv-bytes` via `ext-bytes-from-str` into `VectorSegView` for `ADMH v1` bytes, or `vec-seg-decode` for legacy non-`ADMH` bytes), bounded by the existing ADMQ wire limits (`ADMQ-MAX-BYTES = 16 MiB` native; `ADMP-WASM-TOTAL-CAP = 12 MiB` combined wire+decode on Wasm32, [`lib/db_mobile/proto.aln`](../lib/db_mobile/proto.aln) (`:69-99`)). Over-limit ADMQ action-26 inputs fail closed with `ADM-ABI-ERR-SPAN` / `STATUS-BAD-REQUEST`; larger standalone snapshots up to `64 MiB` use `adm_db_vec_reopen_file` on native.
  - On `mmap_override = 2`, VA-cap exhaustion, or legacy `adm_serve_loop`, `adm_db_vec_reopen_file` falls back cleanly (within `ADMQ-MAX-BYTES` or heap `ext-bytes-from-str` load) with identical ANN semantics.

---

## 3. Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen (`SEG-KIND-ROWS` `ADRS v2`)

### 3.1 Format Decision and Old-Reader Compatibility (Preventing Silent Rollback)

- **Selected wire format (`ADMS v2` + `ADMN v1` feature bit `ADMN-FEAT-ADMS-V2`)**:
  - Outer segment envelope uses magic `"ADMS"`, **`version = 2`** (`u32` LE at bytes `4..8`), unchanged 80-byte header fields, raw `ADRS v2` payload, and trailing `ADMB` split-prefix/tail block-CRC footer covered by `meta_crc32c`.
  - **Allowed outer/inner version combinations (strictly frozen)**: `ADMS v2` is permitted **ONLY** for `kind == SEG-KIND-ROWS (2)` carrying an `ADRS v2` payload. `adms-encode-v2` and `adms-header-decode-ext` (`version == 2`) fail closed with `SegBadHeader` for all other kinds (`GENESIS`, `REGISTERS`, `SEARCH`, `SEARCH-DEL`, `VECTOR`), and any `ADMS v2` payload that is not `ADRS v2` fails closed with `EngBadPayload`.
- **Exact old-reader behavior (distinguishing codec error vs database-open failure and preventing rollback)**:
  - Why bumping `ADMN` version to `2` is **rejected**: an old v1 reader's `admn-structurally-valid-p` ([`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln) (`:261-268`)) rejects `version != 1`, which would cause `admn-select` (`:566-589`) to ignore the newer generation slot and **silently roll back** to the stale `ADMN v1` slot in the alternate slot!
  - Why `ADMN v1` feature bit `ADMN-FEAT-ADMS-V2 = 0x0001` in header reserved `u16` `r1` (bytes `18..20`, currently `0`) is **airtight**:
    1. On an **old v1 reader** opening a database whose selected manifest lists an `ADMS v2` segment, `admn-structurally-valid-p` checks only `len == 65536`, `"ADMN"`, `version == 1`, `gen >= 1`, `durability`, and `CRC32C` -> returns **`true`** for the newer generation slot!
    2. `admn-select` therefore selects the **newer generation slot** (zero rollback to the alternate slot!) and immediately calls `admn-decode`, which rejects `r1 != 0` at `segment.aln:534` with **`SegBadPadding`** (`code 8`, mapped to `ADM_ERR_CORRUPT` on old DB open) **BEFORE opening or reading a single segment**, with zero writes and zero fallback!
    3. On the standalone **segment codec** (`adms-header-decode` / `adms-header-decode-ext`), an old v1 reader checks `(fx= (bytes-u32-at raw 4) 1)` ([`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln) (`:647,683`)) and immediately fails closed with **`SegBadVersion`** (`code 3`).
  - **No rollback & no retroactive downgrade**: rolling back to an older manifest slot on feature mismatch is strictly forbidden. Setting `seg_format = 1` on a handle controls only **future** checkpoint emissions; an existing edition that lists an `ADMS v2` segment remains v2-gated (`r1 = 1`) until a subsequent v1 checkpoint replaces all listed v2 segments (at which point `r1` clears back to `0`).
  - `v2`-capable readers accept `r1 in {0, 1}` in `admn-decode` (rejecting any unknown bit `r1 & ~1 != 0` fail-closed), and transparently read mixed editions containing both `ADMS v1` and `ADMS v2` segments.

### 3.2 Canonical `ADMS v2` Wire Layout, Split-Prefix/Tail CRC32C, and All Size Ceilings

All multi-byte integers are little-endian:

- **Fixed 80-byte Header (`0 .. 80`)**: identical to `ADMS v1` except `version = 2` and `kind == SEG-KIND-ROWS (2)`:
  - `+0..+4`: magic `"ADMS"`, `+4..+8`: `version = 2`, `+8`: `kind = 2`, `+9..+12`: reserved zero bytes (`0x00, 0x00, 0x00`), `+12..+44`: `schema_fp` (`32 B`), `+44..+48`: `schema_version`, `+48..+52`: `owner_id = 0`, `+52..+56`: `def_version = 0`, `+56..+64`: `cut_lsn` (`u60`), `+64..+72`: `payload_len` (`u60`, `0 <= payload_len <= 67,108,864`), `+72..+80`: `checkpoint_id` (`u60`, `>= 1`).
  - *Page-alignment note*: keeping the shared 80-byte header avoids bloating small segments by 4 KiB; because payload blocks begin at file offset 80, each 64 KiB block spans 17 4-KiB OS pages instead of 16 (at most 1 extra page fault per random cold block).
- **Payload (`80 .. footer_off`, `footer_off = 80 + payload_len`)**:
  - Partitioned into `n_blocks = (payload_len + 65535) >> 16` contiguous blocks (`0 <= n_blocks <= 1024`; `n_blocks == 0` iff `payload_len == 0`).
  - Block `b` (`0 <= b < n_blocks`) has offset `blk_off = b * 65536` and length `blen = min(65536, payload_len - blk_off)` (`1 <= blen <= 65536`).
- **Trailing `ADMB` Split-Prefix/Tail Block-CRC Footer (`footer_off .. file_len`, size `20 + 8 * n_blocks` bytes)**:
  - `footer_off + 0..+4`: magic `"ADMB"` (`4 B`)
  - `footer_off + 4..+8`: `block_size = 65536` (`u32`, must equal `65536`)
  - `footer_off + 8..+12`: `n_blocks` (`u32`, must equal `(payload_len + 65535) >> 16`)
  - `footer_off + 12..+16`: `entry_fmt = 1` (`u32`, must equal `1`: 8-byte `(crc_prefix, tail_raw)` entries)
  - `footer_off + 16 .. footer_off + 16 + 8 * n_blocks`: `n_blocks` 8-byte entries `(crc_prefix[b]: u32, tail_raw[b]: u32)`:
    - Let `k = max(0, blen - 4)`.
    - **`crc_prefix[b]`** = `CRC32C(0, payload[blk_off .. blk_off + k))` (`0` when `k == 0`, i.e., `blen <= 4`).
    - **`tail_raw[b]`** = little-endian `u32` of `payload[blk_off + k .. blk_off + blen)` (exact 4 bytes when `blen >= 4`; zero-padded in high bytes when `1 <= blen < 4`).
  - `file_len - 4 .. file_len`: **`meta_crc32c`** = `CRC32C(CRC32C(0, file[0..80)), file[footer_off .. file_len - 4))`.
- **Proof of immunity to the GF(2) CRC32C constant-residue substitution attack**:
  - A naive `CRC32C(0, block)` over an inner record `M || CRC32C(0, M)` yields the constant Castagnoli residue `0x48674BC7` for *every* valid `(M, T)`, allowing substitution of any distinct equal-length valid `(M', T')` with identical block CRC and identical `meta_crc32c`.
  - Under split-prefix/tail `(crc_prefix, tail_raw)`, when a valid record ends at the block boundary (`blen = |M| + 4`), `k = |M|`, so `crc_prefix = CRC32C(0, M) = T` and `tail_raw = T` directly (no self-cancellation!). Substituting any distinct `(M', T')` requires `CRC32C(0, M') = CRC32C(0, M)` (a true 32-bit CRC32C collision). When a 4-byte inner trailer straddles a 64 KiB boundary `(b, b+1)` with `r in {1, 2, 3}` trailing bytes in block `b+1`, `tail_raw[b]` binds the `4 - r` leading trailer bytes verbatim (excluded from `crc_prefix[b]`), and `tail_raw[b+1]` (for final `blen == r < 4`) or `crc_prefix[b+1]` binds the remaining `r` bytes verbatim without constant-residue cancellation.
  - Requires **zero new runtime builtins** (uses only `ext-bytes-crc32c`, `ext-bytes-u32-at`, and `ext-bytes-u8-at` for `blen < 4`).
- **Exact file size bounds and manifest binding**:
  - `ADMS-V2-MIN-BYTES = 100` (`payload_len = 0, n_blocks = 0`).
  - `file_len = 100 + payload_len + 8 * n_blocks`.
  - `ADMS-V2-MAX-FILE-BYTES = 67,117,156` (`100 + 67,108,864 + 8,192`; `0.012%` overhead at 64 MiB, `~1,220 B` at 10 MiB).
  - `SegEntry.length == file_len`; `SegEntry.crc32c == meta_crc32c` for `ADMS v2` (whole-file CRC32C for `ADMS v1`).
  - **Open-time verification in `verify-one-seg-ext` (`recover.aln:373-438`)**: for `ADMS v2` (`kind == SEG-KIND-ROWS`), checks `file_len == SegEntry.length == 100 + payload_len + 8 * n_blocks`, `"ADMB"` magic, `block_size == 65536`, `entry_fmt == 1`, `n_blocks == (payload_len + 65535) >> 16`, and `meta_crc32c == trailer == SegEntry.crc32c` (`<= 8,292 B` hashed, `< 15 us`) plus all header/manifest cut/schema checks; under `open_verify = full` (or default), additionally verifies all `n_blocks` `(crc_prefix, tail_raw)` pairs eagerly on open, whereas under `open_verify = lazy-block` payload blocks are verified on demand via `VerifiedView`.
  - **`eng-ckpt-start` (`lib/db_mobile/engine.aln:1142-1185`)**: when `seg_format == 2`, emits `ADMS v2` via `adms-encode-v2`, sets `SegEntry.crc32c` from `meta_crc32c` (the trailing 4 bytes of `seg-b`, NOT `bytes-crc32c seg-b 0 (sbytes - 4)`!), sets `Manifest.feat-flags = 1`, and widens `snap-ckpt-est-parts` (`engine.aln:247`) by `16 + 8 * ((est + 65535) >> 16)` bytes so pre-admission and post-encode storage reserve checks stay exact.
- **Complete inventory of version-aware size-ceiling sites updated in Wave P2-2** (`ADMS v1` strictly `<= 67,108,948`; `ADMS v2` `SEG-KIND-ROWS` `<= 67,117,156`):
  - `lib/db_mobile/segment.aln` (`:330` `check-segs`, `:647`, `:683`, `ADMS-V2-MAX-FILE-BYTES`)
  - `lib/db_mobile/recover.aln` (`:373-438` `verify-one-seg-ext`)
  - `lib/db_mobile/row_seg_view.aln` (`:861-884` `row-seg-validate-ckpt-ext`)
  - `lib/db_mobile/engine.aln` (`:247` `snap-ckpt-est-parts`, `:1179` `eng-ckpt-start`)
  - `lib/db_mobile/step_open.aln` (`:538` `handle-load-chunk`, charging footer + bitmaps + peak simultaneously live chunk/builder/output storage against `manifest-heap-budget`)
  - `ext/db_mobile/core/adm_types.h` (`:47` add `ADM_ADMS_V2_MAX_FILE_BYTES = 67117156u`, keeping `ADM_ADMS_MAX_FILE_BYTES = 67108948u`)
  - `ext/db_mobile/core/adm_core.c` (`:3116`, `:3128-3129`, `:4538`, `:4605`, `:4934-4942`)
  - `ext/db_mobile/core/adm_store_posix.c` (`:2399`, `:2419-2422`)
  - `ext/db_mobile/web/worker.mjs` (`:1943`, `:1985` Web/OPFS checkpoint streaming; sealed path remains strictly `<= 67,108,948` inner `ADMS v1`)

### 3.3 ABI-Safe C API (`AdmOpenOptsV2`) and Wire Contract

- **Zero ABI break**: existing `AdmOpenOpts` and `adm_db_open_with_opts` ([`ext/db_mobile/core/adm_core.h`](../ext/db_mobile/core/adm_core.h) (`:92-97,125-126`)) remain **100% unchanged** so old compiled binaries and field-by-field C initializers never read past the struct or pass indeterminate trailing fields.
- **New version/size-tagged C API (`ext/db_mobile/core/adm_core.h`)**:
  - `AdmOpenOptsV2` starts with `uint32_t struct_size;` (`== sizeof(AdmOpenOptsV2)`) and `uint32_t abi_version;` (`== ADM_OPEN_OPTS_V2_VERSION`, `2`), followed by `require_writable`, `mmap_override`, `open_defs_mv`, `open_defs_mv_len`, plus:
    - `int32_t open_verify;`: `0 = ADM_OPEN_VERIFY_DEFAULT` (`full` on both v1 and v2), `1 = ADM_OPEN_VERIFY_FULL` (eager all-blocks + global P5 scans), `2 = ADM_OPEN_VERIFY_LAZY_BLOCK` (lazy per-64 KiB block-CRC on `ADMS v2` `SEG-KIND-ROWS`; **`ADMS v1` segments still unconditionally run full eager verification**). Any other value fails closed with `ADM_ERR_BAD_ARG`.
    - `int32_t seg_format_override;`: `0` = default `ADMS v1`, `1` = force `ADMS v1`, `2` = opt-in `ADMS v2` for `SEG-KIND-ROWS` checkpoints. Any other value fails closed with `ADM_ERR_BAD_ARG`.
  - `int32_t adm_db_open_with_opts2(AdmShell *shell, const char *db_name, const AdmOpenOptsV2 *opts, AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded);`
  - `int32_t adm_db_set_seg_format(AdmDbHandle *h, int32_t seg_format);` (allows newly created databases from `adm_db_create` to opt into `ADMS v2` before their first checkpoint without closing/reopening; rejects `seg_format == 2` on sealed handles with `ADM_ERR_BAD_ARG`).
- **ADMQ wire protocol (fail-closed negotiation)**:
  - `OP-OPEN-BEGIN`: retains the existing 7-element list for legacy default opens (`open_verify = full`, `seg_format = 1`), AND accepts a 9-element list `[exp-sv, req-w, adp-w, adp-cls, free-b, gch, hid, open-verify, seg-format]`. Hosts send the 7-element request when both options are defaults and the 9-element request when either option is explicitly non-default, so older engines requiring exactly 7 fields reject unsupported explicit options with `STATUS-BAD-REQUEST` rather than silently dropping them.
  - `OP-MAINTAIN` action `1` (checkpoint): retains `[1, ckpt_id, free_bytes]` (uses `CoreState.r2.seg-format`) AND accepts `[1, ckpt_id, free_bytes, seg_format]` (`1` or `2`; invalid values fail closed with `STATUS-BAD-REQUEST`).
  - `open-verify` and `seg-format` persist on `CoreState.r2` for the lifetime of the handle (and `AdmDbHandle` mirrors `seg_format` on native/Web).
  - Swift/Kotlin/Web SDKs surface `openVerify?: 'full' | 'lazy-block'` and `segFormat?: 1 | 2` identically, forwarding the exact 7- vs 9-element `OP-OPEN-BEGIN` wire.

### 3.4 Correct-by-Construction `VerifiedView`, Pure Threading, and Unified Corruption State Machine

- **Split eager vs lazy envelope decoders (zero silent bypass for existing callers)**:
  - `sg/adms-decode-ext` remains **strictly eager** for BOTH `ADMS v1` (whole-file CRC) and `ADMS v2` (`meta_crc32c` + all `n_blocks` split-prefix/tail entries), returning a `VerifiedView` with `spec = nil`. Existing callers (`sync_persist.aln`, `search_attach.aln`, `row-seg-validate-ckpt-ext`, and `open_verify = full`) keep 100% eager verification unchanged.
  - `sg/adms-decode-ext-lazy` is invoked **only** when `version == 2 && kind == SEG-KIND-ROWS && open_verify == lazy-block`. It verifies the 80-byte header, `ADMB` footer, and `meta_crc32c` (`<= 8,292 B`, `< 15 us`), copies the `8 * n_blocks` footer table onto the immutable Alien heap (immune to post-open footer page eviction), and returns a lazy `VerifiedView` (`spec != nil`).
- **Private `VerifiedView` wrapper (in `lib/db_mobile/verified_view.aln`)**:
  - Encapsulates `(raw ext-bytes)` (unexported!), `(id VerifiedSegId)` where `VerifiedSegId = (seg-key: str, meta-crc: i64, gen-tag: i64)` (binding unique segment name + manifest-bound `meta_crc32c` + backing generation `res_id` or heap allocation tag; **never `seg-key` alone**!), and `(spec (? VerifiedBlockSpec))` holding `payload-len`, `n-blocks`, and heap-copied `block-table` (`8 * n_blocks <= 8,192 B`).
  - **Sole semantic read primitives**: `vv-ensure-range`, `vv-u8-at`, `vv-u32-at`, `vv-i61-at`, `vv-eq-str-at`, `vv-to-str`. Every primitive checks `[off, off + len) <= payload_len` BEFORE arithmetic/loads, invokes `vblk-ensure-range` when `spec != nil`, and threads the updated bitmap. `RowSegView` stores ONLY `vv : VerifiedView`, so raw `ext-bytes` is unreachable from `RowSegView`.
- **Per-block verification rule (`vblk-ensure-range`) & partial-progress preservation**:
  - `CoreState.r2.verified-blocks` has type `(map VerifiedSegId u8-vec)` (`<= 128 B` per 64 MiB segment; `<= 56 KiB` worst case across 448 segments).
  - For any non-empty read `[off, off + len)` (`len > 0`, `0 <= off`, `off + len <= payload_len`), iterates `b` from `b_lo = off >> 16` to `b_hi = (off + len - 1) >> 16`:
    - **Cache hit (`bit b == 1`)**: O(1) pure load, **zero verification-cache allocation and zero handle-slot swap**, continue.
    - **Cache miss (`bit b == 0`)**: computes `blk_off = b << 16`, `blen = min(65536, payload_len - blk_off)`, `k = max(0, blen - 4)`, checks `CRC32C(0, raw[blk_off .. blk_off + k)) == want_prefix[b]` AND `le32_zero_padded(raw[blk_off + k .. blk_off + blen)) == want_tail[b]`.
      - **On match**: sets bit `b` in `bm`, sets `dirty = true`, continues.
      - **On mismatch**: immediately stops WITHOUT setting bit `b`, returning `(Err CodecBadPayload, bm_so_far, dirty_so_far)` so any earlier good blocks verified in the same multi-block span are NOT lost on retry!
  - **Honest "verify on first access" scope**: each block is verified on first successful committed access per backing generation per open handle (at most `n_blocks <= 1,024` successful commits per segment per handle lifetime). Because clean `MAP_PRIVATE` pages can be reclaimed by the OS and faulted back from storage later, this guarantee is **explicitly conditional on subsequent backing-byte stability across OS page-ins** (consistent with parent R2 Section 5.3). Deployments requiring post-open re-fault immunity use `mmap_override = 2` (heap copy) or `ADME v1` sealed mode.
- **Exact pure state threading across `Engine`, `query.aln`, and direct R1 FFI**:
  - At every request boundary (`step_local.aln` `OP-GET`, `OP-QUERY`, `OP-WRITE`, `OP-MAINTAIN` checkpoint, `fast-get-body`, `fast-range-body`), the active `vcache = CoreState.r2.verified-blocks` is resolved once and threaded explicitly through `eng-get-row`, `eng-get-staged-row`, `eng-stage-write`, `eng-ckpt-start`, `qry-exec`, and `row_seg_view.aln` accessors, returning `(VblkResult T)` carrying `(updated-vcache, dirty-bool, corrupt-id-or-nil, result)`.
  - **Updated direct FFI callback signatures across all 4 profiles** (`profile_{local,core,search,full}_native.aln` + `ffi_lib.aln`):
    - `get-fn : (fn (s i64 i64) (pair (? s) (res/Result str i64)))`
    - `range-fn : (fn (s i64 i64 i64 i64) (pair (? s) (res/Result str i64)))`
    - On a **warm hit** (`dirty == false` and no new corrupt segment): callback returns `(nil . res)` -> `r1-adm-get-pk` / `r1-adm-range-pk` stay on `ffi-handle-get` with **zero additional verification-cache allocation and zero handle-slot swap**.
    - On a **cold miss or corruption latch** (`new-s != nil`): `r1-adm-get-pk` / `r1-adm-range-pk` commits `new-s` into the same handle via `ffi-handle-take` -> `ffi-handle-put` (checking `slot != nil` and `ADM-SLOT-IDLE`) **BEFORE** returning the result, including before short-buffer `-(rlen + 64)` and before returning `ADM-ABI-ERR-CORRUPT`!
  - **Monotonic safety invariant**: even if an updated bitmap were never committed, omitting a bit can only cause harmless re-verification, never skip verification.
- **Exact `R2ExtState` preservation across lifecycle transitions**:
  - `finish-ro-open` (`step_open.aln:696`), `handle-open-end` (`step_open.aln:822`), `handle-manifest-report` on `PHASE-OPEN-FINISHING -> PHASE-READY` (`step_local.aln:510`), and checkpoint publish/abandon (`step_local.aln:526`) MUST preserve `(open-verify, seg-format, verified-blocks, corrupt-segs)` in `CoreState.r2` (never resetting them to `(ss/r2-ext-empty)`!).
  - `build-writable-open-engine` (`step_open.aln:720`) reuses `verified-blocks` populated during `finalize-load` and WAL replay.
  - On checkpoint publish, evict from `verified-blocks` ONLY keys whose `seg-key` appears in `eligible-for-release`, so concurrently rooted older snapshots keep their verified bits until released.
- **Unified corruption error code & handle state machine**:
  - Add **`ADM-ABI-ERR-CORRUPT = -14`** in `lib/db_mobile/ffi_slot.aln` and `ext/db_mobile/core/adm_types.h`; map `EngBadPayload` / `CodecBadPayload` in `fast-get-body` / `fast-range-body` (`step_local.aln:130-165`) to `ADM-ABI-ERR-CORRUPT` (`-14`) and map `-14 -> ADM_ERR_CORRUPT` in `adm_core.c:map_abi_error` (`:592`).
  - **Unified public status**:
    - Corruption detected during open or WAL replay (before `PHASE-READY`): fails open cleanly with `RecSegmentCorrupt` -> `STATUS-CORRUPT` / `ADM_ERR_CORRUPT` with zero partially published state.
    - Corruption detected at query, write, or checkpoint time (in `PHASE-READY`): returns `STATUS-CORRUPT` (ADMQ) / `ADM_ERR_CORRUPT` (direct R1), never returning absence (`NotFound`) or partial success.
  - **Segment quarantine state machine**:
    - On any block-CRC mismatch or lazy P5 monotonicity violation on segment `id`, bit `b` is NOT set and `id` is added to `CoreState.r2.corrupt-segs`.
    - Any subsequent read, write-lookup, or checkpoint touching `id` fails closed immediately with `STATUS-CORRUPT` / `ADM_ERR_CORRUPT` (preventing broken checkpoints or unbounded WAL growth), while leaving `OP-CLOSE` / `adm_db_close` fully functional to cleanly unpin, revoke, and release all mappings.

### 3.5 Staged `ADRS v2` Lazy Open, Exact Lazy P5 Bisect, and Checkpoint Integrity Sweep

- **Staged multi-block `ADRS v2` lazy open (`row-seg-open-view-ext-lazy`)**:
  1. Verify `[0, 24)` via `vv-ensure-range` BEFORE sniffing `"ADRS"` magic and `version == 2` (`engine.aln:1765`). Reject any non-`ADRS v2` payload inside `ADMS v2` with `EngBadPayload`.
  2. Parse `(nt, dir_off, rows_off, slen)` and validate `nt <= MAX-TABLES`, `slen >= 14`, `exp_dir == dir_off`, `exp_rows == rows_off <= payload_len`.
  3. Verify **`[24, rows_off - 24)`** via `vv-ensure-range` across **ALL** 64 KiB blocks intersecting `ADSC` + table directory (so multi-table schemas exceeding 64 KiB are 100% block-CRC-verified before `adsc-decode` or `parse-dir-loop` reads a byte!).
  4. Validate `ADSC` and every `RowSegDirValid` contiguous-packing invariant ([`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) (`:5190`)) plus `validate-table` for each table. For any empty table (`nrows == 0`), verify `offs[0] == dstart == end_off` immediately via `vv-u32-at`.
  5. Open complexity is `O(|ADSC| + nt * |tables|)` (verifying 1 block on our single-table 100k-row benchmark fixture = `~68 KiB` total header+block0+footer I/O, ~140x less than `9.5 MiB`, while verifying `ceil(rows_off / 65536)` blocks on huge schemas).
  6. Note on **replaying vs clean-cut reopen**: if uncheckpointed WAL frames exist after `cut_lsn`, replay may look up base rows via `VerifiedView` before `PHASE-READY`, verifying only the blocks touched by replayed PKs and failing open cleanly with `RecSegmentCorrupt` if any replay-touched block is corrupt.
- **Exact lazy P5 bisect (separate closed exact-search and half-open lower-bound invariants)**:
  - **`bsearch-exact-lazy`** on closed `[lo, hi]` (initial `0, nrows - 1`; `nrows == 0` returns `Ok -1` with 0 reads):
    - While `lo <= hi`: `mid = lo + (hi - lo) / 2` (`0 <= mid < nrows`). Read canonical `i61` `mpk` via `vv-i61-at` (verifying block(s) covering `[pk_off + mid * 8, pk_off + mid * 8 + 8)`). Enforce **strict** `(not has-lo || lo-pk < mpk) && (not has-hi || mpk < hi-pk)` (no optional step-0 endpoint bracket).
    - If `mpk == target`: verify immediate neighbors `(mid == 0 || pk(mid - 1) < mpk)` and `(mid + 1 == nrows || mpk < pk(mid + 1))` before returning `Ok mid`.
    - When `lo > hi`: invariants guarantee `hi == lo - 1`, `(hi < 0 || pk(hi) < target)`, `(lo >= nrows || target < pk(lo))`, and `(hi < 0 || lo >= nrows || pk(hi) < pk(lo))`.
    - Exact step bound for all `nrows >= 1`: **`<= Nat.log2 nrows + 1`** pivot probes (`<= Nat.log2 nrows + 2` recursive calls) + at most `2` terminal neighbor reads.
  - **`bsearch-lower-lazy`** on half-open `[lo, hi)` (initial `0, nrows`; `nrows == 0` returns `Ok 0` with 0 reads; **never indexes `pk(nrows)`**!):
    - While `lo < hi`: `mid = lo + (hi - lo) / 2` (`0 <= mid < nrows`). Read canonical `i61` `mpk` via `vv-i61-at`. Enforce **strict** `(not has-lo || lo-pk < mpk) && (not has-hi || mpk < hi-pk)`. Recurse on `[mid + 1, hi)` if `mpk < target`, else `[lo, mid)`.
    - At termination (`lo == hi`): verify `(lo == 0 || pk(lo - 1) < target)`, `(lo == nrows || target <= pk(lo))`, and `(lo == 0 || lo == nrows || pk(lo - 1) < pk(lo))` (guarded so `pk(lo)` is read ONLY when `lo < nrows`).
    - Exact step bound for all `nrows >= 1`: **`<= Nat.log2 nrows + 1`** pivot probes (`<= Nat.log2 nrows + 2` recursive calls) + at most `2` terminal neighbor reads.
- **Endpoint checks & mandatory full-block checkpoint integrity sweep**:
  - `row-seg-materialize-table` and `count-merged-table`/`enc-merged-loop` (`row_seg_view.aln:449,645`) verify exact `offs[0] == dstart && offs[nrows] == end_off` on every table (catching slack/unreferenced bytes).
  - Before replacing a lazy `RowSegView` during `eng-ckpt-start`, the engine executes an explicit **`vv-verify-all-blocks`** sweep over all `n_blocks` of every input lazy `RowSegView` AND checks global PK/offset monotonicity so corruption in a base body hidden beneath a delta/tombstone overlay is **always** detected before publication!
- **Explicit threat-model distinction (`lazy-block` vs `full`)**:
  - Against **accidental corruption / bit-rot**: 100% of touched blocks are verified via `(crc_prefix, tail_raw)` before read; untouched-block corruption is detected on first read or at the next full scan / checkpoint sweep.
  - Against **encoder bugs or forged-CRC active tampering** (valid CRCs over non-monotonic PKs): `lazy-block` guarantees termination, bounds safety, and fail-closed detection on any touched inversion, full scan, or checkpoint sweep, while an untouched non-monotonic subtree can misroute a point lookup to `NotFound`; `open_verify = full` rejects global inversions upfront at open, and `ADME v1` provides cryptographic authenticity.

### 3.6 Sealed Mode Boundary Enforcement, `madvise`, and `SIGBUS` / Truncation

- **Trusted sealed ingress/egress enforcement (`ADME v1`)**:
  - `adm_db_open_sealed` ([`ext/db_mobile/core/adm_core.h`](../ext/db_mobile/core/adm_core.h) (`:133`)) does not accept `AdmOpenOptsV2` and always runs eager per-64 KiB AEAD chunk authentication.
  - At native `adm_core.c` and Web `ext/db_mobile/web/worker.mjs` sealed ingress (immediately after `segment_open` / `segmentOpen`, BEFORE handing plaintext to the engine loader), verify inner segment `version == 1` and reject any authenticated-but-unsupported inner `ADMS v2` with `ADM_ERR_CORRUPT`.
  - At sealed egress (`adm_db_set_seg_format` and checkpoint emission on native and Web), reject `seg_format == 2` on a sealed handle with `ADM_ERR_BAD_ARG` and assert emitted inner `version == 1`.
- **Plaintext chunked heap fallback**: when `mmap_override = 2`, VA-cap fallback, or Wasm32 loads an `ADMS v2` segment via `OP-LOAD-CHUNK` + `ext-bytes-from-str`, `open_verify = lazy-block` executes the exact same `VerifiedView` path cleanly (verifying each 64 KiB block on first read).
- **Best-effort `madvise` contract and `SIGBUS` / truncation boundary**:
  - `adm_store_handle_mmap_segment` ([`ext/db_mobile/core/adm_store_posix.c`](../ext/db_mobile/core/adm_store_posix.c) (`:2391-2436`)) treats `madvise` strictly as a best-effort POSIX hint (never a correctness assumption; failures are ignored safely). Set initial hint to `MADV_RANDOM` for both `ADM_SEG_KIND_ROWS` and `ADM_SEG_KIND_SEARCH` (preventing unwanted cold Linux readahead on `ADMF` too; `adm_core.c:3128` controls allowed `mmap` segment kinds). In Wave P2-3, benchmark optional best-effort `MADV_WILLNEED` over `[blk_off, blk_off + blen)` prior to cold block CRC so a 64 KiB block does not pay 16-17 serial synchronous page faults.
  - Parent R2 Sections 5.1-5.3 remain 100% in force (`O_NOFOLLOW`, `S_ISREG`, `fstat` exact size check, immediate `close(fd)`, exclusive `flock`, zero `sigsetjmp`/`longjmp`). Lazy open can defer an existing media fault in an untouched block, and external post-open truncation bypassing `flock` can fault either v1 or v2 mappings on later reads. Setting `mmap_override = 2` removes this database's `mmap` path (without claiming process-wide `SIGBUS` immunity from unrelated mappings).

---

## 4. Formal Verification Plan (Lean 4)

Seven new public Init-only theorems (`0 sorry`, `0 axiom`, 100% `#print axioms` audited, wired into `make verify-db-mobile` and `make verify`, raising [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean) from 33 to 40 public theorems), plus one mandatory existing-model correction:

1. **`admh_mmap_section_bounds_no_overflow`**:
   - Models **all** attempted reads of `decAdmhOpenView` (including short-buffer `n < 84` rejection, empty-graph `n_nodes == 0` path, header/CSR offset words before validation, unaligned trailer after 1-byte `tomb`, and rejection paths).
   - Proves `AllReadsInBounds bufLen ops` on ANY raw buffer, mutual disjointness and declared field alignments (with explicit unaligned-load proof for the trailer), and checked address conversion free of wraparound under BOTH 64-bit native (`base64 + bufLen < 2^64`) AND 32-bit Wasm32 linear memory (`base32 + bufLen < 2^32`).
2. **`admh_csr_neighbor_in_bounds`**:
   - Models all attempted reads used to establish a CSR slice `[o0, o1)` (including rejection paths for OOB offsets, bad degree, self-edge, duplicate edge, and upper-layer level violation) and proves every CSR neighbor read, vector row `[80 + v * dim * lane_bytes, 80 + (v + 1) * dim * lane_bytes)`, `node_pks[v]`, and `tomb[v / 8]` lies strictly in bounds of `bufLen`.
3. **`p5_adms_v2_segment_decoder_safe`**:
   - Mirrors `p5_adms_segment_decoder_safe` (`DbMobileProofs.lean:3298`) for `ADMS v2` with 8-byte `(crc_prefix, tail_raw)` footer entries.
   - Proves on ANY byte buffer (including short/malformed rejection paths): `AllReadsInBounds buf.length r.2`, and whenever decoding succeeds, establishes `kind = SEG-KIND-ROWS`, `n_blocks = (payLen + 65535) / 65536`, `file_len = 100 + payLen + 8 * n_blocks = buf.length`, and exact `meta_crc32c` span `[0, 80) ++ [80 + payLen, file_len - 4)`.
4. **`adms_v2_block_range_cover_sound`**:
   - For any `payload_len > 0` and valid read span `[off, off + len)` (`len > 0`, `off + len <= payload_len`), proves `b_lo <= b_hi < n_blocks`, every byte `i in [off, off + len)` belongs to some block `b in [b_lo, b_hi]` and lies in either block `b`'s `crc_prefix` range `[blk_off, blk_off + k)` or `tail_raw` range `[blk_off + k, blk_off + blen)` where `k = max(0, blen - 4)`, and every 8-byte footer entry `[footer_off + 16 + b * 8, footer_off + 16 + b * 8 + 8) <= file_len - 4` is strictly in bounds.
5. **`adms_v2_verified_view_read_domination`**:
   - Models `VerifiedView` + `vblk_ensure_range` with identity-keyed cache `(seg_key, meta_crc, gen_tag)`.
   - Proves: (a) every semantic payload byte read through `VerifiedView` lies in a block `b` whose cache bit is `1` for that exact `VerifiedSegId`; and (b) `bit(id, b) = 1` holds ONLY after `(crc_prefix[b], tail_raw[b])` matched the manifest-bound `ADMB` entry for `id` (never set on mismatch, never aliased across distinct identities).
6. **`adms_v2_lazy_bisect_terminates_and_bounds_safe`**:
   - Models BOTH `bsearch_exact_lazy` (closed `[lo, hi]`) and `bsearch_lower_lazy` (half-open `[lo, hi)`, `hi <= nrows`, including `nrows == 0`).
   - Proves: (a) for all `nrows >= 1`, termination in `<= Nat.log2 nrows + 1` pivot probes (`<= Nat.log2 nrows + 2` recursive calls) plus `<= 2` terminal neighbor reads; (b) every PK read (including neighbor checks, never indexing `pk(nrows)`) is guarded by `vblk_ensure_range` and strictly inside `[pk_off, row_offs_off) <= bufLen`; (c) exact found/not-found/lower-bound neighbor invariants at termination; and (d) any encountered monotonicity violation returns `Err CodecBadPayload`.
7. **`ckpt_rebase_before_release_fence_safe`**:
   - Models **ordinary retirement**, **abort/failed-open**, and **terminal close** transitions separately over the exact live root tuple (`pub_snap`, `dur_snap`, `staged_head_snap`, `staged`, `pub_unflushed`, `open_loaded_segs`, `ckpt_attached_segs`, `search_indexes`, `vectors`) across mapped kinds (`ROWS`, `SEARCH`, `VEC_IMPORT_COPY`, `VEC_IMPORT_EXTERNAL`).
   - Proves from transition rules (not an assumed release predicate): (a) `may_unmap` holds only when zero live roots reference the token and `ffi_depth == 0` (except terminal close / failed-open drain); (b) `may_unlink` holds ONLY for engine-owned files after durable manifest transition (for manifest segments), zero live roots, confirmed `revoke == 0`, and no uncertain publication outcome; and (c) `VEC_IMPORT_EXTERNAL` NEVER satisfies `may_unlink`.
8. **Wave P2-2 existing-model alignment (`SearchSegViewValid`, `DbMobileProofs.lean:5605-5641`)**:
   - Fixes the stale `decAdmfOpenView` model (`nf` at byte 28, `stride := 21 + nf`) to match live [`lib/db_mobile/search_attach.aln`](../lib/db_mobile/search_attach.aln) (`:166,630-655`) (`nf` at byte 8, `stride := 24 + align8(nf)`), verified against shared canonical and malformed fixtures.

---

## 5. Benchmark Methodology, Test Matrix, and Wave Plan

### 5.1 Matched Isolated-Process Benchmark Additions (`bench/db_mobile/bench_r2_reopen.c`)

All benchmarks run in fresh isolated processes (quiet host, `>= 5` trials, medians reported, `mincore()` confirming `mincore_res == 0` on evicted runs), sampling `/proc/self/status` (`VmHWM`, `RssAnon`, `RssFile`) and `getrusage` (`ru_majflt`, `ru_minflt`) at `(1) after open`, `(2) after q1`, and `(3) after q100` (or `q50` for vectors), and reporting `open_ms`, `q1_ms`, `q100_ms`, AND cumulative **`open_ms + q1_ms`** and **`open_ms + q100_ms`**:

- **Timer-boundary parity fix in `bench_r2_reopen.c`**: align `run_sqlite_arm` (`:475-483`) so `q1_ms` materializes all columns (`sqlite3_column_int64`/`sqlite3_column_text`/`sqlite3_column_bytes`) equivalently to `run_alien_arm`'s `parse_alien_row`, and record SQLite `prepare` timing separately so open boundaries are transparent.
- **`rows_100k_evicted_v2` and `rows_100k_warm_v2` (read-only clean-cut reopen, 5 matched arms in the same run)**:
  1. `alien_v1_mmap_on` (matched same-build `ADMS v1` `mmap` baseline);
  2. `alien_v2_full_mmap_on` (`ADMS v2` + `ADM_OPEN_VERIFY_FULL`);
  3. `alien_v2_lazy_mmap_on` (`ADMS v2` + `ADM_OPEN_VERIFY_LAZY_BLOCK`);
  4. `sqlite3_mmap_0`;
  5. `sqlite3_mmap_512m`.
  - Asserts exact ordered row parity and 64-bit FNV-1a parity hash (`"cafaa6c8eb0726bb"`) across all 100 lookups, plus a profiled open-phase breakdown (`manifest`, `inspect`, `genesis/log`, `seg_load`, `open_end`) to track the fixed open floor separately from segment verification.
- **`vector_10k_384d_mmap` (isolated-process read-only standalone reopen, evicted + warm, matched fixture)**:
  1. `alien_admh_v1_mmap` (`adm_db_vec_reopen_file` -> `VectorSegView` zero-copy `mmap`, reporting Wave P2-1a and optional Wave P2-1b separately);
  2. `alien_admh_v1_heap` (control arm: `mmap_override = 2` -> `admv-decode` heap `VecSidecar`).
  - Asserts exact ordered `(pk, f64_bits(score))` equality on `exact = true` scans, exact `f64_bits(score)` equality for every shared PK on ANN scans, and recomputes `recall_at_10` (`>= 0.9900`) against the exact flat-scan oracle on the frozen 10k x 384-dim cosine corpus (`M=16`, `ef_con=100`, `ef_search=64`, 50 queries). Separately reports mapped bytes (`15.82 MiB`), retained heap metadata (`~41 KiB`), `RssAnon`, `RssFile`, `VmHWM`, `open_ms`, `q1_ms`, `q50_ms`, and optional `ADM_VEC_IMPORT_CERTIFY_LANES` open time.

### 5.2 Negative, Corruption, Substitution, ABI, Lifecycle, and Cross-Target Test Matrix

Wired into `tests/db_mobile/run_db_mobile_tests.aln` and `make test-sanitizers`:

- **`ADMS v2` format, corruption & substitution tests**:
  - **Valid-record substitution tests** (single-block AND final-block AND boundary-straddling 4-byte trailer): confirm two distinct equal-length valid records ending in CRC32C trailers ALWAYS produce distinct `(crc_prefix, tail_raw)` and fail closed on substitution.
  - 1-bit flip in block `0` -> rejected at `open()` in both `lazy-block` and `full` (`RecSegmentCorrupt` / `ADM_ERR_CORRUPT`).
  - 1-bit flip in middle block `b_mid` -> **clean-cut fixture**: `full` rejects at `open()`; `lazy-block` opens, reads from untouched blocks succeed, ANY read touching `b_mid` fails closed with `STATUS-CORRUPT` / `ADM_ERR_CORRUPT` (`ADM-ABI-ERR-CORRUPT = -14`), quarantines the segment, and keeps failing closed; **replaying fixture** where WAL replay touches `b_mid`: fails open with `RecSegmentCorrupt` before `PHASE-READY` with zero published state.
  - 1-bit flip in last partial block (`payload_len % 65536 != 0`, including `blen in {1, 2, 3, 4, 5}`) -> fails closed on first read touching the tail block.
  - 1-bit flip in `ADMB` `crc_prefix[b]`, `tail_raw[b]`, `entry_fmt`, `block_size`, `n_blocks`, or 80-byte header -> rejected immediately at `open()` via `meta_crc32c` mismatch.
  - Large valid `ADSC` schema + directory spanning `> 64 KiB` (crossing block 0 -> block 1 boundary) -> block 1 is verified during open and a flip in block 1 fails `open()`.
  - Corrupted base row body completely hidden beneath a delta/tombstone overlay -> detected by `eng-ckpt-start`'s mandatory full-block sweep before checkpoint replacement!
  - Max-size (`67,117,156 B`), max+1 (`67,117,157 B`), empty (`payload_len == 0`, `100 B`), and low-budget round trips on BOTH native POSIX and Web/OPFS (`worker.mjs`).
  - Disallowed `ADMS v2` kinds (`GENESIS`, `REGISTERS`, `SEARCH`, `SEARCH-DEL`, `VECTOR`) and non-`ADRS v2` inner payloads -> fail closed with `SegBadHeader` / `EngBadPayload`.
  - **Old-reader downgrade test**: run an old `ADMN`/`ADMS v1` reader against a v2 edition with a stale v1 alternate slot -> asserts fail-closed rejection (`SegBadPadding` on `admn-select`, `SegBadVersion` on `adms-header-decode`), **zero writes, and zero silent rollback**; also test mixed v1/v2 reopen and verify `seg_format = 1` does not retroactively downgrade existing v2 segments until replaced.
  - **Sealed boundary tests**: authenticated-but-unsupported inner `ADMS v2` rejected at native and Web sealed ingress (`ADM_ERR_CORRUPT`); `seg_format = 2` rejected on sealed handles (`ADM_ERR_BAD_ARG`).
  - **C ABI compatibility test**: compile an old-header client calling `adm_db_open_with_opts(AdmOpenOpts)` against the new library and verify zero OOB read; test `AdmOpenOptsV2` bad `struct_size`, bad `abi_version`, bad `open_verify`, and `adm_db_set_seg_format` on `adm_db_create`.
  - **Cache identity & concurrency/lifecycle tests**: concurrently rooted old snapshot + replacement segment; same-filename rewrite with different `meta_crc32c`/`gen-tag` rejects mismatched bitmap; `dirty == true` commit on short-buffer `r1-adm-get-pk`/`r1-adm-range-pk` and on partial multi-block failure; `verified-blocks` preserved across `OP-OPEN-END`, `PHASE-OPEN-FINISHING -> PHASE-READY`, and checkpoint publish; post-verification backing-change test documenting the stable-backing contract.
- **Lazy P5 bisect tests (forged valid block CRCs)**:
  - Empty table (`nrows == 0`), `nrows = 1, 2, 3, 4, 8, 16` (powers of two), last-key, past-end (`target > pk(nrows - 1)`), untouched-subtree inversion (caught by full scan & checkpoint sweep), and touched pivot/neighbor inversion (terminates in `<= Nat.log2 nrows + 1` probes and returns `ADM_ERR_CORRUPT`).
- **Standalone `ADMH v1` `VectorSegView` & import lifecycle tests**:
  - Short lengths `0..83`, canonical empty snapshot (`n_nodes == 0`, `92 B`), corrupt CSR neighbor IDs (`>= n_nodes`, wrapped u32, self-loop, **duplicate neighbor in same slice**, upper-layer `levels[v] < layer`, degree `> 2*M` / `M`, bad `levels` sum, trailing tombstone bits, non-canonical `i61` PK or token, hidden duplicate PK) -> all fail closed with `VecBadSegment`.
  - Separate f32 and f64 lane tests: f32 `-0.0`/`NaN`/`Inf`/`|x|>2^30`/bad cosine norm; f64 original `-0.0`, original `2^30 + 1` (just over cap before f32 rounding!), and valid underflow to canonical `+0.0`.
  - Filtered & bridge-node parity: ties, selective filters across all 3 plans, tombstoned bridge node connecting two clusters, repeated `vec-put` replacement, idempotent `vec-delete`, `vec-promote-delta`, `vec-rebuild-shards` (`max-bytes` atomic failure & shard-cap split), and read-only `OP-VECTOR-SEARCH`.
  - Host import safety: symlink/FIFO rejection, `COPY_ON_MUTABLE` (mutating/deleting caller file after import does not affect view; private copy unlinked only after confirmed `revoke == 0`), `INPLACE_IMMUTABLE` (caller file NEVER unlinked on drop/rebuild/close!), short-buffer/null-`dst`/trap/full-`mapped_segs` attachment tests checking BOTH engine state AND `slot_tok` liveness, `ADM_EXT_BYTES_ERR_UNMAP_FAIL` quarantine, `madvise` failure fallback, and ASan/UBSan/Valgrind (`make test-sanitizers`).
- **Cross-target & P2-1b parity**:
  - `-O1 == -O2 == GC64K` parity on x86-64 and AArch64 (`qemu-aarch64`), plus Wasm32 parity under Node/WASI AND shipped Web/OPFS (`worker.mjs`).
  - If Wave P2-1b lands: exact-bit tests for odd/unaligned `byte_off`, subnormals, signed zero, cancellation, mistyped `q`/`v`/`byte_off`/`dim`, dimension limits, and DCE verification (`0 B` on non-`ext-bytes` and non-calling `ext-bytes` Wasm32 builds; measured + ratcheted delta on `profile_full` Wasm32).

### 5.3 Delivery Wave Plan

- **Wave P2-1a (Standalone `ADMH v1` `VectorSegView`, zero runtime changes)**: implement `lib/db_mobile/vector_seg_view.aln`, redesign `VecShardBacking` / `VecSidecar` in `vector.aln`, add preflighted `adm_vec_reopen_ext_r1` + `adm_db_vec_reopen_file` (with `may_unmap` vs `may_unlink` tracking and read-only `OP-VECTOR-SEARCH`), and add Lean proofs `admh_mmap_section_bounds_no_overflow`, `admh_csr_neighbor_in_bounds`, and `ckpt_rebase_before_release_fence_safe`.
- **Wave P2-1b (Optional general-purpose `ext-bytes-f32-{dot,l2}-at` leaves)**: add the two unaligned-LE no-contraction leaves across all compiler/backend registration files (`make templates`, callee-reachability Wasm32 DCE, Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K`, AArch64 parity) if Wave P2-1a ANN p50 exceeds `0.15 ms` on 10k x 384-dim.
- **Wave P2-2 (`ADMS v2` 64 KiB split-prefix/tail block-CRC for `SEG-KIND-ROWS` `ADRS v2`)**: implement `ADMN-FEAT-ADMS-V2`, `ADMS v2` codec (`segment.aln`, `recover.aln`), `lib/db_mobile/verified_view.aln`, pure `verified-blocks` threading + `R2ExtState` preservation + `ADM-ABI-ERR-CORRUPT (-14)` (`row_seg_view.aln`, `engine.aln`, `query.aln`, `step_state.aln`, `step_open.aln`, `step_local.aln`, `ffi_slot.aln`, `ffi_lib.aln`), `AdmOpenOptsV2` + `adm_db_open_with_opts2` + `adm_db_set_seg_format` + sealed ingress/egress checks + all version-aware size ceilings (`adm_types.h`, `adm_core.{h,c}`, `adm_store_posix.c`, `worker.mjs`), fix `SearchSegViewValid`, and add Lean proofs `p5_adms_v2_segment_decoder_safe`, `adms_v2_block_range_cover_sound`, `adms_v2_verified_view_read_domination`, and `adms_v2_lazy_bisect_terminates_and_bounds_safe`.
- **Wave P2-3 (Benchmarks, sanitizers, and docs sync)**: update `bench/db_mobile/bench_r2_reopen.c` (SQLite timer parity, 5-arm `rows_100k`, 2-arm standalone `vector_10k_384d`, open-phase breakdown, optional `MADV_WILLNEED` evaluation), run quiet isolated-process benchmarks, update `results_r2_mmap.json` / `results_w7_vector.json`, pass `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and sync guides/SVGs via `make update-bench-docs`.
