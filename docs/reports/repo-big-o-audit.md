# Alien Repo-Wide Big-O Complexity Audit

Point-in-time read-only AST complexity audit of `github.com/alienlang/alien` at commit `a6e83fc9edae8b57a9ce0904186ef87a07eb0a5f` (2026-12-23 UTC). Scope covers all 3,282 `.aln` files across `src/`, `lib/`, `tools/`, and `ext/` (excluding generated x86-64 runtime template shards) plus a C/C++ nested-loop scan across `ext/`. All 1,595 raw AST candidates were triaged directly in source to separate genuinely unbounded quadratic or super-linear bugs from constant-bounded (`n <= 16`) safe cases.

```text
EXECUTIVE SUMMARY
-----------------
- Confirmed actionable O(N^2) / super-linear bugs: 34 distinct issues/families
  * P0 (Critical hot-path / decode / compiler / graph O(N^2)-O(N^3)):  8
  * P1 (High algorithmic degradation on unbounded inputs)           : 21
  * P2 (Medium / offline tooling or smaller unbounded collections)  :  5
- Breakdown by Owning Domain:
  * Core -- src/ compiler, runtime, audio_rt, db, web/mvc : 17 (5 P0, 12 P1, 0 P2)
  * ML & GPU -- lib/ml/ inference, schedulers, quant/train:  7 (2 P0,  3 P1, 2 P2)
  * OS & XR -- lib/browser/, lib/os/                      :  4 (1 P0,  2 P1, 1 P2)
  * Quality / Tooling -- tools/, verify_mutants:  6 (0 P0,  4 P1, 2 P2)
  * Mobile -- lib/touch/, lib/db_mobile/, lib/ml_mobile/  :  0 confirmed bugs!
  * C/C++ ext/ nested-loop/strcat/memmove scan                       :  0 confirmed bugs!

================================================================================
SECTION 1: CORE -- src/ COMPILER, RUNTIME, AUDIO_RT, DB, NET, MVC
================================================================================

[CORE-01] [P0] src/xa_comp_mod_obj.aln:2208 (xa-obj-split-lines-loop) [FIXED]
  Trap Class : D (Quadratic char-by-char string concat inside loop + double manifest read)
  Code       : (xa-obj-split-lines-loop s (fx+ i 1) n (cat cur (sub s i (fx+ i 1))) acc)
  Bound      : Unbounded input file line length L (manifest / object source text)
  Complexity : O(L^2) time and allocation -> O(L)
  Status     : Fixed via segment-start slicing `(sub s seg i)` in `xa-obj-split-lines-loop`
               with public `xa-obj-split-lines` and single `(read-file man)` call.

[CORE-02] [P0] src/air/opt/xa_air_opt_lsr_b.aln:1471 (xa-air-r17ip-try-roots) [FIXED]
  Trap Class : C (Repeated whole-function rewrite/rebuild, edge scans, and root-fact scans)
  Code       : (xa-air-dbp-inst-tgts-blks blks 0 nb (map)) + per-root GFP + per-root rw-blks/rebuild
  Bound      : Unbounded root parameters P x blocks B x instructions I x edges E x facts F
  Complexity : O(P * (B + I + E) + F^2) -> O(B + I + E + F) across successful roots, rotated
               params, unsuccessful roots, unreachable pure cycles, distinct root facts, and R17-10
               single-source multi-call fact queries
  Status     : Fixed via one-pass O(B + I + E) unique-root/multi (`0`) label-propagation graph
               (`xa-air-r17ip-run`, height-2 lattice partitioning reachable candidates into disjoint
               per-root buckets while skipping unlabeled unreachable pure cycles and ignoring
               unlabeled unreachable predecessors), O(1) per-bucket root-fact HAMT index
               (`xa-air-r17ip-fact-set`), per-bucket local GFP worklist with `sm`-substituted facts,
               single merged `rw-blks` / `apply-subst-blks` / `rebuild-fn` at exit, and per-source
               cached fact-set / non-unique indexing (`xa-air-r17rp-v-cover`) in R17-10.

[CORE-03] [P0] lib/audio_rt/graph.aln:376 (reaches-back-p)
  Trap Class : B + E (Linear list-nth + linear member + list-append inside DFS)
  Code       : (reaches-back-p ns target (append (port-deps (gnode-inputs (nth cur ns)) nil) (cdr wl))
                 (cons cur seen))
  Bound      : Unbounded DSP audio graph vertices V and edges E (called per delay node
               from `cyclic-delay-ids` at line 380!)
  Complexity : O(V * (V + E)) per delay node -> O(V^3) total -> O(V + E)
  Fix Sketch : Index `ns` into a `(vec GNode)` for O(1) `(at ns-vec cur)`, replace
               `(member cur seen)` with a HAMT or `u8-vec` visited bitmap, and
               compute cyclic delay nodes in one O(V + E) Tarjan SCC pass.

[CORE-04] [P0] lib/audio_rt/sched.aln:1763 (push-blk-samples)
  Trap Class : A (Per-sample snoc list copy inside audio block step)
  Code       : (push-blk-samples (cdr bufs) (cdr vals) (cons (append (car bufs) (list (car vals))) acc))
  Bound      : Unbounded block size S (64..4096+ audio samples) x channels C
  Complexity : O(C * S^2) -> O(C * S)
  Fix Sketch : Accumulate samples reversed via O(1) `(cons (car vals) (car bufs))`
               and reverse each channel once at block boundary (or write directly
               into a fixed-size `vec` / `f32-vec`).

[CORE-05] [P0] lib/db/acr_dist_aql_alnr.aln:374 (kmerge)
  Trap Class : B + A (O(K) min-head + O(K) nth + O(K) pop-at list copy per output row)
  Code       : (kmerge (pop-at ls i nil) ks (fx- limit 1) (cons (car (nth i ls)) acc))
  Bound      : Unbounded output rows N x shard count K
  Complexity : O(N * K) -> O(N log K)
  Fix Sketch : Store shard cursors in a K-element binary min-heap backed by a mutable
               `vec`, popping the min head and sifting down its tail in O(log K).

[CORE-06] [P1] src/xa_comp_mod_obj.aln:1692 (xa-obj-sanitize-modname-loop)
  Trap Class : D (Char-by-char string concat)
  Code       : (xa-obj-sanitize-modname-loop s (fx+ i 1) n (cat acc (sub s i (fx+ i 1))))
  Bound      : Unbounded module/symbol path length L
  Complexity : O(L^2) -> O(L)
  Fix Sketch : Accumulate into a `strbuf` via `strbuf-push-byte!` / `strbuf-finish!`.

[CORE-07] [P1] src/comp/types/xa_comp_newtype.aln:1289 (xa-nt-strip-struct-pfx)
  Trap Class : D (Repeated suffix slicing + growing prefix concat)
  Code       : (xa-nt-strip-struct-pfx (sub s (+ i 7) (len s)) (cat acc (sub s 0 i)))
  Bound      : Unbounded nested generic type display string length N with K prefixes
  Complexity : O(K * N) / O(N^2) -> O(N)
  Fix Sketch : Pass start cursor `pos` to `(string-find s "struct:" pos)` and push
               slices `(sub s pos i)` into a `strbuf` (or reversed chunk list).

[CORE-08] [P1] src/air/opt/xa_air_opt_airl_c.aln:1360 (xa-air-opt-l-sl-tl-scan)
  Trap Class : A (Growing-prefix append across function blocks)
  Code       : (xa-append-fast app-acc (xa-append-fast cloned (list b-cont)))
  Bound      : Unbounded inlined tail-loop sites K x cloned blocks B
  Complexity : O(K * B) / O(B^2) -> O(B)
  Fix Sketch : Accumulate reversed via `(xa-rev-prepend cloned app-rev)` + `(cons b-cont ...)`
               and call `(reverse app-rev)` once at loop exit.

[CORE-09] [P1] src/air/opt/xa_air_opt_loop.aln:2235 (xa-air-opt-loop-unroll-all)
  Trap Class : A (Growing-prefix append across unrolled loop copies)
  Code       : (append acc (xa-air-opt-loop-unroll-copy (car cls) ...))
  Bound      : Unroll factor F x loop body blocks B
  Complexity : O(F^2 * B) -> O(F * B)
  Fix Sketch : Prepend reversed via `(xa-rev-prepend copy acc-rev)` and reverse once.

[CORE-10] [P1] src/xa_air_opt_vec_alias.aln:572 (xa-air-opt-cp-rw-blks)
  Trap Class : A (Growing-prefix append across all function blocks)
  Code       : (append wbs (nth 1 r2))
  Bound      : Unbounded function block count B
  Complexity : O(B^2) -> O(B)
  Fix Sketch : Accumulate `wbs-rev` via `xa-rev-prepend` and reverse once at base case.

[CORE-11] [P1] src/air/xa_air_ra.aln:1101-1102 (xa-air-ra-bridge-hcase-refs-insts)
  Trap Class : A (Growing-prefix append over block instructions)
  Code       : (xa-append-fast succs-acc (car refs)) / (xa-append-fast ec-acc (cdr refs))
  Bound      : Unbounded `h.case` instructions I in a block
  Complexity : O(I^2) -> O(I)
  Fix Sketch : Accumulate reversed via `xa-rev-prepend` and reverse once when `i >= n`.

[CORE-12] [P1] src/air/rt/xa_air_rt_expand.aln:396, 409 & src/air/rt/xa_air_rt.aln:232
  Functions  : xa-air-rt-s-flow-syms, xa-air-rt-s-value-syms, xa-air-rt-scan-mut-loop
  Trap Class : B (Linear `xa-air-rt-in-list-p` membership dedup inside AST walk)
  Code       : (if (or (null (car stk)) (xa-air-rt-in-list-p (car stk) acc)) acc (cons (car stk) acc))
  Bound      : Unbounded AST nodes & distinct variables V in Typed Alien-S / runtime fns
  Complexity : O(V^2) -> O(V)
  Fix Sketch : Carry an O(1) HAMT `seen-map` alongside `acc` and test `(has seen-map sym)`.

[CORE-13] [P1] src/be/xa_be_leaf_rw3.aln:2744 (xa-be-leaf-rw-r5a-classify)
  Trap Class : B (Linear `member` check over growing block list across all sites)
  Code       : (if (member bn (get acc 3)) acc (put acc 3 (cons bn (get acc 3))))
  Bound      : Unbounded sites S x cold blocks B in function
  Complexity : O(S * B) -> O(S)
  Fix Sketch : Store `acc[3]` as a HAMT set `(map)` and check `(has (get acc 3) bn)`.

[CORE-14] [P1] lib/audio_rt/cert_emit.aln:95 (append-uniq)
  Trap Class : A + B (Double O(N^2): linear `member` + snoc `append`)
  Code       : ((null (member (car ys) xs)) (append-uniq (append xs (list (car ys))) (cdr ys)))
  Bound      : Unbounded symbol/certificate variable lists xs, ys
  Complexity : O((|xs| + |ys|)^2) -> O(|xs| + |ys|)
  Fix Sketch : Seed a HAMT `seen` from `xs`, `cons` unseen elements from `ys` onto
               `add-rev`, then append `(reverse add-rev)` once.

[CORE-15] [P1] lib/audio_rt/layout.aln:199, 216, 222 (placed-violations / declared-placed / placed-declared)
  Trap Class : A (Snoc `append` inside diagnostic recursion)
  Code       : (append acc (list (cat "region '" (ir/region-name r) "' " v)))
  Bound      : Unbounded region count R
  Complexity : O(R^2) -> O(R)
  Fix Sketch : Accumulate via `(cons msg acc)` and `(reverse acc)` at base case.

[CORE-16] [P1] lib/acr_http.aln:1209 (reaper-drain) & lib/acr_h3_qpack.aln:1152 (enc-fields-dyn-loop)
  Trap Class : B (Linear `member` over drained actors) & A (Snoc `append` per dynamic header section)
  Code       : (if (member from acked) ...) / (put ua sid (append prev (list (make-qpacksecref ric min-abs))))
  Bound      : Unbounded HTTP worker actor count W; unbounded header sections per stream S
  Complexity : O(W^2) -> O(W) and O(S^2) -> O(S)
  Fix Sketch : Track `acked` in a HAMT `(has acked from)`; store `unacked[sid]` as
               reversed list or Okasaki head/tail queue.

[CORE-17] [P1] lib/mvc/live.aln:808, 812; lib/mvc/schema.aln:427; lib/mvc/admin.aln:664-665; lib/mvc/job.aln:537
  Functions  : camel, strip-under, add-uniq-syms, parse-clauses, pool-loop
  Trap Class : D (char-by-char `cat`), A+B (`member` + snoc `append`), E (snoc queue `past`)
  Bound      : Action name length L, schema column count C, admin clauses, restart timestamps
  Complexity : O(N^2) -> O(N)
  Fix Sketch : Use `strbuf` in `camel`/`strip-under`; HAMT + `cons`/`reverse` in
               `add-uniq-syms` and `parse-clauses`; Okasaki queue for `past` in `pool-loop`.

================================================================================
SECTION 2: ML & GPU -- lib/ml/ INFERENCE, SCHEDULERS, QUANT, TRAIN
================================================================================

[ML-01] [P0] lib/ml/serve_mods/infer_engine.aln:1206 (sample-batch-row!)
  Trap Class : A (Per-token full list copy in autoregressive LLM decode loop!)
  Code       : (gen2 (list-append (inferrequest-gen-ids req) (list tok)))
  Bound      : Unbounded generated sequence length T (e.g. 4,096 to 32,768 tokens per request!)
  Complexity : O(T^2) per request -> O(T)
  Fix Sketch : Store `gen-ids-rev` on `InferRequest` and prepend via O(1) `(cons tok ...)`
               reversing once at completion/readout, or switch `gen-ids` to `pvec` with
               O(1) amortized `(pvec-push ...)`.

[ML-02] [P0] lib/ml/models_mods/llama3_scheduler.aln:1749 (merge-toks)
  Trap Class : A (Per-step full list copy across every active batch sequence!)
  Code       : (merge-toks (cdr outs) (cdr toks) max-new stop (cons (append (car outs) (list (car toks))) acc))
  Bound      : Batch size B x generated tokens T (1,000+ decode steps)
  Complexity : O(B * T^2) -> O(B * T)
  Fix Sketch : Keep each sequence's output tokens reversed via O(1) `(cons (car toks) (car outs))`
               and reverse once when returning completed sequences (or use `pvec`).

[ML-03] [P1] lib/ml/models_mods/llama3_70b_spec.aln:239 (pad-to) & lib/ml/models_mods/llama3_70b_tp4.aln:153 (pad-zero)
  Trap Class : A + B (`length` + `nth-i64` + snoc `append` on every padding step)
  Code       : (if (fx>= (length xs) n) xs (pad-to (append xs (list (_cu/nth-i64 xs (fx- (length xs) 1)))) n))
  Bound      : Target chunk / batch pad length n
  Complexity : O(n^2) -> O(n)
  Fix Sketch : Compute `k = (length xs)` and `last-v` ONCE, build the `(n - k)` pad list
               in O(n - k) via `cons`, and execute ONE `(append xs pad-list)`.

[ML-04] [P1] lib/ml/train_mods/alien_quant.aln:1266, 1274 & lib/ml/train_mods/ep8_moe_train.aln:858, 877
  Functions  : splora-fwd-all!, splora-bwd-all!, run-fwd-layers!, run-bwd-layers!
  Trap Class : B (Dynamic O(L) linked-list `(nth i ls)` / `(nth l bounds)` inside layer loops)
  Code       : (splora-block-fwd! sess c (nth i ls) (nth i bounds) (nth (fx+ i 1) bounds) ...)
               (block-fwd! sess tr (car ls) (nth l (ep8trainer-bounds tr)) (nth (fx+ l 1) ...) ...)
  Bound      : Model layer depth L (80 to 128+ layers on Llama-70B / MoE, executed every step!)
  Complexity : O(L^2) per forward/backward pass -> O(L)
  Fix Sketch : Store `layers` and `bounds` as `(vec ...)` for O(1) `(at bounds l)` indexing,
               or walk `(cdr ls)` and `(cdr bounds)` in lockstep.

[ML-05] [P1] lib/ml/plan_mods/plan_sparse_batch.aln:150 (index-waves)
  Trap Class : A (Per-wave snoc append onto layer insertion bucket)
  Code       : (put ins-m li (append (map-get-or ins-m li nil) (list w)))
  Bound      : Unbounded sparse-batch embedding waves W
  Complexity : O(W^2) -> O(W)
  Fix Sketch : Prepend `(cons w (map-get-or ins-m li nil))` and reverse buckets once
               after indexing completes.

[ML-06] [P2] lib/ml/models_mods/tp4_awq_engine.aln:899 (collect-rrs)
  Trap Class : A + B (Linear `in-i64-list-p` + snoc `append`)
  Code       : (if (in-i64-list-p rr acc) acc (append acc (list rr)))
  Bound      : Bucket count B
  Complexity : O(B^2) -> O(B)
  Fix Sketch : Track seen values in HAMT, `cons` onto reversed accumulator, reverse once.

[ML-07] [P2] lib/ml/train_mods/alien_quant.aln:705, 977, 1019 (compress-layers-sp24!, awq-layers-loop!, w8a8-layers-loop!)
  Trap Class : B (Dynamic `(nth idx (aqcalibstats-attn cs))` across layers)
  Bound      : Model layer depth L (80..128)
  Complexity : O(L^2) -> O(L)
  Fix Sketch : Convert `aqcalibstats-attn` / `-mlp` to `(vec ...)` or traverse `(cdr ...)`.

================================================================================
SECTION 3: OS & XR -- lib/browser/, lib/os/
================================================================================

[OS-01] [P0] lib/browser/web_audio_dsp.aln:612 (kahn-relax / kahn-loop)
  Trap Class : E + B (Unindexed snoc queue `append` + O(V) full-graph rescan per node!)
  Code       : (kahn-relax (cdr ns) ...) scanning ALL nodes `ns` with `(member src-id (webaudionode-inputs nd))`
               AND enqueuing via `(q1 (if (fx= d1 0) (append q (list nid)) q))`!
  Bound      : Unbounded WebAudio AudioNode graph vertices V and edges E
  Complexity : O(V^2 + V * E) -> O(V + E)
  Fix Sketch : Pre-build adjacency map `adj: (map i64 (list i64))` in one O(V + E) pass,
               and replace list queue `q` with an Okasaki two-list queue `(front . back-rev)`
               so Kahn's topological sort runs in strict O(V + E).

[OS-02] [P1] lib/os/fs_mods/fs_net_sync.aln:440 (gc-caps-fixpoint) + 23 other `(len (map-keys m))` sites in lib/os/
  Files      : lib/os/fs_mods/fs_net_sync.aln:440 (inside fixpoint loop!),
               lib/os/fs_mods/fs_crypto.aln:100,854,1215,1784 (inside eviction loop!),
               lib/os/fs_mods/fs_crypto_aosk.aln:1599,
               lib/os/fs_mods/fs_desktop.aln:254,888 (inside inspect-spaces-loop!),
               lib/os/fs_mods/fs_service.aln:710, lib/os/fs_mods/fs_sync.aln:1313,
               lib/os/fs_mods/fs_sync_demo.aln:245,261,323,347,410,
               lib/os/hal_mods/hal_flash_ej.aln:257,294,763,1204,1461,1925,
               lib/os/net_proto_mods/net_quic_v1.aln:1807, lib/os/net_radio_mods/net_wwand.aln:391
  Trap Class : B (`(len (map-keys m))` / `(length (map-keys m))` materializes O(N) list!)
  Bound      : Unbounded CapTable / Space entries / flash segments N (x K fixpoint iters)
  Complexity : O(K * N) -> O(K) in loops; O(N) -> O(1) at all 24 call sites
  Fix Sketch : Mechanical 1-line replacement `(len (map-keys m))` -> `(map-len m)` across
               all 24 call sites in `lib/os/`.

[OS-03] [P1] lib/os/net_mods/net_loopback.aln:229, lib/os/net_mods/net_core_pipe.aln:1307, lib/os/input.aln:472
  Functions  : loopback-enqueue, tx-reserve, os-input-enqueue-ex
  Trap Class : E (Unindexed FIFO snoc queue `(append q (list ev))`)
  Code       : (append evs (list ev)) / (append cur-q (list tkt)) / (append qs (list ...))
  Bound      : Queue depth Q up to 256 events per burst in `net_loopback` and broker-capped TX
               queues in `net_core_pipe`
  Complexity : O(Q^2) per full queue burst -> O(Q)
  Fix Sketch : Represent queues as Okasaki `(front . back-rev)` two-list deques with O(1)
               amortized enqueue/dequeue (or ring buffer `vec`).

[OS-04] [P2] lib/os/fs_mods/fs_crypto_aosk.aln:1052 (os-fs-crypto-unwrap-all-slots)
  Trap Class : A (Snoc `append` per unwrapped slot)
  Code       : (append prev (list entry))
  Bound      : Key slots S per space
  Complexity : O(S^2) -> O(S)
  Fix Sketch : Prepend via `(cons entry prev)` and reverse per-space slot lists once at end.

================================================================================
SECTION 4: QUALITY / TOOLING -- tools/, lib/verify_mutants.aln
================================================================================

[TOOL-01] [P1] tools/lean/frontend/xa_lean_multi_value.aln:231 (xal-mv-fix) + 6 other `(len (map-keys m))` sites
  Files      : tools/lean/frontend/xa_lean_multi_value.aln:231 (inside greatest-fixpoint loop!),
               tools/alien_cli/xa_cli_verify.aln:1104,
               tools/ml/alien_serve.aln:211,
               tools/render/xa_render_core_traits.aln:149, 1439,
               tools/render/xa_render_cpp.aln:1769,
               lib/verify_mutants.aln:1606
  Trap Class : B (`(len (map-keys m))` inside fixpoint / tooling passes)
  Bound      : Unbounded Lean candidate sets & trait/mutant tables N
  Complexity : O(K * N) -> O(K) in `xal-mv-fix`; O(N) -> O(1) elsewhere
  Fix Sketch : Replace `(len (map-keys m))` with O(1) `(map-len m)`.

[TOOL-02] [P1] tools/lean/boxed/xa_lean_values.aln:868, 1223 & tools/lean/typed/xa_lean_typed.aln:623
  Functions  : xal-emit-map-lit, xal-fold-infix, xal-utd-arith-fold
  Trap Class : D (Quadratic recursive `cat` wrapping accumulator)
  Code       : (cat "(aMapPut " acc " " (car es) " " (cadr es) ")")
               (cat "(" acc " " op " " (car items) ")")
  Bound      : Unbounded map literals and n-ary arithmetic chains N
  Complexity : O(N^2) -> O(N)
  Fix Sketch : Emit prefix tokens and suffixes into a `strbuf` (`strbuf-push-str!`).

[TOOL-03] [P1] tools/render/xa_render_py_js_ts_rust_expr.aln:653,780; xa_render_kotlin.aln:430; xa_render_erl.aln:1329
  Functions  : xar-fold-cons-pair, xar-render-helper-fold, xar-kt-fold-cons, xar-erl-fold-bin
  Trap Class : D (Quadratic recursive `cat` wrapping accumulator)
  Bound      : Unbounded list literals / n-ary expressions N
  Complexity : O(N^2) -> O(N)
  Fix Sketch : Use `strbuf` to write opening prefixes, items, and closing parens in O(N).

[TOOL-04] [P1] tools/eval/xa_eval_t12.aln:1915, 1948 & tools/eval/xa_eval_t21.aln:681
  Functions  : xae-t12-ctr-full-parts, xae-t12-alias-parts, xae-t21-collect-occs
  Trap Class : A (Growing-prefix `append` inside recursive type/occurrence collectors)
  Bound      : Unbounded ADT/alias constructor parts and parameter occurrences N
  Complexity : O(N^2) -> O(N)
  Fix Sketch : Prepend reversed chunks via `rev-prepend` and call `reverse` once.

[TOOL-05] [P2] tools/scripts/os_lean_extract_core.aln:605, 722, 813 (gx-args, let-names, assigned)
  Trap Class : A + B (Growing-prefix `(append binds (at r 0))` + linear `(member ... acc)`)
  Bound      : Extracted function arguments and let-bindings N
  Complexity : O(N^2) -> O(N)
  Fix Sketch : Accumulate `binds` reversed (`rev-prepend` + `reverse`) and use HAMT `seen`.

[TOOL-06] [P2] tools/xa_run_tests.aln:1743 (xrt-tool-shard-files-loop)
  Trap Class : A (Growing-prefix `(append acc (xrt-list-matching-files ...))`)
  Bound      : Tool subdirectories D x matching shard files F
  Complexity : O(D * F) -> O(F)
  Fix Sketch : Prepend reversed file lists and reverse once at base case.

================================================================================
SECTION 5: AUDITED & FILTERED SAFE CASES (CONSTANT-BOUNDED / EARLY-EXIT)
================================================================================
The following high-scoring AST candidates were manually verified in source and
confirmed SAFE (NOT bugs):
- src/air/xa_air_lower_tvec.aln:479, 518 (xa-air-wproof-facts-union, -rels-union):
  Explicit hard bound `(fx>= (xa-list-len fs) 16)` keeps n <= 16.
- src/air/opt/xa_air_opt_airl_a_b.aln:1052, xa_air_opt_licm.aln:2634,
  xa_air_opt_loop_inv.aln:1664, xa_air_opt_lsr_b.aln:865,
  xa_air_opt_loop_vec_u8.aln:2627:
  Early-exit single-transform `try-hdrs`/`try-blks` inside small bounded round caps.
- src/be/xa_be_leaf_a64.aln:1635 & src/be/xa_be_leaf_frame.aln:2213:
  Distinct error-code set `errs` for one leaf signature (typically 1..4 codes).
- lib/browser/js_dom_v11.aln:284 (listener cap 16/64), js_dom_v13.aln:368
  (V13-MAX-TIMERS = 32), js_sched_v18.aln:343 (MutationObserver cap 16),
  js_dom_v14.aln:173 (base case only, non-recursive).
- lib/web/view.aln:257 (batch-steps): explicitly capped at <= 91 values per flush.
- lib/store/sqlite_record.aln:248 (fields-vec): compile-time macro for k in 1..8.
- lib/document_mods/html5_dom.aln:673 (merge-sort) & lib/query/sketch.aln:652 (list-sort):
  Genuine O(N log N) merge-sort implementations themselves (not sort-in-loop).
- lib/db/jsonb.aln:1214 (rebuild-path-frames): single-path bottom-up update
  bounded by JSON nesting depth, not an unbounded loop over all keys.
- lib/touch/, lib/db_mobile/, lib/media/, lib/ml_mobile/: all 19 AST candidates
  verified as O(1) field accessors (`engine-rebuild-fence-lsn`), single migration
  calls, or 1-shot base-case appends (0 confirmed O(N^2) bugs in Mobile!).
- ext/ml/rt_dist_oneshot.h:1573: single leading-space `memmove`, not in a loop.
```
