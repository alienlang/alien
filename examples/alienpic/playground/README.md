# AlienPic Full-Stack Wasm Playground (Zero-Server Web IDE)

**Live Demo:** [https://alienlang.github.io/alien/playground/](https://alienlang.github.io/alien/playground/) · **Architecture & Security Specs:** [`docs/ALIEN-OS-PLAYGROUND-DESIGN.md`](../../../docs/ALIEN-OS-PLAYGROUND-DESIGN.md) · [`docs/ALIENPIC-PLAYGROUND-DESIGN.md`](../../../docs/ALIENPIC-PLAYGROUND-DESIGN.md) · **Lean 4 Proofs:** [`bench/verify/playground/PlaygroundGuardProofs.lean`](../../../bench/verify/playground/PlaygroundGuardProofs.lean) · **Benchmarks:** [`bench/playground/results.json`](../../../bench/playground/results.json)

A 100% client-side, static-hostable developer workbench running the **entire Alien stack as a 10-domain application suite on top of AlienOS** in WebAssembly (**7 zero-import Wasm32 binaries, `1.38 MiB` gz9 combined**, compile-time verified with `--verify-ir --warn=non-exhaustive`, `535.3 KiB` gz9 eager cold boot with `3.31 MiB` initial linear RAM, zero-server `#pg1=`/`#pg1z=` shareable workspace permalinks, and verified live in real **iOS 27.0 Mobile Safari** and Apple WebKit at `390x844` mobile & `1280x860` desktop with 0 console errors, 0 CSP/Trusted Types violations, 0 horizontal overflow, and 0 HTTP 404s):

0. **AlienOS Microkernel (`alien_os.wasm` from `examples/alien_os/os_wasm_live.aln` + `lib/os*.aln`, `278.9 KiB` raw / `106.4 KiB` gz9, `1.0 MiB` init RAM, 0 imports)**: Stateful capability-gated microkernel (`os_k_boot` / `os_k_exec` / `os_k_read` ABI; never caller-forged `os_step_json`; `2.34 ms` Node / `1.94 ms` Bun 10-domain snapshot) governing all 10 isolated domains (`kernel`, `init`, `vfs`, `workbench`, `shell`, `aliendb`, `aliendw`, `alienml`, `alienai`, `alienpic-ui`), 9 independent-epoch objects, canonical CAS VFS with immutable `/etc` & `/data/packs`, 2-phase transferable linear IPC (`ERR_MOVED` tombstones), one-shot scoped AI Confirm capabilities (`CAP_FLAG_ONESHOT`), serialized domain crash & supervisor respawn, fail-closed Wasm trap recovery re-enforcing `opRevokedObjs` before re-latching sticky `framed_ro`, and a zero-`innerHTML` `alien-os>` Terminal + 5-tab Kernel Inspector (`Playground | Split | AlienOS` workspace switcher).

1. **Web (`alien_touch_vm_dev.wasm` + `alien_touch_compiler.wasm` + `alienpic_backend.wasm`, consolidated `alien_touch_web.mjs` + `playground_live_host.mjs` + `playground_share.mjs`)**: Live-editable `alienpic.aln` compiled in-browser to AMBC v1 (`10.3 ms` Node / `12.2 ms` Bun; `81.1 KiB` gz9 zero-`f64`/zero-`BigInt` compiler) with state-preserving `am_wasm_hot_reload`, paired with live-editable `backend.aln` running pure AlienWeb (`web.router`, `web.html` SafeHtml SSR into Trusted-Types-guarded `sandbox=""` iframe in `0.65 ms`, `web.auth` HS256 JWT + CSRF, `web.upload` RFC 7578 multipart, `web.sse`), plus one-click zero-server `#pg1=`/`#pg1z=` shareable workspace permalinks (`<= 16 KiB` zip-bomb-capped, read-only on load).
2. **DB (AlienDB OLTP in `alienpic_backend.wasm`, `519.8 KiB` raw / `192.5 KiB` gz9, `1.0 MiB` init RAM)**: Real `db.store` MVCC tables + `db.aql` AlienQL engine (`1.17 ms` Node / `1.39 ms` Bun query median) + `db.sql_render` export-only SQL renderer + `db.graph` AlienGraph + `db.wal` ADBM/ADBC/ADBW WAL persisted in IndexedDB, with an interactive OLTP AlienQL console (`console.aql`); zero SQL execution, SQL strictly for export rendering.
3. **Warehouse (`alienpic_warehouse.wasm` in `playground_wh_worker.mjs`, `1.76 MiB` raw / `576.2 KiB` gz9)**: Real columnar **AlienDW** (`dw.aql`, `dw.aql_exec_vec` with vectorized `HashStr2` 2-string grouping, join-agg column pruning & vectorized `:having`, `dw.format_core` NONE/DEFLATE core, `dw.sql_render`) supporting full AlienQL (`query`, `with` CTEs, `:having`, `:window`, `:distinct`, `union`/`union-all`/`intersect`/`except`) with Lean-proved pre-execution AlienQL S-expr + `DwPlan` safety guards, export-only DuckDB/PostgreSQL/SQLite SQL rendering, starter 2,200-row + downloadable 50,200-row SHA-256-verified packs (`10.0 ms` Node / `11.4 ms` Bun warm 40K funnel, `61.3 ms` / `63.8 ms` warm 40K star join [`123.5 ms` / `144.7 ms` cold], `10.5 ms` / `11.8 ms` warm 40K CTE + `:having` + Window [`74.6 ms` / `80.1 ms` cold]), local `.alndw` import (`TrustUntrusted`), live OLTP-to-Warehouse delta capture with durable `resetEpoch` fencing, 5 s query watchdog + automatic respawn recovery, and live SVG conversion funnel chart.
4. **ML (`alienpic_ml.wasm` in `playground_ml_worker.mjs` + `alienpic_llm.wasm` in `playground_llm_worker.mjs`)**:
   - **Pretrained RecSys (`recsys_pretrained.alnm`, `701.5 KiB` raw / `250.4 KiB` gz9 Wasm)**: Pure-Alien `DCNv2` engagement ranker + 2-head Virality/Save MLP trained on time-ordered, 24h-embargoed Warehouse exposures, beating explicit heuristic baselines on an offline sealed test split.
   - **Live Browser Training & Online Re-Ranking**: Edit `model.aln` (`dcnv2` / `mlp` / `linear`, hidden dims, LR, optimizer, feature mask), run live shared-memo `ml.autograd` AdamW steps (`16.7 ms` Node / `18.7 ms` Bun per 48-row DCNv2 batch) with real-time SVG Loss/AUC plots, export/import `.alnm` weights, and toggle real-time feed re-ranking (`Off` / `Engagement` / `Virality`) in AlienPic.
   - **AlienAI Agentic Mini-GPT (On-Demand, Unloadable, `409.8 KiB` raw / `151.3 KiB` gz9 Wasm)**: Optional 153 KiB INT8 (`q8_row`) 2-layer Pre-Norm RMSNorm + NeoX RoPE + SwiGLU Transformer (`alienpic_agent_llm_q8.alnm`) with flat-weight KV-cached Wasm decode (`598.8 tok/s` Node / `574.7 tok/s` Bun warm JSON-PDA [`6.7 ms` / `7.0 ms`]; cross-target `1.91e-6` Gate A parity vs native `ml.nn/minigpt-forward`), auto-running read-only tools and requiring single-use full-argument **Confirm** cards for mutating actions.

## Security, Formal Proofs & Hardening

- **Profile B + Trusted Types CSP**: `default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self'; trusted-types alien-pg-worker alien-pg-ssr; require-trusted-types-for 'script'`, zero inline JS/CSS, zero `innerHTML`/`outerHTML`/`insertAdjacentHTML`, zero COOP/COEP headers required.
- **Uniform Wasm32 Host Runtime (`playground_wasm_rt.mjs`)**: Every Wasm host bridge (`compiler`, `backend`, `warehouse`, `ml`, `llm`, `os`) enforces unsigned 32-bit in-bounds non-overlapping pointer validation (`ptr + len <= 0xffffffff`), bounded resize caps (`<= 16 MiB`), fail-closed trap/OOM recycling (`exp = null` before re-instantiation), and credential/protocol/directory-pinned Trusted Types Worker/SSR policies.
- **Compile-Time `--verify-ir` + Fail-Closed Post-Build Wasm32 Gate (`build_playground.aln`)**: Compiles all 6 Alien Wasm32 modules with `--verify-ir --warn=non-exhaustive` (hybrid Pareto: eager modules use `--wasm-compact --wasm-stack-size 512`; lazy compute workers use full-speed SIMD + `--wasm-stack-size 256`), requires local `build/alien`, and validates every emitted `.wasm` binary for magic/version, canonical Wasm 2.0 + EH section ordering, section-bounded LEB128, table/memory limits, 0 host imports, no Start section, unique typed exports, stripped `producers`/`sourceMappingURL`/debug/linking sections across all 7 binaries (and `name` across all 6 Alien binaries), and 0 host/compiler provenance substrings.
- **Machine-Checked Lean 4.36.0 Proofs (`bench/verify/playground/PlaygroundGuardProofs.lean`)**: 25 Init-only, zero-`sorry`, zero-custom-axiom theorems proving `wh_guard` resource bounds (rows, cols, no-Cartesian joins, CTEs, all-window quadratic work caps), AlienOS trap-recovery fail-closed invariants (sticky `framed_ro` trace monotonicity, `bootId` monotonicity, `opRevokedObjs` preservation, terminal `faulted` state on recovery failure), Wasm32 linear-memory no-wrap & byte-disjointness arithmetic, exact-byte `ffi-state` cache soundness & non-poisoning, `HashStr2` 2-string NULL-isolation injectivity, `PlanFilter` cardinality preservation, and `fe_sexpr` nesting depth caps.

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
node tests/web/alienpic_playground_e2e_test.mjs dist/alienpic-playground
bun tests/web/alienpic_playground_e2e_test.mjs dist/alienpic-playground

# 25 Init-only Lean 4.36.0 safety proofs (zero sorry, zero custom axioms)
lean bench/verify/playground/PlaygroundGuardProofs.lean

# Reproducible size, memory, and latency benchmark suite
node bench/playground/run_bench.mjs dist/alienpic-playground --out bench/playground/results.json
```
