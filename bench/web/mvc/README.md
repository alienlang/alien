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

All 6 arms passed 28/28 checks (`verify=ok requests=12 checks=28`) and all **16,957,908** measured responses across 120 timed samples were validated inline.

## Results from This Host

Measured with `SERVER_CPUS=22,28,39,168 CLIENT_CPUS=9,25,124,144,163,175,186,188 RUNS=5 WARMUP_PER_CLIENT=64 REQS_PER_CLIENT=250 MIN_SAMPLE_MS=2000 ./bench/web/mvc/run_mvc_bench.aln` ([raw samples, min/max, IQR, and percentiles](results.json)) after **AlienMVC Phase 6B** (SWAR uppercase detection & length-checked zero-copy header accessors in `web.types`, single-pass security headers + flat-JSON JWT fast path + 5-op SWAR 32-byte CSRF verify-and-remask + `cookie-open-with-exp` in `web.mw`, sliding-window renewal threshold & O(1) `PreVerified` header-list binding in `mvc.{session,controller}`, zero-`spellings`-map form decoding in `mvc.params`, compile-time inlined `packed-><name>` decoders & inline `u8`/`u16` JSON integer writer in `mvc.schema`, whole-row/whole-group chunked streaming reads + adaptive `behind-mask` burst coalescing + bulk unindexed auto-PK staging + 5 ns `no-rev-pid` revocation sentinel in `mvc.{model,repo_fast}`, `DxPrefixInt`/`DxLitText`/`DxLitInt`/`DxLitEnd` superinstructions + forward-order zero-reverse `FlatAcc` + zero-plan-compile fast form emitters in `web.html`/`mvc.{view,form}`, and 255-turn `open-gate` `DrainCoord` lease batching + in-arena 4-turn CSPRNG batching + `MAX-CONN-REQS = 65535` injective nonce encoding in `mvc.app`). Median of **5 rotated rounds** (`per-metric median across runs`, so p50/p99/RSS medians may come from different rounds than the req/s median), `W=4` workers pinned to 4 server cores (`22,28,39,168`), `32` concurrent clients pinned to 8 disjoint client cores (`9,25,124,144,163,175,186,188`), `64` warmup requests/client, `>= 2,000 ms` and `>= 8,000` validated requests per sample, on a shared Linux x86-64 KVM host (`AMD EPYC-Genoa Processor`, 192 visible vCPUs; 1-minute host load average **35.35 -> 23.72** during the sweep).

### Throughput: Median and Min-Max Range (req/s, higher is better)

| Workload | AlienMVC (`mvc`) | Raw AlienWeb (`web`) | AlienMVC / Raw | Go 1.27.3 | Bun 1.3.11 | Node.js v24 | Python 3.9 + SQLite |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1: SSR Index** (50 posts + 100 comments) | **33,171** (33.0k-33.8k) | 8,682 (8.7k-8.9k) | **3.82x** | 4,803 (4.6k-5.0k) | 32,414 (30.0k-33.6k) | 20,053 (20.0k-20.3k) | 11,428 (11.3k-12.1k) |
| **M2: JSON REST API** (`GET /api/v1/posts`) | **152,089** (148.4k-156.4k) | 33,109 (31.4k-33.3k) | **4.59x** | 64,093 (61.7k-65.3k) | 128,842 (127.0k-134.0k) | 61,848 (61.3k-62.7k) | 28,347 (27.8k-28.6k) |
| **M3: Form POST Create** (CSRF + DB commit) | 121,966 (118.6k-125.1k) | 49,038 (47.2k-53.6k) | **2.49x** | **144,431** (141.0k-150.0k) | 31,800 (29.9k-32.3k) | 24,719 (23.2k-25.8k) | 16,577 (16.4k-16.9k) |
| **M4: Validation Error `422`** (SSR re-render) | 212,078 (209.5k-222.0k) | **233,444** (230.0k-242.4k) | 0.91x | 98,830 (93.0k-110.5k) | 109,117 (106.4k-113.1k) | 32,875 (32.1k-33.7k) | 35,676 (35.5k-36.3k) |

**HTTP/1.1 keep-alive verification**: **All 6 stacks recorded `0` reconnects** across all 120 timed samples (`0 / 5,216,505` AlienMVC requests across M1-M4, enabled by the injective `(slot, seq * 65536 + k)` 40-bit nonce encoding raising `MAX-CONN-REQS` to `65535`).

### Latency (`p50` / `p99` us, lower is better) & Peak RSS (`VmHWM`, MB across ALL workloads)

| Workload | AlienMVC (`p50` / `p99`, RSS) | Raw AlienWeb (`p50` / `p99`, RSS) | Go 1.27 (`p50` / `p99`, RSS) | Bun 1.3 (`p50` / `p99`, RSS) | Node v24 (`p50` / `p99`, RSS) | Python 3.9 (`p50` / `p99`, RSS) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **M1** | 938 / **1,605** (`26.7 MB`) | 3,632 / 7,839 (`19.4 MB`) | 4,932 / 28,072 (**`17.4 MB`**) | **663** / 9,237 (`154.0 MB`) | 1,342 / 5,299 (`217.9 MB`) | 2,507 / 6,580 (`98.6 MB`*) |
| **M2** | 205 / **386** (`23.7 MB`) | 924 / 2,318 (`19.5 MB`) | 318 / 2,236 (**`17.0 MB`**) | **170** / 1,555 (`138.7 MB`) | 430 / 3,220 (`218.2 MB`) | 1,332 / 2,002 (`97.5 MB`*) |
| **M3** | 216 / **466** (`408.0 MB`) | 604 / 1,036 (`488.9 MB`) | **168** / 901 (`182.8 MB`) | 362 / 9,365 (`322.6 MB`) | 1,051 / 5,198 (`328.2 MB`) | 1,427 / 9,781 (**`97.5 MB`**\*) |
| **M4** | 141 / 357 (`23.7 MB`) | **133** / **290** (`18.7 MB`) | 229 / 1,504 (**`17.3 MB`**) | 186 / 3,382 (`135.7 MB`) | 723 / 4,515 (`176.1 MB`) | 737 / 1,447 (`97.9 MB`*) |

`*` Python runs 4 pre-forked processes; summed `VmHWM` across the process group is an upper bound on unique memory due to shared copy-on-write pages. AlienMVC, Raw AlienWeb, Go, Bun, and Node.js run as a single OS process each, where `VmHWM` is exact. On all read/validation workloads (M1, M2, M4), **AlienMVC** stays at **`23.7-26.7 MB`** peak RSS (**5.7x-5.9x below Bun**, **7.4x-9.2x below Node.js**, and **3.7x-4.1x below Python**) while achieving the **#1 lowest `p99` latency on M1 (`1.61 ms`, 5.8x lower than Bun), M2 (`386 us`, 4.0x lower than Bun), and M3 (`466 us`, 1.93x lower than Go)**. On M3, AlienMVC commits ~244,000 full MVCC rows per 2-second sample (`408.0 MB`, lower than Raw AlienWeb's `488.9 MB` at 2.5x higher write throughput; Go uses a single non-MVCC `RWMutex` slice at `182.8 MB`).

### Matched Feature-Parity App LOC & Cold Compile Time

| Implementation | App LOC (`wc -l`) | Ratio vs. `mvc_alien.aln` | Cold Compile (`results.json`) |
| --- | ---: | ---: | ---: |
| **Bench: `mvc_alien.aln`** (full AlienMVC M1-M4 + 50/100 seeder) | **211** | **1.0x (base)** | 6,938 ms (`--acr -O2`) |
| **Bench: `mvc_python.py`** (asyncio + SQLite WAL) | 393 | 1.9x larger | n/a (interpreted) |
| **Bench: `mvc_bun.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_node.mjs` + `mvc_js_core.mjs`** | 396 | 1.9x larger | n/a (JIT) |
| **Bench: `mvc_go.go`** (Go `net/http` + `html/template`) | 509 | **2.4x larger** | 423 ms (`go build`) |
| **Bench: `mvc_raw_alienweb.aln`** (manual `web` + `db`) | 530 | **2.5x larger** | 2,570 ms (`--acr -O2`) |
| *Reference example: `examples/mvc/alienmvc_board.aln`* (board + CSRF/JWT/migrations/SSE + self-test) | 195 | *(different feature subset than `alienweb_fullstack.aln` 1,036 LOC, which adds binary RPC/WebSocket/Wasm hosting)* | 6,597 ms (`--acr -O2`) |

### `SafeHtmlBuilder` Microbenchmark (`mvc_html_micro.aln`)

Single-core (pinned to `SERVER_CPUS`), median (and min-max) of 5 rounds x 2,000 iterations (`--acr --strict-types -O2`):

| Renderer | Output Size | Median Latency (min-max) | Median Throughput | Relative to Deferred `TablePage` |
| --- | ---: | ---: | ---: | ---: |
| **`deferred TablePage`** (`html-render-table-page-safe`, 100 rows) | 12,020 B | **13.0 us/page** (12.9-13.2) | **77,081 pages/s** | 1.00x |
| **`defview` M1 Board** (Phase 6B `html-dx-render-flat` fused, 50 posts + 100 comments) | 19,780 B | **33.7 us/page** (33.7-33.9) | **29,641 pages/s** | -- |
| **`HtmlNode` tree** (`html-render-safe`, 100 rows) | 11,990 B | 51.0 us/page (50.8-51.4) | 19,594 pages/s | 0.25x |
| **`SafeHtmlBuilder`** (imperative 100-row adversarial table) | 12,005 B | 81.9 us/page (81.7-82.5) | 12,214 pages/s | 0.16x |

## Analysis: Phase 6B Performance Gains & Remaining Headroom

AlienMVC Phase 6B layered general-purpose, security-preserving library optimizations over Phase 6 across `lib/mvc/` and `lib/web/` (zero `src/` or crypto edits):

1. **Zero-copy SWAR headers, single-pass security headers & fast JWT/CSRF/session (`web.{types,mw}`, `mvc.{params,session,controller}`)**: length+exact-match fast paths in `hdr-find-first`/`hdr-find-all`/`drop-hdr-ci` + 7-byte SWAR `first-upper` eliminated the 9.3% M4 / 4.8% M3 header-lowering hotspot; single-pass `apply-sec-headers`, flat-JSON `jwt-fast-exp-sub`, 5-op SWAR `csrf-verify-and-remask` (single HMAC-SHA256 per POST), sliding-window renewal threshold (`cookie-open-with-exp`), O(1) `eq` `PreVerified` header-list binding, and zero-`spellings`-map form decoding slashed per-request pipeline overhead across M1-M4.
2. **Inlined `packed-><name>` decoders, fast inline `i64` JSON, chunked streaming reads & adaptive M3 Writer/Reader (`mvc.{schema,model,repo_fast}`)**: compile-time offset-bound `packed-><name>` decoders and `u8`/`u16` digit-pair `mvc__jv-i64!` eliminated 9.5% of M2 CPU; whole-row/whole-group chunked `ReadCache` streaming removed multi-chunk `bytes-concat` copies; bulk unindexed auto-PK staging (`stage-unindexed-auto-puts`), per-Reader `behind-mask` burst coalescing (eliminating 4x idle Reader delta replays while preserving synchronous `RevokeBarrier` catch-up via `ReaderBarrierSnap`), and the 5 ns `no-rev-pid` empty-revocation sentinel lifted M3 `3.12x` over Phase 6.
3. **Fused `defview` superinstructions, forward-order `FlatAcc`, fast form emitters & keep-alive batching (`web.{html,html_escape}`, `mvc.{view,form,app}`)**: `DxPrefixInt` (`(cat "<lit>" (str id))`), `DxLitText`/`DxLitInt`/`DxLitFastAttr`/`DxLitEnd` superinstructions, and zero-reverse forward `FlatAcc` dropped `defview` M1 from `43.9 us` to **`33.7 us/page`**; zero-plan-compile `html-sb-form-*` emitters accelerated M4; and 255-turn `open-gate` `DrainCoord` lease batching, 4-turn in-arena CSPRNG batching, lazy clock reads, and `MAX-CONN-REQS = 65535` injective nonce encoding drove keep-alive reconnects to **`0 / 5,216,505`**.

**Cross-sweep host load context & within-sweep relative gains (Phase 6 -> Phase 6B):**

- **Host load drop between sweeps**: the Phase 6 sweep ran at 1-minute host load `193.68 -> 123.64`, while Phase 6B ran at quiet load `35.35 -> 23.72`, lifting unchanged baselines (`Go` +11%-24%, `Bun` +10%-40%, `Node` +10%-25%). Within-sweep head-to-head ratios isolate the real Phase 6B library gains:
  - **AlienMVC / Go 1.27**: M1 `3.03x -> 6.91x` (**2.28x** relative gain), M2 `1.19x -> 2.37x` (**1.99x**), M3 `0.34x -> 0.84x` (**2.47x**), M4 `1.10x -> 2.15x` (**1.95x**).
  - **AlienMVC / Bun 1.3.11**: M1 `0.45x -> 1.02x` (**2.27x** -> **#1**), M2 `0.70x -> 1.18x` (**1.69x** -> **#1**), M3 `1.64x -> 3.84x` (**2.34x**), M4 `1.18x -> 1.94x` (**1.64x**).
  - **AlienMVC / Raw AlienWeb** (Raw also picked up shared `web` optimizations): M1 `3.06x -> 3.82x`, M2 `2.38x -> 4.59x`, M3 `1.05x -> 2.49x`, M4 `0.61x -> 0.91x`.

**Phase 6B standings across all 6 stacks (same-sweep medians):**

- **M1 (`GET /` SSR index)**: AlienMVC is **#1/6** at **33,171 req/s** (`33.0k-33.8k`, **#1 lowest `p99` at `1.61 ms`**, `26.7 MB` RSS), beating **Bun** (**1.02x**, `30.0k-33.6k`, `5.8x` lower RSS & `5.8x` lower p99), **Node.js** (**1.65x**), **Python** (**2.90x**), **Raw AlienWeb** (**3.82x**), and **Go** (**6.91x**).
- **M2 (`GET /api/v1/posts` Bearer JSON)**: AlienMVC is **#1/6** at **152,089 req/s** (`148.4k-156.4k`, **#1 lowest `p99` at `386 us`**, `23.7 MB` RSS), beating **Bun** (**1.18x**, `5.9x` lower RSS & `4.0x` lower p99), **Go** (**2.37x**), **Node.js** (**2.46x**), **Raw AlienWeb** (**4.59x**), and **Python** (**5.37x**).
- **M3 (`POST /posts` DB commit)**: AlienMVC is **#2/6** at **121,966 req/s** (`118.6k-125.1k`, **#1 lowest `p99` at `466 us`**, 1.93x lower than Go), beating **Raw AlienWeb** (**2.49x**), **Bun** (**3.84x**), **Node.js** (**4.93x**), and **Python** (**7.36x**), trailing only Go's non-MVCC `RWMutex` slice (`144,431`, 0.84x).
- **M4 (`422` SSR re-render)**: AlienMVC is **#1 among all non-Raw stacks** (#2/6 overall) at **212,078 req/s** (`209.5k-222.0k`, `141 us` p50, `357 us` p99, `23.7 MB` RSS), beating **Bun** (**1.94x**), **Go** (**2.15x**), **Python** (**5.94x**), and **Node.js** (**6.45x**), at **0.91x** hand-rolled Raw AlienWeb (`233,444`).

Architectural ceiling notes: on M1, keeping per-actor nursery at the default `64 KiB` (`ALIEN_ACR_NURSERY_KB=64`) still triggers periodic minor/major GC on 20 KB SSR pages (diagnostic probe with `ALIEN_ACR_NURSERY_KB=256` reaches `43.6k req/s` at identical `24.6 MB` RSS, a follow-up optimization opportunity in the ACR runtime); on M3, AlienMVC executes full MVCC persistent HAMT + `OrdTree` transactions vs Go's single lock-guarded slice; on M4, AlienMVC runs the full `defroutes`/`defcontroller`/`defschema`/CSRF/Changeset pipeline at 91% of raw manual `web`.

### M3 Writer: Bulk PK-Order Append (Measured by A/B, Not Yet in `results.json`)

The tables above are from the quiet sweep at load average 35. A later full sweep at load average 116 to 129 measured lower medians for every arm (M1 AlienMVC `13.2k`, M3 AlienMVC `94.0k` against Go `105.8k`), so `results.json` and the charts still hold the quiet sweep. The change below is measured only by interleaved pairs.

- **Bottleneck.** M3 throughput stays flat between 32, 64 and 128 clients while the server uses about 2.4 of its 4 CPUs, so one serial stage limits it: the green-actor Writer. It yields after `ALIEN_ACR_BUDGET` reductions (default 2,000), then waits behind runnable connection actors. As a diagnostic only, a budget of 20,000 raised three M3 samples from 66k to 81k to between 108k and 122k req/s.
- **Change.** Most of the Writer's reductions went to `OrdTree` insertion. Bulk auto-PK staging (`stage-unindexed-auto-puts`) inserted each new primary key into the PK order tree with its own AVL path copy, about 17 levels for 140,000 rows. It now appends the whole run with `db.btree/ord-append-asc`: one balanced build of the new keys and one AVL join along the tree's right spine, so the cost is O(k + log N) instead of O(k log N). A run that does not ascend strictly above every key already in the tree falls back to one insert per key, so the tree always holds the same keys. `tests/db/btree_append_test.aln` checks the height, balance, size and order of every node against repeated `ord-insert`. In the profile, the Writer's per-row loop fell from 9.2% to 5.2% of server samples.
- **Interleaved pairs.** In four pairs at load average near 100, the M3 median rose from 85.6k to 112.0k req/s. In five more pairs at load near 115, it rose from 57.5k to 67.4k. The new build led in 8 of the 9 pairs. Session authentication, the CSRF check, strong parameters, changeset validation, the MVCC commit and the `303` redirect are unchanged. The `303` status line now also carries its standard reason phrase, `See Other`.

### Phase 7: M3 Request Path (Measured by A/B, Not Yet in `results.json`)

A full `RUNS=5` sweep of the Phase 7 build ran at load average 157 to 118 (shared host, 12 idlest cores pinned). Every arm measured well below the quiet sweep above (Go M3 `96.0k` instead of `144.4k`, Bun M1 `22.8k` instead of `32.4k`), so `results.json` and the charts still hold the quiet sweep. In that loaded sweep AlienMVC M3 reached `90.2k` against Go's `96.0k` (`0.94x`, up from `0.84x` in the quiet sweep), with `1.47 ms` p99 against Go's `1.81 ms`. The changes below are measured by interleaved pairs and per-request counters.

- **Where M3 spends its CPU.** A cycle profile at load near 110 put about 93.5k cycles on each `POST /posts`: 59k on the connection actor and 26.7k on the Writer, of which 14k were Writer garbage collection (half of that inside the kernel page allocator, waiting on a zone lock that other processes on the host contend). On the connection side, opening the session cookie was the largest single item (29.6k instructions, two thirds of it ChaCha20-Poly1305), followed by the CSRF check and remask, the form decoder and response serialization. The Writer was not saturated: about 70% of its commits held a single row, so the singleton path mattered more than group size.
- **Compact session payload (`mvc.session`).** A flash-free session now seals `~<sid>.<uid>.<ep>.<abs>.` (about 39 bytes) instead of the 64-byte JSON object, so the expiry-framed plaintext fits one ChaCha20 block and the cookie is about 35 bytes shorter. The AEAD itself is unchanged; the compact form is parsed strictly (exact layout, canonical 1 to 18 digit fields, nothing after the last dot) and goes through the same sid, epoch and expiry validation. Sessions with a flash message or a field above 18 digits keep the JSON form, and JSON cookies sealed by older builds still open. Cookie opening fell from 29.6k to 23.4k instructions per request.
- **Writer singleton path (`mvc.model`, `mvc.repo_fast`, `db.btree`).** A lone auto-PK insert now takes the group-commit path, so the bulk unindexed append stages it instead of the generic per-row put. `ord-append-asc` builds an empty tree directly and appends a single key along the right spine with at most one left rotation per level, reading heights straight from the nodes (about 35% fewer instructions than the build-and-join for a one-key run). Each staged row shares its stamped column-0 `DbInt` with its PK order key, so a new row carries one fewer box in the Writer heap.
- **Connection path (`mvc.params`, `mvc.app`).** A form body that is pure ASCII and holds no `%` skips the per-field `%` and UTF-8 scans (identical results by construction: every decoded field is an ASCII substring with `+` mapped to space). Keep-alive turns reuse the open-gate probe taken after each response instead of probing again before the next read, which saves one pid-table lookup (a global spin lock) per request.
- **Measured.** Over six interleaved rotations at load average 140 to 185 (12 idlest cores chosen per round), the M3 median rose from 62.0k to 69.1k req/s against Go's 64.2k; the new build led the old one and Go in 4 of 6 rounds each. User-space instructions per M3 request fell from 112.2k-115.5k to 105.2k-107.4k (Go: 128.4k-131.6k), and in two cycle-counted pairs the new build spent 12% to 24% fewer CPU cycles per request than the Go arm (83k to 84k against 95k to 110k, user plus kernel). M4 fell from 125.6k to 121.3k instructions per request (2 of 3 pairs faster), M1 fell 0.5% and M2 was unchanged at 239k. Rebased onto a later `main` and re-measured in five rotations at load average 230, the new build again led the old one in 4 of 5 rounds and cut user-space instructions per M3 request from 114.7k-120.5k to 108.2k-108.6k. Session authentication, the CSRF check, strong parameters, changeset validation, the MVCC commit and the `303` redirect are unchanged.
- **Load sensitivity.** Under host load the AlienMVC arms lose more than Bun and Go because connection-actor and Writer collections promote live data into fresh old-generation pages and later release them with `madvise` and `munmap`: M1 takes about 21 page faults per request, and each fault and TLB shootdown waits on kernel locks that the rest of the host contends. A trial that only shortened two header-name allocations shifted M4's minor-collection boundaries into the `422` render and raised its faults from 0.024 to 0.37 per request, so it was dropped. Reducing old-generation churn for request-scoped actors is runtime work (larger or reusable actor nurseries) and is the next step for M1 and M3 under load.

### Method & Caveats

- **Per-arm storage & crypto differences (not identical internals)**:
  - **AlienMVC & Raw AlienWeb**: full MVCC transactions (`db.store`, persistent HAMT + ordered B-tree secondary indexes) in memory (`DurableMemory`), ChaCha20-Poly1305 AEAD cookies, 64-byte BREACH-masked HMAC-SHA256 CSRF, HS256 JWT.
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

Pass `-- <path>` to `run_mvc_bench.aln` to avoid overwriting `bench/web/mvc/results.json` (`alien-run` forwards only the arguments after `--` to the script).
