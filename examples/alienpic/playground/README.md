# AlienPic Full-Stack Wasm Playground (Zero-Server Web IDE)

**Live Demo:** [https://alienlang.github.io/alien/playground/](https://alienlang.github.io/alien/playground/) · **Architecture & Security Specs:** [`docs/designs/os/alien-os-playground-design.md`](../../../docs/designs/os/alien-os-playground-design.md) · [`docs/designs/touch/alienpic-playground-design.md`](../../../docs/designs/touch/alienpic-playground-design.md) · **Lean 4 Proofs:** [`bench/verify/playground/PlaygroundGuardProofs.lean`](../../../bench/verify/playground/PlaygroundGuardProofs.lean) · **Benchmarks:** [`bench/playground/results.json`](../../../bench/playground/results.json)

A 100% client-side, static-hostable developer workbench running the **entire Alien stack as a 10-domain application suite on top of AlienOS** in WebAssembly (**7 zero-import, zero-custom-section Wasm32 binaries, `0.98 MiB` gz9 combined / `2.67 MiB` raw / `10.75 MiB` total init RAM**, compile-time verified with `--verify-ir --warn=non-exhaustive`, `515.9 KiB` gz9 eager cold boot with `3.31 MiB` initial linear RAM, zero-server `#pg1=`/`#pg1z=` shareable workspace permalinks, and verified live in real **iOS 27.0 Mobile Safari** and Apple WebKit at `390x844` mobile with 0 console errors, 0 CSP/Trusted Types violations, 0 horizontal overflow, live `#pg1=` Share link creation, and 42/42 HTTP 200):

0. **AlienOS Microkernel (`alien_os.wasm` from `examples/alien_os/os_wasm_live.aln` + `lib/os*.aln`, `269.6 KiB` raw / `101.6 KiB` gz9, `1.0 MiB` init RAM, 0 imports)**: Stateful capability-gated microkernel (`os_k_boot` / `os_k_exec` / `os_k_read` ABI; never caller-forged `os_step_json`; `2.42 ms` Node / `2.28 ms` Bun 10-domain snapshot) governing all 10 isolated domains (`kernel`, `init`, `vfs`, `workbench`, `shell`, `aliendb`, `aliendw`, `alienml`, `alienai`, `alienpic-ui`) with caller-domain capability gating (`alienai`, `alienpic-ui`, `workbench`), 9 independent-epoch objects, canonical CAS VFS with immutable `/etc` & `/data/packs`, 2-phase transferable linear IPC (`ERR_MOVED` tombstones), boot-bound one-shot scoped AI Confirm capabilities (`CAP_FLAG_ONESHOT`), serialized domain crash & supervisor respawn, fail-closed Wasm trap recovery re-enforcing both `opRevokedObjs` and `opRevokedSlots` before re-latching sticky `framed_ro`, and a zero-`innerHTML` `alien-os>` Terminal + 5-tab Kernel Inspector (`Playground | Split | AlienOS` workspace switcher).

1. **Web (`alien_touch_vm_dev.wasm` + `alien_touch_compiler.wasm` + `alienpic_backend.wasm`, consolidated `alien_touch_web.mjs` + `playground_live_host.mjs` + `playground_share.mjs`)**: Live-editable `alienpic.aln` compiled in-browser to AMBC v1 (`10.75 ms` Node / `13.27 ms` Bun; `76.5 KiB` gz9 zero-`f64`/zero-`BigInt` compiler) with state-preserving `am_wasm_hot_reload`, paired with live-editable `backend.aln` running pure AlienWeb (`web.router`, `web.html` SafeHtml SSR into Trusted-Types-guarded `sandbox=""` iframe in `0.62 ms` Node / `0.85 ms` Bun, `web.auth` HS256 JWT + CSRF, `web.upload` RFC 7578 multipart, `web.sse`), plus one-click zero-server `#pg1=`/`#pg1z=` shareable workspace permalinks (`<= 32 KiB` decoded zip-bomb-capped, baseline-relative, read-only on load).
2. **DB (AlienDB OLTP in `alienpic_backend.wasm`, `498.0 KiB` raw / `185.0 KiB` gz9, `1.0 MiB` init RAM)**: Real `db.store` MVCC tables + `db.aql` AlienQL engine (`1.12 ms` Node / `2.03 ms` Bun query median) + `db.sql_render` export-only SQL renderer + `db.graph` AlienGraph + `db.wal` ADBM/ADBC/ADBW WAL persisted in IndexedDB, with an interactive OLTP AlienQL console (`console.aql`); zero SQL execution, SQL strictly for export rendering.
3. **Warehouse (`alienpic_warehouse.wasm` in `playground_wh_worker.mjs`, `980.9 KiB` raw / `342.3 KiB` gz9, `1.00 MiB` init RAM)**: Real columnar **AlienDW** (`dw.aql` with balanced binary predicates, `dw.aql_exec_vec` with zero-materialization fused Star-Join + `HashStr2`, lazy `ChunkStrDict` Mode-2 dictionary pre-mapping, join-agg column pruning & vectorized `:having`, `dw.format_core` NONE/DEFLATE core, `dw.sql_render`) supporting full AlienQL (`query`, `with` CTEs, `:having`, `:window`, `:distinct`, `union`/`union-all`/`intersect`/`except`) with Lean-modeled pre-execution AlienQL S-expr (`<= 512` AST nodes) + `DwPlan` safety guards (`<= 4,096` dim rows & `<= 16 MiB` right-build memory cap), export-only DuckDB/PostgreSQL/SQLite SQL rendering, starter 2,200-row + downloadable 50,200-row SHA-256-verified packs (`7.56 ms` Node / `9.46 ms` Bun warm 40K funnel [`178.4 ms` / `223.7 ms` cold; `--wasm-compact` trades one-time cold DEFLATE decode latency for `-226 KiB` gz9 & `-4.5 MiB` init RAM], `9.59 ms` / `9.60 ms` warm 40K star join [`132.1 ms` / `165.2 ms` cold], `7.11 ms` / `10.79 ms` warm 40K CTE + `:having` + Window [`125.8 ms` / `148.9 ms` cold]), local `.alndw` import (`TrustUntrusted`), live OLTP-to-Warehouse delta capture with durable `resetEpoch` fencing, 5 s query watchdog + automatic respawn recovery, and live SVG conversion funnel chart.
4. **ML (`alienpic_ml.wasm` in `playground_ml_worker.mjs` + `alienpic_llm.wasm` in `playground_llm_worker.mjs`)**:
   - **Pretrained RecSys (`recsys_pretrained.alnm`, `261.9 KiB` raw / `107.8 KiB` gz9 Wasm, `1.00 MiB` init RAM)**: Pure-Alien flat `f32-vec` `DCNv2` engagement ranker + 2-head Virality/Save MLP trained on time-ordered, 24h-embargoed Warehouse exposures, achieving `0.841 / 0.685` Eng/Vir AUC on the in-browser validation split and `0.718 / 0.695` Eng/Vir AUC (vs `0.567 / 0.503` heuristic baselines) on the offline post-embargo sealed test split, cross-target verified against native x86-64 `ml.autograd` + `ml.recsys_models` + `ml.optim` via `native_oracle.aln --ml-parity` (Gate B including 3-step stateful AdamW: `sgd=2.98e-8`, `adamw=1.79e-7`).
   - **Live Browser Training & Online Re-Ranking**: Edit `model.aln` (`dcnv2` / `mlp` / `linear`, hidden dims, LR, optimizer, feature mask), run live staged flat `f32-vec` exact reverse-mode AD + stateful AdamW (`ALNO1` persisted moments)/SGD full-epoch training (`2.90 ms` Node / `4.38 ms` Bun per 48-row DCNv2 batch) with raw-logit ROC-AUC, exact `log1p` BCE, real-time SVG Loss/AUC plots, export/import `.alnm` weights, and toggle real-time feed re-ranking (`Off` / `Engagement` / `Virality`) in AlienPic.
   - **AlienAI Agentic Mini-GPT (On-Demand, Unloadable, `394.0 KiB` raw / `144.6 KiB` gz9 Wasm)**: Optional 153 KiB INT8 (`q8_row`) 2-layer Pre-Norm RMSNorm + NeoX RoPE + SwiGLU Transformer (`alienpic_agent_llm_q8.alnm`) with flat-weight KV-cached Wasm decode (`606.1 tok/s` Node / `511.5 tok/s` Bun warm JSON-PDA [`6.60 ms` / `7.82 ms`]; cross-target `1.91e-6` Gate A parity vs native `ml.nn/minigpt-forward`), auto-running read-only tools under `dom:alienai` and requiring boot-bound single-use full-argument **Confirm** cards for mutating actions.

## Security, Formal Proofs & Hardening

- **Profile B + Trusted Types CSP**: `default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self'; trusted-types alien-pg-worker alien-pg-ssr; require-trusted-types-for 'script'`, zero inline JS/CSS, zero `innerHTML`/`outerHTML`/`insertAdjacentHTML`, zero COOP/COEP headers required.
- **Uniform Wasm32 Host Runtime (`playground_wasm_rt.mjs`)**: Every Wasm host bridge (`compiler`, `backend`, `warehouse`, `ml`, `llm`, `os`) enforces unsigned 32-bit in-bounds non-overlapping pointer validation (`ptr + len <= 0xffffffff`), bounded resize caps (`<= 16 MiB`), fail-closed trap/OOM recycling (`exp = null` before re-instantiation), and credential/protocol/directory-pinned Trusted Types Worker/SSR policies.
- **Compile-Time `--verify-ir` + Fail-Closed Post-Build Wasm32 Gate (`build_playground.aln`)**: Compiles all 6 Alien Wasm32 modules with `--verify-ir --warn=non-exhaustive` (`compiler`/`backend`/`os` use `--wasm-compact --wasm-stack-size 512`; `warehouse`/`ml` use `--wasm-compact --wasm-stack-size 256`; `llm` uses full-speed SIMD + `--wasm-stack-size 256`), strips custom debug/`name` sections from `alien_touch_vm_dev.wasm`, requires local `build/alien`, and validates every emitted `.wasm` binary for magic/version, canonical Wasm 2.0 + EH section ordering, section-bounded LEB128, table/memory limits, 0 host imports, no Start section, unique typed exports, 0 custom sections across all 7 binaries, and 0 host/compiler provenance substrings.
- **Machine-Checked Lean 4.36.0 Proofs (`bench/verify/playground/PlaygroundGuardProofs.lean`)**: 34 Init-only, zero-`sorry`, zero-custom-axiom theorems proving `wh_guard` abstract model bounds (AST node cap `<= 512`, rows, cols, no-Cartesian joins with `<= 4,096` dim rows & `sr.rows * rightRowBytes <= 16 MiB`, CTEs, all-window quadratic work caps), AlienOS trap-recovery & explicit-reboot fail-closed invariants (sticky `framed_ro` trace monotonicity, `bootId` monotonicity, `opRevokedObjs` & `opRevokedSlots` preservation across trap recovery vs clean reset on explicit operator reboot, terminal `faulted` state on recovery or post-reboot snapshot failure), Wasm32 linear-memory no-wrap & byte-disjointness arithmetic, exact-byte `ffi-state` cache soundness & non-poisoning, `HashStr2` 2-string NULL-isolation injectivity, `PlanFilter` cardinality preservation, `fe_sexpr` nesting depth caps, fused Star-Join packed accumulator slot disjointness & bounds, lazy `ChunkStrDict` load-factor safety, flat `f32-vec` AD row-major injectivity, and custom-section stripping preservation.

## Build the Static Playground Bundle

```sh
./build/alien-run --lib-dir lib examples/alienpic/playground/build_playground.aln \
  --out-dir dist/alienpic-playground
```

Pass `--retrain` to regenerate all canonical `ALNDW1` packs, offline sealed test pack, pretrained RecSys `ALNM1`, and quantized Mini-GPT `ALNM1` from scratch using pure Alien (`train_playground_models.aln`):

```sh
./build/alien-run --lib-dir lib examples/alienpic/playground/build_playground.aln \
  --retrain --out-dir dist/alienpic-playground
```

Serve `dist/alienpic-playground/` from any static host or GitHub Pages:

```sh
python3 -m http.server --directory dist/alienpic-playground 8080
# Open http://127.0.0.1:8080/
```

## Verify End-to-End (17 Test Groups), Formal Proofs & Reproducible Benchmarks

```sh
# 17-group E2E suite (incl. 500-case deterministic PRNG fuzz, Native==Wasm32 differential oracle & #pg1 permalinks)
./build/alien-run --lib-dir lib tests/web/alienpic_playground_e2e_test.aln dist/alienpic-playground
NODE_BIN=$(which bun) ./build/alien-run --lib-dir lib tests/web/alienpic_playground_e2e_test.aln dist/alienpic-playground

# 34 Init-only Lean 4.36.0 safety proofs (zero sorry, zero custom axioms)
lean bench/verify/playground/PlaygroundGuardProofs.lean

# Reproducible size, memory, and latency benchmark suite
node bench/playground/run_bench.mjs dist/alienpic-playground --out bench/playground/results.json
```
