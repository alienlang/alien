# AlienMVC: Compile-Time Full-Stack MVC Framework for Alien (`mvc`)

> **Status:** Design Specification (v3.2, Final Unanimous Convergence: Opus, Sol, Neon)
> **Related docs:** [Alien App Builder Guide](../../app-builder.md) · [AlienMVC User Guide](../../mvc.md) · [Universal AlienMVC Design](alien-mvc-universal-design.md) · [AlienWeb Design](alien-web-design.md) · [AlienWeb Guide](../../web.md) · [AlienDB Design](../db/alien-db-design.md) · [AlienDB Guide](../../db.md) · [Alien-UI Design](../touch/alien-ui-design.md) · [ACR Runtime](../../acr.md) · [Language Guide](../../language-guide.md) · [Verification & Security](../../verification-and-security.md) · [Benchmarks](../../benchmarks.md)

---

## 1. Motivation, Goals & Non-Goals

### 1.1 The Boilerplate Gap on Top of a Fast Engine

Alien already ships a complete, high-performance full-stack runtime and library foundation:

- **HTTP / TLS / RPC / Live transport (`lib/web/`)**: compiled two-tier radix router, hardened HTTP/1.1, TLS 1.3 + HTTP/2, HTTP/3 + QUIC, RFC 6455 WebSocket, SSE, `SafeHtml` / `SafeHtmlBuilder` 7-byte SWAR escaping, AEAD cookies (`web.mw`), BREACH-masked synchronizer & double-submit CSRF, HS256/HS512/Ed25519 JWT, token-bucket rate limiting, multipart uploads, `StaticBundle`, `DevReloadHub`, `CdcBroker`, `LiveAdmissionController`, and `LeaseAuthority`, verified by 13 Lean 4 formal models in `bench/verify/web/AlienWebSafety.lean` (see `bench/web/README.md` for per-workload benchmark tables).
- **Embedded & distributed database (`lib/db/`)**: MVCC snapshots (`DbSnap`), hash and ordered (`bt/OrdTree`) secondary indexes, B-tree, WAL + checkpoint durability (`DurableMemory`, `DurableWalBuffered`, `DurableTier2Sync`), strict serializable & SI transactions, SQL, FTS, vector search, Raft replication, and `deftable` macro (`lib/db/dsl.aln`).
- **Actors, supervision & scheduling (`lib/acr_*.aln`, `lib/cron.aln`)**: M:N green actors, typed `one-for-one` / `one-for-all` supervisors, ETS, and pure Vixie/Quartz cron scheduling.

Yet writing a real CRUD + real-time MVC application today still incurs heavy manual plumbing. In `examples/web/alienweb_fullstack.aln`, a minimal 2-entity real-time board (`BoardItem` + `counter`) takes **1,036 LOC**:

- **Manual MVCC store actor, `BoardCmd`/`BoardReply` ADTs, timeout `recv-match` loops, lease acquire/release, CDC JSON formatting:**
  - **Approx. LOC:** ~210
  - **Why It Hurts:** Repeated for every single entity
- **Deeply nested `(wh/h-el 'span (list (wh/AAttr ...)) (list (wh/h-text ...)))` and manual `SafeHtmlBuilder` chains:**
  - **Approx. LOC:** ~120
  - **Why It Hurts:** Hard to read/refactor; no layouts, partials, or CSRF form helpers
- **Magic-integer `RouteSpec` IDs + giant `(case id ...)` dispatch + per-handler Origin/Content-Type/JSON/400/415/422 checks:**
  - **Approx. LOC:** ~110
  - **Why It Hurts:** Brittle route numbering; easy to forget CSRF/auth/validation
- **Hand-rolled HTTP/WS/SSE TCP accept/frame loops, `LiveHub` actor, and raw browser `app.js` DOM mutation script:**
  - **Approx. LOC:** ~380
  - **Why It Hurts:** Every real-time app re-invents streaming + reconnection + DOM updates
- **Manual CLI args, startup wiring, and test harness:**
  - **Approx. LOC:** ~216
  - **Why It Hurts:** No single-call app boot or in-process test client

### 1.2 Primary Goals

1. **Full-stack MVC ergonomics with ~7-8× less boilerplate**: collapse a full-stack real-time CRUD + auth + validation + JSON/HTML app from ~1,036 LOC to ~130-160 LOC using hygienic Alien macros (`defschema`, `defmodel`, `defmigration`, `defview`, `deflayout`, `defcontroller`, `defroutes`, `defjob`, `defapp`).
2. **Low-tax compile-time dispatch & streaming**: every declarative macro expands at compile time into monomorphic typed Alien structs, compiled `web.router` radix tries, direct monomorphic controller dispatch with inlined `before-action` chains (zero reflection / dynamic method lookup), and single-pass `SafeHtmlBuilder` streaming, targeting **`>= 0.95×` matched-feature Raw AlienWeb** on like-for-like M1-M4 MVC workloads while remaining orders of magnitude faster than dynamic MVC frameworks (Ruby, Django, FastAPI).
3. **Zero weakening of AlienWeb / AlienDB security invariants**:
   - Preserve `web.html`'s opaque unforgeable `SafeHtml` boundary, opaque materialized `SafeHtmlFragment`, and `"u-"` DOM-clobbering prefix on `id`/`name`.
   - Enforce AlienWeb's full 3-check `Sec-Fetch-Site` + `Origin` rule, mandatory framework-level BREACH-masked CSRF (single `Set-Cookie`, H2-safe), mandatory explicit `:permit` & `:expose` allowlists, strict post-decode ambiguity rejection, local open-redirect blocking, HKDF-separated AEAD session & CSRF subkeys, deterministic collision-free 96-bit AEAD nonces, synchronous revocation propagation, and fail-closed `before-action` chains.
   - Delegate **all** cryptographic primitives exclusively to existing public APIs in `crypto`, `web.mw`, `web.auth`, and `webauth` (never duplicating or modifying crypto implementations owned by the crypto owner).
4. **Pure core (`--caps none --strict-types`), thin ACR shell, and cross-target reuse (`touch` / Wasm)**: isolate dependency-free shared ADTs in `mvc.core` (importing only `result`) and keep schema/changeset/routing/view/form/session/controller logic 100% pure so pure modules compile cleanly to native, iOS/Android AOT (`--out-obj`), and `wasm32`, with a dedicated monomorphic source generator for `.ambc` Touch Pure Profile builds.
5. **Single static native binary with clear operational semantics**: compile an entire MVC app into one static binary with zero external dependencies, honest durability/delivery/transport contracts, and clean fail-closed `DiskDb` fencing.
6. **Close remaining full-stack runtime gaps**: pair AlienMVC with targeted runtime/compiler follow-ups (`AmortizedLease` promoted into Phase 2; TCP `getpeername`, ACR park/wake + vDSO clock, compact parked-actor memory, H2 SSE hooks, and Wave-11 hot-path inlining in Phase 4).

### 1.3 Explicit Non-Goals

- **No reader or parser changes**: all macros use strictly valid existing Alien S-expressions (`(...)`, `:keyword` symbols, `#(...)`, quasiquote/unquote, `var#` auto-gensyms).
- **No runtime reflection or dynamic monkey-patching**: every model field, route helper, association preloader, and view binding is statically type-checked under `--strict-types`.
- **No raw unescaped HTML bypass in templates**: there is no `html_safe` / `raw` escape hatch in `defview`. Composing pre-rendered subviews/layouts works exclusively via unforgeable `SafeHtml` values (`:embed` / `:yield`).
- **No custom ORM SQL string concatenation**: models execute through typed `db.store` / `db.storage` APIs only.
- **No crypto re-implementation**: `mvc` never implements HMAC, HKDF, AES, ChaCha20, Argon2, or JWT parsing directly; it calls `crypto/hkdf-sha256`, `web.mw`, `web.auth`, and `webauth` public entry points.
- **No client-side SPA JS framework**: browser reactivity is server-rendered `SafeHtmlFragment` stream patches (`mvc.stream`) plus optional `wasm32-web` RPC (`web.wasm_rpc`).

---

## 2. System Architecture, Module Boundaries & Cross-Target Seams

### 2.1 Layered Architecture (Pure Core vs. Impure ACR Shell)

```text
+------------------------------------------------------------------------------+
| User Application (single file or multi-module, --acr --strict-types -O2)     |
|   defschema | defmodel | defmigration | defview | deflayout | defcontroller  |
|   defroutes | defjob | defapp                                                |
+--------------------------------------+---------------------------------------+
                                       | compile-time hygienic macro expansion
                                       v
+------------------------------------------------------------------------------+
| PURE LEAF (imports ONLY result; --caps none --strict-types; Mobile/Wasm/AOT) |
|  mvc.core       Shared ADTs: (BeforeOutcome ctx resp), FieldErr,         |
|                     (Changeset a), RawParams, PermittedParams, Page,         |
|                     RouteDoc, RepoErr                                        |
+--------------------------------------+---------------------------------------+
                                       |
+--------------------------------------+---------------------------------------+
| PURE CORE (--caps none --strict-types, zero sockets, zero disk, zero actors) |
|  mvc.changeset  Pure validation pipeline (required, length, range,       |
|                     inclusion, bounded regex/format, custom predicates,      |
|                     JSON errors)                                             |
|  mvc.schema     Pure defschema macro (struct with row-ver, TableSchema,  |
|                     table-id fn, unique-col metadata, mandatory opt-in       |
|                     :permit create/update, Changeset create/update, DbRow    |
|                     codecs, mandatory opt-in :expose JSON)                   |
|                     Imports ONLY result, mvc.{core,changeset},           |
|                     db.types, json (ZERO web.* / acr_* imports!) |
|  mvc.types      Web ADTs: MvcEntropy, MvcReq, MvcResp, MvcCtx, Flash,    |
|                     SessionData, AuthUser, StreamOp, RoutePolicy, AppCfg     |
|  mvc.params     Bounded query & form (post-decode u-* normalization +    |
|                     spelling-conflict reject + RawParams multi-map + scalar  |
|                     400 on len>1), multipart, depth-32 unique-key JSON,      |
|                     _method gate, separate path/query/body namespaces        |
|  mvc.view       Compile-time flat :keyword S-expr DSL -> SafeHtmlBuilder |
|                     (flat let* expansion, mvc__fold-html, layouts, partials) |
|  mvc.form       CSRF-bound form-for, _method hidden inputs, u-* label    |
|                     alignment, inline Changeset error rendering              |
|  mvc.session    HKDF subkey derivation, deterministic 96-bit AEAD nonces,|
|                     AEAD cookie codec via web.mw (<=2,000 B, abs+sliding |
|                     exp, session-epoch), single-cookie BREACH-masked CSRF    |
|  mvc.router     Pure defroutes macro -> web.router radix trie,       |
|                     BearerScopeTable (path-first auth policy), :resources /  |
|                     :nested / :scope, named path helpers, RouteDoc table     |
|  mvc.controller defcontroller (compile-time inline before-action chain), |
|                     render/json/redirect (local-only <=4096 B)/respond-to    |
|  mvc.test_pure  Pure zero-socket in-process MVC engine test client       |
|                     (deterministic MvcEntropy, cookie jar, auto-CSRF)        |
+--------------------------------------+---------------------------------------+
                                       | pure data-only RepoCmd / StreamOp
                                       v
+------------------------------------------------------------------------------+
| IMPURE ACR + STORAGE SHELL (--acr --strict-types)                            |
|  mvc.migrate    Forward-only versioned _mvc_migrations table, macro-time |
|                     schema+up checksum guard, startup run directly on DiskDb |
|  mvc.model      defmodel macro + data-only MvcRepo Writer + O(|ops|)     |
|                     delta-replicated Reader actors (DiskDb + AmortizedLease +|
|                     row-ver CAS + writer-owned uniqueness + batch preload)   |
|  mvc.stream     Typed per-channel StreamBroker (SafeHtmlFragment only,   |
|                     zero closures, LiveAdmissionController AttachGrant,      |
|                     DB watermark gap detection, sync revoke) + /mvc/stream   |
|                     SSE + /mvc/ws + /mvc/stream/grant + /mvc/stream.js       |
|  mvc.job        Durable _mvc_jobs / _mvc_job_dlq / _mvc_cron_state +     |
|                     expiry-checked lease-epoch fencing + acr_supervisor pool |
|  mvc.app        Single-call defapp / mvc-serve boot: H1 connection       |
|                     dispatcher (finite reqs + /mvc/stream SSE + /mvc/ws),    |
|                     optional TLS/H2 finite path, RateLimitActor, Wave-5      |
|                     web.proxy (TrustedProxyCfg + DrainCoord), DevReload  |
|  mvc.test_acr   Full-stack ACR + DurableMemory DiskDb integration tests  |
+--------------------------------------+---------------------------------------+
                                       | reuses existing hardened foundations
                                       v
+------------------------------------------------------------------------------+
| Existing Foundations: web.* | db.* | uri | json | cron |   |
|                       crypto | webauth | acr_supervisor | acr_net    |
| Wave 5 Prereq (before Phase 2): web.proxy (TrustedProxyCfg, DrainCoord)  |
+------------------------------------------------------------------------------+
```

### 2.2 Strict Macro Hygiene, Qualification & Compilation Contract

Per Alien's staged macro rules (`docs/language-guide.md`, Sections 9 & 10):

1. **Sandboxed pure expansion**: every macro runs in `xa-jit-sandbox` with `--caps none`. Expansion-only helpers stay `def-` (private). Only checked runtime helpers referenced in emitted code are exported with an explicit `mvc__` prefix (e.g., `mvc.view/mvc__fold-html`).
2. **Full symbol qualification (zero generated imports)**: macros cannot emit `(import ...)` or `(module ...)`, and caller aliases are not valid inside macro output. Every emitted type and runtime reference uses its **canonical fully-qualified module path** (`db.types/TableSchema`, `mvc.core/Changeset`, `web.html/html-sb-open`, etc., matching `lib/db/dsl.aln`). Caller files predeclare the standard imports (or `alien-mvc new` scaffolds them).
3. **Hygienic locals & flat expansion**: macro-introduced locals use `var#` auto-gensyms. `defview` emits flat `(let* ((b1# ...) (b2# ...) ...) bN#)` chains rather than deeply nested calls, keeping AST depth O(1) and well below `xa-jit-sandbox`'s 20,000-node expansion budget.
4. **Module-order rule for `defschema` / `defmodel`**: because Alien expands `(module ...)` export/struct declarations before user macros, `(defschema ...)` and `(defmodel ...)` are used at top level in application files (or via generated `.aln` module files emitted by `tools/mvc/alien_mvc.aln` for shared multi-module schemas). Phase 1 includes a multi-module + `.xao` + aliased-import + caller-shadowing compiler test verifying all macro expansions under `--strict-types`.
5. **Exact generated-symbol collision checking**: `defschema` and `defmodel` collect the **complete set of emitted symbol names** (struct, constructor, predicate, field getters, `with-<field>` updaters if any, `schema`, `table-id`, `permit-*`, `changeset-*`, `find`, `all`, `count`, `paginate-*`, `find-by-*`, `range-*`, `preload-*`) and reject any duplicate or column starting with `"u-"` or `"_"` at macro-expansion time (catching collisions like a `with-title` column alongside `title` automatically!).
6. **Effect polymorphism (`!e`) & size limits**: every emitted `def` carries full `--strict-types` parameter, return, and effect annotations (preserving explicit `!e` parameters, never erasing to `any`). Every library file in `lib/mvc/` stays `<= 2,000` LOC (target `250-700` LOC), every tool file `<= 3,000` LOC, every function `<= 150` LOC, zero `static` mutables, and all runtime hot loops strictly tail-recursive (noting that compile-time macro AST walkers and bounded-depth `<= 128` HTML tree walks operate on bounded depth).

### 2.3 Cross-Target Reuse Contract (`touch` / Alien-UI Seams)

To let mobile and WebAssembly apps (e.g., `examples/alienpic/`, `lib/touch/mvc.aln` owned by the mobile owner) reuse AlienMVC cleanly without pulling HTTP, ACR actors, or `DiskDb`:

1. **Zero-Dependency Leaf (`mvc.core`)**: imports ONLY `result` and exports `(data (BeforeOutcome ctx resp) (BeforeContinue (ctx ctx)) (BeforeHalt (resp resp)))`, `FieldErr`, `(Changeset a)`, `RawParams`, `PermittedParams`, `Page`, `RouteDoc`, and `RepoErr`.
2. **Pure Schema Module (`mvc.schema`)**: imports ONLY `result`, `mvc.core`, `mvc.changeset`, `db.types`, and `json` (ZERO `web.*`, `acr_*`, or `db.storage` imports!). Compiles cleanly under `--caps none --strict-types` for **native, iOS/Android AOT (`--out-obj`), and `wasm32`** (verified by a Phase 1 multi-target CI gate).
3. **Standalone Monomorphic `.ambc` Touch Pure Profile Generator**: because `lib/touch/fe.aln` rejects `(module ...)`, `(import ...)`, generic `(struct (Foo a) ...)` / `(data (Bar a b) ...)`, user `defmacro`, unordered `map` ops, floats, and `!strbuf`, `.ambc` bytecode builds do **not** import `mvc.core` directly; instead, `tools/mvc/alien_mvc.aln gen touch-schema` emits standalone **module-free, import-free, map-free, float-free, monomorphically specialized** `.aln` source (flattening `PostChangeset`, `TouchBeforeOutcome`, `FieldErr`, `Post`, and typed route path helpers into concrete symbol-named structs/ADTs) supporting `required`, byte `length`, `range-i64`, `inclusion`, and `custom` validators (while `regex` format validators stay native/AOT/Wasm-only).
4. **Canonical Shared Flat `:keyword` View Subset**: Section 3.1 freezes the portable element grammar `(:<tag> :prop val ... children...)` and portable control forms (`:text`, `:int`, `:if`, `:when`, `:let`, `:let*`, `:for`, `:frag`). Web-only forms (`:embed`, `:yield`, `:live-root`, `:json-script`, `:bootstrap`) stay strictly in `mvc.view`; `touch.mvc` lowers the portable subset to zero-alloc `VNode` + style-table packing.
5. **Pure Route Descriptors & Typed Path Helpers (`mvc.router`)**: `RouteDoc` lives in `mvc.core`, and `mvc.router` stays `--caps none --strict-types` (zero ACR/disk imports) so AOT/Wasm apps share the exact URL path space with Web SSR (and `gen touch-schema` emits first-order deep-link helpers for `.ambc`).

---

## 3. Compile-Time View Engine & Additive `SafeHtmlBuilder` Extensions

### 3.1 Pure Alien S-Expression View Syntax (Zero Reader Changes, Zero Ambiguity)

```lisp
(defview post-card ((p Post) (show-delete bool) (csrf str))
  (:article :class "card" :id (cat "post-" (str (post-id p))) :data-post-id (str (post-id p))
    (:h2 (:a :href (post-path (post-id p)) (post-title p)))
    (:p :class "meta" "Post #" (:int (post-id p)))
    (:p (post-body p))
    (:when show-delete
      (:form :action (post-path (post-id p)) :method "POST"
        (:input :type "hidden" :name "_method" :value "DELETE")
        (:input :type "hidden" :name "_csrf" :value csrf)
        (:button :type "submit" :class "danger" "Delete")))))
```

**Grammar & Compile-Time Rules:**

1. **Element form `(:<tag> [attr-pairs...] [children...])`**:
   - A list whose `car` is a `:keyword` symbol NOT in the reserved control-form set is an HTML element.
   - Immediately after `:<tag>`, every bare `:keyword` symbol MUST be paired with a value expression (`:attr expr`); a trailing unpaired `:keyword` is a compile-time macro error.
   - The first non-bare-`:keyword` form starts the children (nested elements and control forms are lists, never bare symbols, so parsing is 100% unambiguous).
   - Attribute classification at macro time:
     - `:data-<suffix>` / `:aria-<suffix>` -> validated `html-safe-suffix-p` at macro time -> `html-sb-data` / `html-sb-aria`
     - URL attrs (`:href`, `:src`, `:action`, `:formaction`, `:cite`, `:poster`) -> `html-sb-attr-url`
     - Boolean attrs (`:disabled`, `:checked`, `:selected`, `:readonly`, `:required`, `:multiple`, `:autofocus`, `:open`) -> `html-sb-bool`
     - `:id` -> `html-sb-attr-id` (unconditionally prepends `"u-"`, matching `web.html`)
     - `:for` on `:label` -> **unconditionally prepends `"u-"`** (exact 1:1 parity with `html-sb-attr-id`: `"title"` -> `"u-title"`, `"u-x"` -> `"u-u-x"`, so `<label :for k>` ALWAYS matches `<input :id k>`!)
     - Other allowlisted attrs -> `html-sb-attr` (auto-prefixes `name` with `"u-"` except `<meta name="viewport">`)
   - **Compile-time static rejections** (in addition to runtime defense-in-depth in `SafeHtmlBuilder`):
     - Disallowed tags (`:script`, `:style`, `:iframe`, `:object`, `:embed`, `:svg`, `:math`) and disallowed attributes (`:onclick`, `:onload`, `:style`, `:srcdoc`, `:srcset`, `:http-equiv`).
     - `class` on `<meta>` or `<link>` (matching `tag-attr-ok-p`).
     - Children inside void elements (`:meta`, `:link`, `:input`, `:img`, `:br`, `:hr`).
     - Nested element children inside RCDATA elements (`:title`, `:textarea`).
     - Statically visible nested `:form` inside `:form`, or interactive (`:a` / `:button`) inside `:a` / `:button`.

2. **Reserved Control & Composition Forms:**
   - **Portable subset (shared with `touch.mvc`)**:
     - `(:text expr)`: escaped `str` text (also default for string literals and non-keyword child expressions).
     - `(:int expr)`: `i64` decimal formatting via `html-sb-int` (pushing decimal digits via `str` into builder chunks, then copied once in `html-sb-finish`).
     - `(:if cond then-form [else-form])` / `(:when cond body...)`: conditional emission threading builder `b#`.
     - `(:let ((x expr) ...) body...)` / `(:let* ((x expr) ...) body...)`: lexical bindings.
     - `(:for (item Type) list-expr body...)`: explicitly typed loop binder expanding to exported tail-recursive polymorphic helper `(mvc.view/mvc__fold-html list-expr b# (lambda ((item Type) (acc# web.html/SafeHtmlBuilder)) -> web.html/SafeHtmlBuilder ...))`, which compiles 100% under `--strict-types` with zero `letrec`.
     - `(:frag child...)`: splice siblings without wrapper element.
   - **Web-only composition & script forms (strictly in `mvc.view`)**:
     - `(:embed safe-html-expr)`: embed a pre-sealed `web.html/SafeHtml` fragment (type-checked to be `SafeHtml`, NEVER `str`).
     - `(:yield)`: valid ONLY inside `(deflayout name (params...) body...)`, which injects a hygienic parameter `content#` of type `web.html/SafeHtml` and emits `(:embed content#)`.
     - `(:live-root body...)`: emits the trusted `<div id="aw-live-root">...</div>` stream container via `html-sb-live-root-open` (at most once per document; user `id`s are always `"u-"`-prefixed so they can never collide with `#aw-live-root`!).
     - `(:json-script id-str json-expr)`: emits validated `aw-*` JSON data script via `html-sb-json-script` (including `(:json-script "aw-csrf" ...)` for `/mvc/stream.js`!).
     - `(:bootstrap asset-sym mf-expr nonce-expr)`: emits manifest-verified classic `<script src="..." nonce="..." defer></script>` via `html-sb-bootstrap` (where `mf-expr` is bound at startup to registered static assets and `nonce-expr` is the per-request `ReqEnv.nonce` from trusted `AppCfg`/`MvcCtx`, NEVER untrusted input!).

### 3.2 Additive Sealed `SafeHtmlBuilder` & `SafeHtmlFragment` Extensions in `lib/web/html.aln`

Strictly additive, backward-compatible extension to `lib/web/html.aln` (currently 874 LOC -> staying ~1,180 LOC `<= 2,000` LOC cap), keeping `make-safehtml`, `make-safehtmlfragment`, and `make-safehtmlbuilder` **100% unexported**:

1. **Extended private metadata computed across ALL THREE `SafeHtml` minting paths**:
   - `SafeHtml` adds unexported fields: `(max-depth i64)`, `(has-doc-root bool)` (true iff doctype OR any `html`/`head`/`body` element appears at **ANY depth**!), `(contains-form bool)`, `(contains-interactive bool)` (true iff any `<a>` OR `<button>` appears at any depth!), `(script-ids (list str))`, `(has-dup-script-id bool)`, and `(has-live-root bool)`.
   - **ALL THREE minting paths populate all metadata fields identically**:
     1. `html-sb-finish` / `html-sb-finish-checked` (from `SafeHtmlBuilder` state),
     2. `html-render-safe` / `html-render-safe-with` (computed during the `HtmlNode` tree walk, so `HtmlNode`-rendered `SafeHtml` can NEVER bypass embed checks!),
     3. `html-render-table-page-safe` (`max-depth = 7`, `has-doc-root = t`, `contains-form = nil`, `contains-interactive = t`, `script-ids = nil`, `has-dup-script-id = nil`, `has-live-root = nil`).
   - `SafeHtmlBuilder` adds unexported fields: `(max-depth i64)`, `(total-bytes i64)`, `(reserved-close-bytes i64)` (sum of `3 + len(lower-name tag)` for all non-void open elements on `stack`, PLUS `1` whenever `pending == t` to reserve the pending start-tag `>` delimiter!), `(has-doc-root bool)`, `(form-depth i64)`, `(interactive-depth i64)` (tracking BOTH `<a>` AND `<button>`!), `(contains-form bool)`, `(contains-interactive bool)`, `(script-ids (list str))`, `(has-live-root bool)`, and `(overflowed bool)` (sticky!).
   - **Strict sticky byte cap preserving 100% tag balance AND hard 16 MiB bound (exact inductive invariant)**:
     - `HTML-MAX-BUILDER-BYTES = 16777216` (16 MiB). **Inductive invariant:** at EVERY builder state, `total-bytes + reserved-close-bytes <= HTML-MAX-BUILDER-BYTES`.
     - When `shb-seal` emits `>` for a pending tag, `total-bytes` increases by `1` and `reserved-close-bytes` decreases by `1` (net `0` change; sealing NEVER exceeds the cap!).
     - Before ANY non-closing write (`open`, `attr`, `text`, `embed`, `json-script`, `bootstrap`, `doctype`, `live-root-open`), compute `net-delta = new-bytes + new-close-reserve` (note: any existing pending `>` is ALREADY inside `reserved-close-bytes`! For `html-sb-open`, `new-bytes = 1 + len(tag)` and `new-close-reserve = 1 + (if void 0 (3 + len(tag)))` reserving BOTH the new pending `>` AND its `</tag>`!). If `overflowed` is already `t` OR `total-bytes + reserved-close-bytes + net-delta > HTML-MAX-BUILDER-BYTES`, set **`overflowed = t`** (sticky across ALL primitives, including `json-script`, `bootstrap`, and `embed`!) and suppress the write (leaving stack/pending untouched!).
     - **`html-sb-close` and `html-sb-end-open` ALWAYS run even when `overflowed = t`**: because every pending `>` and every `</tag>` was already reserved inside `reserved-close-bytes`, closing/completing tags NEVER increases `total-bytes + reserved-close-bytes`, so the final balanced output is GUARANTEED `<= HTML-MAX-BUILDER-BYTES`! (Tested explicitly at exact-cap closes and void-tag completions.)
     - Export `html-sb-finish-checked ((b SafeHtmlBuilder)) -> (res/Result SafeHtml str)` returning `Err("html-builder: byte limit exceeded")` whenever `overflowed = t`; legacy `html-sb-finish` returns a balanced sealed `SafeHtml` (empty safe fallback if `overflowed = t`).
2. **Opaque Materialized `SafeHtmlFragment` (ACR `send`-safe, zero closures)**:
   - Export opaque type `SafeHtmlFragment` (constructor unexported) + `safehtml-to-fragment ((doc SafeHtml)) -> (res/Result SafeHtmlFragment str)` + `safehtml-fragment-bytes ((f SafeHtmlFragment)) -> str`.
   - `safehtml-to-fragment` succeeds ONLY if `safehtml-page == nil` (zero `TablePage` closures -> 100% ACR `send`-safe!), `has-doc-root == nil`, `has-dup-script-id == nil`, `has-live-root == nil`, `max-depth <= 128`, and `len(raw) <= 262144` (256 KiB stream patch cap).
3. **Exact state-machine guards on new builder primitives**:
   - `html-sb-data`, `html-sb-aria`, `html-sb-bool`: delegate to internal `shb-attr` (honoring `not overflowed`, `pending`, `drop == 0`, `ignored-void == nil`, `tag-attr-ok-p`, and byte-cap check setting `overflowed = t` if exceeded).
   - `html-sb-doctype`: no-op unless `not overflowed ∧ drop == 0 ∧ stack == nil ∧ total-bytes == 0 ∧ not has-doc-root ∧ not pending ∧ not ignored-void`; sets `has-doc-root = t` and emits `"<!doctype html>"`.
   - `html-sb-live-root-open`: checks BEFORE sealing that `not overflowed`, `drop == 0`, `depth < 128`, non-RCDATA, `not has-live-root`, and byte cap (`total-bytes + reserved-close-bytes + 23 + 6 <= HTML-MAX-BUILDER-BYTES`, since any prior pending `>` is already in `reserved-close-bytes`, setting `overflowed = t` if exceeded); seals pending tag, pushes `'div` onto stack, adds 6 to `reserved-close-bytes`, sets `has-live-root = t`, emits `"<div id=\"aw-live-root\">"` (pending = `nil`, closed by ordinary `html-sb-close`).
   - **Reserved `"aw-live-root"` exclusion in JSON scripts**: `valid-json-script-id-p` (used across ALL minting & composition paths: `HtmlNode` tree renderer, `SafeHtmlBuilder`, and `html-sb-embed`) strictly rejects `"aw-live-root"` as a JSON-script ID, making `<script type="application/json" id="aw-live-root">` unrepresentable so `#aw-live-root` can NEVER collide with any JSON script!
   - `html-sb-json-script` & `html-sb-bootstrap`: check **BEFORE sealing** that `not overflowed`, `drop == 0`, `depth < 128`, non-RCDATA, `valid-json-script-id-p` (rejecting `"aw-live-root"` and duplicates in `b.script-ids`) or `html-nonce-valid-p` + manifest hit; then check `total-bytes + reserved-close-bytes + emit-len <= HTML-MAX-BUILDER-BYTES` (prior pending `>` is already reserved; sets sticky `overflowed = t` without sealing if exceeded!); only when all checks pass do they seal pending tag and emit.
   - **`html-sb-embed ((b SafeHtmlBuilder) (frag SafeHtml))` & `html-sb-embed-checked` (pre-seal check, true no-op on structural refusal; sticky `overflowed` on byte cap!)**:
     1. Compute effective post-seal state (`eff-depth`, `eff-stack`, `eff-form-depth`, `eff-interactive-depth`) **without mutating `b`**.
     2. Refuse (return `b` unchanged / `Err` in checked variant) if ANY structural rule fails:
        - `overflowed` OR `drop > 0`, OR
        - `eff-depth >= 128` OR `eff-depth + frag.max-depth > 128`, OR
        - innermost tag of `eff-stack` is RCDATA (`<title>`/`<textarea>`), OR
        - `(not (null (safehtml-page frag)))` (deferred `TablePage` rejected; return directly as full response!), OR
        - `(safehtml-has-dup-script-id frag)`, OR
        - `(and (safehtml-has-live-root frag) (safehtmlbuilder-has-live-root b))`, OR
        - `(safehtml-has-doc-root frag)` AND `(or (pairp eff-stack) (fx> total-bytes 0) (safehtmlbuilder-has-doc-root b))`, OR
        - `(and (safehtml-contains-form frag) (fx> eff-form-depth 0))`, OR
        - `(and (safehtml-contains-interactive frag) (fx> eff-interactive-depth 0))`, OR
        - any `id` in `frag.script-ids` collides with `b.script-ids`.
     3. If structural checks pass, check `total-bytes + reserved-close-bytes + len(frag.raw) > HTML-MAX-BUILDER-BYTES` (prior pending `>` is already in `reserved-close-bytes`!): if exceeded, set sticky **`overflowed = t`** (without sealing/emitting; checked variant returns `Err`).
     4. Only after ALL preconditions pass: call `shb-seal`, append `frag.raw`, update all metadata fields.
   - `html-sb-open-class ((b SafeHtmlBuilder) (tag sym) (cls str))`: enforces exact `html-sb-open` + `tag-attr-ok-p tag 'class cls` (forbids `class` on `<meta>`/`<link>`).
   - **Void-safe `html-sb-leaf ((b SafeHtmlBuilder) (tag sym) (text str))`**:
     - If `(html-void-tag-p tag)`: executes `(html-sb-end-open (html-sb-open b tag))` ONLY (ignoring `text`, NEVER emitting text into or closing the parent!).
     - Else: executes `(html-sb-close (html-sb-text (html-sb-open b tag) text))` (preserving depth-127 RCDATA parity and byte-cap safety!).
4. **Zero-copy 7-byte SWAR clean-text scan & exact-capacity flush**:
   - In `html-escape-text`, if the 7-byte (`bytes-u56-at`) SWAR scan sees zero `< > & " '` bytes, return `s` directly without allocating a copy.
   - In `html-sb-finish` / `html-sb-finish-checked`, allocate one exact-capacity `(strbuf-new total-bytes)` and reverse-walk chunks into it (single output allocation).

### 3.3 The `"u-"` DOM-Clobbering Prefix & Post-Decode Parameter Normalization

`lib/web/html.aln` prefixes both `id` and `name` with `"u-"` (except `<meta name="viewport">`). AlienMVC preserves this 100% untouched:

- `defview` and `mvc.form` align `<label for="u-...">` with `<input id="u-..." name="u-...">`, hidden `name="u-_csrf"`, and hidden `name="u-_method"`.
- `mvc.params` parses query strings, `application/x-www-form-urlencoded`, and `multipart/form-data` in strict canonical order:
  1. Enforce body size cap + field count cap (`MAX-FORM-FIELDS = 256`) + key cap (`MAX-KEY-BYTES = 128`).
  2. Percent-decode and strictly validate UTF-8 **FIRST** (blocking `%75-title=a&title=b` or `%5Fmethod=DELETE` encoding tricks!).
  3. Normalize keys on **BOTH form/multipart bodies AND query strings** (so `<form method="GET">` inputs with `name="u-q"` work seamlessly with `(ctx-query-param ctx "q")`!): strip a single leading `"u-"` if present (NEVER on JSON!). Because `defschema` forbids column names starting with `"u-"` or `"_"`, normalization is injective.
  4. **Spelling-conflict & multi-value model (zero parse-time contradiction!)**:
     - Track raw spelling (`"u-k"` vs `"k"`) during parse: if the SAME request supplies BOTH `"u-k"` and `"k"` for any normalized key `k`, fail closed immediately at parse time with **400 Bad Request** (`ParamSpellingConflict`).
     - Control keys (`_csrf`, `_method`) reject ANY duplicate (`len > 1`) immediately at parse time with **400 Bad Request**.
     - Store all other normalized keys in `RawParams` as `(map str (list str))` preserving all values.
     - **Scalar accessors** (`ctx-body-param`, `ctx-query-param`, `permit-create`, `permit-update`) fail closed with **400 Bad Request** (`ParamAmbiguousKey`) whenever a requested key has `len(vals) > 1`!
     - **Explicit multi-value accessors** (`ctx-body-param-multi`, `ctx-query-param-multi`, `:multi t` fields) accept `len(vals) >= 1` cleanly!
  5. **Strict JSON parsing**: `application/json` parses via `json/parse-unique` (rejecting duplicate object keys!) wrapped with a pre-scan enforcing nesting depth `<= 32`.
  6. **Separate parameter namespaces (anti-IDOR)**: `MvcCtx` stores `path-params`, `query-params`, and `body-params` in **three distinct containers**. Query or body inputs (`POST /posts/42?id=99`) can **NEVER** shadow route path params or authenticated `ctx-user-id` (`(? i64)`).

---

## 4. Routing, Controllers, Mandatory CSRF & Sessions

### 4.1 Declarative Resource Router (`mvc.router`)

```lisp
(defroutes app-routes ((deps AppDeps))
  (:get  "/"          (Home index) :as root)
  (:get  "/healthz"   (Home health))
  (:resources "/posts" Posts
    (:nested (:resources "/comments" Comments :only (create destroy))))
  (:scope "/api/v1" :prefix "api" :format :json :auth :bearer
    (:resources "/posts" ApiPosts :only (index show create update destroy)))
  (:get  "/login"     (Sessions new) :as login)
  (:post "/login"     (Sessions create))
  (:delete "/logout"  (Sessions destroy) :as logout))
```

**Compile-time expansion & live `web.router` alignment:**

1. **Unified controller reference & typed dependencies**: actions reference `(Ctrl action)` (same-file `(defcontroller Ctrl ...)`) or `Mod/action` (imported module), all receiving `(deps AppDeps)` + `(ctx MvcCtx)`.
2. **RESTful `:resources "/posts" Posts`** expands using `web.router`'s `:param<i64>` / `:param<str>` syntax (`GET /posts`, `GET /posts/new`, `POST /posts`, `GET /posts/:id<i64>`, `GET /posts/:id<i64>/edit`, `PATCH /posts/:id<i64>`, `PUT /posts/:id<i64>`, `DELETE /posts/:id<i64>`).
3. **Nested resource param-name consistency**: `:nested` reuses the parent's exact param name `:id<i64>` on the shared prefix edge (`/posts/:id<i64>/comments`, `/posts/:id<i64>/comments/:comment-id<i64>`) so `web.router/trie-insert` never hits `"ambiguous sibling param"`.
4. **Named URL path helpers & round-trip exactness**:
   - `:prefix "api"` disambiguates scoped helpers (`api-posts-path`, `api-post-path` vs `posts-path`, `post-path`); duplicate helper names are compile-time macro errors!
   - `i64` ID params validate `0 <= id <= 999999999999999999` (1-18 digits matching `web.router` `ParamI64`).
   - `str` slug params reject **empty string `""`**, any string containing `/`, `\`, or `\0`, `.` / `..`, AND any literal colliding with a registered static sibling segment on the same parent edge (compiled into the generated helper check!) **before** calling `uri/uri-encode-component`, returning `(res/Result str str)` so every accepted helper output round-trips 1:1 to its intended route through `router-match-with-head`!
   - Captured `ParamStr` route segments are percent-decoded **exactly once** (rejecting decoded `""`, `/`, `\`, `\0`, `.`, `..` fail-closed with 400).
5. **Path-first `BearerScopeTable` (compile-time consistency) + exact HEAD**:
   - `defroutes` emits BOTH the compiled `web.router/Router` (matched via `router-match-with-head`) AND a pure `BearerScopeTable` mapping `:auth :bearer` path prefixes (e.g., `"/api/v1"`). `defroutes` enforces at macro-expansion time that NO route under a `:auth :bearer` prefix declares `:auth :session` and NO route outside `:auth :bearer` prefixes declares `:auth :bearer`, guaranteeing `BearerScopeTable(path)` and `RoutePolicy.auth-mode` are **100% identical** for every matched route!

### 4.2 Authoritative Request Pipeline, `_method` & Mandatory CSRF (`mvc.session` + `mvc.router`)

Every request passes through **ONE non-removable, fixed-order framework pipeline** (GET/HEAD/OPTIONS handlers are required to be non-mutating):

```text
[1] Header & Singleton Hygiene:
       - On H1 dispatcher: reject duplicate singleton headers (Host, Origin, Sec-Fetch-Site,
         Content-Type, Content-Length, Authorization, X-CSRF-Token) -> 400 Bad Request.
       - On optional native TLS (`web.tls_split`): note explicitly that HTTPS/1.1 reads the
         body before handler invocation, H2 buffers DATA up to acr_h2's built-in body cap (not
         WebServerOpts), and acr_h2_conn comma-joins repeated headers. Therefore Step [4] ALSO
         rejects any X-CSRF-Token value containing ',' or whitespace with 400 Bad Request!
       |
[2] Path-First Auth Mode Check & Session Pre-Body / _method Stage:
       - Resolve path-auth-mode = bearer-scope-lookup(path) ('bearer vs 'session; guaranteed
         identical to matched RoutePolicy.auth-mode by defroutes compile-time invariant).
       - If path-auth-mode == 'bearer:
           * NEVER reads or touches session cookies!
           * NEVER applies _method override (effective-method = orig-method)!
           * Defers body parsing until AFTER Step [4] Bearer JWT authentication succeeds!
       - Else (default 'session):
           * If orig-method is mutating (NOT IN {GET, HEAD, OPTIONS}) AND Content-Type is
             form-urlencoded, multipart/form-data, or application/json:
               - On H1 dispatcher BEFORE reading/parsing body (on TLS/H2 before parsing body):
                 enforce 3-check Origin/Sec-Fetch-Site AND verify valid session cookie (or anon
                 pre-login sid cookie) exists -> blocks unauthenticated upload/parse DoS!
               - Parse request body (bounded form/multipart or depth-32 unique-key JSON); for
                 form/multipart, decode UTF-8, single u- strip, reject spelling conflicts &
                 duplicate _csrf/_method -> 400.
               - ONLY if orig-method == "POST" AND Content-Type is form-urlencoded or multipart:
                 extract optional _method (ONLY exact "PATCH"|"PUT"|"DELETE" -> effective-method;
                 NEVER downgrades to GET/HEAD/OPTIONS!).
       |
[3] Route Match via web.router/router-match-with-head (effective-method, path)
       -> Resolves (route-id, path-params, RoutePolicy{auth-mode, default-format}) WITHOUT invoking action!
       |
[4] Mandatory Auth, CSRF Ambiguity & Body-Parse Gate:
       - If RoutePolicy.auth-mode == 'bearer:
           * MUST pass web.mw/jwt-profile-verify (PinHs256 / PinHs512 / PinEd25519) via Authorization: Bearer.
           * NEVER reads or falls back to cookies! Cookie CSRF skipped ONLY after Bearer auth passes.
           * After Bearer auth succeeds, parse bounded request body (JSON / form-urlencoded / multipart)
             into body-params (rejecting malformed/conflicting inputs with 400).
       - Else (default RoutePolicy.auth-mode == 'session):
           * Open AEAD session cookie (web.mw/cookie-open) -> verify abs-exp.
           * In default 'epoch-checked mode (for authenticated uid > 0): authoritatively verify BOTH
             user session-epoch == cookie.ep AND sid NOT IN _mvc_revoked_sids (loading live role from DB!).
           * In 'epoch-checked-all mode (mvc.app's mode) an anonymous (uid = 0) cookie sid is also checked
             against _mvc_revoked_sids on every method: a revoked one is replaced on GET and refused (403)
             on mutations.
           * If (orig-method NOT IN {GET, HEAD, OPTIONS}) OR (effective-method NOT IN {GET, HEAD, OPTIONS}):
               1. Enforce AlienWeb 3-check Fetch Metadata / Origin rule (mw-csrf / auth csrf-origin-ok-p):
                  - Reject if BOTH Origin and Sec-Fetch-Site are absent
                  - Reject if Sec-Fetch-Site is present and != "same-origin"
                  - Reject if Origin is present and != configured canonical origin
               2. CSRF token hygiene (applies to ALL mutating session methods: POST, PUT, PATCH, DELETE, custom):
                  - Reject X-CSRF-Token containing ',' or whitespace (catches H2 coalesced duplicates) -> 400
                  - Reject simultaneous non-identical X-CSRF-Token header AND form _csrf -> 400
               3. Verify BREACH-masked CSRF token (64 decoded bytes: 32B mask + 32B masked HMAC) via
                  web.mw/csrf-verify-token(csrf-subkey, sid, token) (enforcing len(csrf-subkey)==32 && len(sid)>0).
               4. Failure -> immediate 403 Forbidden (action NEVER runs!).
       |
[5] Compile-Time Inlined before-action Chain -> Controller Action -> Session Cookie Seal (if dirty) -> Response
```

- **Login-CSRF protection**: form-rendering `GET` routes ensure an anonymous pre-login `sid` cookie exists (`uid = 0`, `ep = 0`, fresh 16B CSPRNG `sid`). On login, `(session-rotate-id session-cfg ctx new-uid new-epoch)` returns a new context with a fresh SID and matching `ctx-csrf` token. Use that context to render forms and pass its session as `session-out`. If the UID or epoch changes, the context drops the previous verified principal; the next request verifies the new identity. The dispatcher also rotates the SID before sealing if the action changes the UID without rotating it.
- **H2 single-`Set-Cookie` compatibility**: because `mw/csrf-verify-token` uses NO separate CSRF cookie, AlienMVC emits **at most ONE `Set-Cookie` header per response**, staying 100% compatible with `web.tls_split`'s single-`Set-Cookie` HTTP/2 constraint.

### 4.3 Controllers, Inlined `before-action` Pipelines & Safe Redirects (`mvc.controller`)

```lisp
(defcontroller Posts ((deps AppDeps))
  (:before require-auth :except (index show))

  (:action index ((ctx MvcCtx)) -> MvcResp (!io !actors)
    (match (post-all-with-comments (deps-repo deps) 50)
      ((res/Err e) (render-repo-err ctx e))
      ((res/Ok pair)
       (respond-to ctx
         (:html (render-page ctx (app-layout ctx "Posts" (posts-index-view (car pair) (cdr pair) (ctx-csrf ctx)))))
         (:json (render-json 200 (posts->json (car pair))))))))

  (:action create ((ctx MvcCtx)) -> MvcResp (!io !actors)
    (match (ctx-user-id ctx)
      (nil (render-status 401 "Unauthorized"))
      (uid
       (match (post-permit-create (ctx-body-params ctx))
         ((res/Err e) (render-status 400 (param-err-msg e)))
         ((res/Ok permitted)
          (let ((cs (post-changeset-create permitted uid (ctx-now-unix ctx))))
            (if (not (cs-valid-p cs))
              (respond-to ctx
                (:html (render-page-status 422 ctx (app-layout ctx "New Post" (post-form-view cs (ctx-csrf ctx)))))
                (:json (render-json 422 (cs-errors->json cs))))
              (match (post-create! (deps-repo deps) cs)
                ((res/Ok post)
                 (respond-to ctx
                   (:html (redirect-with-flash (post-path (post-id post)) (FlashNotice "Post created")))
                   (:json (render-json 201 (post->json post)))))
                ((res/Err e) (render-repo-err ctx e))))))))))
```

- **Compile-time inlined `before-action` chain**: `defcontroller` expands `(:before fn ...)` **inline at macro time** into nested `(match (fn ctx) ((BeforeHalt r) r) ((BeforeContinue ctx1) ...))` expressions over generic `(BeforeOutcome MvcCtx MvcResp)`.
- **Strict local open-redirect guard (`redirect-to` / `redirect-with-flash`)**: pure `mvc-safe-local-redirect-p` enforces `1 <= len <= 4096`, starts with `/`, second byte neither `/` nor `\`, and zero C0 (`<= 31`), DEL (`127`), or `\` bytes anywhere; invalid targets fall back fail-closed to `"/"`. `redirect-external-allowlisted` compares parsed canonical `https://` origins `(scheme, lower-host, port)` via `webauth/url-parse`.
- **Content negotiation (`respond-to`)**: honors route `:format :json` first, else RFC 9110 `Accept` quality weights (`q=0` exclusion), defaulting to HTML on web routes.

### 4.4 Independent CSPRNG Entropy, Deterministic Collision-Free AEAD Nonces & Revocation (`mvc.session`)

- **Dedicated shell CSPRNG entropy (NEVER reusing public CSP nonce!)**:
  - `mvc.app` injects per-request `MvcEntropy` populated from `sys-random-bytes` in the shell (deterministic in `mvc.test_pure`) AND writes `MvcEntropy.csp-nonce` into `ReqEnv.nonce` so `mw-security-headers` and `(:bootstrap ...)` always match on BOTH HTTP/1.1 and TLS:
    - `csp-nonce`: 16 raw CSPRNG bytes base64url-encoded (22 chars), public CSP header/attribute only.
    - `sid-rand`: 16 raw CSPRNG bytes base64url-encoded, used ONLY for `sid` rotation / anon `sid`.
    - `csrf-mask32`: 32 raw CSPRNG bytes, used ONLY for `mw/csrf-make-token`.
  - **Coordinated deterministic 96-bit ChaCha20-Poly1305 nonces (one authoritative non-rollback allocator per derived AEAD key!)**:
    - **Per-`(db-uuid, key-id)` distinct HKDF AEAD keys**: each database directory has a unique CSPRNG `db-uuid` persisted in its manifest; the AEAD key is derived via `(crypto/hkdf-sha256 "alienmvc-v1-salt" master-secret (cat "alienmvc-v1-cookie-aead|" db-uuid "|" key-id) 32)` (unwrapping `(res/Result str str)` fail-closed!). Consequently, **two distinct directories or hosts NEVER derive the same AEAD key** even when configured with the same master secret and `key-id`, and rotating `key-id` ALWAYS derives a brand-new key!
    - **Single authoritative durable-epoch allocator (durable disk modes)**: `<db-dir>` is locked exclusively via `DiskDb`'s `flock` lock-fd (preventing concurrent processes from sharing one epoch file); startup atomically writes and **`fdatasync`s** (temp-write + `fdatasync` + atomic rename + dir `fsync`) an incremented 32-bit unsigned `boot-epoch` into `<db-dir>/.mvc_nonce_epoch.<key-id>` **BEFORE the first cookie seal of that boot**! If `boot-epoch >= 2^31`, startup fails closed requiring `key-id` rotation. Each fixed acceptor/sealer worker slot has a static unique 16-bit `worker-slot` (`0..65535`, NEVER wrapping per connection!) and a local 48-bit monotonic `seal-seq` (`0 .. 2^40 - 1`, failing closed if exhausted and requiring `key-id` rotation). Nonce = big-endian **`boot-epoch:32 || worker-slot:16 || seal-seq:48`**.
    - **Rollback / backup-restore / clone / multi-host rule (explicit M5 assumption & operational contract)**: because a filesystem backup restore or directory clone can roll back `.mvc_nonce_epoch.<key-id>` alongside `db-uuid`, **any restore, clone, or loss of `.mvc_nonce_epoch.<key-id>` MUST rotate to a never-before-used `key-id` (or mint a fresh `db-uuid`) before sealing any cookie**; multi-host clusters MUST use distinct per-host `db-uuid`/`key-id` (or an authoritative external monotonic epoch service). Startup maintains an append-only `fdatasync`'d registry `<db-dir>/.mvc_key_ids` of all provisioned `key-id`s: on ANY existing non-empty `<db-dir>`, if `.mvc_nonce_epoch.<key-id>` is missing, startup **unconditionally fails closed** unless `<key-id>` is absent from `.mvc_key_ids` AND explicitly provisioned via operator rotation (`--provision-key-id`), preventing accidental epoch reset under a previously used key!
    - **Zero-DB / `'stateless` / `DurableMemory` mode (no durable epoch allocator)**: startup mints a **fresh ephemeral 32B CSPRNG `boot-salt`** and ephemeral `key-id = (cat "ephem-" (hex16 boot-salt))`, deriving a **fresh per-boot AEAD key** via `(crypto/hkdf-sha256 boot-salt master-secret (cat "alienmvc-v1-cookie-aead|" key-id) 32)` and using `boot-epoch = 0` with `0:32 || worker-slot:16 || seal-seq:48`! (Zero-DB / `DurableMemory` cookies invalidate on restart; ZERO nonce reuse can ever occur!)
  - Fail-closed: if `sys-random-bytes` or epoch `fdatasync` fails, abort immediately (zero deterministic production fallback!).
- **Master secret HKDF separation**:
  - Operator provides `ALIEN_MVC_SECRET` (`>= 32` raw bytes; startup aborts if shorter unless explicit `--dev` ephemeral CSPRNG secret).
  - Startup derives independent 32B keys via `(crypto/hkdf-sha256 ...)` (fail-closed unwrap!): per-`(db-uuid, key-id)` `cookie-aead-key` and `csrf-hmac-key` (`info = "alienmvc-v1-csrf-hmac|<db-uuid>|<key-id>"`).
- **Exact live `web.mw/CookieCfg` alignment & immediate revocation**:
  - Plaintext session payloads are hard-capped at **`<= 2,000` bytes** (fail-closed `ErrSessionTooLarge`). A flash-free session seals the compact form `~<sid>.<uid>.<ep>.<abs>.` (about 39 bytes, so the framed plaintext fits one ChaCha20 block); a session carrying a flash, or a field longer than 18 digits, seals JSON `{"sid":"...","uid":42,"ep":3,"abs":1796600000,"fn":"...","fa":"..."}`. Opening accepts both: the compact form is parsed strictly (exact layout, canonical 1..18 digit fields, no trailing bytes) and both forms pass the same sid, epoch and expiry validation.
  - `CookieCfg.host` is always canonical host `str` (AAD); when `tls = t`, `cookie-seal` unconditionally prepends `"__Host-"`; open/clear always uses the exact prefixed name.
  - **Synchronous revocation on logout & demotion (default `'epoch-checked` mode)**:
    - Cookie stores `uid`, `ep`, and immutable `abs` (NO stale `"role"` in cookie!).
    - Logout inserts `(sid, abs-exp)` into `_mvc_revoked_sids`; demotion/password change bumps `uid`'s `ep` in `_mvc_user_epochs` to `new-ep`.
    - Before returning HTTP 200/303 to the logout/demotion caller, `MvcRepo` Writer **synchronously broadcasts the committed delta + `RevokeBarrier` to ALL Reader Actors AND sends synchronous `StreamRevoke(uid, new-ep, revoked-sid: (? str))` to `StreamBroker`** (bounded `500 ms` timeout; if any Reader or `StreamBroker` fails to ack in time, marks that Reader stale / returns `503` fail-closed rather than hanging!).
    - Subsequent authenticated requests check BOTH `user.ep == cookie.ep` AND `sid ∉ _mvc_revoked_sids` on a synchronized Reader and load live `role` from DB.
    - Expired `_mvc_revoked_sids` rows (`abs-exp < now-unix`) are pruned on a periodic sweep (every 5 min) and lazily on lookup.
    - Optional `:session-mode 'stateless` (for zero-DB apps) explicitly documents pre-expiry replay window & best-effort flash semantics. All session responses emit `Cache-Control: private, no-store`.
  - **Wall-clock preflight**: `mvc-serve` checks `web-wall-clock-offset-s > 0` at startup (fail-closed if unavailable when sessions/JWT are enabled).

---

## 5. Pure Schemas, Changesets, Data-Only `MvcRepo` & Forward-Only Migrations

### 5.1 Pure Changesets (`mvc.changeset` + `mvc.core`)

- `mvc.core` defines `(struct FieldErr (field str) (code str) (msg str))` and `(struct (Changeset a) (model-tag sym) (op-kind sym) (expected-ver i64) (data a) (errors (list FieldErr)) (valid bool))`.
- Note on provenance: because `defschema` expands inside user application code, `Changeset` tracks `(model-tag, op-kind, expected-ver)` to prevent accidental cross-model or create-vs-update mismatches under `--strict-types`, while `mvc.changeset` ensures `cs-add-error` always sets `valid = nil`, and `MvcRepo` independently enforces row-version CAS, ownership preconditions, and schema-level uniqueness inside the write transaction!
- Pure validators: `validate-required`, `validate-length` (byte or UTF-8 via `unicode`), `validate-range-i64`, `validate-inclusion`, `validate-format` (`regex`, bounded pattern `<= 256 B`, bounded input `<= 16 KiB`, lazy DFA + Pike VM linear-in-input for fixed patterns), `validate-custom`, and `cs-errors->json`.

### 5.2 Pure `defschema` (`mvc.schema`) & Delta-Replicated Data-Only `MvcRepo` (`mvc.model`)

```lisp
(defschema Post
  (:table-id 10)
  (:pk id i64 :auto t :expose t)
  (:col title str       :permit (create update) :expose t   :validate ((required) (length 1 140)))
  (:col body str        :permit (create update) :expose t   :validate ((required) (length 1 16384)))
  (:col user-id i64     :permit ()              :expose t   :index :ordered)
  (:col published bool  :permit (update)        :expose t   :default nil)
  (:col internal-note str :permit ()            :expose nil :default "")
  (:col created-at i64  :permit ()              :expose t   :index :ordered)
  (:unique-index title))
```

1. **Pure Layer (`mvc.schema`, `--caps none --strict-types`, zero `web.*`/`acr_*`)**:
   - **Mandatory explicit `:permit (...)` AND `:expose t/nil`** on every non-PK column (compile-time macro error if either is omitted! `:pk` defaults `:expose t`, overridable to `:expose nil`).
   - Automatically includes monotonic `(row-ver i64)` (optimistic CAS column, `:permit () :expose nil`, initialized to `1` on create and incremented on every update!).
   - Generates `(struct Post ...)`, `(post-table-id) -> i64`, `(post-schema) -> db.types/TableSchema`, `(post-unique-cols) -> (list str)`, `(post->dbrow p)`, `(dbrow->post r) -> (res/Result Post str)`, `(post-permit-create raw) -> (res/Result PermittedParams ParamErr)`, `(post-permit-update raw) -> (res/Result PermittedParams ParamErr)`, `(post-changeset-create (p PermittedParams) (user-id i64) (created-at i64)) -> (Changeset Post)`, `(post-changeset-update (existing Post) (p PermittedParams)) -> (Changeset Post)` (recording `expected-ver = (post-row-ver existing)` and `op-kind = 'update`), and `(post->json p)` / `(posts->json xs)` serializing ONLY `:expose t` fields!
2. **Data-Only ACR `MvcRepo` with `O(|ops|)` Incremental Delta Replication (`mvc.model`)**:
   - **Zero closures in actor messages**: communicates exclusively via a pure data-only `RepoCmd` / `RepoTxnOp` ADT (`RepoGet`, `RepoBatchGet`, `RepoPkScanAsc`, `RepoIndexRangeAsc`, `RepoIndexRangeDesc`, `RepoCount`, `RepoCompoundRead`, `RepoWriteBatch`).
   - **True bounded scans over live `db.store` (ZERO `lib/db/*` edits needed!)**:
     - All index queries take **typed `db.types/DbVal` keys** (never untyped `key-str`!).
     - Foreign-key and queryable columns use **`:index :ordered`** (`bt/OrdTree`), queried via live `st/db-index-range` / `st/db-index-range-desc` with exact `(lo-val, hi-val, limit)`, giving true `O(log N + limit)` bounded work! (Hash `st/db-index-eq` is used ONLY for unique-key point lookups where cardinality is `<= 1`!)
     - Pagination uses bounded ascending keyset `st/db-pk-range(snap, tbl, (fx+ after-pk 1), MAX-I64, limit)` (strictly exclusive of `after-pk` because `db-pk-range` has an inclusive lower bound; returns empty list if `after-pk >= MAX-I64`, so `limit = 1` always advances!), or ordered `created-at` descending via `st/db-index-range-desc`, hard-capped `1 <= limit <= 200` and `offset <= 10000`.
   - **Incremental `O(|ops|)` Delta Replication to Reader Actors (NO full `DbSnap` copies!)**:
     - `MvcRepo` runs 1 serialized **Writer Actor** owning `DiskDb` + `R` configurable **Reader Actors** (`R = 0..4`; `R = 0` routes reads to Writer matching `bench_w6_db.aln`, `R = 2` default for read-heavy / `DurableTier2Sync` workloads to avoid `fdatasync` head-of-line blocking, explicitly noting `R+1` RAM footprint).
     - Each Reader Actor owns its own **`web.data/AmortizedLease`** (promoted to **Phase 2**!) saving the per-request `LeaseAuthority` hop.
     - Following the `apply-delta-to-snap` pattern of the former AlienDB `acr_shard` module (removed in the Tier-1 pruning): on commit, Writer broadcasts ONLY the compact committed **`(tx-id, lsn, ops: (list st/TxnOp))` delta** (`O(|ops|)` per commit!) to Readers; a full `DbSnap` is sent ONLY once at Reader startup or on sequence-gap resync!
     - **Read-your-writes**: write replies return committed `tx-id`; callers can pass `min-tx-id` so Reader waits/syncs until `snap.tx-id >= min-tx-id`.
   - **Writer-owned uniqueness & row-version CAS**:
     - Writer maintains registered `TableSchema` + unique-column definitions at boot and **derives all uniqueness checks inside the Writer Actor** against the staged transaction batch (never trusting a caller-supplied check list!).
     - Every `update!` / `destroy!` carries an explicit **`RowPrecondition(tbl, pk, expected-row-ver, optional-owner-col-val)`** checked atomically against the live row inside `stg/disk-db-exec-txn-checked`, eliminating TOCTOU ownership/patch races!
   - **Fail-closed `DiskDb` fencing on BOTH branches**:
     - After EVERY `stg/disk-db-exec-txn-checked`, Writer ALWAYS adopts the returned `DiskDb` handle on **BOTH `DiskTxnOk(db1, val)` AND `DiskTxnErr(db1, err)`** and immediately checks `(stg/diskdb-fenced-p db1)`!
     - Once fenced, records `fenced = t` and fails closed on all subsequent writes with `Err(RepoErrFenced ...)` until reopened/recovered (distinguishing committed-then-fenced on `DiskTxnOk` from uncertain-write on `DiskTxnErr`!).
   - **Typed `Result` CRUD & startup index verification**:
     - All generated CRUD returns `(res/Result ... RepoErr)` (`RepoErrNotFound`, `RepoErrConflict`, `RepoErrValidation`, `RepoErrFenced`, `RepoErrTimeout`, `RepoErrDecode`); errors are never swallowed into `nil`/`404`.
     - Association preloaders (`post-preload-comments`, `post-preload-user`) execute inside `RepoCompoundRead` against the same `DbSnap` as the parent query, and `mvc-serve` verifies at startup that every `:has-many` child FK ordered index is registered (failing closed at boot if missing!).

### 5.3 Forward-Only Versioned Migrations (`mvc.migrate`)

Because `db.store` enforces fixed schema arity per table ID and supports `TxnPut`, `TxnDel`, `TxnSchemaReg` (no `AlterTable` / `DropTable`), AlienMVC v1 migrations are **strictly forward-only (new-table and copy-and-switch)**:

- Reserved system table IDs **`1..9`** (`1 = _mvc_migrations`, `2 = _mvc_seq`, `3 = _mvc_jobs`, `4 = _mvc_job_dlq`, `5 = _mvc_cron_state`, `6 = _mvc_revoked_sids`, `7 = _mvc_user_epochs`, `8 = _mvc_stream_watermarks`, `9` reserved); user models MUST use `table-id >= 10` (checked at macro time!).
- `defmigration` computes a deterministic SHA-256 checksum of `(format-sexp (list version schema-defs up-form))` **at macro-expansion time** (capturing schema changes as well as `:up` body changes!).
- `migrate-up!` runs **directly against `DiskDb` at startup BEFORE spawning `MvcRepo`** (zero closures cross actor boundaries!), adapting `:up (fn (st/DbTxn) (res/Result st/DbTxn dbt/DbErr))` cleanly to `disk-db-exec-txn-checked`'s `(res/Result (pair st/DbTxn bool) dbt/DbErr)` signature.
- Strictly ascending versions only: rejects duplicate versions, rejects checksum drift on applied versions, and **unconditionally rejects out-of-order versions below the highest applied watermark** (matching Lean M6 100%!). Checks `diskdb-fenced-p` on both `DiskTxnOk` and `DiskTxnErr`.

---

## 6. Typed Reactive Streams (`mvc.stream`) & Expiry-Fenced Jobs (`mvc.job`)

### 6.1 Typed Per-Channel `StreamBroker`, DB Watermarks & Hardened `/mvc/stream.js`

```lisp
(data StreamAction
  (StreamAppend) (StreamPrepend) (StreamReplace) (StreamUpdate) (StreamRemove))

(struct StreamOp
  (channel str)                        ;; validated ^[a-z0-9:_-]{1,64}$
  (seq i64)                            ;; contiguous per-channel monotonic sequence from _mvc_stream_watermarks
  (action StreamAction)
  (target-id str)                      ;; canonical single "u-" prefix: ^u-[a-z0-9_-]{1,64}$
  (frag (? html/SafeHtmlFragment)))    ;; OPAQUE materialized fragment: ZERO closures, ACR send-safe!
```

- **Payload invariant**: `StreamAppend`/`Prepend`/`Replace`/`Update` require `(frag != nil)` (validated materialized `SafeHtmlFragment`, `<= 256 KiB`, zero closures, zero doc-root); `StreamRemove` requires `(frag == nil)`.
- **Transport deployment contract (honest & same-origin!)**:
  - Live `/mvc/stream` (SSE) and `/mvc/ws` (RFC 6455 WS) run on `mvc.app`'s HTTP/1.1 connection dispatcher (reusing `srv/web-parse-h1-request`, `srv/web-serialize-h1-response`, `web.ws`, `web.sse`).
  - For HTTPS production deployments with live streams in AlienMVC v1, terminate TLS at a **same-origin reverse proxy** (e.g., Wave 5 `web.proxy` or nginx/Envoy forwarding HTTP/1.1 to `mvc-serve` on the same origin, preserving `Sec-Fetch-Site: same-origin` and CSP `'self'`!). Native `web.tls_split` (HTTPS/1.1 + H2) serves finite MVC routes + in-memory `StaticBundle` `RespBytes` cleanly; native H2 SSE streaming hooks are staged in Phase 4!
- **Typed `StreamBroker`, Contiguous Per-Channel Gap Tracking & Serialized Revocation**:
  - `StreamBroker` holds typed `StreamOp` values (NEVER flattening to raw `str` via untyped `CdcBroker`), wraps `web.live_acr/LiveAdmissionController` (`AttachGrant` single-use ticket + per-principal & global caps + `monitor` DOWN cleanup), and routes each `StreamOp` ONLY to authorized subscribers of `op.channel`.
  - **Contiguous sequence, duplicate dropping & gap-free snapshot resync cursor**:
    - Every live-streamed DB write transaction atomically increments `(channel -> stream-seq)` inside `_mvc_stream_watermarks` (`table-id = 8`) and stamps that exact `seq` onto `StreamOp.seq`.
    - `StreamBroker` maintains per-channel `(broker-seq, ring-buffer of recent K=256 StreamOps)` and per-subscriber `(last-sent-seq, gap-pending)`:
      1. Incoming `StreamOp` with `op.seq <= broker-seq` (duplicate) is silently dropped.
      2. Incoming `StreamOp` with `op.seq == broker-seq + 1` advances `broker-seq`, appends to the ring buffer, and forwards to every non-gapped subscriber with `sub.last-sent-seq == op.seq - 1`.
      3. If an incoming `StreamOp` has `op.seq > broker-seq + 1` OR a 15s sweep sees `db-watermark > broker-seq`, `StreamBroker` **re-anchors `broker-seq = db-watermark`** (clearing its stale ring buffer below `db-watermark`), marks every currently connected subscriber with `sub.last-sent-seq < db-watermark` as **`gap-pending = t`**, emits `event: mvc-resync`, and stops sending incremental patches to those gapped subscribers until they resync!
      4. **Gap-free snapshot resync (all four cursor cases defined)**:
         - On initial render OR upon receiving `event: mvc-resync` (which carries `min_snap_seq = broker-seq`), the client fetches the authorized snapshot endpoint (`GET /mvc/stream/snapshot?channel=...&min_seq=<min_snap_seq>`), which waits/reads a `DbSnap` satisfying `watermark >= min_snap_seq` and returns `{snap_seq, html}` from that **ONE single `DbSnap`**!
         - The client then calls `POST /mvc/stream/grant` (CSRF-protected) carrying `{channel, after_seq: snap_seq}` -> `StreamAttach` handles ALL cases over `(after_seq, broker-seq, ring-oldest)` with zero overlap:
           - **Case A (`after_seq == broker-seq`)**: attach cleanly (`last-sent-seq = after_seq`, `gap-pending = nil`); deliver future `broker-seq + 1, ...`!
           - **Case B (`after_seq > broker-seq`, snapshot raced ahead of lagging broker)**: attach cleanly (`last-sent-seq = after_seq`, `gap-pending = nil`); as broker catches up through `broker-seq + 1 .. after_seq`, ops with `op.seq <= sub.last-sent-seq` are skipped for this subscriber while ops `> after_seq` deliver in order (if a broker gap jumps past `after_seq + 1`, emit `mvc-resync(min_snap_seq = new-broker-seq)`!).
           - **Case C (`after_seq < broker-seq` AND `ring` holds the entire required range `[after_seq + 1 .. broker-seq]`, i.e., `ring-nonempty ∧ after_seq + 1 >= ring-oldest ∧ ring-newest == broker-seq`)**: replay exact ops `after_seq + 1 .. broker-seq` in order, set `last-sent-seq = broker-seq`, `gap-pending = nil` (zero lost commits!).
           - **Case D (`after_seq < broker-seq` AND required range not fully in ring)**: emit `event: mvc-resync` carrying `min_snap_seq = broker-seq` (and mark `gap-pending = t`). Each failed retry strictly raises `min_snap_seq`. Retries are bounded if the broker sequence is bounded, and the first retry whose snapshot is at or ahead of the broker or can be replayed from the ring resumes. There is no termination guarantee if every retry races past ring coverage.
  - **Serialized revocation fencing in-flight attaches & epoch-wide demotion**: `StreamRevoke(uid, min-valid-epoch, revoked-sid: (? str))` executes inside `StreamBroker`'s single mailbox: (1) records `uid -> min-valid-epoch` and (when non-nil) `revoked-sid -> abs-exp` in `StreamBroker`'s revocation ledger BEFORE acknowledging `RevokeBarrier`; (2) immediately disconnects EVERY active stream matching `(stream.uid == uid ∧ stream.epoch < min-valid-epoch)` OR `(revoked-sid != nil ∧ stream.sid == revoked-sid)` (invalidating ALL old-epoch sessions on demotion, not just one SID!); and (3) every `StreamAttach` (whose single-use `AttachGrant` is bound to `(uid, epoch, sid, channel, after-seq)`) checks `StreamBroker`'s revocation ledger atomically before registering, rejecting revoked SIDs or stale epochs fail-closed!
  - **Viewer-neutral partials**: broadcast partials NEVER embed writer CSRF tokens; `/mvc/stream.js` reads the viewer's own CSRF token from **`<script type="application/json" id="aw-csrf">`** (`(:json-script "aw-csrf" ...)`, already allowed & deduplicated by `web.html`!).
  - **Browser-accurate checks & `EventSource` grant reconnect**:
    - Client obtains a fresh single-use `AttachGrant` (bound to `(uid, epoch, sid, channel, after-seq)`) via CSRF-protected `POST /mvc/stream/grant` before EVERY `EventSource` connect or reconnect (never reusing a spent grant URL!).
    - **SSE (`GET /mvc/stream?grant=...&channel=...`)**: enforces canonical `Host` + `Sec-Fetch-Site == "same-origin"` (when present) + `Origin == canonical` (when present) + single-use `AttachGrant` + `stream-authz`.
    - **WebSocket (`GET /mvc/ws?grant=...&channel=...`)**: enforces canonical `Host` + **mandatory** `Origin == canonical` + single-use `AttachGrant` + `stream-authz`.
- **Hardened `/mvc/stream.js` (classic `defer` script, ~1.8 KB, from `StaticBundle` under `'mvc-strict` CSP)**:
  - Single `"u-"` prefix: validates `/^u-[a-z0-9_-]{1,64}$/` and looks up target strictly inside `#aw-live-root` (emitted by trusted `(:live-root ...)` / `html-sb-live-root-open`!).
  - Parses fragment inside `<template>` on an inert `document.implementation.createHTMLDocument("")` (preserving `<tr>`/`<td>`/`<option>` with zero foster-parenting or network fetches!), then performs a bounded whole-batch allowlist tree-walk clone checking tag allowlist, tag-specific attr allowlist (`meta`/`link` blocked), URL scheme validation, single `"u-"` `id`/`name` prefix, and depth `<= 128` (mirroring `html-patch-attr-ok-p`) before mutating `#aw-live-root`.

### 6.2 Expiry-Fenced Durable Background & Cron Jobs (`mvc.job`)

- **Schema (`_mvc_jobs` table-id 3, `_mvc_job_dlq` table-id 4, `_mvc_cron_state` table-id 5)**:
  - Columns: `id`, `queue`, `job-name`, `payload` (`<= 64 KiB`), `idempotency-key`, `attempts`, `max-attempts` (`>= 1`, default `5`), `lease-epoch`, `run-at-unix-ms` (UTC wall clock), `lease-until-unix-ms` (UTC wall clock), `status` (`pending`|`running`|`done`), `last-err`.
- **Transactional outbox (`RepoWriteBatch.outbox-jobs`)**: domain writes enqueue jobs atomically inside the same `MvcRepo` write transaction (data-only `JobInsert`, zero closures!), with writer-enforced `idempotency-key` uniqueness.
- **Immediate expiry-checked `lease-epoch` fencing & exact `max-attempts` accounting**:
  - Claiming a due `pending` job OR reclaiming a stale `running` job (`now-unix-ms > lease-until-unix-ms`) atomically checks: if `attempts >= max-attempts`, move directly to `_mvc_job_dlq` (zero poison crash-loops, zero off-by-one when `max-attempts = 1`!); otherwise increment **BOTH `attempts` AND `lease-epoch`**, set `status = running`, and set `lease-until-unix-ms = now-unix-ms + lease-ms`.
  - Claims follow the time each candidate became actionable (`run-at-unix-ms` for a pending job, `lease-until-unix-ms + 1` for an expired lease), so an abandoned lease is reclaimed or dead-lettered in order and never starves behind a continuous backlog of later-due pending jobs.
  - A job enqueued with a `run-at-unix-ms` before the Writer clock (the immediate-job idiom `0`, a negative or a stale time) is stored as due at its insertion time, so newly enqueued work never jumps ahead of a lease that expired before it was enqueued.
  - `lease-ms` must be in `1..2^40` (`MVC-JOB-MAX-LEASE-MS`), and claim and renew also reject a Writer clock at which `now-unix-ms + lease-ms` would leave `0..2^60 - 1` (a negative or near-overflow clock), so `lease-until-unix-ms` can never wrap negative; a retry's backoff deadline saturates at `2^60 - 1`. A pool that could never claim fails at startup instead of polling forever: `MvcJobsCfg` rejects a queue containing `|` and a lease outside `60..2^40`, and a direct `job-pool-start` raises for an empty or `|` queue and a lease outside `1..2^40`.
  - Worker heartbeat renewal (`lease-renew!`), completion (`job-complete!`), failure retry (`min(base * 2^attempts, 300_000)`), and DLQ writes ALL atomically assert inside `MvcRepo`:
    **`(status == running) ∧ (lease-epoch == expected-epoch) ∧ (now-unix-ms <= lease-until-unix-ms)`**,
    fencing expired workers **immediately at lease expiry**, even before another worker reclaims!
- **Supervisor & Cron live API alignment**:
  - Uses linked, one-for-one workers with the `acr_supervisor` control protocol and `xa-try` isolation. The supervisor retains one typed dispatcher; child records contain only IDs and PIDs.
  - Cron scheduler calls `cron/cron-parse` & `cron/cron-next` (handling `Result` fail-closed), atomically updating `_mvc_cron_state.last-enqueued-unix` in the same `MvcRepo` transaction as job enqueue, with bounded catch-up (`max-catchup = 1`, skipping missed intervals during long outages unless configured otherwise).
- **Honest delivery & durability contract**: **at-least-once** delivery (handlers MUST be idempotent for irreversible side effects); `DurableTier2Sync` provides `fdatasync` power-loss durability, `DurableWalBuffered` survives process crashes without power-loss sync, and `DurableMemory` is volatile/test-only.

---

## 7. Unified App Boot, Rate Limiting, Test Harnesses & CLI Scaffolder

### 7.1 Single-Call App Boot (`mvc.app`)

```lisp
(app/defapp BoardApp
  (:db-dir "./data/board") (:durability (mig/DurableTier2Sync)) (:key-id "board-v1")
  (:readers 2) (:acceptors 2) (:port 8080) (:origin "http://127.0.0.1:8080")
  (:migrations (list (m-create-posts))) (:tables (list (post-table-meta)))
  (:secret-env "ALIEN_MVC_SECRET")
  (:routes app-routes app-routes-dispatch)
  (:streams (app/make-mvcstreamcfg 8 256 board-stream-authz snapshot-ops snapshot-html))
  (:jobs (app/make-mvcjobscfg "mail" 4 5000 20) start-mail-workers)
  (:static (list (app/make-mvcasset "/static/app.css" (app-css) nil)))
  (:security (:gzip t) (:rate-limit (auth/make-ratelimitcfg 120 60 10000))))
```

`defapp` defines a boot function (`BoardApp` above) returning a `Result` with the app handle.
Use `(:params ((name Type) ...))` to pass runtime inputs to clause expressions. `:secret-env` reads
an exact name from the Linux startup environment; it is mutually exclusive with `:secret`. An absent
or short secret fails closed unless `:dev-ephemeral-secret` is explicitly enabled.

`mvc-serve` startup & runtime wiring:
1. Validates `>= 32 B` master secret -> HKDF-derives `cookie-aead-key` and `csrf-hmac-key` (unwrapping `Result` fail-closed!); validates `web-wall-clock-offset-s > 0` (fail closed!).
2. Opens `DiskDb` -> runs forward-only `migrate-up!` directly on `DiskDb` -> atomically increments and **`fdatasync`s** `<db-dir>/.mvc_nonce_epoch.<key-id>` (or mints ephemeral per-boot HKDF key in zero-DB / `DurableMemory` mode!) -> verifies startup ordered FK indexes for all `:has-many` associations -> spawns `MvcRepo` (Writer + `R` delta-replicated Reader actors with `AmortizedLease`).
3. Compiles `Router` + `BearerScopeTable`, builds in-memory `StaticBundle` configured explicitly with **`(static-bundle-with-csp b (mw/default-csp-cfg))`** (overriding `static-bundle-empty`'s Wasm Profile A default so `form-action 'self'` holds!), and registers trusted `ScriptManifest` entries directly from the validated static bundle (proving asset provenance and non-redirecting local URLs!).
4. Spawns shared `RateLimitActor` (wrapping `web.auth/RateLimiter`) + integrates Wave 5 `web.proxy/TrustedProxyCfg` & `proxy-extract-client`:
   - **Honest Phase 2 vs Phase 4 peer-IP staging**: TCP adapters leave `peer-addr = ""` until they query the connected handle. In **Phase 2**, whenever `peer-addr == ""`, `proxy-extract-client` **ignores ALL `X-Forwarded-*` headers fail-closed** (anti-spoofing!) and `RateLimitActor` keys by authenticated `uid`/`sid` (or connection/global bucket for anonymous traffic). In **Phase 4**, wiring `acr-tcp-peer-addr` into the adapters populates real socket `peer-addr` and enables CIDR-allowlisted per-IP proxy extraction.
5. Spawns `StreamBroker` (if `:streams`) and supervised job workers via the supplied factory (if `:jobs`).
6. Starts the `mvc.app` HTTP/1.1 dispatcher with `web.proxy/DrainCoord`, per-request CSPRNG `MvcEntropy` in `ReqEnv.nonce`, and `/mvc/stream` SSE.
   - `/mvc/ws`, `web.dev_host/DevReloadHub`, and native TLS/H2 on `mvc-serve` are staged for Phase 4 alongside `web.unified`.
     Phase 2 HTTPS deployments terminate TLS at a same-origin reverse proxy and forward HTTP/1.1.
   - `:gzip t` uses `web.mw/mw-gzip` (compresses non-cookie `RespBytes` JSON/static; intentionally skips cookie-bearing responses / `RespHtml` for BREACH safety).
   - Graceful shutdown: `mvc-drain-stop` triggers `DrainCoord` (new requests -> `503` + `Connection: close`), waits boundedly for in-flight HTTP requests, cancels remaining connections, stops streams/workers, and closes `DiskDb` and its FDs. A cancelled job becomes reclaimable after its lease expires. OS `SIGTERM`/`SIGINT` bindings are staged for Phase 4.

### 7.2 Two Distinct Test Harnesses (`mvc.test_pure` vs `mvc.test_acr`)

- **`mvc.test_pure` (`--caps none --strict-types`)**: 100% pure zero-socket in-process MVC pipeline tester (path-first auth mode, `_method`, 3-check Origin/Sec-Fetch-Site, BREACH-masked CSRF, params, controller, views, session/flash cookies with deterministic `MvcEntropy`).
- **`mvc.test_acr` (`--acr --strict-types`)**: full-stack zero-socket integration harness pairing `mvc.test_pure` with a real `DurableMemory` `MvcRepo` (Writer + Readers) + `StreamBroker` + `JobPool` + crash/fence/stale-lease injection helpers.

### 7.3 CLI Scaffolder (`tools/mvc/alien_mvc.aln` -> `build/alien-mvc`)

Pure-Alien zero-Python CLI (`<= 3,000` LOC, every fn `<= 150` LOC):
- `alien-mvc new <app-name>` (supports `--template mvc` default and `--template web-api` starter)
- `alien-mvc gen scaffold <Model> field:type ...` / `gen model` / `gen migration` / `gen touch-schema` (standalone monomorphic `.ambc`-compatible source emitter!)
- `alien-mvc routes --file app.aln`
- `alien-mvc db:migrate --file app.aln` / `db:status`
- `alien-mvc dev --file app.aln --port 8080` (auto-rebuild + `DevReloadHub` SSR refresh)

---

## 8. Security Architecture & Threat Model

- **Stored / Reflected XSS:**
  - **Structural Defense in AlienMVC:** Closed `defview` S-expr DSL -> `SafeHtmlBuilder` (metadata computed on ALL 3 `SafeHtml` minting paths); opaque `SafeHtmlFragment` for streams; client inert `<template>` allowlist clone
  - **Fail-Closed Guarantee:** Disallowed tags/attrs/URLs rejected at compile time AND dropped/refused at runtime
- **Nested Form / Interactive / DOM Clobbering:**
  - **Structural Defense in AlienMVC:** Unconditional `"u-"` prefix on `id`/`name`/`<label for>`; trusted `(:live-root ...)` `#aw-live-root`; pre-seal `html-sb-embed` blocks nested `<form>`, nested `<a>`/`<button>`, doc-root at any depth, depth `>= 128`, dup `aw-*` IDs; sticky byte-cap overflow preserves closing tags
  - **Fail-Closed Guarantee:** Refused embed is an exact no-op; `defschema` bans `u-*`/`_*` cols and duplicate emitted symbols
- **CSRF & `_method` Smuggling:**
  - **Structural Defense in AlienMVC:** Mandatory non-removable pipeline: path-first `BearerScopeTable` -> 3-check `Sec-Fetch-Site` + `Origin` + single-cookie BREACH-masked `mw/csrf-verify-token` (incl. anon pre-login `sid`); `_method` POST-form-only `{PATCH,PUT,DELETE}`; rejects dup/conflicting CSRF tokens
  - **Fail-Closed Guarantee:** Missing/bad Origin, Fetch Metadata, or token -> 403 before any action; Bearer routes never read cookies
- **Mass Assignment & Secret Leakage:**
  - **Structural Defense in AlienMVC:** Mandatory explicit `:permit (...)` (separate create/update) AND explicit `:expose t/nil` on every non-PK `defschema` column; writer-derived uniqueness + `row-ver` CAS precondition
  - **Fail-Closed Guarantee:** Compile error if `:permit` or `:expose` omitted; concurrent ownership/row races -> `RepoErrConflict`
- **Parameter Pollution & IDOR:**
  - **Structural Defense in AlienMVC:** Post-decode UTF-8 + single `u-` strip on query & form + reject spelling conflicts & dup `_csrf`/`_method`; scalar accessors reject `len > 1` with 400; separate `path`/`query`/`body` namespaces; `ctx-user-id -> (? i64)`
  - **Fail-Closed Guarantee:** Conflicting/ambiguous keys -> 400; body/query never shadow path params or auth user
- **Open Redirect:**
  - **Structural Defense in AlienMVC:** `mvc-safe-local-redirect-p` (`1..4096 B`, single `/`, zero `\`, zero C0/DEL anywhere); external requires parsed canonical `https://` origin allowlist
  - **Fail-Closed Guarantee:** Unsafe redirects fall back fail-closed to `"/"`
- **Session Forgery / Nonce Reuse / Stale Role:**
  - **Structural Defense in AlienMVC:** Per-`(db-uuid, key-id)` HKDF-separated AEAD & CSRF subkeys; single authoritative `flock`+`fdatasync` 96-bit `boot-epoch:32 || worker-slot:16 || seal-seq:48` nonces (or fresh per-boot CSPRNG HKDF key in zero-DB/memory mode; backup restore/clone must rotate `key-id`); `<= 2,000 B`; immutable `abs-exp`; synchronous `RevokeBarrier` to Readers & `StreamBroker` + live DB `role`
  - **Fail-Closed Guarantee:** `< 32 B` secret, missing epoch file on existing DB, or missing wall clock aborts startup; logout/demotion revokes synchronously before reply
- **Stream IDOR / Lost Publish / Upload DoS:**
  - **Structural Defense in AlienMVC:** Pre-body Origin+session gate on H1 POST forms; deny-all default `stream-authz` + `AttachGrant` (`POST /mvc/stream/grant`) + DB `_mvc_stream_watermarks` gap detection + synchronous `StreamRevoke`
  - **Fail-Closed Guarantee:** Unapproved channel -> 403; missed publish triggers `mvc-resync`; spoofed `X-Forwarded-For` ignored when `peer-addr` empty/untrusted
- **Fenced Storage / Job Split-Brain:**
  - **Structural Defense in AlienMVC:** Check `diskdb-fenced-p` on BOTH `DiskTxnOk` and `DiskTxnErr`; expiry-checked `status==running ∧ lease-epoch==expected ∧ now<=lease-until` job CAS + claim-time `attempts >= max-attempts` DLQ
  - **Fail-Closed Guarantee:** Fenced repo rejects writes fail-closed (`RepoErrFenced`); expired workers fenced immediately at expiry
- **Crypto Ownership Boundary:**
  - **Structural Defense in AlienMVC:** Zero hand-rolled crypto; strictly calls `crypto/hkdf-sha256`, `web.{mw,auth}`, `webauth` public APIs (the crypto owner owns all internals)
  - **Fail-Closed Guarantee:** Enforced by module import boundary

---

## 9. Formal Verification Matrix (`bench/verify/mvc/AlienMvcSafety.lean`)

Dependency-free Lean 4.36.0 (Init core only, 0 `sorry`, 0 `admit`, 0 custom axioms), modeling the abstract state-transition invariants of the pure MVC modules (complemented by `alien --verify` extraction on pure helpers and differential/hostile/crash-injection runtime suites):

- **M1:**
  - **Lean 4 Model:** `SafeHtmlEmbedStateMachine`
  - **Invariant Proved:** Proves inductive invariants `total-bytes + reserved-close-bytes <= HTML-MAX-BUILDER-BYTES` and `depth <= 128`. `html-sb-open` refuses at post-seal depth `>= 128`; sealing a pending void tag can free one level before a sibling opens. Refused `html-sb-embed` is an exact no-op, including for nesting, document-root, depth, ID collision and RCDATA checks. Also proves void `html-sb-leaf` never pops the parent, rejects `"aw-live-root"` as a JSON script ID, and models `SafeHtmlFragment` admissibility
  - **Correspondence & Assumptions:** `lib/web/html.aln` & `lib/mvc/view.aln` (assumes `html-escape-*` escapes `< > & " '` as proved in `AlienWebSafety.lean`)
- **M2:**
  - **Lean 4 Model:** `PipelineCsrfMethodSafety`
  - **Invariant Proved:** Models full composed trace `headers -> pathAuthMode -> preBodyGate -> route -> authCsrfGate -> before* -> action` (assuming safe `GET`/`HEAD`/`OPTIONS` handlers perform no writes and `defroutes` enforces `BearerScopeTable == RoutePolicy.auth-mode`): proves Bearer routes never read cookies or apply `_method` and parse body only post-auth, `_method` only fires on session `POST` form for `{PATCH,PUT,DELETE}`, never downgrades to safe methods, dup/coalesced/conflicting CSRF tokens yield `400` across all mutating session methods, and every mutating session request is unreachable at `action` unless 3-check Fetch Metadata/Origin AND 64-byte masked CSRF verify
  - **Correspondence & Assumptions:** `lib/mvc/{params,router,session,controller}.aln`
- **M3:**
  - **Lean 4 Model:** `StrongParamsAndNamespaceSafety`
  - **Invariant Proved:** Models post-decode `u-` normalization + spelling-conflict reject + multi-map `RawParams` + scalar 400 on `len > 1` + opt-in `:permit` allowlist `P` + separate `path`/`query`/`body` namespaces: proves `u-k`+`k` yields `Err` for schema keys `k` without a `u-` prefix, `∀ k ∈ dom(permit(raw, P)), k ∈ P`, and both path-only and path-first lookup return the path value even when query and body both supply the same key
  - **Correspondence & Assumptions:** `lib/mvc/{params,schema}.aln`
- **M4:**
  - **Lean 4 Model:** `BeforeActionFailClosed`
  - **Invariant Proved:** Over generic `(BeforeOutcome ctx resp)`: for any chain `[f_1, ..., f_n]` followed by `A`, if any `f_i` returns `BeforeHalt r`, `A` is never called and output equals `r`
  - **Correspondence & Assumptions:** `lib/mvc/core.aln` & `controller.aln`
- **M5:**
  - **Lean 4 Model:** `ChangesetRedirectNonceSafety`
  - **Invariant Proved:** Cast establishes `valid = true` iff `errors` is empty; arbitrary chains of validation, data changes, and error additions preserve it. Once invalid, no edit can restore validity, and the write gate rejects the result for every `(model-tag, op-kind)`; `mvc-safe-local-redirect-p` guarantees `1..4096 B`, single leading `/`, zero `\` and zero C0/DEL bytes anywhere; under a single authoritative non-rollback `boot-epoch` per `(db-uuid, key-id)` (or fresh per-boot CSPRNG HKDF key) + static `worker-slot:16` + bounded `seal-seq:48 < 2^40`, lexicographic injectivity proves strictly distinct 96-bit AEAD nonces per key across requests, workers, and restarts (explicitly assuming no un-rotated backup rollback/clone)
  - **Correspondence & Assumptions:** `lib/mvc/{changeset,controller,session}.aln`
- **M6:**
  - **Lean 4 Model:** `MigrationStreamJobFencingSafety`
  - **Invariant Proved:** Forward-only migrations reject duplicate/out-of-order/drifted checksums unconditionally and are idempotent on re-run; `StreamBroker` drops duplicate `op.seq <= broker-seq`, preserves `last-sent-seq >= broker-seq` for reachable authorized, non-gapped subscribers across attach, receive, sweep and revoke, and either delivers a contiguous op or skips it because the subscriber already covers it. Resync retries strictly increase the snapshot floor and are bounded by a finite broker sequence bound. Revocation fences active streams and in-flight attaches, and patches carry `SafeHtmlFragment` payloads (except removal) and validated `u-`-namespaced targets; job claim enforces `attempts < max-attempts` (else DLQ) and increments `(attempts, lease-epoch)`, while renew/complete/retry require `status == running ∧ lease-epoch == expected ∧ now <= lease-until`
  - **Correspondence & Assumptions:** `lib/mvc/{migrate,stream,job}.aln`

---

## 10. Head-to-Head Full-Stack MVC Benchmark Suite & Runtime Gap Closing Plan

### 10.1 Full-Stack MVC Benchmark (`bench/web/mvc/`)

Feature-matched **Multi-User Board MVC App** (`Post`, `Comment`; 50 seeded posts + 100 comments; authenticated session cookies, 3-check Origin/Fetch-Metadata, 64-byte BREACH-masked CSRF, validation, preloaded comments, HS256 Bearer JWT; same `mvc_loadgen.go` harness, 12 conformance requests / 28 checks verified before timing, `W = 4` workers pinned to disjoint `SERVER_CPUS` / `CLIENT_CPUS`, `64` warmup reqs/client, `>= 2,000 ms` and `>= 8,000` reqs/sample, median and `[min-max]` spread of 5 rotated runs; results and auto-generated SVG in [`bench/web/mvc/README.md`](../../../bench/web/mvc/README.md) and [`bench/web/mvc/results.json`](../../../bench/web/mvc/results.json)):

- **AlienMVC (`--acr --strict-types -O2`, AlienDB MVCC):**
  - **Workloads Measured:** M1: SSR Index (50 posts + preloaded comments)<br>M2: JSON REST API (`GET /api/v1/posts`)<br>M3: Form POST Create (CSRF + Changeset + AlienDB commit)<br>M4: Validation Error (`422` SSR form re-render)<br>+ `SafeHtmlBuilder` microbenchmark vs deferred `TablePage`
  - **Metrics Recorded:** **Median + min-max/IQR throughput (req/s)**<br>**p50 / p99 latency (us)**<br>**Peak RSS across all workloads (MB)**<br>**App LOC, cold compile ms, reconnects**
- **Raw AlienWeb (`web` + `db`, AlienDB MVCC):**
  - **Workloads Measured:** Identical M1-M4 (same session, CSRF, validation, MVCC)
  - **Metrics Recorded:** **Abstraction-overhead comparison (M1 2.78x, M2 0.85x, M3 0.43x, M4 0.57x; target `>= 0.95x` still open on M2-M4)**
- **Go (`net/http` + `html/template`, `RWMutex` slices):**
  - **Workloads Measured:** M1-M4
  - **Metrics Recorded:** Stdlib baseline comparison
- **Bun (`worker_threads` + `SO_REUSEPORT`):**
  - **Workloads Measured:** M1-M4
  - **Metrics Recorded:** Stdlib baseline comparison
- **Node.js (`worker_threads` + `SO_REUSEPORT`, `process.execPath`):**
  - **Workloads Measured:** M1-M4
  - **Metrics Recorded:** Stdlib baseline comparison
- **Python (`/usr/bin/python3` asyncio + SQLite WAL `synchronous=OFF`):**
  - **Workloads Measured:** M1-M4
  - **Metrics Recorded:** Stdlib baseline comparison

*(Note: per-arm storage and session-cookie internals differ by stdlib -- AlienDB MVCC vs `RWMutex` slices vs `worker_threads` vs SQLite WAL; Python uses stdlib SHA-256-CTR + HMAC-SHA256 cookies -- and response byte lengths vary slightly on M1/M2/M4 due to Go `html/template` / `encoding/json` escaping and AlienMVC's two inline error paragraphs; see `bench/web/mvc/README.md` for full disclosure.)*

### 10.2 Closing Remaining AlienWeb/ACR & Compiler Runtime Gaps

- **Phase 2**: Land reusable `web.data/AmortizedLease` consumed directly by both `mvc.model` Reader Actors and W6, plus integrate Wave 5 `web.proxy` (`TrustedProxyCfg`, `DrainCoord`).
- **Phase 4 (coordinating with the acr owner before any `src/` edits)**:
  1. Wire `acr-tcp-peer-addr` into the ACR adapters so `web.proxy/proxy-extract-client` can use real per-IP CIDR proxy extraction on live sockets.
  2. Profile W1/W8a (`perf record`/`strace`): vDSO `clock_gettime` + ACR epoll park/wake fast path.
  3. Profile W5 5k subscribers (`160.5 MB` vs Go `88.5 MB`): shrink idle/parked actor context & stack commit footprint; add H2 streaming & pre-body TLS hooks + OS signal drain hook.
  4. Profile AlienMVC SSR/JSON hot paths, verified Before vs After with interleaved A/B harnesses and cross-model review.

---

## 11. Wave R0 File Layout & Phased Delivery Plan

### 11.1 Modular File Layout

- **`lib/web/html.aln` *(additive)*:**
  - **Cap / Target LOC:** ~1,180 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** All-3-producer `SafeHtml` metadata, sticky `overflowed`, opaque `SafeHtmlFragment`, `html-sb-live-root-open`, pre-seal `html-sb-embed` / `embed-checked`, void-safe `leaf`, `data`/`aria`/`bool`/`json-script`/`bootstrap`/`doctype`/`open-class`, 7B SWAR clean-text + exact-cap flush
- **`lib/web/data.aln` *(additive, Phase 2)*:**
  - **Cap / Target LOC:** ~640 / 2,000
  - **Purity / Caps:** `!io !actors`
  - **Responsibility:** Reusable `AmortizedLease` helper for Reader Actors & W6
- **`lib/web/proxy.aln` *(Wave 5 prereq)*:**
  - **Cap / Target LOC:** <= 1,400 / 2,000
  - **Purity / Caps:** `!pure` + `!io !actors`
  - **Responsibility:** `TrustedProxyCfg`, `proxy-extract-client` (on `cidr`), `DrainCoord` graceful drain
- **`lib/mvc/core.aln`:**
  - **Cap / Target LOC:** ~200 / 2,000
  - **Purity / Caps:** `!pure` (imports ONLY `result`)
  - **Responsibility:** Zero-dep leaf shared with `touch`/Wasm: `(BeforeOutcome ctx resp)`, `FieldErr`, `(Changeset a)`, `RawParams`, `PermittedParams`, `Page`, `RouteDoc`, `RepoErr`
- **`lib/mvc/changeset.aln`:**
  - **Cap / Target LOC:** ~320 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** Pure validation combinators + `cs-errors->json`
- **`lib/mvc/schema.aln`:**
  - **Cap / Target LOC:** ~480 / 2,000
  - **Purity / Caps:** `!pure` (zero `web.*`)
  - **Responsibility:** Pure `defschema` macro (struct + `row-ver`, `table-id`, `TableSchema`, unique metadata, mandatory opt-in `:permit` create/update, mandatory `:expose` JSON, `DbRow` codecs, symbol-collision check)
- **`lib/mvc/types.aln`:**
  - **Cap / Target LOC:** ~280 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** Web ADTs (`MvcEntropy`, `MvcReq`, `MvcResp`, `MvcCtx`, `Flash`, `SessionData`, `AuthUser`, `StreamOp`, `RoutePolicy`, `AppCfg`)
- **`lib/mvc/params.aln`:**
  - **Cap / Target LOC:** ~460 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** Post-decode `u-` normalization (query & form), spelling-conflict reject, `RawParams` multi-map + scalar 400 on `len>1`, multipart, depth-32 unique-key JSON, `_method` gate, separate path/query/body namespaces
- **`lib/mvc/view.aln`:**
  - **Cap / Target LOC:** ~560 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** Compile-time `defview`, `deflayout`, `mvc-html` flat `:keyword` S-expr macros (`let*` flat emission, `mvc__fold-html`, unconditional `<label :for>` `"u-"` prefix, `(:live-root ...)`, static nested-form/interactive rejection)
- **`lib/mvc/form.aln`:**
  - **Cap / Target LOC:** ~340 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** CSRF-bound `form-for`, `field-*`, `_method` hidden input, `u-` `<label for>`, inline `Changeset` errors
- **`lib/mvc/session.aln`:**
  - **Cap / Target LOC:** ~440 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** HKDF subkey derivation (`crypto/hkdf-sha256` fail-closed), deterministic 96-bit AEAD nonces, AEAD cookies (`<= 2,000 B`, `abs-exp`, `session-epoch`), single-cookie BREACH-masked CSRF + 3-check Fetch Metadata/Origin (`web.mw`)
- **`lib/mvc/router.aln`:**
  - **Cap / Target LOC:** ~500 / 2,000
  - **Purity / Caps:** `!pure`
  - **Responsibility:** `defroutes` macro (`BearerScopeTable`, `:resources`, `:nested` shared parent param, `:scope`/`:prefix`, `RoutePolicy`, round-trip URL helpers, `router-match-with-head`, monomorphic dispatch)
- **`lib/mvc/controller.aln`:**
  - **Cap / Target LOC:** ~380 / 2,000
  - **Purity / Caps:** `!pure` (poly `!e`)
  - **Responsibility:** `defcontroller` (compile-time inlined `before-action` chains), `render`/`render-json`/`redirect-to` (`<= 4,096 B` local-only)/`respond-to`
- **`lib/mvc/test_pure.aln`:**
  - **Cap / Target LOC:** ~320 / 2,000
  - **Purity / Caps:** `!pure` (poly `!e`)
  - **Responsibility:** Pure zero-socket in-process MVC pipeline test client (deterministic `MvcEntropy`, cookie jar, auto-CSRF)
- **`lib/mvc/migrate.aln`:**
  - **Cap / Target LOC:** ~300 / 2,000
  - **Purity / Caps:** `!fs !try`
  - **Responsibility:** Forward-only `defmigration` (macro-time schema+up checksum), `_mvc_migrations`, startup `migrate-up!` directly on `DiskDb`
- **`lib/mvc/model.aln`:**
  - **Cap / Target LOC:** ~700 / 2,000
  - **Purity / Caps:** `!fs !io !actors !try`
  - **Responsibility:** `defmodel` macro + data-only `MvcRepo` Writer + `O(|ops|)` delta-replicated Reader actors (`AmortizedLease`, both-branch `diskdb-fenced-p`, `row-ver` CAS, writer-owned uniqueness, `RevokeBarrier`, `RepoCompoundRead`, batch preloaders)
- **`lib/mvc/stream.aln`:**
  - **Cap / Target LOC:** ~540 / 2,000
  - **Purity / Caps:** `!io !actors`
  - **Responsibility:** Typed per-channel `StreamBroker` (`SafeHtmlFragment`, `AttachGrant`, `POST /mvc/stream/grant`, `_mvc_stream_watermarks`, sync `StreamRevoke`) + SSE/WS framing + hardened inert `<template>` `/mvc/stream.js` (`aw-csrf` JSON script)
- **`lib/mvc/job.aln`:**
  - **Cap / Target LOC:** ~480 / 2,000
  - **Purity / Caps:** `!fs !io !actors !try`
  - **Responsibility:** `defjob`, durable `_mvc_jobs`/`_mvc_job_dlq`/`_mvc_cron_state`, expiry-checked `lease-epoch` fencing, claim-time `attempts < max-attempts`, `acr_supervisor` workers, `cron`
- **`lib/mvc/app.aln`:**
  - **Cap / Target LOC:** ~1,100 / 2,000
  - **Purity / Caps:** `!fs !io !actors !try`
  - **Responsibility:** `defapp`, `mvc-serve` (H1 and SSE, `ReqEnv.nonce`, rate limiting, `DrainCoord`, and an in-memory `StaticBundle` with MVC CSP)
- **`lib/mvc/test_acr.aln`:**
  - **Cap / Target LOC:** ~260 / 2,000
  - **Purity / Caps:** `!fs !io !actors !try`
  - **Responsibility:** Full-stack ACR + `DurableMemory` `DiskDb` integration & crash/fence/stale-lease injection harness
- **`tools/mvc/alien_mvc.aln`:**
  - **Cap / Target LOC:** ~750 / 3,000
  - **Purity / Caps:** `!fs !io !try`
  - **Responsibility:** `alien-mvc` CLI (`new`, `gen scaffold/model/migration/touch-schema`, `routes`, `db:migrate/status`, `dev`)
- **`examples/mvc/alienmvc_board.aln`:**
  - **Cap / Target LOC:** ~150
  - **Purity / Caps:** `--acr --strict-types`
  - **Responsibility:** Full-stack real-time board showcase replacing 1,036-LOC manual plumbing
- **`bench/verify/mvc/AlienMvcSafety.lean`:**
  - **Cap / Target LOC:** ~1,400
  - **Purity / Caps:** Lean 4.36.0 Init-only
  - **Responsibility:** 6 formal safety models (0 `sorry`, 0 `admit`, 0 custom axioms)
- **`tests/mvc/*.aln` & `bench/web/mvc/*`:**
  - **Cap / Target LOC:** n/a
  - **Purity / Caps:** n/a
  - **Responsibility:** Unit, security/adversarial, multi-module/`.xao`/wasm32, integration, crash/fence/stale-lease injection, and matched MVC benchmarks

*Cross-team ownership boundary:* the web owner owns `lib/mvc/*`, `docs/ALIEN-MVC-{DESIGN,GUIDE}.md`, `tools/mvc/`, `examples/mvc/`, `tests/mvc/`, `bench/web/mvc/`, and `bench/verify/mvc/`. The mobile owner owns the mobile/AlienPic adapter `lib/touch/mvc.aln` consuming `mvc.core` + `mvc.{changeset,schema,router}` (AOT/Wasm) or standalone monomorphic `gen touch-schema` output (`.ambc`) and sharing the §3.1 portable `:keyword` view subset. The crypto owner owns all cryptographic internals (`lib/crypto*`, `lib/webauth.aln`, `lib/acr_tls*`). The acr owner coordinates Phase 4 runtime work in `src/xa_acr_*` and `lib/acr_net.aln`.

### 11.2 Phased Delivery Plan

- **Phase 0 (Design Convergence)**: Tripartite cross-model review of `docs/designs/web/alien-mvc-design.md` iterated to unanimous 3/3 `APPROVE (0C/0H/0M)`, landed cleanly on `origin/main`.
- **Phase 1 (Core Pure MVC, Pure Schema & Zero-Tax Views)**: Additive `SafeHtmlBuilder` / `SafeHtmlFragment` extensions in `lib/web/html.aln` + `lib/mvc/{core,changeset,schema,types,params,view,form,session,router,controller,test_pure}.aln` + comprehensive unit/adversarial/multi-module/`.xao`/`wasm32` test suite (`tests/mvc/mvc_core_test.aln`) + cross-model review + merge.
- **Phase 2 (AmortizedLease, Delta-Replicated `MvcRepo`, Forward-Only Migrations, Typed Live Streams, Expiry-Fenced Jobs, App Boot & Showcase)**: Prereq Wave 5 `lib/web/proxy.aln` + additive `AmortizedLease` in `lib/web/data.aln` + `lib/mvc/{migrate,model,stream,job,app,test_acr}.aln` + `examples/mvc/alienmvc_board.aln` (~150 LOC full-stack real-time app) + integration/crash/fence/stale-lease tests (`tests/mvc/mvc_fullstack_test.aln`) + cross-model review + merge.
- **Phase 3 (CLI Scaffolder, Lean 4.36.0 Proofs, User Guide & MVC Benchmarks)**: Delivered `tools/mvc/alien_mvc.aln`, `bench/verify/mvc/AlienMvcSafety.lean` (128 public theorems over abstract state-transition models, Lean 4.36.0 Init-only, 0 `sorry`), `docs/mvc.md`, and the 6-arm stdlib `bench/web/mvc/` suite (`AlienMVC`, `Raw AlienWeb`, `Go`, `Bun`, `Node.js`, `Python`; pinned `RUNS=5` with `[min-max]` spread and auto-generated SVG via `bench/web/mvc/render_svg.aln`).
- **Phase 4 (Performance Pass & Runtime Gap Closing)**: Landed pure-library HTTP/1.1 keep-alive (1,000-req cap), compiled `html-sb-run` builder programs (`defview` M1 2.4x faster), single-pass `<n>s->json!`, dense FK range-scan preload, zero-gate fast path, and batched per-connection CSPRNG draws (`mvc` + `web.html`); Wave 6.5 supplies the peer address and shutdown signal primitives; wiring them into MVC and the remaining performance work are staged with the ACR owner.
