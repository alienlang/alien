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

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **4,217,375** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured with `SERVER_CPUS=22,28,39,168 CLIENT_CPUS=9,25,124,144,163,175,186,188 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)) after **AlienMVC Phase 5** (packed typed `exp.mvc.rowpack` Reader replies, direct `html-dx-render` `defview` documents, 256 KiB per-connection worker budget, zero-copy `ascii-lower`). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to 4 server cores (`22,28,39,168`), `32` concurrent clients pinned to 8 disjoint client cores (`9,25,124,144,163,175,186,188`), `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 192 visible vCPUs; 1-minute host load average **233.55 -> 205.77** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

| Workload | AlienMVC (`exp.mvc`) | Raw AlienWeb (`exp.web`) | AlienMVC / Raw | Go 1.27.3 | Bun 1.3.11 | Node.js v24 | Python 3.9 + SQLite |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1: SSR Index** (50 posts + 100 comments) | 2,286 (1.8k-2.9k) | 839 (743-1.2k) | **2.73x** | 1,758 (1.2k-2.0k) | **10,630** (5.4k-18.8k) | 6,707 (3.7k-8.7k) | 4,786 (1.1k-6.7k) |
| **M2: JSON REST API** (`GET /api/v1/posts`) | 9,364 (5.2k-17.7k) | 5,315 (2.8k-10.2k) | **1.76x** | 15,207 (9.2k-21.1k) | **27,275** (21.1k-42.1k) | 22,355 (10.6k-43.7k) | 11,589 (8.0k-13.1k) |
| **M3: Form POST Create** (CSRF + DB commit) | 6,132 (5.6k-8.4k) | 16,514 (9.8k-19.1k) | 0.37x | **48,146** (25.4k-63.1k) | 10,422 (9.0k-12.2k) | 10,920 (4.6k-11.4k) | 10,227 (8.0k-11.8k) |
| **M4: Validation Error `422`** (SSR re-render) | 31,862 (17.3k-43.6k) | **52,798** (37.7k-74.1k) | 0.60x | 37,465 (19.6k-63.2k) | 32,351 (25.7k-54.8k) | 19,713 (8.2k-22.5k) | 13,238 (9.2k-24.1k) |

**HTTP/1.1 keep-alive verification**: AlienMVC achieved `0` reconnects across all M1 (`0 / 40,000`) and M3 (`0 / 70,579`) requests, and `99.91%-99.97%` connection reuse on M2 (`37 / 110,571`) and M4 (`254 / 294,205`), where the only closes are the intentional `MAX-CONN-REQS = 1000` per-connection nonce-slot cap in `lib/exp/mvc/app.aln`. All other arms recorded `0` reconnects.

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

| Workload | AlienMVC (`p50` / `p99`, RSS) | Raw AlienWeb (`p50` / `p99`, RSS) | Go 1.27 (`p50` / `p99`, RSS) | Bun 1.3 (`p50` / `p99`, RSS) | Node v24 (`p50` / `p99`, RSS) | Python 3.9 (`p50` / `p99`, RSS) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1** | 8,781 / 70,049 (`63.9 MB`) | 29,287 / 145,140 (`57.6 MB`) | 8,525 / 98,485 (**`18.2 MB`**) | **1,362** / 25,897 (`139.4 MB`) | 3,292 / **21,003** (`208.2 MB`) | 5,774 / 22,396 (`98.8 MB`*) |
| **M2** | 1,226 / 18,746 (`28.7 MB`) | 3,267 / 34,176 (`34.7 MB`) | 557 / 22,822 (**`17.3 MB`**) | **285** / 15,426 (`117.9 MB`) | 679 / **12,679** (`183.9 MB`) | 1,747 / 23,091 (`97.9 MB`*) |
| **M3** | 2,103 / 51,876 (`102.0 MB`) | 898 / 21,863 (`151.3 MB`) | **257** / **9,573** (**`65.1 MB`**) | 1,157 / 24,302 (`206.8 MB`) | 1,992 / 15,779 (`228.1 MB`) | 1,820 / 20,395 (`98.3 MB`*) |
| **M4** | 562 / 8,864 (`25.5 MB`) | **230** / **7,310** (`25.9 MB`) | 314 / 9,658 (**`17.2 MB`**) | 259 / 16,481 (`136.4 MB`) | 1,033 / 11,853 (`176.4 MB`) | 1,460 / 17,475 (`98.3 MB`*) |

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. **Go** achieves the lowest peak RSS on all four workloads (`17.2-18.2 MB` on M1/M2/M4, `65.1 MB` on M3); **AlienMVC** is second-lowest on M2 and M4 (`28.7 MB` and `25.5 MB`, beating Raw AlienWeb `34.7 MB` and `25.9 MB`, 4.1x-5.3x below Bun, and 6.4x-6.9x below Node.js), `63.9 MB` on M1 (2.2x below Bun, 3.3x below Node.js, reflecting the 256 KiB per-connection worker budget), and `102.0 MB` on high-volume M3 in-memory MVCC inserts (well below Raw AlienWeb `151.3 MB`, Bun `206.8 MB`, and Node.js `228.1 MB`).

### Matched Feature-Parity App LOC & Cold Compile Time

| Implementation | App LOC (`wc -l`) | Ratio vs. `mvc_alien.aln` | Cold Compile (`results.json`) |
| --- | ---: | ---: | ---: |
| **Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder) | **211** | **1.0x (base)** | 20,256 ms (`--acr -O2`) |
| **Bench: `mvc_python.py`** (asyncio + SQLite WAL) | 393 | 1.9x larger | n/a (interpreted) |
| **Bench: `mvc_bun.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_node.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_go.go`** (Go `net/http` + `html/template`) | 509 | **2.4x larger** | 3,568 ms (`go build`) |
| **Bench: `mvc_raw_alienweb.aln`** (manual `exp.web` + `exp.db`) | 530 | **2.5x larger** | 15,514 ms (`--acr -O2`) |
| *Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test) | 195 | *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)* | 19,954 ms (`--acr -O2`) |

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

| Renderer | Output Size | Median Latency (min-max) | Median Throughput | Relative to Deferred `TablePage` |
| --- | ---: | ---: | ---: | ---: |
| **`deferred TablePage`** (`html-render-table-page-safe`, 100 rows) | 12,020 B | **17.9 us/page** (15.6-19.1) | **55,785 pages/s** | 1.00x |
| **`defview` M1 Board** (Phase 5 `html-dx-render`, 50 posts + 100 comments) | 19,780 B | **51.0 us/page** (47.2-83.1) | **19,601 pages/s** | -- |
| **`HtmlNode` tree** (`html-render-safe`, 100 rows) | 11,990 B | 61.6 us/page (60.5-67.1) | 16,222 pages/s | 0.29x |
| **`SafeHtmlBuilder`** (imperative 100-row adversarial table) | 12,005 B | 100.4 us/page (88.6-125.7) | 9,957 pages/s | 0.18x |

## Analysis: Performance Profile & Remaining Hotspots

AlienMVC Phase 5 (`1c193eb91`) landed packed typed `exp.mvc.rowpack` Reader replies (replacing cross-actor `DbRow` HAMT deep copies), direct `html-dx-render` `defview` compilation (cutting `defview` M1 from `79.0` to **`51.0 us/page`**, min `47.2 us`, **`19,601 pages/s`**, faster than `HtmlNode` on a smaller 100-row table), a 256 KiB per-connection worker budget, and zero-copy `ascii-lower`. Note that this sweep ran under heavier background host load (**233.55 -> 205.77** vs **156.20 -> 244.28** previously), lowering absolute numbers unevenly across the six stacks (Raw AlienWeb's M2 median dropped 57% while Go/Bun/Node/Python dropped 27-44%); the in-sweep relative ratios below suggest Phase 5's direction rather than controlled noise-free speedups:

- **M2 (`GET /api/v1/posts` Bearer JSON)**: AlienMVC's median (`9,364 req/s`, peak `17,664 req/s`, `28.7 MB` RSS) sits **1.76x** above Raw AlienWeb (`5,315 req/s`, `34.7 MB` RSS; per-round AlienMVC/Raw ratios `0.92x, 1.87x, 1.56x, 2.86x, 1.82x`, with Raw ahead in round 1), ranking 5th of 6 overall behind Bun, Node.js, Go, and Python.
- **M1 (`GET /` SSR index)**: AlienMVC achieves **2,286 req/s** (4th of 6 overall), beating **Raw AlienWeb** by **2.73x** (`839 req/s`) and **Go** by **1.30x** (`1,758 req/s`).
- **M4 (`422` SSR re-render)**: AlienMVC reaches **31,862 req/s** (`562 us` p50, `8.86 ms` p99, `25.5 MB` RSS; `0.60x` Raw AlienWeb with per-round ratios `0.33x-0.88x`), closely matching **Bun** (`32,351 req/s`, `0.98x`) at **5.3x lower RSS** (`25.5` vs `136.4 MB`), and beating **Node.js** (`19,713`, **1.62x**) and **Python** (`13,238`, **2.41x**). Raw AlienWeb leads all six stacks on M4 at **52,798 req/s** (`230 us` p50, `7.31 ms` p99).
- **M3 (`POST /posts` DB commit)**: AlienMVC measures **6,132 req/s** (`0.37x` Raw AlienWeb `16,514 req/s`, down from `0.43x` in the previous sweep, 6th of 6 overall) because `MvcRepo` executes full `RowPrecondition` / `row-ver` CAS + uniqueness checks + 2-hop actor dispatch on each write, while keeping RSS at `102.0 MB` (vs `151.3 MB` Raw, `206.8 MB` Bun, `228.1 MB` Node.js).

Remaining headroom toward closing the `AlienMVC / Raw AlienWeb` gap on M3 (`0.37x`) and M4 (`0.60x`) and competing with Bun/Node on M1/M2:

1. **Adversarial HTML escaping in `html-dx-render` (`51.0 us/page`)**: roughly 45% of remaining `defview` M1 render time is spent escaping the adversarial dataset's ~720 special bytes per page; vectorized multi-byte escape scanning can push `defview` closer to the 15-25 us target.
2. **Per-connection worker actor retirement + full pipeline checks on M3/M4**: `exp.mvc.app` enforces canonical Host/singleton header checks, full `u-` spelling-conflict form decoding, and `row-ver` CAS + uniqueness checks on every write, plus retires per-connection worker actors every 64 requests / 256 KiB to keep RSS bounded (`25.5 MB` on M4, `102.0 MB` on M3 vs Raw AlienWeb's `151.3 MB`).
3. **Imperative `SafeHtmlBuilder` struct churn (`100.4 us/page`)**: `defview` and `deflayout` now compile to `html-dx-render` direct programs (`51.0 us/page`), whereas imperative `SafeHtmlBuilder` helpers (such as `form-text-input` in `exp.mvc.form`) still allocate intermediate structs per call.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`exp.db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Go**: `sync.RWMutex` over in-memory slices/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Bun & Node.js**: 4 `SO_REUSEPORT` `worker_threads` with a main-thread write coordinator over JS arrays/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Python**: SQLite 3 WAL on `tmpfs` (`PRAGMA synchronous=OFF`), stdlib SHA-256-CTR + HMAC-SHA256 authenticated cookies (stdlib-only, no third-party AEAD package), 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - Compare whole configured stdlib-only stacks, not languages in isolation.
- **Host load & aggregation**: although server (`22,28,39,168`) and client (`9,25,124,144,163,175,186,188`) were pinned to disjoint cores on a 192-vCPU host, shared background host load (`233.55 -> 205.77`) still causes round-to-round spread, so every table and chart reports the exact `[min-max]` range alongside the median across all 5 runs. Medians are computed per metric across the 5 runs (`meta.median_aggregation = "per-metric median across runs"`).

## Reproduce & Regenerate SVG

Run from the repository root with `build/alien`, `build/alien-run`, `go`, `node` (resolved natively via `process.execPath`), `bun`, and `/usr/bin/python3` available (override tool paths with `GO_BIN`, `NODE_BIN`, `BUN_BIN`, `PYTHON_BIN`; `taskset` is only required when `SERVER_CPUS` or `CLIENT_CPUS` is set):

```sh
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm PYTHON_BIN=/usr/bin/python3 \
  SERVER_CPUS=22,28,39,168 CLIENT_CPUS=9,25,124,144,163,175,186,188 RUNS=5 \
  ./bench/web/mvc/run_mvc_bench.aln

# Regenerate and verify the SVG chart directly from results.json (zero hand-typed numbers):
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln --check
```

Pass an output file path as the first argument to `run_mvc_bench.aln` to avoid overwriting `bench/web/mvc/results.json`.
