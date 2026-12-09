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

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **16,576,593** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured with `SERVER_CPUS=46,158,156,142 CLIENT_CPUS=88,48,141,119,87,78,117,155 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)) combining all **AlienMVC** library and runtime optimizations (Phase 6B/7 compact 39 B sessions & bulk right-spine `OrdTree` append, native AVX2/NEON ChaCha20-Poly1305 AEAD, ACR nursery/old-gen pool & lock-free `rt_acr_pid_alive`, SIMD `bytes-find-html-special` in `web.html_escape`, compiled `DxPlan` API in `web.html`, zero-alloc streaming `packed-rows->json!` & monotonic PK check in `mvc.{schema,model,repo_fast}`, and the Lane B request shell with lazy BREACH CSRF remask, lazy SID encoding, ChaCha20-expanded 16-turn entropy pools, cached `CookieCfg` AAD, validated `CspNonce`, and fast constant security headers). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to 4 idle server cores (`46,158,156,142`), `32` concurrent clients pinned to 8 disjoint idle client cores (`88,48,141,119,87,78,117,155`), `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 192 visible vCPUs; 1-minute host load average **62.07 -> 39.21** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

- **M1: SSR Index** (50 posts + 100 comments):
  - **AlienMVC (`mvc`):** **49,526** (42.7k-49.6k)
  - **Raw AlienWeb (`web`):** 9,158 (7.1k-9.5k)
  - **AlienMVC / Raw:** **5.41x**
  - **Go 1.27.3:** 4,847 (4.1k-5.1k)
  - **Bun 1.3.11:** 33,440 (30.9k-35.5k)
  - **Node.js v24:** 19,567 (15.9k-19.9k)
  - **Python 3.9 + SQLite:** 11,713 (10.7k-12.1k)
- **M2: JSON REST API** (`GET /api/v1/posts`):
  - **AlienMVC (`mvc`):** **167,619** (34.8k-173.0k)
  - **Raw AlienWeb (`web`):** 35,335 (21.8k-37.7k)
  - **AlienMVC / Raw:** **4.74x**
  - **Go 1.27.3:** 64,240 (39.9k-69.0k)
  - **Bun 1.3.11:** 135,533 (59.0k-137.7k)
  - **Node.js v24:** 59,752 (36.6k-60.8k)
  - **Python 3.9 + SQLite:** 28,006 (15.7k-28.5k)
- **M3: Form POST Create** (CSRF + DB commit):
  - **AlienMVC (`mvc`):** **161,149** (75.8k-169.5k)
  - **Raw AlienWeb (`web`):** 46,055 (28.7k-47.6k)
  - **AlienMVC / Raw:** **3.50x**
  - **Go 1.27.3:** 139,948 (52.2k-146.2k)
  - **Bun 1.3.11:** 28,754 (14.2k-32.2k)
  - **Node.js v24:** 23,280 (16.2k-24.7k)
  - **Python 3.9 + SQLite:** 13,210 (10.2k-13.9k)
- **M4: Validation Error `422`** (SSR re-render):
  - **AlienMVC (`mvc`):** 258,968 (173.8k-265.3k)
  - **Raw AlienWeb (`web`):** **264,799** (151.7k-274.1k)
  - **AlienMVC / Raw:** 0.98x
  - **Go 1.27.3:** 101,735 (55.1k-105.1k)
  - **Bun 1.3.11:** 109,006 (47.0k-113.4k)
  - **Node.js v24:** 31,890 (19.0k-32.7k)
  - **Python 3.9 + SQLite:** 34,146 (23.4k-35.5k)

**HTTP/1.1 keep-alive verification**: **All 6 stacks recorded `0` reconnects** across all 120 timed samples (`0 / 5,785,979` AlienMVC requests across M1-M4, enabled by the injective `(slot, seq * 65536 + k)` 40-bit nonce encoding raising `MAX-CONN-REQS` to `65535`). Note: Round 2 saw a shared-host contention spike affecting most stacks to varying degrees, and Round 1 also dipped M4 Go and Raw AlienWeb; per-metric medians across all 5 rotated rounds absorb these transient spikes while full `[min-max]` ranges remain reported transparently.

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

- **M1:**
  - **AlienMVC (`p50` / `p99`, RSS):** **633** / **992** (`28.8 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 3,387 / 7,678 (`42.6 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 5,202 / 25,759 (**`16.8 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 640 / 7,315 (`164.1 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 1,453 / 5,215 (`214.3 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 2,847 / 4,942 (`98.4 MB`*)
- **M2:**
  - **AlienMVC (`p50` / `p99`, RSS):** 180 / **377** (`22.4 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 858 / 2,171 (`32.8 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 342 / 1,837 (**`17.0 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** **160** / 1,229 (`145.7 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 457 / 2,037 (`204.8 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,224 / 1,826 (`97.8 MB`*)
- **M3:**
  - **AlienMVC (`p50` / `p99`, RSS):** **151** / **442** (`450.7 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 641 / 1,219 (`523.6 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 173 / 1,000 (`178.2 MB`)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 407 / 10,321 (`321.2 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 1,132 / 4,801 (`330.0 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,659 / 12,217 (**`97.8 MB`**\*)
- **M4:**
  - **AlienMVC (`p50` / `p99`, RSS):** 115 / **315** (`18.2 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** **113** / 326 (**`16.5 MB`**)
  - **Go 1.27 (`p50` / `p99`, RSS):** 234 / 1,372 (`17.0 MB`)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 214 / 2,763 (`144.7 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 812 / 4,101 (`175.3 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,056 / 1,490 (`98.1 MB`*)

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. On all read/validation workloads (M1, M2, M4), **AlienMVC** stays at **`18.2-28.8 MB`** peak RSS (**5.7x-7.9x below Bun**, **7.4x-9.6x below Node.js**, and **3.4x-5.4x below Python**) while achieving the **#1 lowest `p99` latency of ALL 6 arms on ALL 4 workloads**: M1 (`992 us`, sub-millisecond, 7.4x lower than Bun and 26.0x lower than Go), M2 (`377 us`, 3.3x lower than Bun), M3 (`442 us`, 2.26x lower than Go), and M4 (`315 us`, 4.3x lower than Go and 8.8x lower than Bun). On M3, AlienMVC commits ~322,000 full MVCC rows per 2-second sample (`450.7 MB`, lower than Raw AlienWeb's `523.6 MB` at 3.5x higher write throughput; Go uses a single non-MVCC `RWMutex` slice at `178.2 MB`).

### Matched Feature-Parity App LOC & Cold Compile Time

- **Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder):
  - **App LOC (`wc -l`):** **211**
  - **Ratio vs. `mvc_alien.aln`:** **1.0x (base)**
  - **Cold Compile (`results.json`):** 21,896 ms (`--acr -O2`)
- **Bench: `mvc_python.py`** (asyncio + SQLite WAL):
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
- **Bench: `mvc_go.go`** (Go `net/http` + `html/template`):
  - **App LOC (`wc -l`):** 509
  - **Ratio vs. `mvc_alien.aln`:** **2.4x larger**
  - **Cold Compile (`results.json`):** 650 ms (`go build`)
- **Bench: `mvc_raw_alienweb.aln`** (manual `web` + `db`):
  - **App LOC (`wc -l`):** 530
  - **Ratio vs. `mvc_alien.aln`:** **2.5x larger**
  - **Cold Compile (`results.json`):** 10,609 ms (`--acr -O2`)
- ***Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test):**
  - **App LOC (`wc -l`):** 195
  - **Ratio vs. `mvc_alien.aln`:** *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)*
  - **Cold Compile (`results.json`):** 24,851 ms (`--acr -O2`)

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

- **`deferred TablePage`** (`html-render-table-page-safe`, 100 rows):
  - **Output Size:** 12,020 B
  - **Median Latency (min-max):** **12.5 us/page** (12.4-12.7)
  - **Median Throughput:** **79,872 pages/s**
  - **Relative to Deferred `TablePage`:** 1.00x
- **`defview` M1 Board** (`html-dx-render-flat` + SIMD `bytes-find-html-special`, 50 posts + 100 comments):
  - **Output Size:** 19,780 B
  - **Median Latency (min-max):** **25.7 us/page** (25.6-25.9)
  - **Median Throughput:** **38,902 pages/s**
  - **Relative to Deferred `TablePage`:** --
- **`HtmlNode` tree** (`html-render-safe`, 100 rows):
  - **Output Size:** 11,990 B
  - **Median Latency (min-max):** 42.7 us/page (42.5-45.9)
  - **Median Throughput:** 23,440 pages/s
  - **Relative to Deferred `TablePage`:** 0.29x
- **`SafeHtmlBuilder`** (imperative 100-row adversarial table):
  - **Output Size:** 12,005 B
  - **Median Latency (min-max):** 63.8 us/page (62.5-69.9)
  - **Median Throughput:** 15,684 pages/s
  - **Relative to Deferred `TablePage`:** 0.20x

## Analysis: Stacked Optimization Gains & Remaining Ceilings

AlienMVC stacks general-purpose, security-preserving library and runtime optimizations across `lib/mvc/`, `lib/web/`, `lib/db/`, and the ACR runtime:

1. **Zero-copy SWAR headers, single-pass security headers & Lane B request shell (`web.{types,mw,server}`, `mvc.{params,session,controller,app}`)**: length+exact-match header accessors + 7-byte SWAR `first-upper`, compact 39 B single-block ChaCha20 session payloads over native AVX2/NEON AEAD, cached `CookieCfg` AAD maps, lazy BREACH CSRF remask (verified constant-time MAC remasked only when rendered), lazy SID base64 encoding, ChaCha20-expanded 16-turn entropy pools (3.5x-3.8x fewer `getrandom` syscalls), validated opaque `CspNonce`, exact-pair security header fast path, 255-turn `open-gate` `DrainCoord` lease batching over lock-free seqlock-striped `rt_acr_pid_alive`, and `MAX-CONN-REQS = 65535` injective nonce encoding drove keep-alive reconnects to **`0 / 5,785,979`**.
2. **Inlined `packed-><name>` decoders, zero-alloc streaming `packed-rows->json!`, bulk `OrdTree` append & adaptive Writer/Reader (`mvc.{schema,model,repo_fast}`, `db.btree`)**: compile-time offset-bound `packed-><name>` decoders, direct rowpack-to-JSON streaming (`packed-rows->json!`, skipping intermediate row struct allocation), monotonic batch PK check, bulk right-spine `ord-append-asc`/`ord-append-mono-rev` (`O(k + log N)`), skipped discarded `TxnPut` allocations when all readers lag in `DurableMemory` mode, and `behind-mask` burst coalescing propelled M2 to **167,619 req/s** and M3 to **161,149 req/s** (beating Go by **+15.1%** while executing full MVCC transactions).
3. **SIMD `bytes-find-html-special`, fused `defview` superinstructions & ACR nursery/old-gen pooling (`web.{html,html_escape}`, `mvc.{view,form}`, ACR runtime)**: replacing the 7-byte SWAR HTML special scan with zero-allocation SIMD `bytes-find-html-special` alongside compiled `DxPlan`s and ACR old-gen pooling cut `defview` M1 microbench latency to **`25.7 us/page`** (**`38,902 pages/s`**, `-23.8%` vs `33.7 us/page`) and lifted live M1 SSR throughput **+49.3%** to **`49,526 req/s`** with **sub-millisecond `p99` (`992 us`)** at `28.8 MB` RSS.

**Standings across all 6 stacks (same-sweep medians):**

- **M1 (`GET /` SSR index)**: AlienMVC is **#1/6** at **49,526 req/s** (`42.7k-49.6k`, **#1 lowest `p99` at `992 us`**, `28.8 MB` RSS), beating **Bun** (**1.48x**, `5.7x` lower RSS & `7.4x` lower p99), **Node.js** (**2.53x**, `7.4x` lower RSS), **Python** (**4.23x**), **Raw AlienWeb** (**5.41x**), and **Go** (**10.22x**, `26.0x` lower p99).
- **M2 (`GET /api/v1/posts` Bearer JSON)**: AlienMVC is **#1/6** at **167,619 req/s** (peak `173.0k`, **#1 lowest `p99` at `377 us`**, `22.4 MB` RSS), beating **Bun** (**1.24x**, `6.5x` lower RSS & `3.3x` lower p99), **Go** (**2.61x**, `4.9x` lower p99), **Node.js** (**2.81x**), **Raw AlienWeb** (**4.74x**), and **Python** (**5.99x**).
- **M3 (`POST /posts` DB commit)**: AlienMVC is **#1/6** at **161,149 req/s** (peak `169.5k`, **#1 lowest `p99` at `442 us`**), beating **Go** (**1.15x**, `2.26x` lower p99, full MVCC transactions vs Go's single `RWMutex` slice), **Raw AlienWeb** (**3.50x**), **Bun** (**5.60x**, `23.4x` lower p99), **Node.js** (**6.92x**), and **Python** (**12.20x**).
- **M4 (`422` SSR re-render)**: AlienMVC is **#1 among all non-Raw stacks** (#2/6 overall, **#1 lowest `p99` of all 6 arms at `315 us`**) at **258,968 req/s** (peak `265.3k`, `115 us` p50, `18.2 MB` RSS), beating **Bun** (**2.38x**, `7.9x` lower RSS & `8.8x` lower p99), **Go** (**2.55x**, `4.3x` lower p99), **Python** (**7.58x**), and **Node.js** (**8.12x**), at **0.98x** hand-rolled Raw AlienWeb (`264,799`).

Architectural ceiling notes: symbolized `-g` profiling confirms every `lib/web/` and `lib/mvc/` function in M3 is now under `1%` of server CPU (dominated by Linux kernel TCP/socket locks, AVX2 ChaCha20, and ACR GC/IPC); on M1, top remaining CPU is ACR major/minor GC scanning (`rt_w1s_gc_scan_*`, `rt_acr_old_zero`); and on M4, AlienMVC runs the full `defroutes`/`defcontroller`/`defschema`/CSRF/Changeset pipeline at 98% of raw manual `web`.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Go**: `sync.RWMutex` over in-memory slices/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Bun & Node.js**: 4 `SO_REUSEPORT` `worker_threads` with a main-thread write coordinator over JS arrays/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Python**: SQLite 3 WAL on `tmpfs` (`PRAGMA synchronous=OFF`), stdlib SHA-256-CTR + HMAC-SHA256 authenticated cookies (stdlib-only, no third-party AEAD package), 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - Compare whole configured stdlib-only stacks, not languages in isolation.
- **Host load & aggregation**: although server (`46,158,156,142`) and client (`88,48,141,119,87,78,117,155`) were pinned to disjoint idle cores on a 192-vCPU host, shared background host load (`62.07 -> 39.21`) still causes round-to-round spread, so every table and chart reports the exact `[min-max]` range alongside the median across all 5 runs. Medians are computed per metric across the 5 runs (`meta.median_aggregation = "per-metric median across runs"`).

## Reproduce & Regenerate SVG

Run from the repository root with `build/alien`, `build/alien-run`, `go`, `node` (resolved natively via `process.execPath`), `bun`, and `/usr/bin/python3` available (override tool paths with `GO_BIN`, `NODE_BIN`, `BUN_BIN`, `PYTHON_BIN`; `taskset` is only required when `SERVER_CPUS` or `CLIENT_CPUS` is set):

```sh
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm PYTHON_BIN=/usr/bin/python3 \
  SERVER_CPUS=46,158,156,142 CLIENT_CPUS=88,48,141,119,87,78,117,155 RUNS=5 \
  ./bench/web/mvc/run_mvc_bench.aln

# Regenerate and verify the SVG chart directly from results.json (zero hand-typed numbers):
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln
PATH="$PWD/build:$PATH" ./bench/web/mvc/render_svg.aln --check
```

Pass `-- <path>` to `run_mvc_bench.aln` to avoid overwriting `bench/web/mvc/results.json` (`alien-run` forwards only the arguments after `--` to the script).
