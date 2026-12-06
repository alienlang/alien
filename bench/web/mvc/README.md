# Multi-User Board MVC Benchmark (`bench/web/mvc/`)

Reproducible head-to-head full-stack MVC benchmark comparing **AlienMVC (`exp.mvc`, pure `.aln` on ACR, `--acr --strict-types -O2`)** against a feature-matched **Raw AlienWeb (`exp.web` + `exp.db`)** implementation and four mainstream web stacks (**Go 1.27.3**, **Bun 1.3.11**, **Node.js v24.19.0**, and **Python 3.9.25 + SQLite WAL**) on the same Multi-User Board application.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/mvc-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/mvc-1-light.svg"><img src="../../../docs/assets/bench/mvc-1-light.svg" alt="AlienMVC M1: SSR Index (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/mvc-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/mvc-2-light.svg"><img src="../../../docs/assets/bench/mvc-2-light.svg" alt="AlienMVC M2: JSON REST API (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/mvc-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/mvc-3-light.svg"><img src="../../../docs/assets/bench/mvc-3-light.svg" alt="AlienMVC M3: Form POST Create (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/mvc-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/mvc-4-light.svg"><img src="../../../docs/assets/bench/mvc-4-light.svg" alt="AlienMVC M4: Validation 422 (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/mvc-5-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/mvc-5-light.svg"><img src="../../../docs/assets/bench/mvc-5-light.svg" alt="AlienMVC: Feature-Parity App LOC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/mvc-6-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/mvc-6-light.svg"><img src="../../../docs/assets/bench/mvc-6-light.svg" alt="AlienMVC: Peak Read RSS (VmHWM)" width="390"></picture>
</p>

## Workloads & Security Posture

Every arm seeds **50 `Post` rows** (every 5th title contains adversarial `<script>alert(1)</script> & "quote"` markup, plus a private `internal-note` field `secret-internal-<i>` that MUST never be rendered or serialized) and **100 `Comment` rows** (2 per post with `<b>ok</b>` markup). Every arm runs `W=4` workers behind one loopback port (`ALIEN_ACR_WORKERS=4` with 4 acceptors + 4 delta-replicated readers, `GOMAXPROCS=4`, 4 `SO_REUSEPORT` `worker_threads` for Bun and Node.js, or 4 asyncio worker processes sharing one listening socket and SQLite WAL database for Python).

| Workload | Request | Work per request | Response Body Size (B/req) |
| --- | --- | --- | --- |
| **M1: SSR Index** | `GET /` (with session cookie) | Authenticate session cookie, mint a fresh 64-byte BREACH-masked CSRF token, query 50 posts + preload 100 comments, render auto-escaped HTML5 page with CSRF form and security headers (`nosniff`, `X-Frame-Options: DENY`, `Cache-Control: private, no-store`). | `20,201 B` (Go `20,081 B` due to Go `html/template` `&#34;` vs `&quot;` / attribute formatting) |
| **M2: JSON REST API** | `GET /api/v1/posts` (with Bearer JWT) | Verify HS256 Bearer JWT (`iss`, `aud`, `sub`, `exp`; zero cookies touched), fetch 50 posts, serialize public fields only (`id`, `title`, `body`, `author-id`, `created-at`; omitting `internal-note`). | `7,134 B` (Go `8,134 B` because Go `encoding/json` HTML-escapes `<`, `>`, `&` as `\u003c`, `\u003e`, `\u0026`) |
| **M3: Form POST Create** | `POST /posts` (valid form) | Authenticate session cookie, enforce 3-check `Origin` + `Sec-Fetch-Site: same-origin`, verify 64-byte BREACH-masked CSRF token, decode form with `u-` key normalization, permit `title`/`body` only, validate length bounds, commit new `Post` to DB, return `303 See Other` (`Location: /posts/<id>`). | `0 B` (all 6 arms) |
| **M4: Validation Error (`422`)** | `POST /posts` (empty `title`, XSS in `body`) | Execute the exact same session, Origin/Fetch-Metadata, CSRF, form decode, and validation pipeline; skip DB write; return `422 Unprocessable Entity` re-rendering the escaped HTML form with inline `.field-error` messages and escaped user input. | `678 B` on AlienMVC (two inline error paragraphs: required + length); `625 B` on the other 5 arms |
| **HTML Microbenchmark** | Pure-Alien in-process (`mvc_html_micro.aln`) | Compare compiled-plan `defview` M1 (50 posts + 100 comments), `SafeHtmlBuilder` (100-row adversarial table), deferred `TablePage` (`html-render-table-page-safe`), and `HtmlNode` tree (`html-render-safe`), median of 5 rounds x 2,000 iterations. | `19,780 B` (`defview` M1), `11,990-12,020 B` (100-row tables) |

### Conformance Verification (Runs Before Any Timing)

[`mvc_loadgen.go`](mvc_loadgen.go) sends **12 HTTP requests** and executes **28 dynamically counted assertions** (`requests=12 checks=28`) on every arm before any timed sample starts and aborts the suite if any check fails:

1. `GET /` without cookie returns `200`, `text/html; charset=utf-8`, `nosniff`, `DENY`, sets `sid` cookie, renders 50 post cards and 100 comments, escapes `&lt;script&gt;alert(1)&lt;/script&gt;`, never leaks raw `<script>alert(1)` or `secret-internal-`, and emits a hidden CSRF token.
2. `GET /` with cookie returns `200` with a valid CSRF token.
3. `GET /api/v1/posts` returns `401` without `Authorization` and `401` with an invalid Bearer token; with a valid HS256 Bearer JWT returns `200` JSON array of 50 public post objects with zero `internal-note` leakage.
4. `POST /posts` returns `403` when `_csrf` is missing, `403` when `_csrf` is invalid, and `403` when `Origin` is `https://evil.example` even with a valid CSRF token.
5. `POST /posts` with empty `title` and `<script>xss422</script>` in `body` returns `422` HTML containing `.field-error` and escaped `&lt;script&gt;xss422&lt;/script&gt;`, and `GET /posts/51` still returns `404`.
6. `POST /posts` with valid `title` (`Created <script>ok</script>`), `body`, and an unauthorized `internal-note=hacked` field returns `303` with `Location: /posts/51`, and `GET /posts/51` returns `200` with escaped `&lt;script&gt;ok&lt;/script&gt;` and zero `hacked` leakage.

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **6,049,792** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured with `SERVER_CPUS=168-171 CLIENT_CPUS=144-151 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to 4 server cores (`168-171`), `32` concurrent clients pinned to 8 disjoint client cores (`144-151`), `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 192 visible vCPUs; 1-minute host load average **156.20 -> 244.28** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

| Workload | AlienMVC (`exp.mvc`) | Raw AlienWeb (`exp.web`) | AlienMVC / Raw | Go 1.27.3 | Bun 1.3.11 | Node.js v24 | Python 3.9 + SQLite |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1: SSR Index** (50 posts + 100 comments) | 3,497 (2.5k-4.2k) | 1,258 (1.0k-2.4k) | **2.78x** | 2,797 (2.3k-3.6k) | **17,394** (11.5k-25.8k) | 12,898 (10.9k-15.9k) | 8,377 (4.3k-9.1k) |
| **M2: JSON REST API** (`GET /api/v1/posts`) | 10,473 (8.4k-12.1k) | 12,374 (9.8k-16.7k) | 0.85x | 27,108 (24.1k-37.7k) | **48,502** (35.3k-57.3k) | 30,682 (24.3k-41.0k) | 19,588 (10.0k-22.6k) |
| **M3: Form POST Create** (CSRF + DB commit) | 9,100 (8.0k-15.4k) | 21,065 (19.1k-28.5k) | 0.43x | **60,344** (41.7k-64.3k) | 14,507 (7.2k-15.6k) | 11,115 (8.2k-12.4k) | 10,794 (10.2k-12.2k) |
| **M4: Validation Error `422`** (SSR re-render) | 53,903 (36.3k-59.6k) | **95,180** (49.6k-115k) | 0.57x | 43,036 (26.4k-58.9k) | 54,436 (29.7k-79.0k) | 21,301 (18.0k-22.1k) | 20,214 (17.9k-25.6k) |

**HTTP/1.1 keep-alive verification**: AlienMVC achieved `0` reconnects across all M1 (`0 / 40,825`) and M2 (`0 / 103,654`) requests, and `99.92%-99.97%` connection reuse on M3 (`29 / 102,667`) and M4 (`419 / 497,973`), where the only closes are the intentional `MAX-CONN-REQS = 1000` per-connection nonce-slot cap in `lib/exp/mvc/app.aln`. All other arms recorded `0` reconnects.

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

| Workload | AlienMVC (`p50` / `p99`, RSS) | Raw AlienWeb (`p50` / `p99`, RSS) | Go 1.27 (`p50` / `p99`, RSS) | Bun 1.3 (`p50` / `p99`, RSS) | Node v24 (`p50` / `p99`, RSS) | Python 3.9 (`p50` / `p99`, RSS) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1** | 7,552 / 28,281 (`37.7 MB`) | 19,806 / 92,102 (`57.5 MB`) | 6,285 / 56,765 (**`20.3 MB`**) | **914** / 16,626 (`145.6 MB`) | 1,867 / **10,798** (`215.8 MB`) | 3,933 / 12,380 (`98.6 MB`*) |
| **M2** | 2,233 / 14,658 (`24.7 MB`) | 1,358 / 20,480 (`54.6 MB`) | 462 / 9,594 (**`17.9 MB`**) | **233** / 9,543 (`122.8 MB`) | 576 / 7,284 (`191.0 MB`) | 1,388 / **5,847** (`97.9 MB`*) |
| **M3** | 1,950 / 27,098 (`111.0 MB`) | 904 / 13,312 (`233.3 MB`) | **249** / **6,246** (**`84.9 MB`**) | 919 / 18,648 (`237.3 MB`) | 2,078 / 13,105 (`230.6 MB`) | 1,733 / 14,091 (`98.1 MB`*) |
| **M4** | 466 / 3,858 (`25.9 MB`) | **201** / **3,071** (`28.3 MB`) | 345 / 6,767 (**`17.7 MB`**) | 232 / 8,925 (`134.1 MB`) | 1,056 / 8,066 (`174.0 MB`) | 941 / 6,710 (`98.2 MB`*) |

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. **Go** achieves the lowest peak RSS on all four workloads (`17.7-20.3 MB` on M1/M2/M4, `84.9 MB` on M3); **AlienMVC** is second-lowest on M1/M2/M4 (`24.7-37.7 MB`, 3.9x-5.2x below Bun and 5.7x-7.7x below Node.js) and `111.0 MB` on high-volume M3 in-memory MVCC inserts (less than half of Raw AlienWeb `233.3 MB`, Node.js `230.6 MB`, and Bun `237.3 MB`).

### Matched Feature-Parity App LOC & Cold Compile Time

| Implementation | App LOC (`wc -l`) | Ratio vs. `mvc_alien.aln` | Cold Compile (`results.json`) |
| --- | ---: | ---: | ---: |
| **Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder) | **211** | **1.0x (base)** | 8,945 ms (`--acr -O2`) |
| **Bench: `mvc_python.py`** (asyncio + SQLite WAL) | 393 | 1.9x larger | n/a (interpreted) |
| **Bench: `mvc_bun.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_node.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_go.go`** (Go `net/http` + `html/template`) | 509 | **2.4x larger** | 1,264 ms (`go build`) |
| **Bench: `mvc_raw_alienweb.aln`** (manual `exp.web` + `exp.db`) | 530 | **2.5x larger** | 3,834 ms (`--acr -O2`) |
| *Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test) | 195 | *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)* | 8,124 ms (`--acr -O2`) |

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

| Renderer | Output Size | Median Latency (min-max) | Median Throughput | Relative to Deferred `TablePage` |
| --- | ---: | ---: | ---: | ---: |
| **`deferred TablePage`** (`html-render-table-page-safe`, 100 rows) | 12,020 B | **13.8 us/page** (13.6-14.2) | **72,528 pages/s** | 1.00x |
| **`HtmlNode` tree** (`html-render-safe`, 100 rows) | 11,990 B | 64.1 us/page (58.8-76.8) | 15,611 pages/s | 0.22x |
| **`defview` M1 Board** (compiled builder plan, 50 posts + 100 comments) | 19,780 B | 79.0 us/page (72.3-95.1) | 12,659 pages/s | -- |
| **`SafeHtmlBuilder`** (imperative 100-row adversarial table) | 12,005 B | 94.8 us/page (89.0-134.4) | 10,551 pages/s | 0.15x |

## Analysis: Performance Profile & Remaining Hotspots

Compared to the pre-optimization baseline, HTTP/1.1 keep-alive, compiled `html-sb-run` builder programs (`defview` M1 dropped from `147.9` to **`79.0 us/page`**), single-pass `<n>s->json!`, dense FK range-scan preloading, zero-gate fast paths, and batched per-connection CSPRNG draws delivered major gains across all four workloads:

- **M4 (`422` SSR re-render)**: jumped to **53,903 req/s** (`466 us` p50, `3.86 ms` p99, `25.9 MB` RSS), beating **Go** (`43,036`, 1.25x), **Node.js** (`21,301`, 2.53x), and **Python** (`20,214`, 2.67x) while essentially matching **Bun** (`54,436`) at 5.2x lower RSS. Raw AlienWeb leads all six stacks on M4 at **95,180 req/s** (`201 us` p50, `3.07 ms` p99).
- **M1 (`GET /` SSR index)**: jumped to **3,497 req/s**, beating **Go** (`2,797`, 1.25x) and **Raw AlienWeb** (`1,258`, 2.78x). Note that part of the 2.78x ratio against Raw AlienWeb reflects Raw AlienWeb's single combined `ReplyIndex` HAMT message copy across actor boundaries (making Raw AlienWeb the slowest M1 arm at 1,258 req/s), while AlienMVC's dense FK preload + compiled `defview` plan also beats Go's `html/template`.
- **M2 (`GET /api/v1/posts` Bearer JSON)**: jumped to **10,473 req/s**, reaching **0.85x** Raw AlienWeb (`12,374`) at less than half the memory (`24.7 MB` vs `54.6 MB`).
- **M3 (`POST /posts` DB commit)**: jumped to **9,100 req/s**, trailing Raw AlienWeb (`21,065`, 0.43x) because `MvcRepo` executes full `RowPrecondition` / `row-ver` CAS + uniqueness checks + 2-hop actor dispatch on each write.

Remaining headroom toward closing the `AlienMVC / Raw AlienWeb` gap on M2 (`0.85x`), M3 (`0.43x`), and M4 (`0.57x`) and competing with Bun/Node on M1/M2:

1. **Cross-actor `DbRow` / HAMT message copying on M1 and M2**: ACR actor sends deep-copy compound replies (50 `Post` rows + 100 `Comment` rows). Returning packed flat byte buffers from Reader Actors (as in `bench/web/techempower/te_alien.aln`) or sharing immutable snapshots eliminates the largest remaining M1/M2 cost.
2. **Per-connection worker actor retirement + full pipeline checks on M3/M4**: `exp.mvc.app` enforces canonical Host/singleton header checks, full `u-` spelling-conflict form decoding, and `row-ver` CAS + uniqueness checks on every write, plus retires per-connection worker actors every 64 requests / 64 KiB to keep RSS bounded (`25.9 MB` on M4, `111.0 MB` on M3 vs Raw AlienWeb's `233.3 MB`).
3. **Imperative `SafeHtmlBuilder` struct churn (`94.8 us/page`)**: `defview` and `deflayout` already compile to `html-sb-run` programs (`79.0 us/page` on the full 50-post/100-comment page), whereas imperative `SafeHtmlBuilder` loops (such as `form-text-input` in `exp.mvc.form`) still allocate intermediate structs per call.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`exp.db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Go**: `sync.RWMutex` over in-memory slices/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Bun & Node.js**: 4 `SO_REUSEPORT` `worker_threads` with a main-thread write coordinator over JS arrays/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Python**: SQLite 3 WAL on `tmpfs` (`PRAGMA synchronous=OFF`), stdlib SHA-256-CTR + HMAC-SHA256 authenticated cookies (stdlib-only, no third-party AEAD package), 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - Compare whole configured stdlib-only stacks, not languages in isolation.
- **Host load & aggregation**: although server (`168-171`) and client (`144-151`) were pinned to disjoint cores on a 192-vCPU host, shared background host load (`156.20 -> 244.28`) still causes round-to-round spread, so every table and chart reports the exact `[min-max]` range alongside the median across all 5 runs. Medians are computed per metric across the 5 runs (`meta.median_aggregation = "per-metric median across runs"`).

## Reproduce & Regenerate SVG

Run from the repository root with `build/alien`, `build/alien-run`, `go`, `node` (resolved natively via `process.execPath`), `bun`, and `/usr/bin/python3` available (override tool paths with `GO_BIN`, `NODE_BIN`, `BUN_BIN`, `PYTHON_BIN`; `taskset` is only required when `SERVER_CPUS` or `CLIENT_CPUS` is set):

```sh
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm SERVER_CPUS=168-171 CLIENT_CPUS=144-151 RUNS=5 \
  ./bench/web/mvc/run_mvc_bench.aln

# Regenerate and verify the SVG chart directly from results.json (zero hand-typed numbers):
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln --check
```

Pass an output file path as the first argument to `run_mvc_bench.aln` to avoid overwriting `bench/web/mvc/results.json`.
