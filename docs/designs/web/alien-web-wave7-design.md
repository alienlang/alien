# AlienWeb + AlienMVC Wave 7: Production Batteries Design Specification

> **Status:** Shipped / Archived Historical Design Record (v16.0; `web.compress`, `web.compress_req`, `web.cache`, `web.ratelimit`, `mvc.openapi`, and Lean 4 safety models `W7-M1..W7-M4` landed on `main`; live user and internals docs live in [`docs/web.md`](../../web.md), [`docs/mvc.md`](../../mvc.md), [`docs/web-internals.md`](../../web-internals.md), and [`docs/internals.md`](../../internals.md)).
> **Related docs:** [Wave 6 Production Batteries](alien-web-wave6-design.md), [Wave 8 Production Batteries](alien-web-wave8-design.md), [AlienWeb Design](alien-web-design.md), [AlienWeb User Guide](../../web.md), [AlienMVC Design](alien-mvc-design.md), [AlienMVC User Guide](../../mvc.md), [Cryptography Architecture](../../cryptography.md), [ACR Runtime](../../acr.md), [Verification & Security](../../verification-and-security.md), [Codebase Size Policy](../compiler/refactoring-plan.md)

Wave 7 adds three strictly opt-in production batteries on top of AlienWeb (`lib/web/`) and AlienMVC (`lib/mvc/`):

1. **BREACH-safe compression:** shared RFC 9110 `Accept-Encoding` negotiation, compression only on routes affirmatively classified as secret-free (never weaker than legacy `mw-gzip`), a single owner for representation selection and conditional evaluation, byte-accurate validators, startup-verified pre-compressed static variants, and request decoding bounded in input, output, and work.
2. **Bounded caching, conditional HTTP, and GCRA rate limiting:** a pure S3-FIFO + TTL cache whose memory cap covers live entries, ghosts, stale queue slots, and namespace records behind a fixed bounded-slot actor gate; RFC 9110 validators with transactional unsafe-method `RowPrecondition` pins and typed precondition failures; and an exact-integer GCRA rate limiter with per-policy isolated tables resistant to key sprays and overflow bypasses.
3. **Drift-checked AlienMVC OpenAPI 3.1:** a bridge from `defschema`, `defroutes`, and MVC auth configuration into `web.openapi` with macro-time secret-field exclusion, hand-written schema auditing, and `alien-mvc gen openapi|client --check` artifact drift detection.

Every pure decision core compiles under `--caps none --strict-types` and `--target wasm32`; every I/O or actor concern lives in a separate `--acr` shell. A `defapp` without `:ext` expands identically to pre-Wave 7 code. The only deliberate default-path changes are the static bundle conformance fixes in Section 3.5 and the shared `DB-I61-MAX` overflow guard on MVC sequence allocators (failing closed with `DbErrRange` / `RepoErrValidation` instead of wrapping to `DB-I61-MIN`).

---

## 1. Executive Summary, Verified Foundations, Goals & Non-Goals

### 1.1 Verified In-Tree Foundations (Inspected Before Design)

Wave 7 builds directly on audited live modules in `lib/`:

- **`lib/deflate.aln` (pure):** `deflate`/`zlib`/`gzip` encoders (`-compress-level`) and output-capped decoders (`-decompress-limit`). Because existing decoders did not cap zero-output dynamic blocks or multi-member churn, Section 3.6 adds budgeted single-member entry points.
- **`lib/zstd.aln` (pure, decode-only):** `decompress-limits` and `decompress-budgets`. Section 3.6 adds single-frame budgeted decoding; no Zstandard encoder is added.
- **`lib/web/mw.aln` (pure):** `response-sensitive-p` (blocking credentialed requests and cookie/auth/CSRF responses), legacy `mw-gzip`, `mw-security-headers` (header-replacing), and `mw-jwt-auth` (stamping verified principals downstream into `ReqEnv`).
- **`lib/web/static_bundle.aln` (pure):** pre-encoded static asset serving upgraded in Section 3.5 to share `web.http_cond` negotiation, strict `If-Match` / `If-None-Match` parsing, weak derived variant tags, tagged strong variants, canonical `Vary` merging, and clean stale-entry clearing on base replacement.
- **`lib/web/openapi.aln` (pure):** OpenAPI 3.1 JSON, TypeScript/Alien clients, and zero-JS `SafeHtml` docs extended additively with `SecApiKeyCookie`, `OaEmitOpts`, and `OaRespShape`.
- **`lib/mvc/{core,schema,router,changeset,model,repo_fast,app,app_unified,controller,transport_core}.aln`:** schema/route macros, transactional `RowPrecondition` writer with group commit, unified/legacy listeners, and `web.types` / ACR runtime primitives (`acr-tcp-peer-addr`, registration-free `rt_acr_pid_alive`, per-actor nurseries).
- **Proof runner (`bench/verify/run_verify.aln`):** enforces `#eval` bans, synthetic `#print axioms` audits, and pinned model/vector freshness for Init-only Lean 4.36.0 files.

### 1.2 Wave 7 Batteries

- **Battery 1: BREACH-safe compression (Section 3):** `web.http_cond`, `web.compress_core`, `web.conditional`, `web.compress` (response-only), `web.compress_static`, `web.compress_req` (request-only), plus additive budgeted decoders in `deflate` / `zstd` and conformance fixes in `web.static_bundle`.
- **Battery 2: cache, conditional HTTP, GCRA (Section 4):** pure cores `web.cache_core`, `web.cache_http`, `web.ratelimit_core`, `mvc.ext_core`; `--acr` shells `web.cache`, `web.ratelimit`, `mvc.cache_repo`, `mvc.ratelimit`, `mvc.model_pin`; additive Writer queries/leases/pinned commands in `mvc.model`, typed `DbErrPrecondFailed` / `RepoErrPrecondFailed`, and the data-driven `MvcExtOpts` seam in `mvc.app` / `mvc.app_unified`.
- **Battery 3: OpenAPI bridge (Section 5):** additive `:secret` + API projection in `mvc.schema`, `ApiFieldMeta` in `mvc.core`, `cs-errors->json-redacted` in `mvc.changeset`, cookie/shape/emit extensions in `web.openapi`, pure bridge `mvc.openapi`, and `alien-mvc gen openapi|client` in `tools/mvc/alien_mvc.aln`.

### 1.3 Non-Goals & Architectural Boundaries

1. **Zero `src/` edits and zero crypto edits:** Wave 7 touches only `lib/`, `tools/`, `tests/`, `bench/verify/`, `Makefile`, and `docs/`, calling only existing public `crypto` exports (`sha256`, `sha256-hex`, `hmac-sha256`, `ct-eq`, `hex-encode`).
2. **Strict opt-in and bounded import growth:**
   - `web.types`, `web.mw`, and `web.server` gain zero new imports.
   - `web.static_bundle` gains only `web.http_cond`; `web.openapi` gains only `web.types`; `mvc.app` gains only `mvc.ext_core`.
   - Response compression (`web.compress`) and `mvc.app` never transitively import `zstd` or `web.compress_req`.
   - `defapp` without `:ext` expands identically to `mvc.app/mvc-serve-routes`.
3. **No dynamic `zstd` or `br` encoding, no streaming compression, no cluster-wide rate limiting, and no full RFC 9111 shared proxy cache** (Wave 8 adds Brotli decoding and streaming compression).
4. **Legacy `mw-gzip` unchanged and mutually exclusive:** MVC boot rejects `MvcAppCfg.gzip = t` alongside `MvcExtOpts.resp-encode`; `MvcAppCfg` stays at 19 fields.
5. **Fixed actor topologies and zero per-call monitors:** all shards, two-actor slots, gates, supervisors, and persistence writers are spawned once at startup with one monitor registration per actor and registration-free `rt_acr_pid_alive` liveness probes.
6. **Wave R0 size discipline:** every touched `lib/` file stays `<= 2,000` LOC, every `tools/` file `<= 3,000` LOC, every function `<= 150` LOC, zero new ratchet entries, zero closures crossing actor mailboxes.

### 1.4 Known Issues & Deferred Transport Framing

1. **Resolved in Wave 7.5 (`RespHeadLen` bodyless MVC `HEAD` framing):** `web.types` added `(RespHeadLen (byte-len i64))` so `private-response` carries the exact `GET` byte length (or `-1` to omit `Content-Length`) across H1, H2, and H3 without emitting a bogus `Content-Length: 0`. `RespHeadLen` counts as bodyless in `cnd/bodyless-head-p`, keeping all Section 3.4 rules intact (pinned by `tests/mvc/mvc_w75_range_head_test.aln` and `tests/web/w75_transport_rfc_test.aln`).
2. **Empty peer addresses on two transports:** Wave 6.5 wired `WebReq.peer-addr` in `web.server` and `web.tls_split` (including unified MVC), whereas legacy MVC H1 and H3 pass `peer-addr = ""`, leaving per-IP network keys mapped to `KeyAnonymous` on those transports.
3. **Encoded bodies on default and upload paths:** the default MVC parser ignores `Content-Encoding`, and Wave 6 pre-body upload hooks are expected to answer `415` when `req-content-coding-identity-p` is false.

---

## 2. Module Layout, Import DAG & Purity Gate

### 2.1 Import DAG (Acyclic, Verified by the Wave 7 Static-Gate Test)

```text
New pure modules (--caps none --strict-types, --target wasm32):
  web.http_cond       <- result, web.types
  web.compress_core   <- result, web.types, web.html, web.mw, web.router, web.http_cond, deflate, crypto
  web.conditional     <- result, web.types, web.mw, web.http_cond, crypto, compress_xxh
  web.compress        <- result, web.types, web.html, web.mw, web.http_cond, compress_core, conditional
  web.compress_static <- result, web.static_bundle, web.http_cond, compress_core, conditional, deflate, zstd
  web.compress_req    <- result, web.types, web.mw, web.http_cond, deflate, zstd
  web.cache_core      <- result
  web.cache_http      <- result, web.types, web.html, web.mw, web.http_cond, compress_core, cache_core
  web.ratelimit_core  <- result, web.types, cidr, crypto
  mvc.ext_core        <- result, web.types, web.http_cond, compress_core, web.compress, mvc.core
  mvc.openapi         <- result, json, mvc.core, mvc.types, mvc.transport_core, web.types, web.html, web.openapi

New --acr shells:
  web.cache           <- result, cache_core, cache_http, web.mw, web.types, compress_xxh, acr_net, acr_supervisor
  web.ratelimit       <- result, ratelimit_core, web.mw, web.types, web.http_cond, web.proxy, crypto, acr_net, acr_supervisor
  mvc.cache_repo      <- result, web.cache, cache_core, mvc.core, mvc.model, mvc.migrate, db.types, acr_net, acr_supervisor
  mvc.ratelimit       <- result, ratelimit_core, web.ratelimit, web.http_cond, mvc.app, crypto, acr_net, acr_supervisor
  mvc.model_pin       <- result, mvc.core, mvc.model, mvc.changeset, db.types, web.http_cond

Additive edits:
  deflate, zstd, zstd_seq, mvc.app_unified, mvc.transport_core, mvc.model, mvc.repo_fast,
  mvc.schema, mvc.core, mvc.changeset, db.types, mvc.migrate, mvc.controller (zero new imports)
  web.static_bundle (+ web.http_cond), web.openapi (+ web.types), mvc.app (+ mvc.ext_core)
```

- No `web.*` module imports `mvc.*`; no pure module imports `web.proxy`, `web.unified`, `mvc.model`, `mvc.app`, or `acr_*`.
- `mvc.app` references compression strictly via `mvc.ext_core` wrappers and never transitively reaches `zstd` or `web.compress_req`.

### 2.2 Wave 7 Static Gates (Run on Every Wave 7 Change)

Enforced by `tests/web/w7_static_gates_test.aln` in `make test`:

- Compile all 11 pure modules under `--caps none --strict-types` and `--target wasm32 --out-obj`.
- Verify acyclic `lib/**` import DAG, strict `web.compress` / `mvc.app` exclusion of `zstd` and `web.compress_req`, exact single-edge additions on `web.static_bundle` / `web.openapi` / `mvc.app`, and zero `mvc.` imports under `lib/web/`.
- Verify crypto boundary (`sha256`, `sha256-hex`, `hmac-sha256`, `ct-eq`, `hex-encode` only), byte-identical `defapp` expansion without `:ext`, byte-identical `openapi_oidc_test.aln` golden output, and Phase 0 size caps with zero new ratchet entries.

---

## 3. Battery 1: BREACH-Safe Compression

### 3.1 `Accept-Encoding` Negotiation (`web.http_cond`, Shared With the Static Bundle)

- Collects all `Accept-Encoding` lines via `wt/req-headers-all` and joins with `,` (uniform across H1, H2, and H3).
- Enforces `AE-MAX-BYTES = 1024` and `AE-MAX-MEMBERS = 16`; oversize headers yield `AeOversize` and negotiate `identity`.
- Case-insensitive tokens (`x-gzip` aliases `gzip`); malformed weights record `q = 0` so `*` cannot re-enable the coding; duplicate codings take the lowest `q`.
- Unlisted `identity` receives `IDENTITY-IMPLICIT-Q = 1` (lowest positive weight). Ties break by `br > zstd > gzip > deflate > identity`. If every candidate has `q = 0`, Wave 7 intentionally falls back to `identity` rather than emitting `406`.

### 3.2 Route Classification and the BREACH Floor (CVE-2013-3587)

```lisp
(data CompressPolicy
  (CompressNever)                                  ;; default
  (CompressPublic (reason str))                    ;; identical for all clients, secret-free
  (CompressExplicitOptInNoSecrets (reason str)))   ;; non-HTML per-client secret-free opt-in
(struct RouteKey (method str) (pattern str))
(struct CompressRoute (prefix str) (policy CompressPolicy) (audited (list hc/RouteKey)))
```

- **Tier 1 non-overridable floor (`compress-floor-blocked-p`):**
  1. Legacy `mw/response-sensitive-p req env resp` (authenticated/principal/TLS peer cert/`Authorization`/`Proxy-Authorization`/`Cookie`, or response `Set-Cookie`/`WWW-Authenticate`/`X-CSRF-Token`/`X-AW-Grant`).
  2. Response `Proxy-Authenticate` or `Cache-Control: no-transform`.
  3. Multi-part deferred `RespHtml` (`safehtml-part-count > 1`).
  4. Defense-in-depth byte scan (`COMPRESS-SECRET-MARKERS`, case-insensitive, double- and single-quoted) for `name="u-_csrf"`, `name="_csrf"`, `name="u-csrf_token"`, `name="csrf_token"`, `name="u-csrf-token"`, `name="csrf-token"`, and `id="aw-csrf"`.
- **Tier 2 floor (`compress-sensitive-p`):** `Cache-Control` `private` or `no-store` (overridable only by `CompressExplicitOptInNoSecrets`). HTML representations compress strictly under `CompressPublic`.
- **Route inventory audit (`compress-routes-validate`):** prefixes match strictly on segment boundaries (`path-prefix-match-p`, validated free of `//`, `.`, `..`, `%`, trailing `/`). Every inventory `RouteKey` whose pattern can match under a classified prefix must appear explicitly in `audited` (separating `GET` from explicit `HEAD` routes).
- **`HEAD` certification (`head-certified`):** admitted only for `GET` inventory keys with no explicit `HEAD` route, policy `CompressNever`, not in `session-routes` (session routes can renew cookies on `GET` only), and no configured `resp-filter` in MVC.

### 3.3 Canonical `Vary` and Validators

- **`vary-merge` (`web.http_cond`):** splits all `Vary` lines, folds any `*` to a single `Vary: *`, otherwise emits one case-insensitively deduplicated `Vary` header preserving first spelling. Merged on every compression-eligible response (including identity and `304` outcomes) and on bodyless `HEAD` responses whose route policy is not `CompressNever`.
- **`EtagMode`:**
  - `EtagWeaken` (default): all compression-eligible representations carry weak `W/"x"`, allowing `304` decisions before encoding.
  - `EtagVariantHash` (opt-in): compressed bytes receive byte-hashed `etag-strong`; identity keeps its handler or generated strong tag (requires encoding before precondition checks).
- Dynamically compressed responses strip `Accept-Ranges`, `Content-Digest`, `Repr-Digest`, and duplicate `Content-Length` headers.

### 3.4 Representation Selection and Preconditions Under One Owner (`web.compress_core`, `web.compress`)

- **`compress-decide` (pure, zero encoding):** rejects in order (1) `CompressNever`, (2) Tier 1 floor, (3) Tier 2 floor, (4) non-public HTML, (5) non-`GET`/`HEAD`, bodyless statuses (`1xx`/`204`/`304`), `Range`/`If-Range`, `206`/`Content-Range`, (6) existing `Content-Encoding`, (7) non-allowlisted MIME (`text/*`, JSON/JS/XML/Wasm/manifest/SVG/`+json`/`+xml` only, minus `extra-skip-mimes`), (8) unsupported body source or length outside `[min-bytes, max-input-bytes]` (defaults `1024..262144`), (9) negotiated `identity`.
- **`compress-encode`:** encodes with `gzip-compress-level` or `zlib-compress-level` (level `1..6`, default `1`) and skips unless output is strictly smaller.
- **Single-owner rule (`compress-select` + `compress-result-apply`):** on owned requests (`GET`/`HEAD` without `Range` or `If-Range`), the compressor strips inbound `If-Match`/`If-None-Match` (`compress-strip-validators`) before invoking inner handlers, evaluates preconditions against the selected representation on `2xx` responses, and applies the opaque `CompressResult`. `mw-conditional` is strictly for stacks without `mw-compress` and is never stacked with it.
- **Conditional outcomes:** `304` (`resp-not-modified`) is suppressed whenever `Set-Cookie` appears in headers or trailers; `412` (`resp-precondition-failed`) preserves all `Set-Cookie`, `Cache-Control`, and security headers and strips `Content-Encoding`/`ETag`/`Vary`.
- **Bodyless `HEAD`:** never receives a generated `ETag`; keeps a handler `ETag` (and evaluates preconditions against it) strictly on a validated `head-certified` `CompressNever` route; otherwise strips `ETag` and passes through as `200`.

### 3.5 Pre-Compressed Static Variants and Static Conformance Fixes

Additive conformance fixes in `web.static_bundle` (importing `web.http_cond`):

1. Adds `"zstd"` variant support with tie order `br > zstd > gzip`.
2. Adopts `http_cond/ae-parse` and `ae-negotiate` (all lines, lowest duplicate `q`, 16-member cap).
3. Evaluates `If-Match` (`412` on mismatch/malformed) and strict `If-None-Match` parsing (`W/*` / `w/` / mixed `*` rejected as `IfMalformed`).
4. Weakens legacy derived variant tags to `W/"<tag>-<enc>"` so `If-Range` requires explicit tagged variants.
5. Adds `static-bundle-add-encoded-tagged` for caller-trusted distinct strong variant tags.
6. Clears stale encoded variants (and stale in-memory `contents` on manifest replacement) when replacing a base asset.
7. Uses `http_cond/vary-merge` for a single canonical `Vary` header.

`web.compress_static/static-bundle-add-precompressed` requires in-memory identity bytes, generates and round-trip verifies `gzip`, startup-verifies offline `zstd` variants via `zstd/decompress-limits` (8 MiB window cap), and registers strictly smaller variants with byte-hashed `etag-strong` tags. Unverified `br` variants remain legacy weak-tagged.

### 3.6 Bounded Request Body Decoding (`web.compress_req`)

```lisp
(struct ReqDecodeCfg
  (max-compressed-bytes i64) ;; 1..1048576, default 262144
  (max-decoded-bytes i64)    ;; 64..4194304, default 1048576
  (max-ratio i64)            ;; 1..1024, default 100
  (max-empty-blocks i64)     ;; 0..64, default 8 (zero-output table-building blocks)
  (allow (list Coding))      ;; non-empty subset of gzip, deflate, zstd
  (zstd-window-bytes i64))   ;; 1024..8388608, default 8388608
(data ReqDecodeErr (DecodeInputTooLarge) (DecodeOutputLimit) (DecodeWorkBudget)
                   (DecodeCorrupt) (DecodeTrailing) (DecodeUnsupported (what str)))
```

- **Algorithm (`req-decode` / `req-decode-body` / `mw-decompress-req`):**
  1. Collect and split all `Content-Encoding` lines (uniform across H1/H2/H3), drop `identity` tokens (returning `ReqDecodePass` / `BodyIdentity` if empty), reject `> 1` coding or disallowed coding with `415` (`Accept-Encoding` allowlist header on disallowed coding).
  2. Reject empty body on non-identity coding (`400 DecodeCorrupt`) and `len(body) > max-compressed-bytes` (`413 DecodeInputTooLarge`).
  3. Compute overflow-safe `cap = max(64, min(max-decoded-bytes, max-ratio * len(body)))`.
  4. Run single-member/single-frame budgeted decoders (`deflate/gzip-decompress-single`, `deflate/zlib-decompress-budget`, `zstd/decompress-frame-budget`), rejecting trailing bytes, skippable/second frames, dictionaries, oversize windows, excess empty table-building blocks (`max-empty-blocks`), excess data blocks (`1 + cap / 1024`), and excess zstd sequences (`cap / 3 + 1`).
  5. Map `DecodeInputTooLarge` / `DecodeOutputLimit` to `413` and `DecodeWorkBudget` / `DecodeCorrupt` / `DecodeTrailing` / `DecodeUnsupported` to `400`.
  6. On success, replace body with decoded bytes, strip `Content-Encoding`, `Content-Digest`, `Repr-Digest`, and all `Content-Length` lines (emitting one exact `Content-Length`).
- **Allocation and arena precondition:** decoding threads one unique `!strbuf` pre-sized to `min(cap, max(64, 4 * len(body)))`, bounding builder allocation to `B(cap) < 5 * cap + 32 * (G + 1)` plus measured fixed table/zstd scratch (`T + Z + N-blk * A-blk`) whenever called outside `with-arena` (or with a matching arena-epoch builder). Legacy MVC H1 bypasses connection/turn arenas when `MvcExtOpts.body-decode` is active; `web` handlers and unified MVC open no arenas.

### 3.7 Exported API Summary

- `web.http_cond`: `Coding`, `AeParse`, `ae-parse`, `ae-negotiate`, `vary-merge`, `path-prefix-valid-p`, `path-prefix-match-p`, `RouteKey`, `EtagTag`, `etag-parse`, `etag-strong-eq`, `etag-weak-eq`, `IfList`, `if-list-parse`, `CondState`, `CondOutcome`, `cond-eval`, `CondObserved`, `TableIdentity`, `WritePin`, `CondWritePlan`, `cond-write-plan`, `WriteErrKind`, `cond-write-error-status`, `BodyRewrite`, `EtagGen`.
- `web.compress_core`: `CompressPolicy`, `CompressRoute`, `CompressRouteSet`, `compress-routes-validate`, `compress-route-policy`, `EtagMode`, `CompressCfg`, `compress-cfg-validate`, `CompressPlan`, `CompressDecision`, `COMPRESS-SECRET-MARKERS`, `compress-floor-blocked-p`, `compress-sensitive-p`, `compress-secret-signal-p`, `compressible-mime-p`, `html-repr-p`, `route-inventory`, `compress-decide`, `compress-encode`.
- `web.conditional`: `etag-strong`, `etag-weak-fast`, `etag-of-version`, `etag-gen-apply`, `mw-conditional`, `resp-not-modified`, `resp-precondition-failed`.
- `web.compress` / `web.compress_static` / `web.compress_req`: `CompressEncoder`, `compress-encoder-make`, `compress-owned-request-p`, `compress-strip-validators`, `compress-select`, `compress-result-apply`, `mw-compress`, `resp-filter-chain`, `static-bundle-add-precompressed`, `req-decode`, `req-decode-body`, `mw-decompress-req`, `req-content-coding-identity-p`.

---

## 4. Battery 2: Bounded Cache, Conditional HTTP & GCRA Rate Limiting

### 4.1 Pure Bounded Cache Core (`web.cache_core`)

- **Injective keys:** `CacheKey (tenant ns key)` encodes as `<len>:<bytes>` framing (`cache-key-encode` with exact inverse `cache-key-decode`).
- **Retained-byte cap:** `CacheCfg` bounds `max-entries`, `max-bytes` (covering live entries + 64 B overhead, ghosts + 48 B overhead capped at `GHOST-RESERVE = max-bytes / 8`, stale queue slots + 32 B overhead, and namespace records + 48 B overhead), `max-value-bytes`, `max-key-bytes`, `small-pct`, `ghost-entries`, `default-ttl-ms`, `max-ttl-ms`, and `evict-budget`. Validation guarantees a maximal entry plus namespace record fits in `max-bytes - GHOST-RESERVE`.
- **S3-FIFO + TTL operations:** all calls guard `0 <= now-ns < 2^59`. `cache-get` expires entries with `expires-ns <= now-ns` and caps `freq <= 3`. `cache-put` deletes an existing key first (preserving its queue and `freq` without self-eviction), runs up to `evict-budget` S3-FIFO steps (strictly decreasing potential `Phi = sum_S(1 + [freq>=1]) + sum_M(freq + 1) + stale`), and returns `CachePutBusy` if exhausted.
- **Synchronous namespace purge (`cache-purge-ns`):** increments the `(tenant, ns)` epoch in `O(log n)` so existing entries become logically absent immediately while staying byte-charged until reclaimed by eviction, `cache-reclaim`, or `cache-sweep`.

### 4.2 HTTP Validators & Conditional Requests (`web.http_cond`, `web.conditional`)

- **ETag helpers (`web.conditional`):** `etag-strong` (128-bit truncated SHA-256 hex), `etag-weak-fast` (`W/"<16 hex xxh64>"`), and `etag-of-version` (`"v<tid>.<pk>.<ver>"` for `TableSeqPk` tables only).
- **Strict `IfList` parsing (`if-list-parse`):** joins all lines, enforces uppercase `W/`, forbids mixed `*` and `W/*`, caps at 64 tags and 4096 B. `cond-eval` implements RFC 9110 Section 13.2.2 over `CondState` (`CondAbsent | CondPresent (? EtagTag)`).
- **Transactional unsafe-method preconditions (`cond-write-plan` + `mvc.model_pin`):**
  - Header syntax is checked first (`If-Match` malformed -> `412`; unsafe `If-None-Match` malformed -> `400`).
  - `TableSeqPk` tables reject absent observations (`412` if `If-Match`, else `404`) and pin `PinRowVersion ver` (`(tid pk ver -1 DbNull)`).
  - `TableCallerPk` tables reject ABA by never pinning `row-ver`; instead `defmodel` accepts `(:etag-col <col> :etag-of <fn>)` (non-pk, non-permitted, non-exposed `str` column hashed from Writer-invariant fields) and pins `PinRowTag tag` (`(tid pk -1 etag-col (DbText tag))`) or `PinAbsent` (`expected-ver = 0`), while the Writer atomically computes monotonic `row-ver = stored + 1` (or `1`) and returns `RepWriteBatchVer`.
  - **Typed failure (`WriterWriteBatchPinned`):** bypasses group commit (`drain-async-writes` stop arm), checks `pins` inside the commit transaction, and reports failed pins as `DbErrPrecondFailed` -> `RepoErrPrecondFailed` -> `412`, distinct from unique/auto-PK `RepoErrConflict` (`409`) and `RepoErrNotFound` (`404`) with zero re-read window.

### 4.3 Validated `Cache-Control` Builder (`web.cache_http`)

`cache-control-build` validates `CacheDirective` lists into canonical order: rejects duplicates, `CcPublic` + `CcPrivate`, `CcNoStore` combined with directives outside `CcPrivate`/`CcNoTransform`, `CcImmutable`/`CcStaleWhileRevalidate`/`CcStaleIfError` without `CcMaxAge >= 1`, `CcSMaxAge` with `CcPrivate`, and out-of-range seconds (`0..31536000`).

### 4.4 Cache Actor Shell & Response Cache (`web.cache`, `web.cache_http`)

- **Fixed bounded-slot actor topology:** `cache-start` validates `/proc/self/environ` limits (`ALIEN_ACR_MAX_LIVE`, `ALIEN_ACR_MAX_MBOX`) and spawns once: `shards` (`1..16`) shard actors (reading `acr-monotonic-ns` locally), `K` (`1..256`) two-actor slots (`slot-call` caller-facing filter + internal `slot-ctl` that owns shard requests), one `gate` holding a FIFO free-slot pool and monotonic `bind-id` counter, and one `supervisor` monitoring each actor once at start.
- **Bounded mailboxes & liveness:**
  - Every API call validates key/value/TTL bounds before sending.
  - Callers send 64 B `CacheAsk` tickets to the gate, receive `CacheBound` with `(bind-id, call-pid, ctl-pid, clamped-deadline)`, send one `CacheCall` to `slot-call`, and wait in `<= 10 ms` slices probing `slot-ctl` via `rt_acr_pid_alive`.
  - Gate probes both halves of a slot before binding and before re-queuing on `CacheFree`, permanently retiring any slot with a dead half.
  - `slot-call` forwards at most one matching live-caller `CacheCall` before `bd = bind + min(call-timeout-ms, 1000 ms)` and rejects late calls with `CacheStale`.
  - `slot-ctl` sends at most one request per target shard (hard-bounding shard mailboxes to `K + persist-window + 64` and `slot-ctl` mailboxes to `2 * shards + 5`), tags replies with shard index `sid`, drains stale messages, and returns its permit via retried `CacheFree`.
- **Response cache (`mw-response-cache` + `response-cache-validate`):**
  - Default `web` stack order: `mw-security-headers -> [mw-ratelimit-network] -> mw-jwt-auth -> mw-ratelimit-principal -> mw-decompress-req -> mw-compress -> mw-response-cache -> handler`.
  - Consulted only for segment-matched `routes`; `HEAD` hits only on routes certified `head-equivalent-to-get = t` (rejected if an explicit `HEAD` route exists) and `HEAD` misses never store.
  - `CacheShared` requires uncredentialed requests and public cacheable `200` identity responses free of `Set-Cookie`, secret markers, CSP nonces, `Content-Encoding`, `Vary: Accept-Encoding`, `Vary: *`, `private`/`no-store`/`no-cache`/`max-age=0`.
  - `CachePerPrincipal` requires verified `reqenv-authenticated`/`reqenv-principal`, non-empty `realm`, and pure pre-lookup `authz` scope callback, and always writes with `persist = nil`.
  - Keys frame every component (`scope`, `realm`, `principal`, `authz-scope`, `scheme`, `authority`, `path`, `query`, and per-line `Vary` headers); envelopes use magic `AWC1` with `SafeHtml` provenance flag.

### 4.5 Optional Persistence Adapter (`mvc.cache_repo`, `--acr`)

- **Binary-safe schema & byte ceilings:** `cache-repo-table-meta` defines `(id i64 pk, ckey bytes unique, stns bytes indexed, value bytes, expires-unix-ms i64)` on `table-id >= 10`. Enforces `PERSIST-MAX-VALUE-BYTES = 2 MiB`, `PERSIST-MAX-ROW-BYTES = 3 MiB`, and `PERSIST-MAX-BATCH-BYTES = 16 MiB` across both solo WAL write batches (`repo-write-batch-solo`, excluded from group commit) and bounded authoritative Writer read pages (`repo-compound-read-writer`).
- **Serialized, exclusive attach & fail-closed rollback:**
  - Gate state machine (`'unattached -> 'attaching -> 'attach-dirty -> 'attached | 'detached | 'attach-failed`) combined with Writer-held `repo-table-lease`, Writer-verified `repo-table-info` (exact schema, unique indexes, and effective `DurableTier2Sync` mode), and supervisor-confirmed per-shard writer registration (`CacheAttachWriter` / `SupWriterMonitored` / `PersistWriterStart`).
  - Failed attach follows two strict rollback orders (`lib/mvc/cache_repo.aln`):
    - **Terminal path** (after any row was loaded into a shard or `CacheAttachOpen` was attempted): (1) confirm gate close first via `CacheAttachFailed` (waiting **uncapped** with paced backoff once an `Open` may have been enqueued until confirmed `'attach-failed`, `Err 'detached`, or dead gate; capped at 5 s if no `Open` was enqueued, or skipped when `'sup-dead` already confirmed close), (2) detach every shard to `'stopped`, (3) stop writers and confirm exits, (4) release lease only after every writer exit is confirmed (leaving lease held if unconfirmed).
    - **Pre-load / pre-open retryable path:** (1) detach shards to `'stopped` (only if `Dirty` or a writer was confirmed), (2) stop writers and confirm exits, (3) if all writers exited, release the table lease first and then send `CacheAttachAbort` (returning `'attaching` to `'unattached`, or `'attach-dirty` to `'attach-failed`); if any writer exit cannot be confirmed, keep the lease held and send `CacheAttachFailed` instead.
  - Warm start scans the full 61-bit PK domain, validates `cache-key-decode`, repairs canonical `stns` shard tags, raises `_mvc_seq` via `repo-table-seq-floor` (failing closed at `DB-I61-MAX`), and opens admission atomically on `CacheAttachOpen`.
- **Shard-scoped writers, invalidation & liveness:** one writer actor per shard owns only that shard's rows; shards probe writer liveness at `<= 50 ms` deadlines (`next-writer-probe-ns`) independent of `down` delivery. Deletes and purges always apply immediately in memory (never blocked by dead/full writers, returning `CacheWriteMemoryOnly` when disk confirmation is absent); persistent puts fail closed when the writer is unusable or window-full. Confirmed deletes/purges cancel buffered puts and delete committed rows in bounded pages before acknowledging `CacheWriteDone`. Timed-out slots complete an explicit `CachePersistAbandon` / `CacheAbandonDone` handshake before freeing.

### 4.6 Exact-Integer GCRA (`web.ratelimit_core`)

- `RatePolicy (id limit period-ms burst cost max-keys)` validates `limit` (`1..1,000,000`), `period-ms` (`1..86,400,000`), `t-ns = ceil(period-ms * 10^6 / limit)`, `tau-ns = burst * t-ns <= 2^52`, and `cost` (`1..burst`).
- `gcra-decide` guards `0 <= now-ns < 2^59`, `1 <= cost <= burst`, and `0 <= tat <= now-ns + tau-ns` before arithmetic (keeping all intermediates inside signed 61-bit fixnums) and returns `GcraDecision (allowed new-tat limit remaining reset-s retry-after-s)` or `GcraInvalid` (mapped to fail-closed `503`).

### 4.7 Spray-Resistant, Per-Policy Isolated Key Tables

- Each policy owns an isolated table split into a principal partition and a network/anonymous partition, each with its own FIFO and keyed HMAC-SHA256 overflow bucket vector (`overflow-buckets`, 56-bit big-endian index).
- `rate-table-check` advances monotone shard-local `hw-now`, never evicts live keys (`tat > now`), decides absent keys against their overflow bucket (`tat0 = b`, preventing migration burst resets), reclaims up to `evict-scan` idle FIFO entries, and re-checks both partition capacity and `max-keys-per-tenant` before resident insertion.
- Sharding allocates `floor(cap / shards)` per shard (`shards * floor(cap / shards) <= cap`) with at least one slot per partition (`max-keys >= 2 * shards`).

### 4.8 Key Derivation & Transport Peer Address

- `rate-key-derive` takes validated `RateKeyPlan`, `RateSubject`, and `RatePolicyId`. Principals are trusted only when `principal-verified = t`; peers are port-stripped and validated via `rate-peer-strip-port` (unwrapping IPv4-mapped IPv6 and aggregating to `/v4-prefix` and `/v6-prefix`, default `/32` and `/64`). `client-trusted` is ignored when `peer-addr` is empty or malformed.
- Domain-separated encoding uses `r:<val>` (`<= 256` B) or `h:<sha256-hex("aw-rl-v1\0" || val)>`, framed injectively by `rate-key-encode`.

### 4.9 Response Headers

- Admitted and denied rate-limited routes emit `RateLimit-Limit`, `RateLimit-Remaining`, and `RateLimit-Reset`.
- Denials emit `429 Too Many Requests` with `Retry-After` (`>= 1`) and `Cache-Control: no-store`. Unavailable/timeout/`RateInvalid` outcomes fail closed with `503 Service Unavailable`, `Retry-After: 1`, and `Cache-Control: no-store`.

### 4.10 Rate Limiter Shells & the MVC Extension Seam

- **`web.ratelimit` (`--acr`):** `rl-stages-plan` jointly validates disjoint `network` (optional pre-auth) and `principal` (post-auth) policy sets. `rl-start` spawns fixed HMAC-sharded limiter actors (`rl-shard-decide`) behind the Section 4.4 two-actor bounded slot gate (shard mailbox `<= slots + 64`, `slot-ctl` mailbox `<= 6`, deadline `250 ms`, grace `RL-LANE-GRACE-MS = 1000`).
- **MVC seam (`mvc.app`, `mvc.app_unified`, `mvc.ext_core`, `mvc.ratelimit`):**
  - Additive `MvcExtOpts (rate-gate body-decode resp-filter resp-encode)` wired via `mvc-serve-routes-ex`, `mvc-runtime-boot-no-listeners-ex`, `mvc-serve-unified-ex`, and optional `defapp (:ext ...)`.
  - `MvcBindInfo` (`effective-origin`, `bind-host`, `trusted-proxies-empty`, `dev`, `jwt-on`) is populated before admission opens on legacy loopback and unified fixed/deferred-port paths.
  - `MvcRateMsg` / `MvcRateReply` implements the Section 4.4 bounded slot gate directly in `mvc.ratelimit` around `wrl/rl-shard-decide` with one `500 ms` caller backstop (`call-timeout-ms` default `50 ms`) and pre-send `rate-call-fields-ok-p` checks.
  - `body-decode` runs after `admit-request` at arena depth 0 via pure `BodyRewrite` data; response pipeline runs `finite-response -> resp-filter -> resp-encode -> secure-response` with `ext-resp-guard` enforcing header-only filters, preserved `Set-Cookie` / `Cache-Control` / floor / `ETag` invariants, dual pre/post-filter BREACH floor evaluation, and single-owner preconditions.

---

## 5. Battery 3: Drift-Checked AlienMVC OpenAPI 3.1 Bridge

### 5.1 `defschema` `:secret` Option & Macro-Time API Projection

- Additive `(:secret t|nil)` column option in `mvc.schema` (macro error with `:expose t` or on `:pk`).
- `defschema` emits `<Model>-api-name`, `<Model>-api-fields` (excluding secret columns and `row-ver` at macro time into `mvc.core/ApiFieldMeta`), and `<Model>-api-secret-names` (used only by the Section 5.6 audit).

### 5.2 Schema Derivation Rules (`mvc.openapi`)

- Emits `<Name>` (`expose = t`), `<Name>Create` (`permit-create = t`, `required = t` on required `str` fields), and `<Name>Update` (`permit-update = t`).
- List endpoints emit bare JSON arrays (`ShapeJsonArray`) matching `<n>s->json`; `i64` emits `OaInteger` with `"format":"int64"`. Private fields appear only in permitted request schemas; secret fields appear in none.

### 5.3 Route Derivation

- `mvc-openapi-build` validates `(method, status, media, shape)` quadruples together (`ShapeJsonObject`/`ShapeJsonArray` with JSON media, `ShapeText` with `text/plain`, `ShapeHtml` with `text/html` when `include-html = t`, `ShapeNone` with empty media; `204`, `205`, and `HEAD` accept `ShapeNone` only) using canonical `oa/oa-media-normalize`.
- Assigns deterministic unique `operationId`s before `openapi-validate` (multi-method shared handlers receive `_<method>` suffixes, e.g., `Posts_update_patch` / `Posts_update_put`). Supports declared `:resources` REST inference and strict mode rejecting unbound routes.
- `mvc-openapi-conformance` checks recorded live responses against exact documented status, normalized media type (no media check on `ShapeNone`, requiring empty body), and schema fields.

### 5.4 Auth View & Security Scheme Derivation

- Maps `'bearer` (requiring `bearer-on = t`) to `SecBearerJwt`, `'session` to `SecApiKeyCookie` (cookie name derived via shared `trc/mvc-session-cookie-name-for-origin`: `__Host-sid` on `https://`, `sid` on `http://`), and explicitly allowlisted safe `'session` routes to `AuthPublic`. Rejects public unsafe session routes and unconfigured bearer routes.
- `mvc-openapi-check-boot` verifies exact parity against effective bound origin and `jwt-on`. Unsafe JSON session operations document required `x-csrf-token` headers and `Origin`/`Sec-Fetch-Site` rules. TypeScript clients emit `credentials: "same-origin"` only when a cookie scheme is present (keeping existing goldens byte-identical).

### 5.5 Standard Error Responses and Emit Options (`openapi.aln` Additive)

- Adds `OaRespShape`, `OaOpMeta`, `OaEmitOpts`, and `openapi-spec-json-opts` / `-ts-client-opts` / `-aln-client-opts` while keeping existing entry points byte-identical.
- Emits MVC standard error statuses (`400`, `404`, `429`, `503`, `401`/`403`, `413`/`415`/`422`) with `MvcValidationErrors` typed as `OaAny` (never enumerating field names).

### 5.6 Collision, Leak & Drift Defenses

- Rejects collisions among generated schema names, `extra-schemas`, and ASCII case-folded schema/scheme names.
- Audits `extra-schemas` against all model secret names (case-insensitively) and forbids response bindings (or transitive `OaRef` targets) from referencing `<Name>Create` / `<Name>Update`.
- `mvc.changeset/cs-errors->json-redacted` redacts secret-field validation errors under `"_redacted"`. Deterministic declaration-order output guarantees reproducible `--check` byte comparisons.

### 5.7 Opt-In Runtime Mounting & Access Gate

- `MvcApiServeCfg` defaults to `ApiServeOff` (`404`). Supports `ApiServeDevLoopback` (requires `dev`, loopback `bind-host`, empty trusted proxies, and verified operator), `ApiServeAuthenticated` (verified post-dispatch `ApiCaller` from `mvc-openapi-caller`, never anonymous/unverified cookies), and `ApiServePublic` (only mode allowed for `mvc-openapi-asset-bytes` static registration).
- Both JSON and docs HTML pass one mode gate + `mvc-openapi-check-boot`, enforce local single-slash `spec-url`, and set `Cache-Control: private, no-store` on non-public responses.

### 5.8 CLI: `alien-mvc gen openapi` & `alien-mvc gen client`

- Compiles a dedicated pure metadata file under `--caps none --strict-types` (rejecting top-level `(module ...)` metadata files and non-module imports), optionally extracting pure route tables from `--routes-from <app.aln>` via `--expand-macros` with full expanded-AST collision checks.
- Validates `--fn` (`[a-z][a-z0-9-]{0,63}`, non-`mvc__`), stages in the metadata directory with cleanup on every exit, canonicalizes output with one trailing `\n`, and supports byte-exact `--check <path>`.

---

## 6. Threat Model

- **BREACH / CRIME length oracle:** affirmative route-audited classification, non-overridable Tier 1 floor (`response-sensitive-p`, `Proxy-Authenticate`, `no-transform`, deferred HTML, 7 CSRF markers), HTML restricted to `CompressPublic`, data-driven MVC encoder with dual pre/post-filter floor checks -> fail-closed identity response (`W7-M1`).
- **Validator confusion across codings:** single owner (`compress-select`) for selection and preconditions, `EtagWeaken` / byte-hashed `EtagVariantHash`, weak legacy static variant tags, stale-variant clearing on base replacement, canonical `Vary` -> full `200` or `412`, never wrong `206`/`304` (`W7-M1`).
- **Decompression bombs & CPU exhaustion:** pre-multiplication input caps, single-member/single-frame decoders, empty-block / data-block / zstd sequence & window budgets, arena-free `!strbuf` cap, decode after rate admission -> `413`/`415`/`400` (`W7-M1` + hostile bench).
- **Rate-limit spray, cross-policy starvation, header spoofing, fixnum overflow:** idle-only eviction, per-policy tables/FIFOs/keyed overflow buckets, absent keys charged against bucket TAT, validated `RateKey` and peer checks, pre-arithmetic bounds -> never exceeds GCRA allowance, fail-closed `503` (`W7-M2`).
- **Cache poisoning, memory exhaustion, lost updates, persistence resurrection:** injective framed keys, pre-lookup `authz` on `CachePerPrincipal`, strict admission filters, retained-byte cap + bounded-slot actor gate, transactional `RowPrecondition` + `WriterWriteBatchPinned` (`RepoErrPrecondFailed`), exclusive lease/schema/durability attach + shard-scoped writers + immediate in-memory invalidation -> miss/bypass/`412`/`CacheWriteMemoryOnly` (`W7-M3`).
- **Secret field leaks, auth doc drift, production API recon, crypto boundary:** macro-time secret stripping, extra-schema/binding audit, boot-origin & JWT parity checks, off-by-default verified-caller serving gate, static-gate crypto allowlist -> build `Err` / `404` / gate fail (`W7-M4`).

---

## 7. Lean 4 Formal Verification Obligations (`bench/verify/web/AlienWebWave7Safety.lean`)

### 7.1 What Is Proven, What Is Tested, and the Boundary Between Them

- **Proven (Init-only Lean 4.36.0, `make verify-wave7`, `0 sorry`, `0 custom axioms`):** four abstract executable models (`W7-M1..W7-M4`) shipped in [`bench/verify/web/AlienWebWave7Safety.lean`](../../../bench/verify/web/AlienWebWave7Safety.lean) (**235 public / 381 total** theorems), kernel-checked with synthetic `#print axioms` audits and whole-prefix source pinning (`bench/verify/rv_pins.aln`).
- **Conformance bridge:** `tests/web/w7_vectors.sexp` generates the `-- BEGIN/END GENERATED W7 VECTORS` theorem block via `bench/verify/rv_w7_vectors.aln` (checked byte-for-byte in the proof path) and drives executable runtime checks in `tests/web/w7_conformance_test.aln`.
- **Outside proof scope (tested executably):** full refinement from Alien source to Lean models, parser completeness beyond vectors, cryptographic assumptions, real GC/RSS behavior, and persistence crash ordering.

### 7.2 Obligations per Model

- **`W7-M1` (`BreachCompressionSoundness`):** floor/Tier-2/HTML/route-audit non-compression, canonical `Vary`, single-owner validator and `HEAD` rules, and request-decode cap/budget invariants.
- **`W7-M2` (`GcraRateLimitSoundness`):** pre-arithmetic input validation, fixnum intermediate bounds (`[-2^60, 2^60)`), monotone TAT, live-key spray preservation, migration cost bound, per-policy isolation, tenant/partition/shard cap bounds, and injective key encoding.
- **`W7-M3` (`BoundedCacheEvictionSoundness`):** reachable retained-byte / entry / ghost bounds, expired and purged non-hit, no self-eviction on replace, strictly decreasing S3-FIFO potential `Phi` and termination, injective HTTP key framing, and `cond-write-plan` / `cond-write-error-status` rules.
- **`W7-M4` (`OpenApiSecretExclusionSoundness`):** secret exclusion from projections, generated schemas, and audited extra schemas; private-field exclusion from responses; request-schema rejection on response bindings; unique `operationId`s; case-insensitive collision rejection; and auth-view rules.

### 7.3 `run_verify.aln` Size Discipline, Honestly

`bench/verify/run_verify.aln` lies outside Phase 0 size lint; Wave 7 keeps additions under 40 lines by placing vector rendering in `bench/verify/rv_w7_vectors.aln` and prefix pinning in `bench/verify/rv_pins.aln`.

### 7.4 Model Sketches (Statement Shape)

Draft Lean 4 model sketches from design review were superseded by the landed, kernel-verified implementation in [`bench/verify/web/AlienWebWave7Safety.lean`](../../../bench/verify/web/AlienWebWave7Safety.lean) (`make verify-wave7`, **235 public / 381 total** theorems, `0 sorry`).

---

## 8. File Map, LOC Budgets & Phased Delivery

### 8.1 File Map

- **New pure `lib/web/` modules (`--caps none`, each `<= 2,000` LOC):** `http_cond.aln`, `compress_core.aln`, `conditional.aln`, `compress.aln`, `compress_static.aln`, `compress_req.aln`, `cache_core.aln`, `cache_http.aln`, `ratelimit_core.aln`.
- **New `--acr` `lib/web/` shells:** `cache.aln`, `ratelimit.aln`.
- **New `lib/mvc/` modules:** `ext_core.aln` (pure), `openapi.aln` (pure), `cache_repo.aln` (`--acr`), `ratelimit.aln` (`--acr`), `model_pin.aln` (`--acr`).
- **Additive `lib/` edits:** `deflate.aln`, `zstd.aln`, `zstd_seq.aln`, `web/static_bundle.aln`, `web/openapi.aln`, `db/types.aln`, `mvc/{core,schema,changeset,transport_core,repo_fast,model,migrate,controller,app,app_unified}.aln` (with behavior-preserving helper splits into `repo_fast.aln` and `ext_core.aln` to keep `model.aln` and `app.aln` under 2,000 LOC).
- **Tools & verification:** `tools/mvc/alien_mvc.aln`, `bench/verify/web/AlienWebWave7Safety.lean`, `bench/verify/rv_w7_vectors.aln`, `bench/verify/rv_pins.aln`, `bench/verify/run_verify.aln`, `Makefile` (`verify-wave7`).

### 8.2 Phases

- **W7.0:** static gates, vector generator skeleton, and worker-GC observation check.
- **W7.1:** Battery 1 compression, static conformance, and request decoding.
- **W7.2:** Battery 2 pure cores (`cache_core`, `cache_http`, `ratelimit_core`, `ext_core`) + `W7-M2`/`W7-M3`.
- **W7.3:** Battery 2 `--acr` shells, persistence adapter, pinned writes, and MVC extension seam.
- **W7.4:** Battery 3 OpenAPI bridge, CLI `gen openapi|client`, and `W7-M4`.
- **W7.5:** `make verify-wave7`, full test/doc/link gates, and transport `RespHeadLen` follow-up.

---

## 9. Test Matrix

### 9.1 Pure Suites (`--caps none --strict-types`)

- `tests/web/w7_http_cond_pure_test.aln`: `Accept-Encoding` grammar/bounds, `Vary` merge, `IfList` parsing, `cond-eval`, `cond-write-plan`, `RouteKey` and segment-boundary prefixes.
- `tests/web/w7_compress_pure_test.aln`: Tier 1/Tier 2 floors, all 7 CSRF markers, route audit, `EtagWeaken` / `EtagVariantHash`, bodyless `HEAD` certification, `412`/`304` rules, `mw-gzip` mutual-exclusion hazard.
- `tests/web/w7_static_conformance_test.aln`: all seven Section 3.5 static bundle conformance fixes and startup `gzip`/`zstd` verification.
- `tests/web/w7_compress_req_pure_test.aln`: input/output/ratio/empty-block/data-block/window budgets, token counting, header rewriting, typed errors.
- `tests/web/w7_cache_pure_test.aln`: 10,000+ op S3-FIFO traces, retained/entry/ghost bounds, potential/ghost edge vectors, synchronous namespace purge, `AWC1` envelopes, `Cache-Control` builder.
- `tests/web/w7_ratelimit_pure_test.aln`: GCRA vectors, overflow/invalid-input guards, port stripping, idle-only eviction, spray preservation, overflow migration, tenant/shard caps.
- `tests/mvc/mvc_w7_openapi_pure_test.aln`: `:secret` macro errors, schema/client exclusion, `PATCH`/`PUT` `operationId`s, media/shape validation, conformance checks, serving gates, docs XSS, golden parity.
- `tests/mvc/mvc_w7_ext_core_test.aln`: `ext-resp-guard` rules, `rate-key-string` parity, field-length checks, body rewrite application.
- `tests/web/w7_conformance_test.aln`: shared `tests/web/w7_vectors.sexp` runtime conformance suite.

### 9.2 Integration, Regression, Fuzz & Hostile-Input Suites

- `tests/web/w7_cache_ratelimit_acr_test.aln`: live `web.server` stack, `429` vs `503` on killed shards/timeouts, bounded slot gate recovery, dead-slot retirement, stalled-shard/flood traces, `mw-response-cache` shared/per-principal isolation, and `HEAD` certification.
- `tests/mvc/mvc_w7_ext_acr_test.aln`: `defapp` with/without `:ext`, mutual-exclusion boot errors, MVC rate gate, `body-decode` arena bypass and forced-GC checks, transactional `412` vs `409` vs `404` pinned writes, ABA protection, and `DB-I61-MAX` sequence exhaustion.
- `tests/mvc/mvc_cache_repo_acr_test.aln`: durability/schema/lease/attach verification, confirmed rollback and detach ordering, warm start and shard migration, writer liveness probes, abandon handshakes, bounded purge pagination, and eviction-then-purge non-resurrection.
- `tests/mvc/mvc_cli_test.aln`: `gen openapi` / `gen client` (`ts` & `aln`), `--routes-from`, collision errors, and `--check` round-trips.
- `tests/web/fuzz_w7_hostile_test.aln` & `bench/web/w7_hostile_decode_bench.aln`: seeded hostile-input fuzzing and measured 256 KiB decompression-bomb wall-time and allocation benchmarks.
- Regressions: `tests/web/static_bundle_range_test.aln`, `tests/web/openapi_oidc_test.aln`, `tests/web/auth_test.aln`, `tests/mvc/mvc_fullstack_test.aln`, `lib/mvc/test_acr.aln`.

---

## 10. Review Focus Questions (Round 16)

Archived: pre-implementation Round 16 review focus questions were resolved during final v16.0 sign-off prior to Wave 7 landing on `main`. See the final normative attach, bounded-slot, and persistence rules in Sections 4.4 and 4.5.

---

## 11. Review Resolution Matrices

Archived: Rounds 1 through 15 tripartite adversarial design-review reconciliation tables (`v2.0` through `v16.0`, covering Claude Opus, GPT-Sol, and Gemini Neon findings across `### 11.1` to `### 11.15`) have been folded into the final specification above and compacted out of this historical record. Full round-by-round history remains preserved in git history prior to Wave D compaction.
