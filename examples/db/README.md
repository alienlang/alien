# AlienDB Example Apps

Two small, self-tested apps that use AlienDB the way an application would, next to AlienWeb and Wasm32.

- **[`notes_web_app.aln`](notes_web_app.aln)**: a durable notes service.
  - Rows live on disk in [`db.pager_schema`](../../lib/db/pager_schema.aln) and survive a full close and reopen.
  - Live stats come from [`db.embed_reactive`](../../lib/db/embed_mods/embed_reactive.aln): count and priority-sum subscriptions over an all-notes table and an open-notes table, updated by `react-put-i64` / `react-del` on every commit and read with `react-poll-dirty`.
  - `POST /api/backup` seals every row with [`db.backup_enc`](../../lib/db/backup_enc.aln) Suite 2 (RFC 8452 AES-256-GCM-SIV).
  - Typed routes, the server and escaped HTML come from `web.router`, `web.server`, `web.html` and `web.types`.
- **[`offline_wasm_app.aln`](offline_wasm_app.aln)** with **[`offline_wasm_demo.mjs`](offline_wasm_demo.mjs)**: an offline-first task ledger.
  - [`db.embed_wasm_wal`](../../lib/db/embed_mods/embed_wasm_wal.aln) frames every commit inside Wasm, built with `--caps none` and zero host imports.
  - The host only stores bytes, so a browser can keep them in IndexedDB, OPFS or `localStorage`.
  - The demo crashes mid-write, recovers the last committed prefix, compacts to a new generation and rejects the stale one.

Run every command from the repository root.

## 1. Notes Web App

```sh
build/alien --acr --strict-types -O2 --lib-dir lib --file examples/db/notes_web_app.aln --out-elf /tmp/notes-app
/tmp/notes-app -- --self-test
/tmp/notes-app -- --data /tmp/notes-data --port 8080
```

The self-test serves a private temp directory on an ephemeral loopback port and talks real HTTP to it. It checks validation, the escaped dashboard, backup tamper, key and rollback rejection, restore into a fresh directory, and restart durability. It ends with `lingering=0` once the temp directory is gone.

The reactive view:

- The storage actor owns one `react-open` handle and frees it with `react-close` on shutdown or a failed open.
- Table 0 maps every note id to its priority and table 1 holds only open notes. Four `react-subscribe-table` subscriptions count and sum priorities on each.
- Boot subscribes first, then reseeds both tables from the rows on disk, so the first poll after a restart is dirty on both tables.
- `GET /api/stats` reads `react-dirty-mask`, polls each subscription with `react-poll-dirty`, then reads `react-result-i64` and `react-revision`. The self-test checks every result against a full recompute, a clean mask after polling, and that re-marking a done note is a no-op.
- Each table holds at most 256 rows, so the app caps notes at 256.

The app imports the export-free implementation module, [`db.embed_reactive_core`](../../lib/db/embed_mods/embed_reactive_core.aln). `db.embed_reactive` adds only the `alndb_react_*` C ABI (`export-c`), which needs `--out-obj`, `--lib` or `--link-exe`. AlienWeb needs an `--acr` ELF, and `--acr` rejects both `export-c` and `--link-exe`. The C ABI is for native hosts:

```sh
build/alien -O2 --lib --lib-dir lib --file lib/db/embed_mods/embed_reactive.aln --out-obj /tmp/embed_reactive.o --emit-header /tmp/embed_reactive.h
```

A non-ACR Alien program that imports `db.embed_reactive` itself builds with `--link-exe` (needs host `cc`), as [`tests/db/embed_reactive_test.aln`](../../tests/db/embed_reactive_test.aln) does:

```sh
build/alien --strict-types -O2 --lib-dir lib --file driver.aln --link-exe /tmp/driver
```

Routes:

- `GET /`: HTML dashboard with live counts, every title escaped.
- `GET /api/notes` and `POST /api/notes` with `{"title": "...", "priority": 1..5}`.
- `POST /api/notes/:id/done`: mark a note done.
- `GET /api/stats`: totals, done, open and open priority, plus the reactive row revision, the dirty mask seen before polling, and how many subscriptions changed.
- `POST /api/backup`: an `application/octet-stream` ADBE v1 blob with an `x-backup-generation` header.

```sh
curl -s -X POST -d '{"title":"Ship it","priority":3}' localhost:8080/api/notes
curl -s localhost:8080/api/stats
curl -s -X POST localhost:8080/api/backup -o notes.adbe
```

Pass `--key-hex <64 hex digits>` to keep the backup key stable across restarts. An invalid `--key-hex` value is rejected with exit code 2. Without the flag, each process uses a fresh random key, so its backups can only be restored by that process.

## 2. Offline Wasm Ledger

```sh
build/alien --target wasm32 --lib --caps none --strict-types -O2 --wasm-strip --wasm-min-pages 16 \
  --lib-dir lib --file examples/db/offline_wasm_app.aln --out-obj /tmp/offline.wasm
node examples/db/offline_wasm_demo.mjs /tmp/offline.wasm
bun examples/db/offline_wasm_demo.mjs /tmp/offline.wasm
```

With no argument, the demo builds the module into a temp directory and removes it afterwards. The exports take only `i64` values and NUL-terminated strings. Byte results come back 7 bytes per call, and persisted logs go back in as hex. See the header of [`offline_wasm_app.aln`](offline_wasm_app.aln) for the exact ABI.

## 3. Continuous Test

[`tests/db/w15_dogfood_apps_test.aln`](../../tests/db/w15_dogfood_apps_test.aln) builds both apps, runs the notes self-test, and runs the demo on Node, and on Bun when it is installed. `make test-db` picks it up automatically.

```sh
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w15_dogfood_apps_test.aln --run main
```
