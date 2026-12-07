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

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **10,810,177** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured with `SERVER_CPUS=22,28,39,168 CLIENT_CPUS=9,25,124,144,163,175,186,188 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)) after **AlienMVC Phase 6** (per-Reader MVCC generation-stamped pre-chunked read cache in `exp.mvc.repo_fast`, strict-FIFO 32-batch Writer group commit with in-memory `_mvc_seq` coalescing, fail-closed empty-revocation `RevokeWm` fast path, throttled Reader delta lease keepalive, flat zero-frame `defview` + chunked `SafeHtml` + `exp.web.html_escape` SWAR escapers, zero-creep keep-alive arena turns, Wave 12B keep-alive head reuse, sharded `DrainCoord`, and bitmask singleton header checks). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to 4 server cores (`22,28,39,168`), `32` concurrent clients pinned to 8 disjoint client cores (`9,25,124,144,163,175,186,188`), `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 192 visible vCPUs; 1-minute host load average **193.68 -> 123.64** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

| Workload | AlienMVC (`exp.mvc`) | Raw AlienWeb (`exp.web`) | AlienMVC / Raw | Go 1.27.3 | Bun 1.3.11 | Node.js v24 | Python 3.9 + SQLite |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1: SSR Index** (50 posts + 100 comments) | 13,084 (6.3k-16.1k) | 4,275 (3.6k-5.1k) | **3.06x** | 4,318 (3.5k-4.5k) | **29,379** (25.9k-30.9k) | 18,262 (17.8k-19.1k) | 11,298 (8.7k-11.3k) |
| **M2: JSON REST API** (`GET /api/v1/posts`) | 64,567 (55.2k-74.2k) | 27,137 (22.2k-29.2k) | **2.38x** | 54,235 (48.1k-61.1k) | **91,945** (70.4k-101.4k) | 49,470 (32.9k-54.2k) | 23,604 (18.0k-25.4k) |
| **M3: Form POST Create** (CSRF + DB commit) | 39,094 (28.4k-42.9k) | 37,070 (26.7k-37.6k) | **1.05x** | **116,449** (95.4k-136.6k) | 23,902 (17.0k-26.9k) | 20,296 (13.3k-22.1k) | 9,468 (7.1k-10.8k) |
| **M4: Validation Error `422`** (SSR re-render) | 92,758 (68.8k-103.8k) | **153,259** (114.2k-169.2k) | 0.61x | 84,549 (74.4k-88.6k) | 78,630 (47.1k-94.3k) | 27,249 (22.3k-28.7k) | 30,587 (22.5k-33.9k) |

**HTTP/1.1 keep-alive verification**: AlienMVC achieved `0` reconnects across all M1 (`0 / 119,178`) and M3 (`0 / 380,968`) requests, `99.99%` connection reuse on M2 (`81 / 648,817`), and `99.98%` connection reuse on M4 (`158 / 912,791`), where the only closes are the intentional `MAX-CONN-REQS = 4095` per-connection nonce-slot cap in `lib/exp/mvc/app.aln` (preserving unique `(boot-epoch, slot + 16*k, seq)` AEAD nonces below direct slot `65535`). All other arms recorded `0` reconnects.

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

| Workload | AlienMVC (`p50` / `p99`, RSS) | Raw AlienWeb (`p50` / `p99`, RSS) | Go 1.27 (`p50` / `p99`, RSS) | Bun 1.3 (`p50` / `p99`, RSS) | Node v24 (`p50` / `p99`, RSS) | Python 3.9 (`p50` / `p99`, RSS) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1** | 2,080 / 8,119 (`22.6 MB`) | 7,025 / 19,852 (`19.6 MB`) | 5,397 / 35,992 (**`18.1 MB`**) | **727** / 7,898 (`153.8 MB`) | 1,455 / 5,831 (`213.3 MB`) | 3,292 / **4,922** (`98.7 MB`*) |
| **M2** | 406 / **2,117** (`23.0 MB`) | 1,011 / 4,101 (`18.7 MB`) | 363 / 2,852 (**`18.0 MB`**) | **211** / 3,382 (`130.8 MB`) | 496 / 3,193 (`205.9 MB`) | 1,218 / 3,732 (`98.0 MB`*) |
| **M3** | 593 / 4,022 (`404.1 MB`) | 753 / 2,078 (`459.0 MB`) | **198** / **1,374** (`138.5 MB`) | 503 / 11,499 (`299.8 MB`) | 1,264 / 5,300 (`322.2 MB`) | 2,092 / 21,245 (**`98.2 MB`**\*) |
| **M4** | 308 / 1,141 (`21.1 MB`) | **174** / **1,124** (`18.1 MB`) | 255 / 1,902 (**`16.9 MB`**) | 235 / 5,981 (`136.8 MB`) | 920 / 5,185 (`177.5 MB`) | 963 / 2,239 (`98.4 MB`*) |

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. On all read/validation workloads (M1, M2, M4), **AlienMVC** stays at **`21.1-23.0 MB`** peak RSS (down from `63.9 MB` on M1 in Phase 5, **5.7x-6.8x below Bun**, **8.4x-9.4x below Node.js**, and **4.3x-4.7x below Python**). On M3, AlienMVC commits ~78,000 in-memory MVCC rows per 2-second sample across 1 Writer + 4 Reader snapshots (`404.1 MB` vs Raw AlienWeb's `459.0 MB` at lower write volume).

### Matched Feature-Parity App LOC & Cold Compile Time

| Implementation | App LOC (`wc -l`) | Ratio vs. `mvc_alien.aln` | Cold Compile (`results.json`) |
| --- | ---: | ---: | ---: |
| **Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder) | **211** | **1.0x (base)** | 20,652 ms (`--acr -O2`) |
| **Bench: `mvc_python.py`** (asyncio + SQLite WAL) | 393 | 1.9x larger | n/a (interpreted) |
| **Bench: `mvc_bun.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_node.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_go.go`** (Go `net/http` + `html/template`) | 509 | **2.4x larger** | 1,818 ms (`go build`) |
| **Bench: `mvc_raw_alienweb.aln`** (manual `exp.web` + `exp.db`) | 530 | **2.5x larger** | 3,531 ms (`--acr -O2`) |
| *Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test) | 195 | *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)* | 20,427 ms (`--acr -O2`) |

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

| Renderer | Output Size | Median Latency (min-max) | Median Throughput | Relative to Deferred `TablePage` |
| --- | ---: | ---: | ---: | ---: |
| **`deferred TablePage`** (`html-render-table-page-safe`, 100 rows) | 12,020 B | **18.4 us/page** (17.6-21.7) | **54,417 pages/s** | 1.00x |
| **`defview` M1 Board** (Phase 6 `html-dx-render-flat`, 50 posts + 100 comments) | 19,780 B | **43.9 us/page** (43.1-52.7) | **22,777 pages/s** | -- |
| **`HtmlNode` tree** (`html-render-safe`, 100 rows) | 11,990 B | 70.0 us/page (66.8-71.0) | 14,283 pages/s | 0.26x |
| **`SafeHtmlBuilder`** (imperative 100-row adversarial table) | 12,005 B | 99.2 us/page (93.2-132.1) | 10,082 pages/s | 0.19x |

## Analysis: Phase 6 Performance Gains & Remaining Headroom

AlienMVC Phase 6 landed general-purpose, security-preserving library optimizations across `lib/exp/mvc/` and `lib/exp/web/` (zero `src/` or crypto edits):

1. **Per-Reader MVCC generation-stamped pre-chunked read cache (`lib/exp/mvc/repo_fast.aln`, `lib/exp/mvc/model.aln`)**: caches bounded (`<= 16` entries, `<= 32 KiB`/entry, `<= 128 KiB` total) pre-sliced transport chunks keyed by canonical `ReadSubOp` and exact `DbSnap.tx-id`, resetting in O(1) on any write/delta/snapshot advance. Eliminates Reader old-gen `mmap`/`munmap` TLB shootdowns and redundant scans/packing on M1 and M2 while keeping strict MVCC consistency.
2. **Strict-FIFO 32-batch Writer group commit & `_mvc_seq` coalescing (`lib/exp/mvc/model.aln`)**: drains up to 32 queued async write batches in strict FIFO order without reordering reads/barriers, buffers `_mvc_seq` increments in memory (writing `_mvc_seq` once per group), isolates failing preconditions/unique checks and non-fenced WAL encoding errors per batch, and broadcasts one coalesced delta per group. Combined with throttled Reader delta lease keepalive (250 ms cadence) and the fail-closed empty-`RevokeWm` fast path for anonymous `uid=0` checks, this moves AlienMVC's M3 ratio from `0.37x` to `1.05x` of Raw AlienWeb and `0.13x` to `0.34x` of unchanged Go.
3. **Zero-creep keep-alive arena turns, sharded `DrainCoord` & Wave 12B head reuse (`lib/exp/mvc/app.aln`, `lib/exp/web/server.aln`, `lib/exp/mvc/params.aln`)**: runs steady keep-alive turns inside a fixnum-returning `(with-arena ...)` directly on the connection actor (eliminating worker actor spawn/kill `madvise` storms and nursery pointer creep), reuses byte-identical keep-alive `H1Head`s, validates singleton headers via a 7-bit bitmask, shards `DrainCoord` per acceptor (draining all shards simultaneously), and removes per-request middleware closure allocation.
4. **Flat zero-frame `defview` + chunked `SafeHtml` + `exp.web.html_escape` (`lib/exp/mvc/view.aln`, `lib/exp/web/html.aln`, `lib/exp/web/html_escape.aln`)**: replaces per-iteration `DxFrame`/`vec` trees with sequential flat operands, pre-fuses plain/URL attribute leads at plan compile time, defers multi-chunk HTML concatenation across layout embeds until response framing, and switches `dec-packed-groups` / `collect-pks-loop` to affine `!map` FBIP updates.

**Cross-sweep host load context & within-sweep relative gains (Phase 5 -> Phase 6):**

- **Host load drop between sweeps**: the Phase 5 sweep ran at 1-minute host load `233.55 -> 205.77`, while the Phase 6 sweep ran at `193.68 -> 123.64`. Lower host load lifted the unchanged Go, Bun, Node.js, and Python baselines by `1.38x-3.57x` (Go rose `2.26x-3.57x` across M1-M4; Python M3 was `0.93x`), so raw cross-sweep throughput increases reflect **both** Phase 6 optimizations and lower host load.
- **Within-sweep head-to-head relative gains** (isolating Phase 6 gains against the same-sweep baselines):
  - **AlienMVC / Go 1.27** (unchanged baseline): M1 `1.30x -> 3.03x`, M2 `0.62x -> 1.19x`, M3 `0.13x -> 0.34x`, M4 `0.85x -> 1.10x` (`1.3x-2.6x` relative gain over unchanged Go across M1-M4).
  - **AlienMVC / Raw AlienWeb** (Raw also picked up shared `exp.web` changes): M1 `2.73x -> 3.06x`, M2 `1.76x -> 2.38x`, M3 `0.37x -> 1.05x`, M4 `0.60x -> 0.61x`.

**Phase 6 standings across all 6 stacks (same-sweep medians and min-max ranges):**

- **M1 (`GET /` SSR index)**: AlienMVC records **13,084 req/s** (#3/6, range `6.3k-16.1k`, `2.08 ms` p50, `22.6 MB` RSS), ahead of **Raw AlienWeb** (**3.06x**, `3.6k-5.1k`) and **Go** (**3.03x**, `3.5k-4.5k`), and higher median than **Python** (**1.16x**, `8.7k-11.3k`, overlapping min-max ranges), while staying `6.8x-9.4x` lower RSS than Bun (`29.4k`, #1) and Node.js (`18.3k`, #2).
- **M2 (`GET /api/v1/posts` Bearer JSON)**: AlienMVC records **64,567 req/s** (#2/6, range `55.2k-74.2k`, `406 us` p50, `23.0 MB` RSS), achieving the **#1 lowest `p99` latency of all 6 stacks (`2.12 ms`)** and ahead of **Go** (**1.19x**, `48.1k-61.1k`), **Node.js** (**1.31x**, `32.9k-54.2k`), **Raw AlienWeb** (**2.38x**, `22.2k-29.2k`), and **Python** (**2.74x**, `18.0k-25.4k`), trailing only Bun (`91.9k`, #1).
- **M3 (`POST /posts` DB commit)**: AlienMVC records **39,094 req/s** (#2/6, range `28.4k-42.9k`, `593 us` p50), ahead of **Bun** (**1.64x**, `17.0k-26.9k`), **Node.js** (**1.93x**, `13.3k-22.1k`), and **Python** (**4.13x**, `7.1k-10.8k`), and higher median than **Raw AlienWeb** (**1.05x**, `26.7k-37.6k`, overlapping min-max ranges), trailing only Go (`116.4k`, #1, in-memory `RWMutex` slice without MVCC replicas).
- **M4 (`422` SSR re-render)**: AlienMVC records **92,758 req/s** (#2/6 overall, highest among MVC/JS/Go/Python full-stack arms on M4 median, range `68.8k-103.8k`, `308 us` p50, `1.14 ms` p99, `21.1 MB` RSS), ahead of **Python** (**3.03x**, `22.5k-33.9k`) and **Node.js** (**3.40x**, `22.3k-28.7k`), and higher median than **Go** (**1.10x**, `74.4k-88.6k`) and **Bun** (**1.18x**, `47.1k-94.3k`) with overlapping min-max ranges, trailing only Raw AlienWeb (`153.3k`, #1).

Remaining headroom: M1 still spills past the 64 KiB actor nursery once per request (triggering periodic major GCs under `ALIEN_ACR_NURSERY_KB=64`), and M3 replicates every committed row into 5 separate persistent HAMT/B-tree snapshots (1 Writer + 4 Readers) whereas Go updates a single lock-guarded slice.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`exp.db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Go**: `sync.RWMutex` over in-memory slices/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Bun & Node.js**: 4 `SO_REUSEPORT` `worker_threads` with a main-thread write coordinator over JS arrays/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Python**: SQLite 3 WAL on `tmpfs` (`PRAGMA synchronous=OFF`), stdlib SHA-256-CTR + HMAC-SHA256 authenticated cookies (stdlib-only, no third-party AEAD package), 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - Compare whole configured stdlib-only stacks, not languages in isolation.
- **Host load & aggregation**: although server (`22,28,39,168`) and client (`9,25,124,144,163,175,186,188`) were pinned to disjoint cores on a 192-vCPU host, shared background host load (`193.68 -> 123.64`) still causes round-to-round spread, so every table and chart reports the exact `[min-max]` range alongside the median across all 5 runs. Medians are computed per metric across the 5 runs (`meta.median_aggregation = "per-metric median across runs"`).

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
