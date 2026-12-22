# AlienWeb + AlienMVC Wave 6: Production Batteries Design Specification

> **Status:** Design Specification (v4.2, Pre-Implementation -- incorporates all Round 1-6 tripartite adversarial design-review resolutions)
> **Related docs:** [AlienMVC Design](alien-mvc-design.md) · [AlienMVC User Guide](../../mvc.md) · [Universal AlienMVC Design](alien-mvc-universal-design.md) · [AlienWeb Design](alien-web-design.md) · [AlienWeb User Guide](../../web.md) · [Cryptography Architecture](../../cryptography.md) · [ACR Runtime](../../acr.md) · [Verification & Security](../../verification-and-security.md) · [Codebase Size Policy](../compiler/refactoring-plan.md)

---

## 1. Executive Summary, Goals & Non-Goals

### 1.1 Production Readiness Gap on Top of Existing Foundations

AlienWeb (`lib/web/`) and AlienMVC (`lib/mvc/`) already ship an HTTP/1.1, TLS 1.3 + HTTP/2, QUIC/HTTP/3, MVCC database, live SSE, and background job foundation:

- **Unified multi-protocol servers (`lib/web/`)**: `web.unified` unifies `web.tls_split` (TLS 1.3 ALPN `h2` + `http/1.1`), `web.h3_server` (QUIC/HTTP/3 over `acr_quic`, which calls `acr_net/udp-recv-batch`; on Linux it supports opt-in `io_uring` multishot UDP via `IORING_OP_RECVMSG` with the `IORING_RECV_MULTISHOT` flag under `ALIEN_ACR_URING_UDP_MSHOT=1`, though `docs/acr.md` measured multishot 15.5% slower on single-socket loops so operators must benchmark before enabling it), and `web.server` (cleartext HTTP/1.1) behind one `web.router/Router` and `web.proxy/DrainCoord`.
- **Reverse-proxy & telemetry building blocks**: `web.proxy` ships CIDR-validated `TrustedProxyCfg` / `proxy-extract-client`, passive circuit breakers (`UpstreamTarget`, `CircuitCfg`, `ProxyPool`), and `DrainCoord`; `web.otel` ships pure W3C `traceparent` parsing and fixed-bucket Prometheus 0.0.4 exposition; `web.upload` ships a pure bounded RFC 7578 multipart parser; `cidr` ships IANA IPv4/IPv6 + IPv4-mapped IPv6 classification; `mime` ships RFC 2045 Quoted-Printable encoding/decoding and RFC 9110 media types; `fs_safe` ships canonical path and symlink checks.
- **Declarative MVC shell (`lib/mvc/`)**: `defapp` (`lib/mvc/app.aln`) currently runs only a plain HTTP/1.1 keep-alive dispatcher, lacks built-in telemetry / `/metrics` / dev inspection, has no verified upload storage or transactional outbox mailer, and has no outbound signed webhook delivery engine.

Wave 6 bridges these production gaps with **four self-contained, opt-in production batteries** wired cleanly on top of existing AlienWeb, AlienMVC, and `crypto` / `webauth` / `acr_tls` public APIs:

- **1. Opt-In Unified Transport, Single-Owner Drain & Trusted-Proxy:**
  - **Target Module(s):** `lib/mvc/transport_core.aln` (new), `lib/mvc/app_unified.aln` (new), `lib/mvc/app.aln` (additive public seams), `lib/web/unified.aln` (additive `UnifiedMvcOpts` + external-`DrainCoord`), `lib/web/tls_split.aln` + `lib/acr_h2.aln` + `lib/web/h3_server.aln` + `lib/acr_h3.aln` + `lib/web/proxy.aln` + `lib/mvc/model.aln` (confirmed H2/H3/repo/DrainCoord deadline stop + H1/H2 `max-body-bytes`)
  - **Strict Purity Split:** Pure `--caps none` (`transport_core.aln`) + separate opt-in `--acr` shell (`app_unified.aln`, so plain H1 `app.aln` NEVER pulls in TLS/H2/QUIC!)
  - **Primary Capabilities Delivered:** Opt-in unified TLS 1.3 H1/H2 (plus opt-in pinned/local H3; public H3 `Alt-Svc` withheld in v1) MVC server with single authoritative `DrainCoord`, single shared monotonic `shutdown-dl`, confirmed H2 `GOAWAY(NO_ERROR)` wire-buffer flush + `H2TrCloseRes` socket close (peer-stalled flow-controlled DATA streams aborted on close), bounded-wait QUIC stop separating `ShutdownGraceful` vs `ShutdownDeadlineExpired`, H3 0-RTT disabled by default, `K = 4` unexported sharded `UnifiedNonceIssuer` actors holding private `UnifiedNonceBlock` ranges across H1/H2/H3 (zero public lease struct), and CIDR-validated `Forwarded`/`X-Forwarded-*` extraction
- **2. Bounded Observability & Hardened Dev Inspector:**
  - **Target Module(s):** `lib/mvc/telemetry_core.aln` (new), `lib/mvc/telemetry.aln` (new), `lib/mvc/router.aln` (retain `RouteDoc` vector)
  - **Strict Purity Split:** Pure `--caps none` (`telemetry_core.aln`, plain numeric counters + `cidr/Cidr` + plain bools) + `--acr` aggregator (`telemetry.aln`, ZERO import of `mvc.app`)
  - **Primary Capabilities Delivered:** W3C `traceparent` span propagation (zero `tracestate` reflection), TLS-gated `/metrics` Prometheus exposition with strict `<= 2,311` series across **15** metric families, pre-otel HTTP method/status normalization, per-worker `64 KiB` producer-ring byte caps + credit-bounded drop-on-full ingestion + separate `O(1)` control lane (`max-concurrent-scrapes = 4`, `ALIEN_ACR_MAX_MBOX >= 64` precondition, independent 2-slot stop-control / `acr-exit` stop path), single bounded background stats poller (zero scrape-time RPCs), and token+loopback+no-proxy hardened `/mvc/_dev`
- **3. Verified Uploads & Transactional Outbox Mailer:**
  - **Target Module(s):** `lib/mvc/storage_core.aln`, `lib/mvc/storage.aln`, `lib/mvc/mail_core.aln`, `lib/mvc/mail.aln`, `lib/mvc/model.aln` + `lib/mvc/job.aln` (additive DLQ/retry-at + `next-blob-gen` ops)
  - **Strict Purity Split:** Pure `--caps none` (`storage_core.aln` with pure `MemStorePure`, `mail_core.aln` emitting plain `MailJobPayload` with `job-name`) + `--acr` I/O shells (`storage.aln`, `mail.aln`)
  - **Primary Capabilities Delivered:** Bounded buffered `storage-upload-webreq!` (pre-body `413` on H1/TLS H1, pre-buffer `RST_STREAM(CANCEL)` on H2, `4 MiB` accepted-body cap on H3 separately from H3's `2 * max-body-bytes + 64 KiB` per-connection transport buffering budget) + opt-in H1 pre-body upload hook (bearer or pre-body `X-CSRF-Token`, head-buffer handoff, staged-disk quota), magic-byte MIME screening + full-file UTF-8/HTML validation, strict ASCII `filename=` + `filename*=` download headers, per-tenant namespaces + atomic monotonic `MvcRepo` `next-blob-gen` generation keys + `LocalFsStore` `O_CREAT|O_EXCL|O_NOFOLLOW` no-overwrite create (zero replacement-capable rename onto existing keys; 100% race-free deletion + documented root threat model), full AWS S3 SigV4 canonicalization; transactional outbox mailer with immediate permanent-error DLQ, `Retry-After`/jitter, strict header/SMTP/HTTP-auth grammar + `<= 998 B` line cap across all headers, `SafeHtml` deferred-page guard, and fail-closed `STARTTLS`
- **4. Standalone Reliable Signed Webhooks:**
  - **Target Module(s):** `lib/web/webhook_core.aln`, `lib/web/webhook.aln`, `lib/mvc/webhook_job.aln`
  - **Strict Purity Split:** Pure `--caps none` (`webhook_core.aln`, ZERO `web.proxy` and ZERO `mvc` imports) + standalone `--acr` engine (`webhook.aln`, ZERO `mvc` imports) + optional `mvc.job` adapter
  - **Primary Capabilities Delivered:** Single stable signed `X-Alien-Webhook-Id` across retries/DLQ replays + `X-Alien-Signature` (`id.t.payload`, plus authz metadata) with dual-key expiry + eager `fxor` `ct-eq` + retry-horizon receiver dedup contract, hardened 5-stage SSRF defense (IPv6 bracket strip, obfuscated-host reject, over-cap DNS reject, mapped-IPv4 `extra-blocked-cidrs`, IP-pinned connect, system-CA helper, same-origin `307`/`308` only), PID-monitored circuit breaker, monotonic attempt deadlines (honest 10 s `acr_tls` write/flush bound across `ClientHello`/`Finished` handshake writes, per-chunk flush batches, and `close_notify` under zero-crypto-edit), accepted-on-`2xx`-headers snippet handling, and effect-polymorphic key lookup

### 1.2 Explicit Non-Goals & Architectural Boundaries

1. **Strict Cryptographic Ownership Boundary**: Wave 6 MUST NEVER implement, duplicate, wrap-around, or modify any cryptographic primitive or TLS/X.509 internal (`lib/crypto*.aln`, `lib/webauth*.aln`, `lib/acr_tls*.aln`, `lib/acr_quic.aln`). Every digest, MAC, constant-time equality check, encoding, JWT check, and TLS 1.3 handshake strictly calls existing public exports:
   - `crypto`: `sha256`, `sha256-hex`, `sha256-chunks`, `hmac-sha256`, `hmac-sha256-hex`, `ct-eq`, `hex-encode`, `base64-encode`, `base64url-nopad-encode`
   - `webauth`: `url-parse`, `url-resolve`, `pct-encode`
   - `web.mw`: `jwt-profile-verify`, `mw-security-headers`, `mw-gzip`
   - `acr_tls`: `acr-tls-connect`, `acr-tls-connect-ca`, `acr-tls-connect-opts`, `acr-tls-connect-pinned`, `acr-tls-load-system-ca`, `acr-tls-read`, `acr-tls-write`, `acr-tls-close-scrub`
   - **Static Ban & Crypto-Owner Review Gate**: `acr-tls-connect-insecure` and `'insecure-skip-verify` are **statically banned** across all Wave 6 modules (verified by Phase 0 grep gate). AWS S3 SigV4 (`storage_core.aln`) and `X-Alien-Signature` (`webhook_core.aln`) are protocol compositions over existing `crypto` primitives and MUST receive explicit sign-off from the cryptography owner before landing.
2. **Strict `--caps none` Purity Gate (Phase 0 Verification)**: Every pure core module (`transport_core.aln`, `telemetry_core.aln`, `storage_core.aln`, `mail_core.aln`, `webhook_core.aln`) MUST import ONLY `--caps none`-clean modules (`result`, `cidr`, `web.types`, `web.html`, `web.upload`, `web.otel`, `crypto`, `webauth`, `mime`, `json_scan`, `mvc.core`, etc.) -- **ZERO imports** of `web.proxy`, `web.unified`, `mvc.model`, `mvc.migrate`, or `acr_*`. Phase 0 compiles every pure core with `build/alien --caps none --strict-types --lib-dir lib`.
3. **Zero `src/` Compiler or Runtime Edits**: Wave 6 is implemented 100% in `lib/`, `tests/`, `bench/verify/`, and `docs/`. Wave 6.5 provides [`acr-tcp-peer-addr` and `acr-signal-arm` / `acr-signal-wait`](../../acr.md#tcp-peer-addresses-and-shutdown-signals) as opt-in ACR primitives. The following remain deferred:
   - `acr-tls-connect-fd` (client-side mid-stream TLS upgrade for RFC 3207 SMTP `STARTTLS`),
   - TCP-certificate-chain QUIC identity API in `lib/acr_quic.aln` (currently `lib/acr_quic.aln:598` self-generates a wire certificate via `qc/quic-ed25519-cert` from `(seed, pub)` rather than serving the configured TCP PEM/DER certificate chain, so public browser H3 `Alt-Svc` is deferred until the cryptography owner exposes a TCP-cert-chain QUIC identity API),
   - IPv6 TCP dialing inside `acr_tls` client connect, and
   - dirfd-relative `openat`/`renameat`/`unlinkat` syscalls for hostile multi-writer directories.
   Every dependent feature fails closed behind a documented seam.
4. **Zero Overlap with Universal Touch / Desktop / AlienOS**: Wave 6 does NOT modify `lib/mvc/{universal,desktop,display,os}.aln` or `lib/touch/*`.
5. **Wave R0 Size, Style, Typing & Data-Only Actor Discipline**: Every new or modified library file stays `<= 2,000` LOC, every function stays `<= 150` LOC, zero `static` mutables, tail-recursive hot loops, `--strict-types` across every module, and zero closures sent across actor mailboxes (matching `lib/mvc/job.aln`'s startup lexical-capture pattern).
6. **Zero Regression & Zero Bloat on Default H1 `defapp` Path**: `MvcAppCfg` stays at its exact live **19 fields** (`make-mvcappcfg` arity untouched, keeping `bench/web/mvc/mvc_alien.aln`, `lib/mvc/test_acr.aln`, and `tests/mvc/mvc_fullstack_test.aln` 100% compatible). Plain `mvc.app` NEVER imports `web.unified`, `acr_tls`, `acr_h2`, or `acr_quic`. When `:telemetry` is omitted from `defapp`, macro expansion is bit-for-bit identical to the live H1 path (zero extra hops or allocations). `:storage`, `:mail`, and `:webhooks` are composable service libraries wired via `MvcServices` and `:jobs`, not bloated `defapp` clauses.

---

## 2. Battery 1: Opt-In Unified H1/H2/H3 Transport, Single-Owner Drain & Trusted-Proxy

### 2.1 Architecture & Separation from Plain H1 `mvc.app`

```text
Default H1 Mode (mvc.app / defapp) [UNCHANGED FAST PATH, ZERO TLS/H2/QUIC IMPORTS]:
  TCP SO_REUSEPORT acceptors -> mvc.app H1 keep-alive dispatcher
    (finite MVC routes + live /mvc/stream SSE + DrainCoord + GateCmd + optional :telemetry)

Opt-In Unified Mode (mvc.app_unified / mvc-serve-unified):
  1. Validate MvcTransportCfg + UnifiedServerCfg (15-field live struct untouched!) + UnifiedMvcOpts
     via unified-validate-mvc-cfg + canonical https:// authority & single-source port validation
  2. Boot MvcRepo + MvcRuntimeHandle (allocating ONE authoritative DrainCoord dc with admission
     CLOSED before listeners!)
  3. Start web.unified/unified-server-start-handler-dc(ucfg, mvc-opts, dc, unified-mvc-handler):
       +-- TCP TLS 1.3 ALPN ("h2", "http/1.1") -> web.tls_split (tls-web-server-start-opts)
       |     * Enforces UnifiedServerCfg.max-body-bytes pre-buffer: HTTP 413 on TLS H1, and
       |       RST_STREAM(CANCEL) via acr-h2-serve-transport-opts on H2!
       |     * Synchronous TlsAccH1Active & TlsAccH2Active handoffs reject late upgrades during stop!
       |     * Imports H2SrvCoordMsg & H2SrvStopConn directly from lib/acr_h2_conn.aln:14,113;
       |       on TlsAccStop(dl-ns), sends H2SrvStopConn -> H2WGoAwayAndClose -> H2WCloseResult
       |       (confirming GOAWAY wire-buffer flush-ok via writer-flush AND H2TrCloseRes socket
       |       close from acr_grpc_tls's TLS transport actor, <= 3.5 s; peer-stalled flow-controlled
       |       DATA streams are aborted on close; forces direct transport-close + 'timeout on stall)!
       +-- Optional UDP QUIC/HTTP/3 (exact same port; opt-in for pinned/local clients in v1!)
       |     * lib/acr_quic.aln:598 self-generates a wire cert via qc/quic-ed25519-cert instead of
       |       serving the TCP PEM/DER chain -> public browser Alt-Svc is WITHHELD by default in v1
       |       (deferred until the cryptography owner exposes a TCP-cert-chain QUIC identity API!).
       |     * UnifiedMvcOpts: h3-allow-0rtt = nil, require-pinned-h3-key = t, emit-public-alt-svc = nil,
       |       allow-ephemeral-port-test = nil
       |     * Deadline-aware h3-server-stop-deadline / acr-h3-stop-deadline runs live acr_quic's
       |       60 s quic-listener-close inside a spawned bounded-wait helper clipped to shutdown-dl
       |       (killing QUIC endpoint cleanly ONLY if owned; otherwise returning ShutdownDeadlineExpired
       |       with callerReturned = true while OS process exit reclaims an unwinding QUIC socket!)
       |     * Calls acr_net/udp-recv-batch (opt-in Linux IORING_OP_RECVMSG + IORING_RECV_MULTISHOT
       |       when ALIEN_ACR_URING_UDP_MSHOT=1; off by default per docs/ACR.md benchmarks)
       +-- Shared single authoritative web.proxy/DrainCoord + 1-slot RuntimeCell / StartBarrier
       |   (in test-only port == 0 mode, immutable Runtime + session/CSRF/TLS-cookie config is
       |   constructed strictly AFTER actual-port is bound, published into RuntimeCell, and
       |   StartBarrier opens BEFORE admission; zero pre-bind snapshot ever serves a request;
       |   in production port == 0 is forbidden!)
       +-- K = 4 unexported sharded UnifiedNonceIssuer actors (receiving disjoint
           UnifiedNonceGrant ranges from GateCmd and advancing seq + 1 inside app.aln
           across H1/H2/H3; zero public UnifiedNonceLease struct or raw (slot, seq) dispatch!)
```

**Honest transport capability matrix (v1 Unified Mode):**

- **Plain HTTP/1.1 keep-alive fast path:**
  - **Default H1 (`mvc.app`):** Native multi-acceptor `app.aln` loop (zero TLS/H2/QUIC imports)
  - **Opt-In Unified (`mvc.app_unified`):** TLS 1.3 ALPN `h2` + `http/1.1` by default (`unified-mvc-tls-cfg`); existing `unified-cleartext-with-h3-cfg` stays untouched in `unified.aln` for local/test pinned-H3 use only (NOT a public-MVC preset)
- **TLS 1.3 + ALPN `h2` + `http/1.1`:**
  - **Default H1 (`mvc.app`):** Via same-origin reverse proxy
  - **Opt-In Unified (`mvc.app_unified`):** Native via `web.tls_split` (pre-body `413` on TLS H1; pre-buffer `RST_STREAM(CANCEL)` via `acr-h2-serve-transport-opts` on H2; single `Set-Cookie` invariant honored; confirmed `GOAWAY` + `H2WCloseResult` flush & TLS-transport `H2TrCloseRes` close on stop)
- **UDP QUIC + HTTP/3:**
  - **Default H1 (`mvc.app`):** No
  - **Opt-In Unified (`mvc.app_unified`):** **Opt-in for pinned/local clients only in v1** (requires explicit `enable-h3 = t` + `require-pinned-h3-key = t` matching `unified-server-h3-pub`; `h3-allow-0rtt = nil`; **public browser `Alt-Svc` is withheld by default** because `lib/acr_quic.aln:598` self-generates its wire cert rather than serving the TCP cert chain -- public H3 `Alt-Svc` is deferred until a TCP-cert-chain QUIC identity API lands! Note `h3-max-conns` sizes `h3-max-conns * h3-max-streams-per-conn`, not an independent QUIC peer cap)
- **Finite MVC routes, CSRF, Bearer JWT, `StaticBundle`, `/metrics`, `/mvc/_dev`:**
  - **Default H1 (`mvc.app`):** Yes
  - **Opt-In Unified (`mvc.app_unified`):** Yes (via `app/mvc-runtime-make-unified-handler` drawing single-use nonces from `K = 4` unexported `UnifiedNonceIssuer` shards)
- **Live `/mvc/stream` SSE:**
  - **Default H1 (`mvc.app`):** Yes (native TCP socket handoff)
  - **Opt-In Unified (`mvc.app_unified`):** Returns `400 "A live TCP connection is required"` (matching live `app.aln:581`); apps needing both H2/H3 and live SSE run a reverse proxy or await native H2/H3 streaming hooks

### 2.2 Pure Transport Config & Peer-IP Helpers (`lib/mvc/transport_core.aln`, `--caps none --strict-types`)

`lib/mvc/transport_core.aln` imports ONLY `result`, `cidr`, `webauth`, and `web.types` (ZERO `web.unified` or `web.proxy` imports!).

```lisp
(module mvc.transport_core
  (export
    MVC-DEFAULT-DRAIN-GRACE-MS MVC-MAX-DRAIN-GRACE-MS MVC-TEARDOWN-BUDGET-MS
    MVC-H1-MAX-NONCE-SLOT MVC-UNIFIED-NONCE-SLOT MVC-DIRECT-NONCE-SLOT
    MVC-NONCE-SEQ-LIMIT MVC-NONCE-BLOCK-SIZE
    MvcShutdownTrigger ShutdownNone ShutdownFlagFile
    ShutdownOutcome ShutdownGraceful ShutdownDeadlineExpired
    mvc-validate-drain-grace mvc-validate-shutdown-trigger
    mvc-validate-unified-origin-port mvc-strip-peer-port
    mvc-peer-is-loopback-p mvc-origin-is-loopback-http-p
    mvc-has-forwarding-headers-p))
```

**Exact constants & pure validation rules:**
- `MVC-DEFAULT-DRAIN-GRACE-MS = 15000`, `MVC-MAX-DRAIN-GRACE-MS = 300000` (`0 <= drain-grace-ms <= 300000`), `MVC-TEARDOWN-BUDGET-MS = 28000` (`T_teardown <= 28.0 s` across every enumerated Phase B component under one shared monotonic `shutdown-dl`).
- **Nonce slot, block-ownership & counter invariants** (formalized in Lean W6-M7):
  - `MVC-H1-MAX-NONCE-SLOT = 15999` (`acceptor + 16 * k` with `0 <= acceptor <= 15`, `0 <= k <= 999`; `15 + 16 * 999 = 15999`).
  - `MVC-UNIFIED-NONCE-SLOT = 65534` (dedicated to `app_unified.aln` H1/H2/H3 requests).
  - `MVC-DIRECT-NONCE-SLOT = 65535` (dedicated to direct `mvc-dispatch`).
  - `MVC-NONCE-SEQ-LIMIT = 1099511627776` (`2^40`, encoded inside the **48-bit** `seal-seq` wire field of `mvc-nonce-encode`; fail-closed `503` if reached).
  - `MVC-NONCE-BLOCK-SIZE = 4096` (disjoint range count handed out by `GateCmd` to each of the `K = 4` unexported `UnifiedNonceIssuer` shard actors as `(UnifiedNonceGrant slot base-seq count epoch-tag)`; unused tails on shard shutdown are permanently burned, NEVER recycled; `GateCmd` is NEVER restarted under the same `BootKey.epoch`).
- **`mvc-validate-unified-origin-port ((origin str) (app-port i64) (u-port i64) (u-host str) (en-tls bool) (en-h3 bool) (en-clr bool) (allow-ephemeral-port-test bool)) -> (res/Result bool str)`**:
  1. **Single authoritative port source & strict `port == 0` policy**: `UnifiedServerCfg.port` (`u-port`) is authoritative in unified mode. If `(and (fx> app-port 0) (not (fx= app-port u-port)))`, fail closed (conflicting port configuration). In production (`allow-ephemeral-port-test == nil`), **`u-port == 0` is strictly forbidden** (`1 <= u-port <= 65535` required, and `origin` MUST carry a concrete matching authority port). Ephemeral `u-port == 0` is permitted **ONLY** when `allow-ephemeral-port-test == t`, `u-host == "127.0.0.1"`, AND `origin == ""` (in which case `app_unified.aln` keeps admission CLOSED and leaves `MvcRuntimeHandle`'s 1-slot `RuntimeCell` empty behind a one-shot `StartBarrier` during bind; after binding `actual-port`, it constructs the canonical `https://127.0.0.1:<actual-port>` -- or `http://...` for cleartext-only -- origin, validates it via `mvc-validate-unified-origin-port` with `actual-port > 0`, constructs the immutable `Runtime` including its `MvcDispatchCfg` session/CSRF authority and TLS-cookie configuration strictly AFTER `actual-port` is known, installs it once into `RuntimeCell` via `app/mvc-runtime-install-bound-origin`, releases `StartBarrier`, and only then calls `mvc-runtime-open-admission` -- guaranteeing zero pre-bind `Runtime` snapshot ever exists or serves a request!).
  2. **Canonical authority validation (NOT a mere prefix check!)**: when `u-port > 0` (including post-bind validation in test mode), parses `origin` strictly via `webauth/url-parse` (and validates host literals via `cidr/ip-parse`):
     - Rejects non-empty `userinfo`, `path` (other than `""`), `query`, `fragment`, control bytes, or whitespace.
     - Requires valid non-empty host (strict RFC 1123 DNS hostname, IPv4 literal, or bracketed IPv6 literal) and valid port `1..65535`.
     - If `(or en-tls en-h3)`, requires `scheme == "https"` (NEVER silently falling back to `http://127.0.0.1:<port>` and minting non-`__Host-` cookies over TLS/H3!). The effective origin port (default `443` for `https`, `80` for `http`) MUST equal `u-port`, and when `u-port` is non-default, `origin` MUST include the explicit `:port` authority so `preflight`'s `Host` and CSRF origin checks match incoming requests.
- **Single unified peer-IP parser (`mvc-strip-peer-port` + `mvc-peer-is-loopback-p`)**:
  - Strips optional `:port` on IPv4 (`"127.0.0.1:54321"` -> `"127.0.0.1"`) and bracketed `[ipv6]:port` (`"[::1]:54321"` -> `"::1"`), matching `web.proxy/extract-peer-ip` so only ONE IP-parsing convention exists.
  - Parses the stripped literal strictly via `cidr/ip-parse` and checks `cidr/ip-is-loopback?` (which unwraps IPv4-mapped `::ffff:127.0.0.1` via `cidr/ip-unwrap-mapped`; documented explicitly: `127.0.0.0/8`, `::1`, and `::ffff:127.0.0.0/104` classify as loopback). Empty or malformed `peer-addr` returns `nil` (fail-closed!).
- **`mvc-has-forwarding-headers-p ((req wt/WebReq)) -> bool`**: returns `t` if ANY header on `req` has lowercased name starting with `"x-forwarded-"` (full prefix match, blocking `x-forwarded-for`, `x-forwarded-host`, `x-forwarded-proto`, `x-forwarded-port`, `x-forwarded-prefix`, `x-forwarded-server`, etc.) OR matching `"forwarded"`, `"x-real-ip"`, or `"via"`.

### 2.3 Additive Public Seams in `app.aln`, `unified.aln`, `tls_split.aln`, `acr_h2.aln`, `h3_server.aln`, `acr_h3.aln` & Opt-In `app_unified.aln`

1. **Preserving 19-Arg `make-mvcappcfg` & Opaque Single-Use Nonce Dispatch Seams (`lib/mvc/app.aln`)**:
   - `MvcAppCfg` remains **19 fields** verbatim.
   - `app.aln` stays completely decoupled from `mvc.telemetry`, `mvc.storage`, `mvc.mail`, `web.webhook`, and `web.unified`; Wave 6.5 composes all opt-in production batteries declaratively in `lib/mvc/prod.aln` (`MvcProdCfg`, `mvc-serve-prod`, `mvc-serve-prod-ext`, `mvc-prod-drain-stop`, `mvc-prod-await-stop`) on top of `app_unified.aln`, so minimal `defapp` apps incur zero extra imports, hops, or allocations.
   - Expose clean typed public seams from `lib/mvc/app.aln` so `lib/mvc/app_unified.aln` NEVER accesses private `app.aln` helpers (`preflight`, `admit-request`, `finite-response`, `secure-response`, `guarded`, `LocalResponse`) AND **NEVER exposes raw `(slot, seq)` dispatch, `UnifiedNonceBlock`, or any public `UnifiedNonceLease` struct** (using 100% compiler-valid Alien types with zero `!` inside `values` or `mv-let`!):
     - `MvcRuntimeHandle` (opaque handle wrapping a 1-slot `RuntimeCell` actor + one-shot `StartBarrier` channel + unique per-boot `rt-tag` + `BootKey.epoch` + owned `DrainCoord` + `MvcServices` + `maintenance`/`revoke`/`jobs` PIDs),
     - **Compiler-Valid Sharded `UnifiedNonceIssuer` Monotonic Nonce Consumption (`UnifiedNonceGrant` & `UnifiedNonceBlock`, strictly unexported inside `app.aln`)**:
       ```lisp
       ;; Unexported grant returned directly by GateCmd (zero public UnifiedNonceLease struct!).
       (struct UnifiedNonceGrant
         (slot i64) (base-seq i64) (count i64) (epoch-tag str))

       ;; Unexported internal counter state owned exclusively inside each of K = 4 UnifiedNonceIssuer shard actors.
       (struct UnifiedNonceBlock
         (slot i64) (next-seq i64) (end-seq i64) (epoch-tag str))
       ```
       There is **ZERO public `UnifiedNonceLease` struct** and **ZERO `(values !... !...)` or unique `mv-let` signature**! Because `web.unified` dispatches `WebHandler` across H1 connection actors, H2 pooled worker actors, and H3 per-stream actors (without a per-connection factory), `app.aln` owns an unexported fixed pool of `K = 4` sharded `UnifiedNonceIssuer` actors (each holding its own private `UnifiedNonceBlock` state inside its tail-recursive loop; shards receive disjoint `(UnifiedNonceGrant slot base-seq count epoch-tag)` ranges with `slot = 65534`, `count = 4096`, `epoch-tag` bound to `(rt-tag, BootKey.epoch)` directly from `GateCmd`). When `mvc-runtime-dispatch-unified` / `mvc-runtime-make-unified-handler` runs inside `app.aln`, it asks one `UnifiedNonceIssuer` shard for the next `(slot, seq)` pair: the shard atomically verifies `epoch-tag`, `slot == 65534`, and `next-seq < 2^40`, consumes `seq = next-seq`, advances `next-seq := (fx+ next-seq 1)` BEFORE replying (fetching a fresh 4096-seq block from `GateCmd` when `next-seq == end-seq`, burning any unused tail on stop, and failing closed with `503` on exhaustion or mismatch; `GateCmd` is NEVER restarted under the same `BootKey.epoch`), and passes `(slot, seq)` only into the unexported internal dispatch helper inside `app.aln`. Because every sequence is dispensed once by a single shard actor's monotonic loop and raw `(slot, seq)` dispatch is unexported, external callers cannot duplicate, forge, or reuse any nonce across H1, H2, or H3!
     - `mvc-runtime-boot-no-listeners ((cfg MvcAppCfg) (allow-deferred-origin bool) (routes router/MvcRoutes) (jobs ...)) -> (res/Result MvcRuntimeHandle str)` (initializes `DiskDb`, `BootKey`, `MvcRepo`, `StreamBroker`, `DrainCoord` in closed/not-yet-admitting state, `K = 4` unexported `UnifiedNonceIssuer` shard actors, and `RuntimeCell` + `StartBarrier` BEFORE starting any listener! In fixed-port mode (`allow-deferred-origin == nil`), constructs the immutable `Runtime` including `MvcDispatchCfg` session/CSRF/TLS-cookie config immediately and installs it in `RuntimeCell`; in test-only `port == 0` mode (`allow-deferred-origin == t`), leaves `RuntimeCell` empty so zero pre-bind `Runtime` snapshot is ever created!),
     - `mvc-runtime-install-bound-origin ((h MvcRuntimeHandle) (canonical-origin str) (actual-port i64) (u-host str) (en-tls bool) (en-h3 bool) (en-clr bool)) -> (res/Result MvcRuntimeHandle str)` (used exclusively in test-only `port == 0` mode after binding `actual-port` and BEFORE opening admission: validates `canonical-origin` against `(actual-port, u-host, en-tls, en-h3, en-clr)` via `mvc-validate-unified-origin-port`, constructs the immutable `Runtime` including its `MvcDispatchCfg` session/CSRF origin and TLS-cookie `Secure`/`__Host-` configuration strictly AFTER `actual-port` is known, writes it once into the 1-slot `RuntimeCell` actor, and releases `StartBarrier` right before `mvc-runtime-open-admission`; rejected once installed or once admission is open!),
     - `mvc-runtime-open-admission ((h MvcRuntimeHandle)) -> bool` (flips the `DrainCoord`/admission gate open ONLY after ALL enabled TCP and UDP listeners have bound cleanly, `RuntimeCell` holds the validated immutable `Runtime`, and `StartBarrier` is released!),
     - `mvc-runtime-dispatch-unified` & `mvc-runtime-make-unified-handler` (wired into `unified-server-start-handler-dc`: on fixed-port boots uses the pre-built `Runtime` directly; in test-only `port == 0` mode awaits `StartBarrier` once and reads the post-bind immutable `Runtime` from `RuntimeCell`, obtains a single-use `(slot, seq)` from one of `app.aln`'s unexported `UnifiedNonceIssuer` shard actors, and runs exact `preflight -> admit-request -> finite-response -> secure-response` inside a fault-isolated `xa-try` boundary!),
     - `mvc-runtime-drain-coord ((h MvcRuntimeHandle)) -> proxy/DrainCoord`,
     - `mvc-runtime-stop-services ((h MvcRuntimeHandle) (shutdown-dl i64)) -> bool` (reaps `maintenance`, `jobs`, `MvcRepo` via `mdl/mvc-repo-stop-deadline` BEFORE `StreamBroker`/`revoke`/`GateCmd`/`RuntimeCell`/nonce shards, and `DrainCoord` via `proxy/drain-coord-stop-deadline` under ONE shared monotonic `shutdown-dl`, with full rollback on partial boot failure).
2. **Preserving 15-Field `UnifiedServerCfg`, Additive `UnifiedMvcOpts` & Declared Helpers (`lib/web/unified.aln`, `lib/web/proxy.aln`)**:
   - **Zero breaking changes**: `UnifiedServerCfg` stays at its EXACT live **15 fields** (`make-unifiedservercfg` arity untouched -- zero breakage to `tests/web/proxy_unified_test.aln:517, 804`!), and existing `unified-validate-cfg` and `build-h3-cfg` remain **100% untouched** (preserving `uni-host-accept-tcp-0000-explicit`, `uni-host-accept-h3-only-v4`, `uni-host-accept-h3-only-v6`, and `unified-cleartext-with-h3-cfg`!).
   - Introduce additive `UnifiedMvcOpts` struct and default constructor `unified-mvc-default-opts () -> UnifiedMvcOpts`:
     ```lisp
     (struct UnifiedMvcOpts
       (h3-allow-0rtt bool)            ;; default nil (prevents cookie-bearing MVC GET early-data replay!)
       (require-pinned-h3-key bool)    ;; default t when H3 is enabled in MVC (validates 32-byte key-seed)
       (emit-public-alt-svc bool)      ;; default nil in v1 (public H3 Alt-Svc withheld until TCP-cert-chain QUIC API!)
       (allow-ephemeral-port-test bool));; default nil (forbids port == 0 in production; test-only loopback override!)
     ```
   - Add additive `unified-mvc-default-opts () -> UnifiedMvcOpts` (returning `(make-unifiedmvcopts nil t nil nil)`), `unified-mvc-tls-cfg ((host str) (port i64) (cert-der str) (priv-key str)) -> UnifiedServerCfg` (TLS 1.3 H1+H2 with `enable-h3 = nil`, `alt-svc-max-age = -1`, requiring an explicit bind `host`, never silently defaulting public servers to `127.0.0.1`!) and `unified-mvc-pinned-h3-cfg ((host str) (port i64) (cert-der str) (priv-key str) (h3-key-seed str)) -> UnifiedServerCfg` (enables H3 on the same port for explicitly pinned/local clients with `alt-svc-max-age = -1`), plus `unified-validate-mvc-cfg ((cfg UnifiedServerCfg) (opts UnifiedMvcOpts)) -> (res/Result bool str)` (runs existing `unified-validate-cfg` plus MVC checks: forbids `port == 0` unless `allow-ephemeral-port-test == t` AND `host == "127.0.0.1"`, forbids `emit-public-alt-svc == t` in v1 since `lib/acr_quic.aln:598` self-generates the QUIC wire cert rather than serving the TCP PEM chain, enforces `h3-allow-0rtt == nil` unless explicitly opted in, and when `enable-h3 == t` and `require-pinned-h3-key == t` requires a 32-byte `h3-key-seed` matching the configured identity without mutating shared `unified-validate-cfg`!).
   - Add additive `unified-server-start-handler-dc ((cfg UnifiedServerCfg) (opts UnifiedMvcOpts) (dc proxy/DrainCoord) (handler (mw/WebHandler !e))) -> (res/Result UnifiedServerHandle str)` accepting ONE authoritative external `DrainCoord`, passing `cfg.max-body-bytes` into `tsplit/tls-web-server-start-opts` (pre-body `413` on TLS H1; pre-buffer `RST_STREAM(CANCEL)` on H2), keeping admission closed and `StartBarrier` unreleased during `bind-unified-loop` until ALL enabled TCP and UDP listeners succeed (and in test-only `port == 0` mode until `mvc-runtime-install-bound-origin` constructs and publishes the post-bind `Runtime` into `RuntimeCell` and releases `StartBarrier` BEFORE `mvc-runtime-open-admission`!), and rolling back on partial bind failure!
   - Add additive `unified-server-stop-after-drain ((h UnifiedServerHandle) (deadline-ns i64)) -> bool` which stops TCP (`tls-web-server-stop-deadline`) and UDP H3 (`h3-server-stop-deadline`) concurrently within `deadline-ns` **without** calling `drain-begin-and-wait` a second time or prematurely stopping the external `DrainCoord`!
   - In `lib/web/proxy.aln` (~15 LOC additive): add `drain-coord-stop-deadline ((dc DrainCoord) (dl-ns i64)) -> bool` (bounding the `DrainStop` reply wait + kill fallback inside Phase B's shared `shutdown-dl`, instead of live `drain-coord-stop`'s hardcoded 5 s wait!).
3. **Confirmed Transport-Owner H2 Close & Bounded-Wait QUIC/H3 Stop (`lib/web/tls_split.aln`, `lib/acr_h2.aln`, `lib/web/h3_server.aln`, `lib/acr_h3.aln`)**:
   - `lib/web/tls_split.aln` imports `H2SrvCoordMsg` and `H2SrvStopConn` directly from `lib/acr_h2_conn.aln:14,113` (ZERO export edits needed in `lib/acr_h2.aln`!).
   - `lib/web/tls_split.aln` adds:
     - additive `tls-web-server-start-opts` accepting `max-body-bytes` and forwarding it to BOTH `serve-tls-h1` (rejecting `Content-Length > max-body-bytes` with HTTP `413` pre-body instead of hardcoding `1 MiB`) and `h2/acr-h2-serve-transport-opts` (enforcing `max-body-bytes` pre-buffer via `RST_STREAM(CANCEL)` instead of defaulting to `16 MiB`!),
     - synchronous `TlsAccH2Active spid reply` handoff (mirroring `TlsAccH1Active`): if the acceptor is already stopping (`tls-shutdown-drain`), it replies `nil` so the late ALPN `"h2"` handshake closes cleanly (`acr-tls-close-notify` + `acr-tcp-close`) without ever entering H2!
     - additive `tls-web-server-stop-deadline(srv, dl-ns) -> bool` passing `dl-ns` in `TlsAccStop`: on stop, sends `H2SrvStopConn` to every tracked `'h2` coordinator PID and waits for ALL tracked `'h1`, `'hs`, and `'h2` actors until `dl-ns`, force-closing any remaining `'h1` FDs on expiry. Returns `t` **ONLY** if every `'h1`/`'hs` exited cleanly AND every `'h2` coordinator exited with confirmed `'stopped` (NOT `'timeout` or forced kill!) before `dl-ns`!
   - **Honest H2 Transport-Owner Close Semantics (`lib/acr_h2.aln`, ~20 LOC targeted edit at lines 868 & 1213, staying at `1,994 <= 2,000` LOC, zero export changes)**:
     - Live `H2WDone` does NOT report whether `GOAWAY` flushed or whether the separate TLS transport actor (`lib/acr_grpc_tls.aln:254`) closed the socket, and killing only the H2 writer leaves the TLS transport actor's socket open!
     - On `H2WGoAwayAndClose`, `acr_h2.aln` records BOTH `flush-ok` (from `writer-flush` returning `ok`, which flushes the queued wire buffer -- i.e. `GOAWAY` plus already-encoded wire frames -- **NOT** flow-controlled peer-stalled response `DATA` streams, which are aborted on transport close rather than guaranteed delivered!) AND `close-ok` (from `transport-close` returning `bool`, which for `H2ActorTransport` awaits `(H2TrCloseRes from res)` from `acr_grpc_tls`'s TLS writer actor and sends `H2TrClose` to the TLS reader actor!) and sends `(H2WCloseResult (and flush-ok close-ok))` to `reply-to`.
     - On `H2SrvStopConn`, the H2 coordinator awaits `(H2WCloseResult ok)` up to `3500 ms`: ONLY when `ok == t` does it exit `'stopped` (confirmed `GOAWAY` wire-buffer flush + confirmed TLS transport socket close, explicitly NOT promising delivery of flow-controlled peer-stalled response `DATA` streams!). If the wait times out or `ok == nil`, the coordinator kills the H2 writer, directly invokes `transport-close` on `H2Transport` (signalling `H2TrClose` to the TLS transport writer/reader actors, killing them if unconfirmed), and exits `'timeout` (signalling `tls_split.aln` -> `ShutdownDeadlineExpired`!).
   - **Honest QUIC/H3 Bounded-Wait Stop under Zero-Crypto-Edit (`lib/acr_h3.aln` + `lib/web/h3_server.aln`, additive ~30 LOC each)**:
     - Live `lib/acr_quic.aln:1909` (`quic-listener-close`) waits up to **60 s** for `QRBool` and `lib/acr_quic.aln` is untouched under §1.2's zero-crypto-edit boundary!
     - Additive `H3StopDeadline(reply, rtag, dl-ns)`, `acr-h3-stop-deadline(s, dl-ns) -> bool`, and `h3-server-stop-deadline(s, dl-ns) -> bool` bound `conn-drain`, `await-stops`, and `gate-call` to `remaining(dl-ns)`, AND execute `q/quic-listener-close` inside a **spawned bounded-wait helper actor** monitored up to `remaining(dl-ns)`:
       - If the helper confirms `ok == t` before `dl-ns`, `h3-server-stop-deadline` returns `t` (`ShutdownGraceful`-eligible, with `listenersActive = false`).
       - If `remaining(dl-ns)` expires while `quic-listener-close` is still waiting, `acr-h3-stop-deadline` kills the stalled wait helper + H3 acceptor/gate actors (and kills the QUIC endpoint actor cleanly **ONLY** if owned; because `acr_quic` owns the internal QUIC listener under §1.2's zero-crypto-edit boundary, killing the wait helper bounds the caller's wait, NOT an unowned QUIC endpoint's lifetime!) and returns `nil`. The caller then returns **`ShutdownDeadlineExpired`** (`callerReturned = true`, while `listenersActive` may remain `true` as the QUIC listener unwinds or until OS process exit reclaims the UDP socket -- NEVER falsely claiming `ShutdownGraceful` or `listenersActive = false` on that timeout path!).
4. **Declared `app_unified.aln` & `prod.aln` Helpers & Opt-In Unified Boot Example (`lib/mvc/app_unified.aln`, `lib/mvc/prod.aln`)**:
   - Explicitly exported helpers in `lib/mvc/app_unified.aln`:
     - `MvcTransportCfg` & `mvc-transport-unified ((ucfg unified/UnifiedServerCfg) (mopts unified/UnifiedMvcOpts) (drain-grace-ms i64) (trigger trc/MvcShutdownTrigger)) -> MvcTransportCfg`,
     - `MvcUnifiedHandle`, `mvc-serve-unified` (5-arg signature: `app-cfg tcfg routes action jobs`), `mvc-serve-unified-signals` (6-arg signature adding `enable-os-signals bool`), `mvc-serve-unified-wrapped`, `mvc-unified-port`, `mvc-unified-origin`, `mvc-unified-h3-pub`, `mvc-unified-repo`, `mvc-unified-broker`, `mvc-unified-runtime`, `mvc-unified-stopped-p`, `mvc-unified-drain-stop`, `mvc-unified-await-stop`.
   - Declarative Wave 6.5 composition in `lib/mvc/prod.aln`:
     - `MvcProdCfg`, `mvc-prod-default-cfg`, `mvc-prod-route-docs`, `MvcProdStorage`, `MvcProdMail`, `MvcProdHandle`, `mvc-serve-prod`, `mvc-serve-prod-ext`, `mvc-prod-drain-stop`, `mvc-prod-await-stop`, `mvc-prod-start-mail-jobs`.

```lisp
;; Production TLS 1.3 (ALPN h2 + http/1.1) example with mvc.prod:
;; - Unwraps fallible proxy/trusted-proxy-cfg-build AND defroutes Result cleanly!
;; - Uses explicit public bind "0.0.0.0", matching :port in canonical https:// origin,
;;   exact ingress CIDR (NEVER trusted-proxy-private-cfg over all of RFC1918!),
;;   OS SIGTERM/SIGINT cooperative drain, and withholds public H3 Alt-Svc in v1.
(def start-prod-board ((cert-der str) (priv-key str) (ingress-cidr str) (metrics-token str))
  -> (res/Result prod/MvcProdHandle str) (!io !actors !try !fs-ro !fs)
  (match (proxy/trusted-proxy-cfg-build (list ingress-cidr) 1)
    ((res/Err e) (res/Err e))
    ((res/Ok tproxy)
     (match (app-routes)
       ((res/Err e) (res/Err (wt/web-err-msg e)))
       ((res/Ok routes)
        (let* ((app-cfg (app/make-mvcappcfg
                          8443 "https://board.example.com:8443" "./data/board"
                          (mig/DurableTier2Sync) (app/mvc-app-secret-env "ALIEN_MVC_SECRET")
                          nil "board-v1" nil 2 2
                          (list (m-create-posts)) (list (post-table-meta))
                          nil nil nil tproxy nil nil t))
               (ucfg (unified/unified-mvc-tls-cfg "0.0.0.0" 8443 cert-der priv-key))
               (mopts (unified/unified-mvc-default-opts))
               (tcfg (appu/mvc-transport-unified ucfg mopts 15000 (trc/ShutdownNone)))
               (tel  (tc/telemetry-default-cfg "board" (tc/MetricsAuthBearer metrics-token)))
               (pcfg (prod/mvc-prod-default-cfg app-cfg tcfg tel
                       (prod/mvc-prod-route-docs (app-routes-table)) tproxy)))
          (prod/mvc-serve-prod pcfg routes app-routes-dispatch app/mvc-no-jobs)))))))
```

### 2.4 True Single-Owner Bounded Drain & Honest Two-Phase Timing Contract

Eliminating the double `drain-begin-and-wait` call establishes ONE lifecycle owner and ONE explicit two-phase timing contract with a single shared monotonic Phase B deadline `shutdown-dl` (modeled faithfully in Lean W6-M6):

- **Phase A -- Handler Admission Drain (`<= drain-grace-ms`)**:
  - `mvc-unified-drain-stop(h, drain-grace-ms)` records `t0 = now-ns`, computes `drain-dl = t0 + drain-grace-ms * 1e6`, and invokes `proxy/drain-begin-and-wait(dc, drain-grace-ms)` **exactly once**.
  - **Stream cutoff (Admission = HTTP `503`)**: once draining begins, every newly arriving H1/H2/H3 request reaching `unified-dispatch-req` immediately receives `proxy/drain-503-resp` (`503 Service Unavailable`; `Connection: close` on H1, stripped on H2/H3 per RFC 9113/9114; `X-Content-Type-Options: nosniff` is applied by response security headers where applicable, NOT claimed on raw `drain-503-resp`). Already-admitted handlers run to completion up to `drain-grace-ms`.
  - *Honest transport boundary note*: `DrainCoord` releases admission when the MVC handler returns -- BEFORE an H2 pooled worker queues `H2WSendResp` onto the H2 writer or H1/H2 finishes flushing response bytes to the wire. Consequently, Phase B's `H2SrvStopConn` / `GOAWAY` + socket close can race ahead of a just-returned H2 worker whose `H2WSendResp` has not yet reached the H2 writer, or abort a flow-controlled peer-stalled DATA stream. Phase B guarantees bounded shutdown, `GOAWAY` wire-buffer flush, and confirmed transport close (via `tls_split` + `acr_h2`'s `H2WCloseResult` flush+`H2TrCloseRes` wait and deadline-aware `h3-server-stop-deadline`) -- it explicitly does NOT guarantee lossless wire delivery of responses that had not yet queued at the transport writer when Phase B started (lossless post-write drain release awaits transport-level write-completion hooks in a future revision)!
  - *Request-path contention note*: Unified mode performs one `drain-enter-req-meta` admission call and one sharded `UnifiedNonceIssuer` RPC per request (amortizing central `GateCmd` traffic to `1 GateCmd RPC / 4,096 requests` per shard at steady state; unused shard tails are burned cleanly on shutdown).
- **Phase B -- Single Shared Monotonic `shutdown-dl` Teardown (`T_teardown <= 28.0 s`)**:
  - **Stream cutoff (Transport = Protocol-Level Refusal / Close)**: Phase B computes ONE absolute monotonic deadline `shutdown-dl = phase-b-start-ns + MVC-TEARDOWN-BUDGET-MS * 1e6` (`28.0 s`) and clips EVERY step (and every cooperative wait / kill wait within a step) to `min(step-cap, remaining(shutdown-dl))`. Multi-actor steps (Steps 2, 3, and 6) run their cooperative waits and fallback `sup/exit-actor 'kill` waits **concurrently** under one shared step deadline rather than sequentially, and `MvcRepo` stops BEFORE the `revoke` bridge (preserving live `app.aln:1192`: "Keep the revoke bridge available during Writer shutdown"!):
    1. **Listeners stop (`unified-server-stop-after-drain(uh, min(now + 6.5s, shutdown-dl))`, `<= 6.5 s`)**: stops accepting new TCP/UDP connections immediately; `tls_split` rejects late `TlsAccH1Active`/`TlsAccH2Active` handoffs (`close_notify` + close), sends `H2SrvStopConn` -> `H2WGoAwayAndClose` -> `H2WCloseResult(flush-ok && close-ok)` (`<= 3.5 s`, confirming GOAWAY wire-buffer flush via `writer-flush` AND `acr_grpc_tls` `H2TrCloseRes` socket close -- flow-controlled peer-stalled response DATA streams are aborted on transport close rather than guaranteed delivered; on stall kills H2 writer and invokes direct `transport-close` + exits `'timeout`), drains `'h1`/`'hs`/`'h2` actors; concurrently, `h3-server-stop-deadline` sends `H3Goaway`, drains streams, runs live `acr_quic`'s 60 s `quic-listener-close` inside a spawned bounded-wait helper clipped to `remaining(step-dl)`, and stops the H3 gate. On expiry: force-closes remaining H1 FDs, kills stalled H2/TLS/H3-gate/wait-helper actors (killing the QUIC endpoint actor cleanly ONLY if owned; an unowned stalled QUIC listener unwinds until OS process exit reclaims the socket), and marks the listener step unconfirmed (`nil`).
    2. **`drain-trigger` watcher + `maintenance` (`<= 2.0 s`)**: signalled concurrently; `1.0 s` shared cooperative wait + concurrent `exit-actor 'kill` on any survivor + `1.0 s` shared kill wait, clipped to `min(2.0 s, remaining)`.
    3. **`telemetry` actor (`TelemetryIngest` + `TelemetryCtl`) + single background stats poller (`<= 2.0 s`)**: signalled concurrently via the independent 2-slot stop-control channel / linked `acr-exit` supervisor stop path; `1.0 s` shared cooperative wait + concurrent `exit-actor 'kill` on any survivor + `1.0 s` shared kill wait, clipped to `min(2.0 s, remaining)`.
    4. **`jobs` supervisor (`stop-jobs`, `<= 6.0 s`)**: `5.0 s` cooperative supervisor shutdown + `1.0 s` kill wait, clipped to `min(6.0 s, remaining)`.
    5. **`MvcRepo` + `DiskDb` flush/close (`mdl/mvc-repo-stop-deadline(repo, min(now + 7.0s, shutdown-dl))`, `<= 7.0 s`, BEFORE `revoke` bridge)**: preserves live `app.aln:1192` ("Keep the revoke bridge available during Writer shutdown"); live `model.aln:1089-1104` waits up to `5.0 s` for Writer WAL/DB close + `2.0 s` for readers/watermark/lease actors, both clipped to `min(7.0 s, remaining)`.
    6. **`StreamBroker` + `revoke` bridge + `GateCmd` (`<= 2.5 s`)**: signalled concurrently AFTER `MvcRepo` stops; `1.5 s` shared cooperative wait + concurrent `exit-actor 'kill` on any survivor + `1.0 s` shared kill wait, clipped to `min(2.5 s, remaining)`.
    7. **`DrainCoord` stop (`proxy/drain-coord-stop-deadline(dc, min(now + 2.0s, shutdown-dl))`, `<= 2.0 s`)**: explicitly budgeted inside Phase B's shared `shutdown-dl` (replacing live `drain-coord-stop`'s unclipped 5 s wait with `1.0 s` cooperative `DrainStop` reply wait + `1.0 s` kill wait on timeout, clipped to `min(2.0 s, remaining)`).
  - **Exact Worst-Case Bound**: `6.5 + 2.0 + 2.0 + 6.0 + 7.0 + 2.5 + 2.0 = 28.0 s` -> total shutdown terminates within **`<= drain-grace-ms + T_teardown` (`T_teardown <= 28.0 s`)**!
  - **Explicit Termination Outcomes (Modeled in Lean W6-M6)**:
    - **`ShutdownGraceful` (`listenersActive = false`, `callerReturned = true`)**: returned **ONLY** when Phase A drained all in-flight handlers before `drain-dl` AND EVERY Phase B step reported confirmed completion before `shutdown-dl` (every H1/HS/H2 actor exited cleanly with H2 `H2WCloseResult == t` confirming GOAWAY wire-buffer flush + `acr_grpc_tls` `H2TrCloseRes` socket close -- explicitly NOT guaranteeing delivery of flow-controlled peer-stalled response DATA streams, which are aborted on transport close -- H3 `h3-server-stop-deadline == t` confirming `quic-listener-close` owner ack, `MvcRepo` closed cleanly before `revoke` stopped, and `DrainCoord` confirmed stop).
    - **`ShutdownDeadlineExpired` (`callerReturned = true`; `listenersActive` may still be `true` while OS process exit / an unowned QUIC listener unwinds!)**: returned whenever Phase A expired OR ANY Phase B step hit its sub-cap / `shutdown-dl` OR returned an unconfirmed transport close (unconfirmed H2 GOAWAY wire-buffer flush / TLS transport close, `acr_quic` listener close exceeding remaining budget where `acr-h3-stop-deadline` kills the QUIC endpoint actor cleanly ONLY if owned and otherwise lets OS process exit reclaim the socket, or any forced FD close / actor kill), still guaranteeing bounded caller return within `<= drain-grace-ms + 28.0 s` (concurrent drain callers are serialized idempotently by `DrainCoord`).
- **`ShutdownFlagFile` Sentinel Hardening (zero `src/` edits)**:
  - Must reside in a trusted, non-world-writable directory owned by the app UID.
  - On boot, either unlinks any pre-existing sentinel file or records `boot-mtime` so a stale sentinel left from a previous crash NEVER triggers an immediate drain on boot!
  - Watcher sends an asynchronous one-shot shutdown request to the lifecycle owner actor (never synchronously tearing down a supervisor tree that owns the watcher itself) and exits cleanly on stop or watcher error.
  - Wave 6.5 wires `acr-signal-arm` and cooperative `acr-signal-wait` directly into `mvc.app_unified` (`mvc-serve-unified-signals`, `mvc-unified-await-stop`) and `mvc.prod` (`enable-os-signals = t` by default), cleanly coexisting with `ShutdownFlagFile` and stopping both watchers concurrently under Phase B's shared `2.0 s` watcher step budget. Late `mvc-unified-drain-stop` and `mvc-unified-await-stop` callers always receive the preserved terminal `ShutdownOutcome` (`ShutdownGraceful` vs `ShutdownDeadlineExpired`).

### 2.5 CIDR-Validated Trusted-Proxy Client IP Extraction

- `mvc.app_unified` (and `mvc.app`) delegate client attribution to `web.proxy/proxy-extract-client(req, trusted-cfg)`.
- `TrustedProxyCfg` defaults to `(proxy/trusted-proxy-empty-cfg)` (zero trusted proxies).
- Operators MUST configure **exact ingress proxy CIDRs** (NEVER `trusted-proxy-private-cfg` across all of RFC1918 in a shared VPC) and configure ingress proxies to **strip and regenerate** `Forwarded` / `X-Forwarded-*` headers.
- Note on live `proxy.aln`: `proxy-extract-client` can honor `X-Forwarded-Proto`/`X-Forwarded-Host` from a trusted peer even without `X-Forwarded-For`; AlienMVC **NEVER** uses forwarded headers to establish cookie `Secure`, CSRF origin, or `/mvc/_dev` / admin trust!
- **Verified kernel peer-IP provenance (Wave 6.5)**: `web.server` (plain H1) and `web.tls_split` (TLS 1.3 H1 and H2) now call `acr_net/acr-tcp-peer-addr` once per accepted TCP connection (zero per-request syscall overhead) and populate `WebReq.peer-addr` with the kernel-verified `"<ip>:<port>"` / `"[<ipv6>]:<port>"` / `"[::ffff:<ipv4>]:<port>"` literal (falling back to `""` on `nil`). `web.h3_server` leaves `WebReq.peer-addr = ""` fail-closed because `acr_h3/H3Request` does not yet expose the QUIC remote socket address. When `peer-addr == ""`, `proxy-extract-client` ignores ALL forwarded headers fail-closed, and rate limiting falls back to `bearer:<sub>` / `uid:<id>` / `"anonymous"`.

---

## 3. Battery 2: Bounded Observability & Hardened Dev Inspector

### 3.1 Architecture, Acyclic Dependencies & Strict Purity Split

```text
+-------------------------------------------------------------------------+
| Pure Core: lib/mvc/telemetry_core.aln (--caps none --strict-types)  |
|  * Imports ONLY: result, cidr, web.types, web.otel,         |
|    web.html, mvc.core (ZERO web.proxy, ZERO mvc.model,  |
|    ZERO mvc.app!)                                                   |
|  * Pre-otel HTTP method normalization (9 RFC verbs + "__other__")       |
|    and status_class normalization ("1xx".."5xx" + "__other__")          |
|  * Plain numeric ReaderTotals + MigrationSnap + MailPreviewItem         |
|  * telemetry-cfg-validate receives plain bools (origin-loopback-http-p, |
|    trusted-proxy-empty-p, tls-or-mgmt-listener-p, has-transport-peer-p) |
|  * Strict <= 2,311 series across 15 metric families                     |
|  * Pure Prometheus 0.0.4 renderer & SafeHtml /mvc/_dev renderer         |
+------------------------------------+------------------------------------+
                                     | immutable TelemetryState snapshots
+------------------------------------v------------------------------------+
| Thin ACR Shell: lib/mvc/telemetry.aln (--acr --strict-types)        |
|  * ZERO import of mvc.app! Takes (repo mdl/MvcRepo) and             |
|    (broker (? stream/StreamBroker)) directly (acyclic module graph!)    |
|  * Per-worker 64 KiB producer-ring byte cap (dropping locally BEFORE    |
|    flush) + credit-bounded TelemetryIngest + separate O(1) TelemetryCtl |
|    lane (max-concurrent-scrapes = 4 -> 503 on excess; requires runtime  |
|    precondition ALIEN_ACR_MAX_MBOX >= 64; TelemetryStop routed via      |
|    dedicated 2-slot stop-control channel / linked acr-exit stop path)!  |
|  * Single bounded background stats poller refreshes ReaderTotals and    |
|    StreamBroker counts asynchronously into cached TelemetryState;       |
|    /metrics scrapes serve the cached snapshot immediately in the HTTP   |
|    worker with ZERO scrape-time repo/broker RPCs!                       |
+-------------------------------------------------------------------------+
```

### 3.2 Strictly Bounded-Cardinality Metrics Catalog (15 Families, `<= 2,311` Series)

**Card-OOM & Metric-Blinding Defense Invariant**:
1. Untrusted request data (raw URLs, query strings, user IDs, arbitrary headers) MUST NEVER become Prometheus label values.
2. **Pre-`otel` Method & Status Normalization**: live `web.otel/otel-record-req` only normalizes methods *after* all 2,048 series slots fill up. `telemetry-record-http` therefore normalizes `method` to `{GET, HEAD, POST, PUT, DELETE, PATCH, OPTIONS, CONNECT, TRACE, "__other__"}` and `status_class` to `{"1xx", "2xx", "3xx", "4xx", "5xx", "__other__"}` **BEFORE** calling `otel-record-req`, preventing random-method floods from evicting real routes into `"__overflow__"`.
3. `lib/mvc/router.aln` is extended additively to retain `(docs (vec core/RouteDoc))` on `MvcRoutes`, giving `app.aln` O(1) lookup from matched `route-id` to compiled `RouteDoc.pattern` (unmatched routes map strictly to `"__unmatched__"`).

- **1:**
  - **Metric Name:** `http_requests_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `method` (10), `route` (`RouteDoc.pattern` / `"__unmatched__"`), `status_class` (6)
  - **Max Series:** **2,108** (`<= 2,048` + `10 x 6` overflow)
  - **Collection Mechanism:** Auto-collected in `app.aln` / `app_unified.aln`
- **2:**
  - **Metric Name:** `http_request_duration_seconds`
  - **Type:** `histogram`
  - **Closed Label Domain:** `le` (14 fixed non-cumulative buckets in `otel.aln` rendered cumulatively + `_sum` + `_count`)
  - **Max Series:** **16**
  - **Collection Mechanism:** Auto-collected in `app.aln` / `app_unified.aln`
- **3:**
  - **Metric Name:** `http_active_connections`
  - **Type:** `gauge`
  - **Closed Label Domain:** *(none)*
  - **Max Series:** **1**
  - **Collection Mechanism:** Auto-collected via `web.otel` gauge
- **4:**
  - **Metric Name:** `mvc_security_rejections_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `reason` ∈ 6 closed variants
  - **Max Series:** **6**
  - **Collection Mechanism:** Auto-collected at `app.aln` / `controller.aln` gates
- **5:**
  - **Metric Name:** `mvc_repo_ops_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `kind` ∈ `{read, write, write_conflict, write_fenced, timeout}`
  - **Max Series:** **5**
  - **Collection Mechanism:** Hooked / caller-emitted via `telemetry-emit-repo!`
- **6:**
  - **Metric Name:** `mvc_repo_reader_lease_hits_total`
  - **Type:** `counter`
  - **Closed Label Domain:** *(none; summed across readers)*
  - **Max Series:** **1**
  - **Collection Mechanism:** Refreshed asynchronously by single background stats poller (`mdl/repo-reader-stats`)
- **7:**
  - **Metric Name:** `mvc_repo_reader_lease_refreshes_total`
  - **Type:** `counter`
  - **Closed Label Domain:** *(none)*
  - **Max Series:** **1**
  - **Collection Mechanism:** Refreshed asynchronously by single background stats poller (`mdl/repo-reader-stats`)
- **8:**
  - **Metric Name:** `mvc_repo_reader_deltas_total`
  - **Type:** `counter`
  - **Closed Label Domain:** *(none)*
  - **Max Series:** **1**
  - **Collection Mechanism:** Refreshed asynchronously by single background stats poller (`mdl/repo-reader-stats`)
- **9:**
  - **Metric Name:** `mvc_repo_reader_full_snaps_total`
  - **Type:** `counter`
  - **Closed Label Domain:** *(none)*
  - **Max Series:** **1**
  - **Collection Mechanism:** Refreshed asynchronously by single background stats poller (`mdl/repo-reader-stats`)
- **10:**
  - **Metric Name:** `mvc_repo_revoke_barriers_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `outcome` ∈ `{ok, degraded}`
  - **Max Series:** **2**
  - **Collection Mechanism:** Hooked / caller-emitted via `telemetry-emit-revoke!` + `mdl/repo-revoke-watermark`
- **11:**
  - **Metric Name:** `mvc_job_queue_depth`
  - **Type:** `gauge`
  - **Closed Label Domain:** `queue` (`<= 32` registered + `"__other__"`)
  - **Max Series:** **33**
  - **Collection Mechanism:** Hooked / poller via `telemetry-set-job-depth!`
- **12:**
  - **Metric Name:** `mvc_job_runs_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `queue` (`<= 33`), `outcome` ∈ `{ok, retry, dlq}`
  - **Max Series:** **99**
  - **Collection Mechanism:** Hooked / caller-emitted from `mvc.job` worker
- **13:**
  - **Metric Name:** `mvc_job_dlq_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `queue` (`<= 33`)
  - **Max Series:** **33**
  - **Collection Mechanism:** Hooked / caller-emitted from `mvc.job` worker
- **14:**
  - **Metric Name:** `mvc_stream_active_subscribers`
  - **Type:** `gauge`
  - **Closed Label Domain:** *(none; unwrapped `stream/stream-broker-info` -> `streaminfo-total-subs`)*
  - **Max Series:** **1**
  - **Collection Mechanism:** Refreshed asynchronously by single background stats poller (when enabled)
- **15:**
  - **Metric Name:** `mvc_stream_events_total`
  - **Type:** `counter`
  - **Closed Label Domain:** `kind` ∈ `{publish, resync, revoke}`
  - **Max Series:** **3**
  - **Collection Mechanism:** Hooked / caller-emitted from stream publisher/revoke bridge
- **Global upper bound (15 families):**
  - **Max Series:** **`<= 2,311` series**
  - **Collection Mechanism:** **Proven in Lean W6-M3**

### 3.3 Data Structures, Bounded Ingestion, Non-Blocking Scrape & W3C Trace Contract

```lisp
;; Pure plain-data reader totals (--caps none, zero mvc.model import).
(struct ReaderTotals
  (lease-hits i64)
  (lease-refreshes i64)
  (deltas i64)
  (full-snaps i64))

;; Authentication gate for GET/HEAD /metrics (unified on cidr/Cidr; fail-closed by default).
(data MetricsAuthCfg
  (MetricsAuthDisabled)                                    ;; dev-mode ONLY; production rejects at boot (not mounted)
  (MetricsAuthBearer (token str))                          ;; >= 32 B; ct-eq verified; LIVE-TCP SUPPORTED MODE
  (MetricsAuthCidrs (cidrs (list cidr/Cidr)))              ;; requires verified non-empty peer-addr
  (MetricsAuthBoth (token str) (cidrs (list cidr/Cidr)))   ;; Bearer AND CIDR; requires verified peer-addr
  (MetricsAuthLoopbackOnly))                               ;; strictly raw loopback peer-addr

(struct TelemetryCfg
  (service-name str)
  (trace-seed str)
  (metrics-path str)                    ;; default "/metrics"
  (metrics-auth MetricsAuthCfg)
  (metrics-allowed-hosts (list str))    ;; optional extra Host allowlist for IP-based scrapers
  (emit-response-traceparent bool)      ;; default nil (NEVER reflect untrusted tracestate!)
  (dev-mode bool)                       ;; default nil; dev routes OMITTED when nil
  (registered-queues (list str))        ;; capped at 32; unknown queues map to "__other__"
  (trace-ring-cap i64)                  ;; default 128, clamped 0..512 (<= 256 B per trace entry)
  (max-pending-events i64)              ;; global in-flight batch event credit cap (default 4096)
  (max-pending-bytes i64)               ;; global in-flight batch byte cap (default 1048576 = 1 MiB)
  (producer-ring-max-bytes i64)         ;; per-worker local ring byte cap (PRODUCER-RING-MAX-BYTES = 65536 = 64 KiB)
  (producer-batch-cap i64)              ;; per-flush batch cap (default 64 events / 16 KiB)
  (max-concurrent-scrapes i64)          ;; bounded scrape concurrency gate (default 4; excess -> 503 Retry-After: 1)
  (stats-poll-interval-ms i64))         ;; background poller cadence (default 1000, clamped 250..60000)
```

**Key operational & security guarantees:**
1. **Live-TCP `/metrics` Auth & Transport Serving Boundary (Honest Fail-Closed Boot Validation)**:
   - Pure validator signature (keeping `telemetry_core.aln` strictly `--caps none` with zero `web.proxy` import):
     `telemetry-cfg-validate ((cfg TelemetryCfg) (has-transport-peer-p bool) (origin-loopback-http-p bool) (trusted-proxy-empty-p bool) (tls-or-mgmt-listener-p bool)) -> (res/Result bool str)`
   - **TLS or Dedicated Management Listener for Bearer Credentials**: `MetricsAuthBearer` is the live-TCP authentication mode and REQUIRES `tls-or-mgmt-listener-p == t` (either TLS 1.3 via unified mode / TLS-terminating ingress OR a dedicated private/loopback management listener -- rejecting cleartext public-HTTP bearer metrics at boot!).
   - **Verified Transport Provenance for CIDR & Loopback Modes (Live in Wave 6.5)**: `web.server` (H1) and `web.tls_split` (TLS H1/H2) populate `WebReq.peer-addr` directly from `acr_net/acr-tcp-peer-addr`, so `mvc.prod` passes `has-transport-peer-p = t` for TCP/TLS listeners and unlocks `MetricsAuthLoopbackOnly`, `MetricsAuthCidrs`, and `MetricsAuthBoth` over real live connections (checking `cidr/cidr-contains-ip?` against both raw `addr` and `(cidr/ip-unwrap-mapped addr)` and NEVER trusting forwarded headers). Whenever `has-transport-peer-p == nil` (such as H3-only listeners without QUIC peer addresses), `telemetry-cfg-validate` continues to reject CIDR/loopback modes fail-closed at boot.
   - `MetricsAuthDisabled` is rejected at boot unless `dev-mode == t`; in production, omitting `:telemetry` or disabling metrics means `/metrics` is NOT mounted (`404`).
   - Duplicate `Authorization` headers are rejected fail-closed (`401`).
   - `/metrics` and `/mvc/_dev*` are **exempted from app `bearer-path-p`** in `admit-request` (so app JWT scopes never hijack `/metrics`), restricted strictly to `GET`/`HEAD` (`405 Allow: GET, HEAD`; `POST` allowed only on `/mvc/_dev/auth`), and `/metrics` checks `preflight` Host against `runtime-host` OR explicit `metrics-allowed-hosts` (so scrapers connecting by IP with an allowlisted Host work without weakening app routes).
2. **Per-Worker `64 KiB` Producer-Ring Byte Cap, Credit-Bounded Ingestion & `O(1)` Control-Lane Separation**:
   - **Strict producer + in-flight RAM accounting**: every telemetry event is capped at `<= 256 B` (closed normalized method/status, compiled `RouteDoc.pattern`, fixed-width trace/span IDs). Each worker buffers events in a local ring strictly capped at **`PRODUCER-RING-MAX-BYTES = 65536` (`64 KiB`)** (dropping excess events locally **BEFORE** any flush attempt and incrementing `dropped-events`!). Across `W` workers, total producer RAM is therefore strictly **`O(W * 64 KiB)`** even if `TelemetryIngest` stalls indefinitely!
   - **Credit-/ring-bounded admission invariant**: producer rings flush a batch (`<= 64` events / `<= 16 KiB`) to `TelemetryIngest` ONLY when they hold an explicit in-flight batch credit (at most `max-inflight-batches = 64`, totaling `<= max-pending-bytes = 1 MiB` and `<= max-pending-events = 4096`, strictly below ACR's mailbox ceiling; credits replenish ONLY when `TelemetryIngest` finishes a batch). Under severe producer flood or a stalled `TelemetryIngest`, producers never queue extra messages into `TelemetryIngest`'s mailbox -- they drop locally at the `64 KiB` ring cap (and wrap sends in `xa-try` so telemetry failure never crashes a request worker).
   - **Separated `O(1)` control lane (`TelemetryCtl`), minimum mailbox precondition (`ALIEN_ACR_MAX_MBOX >= 64`) & independent stop path**: telemetry ingestion (`TelemetryIngest`) is physically separated from control traffic (`TelemetryCtl` for `Scrape` and `Stop`). HTTP workers acquire a bounded scrape concurrency gate (**`max-concurrent-scrapes = 4`**) BEFORE querying `TelemetryCtl`; excess concurrent scrapes immediately receive **`503 Service Unavailable` with `Retry-After: 1`** without ever entering `TelemetryCtl`'s mailbox! Because ACR permits small overrides such as `ALIEN_ACR_MAX_MBOX=1`, Wave 6 explicitly documents and checks **`ALIEN_ACR_MAX_MBOX >= 64`** as a minimum supported runtime precondition (rejecting sub-64 caps at boot), **AND** routes `TelemetryStop` independently of the scrape mailbox via a **linked supervisor `acr-exit` stop signal or a dedicated 2-slot stop-control channel** (polled with priority on every loop turn), guaranteeing that even under concurrent scrape bursts `TelemetryStop` can NEVER be blocked or dropped by queued scrapes!
   - **Single bounded background stats poller (ZERO scrape-time downstream RPCs)**: live `mdl/repo-reader-stats` waits up to `2 s` *per reader* and `stream/stream-broker-info` waits up to `5 s`, so synchronous scrape-time RPCs cannot enforce a `250 ms` ceiling! Instead, ONE background poller actor (owned by `telemetry.aln`, stopped in Phase B `<= 2.0 s`) polls `repo-reader-stats` and `stream-broker-info` at `stats-poll-interval-ms` (`1000 ms` default) and publishes an immutable `ReaderTotals` + `StreamBroker` update with `stats-updated-unix` into the cached `TelemetryState` snapshot held by `TelemetryCtl`. On `/metrics` scrape (only AFTER auth succeeds and the `<= 4` scrape concurrency gate admits it!), `TelemetryCtl` returns the cached immutable `TelemetryState` immediately (zero downstream RPCs on the scrape path), and the **HTTP worker actor** renders the Prometheus text or `SafeHtml` body!
3. **W3C Trace Propagation (Exact Live `web.otel` Signatures, Zero `tracestate` Reflection)**:
   - Uses ONLY the pure `web.otel` primitives directly: `otel/otel-parse-traceparent(hdr) -> (res/Result otel/TraceContext str)` and `otel/otel-new-span-id(seed, seq) -> str` (2 arguments). Wave 6 explicitly does **NOT** delegate to `otel/otel-middleware` because live `otel-middleware` unconditionally emits `traceparent` and reflects valid inbound `tracestate`!
   - Split cleanly into `telemetry-extract-trace(req, seed, seq) -> otel/TraceContext` (inbound request setup) and `telemetry-decorate-resp(cfg, ctx, resp) -> wt/WebResp` (outbound response decoration).
   - **Never reflect untrusted `tracestate` onto responses** (prevents leaking upstream vendor state), and only emit `traceparent` on responses when `emit-response-traceparent == t` (default `nil`).
4. **Acyclic Signatures in `lib/mvc/telemetry.aln`**:
   - `telemetry-handle-metrics ((h TelemetryHandle) (tproxy proxy/TrustedProxyCfg) (req wt/WebReq)) -> wt/WebResp (!io !actors)` (serves cached snapshot updated by the background poller -- zero scrape-time repo/broker RPCs!)
   - `telemetry-handle-dev ((h TelemetryHandle) (routes (vec core/RouteDoc)) (migs (list MigrationSnap)) (mailbox (? MailPreviewHandle)) (req wt/WebReq)) -> wt/WebResp (!io !actors)`
   - Zero dependency on `mvc.app`!

### 3.4 Hardened `/mvc/_dev` & `/mvc/_dev/mailbox` 6-Layer Security Contract

Wave 6 **eliminates** the insecure `peer-addr == ""` / `dev-loopback-bind-only` fallback. `/mvc/_dev` and `/mvc/_dev/mailbox` enforce ALL six layers:

1. **Completely Omitted When `dev-mode == nil`**: zero dev routes mounted (`404 Not Found`).
2. **Strict Boot-Time Dev Invariants**: `telemetry-cfg-validate` receives plain booleans `origin-loopback-http-p` and `trusted-proxy-empty-p` and refuses `dev-mode == t` unless:
   - `origin-loopback-http-p == t` (`origin` parses as `"http://"` on `127.0.0.1`, `localhost`, or `[::1]`), AND
   - `trusted-proxy-empty-p == t` (`TrustedProxyCfg` is **empty** -- `dev-mode` cannot boot behind any configured reverse proxy!).
3. **Full Forwarding-Header Rejection (`x-forwarded-*` Prefix + Standard Headers) & Honest Silent-Proxy Boundary**:
   - `telemetry-dev-allowed-p` immediately denies (`403`) any request carrying ANY header whose lowercased name starts with `"x-forwarded-"` (full prefix match!) OR equals `"forwarded"`, `"x-real-ip"`, or `"via"`.
   - *Honest serving boundary*: binding to `127.0.0.1` alone does NOT exclude a local reverse proxy that forwards traffic over loopback without injecting any forwarding header! Operators MUST either run `/mvc/_dev` on a dedicated non-proxied local listener OR rely on **Layer 5's per-boot `0600` random dev token + `HttpOnly; SameSite=Strict` cookie** as the cryptographic lock against any unauthenticated proxied caller.
4. **Parsed Loopback Peer Check**: `web.server` and `web.tls_split` populate `WebReq.peer-addr` directly from `acr_net/acr-tcp-peer-addr`, so `(trc/mvc-peer-is-loopback-p req)` verifies the real kernel socket peer (normalized once after stripping `:port` / `[ipv6]:port`; NEVER trusting `Host` or forwarded headers) alongside Layer 5 mandatory per-boot token/cookie authentication! *Honest empty-peer caveat*: when `peer-addr == ""` (for HTTP/3 listeners where `acr_h3` does not yet expose QUIC remote peer addresses, or if `getpeername` fails), `telemetry-dev-allowed-p` cannot verify the loopback IP and relies strictly on loopback-only dev-mode boot validation (Layer 2), forwarding-header rejection (Layer 3), and **mandatory Layer 5 per-boot dev token/cookie authentication** (so `peer-addr == ""` never grants unauthenticated access).
5. **Mandatory Per-Boot Random Dev Token (Atomic `0600` Creation + `HttpOnly; SameSite=Strict` Cookie)**:
   - **Atomic secure token-file creation (NEVER `O_TRUNC` on an existing permissive file!)**: on dev boot, generates a 32-byte CSPRNG hex token, unlinks any stale token file, creates a fresh temp file in `<db-dir>` with `O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW` mode `0600` (failing closed if `EEXIST` or symlink), writes the token, `fd-fdatasync`s, closes, and atomically `sys-rename`s into `<db-dir>/.mvc-dev-token` (or configured `dev-token-path`) so mode `0600` is guaranteed even if a permissive file previously existed!
   - Every `/mvc/_dev*` request MUST present either `X-Mvc-Dev-Token: <token>` OR an `HttpOnly; SameSite=Strict; Path=/mvc/_dev` cookie minted by `POST /mvc/_dev/auth` after constant-time (`crypto/ct-eq`) verification of the token!
   - **`POST /mvc/_dev/auth` vs `admit-request` (`app.aln:548-551`)**: `POST /mvc/_dev/auth` passes the dev token strictly via the `X-Mvc-Dev-Token` header with an **empty body** (so `body-p == nil` never triggers `mvc-pre-verify-session`'s app-session cookie requirement!), AND `admit-request` explicitly exempts `/mvc/_dev/auth` from `mvc-pre-verify-session` as defense-in-depth while **retaining `session-origin-ok-p`** CSRF origin verification!
6. **Allowlisted `SafeHtml` Snapshots Only (Escape != Redaction)**:
   - Strictly `GET`/`HEAD` on `/mvc/_dev` and `/mvc/_dev/mailbox` (`405 Allow: GET, HEAD`), strict CSP (`default-src 'none'; style-src 'unsafe-inline'` or nonce-gated), `Cache-Control: private, no-store`, `X-Content-Type-Options: nosniff`.
   - Allowlisted fields ONLY: omits arbitrary exception strings, stack traces, reset links/tokens, `ALIEN_MVC_SECRET`, HKDF keys, `MetricsAuthBearer` tokens, cookie plaintexts, webhook secrets, S3 credentials, and SMTP passwords.
   - `/mvc/_dev/mailbox` caps preview bytes (`<= 8 KiB` per item, `<= 100` items) and renders email HTML strictly as **escaped source text** inside `SafeHtmlBuilder` text sinks (never rendering untrusted email markup or raw URLs).

---

## 4. Battery 3: Verified Uploads & Transactional Outbox Mailer

### 4.1 Verified Uploads (`lib/mvc/storage_core.aln` & `lib/mvc/storage.aln`)

#### 4.1.1 Honest Bounded Upload Architecture (Two Explicit Entrypoints)

Live `lib/mvc/app.aln:790` (`serve-head`) caps buffered requests at `WEB-DEFAULT-BODY-BYTES` (`1 MiB`), unified transports cap buffered bodies at `WEB-HARD-BODY-BYTES` (`4 MiB`), `web.upload/MultipartStream` retains parsed `MultipartPart.data` strings in RAM until `multipart-stream-finish`, and public `crypto/sha256-chunks` consumes a `(list str)` rather than an incremental hash context. Wave 6 therefore **drops any "zero full-body copy" claim** for `web.upload`-backed uploads and provides two honest, bounded APIs:

1. **Primary MVC Controller API (`storage-upload-webreq!`) over `wt/WebReq` (H1, H2, and H3)**:
   - Works identically across H1, H2, and H3 controllers using bounded RAM up to `policy.max-total-bytes` (default **`1 MiB`** aligned with `WEB-DEFAULT-BODY-BYTES`, configurable up to **`4 MiB`** `WEB-HARD-BODY-BYTES`).
   - **Honest per-protocol body-limit behavior**:
     - **H1 (cleartext `server.aln` & TLS H1 `tls_split.aln:305`)**: passing `UnifiedServerCfg.max-body-bytes` into `tsplit/tls-web-server-start-opts` enforces `Content-Length <= max-body-bytes` **BEFORE reading/buffering** and returns HTTP **`413 Payload Too Large`** (replacing TLS H1's hardcoded `1 MiB`!). Pre-body HTTP `413` applies strictly to H1.
     - **H2 (`acr_h2.aln:1024,1145` via `acr-h2-serve-transport-opts`)**: passing `UnifiedServerCfg.max-body-bytes` into `acr-h2-serve-transport-opts` (replacing the `16 MiB` default!) enforces the cap **pre-buffer by resetting oversized streams with `RST_STREAM(CANCEL)` (code `8`)** on oversized `content-length` headers or overflowing `DATA` frames (NOT returning HTTP `413`!).
     - **H3 (`lib/web/h3_server.aln:316,546`)**: distinguish H3's **accepted-body limit** (`max-body-bytes <= 4 MiB` `WEB-HARD-BODY-BYTES`, checked in `h3_server.aln:316` on the already-buffered request body to return HTTP `413`) from H3's larger **per-connection transport buffering budget** (`conn-budget = 2 * max-body-bytes + 64 KiB` per H3 connection in `h3_server.aln:546`, i.e., up to `8 MiB + 64 KiB` per active H3 connection when `max-body-bytes = 4 MiB`, refusing excess bytes with `H3_EXCESSIVE_LOAD`)!
   - Parses `multipart/form-data` via `web.upload/MultipartStream`, runs magic-byte MIME screening + full-file UTF-8/HTML validation, computes SHA-256 via `crypto/sha256-chunks`, sanitizes display filename via `upload/upload-sanitize-filename(raw, 128)`, and persists atomically.
2. **Opt-In H1 Pre-Body Upload Handoff Hook (`MvcH1UploadHook`, modelled on `app.aln`'s `serve-attach`) + Standalone `storage-stream-upload-fd!`**:
   - For cleartext H1 routes explicitly registered in `MvcWave6Opts.h1-upload-hook` (supporting larger uploads up to `16 MiB` bounded RAM in `MultipartStream`):
     - **Pre-body authentication & CSRF gate**: because live `preflight` + `admit-request` do NOT run the controller's CSRF-token check (only `mvc-pre-verify-session` / origin check), `MvcH1UploadHook` EITHER restricts the route to **bearer-authenticated routes** (verified via `mvc-pre-verify-bearer`) OR, for cookie-session routes, requires an explicit **pre-body `X-CSRF-Token` header verification** against the verified `SessionData`'s CSRF secret **BEFORE** admitting or reading any body bytes!
     - Rejects chunked encoding (`411`/`501`), negative `Content-Length` (`400`), or `Content-Length > policy.max-total-bytes` (`413`) BEFORE reading a byte past the header boundary.
     - **Exact head-read buffer ownership**: when `serve-head` reads request headers and an initial body prefix `head-prefix` into its read buffer (`len(head-prefix) <= content-length`), it hands `(fd, head-prefix, content-length - len(head-prefix))` directly to `storage-stream-upload-fd!`, which feeds `head-prefix` into `MultipartStream` FIRST and then reads **exact `remaining` bytes** from `fd` in `<= 64 KiB` chunks (never dropping or double-reading head bytes, and never over-reading pipelined bytes!).
     - **Concurrency & Aggregate Staged-Disk Quota**: acquires a bounded upload concurrency semaphore (`max-concurrent-uploads`, default `16`), reserves `content-length` against an atomic **aggregate staged-disk quota** (`max-staged-bytes`, default `256 MiB`, released on commit, abort, or orphan sweep so concurrent uploads cannot fill disk!), and runs under `DrainCoord` + one absolute wall deadline (`upload-deadline-ms`), closing `fd` cleanly and unlinking any staged temp files on framing/timeout/cap/part error!
   - *Honest scope note*: H2 and H3 uploads remain bounded buffered up to the `4 MiB` (`WEB-HARD-BODY-BYTES`) accepted-body limit -- with H3 additionally sizing its per-connection transport buffering budget at `2 * max-body-bytes + 64 KiB` (`h3_server.aln:546`, up to `8 MiB + 64 KiB` per H3 connection) -- and true constant-memory streaming uploads/hashing await transport stream-sink and incremental SHA-256 APIs.

#### 4.1.2 Pure Core (`lib/mvc/storage_core.aln`, `--caps none --strict-types`) & Safe Serving Contract

`storage_core.aln` contains **ZERO** actor PIDs and **ZERO** effectful imports:
- Pure `MemStorePure` (`blobs (map str str)`, `total-bytes i64`, `max-total-bytes i64`) lives in `storage_core.aln`; the actor-backed `StorageBackend` ADT (`LocalFsStore`, `S3SigV4Store`, `MemoryStore (max-total-bytes i64) (actor-pid (pid MemStoreCmd))`) lives in `lib/mvc/storage.aln`!
- **Per-Tenant Namespace Grammar, Authorized Reads & Enforced Non-Reuse Generation-Specific Deletion**:
  - `ObjectKey` is keyed by **`(namespace, sha256-hex, gen-id)`** enforcing strict namespace grammar `^[a-z0-9][a-z0-9_-]{0,62}$` (zero `.`, `..`, leading `.`, `/`, `\`, or NUL), 64-char lowercase hex `sha256-hex`, and a strictly monotonic per-tenant generation token `gen-id` matching `^[0-9a-f]{16,32}$` allocated exclusively from an **atomic monotonic per-tenant generation counter in `MvcRepo` (`next-blob-gen`)** (serialized by `MvcRepo`'s single writer actor and persisted across restarts -- NEVER a random ID that could collide!). On `LocalFsStore` the path is `<root>/<namespace>/<sha256[0..2]>/<sha256[2..4]>/<sha256>-<gen-id>` (and identically `<namespace>/<sha256[0..2]>/<sha256[2..4]>/<sha256>-<gen-id>` on S3). Applications MUST scope `namespace` per tenant (e.g. `"t-" + tenant-id`) so keys NEVER leak a cross-tenant deduplication oracle!
  - **Authorized read gate**: every `storage-get!` / download endpoint MUST authorize the caller against an active tenant-owned `MvcRepo` metadata row pointing to that exact `(namespace, sha256-hex, gen-id)` key (never serving a blob solely because a caller guessed a hash!).
  - **100% Enforced Non-Reuse & Race-Free Deletion (Zero Cross-Upload Deletion Hazard!)**: combining the atomic monotonic per-tenant `MvcRepo` counter (`next-blob-gen`) with **`O_CREAT | O_EXCL | O_NOFOLLOW` no-overwrite creation on `LocalFsStore` (NEVER a replacement-capable `sys-rename` onto an existing blob key!)** makes blob-key collision or reuse mathematically impossible! Every upload or re-upload of identical bytes receives a strictly larger `gen-id` and therefore a brand-new, non-overwritable physical path, so unlinking an unreferenced old `(namespace, sha256-hex, old-gen-id)` blob can **NEVER** delete a concurrently uploaded `(namespace, sha256-hex, new-gen-id)` blob. Deletion commits the `MvcRepo` metadata removal/tombstone transaction first (preventing any new read from resolving `old-gen-id`), waits for active reader leases to drain, and then safely calls `storage-delete!` on `(namespace, sha256-hex, old-gen-id)` -- while `storage-get!` still verifies `(equal (crypto/sha256-hex bytes) (objectkey-sha256-hex key))` for full SHA-256 content integrity!
- **Honest Magic-Byte Screening + Full-File UTF-8 Validation (`storage-sniff-mime`)**:
  - Leading-byte magic signatures (`image/png`, `image/jpeg`, `image/gif`, `image/webp`, `application/pdf`, `application/zip`, `application/gzip`, `application/zstd`, `video/mp4`) are framed honestly as **MIME screening**, NOT cryptographic polyglot proof (a PNG/HTML or PDF/ZIP polyglot can match a valid leading magic header).
  - For `text/plain` (only when `allow-plain-text == t` and `"text/plain"` is in `allowed-mimes`): validates `scan/valid-utf8-p` across the **ENTIRE** payload (not only a 512-byte prefix!), rejects NUL and C0 controls (except `\t`, `\n`, `\r`), strips optional UTF-8 BOM (`EF BB BF`) + leading ASCII whitespace, and rejects WHATWG HTML/XML active prefixes (`<html`, `<!doctype`, `<svg`, `<?xml`, `<script`, `<!--`, `<body`, `<head`, `<title`, `<iframe`, `<style`, `<img`, case-insensitive).
  - Client `Content-Type` and filename extension are NEVER trusted.
- **Mandatory Safe Download Serving Contract (`storage-download-resp`)**:
  - Every served user upload MUST emit:
    - `Content-Type: <stored.sniffed-mime>` (never uploaded header),
    - `Content-Disposition: attachment; filename="<strict-ascii-name>"; filename*=UTF-8''<pct-encoded-utf8-name>` -- because live `upload/upload-sanitize-filename(raw, 128)` preserves UTF-8 characters, `storage_core.aln` derives a **strict printable ASCII** fallback (`0x20..0x7E`, stripping `"`, `\`, `;`, `/`, CTL, and replacing any non-ASCII byte with `_`, falling back to `"download"` if empty) for `filename="..."`, and emits RFC 5987 `filename*=UTF-8''...` using `webauth/pct-encode` on the sanitized UTF-8 name whenever non-ASCII characters are present!
    - `X-Content-Type-Options: nosniff`,
    - `Content-Security-Policy: default-src 'none'; sandbox`,
    - `Cache-Control: private, no-store`.
  - Operators serving user-uploaded active formats (e.g. PDF) SHOULD serve downloads from an **isolated cookieless origin**.

#### 4.1.3 Full AWS S3 SigV4 Canonicalization (`storage_core.aln`)

`s3-sigv4-sign-request` constructs one validated, immutable `SignedS3Request` (binding `method`, `authority`, `canonical-uri`, `canonical-query`, `headers`, and `payload-sha256` together so callers CANNOT mismatch signed headers against the emitted HTTP request target!):
1. **Inputs & Date/Scope Binding**: accepts validated `amz-date` (`YYYYMMDDTHHMMSSZ`, 16 chars) and derives `date-stamp = sub(amz-date, 0, 8)` internally (guaranteeing `date-stamp == amz-date[0..8]` by construction!).
2. **S3 Canonical URI (Segment-Wise, No Dot Normalization)**: splits key on `/`, encodes each segment individually with `webauth/pct-encode` (handling `Result str str`, which encodes `/` as `%2F` so it MUST be applied per-segment, never to the whole path!), rejoins with `/`, and preserves segments verbatim without `.` or `..` normalization (matching S3 SigV4 rules rather than generic AWS service path normalization). Supports both `path-style` (`/<bucket>/<key>`) and virtual-hosted (`<bucket>.<endpoint-host>` + `/<key>`, validating DNS-safe non-dotted buckets for virtual-hosted TLS).
3. **Canonical Query String**: encodes every `(k, v)` with `webauth/pct-encode`, sorts lexicographically by `(encoded-k, encoded-v)`, and emits `encoded-k=encoded-v` joined by `&` (preserving duplicate keys and empty values `k=`).
4. **Canonical & Signed Headers**:
   - Rejects caller overrides of signer-owned or framing headers (`host`, `authorization`, `x-amz-date`, `x-amz-content-sha256`, `x-amz-security-token`, `content-length`, `transfer-encoding`).
   - ALWAYS includes and signs `host` (including `:port` whenever non-default for scheme), `x-amz-date`, `x-amz-content-sha256`, and `x-amz-security-token` (whenever `session-token != nil`).
   - Lowercases header names, trims/collapses OWS in values, sorts by header name, and rejects duplicate header names or CR/LF/NUL bytes.
5. **TLS & CA Loading**: uses the shared `load-ca-or-system` helper (§5.3) calling `(tls/acr-tls-load-system-ca)` when `ca-pem-or-path == ""`, failing closed if empty, and passing `(tls/acr-tls-connect-opts host port sni opts)` (zero `insecure-skip-verify`).

#### 4.1.4 Honest `LocalFsStore` POSIX Threat Model & Hygiene (`storage.aln`)

- **Exact live `fs_safe` signature**: `storage-local-init(root-dir, max-read-bytes)` calls `fs_safe/resolve-canonical(root-dir, ".") -> PathResult` (`(pair bool str)`).
- **Honest Symlink Containment Scope (Zero `src/` Edits)**:
  - Alien's `fd-open` invokes `openat(AT_FDCWD, path, flags, mode)` where portable bit `64` maps to `O_NOFOLLOW` (`131072` x86-64 / `32768` AArch64) and `O_CLOEXEC` is always set. Thus `O_NOFOLLOW` atomically protects only the **leaf** component; `resolve-canonical` is advisory, `symlink-p` returns `nil` on failed `lstat` (`EACCES`/`ELOOP`/non-dir), `sys-mkdir` ignores `EEXIST`, `sys-rename` replaces existing destinations, and `fd-fsync-dir` opens by path without `O_NOFOLLOW`.
  - **Deployment Requirement**: `LocalFsStore` therefore **requires a deployment-provisioned root directory tree** whose root and ancestor directories are owned by the application UID, non-world/group-writable (`0700`), and free of concurrent untrusted local writers! `storage-local-init` verifies the root exists and is a directory (`S_IFDIR`), and refuses misconfigured/unresolvable roots rather than implying leaf `0700` protects against hostile concurrent local writers. If untrusted concurrent local writers are in scope, `LocalFsStore` is deferred until dirfd-relative `openat`/`renameat`/`unlinkat` primitives exist in `src/`.
- **No-Overwrite Exclusive Create (`O_CREAT | O_EXCL`), Read Verification & Orphan Sweeper**:
  - Shard directory validation checks `S_IFDIR` (via `sys-lstat` / `resolve-canonical`), not solely `symlink-p == nil`.
  - Destination blob created exclusively with `(fd-open final-path 77 384)` (`O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC`, mode `0600`) -- **NEVER** using a replacement-capable `sys-rename` onto an existing blob key! If `final-path` already exists, `fd-open` fails closed immediately with `-EEXIST`. Bytes are written via full-length `fd-pwrite` loop (unlinking `final-path` on any short write or I/O failure), followed by `fd-fdatasync`, `fd-close`, and `fd-fsync-dir` **BEFORE** the `MvcRepo` metadata transaction commits and publishes `(namespace, sha256-hex, gen-id)` to readers! Because `MvcRepo` only publishes the key after full write + fsync and `next-blob-gen` is strictly monotonic, a crash before `MvcRepo` commit leaves an unreferenced, non-visible orphan blob (never collided with by any future upload) safely reclaimed by orphan GC without affecting any committed generation.
  - Reads open with `(fd-open final-path 64 0)` (`O_RDONLY|O_NOFOLLOW|O_CLOEXEC`), verify regular file (`S_IFREG`) and `fd-size <= max-read-bytes`, read completely, and verify `(equal (crypto/sha256-hex bytes) (objectkey-sha256-hex key))`.
  - **Synchronized Orphan Sweep (Zero Sweep-vs-Commit Race)**: every upload allocates `gen-id` and atomically registers it in an in-process `ActiveUploads` actor **BEFORE** creating `final-path`, writes + fsyncs `final-path`, commits metadata to `MvcRepo`, and unregisters `gen-id` from `ActiveUploads` **ONLY AFTER** `MvcRepo` commit returns `Ok`. Startup / periodic `storage-local-sweep-orphans!` executes in strict four-step order: **(0)** first enumerates the candidate filesystem paths on disk at instant `T0` (fixing the candidate set strictly before `T1` so any later-created file is excluded), **(1)** *then* reads `min-active-gen` from `ActiveUploads` at instant `T1 >= T0`, **(2)** *then* performs an **authoritative Writer-actor read** (NOT a pooled reader replica!) of committed blob generations from `MvcRepo` at snapshot `T2 >= T1`, and **(3)** unlinks ONLY paths in the `T0` candidate set with `gen-id < min-active-gen` AND absent from the authoritative `MvcRepo` Writer snapshot at `T2` (plus age `>= 3600 s` for `.tmp-*` staging files). Happens-before proof: any path in the `T0` candidate set was created before `T0 <= T1`, so its upload had ALREADY registered `gen-id` in `ActiveUploads` before `T0`; therefore either it was still registered at `T1` (`gen-id >= min-active-gen`, skipped) OR it already unregistered before `T1`, in which case its `MvcRepo` commit necessarily completed before `T1 <= T2` and is guaranteed visible in the authoritative Writer snapshot at `T2`!

---

### 4.2 Transactional Outbox Mailer (`lib/mvc/mail_core.aln` & `lib/mvc/mail.aln`)

#### 4.2.1 Additive Lease-Fenced Job Completion API (`model.aln` & `job.aln`)

Live `mvc.job/job-pool-start` only accepts `(fn (MvcJob) (res/Result bool str))` and `OpJobFailOrRetry` always retries with deterministic backoff until `attempts >= max-attempts` (no immediate DLQ, no jitter, no `Retry-After`). Wave 6 adds two small, lease-epoch-fenced operations (reusing `check-job-fence` in `lib/mvc/model.aln`):

- **In `lib/mvc/model.aln` (additive `RepoWriteOp` variants)**:
  - `(OpJobMoveToDlq (jid i64) (epoch i64) (emsg str))` -- verifies `check-job-fence`, moves row immediately to `_mvc_job_dlq` regardless of `attempts < max-attempts`.
  - `(OpJobRetryAt (jid i64) (epoch i64) (emsg str) (next-run-ms i64))` -- verifies `check-job-fence`; if `attempts >= max-attempts` moves to DLQ, else reschedules at validated `next-run-ms >= now-ms` (enabling `Retry-After` and full jitter!).
- **In `lib/mvc/job.aln` (additive helpers + extended pool)**:
  - `job-dead-letter! ((repo mdl/MvcRepo) (jid i64) (epoch i64) (emsg str)) -> (res/Result bool core/RepoErr)`
  - `job-retry-at! ((repo mdl/MvcRepo) (jid i64) (epoch i64) (emsg str) (delay-ms i64)) -> (res/Result bool core/RepoErr)`
  - `(data JobExecOutcome (JobExecOk) (JobExecRetryIn (delay-ms i64) (msg str)) (JobExecDeadLetter (msg str)))`
  - `job-pool-start-ex` (exact 8-arg shape + `JobExecOutcome` dispatcher returning `JobPool`, reusing existing live `job/jobpool-sup` at `lib/mvc/job.aln:21` directly to bridge to `defapp`'s `:jobs` supervisor factory!).
- **Durability & At-Least-Once Semantics**: Transactionally inserting a domain row + `OpInsertOutboxJob` via `mdl/repo-write-batch(repo, preconds, ops)` guarantees crash-atomic outbox enqueue under `DurableTier2Sync` (and buffered WAL semantics under `DurableWalBuffered`). Because live 6-arg `job/make-job-insert` accepts an empty `idempotency-key`, `mail-build-job-payload` / `mail-outbox-op` **explicitly rejects `(fx= (len idempotency-key) 0)` BEFORE calling `job/make-job-insert`**! Because an SMTP/HTTP provider can accept a message right before a worker crash prior to `job-complete!`, delivery is explicitly **at-least-once**; providers supporting idempotency keys receive the job's non-empty `idempotency-key`.

#### 4.2.2 Pure Core (`lib/mvc/mail_core.aln`, `--caps none --strict-types`) & Complete Injection Defenses

`mail_core.aln` has **ZERO** `mvc.model` imports; `mail-build-job-payload` returns a pure 6-field `MailJobPayload` record (`queue`, `job-name`, `payload-json`, `idempotency-key`, `max-attempts`, `run-at-unix-ms`, explicitly rejecting empty `idempotency-key` or empty `job-name`) which `mail.aln` wraps into 6-arg `job/make-job-insert` + `mdl/OpInsertOutboxJob`!

**Strict Header, Grammar, `SafeHtml`, Size & SMTP/HTTP Boundary Rules (formalized in Lean W6-M4):**
1. **Validated `date-rfc2822` & `msg-id`**: `mail-render-rfc5322 ((msg ValidatedEmail) (date-rfc2822 str) (msg-id str)) -> (res/Result str MailErr)` strictly validates BOTH `date-rfc2822` (RFC 5322 date-time grammar, 7-bit printable ASCII, zero CR/LF/NUL) and `msg-id` (`<local@domain>` grammar, zero CR/LF/NUL/whitespace), or callers use `mail-render-with-clock` which generates both internally from validated UTC clock + CSPRNG!
2. **Strict Header Field-Name Grammar & Case-Folded Reserved Blocklist**: custom header names MUST match `^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$` (`1..64` bytes), lowercased and rejected if in `{"from", "to", "cc", "bcc", "reply-to", "subject", "date", "message-id", "mime-version", "content-type", "content-transfer-encoding", "received", "return-path"}`.
3. **7-Bit ASCII, RFC 2047 Subject & Universal `<= 998 B` RFC 5322 Line-Length Cap**: header values MUST contain only printable 7-bit ASCII (`0x20..0x7E`, zero CTL/CR/LF/NUL); non-ASCII UTF-8 `Subject` strings are encoded in `mail_core.aln` as RFC 2047 `=?UTF-8?B?<base64>?=` words (using `crypto/base64-encode`, folded into `<= 75`-byte encoded-word chunks separated by `\r\n `). **EVERY final encoded RFC 5322 header line** (`From`, `To`, `Cc`, `Reply-To`, `Subject`, `Date`, `Message-ID`, `Content-Type`, and custom headers -- NOT only `Subject`!) MUST be folded at valid FWS boundaries and verified `<= 998` bytes per CRLF-delimited line (rejecting any single unfoldable header token exceeding `998` bytes fail-closed!).
4. **Deferred `TablePage` Guard**: `mail-build` checks `(fx> (html/safehtml-part-count doc) 1)` **BEFORE** calling `html/safehtml-bytes`! Because live `html-render-table-page-safe` sets `parts >= 2` while materialized `SafeHtml` has `parts == 1`, deferred `TablePage` closures are genuinely rejected with `MailErrHtmlNotMaterialized` without allocating megabytes.
5. **Exact Serialized JSON Outbox Cap (`<= 65536` bytes)**: `mail-build-job-payload` enforces `len(encoded-json) <= 65536` (`mvc.job` hard payload cap) *after* JSON escaping (not merely checking raw body <= 56 KiB), and `mail-decode-job-payload` re-runs full `mail-build` validation on every dequeued outbox job!
6. **RFC 2045 QP & RFC 5321 Dot-Stuffing**: handles `mime/qp-encode(value) -> (res/Result str str)` fallibly; `mail-smtp-dot-stuff` normalizes all bare `\r` and bare `\n` to `\r\n` and dot-stuffs EVERY line starting with `.` including line 0!
7. **`Bcc` Envelope-Only Across ALL Transports**: `Bcc` recipients receive `RCPT TO:` in `SmtpTransport` and are NEVER emitted in RFC 5322 `DATA` headers; in `HttpApiTransport`, `Bcc` is sent solely in the API's dedicated `bcc` envelope field (never merged into visible `to`/`cc` or rendered headers).
8. **SMTP Command, SASL & HTTP-Provider Header Validation**:
   - `SmtpCfg.ehlo-domain` validated strictly (RFC 5321 domain or `[IPv4]`/`[IPv6:...]` literal, zero CTL/SP/CR/LF).
   - `SmtpAuthPlain` / `SmtpAuthLogin` credentials reject NUL (`0x00`), CR, LF, and control bytes before RFC 4616 `\0user\0pass` framing.
   - `SmtpTlsPlainLoopback` requires `SmtpCfg.host` to parse strictly as a loopback IP literal via `cidr/ip-parse` + `cidr/ip-is-loopback?` (NEVER a DNS hostname!).
   - **`HttpApiTransport` authorization & extra header validation**: validates the provider API key / `Authorization` header value and any configured custom HTTP headers to reject empty credentials, CR, LF, NUL, and C0/DEL control bytes, and rejects caller overrides of framing headers (`host`, `content-length`, `transfer-encoding`, `connection`) before writing any HTTP request!
   - SMTP response reader bounds line length (`<= 2048 B`), multiline count (`<= 64` lines), and total reply bytes (`<= 16 KiB`) under one monotonic I/O deadline, testing negative replies and partial writes.

#### 4.2.3 Closed `SmtpTlsMode` ADT (No User-Closure STARTTLS Seam)

```lisp
(data SmtpTlsMode
  (SmtpTlsImplicit (ca-pem-or-path str))           ;; RFC 8314 port 465 via shared load-ca-or-system + acr-tls-connect-opts
  (SmtpTlsStartTls (ca-pem-or-path str))           ;; Closed ADT: fails closed with MailErrStartTlsUnavailable in v1!
  (SmtpTlsPlainLoopback (allow-plain-auth bool)))  ;; Strictly parsed loopback IP literal only!
```

Removing the user-supplied `upgrade-fn` closure preserves the cryptographic trust boundary: callers can NEVER inject an unauthenticated `TLSConnection`. When `acr_tls/acr-tls-connect-fd` lands in a future crypto-owner PR, `SmtpTlsStartTls` will enforce ALL five mandatory RFC 3207 / CVE-2011-0411 rules internally:
1. Require `250-STARTTLS` advertised in server `EHLO` response (fail closed otherwise).
2. Require `220` reply to `STARTTLS` (never fall back to plaintext).
3. **Discard any buffered pre-TLS plaintext bytes** remaining after `220` before starting the TLS handshake (blocks CVE-2011-0411 pipelined command injection).
4. Authenticate the peer certificate & hostname over the same socket via `acr-tls-connect-fd` + `load-ca-or-system`.
5. Issue a fresh post-TLS `EHLO` and permit `AUTH` and `MAIL FROM` **strictly after** verified TLS!

---

## 5. Battery 4: Standalone Reliable Signed Webhooks (`lib/web/webhook.aln`)

### 5.1 Strictly Pure Layering (Zero `web.proxy` in Pure Core; Zero `mvc` in `web.webhook`)

```text
+-------------------------------------------------------------------------+
| Pure Core: lib/web/webhook_core.aln (--caps none --strict-types)    |
|  * Imports ONLY: result, crypto, cidr, webauth,             |
|    web.types (ZERO web.proxy, ZERO mvc.*!)                  |
|  * X-Alien-Webhook-Id + X-Alien-Signature (id.t.payload) sign & verify  |
|  * Explicit previous-key expiry, eager ct-eq, unknown-version ignore    |
|  * SSRF URL parser (IPv6 bracket strip, obfuscated-host reject) +       |
|    cidr global-only & dual raw+unwrapped extra-blocked-cidrs check  |
|  * Overflow-safe exponential backoff + full jitter                      |
+------------------------------------+------------------------------------+
                                     |
+------------------------------------v------------------------------------+
| Standalone ACR Engine: lib/web/webhook.aln (--acr --strict-types)   |
|  * ZERO mvc.* imports (usable in any standalone AlienWeb server!)   |
|  * Shared load-ca-or-system helper (acr-tls-load-system-ca; fails       |
|    closed if empty; acr-tls-connect-insecure statically banned!)        |
|  * DNS resolve (rejects > 16 answers; no silent truncation!) -> all-or- |
|    fail SSRF -> IP-pinned connect (SNI omitted for IP literals per      |
|    RFC 6066; updated TLSConnection threaded across every I/O call!)     |
|  * Redirects disabled by default (max-redirects = 0); optional 1..3     |
|    same-origin 307/308 ONLY with single Location header                 |
|  * WebhookBreakerPool (web.proxy CircuitCfg, atomic acquire-conn +  |
|    PID monitor cleanup + non-evictable active/open entries)             |
|  * Bounded response headers (8 KiB) + body under monotonic attempt      |
|    deadline (honest 10 s acr_tls write/flush bound across ClientHello / |
|    Finished handshake writes, per-chunk flush batches, and close-notify |
|    under zero-crypto-edit; after valid final 2xx headers, any body-     |
|    snippet read failure/timeout/truncation still returns WebhookDelivered!)|
+------------------------------------+------------------------------------+
                                     | optional adapter
+------------------------------------v------------------------------------+
| Optional MVC Job Adapter: lib/mvc/webhook_job.aln (--acr)           |
|  * Transactional outbox enqueue via mvc.job + job-pool-start-ex     |
|  * Effect-polymorphic (!e) actor-local key-lookup (supports live DB/    |
|    vault key rotation without worker restart!)                          |
|  * Immediate DLQ on WebhookPermanentFail; Retry-After + jitter scheduling|
|  * DLQ replay re-runs 5-stage SSRF and signs with fresh t + active key  |
+-------------------------------------------------------------------------+
```

### 5.2 Authenticated Delivery ID, Dual-Key Rotation, Eager `ct-eq` & Replay Deduplication

**Wire format:**
- `X-Alien-Webhook-Id`: **one stable** opaque unique logical delivery/event ID (`1..128` printable ASCII bytes `[A-Za-z0-9_-]`, zero `.`, whitespace, or CTL so delimiter framing is unambiguous) reused unchanged across ALL automatic retries AND DLQ replays!
- `X-Alien-Signature`: `t=<unix-secs>,v1=<64-lowercase-hex>` (optionally multiple `v1=` tags during overlap; unknown scheme keys like `v2=<...>` are **ignored** for forward compatibility rather than breaking upgrades).
- **Signed message**: `(cat webhook-id "." (str timestamp-unix) "." payload-bytes)` (with every endpoint/subscription using its own distinct secret key; any authorization-relevant metadata such as `event-type` or `audience` MUST be carried inside the authenticated payload or signed input whenever receivers use it for authorization decisions!).
- **Algorithm**: HMAC-SHA256 via `crypto/hmac-sha256-hex` (cryptography-owner review required before landing).

```lisp
;; Dual-key rotation set with explicit expiry for previous key (both >= 32 bytes).
(struct WebhookKeySet
  (active str)
  (previous (? str))
  (previous-expires-unix i64))   ;; 0 when previous == nil; required > 0 when previous != nil

(struct WebhookVerifyCfg
  (replay-window-secs i64)       ;; 1..3600 (default 300)
  (future-skew-secs i64))        ;; 0..300  (default 30)
```

**Fail-closed verification rules (`webhook-verify-request` / `webhook-verify-signature`):**
1. Validate policy bounds (`1 <= replay-window-secs <= 3600`, `0 <= future-skew-secs <= 300`) and `now-unix > 0` (`WebhookErrNoClock`) on every entry point.
2. **Reject duplicate `X-Alien-Signature` or duplicate `X-Alien-Webhook-Id` headers** on `WebReq` (scanning all header pairs, because `req-header-get` only returns the first occurrence!).
3. Validate `webhook-id` (`1..128` bytes of `[A-Za-z0-9_-]`), `len(sig-header) <= 512`, and zero control bytes.
4. Parse comma-separated `k=v` tokens strictly: require exact single `t=<canonical-nonneg-i64>` and `1..4` valid `v1=<64-lowercase-hex>` tags (skipping unknown version tokens such as `v2=...`, rejecting duplicate `t` or malformed `v1`).
5. **Timestamp Freshness vs Retry/Replay Deduplication (Honest Security Contract)**:
   - Reject `(fx- now-unix t) > replay-window-secs` (`WebhookErrReplayExpired`) and `(fx- t now-unix) > future-skew-secs` (`WebhookErrReplayFuture`).
   - Timestamp freshness alone does NOT prevent intra-window replay, AND retries or DLQ replays legitimately reuse the **same stable `X-Alien-Webhook-Id`** with a fresh timestamp `t` after `replay-window-secs` has elapsed!
   - Therefore, receivers MUST atomically deduplicate `(subscription-scope, X-Alien-Webhook-Id)` in durable storage (e.g. an `MvcRepo` unique index) BEFORE executing side effects, with dedup cache retention covering the **entire supported retry and DLQ replay horizon** (or enforce durable application-level idempotency keyed on `(subscription-scope, X-Alien-Webhook-Id)` beyond the freshness window!).
6. **Eager Constant-Time Verification (No Short-Circuiting `or`)**:
   - Check `previous` ONLY when `(and (not (null previous)) (fx<= now-unix previous-expires-unix))` (enforcing automatic retirement!).
   - Evaluate `crypto/ct-eq` across ALL `1..4` parsed `v1` tags against `mac-active` (and `mac-prev` if unexpired) eagerly using live bitwise OR `(fxor acc (if (crypto/ct-eq tag mac) 1 0))` -- NEVER Lisp's short-circuiting `(or ...)`!

### 5.3 Hardened 5-Stage SSRF Egress Defense & Shared System-CA Helper

**Shared `load-ca-or-system` Helper (used by `storage.aln`, `mail.aln`, and `webhook.aln`)**:
- Live `acr_tls/acr-tls-connect-opts` and `acr-tls-connect-ca` return `nil` when `ca-pem == ""` (they do NOT auto-load system CAs!).
- All three Wave 6 TLS clients share one helper: when `ca-pem-or-path == ""`, call `(tls/acr-tls-load-system-ca)` (added to §1.2 allowed APIs), fail closed if the returned PEM is empty, and call:
  `(tls/acr-tls-connect-opts connect-ip port sni (map 'ca-pem ca-pem 'timeout-ms (str timeout-ms)))`
  passing `sni` as the 3rd positional argument (and passing `sni = ""` when the target host is an IP literal, per RFC 6066 §3!).

```lisp
(struct SsrfPolicy
  (allow-http-for-test bool)            ;; default nil (HTTPS ONLY!)
  (allowed-ports (list i64))            ;; default (list 443)
  (extra-blocked-cidrs (list cidr/Cidr));; operator VPC/custom denylist (checked raw AND unwrapped!)
  (max-redirects i64)                   ;; default 0 (recommended v1); hard cap <= 3 (same-origin 307/308 only)
  (allow-loopback-for-test bool))       ;; default nil; unlocks 'loopback ONLY + requires allow-http-for-test + env gate!
```

1. **Stage 1 -- Strict URL & Host Validation (`webhook-validate-url`)**:
   - Parses via `webauth/url-parse` (`Result Url str`, rejecting relative references without scheme/host).
   - Rejects `userinfo != nil`, fragments, control bytes, empty/percent-encoded hostnames, and path+query `> 4096 B`.
   - **IPv6 Bracket Handling**: detects `[...]`-bracketed `url-host` (which `webauth/url-parse` returns with brackets intact!), strips `[` and `]`, parses strictly via `cidr/ip-parse` (failing closed with `WebhookErrInvalidUrl` if invalid; NEVER passing bracketed text to DNS!), keeps the normalized unbracketed IP for Stages 2-4, and re-brackets IPv6 literals when formatting the HTTP `Host:` header.
   - **Obfuscated Numeric Host Rejection**: rejects all-numeric decimal (`2130706433`), hexadecimal (`0x7f000001`), octal (`0177.0.0.1`), and shorthand IPv4 (`127.1`) hostnames at Stage 1 BEFORE DNS!
   - Requires `scheme == "https"` (unless `allow-http-for-test == t` allows `"http"`) and `port ∈ allowed-ports`.
2. **Stage 2 -- Bounded All-Answer DNS Resolution (Zero Silent Truncation)**:
   - If Stage 1 parsed an IP literal, uses `(list ip)` directly.
   - Otherwise calls `acr_net/acr-dns-resolve host dns-timeout-ms`. Empty list fails closed with `WebhookErrDnsFailed`. If the answer list exceeds `16` addresses, **reject fail-closed** with `WebhookErrDnsFailed` (NEVER silently truncating to the first 16, which could miss a private IP at index 17!).
   - *Honest resolver & egress note*: `acr-dns-resolve` returns the resolved address list without indicating whether upstream DNS truncated responses; operators routing private services behind public IP space MUST additionally enforce network egress firewalling.
3. **Stage 3 -- Pure `cidr` Global-Only IP Classification (`webhook-ssrf-ip-allowed-p`)**:
   - Parses each IP via `cidr/ip-parse` and unwraps IPv4-mapped IPv6 (`::ffff:0:0/96`) via `cidr/ip-unwrap-mapped`.
   - Permits ONLY `cidr/ip-classify == 'global` (blocking `'loopback`, `'private`, `'link-local`, `'shared`, `'unspecified`, `'this-network` [`0.0.0.0/8`], `'multicast`, `'broadcast`, `'reserved`, `'documentation`, `'benchmarking`, `'nat64` / `'nat64-non-global` [`64:ff9b::/96`], `'teredo` [`2001:0::/32`], `'six-to-four` [`2002::/16`], `'site-local` [`fec0::/10`], `'protocol`, `'discard`, `'dummy`, `'segment-routing`, `'deprecated-relay`).
   - **Test-Only Loopback Gate**: `allow-loopback-for-test == t` unlocks **ONLY `IpClass == 'loopback`**, requires `allow-http-for-test == t` AND runtime environment variable `ALIEN_WEBHOOK_ALLOW_LOOPBACK_TEST=1`, and emits a loud startup warning!
   - **Dual Raw + Unwrapped `extra-blocked-cidrs` Check**: checks every `cidr` in `extra-blocked-cidrs` via `cidr/cidr-contains-ip?` against **BOTH** raw `addr` AND `(cidr/ip-unwrap-mapped addr)` (blocking `::ffff:<blocked-v4>` against IPv4 denylists AND matching IPv6 denylists!).
   - **All-or-Fail**: EVERY resolved IP MUST pass; any single disallowed IP aborts the entire delivery with `WebhookErrSsrfBlocked`.
4. **Stage 4 -- IP-Pinned Connect (Separate Dial IP, TLS Reference Identity & HTTP Authority)**:
   - Keeps normalized IP-only `connect-ip` strictly separate from TLS reference identity (`sni = ""` if IP literal, else `original-host`) and HTTP `Host:` header (re-bracketed if IPv6, with `:port` if non-default).
   - Dials `connect-ip` directly via `load-ca-or-system` + `acr-tls-connect-opts` (or `acr-tcp[6]-connect-opt` for `allow-http-for-test`), threading the updated `TLSConnection` returned by every `acr-tls-read` / `acr-tls-write` / `acr-tls-close-scrub` call!
   - Fails closed with `WebhookErrIpv6TlsUnsupported` if an `https://` host resolves exclusively to IPv6 (pending IPv6 socket support in `acr_tls`).
5. **Stage 5 -- Redirect Policy (Disabled by Default; Same-Origin `307`/`308` Only)**:
   - Default `max-redirects = 0` (recommended for v1: any 3xx is treated as non-2xx failure without following).
   - If explicitly enabled (`1 <= max-redirects <= 3`): follows ONLY `307`/`308` (preserving `POST` method and body), requires a **single-valued** `Location` header (rejecting duplicate `Location` headers!), resolves via `webauth/url-resolve`, requires the resolved target to match the **exact same canonical origin `(scheme, host, port)`** (preventing signed webhook payload/secret leakage to third-party origins!), and re-runs Stages 1-4 from scratch per hop.

### 5.4 Circuit Breaker Lifecycle, Bounded Deadlines, `2xx` Truncation & Job Adapter

- **`webhook-default-circuit-cfg`**: explicitly defined in `lib/web/webhook.aln` (`3` consecutive failures, `30 s` cooldown, `3 s` connect timeout, `10 s` read timeout, `16 KiB` body cap -- distinct from `proxy/default-circuit-cfg`'s `10 s / 2 s / 1 MiB`).
- **PID-Monitored `WebhookBreakerPool`**:
  - Keyed by canonical `scheme://host:port`, with `1,024` endpoint slots globally and at most `64` charged to the tenant that allocated them. At quota, a new origin can only recycle an eligible slot owned by the requesting tenant, even if there are free slots globally. Below quota, it takes a free slot if available; if the table is full, it first tries another tenant, preferring the largest slot holder with an eligible slot, then falls back to its own eligible slots. Across all tenants, eviction requires `conns == 0` and `proxy/upstream-target-available-p`: active connections and open circuits still in cooldown are never evicted. A new origin is busy if no slot qualifies. Global and per-tenant concurrency caps are separate.
  - Atomically checks `proxy/upstream-target-available-p` and acquires a generation-tagged lease via `proxy/upstream-acquire-conn`. Active leases are the liveness watch set; a bounded cache of local PID monitors accelerates crash detection but never blocks admission.
  - On normal completion, the caller reports one outcome (`success` on `2xx`, `failure` on `5xx`/network/timeout, or `neutral` on `4xx`/SSRF-block/redirect). A `'down` notice or the periodic liveness sweep releases an abandoned lease so callers can probe again.
- **Monotonic Attempt Deadline (Honest `acr_tls` Connect, Flush-Batch & Close Bound) & Accepted-on-`2xx`-Headers Snippet Rule**:
  - One single monotonic attempt deadline `attempt-dl` is checked before DNS resolve (`min(dns-tmo, rem)`), before TCP/TLS connect (`min(connect-tmo, rem)`), before each `<= 48 KiB` request write chunk, during response header reads (`<= 8 KiB`, rejecting interim `1xx` floods and oversized chunk/trailer metadata, bounded by `rem` in `acr-tls-read`), during response body reads (bounded by `rem` in `acr-tls-read`), and immediately after every I/O call -- marking `WebhookErrTimeout` and closing the connection on expiry or framing error.
  - *Honest TLS connect, write & close timeout bound (zero-crypto-edit constraint)*: under §1.2's zero-crypto-edit boundary, three live `acr_tls` write paths use a fixed **10 s** timeout independent of caller `timeout-ms` / `attempt-dl`:
    1. **`acr-tls-connect-opts` handshake writes (`ClientHello` and `Finished`)**: `acr_tls`'s client handshake write helpers (`lib/acr_tls.aln:602,1134`) write `ClientHello` and `Finished` with a fixed **10 s** timeout independent of the supplied `'timeout-ms` (which bounds TCP connect and handshake *reads*);
    2. **Application writes (`acr-tls-write`)**: takes no caller deadline and uses a fixed **10 s timeout per TLS flush batch** of up to 4 x 16 KiB records (`lib/acr_tls.aln:1475-1512`);
    3. **Close-notify (`acr-tls-close` / `acr-tls-close-scrub`)**: calls `tls-flush` (up to **10 s**) when sending `close_notify` (`lib/acr_tls.aln:1735-1750`).
    Chunking outbound writes at `<= 48 KiB` guarantees `attempt-dl` is re-checked between individual flush batches, and `acr-tls-read` strictly bounds the **response read-loop cutoff** to `remaining(attempt-dl)`. Wave 6 explicitly distinguishes that **response read-loop cutoff** from the **outer attempt return time**: `attempt-dl` is NOT a hard upper bound on outer wall-clock return time, because multiple fixed-10 s `acr_tls` write/flush steps can stack on a stalled peer (for example, up to two 10 s handshake writes during connect, or an in-flight write batch finishing after `attempt-dl` followed by up to 10 s in `acr-tls-close`'s `close_notify` flush -- tighter sub-batch connect/write/close bounds await deadline-aware `acr_tls` write APIs from the cryptography owner!).
  - **Accepted-on-`2xx`-Headers Rule (NEVER retry an accepted `2xx`!)**: once valid final **`2xx`** status and response headers have been parsed, ANY subsequent response-body snippet failure -- including body exceeding `max-resp-bytes` (`16 KiB` default, `64 KiB` hard cap), premature socket EOF/reset, chunk/framing error, or body-read timeout -- stops reading, closes the socket cleanly, and **STILL returns `WebhookDelivered` with a truncated or empty `resp-snippet`**! An already-accepted `2xx` webhook MUST NEVER be retried because of snippet-read issues!
  - `webhook-backoff-ms` validates all arithmetic bounds before exponential shifts and `Retry-After` seconds-to-ms conversion (clamping to `[0, max-backoff-ms]`).
- **Optional MVC Job Adapter (`lib/mvc/webhook_job.aln`)**:
  - Uses `job/job-pool-start-ex`: `WebhookPermanentFail` -> `JobExecDeadLetter(msg)` (immediate DLQ!), `WebhookRetryable` -> `JobExecRetryIn(delay-ms, msg)` (honoring `Retry-After` or full-jitter backoff!).
  - `key-lookup` is **effect-polymorphic (`(fn (str) (? whc/WebhookKeySet) !e)`)** and captured lexically at worker startup (zero closures sent in mailbox messages!), enabling live per-tenant key lookup from `MvcRepo` or a secret store without restarting workers.
  - `webhook-replay-dlq!` re-enqueues a new job row carrying the **same stable `X-Alien-Webhook-Id`** (with a fresh job `idempotency-key` for queue uniqueness); workers always re-run full 5-stage SSRF validation and sign `(stable-webhook-id "." fresh-t "." payload)` with the current `active` key.

---

## 6. Security Threat Model & Formal Verification Obligations

### 6.1 End-to-End Threat Model

- **IP / Header Spoofing & Local Proxy Bypass:**
  - **Attack Vector:** Forged `X-Forwarded-For: 127.0.0.1` or public traffic proxied through local nginx to `127.0.0.1`
  - **Structural Defense in Wave 6:** Empty `TrustedProxyCfg` default; exact ingress CIDRs in prod; forwarded headers NEVER establish cookie/CSRF/admin trust; `/mvc/_dev` rejects ANY `x-forwarded-*` prefix + `forwarded`/`x-real-ip`/`via`, requires empty `TrustedProxyCfg`, loopback `http://` origin, and atomic `O_CREAT|O_EXCL` `0600` per-boot dev token + cookie (serving as the cryptographic lock even behind a silent local proxy, or run on a dedicated non-proxied dev listener)
  - **Fail-Closed Guarantee:** Untrusted peer or empty `peer-addr` ignores forwarded headers; `/mvc/_dev` -> `404`/`403`/`401`
- **Graceful Shutdown Drop / H2 Leak / Hang:**
  - **Attack Vector:** In-flight requests dropped, H2 sockets leaked after repo stops, H2 handoff during shutdown, or double-drain stall
  - **Structural Defense in Wave 6:** Single authoritative `DrainCoord` + single `drain-begin-and-wait` (`<= drain-grace-ms`, HTTP `503` at admission) + Phase B under ONE shared monotonic `shutdown-dl` (`T_teardown <= 28.0 s`, concurrent kills within multi-actor steps, `MvcRepo` stopped BEFORE `revoke` bridge, `DrainCoord` budgeted via `drain-coord-stop-deadline`): `tls_split` rejects late `TlsAccH1Active`/`TlsAccH2Active`, sends `H2SrvStopConn` -> `H2WGoAwayAndClose` -> `H2WCloseResult(flush-ok && H2TrCloseRes)` (`<= 3.5 s`, flushing wire buffer rather than flow-controlled peer-stalled DATA; else direct `transport-close` + `'timeout`), `h3-server-stop-deadline` runs `quic-listener-close` inside a spawned bounded-wait helper clipped to `shutdown-dl` (killing QUIC endpoint cleanly only if owned)
  - **Fail-Closed Guarantee:** New requests get `503` in Phase A, protocol refusal/close in Phase B; `ShutdownGraceful` (`listenersActive = false`) returned ONLY on confirmed transport/repo/DrainCoord completion before `shutdown-dl`; any unconfirmed H2/QUIC close or timeout falls into `ShutdownDeadlineExpired` (`callerReturned = true` in `<= drain-grace-ms + 28.0 s`, while `listenersActive` may remain `true` until OS process exit reclaims an unwinding QUIC socket)
- **H3 0-RTT Replay & Public Identity Mismatch:**
  - **Attack Vector:** Attacker replays cookie-bearing MVC `GET` early data, or public browser hits H3 `Alt-Svc` receiving a self-generated QUIC cert
  - **Structural Defense in Wave 6:** Additive `UnifiedMvcOpts` sets `h3-allow-0rtt = nil`, `require-pinned-h3-key = t`, `emit-public-alt-svc = nil`, and `allow-ephemeral-port-test = nil` (withholding public browser H3 `Alt-Svc` in v1 until a TCP-cert-chain QUIC identity API lands in `acr_quic.aln`, and forbidding `port == 0` in production!)
  - **Fail-Closed Guarantee:** Zero 0-RTT early-data replay on MVC routes; zero broken public H3 `Alt-Svc` mismatch
- **Prometheus Blinding / Mailbox OOM / Scrape Stall:**
  - **Attack Vector:** 100k random URLs/methods poison 2,048 slots, request flood overflows `TelemetryIngest`, or 2 s/5 s repo/broker RPCs stall scrapes
  - **Structural Defense in Wave 6:** Pre-`otel` normalization of method (10) & status (6); `RouteDoc.pattern` table (`router.aln`); per-event (`<= 256 B`), per-worker `PRODUCER-RING-MAX-BYTES = 64 KiB` local drop-before-flush cap (`O(W * 64 KiB)` producer RAM), credit-bounded `TelemetryIngest` (`<= 1 MiB` in-flight), separate `O(1)` `TelemetryCtl` lane (`max-concurrent-scrapes = 4`, excess -> `503 Retry-After: 1` before mailbox entry, `ALIEN_ACR_MAX_MBOX >= 64` precondition, and `TelemetryStop` routed via dedicated 2-slot stop-control channel / linked `acr-exit` so `Stop` cannot be blocked by queued scrapes); single bounded background stats poller (zero scrape-time RPCs); `/metrics` bearer auth requires TLS or dedicated management listener
  - **Fail-Closed Guarantee:** Hard ceiling `<= 2,311` series across 15 families; producer rings drop locally under flood rather than overflowing `TelemetryIngest`; instant cached scrapes; `/metrics` bearer-gated over TLS/mgmt listener
- **Upload Spoofing / XSS / Cross-Tenant Oracle / Delete Race / Symlink:**
  - **Attack Vector:** HTML/SVG uploaded as `.png`, PNG/HTML polyglot inline, H2 16 MiB OOM, concurrent re-upload delete race, or leaf symlink escape
  - **Structural Defense in Wave 6:** Pre-body `413` on H1/TLS H1, pre-buffer `RST_STREAM(CANCEL)` via `acr-h2-serve-transport-opts` on H2, `4 MiB` accepted-body cap on H3 (separate from H3's `2 * max-body-bytes + 64 KiB` per-connection transport buffering budget); pre-body bearer or `X-CSRF-Token` gate + head-prefix handoff + staged-disk quota on H1 hook; magic-byte screening + full-file UTF-8/WHATWG HTML check; strict ASCII `filename=` + `filename*=` + `nosniff` + sandbox CSP; per-tenant namespace + authorized reads + atomic monotonic `MvcRepo` `next-blob-gen` keys + `LocalFsStore` `O_CREAT|O_EXCL|O_NOFOLLOW` no-overwrite create (zero replacement-capable rename onto existing keys; 100% race-free deletion) + deployment-provisioned root requirement
  - **Fail-Closed Guarantee:** Bad MIME -> `415`; bad key -> `400`; leaf symlink -> `-ELOOP`; existing key -> `-EEXIST`; oversize -> `413` (H1 pre-body, H3 buffered) or `RST_STREAM(CANCEL)` (H2 pre-buffer)
- **Email Header Injection & SMTP/HTTP Smuggling:**
  - **Attack Vector:** `\r\nBcc:` in `Subject`/`Date`/`Msg-Id`/`EHLO`, NUL in SASL, `\r\n` in HTTP provider auth header, `> 998 B` line, `\r\n.\r\n` in body, or CVE-2011-0411 STARTTLS
  - **Structural Defense in Wave 6:** Validated `date-rfc2822`/`msg-id`/`ehlo-domain`/field-name/SASL/HTTP-auth headers; 7-bit ASCII or RFC 2047 folding + universal `<= 998 B` cap on EVERY header line; non-empty idempotency key & `job-name`; `Bcc` envelope-only; full dot-stuffing; `safehtml-part-count > 1` guard; closed `SmtpTlsStartTls` fails closed in v1
  - **Fail-Closed Guarantee:** Any CTL/NUL/oversize header rejected at `mail-build`/`mail-render`; zero plaintext STARTTLS downgrade
- **Webhook Forgery, Replay & SSRF:**
  - **Attack Vector:** Tampered body, cross-endpoint replay, retry-horizon replay, IPv6 bracket bypass, obfuscated IP, >16 DNS answers, mapped-IPv4 CIDR bypass, cross-origin redirect leak
  - **Structural Defense in Wave 6:** One stable signed `X-Alien-Webhook-Id` across retries/DLQ replays (`id.t.payload` + authz metadata) + retry-horizon dedup/idempotency contract + `previous-expires-unix` + eager `fxor` `ct-eq` + duplicate-header reject; 5-stage SSRF with bracket strip, obfuscated-host reject, >16 DNS reject, dual raw+unwrapped `extra-blocked-cidrs`, IP-pinned connect, `load-ca-or-system`, default `max-redirects = 0` (optional same-origin `307`/`308` only); `2xx` accepted even on snippet failure
  - **Fail-Closed Guarantee:** Any non-global IP, weak secret, expired key/timestamp, or bad redirect fails closed; zero second DNS lookup; zero retry of accepted `2xx`
- **Crypto Boundary Violation:**
  - **Attack Vector:** Hand-rolled hash/MAC/TLS or `insecure-skip-verify` bypass
  - **Structural Defense in Wave 6:** Only public `crypto`/`webauth`/`acr_tls` exports (including `acr-tls-load-system-ca`); static ban on `acr-tls-connect-insecure` / `'insecure-skip-verify`; crypto-owner sign-off on SigV4 & webhook MAC
  - **Fail-Closed Guarantee:** Verified by Phase 0 static import & grep gate

### 6.2 Lean 4 Formal Verification Obligations (`bench/verify/web/AlienWebWave6Safety.lean`)

> **Status**: All seven models below are mechanized in [`bench/verify/web/AlienWebWave6Safety.lean`](../../../bench/verify/web/AlienWebWave6Safety.lean) (Lean 4.36.0, `Init` core only, `0 sorry`, `0 admit`, `0 custom axioms`, an in-file `#print axioms` audit of every public theorem) and verified by `make verify-wave6` (part of `make verify`) through `./bench/verify/run_verify.aln --verify-acr-file`, which also fails closed when any headline obligation listed in its Wave 6 manifest is missing. They are abstract executable models of the pure decision cores, not extracted Alien code; the implementation-linked conformance vector tests that tie the Alien runtime to these models land with the Wave 6 runtime modules.

- **W6-M1:**
  - **Lean 4 Model:** `SsrfIpClassifierSoundness`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. Blocks `127.0.0.0/8`, `::1`, RFC1918, ULA, link-local, `169.254.169.254`, `100.64.0.0/10`, `0.0.0.0/8` (`this-network`), `::`, multicast, broadcast, `64:ff9b::/96` (`nat64`), `2002::/16` (`6to4`), `2001:0::/32` (`teredo`), `fec0::/10` (`site-local`).<br>2. `ssrf_ipv4_mapped_equiv` AND `extra_blocked_cidrs_mapped_equiv`: mapped IPv4 inherits both base IPv4 class AND `extraBlockedCidrs` blocks.<br>3. `ssrf_all_or_fail_sound` (over non-empty `<= 16` answer list; `> 16` rejected).<br>4. State-machine refinement linking validated DNS set to pinned dial IP (paired with runtime DNS-rebinding integration test; assumes OS TCP stack connects to the passed IP literal).
  - **Corresponding Runtime Module(s):** `lib/web/webhook_core.aln`, `lib/web/webhook.aln`, `lib/cidr.aln`
- **W6-M2:**
  - **Lean 4 Model:** `WebhookDualKeyReplaySoundness`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. `verify_implies_fresh_id_and_mac` over `id.t.payload` (with stable `X-Alien-Webhook-Id` across retries/replays) with `now > 0`, `tsInWindow`, and active or unexpired `previous` (`now <= previous_expires_unix`).<br>2. `expired_always_rejected`, `future_skew_always_rejected`, `rotation_continuity`, and `retirement_after_expiry_soundness`.<br>*Boundary assumption*: proves freshness and MAC authenticity; replay prevention across both the freshness window and the retry/DLQ replay horizon relies on receiver-side durable atomic deduplication/idempotency on `(subscription-scope, X-Alien-Webhook-Id)`.
  - **Corresponding Runtime Module(s):** `lib/web/webhook_core.aln`
- **W6-M3:**
  - **Lean 4 Model:** `TelemetryCardinalityBound`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. `raw_method_excluded`, `raw_status_excluded`, and `raw_path_excluded`: every recorded HTTP label lies in the closed normalized domain before `otel-record-req`.<br>2. `http_series_bounded` (`<= 2108`) and `global_series_bounded` (`<= 2311` across 15 families) over arbitrary interleaved event streams.<br>*Boundary assumption*: bounds series count; RAM and mailbox safety additionally rely on per-worker `PRODUCER-RING-MAX-BYTES = 64 KiB` local drop-before-flush caps, credit-bounded `TelemetryIngest`, separate `O(1)` `TelemetryCtl` (`max-concurrent-scrapes = 4`), runtime precondition `ALIEN_ACR_MAX_MBOX >= 64`, the independent 2-slot stop-control / linked `acr-exit` stop path, and the background stats poller.
  - **Corresponding Runtime Module(s):** `lib/mvc/telemetry_core.aln`, `lib/web/otel.aln`
- **W6-M4:**
  - **Lean 4 Model:** `MailHeaderCrlfSafety`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. `validated_email_crlf_free` covering ALL headers INCLUDING `date-rfc2822`, `msg-id`, `ehlo-domain`, HTTP-provider auth headers, strict field-name grammar, case-folded reserved-name exclusion, and universal `<= 998 B` line cap across every rendered header line.<br>2. `bcc_never_in_data_headers`.<br>3. `dot_stuff_transparency`: after bare `\r`/`\n` normalization, EVERY line (including line 0) of `dotStuff body` satisfies `line ≠ "."`.
  - **Corresponding Runtime Module(s):** `lib/mvc/mail_core.aln`
- **W6-M5:**
  - **Lean 4 Model:** `UploadKeySymlinkContainment`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. `content_key_no_traversal` (strict namespace grammar + 64-hex `sha256` + 16..32-hex `gen-id` + 4-segment shard check, zero `.`/`..`/`/`/`\`/NUL) and `content_key_monotonic_nonreuse`: strictly monotonic per-tenant `next-blob-gen` counter guarantees distinct physical paths across all uploads, closing cross-upload deletion races 100%.<br>2. `local_fs_flags_enforce_nofollow_excl`: every `LocalFsStore` `fd-open` word has bit `64` (`O_NOFOLLOW`), and every destination blob create has BOTH `O_CREAT` and bit `8` (`O_EXCL`) directly on the target key (zero replacement-capable `sys-rename` onto existing keys).<br>*Boundary assumption*: proves leaf open flags and key non-reuse; directory-ancestor containment depends on the deployment-provisioned `0700` root assumption (and notes `fd-fsync-dir` is outside `fd-open`).
  - **Corresponding Runtime Module(s):** `lib/mvc/storage_core.aln`, `lib/mvc/storage.aln`, `lib/mvc/model.aln`
- **W6-M6:**
  - **Lean 4 Model:** `DrainStateMachineTermination`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. **Admission vs Transport Cutoff & Subsystem Order**: Phase A (`Draining`) rejects new requests with HTTP `503` and keeps `inflight` monotonically non-increasing up to `drain-grace-ms`; Phase B (`Teardown`) closes listeners (protocol-level refusal), rejects late `TlsAccH1Active`/`TlsAccH2Active` handoffs, triggers H2 `GOAWAY` + `H2WCloseResult(flush-ok && H2TrCloseRes)` wire-buffer flush confirmation (explicitly NOT promising delivery of flow-controlled peer-stalled response DATA streams, which are aborted on close; or direct `transport-close` + `'timeout`), runs `quic-listener-close` inside a bounded-wait helper clipped to `shutdown-dl` (killing the QUIC endpoint cleanly ONLY if owned), stops `MvcRepo` BEFORE `StreamBroker`/`revoke`/`GateCmd`, runs multi-actor step kills concurrently, and budgets `DrainCoord` stop (`drain-coord-stop-deadline`) under ONE shared monotonic `shutdown-dl` (`T_teardown <= 28.0 s`).<br>2. **Split Outcomes & Bounded Caller Return**: cleanly splits terminal outcomes into `ShutdownGraceful` (`listenersActive = false`, `callerReturned = true`, reachable **ONLY** when Phase A drained AND every transport owner -- `tls_split` `'h1`/`'hs`/`'h2` with confirmed `H2WCloseResult` wire-buffer flush + close, and H3 `quic-listener-close` owner ack -- plus `MvcRepo`, `revoke`, and `DrainCoord` acked cleanly within `shutdown-dl`) vs `ShutdownDeadlineExpired` (`callerReturned = true` in `<= drain-grace-ms + 28.0 s`, reachable on ANY Phase A expiry, step timeout, or unconfirmed transport close, where `listenersActive` **may still be `true`** while an unowned QUIC listener unwinds or OS process exit reclaims the socket!).<br>*Boundary assumption*: models discrete clock ticks; assumes OS close/exit syscalls respect runtime timeouts.
  - **Corresponding Runtime Module(s):** `lib/mvc/transport_core.aln`, `lib/mvc/app_unified.aln`, `lib/web/tls_split.aln`, `lib/acr_h2.aln`, `lib/acr_h3.aln`, `lib/web/h3_server.aln`, `lib/web/unified.aln`, `lib/web/proxy.aln`, `lib/mvc/model.aln`
- **W6-M7:**
  - **Lean 4 Model:** `UnifiedNonceAllocatorDisjointness`
  - **Theorem Obligations & Explicit Model Assumptions:** 1. **Sharded `UnifiedNonceIssuer` Monotonic Consumption & Epoch Binding**: models `GateCmd` issuing disjoint `(UnifiedNonceGrant slot base-seq count epoch-tag)` blocks to `K = 4` unexported `UnifiedNonceIssuer` shard actors inside `app.aln` (shared across H1 connections, H2 pooled workers, and H3 per-stream actors without requiring a per-connection factory), where each shard owns its private `UnifiedNonceBlock` counter state, atomically dispenses `seq = next-seq` and advances `next-seq := (fx+ next-seq 1)` BEFORE replying (zero public `UnifiedNonceLease` struct to duplicate or pass twice!), proving strict per-shard monotonicity, pairwise disjointness across shards, rejection of any `epoch-tag != (rt-tag, BootKey.epoch)` mismatch, and zero nonce reuse across requests, shards, or protocols.<br>2. **Slot Disjointness, Abandoned Blocks, Exhaustion & No-Restart-Under-Same-Key**: raw `(slot, seq)` dispatch is strictly internal to `app.aln`; H1 acceptors (`slot <= 15999`), unified `UnifiedNonceIssuer` shards (`slot = 65534`), and direct `mvc-dispatch` (`slot = 65535`) are pairwise disjoint; unused tails on shard shutdown are permanently burned (never recycled), exhaustion fails closed at `seq >= 2^40` (inside 48-bit field), and `GateCmd` restart requires a fresh `BootKey.epoch`. Composes with existing Lean M5 (`AlienMvcSafety.lean`) to prove 96-bit AEAD nonce uniqueness across H1, H2, H3, and direct dispatch!
  - **Corresponding Runtime Module(s):** `lib/mvc/transport_core.aln`, `lib/mvc/app.aln`, `lib/mvc/app_unified.aln`

---

## 7. Implementation Phases, File Map & LOC Budgets

### 7.1 Wave R0 File Map & LOC Budgets

Every file stays strictly below the permanent `2,000` LOC/file and `150` LOC/function caps (`docs/designs/compiler/refactoring-plan.md`), with **zero `src/` edits** and **zero crypto-module edits**:

- **`lib/mvc/transport_core.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~240
  - **Cap:** 2,000
  - **Purity / Caps:** `!pure` (`--caps none`)
  - **Responsibility:** Grace/trigger/canonical-authority/single-port validation, `mvc-strip-peer-port`, `mvc-peer-is-loopback-p`, `x-forwarded-*` prefix detector, `ShutdownOutcome`, nonce slot constants (ZERO `unified`/`proxy` imports)
- **`lib/mvc/app_unified.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~370
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !try !fs-ro !fs`
  - **Responsibility:** Opt-in unified TLS H1/H2 (+ opt-in pinned H3) MVC server (`MvcTransportCfg`, `mvc-transport-unified`, `mvc-serve-unified`, test-only post-bind `RuntimeCell`/`StartBarrier` canonical origin + session/CSRF/TLS-cookie install via `mvc-runtime-install-bound-origin`, single-owner drain under shared `shutdown-dl`, `ShutdownFlagFile` watcher, wired to `app/mvc-runtime-make-unified-handler`)
- **`lib/mvc/app.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 1,270 / ~1,500
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !try !fs-ro !fs`
  - **Responsibility:** Preserves 19-arg `make-mvcappcfg` & zero unified imports; adds `MvcWave6Opts`, `mvc-serve-routes-wave6`, `MvcRuntimeHandle` (1-slot `RuntimeCell` + `StartBarrier`), `mvc-runtime-install-bound-origin`, `mvc-runtime-make-unified-handler` (`K = 4` unexported sharded `UnifiedNonceIssuer` actors holding private `UnifiedNonceBlock` ranges from `GateCmd` across H1/H2/H3; zero public lease struct), closed-until-bound admission, `MvcRepo`-before-`revoke` deadline stop, `/metrics` & `/mvc/_dev*` exemptions, opt-in H1 pre-body upload hook
- **`lib/mvc/router.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 387 / ~405
  - **Cap:** 2,000
  - **Purity / Caps:** `!pure` (`--caps none`)
  - **Responsibility:** Retains `(docs (vec core/RouteDoc))` + accessor `mvcroutes-docs` on `MvcRoutes`
- **`lib/web/unified.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 373 / ~465
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !fs-ro !actors !try`
  - **Responsibility:** Preserves 15-field `UnifiedServerCfg`, `unified-validate-cfg`, and `build-h3-cfg`; adds `UnifiedMvcOpts`, `unified-mvc-default-opts`, `unified-mvc-tls-cfg`, `unified-mvc-pinned-h3-cfg`, `unified-validate-mvc-cfg` (forbidding `port == 0` in prod), `unified-server-start-handler-dc` (passing `max-body-bytes` to `tls_split`), and `unified-server-stop-after-drain`
- **`lib/web/proxy.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 1,595 / ~1,610
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors`
  - **Responsibility:** Adds `drain-coord-stop-deadline(dc, dl-ns)` clipping `DrainStop` reply wait + kill fallback into Phase B's shared `shutdown-dl`
- **`lib/web/tls_split.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 549 / ~640
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !fs-ro !actors !try`
  - **Responsibility:** Imports `H2SrvCoordMsg` & `H2SrvStopConn` directly from `lib/acr_h2_conn.aln:14,113`; adds `tls-web-server-start-opts` (H1 pre-body `413` + H2 `RST_STREAM(CANCEL)` `max-body-bytes`), `TlsAccH2Active` shutdown rejection, and `tls-web-server-stop-deadline` requiring confirmed `'stopped` exit on every `'h2` coordinator within `dl-ns`
- **`lib/acr_h2.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 1,974 / ~1,994
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !try`
  - **Responsibility:** Zero export edits; ~20 LOC at lines 868 & 1213 (`H2WGoAwayAndClose` / `H2SrvStopConn`) returning `H2WCloseResult(flush-ok && H2TrCloseRes)` (`<= 3.5 s`, flushing wire buffer, not peer-stalled flow-controlled DATA), invoking direct `transport-close` + exiting `'timeout` on stall
- **`lib/acr_h3.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 1,209 / ~1,245
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !fs-ro`
  - **Responsibility:** Adds `H3StopDeadline` & `acr-h3-stop-deadline(s, dl-ns)` bounding `conn-drain`/`await-stops` and wrapping live `acr_quic`'s 60 s `quic-listener-close` inside a spawned bounded-wait helper clipped to `dl-ns` (killing QUIC endpoint cleanly only if owned; returning `nil` -> `ShutdownDeadlineExpired` on timeout)
- **`lib/web/h3_server.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 625 / ~655
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !fs-ro !actors !try`
  - **Responsibility:** Adds `h3-server-stop-deadline(s, dl-ns)` passing remaining `dl-ns` into `acr-h3-stop-deadline` and `gate-call`
- **`lib/mvc/telemetry_core.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~560
  - **Cap:** 2,000
  - **Purity / Caps:** `!pure` (`--caps none`)
  - **Responsibility:** Pre-`otel` method/status normalization, `ReaderTotals`, `cidr/Cidr` metrics auth, plain-bool `telemetry-cfg-validate`, `PRODUCER-RING-MAX-BYTES = 64 KiB` constants, `<= 2,311` series across 15 families, Prometheus 0.0.4 + `SafeHtml` `/mvc/_dev` renderers
- **`lib/mvc/telemetry.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~470
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !try !fs-ro !fs`
  - **Responsibility:** Acyclic (`repo` + `broker`, ZERO `app` import), per-worker `64 KiB` local drop-before-flush rings + credit-bounded `TelemetryIngest` + separate `O(1)` `TelemetryCtl` (`max-concurrent-scrapes = 4` -> `503`, `ALIEN_ACR_MAX_MBOX >= 64` precondition, independent 2-slot stop-control / linked `acr-exit` stop path), single bounded background stats poller (zero scrape-time RPCs), atomic `O_CREAT|O_EXCL` `0600` dev-token + cookie auth, W3C trace hooks (zero `tracestate` reflection)
- **`lib/mvc/model.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 1,496 / ~1,575
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !try !fs-ro !fs`
  - **Responsibility:** Adds lease-fenced `OpJobMoveToDlq` and `OpJobRetryAt`, atomic monotonic per-tenant `next-blob-gen` counter op, plus additive `mvc-repo-stop-deadline(repo, dl-ns)`
- **`lib/mvc/job.aln`:**
  - **Status:** Additive
  - **Live / Target LOC:** 553 / ~615
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !actors !try`
  - **Responsibility:** Adds `job-dead-letter!`, `job-retry-at!`, `JobExecOutcome`, `job-pool-start-ex` (reusing live `jobpool-sup` directly!)
- **`lib/mvc/storage_core.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~620
  - **Cap:** 2,000
  - **Purity / Caps:** `!pure` (`--caps none`)
  - **Responsibility:** Magic-byte screening + full-file UTF-8/HTML check, tenant-scoped monotonic generation-specific `ObjectKey(ns, sha256, gen-id)`, `StorageUploadPolicy`, `SignedS3Request` full S3 SigV4 canonicalizer, `MemStorePure`, `storage-download-resp` (strict ASCII `filename=` + RFC 5987 `filename*=`)
- **`lib/mvc/storage.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~590
  - **Cap:** 2,000
  - **Purity / Caps:** `!fs !fs-ro !io !actors !try`
  - **Responsibility:** `StorageBackend` ADT (`LocalFsStore` + `S_IFDIR`/`O_CREAT`/`O_EXCL`/`O_NOFOLLOW` no-overwrite create + orphan sweeper, `S3SigV4Store` with `load-ca-or-system`, actor-backed `MemoryStore`), `storage-upload-webreq!`, `storage-stream-upload-fd!` (head-prefix handoff + staged-disk quota)
- **`lib/mvc/mail_core.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~540
  - **Cap:** 2,000
  - **Purity / Caps:** `!pure` (`--caps none`)
  - **Responsibility:** Opaque `ValidatedEmail`, `date`/`msg-id`/`ehlo-domain`/field-name/SASL/HTTP-auth validation, RFC 2047 folding + universal `<= 998 B` line cap on every header, `safehtml-part-count` guard, full dot-stuffing, 6-field `MailJobPayload` (`job-name` + non-empty `idempotency-key` + `<= 65536 B` JSON cap)
- **`lib/mvc/mail.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~520
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !fs-ro !actors !try`
  - **Responsibility:** `MailTransport` (closed `SmtpTlsMode` with fail-closed `SmtpTlsStartTls`, `load-ca-or-system`, `HttpApiTransport` with validated auth headers, `MemoryPreviewTransport`), `mail-outbox-op`, `job-pool-start-ex` worker
- **`lib/web/webhook_core.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~510
  - **Cap:** 2,000
  - **Purity / Caps:** `!pure` (`--caps none`)
  - **Responsibility:** Stable `X-Alien-Webhook-Id` + `X-Alien-Signature` (`id.t.payload` + authz metadata), `previous-expires-unix`, eager `fxor` `ct-eq`, unknown-version skip, SSRF URL/IPv6-bracket/obfuscated-host + `cidr` raw+unwrapped check, overflow-safe backoff (ZERO `proxy`/`mvc` imports)
- **`lib/web/webhook.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~610
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !fs-ro !actors !try`
  - **Responsibility:** Standalone delivery engine (ZERO `mvc` imports): `load-ca-or-system`, >16 DNS reject, IP-pinned connect (RFC 6066 SNI omit for IP), default no-redirect / same-origin `307`/`308`, PID-monitored `WebhookBreakerPool`, monotonic attempt deadlines (`<= 48 KiB` write chunking + honest 10 s `acr_tls` bound across `ClientHello`/`Finished` handshake writes, flush batches, and `close_notify` under zero-crypto-edit), accepted-on-`2xx`-headers snippet handling
- **`lib/mvc/webhook_job.aln`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~240
  - **Cap:** 2,000
  - **Purity / Caps:** `!io !fs-ro !actors !try`
  - **Responsibility:** Optional `mvc.job` adapter using `job-pool-start-ex` + effect-polymorphic `!e` actor-local `key-lookup` + SSRF-rechecking DLQ replay
- **`bench/verify/web/AlienWebWave6Safety.lean`:**
  - **Status:** New
  - **Live / Target LOC:** new / ~850
  - **Cap:** n/a
  - **Purity / Caps:** Lean 4.36.0 (`Init` only)
  - **Responsibility:** Mechanized `0 sorry` proofs of W6-M1 through W6-M7, wired into `bench/verify/run_verify.aln` & `make verify`

### 7.2 Phased Delivery Plan

1. **Phase 0 -- Static Gates (Enforced on Every PR)**:
   - Compile all 5 pure core modules under `build/alien --caps none --strict-types --lib-dir lib`.
   - Verify zero `mvc.*` imports in `lib/web/webhook*.aln`, zero `mvc.app` imports in `lib/mvc/telemetry*.aln`, zero `web.unified`/`acr_tls`/`acr_h2`/`acr_quic` imports in `lib/mvc/app.aln`, and zero `acr-tls-connect-insecure` or `'insecure-skip-verify` anywhere in Wave 6.
   - Verify `tools/size_ratchet.sexp` caps (`<= 2,000` LOC/file, `<= 150` LOC/fn) across all touched files.
2. **Phase W6.1 -- Battery 1 (Unified Transport, Confirmed H2/TLS Close, Bounded-Wait H3/Repo/DrainCoord Stop & Trusted-Proxy)**:
   - Land `transport_core.aln`, `app_unified.aln`, additive seams in `app.aln`/`unified.aln`/`proxy.aln`/`tls_split.aln`/`acr_h2.aln`/`h3_server.aln`/`acr_h3.aln`/`model.aln` (keeping 15-field `UnifiedServerCfg`, `unified-validate-cfg`, and 19-field `MvcAppCfg` untouched!).
   - Verify 100% pass of existing `tests/mvc/`, `tests/web/` (including `tests/web/proxy_unified_test.aln` untouched!), `lib/mvc/test_acr.aln`, `bench/web/mvc/mvc_alien.aln` (zero default-H1 regression in expansion, hops, or allocations) plus new unified transport, production `port == 0` rejection & test-only post-bind `RuntimeCell`/`StartBarrier` canonical origin + session/CSRF/TLS-cookie installation before admission (zero pre-bind snapshot), H2 `GOAWAY` + `H2WCloseResult` (`flush-ok` wire-buffer flush + `H2TrCloseRes` socket close), H2-handoff-during-shutdown rejection, bounded-wait `quic-listener-close` fallback, `MvcRepo`-before-`revoke` shutdown order, delayed-write drain, `ShutdownGraceful` (`listenersActive = false`) vs `ShutdownDeadlineExpired` (`callerReturned = true` in `<= drain-grace-ms + 28.0 s`), pinned H3 opt-in (with public `Alt-Svc` withheld), H3 0-RTT-off, `K = 4` unexported `UnifiedNonceIssuer` shard actor monotonic consumption across H1/H2/H3 + epoch-mismatch/exhaustion/abandoned-tail tests, and `ShutdownFlagFile` tests.
3. **Phase W6.2 -- Battery 2 (Observability, `/metrics` & Hardened `/mvc/_dev`)**:
   - Land `router.aln` `RouteDoc` retention, `telemetry_core.aln`, `telemetry.aln`, and optional `:telemetry` wiring in `app.aln`.
   - Verify pre-`otel` method/status normalization, bounded drop-on-full under stalled actor, concurrent scrape overload, live-TCP `MetricsAuthBearer` fail-closed boot checks, and 6-layer `/mvc/_dev` lock (including local proxy + forwarding headers + `0600` token/cookie).
4. **Phase W6.3 -- Battery 3 (Verified Uploads & Transactional Outbox Mailer)**:
   - Land additive `model.aln` / `job.aln` completion ops, `storage_core.aln`, `storage.aln`, `mail_core.aln`, and `mail.aln` (after crypto-owner review of S3 SigV4).
   - Verify bounded `storage-upload-webreq!`, opt-in H1 pre-body upload hook, full-file UTF-8 + WHATWG HTML checks, safe download headers, S3 SigV4 official + S3-specific vectors, `LocalFsStore` symlink/root/orphan-sweeper tests, immediate permanent-error DLQ, `Retry-After`/jitter, deferred `TablePage` rejection, and fail-closed `STARTTLS`.
5. **Phase W6.4 -- Battery 4 (Standalone Signed Webhooks) & Formal Verification Gate**:
   - Land `webhook_core.aln`, `webhook.aln`, and `webhook_job.aln` (after crypto-owner review of `X-Alien-Signature`).
   - Author, verify, and wire `bench/verify/web/AlienWebWave6Safety.lean` (W6-M1..W6-M7) into `bench/verify/run_verify.aln` and `make verify` (`0 sorry`, `0 admit`, `0 custom axioms`).
   - Run full pure + ACR + hostile fuzz suites, `sync-doc-links.aln --check`, and update user guides (`docs/mvc.md`, `docs/web.md`).

---

## 8. Comprehensive Test, Fuzz & Chaos Verification Plan

### 8.1 Pure Unit Suites (`--caps none --strict-types`, Zero Sockets/Disk)

- **`tests/mvc/mvc_w6_transport_pure_test.aln`:** Grace bounds, `ShutdownFlagFile` validation, canonical `https://` authority validation (rejecting userinfo/path/query/bad-host/port-mismatch), single-source port validation & production `port == 0` rejection (`allow-ephemeral-port-test = nil`), `UnifiedMvcOpts` rejecting `emit-public-alt-svc = t` in v1, `mvc-strip-peer-port` (`v4:port`, `[v6]:port`, bare v4/v6), `mvc-peer-is-loopback-p` (including `::ffff:127.0.0.1` and empty fail-closed), `mvc-has-forwarding-headers-p` (`x-forwarded-*` prefix + `forwarded`/`x-real-ip`/`via`), nonce slot disjointness constants
- **`tests/mvc/mvc_w6_telemetry_pure_test.aln`:** Pre-`otel` method (10) & status (6) normalization; 50,000 random-URL + 5,000 random-method flood proving series stay `<= 2,311` across 15 families with zero real-route eviction; p50/p95/p99 quantiles; plain-bool `telemetry-cfg-validate` fail-closed boot checks (`Cidrs`/`Both`/`LoopbackOnly` rejected without transport peer provenance, `Bearer` rejected without TLS/mgmt listener, `Disabled` rejected outside `dev-mode`, `dev-mode` rejected unless loopback HTTP + empty trusted-proxy); duplicate `Authorization` reject; W3C `traceparent` parse/span + zero `tracestate` reflection; `/mvc/_dev` `SafeHtml` escaping & secret allowlist redaction
- **`tests/mvc/mvc_w6_storage_pure_test.aln`:** Magic-byte screening (all 10 types + spoofed `Content-Type: image/png` on `<svg>`/`<html>` rejected `415`); full-file UTF-8 validation (invalid UTF-8 after byte 512 rejected) + UTF-8 BOM + WHATWG HTML prefixes (`<!--`, `<iframe`, `<img`, etc.) rejected; `storage-download-resp` headers (strict ASCII `filename=` fallback + RFC 5987 `filename*=UTF-8''...` for non-ASCII, `attachment`, `nosniff`, sandbox CSP); strict tenant namespace grammar & traversal reject; `sha256-chunks` parity; S3 SigV4 vectors (path-style & virtual-hosted, non-default port, dotted bucket, UTF-8 segment preserving `/`, repeated & empty query keys, `x-amz-security-token`, `date-stamp == amz-date[0..8]`, caller override reject); `MemStorePure` quota
- **`tests/mvc/mvc_w6_mail_pure_test.aln`:** CRLF/CR/LF/NUL/DEL injection across `From`/`To`/`Cc`/`Bcc`/`Reply-To`/`Subject`/`date-rfc2822`/`msg-id`/`ehlo-domain`/SASL/HTTP-provider auth headers/custom headers; strict field-name grammar & case-folded reserved headers; RFC 2047 UTF-8 Subject folding + universal `<= 998 B` line cap across EVERY rendered header line; deferred `TablePage` rejected via `safehtml-part-count > 1`; `Bcc` excluded from `DATA`; full dot-stuffing including line 0 & bare `\r`/`\n`; 6-field `MailJobPayload` (`job-name` + empty `idempotency-key` reject + serialized JSON `<= 65536 B` cap)
- **`tests/web/webhook_pure_test.aln`:** Stable `X-Alien-Webhook-Id` + `X-Alien-Signature` (`id.t.payload` + authz metadata) sign & dual-key verify (`active`, unexpired `previous`, expired `previous-expires-unix`, retired, weak `< 32 B`, duplicate headers, unknown `v2=...` ignored, duplicate `t`, `> 4` `v1`, boundary `300`/`301`, future `30`/`31`, eager `fxor` `ct-eq`); IPv6 bracket strip (`[::ffff:7f00:1]`, `[2001:db8::1]`), obfuscated host reject (`0x7f000001`, `2130706433`, `0177.0.0.1`, `127.1`), exhaustive SSRF IP corpus (including `0.0.0.0/8`, `64:ff9b::/96`, `2002::/16`, `2001:0::/32`, `fec0::/10`), dual raw+unwrapped `extra-blocked-cidrs`, >16 DNS answer rejection, overflow-safe backoff + full jitter

### 8.2 Full-Stack ACR Integration, Hostile Fuzz & Chaos Suites (`--acr --strict-types`)

- **`tests/mvc/mvc_w6_transport_acr_test.aln`:** Live `mvc-serve-unified` over TLS 1.3 ALPN H1/H2 (default, public H3 `Alt-Svc` withheld) + opt-in pinned H3 (`unified-mvc-pinned-h3-cfg`, H3 0-RTT disabled); production `port == 0` rejected while test-only `port == 0` constructs immutable `Runtime` (including session/CSRF/TLS-cookie config) strictly AFTER `actual-port` is bound, publishes into `RuntimeCell`, and releases `StartBarrier` BEFORE opening admission (zero pre-bind snapshot ever serves a request); mid-flight `mvc-unified-drain-stop` verifying delayed writes, pipelined H1, concurrent drain callers, `503` on new arrivals in Phase A, late `TlsAccH1Active`/`TlsAccH2Active` handoff rejection in Phase B, H2 peer observing real `GOAWAY(NO_ERROR)` + confirmed `H2WCloseResult` (`flush-ok` wire-buffer flush + `H2TrCloseRes` socket close; flow-controlled peer-stalled DATA aborted on close), stalled H2/TLS-actor/QUIC-close/repo/DrainCoord returning `ShutdownDeadlineExpired` (`callerReturned = true` within `drain-grace-ms + 28.0 s`, `T_teardown <= 28.0 s`) vs clean `ShutdownGraceful` (`listenersActive = false`), `MvcRepo` stopping before `revoke` bridge, and zero leaked FDs on clean shutdown; `K = 4` unexported `UnifiedNonceIssuer` shard actors dispensing unique monotonic `(slot=65534, seq)` values concurrently across H1 connections, H2 pooled workers, and H3 per-stream actors + cross-`BootKey.epoch` rejection, exhaustion & abandoned-tail burn; stale `ShutdownFlagFile` ignored on boot while post-boot sentinel triggers clean one-shot drain; kernel-probed Linux `io_uring` multishot UDP on/off tests covering **batch & truncation**, **multi-peer address association**, **provided-buffer ring exhaustion & recovery**, and **unauthenticated QUIC Initial saturation**
- **`tests/mvc/mvc_w6_telemetry_acr_test.aln`:** Live `/metrics` scrape over TLS/mgmt listener with valid/invalid/duplicate Bearer token & `preflight` Host allowlist; `ALIEN_ACR_MAX_MBOX >= 64` boot precondition rejection on sub-64 caps; deliberately stalled `TelemetryIngest` proving producer rings cap RAM at `PRODUCER-RING-MAX-BYTES = 64 KiB` per worker and drop locally before flush without overflowing `TelemetryIngest`'s mailbox while `TelemetryCtl` still answers `Scrape` immediately and `TelemetryStop` succeeds via the independent 2-slot stop-control / linked `acr-exit` stop path even under concurrent scrape bursts; >4 concurrent scrapes receiving `503 Retry-After: 1` without entering `TelemetryCtl`'s mailbox; background stats poller refreshing `MvcRepo`/`StreamBroker` asynchronously while scrapes serve cached snapshot immediately with ZERO scrape-time RPCs even when a reader/broker stalls for 2 s/5 s; `/mvc/_dev` 6-layer verification (`404` when `dev-mode = nil`, boot reject behind non-empty `TrustedProxyCfg` or `https://`, `403` on any `X-Forwarded-*`/`Forwarded`/`X-Real-IP`/`Via` header even from loopback, atomic `O_CREAT|O_EXCL` `0600` token replacing a pre-existing `0644` file, `POST /mvc/_dev/auth` with `X-Mvc-Dev-Token` + empty body bypassing `mvc-pre-verify-session` while enforcing `session-origin-ok-p`, `401` without token/cookie, `200` with token/cookie + CSP + `no-store`)
- **`tests/mvc/mvc_w6_storage_mail_acr_test.aln`:** Bounded `storage-upload-webreq!` across H1, TLS H1, H2, and H3 verifying pre-body `413` on H1/TLS H1, pre-buffer `RST_STREAM(CANCEL)` via `acr-h2-serve-transport-opts` on H2, and H3's `4 MiB` accepted-body `413` separately from H3's `2 * max-body-bytes + 64 KiB` per-connection transport buffering budget (`H3_EXCESSIVE_LOAD`); opt-in H1 pre-body upload hook (bearer auth or pre-body `X-CSRF-Token` check before body, exact head-prefix handoff without byte loss/duplication, mid-stream `413`, concurrency cap, aggregate staged-disk quota enforcement & release, partial-part cleanup, exact `content-length` framing); authorized read gate + atomic monotonic `MvcRepo` `next-blob-gen` generation-specific `(tenant-ns, sha256, gen-id)` deletion surviving a concurrent identical-content re-upload with zero cross-upload deletion hazard; `LocalFsStore` `O_CREAT|O_EXCL|O_NOFOLLOW` no-overwrite create (`-EEXIST` on duplicate key; zero replacement-capable rename) + leaf symlink `-ELOOP` + directory-replacement / invalid-root rejection + tamper digest mismatch + orphan sweeper; loopback S3 mock verifying exact SigV4 request target & headers; transactional outbox atomicity, immediate DLQ on SMTP `550` / HTTP `400`, `Retry-After` + jitter scheduling via `OpJobRetryAt`, crash-after-provider-acceptance at-least-once test, loopback SMTP multiline/partial-write/negative-reply tests, fail-closed `SmtpTlsStartTls`, and `/mvc/_dev/mailbox` escaped-source preview
- **`tests/web/webhook_acr_test.aln`:** Standalone delivery with zero `mvc` imports; `load-ca-or-system` fail-closed empty-CA test; stable `X-Alien-Webhook-Id` across retries & DLQ replays + `X-Alien-Signature` + dual-key rotation + concurrent duplicate delivery dedup test; DNS-rebinding test verifying actual TCP/TLS destination IP & RFC 6066 SNI rules; >16 DNS answer rejection; cross-origin `307` redirect rejected while optional same-origin `307` re-validates SSRF; PID-monitored `WebhookBreakerPool` recovering cleanly when a half-open probe crashes; slow-loris / infinite-header receiver verifying that the **response read-loop cutoff** terminates at the monotonic `attempt-dl` via `acr-tls-read` (explicitly distinct from the **outer attempt return time**, which reflects `acr_tls`'s fixed 10 s timeout on `ClientHello`/`Finished` handshake writes, per-chunk flush batches, and `close_notify` when a peer stalls TCP writes); `200 OK` headers followed by oversized body, premature EOF, or body-read timeout ALL returning `WebhookDelivered` with truncated/empty snippet (NEVER retried!); `webhook_job.aln` live key rotation (`!e` lookup), immediate DLQ on `400`/SSRF, and SSRF-rechecking DLQ replay preserving stable `X-Alien-Webhook-Id`
- **`tests/web/fuzz_w6_hostile_test.aln`:** Deterministic seeded fuzzing (1,000+ iterations each): arbitrary multipart chunk splits + hostile boundaries, polyglot file headers + post-512B invalid UTF-8, RFC 5322 / SMTP command / SASL injection corpus, `X-Alien-Signature` + `X-Alien-Webhook-Id` parser corpus, obfuscated IP/IPv6-bracket/URL SSRF corpus, verifying zero crashes, zero bypasses, and bounded memory
