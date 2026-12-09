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

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **18,586,965** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured with `SERVER_CPUS=97,94,91,89 CLIENT_CPUS=88,78,76,75,73,71,70,69 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)) combining all **AlienMVC** library and runtime optimizations (Phase 6B/7 compact 39 B sessions & bulk right-spine `OrdTree` append, native AVX2/NEON ChaCha20-Poly1305 AEAD, ACR adaptive nursery growth + old-gen pool + GC scan acceleration + lock-free `rt_acr_pid_alive`, SIMD `bytes-find-html-special` in `web.html_escape`, compiled `DxPlan` API in `web.html`, zero-alloc streaming `packed-rows->json!` & monotonic PK check in `mvc.{schema,model,repo_fast}`, and the Lane B request shell with lazy BREACH CSRF remask, lazy SID encoding, ChaCha20-expanded 16-turn entropy pools, cached `CookieCfg` AAD, validated `CspNonce`, and fast constant security headers). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to 4 idle server cores (`97,94,91,89`), `32` concurrent clients pinned to 8 disjoint idle client cores (`88,78,76,75,73,71,70,69`), `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 192 visible vCPUs; 1-minute host load average **23.65 -> 18.24** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

- ****M1: SSR Index** (50 posts + 100 comments):**
  - **AlienMVC (`mvc`):** **58,107** (56.3k-60.1k)
  - **Raw AlienWeb (`web`):** 10,297 (9.4k-10.8k)
  - **AlienMVC / Raw:** **5.64x**
  - **Go 1.27.3:** 4,994 (4.7k-5.2k)
  - **Bun 1.3.11:** 34,051 (29.8k-34.1k)
  - **Node.js v24:** 19,449 (18.1k-20.0k)
  - **Python 3.9 + SQLite:** 11,484 (11.1k-12.1k)
- ****M2: JSON REST API** (`GET /api/v1/posts`):**
  - **AlienMVC (`mvc`):** **168,911** (148.4k-180.1k)
  - **Raw AlienWeb (`web`):** 37,100 (35.6k-38.9k)
  - **AlienMVC / Raw:** **4.55x**
  - **Go 1.27.3:** 65,746 (63.4k-68.7k)
  - **Bun 1.3.11:** 130,063 (115.6k-139.7k)
  - **Node.js v24:** 57,875 (56.4k-59.5k)
  - **Python 3.9 + SQLite:** 26,609 (24.0k-28.0k)
- ****M3: Form POST Create** (CSRF + DB commit):**
  - **AlienMVC (`mvc`):** **169,490** (150.0k-173.8k)
  - **Raw AlienWeb (`web`):** 48,039 (44.2k-52.8k)
  - **AlienMVC / Raw:** **3.53x**
  - **Go 1.27.3:** 146,262 (123.0k-155.2k)
  - **Bun 1.3.11:** 30,071 (24.7k-31.4k)
  - **Node.js v24:** 23,246 (20.1k-24.6k)
  - **Python 3.9 + SQLite:** 14,798 (13.7k-16.1k)
- ****M4: Validation Error `422`** (SSR re-render):**
  - **AlienMVC (`mvc`):** 270,828 (260.6k-272.4k)
  - **Raw AlienWeb (`web`):** **277,164** (264.1k-279.0k)
  - **AlienMVC / Raw:** 0.98x
  - **Go 1.27.3:** 102,203 (94.9k-105.7k)
  - **Bun 1.3.11:** 107,717 (93.5k-111.8k)
  - **Node.js v24:** 31,336 (29.5k-31.7k)
  - **Python 3.9 + SQLite:** 33,646 (33.2k-35.5k)

**HTTP/1.1 keep-alive verification**: **All 6 stacks recorded `0` reconnects** across all 120 timed samples (`0 / 6,602,377` AlienMVC requests across M1-M4, enabled by the injective `(slot, seq * 65536 + k)` 40-bit nonce encoding raising `MAX-CONN-REQS` to `65535`). All 5 rotated rounds ran cleanly under quiet host load (`23.65 -> 18.24`), avoiding the heavy-load contention dips seen on busier windows while reporting exact `[min-max]` spreads transparently.

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

- **M1:**
  - **AlienMVC (`p50` / `p99`, RSS):** **530** / **927** (`40.0 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 3,023 / 6,698 (`45.5 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 5,132 / 24,650 (**`17.5 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 675 / 7,717 (`163.7 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 1,466 / 5,409 (`214.6 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 2,714 / 6,384 (`98.6 MB`*)
- **M2:**
  - **AlienMVC (`p50` / `p99`, RSS):** 180 / **397** (`31.0 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 827 / 2,103 (`36.5 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 329 / 1,942 (**`17.5 MB`**)
  - **Bun 1.3 (`p50` / `p99`, RSS):** **178** / 1,433 (`144.7 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 450 / 2,092 (`207.2 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,001 / 3,376 (`97.8 MB`*)
- **M3:**
  - **AlienMVC (`p50` / `p99`, RSS):** **145** / **433** (`453.9 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** 614 / 1,157 (`506.7 MB`)
  - **Go 1.27 (`p50` / `p99`, RSS):** 167 / 928 (`183.0 MB`)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 402 / 9,764 (`328.4 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 1,152 / 4,562 (`325.6 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 1,559 / 9,947 (**`98.2 MB`**\*)
- **M4:**
  - **AlienMVC (`p50` / `p99`, RSS):** 114 / 276 (`22.0 MB`)
  - **Raw AlienWeb (`p50` / `p99`, RSS):** **111** / **255** (**`15.5 MB`**)
  - **Go 1.27 (`p50` / `p99`, RSS):** 230 / 1,296 (`17.5 MB`)
  - **Bun 1.3 (`p50` / `p99`, RSS):** 186 / 3,263 (`148.0 MB`)
  - **Node v24 (`p50` / `p99`, RSS):** 873 / 3,644 (`175.4 MB`)
  - **Python 3.9 (`p50` / `p99`, RSS):** 892 / 1,999 (`98.2 MB`*)

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. On all read/validation workloads (M1, M2, M4), **AlienMVC** stays at **`22.0-40.0 MB`** peak RSS (**4.1x-6.7x below Bun**, **5.4x-8.0x below Node.js**, and **2.5x-4.5x below Python**) while achieving the **#1 lowest `p99` latency of all 6 arms on M1, M2, and M3, and #1 among all non-Raw stacks on M4**: M1 (`927 us`, sub-millisecond, 8.3x lower than Bun and 26.6x lower than Go), M2 (`397 us`, 3.6x lower than Bun and 4.9x lower than Go), M3 (`433 us`, 2.14x lower than Go), and M4 (`276 us`, 4.7x lower than Go and 11.8x lower than Bun). On M3, AlienMVC commits ~339,000 full MVCC rows per 2-second sample (`453.9 MB`, lower than Raw AlienWeb's `506.7 MB` at 3.5x higher write throughput; Go uses a single non-MVCC `RWMutex` slice at `183.0 MB`).

### Matched Feature-Parity App LOC & Cold Compile Time

- ****Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder):**
  - **App LOC (`wc -l`):** **211**
  - **Ratio vs. `mvc_alien.aln`:** **1.0x (base)**
  - **Cold Compile (`results.json`):** 21,529 ms (`--acr -O2`)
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
  - **Cold Compile (`results.json`):** 749 ms (`go build`)
- ****Bench: `mvc_raw_alienweb.aln`** (manual `web` + `db`):**
  - **App LOC (`wc -l`):** 530
  - **Ratio vs. `mvc_alien.aln`:** **2.5x larger**
  - **Cold Compile (`results.json`):** 8,747 ms (`--acr -O2`)
- ***Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test):**
  - **App LOC (`wc -l`):** 195
  - **Ratio vs. `mvc_alien.aln`:** *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)*
  - **Cold Compile (`results.json`):** 23,112 ms (`--acr -O2`)

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

- ****`deferred TablePage`** (`html-render-table-page-safe`, 100 rows):**
  - **Output Size:** 12,020 B
  - **Median Latency (min-max):** **13.7 us/page** (13.1-24.0)
  - **Median Throughput:** **73,078 pages/s**
  - **Relative to Deferred `TablePage`:** 1.00x
- ****`defview` M1 Board** (`html-dx-render-flat` + SIMD `bytes-find-html-special`, 50 posts + 100 comments):**
  - **Output Size:** 19,780 B
  - **Median Latency (min-max):** **26.7 us/page** (26.5-35.9)
  - **Median Throughput:** **37,478 pages/s**
  - **Relative to Deferred `TablePage`:** --
- ****`HtmlNode` tree** (`html-render-safe`, 100 rows):**
  - **Output Size:** 11,990 B
  - **Median Latency (min-max):** 43.3 us/page (42.5-44.8)
  - **Median Throughput:** 23,072 pages/s
  - **Relative to Deferred `TablePage`:** 0.32x
- ****`SafeHtmlBuilder`** (imperative 100-row adversarial table):**
  - **Output Size:** 12,005 B
  - **Median Latency (min-max):** 69.1 us/page (62.0-85.8)
  - **Median Throughput:** 14,463 pages/s
  - **Relative to Deferred `TablePage`:** 0.20x

## Analysis: Stacked Optimization Gains & Remaining Ceilings

AlienMVC stacks general-purpose, security-preserving library and runtime optimizations across `lib/mvc/`, `lib/web/`, `lib/db/`, and the ACR runtime:

1. **Zero-copy SWAR headers, single-pass security headers & Lane B request shell (`web.{types,mw,server}`, `mvc.{params,session,controller,app}`)**: length+exact-match header accessors + 7-byte SWAR `first-upper`, compact 39 B single-block ChaCha20 session payloads over native AVX2/NEON AEAD, cached `CookieCfg` AAD maps, lazy BREACH CSRF remask (verified constant-time MAC remasked only when rendered), lazy SID base64 encoding, ChaCha20-expanded 16-turn entropy pools (3.5x-3.8x fewer `getrandom` syscalls), validated opaque `CspNonce`, exact-pair security header fast path, 255-turn `open-gate` `DrainCoord` lease batching over lock-free seqlock-striped `rt_acr_pid_alive`, and `MAX-CONN-REQS = 65535` injective nonce encoding drove keep-alive reconnects to **`0 / 6,602,377`**.
2. **Inlined `packed-><name>` decoders, zero-alloc streaming `packed-rows->json!`, bulk `OrdTree` append & adaptive Writer/Reader (`mvc.{schema,model,repo_fast}`, `db.btree`)**: compile-time offset-bound `packed-><name>` decoders, direct rowpack-to-JSON streaming (`packed-rows->json!`, skipping intermediate row struct allocation), monotonic batch PK check, bulk right-spine `ord-append-asc`/`ord-append-mono-rev` (`O(k + log N)`), skipped discarded `TxnPut` allocations when all readers lag in `DurableMemory` mode, and `behind-mask` burst coalescing propelled M2 to **168,911 req/s** (peak `180.1k`) and M3 to **169,490 req/s** (peak `173.8k`, beating Go by **+15.9%** while executing full MVCC transactions).
3. **SIMD `bytes-find-html-special`, fused `defview` superinstructions & ACR adaptive nursery growth + GC scan acceleration (`web.{html,html_escape}`, `mvc.{view,form}`, ACR runtime)**: replacing the 7-byte SWAR HTML special scan with zero-allocation SIMD `bytes-find-html-special` alongside compiled `DxPlan`s and ACR adaptive nursery growth + old-gen pooling + leaf-skip GC scan dropped GC overhead on M1 from `24.5%` to `< 1%` and lifted live M1 SSR throughput **+75.2%** (from `33,171`) to **`58,107 req/s`** (peak `60.1k`) with **sub-millisecond `p99` (`927 us`)** at `40.0 MB` RSS.

**Standings across all 6 stacks (same-sweep medians):**

- **M1 (`GET /` SSR index)**: AlienMVC is **#1/6** at **58,107 req/s** (`56.3k-60.1k`, **#1 lowest `p99` at `927 us`**, `40.0 MB` RSS), beating **Bun** (**1.71x**, `4.1x` lower RSS & `8.3x` lower p99), **Node.js** (**2.99x**, `5.4x` lower RSS), **Python** (**5.06x**), **Raw AlienWeb** (**5.64x**), and **Go** (**11.64x**, `26.6x` lower p99).
- **M2 (`GET /api/v1/posts` Bearer JSON)**: AlienMVC is **#1/6** at **168,911 req/s** (`148.4k-180.1k`, **#1 lowest `p99` at `397 us`**, `31.0 MB` RSS), beating **Bun** (**1.30x**, `4.7x` lower RSS & `3.6x` lower p99), **Go** (**2.57x**, `4.9x` lower p99), **Node.js** (**2.92x**), **Raw AlienWeb** (**4.55x**), and **Python** (**6.35x**).
- **M3 (`POST /posts` DB commit)**: AlienMVC is **#1/6** at **169,490 req/s** (`150.0k-173.8k`, **#1 lowest `p99` at `433 us`**), beating **Go** (**1.16x**, `2.14x` lower p99, full MVCC transactions vs Go's single `RWMutex` slice), **Raw AlienWeb** (**3.53x**), **Bun** (**5.64x**, `22.6x` lower p99), **Node.js** (**7.29x**), and **Python** (**11.45x**).
- **M4 (`422` SSR re-render)**: AlienMVC is **#1 among all non-Raw stacks** (#2/6 overall, **#1 lowest `p99` among non-Raw stacks at `276 us`**) at **270,828 req/s** (`260.6k-272.4k`, `114 us` p50, `22.0 MB` RSS), beating **Bun** (**2.51x**, `6.7x` lower RSS & `11.8x` lower p99), **Go** (**2.65x**, `4.7x` lower p99), **Python** (**8.05x**), and **Node.js** (**8.64x**), at **0.98x** hand-rolled Raw AlienWeb (`277,164`).

Architectural ceiling notes: symbolized `-g` profiling confirms every `lib/web/` and `lib/mvc/` function in M3 is now under `1%` of server CPU and M1 GC overhead is `< 1%` (dominated by Linux kernel TCP/socket locks, AVX2 ChaCha20, and HTML escaping/emission); and on M4, AlienMVC runs the full `defroutes`/`defcontroller`/`defschema`/CSRF/Changeset pipeline at 98% of raw manual `web`.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Go**: `sync.RWMutex` over in-memory slices/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Bun & Node.js**: 4 `SO_REUSEPORT` `worker_threads` with a main-thread write coordinator over JS arrays/maps, AES-256-GCM AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - **Python**: SQLite 3 WAL on `tmpfs` (`PRAGMA synchronous=OFF`), stdlib SHA-256-CTR + HMAC-SHA256 authenticated cookies (stdlib-only, no third-party AEAD package), 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
  - Compare whole configured stdlib-only stacks, not languages in isolation.
- **Host load & aggregation**: although server (`97,94,91,89`) and client (`88,78,76,75,73,71,70,69`) were pinned to disjoint idle cores on a 192-vCPU host, shared background host load (`23.65 -> 18.24`) still causes round-to-round spread, so every table and chart reports the exact `[min-max]` range alongside the median across all 5 runs. Medians are computed per metric across the 5 runs (`meta.median_aggregation = "per-metric median across runs"`).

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
