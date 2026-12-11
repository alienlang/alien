# AlienPic Full-Stack Wasm Playground (Zero-Server Web IDE)

**Live Demo:** [https://alienlang.github.io/alien/playground/](https://alienlang.github.io/alien/playground/) · **Architecture & Security Specs:** [`docs/ALIEN-OS-PLAYGROUND-DESIGN.md`](../../../docs/ALIEN-OS-PLAYGROUND-DESIGN.md) · [`docs/ALIENPIC-PLAYGROUND-DESIGN.md`](../../../docs/ALIENPIC-PLAYGROUND-DESIGN.md) · **Benchmarks:** [`bench/playground/results.json`](../../../bench/playground/results.json)

A 100% client-side, static-hostable developer workbench running the **entire Alien stack as a 10-domain application suite on top of AlienOS** in WebAssembly (**7 zero-import Wasm32 binaries, `1.73 MiB` gz9 combined**, verified live in real **iPhone 17 Pro / iOS 27.0 Mobile Safari** and Apple WebKit at `390x844` mobile & `1280x860` desktop with 0 console errors, 0 CSP/Trusted Types violations, 0 horizontal overflow, and 0 HTTP 404s):

0. **AlienOS Microkernel (`alien_os.wasm` from `examples/alien_os/os_wasm_live.aln` + `lib/os*.aln`, `387.0 KiB` raw / `141.1 KiB` gz9, 0 imports)**: Stateful capability-gated microkernel (`os_k_boot` / `os_k_exec` / `os_k_read` ABI; never caller-forged `os_step_json`) governing all 10 isolated domains (`kernel`, `init`, `vfs`, `workbench`, `shell`, `aliendb`, `aliendw`, `alienml`, `alienai`, `alienpic-ui`), 9 independent-epoch objects, canonical CAS VFS with immutable `/etc` & `/data/packs`, 2-phase transferable linear IPC (`ERR_MOVED` tombstones), one-shot scoped AI Confirm capabilities (`CAP_FLAG_ONESHOT`), serialized domain crash & supervisor respawn, fail-closed Wasm trap recovery preserving sticky `framed_ro` across reboots, and a zero-`innerHTML` `alien-os>` Terminal + 5-tab Kernel Inspector (`Playground | Split | AlienOS` workspace switcher).

1. **Web (`alien_touch_vm_dev.wasm` + `alien_touch_compiler.wasm` + `alienpic_backend.wasm`, consolidated `alien_touch_web.mjs` + `playground_live_host.mjs`)**: Live-editable `alienpic.aln` compiled in-browser to AMBC v1 (`16.0 ms` Node / `17.5 ms` Bun) with state-preserving `am_wasm_hot_reload`, paired with live-editable `backend.aln` running pure AlienWeb (`web.router`, `web.html` SafeHtml SSR into Trusted-Types-guarded `sandbox=""` iframe, `web.auth` HS256 JWT + CSRF, `web.upload` RFC 7578 multipart, `web.sse`).
2. **DB (AlienDB OLTP in `alienpic_backend.wasm`, `887.9 KiB` raw / `329.0 KiB` gz9)**: Real `db.store` MVCC tables + `db.aql` AlienQL engine (`2.0 ms` query median) + `db.sql_render` export-only SQL renderer + `db.graph` AlienGraph + `db.wal` ADBM/ADBC/ADBW WAL persisted in IndexedDB, with an interactive OLTP AlienQL console (`console.aql`); zero SQL execution, SQL strictly for export rendering.
3. **Warehouse (`alienpic_warehouse.wasm` in `playground_wh_worker.mjs`, `1.74 MiB` raw / `622.1 KiB` gz9)**: Real columnar **AlienDW** (`dw.aql`, `dw.aql_exec_vec`, `dw.sql_render`, canonical `ALNDW1` DEFLATE packs) supporting full AlienQL (`query`, `with` CTEs, `:having`, `:window`, `:distinct`, `union`/`union-all`/`intersect`/`except`) with pre-execution AlienQL S-expr + `DwPlan` safety guards, export-only DuckDB/PostgreSQL/SQLite SQL rendering, starter 2,200-row + downloadable 50,200-row SHA-256-verified packs (`122.6 ms` 40K funnel median), local `.alndw` import (`TrustUntrusted`), live OLTP-to-Warehouse delta capture with durable `resetEpoch` fencing, 5 s query watchdog + automatic respawn recovery, and live SVG conversion funnel chart.
4. **ML (`alienpic_ml.wasm` in `playground_ml_worker.mjs` + `alienpic_llm.wasm` in `playground_llm_worker.mjs`)**:
   - **Pretrained RecSys (`recsys_pretrained.alnm`, `655.4 KiB` raw / `243.7 KiB` gz9 Wasm)**: Pure-Alien `DCNv2` engagement ranker + 2-head Virality/Save MLP trained on time-ordered, 24h-embargoed Warehouse exposures, beating explicit heuristic baselines on an offline sealed test split.
   - **Live Browser Training & Online Re-Ranking**: Edit `model.aln` (`dcnv2` / `mlp` / `linear`, hidden dims, LR, optimizer, feature mask), run live `ml.autograd` AdamW steps (`93.7 ms` per 48-row DCNv2 batch) with real-time SVG Loss/AUC plots, export/import `.alnm` weights, and toggle real-time feed re-ranking (`Off` / `Engagement` / `Virality`) in AlienPic.
   - **AlienAI Agentic Mini-GPT (On-Demand, Unloadable, `576.0 KiB` raw / `213.6 KiB` gz9 Wasm)**: Optional 153 KiB INT8 (`q8_row`) 2-layer Pre-Norm RMSNorm + NeoX RoPE + SwiGLU Transformer (`alienpic_agent_llm_q8.alnm`) with KV-cached Wasm decode (`19.8 tok/s` Node / `32.4 tok/s` Bun; `< 1e-4` parity vs `ml.nn/minigpt-forward`), auto-running read-only tools and requiring single-use full-argument **Confirm** cards for mutating actions.

## Security & Hardening

- **Profile B + Trusted Types CSP**: `default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self'; trusted-types alien-pg-worker alien-pg-ssr; require-trusted-types-for 'script'`, zero inline JS/CSS, zero `innerHTML`/`outerHTML`/`insertAdjacentHTML`, zero COOP/COEP headers required.
- **Uniform Wasm32 Host Runtime (`playground_wasm_rt.mjs`)**: Every Wasm host bridge (`compiler`, `backend`, `warehouse`, `ml`, `llm`, `os`) enforces unsigned in-bounds non-overlapping pointer validation on every `alien_wasm_alloc` return, bounded resize caps, fail-closed trap/OOM recycling (`WebAssembly.Module` cache), and allowlisted Trusted Types Worker/SSR policies.
- **Fail-Closed Post-Build Wasm32 Gate (`build_playground.aln`)**: Requires local `build/alien` (no stale `PATH` fallback) and validates every emitted `.wasm` binary for magic/version, canonical section ordering, 0 host imports, stripped `producers`/`sourceMappingURL` across all 7 binaries (and stripped `name` section across all 6 Alien-compiled binaries), required exports (and forbidden legacy `os_step_json`/`os_boot_json`), and 0 host/compiler provenance substrings.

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

## Verify End-to-End (16 Test Groups) & Reproducible Benchmarks

```sh
# 16-group E2E suite (passes on both Node.js v24 and Bun 1.3.11)
node tests/web/alienpic_playground_e2e_test.mjs dist/alienpic-playground
bun tests/web/alienpic_playground_e2e_test.mjs dist/alienpic-playground

# Reproducible size, memory, and latency benchmark suite
node bench/playground/run_bench.mjs dist/alienpic-playground --out bench/playground/results.json
```
