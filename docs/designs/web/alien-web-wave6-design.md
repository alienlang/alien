# AlienWeb + AlienMVC Wave 6: Production Batteries Design Specification

> **Status:** Shipped / Archived Historical Design Record (v4.2 unanimously approved and landed on `main`; extended by [Wave 7](alien-web-wave7-design.md) and [Wave 8](alien-web-wave8-design.md); see live docs in [`docs/web.md`](../../web.md) and [`docs/mvc.md`](../../mvc.md)).
> **Related docs:** [AlienMVC Design](alien-mvc-design.md), [AlienMVC User Guide](../../mvc.md), [Universal AlienMVC Design](alien-mvc-universal-design.md), [AlienWeb Design](alien-web-design.md), [AlienWeb User Guide](../../web.md), [Wave 7 Design](alien-web-wave7-design.md), [Wave 8 Design](alien-web-wave8-design.md)

---

## 1. Executive Summary, Goals & Non-Goals

### 1.1 Production Readiness Gap on Top of Existing Foundations

Adds four strictly opt-in production batteries on top of AlienWeb (`lib/web/`) and AlienMVC (`lib/mvc/`):
1. **Opt-in Unified H1/H2/H3 Transport, Single-Owner Drain & Trusted-Proxy:** `lib/mvc/transport_core.aln` (pure) + `lib/mvc/adapters_mods/app_unified.aln` (`--acr`), keeping plain H1 `mvc.app` free of TLS/H2/QUIC imports.
2. **Bounded Observability & Hardened Dev Inspector:** `lib/mvc/telemetry_core.aln` (pure) + `lib/mvc/telemetry.aln` (`--acr`), W3C `traceparent`, Prometheus `/metrics` (`<= 2,311` series across 15 families), and 6-layer hardened `/mvc/_dev`.
3. **Verified Uploads & Transactional Outbox Mailer:** `lib/mvc/storage_core.aln` / `storage.aln` (pre-body caps, magic-byte validation, AWS S3 SigV4, `LocalFsStore`) and `lib/mvc/mail_core.aln` / `mail.aln` (lease-fenced transactional outbox, header-injection defenses, closed `SmtpTlsMode`).
4. **Standalone Reliable Signed Webhooks:** `lib/web/webhook_core.aln` (pure, zero `web.proxy`/`mvc` imports), `lib/web/webhook.aln` (`--acr`), and `lib/mvc/webhook_job.aln`.

### 1.2 Explicit Non-Goals & Architectural Boundaries

Strict crypto boundary (zero edits to `lib/crypto*`/`webauth*`/`acr_tls*`, static ban on `acr-tls-connect-insecure`), pure `--caps none` cores, zero `src/` edits, Wave R0 caps (`<= 2,000` LOC/file, `<= 150` LOC/fn, 0 waivers), and `MvcAppCfg` kept at 19 fields so default H1 `defapp` has zero bloat.

---

## 2. Battery 1: Opt-In Unified H1/H2/H3 Transport, Single-Owner Drain & Trusted-Proxy

### 2.1 Architecture & Separation from Plain H1 `mvc.app`

Default H1 `mvc.app` stays unchanged with zero TLS/H2/QUIC imports; opt-in `mvc-serve-unified` composes `MvcTransportCfg` + `UnifiedServerCfg` + `UnifiedMvcOpts` around one shared `DrainCoord`.

### 2.2 Pure Transport Config & Peer-IP Helpers (`lib/mvc/transport_core.aln`, `--caps none --strict-types`)

Pure canonical `https://` origin validation, port stripping (`mvc-strip-peer-port`), loopback predicates (`mvc-peer-is-loopback-p`), and proxy CIDR extraction helpers.

### 2.3 Additive Public Seams in `app.aln`, `unified.aln`, `tls_split.aln`, `acr_h2.aln`, `h3_server.aln`, `acr_h3.aln`

Additive seams exposing deferred-port boot (`mvc-runtime-boot-no-listeners`), external `DrainCoord`, and pre-body upload hooks without altering default single-protocol callers.

### 2.4 True Single-Owner Bounded Drain & Honest Two-Phase Timing Contract

Single authoritative `DrainCoord` closes admission atomically, signals SSE connections (`SubStop`), and awaits bounded in-flight request drain before stopping workers and DB.

### 2.5 CIDR-Validated Trusted-Proxy Client IP Extraction

Extracts client IP from forwarded headers strictly when `peer-addr` matches an operator-configured `TrustedProxyCfg` CIDR (ignoring forwarded headers when peer is empty or untrusted).

---

## 3. Battery 2: Bounded Observability & Hardened Dev Inspector

### 3.1 Architecture, Acyclic Dependencies & Strict Purity Split

Separates pure `telemetry_core.aln` (counters, histogram buckets, W3C `traceparent` parsing/formatting, CIDR allowlist) from `--acr` aggregator `telemetry.aln` (zero `mvc.app` import).

### 3.2 Strictly Bounded-Cardinality Metrics Catalog (15 Families, `<= 2,311` Series)

Pre-declared finite label sets across 15 Prometheus metric families (HTTP requests/latency/status, DB txns, jobs, SSE streams, mailbox depths) capped strictly at `<= 2,311` series so attacker paths/headers can never blow up cardinality.

### 3.3 Data Structures, Bounded Ingestion, Non-Blocking Scrape & W3C Trace Contract

Fixed-size atomic/actor metric tables with bounded ingestion, non-blocking TLS-gated `/metrics` Prometheus scrape, and W3C `traceparent` propagation with zero `tracestate` reflection.

### 3.4 Hardened `/mvc/_dev` & `/mvc/_dev/mailbox` 6-Layer Security Contract

Off by default; requires explicit dev opt-in, loopback bind, operator authentication, CSRF/origin checks, `Cache-Control: private, no-store`, and secret-redacted inspection views.

---

## 4. Battery 3: Verified Uploads & Transactional Outbox Mailer

### 4.1 Verified Uploads (`lib/mvc/storage_core.aln` & `lib/mvc/storage.aln`)

#### 4.1.1 Honest Bounded Upload Architecture (Two Explicit Entrypoints)

Provides bounded buffered `storage-upload-webreq!` (enforcing pre-body `413` on H1, `RST_STREAM(CANCEL)` on H2, and `4 MiB` cap on H3) alongside explicit streaming/object-store hooks.

#### 4.1.2 Pure Core (`lib/mvc/storage_core.aln`, `--caps none --strict-types`) & Safe Serving Contract

Pure filename/key sanitization, MIME/magic-byte verification, SHA-256 content addressing, `MemStorePure`, and safe serving headers (`Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`).

#### 4.1.3 Full AWS S3 SigV4 Canonicalization (`storage_core.aln`)

Pure AWS S3 Signature Version 4 canonical request, string-to-sign, and signing-key derivation over `crypto/{sha256-hex,hmac-sha256}`.

#### 4.1.4 Honest `LocalFsStore` POSIX Threat Model & Hygiene (`storage.aln`)

Writes to temp files with atomic rename inside an operator-owned single-writer root, rejecting path traversal and symlinks (noting host POSIX multi-writer dirfd limits honestly).

### 4.2 Transactional Outbox Mailer (`lib/mvc/mail_core.aln` & `lib/mvc/mail.aln`)

#### 4.2.1 Additive Lease-Fenced Job Completion API (`model.aln` & `job.aln`)

Enqueues mail jobs inside the app's DB transaction with lease-fenced completion, exponential backoff (`retry-at`), and DLQ routing so mail never sends for rolled-back transactions.

#### 4.2.2 Pure Core (`lib/mvc/mail_core.aln`, `--caps none --strict-types`) & Complete Injection Defenses

Pure RFC 5322/5321 address and header validation rejecting CR/LF/NUL header injection, SMTP dot-stuffing, and bounded MIME body encoding.

#### 4.2.3 Closed `SmtpTlsMode` ADT (No User-Closure STARTTLS Seam)

Closed `SmtpTlsMode` ADT enforcing implicit TLS (`SMTPS` via `acr-tls-connect-ca`) and failing closed on unsupported mid-stream `STARTTLS` until `acr-tls-connect-fd` lands.

---

## 5. Battery 4: Standalone Reliable Signed Webhooks (`lib/web/webhook.aln`)

### 5.1 Strictly Pure Layering (Zero `web.proxy` in Pure Core; Zero `mvc` in `web.webhook`)

`lib/web/webhook_core.aln` (`--caps none`, zero `web.proxy`/`mvc` imports) holds URL/SSRF validation, signing/verification, backoff, and breaker logic; `lib/web/webhook.aln` (`--acr`) executes deliveries; `lib/mvc/webhook_job.aln` bridges optionally to `mvc.job`.

### 5.2 Authenticated Delivery ID, Dual-Key Rotation, Eager `ct-eq` & Replay Deduplication

Stable signed `X-Alien-Webhook-Id` across retries/DLQ replays + `X-Alien-Signature` (`HMAC-SHA256` over `id.t.payload`) with dual-key rotation windows, eager constant-time `ct-eq` verification, and bounded replay deduplication.

### 5.3 Hardened 5-Stage SSRF Egress Defense & Shared System-CA Helper

Enforces 5-stage SSRF defense (`webhook-validate-url`, DNS resolution, private/loopback/link-local/IMDS CIDR rejection, pinned literal IP dialing, per-redirect re-validation) and fail-closed `web.tls_trust/load-ca-or-system`.

### 5.4 Circuit Breaker Lifecycle, Bounded Deadlines, `2xx` Truncation & Job Adapter

Per-destination circuit breaker (`Closed`/`Open`/`HalfOpen`), absolute delivery deadlines, bounded response truncation, jittered exact-integer backoff, and optional `mvc.job` persistence.

---

## 6. Security Threat Model & Formal Verification Obligations

### 6.1 End-to-End Threat Model

Mitigates SSRF/DNS rebinding, webhook signature replay/forging, SMTP/header injection, upload path traversal/OOM, metrics cardinality DoS, `/mvc/_dev` exposure, and unauthenticated proxy spoofing.

### 6.2 Lean 4 Formal Verification Obligations (`bench/verify/web/AlienWebWave6Safety.lean`)

Verified seven Init-only Lean 4.36.0 models (`W6-M1..W6-M7`) under `make verify-wave6` (`verify:` in `Makefile`, `0 sorry`) covering drain state machine, bounded metric cardinality, upload key/MIME validation, SMTP injection rejection, webhook signature/replay windows, SSRF CIDR policy, and circuit breaker transitions.

---

## 7. Implementation Phases, File Map & LOC Budgets

### 7.1 Wave R0 File Map & LOC Budgets

All new and edited Wave 6 modules (`transport_core`, `app_unified`, `telemetry_core`, `telemetry`, `storage_core`, `storage`, `mail_core`, `mail`, `webhook_core`, `webhook`, `webhook_job`, `tls_trust`) landed within `<= 2,000` LOC (`0` ratchet waivers).

### 7.2 Phased Delivery Plan

Landed across Phases W6.0 through W6.5 on `main` (followed by [Wave 7](alien-web-wave7-design.md) and [Wave 8](alien-web-wave8-design.md)).

---

## 8. Comprehensive Test, Fuzz & Chaos Verification Plan

### 8.1 Pure Unit Suites (`--caps none --strict-types`, Zero Sockets/Disk)

Pure suites covering `transport_core`, `telemetry_core`, `storage_core` (incl. AWS SigV4 vectors), `mail_core`, and `webhook_core` wired into `tests/web/run_web_tests.aln` and `tests/mvc/run_mvc_tests.aln`.

### 8.2 Full-Stack ACR Integration, Hostile Fuzz & Chaos Suites (`--acr --strict-types`)

Full-stack unified TLS/H2/drain, `/metrics` + `/mvc/_dev` hardening, upload/outbox/webhook delivery, hostile fuzzing, and `make verify-wave6`.
