# AlienDB Mobile Interactive Web Playground

Zero-dependency, strict offline-CSP browser playground running live **AlienDB Mobile** in WebAssembly
(`profile_full.wasm` + `playground_core.wasm` + lazy-loaded `profile_seal.wasm`, all zero-import and SHA-256 verified
with `web_codec.wasm` in a 13-file bundle) with Web Worker + OPFS SyncAccessHandle persistence and automatic in-memory
fallback when OPFS is unavailable.

`playground_core.wasm` (`~80 KiB` `gzip -9`, compiled on demand with `-Os --wasm-strip --wasm-no-eh --wasm-compact` from
`playground_core_wasm.aln` plus its pure sibling modules, never checked in) trades a small cold transfer footprint to
run all pure playground logic in compiled Pure-Alien Wasm32 rather than JS:

- **`pg_data.aln`:** deterministic catalog corpus write ops, replica seed ops, and table schemas as JSON whose BigInt
  fields are exact `{"$bi": "<digits>"}` objects revived by the bridge, parity-lane PK recovery, sync round budgets and
  outcome codes, and the worst-case `O(N)` BFPRT median.
- **`pg_layout.aln`:** the full panel layout, preset query chips, and mode buttons, with every interactive control
  carrying the action id (`p1:wasm`, `mode:vector`, `add:A`, `seal`, ...) that the bridge dispatches.
- **`pg_view.aln`:** every live UI patch (text, classes, enabled state, busy labels, result, note, and SVG footprint-bar
  render trees) through one `pg_view_json` export.
- **`pg_fmt.aln`:** JS-parity byte, latency, `toFixed(3)`, and locale formatters, manifest validation, and the render
  node serializers.
- **`pg_step.aln`:** resumable controller step machines (OPFS-first boot with in-memory fallback, catalog seeding,
  replica bootstrap and PK-lane recovery, cursor scans, corpus scaling, bounded sync passes, BM25 / HNSW / hybrid RRF
  search with row hydration, note writes, the sealed-store open, the tamper verdict, and the bench with BFPRT medians).
  Each `pg_step_json` call maps `{p, s, r}` to exactly `{s, op}` (a state delta plus one SDK op) or exactly `{done}`;
  state stays `O(1)` (bridge work `O(k)` per search): rows, sync wires, embeddings, latency samples, and search hits
  live in the bridge's per-run register. BigInt cursors, PKs, and clocks must lie in the signed i61 range
  `[-2^60, 2^60 - 1]` (anything else fails closed), and an exhausted note lane is reported instead of wrapping.
- **`pg_act.aln`:** every UI action id as a token script (busy labels, controller calls, result patches, replica
  refreshes, and the online auto-sync); any failed op runs only the cleanup tokens (restoring exactly the buttons that
  action marked busy) before the bridge rethrows the original error.
- **`playground_core_wasm.aln`:** the C-ABI layer (core ABI v4, checked via `pg_version` at instantiation) for
  linear-memory work: 32-dim embeddings of inputs up to the bridge's 16 MiB span cap, ADMC framing, hex previews,
  zero-copy text validation, and the `pg_view_json` / `pg_step_json` entry points.

Decrypted seal readback and the seal secret are handled by JS and never enter the core, and replica note lists render in
bounded 100-note view chunks. `index.html` is a thin CSP shell with mount slots, and `playground_app.mjs` only moves
bytes across a bounds-checked bridge (disjoint input/output spans, temporary spans up to 16 MiB), runs each core step op
as one thin SDK / DOM call (synchronous ops resume in the same turn, and any step that is not exactly `{s, op}` or
`{done}` fails closed), and applies patches through one fail-closed `buildTree` (per-namespace HTML and SVG tag
allowlists, per-tag attribute allowlists, no `on*`, `style`, `srcdoc`, or `javascript:` / `vbscript:` / `data:` values,
and text never parsed as HTML). `tests/db_mobile/playground/playground_{core,ctrl}_suite.aln` check the pure modules natively,
driving every step machine and action script with scripted op results.

## Live Panels

- **Header & Telemetry Strip:** Displays `profile_full.wasm` raw and `gzip -9` footprint, active storage mode
  (`OPFS SyncAccessHandle` or `In-Memory Fallback`), indexed document count, last query latency, and `ADME v1` seal
  status (`0 B` until toggled).
- **Panel 1 (Instant Keystroke BM25 Search):** Boots immediately with 1,000 indexed catalog documents, runs live
  `pref12` prefix + BM25 search on every keystroke, provides five one-tap mobile query chips (`al`, `wasm`, `sync`,
  `encrypt`, `vector`), and scales to 10,000 documents on one tap.
- **Panel 2 (HNSW Vector & Hybrid RRF Search):** Indexes 32-dim cosine semantic embeddings into a real HNSW sidecar
  (`OP-MAINTAIN` actions `20`, `21`, `23`) and compares **BM25 Only**, **Vector ANN (HNSW)**, and **Hybrid RRF (BM25 +
  Vector)** top-5 rankings with live latencies.
- **Panel 3 (Two-Replica Merkle-Tree Sync, `ADMC v1`):** Runs two live AlienDB Mobile replicas (`Replica A` and
  `Replica B`) side-by-side with offline edits, disjoint parity-lane PKs, full cursor-paginated convergence,
  non-destructive OPFS persistence across reloads (with a user-triggered Reset Data button), and one-tap bidirectional
  Merkle-tree CRDT reconciliation reporting exact wire bytes, rounds, and convergence latency.
- **Panel 4 (Opt-In `ADME v1` Ephemeral Encryption Demo):** Dynamically lazy-loads `profile_seal.wasm` only when
  enabled, generates ephemeral random 32-byte keys via `crypto.getRandomValues` inside a strictly in-memory demo
  database (keys wiped on OFF or teardown, never persisted), writes and reads authenticated records, displays
  `manifestGeneration` and a sealed `ADME` sync envelope hex preview, and includes a strict `auth-failed` bit-flip
  tamper rejection check.
- **Panel 5 (Wasm Footprint & Device Latency Scorecard):** Compares verified `gzip -9` Wasm32 profile sizes against
  `sql.js` (sourced from checked-in benchmark records in `playground_manifest.json`) and runs a live 20-iteration
  micro-benchmark directly on the active device CPU.

## Security & CSP Headers

`index.html` ships a strict offline `<meta http-equiv="Content-Security-Policy">`
(`default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self'; img-src 'self';`
`connect-src 'self'; worker-src 'self'; base-uri 'none'; form-action 'none'`).
Because browsers ignore `frame-ancestors` in `<meta>` tags and apply document `<meta>` policies only to the document,
configure `frame-ancestors 'none'` on the document response and a matching restrictive `Content-Security-Policy` on
`worker.mjs` as HTTP response headers whenever the static host supports custom headers.

## Build, Verify, and Run

```bash
# 1. Build and verify the offline CSP-clean /db-mobile/ Pages bundle
./build/alien-run --lib-dir lib examples/db_mobile/playground/publish_pages.aln --out-dir build/db-mobile-pages

# 2. Run the full wrapper: native core suites, bundle checks, the Pure-Alien instrumented step program (faulty cores,
#    fake-DOM UI) and the Pure-Alien E2E scenario program (integrity, bridge, C-ABI, OPFS, live panels, reopen, races,
#    Worker fallback), both run by the Node step runner
./build/alien-run --lib-dir lib tests/db_mobile/playground_pages_test.aln

# 3. Serve locally over HTTP (desktop or Mobile Safari on iOS Simulator)
python3 -m http.server 8080 --directory build/db-mobile-pages
```

Open `http://127.0.0.1:8080` in any modern desktop or mobile browser supporting WebAssembly tail calls.
