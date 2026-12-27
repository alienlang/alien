# AlienMVC: Compile-Time Full-Stack MVC Framework for Alien (`mvc`)

> **Status:** Design Specification (v3.2, final unanimous convergence)
> **Related docs:** [Alien App Builder Guide](../../app-builder.md), [AlienMVC User Guide](../../mvc.md), [Universal AlienMVC Design](alien-mvc-universal-design.md), [AlienWeb Design](alien-web-design.md), [AlienWeb Guide](../../web.md), [AlienDB Design](../db/alien-db-design.md),
> [AlienDB Guide](../../db.md), [Alien-UI Design](../touch/alien-ui-design.md), [ACR Runtime](../../acr.md), [Language Guide](../../language-guide.md), [Verification & Security](../../verification-and-security.md), [Benchmarks](../../benchmarks.md)

## 1. Motivation, Goals & Non-Goals

- **1.1 The Boilerplate Gap on Top of a Fast Engine:** the stack has HTTP/TLS/WS/SSE (`lib/web/`: radix router, `SafeHtml`/`SafeHtmlBuilder`, `web.mw`, `StaticBundle`, `DevReloadHub`, `CdcBroker`, `LiveAdmissionController`, `LeaseAuthority`), MVCC storage (`lib/db/`: `DbSnap`, hash/ordered indexes, WAL + checkpoints, `DurableMemory`/`DurableWalBuffered`/`DurableTier2Sync`, `deftable`), and ACR actors/supervisors/cron (`lib/acr_*.aln`, `lib/time_mods/cron.aln`).
  - Yet a 2-entity real-time CRUD app (`examples/web/alienweb_fullstack.aln`) takes ~1,036 LOC of boilerplate.
- **1.2 Primary Goals:**
  1. ~7-8x less boilerplate (~1,036 -> ~130-150 LOC) via `defschema`, `defmodel`, `defmigration`, `defview`, `deflayout`, `defcontroller`, `defroutes`, `defjob`, `defapp`.
  2. Macros expand to monomorphic structs, compiled `web.router` tries, inlined `before-action` chains, direct `SafeHtmlBuilder` calls (target `>= 0.95x` raw AlienWeb).
  3. Zero weakening of security: unforgeable `SafeHtml` / `SafeHtmlFragment`, `"u-"` DOM-clobbering prefixes, 3-check `Sec-Fetch-Site` + `Origin`, single-cookie H2-safe BREACH-masked CSRF, explicit `:permit`/`:expose` allowlists; all crypto delegated to `crypto`, `web.mw`, `web.auth`, `webauth`.
  4. Pure core (`--caps none --strict-types`): `mvc.core` (imports only `result`) and `mvc.schema` stay pure for `touch`, `--out-obj`, `wasm32`, `.ambc` codegen.
  5. Single static native binary with honest `DiskDb` durability modes.
  6. Runtime gaps: `web.data/AmortizedLease` (Phase 2) and TCP `getpeername` / ACR memory follow-ups (Phase 4).
- **1.3 Explicit Non-Goals:** no reader/parser changes, runtime reflection, or monkey-patching; no raw `html_safe` in `defview` (compose only via `SafeHtml` `:embed`/`:yield`); no SQL string concatenation; no hand-rolled crypto; no client-side SPA framework.

## 2. System Architecture, Module Boundaries & Cross-Target Seams

- **2.1 Layered Architecture (Pure Core vs. Impure ACR Shell):** pure `--caps none --strict-types` `mvc.core`, `mvc.changeset`, `mvc.schema`, `mvc.types`, `mvc.params`, `mvc.view`, `mvc.form`, `mvc.session`, `mvc.router`, `mvc.controller`, `mvc.test_pure` hold all parsing, routing, validation, HTML, CSRF/AEAD logic, and policy; the ACR shell `mvc.migrate`, `mvc.model`, `mvc.stream`, `mvc.job`, `mvc.app`, `mvc.test_acr` owns `DiskDb`, actors, TCP/SSE/WS I/O, CSPRNG entropy, supervisors.
- **2.2 Strict Macro Hygiene, Qualification & Compilation Contract:**
  1. Sandboxed pure expansion (`xa-jit-sandbox`, `--caps none`): expansion helpers stay `def-`; only checked runtime helpers are exported (`mvc__` prefix, e.g. `mvc.view/mvc__fold-html`).
  2. Macros emit zero `(import ...)` / `(module ...)` and fully qualify references (`db.types/TableSchema`, `mvc.core/Changeset`, `web.html/html-sb-open`).
  3. `var#` auto-gensyms and flat `(let* ...)` chains in `defview`.
  4. `defschema`/`defmodel` run at top level (or via `alien-mvc` scaffolds) and collect the emitted symbol set (struct, constructor, predicates, `with-<field>`, `schema`, `table-id`, `permit-*`, `changeset-*`, CRUD helpers), rejecting duplicates and `"u-"`/`"_"` column names at macro time.
  5. All emitted `def`s carry `--strict-types` and `!e` annotations; `lib/mvc/*.aln <= 2,000` LOC (target 250-700), `tools/mvc/alien_mvc.aln <= 3,000` LOC, functions `<= 150` LOC.
- **2.3 Cross-Target Reuse Contract (`touch` / Alien-UI Seams):**
  1. `mvc.core` imports only `result`; exports `(BeforeOutcome ctx resp)`, `FieldErr`, `(Changeset a)`, `RawParams`, `PermittedParams`, `Page`, `RouteDoc`.
  2. `mvc.schema` imports only `result`, `mvc.core`, `mvc.changeset`, `db.types`, `json` (no `web.*`, `acr_*`, `db.storage`).
  3. `lib/touch/fe.aln` rejects `(module ...)`, `(import ...)`, generics, so `alien-mvc gen touch-schema` emits standalone monomorphic `.aln` (`PostChangeset`, `TouchBeforeOutcome`, `FieldErr`, `required`, `length`).
  4. Portable view grammar `(:<tag> :prop val ... children...)` and control forms (`:text`, `:int`, `:if`, `:when`, `:let`, `:let*`, `:for`, `:frag`) shared with `touch.mvc`; web-only `:embed`, `:yield`, `:live-root`, `:json-script`, `:bootstrap` stay in `mvc.view`.
  5. Pure route descriptors: `RouteDoc` in `mvc.core` and `--caps none` `mvc.router`.

## 3. Compile-Time View Engine & Additive `SafeHtmlBuilder` Extensions

- **3.1 Pure Alien S-Expression View Syntax (Zero Reader Changes, Zero Ambiguity):**
  - `(:<tag> [attr-pairs...] [children...])`: a list whose `car` is a non-control `:keyword` is an element; bare `:keyword`s right after `:<tag>` must pair with values (trailing unpaired `:keyword` is a compile error); the first non-keyword form starts children.
  - `:data-*`/`:aria-*` -> `html-sb-data`/`html-sb-aria`; URL attrs (`:href`, `:src`, `:action`, `:formaction`, `:cite`, `:poster`) -> `html-sb-attr-url`; booleans -> `html-sb-bool`; `:id` -> `html-sb-attr-id` (prepends `"u-"`); `<label :for>` always prepends `"u-"` (1:1 with `:id`); `name` gets `"u-"` except `<meta name="viewport">`.
  - Static rejections: tags `:script`, `:style`, `:iframe`, `:object`, `:embed`, `:svg`, `:math`; attrs `:onclick`, `:onload`, `:style`, `:srcdoc`, `:srcset`, `:http-equiv`; `class` on `<meta>`/`<link>`; children in void tags; elements in RCDATA (`:title`, `:textarea`); statically visible nested `:form` or interactive `:a`/`:button`.
  - Control forms: portable `:text`, `:int`, `:if`, `:when`, `:let`, `:let*`, `:for` (tail-recursive `mvc.view/mvc__fold-html`), `:frag`; web-only `:embed` (needs `SafeHtml`), `:yield` (only in `deflayout`), `:live-root` (`<div id="aw-live-root">`), `:json-script` (validated `aw-*`, e.g. `aw-csrf`), `:bootstrap` (manifest-verified `<script src="..." nonce="..." defer>`).
- **3.2 Additive Sealed `SafeHtmlBuilder` & `SafeHtmlFragment` Extensions in `lib/web/html.aln`:** keeps `lib/web/html.aln` ~1,180 LOC (`<= 2,000` cap) with unexported `SafeHtml` / `SafeHtmlFragment` constructors:
  1. Same private metadata on all 3 minting paths (`html-sb-finish`/`-checked`, `html-render-safe`/`-with`, `html-render-table-page-safe`): `max-depth`, `has-doc-root`, `contains-form`, `contains-interactive`, `script-ids`, `has-dup-script-id`, `has-live-root`.
  2. Sticky cap `HTML-MAX-BUILDER-BYTES = 16777216` with invariant `total-bytes + reserved-close-bytes <= HTML-MAX-BUILDER-BYTES` (reserving pending `>` and every open `</tag>`); a non-closing write over the cap sets sticky `overflowed = t` without emitting; `html-sb-close` and `html-sb-end-open` always complete, so output stays balanced and `<= 16 MiB`; `html-sb-finish-checked` returns `Err("html-builder: byte limit exceeded")` when `overflowed = t`.
  3. ACR `send`-safe `SafeHtmlFragment`: `safehtml-to-fragment` succeeds only when `safehtml-page == nil` (no closures), `not has-doc-root`, `not has-dup-script-id`, `not has-live-root`.
  4. `valid-json-script-id-p` forbids `"aw-live-root"`. `html-sb-embed` computes post-seal state without mutating `b` and refuses (no-op / `Err`) on `overflowed`, `drop > 0`, depth `> 128`, RCDATA, deferred `TablePage`, dup script IDs, duplicate `live-root`, nested `doc-root`, nested `<form>`, nested interactive `<a>`/`<button>`, or script-ID collision, before the byte cap and sealing. `html-sb-leaf` closes void tags without text.
  5. Zero-copy 7-byte SWAR clean-text scan in `html-escape-text`; exact-capacity `(strbuf-new total-bytes)` flush in `html-sb-finish`.
- **3.3 The `"u-"` DOM-Clobbering Prefix & Post-Decode Parameter Normalization:** `mvc.params` parses query, `application/x-www-form-urlencoded`, `multipart/form-data` in order:
  1. Enforce body size, `MAX-FORM-FIELDS = 256`, `MAX-KEY-BYTES = 128`. 2. Percent-decode and validate UTF-8. 3. Strip one leading `"u-"` on query/form keys (never JSON).
  4. Fail closed `400` `ParamSpellingConflict` if both `"u-k"` and `"k"` arrive; reject duplicate `_csrf`/`_method` (`len > 1`); `RawParams` keeps multi-values, scalar accessors fail `400 ParamAmbiguousKey` on `len > 1`, `-multi` accessors accept `len >= 1`.
  5. JSON via `json/parse-unique` with pre-scanned depth `<= 32`. 6. `path-params`, `query-params`, `body-params`, `ctx-user-id` stay in disjoint namespaces (anti-IDOR).

## 4. Routing, Controllers, Mandatory CSRF & Sessions

- **4.1 Declarative Resource Router (`mvc.router`):** `defroutes` expands `:resources` and `:nested` (reusing parent `:id<i64>` on shared prefix edges to avoid `web.router/trie-insert` sibling conflicts) into a compiled `web.router/Router` (`router-match-with-head`) plus a compile-time `BearerScopeTable` of `:auth :bearer` prefixes.
  - Path helpers validate `i64` IDs (`0 <= id <= 999999999999999999`) and `str` slugs (rejecting `""`, `/`, `\`, `\0`, `.`, `..`, static sibling collisions); captured `ParamStr` is percent-decoded once, fail-closed `400`.
- **4.2 Authoritative Request Pipeline, `_method` & Mandatory CSRF (`mvc.session` + `mvc.router`):** one non-removable pipeline (GET/HEAD/OPTIONS must not mutate):
  1. Reject duplicate singleton headers `Host`, `Origin`, `Sec-Fetch-Site`, `Content-Type`, `Content-Length`, `Authorization`, `X-CSRF-Token` (`400`). 2. Path-first `BearerScopeTable` classification (`:bearer` routes never read session cookies). 3. Pre-body Origin + session check on H1 POST forms before buffering uploads.
  4. Strict body decode, UTF-8 / `u-` normalization, `_method` override (`POST` only -> `{PATCH, PUT, DELETE}`). 5. Route match + mandatory 3-check `Sec-Fetch-Site` + `Origin` + single-cookie BREACH-masked `mw/csrf-verify-token` (anonymous pre-login `sid` for login CSRF; `session-rotate-id` on login). 6. Inlined `before-action` chain -> action.
  - At most ONE `Set-Cookie` per response (H2-safe).
- **4.3 Controllers, Inlined `before-action` Pipelines & Safe Redirects (`mvc.controller`):** `defcontroller` inlines `(:before fn ...)` as nested `(match (fn ctx) ((BeforeHalt r) r) ((BeforeContinue ctx2) ...))` (no dynamic dispatch).
  - `redirect-to` / `redirect-with-flash` enforce `mvc-safe-local-redirect-p` (`1..4096 B`, single leading `/`, not `//` or `/\`, no C0/DEL/`\`), falling back to `"/"`; external redirects compare parsed canonical `https://` origins. `respond-to` honors `:format :json`, then RFC 9110 `Accept` weights.
- **4.4 Independent CSPRNG Entropy, Deterministic Collision-Free AEAD Nonces & Revocation (`mvc.session`):**
  - Shell CSPRNG `MvcEntropy` fills independent `csp-nonce` (16B base64url, copied to `ReqEnv.nonce`), `sid-rand` (16B base64url), `csrf-mask32` (32B, for `mw/csrf-make-token`); the public CSP nonce is never reused as secret entropy.
  - Master `ALIEN_MVC_SECRET` (`>= 32 B`, abort if short unless `--dev`) HKDF-derives per-`(db-uuid, key-id)` `cookie-aead-key` and `csrf-hmac-key` (`crypto/hkdf-sha256`, fail-closed; salt `"alienmvc-v1-salt"`, info `"alienmvc-v1-cookie-aead|<db-uuid>|<key-id>"` / `"alienmvc-v1-csrf-hmac|<db-uuid>|<key-id>"`, 32 B); one non-rollback 96-bit ChaCha20-Poly1305 nonce allocator per derived key.
  - Each `<db-dir>` persists a unique CSPRNG `db-uuid` in its manifest, so distinct dirs/hosts never derive the same key and a new `key-id` always derives a new key.
  - Before the first seal of a boot, durable modes lock `<db-dir>` via the `DiskDb` `flock` lock-fd and persist the incremented 32-bit `boot-epoch` to `<db-dir>/.mvc_nonce_epoch.<key-id>` (temp-write + `fdatasync` + atomic rename + directory `fsync`); `boot-epoch >= 2^31` fails closed (rotate `key-id`).
  - Nonce = big-endian `boot-epoch:32 || worker-slot:16 || seal-seq:48`, with static unique `worker-slot` (`0..65535`, never wrapping per connection) and monotonic `seal-seq` in `0 .. 2^40 - 1` (exhaustion fails closed; rotate `key-id`).
  - Restore/clone/loss of `.mvc_nonce_epoch.<key-id>` MUST rotate to a never-used `key-id` (or mint a fresh `db-uuid`) before sealing; multi-host clusters use distinct per-host `db-uuid`/`key-id` (or an external monotonic epoch service).
  - Append-only `fdatasync`'d `<db-dir>/.mvc_key_ids` lists every provisioned `key-id`; on a non-empty `<db-dir>` missing its epoch file, startup fails closed unless `<key-id>` is absent from the registry AND provisioned via `--provision-key-id`.
  - Zero-DB / `'stateless` / `DurableMemory`: fresh 32B CSPRNG `boot-salt` and `key-id = "ephem-" || hex16(boot-salt)` per boot (HKDF salt `boot-salt`, info `"alienmvc-v1-cookie-aead|<key-id>"`), `boot-epoch = 0` (cookies die on restart). Failing `sys-random-bytes` or epoch `fdatasync` aborts startup (no deterministic fallback).
  - Cookies (`'epoch-checked` default): plaintext `<= 2,000 B` (`ErrSessionTooLarge`), compact when flash-free, `"__Host-"` when `tls = t`, storing `uid`, `ep`, `abs` (no `role`). Logout inserts `(sid, abs-exp)` into `_mvc_revoked_sids`; demotion bumps `_mvc_user_epochs`.
  - Before replying, the `MvcRepo` Writer synchronously broadcasts `RevokeBarrier` to all Readers and `StreamRevoke` to `StreamBroker` (500 ms timeout -> 503). Session responses send `Cache-Control: private, no-store`; startup requires `web-wall-clock-offset-s > 0`.

## 5. Pure Schemas, Changesets, Data-Only `MvcRepo` & Forward-Only Migrations

- **5.1 Pure Changesets (`mvc.changeset` + `mvc.core`):** `FieldErr`; `(Changeset a)` carries `(model-tag, op-kind, expected-ver, data, errors, valid)` (no cross-model/op confusion); validators `validate-required`, `validate-length` (byte or UTF-8), `validate-range-i64`, `validate-inclusion`, `validate-format` (`regex <= 256 B`, input `<= 16 KiB`), `validate-custom`, `cs-errors->json`.
- **5.2 Pure `defschema` (`mvc.schema`) & Delta-Replicated Data-Only `MvcRepo` (`mvc.model`):**
  - `defschema` requires explicit `:permit (...)` and `:expose t/nil` on every non-PK column, auto-adds CAS `(row-ver i64)` (`:permit () :expose nil`), emits struct, `table-id`, `TableSchema`, unique metadata, `DbRow` codecs, `permit-*`, `changeset-*`, `:expose`-only JSON encoders.
  - `MvcRepo` messages are data (`RepoCmd`/`RepoTxnOp`, no closures). Index queries take `db.types/DbVal` keys over `:index :ordered` (`bt/OrdTree` via `st/db-index-range` / `-desc`, `1 <= limit <= 200`, `offset <= 10000`) and keyset `st/db-pk-range(snap, tbl, after-pk + 1, MAX-I64, limit)`.
  - 1 Writer (`DiskDb`) + `R = 0..4` Readers (each with `web.data/AmortizedLease`); commits broadcast only `(tx-id, lsn, ops)` (`O(|ops|)`, no `DbSnap` copies) with `min-tx-id` read-your-writes.
  - The Writer enforces unique indexes and `RowPrecondition(tbl, pk, expected-row-ver, optional-owner)` inside `stg/disk-db-exec-txn-checked`, adopts the returned `DiskDb` on BOTH `DiskTxnOk` and `DiskTxnErr`, checks `(stg/diskdb-fenced-p db1)`, and latches `fenced = t` (`Err(RepoErrFenced)`). CRUD returns `(res/Result ... RepoErr)`; preloaders run in `RepoCompoundRead` on one `DbSnap`.
- **5.3 Forward-Only Versioned Migrations (`mvc.migrate`):** reserved system table IDs `1..9`: `1=_mvc_migrations`, `2=_mvc_seq`, `3=_mvc_jobs`, `4=_mvc_job_dlq`, `5=_mvc_cron_state`, `6=_mvc_revoked_sids`, `7=_mvc_user_epochs`, `8=_mvc_stream_watermarks`, `9` reserved; user models `>= 10`.
  - `defmigration` stores a macro-time SHA-256 over `(version, schema-defs, up-form)`; `migrate-up!` runs on `DiskDb` before `MvcRepo`, rejecting duplicate, out-of-order, or checksum-drifted versions and checking `diskdb-fenced-p` on both branches.

## 6. Typed Reactive Streams (`mvc.stream`) & Expiry-Fenced Jobs (`mvc.job`)

- **6.1 Typed Per-Channel `StreamBroker`, DB Watermarks & Hardened `/mvc/stream.js`:**
  - `StreamOp`: `StreamAppend | StreamPrepend | StreamReplace | StreamUpdate` need a materialized `SafeHtmlFragment` (`<= 256 KiB`, no closures); `StreamRemove` needs `frag == nil`. Channels `^[a-z0-9:_-]{1,64}$`. `/mvc/stream` (SSE) and `/mvc/ws` run on HTTP/1.1 (v1 HTTPS terminates at a same-origin reverse proxy).
  - Streamed writes atomically bump `_mvc_stream_watermarks` (`table-id = 8`). `StreamBroker` wraps `LiveAdmissionController` with per-channel `(broker-seq, K=256 ring)` and per-subscriber `(last-sent-seq, gap-pending)`: drops `seq <= broker-seq`, forwards `broker-seq + 1`, and on gaps re-anchors to `db-watermark` with `event: mvc-resync(min_snap_seq)`.
  - Clients then fetch an authorized snapshot and attach via CSRF-protected `POST /mvc/stream/grant` (cursor cases: `after_seq == broker-seq`, `> broker-seq`, in-ring replay, resync retry).
  - `StreamRevoke` runs in `StreamBroker`'s single mailbox, recording `(uid, min-valid-epoch, revoked-sid)` and disconnecting matches before ack. Partials omit writer CSRF; `/mvc/stream.js` (~1.8 KB `defer` script from `StaticBundle`) reads viewer CSRF from `<script type="application/json" id="aw-csrf">`, targets only `/^u-[a-z0-9_-]{1,64}$/` inside `#aw-live-root`, parsing in an inert `createHTMLDocument("")` `<template>` with allowlisted tags/attrs.
- **6.2 Expiry-Fenced Durable Background & Cron Jobs (`mvc.job`):**
  - Tables `_mvc_jobs` 3, `_mvc_job_dlq` 4, `_mvc_cron_state` 5; payloads `<= 64 KiB`, `max-attempts >= 1` (default 5), `lease-ms in 1..2^40` (`MVC-JOB-MAX-LEASE-MS`, overflow-checked); `RepoWriteBatch.outbox-jobs` enqueues atomically with domain writes.
  - Claiming pending or reclaiming expired (`now > lease-until`) jobs moves `attempts >= max-attempts` to DLQ, else increments `attempts` and `lease-epoch`. `lease-renew!`, `job-complete!`, retry (`min(base * 2^attempts, 300_000)`), and DLQ writes assert `(status == running) and (lease-epoch == expected) and (now-unix-ms <= lease-until-unix-ms)`.
  - Workers use `acr_supervisor` + `xa-try`; cron uses `cron/cron-parse` + `cron-next` with `max-catchup = 1`; delivery is at-least-once.

## 7. Unified App Boot, Rate Limiting, Test Harnesses & CLI Scaffolder

- **7.1 Single-Call App Boot (`mvc.app`):** `defapp` builds a boot function returning a `Result` handle (`:secret-env` excludes `:secret`; short/absent secret fails closed unless `:dev-ephemeral-secret`). `mvc-serve`:
  1. Validates secret, HKDF keys, wall clock. 2. Opens `DiskDb`, runs `migrate-up!`, `fdatasync`s the nonce epoch, spawns `MvcRepo` + `AmortizedLease` Readers. 3. Compiles `Router`/`BearerScopeTable` and `StaticBundle` with `mw/default-csp-cfg` (`form-action 'self'`).
  4. Spawns `RateLimitActor` + `web.proxy/TrustedProxyCfg` (Phase 2 ignores spoofable `X-Forwarded-For` when `peer-addr == ""`, keying by `uid`/`sid`; Phase 4 wires `acr-tcp-peer-addr`). 5. Spawns `StreamBroker` and supervised jobs.
  6. Runs the H1/SSE dispatcher with `DrainCoord`, per-request `MvcEntropy`, BREACH-safe `:gzip` (non-cookie `RespBytes` only). `mvc-drain-stop` drains via `503` + `Connection: close` and flushes `DiskDb`.
- **7.2 Two Distinct Test Harnesses (`mvc.test_pure` vs `mvc.test_acr`):** `mvc.test_pure` (`--caps none --strict-types`): zero-socket pipeline client with deterministic `MvcEntropy`, cookie jar, auto-CSRF; `mvc.test_acr` (`--acr --strict-types`): `DurableMemory` `MvcRepo`, `StreamBroker`, `JobPool`, crash/fence/stale-lease injection.
- **7.3 CLI Scaffolder (`tools/mvc/alien_mvc.aln` -> `build/alien-mvc`):** `<= 3,000` LOC, fns `<= 150` LOC: `alien-mvc new <app> [--template mvc|web-api]`, `gen scaffold|model|migration|touch-schema`, `routes`, `db:migrate|db:status`, `dev --port 8080` (`DevReloadHub`).

## 8. Security Architecture & Threat Model

- **XSS & DOM Clobbering:** Section 3 (`SafeHtmlBuilder` metadata, 16 MiB cap, pre-seal `html-sb-embed`, depth `> 128`), opaque `SafeHtmlFragment`, inert `<template>`, `"u-"` on `id`/`name`/`<label for>`, `#aw-live-root`, banned `u-*`/`_*` columns.
- **CSRF & `_method` Smuggling:** Section 4.2 pipeline. **Mass Assignment, Param Pollution & IDOR:** mandatory `:permit`/`:expose`, `row-ver` CAS, Section 3.3 normalization (disjoint `path`/`query`/`body`/`ctx-user-id`).
- **Open Redirect & Session Forgery:** `mvc-safe-local-redirect-p` (`<= 4096 B`); per-`(db-uuid, key-id)` keys, `flock` + `fdatasync` nonces, `<= 2,000 B` cookies, `RevokeBarrier` + `StreamRevoke`, live DB `role` lookup.
- **Streams, Fenced Storage, Jobs & Crypto Boundary:** pre-body H1 POST gate, deny-all `stream-authz` + `AttachGrant`, `_mvc_stream_watermarks`, both-branch `diskdb-fenced-p`, expiry-checked job CAS, zero hand-rolled crypto.

## 9. Formal Verification Matrix (`bench/verify/mvc/AlienMvcSafety.lean`)

Lean 4.36.0 (`Init`-only, 0 `sorry`, 0 `admit`, 0 custom axioms), 6 pure state machines:

- **M1 (`SafeHtmlEmbedStateMachine`):** `total-bytes + reserved-close-bytes <= 16 MiB`, `depth <= 128`, pre-seal `html-sb-embed`, void-safe `html-sb-leaf`, `"aw-live-root"` exclusion, `SafeHtmlFragment` invariants (`lib/web/html.aln`, `lib/mvc/view.aln`).
- **M2 (`PipelineCsrfMethodSafety`):** `headers -> pathAuthMode -> preBodyGate -> route -> authCsrfGate -> before* -> action`, `BearerScopeTable == RoutePolicy.auth-mode`, `_method` restriction (`lib/mvc/{params,router,session,controller}.aln`).
- **M3 (`StrongParamsAndNamespaceSafety`):** `u-` strip, spelling-conflict reject, scalar 400 on `len > 1`, opt-in `:permit`, disjoint namespaces (`lib/mvc/{params,schema}.aln`).
- **M4 (`BeforeActionFailClosed`):** any `BeforeHalt r` prevents the action (`lib/mvc/{core,controller}.aln`).
- **M5 (`ChangesetRedirectNonceSafety`):** `valid = true` iff `errors` empty, `(model-tag, op-kind)` tagging, `mvc-safe-local-redirect-p`, unique nonces (`boot-epoch:32 || worker-slot:16 || seal-seq:48 < 2^40`) (`lib/mvc/{changeset,controller,session}.aln`).
- **M6 (`MigrationStreamJobFencingSafety`):** ascending checksum-verified migrations, `StreamBroker` duplicate drop and gap resync, claim-time `attempts < max-attempts`, expiry-checked `lease-epoch` fencing (`lib/mvc/{migrate,stream,job}.aln`).

## 10. Head-to-Head Full-Stack MVC Benchmark Suite & Runtime Gap Closing Plan

- **10.1 Full-Stack MVC Benchmark (`bench/web/mvc/`):** Multi-User Board app (`Post`, `Comment`; 50 posts + 100 comments; sessions, Origin/Fetch-Metadata, CSRF, validation) driven by `mvc_loadgen.go` (`W = 4`, pinned `SERVER_CPUS`/`CLIENT_CPUS`, 64 concurrency, `>= 2,000 ms`, `>= 8,000` reqs, median + `[min-max]` in [`bench/web/mvc/README.md`](../../../bench/web/mvc/README.md), [`bench/web/mvc/results.json`](../../../bench/web/mvc/results.json)).
  - `M1..M4`: SSR index, JSON `GET /api/v1/posts`, form POST create (CSRF + Changeset + write), invalid POST (422).
  - Arms: AlienMVC (`--acr --strict-types -O2`) vs Raw AlienWeb (M1 2.78x, M2 0.85x, M3 0.43x, M4 0.57x; `>= 0.95x` open on M2-M4), Go (`net/http` + `html/template`), Bun and Node.js (`worker_threads` + `SO_REUSEPORT`), Python (`asyncio` + SQLite WAL).
- **10.2 Closing Remaining AlienWeb/ACR & Compiler Runtime Gaps:** Phase 2 lands `web.data/AmortizedLease` and Wave 5 `web.proxy` (`TrustedProxyCfg`, `DrainCoord`). Phase 4 (with ACR owner) wires `acr-tcp-peer-addr` for CIDR extraction, profiles vDSO `clock_gettime` + epoll wake, shrinks the W5 5k-subscriber footprint (`160.5 MB` vs Go `88.5 MB`) + H2 streaming / pre-body TLS hooks, and tunes SSR/JSON hot paths via A/B runs.

## 11. Wave R0 File Layout & Phased Delivery Plan

- **11.1 Modular File Layout:**
  - Web prereqs: `lib/web/html.aln` (~1,180 LOC, `!pure`), `lib/web/data.aln` (~640, `AmortizedLease`), `lib/web/proxy.aln` (`<= 1,400`, `TrustedProxyCfg`, `DrainCoord`).
  - Pure `lib/mvc/` (each `<= 2,000`): `core.aln` (~200), `changeset.aln` (~320), `schema.aln` (~480), `types.aln` (~280), `params.aln` (~460), `view.aln` (~560), `form.aln` (~340), `session.aln` (~440), `router.aln` (~500), `controller.aln` (~380), `test_pure.aln` (~320).
  - ACR `lib/mvc/`: `migrate.aln` (~300), `model.aln` (~700), `stream.aln` (~540), `job.aln` (~480), `app.aln` (~1,100), `test_acr.aln` (~260). Tools/proofs: `tools/mvc/alien_mvc.aln` (~750 / 3,000), `examples/mvc/alienmvc_board.aln` (~150), `bench/verify/mvc/AlienMvcSafety.lean` (~1,400), `tests/mvc/*.aln`, `bench/web/mvc/*`.
  - Ownership: web owner owns `lib/mvc/*`, `tools/mvc/`, `examples/mvc/`, `tests/mvc/`, `bench/web/mvc/`; mobile owner `lib/touch/runtime_mods/mvc.aln` (via `mvc.core` + `mvc.schema` / `gen touch-schema`); crypto owner the primitives; ACR owner coordinates Phase 4 `src/` edits.
- **11.2 Phased Delivery Plan:**
  - **Phase 0:** unanimous 3/3 `APPROVE (0C/0H/0M)`.
  - **Phase 1:** `SafeHtmlBuilder`/`SafeHtmlFragment` extensions + pure `lib/mvc/{core,changeset,schema,types,params,view,form,session,router,controller,test_pure}.aln` + `tests/mvc/mvc_core_test.aln` (incl. `.xao`/`wasm32`).
  - **Phase 2:** `lib/web/proxy.aln`, `AmortizedLease` in `lib/web/data.aln`, ACR `lib/mvc/{migrate,model,stream,job,app,test_acr}.aln`, `examples/mvc/alienmvc_board.aln`, `tests/mvc/mvc_fullstack_test.aln`.
  - **Phase 3:** `tools/mvc/alien_mvc.aln`, `bench/verify/mvc/AlienMvcSafety.lean` (128+ theorems, 0 `sorry`), `docs/mvc.md`, `bench/web/mvc/` (6-arm `RUNS=5` + `render_svg.aln`).
  - **Phase 4:** pure-library HTTP/1.1 keep-alive (1,000-req cap), compiled `html-sb-run` builder programs (M1 2.4x faster), single-pass `mvc`/`web.html` hot paths.
