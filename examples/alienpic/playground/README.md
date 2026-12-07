# AlienPic Full-Stack Wasm Playground (Zero-Server Web IDE)

**Live Demo:** [https://yariv.github.io/alien/playground/](https://yariv.github.io/alien/playground/) · **Architecture & Security Specs:** [`docs/ALIEN-OS-PLAYGROUND-DESIGN.md`](../../../docs/ALIEN-OS-PLAYGROUND-DESIGN.md) · [`docs/ALIENPIC-PLAYGROUND-DESIGN.md`](../../../docs/ALIENPIC-PLAYGROUND-DESIGN.md)

A 100% client-side, static-hostable developer workbench running the **entire Alien stack as a 10-domain application suite on top of AlienOS** in WebAssembly with **zero backend server**, styled with the official **Alien Cosmic Dark** and **Crisp Light** brand themes:

0. **AlienOS Microkernel (`alien_os.wasm` from `examples/alien_os/os_wasm_live.aln` + `lib/exp/os*.aln`, sub-500 KiB raw Wasm32)**: Stateful capability-gated microkernel (`os_k_boot` / `os_k_exec` / `os_k_read` ABI; never caller-forged `os_step_json`) governing all 10 isolated domains (`kernel`, `init`, `vfs`, `workbench`, `shell`, `aliendb`, `aliendw`, `alienml`, `alienai`, `alienpic-ui`), 9 independent-epoch objects, canonical CAS VFS with immutable `/etc` & `/data/packs`, 2-phase transferable linear IPC (`ERR_MOVED` tombstones), one-shot scoped AI Confirm capabilities (`CAP_FLAG_ONESHOT`), serialized domain crash & supervisor respawn, sticky `framed_ro` latch across reboots, and a zero-`innerHTML` `alien-os>` Terminal + 5-tab Kernel Inspector (`Playground | Split | AlienOS` workspace switcher).

1. **Web (`alien_touch_vm_dev.wasm` + `alien_touch_compiler.wasm` + `alienpic_backend.wasm`)**: Live-editable `alienpic.aln` compiled in-browser to AMBC v1 with state-preserving `am_wasm_hot_reload`, paired with live-editable `backend.aln` running pure AlienWeb (`exp.web.router`, `exp.web.html` SafeHtml SSR, `exp.web.auth` HS256 JWT + CSRF, `exp.web.upload` RFC 7578 multipart, `exp.web.sse`).
2. **DB (AlienDB OLTP in `alienpic_backend.wasm`)**: Real `exp.db.store` MVCC tables + `exp.db.aql` AlienQL engine + `exp.db.sql_render` export-only SQL renderer + `exp.db.graph` AlienGraph + `exp.db.wal` ADBM/ADBC/ADBW WAL persisted in IndexedDB, with an interactive OLTP AlienQL console (`console.aql`); zero SQL execution, SQL strictly for export rendering.
3. **Warehouse (`alienpic_warehouse.wasm` in `playground_wh_worker.mjs`)**: Real columnar **AlienDW Wave 9** (`exp.dw.aql`, `exp.dw.aql_exec_vec`, `exp.dw.sql_render`, canonical `ALNDW1` DEFLATE packs) supporting full AlienQL (`query`, `with` CTEs, `:having`, `:window`, `:distinct`, `union`/`union-all`/`intersect`/`except`) with pre-execution AlienQL S-expr + `DwPlan` safety guards, export-only DuckDB/PostgreSQL/SQLite SQL rendering, starter 2,200-row + downloadable 50,200-row SHA-256-verified packs, local `.alndw` import (`TrustUntrusted`), live OLTP-to-Warehouse delta capture with durable `resetEpoch` fencing, 5 s query watchdog + automatic respawn recovery, and live SVG conversion funnel chart.
4. **ML (`alienpic_ml.wasm` in `playground_ml_worker.mjs` + `alienpic_llm.wasm` in `playground_llm_worker.mjs`)**:
   - **Pretrained RecSys (`recsys_pretrained.alnm`)**: Pure-Alien `DCNv2` engagement ranker + 2-head Virality/Save MLP trained on time-ordered, 24h-embargoed Warehouse exposures, beating explicit heuristic baselines on an offline sealed test split.
   - **Live Browser Training & Online Re-Ranking**: Edit `model.aln` (`dcnv2` / `mlp` / `linear`, hidden dims, LR, optimizer, feature mask), run live `exp.ml.autograd` AdamW steps with real-time SVG Loss/AUC plots, export/import `.alnm` weights, and toggle real-time feed re-ranking (`Off` / `Engagement` / `Virality`) in AlienPic.
   - **AlienAI Agentic Mini-GPT (On-Demand, Unloadable)**: Optional 153 KiB INT8 (`q8_row`) 2-layer Pre-Norm RMSNorm + NeoX RoPE + SwiGLU Transformer (`alienpic_agent_llm_q8.alnm`) with KV-cached Wasm decode (`< 1e-4` parity vs `exp.ml.nn/minigpt-forward`), auto-running read-only tools and requiring single-use full-argument **Confirm** cards for mutating actions.

## Build the Static Playground Bundle

```sh
./build/alien-run --lib-dir lib examples/alienpic/playground/build_playground.aln \
  --out-dir dist/alienpic-playground
```

Pass `--retrain` to regenerate all canonical `ALNDW1` packs, offline sealed test pack, pretrained RecSys `ALNM1`, and quantized Mini-GPT `ALNM1` from scratch using pure Alien (`train_playground_models.aln`):

```sh
./build/alienpic/playground/build_playground.aln --retrain --out-dir dist/alienpic-playground
```

Serve `dist/alienpic-playground/` from any static host or GitHub Pages (strict Profile B CSP with `worker-src 'self'` and `'wasm-unsafe-eval'`, zero inline JS/CSS, zero `innerHTML`, zero COOP/COEP headers required):

```sh
python3 -m http.server --directory dist/alienpic-playground 8080
# Open http://127.0.0.1:8080/
```

## Verify End-to-End (15 Test Groups)

```sh
node tests/web/alienpic_playground_e2e_test.mjs dist/alienpic-playground
```
