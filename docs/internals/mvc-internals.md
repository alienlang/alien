# AlienMVC Technical Internals, Formal Verification & Full Benchmarks (`mvc`)

> **Looking for the developer quickstart, schemas/models, compile-time views, live streams, Universal 4-platform apps, auth, and admin console?** Start with the **[AlienMVC User Guide](../mvc.md)** (and **[Alien App Builder Guide](../app-builder.md)**).

This technical appendix holds the formal Lean 4 verification breakdown (`143` public abstract-model theorems, `0 sorry`) and the complete 6-arm Multi-User Board MVC benchmark profile extracted verbatim from [`docs/mvc.md`](../mvc.md).

---

## 10. Testing & Formal Verification

### Pure & Full-Stack Test Suites

- **[`mvc.test_pure`](../../lib/mvc/test_pure.aln)** (`--caps none --strict-types`): socket-free `MvcTestClient` with deterministic `MvcEntropy`, cookie jar, auto-CSRF extraction, and clock travel (`test-with-clock`) for fast unit testing of routes, auth, CSRF, validation, and redirects.
- **[`mvc.test_acr`](../../lib/mvc/test_acr.aln)** (`--acr --strict-types`): `MvcAcrTestEnv` + loopback `MvcHttpClient` over `DurableMemory` with fault-injection helpers (`test-inject-fence!`, `test-revoke-sid!`).
- **AlienLive suites**:
  - [`tests/mvc/mvc_w8_live_pure_test.aln`](../../tests/mvc/mvc_w8_live_pure_test.aln) (`--caps none --strict-types`, `-O2`, `-O1`, `--gc-size 65536`): checks grammar, parity with `alien_live.js`, tree limits, keyed diff under a DOM-equivalence oracle, schema/admission, channels, and router rows.
  - [`tests/mvc/mvc_w8_live_acr_test.aln`](../../tests/mvc/mvc_w8_live_acr_test.aln) (`--acr`, `-O2`, `-O1`): checks the H1 `BootCell` probe with live `live-patch` frames, 64-op batches, guard/tenant fences, lossy-lane probe re-arm, registry caps, credits, GCRA, revocation, drain, and attach floods against `stream-revoke`.
  - [`tests/mvc/mvc_w8_live_grant_ct_test.aln`](../../tests/mvc/mvc_w8_live_grant_ct_test.aln) (`alien-run`): runs `alien-ir-verify --ct-check` for x86-64 and AArch64 at `-O1` and `-O2` on copies of the functions that make, check and compare a live stream grant, and of the two that compare a revoked session ID. Its header lists what is replaced in the copies, what counts as public and what stays unchecked. Unchecked parts include the rest of the revocation path: the maps of revoked session IDs, and the expiry heap, whose tie-breaker `str-lt-bytes` orders entries with the same expiry by session ID and stops at the first byte that differs. It makes no statement about `-Os` or timing.
  - [`tests/mvc/live_ct/mvc_w8_live_ch_ct_test.aln`](../../tests/mvc/live_ct/mvc_w8_live_ch_ct_test.aln) (`alien-run`, line mode): runs `alien-ir-verify --ct-check` for x86-64 and AArch64 at `-O1` and `-O2` on the shipped `live-ch-eq-p` and `livebinding-same-p` definitions taken whole from the parsed `lib/mvc/` files, checks both `LiveLaneAck` guard forms against their exact S-expressions, and exercises wrong, matching and malformed acks on both ISAs. Only a missing `qemu-aarch64` skips the AArch64 runtime runs. It makes no statement about `-Os` or timing.
  - [`tests/web/server/w8_browser_test.aln`](../../tests/web/server/w8_browser_test.aln): runs browser-side checks (prints `[SKIP] w8_browser_test: headless browser not found` unless a headless browser is on `PATH`).
- **Session and CSRF comparisons**: [`tests/mvc/mvc_auth_session_ct_test.aln`](../../tests/mvc/mvc_auth_session_ct_test.aln) (`alien-run`) runs `alien-ir-verify --ct-check` for x86-64 and AArch64 at `-O1` and `-O2` on copies of the functions of `mvc.auth_flows` and `mvc.session` that compare session IDs or CSRF tokens. A second copy, in which seven of these functions compare with `equal`, must be reported for each of the seven; `session-refresh-csrf` and `ct-eq` are the same in both copies and must pass. `ct-eq` returns at once for texts of different lengths, so lengths are public. The header lists what is replaced in the copies and what stays unchecked, such as the comparisons of session IDs in `mvc.controller`. Lookups in indexes are not covered, such as the one that `st-fence` of `mvc.auth_session` makes for a revoked session ID. It makes no statement about `-Os` or timing.
- **Integrated full-stack suite**: [`tests/mvc/mvc_w8_integrated_test.aln`](../../tests/mvc/mvc_w8_integrated_test.aln) (`--acr --strict-types`, `-O2`, `-O1`) boots AlienLive, `mvc.auth_flows`, and a `defadmin` console in one H1 process behind an app `BootCell`, with `on-revoke` calling `live-revoke-hook`.
  - Over live loopback HTTP and SSE, logout and `af/auth-set-role!` each close an open `GET /mvc/stream` (`mvc-revoked`, then EOF) and reject the old cookie.
  - The `(:step-up af/auth-step-up-pins-a2 appdeps-auth)` console refuses edits with `403` until passkey step-up mints a `stepup-ok` marker, commits with one audit row, fails closed again after logout, and shuts down with zero lingering actors or sockets.

```lisp
;; Zero-socket pure controller + CSRF + session test using mvc.test_pure:
(let* ((c0 (tp/mvc-test-client dispatch-cfg routes lookup-fn dispatch-fn 0 1700000000))
       (r1 (tp/test-get c0 "/"))
       (c1 (tp/testreply-client r1))
       ;; test-post-form automatically attaches the cookie jar, Origin, Sec-Fetch-Site, and CSRF token:
       (r2 (tp/test-post-form c1 "/posts" (list (cons "title" "") (cons "body" "<script>"))))
       (w1 (tp/testreply-response r1))
       (w2 (tp/testreply-response r2)))
  (and (tp/assert-status w1 200)
       (tp/assert-status w2 422)
       (tp/assert-html-contains w2 "&lt;script&gt;")
       (tp/assert-html-lacks w2 "<script>")))
```

Run the entire AlienMVC test and CLI gate:

```bash
make test-mvc
```

### Formal Verification (`make verify-mvc`)

Two proof files cover shipped code. Their Lean definitions are extracted from `lib/mvc`, and the target fails when the extraction is stale or when a planted production fault survives:

- [`MvcGuardProofs.lean`](../../bench/verify/mvc/MvcGuardProofs.lean) (14 claims):
  - Every target that `redirect-to`, `redirect-with-flash` or the OIDC login accepts keeps the browser on the current site, including `//host`, backslash, control-character and scheme tricks.
  - Distinct `(boot-epoch, worker-slot, seal-seq)` allocations give distinct 12-byte nonces, and out-of-range fields give an error.
  - A repository write needs a valid changeset for the same model and operation. A recorded error blocks every write, also in a changeset that a generated builder makes in one step.
  - [`mvc_w8_oidc_acr_test.aln`](../../tests/mvc/mvc_w8_oidc_acr_test.aln) logs in with hostile `return_to` targets, so the login flow cannot skip the check unnoticed.
- [`SyncCursorProofs.lean`](../../bench/verify/mvc/SyncCursorProofs.lean) (15 claims): the client applies only the next delta of its channel and generation, asks for a snapshot after a gap, never installs an older one, and stays revoked until it is reauthorized. The AlienPic clients call `sync-cursor-advance`. In this repository only tests call the other two entry points, `sync-cursor-apply-snapshot` and `sync-cursor-reauthorize`.

Not covered: allowlisted external redirects, the nonce allocator, wire parsing and the server broker.

The older file is a model written by hand. It does not check the shipped code.

[`bench/verify/mvc/AlienMvcSafety.lean`](../../bench/verify/mvc/AlienMvcSafety.lean) proves **143 public Lean 4.36.0 theorems** (Init core only; `0` `sorry`, `0` `admit`, `0` custom axioms) over **eight abstract executable state-transition models**.

These models are abstract rather than extracted Alien code; escaping, decoding, authentication, atomic DB commits, and broker mailbox serialization are explicit boundary assumptions complemented by the live unit, adversarial, and crash-injection test suites:

- **Lean Model 1 `SafeHtmlEmbedStateMachine`**:
  - `total-bytes + reserved-close-bytes <= HTML-MAX-BUILDER-BYTES`, `depth <= 128`, exact no-op on refused `html-sb-embed` (nesting, doc-root, depth, ID collision, RCDATA), void `html-sb-leaf`, `"aw-live-root"` exclusion, `SafeHtmlFragment` admissibility.
- **Lean Model 2 `PipelineCsrfMethodSafety`**:
  - Bearer routes never touch cookies or `_method` and defer body parsing post-auth; `_method` restricted to session `POST` forms `{PATCH,PUT,DELETE}`.
  - Duplicate/coalesced/conflicting CSRF tokens -> `400`; mutating session actions unreachable unless 3-check Origin/Fetch-Metadata and 64-byte masked CSRF pass.
- **Lean Model 3 `StrongParamsAndNamespaceSafety`**:
  - Post-decode `u-` normalization + spelling-conflict reject (`u-k` + `k` -> `Err`), strict `:permit` allowlist containment, separate `path`/`query`/`body` namespace isolation.
- **Lean Model 4 `BeforeActionFailClosed`**:
  - For any inline `before-action` chain over `(BeforeOutcome ctx resp)`, a `BeforeHalt r` short-circuits all subsequent hooks and the action.
- **Lean Model 5 `ChangesetRedirectNonceSafety`**:
  - Changeset validity iff `errors == []` and irreversible once invalid; local redirect safety (`1..4096 B`, single `/`, no `\` or C0/DEL).
  - Lexicographic 96-bit AEAD nonce uniqueness under a non-rollback `(boot-epoch, worker-slot, seal-seq)` allocator.
- **Lean Model 6 `MigrationStreamJobFencingSafety`**:
  - Forward-only migration monotonicity/idempotence/checksum rejection; job claim `attempts < max-attempts` DLQ routing and immediate expiry-checked `lease-epoch` fencing.
  - `StreamBroker` duplicate drop, subscriber sync invariant across attach/receive/sweep/revoke, bounded resync floor progression, and revocation fencing.
- **Lean Model 7 `UniversalCapRouteSafety`**:
  - Capability attenuation monotonicity, idempotence, and zero-denial; read-only `CAP-DB-READ` never grants `AM-CAP-STORAGE`; translated AlienTouch cap mask bounded by `host_policy_mask`.
  - `[0, 2^52 - 1]` ID bound fits losslessly in JS & `I_MOB` and rejects `2^52`.
- **Lean Model 8 `UniversalSyncCursorSafety`**:
  - Terminal `SyncRevoked` blocks both deltas and snapshots; applied deltas are strictly contiguous (`seq == lastSeq + 1`, matching gen & channel); duplicate deltas drop idempotently.
  - Corrupt tail recovers at `lastSeq` without stalling; live server resync always honored; snapshots and reauthorization never roll back same-generation sequence.

```bash
make verify-mvc
```

---

---

## 13. Benchmarks & Performance Profile

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/mvc-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/mvc-1-light.svg"><img src="../assets/bench/mvc-1-light.svg" alt="AlienMVC M1: SSR Index (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/web/mvc-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/web/mvc-2-light.svg"><img src="../assets/bench/web/mvc-2-light.svg" alt="AlienMVC M2: JSON REST API (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/mvc-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/mvc-3-light.svg"><img src="../assets/bench/mvc-3-light.svg" alt="AlienMVC M3: Form POST Create (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/web/mvc-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/web/mvc-4-light.svg"><img src="../assets/bench/web/mvc-4-light.svg" alt="AlienMVC M4: Validation 422 (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/web/mvc-5-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/web/mvc-5-light.svg"><img src="../assets/bench/web/mvc-5-light.svg" alt="AlienMVC: Feature-Parity App LOC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/web/mvc-6-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/web/mvc-6-light.svg"><img src="../assets/bench/web/mvc-6-light.svg" alt="AlienMVC: Peak Read RSS (VmHWM)" width="390"></picture>
</p>

Measured on the feature-matched **Multi-User Board MVC Benchmark** ([`bench/web/mvc/README.md`](../../bench/web/mvc/README.md) with mobile-readable Light/Dark panels above, [`results.json`](../../bench/web/mvc/results.json), and desktop overview SVG [`docs/assets/charts/alienmvc-benchmarks.svg`](../assets/charts/alienmvc-benchmarks.svg) via [`bench/web/mvc/render_svg.aln`](../../bench/web/mvc/render_svg.aln)):

- **Key runtime & library optimizations**:
  - SWAR header lowering, compact `30-81 B` (`39 B` typical) ChaCha20 sessions over native AVX2/NEON AEAD, cached `CookieCfg` AAD, lazy BREACH CSRF remask, lazy SID encoding, and ChaCha20-expanded 16-turn entropy pools.
  - Validated opaque `CspNonce`, fast constant security headers, zero-alloc streaming `packed-rows->json!`, bulk right-spine `OrdTree` append, monotonic PK check, SIMD `bytes-find-html-special`, and compiled `DxPlan` API.
  - ACR nursery/old-gen pooling, lock-free `rt_acr_pid_alive`, 255-turn `open-gate` `DrainCoord` batching, and `MAX-CONN-REQS = 65535`.
- **Workload & security**: 50 seeded posts + 100 comments, authenticated session cookies, 3-check Origin/Fetch-Metadata, 64-byte BREACH-masked CSRF, and HS256 Bearer JWT.
- **Hardware & run protocol**: `W=4` workers (`SERVER_CPUS=88,118,154,134,2,86,150,140`), `32` clients (`CLIENT_CPUS=60,132,148,146,76,144,110,162`), `64` warmup reqs/client, `>= 2,000 ms` and `>= 8,000` validated reqs/sample, median of **5 rotated runs**.
- **Conformance & host**: 12 requests / 28 conformance checks verified on every arm before timing (`AMD EPYC-Genoa Processor`, host 1m load `28.60 -> 57.83`; `17,518,100` validated responses and **`0` reconnects** across all 120 samples).

**Headline results (same-sweep medians; see breakdown below for min-max ranges):**
- **M1 SSR Index:** **Raw AlienWeb #1** at **45,807 req/s** (**10.61x** Go, **1.71x** Bun, **3.89x** Node.js, **5.41x** Python; `1,151 us` `p99`, `40.9 MB` RSS); **AlienMVC #2** at **42,197 req/s** (**92%** of Raw AlienWeb, **9.78x** Go, **1.58x** Bun, **3.58x** Node.js, **4.99x** Python; `1,423 us` `p99`).
- **M2 JSON REST API:** **Raw AlienWeb #1** at **124,492 req/s** (**2.45x** Go, **1.26x** Bun, **3.22x** Node.js, **6.05x** Python; `605 us` `p99`); **AlienMVC #2** at **117,919 req/s** (**95%** of Raw AlienWeb, **2.33x** Go, **1.19x** Bun, **3.05x** Node.js, **5.73x** Python; `726 us` `p99`).
- **M3 Form POST Create:** **Raw AlienWeb #1** at **146,704 req/s** (**1.27x** Go, **4.19x** Bun, **6.77x** Node.js, **13.18x** Python; `619 us` `p99`, `254.9 MB` RSS); **AlienMVC #2** at **142,011 req/s** (**97%** of Raw AlienWeb, **1.23x** Go, **4.06x** Bun, **6.55x** Node.js, **12.76x** Python; `595 us` `p99`, `271.0 MB` RSS).
- **M4 Validation `422` SSR:** **Raw AlienWeb #1** at **257,104 req/s** (**3.26x** Go, **2.52x** Bun, **8.44x** Python, **12.61x** Node.js; `408 us` `p99`, **`13.8 MB`** RSS, exact `678 B` parity with AlienMVC); **AlienMVC #2** at **203,273 req/s** (**79%** of Raw AlienWeb, **2.57x** Go, **1.99x** Bun, **6.67x** Python, **9.97x** Node.js; `428 us` `p99`).
- **Code size:** **211 LOC** for AlienMVC (**2.1x** smaller than Raw AlienWeb `437 LOC`, **2.4x** smaller than Go `509 LOC`, **1.9x** smaller than Bun/Node `396 LOC` and Python `393 LOC`).
- **Memory footprint:** **`13.8-40.9 MB`** peak RSS on Raw AlienWeb and **`25.9-49.2 MB`** on AlienMVC across read/validation workloads M1/M2/M4 (**2.68x-10.03x** lower than Bun and **4.35x-12.79x** lower than Node.js); M3 commits `247,718-322,178` (Raw) and `273,021-308,991` (AlienMVC) full MVCC rows per 2 s sample (`254.9 MB` / `271.0 MB` median `VmHWM`).
- **Trailing RSS rows (Active WIP, optimization in progress):** Go currently leads M1/M2 read RSS (`17.3-17.4 MB` vs Raw AlienWeb `40.9 / 37.0 MB` and AlienMVC `49.2 / 31.1 MB`; Raw AlienWeb leads M4 RSS at `13.8 MB`), and Python (`98.3 MB`*) and Go (`139.4 MB`) currently lead M3 write RSS (`254.9 MB` Raw / `271.0 MB` AlienMVC). Reducing per-reader heap footprint and write-burst RSS remains Active WIP (not claimed as a proven language-design ceiling).

<details>
<summary>Full Multi-User Board MVC benchmark breakdown (6 stacks, median of 5 runs)</summary>

- **M1: SSR Index** (req/s, min-max):
  - **Raw AlienWeb (`web`):** **45,807** (33.7k-47.7k)
  - **AlienMVC (`mvc`):** 42,197 (32.0k-45.5k)
  - **AlienMVC / Raw:** 0.92x
  - **Go 1.27.3:** 4,316 (4.0k-4.6k)
  - **Bun 1.3.11:** 26,744 (23.6k-29.9k)
  - **Node.js v24:** 11,776 (10.2k-13.2k)
  - **Python 3.9 + SQLite:** 8,461 (7.5k-9.4k)
- **M2: JSON REST API** (req/s, min-max):
  - **Raw AlienWeb (`web`):** **124,492** (106.6k-137.9k)
  - **AlienMVC (`mvc`):** 117,919 (95.1k-120.2k)
  - **AlienMVC / Raw:** 0.95x
  - **Go 1.27.3:** 50,712 (43.2k-53.8k)
  - **Bun 1.3.11:** 99,050 (90.7k-112.7k)
  - **Node.js v24:** 38,703 (30.5k-39.9k)
  - **Python 3.9 + SQLite:** 20,571 (16.7k-22.5k)
- **M3: Form POST Create** (req/s, min-max):
  - **Raw AlienWeb (`web`):** **146,704** (123.8k-152.3k)
  - **AlienMVC (`mvc`):** 142,011 (136.5k-153.7k)
  - **AlienMVC / Raw:** 0.97x
  - **Go 1.27.3:** 115,429 (96.8k-125.2k)
  - **Bun 1.3.11:** 35,012 (26.3k-39.0k)
  - **Node.js v24:** 21,665 (16.8k-23.0k)
  - **Python 3.9 + SQLite:** 11,128 (9.1k-12.3k)
- **M4: Validation `422` SSR** (req/s, min-max):
  - **Raw AlienWeb (`web`):** **257,104** (245.0k-290.7k)
  - **AlienMVC (`mvc`):** 203,273 (190.4k-220.8k)
  - **AlienMVC / Raw:** 0.79x
  - **Go 1.27.3:** 78,967 (68.3k-84.6k)
  - **Bun 1.3.11:** 102,170 (100.4k-109.1k)
  - **Node.js v24:** 20,387 (20.2k-20.8k)
  - **Python 3.9 + SQLite:** 30,460 (29.8k-33.0k)
- **M4 Latency `p50` / `p99`** (us):
  - **Raw AlienWeb (`web`):** **104.6** / **408.1**
  - **AlienMVC (`mvc`):** 143.8 / 428.4
  - **AlienMVC / Raw:** --
  - **Go 1.27.3:** 297.0 / 1,656.4
  - **Bun 1.3.11:** 216.0 / 2,187.2
  - **Node.js v24:** 1,479.8 / 3,701.7
  - **Python 3.9 + SQLite:** 1,106.0 / 1,814.4
- **Peak RSS M1 / M2 / M4** (`VmHWM`, MB):
  - **Raw AlienWeb (`web`):** 40.9 / 37.0 / **13.8**
  - **AlienMVC (`mvc`):** 49.2 / 31.1 / 25.9
  - **AlienMVC / Raw:** --
  - **Go 1.27.3:** **17.3 / 17.4** / 17.8
  - **Bun 1.3.11:** 131.7 / 118.9 / 137.9
  - **Node.js v24:** 214.4 / 184.4 / 175.8
  - **Python 3.9 + SQLite:** 98.7 / 98.0 / 98.4*
- **Peak RSS M3 writes** (`VmHWM`, MB):
  - **Raw AlienWeb (`web`):** 254.9
  - **AlienMVC (`mvc`):** 271.0
  - **AlienMVC / Raw:** --
  - **Go 1.27.3:** 139.4
  - **Bun 1.3.11:** 344.7
  - **Node.js v24:** 315.7
  - **Python 3.9 + SQLite:** **98.3***
- **Matched Bench App LOC** (`wc -l`):
  - **AlienMVC (`mvc`):** **211**
  - **Raw AlienWeb (`web`):** 437
  - **AlienMVC / Raw:** **2.1x smaller**
  - **Go 1.27.3:** 509 (2.4x)
  - **Bun 1.3.11:** 396 (1.9x)
  - **Node.js v24:** 396 (1.9x)
  - **Python 3.9 + SQLite:** 393 (1.9x)
- **Cold Compile** (`results.json`):
  - **AlienMVC (`mvc`):** 122,601 ms
  - **Raw AlienWeb (`web`):** 33,143 ms
  - **AlienMVC / Raw:** --
  - **Go 1.27.3:** 491 ms
  - **Bun 1.3.11:** n/a
  - **Node.js v24:** n/a
  - **Python 3.9 + SQLite:** n/a

</details>

**Methodology notes:**
- `*` Python sums 4 worker processes (`VmHWM` is an upper bound due to shared CoW pages).
- **Per-arm storage & cookies**: AlienMVC and Raw AlienWeb run full MVCC transactions (`db.store` + `db.rowpack`) + ChaCha20-Poly1305 AEAD (`30-81 B` compact payload, `39 B` typical for anonymous sessions); Go uses `sync.RWMutex` slices + AES-256-GCM; Bun and Node.js use `worker_threads` + AES-256-GCM; Python uses SQLite WAL (`synchronous=OFF`) + stdlib SHA-256-CTR + HMAC-SHA256.
- **Response sizes & reuse**: see [`bench/web/mvc/README.md`](../../bench/web/mvc/README.md) for exact response body sizes (`20,201 B` M1, `7,134-8,134 B` M2, `678 B` on both Raw AlienWeb and AlienMVC M4 / `625 B` Go/Bun/Node/Python M4) and reconnect counts (**`0`** across all 6 arms and all 120 samples).
- **`SafeHtmlBuilder` microbenchmark**:
  - SIMD-accelerated `html-dx-render-flat` `defview` M1: **`32.8 us/page`** (`32.6-33.1 us`, **`30,523 pages/s`**).
  - Deferred `TablePage`: `14.3 us/page` (`14.1-14.5 us`, `69,847 pages/s`).
  - `HtmlNode` tree: `50.1 us/page` (`50.0-50.5 us`, `19,971 pages/s`).
  - Imperative `SafeHtmlBuilder`: `66.8 us/page` (`66.4-67.9 us`, `14,970 pages/s`).

### Key Takeaways & Active WIP

- **Full-stack throughput (Raw AlienWeb #1 / AlienMVC #2 across all 4 workloads):**
  - **M1 SSR Index:** **45,807 req/s** Raw AlienWeb / **42,197 req/s** AlienMVC (**9.78x-10.61x** Go, **1.58x-1.71x** Bun, **3.58x-3.89x** Node.js, **4.99x-5.41x** Python).
  - **M2 Bearer JSON:** **124,492 req/s** Raw AlienWeb / **117,919 req/s** AlienMVC (**2.33x-2.45x** Go, **1.19x-1.26x** Bun, **3.05x-3.22x** Node.js, **5.73x-6.05x** Python).
  - **M3 MVCC writes:** **146,704 req/s** Raw AlienWeb / **142,011 req/s** AlienMVC (**1.23x-1.27x** Go non-MVCC slice, **4.06x-4.19x** Bun, **6.55x-6.77x** Node.js, **12.76x-13.18x** Python).
  - **M4 `422` SSR:** **257,104 req/s** Raw AlienWeb / **203,273 req/s** AlienMVC (**2.57x-3.26x** Go, **1.99x-2.52x** Bun, **6.67x-8.44x** Python, **9.97x-12.61x** Node.js).
- **Tail latency:** Raw AlienWeb and AlienMVC take **#1 and #2 lowest `p99`** on every single workload: M1 (`1,151 / 1,423 us`), M2 (`605 / 726 us`), M3 (`619 / 595 us`), and M4 (`408 / 428 us`).
- **Memory footprint:** **`13.8-40.9 MB`** (Raw AlienWeb) and **`25.9-49.2 MB`** (AlienMVC) peak RSS across M1/M2/M4, with `0` keep-alive reconnects across `5,031,396` AlienMVC and `5,790,593` Raw AlienWeb measured requests. Trailing M1/M2/M3 RSS rows vs Go/Python are tracked as Active WIP.
- **Honest abstraction tax:** lifting `web.view`, `web.data/DataPool`, `db.rowpack/defrowpack`, `web.mw`,
  and `json` streaming into the shared base layers gives Raw AlienWeb full peak performance as the
  lower-level layer under matching 28/28 conformance, byte-identical M1/M2/M4 responses (`678 B = 678 B` on
  M4), and matching preflight, CSRF, `WWW-Authenticate: Bearer`, `_method` override (`405`/`400`), and
  validation rules (see `bench/web/mvc/README.md` for the two stricter Raw error-edge behaviors), while
  AlienMVC retains **92-97%** of Raw AlienWeb speed on M1-M3 (and **79%** on M4, where AlienMVC runs its
  full `DrainCoord` + `defcontroller`/`defroutes`/Changeset/CSP-nonce pipeline) in **2.1x fewer LOC** (`211`
  vs `437`).
