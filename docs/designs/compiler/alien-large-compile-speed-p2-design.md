# Alien Large Cold `-O2` & Self-Compile Speed Design, Phase 2

**Status:** Approved final (v6; unanimous 3-way adversarial review across `gemini-4-neon`, `claude-opus-5-5`, and `gpt-6.2-sol`, `0C/0H/0M`; reviewed baseline commit `9638ddcd0a`).
**Predecessor:** [`alien-large-compile-speed-design.md`](alien-large-compile-speed-design.md) (Phase 1: cold-wrapper marking, flat dense AIR-L tables via `src/xa_air_opt_dense.aln`, and `xa-stage0-p`).
**Attribution:** 100% clean-room pure-Alien (`.aln`) compiler engineering; [`anthropics/rattle`](https://github.com/anthropics/rattle) (Apache-2.0) is used only as a published timing reference.
**Scope:** Six general-purpose compiler, backend, and CLI lanes (`P2-A` through `P2-F`, 18 sub-lanes) closing two remaining compile-speed gaps:

- **Gap 1, large cold `-O2`:** `compile_awfy_all14` (`bench/rattle/results.json`, 14 standalone AWFY binaries).
- **Gap 2, `-O1` self-compile:** `stage2_self` (`compile.stage2_self.insns` in [`bench/perf_guard/budgets.json`](../../../bench/perf_guard/budgets.json)).

---

## 1. Executive Summary & Measured Baseline

### 1.1 Targets (Provisional) and Binding Gates

Provisional targets are aspirations derived from the Section 7 sample-fraction model; binding close-out gates equal the paired baseline minus the sum of floors and allowances of surviving sub-lanes (`M(B_n) <= M(B_0) x (1 - sum(b_k) - D)` where `D` is recorded upstream drift).

- **`compile_awfy_all14`, 1 pinned core, cold `-O2` (`10.65 s` baseline):**
  - Provisional target: `<= 6.5 s` (`1.64x`, central `6.42 s`); provisional stretch: `<= 5.6 s` (`5.47 s`).
  - Zero-drift (`D = 0`) binding gate example with all sub-lanes surviving: floors `27.8%` plus allowances `-0.7%` (`C2` `-0.6%`, `F2` `-0.1%`, `F4` `0%`) = `27.1%` (`~7.76 s` at `0.1767 ns/insn`).
  - AIR-L ceiling check: best AIR-L factors yield `2.4-2.7 s`; closing to Rattle 1T (`697.10 ms`) requires a Phase 3 non-AIR-L backend/startup lane.
- **`compile_awfy_all14`, 8 threads (`P2-F4`):**
  - Reported across three separate rows: 14 sequential 1T invocations, a matched 8T `xargs -P 8` control (binding gate: `--batch --jobs 8` wall time `<=` faster control variant), and `--batch --jobs 8` (empirical non-binding product target `>= 85%` reduction / `<= 1.0 s`, vs Rattle 1-binary 8T `233.11 ms`).
- **`stage2_self`, `-O1` (`364.88B` instructions profile baseline):**
  - Provisional target: `<= 283B` (central `282.4B`); provisional stretch: `<= 256B`.
  - Zero-drift (`D = 0`) binding gate examples: `<= 312.7B` with all sub-lanes surviving (floors `56B` minus `3.83B` `P2-I9` source-growth allowances), or `<= 334.7B` if `C2`, `D3`, and `F2` drop.
- **No Phase 1 double counting:** Phase 2 is credited solely on paired ordered marginal deltas on top of the post-Phase-1 compiler.
- **Zero tolerance:** zero `runtime.*.insns` regression, zero raise of emitted user-binary size budgets, `Stage-2 == Stage-3` byte identity, 100% Stage-0 compliance, unconditional R1 GC-root legalization (`P2-I10`), and preserved `wproof` peer-drop boundary (`P2-I12`).

### 1.2 Symbol-Attributed Profile Ground Truth

Pinned 1-core `perf record -e instructions:u --call-graph fp` (`alien-compiler` at `-O1`). Sample totals (`57.1B` AWFY) and `perf stat` totals (`60.27B` AWFY) are never mixed; all comparisons are paired within one counting method.

- **AWFY 14/14 cold `-O2`:** `10.65 s`, `60.27B` insns, `13.07 GB` alloc, `401` GCs (`0.1767 ns/insn`).
  - Top 5 concentration (`94.4%`, `56.91B`): Havlak `17.70B`, DeltaBlue `12.06B`, Richards `10.08B`, CD `9.71B`, Json `7.36B` (`0.805 s` / `3.24B` at `-O1`).
  - AIR-L passes: `86.53%` of samples (`49.42B`); outside AIR-L `13.47%`.
  - Key inclusive buckets: `xa-air-opt-l-fn-core` + `-light` `27.2%-34.7%`; `ipa-len-range` `9.61%`, `ptw-mod-pass` `6.54%` (excluded from lane `E`), `l-fn-post-ro` `15.31%`; `r10-post-mod` `10.85%`; `r3wg-rounds` `8.0%-8.8%`; `r6m-rounds` `4.70%`; CFG/RPO/idom `7.19%`, dom-prop `9.46%`, GVN `7.73%`, SR `4.38%`, DCE `4.29%`.
  - Data-structure lens (self time): string-keyed HAMT `31.2%-33.1%`; out-of-line `src/xa_air.aln` accessors `6.5%-7.9%`; string opcode `equal`/`str` `1.4%-2.7%`.
- **`stage2_self` at `-O1`:** `89.50 s`, `364.88B` insns (`84.86 GB` alloc, `2,529` GCs; Perf-Guard budget `307,616,506,987` uses a separate counting method).
  - Disjoint phase buckets: AIR-L opt `24.23%` (`88.4B`), RA `23.64%` (`86.3B`, passing `fast-ra-p = nil` in `src/xa_comp_mod_m4b.aln:726`), MIR/x64/asm `21.72%` (`79.2B`, incl. `xa-be-x64-peephole-sv-ex2` `8.17%` / `29.8B` and `src/xa_ir_asm.aln` label tables `4.0%` / `14.6B`), frontend `14.82%` (`54.1B`, incl. macro expand `3.50%` and `xa-gtyp-check-mod-lim-pair` `4.47%`), remainder `15.59%` (`56.9B`).

### 1.3 Verified Structural Facts Behind the Profile (at `3a54fb835e`)

- **Call-site density:** `xa-air-opt-l-fn-core` `135` (+ `17` `-light`), `xa-air-opt-rebuild-fn*` `473`, `xa-air-opt-blks-pri*` `126`, `(pmap-vec` `78` compiler sites.
- **Representation costs:**
  - `air-fn` is an 11-cell list (`xa-air-mk-fn`, `src/xa_air.aln:167`); `air-blk`/`air-inst` are vectors with list fallbacks and list-form test fixtures (`tests/compiler/selftest/`, `tools/ir_verify/`).
  - List-shape predicates (`xa-air-int-fn-raw-mv-p`, `xa-air-int-fn-v2-p`, etc.) inspect `(pairp air-fn)`. `'air-fn` appears at `18` `src/`, `28` `tests/`, `30` `tools/` sites.
  - Accessor sites: `xa-air-fn-blocks` `1,165`, `xa-air-fn-attrs` `563`, `xa-air-inst-op` `2,748`.
  - Mixed string/symbol opcodes are read via three channels: (1) `2,748` `xa-air-inst-op` reads (`1,726` wrapped in `str`, `425` via normalizing helpers, `302` local-bound), (2) `81` `(vec-ref ins 2)` / `1,392` `(vec-ref <x> 2)` raw slot-2 reads, and (3) `46` `(nth 5 ve)` `valtbl` slot-5 reads (incl. `"param"` markers).
  - SSA names (`l_<id>` via `xa-air-h2l-l-name`) and `valtbl`/`blkidx` are string-keyed; dom-prop/`len-sub` allocate `(cat "ref:" name)` / `(cat "lbv:" name)` (`24` forms in `5` files) plus `~80` other prefix lines.
  - Existing `-O1` leaf inliner (`xa-air-m4b-o1-leaf-cands`, `src/xa_comp_mod_m4b.aln:2247`) misses accessors because `vec-ref`/`nth` are not trap-free.

---

## 2. Hard Invariants (Every Lane, Every Wave)

- **P2-I1 (runtime, paired):** Quiet pinned-core interleaved `>= 7` reps; `runtime.*.insns` `after <= before` on every row; wall-clock parity on AWFY 14/14, Rattle 63/63, and [`docs/tradeoff-framework.md`](../../tradeoff-framework.md).
- **P2-I2 (budgets & compiler-size policy):**
  - Zero raises on emitted user-binary sizes, `runtime.*`, `-O0`/`-O1`/`-O2` compile times, `size.rt_templates.bytes`, or `*_non_aln`.
  - Only `size.src.loc`, `size.compiler.text`, and `size.compiler.bytes` (`compiler-self-size-metric-p`) may re-baseline via a standalone 3-LLM-reviewed commit carrying `Perf-Budget-Raise: <metric> <old>-><new> compiler-size-policy:` against pre-growth baseline, requiring zero `-O0`/`-O1` regression, `<= +0.10%` `-O2` compile regression, zero `runtime.*.insns` regression, zero `#1` surrenders, and `Stage-2 == Stage-3`.
  - Fail-closed tagged integer rows (`report-row` in `lib/perf_guard_tradeoff.aln:873`, `compiler-size-amendment-err`, `verify-cli-budget-raises` in `tools/scripts/perf_guard/tradeoff_score.aln:696`) reject missing/malformed rows and compare valid zeros (`0 -> positive` fails); covered by `tradeoff_selftest.aln`.
- **P2-I3 (output classes):** **Class X** (byte-identical ELF/Mach-O/PE/Wasm32/`--emit-air-l`, used by `A1`, `B1..B3`, `C1`, `C3`, `D1`, `D2`, `E1`, `E2`, `F2`, `F3`, `F4`) vs **Class S** (semantics-identical, gated by `P2-I1`/`P2-I2`/fuzz/`--verify-ir`/TV, used by `A2`, `A3`, `C2`, `D3`, `E3`).
- **P2-I4 (determinism & parity):** Byte-identical across worker counts (`1`/`4`/`8`) and `--batch` job counts; `-O1 == -O2 == -O2 --gc-size 65536`; `Stage-2 == Stage-3` SHA-256 identical.
- **P2-I5 (Stage-0 cold bootstrap):** Zero new Stage-0 VM hooks beyond Phase 1's `(xa-stage0-p)`; every flat `!vec`/`!i64-vec` checks `alloc_len <= 256` under `(xa-stage0-p)` and falls back to maps.
- **P2-I6 (size ratchet):** `src/*.aln` and `tools/**/*.aln` `<= 3,000` LOC, functions `<= 150` LOC; capped files take net `<= 0` LOC edits or mechanical `tools/scripts/split-file.aln` splits.
- **P2-I7 (general purpose):** Zero benchmark special cases; `STRICT_IP_HITS = 0`.
- **P2-I8 (cross-target parity):** Target-independent AIR lanes (`A`, `B`, `D`, `E`) apply identically to x86-64, AArch64, and Wasm32; `C1`/`C2`/`C3` schedule AArch64 parity in Wave 4b.
- **P2-I9 (self-hosting loop closure):** `stage2_self` is measured with the compiler built by the lanes themselves.
- **P2-I10 (unconditional GC-root R1 legalization):** Every x86-64 tier runs `xa-air-l-r1w-fn-ex`, `xa-be-x64-sink-spilled-cpuhas-fn`, and `xa-be-x64-r1w-post-ra-fix` (`xa-be-x64-r1w-param-ra-fn`); AArch64 runs pre-RA `xa-air-l-r1w-fn-ex ... 'a64` ([`docs/air.md`](../../air.md)).
- **P2-I11 (`-Os` untouched):** All Class S lanes (`A2`, `A3`, `C2`, `D3`, `E3`) are disabled under `opt-size`.
- **P2-I12 (`wproof` proof boundary):** `xa-air-wproof-peer-drop` (`src/xa_air_fmt.aln:1666`) remains the mandatory leading step of every `l-fn-pre` entry (`xa-air-opt-l-fn-pre-ex-on` and `xa-air-opt-l-fn-pre-tier`), stripping unresolved peer `len-of`/`len-lin`/`shape`/`cert` claims.

---

## 3. The Six Lanes

### 3.1 Lane P2-A: Leaf-Pass Gates, Batched Window-Guard Hoists, Dirty-Gated Cleanup

- **A1. Leaf-pass necessary-condition gates (Class X, `src/xa_air_opt_p2a.aln`):**
  - Computes one 60-bit positive fixnum feature word `F` (bits `0..59`) in one `O(ni)` zero-alloc scan over `(params, blocks)`.
  - Attaches only to leaf passes (inside `r17-post-mod`, `r2h-all`, and the 7 trailing passes of `xa-air-opt-r10-post-mod-one`), each declaring one `def` trigger constant (`(if (fx= (fxand F trig) 0) fn ...)`), backed by a docblock structural proof and recomputed whenever a pass returns `(not (eq out in))`.
  - Wave 0 decision gate: if `r10-post-mod` no-change share `< 30%`, narrow `A1` to top leaves.
- **A2. Batched window-guard hoists (Class S, off under `opt-size`):**
  - `xa-air-r3wg-pick-all` builds the `xa-air-r3wg-once` analysis snapshot once on `fn0` (`blocks0`, `vt0`, `bi0`, `pri0`, `def-m0`, `dpos-m0`, `len-m0`, Euler tour) and picks up to `rem` (`<= 8` `-fn-ex`, `<= 6` `-post-fn`) hits in `K <= rem` linear sweeps (`O(K * N)`, no sort) ordered by (count desc, RPO asc).
  - Every per-hit query (`xa-air-r3wg-dom-dfs`, `xa-air-r3wg-solve-bp`, clamp block) reads the pre-batch snapshot.
  - Pairwise admission between admitted `i` and candidate `j` requires: (a) `D_i` and `D_j` disjoint, (b) `hb_i` not in `D_j` and `hb_j` not in `D_i`, (c) `hb_i != b0_j` and `hb_j != b0_i`, and (d) no crossing exit (`b0_j` is not an exit target of `D_i` and `b0_i` is not an exit target of `D_j`), preserving dominance on the snapshot.
  - Admitted hits apply sequentially on threaded `(blocks, vt, bi, def-m)` so shared `hb` reuses clamps via `xa-air-r3wg-find-clamped`, fresh names (`_wg_*`, `_wgf`) come from threaded `vt`/`bi`, pre-step block count stays `<= 2400`, and `rem` counts individual hits; one `l-fn-core-light` cleans up per batch.
- **A3. Dirty-gated cleanup ladder (Class S, off under `opt-size`):**
  - 6-bit dirty mask (`D-CFG`, `D-DEF`, `D-CONST`, `D-ARITH`, `D-GVN`, `D-LOOP`) dispatches tiers `T0` (none), `T1` (`l-cfg-dce` + `l-dom-prop-fn-rr`), `T2` (`l-fn-core-light`), `T3` (`l-fn-core`).
  - Every managed pass declares input preconditions (`PRUNED`, `LH-FRESH`, etc.) in `src/xa_air_opt_p2a.aln`; every sub-pipeline ends with `T3`; never replaces `xa-air-opt-l-fn-pre` (`P2-I12`).
- **Ownership & targets:** New `src/xa_air_opt_p2a.aln` (`550-700` LOC); net `<= 0` call-site edits in `r3`, `r6`, `r7`, `vec_alias`, `opt_notes`, `comp_sym`, `comp_rec`, `airl_a`, `verify_term`. Provisional AWFY savings: `A1+A2` `40%-55%` of `r10/r3wg`, `A3` `40%-60%` of cleanup cascades.

### 3.2 Lane P2-B: Revision-Tagged `air-fnctx` Records and Dense Integer Side Tables

- **B1. Immutable per-revision `air-fnctx` (`src/xa_air_opt_fnctx.aln`, Class X):**
  - Flat vector `#('air-fnctx kind nb pv rpo idom rn succ fpin plan def-blk def-idx nuse)` stored in a 3-slot trailing `ctx` field of `air-fn` (one per builder kind: `'pri` dense `nb <= 32768`, `'cfg-rpo` sparse, `'rpo-it` instruction-target without handler).
  - Exact edge fidelity per kind (`'pri` includes `h.catch.enter` iff handler exists; `'cfg-rpo` always includes `h.catch.enter`; `'rpo-it` always includes both `h.case` and `h.catch.enter`). `xa-air-opt-prune-unreachable-with-rpo` stays untouched.
  - Task boundaries: all 78 compiler `(pmap-vec` call sites are audited in `tools/self_test/p2b_pmap_inventory.sexp`; every `air-fn`-carrying task strips `ctx` via `xa-air-fn-strip-ctx` (`xa-air-fn-task-in` asserts `ctx == nil` under `[AIR-FN-TASK-CTX]`).
- **B2. Invalidation by construction (Class X):**
  - Default constructors emit `ctx = nil`. Only `xa-air-opt-rebuild-fn-keep-cfg` carries records forward, validating `fpin` (each builder's exact ordered input sequence, zero hash collisions) with `equal` on every build (dropping on mismatch in release, failing closed under `--verify-ir`), while clearing lazy `(plan, def-blk, def-idx, nuse)`.
  - Phase 0 `[AIR-FN-IMMUTABLE]` bans `vec-set`/`vec-set!` on `air-fn` outside `src/xa_air_opt_fnctx.aln`; `xa-air-fnctx-verify` checks full rebuild equality under `--verify-ir`.
- **B3. Dense replacements (Class X, two commits after `B2`):**
  - Pure Stage-0 `xa-air-dp-key (kind name)` packs canonical `l_<dec>` names into fixnum `(n << 5) | kind` (5-bit kind tag; `0 = ref:`, `1 = lbv:`), falling back to `(cat prefix name)` for non-canonical names; all `24` direct `ref:`/`lbv:` sites across `5` files switch in one commit (`~80` other prefixes, `valtbl`, and `blkidx` stay string-keyed).
  - Definition-table consumers (`xa-air-r3wg-scan-defs`, `xa-air-r4d3-all-defs`, `xa-air-r2hb-*`, `def-m`/`use-m`) read lazy dense `def-blk`/`def-idx`/`nuse` (falling back to maps above Stage-0 cap `256` or dense cap `32,768`).
- **Ownership & targets:** New `src/xa_air_opt_fnctx.aln` (`650-850` LOC) depending on Phase 1 `src/xa_air_opt_dense.aln` + `xa-stage0-p`. Provisional: `B1/B2` `30%-50%` of CFG/RPO/idom (`4B-7B` `stage2_self`), `B3` caller-family-restated in Wave 0 (`11B-18B` upper bound).

### 3.3 Lane P2-C: `-O1` x86-64 Backend Profile

- **C1. Output-identical skip predicates (Class X):**
  - Gates only the presplit pre-scan inside `xa-air-ra-remat-presplit` (cold-exit marker `xa-air-ra-xc-mark-exit-calls` always runs) and remaining peephole stages in `xa-be-x64-peephole-sv-ex2` under structural soundness proofs. (R1 predicate threading withdrawn.)
- **C2. Lean `-O1` allocation & peephole tier (Class S, `-O1` only, off under `opt-size`):**
  - Admits acyclic (`no back edge`, excluding tail-recursive loops per [`docs/air.md`](../../air.md)), low-pressure functions; skips only presplit pre-scan/clone and remat retry, and uses a 3-stage peephole (`peep-run-ex`, `liveness-opt-r3`, `post-lv-br-clean`).
  - Runs `xa-air-ra-xc-mark-exit-calls` separately (re-running `xa-air-l-r1w-fn-ex` if changed) and never skips bmi2/hoist/vsib fixes, R1 legalization, `xa-be-x64-sink-spilled-cpuhas-fn`, or `xa-be-x64-r1w-post-ra-fix-v` (returning explicit `repaired-p`).
  - If cpuhas sink mutates or `repaired-p` is `t`, discards lean output and falls back to the full driver.
  - Decision gate: Wave 0 measures loop-free RA share after `C1`; drop `C2` if `< 40%` or code-quality A/B exceeds `0.5%` AWFY slowdown or any `runtime.*.insns` regression.
- **C3. Dense local label tables (`src/xa_ir_asm.aln`, Class X):**
  - Per-function `ltbl` and `tbla2` become flat `!i64-vec` (`alloc_len <= 256` fallback under `xa-stage0-p`); `gtbl` stays module-wide map; duplicate-label error text preserved verbatim.
- **Cross-target & ownership:** `C1` pre-scan gate reaches AArch64 immediately; Wave 4b mirrors `C2`/`C3` on AArch64 (`xa-be-a64-ra-remat-nhr-ipra-pgo`, `src/xa_be_a64_{peep,asm_a,asm_b}.aln`). New `src/xa_be_x64_o1prof.aln` (`400-550` LOC). Provisional `stage2_self`: `C1` `7B-14B`, `C2` `11B-31B`, `C3` `7B-10B`.

### 3.4 Lane P2-D: Flat AIR Records, Interned Opcodes, Guarded `-O1` Accessor Inlining

- **D1. Vector-only AIR records (Class X):**
  - `air-fn` becomes 12-slot flat vector `#('air-fn name params rets effects caps blocks valtbl valord blkidx attrs ctx)`.
  - `tools/scripts/p2d-opcodemod.aln` audits every constructor, shape predicate (`pairp`/`car`/`nth` -> `xa-air-fn-p` family), and serialization boundary across `src/`, `tools/`, `tests/`; serialized AIR/TV/opt-notes formats stay byte-identical; accessors reduce to single constant-index `vec-ref`.
- **D2. Interned symbol opcodes (Class X, 3 fail-closed steps):**
  - Audits all 3 read channels (`xa-air-inst-op`, raw `(vec-ref x 2)`, `valtbl` slot 5) into classes (i) normalizing, (ii) symbol-aware, (iii) string-only, (iv) unknown.
  - Step 1: convert all class (iii)/(iv) sites (incl. printer dispatch and `valtbl` `"param"` compares). Step 2: switch constructors and `"param"` -> `'param` once 0 class (iii)/(iv) remain. Step 3: One-Reader span-preserving codemod rewrites `(equal (str (xa-air-inst-op x)) "op")` -> `(eq (xa-air-inst-op x) 'op)` (`O(len) -> O(1)`).
  - Phase 0 `[AIR-OP-STR]` permanently bans string-only opcode reads; `T-P2D` verifies `(equal (str (sym s)) s)` and worker-thread `eq` identity across the entire emitted vocabulary (including undotted `call`, `jump`, `br`, `switch`, `ret`, `tailcall`, `trap`, `unreachable`, `param`) on native and Stage-0.
- **D3. Guarded `-O1` leaf-accessor inlining (Class S, decision-gated, off under `opt-size`, Wasm32, `--profile`, `--trace`, `keep-frames`):**
  - Admits single-block callees whose body is solely `(vec-ref param K)` with nonnegative constant fixnum `0 <= K <= 268435454` (`xa-air-h2l-vs-const-idx`) and unguarded `val` param/return (no type/refinement checks).
  - Rewrites non-tail `(call acc x)` to `if (tag5?(x) && subtag104?(x) && u<(K, vec-len(x))) then (vec-ref x K) else (call acc x)`, fast-pathing only plain boxed vectors (subtag `104`, never `120`/`152`) and relying solely on existing `xa-air-h2l-vs-analyze` check elision.
  - Decision gate: Wave 0 verifies exact 4-op fast path in `--emit-air-l` and size delta `<= B_site` (initial `24 B`) / `<= B_fn` across both single-pass and parallel `-O1` routes.
- **Ownership & targets:** New `src/xa_air_p2d_ops.aln` (`250-400` LOC) + `tools/scripts/p2d-opcodemod.aln`. Provisional `stage2_self`: `D1` `2B-4B`, `D2` `3B-5B`, `D3` `7B-13B`.

### 3.5 Lane P2-E: IPA Traversal, Post-RO Gates, and Apply-Step Cleanup

- **E1. Round-synchronous IPA traversal & indexes (Class X):**
  - Per-revision `xa-air-ipa-lsub-pidx` indexes block-name -> edge-arg predecessors (`O(B + E)` vs `O(B^2)` per round), hoists `xa-air-opt-l-dp-pred-counts`, stores block-0 params as a vector (`O(1)` vs `O(P^2)`), and lazily builds a per-call-site first-arg `ref:` root map (`O(A log A)` vs `O(A^2)`).
  - Fuses per-round walks for `lsub`, `ub`, and full-round `lr` (leaving `xa-air-ipa-lr-fixpoint-inc` separate), preserving exact per-analysis round schedules and fail-closed caps (`12` rounds `lsub`, `8` rounds `ub`); adds Jacobi dirty set for `lsub` only (`ub` stays full-round).
- **E2. Generic post-RO stage gates (Class X, decision-gated):**
  - Adds per-stage structural gates to `xa-air-opt-l-fn-post-ro-on` (never copied from the masked twin); Wave 0 shadow-mode gate drops `E2` if skippable share `< 15%`.
- **E3. Slimmer IPA apply-step cleanup (Class S, off under `opt-size`):**
  - `xa-air-ipa-lr-apply-one` calls `xa-air-opt-l-fn-pre-tier`, preserving leading `xa-air-wproof-peer-drop` (`P2-I12`) and trailing `licm`/`drop-dead-bp`/`unbox-tag-iv` while replacing the leading `l-fn-core` with the `A3` ladder. `ptw-mod-pass` is untouched.
- **Ownership & targets:** New `src/xa_air_opt_p2e.aln` (`450-600` LOC). Provisional AWFY savings: `E1` `20%-35%` and `E3` `5%-10%` of `ipa-len-range`; `E2` `5%-15%` of generic post-RO.

### 3.6 Lane P2-F: Dense Typecheck Environment, Lazy Template Index, `alien --batch`

- **Dropped `F1`:** Per-pass macro-expansion memo is dropped permanently (auto-gensym stringification/branching makes replay unsound).
- **F2. Packed `gtyp-env` record (Class X, decision-gated):**
  - Packs the 9 `xa-gtyp-check-mod-lim-pair` sentinel keys (`" ?gfn-index"` .. `" ?effcov"`) into one flat vector under `" ?gtyp-env"` (leaving `" ?has_gen"` and 9 other files untouched) and avoids redundant `xa-gtyp-index-all` when `st0` is unchanged. Wave 0 drops `F2` if sentinel/re-index share `< 25%` of `4.47%`.
- **F3. Lazy per-shard template index (Class X, decision-gated):**
  - `tests/run_air_m4b_gen_templates.aln` (`make templates`) emits a self-contained header `xa-air-m4b-tmpl-hdr-<shard>` (`S` symbol table, `K` kind letters `D/O/B/A/X`, `L` link-order & `alias:canon` pairs, `G` ` ^` dependency adjacency lists with `id:!` raw marker, `H` version + shard SHA-256).
  - `xa-comp-tmpl-index-lazy` (`src/xa_comp_tmpl_hdr.aln`) computes link order, stock availability, and reachability closure strictly over headers (zero partial-index link walks), sharing one `xa-air-m4b-tmpl-select-with-hdrs` selector body with the full path.
  - Predicted `raw` compiles lower directly (`hdr-raw` counter, 0 retries); predicted `template` parses only reached shards, verifies the visited-set post-check, and retries once with full `-fast` only on an unexpected miss (failing closed under `--verify-ir`/`T-P2F`).
  - Wave 0 drops `F3` if incremental `-fast` decode cost `< 3%` of per-file AWFY time. `NO_CACHE=1 make templates-check` requires `0 B` drift and `size.rt_templates.bytes` stays within budget.
- **F4. `alien --batch` supervised pool (Class X per output, `tools/alien_cli/xa_cli_batch.aln`):**
  - Runs each `src TAB out` manifest entry as a single-file child via `/usr/bin/env ALIEN_POOL_MAX_WORKERS=<k_i> <alien> <allowlisted-flags> --file <src> --bin <stage>` (x86-64 Linux ELF route only; allowlist: `-O0/-O1/-O2/-Os`, `--lib-dir`, `--strict-types`, `--no-typecheck`, `--caps`, `--no-macro-cache`, `--gc-size`, `--gc-max-heap`; `--batch-mem-limit <KiB>` via `ulimit -v`).
  - Two-tier thread budget `J = --jobs N` (`1..256`, default `min(cpus, 8)`): `k_i = min(8, J, max(1, ceil(J * w_i / W)))`, with `k_i = 1` when `w_i = 0` or `W = 0`, keeping `sum(k_i) <= J`.
  - Fail-closed preflight (zero writes on rejection) resolves all input symlink chains (`realpath`, `lstat`, `readlink`, `(dev, ino)`), records expected output presence/absence + SHA-256, and rejects malformed lines, duplicate outputs, `.aln` outputs, `--lib-dir` collisions, or input-output aliases.
  - Driver-owned private `0700` `.alien-batch.XXXXXX` stage dir beside `<out>`; publication runs behind a post-exit barrier in manifest order (`sys-rename` for present outputs, `sys-rename-noreplace` / `RENAME_NOREPLACE` for absent outputs) after verifying preflight state; failed jobs are re-checked post-barrier and every staging dir is removed on all paths; deterministic manifest-order diagnostic replay.
  - Wave 4b (separate review): persistent `--batch-worker` replacing process-global flag reads across 15 reader files with a `compile-opts` record.

---

## 4. Module Plan, LOC Watchlist, Ownership, and Budget Projection

### 4.1 Net-New Modules

- **Compiler (`src/`):** `src/xa_air_opt_p2a.aln` (`A`), `src/xa_air_opt_fnctx.aln` (`B`), `src/xa_be_x64_o1prof.aln` (`C`), `src/xa_air_p2d_ops.aln` (`D`), `src/xa_air_opt_p2e.aln` (`E`), `src/xa_comp_tmpl_hdr.aln` (`F3`). Every added module syncs `Makefile` `COMPILER_MODULES` (`250` entries at `3a54fb835e`), `xat-/xac-/xrt-compiler-modules`, and self-test module lists in the same commit.
- **Tools & gates:** `tools/scripts/p2d-opcodemod.aln` (`D`), `tools/alien_cli/xa_cli_batch.aln` (`F4`), `tools/self_test/p2b_pmap_inventory.sexp` (`B`), `tools/self_test/xa_st_phase0.aln` lints (`[AIR-FN-IMMUTABLE]`, `[AIR-FN-TASK-CTX]`, `[AIR-OP-STR]`, `"ref:"`/`"lbv:"` ban exempting `src/xa_air_opt_fnctx.aln`), and `P2-I2` completeness in `tools/scripts/check_perf_guard.aln`.
- **Tests:** `tests/multi_target/{large_o2_p2a_cleanup,large_o2_p2b_fnctx,o1_p2c_backend_profile,p2d_ops_accessor,large_o2_p2e_ipa_fuse,p2f_batch_frontend}_test.aln`.

### 4.2 Touched Files At or Near the 3,000-Line Cap (live counts at `3a54fb835e`)

- **At `3,000` (net `<= 0` only, or split first):** `src/xa_air_opt_r6.aln`, `src/xa_air_opt_ipa.aln`, `src/xa_be_x64_opts_b.aln`, `src/xa_comp_mod_obj.aln` (Wave 4b), `tools/alien_cli/xa_cli_core.aln`.
- **`2,990-2,999`:** `src/xa_air_opt_{r3,r5,ipa_ret,pwf,licm,b,vec_alias,r7,airl_b}.aln`, `src/xa_opt_notes.aln`, `src/xa_air_ra_live.aln`, `src/xa_air_opt.aln`, `src/xa_be_x64_isel_a2.aln`, `src/xa_comp_mod_m4b_b.aln`, `src/xa_comp_{sym,rec}.aln`.
- **Rule:** Helpers live in each lane's new module; edits in capped files are call-site replacements only.

### 4.3 Ownership, Handoffs, and Phase 1 Dependency

- Parallel from day one: `A1`, `C1`, `C3` (after Phase 1 hook), `D1`, `F2`, `F3`, `F4`.
- Ordered handoffs: `A` before `E` on `xa_comp_rec`/`xa_opt_notes`; `B3` key switch before `E1` on `xa_air_opt_pwf`; `D1` before `B1` (`ctx` slot) and `D3`; Phase 1 Lane B (`src/xa_air_opt_dense.aln`, `xa-stage0-p`) lands before `B1`/`B2`/`B3`/`C3` (no fallback substrate).

### 4.4 Perf-Guard Size Projection and ROI (`P2-I2`)

- Baseline budgets: `size.src.loc = 541,894`, `size.compiler.text = 31,600,000`, `size.compiler.bytes = 39,509,776`.
- Projected growth: `+2,500..3,500` LOC across the 6 new `src/` modules (partially offset by `D2` step 3 and helper moves), re-baselined only via one standalone `compiler-size-policy:` commit after lane landings.

---

## 5. Risk and Rollback Matrix

- **`P2-A1` unsound gate:** Caught by per-leaf structural proof, identity oracle, and trigger-bit mutation in `T-P2A`; rollback: set leaf trigger to always-run.
- **`P2-A2` batch SSA/clamp/analysis bug:** Caught by `--verify-ir`, crossing-exit/shared-`hb`/`2400`-crossing/hit-cap tests and snapshot length assertions in `T-P2A`; rollback: batch cap `1`.
- **`P2-A3` unmet precondition:** Caught by deferred-boundary precondition checker; rollback: pin `T3` at that boundary.
- **`P2-B` stale `air-fnctx` / missed `B3` key / Stage-0 overflow:** Caught by `fpin` equality, `xa-air-fnctx-verify`, `[AIR-FN-IMMUTABLE]`, literal ban, Class X `cmp`, and cold `make bootstrap`; rollback: drop keep-cfg sites, return legacy string from `xa-air-dp-key`, or keep map fallback.
- **`P2-C2` unsound or slower `-O1`:** Caught by final-allocation inspector, split fallback-dispatch and GC-safety-oracle mutants (x86-64 and AArch64), `--gc-size 65536`, and `P2-I9` A/B; rollback: one admission predicate in `src/xa_be_x64_o1prof.aln`.
- **`P2-D1`/`D2`/`D3` missed consumer or bad inlining:** Caught by 3-channel audit (`[AIR-OP-STR]`), corpus byte identity, error/backtrace parity, negative-index (`K = -2`) and subtag `120`/`152` tests; rollback: revert per batch or remove `D3`.
- **`P2-E1`/`E3` fixed-point drift or lost `wproof` boundary:** Caught by round-by-round equality and peer-claim test in `T-P2E`; rollback: drop dirty set/fusion or revert `l-fn-pre-tier`.
- **`P2-F3`/`F4` lazy-index drift or output clobber:** Caught by header SHA-256, `lazy-unreached-alt`, retry/post-check faults, alias preflight, ordinary-failure vs external-interference fault injection, and pre-barrier kill tests in `T-P2F`; rollback: revert to `xa-comp-tmpl-index-fast` or remove `--batch`.

---

## 6. Verification, Differential Testing, and Acceptance Gates

Every lane runs `T-P2X` plus its lane suite (fail-closed; missing tools emit `[SKIP]` -> `PASSED-WITH-SKIPS`):

- **`T-P2A` (`large_o2_p2a_cleanup_test.aln`):** Per-leaf identity oracle & trigger-bit mutation (`F` bits `< 60`); `A2` shared-`hb` single clamp, crossing-exit refusal, `hb_i == b0_j` refusal, mid-batch `2400`-crossing stop, `8`/`6` hit caps, sweep-vs-sort equivalence, snapshot-read assertion, `--verify-ir` + `alien-air-eval` parity; `A3` precondition checker, dirty-mask termination, cleanup-count non-increase.
- **`T-P2B` (`large_o2_p2b_fnctx_test.aln`):** Exact equality for `'pri` /`'cfg-rpo`/`'rpo-it` (incl. `nb = 32768` vs `32769` `h.catch.enter` boundary); keep-cfg fault injection (terminator, rename, handler bit, `h.catch.enter` ); prune `h.case` parity; `1` /`4`/`8`-worker `ctx = nil` enforcement (`[AIR-FN-TASK-CTX]`); `xa-air-dp-key` canonical/non-canonical/injectivity tests; Stage-0 `256` -cap boundary tables; Class X `cmp` +
  `ALIEN_GC_STATS=1`.
- **`T-P2C` (`o1_p2c_backend_profile_test.aln`):** `C1`/`C3` x86-64 + AArch64 (`qemu-aarch64`) byte identity & Stage-0 `>256` labels; x86-64 lean-accept and full-fallback fixtures + split fallback-dispatch mutant and GC-safety-oracle mutant (`--gc-size 65536`); cold-exit marker separation; Wave 4b AArch64 lean-accept, fallback, admission mutant, and pre-RA GC-safety-oracle mutant; `-O1` runtime/size/backtrace A/B.
- **`T-P2D` (`p2d_ops_accessor_test.aln`):** `D1` dual-path parity, 0 list-constructor/shape-predicate count, ABI classification (`raw-mv-p`/`v2-p`), `alien-ir-verify --self-test`, `make test-tv-x86`; `D2` 3-channel audit, idempotent One-Reader codemod, vocabulary round-trip + concurrent 2-thread `pmap-vec` `eq` identity on native and Stage-0; `D3` guard hit/miss error-frame parity, typed-callee refusal, `K = -2` /`-1` & subtag `120`
  /`152` tests, `--emit-air-l` shape check.
- **`T-P2E` (`large_o2_p2e_ipa_fuse_test.aln`):** Predecessor index parity (incl. same-target `br`, `jump`, `switch`); `64`/`256`-param wide signatures; duplicate `ref:` roots; round-by-round fused/dirty equality (incl. `12`/`8`-round caps); gated post-RO byte identity; `E3` `wproof` peer-claim stripping.
- **`T-P2F` (`p2f_batch_frontend_test.aln`):**
  - Batch byte identity at `--jobs 1/4/8`; pre-dispatch allowlist and symlink-chain/hard-link alias rejections; `W = 0` / inherited `ALIEN_POOL_MAX_WORKERS` scheduler checks.
  - Ordinary child/driver fault injection preserving preflight `(dev, ino, size, mtime, sha256)` or absence; separate pre-barrier driver-kill assertion; external-interference detection (`output changed since preflight` / `output changed outside batch`, zero overwrites); barrier pre-batch import semantics.
  - `F2` diagnostic parity; `F3` full-vs-lazy path+ELF parity, `lazy-unreached-alt` settlement fixture, predicted-raw (`retry = 0`), unexpected-miss retry & `--verify-ir` fail-closed, post-check fault.
- **`T-P2X` (every landing):** `make assemble`, cold `make bootstrap`, `Stage-2 == Stage-3`, `NO_CACHE=1 make templates-check`, `build/alien-test --only 0`, `make -j 4 test-mt`, `make test-tv`, `make test-tv-x86`, `make verify-tv-validators`, `make verify-tv-x86`, `alien-ir-verify --self-test`, `make check-perf-guard`, `sync-doc-links.aln --check`, `make check-test-hygiene`, `STRICT_IP_HITS = 0`, and
  `check_pre_push.aln --require-ff --require-3-llm`.

---

## 7. Measurement Plan, Attribution Model, and Per-Sub-Lane Floors

### 7.1 Measurement Packet, Base, and What Wave 0 Must Supply

- Every landing records compiler/fixture SHA-256, pinned core, `>= 7` interleaved reps (median + IQR), CPU and wall time, and unstripped `perf` profile under exact Perf-Guard `stage2-task-spec` worker/cache controls (`ALIEN_POOL_MAX_WORKERS=1`, `taskset`).
- Wave 0 supplies: exclusive nesting-resolved attribution, ordered marginal ablations in landing order on **both** benchmarks, shadow/gate-off runs for `A1`/`C1`/`E2`, caller-family HAMT split restating `B3` before the half-floor cutoff, and `p2b_pmap_inventory.sexp`.
- Post-Wave-0 restatement rule: surviving floors become `min(provisional floor, 0.8 x measured ordered marginal)` (with `B3` restated first from touched caller families).

### 7.2 `-O2` `compile_awfy_all14` 1T Model (Provisional)

- Sample fractions of `S = 57.1B`: `L = 86.53%` (AIR-L), `N = 13.47%` (non-AIR-L).
- Count factor `f_c` (pess/central/opt % of `L`): `A1+A2` `5.02/8.37/12.49`, `A3` `5.46/6.82/8.19`, `E1` `2.22/3.05/3.89`, `E3` `0.56/0.83/1.11`, `E2` `0.88/1.26/1.13` -> total `14.13/20.34/26.80%` (`f_c = 0.859/0.797/0.732`; `ptw-mod-pass` excluded).
- Per-call factor `f_p` (% of `L`): `B3` `17.16/20.09/23.17` (broad-HAMT upper bound), `B1/B2` `2.16/2.88/3.60`, `D1` `0.65/1.08/1.58`, `D2` `0.84/1.43/2.16`, `D3` `2.60/3.60/4.74` -> `f_p = 0.766/0.709/0.648`.
- Non-AIR-L savings (`% of S`): `C1/C3` `0.81/1.52/2.42`, `D1/D2` `0.35/0.52/0.70`.
- Composites: pessimistic `69.2%` (`7.37 s`; `7.64 s` without `D3`/`E2`), central `60.3%` (`6.42 s`, target `<= 6.5 s`), optimistic `51.4%` (`5.47 s`, stretch `<= 5.6 s`); AIR-L ceiling `2.4-2.7 s`.

### 7.3 `stage2_self` Model (Non-Overlapping, Provisional, Savings in `B`)

- Disjoint bucket savings: AIR-L (`88.4B`) `19-30B` (`B1/B2` `4-7`, `B3` `10-15`, `D1` `1-2`, `D2` `1-2`, `D3` `3-4`); RA (`86.3B`) `10-30B` (`C1` `2-5`, `C2` `7-23`, `D3` `1-2`); MIR/emit/asm (`79.2B`) `18-31B` (`C1` `5-9`, `C2` `4-8`, `C3` `7-10`, `D2` `1`, `D3` `1-3`); Frontend (`54.1B`) `4-7B` (`F2`); Remainder (`56.9B`) `5-11B` (`D1/D2/D3/B3`).
- Totals: `56-109B` (`255.9B-308.9B`, central `282.4B`; `330.9B` low end if `C2`/`D3`/`F2` drop).

### 7.4 8T Batch Row: Makespan Discussion (Not a Bound)

- `ALIEN_POOL_MAX_WORKERS=k` runs up to `k` threads (`k - 1` workers + caller), so `sum(k_i) <= J = 8` bounds total active threads.
- Havlak (`29.4%` of AWFY insns) receives `k = 3` (or `2`) threads; at `p = 0.75`, Havlak's critical path alone is `14.7%-18.4%` of 1T time (`~0.83-0.94 s` at stretch/central 1T), so `>= 85%` reduction (`<= 15%`) and `<= 1.0 s` remain non-binding empirical targets until Wave 0 measures `p` and Wave 4a records `k_i`.

### 7.5 Per-Sub-Lane Floors, Allowances, and Closed Aggregate Gates

- Each link `k` is rebased directly onto `B_{k-1}` (isolating upstream drift `d_U`, summed into `D`), with marginal `m_k = (M(B_{k-1}) - M(B_k)) / M(B_0)` over the single common denominator `M(B_0)` so `sum(m_k) = (M(B_0) - M(B_n)) / M(B_0)` telescopes exactly.
- Byte-identical links (e.g., `F4` on 1T AWFY and `stage2_self`, where binaries and transitive `--lib-dir` inputs are SHA-256 identical) score exactly `0`; other non-positive links include noise tolerance `t = 0.1%` (`a = a_budget - t`).
- **Provisional AWFY 1T bounds (`%` of `M(B_0)`):** `A1` `1.3`, `A2` `1.9`, `A3` `3.6`, `B1/B2` `1.6`, `B3` `12.7` (restated in Wave 0), `C1` `0.4`, `C3` `0.3`, `C2` `-0.6`, `D1` `0.6`, `D2` `0.8`, `D3` `1.9`, `E1` `1.4`, `E2` `0.5`, `E3` `0.3`, `F3` `0.5`, `F2` `-0.1`, `F4` `0`. All surviving: `27.1%` (`<= 72.9%` of `M(B_0)`).
- **Provisional `stage2_self` bounds (`B` insns on `364.88B` base):** `B1/B2` `4`, `B3` `11` (restated), `C1` `7`, `C2` `11`, `C3` `7`, `D1` `2`, `D2` `3`, `D3` `7`, `F2` `4`; `P2-I9` source-growth allowances `-0.55B` each for `A1/A2/A3/E1/E2/E3/F3` (`-3.83B` total); `F4` `0`. All surviving: `52.17B` (`<= 312.7B`); without `C2`/`D3`/`F2`: `30.17B` (`<= 334.7B`).
- **`F4` 8T gate:** Binding matched 8T control (`--batch --jobs 8 <=` faster `xargs -P 8` control); post-measurement product floor derived as `min(85%, 1 - 1.25 x P)`.

---

## 8. Wave Plan and Deferrals

- **Wave 0 (spikes, unmerged + landed `P2-I2` gate):** Post-Phase-1 re-profile, exclusive attribution, `B3` caller-family HAMT split, shadow gates (`A1`, `C1`, `C2`, `D3`, `E2`, `F2`, `F3`), Havlak `p`, `p2b_pmap_inventory.sexp`; land `P2-I2` completeness in `verify-cli-budget-raises`.
- **Wave 1 (Class X, mechanical):** `D1`, `D2` steps 1-2, `C1`, `C3`, `B1` core.
- **Wave 2 (Class X, algorithmic):** `B2`, `B3` keys, `B3` tables, `A1`, `E1`, `E2`, `F2`, `D2` step 3.
- **Wave 3 (Class S, ratcheted):** `A2`, `A3`, `E3`, `C2`, `D3`.
- **Wave 4a:** `F4` batch driver, `F3` lazy shard headers, downward ratchets, doc sync (`docs/internals.md`, `docs/cli-and-tooling.md`, `docs/benchmarks.md`).
- **Wave 4b (separate review):** AArch64 `C1`/`C2`/`C3` parity; `F4` persistent `--batch-worker` over `compile-opts`.
- **Deferred to Phase 3:** Non-AIR-L `-O2` backend & fixed-startup lane needed to close toward Rattle 1T (`697.10 ms`).
- **Dropped permanently:** Per-pass macro-expansion memo (v2 `F1`).

---

## 9. Non-Goals

- No change to `-O2` pass semantics or inlining policy (`P2-I1`).
- No prebuilt stdlib objects/cache (stays Phase 1 Lane C) and no macro-expansion memo.
- No integer SSA names in IR text (`valtbl` and operands remain string-keyed).
- No new language feature (`--batch` is CLI-only; `--caps` remains static program capability isolation).
- No benchmark-specific tables/heuristics, no user-binary/runtime/compile-time/`*_non_aln` budget raises, no new non-`.aln` code, and no Stage-0 VM hook beyond Phase 1.

---

## 10. Design Review Record

Converged through 6 independent 3-way adversarial review rounds (`gemini-4-neon`, `claude-opus-5-5`, `gpt-6.2-sol`) from v1 (`c37a4da1a5`) to approved final v6 (`9625e0bb64`, base `9638ddcd0a`): unanimous `APPROVE (0C/0H/0M)`, with Round-6 non-blocking clarifications (`R6-S01`, `R6-S02`) folded into Sections 3.6 and 6.

---

## 11. Round-1 Review Disposition Summary (Updated for Round 2)

All 39 Round-1 findings (`P2-N-1..13`, `P2-O-1..26`) were resolved and folded into the normative specification (Sections 1-8), including items refined in Rounds 2-6 (`P2-I10` R1 legalization, `A2` snapshot/crossing-exit rules, `B1/B2` `fpin`, `D1/D2` 3-channel audit, `D3` unguarded leaves, `E` attribution, `F1` removal, `F3` live loader, and `F4` driver-owned staging).

---

## 12. Round-2 Review Disposition (All 28 Findings)

All 28 Round-2 findings (`P2-N-14..19`, `P2-O-27..35`, `R2-S01..13`) were resolved in v3 (with Round 3-5 refinements applied in place across Sections 1-7), including dropping `F1`, correcting the `A2` dominator lemma, switching `B2` to exact `fpin` sequences, moving `F3` to `xa-comp-tmpl-index-fast`, and closing the per-sub-lane surviving-floor gates.

---

## 13. Round-3 Review Disposition (All 14 Findings)

All 14 Round-3 findings (`P2-O-36..39`, `R3-S01..10` ) were resolved in v4 and folded into Sections 2, 3, 6, and 7: driver-owned `F4` publication barrier and symlink-chain alias preflight, `D2` full vocabulary round-trip, `D3` nonnegative-index/subtag-104 restriction, `P2-I2` fail-closed row check, split `C2` mutants, self-contained `F3` shard headers, `E1` param/arg indexing, `B3` caller-family restatement, and closed two-benchmark
gate bounds.

---

## 14. Round-4 Review Disposition (All 9 Items)

All 9 Round-4 items (`P2-O-40..42`, `R3-S02`, `R4-S01..04`) were resolved in v5 across Sections 1.1, 3.1, 3.4, 3.6, 6, and 7: `sys-rename-noreplace` for absent outputs, common-denominator telescoping with upstream drift `D` and noise tolerance `t`, non-binding empirical 8T product targets, `A2` sweep selection without sort, and native-only multi-thread `pmap-vec` identity check.

---

## 15. Round-5 Review Disposition (All 6 Items)

All 6 Round-5 items (`R4-S02`, `R5-S01..03`, `P2-O-43`, `P2-O-44`) were resolved in v6 across Sections 1.1, 3.4, 3.6, 6, and 7: unified header-driven `xa-air-m4b-tmpl-select-with-hdrs` with `lazy-unreached-alt` settlement, zero-drift gate labeling, split ordinary-failure vs external-interference `T-P2F` assertions, 2-thread `T-P2D` callback rendezvous, and transitive `--lib-dir` AWFY input closure.
