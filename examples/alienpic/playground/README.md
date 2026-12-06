# AlienPic Full-Stack Wasm Playground (Zero-Server Web IDE)

A 100% client-side, static-hostable developer playground that runs the **real full Alien stack** inside the browser with **zero external backend server**, paired with a live web code editor and instant hot-reload:

1. **Alien-UI VM (`alien_mobile_vm_dev.wasm`, ~41 KiB gzip)**: Runs `alienpic_live.aln` (AMBC v1) with live `am_wasm_hot_reload` preserving AMSD v1 app state across code edits.
2. **In-Browser Alien-UI Compiler (`alien_mobile_compiler.wasm`, `exp.mobile.bc_emit`)**: Compiles edited `alienpic.aln` source directly to byte-identical AMBC v1 bytecode in ~9 ms inside WebAssembly.
3. **In-Browser AlienWeb + AlienDB Backend (`alienpic_backend.wasm`)**: Runs real pure AlienWeb (`exp.web.router`, `exp.web.html` SafeHtml SSR, `exp.web.auth` HS256 JWT + CSRF, `exp.web.upload` RFC 7578 multipart, `exp.web.sse`) and real pure AlienDB (`exp.db.store` MVCC + secondary indexes, `exp.db.graph` AlienGraph, `exp.db.wal` ADBM/ADBC/ADBW WAL persisted to IndexedDB) with live-editable `backend.aln` routes/config and an interactive SQL console.

## Build the Static Playground Bundle

```sh
./build/alien-run --lib-dir lib examples/alienpic/playground/build_playground.aln \
  --out-dir dist/alienpic-playground
```

Serve `dist/alienpic-playground/` from any static file server or GitHub Pages (no COOP/COEP headers, no external CDNs, strict Profile B CSP):

```sh
python3 -m http.server --directory dist/alienpic-playground 8080
# Open http://127.0.0.1:8080/
```

## Verify End-to-End

```sh
node tests/web/alienpic_playground_e2e_test.mjs dist/alienpic-playground
```

## What You Can Edit Live in the Browser

- **`alienpic.aln` (UI Wasm)**: Edit theme colors, header labels, card heights, badges, or layout, then press `Ctrl/Cmd+Enter` (or keep **Live Reload** checked) to compile in Wasm and hot-reload in milliseconds while preserving likes, scroll position, and loaded AlienDB feed state.
- **`backend.aln` (AlienWeb + AlienDB)**: Edit `(config :like-step 10)`, `(config :default-sort "top-likes")`, `(config :caption-prefix "[TOP] ")`, `(config :require-auth t)`, `(def ...)`, or add custom `(route "GET" "/api/..." ...)` and `(html-route "/..." ...)` endpoints validated by `exp.web.router` and applied immediately.
- **`console.sql` (AlienDB SQL)**: Run `SHOW TABLES`, `SELECT`, `INSERT`, `UPDATE`, and `DELETE` statements committing real ADBW v1 WAL frames to IndexedDB and updating the live AlienPic feed.
- **Inspectors**: Live Network log + custom route tester, AlienDB/AlienGraph/WAL byte counters, and an XSS-safe SafeHtml SSR `/p/:id` preview.
