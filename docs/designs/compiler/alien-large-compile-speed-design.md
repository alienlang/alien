# Alien Large Cold `-O2` & Self-Compile Speed Design

**Status:** approved final (v6; 3-way adversarial design review Rounds 1-5 completed across `independent-reviewer`, `independent-reviewer`, and `independent-reviewer`).
**Reviewed Baseline Commit:** `2474756bc5` (`origin/main`; stored `bench/rattle/results.json` records Alien `8cf20f6448` vs Rattle `3237c1496b`).
**Attribution:** 100% clean-room pure-Alien (`.aln`) compiler and native-linker architecture. Lane C prebuilt stdlib artifacts are inspired by [`anthropics/rattle`](https://github.com/anthropics/rattle) `-O3` `.rti`/`.rts` crates.
**Scope:** Strictly general-purpose compiler and linker engineering targeting large cold `-O2` compiles (`compile_awfy_all14`, `compile_json_xlang`) and `-O1` compiler self-hosting (`stage2_self`):

- **Lane A:** Pre-post-PTW 1-writable-param closed-world cold-wrapper marking ("mark early, drop late" gated strictly on x86-64 paired collapse drivers), monotone per-caller gross-work `-O2` budgets, and non-budgeted inner-subpass reuse.
- **Lane B:** Single-level flat FBIP `!vec`/`!i64-vec` dense tables with occupancy-checked compacted SSA slot bases, `xa-stage0-p` `alloc_len <= 256` cold-bootstrap cap, 32-bit/word bitsets, and `cfg_rev`-keyed CFG context reuse.
- **Lane C:** Opt-in (`x86_64-linux` / `aarch64-linux`) fd-anchored HMAC-authenticated prebuilt stdlib `XAOA` (`124`-byte / `28`-section) objects with framed `XREL2`, factored 3-phase link-time shaking, and total zero-`imm-data` side-table AIR-H `.xis` leaf summaries.

## 1. Executive Summary & Measured Baseline Profiles

Alien already beats Rattle (`-O3 --whole-program`) on small cold `-O2` compiles (`compile_hello` `19.72 ms` vs `84.13 ms` = `4.27x` faster; `compile_fib42` `68.x ms`, see [`bench/rattle/README.md`](../../../bench/rattle/README.md)), leaving two large cold `-O2` benchmarks and `-O1` self-compile as the primary gaps.

### 1.1 Published Baselines (`bench/rattle/results.json`) & Live AWFY Profiles

- **Published baselines:** `compile_awfy_all14` `14,481.97 ms` (14 standalone ELFs sequentially on 1 core) vs Rattle 1T `697.10 ms` (`20.78x`) / parallel `233.11 ms` (`62.13x`); `compile_json_xlang` `1,003.17 ms` vs Rattle 1T `436.02 ms` (`2.30x`) and C `-O3` `25x ms`; `bootstrap.self_compile_fixed_point` `17.59 s` wall (~4.07x CPU, `1,872,752 KiB` RSS; 1-core `70.42 s` vs `48.0 s` target).
- **Live pinned 1-core `-O2` spot-check (`2474756bc5`, after Wave 4 `77f82faedb` & `sched_getaffinity` clamp in [`src/air/rt/xa_air_rt_w2_par_pool.aln`](../../../src/air/rt/xa_air_rt_w2_par_pool.aln) ):** Total across all 14 `bench/awfy/aln/*.aln` ELFs is `11,646.5 ms`. **93.6% (`10,904.0 ms`)** lives in 5 files: `Havlak.aln` (`3,364.7 ms`, 25 `__pwf`, 4,440 blks), `DeltaBlue.aln` (`2,189.9 ms`, 23 `__pwf`, 5,365 blks), `Richards.aln` (`1,970.5
  ms`, 8 `__pwf`, 2,597 blks, `~2.79 GB` alloc), `CD.aln` (`1,909.2 ms`, 17 `__pwf`, 9,120 blks, routed to `>= 64` -fn parallel M4b), and `Json.aln` (`1,469.7 ms`, 35 `__pwf`, 4,900 blks).
- **Driver routing distinction:** Production x86-64 `-O2` in [`src/xa_comp_mod_m4b_b.aln`](../../../src/xa_comp_mod_m4b_b.aln) routes `< 64`-fn modules (4 of the 5 heavy AWFY files) through whole-module AIR-L with paired late collapse, whereas `>= 64`-fn modules (`CD`) route to parallel chunked `finish-hmod-par`. Single-run `perf` on `Richards -O2` shows `29%-53%` of cycles in GC/alloc (`2.39 GB` in `src/xa_air_opt_*.aln`).

### 1.2 Measured Stdlib-Heavy Cold `-O2` Profile (`compile_json_xlang`)

- `json_xlang` imports `4,474` LOC of stdlib (`lib/sjson.aln`, `lib/crypto.aln`, `lib/crypto_field25519.aln`, `lib/json_scan.aln`, `lib/crypto_scalar25519.aln`, `lib/result.aln`), compiling cold from source in `935.6 ms` pinned 1-core (`435.2 ms` multi-core, `632.5 MB` alloc, `280,776 B` ELF).
- Warm legacy `--xao-cache` compiles in `318.8 ms` wall, but emits a **`2,402,232 B` ELF (`8.56x` bloat)** because [`tools/xao_linker/xa_xao_elf.aln`](../../../tools/xao_linker/xa_xao_elf.aln) / [`tools/xa_xao_linker.aln`](../../../tools/xa_xao_linker.aln) links unshaken `_runtime.xao2` (`2.13 MB`) + entire stdlib `.xao2` objects.

### 1.3 Measured `-O1` Self-Compile Profile (`stage2_self`)

- `stage2_self` compiles `src/xa_compiler_all.aln` (`~37k` forms, 261 modules) at **`-O1`**: `16.75-19.17 s` wall parallel (`2.12 GB` RSS), `78.83 s` single-worker (`83.8 GB` alloc, `compile.stage2_self.insns = 307,616,506,987`). Phase split: `read-file 12 ms` + `parse-lisp 465 ms` + deferred typecheck `~4.85 s` + backend/AIR-L `~11.4 s` wall (`~70 s` user).
- **Amdahl-bounded expectations:** Lane A (`-O2`-only) does not affect `stage2_self`; Lane B Wave 1 targets `5%-18%` drop in `compile.stage2_self.insns` (further `~5-7 s` wall requires a separate Wave B2 densifying `src/xa_comp_types*.aln`).

## 2. Hard Non-Negotiable Architectural Invariants

- **I1 (Runtime Zero-Regression):** Interleaved before/after (`>= 7` samples) per [`docs/tradeoff-framework.md`](../../tradeoff-framework.md): deterministic Perf-Guard `runtime.*.insns` `after <= before` (`0%` regression on `compiler-size-policy:` commits); AWFY (`14/14`), Rattle (`63/63`), and stdlib workloads within `<= +0.5%` predeclared bound; `--fail-on-opt-fallback` stays clean.
- **I2 (Emitted Binary Size Zero-Regression):** Every emitted user-program size row (`-Os`, AArch64, Wasm32, AWFY) stays within budget (`0` raises); Lane C `--stdlib-cache` ELF size on `sjson + crypto/sha256` stays `<= 1.02x` paired direct `-O2` (eliminating `8.56x` legacy XAO bloat).
- **I3 (Same-Route Determinism & Inter-Route Parity):** Byte-identical outputs within any fixed route; exact behavioral parity (exit/stdout/stderr/backtraces, [`tests/multi_target/runtime/bt_inline_frames_test.aln`](../../../tests/multi_target/runtime/bt_inline_frames_test.aln)) across routes; byte-identical `Stage-2 == Stage-3` fixed point and `0 B` drift on `NO_CACHE=1 make templates-check`.
- **I4 (Soundness, ABI, GC & Proofs):** Lane A preserves closed-world proof soundness (`--verify-ir`, `alien-ir-verify`, `make test-tv`, `make test-tv-x86`, `make verify-tv-validators`, `make verify-tv-x86` ); Lane B preserves Stage-0 VM + `-O2 --gc-size 65536` semantics; Lane C validates full symbolic plans and relocates every address-dependent encoding (`XREL2`, `ADRP+ADD`, `ABS64` ) while preserving GC-scanned ranges, `UNIQ`
  /`BORROW`/`CAP_SOURCE_DEP`/`pgraph`, and `.xis` contracts.
- **I5 (Fail-Closed Cache Security):** Prebuilt stdlib caches are strictly opt-in (`--stdlib-cache` / `ALIEN_STDLIB_CACHE`), private `0700` user-owned, fd-anchored (`O_DIRECTORY|O_NOFOLLOW` + `fstat`), HMAC-authenticated (`0600` key), and unconditionally bypassed by `NO_CACHE=1` / `--no-stdlib-cache`.
- **I6 (Cross-Target Parity):** Lanes A & B maintain `-O1 == -O2 == -O2 --gc-size 65536` parity across x86-64, AArch64 (`qemu-aarch64`), and Wasm32 (`node`); Lane C targets `x86_64-linux` and `aarch64-linux` only (other targets bypass cleanly).
- **I7 (Stage-0 & Size Ratchet):** All `src/*.aln` stay Stage-0 compliant, `<= 3,000` LOC, functions `<= 150` LOC, with all 6 `COMPILER_MODULES` lists and `XAO_LINKER_MODULES` synced.
- **I8 (General-Purpose & Budget Governance):** Zero benchmark-name special cases, zero `STRICT_IP_HITS`, zero `README.md` edits in lane commits, downward ratchets via `make check-perf-guard RATCHET=1` (any `compiler-size-policy:` compiler-size tradeoff requires verified `-O2` gains with `runtime.*.insns <= before`).

## 3. Lane A Architecture: Paired Mark-Early/Drop-Late Cold Wrappers, Monotone `-O2` Budgets & Scoped Reuse

### 3.1 Verified Bottlenecks Across Production Drivers

Inspection of [`src/xa_comp_mod_m4b_b.aln`](../../../src/xa_comp_mod_m4b_b.aln) , [`src/xa_comp_mod_mprelude.aln`](../../../src/xa_comp_mod_mprelude.aln) , [`src/comp/types/xa_comp_borrow.aln`](../../../src/comp/types/xa_comp_borrow.aln) , [`src/comp/types/xa_comp_rec.aln`](../../../src/comp/types/xa_comp_rec.aln) , [`src/air/opt/xa_air_opt_r3.aln`](../../../src/air/opt/xa_air_opt_r3.aln) , [`src/air/opt/xa_air_opt_r5.aln`](../../../src/air/opt/xa_air_opt_r5.aln) ,
[`src/air/opt/xa_air_opt_r6.aln`](../../../src/air/opt/xa_air_opt_r6.aln) , [`src/air/opt/xa_air_opt_loop_vec_f32.aln`](../../../src/air/opt/xa_air_opt_loop_vec_f32.aln) , and [`src/comp/xa_opt_notes.aln`](../../../src/comp/xa_opt_notes.aln) shows:

1. In paired whole-module x86-64 drivers (`< 64`-fn M4b), closed-world PTW wrappers run full post-RO and R2-post optimization on fallback bodies later dropped by paired `xa-air-ptw-collapse-cw-mod`.
2. Non-paired routes (`finish-hmod-par`, AArch64, Wasm32, `--emit-air-l`, `--out-obj`) lack paired early+late collapse and must keep A1 disabled.
3. Uncapped monotone `-O2` caller growth in [`xa-on-r16il-loop-from`](../../../src/comp/xa_opt_notes.aln) (`max-nb = 5,200`) drives quadratic optimization work on large callers.

<a id="32-lane-a-design-srcxa_air_opt_twinaln--paired-x86-64-hooks"></a>
### 3.2 Lane A Design (`src/air/opt/xa_air_opt_twin.aln` + Paired x86-64 Hooks)

- **A1 (Paired "Mark Early, Drop Late" 1-Writable-Param Wrappers):** Strictly gated on `arch == x86-64` paired drivers (`xa-air-m4b-opt-hmod-par-small-on` and x86-64 `xa-air-opt-compile-hmod-cw-on-pgo` ) with no JIT (`xa-air-m4b-hfuncs-jit-p` false). Tags proven 1-writable-param wrappers with `"ptw-cw-cold"` and checks a dedicated `xa-air-ptw-cw-cold-skip-p` (never overloading `xa-air-ptw-cold-wrap-p` ). Strips `"ptw-cw-cold"` on
  collapse; if R7 guard hoisting (`ptw_gole`), late `uses-jit-p`, or final re-proof failure preserves a marked wrapper, clears the marker and replays the exact skipped post-RO/R2-post route.
- **A2 (Monotone Gross-Work `-O2` Caller Budgets & Sound Post-Round Pruning):** Tracks aggregate monotone per-caller `(gross_blks, gross_insts)` across `xa-on-r3ip-map`, `xa-on-r16il-loop-from`, and `xa-on-r3-unroll-list` (with constant-trip unroll preflight sharing the exact emission plan including cloned exit block). Post-round dead-callee pruning requires the full 4-way conjunctive guard: not exported
  (`xa-air-ptw-cw-fn-exported-p`), visible-safe (`xa-air-r9al-vis-ok-p`), zero references in `xa-air-r7m-ref-fns`, and not pinned as a live `<base>__pwf` twin base.
- **A3 (Non-Budgeted Inner-Subpass Reuse):** Excludes A2-budgeted passes (`r3a`/`r3b`, `r16a`/`r16b`) and outer R5 from cross-round caching while preserving revision-keyed caching for non-budgeted inner subpasses.
- **Empirical Ablation Record:** Controlled `perf stat` ablation during Phase 1 Lane A audit proved A1 regressed runtime (`+0.73%` geomean: `Sieve +6.7%`, `NBody +3.3%`, `Bounce +2.1%`, `Richards +1.5%`, `DeltaBlue +0.9%`), whereas monotone A2 gross-work budgets (`(gross_blks, gross_insts)`) and clean non-budgeted reuse achieved `0%` runtime regression (`instructions:u <= +0.02%`) and cut compile time safely.

## 4. Lane B Architecture: Flat FBIP Dense Tables, Occupancy-Gated SSA Lanes & Stage-0 Safety

### 4.1 Delta Over Existing Wave 4 Dense Infrastructure

Reuses and extends existing Wave 4 helpers in `src/air/xa_air.aln` (`xa-air-v-dom-euler`, `xa-air-v-bs-*`, `xa-air-opt-blks-pri-v`), `src/air/xa_air_lower_h2l.aln` (`xa-air-opt-idom-dense-pv-v`), `src/air/opt/xa_air_opt.aln` (`xa-air-opt-dense-cap = 32,768`), `src/air/opt/xa_air_opt_b.aln` (`32`-bit/word bitsets, `xa-air-opt-l-dom-prop-core-ex`), `src/comp/types/xa_comp_sym.aln` (`xa-air-opt-dce-slot`), and `src/air/opt/xa_air_opt_airl_b.aln` (`xa-air-opt-l-fn-core`).

<a id="42-flat-fbip-dense-tables-xa-stage0-p-alloc-length-cap-occupancy-gating--cfg_rev-srcxa_air_opt_densealn"></a>
### 4.2 Flat FBIP Dense Tables, `xa-stage0-p` Alloc-Length Cap, Occupancy Gating & `cfg_rev` (`src/air/opt/xa_air_opt_dense.aln`)

Cohesive Stage-0 module `src/air/opt/xa_air_opt_dense.aln` (~500-650 LOC) with five invariants:

1. **Single-level flat `!vec` / `!i64-vec` backing:** Never nests `!vec`-of-`!vec` (affine uniqueness lowering requires top-level unique ownership for in-place `rt_fbip_vec_set` / `rt_fbip_i64_vec_set`).
2. **Occupancy-gated compacted SSA slot bases:** `xa-dense-plan-slots` runs one `O(nv)` scan computing per-prefix `max_id` (`l_`, `v`, `_r`, `r`, `c`, `t`, `_t`, ...); rejects sparse-ID blowups via occupancy check, bounds-checks `0 <= n <= max_id_p` and `slot < cap`, and routes non-canonical / mid-pass new names to an overflow map `(ov-map, next-slot)`.
3. **Explicit `xa-stage0-p` actual-allocation cap (`alloc_len <= 256`):** Default `(def xa-stage0-p () nil)` in `src/air/opt/xa_air_opt_dense.aln`, overridden to `t` only inside `tools/bootstrap/stage0_vm.c` (`<= 0` net non-`.aln` LOC). Under Stage-0 VM (both Linux `-O1` and macOS `-O2` cold bootstrap), caps every Lane B flat vector at `alloc_len <= 256` (`<= 2 KB`, preventing copy-on-set blowup); native Stage-1/2/3 runs up to
   `xa-air-opt-dense-cap` (`32,768`).
4. **Fixnum-safe 32-bit/word bitsets (`xa-dense-bs`):** `(fxshr idx 5)` and `(fxshl 1 (fxand idx 31))` on `!i64-vec`, strictly inside 61-bit Stage-0 fixnums.
5. **Checked dominance & `cfg_rev`/`fact-chg` invalidation:** Guards `nb <= 0`, bounds, and `tin[a] >= 0` before `a == b`. Keys cached `cfg-ctx` on `(fn_id, cfg_rev, graph_kind)` advancing `cfg_rev` on any CFG edit and `fact-chg` on any instruction/param edit.

### 4.3 Prioritized Pass Conversion Order (Exact Symbols & Multi-Plane LSR Budget)

- **Tier 1 (Shared `-O1` `stage2_self` + `-O2`):** `xa-air-opt-l-sr` (`xa_air_opt_airl_a.aln`, packing 8 boolean SSA sets into one `!i64-vec`), `xa-air-opt-l-simp-cfg-core`, `xa-air-opt-l-jump-thread-core-opt`, `xa-air-opt-prune-unreachable`, `xa-air-opt-gvn-jt-v` / `xa-air-opt-gvn-jt`, and value-metadata rebuilds.
- **Tier 2 (`-O2`-only):** `xa-air-opt-l-dom-prop-core-ex`, `xa-air-opt-licm-fn`, `xa-air-opt-loop-lsr-live-pass` (adaptive sparse/dense gated on `4 * nb * ceil(slot_width / 32) * 8 <= 256 KiB` and `occupancy >= 25%`), and `r2`/`r3`/`r4`/`r5`/`r6`/`r7`/`r8`/`loop`/`loop_bw`/`pwf` sharing `cfg_rev`-keyed `cfg-ctx`.

### 4.4 Lane B Phase 1 Implementation Record & Scope Amendments

- Tier-1 dense tables feed CFG builders (`xa-air-opt-blks-pri-v`, `xa-air-opt-rpo-rank`, `l-sr`, `dom-prop`). EH dominance fails closed for `'with-handlers`/`'full-eh` (answering dominance only on `'normal` graphs). `alloc_len <= 256` applies to every Lane B table.
- **Mechanical `_b.aln` pre-splits** (verbatim contiguous trailing runs keeping all files `< 3,000` LOC and functions `<= 150` LOC): `xa_air_opt_airl_a` -> `_a_b`, `xa_air_opt_airl_b` -> `_b_b`, `xa_air_opt_b` -> `_b_b`, `xa_air_opt_lsr` -> `_lsr_b`, `xa_air_opt_r3` -> `_r3_b`.

## 5. Lane C Architecture: Opt-In Linux Prebuilt Stdlib `XAOA` + 3-Phase Link Plan + Total Zero-`imm-data` Side-Table `.xis`

### 5.1 Design Goals & Honest Benchmark Separation

Cold from-source (`alien -O2 --no-stdlib-cache`) remains the primary cold-compile row; opt-in prebuilt-stdlib (`alien -O2 --stdlib-cache <dir>`) is reported in its own labeled row measuring compile time, runtime, and ELF size.

### 5.2 Component C1: `XAOA` `124`-Byte / `28`-Section Wire Spec, Framed `XREL2`, Provider COMDAT Digests & 3-Phase Shaking

- **Header layout (`XAO10` / magic `"XAOA"`, little-endian):** `4B "XAOA"` + `4B flags` (bits 0..5 kind, bits 6..9 runtime-variant facts ORed program-wide) + `28 * 4B u32` section lengths + `4B ute_u32` = `124` bytes. Slots 1..10 (`obj_id..cdata_defs`) and 13..24 (`rel_syms..pgraph`) remain populated; legacy relocation slots 11..12 (`text_rel32`, `cdata_rel64` ) are fixed to `0` and replaced by Section 28 `xrel2`; slots 25..28 are
  `fspan`, `dspan`, `xis_use`, `xrel2`. Any legacy `XAO7` /`XAO8`/`XAO9` object disables shaking fail-closed.
- **Sections 25-28:**
  - `fspan`: sorted non-overlapping text atoms `[sym, off, len, rel_idx, rel_cnt, flags, optional COMDAT (body_sha256, umask, bmask, cmask, abi_tag)]`.
  - `dspan`: sorted non-overlapping `.cdata`/`.gdata`/`.mdata` atoms pinning indivisible GC-scanned ranges (`rt_static_roots_start..end`, `xa_const_globals_start..end`, `xa_mut_globals_start..end`, `xa_user_globals_start..end`) via `is_always_keep | is_gc_scanned_range`.
  - `xis_use`: erased-call obligation records `(owner_mod, sym, expected_body_sha256, umask, bmask, cmask, abi_tag)`.
  - `xrel2` : flat `16` -byte records `[patch_sec (0..3), patch_kind (0=TEXT_REL32, 1=RIP_REL32, 2=ABS64, 3=A64_CALL26, 4=A64_JUMP26, 5=A64_ADRP_ADD21), flags (0), patch_off, target_id (bit31=0 symbolic, bit31=1 unit-local), signed_addend]`. Every local effective target must stay inside its atom (`eff == atom_end` allowed only for symbolic address-only end markers). Every address-dependent encoding (including intra-span `ADRP+ADD` and
    `ABS64` ) emits `XREL2`, and AArch64 cross-atom conditional branches widen to inverted short branch + `A64_JUMP26`.
    x86-64 spans use the per-function streaming encoder of direct builds; a tag folded into `lea [rip+sym+tag]` becomes a positive `signed_addend`.
- **Checked codec & Lean 4 proof (`tools/xao_linker/xa_xao_checked.aln`):** Pure top-level codec wired into `XAO_LINKER_MODULES` with `-- @alien-proof: extracted` proof `bench/verify/xaoa_checked_proof.lean` (`verify-xaoa-checked` in `make verify`).
- **Factored 3-phase linker (`xa_xao_elf.aln` + `xa_xao_shake.aln` ):** Phase 1 validates symbols, COMDAT, `UNIQ` /`BORROW`/`CAP_SOURCE_DEP`/`pgraph`, and `xis_use` against selected `fspan` digests before physical layout; Phase 2 runs reachability BFS from user exports, `xa_init_*`, `xa_top_*`, and `xa-air-rt-shake-core-roots` and compacts atoms; Phase 3 assigns VAs, plans AArch64 `CALL26` /`JUMP26` veneers, and patches `XREL2`.
  `_runtime.xao10` is shaken once per compiler+flag+JIT/trampoline family.
- **JIT unit family:** only a program with a JIT host can enter sandbox mode 2, so the driver compiles units with `--xaoa-nojit`, which folds the `TC[sandbox] == 2` tests away as direct builds do.
  When compiled facts then select the JIT runtime, the driver builds once more with units that keep the tests, under separate cache keys.

### 5.3 Component C2: Total Zero-`imm-data` Side-Table AIR-H `.xis` Leaf Summaries (`ALNXIS1`)

- Emitted by `src/comp/xa_comp_mod_xis.aln` ONLY when typechecking is active (disabled under `--no-typecheck`).
- Admits exported functions ONLY if: (1) non-recursive, non-macro, non-FFI, non-mutable-global, `<= 8` blocks and `<= 32` AIR-H insts; (2) zero `(imm-data ...)` operands recursively (only scalar immediates); (3) total non-raising pure ops (no `h.throw`/`error`); (4) static call-site type/guard compatibility.
- Stored strictly in `xis-side-table` consulted only by AIR-H inlining (never merged into module function tables), appending a Section-27 `xis_use` obligation record on every splice.

### 5.4 Component C3: Opt-In Linux FD-Anchored HMAC Store (`ALNXSTD1`) & Canonical-Only Publication

- Strictly opt-in (`--stdlib-cache` / `ALIEN_STDLIB_CACHE`, Linux `x86_64-linux`/`aarch64-linux` only; `--acr`/`--acr-coop` excluded from Wave 1 allowlist). Units passing Layer 2 publish into `<dir>` strictly from canonical standalone stdlib context; units failing Layer 2 compile privately into ephemeral temp space (zero cache poisoning).
- **FD-anchored DAC & immutable snapshots:** Component-wise `O_DIRECTORY|O_NOFOLLOW` + `fstat` (`0700` dir, `0600` files, `<= 64 MiB`), `openat` + atomic `renameat`, private `0600` source snapshots, and immutable `0700` `(cli, compiler, linker)` snapshots with real SHA-256 digests.
- **Two-layer coherence:** Layer 1 length-prefixed `ALNXSTD1-PROD` producer key over transitive stdlib closure + tool SHA-256 + target/flags; Layer 2 post-expansion 4-predicate independence gate checking (1) no outside macro capture (`xal-unit-captures-outside-macro-p`), (2) no outside trait `impl` on dispatched traits, (3) local struct/data identity, and (4) exact ADT tag-pin match. Public `--verify-ir` bypasses the cache; test-only
  `--stdlib-cache-verify-ir` verifies cached routes without writing `<dir>`.

## 6. Complete LOC-Watchlist Pre-Split Plan & Stage-0 Module Discipline

### 6.1 Net-New Cohesive Modules

- `src/air/opt/xa_air_opt_twin.aln` (~450-600 LOC, Lane A), `src/air/opt/xa_air_opt_dense.aln` (~500-650 LOC, Lane B), `src/comp/xa_comp_mod_xis.aln` (~450-650 LOC, Lane C), `tools/xao_linker/xa_xao_checked.aln` (~350-500 LOC + `bench/verify/xaoa_checked_proof.lean`), and `tools/xao_linker/xa_xao_shake.aln` (~650-900 LOC, Lane C).

### 6.2 Complete Capped-File Watchlist (`2,990-3,000` / `3,000` LOC on `2474756bc5`)

- **Pre-split via `tools/scripts/split-file.aln` before edits:** `src/air/opt/xa_air_opt_r3.aln` (`2,999`), `r4` (`3,000`), `r8` (`3,000`), `lsr` (`3,000`), `airl_b` (`2,999`), `be_x64_tramp` (`2,999`), `comp_vecn` (`2,990`).
- **Strict net `<= 0` LOC (delegate helpers out):** `src/comp/xa_opt_notes.aln` (`3,000`), `loop_bw` (`2,999`), `licm` (`2,998`), `pwf` (`2,998`).
- **Mandatory sync:** All 6 `COMPILER_MODULES` lists (`Makefile`, `xat-`, `xac-`, `xrt-compiler-modules`, [`tests/air/run_air_m5b_selftest.aln`](../../../tests/air/run_air_m5b_selftest.aln), [`tests/alien_s/run_alien_s_num_selftest.aln`](../../../tests/alien_s/run_alien_s_num_selftest.aln)), `XAO_LINKER_MODULES`, and `[COMPILER-MOD-COUNT]` docs.

## 7. Sequenced 3-Lane File Ownership & Shared-File Handoffs

1. **Lane A (`perf/large-compile-lane-a`) FIRST:** Owns `src/air/opt/xa_air_opt_twin.aln`, `tests/multi_target/optimizer/large_o2_twin_budget_test.aln`; edits `xa_comp_mod_m4b_b`, `xa_comp_borrow`, `xa_comp_rec`, `xa_opt_notes` (net `<= 0`), and hands off R6/R7 hooks to Lane B.
2. **Lane C (`perf/large-compile-lane-c`) SECOND:** Owns `src/comp/xa_comp_mod_xis.aln`, `tools/xao_linker/xa_xao_{checked,shake}.aln`, `bench/verify/xaoa_checked_proof.lean`, `tests/multi_target/lib_objects/stdlib_xao10_xis_test.aln`; updates XAO emission/linker/CLI, `Makefile` (`stdlib-cache`, `verify-xaoa-checked`), and `docs/cli-and-tooling.md`.
3. **Lane B (`perf/large-compile-lane-b`) THIRD:** Executes mechanical `_b.aln` splits, owns `src/air/opt/xa_air_opt_dense.aln`, `tests/multi_target/toolchain/dense_airl_parity_test.aln`, installs the single `xa-stage0-p` hook in `stage0_vm.c` at `<= 0` net LOC, and densifies Tier 1/Tier 2 passes.

## 8. Verification, Differential Testing & Acceptance Gates

- **T1 (Lane A, `tests/multi_target/optimizer/large_o2_twin_budget_test.aln`):** Positive/negative PTW wrapper, R7 hoist, `--opt-notes` / `--fail-on-opt-fallback`, `-O1 == -O2 == -O2 --gc-size 65536` across x86-64/AArch64, and interleaved paired Pareto report on AWFY + stdlib.
- **T2 (Lane B, `tests/multi_target/toolchain/dense_airl_parity_test.aln`):** 32-bit/word bitset boundaries, slot compaction + `nb = 253..256` Stage-0 `alloc_len <= 256` tests, super-entry dominance & `cfg_rev`/`fact-chg` invalidation, and cold `make bootstrap` + Stage-2 == Stage-3 fixed point.
- **T3 (Lane C, `tests/multi_target/lib_objects/stdlib_xao10_xis_test.aln`):** Group A positive hit/shaking/`.xis`/GC-range/AArch64 page-move/`<= 1.02x` ELF size on `sjson + crypto/sha256`; Group B `--strict-types`, Section-27 mismatch rejection, `--no-typecheck` (`0` `.xis`), and pre-cache bypasses; Group C zero cache poisoning, macro capture, HMAC/codec tamper mutants, and symlink/fd-anchor checks.
- **T4 (Universal Gates):** `make assemble`, Stage-2 == Stage-3, `NO_CACHE=1 make templates-check`, `build/alien-test --only 0`, `make -j 4 test-mt`, `--verify-ir` / `alien-ir-verify`, `make test-tv` / `test-tv-x86` / `verify-tv-validators` / `verify-tv-x86` / `verify-xaoa-checked` (`0 sorry`), interleaved `make check-perf-guard` (`RATCHET=1`), `sync-doc-links.aln --check`, `make check-test-hygiene`, `STRICT_IP_HITS = 0`,
  unanimous 3-LLM audit (`0C/0H/0M`), and `check_pre_push.aln`.

## 9. Design Review Record & Final Closure Decision

Iterated through Rounds 1-5 across `independent-reviewer`, `independent-reviewer`, and `independent-reviewer` per [`docs/design-review.md`](../../design-review.md), closing PTW paired-driver scoping, monotone gross-work budgets, single-level flat FBIP dense tables with Stage-0 `alloc_len <= 256` cap, `XAOA` `124`-byte / `28`-section framed `XREL2` + Lean-checked codec, and total zero-`imm-data` `.xis` side-table invariants.
