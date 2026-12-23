# AlienMVC: Compile-Time Full-Stack MVC Framework for Alien (`mvc`)

> **Status:** Design Specification (v3.2, Final Unanimous Convergence: Opus, Sol, Neon)
> **Related docs:** [Alien App Builder Guide](../../app-builder.md) | [AlienMVC User Guide](../../mvc.md) | [Universal AlienMVC Design](alien-mvc-universal-design.md) | [AlienWeb Design](alien-web-design.md) | [AlienWeb Guide](../../web.md) | [AlienDB Design](../db/alien-db-design.md) | [AlienDB Guide](../../db.md) | [Alien-UI Design](../touch/alien-ui-design.md) | [ACR Runtime](../../acr.md) | [Language Guide](../../language-guide.md)
| [Verification & Security](../../verification-and-security.md) | [Benchmarks](../../benchmarks.md)

## 1. Motivation, Goals & Non-Goals

### 1.1 The Boilerplate Gap on Top of a Fast Engine

Alien ships a fast full-stack foundation across HTTP/TLS/WS/SSE (`lib/web/`: radix router, `SafeHtml` /`SafeHtmlBuilder`, `web.mw`, `StaticBundle`, `DevReloadHub`, `CdcBroker`, `LiveAdmissionController`, `LeaseAuthority` ), embedded MVCC storage (`lib/db/`: `DbSnap`, hash/ordered indexes, WAL + checkpoints, `DurableMemory` /`DurableWalBuffered`/`DurableTier2Sync`, `deftable` ), and M:N ACR actors/supervisors/cron (`lib/acr_*.aln`,
`lib/cron.aln` ). However, building a minimal 2-entity CRUD + real-time app (`examples/web/alienweb_fullstack.aln`) manually requires ~1,036 LOC of repetitive store actors (~210), raw HTML builder chains (~120), route dispatch/validation (~110), TCP/WS/SSE streaming loops (~380), and CLI/test wiring (~216).

### 1.2 Primary Goals

1. **~7-8x less boilerplate:** Collapse a full-stack real-time CRUD + auth + validation + JSON/HTML app from ~1,036 LOC to ~130-150 LOC via `defschema`, `defmodel`, `defmigration`, `defview`, `deflayout`, `defcontroller`, `defroutes`, `defjob`, and `defapp`.
2. **Low-tax compile-time expansion:** Macros expand into monomorphic typed structs, compiled `web.router` tries, inlined `before-action` chains, and direct `SafeHtmlBuilder` calls (target `>= 0.95x` raw AlienWeb).
3. **Zero weakening of AlienWeb / AlienDB security:** Preserve unforgeable `SafeHtml` / `SafeHtmlFragment` and `"u-"` DOM-clobbering prefixes; enforce 3-check `Sec-Fetch-Site` + `Origin`, single-cookie H2-safe BREACH-masked CSRF, explicit `:permit`/`:expose` mass-assignment allowlists, and delegate 100% of crypto to `crypto`, `web.mw`, `web.auth`, and `webauth`.
4. **Pure core (`--caps none --strict-types`) & cross-target reuse:** Keep `mvc.core` (importing only `result`) and `mvc.schema` pure for `touch`, `--out-obj`, `wasm32`, and `.ambc` standalone codegen.
5. **Single static native binary:** Compile a complete MVC app with zero external dependencies and honest `DiskDb` durability modes.
6. **Close runtime gaps:** Pair AlienMVC with `web.data/AmortizedLease` (Phase 2) and TCP `getpeername` / ACR memory follow-ups (Phase 4).

### 1.3 Explicit Non-Goals

No reader/parser changes; no runtime reflection or monkey-patching; no raw unescaped `html_safe` escape hatch in `defview` (compose only via `SafeHtml` `:embed`/`:yield`); no custom SQL string concatenation; no hand-rolled crypto; no client-side SPA JS framework.

## 2. System Architecture, Module Boundaries & Cross-Target Seams

### 2.1 Layered Architecture (Pure Core vs. Impure ACR Shell)

User applications declare models, views, controllers, routes, jobs, and `defapp` using compile-time hygienic macros. Pure `--caps none --strict-types` modules (`mvc.core`, `mvc.changeset`, `mvc.schema`, `mvc.types`, `mvc.params`, `mvc.view`, `mvc.form`, `mvc.session`, `mvc.router`, `mvc.controller`, `mvc.test_pure` ) isolate all parsing, routing, validation, HTML building, CSRF/AEAD logic, and policy checks; the thin ACR shell
(`mvc.migrate`, `mvc.model`, `mvc.stream`, `mvc.job`, `mvc.app`, `mvc.test_acr` ) manages `DiskDb`, actors, TCP/SSE/WS I/O, CSPRNG entropy, and supervisors.

### 2.2 Strict Macro Hygiene, Qualification & Compilation Contract

1. **Sandboxed pure expansion (`xa-jit-sandbox`, `--caps none`):** Expansion-only helpers stay `def-`; only checked runtime helpers are exported (`mvc__` prefix, e.g., `mvc.view/mvc__fold-html`).
2. **Full symbol qualification:** Macros emit zero `(import ...)` or `(module ...)` forms and fully qualify external references (`db.types/TableSchema`, `mvc.core/Changeset`, `web.html/html-sb-open`).
3. **Hygienic locals & flat emission:** Use `var#` auto-gensyms and flat `(let* ...)` chains in `defview`.
4. **Module-order & collision checks:** `defschema`/`defmodel` run at file top-level (or via `alien-mvc` scaffolds) and collect the full emitted symbol set (struct, constructor, predicates, `with-<field>`, `schema`, `table-id`, `permit-*`, `changeset-*`, CRUD helpers) to reject duplicates and `"u-"`/`"_"` column names at macro time.
5. **Effects & size caps:** All emitted `def`s carry full `--strict-types` and `!e` annotations; `lib/mvc/*.aln <= 2,000` LOC (target 250-700), `tools/mvc/alien_mvc.aln <= 3,000` LOC, every function `<= 150` LOC.

### 2.3 Cross-Target Reuse Contract (`touch` / Alien-UI Seams)

1. **`mvc.core`:** Imports only `result`; exports `(BeforeOutcome ctx resp)`, `FieldErr`, `(Changeset a)`, `RawParams`, `PermittedParams`, `Page`, `RouteDoc`.
2. **`mvc.schema`:** Imports only `result`, `mvc.core`, `mvc.changeset`, `db.types`, `json` (zero `web.*`, `acr_*`, or `db.storage`).
3. **Monomorphic `.ambc` Touch generator:** Because `lib/touch/fe.aln` rejects `(module ...)`, `(import ...)`, and generics, `alien-mvc gen touch-schema` emits standalone monomorphic `.aln` structs/validators (`PostChangeset`, `TouchBeforeOutcome`, `FieldErr`, `required`, `length`).
4. **Shared flat `:keyword` view subset:** Portable element grammar `(:<tag> :prop val ... children...)` and control forms (`:text`, `:int`, `:if`, `:when`, `:let`, `:let*`, `:for`, `:frag`) shared with `touch.mvc`; web-only forms (`:embed`, `:yield`, `:live-root`, `:json-script`, `:bootstrap`) stay in `mvc.view`.
5. **Pure route descriptors:** `RouteDoc` in `mvc.core` and `--caps none` `mvc.router`.

## 3. Compile-Time View Engine & Additive `SafeHtmlBuilder` Extensions

### 3.1 Pure Alien S-Expression View Syntax (Zero Reader Changes, Zero Ambiguity)

- **Element form `(:<tag> [attr-pairs...] [children...])`:** Any list whose `car` is a non-control `:keyword` is an HTML element. Bare `:keyword` tokens immediately after `:<tag>` must pair with value expressions (trailing unpaired `:keyword` is a compile error); the first non-keyword form starts children.
- **Compile-time attribute classification & static rejections:** `:data-*` /`:aria-*` -> `html-sb-data` /`html-sb-aria`; URL attrs (`:href`, `:src`, `:action`, `:formaction`, `:cite`, `:poster` ) -> `html-sb-attr-url`; boolean attrs -> `html-sb-bool`; `:id` -> `html-sb-attr-id` (prepends `"u-"` ); `<label :for>` -> unconditionally prepends `"u-"` (exact 1:1 parity with `:id` ); `name` auto-prefixes `"u-"` except
  `<meta name="viewport">`. Statically rejects disallowed tags (`:script`, `:style`, `:iframe`, `:object`, `:embed`, `:svg`, `:math` ), event/style attrs (`:onclick`, `:onload`, `:style`, `:srcdoc`, `:srcset`, `:http-equiv` ), `class` on `<meta>` /`<link>`, children in void tags, nested elements in RCDATA (`:title`, `:textarea` ), and statically visible nested `:form` or interactive `:a` /`:button`.
- **Reserved control & composition forms:** Portable `:text`, `:int`, `:if`, `:when`, `:let`, `:let*`, `:for` (expanding to tail-recursive `mvc.view/mvc__fold-html`), `:frag`; web-only `:embed` (requires `SafeHtml`), `:yield` (valid only inside `deflayout`), `:live-root` (`<div id="aw-live-root">`), `:json-script` (validated `aw-*`, e.g., `aw-csrf`), `:bootstrap` (manifest-verified classic `<script src="..." nonce="..." defer>`).

### 3.2 Additive Sealed `SafeHtmlBuilder` & `SafeHtmlFragment` Extensions in `lib/web/html.aln`

Additive extension keeping `lib/web/html.aln` ~1,180 LOC (`<= 2,000` cap) with unexported `SafeHtml` / `SafeHtmlFragment` constructors:

1. **Unified private metadata across all 3 minting paths** (`html-sb-finish`/`-checked`, `html-render-safe`/`-with`, `html-render-table-page-safe`): `max-depth`, `has-doc-root`, `contains-form`, `contains-interactive`, `script-ids`, `has-dup-script-id`, `has-live-root`.
2. **Sticky 16 MiB byte cap with guaranteed tag balance (`HTML-MAX-BUILDER-BYTES = 16777216`):** Inductive invariant `total-bytes + reserved-close-bytes <= HTML-MAX-BUILDER-BYTES` reserves both pending `>` and every open `</tag>`. Any non-closing write exceeding the cap sets sticky `overflowed = t` without emitting; `html-sb-close` and `html-sb-end-open` always complete so output remains balanced and `<= 16 MiB`.
   `html-sb-finish-checked` returns `Err("html-builder: byte limit exceeded")` when `overflowed = t`.
3. **Opaque ACR `send`-safe `SafeHtmlFragment`:** `safehtml-to-fragment` succeeds only when `safehtml-page == nil` (zero closures), `not has-doc-root`, `not has-dup-script-id`, and `not has-live-root`.
4. **State-machine guards & pre-seal `html-sb-embed` :** `valid-json-script-id-p` forbids `"aw-live-root"`. `html-sb-embed` computes post-seal effective state without mutating `b` and refuses (no-op / `Err` ) on `overflowed`, `drop > 0`, depth `> 128`, RCDATA context, deferred `TablePage`, dup script IDs, duplicate `live-root`, nested `doc-root`, nested `<form>`, nested interactive `<a>` /`<button>`, or script-ID collision
   before checking byte cap and sealing. Void-safe `html-sb-leaf` closes void tags without writing text.
5. **Performance:** Zero-copy 7-byte SWAR clean-text scan in `html-escape-text` + exact-capacity `(strbuf-new total-bytes)` flush in `html-sb-finish`.

### 3.3 The `"u-"` DOM-Clobbering Prefix & Post-Decode Parameter Normalization

`mvc.params` parses query strings, `application/x-www-form-urlencoded`, and `multipart/form-data` in strict order: (1) enforce body size, `MAX-FORM-FIELDS = 256`, and `MAX-KEY-BYTES = 128`; (2) percent-decode and validate UTF-8 first; (3) strip a single leading `"u-"` on query/form keys (never JSON); (4) fail closed with 400 `ParamSpellingConflict` if a request sends both `"u-k"` and `"k"`, and reject duplicate `_csrf` /`_method`
(`len > 1`); store multi-values in `RawParams` where scalar accessors fail closed (`400 ParamAmbiguousKey`) on `len > 1` while `-multi` accessors accept `len >= 1`; (5) parse JSON via `json/parse-unique` with pre-scanned depth `<= 32`; (6) keep `path-params`, `query-params`, `body-params`, and `ctx-user-id` in strictly disjoint namespaces (anti-IDOR).

## 4. Routing, Controllers, Mandatory CSRF & Sessions

### 4.1 Declarative Resource Router (`mvc.router`)

- `defroutes` expands `:resources` and `:nested` (reusing parent `:id<i64>` on shared prefix edges to avoid `web.router/trie-insert` sibling conflicts) into a compiled `web.router/Router` (matched via `router-match-with-head`) plus a compile-time `BearerScopeTable` mapping `:auth :bearer` path prefixes.
- Named path helpers validate `i64` IDs (`0 <= id <= 999999999999999999`) and `str` slugs (rejecting `""`, `/`, `\`, `\0`, `.`, `..`, and static sibling collisions; captured `ParamStr` percent-decoded once fail-closed with 400).

### 4.2 Authoritative Request Pipeline, `_method` & Mandatory CSRF (`mvc.session` + `mvc.router`)

One non-removable fixed-order pipeline processes every request (GET/HEAD/OPTIONS must be non-mutating): (1) Header & singleton hygiene (reject duplicate singleton headers `Host`, `Origin`, `Sec-Fetch-Site`, `Content-Type`, `Content-Length`, `Authorization`, `X-CSRF-Token` -> 400); (2) Path-first `BearerScopeTable` auth classification (`:bearer` routes never read session cookies); (3) Pre-body Origin + session check on H1 POST
forms before buffering large uploads; (4) Strict body decode, UTF-8 / `u-` normalization, and `_method` override (`POST` only -> `{PATCH, PUT, DELETE}` ); (5) Route match + mandatory 3-check `Sec-Fetch-Site` + `Origin` + single-cookie BREACH-masked `mw/csrf-verify-token` (with anonymous pre-login `sid` for login-CSRF protection and `session-rotate-id` on login); (6) Inlined `before-action` chain -> action. Emits at most ONE `Set-Cookie`
per response (H2-safe).

### 4.3 Controllers, Inlined `before-action` Pipelines & Safe Redirects (`mvc.controller`)

- `defcontroller` inlines `(:before fn ...)` at macro time as nested `(match (fn ctx) ((BeforeHalt r) r) ((BeforeContinue ctx2) ...))` with zero dynamic dispatch.
- `redirect-to` / `redirect-with-flash` enforce pure `mvc-safe-local-redirect-p` (`1..4096 B`, single leading `/`, not `//` or `/\`, zero C0/DEL/`\`), falling back to `"/"`; external redirects compare parsed canonical `https://` origins. `respond-to` honors `:format :json` then RFC 9110 `Accept` quality weights.

### 4.4 Independent CSPRNG Entropy, Deterministic Collision-Free AEAD Nonces & Revocation (`mvc.session`)

- **Dedicated shell CSPRNG `MvcEntropy`:** Populates independent `csp-nonce` (16B base64url, copied into `ReqEnv.nonce`), `sid-rand` (16B base64url), and `csrf-mask32` (32B, for `mw/csrf-make-token`). Never reuses the public CSP nonce as secret entropy.
- **Collision-free 96-bit ChaCha20-Poly1305 nonces (one non-rollback allocator per derived key):** Master `ALIEN_MVC_SECRET` (`>= 32 B`, abort on short unless `--dev` ) HKDF-derives per-`(db-uuid, key-id)` `cookie-aead-key` and `csrf-hmac-key` (`crypto/hkdf-sha256` fail-closed; salt `"alienmvc-v1-salt"`, info `"alienmvc-v1-cookie-aead|<db-uuid>|<key-id>"` / `"alienmvc-v1-csrf-hmac|<db-uuid>|<key-id>"`, 32 B).
  Each `<db-dir>` persists a unique CSPRNG `db-uuid` in its manifest, so distinct directories or hosts never derive the same key and a new `key-id` always derives a new key.
- **Durable epoch publish BEFORE the first seal:** Durable disk modes lock `<db-dir>` exclusively via the `DiskDb` `flock` lock-fd, then persist the incremented 32-bit `boot-epoch` to `<db-dir>/.mvc_nonce_epoch.<key-id>` by temp-write + `fdatasync` + atomic rename + directory `fsync`; this sequence completes before the first cookie seal of that boot. `boot-epoch >= 2^31` fails closed (rotate `key-id`).
  Nonce = big-endian `boot-epoch:32 || worker-slot:16 || seal-seq:48`: a static unique per-worker-slot `worker-slot` (`0..65535`, never wrapping per connection) and a local monotonic `seal-seq` in `0 .. 2^40 - 1` (exhaustion fails closed, rotate `key-id`).
- **Restore / clone / multi-host rule:** A backup restore or directory clone can roll back `.mvc_nonce_epoch.<key-id>` together with `db-uuid`, so any restore, clone, or loss of that file MUST rotate to a never-before-used `key-id` (or mint a fresh `db-uuid`) before sealing any cookie. Multi-host clusters use distinct per-host `db-uuid`/`key-id` (or an authoritative external monotonic epoch service).
  The append-only `fdatasync`'d registry `<db-dir>/.mvc_key_ids` lists every provisioned `key-id`: on a non-empty `<db-dir>` whose epoch file is missing, startup fails closed unless `<key-id>` is absent from the registry AND explicitly provisioned via `--provision-key-id`, so a previously used key never restarts its epoch.
- **Zero-DB / `'stateless` / `DurableMemory`:** Mints a fresh ephemeral 32B CSPRNG `boot-salt` and `key-id = "ephem-" || hex16(boot-salt)` per boot, deriving a fresh per-boot AEAD key (HKDF salt `boot-salt`, info `"alienmvc-v1-cookie-aead|<key-id>"`) with `boot-epoch = 0` (cookies invalidate on restart; zero nonce reuse). A failing `sys-random-bytes` or epoch `fdatasync` aborts startup (no deterministic production fallback).
- **Cookies & synchronous revocation (`'epoch-checked` default):** Session plaintext capped at `<= 2,000 B` (`ErrSessionTooLarge`), compact encoding when flash-free, `"__Host-"` prefix when `tls = t`, stores `uid`, `ep`, `abs` (no stale `role` in cookie). Logout inserts `(sid, abs-exp)` into `_mvc_revoked_sids`; demotion bumps `_mvc_user_epochs`. Before replying, `MvcRepo` Writer synchronously broadcasts `RevokeBarrier` to all
  Reader actors and `StreamRevoke` to `StreamBroker` (500 ms timeout -> 503). All session responses emit `Cache-Control: private, no-store`; startup requires `web-wall-clock-offset-s > 0`.

## 5. Pure Schemas, Changesets, Data-Only `MvcRepo` & Forward-Only Migrations

### 5.1 Pure Changesets (`mvc.changeset` + `mvc.core`)

`mvc.core` defines `FieldErr` and `(Changeset a)` carrying `(model-tag, op-kind, expected-ver, data, errors, valid)` to block cross-model/cross-op confusion. Pure validators include `validate-required`, `validate-length` (byte or UTF-8), `validate-range-i64`, `validate-inclusion`, `validate-format` (`regex <= 256 B`, input `<= 16 KiB`), `validate-custom`, and `cs-errors->json`.

### 5.2 Pure `defschema` (`mvc.schema`) & Delta-Replicated Data-Only `MvcRepo` (`mvc.model`)

- **Pure `defschema`:** Mandates explicit `:permit (...)` and `:expose t/nil` on every non-PK column (compile error if omitted), auto-adds optimistic CAS `(row-ver i64)` (`:permit () :expose nil`), and emits struct, `table-id`, `TableSchema`, unique-column metadata, `DbRow` codecs, `permit-*`, `changeset-*`, and `:expose`-only JSON encoders.
- **Data-only ACR `MvcRepo`:** Zero closures in actor messages (`RepoCmd`/`RepoTxnOp` ADTs). Index queries take typed `db.types/DbVal` keys over `:index :ordered` (`bt/OrdTree` via `st/db-index-range` / `-desc` with `1 <= limit <= 200`, `offset <= 10000`) and exclusive keyset `st/db-pk-range(snap, tbl, after-pk + 1, MAX-I64, limit)`.
- **Incremental `O(|ops|)` delta replication:** 1 Writer Actor (`DiskDb`) + `R = 0..4` Reader Actors (each owning `web.data/AmortizedLease`). On commit, Writer broadcasts only `(tx-id, lsn, ops)` to Readers (`O(|ops|)`, no full `DbSnap` copies) with `min-tx-id` read-your-writes sync.
- **Writer-owned uniqueness, CAS & both-branch fencing:** Writer enforces unique indexes and `RowPrecondition(tbl, pk, expected-row-ver, optional-owner)` atomically inside `stg/disk-db-exec-txn-checked`. Adopts the returned `DiskDb` handle on BOTH `DiskTxnOk` and `DiskTxnErr`, checking `(stg/diskdb-fenced-p db1)` and latching `fenced = t` (`Err(RepoErrFenced)`). Generated CRUD returns `(res/Result ... RepoErr)`; preloaders run in
  `RepoCompoundRead` on a single `DbSnap`.

### 5.3 Forward-Only Versioned Migrations (`mvc.migrate`)

System table IDs `1..9` are reserved (`1=_mvc_migrations`, `2=_mvc_seq`, `3=_mvc_jobs`, `4=_mvc_job_dlq`, `5=_mvc_cron_state`, `6=_mvc_revoked_sids`, `7=_mvc_user_epochs`, `8=_mvc_stream_watermarks`, `9` reserved); user models use `>= 10`. `defmigration` computes a macro-time SHA-256 checksum over `(version, schema-defs, up-form)`. `migrate-up!` runs directly on `DiskDb` before spawning `MvcRepo`, rejecting duplicate,
out-of-order, or checksum-drifted versions and checking `diskdb-fenced-p` on both branches.

## 6. Typed Reactive Streams (`mvc.stream`) & Expiry-Fenced Jobs (`mvc.job`)

### 6.1 Typed Per-Channel `StreamBroker`, DB Watermarks & Hardened `/mvc/stream.js`

- **Typed `StreamOp`:** `StreamAppend | StreamPrepend | StreamReplace | StreamUpdate` require materialized `SafeHtmlFragment` (`<= 256 KiB`, zero closures); `StreamRemove` requires `frag == nil`. Channels match `^[a-z0-9:_-]{1,64}$`. Live `/mvc/stream` (SSE) and `/mvc/ws` run on HTTP/1.1 (HTTPS in v1 terminates at a same-origin reverse proxy).
- **Contiguous watermarks & gap-free resync:** Streamed DB writes atomically increment `_mvc_stream_watermarks` (`table-id = 8`). `StreamBroker` wraps `LiveAdmissionController` and keeps per-channel `(broker-seq, K=256 ring)` and per-subscriber `(last-sent-seq, gap-pending)` : drops duplicates (`seq <= broker-seq`), forwards contiguous `broker-seq + 1`, and on gaps re-anchors to `db-watermark` emitting `event: mvc-resync(min_snap_seq)`
  so clients fetch an authorized snapshot and attach via CSRF-protected `POST /mvc/stream/grant` (handling all 4 cursor cases: `after_seq == broker-seq`, `> broker-seq`, in-ring replay, or resync retry).
- **Revocation, viewer-neutral partials & `/mvc/stream.js` :** `StreamRevoke` executes inside `StreamBroker` 's single mailbox, recording `(uid, min-valid-epoch, revoked-sid)` and disconnecting matching streams before ack. Broadcast partials omit writer CSRF; `/mvc/stream.js` (~1.8 KB classic `defer` script from `StaticBundle` ) reads viewer CSRF from `<script type="application/json" id="aw-csrf">`, targets only
  `/^u-[a-z0-9_-]{1,64}$/` inside `#aw-live-root`, and parses fragments in an inert `createHTMLDocument("")` `<template>` with allowlisted tags/attrs.

### 6.2 Expiry-Fenced Durable Background & Cron Jobs (`mvc.job`)

- **Tables (`_mvc_jobs` 3, `_mvc_job_dlq` 4, `_mvc_cron_state` 5):** Payloads `<= 64 KiB`, `max-attempts >= 1` (default 5), `lease-ms in 1..2^40` (`MVC-JOB-MAX-LEASE-MS`, checked against clock overflow). Transactional outbox (`RepoWriteBatch.outbox-jobs`) enqueues jobs atomically with domain writes.
- **Immediate expiry-checked fencing:** Claiming pending or reclaiming expired (`now > lease-until`) jobs moves `attempts >= max-attempts` to DLQ, otherwise increments `attempts` & `lease-epoch`. Heartbeat renewal (`lease-renew!`), `job-complete!`, retry (`min(base * 2^attempts, 300_000)`), and DLQ writes atomically assert `(status == running) and (lease-epoch == expected) and (now-unix-ms <= lease-until-unix-ms)`. Supervised workers
  use `acr_supervisor` + `xa-try`; cron uses `cron/cron-parse` + `cron-next` with `max-catchup = 1`. Delivery is at-least-once.

## 7. Unified App Boot, Rate Limiting, Test Harnesses & CLI Scaffolder

### 7.1 Single-Call App Boot (`mvc.app`)

`defapp` builds a boot function returning a `Result` app handle (`:secret-env` mutually exclusive with `:secret`; short/absent secret fails closed unless `:dev-ephemeral-secret` ). `mvc-serve` (1) validates secret, HKDF keys, and wall clock; (2) opens `DiskDb`, runs `migrate-up!`, `fdatasync` s nonce epoch, and spawns `MvcRepo` + `AmortizedLease` Readers; (3) compiles `Router` /`BearerScopeTable` and `StaticBundle` with
`mw/default-csp-cfg` (`form-action 'self'`); (4) spawns `RateLimitActor` + `web.proxy/TrustedProxyCfg` (Phase 2 ignores spoofable `X-Forwarded-For` when `peer-addr == ""`, keying by `uid` /`sid`; Phase 4 wires `acr-tcp-peer-addr` ); (5) spawns `StreamBroker` and supervised jobs; (6) runs H1/SSE dispatcher with `DrainCoord`, per-request `MvcEntropy`, and BREACH-safe `:gzip` (non-cookie `RespBytes` only). `mvc-drain-stop` drains via
`503` + `Connection: close` and flushes `DiskDb`.

### 7.2 Two Distinct Test Harnesses (`mvc.test_pure` vs `mvc.test_acr`)

- `mvc.test_pure` (`--caps none --strict-types`): zero-socket pure pipeline client with deterministic `MvcEntropy`, cookie jar, and auto-CSRF.
- `mvc.test_acr` (`--acr --strict-types`): full-stack integration harness with `DurableMemory` `MvcRepo`, `StreamBroker`, `JobPool`, and crash/fence/stale-lease injection.

### 7.3 CLI Scaffolder (`tools/mvc/alien_mvc.aln` -> `build/alien-mvc`)

Pure-Alien CLI (`<= 3,000` LOC, fns `<= 150` LOC): `alien-mvc new <app> [--template mvc|web-api]`, `gen scaffold|model|migration|touch-schema`, `routes`, `db:migrate|db:status`, and `dev --port 8080` (`DevReloadHub`).

## 8. Security Architecture & Threat Model

- **XSS & DOM Clobbering:** Closed `defview` -> `SafeHtmlBuilder` (3-path metadata, sticky 16 MiB cap, pre-seal `html-sb-embed` blocking nested forms/interactive/doc-root/dup-script/depth `> 128`), opaque `SafeHtmlFragment`, inert client `<template>`, `"u-"` prefix on `id`/`name`/`<label for>`, `#aw-live-root`, and banned `u-*`/`_*` schema columns.
- **CSRF & `_method` Smuggling:** Non-removable pipeline: `BearerScopeTable` -> 3-check `Sec-Fetch-Site` + `Origin` + single-cookie BREACH-masked `mw/csrf-verify-token`; `_method` only on `POST` -> `{PATCH, PUT, DELETE}`.
- **Mass Assignment, Param Pollution & IDOR:** Mandatory `:permit` and `:expose`; `row-ver` CAS; post-decode UTF-8 + `u-` strip rejecting spelling conflicts & duplicate `_csrf`/`_method`; scalar 400 on `len > 1`; disjoint `path`/`query`/`body`/`ctx-user-id` namespaces.
- **Open Redirect & Session Forgery:** Local-only `mvc-safe-local-redirect-p` (`<= 4096 B`, fail-closed to `"/"`); per-`(db-uuid, key-id)` HKDF keys, `flock` + `fdatasync` 96-bit nonces, `<= 2,000 B` cookies, synchronous `RevokeBarrier` + `StreamRevoke`, live DB `role` lookup.
- **Streams, Fenced Storage, Jobs & Crypto Boundary:** Pre-body H1 POST gate, deny-all `stream-authz` + `AttachGrant`, `_mvc_stream_watermarks`, both-branch `diskdb-fenced-p`, expiry-checked job CAS, zero hand-rolled crypto.

## 9. Formal Verification Matrix (`bench/verify/mvc/AlienMvcSafety.lean`)

Dependency-free Lean 4.36.0 (`Init`-only, 0 `sorry`, 0 `admit`, 0 custom axioms), modeling 6 pure safety state machines:

- **M1 (`SafeHtmlEmbedStateMachine`):** Inductive `total-bytes + reserved-close-bytes <= 16 MiB`, `depth <= 128`, pre-seal `html-sb-embed`, void-safe `html-sb-leaf`, `"aw-live-root"` exclusion, `SafeHtmlFragment` invariants (`lib/web/html.aln`, `lib/mvc/view.aln`).
- **M2 (`PipelineCsrfMethodSafety`):** Composed `headers -> pathAuthMode -> preBodyGate -> route -> authCsrfGate -> before* -> action`, `BearerScopeTable == RoutePolicy.auth-mode`, `_method` restriction (`lib/mvc/{params,router,session,controller}.aln`).
- **M3 (`StrongParamsAndNamespaceSafety`):** Post-decode `u-` strip, spelling-conflict reject, scalar 400 on `len > 1`, opt-in `:permit`, disjoint namespaces (`lib/mvc/{params,schema}.aln`).
- **M4 (`BeforeActionFailClosed`):** Any `BeforeHalt r` prevents action execution (`lib/mvc/{core,controller}.aln`).
- **M5 (`ChangesetRedirectNonceSafety`):** `valid = true` iff `errors` empty, `(model-tag, op-kind)` tagging, `mvc-safe-local-redirect-p`, unique 96-bit nonces (`boot-epoch:32 || worker-slot:16 || seal-seq:48 < 2^40`) (`lib/mvc/{changeset,controller,session}.aln`).
- **M6 (`MigrationStreamJobFencingSafety`):** Strictly ascending checksum-verified migrations, `StreamBroker` duplicate drop & gap resync, claim-time `attempts < max-attempts` and immediate expiry-checked `lease-epoch` job fencing (`lib/mvc/{migrate,stream,job}.aln`).

## 10. Head-to-Head Full-Stack MVC Benchmark Suite & Runtime Gap Closing Plan

### 10.1 Full-Stack MVC Benchmark (`bench/web/mvc/`)

Feature-matched **Multi-User Board MVC App** (`Post`, `Comment`; 50 posts + 100 comments; sessions, 3-check Origin/Fetch-Metadata, CSRF, validation) driven by `mvc_loadgen.go` (`W = 4`, pinned `SERVER_CPUS`/`CLIENT_CPUS`, 64 concurrency, `>= 2,000 ms`, `>= 8,000` reqs, median + `[min-max]` recorded in [`bench/web/mvc/README.md`](../../../bench/web/mvc/README.md) and [`bench/web/mvc/results.json`](../../../bench/web/mvc/results.json)):

- **Workloads (`M1..M4`):** M1 SSR Index (50 posts + preloaded comments), M2 JSON REST API (`GET /api/v1/posts`), M3 Form POST Create (CSRF + Changeset + DB write), M4 Invalid POST (422).
- **Arms:** AlienMVC (`--acr --strict-types -O2`, AlienDB MVCC) vs Raw AlienWeb (M1 2.78x, M2 0.85x, M3 0.43x, M4 0.57x; `>= 0.95x` target open on M2-M4), Go (`net/http` + `html/template`), Bun (`worker_threads` + `SO_REUSEPORT`), Node.js (`worker_threads` + `SO_REUSEPORT`), and Python (`asyncio` + SQLite WAL).

### 10.2 Closing Remaining AlienWeb/ACR & Compiler Runtime Gaps

- **Phase 2:** Land reusable `web.data/AmortizedLease` and Wave 5 `web.proxy` (`TrustedProxyCfg`, `DrainCoord`).
- **Phase 4 (with ACR owner):** Wire `acr-tcp-peer-addr` for real IP CIDR extraction; profile vDSO `clock_gettime` + ACR epoll wake fast path; shrink W5 5k-subscriber parked actor footprint (`160.5 MB` vs Go `88.5 MB`) + H2 streaming / pre-body TLS hooks; optimize AlienMVC SSR/JSON hot paths via interleaved A/B benchmarks.

## 11. Wave R0 File Layout & Phased Delivery Plan

### 11.1 Modular File Layout

- **Web prereqs:** `lib/web/html.aln` (~1,180 LOC, `!pure`), `lib/web/data.aln` (~640 LOC, `AmortizedLease`), `lib/web/proxy.aln` (`<= 1,400` LOC, `TrustedProxyCfg`, `DrainCoord`).
- **Pure `lib/mvc/` (`--caps none`, each `<= 2,000` LOC):** `core.aln` (~200), `changeset.aln` (~320), `schema.aln` (~480), `types.aln` (~280), `params.aln` (~460), `view.aln` (~560), `form.aln` (~340), `session.aln` (~440), `router.aln` (~500), `controller.aln` (~380), `test_pure.aln` (~320).
- **Impure ACR `lib/mvc/`:** `migrate.aln` (~300), `model.aln` (~700), `stream.aln` (~540), `job.aln` (~480), `app.aln` (~1,100), `test_acr.aln` (~260).
- **Tooling, examples, proofs & tests:** `tools/mvc/alien_mvc.aln` (~750 / 3,000 LOC), `examples/mvc/alienmvc_board.aln` (~150 LOC), `bench/verify/mvc/AlienMvcSafety.lean` (~1,400 LOC), `tests/mvc/*.aln`, `bench/web/mvc/*`.
- **Ownership:** Web owner owns `lib/mvc/*`, `tools/mvc/`, `examples/mvc/`, `tests/mvc/`, `bench/web/mvc/`; mobile owner owns `lib/touch/mvc.aln` consuming `mvc.core` + `mvc.schema` / `gen touch-schema`; crypto owner owns cryptographic primitives; ACR owner coordinates Phase 4 `src/` edits.

### 11.2 Phased Delivery Plan

- **Phase 0:** Unanimous 3/3 `APPROVE (0C/0H/0M)` design convergence.
- **Phase 1:** Additive `SafeHtmlBuilder`/`SafeHtmlFragment` + pure `lib/mvc/{core,changeset,schema,types,params,view,form,session,router,controller,test_pure}.aln` + `tests/mvc/mvc_core_test.aln` (including `.xao`/`wasm32`).
- **Phase 2:** `lib/web/proxy.aln`, `AmortizedLease` in `lib/web/data.aln`, impure `lib/mvc/{migrate,model,stream,job,app,test_acr}.aln`, `examples/mvc/alienmvc_board.aln`, `tests/mvc/mvc_fullstack_test.aln`.
- **Phase 3:** `tools/mvc/alien_mvc.aln`, `bench/verify/mvc/AlienMvcSafety.lean` (128+ theorems, 0 `sorry`), `docs/mvc.md`, `bench/web/mvc/` (6-arm `RUNS=5` benchmark + `render_svg.aln`).
- **Phase 4:** Pure-library HTTP/1.1 keep-alive (1,000-req cap), compiled `html-sb-run` builder programs (M1 2.4x faster), and single-pass `mvc`/`web.html` hot-path improvements.
