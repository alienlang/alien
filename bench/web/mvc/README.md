# Multi-User Board MVC Benchmark (`bench/web/mvc/`)

Reproducible head-to-head full-stack MVC benchmark comparing **AlienMVC (`mvc`, pure `.aln` on ACR, `--acr --strict-types -O2`)** against a feature-matched **Raw AlienWeb (`web` + `db`)** implementation and four mainstream web stacks (**Go 1.27.3**, **Bun 1.3.11**, **Node.js v24.19.0**, and **Python 3.9.25 + SQLite WAL**) on the same Multi-User Board application.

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

- **M1: SSR Index:**
  - **Request:** `GET /` (with session cookie)
  - **Work per request:** Authenticate session cookie, mint a fresh 64-byte BREACH-masked CSRF token, query 50 posts + preload 100 comments, render auto-escaped HTML5 page with CSRF form and security headers (`nosniff`, `X-Frame-Options: DENY`, `Cache-Control: private, no-store`).
  - **Response Body Size (B/req):** `20,201 B` (Go `20,081 B` due to Go `html/template` `&#34;` vs `&quot;` / attribute formatting)
- **M2: JSON REST API:**
  - **Request:** `GET /api/v1/posts` (with Bearer JWT)
  - **Work per request:** Verify HS256 Bearer JWT (`iss`, `aud`, `sub`, `exp`; zero cookies touched), fetch 50 posts, serialize public fields only (`id`, `title`, `body`, `author-id`, `created-at`; omitting `internal-note`).
  - **Response Body Size (B/req):** `7,134 B` (Go `8,134 B` because Go `encoding/json` HTML-escapes `<`, `>`, `&` as `\u003c`, `\u003e`, `\u0026`)
- **M3: Form POST Create:**
  - **Request:** `POST /posts` (valid form)
  - **Work per request:** Authenticate session cookie, enforce 3-check `Origin` + `Sec-Fetch-Site: same-origin`, verify 64-byte BREACH-masked CSRF token, decode form with `u-` key normalization, permit `title`/`body` only, validate length bounds, commit new `Post` to DB, return `303 See Other` (`Location: /posts/<id>`).
  - **Response Body Size (B/req):** `0 B` (all 6 arms)
- **M4: Validation Error (`422`):**
  - **Request:** `POST /posts` (empty `title`, XSS in `body`)
  - **Work per request:** Execute the exact same session, Origin/Fetch-Metadata, CSRF, form decode, and validation pipeline; skip DB write; return `422 Unprocessable Entity` re-rendering the escaped HTML form with inline `.field-error` messages and escaped user input.
  - **Response Body Size (B/req):** `678 B` on AlienMVC (two inline error paragraphs: required + length); `625 B` on the other 5 arms
- **HTML Microbenchmark:**
  - **Request:** Pure-Alien in-process (`mvc_html_micro.aln`)
  - **Work per request:** Compare compiled-plan `defview` M1 (50 posts + 100 comments), `SafeHtmlBuilder` (100-row adversarial table), deferred `TablePage` (`html-render-table-page-safe`), and `HtmlNode` tree (`html-render-safe`), median of 5 rounds x 2,000 iterations.
  - **Response Body Size (B/req):** `19,780 B` (`defview` M1), `11,990-12,020 B` (100-row tables)

### Conformance Verification (Runs Before Any Timing)

[`mvc_loadgen.go`](mvc_loadgen.go) sends **12 HTTP requests** and executes **28 dynamically counted assertions** (`requests=12 checks=28`) on every arm before any timed sample starts and aborts the suite if any check fails:

1. `GET /` without cookie returns `200`, `text/html; charset=utf-8`, `nosniff`, `DENY`, sets `sid` cookie, renders 50 post cards and 100 comments, escapes `&lt;script&gt;alert(1)&lt;/script&gt;`, never leaks raw `<script>alert(1)` or `secret-internal-`, and emits a hidden CSRF token.
2. `GET /` with cookie returns `200` with a valid CSRF token.
3. `GET /api/v1/posts` returns `401` without `Authorization` and `401` with an invalid Bearer token; with a valid HS256 Bearer JWT returns `200` JSON array of 50 public post objects with zero `internal-note` leakage.
4. `POST /posts` returns `403` when `_csrf` is missing, `403` when `_csrf` is invalid, and `403` when `Origin` is `https://evil.example` even with a valid CSRF token.
5. `POST /posts` with empty `title` and `<script>xss422</script>` in `body` returns `422` HTML containing `.field-error` and escaped `&lt;script&gt;xss422&lt;/script&gt;`, and `GET /posts/51` still returns `404`.
6. `POST /posts` with valid `title` (`Created <script>ok</script>`), `body`, and an unauthorized `internal-note=hacked` field returns `303` with `Location: /posts/51`, and `GET /posts/51` returns `200` with escaped `&lt;script&gt;ok&lt;/script&gt;` and zero `hacked` leakage.

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **15,037,071** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured at commit `83265b919b` with `SERVER_CPUS=23,25,53,75,127,5,13,55 CLIENT_CPUS=99,101,137,153,161,165,51,81 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to disjoint idle server cores, `32` concurrent clients pinned to disjoint idle client cores, `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 166 visible vCPUs; 1-minute host load average **33.39 -> 35.65** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

- ****M1: SSR Index** (50 posts + 100 comments):**
  - **AlienMVC (`mvc`):** **43,247** (41.3k-44.2k)
  - **Raw AlienWeb (`web`):** 9,067 (8.6k-9.5k)
  - **AlienMVC / Raw:** **4.77x**
  - **Go 1.27.3:** 4,261 (4.2k-4.4k)
  - **Bun 1.3.11:** 27,736 (27.1k-29.1k)
  - **Node.js v24:** 13,143 (12.9k-13.4k)
  - **Python 3.9 + SQLite:** 8,846 (8.4k-9.0k)
- ****M2: JSON REST API** (`GET /api/v1/posts`):**
  - **AlienMVC (`mvc`):** **115,703** (108.9k-126.1k)
  - **Raw AlienWeb (`web`):** 29,275 (29.2k-30.9k)
  - **AlienMVC / Raw:** **3.95x**
  - **Go 1.27.3:** 50,704 (48.0k-52.4k)
  - **Bun 1.3.11:** 98,141 (90.4k-103.3k)
  - **Node.js v24:** 35,639 (34.8k-37.0k)
  - **Python 3.9 + SQLite:** 21,281 (19.9k-21.5k)
- ****M3: Form POST Create** (CSRF + DB commit):**
  - **AlienMVC (`mvc`):** **138,782** (132.9k-141.4k)
  - **Raw AlienWeb (`web`):** 80,268 (74.9k-81.7k)
  - **AlienMVC / Raw:** **1.73x**
  - **Go 1.27.3:** 115,205 (108.4k-115.6k)
  - **Bun 1.3.11:** 33,048 (31.3k-34.8k)
  - **Node.js v24:** 21,366 (19.5k-22.1k)
  - **Python 3.9 + SQLite:** 9,875 (9.0k-10.4k)
- ****M4: Validation Error `422`** (SSR re-render):**
  - **AlienMVC (`mvc`):** 202,641 (198.6k-212.1k)
  - **Raw AlienWeb (`web`):** **215,094** (203.5k-220.7k)
  - **AlienMVC / Raw:** 0.94x
  - **Go 1.27.3:** 80,518 (73.1k-83.0k)
  - **Bun 1.3.11:** 97,497 (95.7k-104.6k)
  - **Node.js v24:** 19,257 (18.1k-19.5k)
  - **Python 3.9 + SQLite:** 30,125 (28.9k-31.3k)

**HTTP/1.1 keep-alive verification**: **All 6 stacks recorded `0` reconnects** across all 120 timed samples (`0 / 5,040,041` AlienMVC requests across M1-M4, enabled by the injective `(slot, seq * 65536 + k)` 40-bit nonce encoding raising `MAX-CONN-REQS` to `65535`). All 5 rotated rounds ran cleanly on disjoint idle cores (`33.39 -> 35.65` load) with exact `[min-max]` spreads reported transparently.

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

- **M1:**
  - **AlienMVC (`p50` / `p99`, RSS):** **705.5** / **1,281.2** (`48.1 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 3,183.9 / 8,895.7 (`57.1 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 6,135.9 / 28,480.0 (**`17.0 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 926.1 / 3,478.6 (`134.3 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 2,327.3 / 5,796.2 (`214.2 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 3,236.4 / 7,938.9 (`98.8 MB`*)
- **M2:**
  - **AlienMVC (`p50` / `p99`, RSS):** 254.4 / **681.8** (`28.9 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 1,001.1 / 2,783.0 (`41.5 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 451.1 / 2,275.3 (**`18.0 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** **251.8** / 1,877.3 (`120.9 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 816.7 / 2,373.0 (`193.9 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,520.1 / 2,859.5 (`97.9 MB`*)
- **M3:**
  - **AlienMVC (`p50` / `p99`, RSS):** **175.8** / **652.9** (`235.2 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 310.6 / 1,067.3 (`656.7 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 213.6 / 1,158.1 (`133.9 MB`)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 471.8 / 7,606.7 (`329.5 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 1,420.1 / 3,929.1 (`314.7 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 2,038.1 / 16,001.8 (**`98.1 MB`**\*)
- **M4:**
  - **AlienMVC (`p50` / `p99`, RSS):** 146.5 / 387.7 (`23.2 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** **139.4** / **364.1** (`18.3 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 294.6 / 1,608.4 (**`17.1 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 261.7 / 2,354.6 (`136.7 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 1,551.3 / 4,399.1 (`173.5 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,096.1 / 1,852.8 (`98.4 MB`*)

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. On all read/validation workloads (M1, M2, M4), **AlienMVC** stays at **`23.2-48.1 MB`** peak RSS (**2.8x-5.9x below Bun**, **4.5x-7.5x below Node.js**, and **2.1x-4.2x below Python**) while achieving the **#1 lowest `p99` latency of all 6 arms on M1, M2, and M3, and #1 among all non-Raw stacks on M4**: M1 (`1,281 us`, 2.7x lower than Bun and 22.2x lower than Go), M2 (`682 us`, 2.8x lower than Bun and 3.3x lower than Go), M3 (`653 us`, 1.77x lower than Go), and M4 (`388 us`, 4.1x lower than Go and 6.1x lower than Bun). On M3, AlienMVC commits ~278,000 full MVCC rows per 2-second sample (`235.2 MB`, 2.8x lower than Raw AlienWeb's `656.7 MB` at 1.73x higher write throughput; Go uses a single non-MVCC `RWMutex` slice at `133.9 MB`).

### Matched Feature-Parity App LOC & Cold Compile Time

- ****Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder):**
  - **App LOC (`wc -l`):** **211**
  - **Ratio vs. `mvc_alien.aln`:** **1.0x (base)**
  - **Cold Compile (`results.json`):** 61,219 ms (`--acr -O2`)
- ****Bench: `mvc_python.py`** (asyncio + SQLite WAL):**
  - **App LOC (`wc -l`):** 393
  - **Ratio vs. `mvc_alien.aln`:** 1.9x larger
  - **Cold Compile (`results.json`):** n/a (interpreted)
- **Bench: `mvc_bun.mjs` + `mvc_js_core.mjs`:**
  - **App LOC (`wc -l`):** 396
  - **Ratio vs. `mvc_alien.aln`:** 1.9x larger
  - **Cold Compile (`results.json`):** n/a (JIT)
- **Bench: `mvc_node.mjs` + `mvc_js_core.mjs`:**
  - **App LOC (`wc -l`):** 396
  - **Ratio vs. `mvc_alien.aln`:** 1.9x larger
  - **Cold Compile (`results.json`):** n/a (JIT)
- ****Bench: `mvc_go.go`** (Go `net/http` + `html/template`):**
  - **App LOC (`wc -l`):** 509
  - **Ratio vs. `mvc_alien.aln`:** **2.4x larger**
  - **Cold Compile (`results.json`):** 626 ms (`go build`)
- ****Bench: `mvc_raw_alienweb.aln`** (manual `web` + `db`):**
  - **App LOC (`wc -l`):** 530
  - **Ratio vs. `mvc_alien.aln`:** **2.5x larger**
  - **Cold Compile (`results.json`):** 15,026 ms (`--acr -O2`)
- ***Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test):**
  - **App LOC (`wc -l`):** 195
  - **Ratio vs. `mvc_alien.aln`:** *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)*
  - **Cold Compile (`results.json`):** 66,173 ms (`--acr -O2`)

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

- ****`deferred TablePage`** (`html-render-table-page-safe`, 100 rows):**
  - **Output Size:** 12,020 B
  - **Median Latency (min-max):** **14.6 us/page** (14.5-15.4)
  - **Median Throughput:** **68,328 pages/s**
  - **Relative to Deferred `TablePage`:** 1.00x
- ****`defview` M1 Board** (`html-dx-render-flat` + SIMD `bytes-find-html-special`, 50 posts + 100 comments):**
  - **Output Size:** 19,780 B
  - **Median Latency (min-max):** **34.7 us/page** (34.3-36.4)
  - **Median Throughput:** **28,830 pages/s**
  - **Relative to Deferred `TablePage`:** --
- ****`HtmlNode` tree** (`html-render-safe`, 100 rows):**
  - **Output Size:** 11,990 B
  - **Median Latency (min-max):** 50.7 us/page (49.9-51.5)
  - **Median Throughput:** 19,717 pages/s
  - **Relative to Deferred `TablePage`:** 0.29x
- ****`SafeHtmlBuilder`** (imperative 100-row adversarial table):**
  - **Output Size:** 12,005 B
  - **Median Latency (min-max):** 76.2 us/page (75.8-79.8)
  - **Median Throughput:** 13,118 pages/s
  - **Relative to Deferred `TablePage`:** 0.19x

## Analysis: Stacked Optimization Gains & Remaining Ceilings

AlienMVC stacks general-purpose, security-preserving library and runtime optimizations across `lib/mvc/`, `lib/web/`, `lib/db/`, and the ACR runtime:

1. **Zero-copy SWAR headers, single-pass security headers & Lane B request shell (`web.{types,mw,server}`, `mvc.{params,session,controller,app}`)**: length+exact-match header accessors + 7-byte SWAR `first-upper`, direct ACR TCP/clock hooks and unpacked keep-alive loops, compact 39 B single-block ChaCha20 session payloads over native AVX2/NEON AEAD, cached `CookieCfg` AAD maps, lazy BREACH CSRF remask, lazy SID base64 encoding, ChaCha20-expanded 16-turn entropy pools, validated opaque `CspNonce`, exact-pair security header fast path, 255-turn `open-gate` `DrainCoord` lease batching over lock-free seqlock-striped `rt_acr_pid_alive`, and `MAX-CONN-REQS = 65535` injective nonce encoding drove keep-alive reconnects to **`0 / 5,040,041`**.
2. **Inlined `packed-><name>` decoders, zero-alloc streaming `packed-rows->json!`, bulk `OrdTree` append & adaptive Writer/Reader (`mvc.{schema,model,repo_fast}`, `db.btree`)**: compile-time offset-bound `packed-><name>` decoders, direct rowpack-to-JSON streaming (`packed-rows->json!`, skipping intermediate row struct allocation), monotonic batch PK check, bulk right-spine `ord-append-asc`/`ord-append-mono-rev` (`O(k + log N)`), skipped discarded `TxnPut` allocations when all readers lag in `DurableMemory` mode, and `behind-mask` burst coalescing deliver **115,703 req/s** on M2 (peak `126.1k`) and **138,782 req/s** on M3 (peak `141.4k`, beating Go by **+20.5%** while executing full MVCC transactions).
3. **SIMD `bytes-find-html-special`, clean-run escaping, fused `defview` superinstructions & ACR adaptive nursery growth (`web.{html,html_escape}`, `mvc.{view,form}`, ACR runtime)**: SIMD `bytes-find-html-special` + clean-run `push-text-run!` + single-pass SWAR URL verification alongside compiled `DxPlan`s and ACR adaptive nursery growth + old-gen pooling + leaf-skip GC scan keep M1 GC overhead `< 1%` and drive live M1 SSR throughput to **`43,247 req/s`** (peak `44.2k`) with **`1,281 us` `p99`** at `48.1 MB` RSS.

**Standings across all 6 stacks (same-sweep medians):**

- **M1 (`GET /` SSR index)**: AlienMVC is **#1/6** at **43,247 req/s** (`41.3k-44.2k`, **#1 lowest `p99` at `1,281 us`**, `48.1 MB` RSS), beating **Bun** (**1.56x**, `2.8x` lower RSS & `2.7x` lower p99), **Node.js** (**3.29x**, `4.5x` lower RSS), **Raw AlienWeb** (**4.77x**), **Python** (**4.89x**), and **Go** (**10.15x**, `22.2x` lower p99).
- **M2 (`GET /api/v1/posts` Bearer JSON)**: AlienMVC is **#1/6** at **115,703 req/s** (`108.9k-126.1k`, **#1 lowest `p99` at `682 us`**, `28.9 MB` RSS), beating **Bun** (**1.18x**, `4.2x` lower RSS & `2.8x` lower p99), **Go** (**2.28x**, `3.3x` lower p99), **Node.js** (**3.25x**), **Raw AlienWeb** (**3.95x**), and **Python** (**5.44x**).
- **M3 (`POST /posts` DB commit)**: AlienMVC is **#1/6** at **138,782 req/s** (`132.9k-141.4k`, **#1 lowest `p99` at `653 us`**), beating **Go** (**1.20x**, `1.77x` lower p99, full MVCC transactions vs Go's single `RWMutex` slice), **Raw AlienWeb** (**1.73x**), **Bun** (**4.20x**, `11.6x` lower p99), **Node.js** (**6.50x**), and **Python** (**14.05x**).
- **M4 (`422` SSR re-render)**: AlienMVC is **#1 among all non-Raw stacks** (#2/6 overall, **#1 lowest `p99` among non-Raw stacks at `388 us`**) at **202,641 req/s** (`198.6k-212.1k`, `146.5 us` p50, `23.2 MB` RSS), beating **Bun** (**2.08x**, `5.9x` lower RSS & `6.1x` lower p99), **Go** (**2.52x**, `4.1x` lower p99), **Python** (**6.73x**), and **Node.js** (**10.52x**), at **0.94x** hand-rolled Raw AlienWeb (`215,094`).

Architectural ceiling notes: symbolized `-g` profiling confirms every `lib/web/` and `lib/mvc/` function in M3 is now under `1%` of server CPU and M1 GC overhead is `< 1%` (dominated by Linux kernel TCP/socket locks, AVX2 ChaCha20, and HTML escaping/emission); and on M4, AlienMVC runs the full `defroutes`/`defcontroller`/`defschema`/CSRF/Changeset pipeline at 94% of raw manual `web`.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Go**: `sync.RWMutex` over in-memory slices/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Bun & Node.js**: 4 `SO_REUSEPORT` `worker_threads` with a main-thread write coordinator over JS arrays/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Python**: SQLite 3 WAL on `tmpfs` (`PRAGMA synchronous=OFF`), stdlib SHA-256-CTR + HMAC-SHA256 authenticated cookies (stdlib-only, no third-party AEAD package), 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - Compare whole configured stdlib-only stacks, not languages in isolation.
- **Host load & aggregation**: although server (`23,25,53,75,127,5,13,55`) and client (`99,101,137,153,161,165,51,81`) were pinned to disjoint idle cores on a 166-vCPU host, shared background host load (`33.39 -> 35.65`) still causes round-to-round spread, so every table and chart reports the exact `[min-max]` range alongside the median across all 5 runs. Medians are computed per metric across the 5 runs (`meta.median_aggregation = "per-metric median across runs"`).

## Reproduce & Regenerate SVG

Run from the repository root with `build/alien`, `build/alien-run`, `go`, `node` (resolved natively via `process.execPath`), `bun`, and `/usr/bin/python3` available (override tool paths with `GO_BIN`, `NODE_BIN`, `BUN_BIN`, `PYTHON_BIN`; `taskset` is only required when `SERVER_CPUS` or `CLIENT_CPUS` is set):

```sh
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm PYTHON_BIN=/usr/bin/python3 \
  SERVER_CPUS=97,94,91,89 CLIENT_CPUS=88,78,76,75,73,71,70,69 RUNS=5 \
  ./bench/web/mvc/run_mvc_bench.aln

# Regenerate and verify the SVG chart directly from results.json (zero hand-typed numbers):
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln --check
```

Pass `-- <path>` to `run_mvc_bench.aln` to avoid overwriting `bench/web/mvc/results.json` (`alien-run` forwards only the arguments after `--` to the script).
