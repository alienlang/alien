# AlienDB Mobile Interactive Web Playground

Zero-dependency, strict offline-CSP browser playground running live **AlienDB Mobile** in WebAssembly (`profile_full.wasm` + lazy-loaded `profile_seal.wasm`) with Web Worker + OPFS SyncAccessHandle persistence and automatic in-memory fallback when OPFS is unavailable.

## Live Panels

- **Header & Telemetry Strip:** Displays `profile_full.wasm` raw and `gzip -9` footprint, active storage mode (`OPFS SyncAccessHandle` or `In-Memory Fallback`), indexed document count, last query latency, and `ADME v1` seal status (`0 B` until toggled).
- **Panel 1 (Instant Keystroke BM25 Search):** Boots immediately with 1,000 indexed catalog documents, runs live `pref12` prefix + BM25 search on every keystroke, provides five one-tap mobile query chips (`al`, `wasm`, `sync`, `encrypt`, `vector`), and scales to 10,000 documents on one tap.
- **Panel 2 (HNSW Vector & Hybrid RRF Search):** Indexes 32-dim cosine semantic embeddings into a real HNSW sidecar (`OP-MAINTAIN` actions `20`, `21`, `23`) and compares **BM25 Only**, **Vector ANN (HNSW)**, and **Hybrid RRF (BM25 + Vector)** top-5 rankings with live latencies.
- **Panel 3 (Two-Replica Merkle-Tree Sync, `ADMC v1`):** Runs two live AlienDB Mobile replicas (`Replica A` and `Replica B`) side-by-side with offline edits and one-tap bidirectional Merkle-tree CRDT reconciliation reporting exact wire bytes, rounds, and convergence latency.
- **Panel 4 (Opt-In `ADME v1` Authenticated Encryption):** Dynamically lazy-loads `profile_seal.wasm` only when enabled, writes and reads authenticated records, displays `manifestGeneration` and a sealed `ADME` sync envelope hex preview, and includes a live bit-flip tamper rejection check.
- **Panel 5 (Wasm Footprint & Device Latency Scorecard):** Compares verified `gzip -9` Wasm32 profile sizes against `sql.js` (`328.5 KiB`) and runs a live 20-iteration micro-benchmark directly on the active device CPU.

## Build, Verify, and Run

```bash
# 1. Build and verify the offline CSP-clean /db-mobile/ Pages bundle
./build/alien-run --lib-dir lib examples/db_mobile/playground/publish_pages.aln --out-dir build/db-mobile-pages

# 2. Run automated Node.js E2E tests against the built bundle
node examples/db_mobile/playground/e2e_test.mjs build/db-mobile-pages

# 3. Serve locally over HTTP (desktop or Mobile Safari on iOS Simulator)
python3 -m http.server 8080 --directory build/db-mobile-pages
```

Open `http://127.0.0.1:8080` in any modern desktop or mobile browser supporting WebAssembly tail calls.
