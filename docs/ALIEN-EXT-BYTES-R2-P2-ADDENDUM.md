<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# Runtime Request R2 Phase 2 Addendum: Zero-Copy `ADMH v1` Vector `mmap` Views and `ADMS v2` 64 KiB Block-CRC Lazy-Verified Cold Reopen

- **Status**: draft v3, revised to resolve every Round 2 finding across all three reviewers in the 3-way adversarial design review ([`docs/DESIGN-REVIEW.md`](DESIGN-REVIEW.md)).
- **Parent design**: [`docs/ALIEN-EXT-BYTES-R2-DESIGN.md`](ALIEN-EXT-BYTES-R2-DESIGN.md) (approved v15; Waves R2-1 through R2-3 landed).
- **Scope**:
  - **Part 1 (`VectorSegView` for Standalone `ADMH v1`)**: zero-copy `ext-bytes` POSIX `mmap` views over existing `ADMH v1` persistent HNSW vector snapshots via dedicated host-owned C APIs (`adm_db_vec_reopen_file`, `adm_db_vec_rebuild`, `adm_db_vec_drop`, `adm_db_vec_export_file`, backed by `adm_vec_*_r1`) and existing ADMQ `OP-MAINTAIN` actions `25`/`26` (`lib/db_mobile/vector_seg_view.aln`, `lib/db_mobile/{vector_seg,vector,step_full,profile_full_native,ffi_ext_native}.aln`, `ext/db_mobile/core/{adm_core.h,adm_core.c,adm_store_posix.c}`). Manifest-tracked `SEG-KIND-VECTOR` checkpoint/recovery is explicitly out of scope and deferred to a future addendum (Section 1.4).
  - **Part 2 (`ADMS v2` for `SEG-KIND-ROWS` `ADRS v2`)**: opt-in 64 KiB block-CRC32C segment envelope (`ADMS v2` + `ADMB` 4-byte block-CRC footer) scoped strictly to `SEG-KIND-ROWS` (`ADRS v2`), eliminating eager whole-file CRC and eager `O(nrows)` PK/offset scans on cold evicted reopen while enforcing 100% per-64 KiB block verification via opaque `VerifiedView` and `VerifiedCache` types (`lib/db_mobile/{verified_view,segment,recover,row_seg_view,engine,query,step_codec,step_state,step_open,step_local,step_core,step_search,sync_persist,seal_ffi,ffi_slot,ffi_lib}.aln`, `ext/db_mobile/core/{adm_types.h,adm_core.h,adm_core.c,adm_store_posix.c}`, `ext/db_mobile/web/{worker.mjs,admp_codec.mjs}`, `ext/db_mobile/ios/Sources/AlienDBMobile/{AlienDBCodec.swift,AlienDBError.swift}`, `ext/db_mobile/android/src/main/kotlin/com/alien/dbmobile/AlienDB.kt`). Lazy `ADMF` search reopen is explicitly deferred to a future `ADMF v2` addendum (Section 1.4).
  - **Formal verification**: seven new Init-only Lean 4 public theorems (`0 sorry`, `0 axiom`) plus the full live-layout fix to `SearchSegViewValid` / `decAdmfOpenView` in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean).
  - **Benchmarks & tests**: matched isolated-process reopen benchmarks in [`bench/db_mobile/bench_r2_reopen.c`](../bench/db_mobile/bench_r2_reopen.c) with explicit pass/fail gates, plus full corruption, lifecycle, ABI-compat, sanitizer, AArch64, and Wasm32/OPFS tests.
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
  - The two-point difference between `rows_100k` and `rows_10k` is **`67.541 ms` evicted (`5.402 ms` warm)**, which gives a preliminary estimate of the segment-size-proportional cost (whole-file CRC32C, I/O, and eager `scan-pks-strict-asc` / `scan-offs-mono`) versus the remaining `~13-14 ms` evicted (`~3 ms` warm) non-segment open overhead. Exact attribution between CRC, scans, I/O, and fixed setup is deferred to the Wave P2-3 open-phase breakdown timer (Section 5.1) rather than claimed from two workload sizes alone.
  - Lazy 64 KiB block-CRC targets the segment-size-proportional open cost directly without claiming to erase fixed non-segment open overhead.
- **Heap-materialized standalone `ADMH v1` HNSW vector snapshots**:
  - In [`bench/db_mobile/results_w7_vector.json`](../bench/db_mobile/results_w7_vector.json) (`dim_384`, 10k vectors, `admv_bytes = 16,590,438 B` = **`15.82 MiB`**), `admv_file_reopen_ms` is **`52.613 ms`** (`37.206 ms` in-memory `admv-decode`) because `admv-decode` copies the raw `ADMH` file into a GC `str`, unpacks `n_nodes * padded_rw(dim)` floats into a new `f32-vec` slab, expands CSR adjacency lists into an `i32-vec` graph, and builds a 10k-entry `pk-to-ord` HAMT.
  - The W7 benchmark ([`bench/db_mobile/bench_w7_vector.aln`](../bench/db_mobile/bench_w7_vector.aln)) measured `admv_file_reopen_ms` and `peak_vmhwm_kb = 489,516 KiB` inside the build process immediately after writing the file while holding corpus build, flat oracle, live HNSW, serialized bytes, and decoded copies simultaneously. It is NOT used as the matched control arm; Section 5.1 runs three matched isolated-process arms (`alien_admh_v1_mmap`, `alien_admh_v1_heap_view`, and `alien_admh_v1_admv_heap`).

### 1.2 Concrete Performance and Memory Hypotheses

All numbers below are experimental hypotheses verified on quiet Linux x86-64 hosts under the matched isolated-process protocol and explicit pass/fail gates of Section 5.1:

- **Standalone `ADMH v1` `mmap` 10k x 384-dim (`VectorSegView`, `15.82 MiB` file)**:
  - Retained `VectorSegView` heap metadata **`~41 KiB`** (`40 KiB` `up-base` `i32-vec` + `< 1 KiB` header/offsets; zero `pk-map` HAMT entries for mapped shards), driving isolated-process dirty `RssAnon < 4 MiB` and `VmHWM < 25 MiB` (reducing dirty `RssAnon` by **`> 4x`** vs `alien_admh_v1_heap_view` and **`> 10x`** vs `alien_admh_v1_admv_heap`, and reducing `VmHWM` by **`> 2.5x`** vs `alien_admh_v1_admv_heap`).
  - Warm standalone `ADMH v1` reopen **`< 3 ms`** in default CRC + structural + PK-bijection-certified mode (`~0.8 ms` hardware whole-file CRC32C + `~0.4 ms` `node_pks`/`sorted_pk_ord` certification + `~0.03 ms` `levels`/`tomb` certification). Optional full upfront 3.84M-lane certification (`ADM_VEC_IMPORT_CERTIFY_LANES`) is explicitly excluded from the `< 3 ms` target and timed separately.
  - **ANN query latency targets**: Wave P2-1a baseline (strict left-to-right scalar f64 per visited node, zero runtime changes) targets **`~0.25-0.40 ms` p50** (an explicit trade-off vs W7 heap `0.119 ms` p50 due to per-visit scalar f64 + row copy); Wave P2-1b (fast f32 SIMD traversal + exact left-to-right scalar f64 final rescoring, matching `db.vector`'s own two-stage design) targets **`<= 0.14 ms` p50** (beating or matching heap `0.119 ms` p50 within noise, gated in Section 5.1).
  - **Exact parity contract**:
    - **Bit-identical `vc/vec-scalar-dist` f64 score bits** for every shared PK vs heap `VecSidecar` and `AdmvIndex`;
    - **Bit-identical ordered `(pk, f64_bits(score))` top-k** on `exact = true` scans vs heap `VecSidecar` and `AdmvIndex`;
    - **Bit-identical ordered ANN results** across all backings and targets running the same `VectorSegView` planner (`mmap`, heap `ext-bytes-from-str`, x86-64, AArch64, and Wasm32 on the dedicated `1,000 x 128-dim` Wasm32 fixture);
    - **Identical accept/reject semantics** across Wave P2-1a and Wave P2-1b on all valid and malformed inputs;
    - **Matched or higher ANN `recall_at_10` (`>= 0.9900`)** recomputed against the exact flat-scan oracle on the frozen 10k x 384-dim corpus.
- **`ADMS v2` 64 KiB block-CRC lazy-verified cold reopen (`SEG-KIND-ROWS` `ADRS v2`, clean-cut reopen)**:
  - **Explicit evicted `rows_100k` pass/fail gates**:
    - Evicted `open_ms`: **`<= 20 ms`** (hypothesis `~14-16 ms`, down from `81.834 ms` on `alien_v1_mmap_on`, **`>= 4x` faster**); warm `open_ms <= 4 ms` (down from `8.793 ms`), `open_anon_kib < 1,200 KiB`, `open_file_kib` reduced by `> 9 MiB` on evicted open, and bit-identical `parity_hash = "cafaa6c8eb0726bb"`.
    - Evicted `open_through_q1` (inclusive of setup / SQLite `prepare`): **`<= 25 ms`**, beating `alien_v1_mmap_on` (`~82 ms`) by **`>= 3x`** (while honestly reporting SQLite3 `mmap=512m` `~6 ms` and `sqlite3_mmap_0` `~6.2 ms` for single-row cold open+q1, since SQLite does not verify a 64 KiB block CRC on open/q1).
    - Evicted cumulative `open + q1 + q100` (measured cleanly with `q1` included in the cumulative total, plus fresh-process `open + q100`): **`<= 32 ms`**, beating `alien_v1_mmap_on` (`~82 ms`) by **`>= 2.5x`** AND beating `sqlite3_mmap_0` (`~45.8 ms` = `2.620 + 3.601 + 39.627 ms`).
  - **100% per-64 KiB block verification on first successful access per backing generation per open handle** (conditional on stable backing bytes across subsequent OS page-ins; Section 3.4), failing closed with **`STATUS-CORRUPT` (`914`) / `ADM_ERR_CORRUPT`** on any accidental bit-rot, torn write, or block-CRC mismatch.

### 1.3 Backward Compatibility, Crypto, and Compiler Scope

- **Zero migration for existing files; explicit manifest feature gate for `ADMS v2`**:
  - Existing `ADMN v1`, `ADMS v1`, `ADRS v2`, `ADMF v1`, `ADMD v1`, `ADMH v1`, and `ADME v1` files open with zero migration.
  - `ADMS v2` emission is strictly **opt-in** (`seg_format = 2`; default remains `ADMS v1`).
  - Whenever a manifest lists any `ADMS v2` segment, `ADMN v1` sets feature bit `0` (`ADMN-FEAT-ADMS-V2 = 0x0001`) in header reserved `u16` `r1` (bytes `18..20`, currently `0`), preserving the strict bidirectional invariant `bit 0 == 1 <=> at least one listed segment is ADMS v2` across every manifest writer and recovery check (Section 3.1).
  - Version-aware file-size caps are updated consistently across every native, Alien, and Web/OPFS boundary (`ADMS v1` strictly `<= 67,108,948 B`; `ADMS v2` `SEG-KIND-ROWS` strictly `<= 67,113,060 B`; Section 3.2).
- **Zero crypto changes**: [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) and all cryptographic modules are **completely untouched** (`CRYPTO_HITS = 0`). Sealed `ADME v1` databases enforce inner `ADMS v1` only at trusted sealed ingress/egress boundaries (Section 3.6) and reject disk-staging vector imports before creating any file (Section 2.5).
- **Zero new AIR opcodes; distance-evaluation trade-off and optional Wave P2-1b leaves**:
  - **Wave P2-1a and Wave P2-2 require zero compiler or runtime changes**: they reuse R2 Wave 1 `ext-bytes` (kind `64`), per-TC table (`TC+73728..73759`), `ExtBytesRegistry`, and all 14 existing `rt_ext_bytes_*` leaves ([`src/xa_air_rt_w1_data_siv.aln`](../src/xa_air_rt_w1_data_siv.aln)) unchanged.
  - **Why per-lane `ext-bytes-u32-at` + `bits->f64` is rejected for the `ADMH v1` hot loop**: although a `u32` fits in an `i61` fixnum, `bits->f64` reinterprets a 64-bit IEEE-754 binary64 pattern and does **not** widen a 32-bit binary32 word ([`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln) (`:1989-2015`)). Decoding binary32 sign/exponent/mantissa/subnormals manually in pure Alien across `384` lanes per visited node (`~192,000` lane decodes per 500-node query) is slow and error-prone.
  - **Wave P2-1a baseline (zero runtime changes, per-visited-row copy)**: for each visited node `u`, copy its single `dim * 4` byte row (`1,536 B` for 384-dim) via `(ext-bytes-to-str raw row-off (* dim 4))`, convert with `(bytes-to-f32-vec ...)`, validate canonical f32 lanes + cosine norm, and score with `vc/vec-scalar-dist` (exact left-to-right f64). Retained heap metadata stays `~41 KiB`; per-query transient nursery allocation is `~1.5 MiB` for 500 visited nodes (`2` transient `1,536 B` buffers per visit), targeting `~0.25-0.40 ms` p50.
  - **Wave P2-1b optional optimization (two general-purpose `ext-bytes` leaves, zero per-row copy for `flags = 0` f32)**: if Wave P2-1a ANN p50 exceeds `0.15 ms` on 10k x 384-dim, add two strictly general-purpose leaves:
    - `(ext-bytes-f32-dot-at (v ext-bytes) (byte-off i64) (q f32-vec) (dim i64)) -> f64`
    - `(ext-bytes-f32-l2-at (v ext-bytes) (byte-off i64) (q f32-vec) (dim i64)) -> f64`
    - **Exact semantics and validation consistency**:
      - Operand type checks (`v : ext-bytes`, `byte_off : fixnum`, `q : f32-vec`, `dim : fixnum`) run **strictly BEFORE** `rt_ext_bytes_resolve` (never touching raw pointers on mistyped operands).
      - Owner/liveness check (`rt_ext_bytes_resolve`), then overflow-safe bounds (`0 <= byte_off`, `0 <= dim <= f32-vec-len(q)`, `dim <= 2^28`, `dim * 4 <= byte_len`, `byte_off <= byte_len - dim * 4`), then sandbox fuel when `sandbox == 2`.
      - **Unaligned little-endian** 32-bit IEEE-754 loads at `base + byte_off + j * 4` (zero alignment precondition on `byte_off`; safe for odd offsets on x86-64, AArch64, and `wasm32`).
      - **Two-stage ANN traversal vs exact rescoring**: during non-exact (`exact = false`) HNSW beam expansion on `flags = 0`, Wave P2-1b MAY use fast SIMD f32 accumulation inside the traversal beam (`<= 0.14 ms` p50, matching `db.vector`'s own two-stage design) and ALWAYS rescores the final top-k survivor pool with exact left-to-right scalar `f64` (`vc/vec-scalar-dist`), preserving bit-identical final `f64` score bits for every returned PK and exact top-k parity on `exact = true`! (On `exact = true` scans and final rescoring, FMA contraction and reassociation are prohibited so every `f64` score bit matches `vc/vec-scalar-dist` bit-for-bit across x86-64, AArch64, and Wasm32.)
      - **Identical accept/reject semantics between P2-1a and P2-1b**: `VectorSegView` dispatches to the zero-copy P2-1b leaves **ONLY** when either (a) `lanes-certified == true` (`ADM_VEC_IMPORT_CERTIFY_LANES` validated every row upfront on open), OR (b) the visited row first passes the exact canonical f32 lane validator (`bits != 0x80000000`, `(bits & 0x7FFFFFFF) <= 0x4E800000`, and `MetricCosine` unit-norm check `n2 == 1.0` for `dim == 1` or `0.999999 <= n2 <= 1.000001` for `dim >= 2`, cached per visited node within the query or checked inline in the leaf). Thus Wave P2-1a and Wave P2-1b accept and reject the **exact same set of inputs**, including forged-CRC `-0.0`, `|x| > 2^30`, and bad cosine norms!
      - Drop all raw pointers BEFORE `rt_f64_box` (GC-capable, AIR Rule P1).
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
  - No cryptographic claim for CRC32C (`ADMS v2` detects accidental bit-rot and torn blocks, matching `ADMS v1`; active tampering or embedded CRC-bearing user BLOB substitution requires `ADME v1` AEAD).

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
  - `tbytes = (n_nodes + 7) >> 3` bytes (unused trailing bits in the last byte must be `0`), followed by 4-byte LE Castagnoli CRC32C over `[0 .. body_len)`. Because `body_len` after a `1`-byte tombstone bitmap is not 4-byte aligned, the trailer is read via unaligned `ext-bytes-u32-at`.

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
   - Verify all four padding gaps are zero bytes: `[vec_end .. graph_off)` (`<= 4 B`), `[graph_off + n_nodes .. l0_off_pos)` (`<= 3 B`), `[up_nbr_pos + eu * 4 .. pk_off)` (`<= 4 B`), and `[pk_off + n_nodes * 36 .. tomb_off)` (`<= 4 B`), at most **`<= 15 B`** total, O(1).
4. **Compact `up-base` index, exact tombstone certification, and global PK/token bijection certification**:
   - **`levels` + `up-base` (`10 KiB` read, `40 KiB` `i32-vec`, `~15 us` for 10k nodes)**: scan `levels[0 .. n_nodes)` once to verify `levels[u] <= max_level`, `sum(levels) == total_upper_layers`, `max(levels) == max_level`, and (guarded by `n_nodes > 0`) `levels[entry_point] == max_level`, while filling `up-base[u] = sum_{i < u} levels[i]`.
   - **`tomb_off` exact certification (`1.25 KiB`, `~2 us` for 10k nodes)**: scan all `tbytes` bytes, verifying unused high bits in the final byte are `0` and `n_nodes - tcnt == n_live`. Thus `n_live` is **always certified** on open and safe for admission and selectivity planning.
   - **Global `node_pks` + `sorted_pk_ord` bijection certification (`360 KiB`, `~0.4 ms` for 10k nodes)**: scan `node_pks[0 .. n_nodes)` verifying canonical `i61` `(pk, tok_a, tok_b)` for every ordinal, and scan `sorted_pk_ord[0 .. n_nodes)` verifying strictly ascending canonical `i61` `pk`, `0 <= ord < n_nodes`, and `node_pks[ord].pk == pk` (zero heap HAMT allocated!). Because this runs upfront in `< 0.5 ms`, no malformed untouched branch can ever hide a duplicate PK or non-canonical token from `vec-put`, `vec-delete`, or `vseg-find-pk`.
5. **Vector lane and CSR adjacency validation modes (consistent across P2-1a and P2-1b)**:
   - **Default standalone open (`certify-lanes = false`, `< 3 ms` warm)**: CSR adjacency lists (including degree, range, `v != u`, `levels[v] >= l`, and **duplicate-edge detection**) and vector lanes (including `-0.0`, `|x| > 2^30`, `NaN`/`Inf`, and cosine unit-norm tolerance) are validated fail-closed on every visited node/list in **both** Wave P2-1a and Wave P2-1b (Section 1.3 & Section 2.3).
   - **Full upfront lane/CSR certification (`certify-lanes = true`, `ADM_VEC_IMPORT_CERTIFY_LANES`)**: additionally sweeps all `n_nodes * dim` vector lanes (with f64 pre-demotion order and cosine unit-norm check) and all `e0 + eu` CSR edges in place over `ext-bytes` on open, setting `lanes-certified = true` and rejecting any forged-CRC corrupt lane or edge before returning a handle (explicitly outside the `< 3 ms` warm target).

### 2.3 Zero-Copy Distance Evaluation, Separate f32/f64 Validators, and 3-Regime Filtered CSR Traversal

`VectorSegView` holds only the 48-byte `ext-bytes` descriptor, `AdmvHeader`, validated section offsets (`l0-off-pos`, `l0-nbr-pos`, `e0`, `up-off-pos`, `up-nbr-pos`, `eu`, `sorted-pk-off`, `tomb-bytes`), `up-base : i32-vec`, `host-mapped : bool`, `lanes-certified : bool`, and `import-id : str`:

- **Memory footprint breakdown (10k x 384-dim, `15.82 MiB` mapped file)**:
  - Mapped file bytes: `16,590,438 B` (`15.82 MiB`, clean file-backed `RssFile`, `0 B` dirty `RssAnon`).
  - Retained `VectorSegView` heap metadata: **`~41 KiB`** (`40 KiB` `up-base` + `< 1 KiB` header/offsets; `0 B` `pk-map` HAMT).
  - Per-query transient allocation: Wave P2-1a `~1.5 MiB` nursery across ~500 visited nodes (`2 x 1,536 B` row copy + `f32-vec` per visited node); Wave P2-1b **`0 B`** per-row copy for `flags = 0` (`f32`).
- **Separate `f32` (`flags = 0`) vs `f64` (`flags = 1`) canonical lane validators** (matching [`lib/db_mobile/vector_seg.aln`](../lib/db_mobile/vector_seg.aln) (`:963-1002`)):
  - **`flags = 0` (`f32`)**: for every lane `j in [0, dim)` of visited node `u` at `row_off = 80 + u * dim * 4`, check raw 32-bit LE word `bits`: reject `bits == 0x80000000` (`-0.0`) or `(bits & 0x7FFFFFFF) > 0x4E800000` (`NaN`, `Inf`, `|x| > 2^30`) with `VecBadSegment`. For `MetricCosine`, accumulate exact `f64` squared norm `n2` over canonical lanes and require `n2 == 1.0` (`dim == 1`) or `0.999999 <= n2 <= 1.000001` (`dim >= 2`).
  - **`flags = 1` (`f64`)**: decode the single visited row at `row_off = 80 + u * dim * 8` into an `f64-vec` and run **pre-demotion** validation FIRST on each original `f64` lane `x`: reject `(not (f64-finite-p x))`, `(neg-zero-p x)`, or `(f64> (f64-abs x) 2^30)` BEFORE f32 rounding (so values just over `2^30` that would round down to `2^30` in f32 are rejected!). Then demote each lane to f32, canonicalize underflow `-0.0` to `+0.0`, and run **post-demotion** `MetricCosine` unit-norm validation over the canonicalized f32 lanes.
  - **Mandatory full-row validation on copy-to-heap and export**: EVERY path that materializes mapped rows onto the heap (`vec-rebuild-shards` / `action 24`) or exports them (`action 25` / `adm_db_vec_export_file`) MUST execute this exact canonical lane validator (including `f64` pre-demotion order and cosine unit-norm check) on every live row unless `lanes-certified == true`, so non-canonical finite lanes can never leak into heap `VecShard`s or exported snapshots.
- **Distance evaluation (`L2`, `cosine`, `dot`)**:
  - `exact = true` scans and final top-k rescoring match `vc/vec-scalar-dist` ([`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln) (`:281-314`)) bit-for-bit (`MetricL2`: left-to-right `f64` sum of `(q[j] - v[u,j])^2`; `MetricIP`: `canon_zero(-dot(q, v[u]))`; `MetricCosine`: `canon_zero(1.0 - dot(q, v[u]))`).
  - Under Wave P2-1b, non-exact (`exact = false`) beam traversal on `flags = 0` may use fast SIMD f32 distance accumulation via `ext-bytes-f32-{dot,l2}-at` (guarded by `lanes-certified` or per-row canonical validation) followed by exact scalar `f64` rescoring of the final candidate pool.
- **Fail-closed CSR adjacency check (including duplicate edges)**:
  - Layer `l >= 1`: read `blk = up_base[u] + (l - 1)`, `o0 = u32(up_off_pos + blk * 4)`, `o1 = u32(up_off_pos + (blk + 1) * 4)`; require `0 <= o0 <= o1 <= eu` and `o1 - o0 <= M`. For each `k in [o0, o1)`, read `v = u32(up_nbr_pos + k * 4)`; require `0 <= v < n_nodes`, `v != u`, `levels[v] >= l`, and **`v` not equal to any earlier neighbor `up_nbr[j]` for `o0 <= j < k`** (else `VecBadSegment`).
  - Layer `0`: read `o0 = u32(l0_off_pos + u * 4)`, `o1 = u32(l0_off_pos + (u + 1) * 4)`; require `0 <= o0 <= o1 <= e0` and `o1 - o0 <= 2 * M`. For each `k in [o0, o1)`, read `v = u32(l0_nbr_pos + k * 4)`; require `0 <= v < n_nodes`, `v != u`, and **`v` not equal to any earlier neighbor `l0_nbr[j]` for `o0 <= j < k`** (else `VecBadSegment`).
- **Selectivity-aware 3-regime filtered CSR planner & bridge-node discipline**:
  - **Exact scan (`exact = true`)**: scans every live ordinal `u in [0, n_nodes)` accepted by `allowed`, scoring with `vc/vec-scalar-dist` and sorting by canonical `(score ASC, pk ASC)` -> **bit-identical** to heap `VecSidecar` and `AdmvIndex`.
  - **ANN (`exact = false`)**:
    - `VectorSegView` runs its own deterministic single-shard 3-regime filtered planner (distinct from multi-shard `f32-vec-dot-batch` heap `VecSidecar`, which chooses plans per shard and ranks beams in f32 before rescoring survivors; heap parity is claimed strictly for `exact = true` top-k and shared-PK `vc/vec-scalar-dist` f64 score bits, while Plan 1 exact equality holds only when both sides pick Plan 1 and score identically in scalar f64).
    - Effective beam width `ef = imin(imax(k, ef_search), n_nodes)` and reusable visited bitset (`ceil(n_nodes / 8)` bytes = `1.25 KiB` for 10k nodes).
    - **Traversal-through / return-exclusion rule**: tombstoned (base or overlay) and filter-disallowed ordinals are **traversed through** as graph bridge nodes during upper-layer descent and layer-0 expansion, and excluded ONLY from returned candidate hits (so deleting or filtering a hub node never disconnects live regions of the graph).
    - **3-regime filtered planner** (using certified `n_live` and matched candidate count `matched`):
      - `Plan 0` (`matched == 0` or `k <= 0`): return empty list immediately.
      - `Plan 1` (low selectivity: `sel <= 2%`, or `sel <= 6% && matched <= 10000`, or `matched <= 4 * ef`, or `matched <= k`): prefilter exact scan over matched ordinals using `vc/vec-scalar-dist`.
      - `Plan 2` (medium selectivity, `<= 30%`): ACORN-style 2-hop predicate-aware expansion (when expanding a neighbor `v` that fails the predicate, also expand `v`'s layer-0 neighbors into the candidate queue up to the `ef` budget, falling back to Plan 1 exact scan if fewer than `k` live matches are found).
      - `Plan 3` (high selectivity, `> 30%`): adaptive widened beam (`ef_sc = imin(n_nodes, imax(ef, (ef * 130) / imax(31, sel_pct)))`), falling back to `Plan 2` if fewer than `k` live matching hits are found.
    - **Tie-breaking**: every candidate list and final top-k sort orders strictly by `(score ASC, pk ASC)`.
    - **Ordered ANN parity scope**: bit-identical ordered ANN results are guaranteed across all backings and targets running this same `VectorSegView` planner (native `mmap`, heap `ext-bytes-from-str`, x86-64, AArch64, and Wasm32).
- **O(log N) PK and token lookup (`vseg-find-pk`, `vseg-read-token`)**:
  - Binary search over `sorted_pk_ord[0 .. n_nodes)` at `sorted_pk_off + mid * 12` (globally certified on open), returning `(ord, tok_a, tok_b)` directly from `node_pks[ord]` at `pk_off + ord * 24` with zero heap `pk-map` or token HAMT.

### 2.4 `VecSidecar` Redesign, Single-Mapped-Shard Invariant, and Mutation / Export State Machine

`VecShard` adopts the sum type `VecShardBacking = (ShardHeap dv/HnswIndex (vec i64) (map i64 bool)) | (ShardMapped VectorSegView (map i64 bool))` with five mandatory `VecSidecar` updates in [`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln):

- **At-most-one `ShardMapped` invariant**: every `VecSidecar` holds **at most ONE `ShardMapped`** entry (replacing a sidecar via `adm_db_vec_reopen_file` or `action 26` retires the previous `ShardMapped` immediately). This strictly bounds every retirement receipt to `<= 1` `import-id` (`<= 256 B` ack buffer guaranteed).
- **Bypass `vec-shard-cap-for-dim` for `ShardMapped`**: `vec-shard-cap-for-dim(384) = 668` ([`lib/db_mobile/vector.aln`](../lib/db_mobile/vector.aln) (`:200-209`)) applies ONLY to heap-allocated `ShardHeap` shards. `vec-sidecar-from-mapped-view` accepts any validated `ADMH v1` snapshot up to `ADMV-MAX-FLAT-LANES` / `ADMV-MAX-GRAPH-LANES` (`10k x 384-dim` attaches directly as one `ShardMapped`!).
- **Zero `ShardMapped` entries in `VecSidecar.pk-map`**: `VecSidecar.pk-map` stores ONLY `delta` and `ShardHeap` PKs (`0` entries after reopening a mapped snapshot). `vec-sidecar-get`, `vec-sidecar-token`, `vec-put`, `vec-delete`, and `vec-on-row-incarnation` consult `pk-map` first, then fall back to `vseg-find-pk(view, pk)` on the single `ShardMapped` (ignoring ordinals where `base_tomb(u) || (has tombstones-overlay u)`).
- **Separate heap metadata accounting**: `est-physical-bytes` charges a `ShardMapped` only its retained heap metadata (`41 KiB + 24 * |tombstones-overlay|` for 10k nodes), NOT `n_nodes * (rw * 16 + 1536)` (`78,080,000 B` = **`74.46 MiB`** at `n_nodes = 10,000, rw = 392`). Any operation that materializes a `ShardMapped` onto the heap (`vec-rebuild-shards` / `action 24`) checks `est-physical-bytes(dim, live_count, 0, 0) <= max-bytes` BEFORE allocating or mutating state, failing atomically with `VecCapacityExceeded` if it does not fit (and splitting into `<= vec-shard-cap-for-dim` heap shards when it does fit).
- **Single-live-PK replacement, rebuild, and export state machine**:
  - Invariant: at most **one** live vector exists for any `pk` across `(delta, all ShardHeap, optional ShardMapped)`.
  - `vec-delete(vs, pk)`:
    1. If `pk` is in `pk-map` (delta or `ShardHeap`), mark that slot deleted, remove `pk` from `pk-map`, and decrement `live-count` by `1`.
    2. On `ShardMapped(view, ov)`: call `vseg-find-pk(view, pk)`. If found at ordinal `u` with `not base_tomb(u)` and `not (has ov u)`, insert `(u -> t)` into `ov` and decrement `live-count` by `1` (idempotent: already-tombstoned ordinals never double-decrement `live-count`).
  - `vec-put(vs, pk, raw, tok)`:
    1. Validate & canonicalize `raw` and check capacity BEFORE mutating state (atomic on error).
    2. Run `vec-delete(vs, pk)` first so any prior delta slot, `ShardHeap` slot, or `ShardMapped` base ordinal is tombstoned before appending the new `(pk, canon_raw, tok)` into `delta` and `pk-map` (preserving/advancing `tok` cleanly).
  - `vec-promote-delta(vs)` (`action 23`): promotes only `delta` into a fresh `ShardHeap`, keeping the existing `ShardMapped` untouched.
  - `vec-rebuild-shards(vs)` (`action 24` / `adm_db_vec_rebuild`):
    - **Preserves existing `ShardHeap` bounded-step invariant** (`lib/db_mobile/vector.aln:720-740`, `tests/db_mobile/vector_test.aln:284`): when no `ShardMapped` is present (or when `ShardMapped` has `<= 25%` overlay tombstones and caller invokes bounded `action 24` without explicit materialization), `ShardHeap` compaction continues to execute ONE bounded step (`> 25%` deleted or `0` live shard, or merging one adjacent pair; strict no-op at `<= 25%`).
    - When `ShardMapped` is present and rebuilt (explicit `adm_db_vec_rebuild`, or `ShardMapped` exceeds `25%` overlay tombstones / `0` live): verifies `est-physical-bytes <= max-bytes` first, validates every live mapped row with canonical lane checks (including `f64` pre-demotion order) while streaming live entries into fresh `ShardHeap` shards split at `vec-shard-cap-for-dim`, and returns the single retired `ShardMapped` `import-id` so the host immediately revokes the old mapping.
  - **Export (`action 25` inline vs `adm_db_vec_export_file` native)**:
    - **Inline ADMQ `action 25`** is strictly bounded to **`<= 4,194,274 B`** (`ADMR-MAX-BYTES = 4,194,304` minus `30 B` ADMR envelope + `MvList([MvBytes])` header overhead); any encoded snapshot exceeding `4,194,274 B` fails closed with `ProtoTooLarge` (`ADM_ERR_TOO_LARGE`).
    - On a clean `ShardMapped` (`delta == 0 && ov == empty && no ShardHeap`): validates canonical lanes (O(1) no-op if `lanes-certified == true`, else full in-place canonical lane scan) and returns `(ext-bytes-to-str raw 0 n)` iff `n <= 4,194,274 B` (else `ProtoTooLarge`).
    - On a dirty/overlaid/multi-shard sidecar: streams validated live `(pk, tok, vec)` entries (reading mapped tokens via `vseg-read-token` and validating every copied row with canonical f32 / pre-demotion f64 checks) and encodes a fresh `ADMH v1` snapshot, failing closed with `ProtoTooLarge` if the result exceeds `4,194,274 B`.
    - **Large native export (`> 4,194,274 B`, up to `64 MiB`)**: uses `adm_db_vec_export_file(AdmDbHandle *h, int64_t sid, const char *out_path)` (Section 2.5), bypassing the 4 MiB ADMR wire cap cleanly.
  - `vec-search`: merges hits across optional `ShardMapped`, all `ShardHeap` shards, and `delta` entries with canonical `(score ASC, pk ASC)` ordering and top-k truncation.

### 2.5 Host-Owned Import/Lifecycle C APIs, Owner-Bound Commit, Sealed Guard, and Staging Cleanup

- **Frozen Public C API (`ext/db_mobile/core/adm_core.h`)**:
  - `int32_t adm_db_vec_reopen_file(AdmDbHandle *h, int64_t sid, int64_t tid, const char *path, uint64_t max_bytes, uint32_t import_flags, int64_t *out_live_count, int64_t *out_shard_count);`
  - `int32_t adm_db_vec_rebuild(AdmDbHandle *h, int64_t sid, uint32_t *out_shards, uint64_t *out_live);`
  - `int32_t adm_db_vec_drop(AdmDbHandle *h, int64_t sid);`
  - `int32_t adm_db_vec_export_file(AdmDbHandle *h, int64_t sid, const char *out_path);` (writes validated `ADMH v1` up to `64 MiB` via temp file + `fsync` + atomic rename; fails closed on sealed handles unless caller explicitly exports outside edition dir, never writing plaintext into a sealed edition dir).
  - `import_flags` bitmask:
    - `ADM_VEC_IMPORT_COPY_ON_MUTABLE = 0` (default for unsealed handles): copies `path` into a private, read-only (`0400`), engine-owned staging file inside the handle's edition directory (`imp-<seq>-<sid>.admh`), guaranteeing immutability even if the caller mutates or deletes `path` later.
    - `ADM_VEC_IMPORT_INPLACE_IMMUTABLE = 1`: maps `path` directly without copying, under the caller's explicit contract that `path` is finalized, write-closed, and immutable for the mapping's lifetime (zero extra disk space; works on read-only handles and read-only storage; engine NEVER unlinks `path`).
    - `ADM_VEC_IMPORT_CERTIFY_LANES = 2`: enables upfront full 3.84M-lane + all-CSR certification on open (can be ORed with `0` or `1`).
    - Unknown flag bits fail closed with `ADM_ERR_BAD_ARG`.
- **Sealed-handle plaintext guard (zero plaintext in sealed editions)**:
  - `adm_db_vec_reopen_file` with `ADM_VEC_IMPORT_COPY_ON_MUTABLE` (`0`) on a **sealed** handle is **rejected immediately with `ADM_ERR_BAD_ARG` BEFORE creating any file** (zero plaintext staging artifacts inside a sealed edition directory!).
  - Sealed handles wishing to attach an external plaintext `ADMH v1` file MUST explicitly pass `ADM_VEC_IMPORT_INPLACE_IMMUTABLE` (making caller-owned external plaintext responsibility explicit; the engine creates zero files) or use in-memory `action 26` within ADMQ memory budget.
- **Unsealed `COPY_ON_MUTABLE` staging lifecycle, FD budget, quota, and crash reclamation**:
  - Staging files are created strictly with `O_CREAT | O_EXCL | O_NOFOLLOW | O_WRONLY | O_CLOEXEC` (mode `0600` during copy, incrementing monotonic `seq` on `EEXIST`, followed by `fsync` + `fchmod(0400)` before `mmap`).
  - **Peak FD & disk quota admission**: `COPY_ON_MUTABLE` budgets **2 transient FDs** (open source FD + open destination FD during the streaming copy, both closed immediately before returning) against the 23-FD budget, AND checks `st.st_size` against available storage quota / `free_bytes` **BEFORE** creating or copying the staging file.
  - **Crash orphan reclamation**: on every subsequent writable open under the edition's exclusive `flock`, the POSIX store sweeps any orphaned `imp-*.admh` files in the edition directory (guaranteed safe because a fresh writable open holds zero active mappings and never bypasses unmap quarantine).
  - Source file preflight: `open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)`, `S_ISREG(st.st_mode)`, `84 <= st.st_size <= ADM_ADMH_MAX_FILE_BYTES (67,108,864)` (rejecting symlinks, directories, FIFOs, and oversized files fail-closed), map `PROT_READ, MAP_PRIVATE` with **`MADV_NORMAL`** during the initial whole-file CRC sweep (Section 3.6), and close the FD immediately.
- **Owner-bound, no-fail commit protocol & zero-leak retirement**:
  - **Owner binding before wrap**: each host `ExtBytesRegistry` registration binds `(db_incarnation_id, pending_import_id)` alongside `(TC, slot_tok)` **BEFORE** invoking `adm_vec_reopen_ext_r1`. Inside `adm_vec_reopen_ext_r1` (`lib/db_mobile/profile_full_native.aln` + `lib/db_mobile/ffi_ext_native.aln`, excluded from `wasm32`), the helper verifies `cap >= 512` (`ADM_ATTACH_ACK_MIN_CAP`), `(not (ffi-ptr-null? dst))`, AND `(db_incarnation_id, pending_import_id)` ownership **BEFORE** calling `ffi-handle-take` or `rt_ffi_ext_bytes_wrap` (preventing cross-handle token aliasing on the same TC!).
  - **Pre-reserved tracking slot & `sid`-replacement semantics**:
    - Each `h->mapped_segs` entry carries `(map_kind, seg_or_import_id, sid, slot_tok)` where `map_kind in {ADM_MAP_KIND_MANIFEST_SEG, ADM_MAP_KIND_VEC_IMPORT_COPY, ADM_MAP_KIND_VEC_IMPORT_EXTERNAL}`. Standalone imports use monotonic key `vec-import-<handle_seq>-<sid>` (disjoint from manifest `seg-<c>-<n>.adms`).
    - `adm_core.c` verifies `h->mapped_seg_count < ADM_MAX_SEG_META` and reserves a free slot BEFORE registering `slot_tok` (replacing an existing `sid` requires a free temporary slot so the old `slot_tok` remains pinned until the new attachment commits).
    - Replacing an existing `STRUCT-KIND-VECTOR` `sid` is permitted (upserting the sidecar and returning the old `import_id` in the retirement receipt); colliding with a `STRUCT-KIND-SEARCH` `sid` fails closed with `EngInvalidState` / `ADM_ERR_BAD_ARG`; on read-only handles, `adm_vec_reopen_ext_r1` registers an ephemeral session `VecSidecar` and skips `active-structs` mutation.
  - **Three-way commit outcome discipline**:
    1. *Typed abort* (preflight failure, `sid` kind collision, validation failure before slot commit): engine state is unchanged, `ffi_depth` returns to `0`, and host immediately executes `unpin + revoke` (quarantining on `ADM_EXT_BYTES_ERR_UNMAP_FAIL`).
    2. *Pre-commit trap / unknown outcome* (runtime trap after `ffi-handle-take` before commit receipt): host MUST NOT immediately unmap; host poisons the handle and retains the pin until terminal trap-drain completes with `TC.ffi_depth == 0` and handle teardown proves the backing unreachable.
    3. *Committed receipt* (preflighted `<= 256 B` ack written with `[live_count, shard_count, retired_import_id_or_empty]`): host commits the new entry to `h->mapped_segs` and revokes any retired old `slot_tok` under `op_mu` at `TC.ffi_depth == 0` BEFORE returning to the caller.
  - **Zero-leak raw-execution guard**:
    - Extend `adm_exec_raw_disallowed` (`ext/db_mobile/core/adm_core.c:3680`, alongside `act == 1 || act == 2`) to reject raw `adm_db_exec_raw` calls on `OP-MAINTAIN` **actions `20, 24, 26, 27`** whenever `h` has any active host-mapped vector entry (`ADM_MAP_KIND_VEC_IMPORT_*`), returning `ADM_ERR_BAD_ARG` and directing native callers to `adm_db_vec_reopen_file` / `adm_db_vec_rebuild` / `adm_db_vec_drop`.
    - All four native vector lifecycle C APIs process bounded internal retirement receipts (`<= 256 B`, at most 1 retired `import_id`) under `op_mu` at `TC.ffi_depth == 0` **before** returning to callers, while legacy heap-only `action 24` (`[shard_count, live_count]`) and `action 27` (`[t]`) keep their exact existing ADMR shapes unchanged!
- **Strict separation of `may_unmap` vs `may_unlink` (with `TC.ffi_depth == 0` required on EVERY unmap)**:
  - `ADM_MAP_KIND_MANIFEST_SEG`: `may_unmap` only after `eligible-for-release`, zero live roots, and `TC.ffi_depth == 0`; `may_unlink` only after durable manifest publication + zero live roots + confirmed `revoke == 0` + no uncertain publication outcome.
  - `ADM_MAP_KIND_VEC_IMPORT_COPY`: `may_unmap` only after engine retires `import_id` (replace, rebuild, drop, or close) with zero live roots and `TC.ffi_depth == 0`; `may_unlink` on the private `imp-*.admh` copy ONLY after confirmed `revoke == 0`.
  - `ADM_MAP_KIND_VEC_IMPORT_EXTERNAL`: `may_unmap` only after engine retires `import_id` with zero live roots and `TC.ffi_depth == 0`; **`may_unlink` is ALWAYS FALSE** (the engine NEVER unlinks caller-owned files).
- **Read-only handle support, fallback ceiling, & standalone ADMQ bounds**:
  - `adm_db_vec_reopen_file` (`INPLACE_IMMUTABLE`) and `OP-VECTOR-SEARCH` are permitted on **read-only** handles (`step_full.aln:148,280`), while mutating actions `20..24, 27` remain rejected with `EngReadOnly`.
  - Legacy ADMQ `OP-MAINTAIN` action `26` (`[26, sid, max-bytes, admv-bytes, tid?]`) remains 100% supported (wrapping `ADMH v1` bytes via `ext-bytes-from-str` into `VectorSegView`, or `vec-seg-decode` for legacy non-`ADMH` bytes), bounded by `ADMQ-MAX-BYTES = 16 MiB` native and `ADMP-WASM-TOTAL-CAP = 12 MiB` on Wasm32 ([`lib/db_mobile/proto.aln`](../lib/db_mobile/proto.aln) (`:69-99`)).
  - On native when `mmap_override = 2`, VA-cap exhaustion, or `adm_serve_loop` disables POSIX `mmap`, `adm_db_vec_reopen_file` loads the file via a dedicated native host heap-attachment helper (`ext-bytes-from-str` up to `ADM_ADMH_MAX_FILE_BYTES = 64 MiB` subject to handle memory budget, failing closed with `ADM_ERR_CAPACITY_EXCEEDED` if budget is exceeded rather than failing on the 16 MiB ADMQ cap).

---

## 3. Part 2: Opt-In `ADMS v2` 64 KiB Block-CRC32C Lazy-Verified Cold Reopen (`SEG-KIND-ROWS` `ADRS v2`)

### 3.1 Format Decision, `ADMN-FEAT-ADMS-V2` Invariant, and Old-Reader Compatibility

- **Selected wire format (`ADMS v2` + `ADMN v1` feature bit `ADMN-FEAT-ADMS-V2`)**:
  - Outer segment envelope uses magic `"ADMS"`, **`version = 2`** (`u32` LE at bytes `4..8`), unchanged 80-byte header fields, raw `ADRS v2` payload, and trailing `ADMB` 4-byte block-CRC footer covered by `meta_crc32c`.
  - **Allowed outer/inner version combinations (strictly frozen)**: `ADMS v2` is permitted **ONLY** for `kind == SEG-KIND-ROWS (2)` carrying an `ADRS v2` payload. `adms-encode-v2` and `adms-header-decode-ext` (`version == 2`) fail closed with `SegBadHeader` for all other kinds (`GENESIS`, `REGISTERS`, `SEARCH`, `SEARCH-DEL`, `VECTOR`), and any `ADMS v2` payload that is not `ADRS v2` fails closed with `EngBadPayload`.
- **Strict bidirectional `ADMN-FEAT-ADMS-V2` invariant (`r1 & 1 == 1 <=> any listed segment is ADMS v2`)**:
  - Why `ADMN v1` feature bit `ADMN-FEAT-ADMS-V2 = 0x0001` in header reserved `u16` `r1` (bytes `18..20`, currently `0`) is airtight on old v1 readers:
    1. On an **old v1 reader** opening a database whose selected manifest lists an `ADMS v2` segment, `admn-structurally-valid-p` ([`lib/db_mobile/segment.aln`](../lib/db_mobile/segment.aln) (`:261-268`)) checks only `len == 65536`, `"ADMN"`, `version == 1`, `gen >= 1`, `durability`, and `CRC32C` -> returns **`true`** for the newer generation slot!
    2. `admn-select` (`:566-589`) therefore selects the **newer generation slot** (zero silent rollback to the alternate slot!) and immediately calls `admn-decode`, which rejects `r1 != 0` at `segment.aln:534` with **`SegBadPadding`** (`code 8`, mapped to `ADM_ERR_CORRUPT` on old DB open) **BEFORE opening or reading a single segment**, with zero writes and zero fallback!
    3. On the standalone **segment codec** (`adms-header-decode` / `adms-header-decode-ext`), an old v1 reader checks `(fx= (bytes-u32-at raw 4) 1)` (`segment.aln:647,683`) and immediately fails closed with **`SegBadVersion`** (`code 3`).
  - **SDK downgrade guidance (mandatory host rule)**: because an older binary opening a v2 database receives `ADM_ERR_CORRUPT` / `STATUS-CORRUPT`, SDK docs and host wrappers MUST instruct applications **never to auto-wipe or recreate a database on corrupt-open after an app downgrade** (surface a recoverable app-upgrade prompt or inspect the manifest version/flags cleanly).
  - **Exact propagation across EVERY manifest writer**:
    - Store `feat-flags : i64` on BOTH `sg/Manifest` and `en/Engine`, and store `listed-seg-vers : (map str i64)` (mapping each listed segment filename to its validated envelope version `1` or `2`) on `en/Engine`.
    - Recompute `bit 0 = (any listed seg has version == 2) ? 1 : 0` deterministically at **every** manifest construction site:
      1. `eng-open-for-recovery` (`lib/db_mobile/engine.aln`, populated from `verify-one-seg-ext` actual segment versions);
      2. `build-open-end-manifest` (`lib/db_mobile/recover.aln:693`, preserving `feat-flags` from `m`);
      3. `eng-rotate-start` (`lib/db_mobile/engine.aln:1105`, computing `feat-flags` from `Engine.listed-seg-vers`);
      4. `patch-manifest-ckpt` / `patch-manifest-structs` (`lib/db_mobile/step_state.aln:404`, preserving `feat-flags` from the decoded manifest `m`);
      5. `lib/db_mobile/seal_ffi.aln:217` (sealed manifests unconditionally emit `feat-flags = 0`, inner v1 only);
      6. `eng-ckpt-start` (`lib/db_mobile/engine.aln:1143-1220`, called from `step_local`, `step_core`, `step_search`, and `step_open` mandatory fence checkpoints, setting `bit 0 = 1` whenever the new segment list retains or adds any `ADMS v2` segment, and clearing `bit 0 = 0` ONLY when a v1 checkpoint replaces all listed v2 row segments);
      7. `eng-on-manifest-published` (updating `Engine.listed-seg-vers` and `Engine.feat-flags` atomically upon publication).
  - **Bidirectional enforcement on v2-capable open**:
    - `admn-decode` accepts `r1 in {0, 1}` (rejecting any unknown bit `r1 & ~1 != 0` fail-closed).
    - `verify-one-seg-ext` (`lib/db_mobile/recover.aln:373-438`) and post-segment recovery checks enforce **BOTH** directions:
      - If `(manifest-feat-flags m) & 1 == 0` and ANY listed segment has `version == 2` -> fail closed with `RecSegmentCorrupt`;
      - If `(manifest-feat-flags m) & 1 != 0` and ZERO listed segments have `version == 2` -> fail closed with `RecSegmentCorrupt`.
    - `check-segs` (`lib/db_mobile/segment.aln:330`) gates the `67,113,060 B` ceiling strictly on **`(r1 & 1 != 0 && kind == SEG-KIND-ROWS)`**; all other kinds and all `r1 & 1 == 0` manifests remain strictly `<= 67,108,948 B`.

### 3.2 Canonical `ADMS v2` Wire Layout, Plain 4-Byte Block CRC32C, and All Size Ceilings

All multi-byte integers are little-endian:

- **Fixed 80-byte Header (`0 .. 80`)**: identical to `ADMS v1` except `version = 2` and `kind == SEG-KIND-ROWS (2)`:
  - `+0..+4`: magic `"ADMS"`, `+4..+8`: `version = 2`, `+8`: `kind = 2`, `+9..+12`: reserved zero bytes (`0x00, 0x00, 0x00`), `+12..+44`: `schema_fp` (`32 B`), `+44..+48`: `schema_version`, `+48..+52`: `owner_id = 0`, `+52..+56`: `def_version = 0`, `+56..+64`: `cut_lsn` (`u60`), `+64..+72`: `payload_len` (`u60`, `0 <= payload_len <= 67,108,864`), `+72..+80`: `checkpoint_id` (`u60`, `>= 1`).
  - *Page-alignment note*: keeping the shared 80-byte header avoids bloating small segments by 4 KiB; because payload blocks begin at file offset 80, each 64 KiB block spans 17 4-KiB OS pages instead of 16 (at most 1 extra page fault per random cold block).
- **Payload (`80 .. footer_off`, `footer_off = 80 + payload_len`)**:
  - Partitioned into `n_blocks = (payload_len + 65535) >> 16` contiguous blocks (`0 <= n_blocks <= 1024`; `n_blocks == 0` iff `payload_len == 0`).
  - Block `b` (`0 <= b < n_blocks`) has offset `blk_off = b * 65536` and length `blen = min(65536, payload_len - blk_off)` (`1 <= blen <= 65536`).
- **Trailing `ADMB` Plain 4-Byte Block-CRC Footer (`footer_off .. file_len`, size `20 + 4 * n_blocks` bytes)**:
  - `footer_off + 0..+4`: magic `"ADMB"` (`4 B`)
  - `footer_off + 4..+8`: `block_size = 65536` (`u32`, must equal `65536`)
  - `footer_off + 8..+12`: `n_blocks` (`u32`, must equal `(payload_len + 65535) >> 16`)
  - `footer_off + 12..+16`: `entry_fmt = 0` (`u32`, must equal `0`: plain 4-byte `CRC32C(0, block_bytes)` entries)
  - `footer_off + 16 .. footer_off + 16 + 4 * n_blocks`: `n_blocks` 4-byte LE `u32` entries `block_crc[b] = CRC32C(0, payload[blk_off .. blk_off + blen))` (`16 + 4 * n_blocks` bytes before the trailer).
  - `file_len - 4 .. file_len`: **`meta_crc32c`** = `CRC32C(CRC32C(0, file[0..80)), file[footer_off .. file_len - 4))`.
- **Honest non-cryptographic integrity contract**:
  - `ADMS v2` is restricted strictly to `SEG-KIND-ROWS` carrying `ADRS v2`, which has **no** inner CRC32C trailer (`row_seg_view.aln:661-703`).
  - Plain 4-byte `CRC32C(0, block_bytes)` per 64 KiB block matches `ADMS v1`'s exact non-cryptographic integrity contract: it detects accidental bit-rot, torn blocks, media corruption, and truncated/misaligned envelopes at hardware CRC32C speed (`0` new runtime builtins; half the footer size of 8-byte entries).
  - Because CRC32C is linear over GF(2), it makes **zero cryptographic authenticity claim** and does NOT prevent deliberate adversary-crafted collisions or linear substitution of arbitrary CRC-bearing user BLOBs embedded inside row values; deployments requiring cryptographic tamper resistance use `ADME v1` AEAD.
- **Exact file size bounds and manifest binding**:
  - `ADMS-V2-MIN-BYTES = 100` (`80 + 0 + 16 + 0 + 4`, envelope-level boundary for `payload_len = 0, n_blocks = 0`; rejected as non-`ADRS v2` on DB open).
  - `file_len = 100 + payload_len + 4 * n_blocks`.
  - `ADMS-V2-MAX-FILE-BYTES = 67,113,060` (`100 + 67,108,864 + 4,096`; `0.006%` overhead at 64 MiB, `656 B` over `ADMS v1` at 10 MiB).
  - `meta_crc32c` hashes `80 + 16 + 4 * n_blocks <= 4,192 B` (`< 8 us`).
  - `SegEntry.length == file_len`; `SegEntry.crc32c == meta_crc32c` for `ADMS v2` (whole-file CRC32C for `ADMS v1`).
  - **Open-time verification in `verify-one-seg-ext` (`recover.aln:373-438`)**: for `ADMS v2` (`kind == SEG-KIND-ROWS`), checks `file_len == SegEntry.length == 100 + payload_len + 4 * n_blocks`, `"ADMB"` magic, `block_size == 65536`, `entry_fmt == 0`, `n_blocks == (payload_len + 65535) >> 16`, `meta_crc32c == trailer == SegEntry.crc32c` (`<= 4,192 B` hashed), manifest `r1 & 1 != 0`, and all header/manifest cut/schema checks; under `open_verify = full` (or default), additionally verifies all `n_blocks` `block_crc[b]` entries eagerly on open, whereas under `open_verify = lazy-block` payload blocks are verified on demand via `VerifiedView`.
  - **Shared version-aware pre-publication checkpoint validator (`row-seg-validate-ckpt-ext`, `lib/db_mobile/row_seg_view.aln:861-884`)**: dispatches on `ADMS` version across **ALL** replacement backings (POSIX `mmap`, heap `ext-bytes-from-str`, and Web/OPFS):
    - `ADMS v1`: checks whole-file `CRC32C == exp-crc` + `ADRS` structural validation;
    - `ADMS v2`: checks `meta_crc32c == exp-crc` (`SegEntry.crc32c`) + full eager `n_blocks` `block_crc[b]` sweep (`sg/adms-decode-ext`) + `ADRS v2` structural validation.
  - **`eng-ckpt-start` (`lib/db_mobile/engine.aln:1143-1220`, `sg/make-manifest` at `:1199`)**: when effective `seg_format == 2`, emits `ADMS v2` via `adms-encode-v2`, sets `SegEntry.crc32c` from `meta_crc32c` (the trailing 4 bytes of `seg-b`, NOT `bytes-crc32c seg-b 0 (sbytes - 4)`!), sets `Manifest.feat-flags = 1`, and widens `snap-ckpt-est-parts` (`engine.aln:247`) by `16 + 4 * ((est + 65535) >> 16)` bytes everywhere `snap-ckpt-est` is evaluated (writes, recovery, open mandatory fences, and checkpoints).
- **Complete inventory of version-aware size-ceiling sites updated in Wave P2-2** (`ADMS v1` strictly `<= 67,108,948`; `ADMS v2` `SEG-KIND-ROWS` `<= 67,113,060`):
  - `lib/db_mobile/segment.aln` (`:330` `check-segs` gated on `r1 & 1 != 0 && kind == SEG-KIND-ROWS`, `:647`, `:683`, `ADMS-V2-MAX-FILE-BYTES`)
  - `lib/db_mobile/recover.aln` (`:373-438` `verify-one-seg-ext`, `:693` `build-open-end-manifest`)
  - `lib/db_mobile/row_seg_view.aln` (`:861-884` `row-seg-validate-ckpt-ext`)
  - `lib/db_mobile/engine.aln` (`:247` `snap-ckpt-est-parts`, `:709,933,1004` reserve checks, `:1105` `eng-rotate-start`, `:1143-1220` `eng-ckpt-start`)
  - `lib/db_mobile/step_open.aln` (`:538` `handle-load-chunk`, charging footer + bitmaps + peak simultaneously live chunk/builder/output storage against `manifest-heap-budget`, `:750` mandatory fence checkpoint)
  - `lib/db_mobile/step_core.aln` (`:627-710` `handle-core-maintain` action 1) and `lib/db_mobile/step_search.aln` (`:544` action 1)
  - `ext/db_mobile/core/adm_types.h` (`:55` add `ADM_ADMS_V2_MAX_FILE_BYTES = 67113060u`, keeping `ADM_ADMS_MAX_FILE_BYTES = 67108948u`)
  - `ext/db_mobile/core/adm_core.c` (`:3116`, `:3128-3129`, `:4538`, `:4605`, `:4934-4942`)
  - `ext/db_mobile/core/adm_store_posix.c` (`:2399`, `:2419-2422`)
  - `ext/db_mobile/web/worker.mjs` (`:1943`, `:1985` Web/OPFS checkpoint streaming; sealed path remains strictly `<= 67,108,948` inner `ADMS v1`)

### 3.3 ABI-Safe C API (`AdmOpenOptsV2`), Wire Contract, and Atomic `seg_format` Precedence

- **Zero ABI break**: existing `AdmOpenOpts` and `adm_db_open_with_opts` ([`ext/db_mobile/core/adm_core.h`](../ext/db_mobile/core/adm_core.h) (`:92-97,125-126`)) remain **100% unchanged** so old compiled binaries and field-by-field C initializers never read past the struct or pass indeterminate trailing fields.
- **New version/size-tagged C API (`ext/db_mobile/core/adm_core.h`)**:
  - `AdmOpenOptsV2` starts with `uint32_t struct_size;` (`== sizeof(AdmOpenOptsV2)`) and `uint32_t abi_version;` (`== ADM_OPEN_OPTS_V2_VERSION`, `2`), followed by `require_writable`, `mmap_override`, `open_defs_mv`, `open_defs_mv_len`, plus:
    - `int32_t open_verify;`: `0 = ADM_OPEN_VERIFY_DEFAULT` (`full` on both v1 and v2), `1 = ADM_OPEN_VERIFY_FULL` (eager all-blocks + global P5 scans), `2 = ADM_OPEN_VERIFY_LAZY_BLOCK` (lazy per-64 KiB block-CRC on `ADMS v2` `SEG-KIND-ROWS`; **`ADMS v1` segments still unconditionally run full eager verification**). Any other value fails closed with `ADM_ERR_BAD_ARG`.
    - `int32_t seg_format_override;`: `0` = default `ADMS v1`, `1` = force `ADMS v1`, `2` = opt-in `ADMS v2` for `SEG-KIND-ROWS` checkpoints. Any other value fails closed with `ADM_ERR_BAD_ARG`.
  - `int32_t adm_db_open_with_opts2(AdmShell *shell, const char *db_name, const AdmOpenOptsV2 *opts, AdmDbHandle **out_handle, int32_t *out_writable, int32_t *out_dur_degraded);`
  - `int32_t adm_db_set_seg_format(AdmDbHandle *h, int32_t seg_format);`
- **Single-source-of-truth `seg_format` precedence and atomic reserve admission**:
  - **`Engine.seg-format` is the single authoritative source of truth** (mirrored onto `CoreState.r2.seg-format` for lifecycle handoff; host `AdmDbHandle.seg_format` is a non-authoritative cache updated strictly under `op_mu` after engine acknowledgment).
  - **Setter atomicity (`adm_db_set_seg_format` / `OP-MAINTAIN` action `30` `[30, seg_format]`)**:
    1. Acquires `op_mu` on native; rejects `seg_format == 2` on sealed handles (`ADM_ERR_BAD_ARG`) and rejects any change while an exclusive checkpoint is active (`STATUS-BUSY` / `ADM_ERR_BUSY`).
    2. Re-admits current `snap-ckpt-est` (plus any staged state) against the new reserve (`+ 16 + 4 * ((est + 65535) >> 16)` bytes when switching `1 -> 2`) **BEFORE** updating `Engine.seg-format` or acknowledging; if the current free-byte budget cannot fund a v2 checkpoint, fails atomically with `EngNoSpace` (`ADM_ERR_NO_SPACE`) leaving `Engine.seg-format == 1`.
    3. Once committed, every reserve check (`engine.aln:709,933,1004`), `step_local`, `step_core`, `step_search`, and `step_open` mandatory fence checkpoint (`step_open.aln:750`) reads `Engine.seg-format` uniformly!
- **ADMQ wire protocol (fail-closed negotiation across all profiles)**:
  - `OP-OPEN-BEGIN`: retains the existing 7-element list for legacy default opens (`open_verify = full`, `seg_format = 1`), AND accepts a 9-element list `[exp-sv, req-w, adp-w, adp-cls, free-b, gch, hid, open-verify, seg-format]`. Hosts send the 7-element request when both options are defaults and the 9-element request when either option is explicitly non-default, so older engines requiring exactly 7 fields (`step_open.aln:153`) reject unsupported explicit options with `STATUS-BAD-REQUEST` rather than silently dropping them.
  - `OP-MAINTAIN` action `1` (checkpoint, wired uniformly across **`step_local.aln`, `step_core.aln`, `step_search.aln`, and `step_full.aln`**): retains `[1, ckpt_id, free_bytes]` (uses `Engine.seg-format`) AND accepts `[1, ckpt_id, free_bytes, seg_format]` (`1` or `2` per-checkpoint override after re-checking reserve admission and sealed guard; invalid values fail closed with `STATUS-BAD-REQUEST`).
  - `OP-MAINTAIN` action `30` (`[30, seg_format]`): atomic runtime policy setter backing `adm_db_set_seg_format` across all 4 profiles.
  - Swift/Kotlin/Web SDKs surface `openVerify?: 'full' | 'lazy-block'` and `segFormat?: 1 | 2` identically, forwarding the exact 7- vs 9-element `OP-OPEN-BEGIN` wire.

### 3.4 Opaque `VerifiedView` + `VerifiedCache`, Unified `STATUS-CORRUPT = 914`, Degraded Quarantine, and Zero Lossy Callers

- **Zero breakage to existing `sg/adms-decode-ext` callers**:
  - **`sg/adms-decode-ext` keeps its exact `SegmentExt` return type UNCHANGED**, verifying BOTH `ADMS v1` (whole-file CRC) and `ADMS v2` (`meta_crc32c` + all `n_blocks` `block_crc[b]` entries) eagerly. Existing callers outside Part 2 (`search_attach.aln:1372,1392` and `sync_persist.aln:450`) continue consuming `SegmentExt` unchanged with 100% eager verification!
  - `vv-from-eager(seg-ext, seg-key, gen-tag)` wraps an already eagerly verified `SegmentExt` into an eager `VerifiedView` (`spec = nil`) for `RowSegView`.
  - `sg/adms-decode-ext-lazy(raw, seg-key, gen-tag)` is invoked **only** when `version == 2 && kind == SEG-KIND-ROWS && open_verify == lazy-block`. It verifies the 80-byte header, `ADMB` footer (`entry_fmt == 0`), and `meta_crc32c` (`<= 4,192 B`, `< 8 us`), copies the `4 * n_blocks` footer table onto the immutable Alien heap (`<= 4,096 B`, immune to post-open footer page eviction), and returns a lazy `VerifiedView` (`spec != nil`).
- **Opaque `VerifiedView` AND opaque `VerifiedCache` (in `lib/db_mobile/verified_view.aln`)**:
  - **Exclusive module authority**: `VerifiedSegId`, `VerifiedView`, and `VerifiedCache` are all **opaque** types whose constructors and raw `ext-bytes` / bitmap fields are **unexported** outside `lib/db_mobile/verified_view.aln` (and `lib/db_mobile/segment.aln` for minting verified instances). No caller can forge a `VerifiedSegId`, construct a `VerifiedView`, extract raw `ext-bytes` from `VerifiedView`, or flip a bit in `VerifiedCache`!
  - `VerifiedSegId = (seg-key: str, meta-crc: i64, gen-tag: i64)`, where `gen-tag` is a pure monotonic per-handle `i64` counter stored in `CoreState.r2.next-gen-tag` and incremented at every `step-load-ext` / `step-ckpt-attach-ext` / `handle-load-chunk` attachment (GC-stable, zero new runtime builtins).
  - `VerifiedCache` internally wraps `(map VerifiedSegId u8-vec)` (`<= 128 B` per 64 MiB segment; `<= 56 KiB` worst case across 448 segments), exposing only `vv-cache-empty`, `vv-cache-evict-keys`, and transitions executed inside `vv-*` read primitives.
  - **Sole semantic read primitives**: `vv-ensure-range`, `vv-u8-at`, `vv-u32-at`, `vv-i61-at`, `vv-eq-str-at`, `vv-to-str`, and `vv-verify-all-blocks`.
    - **Empty & invalid span precheck**: EVERY primitive validates `0 <= off`, `0 <= len`, and `off <= payload_len - len` **BEFORE** any range arithmetic (`off + len - 1`), block lookup, or raw load!
    - When `len == 0`: valid iff `0 <= off <= payload_len` (returns empty / `Ok` with zero block checks and zero raw loads); any negative or out-of-bounds span returns `Err CodecBadPayload` immediately.
    - `RowSegView` stores ONLY `vv : VerifiedView`, so raw `ext-bytes` is unreachable from `RowSegView`.
- **Per-block verification rule (`vblk-ensure-range`) & partial-progress preservation**:
  - For `spec == nil` (eager `VerifiedView`): bounds check only, O(1) read (all bytes already proven verified by `sg/adms-decode-ext`).
  - For `spec != nil` (lazy `VerifiedView`) and any valid non-empty span (`len > 0`): iterates `b` from `b_lo = off >> 16` to `b_hi = (off + len - 1) >> 16`:
    - **Cache hit (`bit b == 1`)**: O(1) pure load, **zero verification-cache allocation and zero handle-slot swap**, continue.
    - **Cache miss (`bit b == 0`)**: computes `blk_off = b << 16`, `blen = min(65536, payload_len - blk_off)`, checks `(ext-bytes-crc32c 0 raw (+ 80 blk_off) blen) == want_crc[b]`.
      - **On match**: sets bit `b` in the private `VerifiedCache` entry for `id`, sets `dirty = true`, continues.
      - **On mismatch**: immediately stops WITHOUT setting bit `b`, returning `(Err CodecBadPayload, cache_so_far, dirty_so_far)` so any earlier good blocks verified in the same multi-block span are NOT lost on retry!
  - **Honest "verify on first access" scope**: each block is verified on first successful committed access per backing generation per open handle (at most `n_blocks <= 1,024` successful commits per segment per handle lifetime). Because clean `MAP_PRIVATE` pages can be reclaimed by the OS and faulted back from storage later, this guarantee is **explicitly conditional on subsequent backing-byte stability across OS page-ins** (consistent with parent R2 Section 5.3). Deployments requiring post-open re-fault immunity use `mmap_override = 2` (heap copy) or `ADME v1` sealed mode.
- **Zero lossy row callers & complete pure state threading**:
  - **Eliminate lossy `en/tablesnap-rows` from ALL production code**: migrate all three live production callers (`maintain-search-register` at `lib/db_mobile/step_search.aln:114`, `diff-tables-loop` / `sync-diff-write-ops` at `lib/db_mobile/sync_persist.aln:291`, and `seed-sync-tables` at `lib/db_mobile/sync_persist.aln:436`) to checked `vcache`-threading `tablesnap-rows-checked` failing closed on `EngBadPayload` (confining or removing `en/tablesnap-rows` so zero production path can ever drop base rows on corruption!).
  - Thread `vcache` explicitly across EVERY row-reading boundary: `OP-GET`, `OP-QUERY`, `OP-WRITE`, `OP-MAINTAIN` checkpoint, `fast-get-body`, `fast-range-body`, **`fast-step-get` (`lib/db_mobile/step_local.aln:189`)**, **`fast-decode-write-req` (`lib/db_mobile/step_codec.aln:1013`)**, search backfill (`step_search.aln`), vector put / row-incarnation check (`step_full.aln`), sync merge & open reconstruction (`sync_persist.aln`), and schema migration (`step_open.aln` / `engine.aln`), returning `(VblkResult T)` carrying `(updated-vcache, dirty-bool, corrupt-id-or-nil, result)`.
  - **Updated direct FFI callback signatures across all 4 profiles** (`profile_{local,core,search,full}_native.aln` + `ffi_lib.aln`):
    - `get-fn : (fn (s i64 i64) (pair (? s) (res/Result str i64)))`
    - `range-fn : (fn (s i64 i64 i64 i64) (pair (? s) (res/Result str i64)))`
    - On a **warm hit** (`dirty == false` and no new corrupt segment): callback returns `(nil . res)` -> `r1-adm-get-pk` / `r1-adm-range-pk` stay on `ffi-handle-get` with **zero additional verification-cache allocation and zero handle-slot swap**.
    - On a **cold miss or corruption latch** (`new-s != nil`): `r1-adm-get-pk` / `r1-adm-range-pk` commits `new-s` into the same handle via `ffi-handle-take` -> `ffi-handle-put` (checking `slot != nil` and `ADM-SLOT-IDLE`) **BEFORE** returning the result, including before short-buffer `-(rlen + 64)` and before returning `ADM-ABI-ERR-CORRUPT`!
  - **Monotonic safety invariant**: even if an updated bitmap were never committed, omitting a bit can only cause harmless re-verification, never skip verification.
- **Field-preserving `R2ExtState` update helpers across ALL lifecycle transitions**:
  - Replace positional `ss/make-r2extstate` / `(ss/r2-ext-empty)` resets with field-preserving helpers (`ss/r2-clear-ckpt-transient`, `ss/r2-with-vcache`, `ss/r2-mark-corrupt`, `ss/r2-next-gen`) across **every** site in `step_open.aln` (`:496,562,577,597,697,821`), `step_local.aln` (`:508,528,626,871`), and `step_core.aln` (`:688`), so `(open-verify, seg-format, next-gen-tag, verified-blocks, corrupt-segs)` are NEVER wiped across `finish-ro-open`, `handle-open-end`, `handle-manifest-report`, log rotation, or checkpoint publish/abandon!
  - `build-writable-open-engine` (`step_open.aln:703`) reuses `verified-blocks` populated during `finalize-load` and WAL replay.
  - On checkpoint publish, evict from `verified-blocks` ONLY keys whose `seg-key` appears in `eligible-for-release`, so concurrently rooted older snapshots keep their verified bits until released.
- **Frozen `STATUS-CORRUPT = 914`, `ADM-ABI-ERR-CORRUPT = -14`, and Degraded Read-Only Quarantine**:
  - **Freeze `STATUS-CORRUPT = 914`** uniformly across all layers:
    - `lib/db_mobile/step_codec.aln`: define `(def STATUS-CORRUPT () -> i64 914)` and emit `914` for all runtime lazy-block / P5 corruption errors and degraded-handle write/checkpoint rejections (while preserving open/recovery `RecSegmentCorrupt` mapping cleanly to `ADM_ERR_CORRUPT` / `'database-corrupt'`).
    - `lib/db_mobile/ffi_slot.aln` & `ext/db_mobile/core/adm_types.h`: add **`ADM-ABI-ERR-CORRUPT = -14`**; map `EngBadPayload` / `CodecBadPayload` in `fast-get-body` / `fast-range-body` (`step_local.aln:130-165`) AND **`QryBadPayload` in `abi-err-from-qry` (`step_local.aln:119`)** to `ADM-ABI-ERR-CORRUPT` (`-14`), and map `-14 -> ADM_ERR_CORRUPT` in `adm_core.c:map_abi_error` (`:585`) and `914 -> ADM_ERR_CORRUPT` in `map_admr_status`.
    - `ext/db_mobile/web/admp_codec.mjs`: add `STATUS.CORRUPT = 914` mapped to `'database-corrupt'`.
    - `ext/db_mobile/ios/Sources/AlienDBMobile/{AlienDBCodec.swift,AlienDBError.swift}`: map `914 -> .corrupt`.
    - `ext/db_mobile/android/src/main/kotlin/com/alien/dbmobile/AlienDB.kt`: map `914 -> AlienDbErrorCode.CORRUPT`.
  - **Degraded Read-Only Quarantine State Machine**:
    - Corruption detected during open or WAL replay (before `PHASE-READY`): fails open cleanly with `RecSegmentCorrupt` -> `STATUS-CORRUPT` (`914`) / `ADM_ERR_CORRUPT` with zero partially published state.
    - Corruption detected at query, write, search, sync, migration, or checkpoint time (in `PHASE-READY`): bit `b` is NOT set, segment `id` is added to `CoreState.r2.corrupt-segs`, and the handle immediately enters a **degraded read-only quarantine state** (`not (empty? corrupt-segs)`):
      - **ALL subsequent writes** (`OP-WRITE`, batch writes, search/vector mutations, migrations) AND **ALL checkpoints** (`OP-MAINTAIN` action 1) are rejected immediately with `STATUS-CORRUPT` (`914`) / `ADM_ERR_CORRUPT` (guaranteeing no post-corruption write is ever acknowledged that could not be checkpointed or reopened!).
      - Any subsequent read touching quarantined segment `id` fails closed immediately with `STATUS-CORRUPT` (`914`) / `ADM_ERR_CORRUPT` (reads touching strictly non-quarantined healthy segments may still proceed read-only, and `OP-CLOSE` / `adm_db_close` always cleanly unpins, revokes, and releases all mappings).

### 3.5 Staged `ADRS v2` Lazy Open, Exact Lazy P5 Bisect, and Checkpoint Integrity Sweep

- **Staged multi-block `ADRS v2` lazy open (`row-seg-open-view-ext-lazy`)**:
  1. Verify `[0, 24)` via `vv-ensure-range(0, 24)` BEFORE sniffing `"ADRS"` magic and `version == 2` (`engine.aln:1765`). Reject any non-`ADRS v2` payload inside `ADMS v2` with `EngBadPayload`.
  2. Parse `(nt, dir_off, rows_off, slen)` and validate `nt <= MAX-TABLES`, `slen >= 14`, `exp_dir == dir_off`, `exp_rows == rows_off <= payload_len`.
  3. Verify the half-open span **`[24, rows_off)`** via **`vv-ensure-range(24, rows_off - 24)`** across **ALL** 64 KiB blocks intersecting `ADSC` + table directory (so multi-table schemas exceeding 64 KiB are 100% block-CRC-verified before `adsc-decode` or `parse-dir-loop` reads a byte!).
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
  - Against **accidental corruption / bit-rot**: 100% of touched blocks are verified via 4-byte `CRC32C(0, block_bytes)` before read; untouched-block corruption is detected on first read or at the next full scan / checkpoint sweep.
  - Against **encoder bugs or forged-CRC active tampering** (valid CRCs over non-monotonic PKs or embedded CRC-bearing user BLOB substitution): `lazy-block` guarantees termination, bounds safety, and fail-closed detection on any touched inversion, full scan, or checkpoint sweep, while an untouched non-monotonic subtree can misroute a point lookup to `NotFound`; `open_verify = full` rejects global inversions upfront at open, and `ADME v1` AEAD provides cryptographic authenticity.

### 3.6 Sealed Mode Boundary Enforcement, `madvise` Discipline, and `SIGBUS` / Truncation

- **Trusted sealed ingress/egress enforcement (`ADME v1`)**:
  - `adm_db_open_sealed` ([`ext/db_mobile/core/adm_core.h`](../ext/db_mobile/core/adm_core.h) (`:133`)) does not accept `AdmOpenOptsV2` and always runs eager per-64 KiB AEAD chunk authentication.
  - At native `adm_core.c` and Web `ext/db_mobile/web/worker.mjs` sealed ingress (immediately after `segment_open` / `segmentOpen`, BEFORE handing plaintext to the engine loader), verify inner segment `version == 1` and reject any authenticated-but-unsupported inner `ADMS v2` with `ADM_ERR_CORRUPT`.
  - At sealed egress (`adm_db_set_seg_format` and checkpoint emission on native and Web), reject `seg_format == 2` on a sealed handle with `ADM_ERR_BAD_ARG` and assert emitted inner `version == 1`.
- **Plaintext chunked heap fallback**: when `mmap_override = 2`, VA-cap fallback, or Wasm32 loads an `ADMS v2` segment via `OP-LOAD-CHUNK` + `ext-bytes-from-str`, `open_verify = lazy-block` executes the exact same `VerifiedView` path cleanly (verifying each 64 KiB block on first read).
- **Best-effort `madvise` discipline (no regressions on eager sweeps)**:
  - `adm_store_handle_mmap_segment` ([`ext/db_mobile/core/adm_store_posix.c`](../ext/db_mobile/core/adm_store_posix.c) (`:2391-2436`)) treats `madvise` strictly as a best-effort POSIX hint (never a correctness assumption; failures are ignored safely).
  - **Keep `MADV_NORMAL`** for ALL eager full-file sweeps: `ADM_SEG_KIND_SEARCH` (`ADMF v1` open does whole-file CRC + full `mseg-reopen-stats` doc-table scan), `ADMS v1` segments, `ADMS v2` opened with `ADM_OPEN_VERIFY_FULL`, and `ADMH v1` during its initial eager whole-file CRC sweep.
  - **Use `MADV_RANDOM` ONLY** for `ADM_SEG_KIND_ROWS` opened under `ADM_OPEN_VERIFY_LAZY_BLOCK` (and optionally post-CRC on `ADMH v1` if Wave P2-3 benchmarks confirm a win). In Wave P2-3, evaluate optional best-effort `MADV_WILLNEED` over `[blk_off, blk_off + blen)` prior to cold block CRC so a 64 KiB block does not pay 16-17 serial synchronous page faults.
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
   - Mirrors `p5_adms_segment_decoder_safe` (`DbMobileProofs.lean:3298`) for `ADMS v2` with plain 4-byte `block_crc[b]` footer entries (`entry_fmt = 0`).
   - Proves on ANY byte buffer (including short/malformed rejection paths): `AllReadsInBounds buf.length r.2`, and whenever decoding succeeds, establishes `kind = SEG-KIND-ROWS`, `n_blocks = (payLen + 65535) / 65536`, `file_len = 100 + payLen + 4 * n_blocks = buf.length`, and exact `meta_crc32c` span `[0, 80) ++ [80 + payLen, file_len - 4)` (`<= 4,192 B`).
4. **`adms_v2_block_range_cover_sound`**:
   - For any `payload_len > 0` and valid non-empty read span `[off, off + len)` (`len > 0`, `off + len <= payload_len`), proves `b_lo <= b_hi < n_blocks`, every byte `i in [off, off + len)` belongs to some block `b in [b_lo, b_hi]` covered by `block_crc[b]` over `[blk_off, blk_off + blen)`, and every 4-byte footer entry `[footer_off + 16 + b * 4, footer_off + 16 + b * 4 + 4) <= file_len - 4` is strictly in bounds.
5. **`adms_v2_verified_view_read_domination`**:
   - Models opaque `VerifiedView` + opaque `VerifiedCache` (reachable transitions starting from `vv_cache_empty`, where only `vblk_ensure_range` can set bits) with identity key `(seg_key, meta_crc, gen_tag)`, plus explicit empty/invalid span prechecks (`len == 0` reads zero bytes; invalid spans fail before range arithmetic).
   - Proves **two separate cases**:
     - (a) *Eager (`spec = nil`)*: every read through an eager `VerifiedView` is strictly within `[0, payload_len)` of a segment whose whole-file / all-block CRC passed upfront in `adms_decode_ext`;
     - (b) *Lazy (`spec != nil`)*: for any reachable `VerifiedCache` state, every semantic payload byte read through `VerifiedView` lies in a block `b` whose cache bit is `1` for that exact `VerifiedSegId`, AND `bit(id, b) = 1` holds ONLY because `CRC32C(0, block_b) == block_crc[b]` succeeded for `id`'s manifest-bound `ADMB` entry (never set on mismatch, never forgeable by callers, never aliased across distinct identities).
6. **`adms_v2_lazy_bisect_terminates_and_bounds_safe`**:
   - Models BOTH `bsearch_exact_lazy` (closed `[lo, hi]`) and `bsearch_lower_lazy` (half-open `[lo, hi)`, `hi <= nrows`, including `nrows == 0`).
   - Proves: (a) for all `nrows >= 1`, termination in `<= Nat.log2 nrows + 1` pivot probes (`<= Nat.log2 nrows + 2` recursive calls) plus `<= 2` terminal neighbor reads; (b) every PK read (including neighbor checks, never indexing `pk(nrows)`) is guarded by `vblk_ensure_range` and strictly inside `[pk_off, row_offs_off) <= bufLen`; (c) exact found/not-found/lower-bound neighbor invariants at termination; and (d) any encountered monotonicity violation returns `Err CodecBadPayload`.
7. **`ext_bytes_lifecycle_unmap_unlink_safe`**:
   - Models **ordinary retirement**, **typed abort**, **pre-commit trap / failed-open drain**, and **terminal close** transitions separately over the complete live root tuple (`pub_snap`, `dur_snap`, `staged_head_snap`, `staged`, `pub_unflushed`, `cut_tbls`, `pending_ffi_payload`, `open_loaded_segs`, `ckpt_attached_segs`, `search_indexes`, `vectors`) across mapped kinds (`ROWS`, `SEARCH`, `VEC_IMPORT_COPY`, `VEC_IMPORT_EXTERNAL`), with owner binding `(db_incarnation_id, pending_import_id)`.
   - Proves from transition rules (not an assumed release predicate): (a) `may_unmap` holds ONLY when zero live roots reference the token AND **`TC.ffi_depth == 0`** across EVERY unmap path (including abort, trap-drain, and close); (b) `may_unlink` holds ONLY for engine-owned files after durable manifest transition (for manifest segments), zero live roots, confirmed `revoke == 0`, and no uncertain publication outcome; and (c) `VEC_IMPORT_EXTERNAL` NEVER satisfies `may_unlink`.
8. **Wave P2-2 complete existing-model alignment (`SearchSegViewValid` & `decAdmfOpenView`, `DbMobileProofs.lean:5605-5641`)**:
   - Fixes **ALL** mismatched offsets in `decAdmfOpenView` to match live [`lib/db_mobile/search_attach.aln`](../lib/db_mobile/search_attach.aln) (`:166,630-655`): `nf@8` (was 28), `nd@16` (was 36), `nb@24` (was 40), `np12@28` (was 44), `oDoc@32` (was 52), `oTb@36` (was 64), `oBi@40` (was 68), `oPo@44` (was 72), `oPi@48` (was 76), `oPd@52` (was 80), `bodyEnd := len - 4` (was read at byte 84 inside `sid`!), `stride := 24 + align8(nf)` (was `21 + nf`), plus `oBi % 4 == 0` and `oPi % 4 == 0` alignment checks.
   - Explicitly scopes `p5_search_seg_view_open_safe` as layout/bounds verification (distinct from full semantic posting/term decoding) and requires a canonical live-encoded `ADMF v1` fixture to pass BOTH live `search-seg-open-view-ext` AND Lean `decAdmfOpenView`!

---

## 5. Benchmark Methodology, Test Matrix, and Wave Plan

### 5.1 Matched Isolated-Process Benchmark Additions (`bench/db_mobile/bench_r2_reopen.c`)

All benchmarks run in fresh isolated processes (quiet host, `>= 5` trials, medians reported, `mincore()` confirming `mincore_res == 0` on evicted runs), sampling `/proc/self/status` (`VmHWM`, `RssAnon`, `RssFile`) and `getrusage` (`ru_majflt`, `ru_minflt`) at `(1) after open`, `(2) after q1`, and `(3) after q100` (or `q50` for vectors), and reporting `open_ms`, `q1_ms`, `q100_ms`, `open_through_q1_ms` (including setup / SQLite `prepare`), AND cumulative `open + q1 + q100` (plus a fresh-process `open + q100` run so q1 warm-up never hides cold q100 page/CRC faults!):

- **Timer-boundary parity fix in `bench_r2_reopen.c`**: align `run_sqlite_arm` (`:475-483`) so `q1_ms` materializes all columns (`sqlite3_column_int64`/`sqlite3_column_text`/`sqlite3_column_bytes`) equivalently to `run_alien_arm`'s `parse_alien_row`, include SQLite `prepare` inside `open_through_q1_ms` (and report `prepare_ms` separately for transparency).
- **`rows_100k_evicted_v2` and `rows_100k_warm_v2` (read-only clean-cut reopen, 5 matched arms in the same run)**:
  1. `alien_v1_mmap_on` (matched same-build `ADMS v1` `mmap` baseline);
  2. `alien_v2_full_mmap_on` (`ADMS v2` + `ADM_OPEN_VERIFY_FULL`, `MADV_NORMAL`);
  3. `alien_v2_lazy_mmap_on` (`ADMS v2` + `ADM_OPEN_VERIFY_LAZY_BLOCK`, `MADV_RANDOM`);
  4. `sqlite3_mmap_0`;
  5. `sqlite3_mmap_512m`.
  - **Pass/fail gates**:
    - Exact ordered row parity and 64-bit FNV-1a parity hash (`"cafaa6c8eb0726bb"`) across all 100 lookups;
    - Evicted `open_ms <= 20 ms`, evicted `open_through_q1_ms <= 25 ms` (`>= 3x` faster than `alien_v1_mmap_on`), evicted cumulative `open + q1 + q100 <= 32 ms` (`>= 2.5x` faster than `alien_v1_mmap_on` and beating `sqlite3_mmap_0` `~45.8 ms`);
    - Open-phase breakdown timer (`manifest`, `inspect`, `genesis/log`, `seg_load`, `open_end`) recorded separately to isolate fixed open overhead from segment verification.
- **`vector_10k_384d_mmap` (isolated-process read-only standalone reopen, evicted + warm, 3 matched arms)**:
  1. `alien_admh_v1_mmap`: `adm_db_vec_reopen_file` -> `VectorSegView` over POSIX `mmap` (reporting Wave P2-1a and optional Wave P2-1b separately);
  2. `alien_admh_v1_heap_view`: `VectorSegView` over `ext-bytes-from-str` heap copy (same-graph backing-isolation control arm);
  3. `alien_admh_v1_admv_heap`: `AdmvIndex` via `admv-decode` (isolated-process full heap materialization baseline matching W7).
  - **Pass/fail gates**:
    - Exact ordered `(pk, f64_bits(score))` equality on `exact = true` scans across all 3 arms;
    - Exact `f64_bits(score)` equality for every shared PK on ANN scans across all 3 arms;
    - Bit-identical ordered ANN results between `alien_admh_v1_mmap` and `alien_admh_v1_heap_view`;
    - Recomputed `recall_at_10 >= 0.9900` against the exact flat-scan oracle on the frozen 10k x 384-dim cosine corpus (`M=16`, `ef_con=100`, `ef_search=64`, 50 queries);
    - Warm `open_ms < 3 ms` (default mode; `ADM_VEC_IMPORT_CERTIFY_LANES` timed separately), `RssAnon < 4 MiB` (`> 4x` lower than `heap_view`, `> 10x` lower than `admv_heap`), `VmHWM < 25 MiB`, and ANN p50/p99 gated (`<= 0.40 ms` p50 in Wave P2-1a; `<= 0.14 ms` p50 in Wave P2-1b).

### 5.2 Negative, Corruption, ABI, Lifecycle, and Cross-Target Test Matrix

Wired into `tests/db_mobile/run_db_mobile_tests.aln` and `make test-sanitizers`:

- **`ADMS v2` format, corruption & quarantine tests**:
  - 1-bit flip in block `0` -> rejected at `open()` in both `lazy-block` and `full` (`RecSegmentCorrupt` / `ADM_ERR_CORRUPT`).
  - 1-bit flip in middle block `b_mid` -> **clean-cut fixture**: `full` rejects at `open()`; `lazy-block` opens, reads from untouched blocks succeed, ANY read touching `b_mid` (including direct `lim == 0` range scan via `abi-err-from-qry`, `fast-step-get`, `fast-decode-write-req`, search backfill `step_search.aln:114`, sync diff/seed `sync_persist.aln:291,436`, vector put, and schema migration) fails closed with **`STATUS-CORRUPT` (`914`) / `ADM_ERR_CORRUPT` (`ADM-ABI-ERR-CORRUPT = -14`)**, leaves mutations/registrations uncommitted, and latches the handle into **degraded read-only quarantine** (rejecting ALL subsequent writes and checkpoints with `STATUS-CORRUPT` / `ADM_ERR_CORRUPT` while `OP-CLOSE` cleanly releases mappings); **replaying fixture** where WAL replay touches `b_mid`: fails open with `RecSegmentCorrupt` before `PHASE-READY` with zero published state.
  - 1-bit flip in last partial block (`payload_len % 65536 != 0`, including `blen in {1, 2, 3, 4, 5}`) -> fails closed on first read touching the tail block.
  - 1-bit flip in `ADMB` `block_crc[b]`, `entry_fmt`, `block_size`, `n_blocks`, or 80-byte header -> rejected immediately at `open()` via `meta_crc32c` mismatch.
  - Large valid `ADSC` schema + directory spanning `> 64 KiB` (crossing block 0 -> block 1 boundary) -> block 1 is verified during open via `vv-ensure-range(24, rows_off - 24)` and a flip in block 1 fails `open()`.
  - Corrupted base row body completely hidden beneath a delta/tombstone overlay -> detected by `eng-ckpt-start`'s mandatory full-block sweep before checkpoint replacement!
  - Size boundaries: max-size (`67,113,060 B`), max+1 (`67,113,061 B`), envelope-level empty (`payload_len == 0`, `100 B` accepted by segment codec and rejected as non-`ADRS v2` on DB open), canonical zero-row `ADRS v2` DB round-trip, and low-budget round trips across POSIX `mmap`, heap `ext-bytes-from-str`, and Web/OPFS (`worker.mjs`), verifying `row-seg-validate-ckpt-ext` on ALL three backings.
  - Disallowed `ADMS v2` kinds (`GENESIS`, `REGISTERS`, `SEARCH`, `SEARCH-DEL`, `VECTOR`) and non-`ADRS v2` inner payloads -> fail closed with `SegBadHeader` / `EngBadPayload`.
  - **`ADMN-FEAT-ADMS-V2` preservation & mismatch tests**: verify `r1 == 1` survives writable reopen (`build-open-end-manifest`), log rotation (`eng-rotate-start`), register/struct patching (`patch-manifest-ckpt`), and checkpoints across Local, Core, Search, and Full profiles until a v1 checkpoint replaces all v2 segments; verify BOTH mismatch directions (`r1 == 0` listing a v2 seg; `r1 == 1` listing zero v2 segs) fail closed; run an old `ADMN`/`ADMS v1` reader against a v2 edition with a stale v1 alternate slot -> asserts fail-closed rejection (`SegBadPadding` on `admn-select`, `SegBadVersion` on `adms-header-decode`), **zero writes, and zero silent rollback**.
  - **Atomic `seg_format` policy tests**: budget strictly between v1 and v2 checkpoint reserves rejects `adm_db_set_seg_format(2)` atomically (`ADM_ERR_NO_SPACE`); setter during active checkpoint fails with `ADM_ERR_BUSY`; `step_open` mandatory fence checkpoint and `step_core`/`step_search` action-1 honor `Engine.seg-format`.
  - **Sealed boundary tests**: authenticated-but-unsupported inner `ADMS v2` rejected at native and Web sealed ingress (`ADM_ERR_CORRUPT`); `seg_format = 2` rejected on sealed handles (`ADM_ERR_BAD_ARG`).
  - **C ABI & SDK status tests**: compile an old-header client calling `adm_db_open_with_opts(AdmOpenOpts)` against the new library and verify zero OOB read; test `AdmOpenOptsV2` bad `struct_size`, bad `abi_version`, bad `open_verify`; verify `STATUS-CORRUPT = 914` mapping in `adm_core.c`, `admp_codec.mjs` (`'database-corrupt'`), Swift, and Kotlin.
  - **Opaque cache identity & concurrency/lifecycle tests**: concurrently rooted old snapshot + replacement segment; same-filename rewrite with different `meta_crc32c`/`gen-tag` rejects mismatched bitmap; `dirty == true` commit on short-buffer `r1-adm-get-pk`/`r1-adm-range-pk` and on partial multi-block failure; `verified-blocks` preserved across `OP-OPEN-END`, `PHASE-OPEN-FINISHING -> PHASE-READY`, rotation, and checkpoint publish across all profiles; empty/invalid span prechecks on `vv-*`.
- **Lazy P5 bisect tests (forged valid block CRCs)**:
  - Empty table (`nrows == 0`), `nrows = 1, 2, 3, 4, 8, 16` (powers of two), last-key, past-end (`target > pk(nrows - 1)`), untouched-subtree inversion (caught by full scan & checkpoint sweep), and touched pivot/neighbor inversion (terminates in `<= Nat.log2 nrows + 1` probes and returns `ADM_ERR_CORRUPT`).
- **Standalone `ADMH v1` `VectorSegView`, export, & import lifecycle tests**:
  - Short lengths `0..83`, canonical empty snapshot (`n_nodes == 0`, `92 B`), corrupt CSR neighbor IDs (`>= n_nodes`, wrapped u32, self-loop, **duplicate neighbor in same slice**, upper-layer `levels[v] < layer`, degree `> 2*M` / `M`, bad `levels` sum, trailing tombstone bits, non-canonical `i61` PK or token, hidden duplicate PK) -> all fail closed with `VecBadSegment`.
  - Separate f32 and f64 lane tests: f32 `-0.0`/`NaN`/`Inf`/`|x|>2^30`/bad cosine norm; f64 original `-0.0`, original `2^30 + 1` (just over cap before f32 rounding!), and valid underflow to canonical `+0.0`, all tested on query, `exact = true`, `vec-rebuild-shards` (`action 24`), `action 25`, AND `adm_db_vec_export_file`!
  - Filtered & bridge-node parity: ties, selective filters across all 3 plans, tombstoned bridge node connecting two clusters, repeated `vec-put` replacement, idempotent `vec-delete`, `vec-promote-delta`, `vec-rebuild-shards` (`> 25%` bounded step preserved on `ShardHeap`, `max-bytes` atomic failure & shard-cap split on `ShardMapped`), `action 25` (`<= 4,194,274 B` success vs `> 4,194,274 B` `ProtoTooLarge`), `adm_db_vec_export_file` round-trip on the `15.82 MiB` fixture, and read-only `OP-VECTOR-SEARCH`.
  - Host import & retirement safety: symlink/FIFO rejection, sealed-handle `COPY_ON_MUTABLE` rejected before creating any file (zero plaintext artifact), unsealed `COPY_ON_MUTABLE` (`O_EXCL|O_NOFOLLOW`, crash-orphan `imp-*.admh` swept on next writable open, peak 2-FD exhaustion test, quota rejection, private copy unlinked only after confirmed `revoke == 0`), `INPLACE_IMMUTABLE` (caller file NEVER unlinked on replace/drop/rebuild/close!), owner-bound `(db_incarnation_id, pending_import_id)` cross-handle rejection, `adm_exec_raw_disallowed` blocking raw actions `20/24/26/27` when host-mapped `sid` exists, `sid`-replacement (`STRUCT-KIND-VECTOR` upsert vs `STRUCT-KIND-SEARCH` collision), short-buffer/null-`dst`/pre-commit-trap/full-`mapped_segs` attachment tests checking BOTH engine state AND `slot_tok` liveness, `ADM_EXT_BYTES_ERR_UNMAP_FAIL` quarantine, `madvise` failure fallback, and ASan/UBSan/Valgrind (`make test-sanitizers`).
- **Cross-target & P2-1b parity**:
  - `-O1 == -O2 == GC64K` parity on x86-64 and AArch64 (`qemu-aarch64`), plus Wasm32 parity under Node/WASI AND shipped Web/OPFS (`worker.mjs`) using a dedicated **`1,000 x 128-dim` (`~0.63 MiB`)** vector parity fixture (well within `ADMP-WASM-TOTAL-CAP = 12 MiB` and `action 25` `4,194,274 B` cap).
  - If Wave P2-1b lands: identical accept/reject parity vs Wave P2-1a on all malformed/forged-CRC inputs, exact-bit tests for odd/unaligned `byte_off`, subnormals, signed zero, cancellation, mistyped `q`/`v`/`byte_off`/`dim`, dimension limits, and DCE verification (`0 B` on non-`ext-bytes` and non-calling `ext-bytes` Wasm32 builds; measured + ratcheted delta on `profile_full` Wasm32).

### 5.3 Delivery Wave Plan

- **Wave P2-1a (Standalone `ADMH v1` `VectorSegView`, zero runtime changes)**: implement `lib/db_mobile/vector_seg_view.aln`, redesign `VecShardBacking` / `VecSidecar` in `vector.aln` (at most 1 `ShardMapped`, preserved `> 25%` `ShardHeap` rebuild step, full canonical lane checks on rebuild/export, `<= 4,194,274 B` `action 25`), add owner-bound `adm_vec_*_r1` + `adm_db_vec_{reopen_file,rebuild,drop,export_file}` (with sealed guard, `O_EXCL|O_NOFOLLOW` staging + writable-open orphan sweep, `adm_exec_raw_disallowed` on actions `20/24/26/27`, and `may_unmap` vs `may_unlink` tracking), and add Lean proofs `admh_mmap_section_bounds_no_overflow`, `admh_csr_neighbor_in_bounds`, and `ext_bytes_lifecycle_unmap_unlink_safe`.
- **Wave P2-1b (Optional general-purpose `ext-bytes-f32-{dot,l2}-at` leaves)**: add the two unaligned-LE leaves (fast SIMD f32 traversal + exact scalar f64 rescoring, identical canonical lane accept/reject semantics to P2-1a) across all compiler/backend registration files (`make templates`, callee-reachability Wasm32 DCE, Stage-2 == Stage-3 fixed point, `-O1 == -O2 == GC64K`, AArch64 parity) if Wave P2-1a ANN p50 exceeds `0.15 ms` on 10k x 384-dim.
- **Wave P2-2 (`ADMS v2` 64 KiB plain 4-byte block-CRC for `SEG-KIND-ROWS` `ADRS v2`)**: implement bidirectional `ADMN-FEAT-ADMS-V2` across every manifest writer (`segment.aln`, `recover.aln`, `engine.aln`, `step_state.aln`, `seal_ffi.aln`), opaque `VerifiedView` + `VerifiedCache` (`lib/db_mobile/verified_view.aln`), pure `vcache` threading + zero lossy `tablesnap-rows` callers + field-preserving `R2ExtState` helpers + degraded read-only quarantine + `STATUS-CORRUPT = 914` / `ADM-ABI-ERR-CORRUPT = -14` (`row_seg_view.aln`, `engine.aln`, `query.aln`, `step_codec.aln`, `step_state.aln`, `step_open.aln`, `step_local.aln`, `step_core.aln`, `step_search.aln`, `sync_persist.aln`, `ffi_slot.aln`, `ffi_lib.aln`), `AdmOpenOptsV2` + `adm_db_open_with_opts2` + atomic `adm_db_set_seg_format` + sealed ingress/egress checks + all version-aware size ceilings (`adm_types.h`, `adm_core.{h,c}`, `adm_store_posix.c`, `worker.mjs`, `admp_codec.mjs`, Swift & Kotlin SDKs), fix ALL `SearchSegViewValid` / `decAdmfOpenView` offsets with live-fixture parity, and add Lean proofs `p5_adms_v2_segment_decoder_safe`, `adms_v2_block_range_cover_sound`, `adms_v2_verified_view_read_domination`, and `adms_v2_lazy_bisect_terminates_and_bounds_safe`.
- **Wave P2-3 (Benchmarks, sanitizers, and docs sync)**: update `bench/db_mobile/bench_r2_reopen.c` (SQLite timer parity, 5-arm `rows_100k` with explicit numeric pass/fail gates, 3-arm standalone `vector_10k_384d`, open-phase breakdown, optional `MADV_WILLNEED` evaluation), run quiet isolated-process benchmarks, update `results_r2_mmap.json` / `results_w7_vector.json`, pass `make test-db-mobile`, `make verify-db-mobile`, `make test-sanitizers`, and sync guides/SVGs via `make update-bench-docs`.
