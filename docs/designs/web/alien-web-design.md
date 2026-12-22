<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-web-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../assets/alien-web-icon.svg">
    <img src="../../assets/alien-web-icon.svg" alt="AlienWeb icon" width="44">
  </picture>
</p>

# AlienWeb: Pure-Alien Web, Live Views & Typed RPC Server for ACR and AlienDB (`web`)

- **Status**: Draft v2.4 (Unanimously Approved across multi-reviewer design audit)
- **Scope**: Opt-in extension (`lib/web/`, `lib/acr_huff.aln`, `tests/web/`, `bench/web/`, `bench/verify/web/`, `docs/designs/web/alien-web-design.md`) plus isolated Phase 0 compiler/protocol prerequisites (`lib/acr_h3.aln` QPACK Huffman decoding; `--acr` support for `--caps` and `--check-contracts`)
- **Core Alien Impact**: **Zero stock cost** (zero bytes added to default non-ACR Alien builds, embedded stdlib, or static ELF64 binaries unless explicitly imported or enabled; gated by unimported build binary byte-parity check)
- **Claim Discipline**: This document explicitly separates **Present** (already verified in this repository), **Proposed** (to be implemented in Milestones M0-M3), and **Measured** (populated only after running reproducible benchmarks).

---

## 1. Motivation, Goals & Non-Goals

Mainstream web backends split across separate processes and toolchains: a proxy for TLS/HTTP/2/HTTP/3, an application runtime for routing/HTML/WebSockets, an external IDL compiler for RPC, a separate browser SDK, and a network serialization hop to the database or data warehouse.

**AlienWeb (`web`)** provides a cohesive, **100% pure Alien (`.aln`)** web, HTML, reactive live-view, and typed RPC server built directly on Alien's **ACR** M:N green-actor runtime (`lib/acr_*.aln`). It compiles to a single static zero-libc executable alongside **AlienDB** (`lib/db/*`, companion workstream) and **AlienDW** (columnar data warehouse companion workstream), or scales across nodes over `acr_cluster` and TLS 1.3.

### Present Foundation in This Repository
- **Transport & concurrency (`lib/acr_*.aln`)**: `acr_net` (`epoll`, opt-in `io_uring`, Darwin `kqueue`, `sendfile(2)`/`splice(2)`), `acr_tls` (pure-Alien TLS 1.3 with ChaCha20-Poly1305 / AES-128-GCM, X25519, Ed25519/P-256/RSA-PSS, ALPN, mTLS, `KeyUpdate`, PSK resumption), `acr_http` (HTTP/1.1 + HTTPS server/client, `SO_REUSEPORT` multi-acceptor support, bounded lingering close, static `GET /bench` HTTP/1.1 baseline in `bench/acr/conc_bench/`), `acr_h2` (RFC 9113 HTTP/2 + HPACK + Huffman codec), `acr_quic` + `acr_h3` (RFC 9001 QUIC/HTTP/3 + Lean 4 `QuicH2Safety.lean`), `acr_ws` (RFC 6455 WebSocket/WSS), `acr_grpc` + `acr_proto` (unary and server-streaming gRPC over a trailer-capable H2 engine), `acr_session` (session-type descriptors, `SessionPeer`, `BoundedChan`, `session-call` + Lean 4 `SessionSafety.lean`), `acr_supervisor`, `acr_otp`, `acr_qos`, `acr_reload`, `acr_cluster`, `acr_linear`, `acr_observer`, `acr_chaos`.
- **Pure codecs & auth (`lib/*.aln`, `--caps none --strict-types`)**: `http1`, `template`, `markdown`, `uri`, `webauth`, `deflate`, `sjson`, `json`, `jsonrpc`, `graphql` (lexer/parser/validator/cost-analyzer), `protobuf`, `cbor`, `msgpack`, `sse`, `crypto`, `cidr`.
- **Multi-target Wasm**: `--target wasm32-unknown-unknown` (`wasm32-web`) emits standalone `.wasm` modules with `export-c`, `alien_wasm_alloc`, coalescing `alien_wasm_free`, `alien_last_error`, and a growable host exchange arena (4 MiB initial, up to 256 MiB instance cap in `src/xa_be_wasm.aln:3107-3214`).

### Primary Goals (Proposed)
1. **100% Pure `.aln` Implementation & Pure-Alien RPC**:
   - Zero C sidecars, zero external C/Rust/Go libraries, zero external IDL compilers.
   - **`defservice` pure-Alien RPC**: Declare typed services once in `.aln` using native structs/ADTs, checked refinement invariants, and explicit data-authority handles (`DbReadCap` / `DbWriteCap`, plus real Alien effect annotations). One declaration generates:
     1. **Direct in-process dispatch** (zero serialization, zero socket hop);
     2. **Pure-Alien binary RPC (`ALNR` v1 + `ABV1`)** over HTTP (`POST /aln-rpc/...`) or raw multiplexed TLS 1.3 (loopback/Unix-socket cleartext allowed for local IPC), plus `acr_cluster` TLS bridges;
     3. **Pure-Alien browser RPC client** compiled with `--target wasm32-web`, sharing the exact `.aln` types, validators, and `ABV1`/`ALNR` v1 codecs;
     4. **External projections**: gRPC (`acr_grpc` unary + server-stream in M1; client/bidi stream in M2), JSON-over-HTTP RPC + REST + OpenAPI 3.1 JSON (`sjson`), JSON-RPC 2.0 (`jsonrpc`), and cost-bounded GraphQL resolver dispatch (`graphql`).
2. **ACR Protocol Discipline**:
   - Build streaming RPC, incremental HTTP bodies, live views, and database/warehouse subscriptions on `acr_session` protocol graphs (`Protocol`, `protocol-dual`, `protocol-deadlock-free-p`), `BoundedChan` / `SessionPeer` credit flow control, mailbox-independent cancellation, `acr_supervisor` crash isolation, `acr_qos` admission control, and `acr_observer` diagnostics.
3. **XSS-Safe HTML Engine & Reactive Live Views**:
   - Closed, immutable `HtmlNode` ADT rendered through a strict HTML5 context-aware serializer (`resp-html` sole safe HTML response builder), paired with compile-time macro folding for validated static chunks and single-buffer `!strbuf` streaming.
   - Pure functional live-view reducers mounted over supervised ACR actors with authenticated WebSocket/SSE transports and commit-atomic, gap-safe reactive DB subscriptions.
4. **Native Integration with AlienDB & AlienDW**:
   - Decoupled typed data-source adapter (`lib/web/data.aln`) supporting MVCC snapshot queries, strictly serializable or bounded-retry SI writes, entity-link graph leader/follower caches, commit-atomic reactive CDC subscriptions, and columnar streaming batches (for AlienDW analytics dashboards and RPC endpoints).
5. **Head-to-Head Competitive Benchmarking**:
   - Fair, matched-semantics benchmark suites (W1-W8) against Go, Node.js v24, C `-O3`, and (where installed) Bun, Rust, and Erlang/OTP. Every measured performance gap triggers profiling and general-purpose optimization until AlienWeb meets or beats matched baselines or hits a documented hardware/algorithmic ceiling.

### Explicit Non-Goals
- No C/C++/Rust FFI bindings or external reverse proxy required.
- No 0-RTT early data on non-idempotent requests (never accepted across any milestone, eliminating replay hazards).
- No HTTP/2 or HTTP/3 server push (disabled/rejected per RFC 9114 best practices).
- No dynamic untrusted native code upload over any web listener.
- No browser-compatible HTTP/3 claim in M0/M1: `lib/acr_quic.aln` currently uses ChaCha20-Poly1305 Initial packets and a compact raw-key handshake (Alien-to-Alien only, not RFC 9001 AES-128-GCM Initial + TLS 1.3 X.509). Public `Alt-Svc: h3` advertisement stays disabled until full RFC 9001 browser interoperability passes independent `curl --http3` / browser gates (deferred to M3+).
- No automatic ACME certificate client in M0/M1.
- No claim that static `--caps` replaces an OS sandbox (static caps enforce compile-time source-level effect discipline; OS isolation uses `--safe-jit` / seccomp / container boundaries).

---

## 2. System Architecture

```text
+--------------------------------------------------------------------------------------+
|                       Clients (Browsers, Mobile, Services, CLI)                      |
|  HTML & Live Views (H1/H2 + WS/SSE) | Browser wasm32-web (.aln) | ALNR v1 / gRPC /   |
|                                     |                           | JSON / GraphQL     |
+-------------------+---------------------------------------------+--------------------+
                    |                                             |
                    v                                             v
+--------------------------------------------------------------------------------------+
|             UNIFIED MULTI-PROTOCOL ACR FRONTEND (lib/web/server.aln)             |
|  * TCP/TLS 1.3 Listener (SO_REUSEPORT x N acceptors, single-owner TLS split actors)  |
|  * ALPN Dispatch: "h2" -> streaming trailer-capable H2 engine (web/h2_srv.aln)       |
|                   "http/1.1" -> H1.1 keep-alive + WS upgrade / SSE stream            |
|  * Alien-to-Alien HTTP/3 over QUIC (acr_h3 + shared lib/acr_huff.aln QPACK Huffman)  |
|  * Separate ReqBody (readable) & RespBody (writable) with incremental <=64 KiB chunks|
+-----------------------------------------+--------------------------------------------+
                                          |
                                          v
+--------------------------------------------------------------------------------------+
|           PURE FUNCTIONAL CORE (--caps none --strict-types, standalone verified)     |
|  * Static HAMT + Compressed Radix Trie Router (typed params, conflict check, 405)    |
|  * Effect-Polymorphic Middleware (!e single-var; time/entropy injected from shell)   |
|  * Closed HtmlNode ADT & Context Automaton Serializer (resp-html sole safe sink)     |
|  * Pure Live-View Reducer (mount / handle-ev / handle-info / render + keyed patches) |
|  * Pure-Alien RPC Core (defservice macro, ALNR v1 + ABV1 bounded codec, OpenAPI 3.1) |
+-----------------------------------------+--------------------------------------------+
                                          |
                                          v
+--------------------------------------------------------------------------------------+
|             ACR PROTOCOL & OPERATIONS SHELL (--acr, supervised green actors)         |
|  * acr_session: Protocol duality descriptors, SessionPeer, BoundedChan + cancel      |
|  * acr_supervisor + acr_otp: connection/live-view supervision, commit-atomic CDC     |
|  * Sharded rate limiter + coordinated socket-table & byte/actor admission budgets    |
|  * Authenticated loopback/Unix-socket control plane (acr_reload prelinked + observer)|
+-----------------------------------------+--------------------------------------------+
                                          |
                                          v
+--------------------------------------------------------------------------------------+
|             DATA INTEGRATION LAYER (lib/web/data.aln + db_aliendb.aln)           |
|  * Minted, tenant/principal-bound DbReadCap / DbWriteCap authority handles           |
|  * Owner-monitored, reader-fenced MVCC snapshot leases with TTL watchdog             |
|  * Subscribe-first per-shard watermark CDC resync (atomic commit batches + prev_tx)  |
|  * AlienDB (DbSnap/DiskDb/ALNR sessions) & AlienDW (columnar batch stream) adapters  |
+--------------------------------------------------------------------------------------+
```

### 2.1 Pure Core vs. Impure ACR Shell & Entropy/Time Injection
All parsing, routing, middleware logic, HTML serialization, live-view state reduction, `ALNR` v1 / `ABV1` codecs, and OpenAPI generation live in pure modules (`--caps none --strict-types`). Operations requiring wall-clock time (`now-unix`, `now-ms`) or cryptographic randomness (CSP nonces, CSRF secrets, session nonces, ticket keys) never call ambient `!io` inside pure modules; instead, the ACR shell passes an explicit `ReqEnv` record (`now-unix`, `now-ms`, `csprng-nonce-32`) obtained from OS entropy (`getrandom`/`/dev/urandom`) and monotonic/wall clocks.

### 2.2 Modular Ownership & Repo Coordination
- `lib/acr_http.aln` is intentionally left untouched while held by concurrent workstreams. AlienWeb builds its own modular H1/H2/TLS-split web frontend under `lib/web/`, reusing verified codecs and low-level reactor primitives (`acr_net`, `acr_tls`, `acr_h2` frame/HPACK codecs, `acr_ws_wire`, `acr_proto`, `acr_session`, `acr_supervisor`, `acr_otp`, `acr_qos`, `acr_cluster`, `acr_linear`, `acr_chaos`).
- Shared RFC 7541 Appendix B Huffman coding lives in `lib/acr_huff.aln` (core ACR namespace, not `lib/`, so core `lib/acr_h2.aln` and `lib/acr_h3.aln` never depend on `lib/`).

---

## 3. ACR Protocol Architecture

### 3.1 Session-Typed Protocols (`lib/acr_session.aln`)
Multi-step actor interactions declare explicit `acr_session/Protocol` finite automata verified at startup with `protocol-deadlock-free-p` and formally modeled in `bench/verify/web/AlienWebSafety.lean`:

1. **Unary RPC (`proto-rpc-unary`)**: `[0: Send 'RpcReq -> 1, 1: Recv 'RpcResp -> 2, 2: End]` and its dual `(protocol-dual proto-rpc-unary)`.
2. **Server-Streaming RPC (`proto-rpc-server-stream`)**: `[0: Send 'RpcReq -> 1, 1: Offer(left=2, right=3), 2: Recv 'StreamItem -> 1, 3: Recv 'StreamEnd -> 4, 4: End]` and dual.
3. **Client-Streaming RPC (`proto-rpc-client-stream`)**: `[0: Select(left=1, right=2), 1: Send 'StreamItem -> 0, 2: Send 'StreamHalfClose -> 3, 3: Recv 'RpcResp -> 4, 4: End]` and dual.
4. **Bidirectional Streaming (`proto-rpc-bidi`)**: Paired inbound and outbound bounded lanes with explicit cancel propagation.
5. **Live-View Session (`proto-live-session`)**: Client transport <-> live-view actor over paired inbound event and outbound patch queues with monotonic revision numbers.
6. **Database/Warehouse Transaction & Stream (`proto-data-txn`, `proto-data-stream`)**: Unary snapshot/txn call or interactive `Offer`/`Select` streaming cursor.

**Operational Constraints & Mitigations**:
- `protocol-deadlock-free-p` checks descriptor compatibility and positive capacity, NOT callback linearity or runtime termination (`lib/acr_session.aln:564-568`). AlienWeb therefore wraps every protocol transition in generated state-machine combinators (so user handlers cannot send out-of-order frames) and enforces deadlines via a supervisor/watchdog actor that terminates stalled handlers via `exit-actor` (which cancels `ST_WAITING_IO` and interrupts actor execution without requiring mailbox space, remaining effective even under full mailboxes!).
- `SessionPeer` mailbox occupancy is bounded by `capacity + 2` (`lib/acr_session.aln:140-143`, proved in `bench/verify/acr/SessionSafety.lean:21-24`). Default `SessionPeer` credit window is `2` when `ALIEN_ACR_MAX_MBOX <= 8` (fitting `ALIEN_ACR_MAX_MBOX = 4` safely), scaling up to `8` only when `ALIEN_ACR_MAX_MBOX >= 32`. Dedicated protocol actors never share mailboxes with unrelated traffic.
- `BoundedChan` spawns 2 helper actors (coordinator + private consumer) and takes ~3 message hops per send. Therefore:
  - **H1.1 buffered requests/responses** (`ReqBytes` / `RespBytes`) run inline on the connection actor with **0 extra actors** and **0 `BoundedChan` overhead**.
  - **H2 / multiplexed `ALNR` v1 streams** use a connection-owned bounded ring/credit queue (`StreamQueue`, 0 extra coordinator actors per stream) for normal flow control, reserving full `BoundedChan` / `SessionPeer` actors for cross-actor handler pipelines, long-lived streaming RPCs, and live views. Per-stream actor and message cost is measured and reported in benchmarks.

### 3.2 Supervision, Admission Control, Hot Reload & Admin Control Plane
- **Failure Containment (Pre-Commit vs. Post-Commit)**:
  - Handlers marked `:isolated t` (or streaming/live-view/quota-guarded routes) execute in a monitored child actor (`rt_acr_actor_catch` containment). Inline H1.1 fast-path handlers execute inside a coarse `xa-try` boundary on the connection actor.
  - **Pre-commit crash** (before response status/headers are written to the socket): return clean `500 Internal Server Error` (HTTP) or `INTERNAL` (`ALNR`/gRPC).
  - **Post-commit crash** (after headers or initial chunks are sent): hard-close TCP on HTTP/1.1 (never emit a forged clean `0\r\n\r\n` chunked EOF), emit `RST_STREAM(INTERNAL_ERROR)` on H2, or emit `RESP_ERR(INTERNAL)` (mandatory `FIN`, sole terminal frame) on raw `ALNR` v1.
- **Admission Control & QoS (`acr_qos` + Explicit Accounting)**:
  - Because `acr_qos` heap quotas rely on explicit `qos-charge` calls (`lib/acr_qos.aln:2-6`) and lane names are `:high`/`:normal`/`:low`, AlienWeb performs explicit byte/connection/stream admission accounting at accept and frame-ingress boundaries BEFORE allocating request structures, and integrates optional `acr_qos` lane dispatch (`--acr-rt-qos`) with explicit `qos-charge` on body/decode allocations.
- **Hot Reload (`acr_reload`, Prelinked Versions Only)**:
  - `reload-load-xao-version` registers XAO manifests only (`lib/acr_reload.aln:1041-1055`); it does not dynamically load machine code at runtime. In M1, hot reload switches atomically across **prelinked behavior generations** (`V -> V+1`) published on a generation holder: new requests/streams bind to `V+1`, existing requests drain on `V` within `drain_timeout_ms`, and long-lived live views receive a graceful `LiveReload` reconnect directive.
  - Canary rollback reverts routing for subsequent requests only; it **never replays** already-committed or non-idempotent mutating requests.
  - **No code/manifest upload endpoint is ever mounted on any public web listener.**
- **Admin Control Plane (`acr_observer` + Reload Control)**:
  - Disabled by default. When opted in, binds strictly to an authenticated Unix domain socket (`0600`) or loopback (`127.0.0.1`) requiring a constant-time verified bearer token for BOTH reads and writes. `allow-kill` defaults to `nil` (fail-closed) and admin tokens are never embedded into unauthenticated HTML responses.
- **Distinct Local vs. Remote Execution Paths**:
  - AlienWeb separates three explicit call tiers in APIs and benchmarks:
    1. **Direct in-process call** (same actor/binary, 0 copies);
    2. **Local ACR actor call** (cross-heap message copy, or optional x86-64 `acr_linear` `mremap` move strictly for unique `!i64-vec`/`!f64-vec >= 64 KiB` with transparent copy fallback);
    3. **Authenticated remote RPC** (`ALNR` v1 over TLS 1.3 or `acr_cluster` pinned TLS bridge, with explicit network framing and latency).

---

## 4. Unified Multi-Protocol Transport Layer & Security Boundaries

### 4.1 Separate Readable `ReqBody` and Writable `RespBody` (`lib/web/types.aln`)
Request and response bodies are distinct ADTs with strict single-owner polarity and one consistent size table:

- **Buffered `ReqBytes` / `RespBytes`:**
  - **Default Limit:** `1 MiB`
  - **Hard Ceiling:** `4 MiB`
  - **Mechanism:** Contiguous `str`, inline fast path, 0 channel overhead
- **Streaming `ReqStream` / `RespStream`:**
  - **Default Limit:** `64 KiB` chunks, `512 KiB` window
  - **Hard Ceiling:** Route-configured `:max-total-bytes` (`> 64 MiB` safe)
  - **Mechanism:** Incremental chunk queue/channel; never concatenates full body into one `str`
- **Static `RespAsset`:**
  - **Default Limit:** Manifest-bounded
  - **Hard Ceiling:** File size
  - **Mechanism:** Closed operator manifest handle (`VerifiedAsset`), `sendfile(2)` on plain H1.1 or `64 KiB` chunked reads on TLS/H2

```lisp
(data WebProto (ProtoH1) (ProtoH2) (ProtoH3) (ProtoAlnr) (ProtoLocal))

(data ReqBody
  (ReqEmpty)
  (ReqBytes (data str))
  (ReqStream (reader StreamReader)))  ; single-owner pull handle + cancel

(data RespBody
  (RespEmpty)
  (RespBytes (data str))              ; rejects text/html, application/xhtml+xml, image/svg+xml unless resp-raw-html-unsafe
  (RespHtml  (node HtmlNode))         ; sole safe HTML response body variant!
  (RespStream (writer StreamProducer))
  (RespAsset (asset VerifiedAsset)))  ; operator-verified immutable static asset handle
```

**Incremental Streaming & Early-Return Rules (Per Protocol)**:
- When a request exceeds the buffered threshold (or a route sets `:stream-req t`), the ingress reader streams `<= 64 KiB` chunks incrementally as the handler pulls them (credit tied strictly to consumption).
- If a handler returns early (e.g., `401`/`413`) without draining `ReqStream`:
  - **HTTP/1.1**: immediately stop reading; keep-alive connection reuse is permitted **only if the complete framed request body was consumed** (exact `Content-Length` reached or chunked terminal `0\r\n\r\n` plus trailers reached) within `max_drain_bytes` (`64 KiB`). On any incomplete drain, send the response with `Connection: close` and close the TCP socket immediately (zero deadlock and zero framing desync).
  - **HTTP/2**: send response headers/body (`END_STREAM`) followed by `RST_STREAM(NO_ERROR)` if the client stream has not yet reached `END_STREAM`.
  - **HTTP/3 (Alien-to-Alien)**: send response headers/body (`FIN`), send QUIC `STOP_SENDING(H3_NO_ERROR)` on the client stream if not yet FINed, and discard any trailing inbound stream data.
  - **Raw multiplexed `ALNR` v1**: send `RESP_ERR(FIN)` (or `RESP_OK(FIN)`) and transition the stream to **`DRAINING_EARLY`** (granting zero further credits; silently discarding at most the exact remaining **previously granted C->S `(item_credits, byte_credits)`** already in flight on the wire until client `FIN`/`CANCEL` transitions the stream to `CLOSED`). If the client exceeds its previously granted C->S credit window, emit `GOAWAY(PROTOCOL_ERROR)` and close the connection.
- **Hot-Path Allocation Discipline**:
  - `WebReq` uses a compact slice-backed `HeaderView` (zero per-header HAMT allocation on the fast path; lazy lookup) and a small-vector `(vec (pair str str))` for captured route params (0-4 entries; zero per-request HAMT allocation).

### 4.2 Single-Owner TLS 1.3 Split, Socket Lifetime & ALPN Dispatch (`tls_split.aln`, `h2_srv.aln`)
1. **Structural Single-Owner Nonce Safety & Socket Lifetime**:
   - Immediately after `acr-tls-accept-fd-opts` (on `SO_REUSEPORT` x `N` acceptor actors, scaling multi-core TLS), `tls-split-consume` drops the combined `TLSConnection` inside one private constructor and creates two **disjoint** records:
     - `TlsReadHalf` (holds ONLY `fd` for recv, read key/IV/seq, `peer-cert`, `alpn`, unread plaintext buffer, and `writer-pid`);
     - `TlsWriteHalf` (holds ONLY `fd` for send, write key/IV/seq, cipher, and `reader-pid`).
   - Because `TlsReadHalf` has no write keys or write sequence numbers, no reader actor can emit an encrypted record or reuse a write AEAD nonce.
   - **Sole Close-Once Owner (`ConnSupervisor`), Crash Recovery & `KeyUpdate` Ordering**:
     - Neither `TlsReadHalf` nor `TlsWriteHalf` ever calls `net/acr-tcp-close(fd)` directly. Instead, a lightweight parent `ConnSupervisor` actor owns `(fd, budget_token)` as the **sole close-once owner** and monitors BOTH halves.
     - `TlsWriteHalf` is the sole serializer of all outbound TLS records (`AppData`, `KeyUpdate`, alerts, `close_notify`). Inbound `KeyUpdate` messages received by `TlsReadHalf` enqueue `(TlsKeyUpdateReq ...)` to `TlsWriteHalf`, which applies key rotation strictly in FIFO order between complete TLS records (never mid-record, never racing queued writes).
     - On normal EOF/error/crash of `TlsReadHalf`, it notifies `TlsWriteHalf` and exits (`DOWN`); `TlsWriteHalf` drains/aborts pending writes, emits best-effort `close_notify` when safe, and exits. On fatal/uncertain write error or crash of `TlsWriteHalf` (`DOWN`), `ConnSupervisor` immediately terminates `TlsReadHalf` via `exit-actor` (waking any blocked `ST_WAITING_IO` recv immediately).
     - `ConnSupervisor` calls `net/acr-tcp-close(fd)` **strictly once** and releases `budget_token` **strictly once** ONLY after confirming BOTH `TlsReadHalf` and `TlsWriteHalf` have exited (`DOWN`), eliminating all double-close, recycled-FD, and budget-leak races (including partial spawn failures).
2. **ALPN Dispatch (`alpn = '("h2" "http/1.1")`)**:
   - `"h2"` -> `lib/web/h2_srv.aln` (unified trailer-capable streaming HTTP/2 engine built on `acr_h2`'s RFC 9113 frame/HPACK codecs + strict pseudo-header/framing validation + Rapid Reset/CONTINUATION caps + HPACK never-index policy for `authorization`, `cookie`, `set-cookie`, `x-api-key`). Dispatches each stream by exact parsed media type (`type/subtype`, ignoring whitespace/params):
     - `application/grpc` or `application/grpc+proto` -> gRPC handler (unary & server-stream in M1; client/bidi in M2);
     - `application/x-alien-rpc` -> HTTP-encapsulated `ALNR` v1 unary/server-stream RPC;
     - All other requests -> Unified Web Router.
   - `"http/1.1"` or `""` -> Unified H1.1 keep-alive loop (with best-effort `acr-tls-close-notify` + bounded lingering drain on close).
     - **WebSocket Upgrade**: Validates RFC 6455 handshake + exact `Origin` allowlist, drains any already-decrypted pipelined bytes from `TlsReadHalf`'s read buffer into the `acr_ws_wire` frame reader BEFORE entering the WS loop, and runs full-duplex WS directly on the existing `TlsReadHalf`/`TlsWriteHalf` actors.
     - **SSE**: Writes `text/event-stream` headers (disabling buffering/compression), streams sanitized SSE frames (`\r`/`\n` split per WHATWG rules) with heartbeat comments and backpressure.

### 4.3 Phase 0 Prerequisites (Concrete & Honest)
1. **Shared RFC 7541 Appendix B Huffman Codec (`lib/acr_huff.aln`) + `lib/acr_h3.aln` QPACK**:
   - Extract the raw bit-level Huffman codec (independent of prefix-integer width so both HPACK `n=7` and QPACK `n=3`/`n=7` call `(acr-huff-decode raw max-out-bytes)`) into `lib/acr_huff.aln`.
   - Enforce RFC 7541 §5.2 strict padding (`<= 7` all-`1` bits, zero EOS symbol), pre-check remaining decoded field-section budget (name + value + 32B RFC overhead `<= max_field_section_size`) BEFORE allocating on BOTH literal names and literal values, and test differentially against RFC 7541 Appendix C vectors and fuzz inputs.
   - Keep `lib/acr_h3.aln` honestly scoped as **Alien-to-Alien HTTP/3 over QUIC** in M0/M1 (no `Alt-Svc: h3` sent to browsers until RFC 9001 AES-128-GCM Initial + TLS 1.3 X.509 QUIC lands in M3+).
2. **`--acr` Support for `--caps` and `--check-contracts` (Compiler Phase 0)**:
   - Update `xa-acr-front` (`src/xa_acr_pass.aln:1185-1197`, shared by x86-64 `src/xa_acr_compile.aln:324` and AArch64 `src/xa_acr_compile_a64.aln:664`) plus `tools/xa_cli.aln:9233-9237` to accept and enforce `caps-str` and `contracts-p` across all ACR compile modes (`packed`, `o2`, `coop`, `rt-qos`, x64, a64, actor-free delegation).
   - **Whole-Program Capability Profiles (Exact Alien Cap Names: `io`, `net`, `actors`, `fs-ro`, `fs`, `try`, `exec`, `jit`, `ffi`)**:
     - **Pure library & verification builds (non-ACR)**: `--caps none --strict-types --verify-native --verify`.
     - **Pure-actor DST builds**: `--acr --caps actors --check-contracts` (forbids `!io`, `!net`, `!fs-ro`, `!fs`, `!exec`, `!jit`, `!ffi`).
     - **Stateless Web/API Frontend (remote DB or Tier 0 `:memory:`)**: `--acr --caps io,net,actors,fs-ro,try --check-contracts` (forbids `!fs` writes, `!exec`, `!jit`, `!ffi` across the entire server binary).
     - **Colocated Durable Single Binary (embedded WAL Tier 1/2 AlienDB)**: `--acr --caps io,net,actors,fs-ro,fs,try --check-contracts` (adds `fs` for WAL/checkpoint persistence while still statically forbidding `!exec`, `!jit`, `!ffi`; weaker filesystem ceiling explicitly documented!).
   - Audit `xa-acr-front`'s `par-p` guard (`(null (xa-cmod-caps cmod0))`) and post-front ACR hook rewrites (`src/xa_acr_pass.aln:28-50`), add positive/negative tests (direct, indirect closure, macro-generated, contract failure), and gate on Stage-2 == Stage-3 fixed point + unchanged stock ELF byte-parity.
3. **TLS 1.3 Multi-Acceptor Scaling & Resumption (M1)**:
   - Wire `SO_REUSEPORT` multi-acceptor TLS listeners, profile pure-Alien X25519/Ed25519/ChaCha20-Poly1305/AES-128-GCM hot paths, and add 1-RTT stateless AEAD `NewSessionTicket` resumption (key rotation, bounded TTL, zero 0-RTT) + SNI certificate selection.

### 4.4 Coordinated Admission Budgets, Deadlines & Normative Framing Rules
- **Coordinated 4,096-Slot Socket-Table Reservation** (`docs/acr.md`):
  - The process configures one shared `SocketBudget` (`web_max_fds + reserved_db_cluster_dns_fds <= 3840`, leaving `>= 256` margin below ACR's 4,096-slot socket handle table). Defaults: `web_max_fds = 2048`, `reserved_db_cluster_dns_fds = 1024`; web acceptors refuse/shed connections cleanly once `web_active_fds == web_max_fds` so DB, cluster, and DNS sockets are never starved.
- **Memory & Stream Caps**:
  - `max_global_inflight_bytes = 256 MiB`, `max_conn_inflight_bytes = 4 MiB`, `max_streams_per_conn = 64` default (`128` max), `max_stream_window_bytes = 512 KiB`.
- **Deadline Profiles (Buffered vs. Streaming)**:
  - **Buffered / Unary defaults** (absolute phase deadlines, NEVER reset per byte read): header phase `5 s`, idle keep-alive `30 s`, buffered body read `30 s`, unary handler `15 s`.
  - **Streaming / Live-View overrides** (per-route opt-in): `:max-stream-ms` (default `300 s`, `0` = bounded by idle timeout), `:idle-timeout-ms` (`30 s` without frame/ping progress), and `:max-total-bytes` (explicit route cap, default `64 MiB` for uploads, configurable higher since chunks never concatenate into one `str`).
- **Flood Protection**: Per-connection token bucket on H2/ALNR `RST_STREAM`/`CANCEL`/`PING` (mitigates CVE-2023-44487 Rapid Reset); max `CONTINUATION` frames `<= 8`; total decoded header block `<= 64 KiB` across H1, H2 HPACK, and H3 QPACK.
- **Normative Wire Framing Rules (Enforced Before Maps or Forwarding)**:
  - **HTTP/1.1 (RFC 9112)**: Reject whitespace before colon, non-token header names, bare `\r`/`\n`/`\0` in names/values, obs-fold, `Transfer-Encoding` + `Content-Length` together, duplicate `Content-Length` (even numerically equal), non-ASCII-digit `Content-Length`, HTTP/1.0 `Transfer-Encoding`, any `TE` other than single `chunked`, missing/malformed `Host`, chunk-size hex `> 16` digits or with sign/whitespace, chunk extensions `> 256 B`, chunk trailers `> 32` entries or `> 16 KiB` total.
  - **HTTP/2 & HTTP/3 (RFC 9113 / 9114)**: Pseudo-headers (`:method`, `:scheme`, `:path`, optional `:authority`) MUST appear before all regular headers, non-duplicated, non-empty `:path`; reject uppercase header names, CR/LF/NUL inside HPACK/QPACK decoded values, connection-specific headers (`connection`, `keep-alive`, `proxy-connection`, `transfer-encoding`, `upgrade`), any `te` header other than exact `"trailers"`, `:authority` vs `host` mismatch, and `content-length` vs summed `DATA` bytes mismatch.
  - **Single Authoritative Response Serializer**: Owns framing (`Content-Length`/`Transfer-Encoding`), hop-by-hop stripping, bodyless statuses (`1xx`/`204`/`304`/`HEAD`), and **rejects** malformed handler response headers (CR/LF/NUL/invalid token) with `500` rather than silently rewriting them.

---

## 5. Compiled Radix Router, Typed Extractors & Middleware

### 5.1 Two-Tier Radix Router (`lib/web/router.aln`)
1. **Static exact lookup**: `(map str (map str RouteId))` paired with a dense handler vector.
2. **Compressed Radix Trie** (per HTTP method): immutable startup-compiled tree supporting static segments, typed parameters (`/users/:id<i64>/posts/:slug<str>`), and terminal wildcards (`/assets/*path`).
3. **Deterministic Precedence & Conflict Detection**:
   - Strict precedence: **exact static segment > typed parameter > wildcard** (`/users/me` deterministically beats `/users/:id`).
   - Duplicate routes or ambiguous sibling parameter patterns (`/users/:id` vs `/users/:name` under the same parent) fail closed at router construction with `(Err (WebErrRouteConflict ...))`.
   - Automatic `405 Method Not Allowed` with `Allow` header; automatic `HEAD` dispatch reusing `GET` without body bytes.

### 5.2 Effect-Polymorphic Middleware & Hardened Security Policies (`lib/web/mw.aln`)
Using Wave-T11 single-variable effect polymorphism (compile-tested in M0):

```lisp
(type (WebHandler !e) (fn (WebReq ReqEnv) WebResp !e))
(type (PureMiddleware !e) (fn ((WebHandler !e)) (WebHandler !e)))
```

All pure middleware (`--caps none`) takes explicit `ReqEnv` from the shell and adds zero capabilities to the wrapped handler:

1. **Security Headers (`mw-security-headers`)**: `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, `Strict-Transport-Security` (TLS only), and per-request CSP using `ReqEnv.csprng-nonce-32`: `default-src 'self'; script-src 'nonce-<b64>' 'strict-dynamic'; object-src 'none'; base-uri 'none'; form-action 'self'`.
2. **CORS (`mw-cors`)**: Exact configured origin allowlist; fail-closed error at config construction if `allow-credentials = t` with wildcard `"*"`; emits `Vary: Origin` (and preflight `Vary` headers).
3. **JWT Authentication (`mw-jwt-auth`)**: Requires a route-level `JwtProfile` binding **one pinned algorithm + key-id** (`PinEd25519`, `PinHs256`, or `PinHs512`; ignores untrusted header `alg`) and mandatory `exp`, `iss`, and `aud` validation via `webauth/jwt-verify-opts`. Routes attach an explicit `AuthzCheck` predicate for tenant/object authorization.
4. **Encrypted Cookies (`mw-session`)**: Defaults to `__Host-` prefix on TLS (`Path=/; HttpOnly; Secure; SameSite=Lax`), sealed with ChaCha20-Poly1305 (`crypto`) using unique CSPRNG nonces, AAD binding `(cookie-name, key-id, expected-host)`, key rotation, `<= 4096 B` cap, and optional AlienDB session-epoch revocation check.
5. **CSRF Protection (`mw-csrf`)**:
   - **Safe-method allowlist**: `TRACE` is rejected outright across all HTTP front doors (H1, H2, and H3) with `405 Method Not Allowed`. Only `GET`, `HEAD`, and `OPTIONS` are CSRF-exempt (and MUST remain non-mutating). **Every other HTTP method** (standard or custom) on cookie-authenticated routes requires **ALL THREE** checks:
     1. `Sec-Fetch-Site`: if present, MUST equal `"same-origin"`. If absent (legacy clients), `Origin` MUST be present and match the exact configured origin (if BOTH `Sec-Fetch-Site` and `Origin` are absent, fail closed with `403`).
     2. `Origin`: whenever present, MUST match the exact configured origin.
     3. Per-response **masked** HMAC synchronizer token (random XOR pad per render) MUST verify in constant time against the active session.
6. **Non-Overridable BREACH Guard (`mw-gzip`)**:
   - Compression eligibility is derived strictly inside the server/middleware pipeline from trusted request/response state: ANY request with a verified authenticated `Principal` (cookie session, JWT, or mTLS) OR any response carrying `Set-Cookie`, a generated CSRF token, or a live-view attach grant is marked `sensitive = t` by the framework and is **ineligible for compression even if a route sets `:gzip t`**.
   - Non-sensitive public/static/unauthenticated API payloads `>= 1024 B` may opt into `deflate` compression (emitting `Vary: Accept-Encoding`).
7. **Sharded Rate Limiting (`mw-rate-limit`)**: Striped/per-acceptor token-bucket actors (never one global bottleneck actor), keyed by client IP/CIDR (`cidr`) or principal, with bounded LRU key table (`max_keys`) and `429 Too Many Requests` + `Retry-After`.
8. **Static Asset Serving (`static-manifest-handler`, `!fs-ro`)**:
   - **M0/M1**: Serves exclusively from an operator-built **closed immutable asset manifest** (`VerifiedAsset` mapping canonical URL paths to vetted files, content-types, sizes, and strong `ETag`s; single-decode rejecting `..`, `\`, NUL). Handlers cannot construct arbitrary `RespAsset` paths. Uses `sendfile(2)` on plain H1.1 (force-closing keep-alive on short read/truncation) and `64 KiB` chunked reads on TLS/H2, with `If-None-Match` (`304`) and single byte `Range` (`206`).
   - **M2/Phase 1+**: Mutable-directory static serving waits for kernel `openat2(RESOLVE_BENEATH)` / `fd-open`+`fstat`+`fd-pread` runtime primitives shared with AlienDB.

---

## 6. XSS-Safe HTML Engine & Reactive Live Views

### 6.1 Closed `HtmlNode` ADT & End-to-End Safe HTML Boundary (`lib/web/html.aln`)
Because an ordinary boxed Alien struct wrapper around a raw `str` can be mutated via `put` by strict-typed callers, AlienWeb enforces HTML safety on a **closed, immutable `HtmlNode` ADT** serialized exclusively by `html-render-strbuf` inside `RespHtml`:

```lisp
(data HtmlNode
  (HText (text str))                                   ; ALWAYS text-escaped at render
  (HElem (tag sym) (attrs (list HtmlAttr)) (kids (list HtmlNode)))
  (HFrag (kids (list HtmlNode)))
  (HJsonScript (id str) (json-str str))                ; validated JSON + reserved id + \u003c/\u003e/\u0026 escaped, NO nonce
  (HScriptBootstrap (asset-id sym))                    ; manifest asset-id ONLY; renderer supplies static src & CSP nonce!
  (HTrustedFragment (nodes (list HtmlNode))))          ; validated subset (e.g. from markdown AST)

(data HtmlAttr
  (AAttr (name sym) (val str))                         ; allowlisted non-URL attr, ALWAYS attr-escaped
  (AUrl  (name sym) (url str))                         ; URL-bearing attr, ALWAYS URL-validated + attr-escaped
  (AData (suffix str) (val str))                       ; data-<validated-suffix>, ALWAYS attr-escaped
  (AAria (suffix str) (val str))                       ; aria-<validated-suffix>, ALWAYS attr-escaped
  (ABool (name sym) (on bool)))                        ; allowlisted boolean attr
```

**End-to-End Safety Rules** (enforced at macro-expansion time AND inside `html-render-strbuf` AND in `server.aln` response emission):
1. **End-to-End Safe HTML Sink Policy Across All `RespBody` Variants**:
   - `RespHtml(node)`: sole safe dynamic HTML sink (`resp-html` sets `Content-Type: text/html; charset=utf-8` and renders strictly via `html-render-strbuf`).
   - `RespBytes` & `RespStream`: the authoritative response serializer **rejects `text/html`, `application/xhtml+xml`, and `image/svg+xml`** fail-closed with `500` unless the handler explicitly uses `resp-raw-html-unsafe` (greppable audit boundary).
   - `RespAsset(VerifiedAsset)`: rejects `text/html` / `application/xhtml+xml` / `image/svg+xml` UNLESS the asset entry was explicitly flagged `:allow-html t` in the operator-vetted immutable manifest at startup (and still applies CSP + security headers).
   - `RespEmpty`: emits no body.
2. **Closed HTML-Only Tag Allowlist**: Standard document/flow/table/form elements (`html`, `head`, `body`, `title` [text-only escaped RCDATA], `meta` [charset/viewport only], `link` [static `rel="stylesheet"` with local-only `href`], `header`, `footer`, `nav`, `main`, `section`, `article`, `aside`, `div`, `span`, `p`, `h1`..`h6`, `ul`, `ol`, `li`, `dl`, `dt`, `dd`, `table`, `thead`, `tbody`, `tfoot`, `tr`, `th`, `td`, `form`, `fieldset`, `legend`, `label`, `input`, `button`, `select`, `option`, `textarea` [text-only escaped RCDATA], `a`, `img`, `pre`, `code`, `strong`, `em`, `small`, `time`, `blockquote`, `figure`, `figcaption`, `br`, `hr`). Void elements (`meta`, `link`, `input`, `img`, `br`, `hr`) MUST serialize childless without closing tags.
   - **Forbidden everywhere**: dynamic tag names, `<script>` (except `HJsonScript` and `HScriptBootstrap`), `<style>`, `<iframe>`, `<object>`, `<embed>`, `<base>`, `<svg>`, `<math>`, `<template>`, `<noscript>`, `<xmp>`, `<meta http-equiv=...>`.
3. **Closed Attribute Allowlist & DOM Clobbering Defense**:
   - Non-URL attributes must belong to a fixed symbol allowlist (`class`, `id`, `role`, `title`, `alt`, `type`, `name`, `value`, `placeholder`, `colspan`, `rowspan`, `scope`, `target`, `rel`, `method`, `autocomplete`, `for`, `min`, `max`, `step`, `maxlength`, `rows`, `cols`, `width`, `height`, `loading`). `AData`/`AAria` suffixes must match `^[a-z0-9-]+$` (`<= 64 B`).
   - **Reserved server-ID prefix (`aw-`)**: `HJsonScript` and live-view root containers use `aw-*` IDs (`aw-data-...`, `aw-live-root`). User-supplied `id`/`name` attributes starting with `aw-` (case-insensitive) or matching reserved DOM properties (`location`, `document`, `window`, `cookie`, `domain`, `forms`, `scripts`) are rejected/prefixed (`u-...`) by `html-render-strbuf`, and the framework bootstrap script reads config strictly via `document.getElementById("aw-...")`.
   - **Forbidden everywhere**: ANY `on*`, `style`, `srcdoc`, `srcset` (excluded in M0), `ping`, `background`, `manifest`, `codebase`, `http-equiv`, `xmlns*`, `xlink:*`.
4. **Hardened URL Validator (`html-safe-url`, applied to `href`, `src`, `action`, `formaction`, `cite`, `poster`)**:
   - Reject ANY string containing C0/DEL control bytes (`0x00..0x1F`, `0x7F`, including `\t`, `\r`, `\n` anywhere in the string, neutralizing WHATWG control stripping), ANY backslash `\`, or leading `//` (neutralizing protocol-relative redirects/script loads).
   - Accept ONLY: `http://...`, `https://...`, `mailto:...`, single-slash local `/...` (second byte != `/` and != `\`), `./...`, `../...`, `#...`, or `?....`. Rejected URLs emit `"#blocked-url"` fail-closed.
5. **Safe Script Emitters (`HJsonScript` & `HScriptBootstrap`)**:
   - `HJsonScript`: validates `id` against `^aw-[a-z0-9_-]{1,60}$`, validates `json-str` with `sjson/decode` as strict RFC 8259 JSON BEFORE rendering (failing closed on non-JSON), emits `<script type="application/json" id="...">` with **NO nonce**, and escapes `<` as `\u003c`, `>` as `\u003e`, `&` as `\u0026`, U+2028 as `\u2028`, and U+2029 as `\u2029`.
   - `HScriptBootstrap`: accepts ONLY a static manifest symbol `asset-id` (NEVER caller-supplied `src` or `nonce` strings). `html-render-strbuf` resolves `asset-id` to its verified local single-slash manifest URL (never external `http://`/`https://`) and injects the response's `ReqEnv.csprng-nonce-32` (validated `^[A-Za-z0-9+/_=-]{16,128}$`) directly.
6. **`template` & `markdown` Boundary**:
   - `template` triple-brace raw output (`{{{...}}}`) is NEVER accepted into `HtmlNode`. `markdown` integrates by converting its parsed `MdBlock`/`MdInline` AST into validated `HtmlNode` nodes.
7. **High-Speed Rendering (`!strbuf`)**:
   - The `(html ...)` macro validates every literal tag/attribute/URL at macro-expansion time (using hygienic `var#` gensyms and single-evaluation `let` bindings), folds validated static spans into byte literals emitted into one growable `!strbuf`, and streams dynamic expressions through `strbuf-push-html-text`, `strbuf-push-html-attr`, and `strbuf-push-safe-url`.

### 6.2 Reactive Live Views (`lib/web/live.aln` & `live_acr.aln`)
Pure component contract (100% `--caps none` testable):

```lisp
(struct (LiveSpec state msg !e)
  (allowed-events (list str))
  (mount          (fn (WebReq ReqEnv) (Result state WebErr) !e))
  (handle-ev      (fn (state str (map str str) ReqEnv) (Result (pair state (list LiveCmd)) WebErr) !e))
  (handle-info    (fn (state msg) (Result state WebErr) !e))
  (render         (fn (state) HtmlNode)))
```

**Security, Atomic Attach & Patching Contract**:
1. **Atomic Attach Grants, Admission Slot Reservation & Anti-CSWSH**:
   - Initial `GET` runs `mount`, renders full SSR HTML (`RespHtml` + `HScriptBootstrap`), and sets/reads the `__Host-` session cookie.
   - To attach a live session, the client requests a **single-use, audience-bound attach grant** via same-origin cookie + CSRF, stored in a single-owner **`LiveAdmissionController` actor** with a short `30 s` TTL.
   - WebSocket upgrade verifies exact `Origin` (preventing Cross-Site WebSocket Hijacking) and binds the session cookie. The client sends the attach grant in the **first authenticated WS frame** (NEVER in URL query strings).
   - `LiveAdmissionController` executes ONE atomic message turn (`consume-grant-and-reserve`) that verifies `(session_id, principal_id, view_id, origin, now <= exp)`, deletes the grant, AND atomically reserves the `(principal, tenant, global)` live-view capacity slot (`default 16/principal, 1000 global`), returning a monitored `SlotLease`. If live-view actor spawn fails or the live-view actor exits (`DOWN`), `LiveAdmissionController` immediately releases the reserved slot.
   - SSE event fallback (`POST /live/ev`) enforces full `mw-csrf` + cookie auth. Server enforces `allowed-events`, payload bounds (`<= 16 KiB`, `<= 32` params, `<= 1 KiB`/param), auth recheck on privileged events, monotonic `ev_seq` deduplication, and disabled WS `permessage-deflate`.
2. **Tag-Specific Validated DOM Patching**:
   - Patches carry `(expected_rev, next_rev, ops)` where `SetAttr` passes through the EXACT same tag-specific allowlist, `html-safe-url` validator, AND reserved `aw-*` / DOM-property clobbering guards on **both `id` and `name`** attributes as `html-render-strbuf`, and `ReplaceNode` emits output exclusively from `html-render-strbuf`. Mismatched revisions trigger a clean server resync.
3. **Honest Memory Reporting**:
   - Active live-view RSS includes transport actors, live-view actor heap, state, and diff snapshot. Report **measured active KiB/session** separately from the [ACR live-actor scale benchmarks](../../../bench/acr/proto_bench/README.md), which do not measure live-view sessions.

---

## 7. Pure-Alien RPC (`defservice`, `ALNR` v1, Projections & `wasm32-web`)

### 7.1 Service Declaration Macro (`lib/web/rpc_dsl.aln`)
```lisp
(defservice AccountApi
  (:package "alien.bank.v1")
  (rpc get-account   :unary         (id 1) ((req GetAcctReq))  -> (Result Account RpcErr)
       :authority :read  :timeout-ms 2000 :idempotent t)
  (rpc transfer      :unary         (id 2) ((req TransferReq)) -> (Result Receipt RpcErr)
       :authority :write :timeout-ms 5000 :idempotent nil)
  (rpc watch-ledger  :server-stream (id 3) ((req WatchReq))    -> (StreamSpec LedgerEv RpcErr)
       :authority :read  :max-items 10000)
  (rpc ingest-batch  :client-stream (id 4) ((req TxnItem))     -> (Result BatchAck RpcErr)
       :authority :write :max-items 50000)
  (rpc live-sync     :bidi-stream   (id 5) ((req SyncFrame))   -> (StreamSpec SyncFrame RpcErr)
       :authority :write))
```

- Paired with `(defmsg Name (:id ...) (field Type) ...)` (or explicit named schema descriptors) so field order, wire types, constructors, and `ABV1` codecs work across module aliases without global macro state.
- Uses `var#` gensyms and single-evaluation `let` bindings for hygienic expansion.
- `:authority :read` / `:write` selects which minted data handle (`DbReadCap` vs `DbWriteCap`) the authenticated request dispatcher supplies after route `AuthzCheck` passes. `:idempotent` is strictly server-declared (never client-supplied).

### 7.2 Transport-by-Streaming-Kind Support Matrix

- **Direct in-process (`call-local`):**
  - **Unary:** Yes
  - **Server-Stream:** Yes (`StreamReader`)
  - **Client-Stream:** Yes
  - **Bidi-Stream:** Yes
  - **Milestone:** M1
- **`ALNR` v1 over HTTP (`POST /aln-rpc/...`):**
  - **Unary:** Yes
  - **Server-Stream:** Yes (framed stream)
  - **Client-Stream:** No (use raw `ALNR`)
  - **Bidi-Stream:** No (use raw `ALNR`)
  - **Milestone:** M1
- **`ALNR` v1 Raw Multiplexed (TLS 1.3 / loopback):**
  - **Unary:** Yes
  - **Server-Stream:** Yes
  - **Client-Stream:** Yes
  - **Bidi-Stream:** Yes
  - **Milestone:** M1
- **gRPC (`application/grpc`, Protobuf v3):**
  - **Unary:** Yes
  - **Server-Stream:** Yes
  - **Client-Stream:** M2 (`h2_srv.aln`)
  - **Bidi-Stream:** M2 (`h2_srv.aln`)
  - **Milestone:** M1 (U/SS), M2 (CS/BD)
- **JSON-over-HTTP RPC + OpenAPI 3.1:**
  - **Unary:** Yes
  - **Server-Stream:** Yes (NDJSON/SSE)
  - **Client-Stream:** No
  - **Bidi-Stream:** No
  - **Milestone:** M1
- **JSON-RPC 2.0 (`jsonrpc`):**
  - **Unary:** Yes
  - **Server-Stream:** No
  - **Client-Stream:** No
  - **Bidi-Stream:** No
  - **Milestone:** M1
- **GraphQL (`graphql` + bounded resolver):**
  - **Unary:** Query/Mut
  - **Server-Stream:** No (M2 subs)
  - **Client-Stream:** No
  - **Bidi-Stream:** No
  - **Milestone:** M1
- **Browser `wasm32-web` (`ALNR` v1 over `fetch`/WS):**
  - **Unary:** Yes
  - **Server-Stream:** Yes (WS)
  - **Client-Stream:** Yes (WS)
  - **Bidi-Stream:** Yes (WS)
  - **Milestone:** M2

### 7.3 Canonical Status Codes (Exact gRPC 0..16 Parity!)
Aligned 1:1 with `lib/acr_grpc.aln:95-112`:

- **`0`:**
  - **Name:** `OK`
  - **HTTP Status:** `200`
  - **Notes:** Success
- **`1`:**
  - **Name:** `CANCELLED`
  - **HTTP Status:** `408` / close
  - **Notes:** Client cancelled
- **`2`:**
  - **Name:** `UNKNOWN`
  - **HTTP Status:** `500`
  - **Notes:** Unknown / uncertain write
- **`3`:**
  - **Name:** `INVALID_ARGUMENT`
  - **HTTP Status:** `400`
  - **Notes:** Malformed input / validation failure
- **`4`:**
  - **Name:** `DEADLINE_EXCEEDED`
  - **HTTP Status:** `504`
  - **Notes:** Deadline expired
- **`5`:**
  - **Name:** `NOT_FOUND`
  - **HTTP Status:** `404`
  - **Notes:** Missing entity
- **`6`:**
  - **Name:** `ALREADY_EXISTS`
  - **HTTP Status:** `409`
  - **Notes:** Duplicate creation
- **`7`:**
  - **Name:** `PERMISSION_DENIED`
  - **HTTP Status:** `403`
  - **Notes:** Authenticated but unauthorized
- **`8`:**
  - **Name:** `RESOURCE_EXHAUSTED`
  - **HTTP Status:** `429` / `503`
  - **Notes:** Rate limit / quota / backpressure
- **`9`:**
  - **Name:** `FAILED_PRECONDITION`
  - **HTTP Status:** `412`
  - **Notes:** Precondition failed
- **`10`:**
  - **Name:** `ABORTED`
  - **HTTP Status:** `409`
  - **Notes:** Concurrency / SI conflict
- **`11`:**
  - **Name:** `OUT_OF_RANGE`
  - **HTTP Status:** `400`
  - **Notes:** Out of valid range
- **`12`:**
  - **Name:** `UNIMPLEMENTED`
  - **HTTP Status:** `501`
  - **Notes:** Unknown service/method
- **`13`:**
  - **Name:** `INTERNAL`
  - **HTTP Status:** `500`
  - **Notes:** Internal server error
- **`14`:**
  - **Name:** `UNAVAILABLE`
  - **HTTP Status:** `503`
  - **Notes:** Transient overload / shutting down
- **`15`:**
  - **Name:** `DATA_LOSS`
  - **HTTP Status:** `500`
  - **Notes:** Unrecoverable corruption
- **`16`:**
  - **Name:** `UNAUTHENTICATED`
  - **HTTP Status:** `401`
  - **Notes:** Missing/invalid credentials
- **`17`:**
  - **Name:** `SCHEMA_MISMATCH`
  - **HTTP Status:** `412`
  - **Notes:** `ALNR` v1 extension; gRPC projects to `9 FAILED_PRECONDITION` + detail header

### 7.4 Complete `ALNR` v1 Interoperable Wire Spec & Bounded `ABV1` Codec (`aln_rpc.aln`)

**Transport Security & Authentication**:
- **Raw multiplexed `ALNR` v1 requires TLS 1.3** on any non-loopback / non-Unix-socket listener (cleartext TCP is rejected fail-closed on non-loopback addresses).
- **Authentication**: Verified at connection establishment (mTLS peer certificate DER mapped to `Principal`, or `acr_cluster` pinned-key TLS) and/or per stream via `authorization` metadata carrying a pinned-algorithm `JwtProfile` bearer token. Route `AuthzCheck` runs on the verified `Principal` BEFORE minting `DbReadCap`/`DbWriteCap` and BEFORE accepting optional deflate!

**Mode A: HTTP-Encapsulated (`POST /aln-rpc/<pkg>.<Svc>/<method>`)**:
- Carries `Content-Type: application/x-alien-rpc` and header `x-alien-schema-hash: <15-hex-u60>` (validated before streaming; mismatch returns HTTP `412` + `x-alien-rpc-status: 17`).
- Unary body: raw `ABV1` payload.
- Server-stream response body: sequence of framed records `[kind:u8 (4=STREAM_DATA | 5=STREAM_END | 3=RESP_ERR)][len:u32 LE][payload]` (so terminal mid-stream errors are transmitted cleanly even after HTTP `200` headers are committed, mirrored in HTTP/2 trailer `x-alien-rpc-status`).

**Mode B: Raw Multiplexed `ALNR` v1 (16-Byte Little-Endian Frame Header)**:
- `0..3`: `magic` = `0x41 0x4C 0x4E 0x52` (`"ALNR"`); `4`: `version` = `1`; `5`: `kind` (`1..10`); `6..7`: `flags` (bit 0 = `FIN`, bit 1 = `HAS_DEADLINE`, bit 2 = `COMPRESSED_DEFLATE` [off by default; opt-in only after auth], bit 3 = `CBOR_BODY` [opt-in]; any unknown or disallowed flag bit for `kind` triggers connection `GOAWAY(PROTOCOL_ERROR)`); `8..11`: `stream_id:u32` (`0` for connection frames, strictly monotonic odd `1, 3, ..., 2^31-1` for client streams); `12..15`: `payload_len:u32 <= max_frame_bytes` (default `4 MiB`, hard ceiling `16 MiB`; `1 MiB` on `wasm32-web`).

**Normative Per-Kind Direction, Flag & Payload Table**:

- **`1`:**
  - **Name:** `REQ_OPEN`
  - **Direction:** C->S
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `FIN`, `HAS_DEADLINE`, `COMPRESSED`, `CBOR`
  - **Exact Payload Grammar:** `service_id:u32, method_id:u32, schema_hash:u60 (8B LE, top 4 bits 0), deadline_rel_ms:u32 (if HAS_DEADLINE=0 MUST be 0 and server applies route default; if HAS_DEADLINE=1 MUST be >0 and clamped [1, srv_max]), init_s2c_items:u32 [1..1024], init_s2c_bytes:u32 [4096..max_win], meta_count:u16 (<=32), meta_entries[(k_len:u16, k_ascii_lc, v_len:u16, v_utf8)] (sum <=16 KiB), body_len:u32, body_bytes[body_len]` (exact `end == payload_len`)
- **`2`:**
  - **Name:** `RESP_OK`
  - **Direction:** S->C
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `FIN`, `COMPRESSED`, `CBOR`
  - **Exact Payload Grammar:** `init_c2s_items:u32, init_c2s_bytes:u32, meta_count:u16 (<=32), meta_entries[(k_len:u16, k_ascii_lc, v_len:u16, v_utf8)] (sum <=16 KiB), body_len:u32, body_bytes[body_len]`
- **`3`:**
  - **Name:** `RESP_ERR`
  - **Direction:** S->C
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `FIN` (mandatory)
  - **Exact Payload Grammar:** `code:u16 (1..17), msg_len:u16 (<=1024), msg_utf8, detail_len:u16 (<=4096), detail_bytes` (sole terminal server error/cancel frame; never followed by `STREAM_END`)
- **`4`:**
  - **Name:** `STREAM_DATA`
  - **Direction:** Both
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `FIN`, `COMPRESSED`, `CBOR`
  - **Exact Payload Grammar:** `body_len:u32, body_bytes[body_len]` (charges 1 item + `body_len` bytes against peer's directional credit window)
- **`5`:**
  - **Name:** `STREAM_END`
  - **Direction:** Both
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `FIN` (mandatory)
  - **Exact Payload Grammar:** `meta_count:u16 (<=32), meta_entries[(k_len:u16, k_ascii_lc, v_len:u16, v_utf8)] (sum <=16 KiB)` (half-closes sender direction; illegal after `RESP_ERR` or `FIN`)
- **`6`:**
  - **Name:** `CANCEL`
  - **Direction:** C->S
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `0`
  - **Exact Payload Grammar:** `code:u16` (default `1 CANCELLED`; client cancels stream immediately; server cancels symmetrically by sending `RESP_ERR(CANCELLED)`)
- **`7`:**
  - **Name:** `CREDIT`
  - **Direction:** Both
  - **Stream ID:** odd `> 0`
  - **Permitted Flags:** `0`
  - **Exact Payload Grammar:** `add_items:u32, add_bytes:u32` (exact 8B; overflow past `max_item_credits`/`max_stream_window_bytes` triggers `GOAWAY`)
- **`8`:**
  - **Name:** `PING`
  - **Direction:** Both
  - **Stream ID:** `0`
  - **Permitted Flags:** `0`
  - **Exact Payload Grammar:** `opaque:8B` (rate-limited per connection)
- **`9`:**
  - **Name:** `PONG`
  - **Direction:** Both
  - **Stream ID:** `0`
  - **Permitted Flags:** `0`
  - **Exact Payload Grammar:** `opaque:8B` (echoes `PING`)
- **`10`:**
  - **Name:** `GOAWAY`
  - **Direction:** Both
  - **Stream ID:** `0`
  - **Permitted Flags:** `0`
  - **Exact Payload Grammar:** `last_stream_id:u32, code:u16, msg_len:u16 (<=256), msg_utf8` (server-sent `GOAWAY` authoritatively partitions accepted streams `<= last_stream_id` [drain normally] from unaccepted streams `> last_stream_id` [never executed, safe for client retry]; client-sent `GOAWAY` MUST set `last_stream_id = 0` as a graceful drain notice)

**Metadata Encoding & Directional Stream State Machine**:
- Every metadata block (`REQ_OPEN`, `RESP_OK`, and `STREAM_END`) uses the exact same grammar: `meta_count:u16 (<= 32)` entries of `(k_len:u16, k_ascii_lc, v_len:u16, v_utf8)`, where each key is lowercase ASCII `[a-z0-9._-]+` (`1..128 B`), each value is valid UTF-8 (`0..4096 B`, zero `\r`/`\n`/`\0`), and total serialized metadata bytes `<= 16 KiB`.
- Per-stream states:
  - `IDLE --(C:REQ_OPEN)--> OPEN` (or directly `HALF_CLOSED_REMOTE` if `REQ_OPEN` carries `FIN`).
  - `OPEN --(C:STREAM_DATA(FIN) | C:STREAM_END)--> HALF_CLOSED_REMOTE`.
  - `OPEN --(S:RESP_OK(FIN) | S:RESP_ERR(FIN) | S:STREAM_DATA(FIN) | S:STREAM_END)--> DRAINING_EARLY` (server has ended its response while client is still open: grants zero further credits, silently discards at most the exact remaining previously granted C->S `(item_credits, byte_credits)` until `C:STREAM_DATA(FIN)` / `C:STREAM_END` / `C:CANCEL` -> `CLOSED`; any excess triggers `GOAWAY(PROTOCOL_ERROR)`).
  - `HALF_CLOSED_REMOTE --(S:RESP_OK(FIN) | S:RESP_ERR(FIN) | S:STREAM_DATA(FIN) | S:STREAM_END)--> CLOSED`.
  - `OPEN | HALF_CLOSED_REMOTE | DRAINING_EARLY --(C:CANCEL)--> CLOSED`.
- Each open stream maintains independent C->S and S->C `(item_credits, byte_credits)` windows. Sending `STREAM_DATA` decrements `item_credits` by 1 and `byte_credits` by `body_len`; sending with insufficient credits triggers connection `GOAWAY(PROTOCOL_ERROR)`. Before `stream_id` reaches `2^31 - 1`, either peer sends `GOAWAY` and opens a fresh connection.

**`ABV1` Bounded Binary Codec (61-Bit Fixnum Safe)**:
- `i64`: 8B signed LE; decoder verifies **bits 60..63 are all equal** (valid 61-bit fixnum `[-2^60, 2^60-1]`, fail-closed otherwise). External full 64-bit integers use explicit `(hi32, lo32)` / `bytes8` wrapper types.
- `f64`: 8B IEEE-754 LE (`NaN` rejected in strict mode; `-0.0` preserved on wire, normalized to `+0.0` in map/index keys).
- `bool`: 1B (`0` or `1`); `(? T)`: 1B (`0=None`, `1=Some` + `T`); `str`: `u32 len <= 4 MiB` + strict UTF-8; `bytes`: `u32 len <= max_frame_bytes`.
- **Pre-Allocation Budgets (Including Zero-Width Elements)**: Before allocating any `(list T)`, `(vec T)`, `i64-vec`, or `f64-vec`, the decoder checks ALL THREE: (a) `count <= max_items`, (b) `count <= remaining_nodes` (preventing zero-width container OOM even when `min_encoded_size(T) == 0`!), (c) `count * min_encoded_size(T) <= remaining_bytes`, and charges `count` against `remaining_nodes` and `remaining_alloc_bytes` BEFORE allocation!
- `struct` / `data` (ADT): fixed field order / `u16 ctor_idx < num_ctors`, constructed strictly through generated typed constructors after validating every field and refinement predicate. Hard decode bounds: `max_depth <= 64` (iterative worklist for recursive ADTs), `max_total_nodes <= 100,000`, `max_alloc_bytes <= 32 MiB`, exact byte consumption (`offset == body_len`).
- **Incremental Decompression Ratio Bound**: When `COMPRESSED_DEFLATE` is opted in on authenticated frames, pass `eff_limit = min(max_frame_bytes, compressed_len * 20)` directly into `deflate/deflate-decompress-limit` so BOTH the absolute size ceiling AND the `20x` expansion-ratio cap abort **during** decompression before allocating past the bound!

### 7.5 Browser `wasm32-web` Pure-Alien RPC Client (`lib/web/wasm_rpc.aln` + `wasm_bridge.mjs`)
Grounded in `src/xa_be_wasm.aln:3107-3214` (which provides `memory`, `alien_wasm_alloc`, coalescing `alien_wasm_free(ptr, size)`, `alien_last_error`, and a 4 MiB initial / 256 MiB max growable exchange arena):
- **Exact `export-c` ABI Contract**:
  - `aln_rpc_encode(method_id: i64, in_ptr: c-ptr, in_len: i64, out_ptr: c-ptr, out_cap: i64) -> i64`
  - `aln_rpc_decode(method_id: i64, in_ptr: c-ptr, in_len: i64, out_ptr: c-ptr, out_cap: i64) -> i64`
  - **Disjoint Return Contract**: `>= 0` = exact bytes written (`0` valid empty output); `<= -2` = output buffer too small, exact required size is `-rc - 1` (size-query with `out_ptr = 0, out_cap = 0`); `-1` = fatal error with diagnostic in `alien_last_error()`.
- **Host JS Bridge (`wasm_bridge.mjs`, ~70 LOC)**:
  - Uses `BigInt` for Wasm `i64` parameters/returns; handles `alien_wasm_alloc(...) === 0` cleanly as an `OutOfMemory` error; always pairs every allocation with `alien_wasm_free(ptr, exact_size)` in `finally` blocks.
  - Always re-creates `new Uint8Array(memory.buffer)` after any Wasm call (handles `memory.grow` detachment).
  - Copies encoded bytes synchronously via `.slice()` before any `await fetch(...)` or `ws.send(...)`, and enforces bounded browser limits: `max_frame_bytes <= 1 MiB`, `max_recv_accum <= 2 MiB`, and `max_inflight_calls <= 16` (safe concurrency across async calls).
- **Landed Gate**: Live Node v24 Wasm32 E2E test ([`tests/web/wasm_rpc_e2e.aln`](../../../tests/web/wasm_rpc_e2e.aln) + thin [`wasm_rpc_shim.mjs`](../../../tests/web/wasm_rpc_shim.mjs)) and browser E2E suite ([`tests/web/browser_e2e_test.aln`](../../../tests/web/browser_e2e_test.aln) + thin [`browser_e2e_shim.mjs`](../../../tests/web/browser_e2e_shim.mjs)) against a running ACR `web` server, wired into `tests/web/run_web_tests.aln` (`make test-web` / `build/alien-runner web`; reports `[SKIP]` when Node is absent).

---

## 8. Deep AlienDB & AlienDW Integration (`lib/web/data.aln`)

### 8.1 Minting, Checking & Live Revocation of Data Authority Handles
- **`DbReadCap` / `DbWriteCap` / `ColumnarStreamCap` are minted EXCLUSIVELY inside `lib/web/data.aln`** after authentication (`mw-jwt-auth` / `mw-session` / mTLS) AND route `AuthzCheck` succeed.
- Every handle carries `(lease_id, owner_pid, tenant_id, principal_id, scope_tables, deadline_ms)` paired with an authoritative server-side entry in the **`LeaseAuthority` / shard actor's live table** (NOT an immutable boolean inside the handle!). Every data operation verifies live at the shard/data-actor boundary that: (1) `lease_id` is currently active and unrevoked in the registry, (2) `(self)` is a registered reader/writer PID bound to `lease_id`, (3) `tenant_id` and `principal_id` authorize the target table/row scope, and (4) `now_ms <= deadline_ms`. Whole-program `--caps` restricts OS capabilities; live server-side lease & tenant verification enforces request authority and instant revocation on finish/cancel/timeout.
- **`DbReadCap`**: Read-only snapshot authority (`snap-tx-id`, `get`, `index-eq`, `index-range`, `graph-obj-get`, `graph-edge-range`, `graph-edge-count`).
- **`DbWriteCap`**: Transactional write authority (`exec-txn` strictly serializable lane; opt-in `commit-si` bounded retry strictly on definitely uncommitted `DbErrConflict` for server-declared `:idempotent t` endpoints, NEVER retrying `DbErrUncertainWrite`).
- **`ColumnarStreamCap` (AlienDW alignment)**: Server-streaming columnar batch source yielding typed `i64-vec`/`f64-vec`/`str` batches over `ALNR` v1 `STREAM_DATA` frames (or colocated x86-64 `acr_linear` page moves for unique `>= 64 KiB` numeric vectors).

### 8.2 Owner-Monitored, All-Reader-Fenced MVCC Snapshot Leases
- `acquire-snap-lease` registers `(lease_id, owner_pid, reader_pids = {owner_pid}, snap_tx_id, deadline_ms)` **atomically inside the shard/lease-registry actor**, which `monitor`s every registered reader PID. Any spawned helper actor performing fan-out reads under `lease_id` MUST register via `lease-add-reader(lease_id, self)` before reading and deregister via `lease-done-reader(lease_id, self)` when finished (unregistered callers are rejected fail-closed at the data boundary).
- On the H1.1 keep-alive fast path, the middleware calls idempotent `release-snap-lease(lease_id)` at the end of **every request** (never holding a pin across idle keep-alive time).
- **Universal All-Reader Fencing Across Every Teardown Path**: NO teardown path (voluntary `release-snap-lease`, caller cancel, `owner_pid` crash/`DOWN`, OR TTL expiry) ever drops an MVCC snapshot pin while any registered helper PID in `reader_pids` can still read. Every release/expiry/cancel/owner-exit path follows the exact same two-step protocol in `LeaseAuthority`:
  1. Immediately mark `lease_id` revoked (rejecting all new `lease-add-reader` and data operations fail-closed).
  2. For every remaining active PID in `reader_pids`: either deregister on clean `lease-done-reader` (voluntary path, bounded by `deadline_ms`) or terminate via `exit-actor` and await `DOWN` confirmation (cancel, owner-crash, and TTL-expiry paths). ONLY once `reader_pids` is empty does `LeaseAuthority` release the MVCC snapshot pin for AlienDB history reclamation.
- Multi-shard reads are explicitly labeled non-snapshot across shards (`db-scatter-read`, matching AlienDB); long-lived streams renew bounded snapshots periodically rather than pinning history indefinitely.

### 8.3 Commit-Atomic, Authoritative-Watermark CDC Resync (`cdc_broker.aln`)
Because `acr_otp/pubsub` drops messages on full subscriber mailboxes (`lib/acr_otp.aln:712-763`), AlienWeb uses a dedicated credit-tracked `cdc_broker.aln`:
1. **Atomic Commit Batches & Continuity Check**: Each shard emits atomic commit batches `(DbCommitBatch shard_id tx_id prev_tx_id rows)` (all rows of one committed transaction travel in one indivisible unit, so sibling row updates within a transaction can never be partially dropped). Every subscriber tracks a per-shard watermark map `last_applied: (map i64 i64)` and verifies `prev_tx_id == last_applied[shard_id]` end-to-end.
2. **Authoritative Shard Watermark Sweep & Sticky `gap_pending`**: To catch even a lost **final** DB-to-broker commit (when no subsequent commit arrives to expose a `prev_tx_id` discontinuity), `cdc_broker.aln` periodically queries each shard actor's authoritative O(1) `(ShardHeadTx)` watermark (`shard_head_tx`). Whenever `broker_last_tx[shard] < shard_head_tx` or a subscriber's credits hit `0`, the broker sets sticky `gap_pending[shard] = t` with `advertised_tx[shard] = shard_head_tx` and flushes `(DbCommitGap shard last_sent advertised_tx)` as soon as credit is available.
3. **Bounded Subscribe-First Resync Protocol**:
   - On mount or upon detecting any gap (`DbCommitGap(..., target_tx)` or `prev_tx_id != last_applied[shard]`):
     1. Stay subscribed (subscribe FIRST before reading), buffering up to `max_resync_buf` commits (`default 256`; buffer overflow sets sticky `gap_pending = t` and restarts cleanly once drained);
     2. Load a fresh committed snapshot `S` for `shard` with **`S_tx >= max(last_applied[shard], target_tx)`** (strict freshness guard: a follower snapshot with `S_tx < target_tx`, even if `S_tx == last_applied[shard]`, is rejected and retried against the shard leader so the lost-final-commit case cannot terminate stale);
     3. Set `last_applied[shard] = S_tx`, render/publish `S`, discard buffered commits with `tx_id <= S_tx`, apply buffered commits with `tx_id > S_tx` checking contiguous `prev_tx_id`, and if another gap occurred during resync, loop cleanly to step 2.

### 8.4 Deterministic Simulation Testing (DST)
- `tests/web/dst_web_test.aln` injects virtual time, seeded PRNG entropy, in-memory virtual transport frames, and in-memory/ChaosDisk storage under `ALIEN_ACR_SIM_SEED=<seed>` for repeatable full-stack replay (client disconnects, handler crashes, SI conflicts, commit-batch drops, overlapping gaps during resync, timeouts).
- Live multicore TCP/TLS/H2/WS integration and stress tests run as a separate concurrency gate.

---

## 9. Formal Verification Matrix (`bench/verify/web/AlienWebSafety.lean`)

Dependency-free Lean 4 (`Init` core only, `0 sorry`, `0 admit`, `0 custom axioms`; audited via `#print axioms` permitting only standard Lean axioms `propext`/`Quot.sound`/`Classical.choice`), wired into BOTH `make verify` AND the standalone no-`make` runner (`./bench/verify/run_verify.aln`, failing closed without `lean`!). Conformance suites gate each feature **in the milestone where it ships** (never deferred past enabling a listener!):

- **1. `HtmlNode` Contextual Escaping Automaton** (`HtmlEscapeSafety`):
  - **Method:** Hand-modeled Lean 4 + differential XSS corpus
  - **Gate Milestone:** **M0** (before any listener!)
  - **Exact Scope, Assumptions & Conformance Bridge:** Models tag/attr allowlist, void/RCDATA elements, reserved `aw-*` IDs, Text/Attr/URL (controls, `//`, `\`), `HJsonScript` (`\u003c`/`\u003e`/`\u0026`), and manifest-only `HScriptBootstrap`; proves zero raw tag/attr/scheme breakouts in the strict HTML subset. Bridged via XSS/DOM conformance tests (with `[SKIP]` if optional browser absent).
- **2. Split TLS Nonce Ownership & `ConnSupervisor` Close-Once** (`AlpnTlsSafety`):
  - **Method:** Hand-modeled Lean 4 + live split/crash stress
  - **Gate Milestone:** **M1** (gates TLS listener)
  - **Exact Scope, Assumptions & Conformance Bridge:** Models `tls-split-consume` disjoint halves, sole `ConnSupervisor` close-once & budget release after both halves exit (`DOWN`), FIFO `KeyUpdate`, and writer/reader crash teardown; proves strictly monotonic nonces (zero reuse), zero double-close/recycled-FD close, and exact single budget release.
- **3. `ALNR` v1 Stream Lifecycle & Credit Conservation** (`AlnrStreamSafety`):
  - **Method:** Hand-modeled Lean 4 + wire fuzz conformance
  - **Gate Milestone:** **M1** (gates RPC server)
  - **Exact Scope, Assumptions & Conformance Bridge:** Models monotonic odd stream IDs (`NoDup`), full state machine (`Idle -> Open -> HalfClosedRemote | DrainingEarly -> Closed`), `GOAWAY` wraparound fencing, independent directional item+byte credit conservation, and `CREDIT` overflow rejection, with non-vacuity witnesses.
- **4. RPC & Live-View Session Protocols** (`WebSessionProto`):
  - **Method:** Hand-modeled Lean 4 (`ProtoGraph`)
  - **Gate Milestone:** **M1/M2**
  - **Exact Scope, Assumptions & Conformance Bridge:** Models unary/stream RPC, live-view, and data-txn `acr_session` protocols; proves duality involution, compatibility, non-vacuous active-step progress (`cap > 0`), and crash cleanup (assuming ACR fair scheduling & reliable `DOWN` per `SessionSafety.lean`).
- **5. Commit-Atomic Per-Shard CDC Freshness** (`LiveCdcFreshness`):
  - **Method:** Hand-modeled Lean 4 + DST fuzz conformance
  - **Gate Milestone:** **M2** (gates live views)
  - **Exact Scope, Assumptions & Conformance Bridge:** Models per-shard `last_applied` vector, atomic `DbCommitBatch(shard, tx, prev_tx, rows)`, authoritative `ShardHeadTx` watermark sweep, bounded resync buffer, `S_tx >= max(last_applied[shard], target_tx)`, and sticky `gap_pending`; proves convergence (conditional on eventual watermark observation, gap delivery, and resync obtaining `S_tx >= max(last_applied[shard], target_tx)`) to exact `render(committedSnap[shard][tx])` under arbitrary drops, lost final commit, or overlapping resync gaps.
- **6. All-Reader-Fenced MVCC Lease Safety** (`ReaderFenceLease`):
  - **Method:** Hand-modeled Lean 4 + DST lease stress
  - **Gate Milestone:** **M3** (gates DB adapter)
  - **Exact Scope, Assumptions & Conformance Bridge:** Models multi-reader `reader_pids` registration, immediate revocation, and all-path teardown (voluntary release, cancel, owner crash, TTL expiry) requiring empty `reader_pids` / `exit-actor` + `DOWN` before pin release; proves no active reader ever accesses reclaimed snapshot history.
- **7. Pure User Validators & AuthZ Predicates:**
  - **Method:** Mechanically extracted (`--verify-native` & `--verify`)
  - **Gate Milestone:** **M0+**
  - **Exact Scope, Assumptions & Conformance Bridge:** Extracted from standalone non-ACR builds of pure `--caps none` user modules (`--verify` rejects `--acr`).

---

## 10. Head-to-Head Benchmark Suite & Optimization Protocol (`bench/web/`)

### 10.1 Strict Fairness & Reproducibility Contract
Every benchmark publishes exact tool versions, CPU model, flags, raw run samples (median of `>= 5` runs after warmup, alternating arm order), verified bit-exact response checksums, `p50`/`p99` latency, throughput, error counts, and peak RSS (`VmHWM` KiB):
- **Matched worker budgets**: `W=4` across all multi-core arms (`ALIEN_ACR_WORKERS=4`, Go `GOMAXPROCS=4`, Node.js v24 `node:cluster` x 4, C `SO_REUSEPORT` `epoll` x 4).
- **Same-wire vs. Cross-format separation**: Same-wire comparisons use identical wire protocol, framing, and escaping; cross-format and vertical-integration comparisons are labeled explicitly as separate arms.
- **Zero wrapper overhead & explicit `[SKIP]`**: Always invoke real binaries (`process.execPath`, `sys.executable`, `/usr/bin/go`, `/usr/bin/gcc`). Every missing optional baseline (`bun`, `rustc`, `erl`, `sqlite3`, etc.) reports `[SKIP] <arm>: <tool> not found`.
- **No static wire-cache cheating**: Dynamic routes test varying path params (`:id`, `:slug`), dynamic headers, and non-cacheable dynamic response bodies.

### 10.2 Benchmark Matrix (W1-W8)

- **W1: Dynamic Routed JSON API (H1.1, same-wire):**
  - **Exact Measured Operation:** Radix params (`/users/:id/posts/:slug`) + query `?fmt=short` + security-header middleware + dynamic JSON body encoding (64 clients x 500 varying reqs)
  - **Matched Baselines:** Go `net/http` (`ServeMux`, `W=4`), Node.js v24 (`cluster` x 4), C `gcc -O3` `SO_REUSEPORT` `epoll` (+ Bun, Rust, Erlang where installed)
  - **Milestone:** M1
- **W2a/W2b: HTTP/2 Multiplexed API (same-wire):**
  - **Exact Measured Operation:** **W2a**: cleartext `h2c`; **W2b**: TLS 1.3 ALPN `h2` (ChaCha20-Poly1305 pinned arm + default cipher arm) (8 clients x 16 streams x 100 reqs)
  - **Matched Baselines:** Go `net/http` (`http2`), Node.js v24 `node:http2` (`cluster` x 4)
  - **Milestone:** M1
- **W3a/W3b/W3c: Typed RPC (explicitly split):**
  - **Exact Measured Operation:** **W3a (cross-format binary RPC)**: `ALNR` v1 multiplexed TCP/H2 vs C `-O3` binary RPC & Go Protobuf/gRPC (unary + 1k-item server stream); **W3b (same-wire JSON)**: AlienWeb JSON-RPC 2.0 vs Go/Node JSON-RPC 2.0, AND AlienWeb JSON-over-HTTP vs Go/Node JSON-over-HTTP; **W3c (in-process)**: colocated `call-local` (labeled in-process)
  - **Matched Baselines:** Go Protobuf/gRPC, JSON-RPC & `net/http`, Node.js v24 JSON-RPC & `http`, C `-O3` binary RPC
  - **Milestone:** M1
- **W4: Auto-Escaped SSR HTML (same-wire & same-policy):**
  - **Exact Measured Operation:** 100 dynamic rows containing adversarial `<script>&"'` text + identical URL allowlist validation + HTTP/1.1 response
  - **Matched Baselines:** Go `html/template` + `net/http`, Node.js v24 escaped SSR + `cluster`, C `-O3` HTML escaper + `epoll`
  - **Milestone:** M2
- **W5: WebSocket / Live-View Fan-Out (same-wire):**
  - **Exact Measured Operation:** 1,000-2,000 active concurrent WS sessions (within socket budget) receiving keyed diff broadcasts + echoing ACKs; reports wall ms, p99, and **active KiB/session RSS**
  - **Matched Baselines:** Go WS (`W=4`), Node.js v24 WS (`cluster`), Erlang/OTP (where installed)
  - **Milestone:** M2
- **W6: Alien-to-Alien HTTP/3 over QUIC:**
  - **Exact Measured Operation:** Multiplexed QUIC streams with QPACK Huffman decoding (clearly labeled Alien-to-Alien QUIC, tracking optimization gains over baseline 9.9k RPS)
  - **Matched Baselines:** Baseline `acr_h3` (9.9k RPS)
  - **Milestone:** M1
- **W7: TLS 1.3 HTTPS Keep-Alive & Resumption:**
  - **Exact Measured Operation:** Separate arms: (a) keep-alive throughput (ChaCha20-Poly1305 matched + default suite), (b) 1-RTT resumed vs fresh full connection RTT. Discloses pure-Alien software crypto vs OpenSSL AES-NI hardware ceiling honestly
  - **Matched Baselines:** Go `crypto/tls`, Node.js v24 OpenSSL TLS
  - **Milestone:** M1
- **W8: Full-Stack Web + RPC + Database (matched durability):**
  - **Exact Measured Operation:** Separate matched durability arms: **W8a** Tier 0 `:memory:` vs SQLite3 `:memory:` (prepared stmts); **W8b** Tier 1 buffered WAL vs SQLite3 WAL `synchronous=OFF`; **W8c** (once AlienDB Tier 2 `fdatasync`-before-ack lands) vs SQLite3 WAL **`synchronous=FULL`** (exact commit-ack durability match; SQLite `synchronous=NORMAL` reported only as an explicitly separate non-equivalent reference arm)
  - **Matched Baselines:** Go `net/http` + C SQLite3 `-O3`, Node.js v24 + SQLite3
  - **Milestone:** M3

### 10.3 Optimization Iteration Loop
Whenever any matched baseline beats AlienWeb on throughput, `p50`/`p99`, or RSS:
1. Profile with `perf stat`, `alien-flamegraph`, and allocation/actor-count instrumentation.
2. Apply general-purpose fixes (slice-backed header views, zero-alloc radix byte matching, `!strbuf` pre-sized wire formatting, H2/ALNR frame batching, sharded rate limiting, TLS crypto fast paths).
3. Re-verify functional & security gates (`-O1 == -O2 == GC64K`, strict-types, zero regressions) and record Before vs. After measurements.
4. Repeat until AlienWeb meets or beats every matched baseline or documents a concrete measured hardware/algorithmic ceiling.

---

## 11. Modular File Layout (Wave R0 Compliant), OSS Hygiene & Phased Delivery

### Wave R0 Modularity & OSS Provenance Gate
- **Size caps**: Every `.aln` file under `lib/` strictly `<= 2,000 LOC` (target `300-850 LOC`); every `def`/`def-`/`defmacro` strictly `<= 150 LOC` (target `<= 80-100 LOC`); zero new `tools/size_ratchet.sexp` waivers; `alien-fmt --check`; `./build/alien-test --only 0` PASS. Existing large modules (`lib/acr_grpc.aln` at 1,978 LOC, `lib/acr_http.aln`) are NOT expanded.
- **OSS Provenance & IP Hygiene Gate**: All code under `lib/web/`, `lib/acr_huff.aln`, `tests/web/`, `bench/web/`, `bench/verify/web/`, and `docs/designs/web/alien-web-design.md` is 100% clean-room original Alien code; any RFC/standard test vectors (RFC 7541 Appendix C, RFC 9110/9112/9113 edge cases, public OWASP/WHATWG XSS patterns) cite their public source & license cleanly. Automated pre-commit scan rejects internal hostnames, internal filesystem paths, non-public identifiers, credentials, proprietary fixtures, and em dashes (`U+2014`).

### Module Layout (27 `lib/web/*.aln` Modules + Shared Helpers)

- **`lib/acr_huff.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Shared RFC 7541 Appendix B Huffman codec (`acr-huff-decode` with `max-out-bytes` budget, imported by `acr_h2` & `acr_h3`)
- **`lib/web/types.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** `WebReq`, `WebResp`, `ReqBody`, `RespBody`, `ReqEnv`, `HeaderView`, `WebErr`, exact `RpcCode` (0..17), `SocketBudget`
- **`lib/web/proto.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** `acr_session/Protocol` descriptors for unary/streaming RPC, live views, and data subscriptions
- **`lib/web/router.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Static HAMT + compressed radix trie router, typed extractors, conflict detection, `405`/`HEAD`
- **`lib/web/mw.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Single-var `!e` middleware: CSP (`form-action 'self'`), CORS, pinned-alg JWT, `__Host-` AEAD cookies, safe-method CSRF, BREACH guard
- **`lib/web/auth.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** HS256 JWT, double-submit CSRF, OAuth2 PKCE S256, and pure rate limiting
- **`lib/web/oidc.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** OAuth2 Authorization Code + PKCE S256 + OpenID Connect Core 1.0 relying party
- **`lib/web/html.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Closed `HtmlNode` ADT, tag/attr/RCDATA/void allowlist, `aw-*` DOM-clobber guard, `html-safe-url`, `HJsonScript`, manifest `HScriptBootstrap`, streaming `SafeHtmlBuilder`
- **`lib/web/sse.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** RFC/WHATWG Server-Sent Events (SSE) encoder with injection guards
- **`lib/web/ws.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** RFC 6455 WebSocket handshake, SHA-1/Base64, and frame codec
- **`lib/web/upload.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Bounded streaming `multipart/form-data` parser (RFC 7578)
- **`lib/web/static_bundle.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Verified startup-manifest static asset serving with `206`/`416` byte ranges and `br`/`gzip` negotiation
- **`lib/web/otel.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** W3C Trace Context (Level 1), latency histograms, Prometheus `/metrics`, and health probes
- **`lib/web/openapi.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** OpenAPI 3.1 spec model, JSON emitter, TypeScript/Alien client generators, and `SafeHtml` API explorer
- **`lib/web/aln_rpc.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** `ALNR` v1 complete frame/state/credit codec, `ABV1` pre-alloc-bounded 61-bit codec, incremental ratio-bounded inflate
- **`lib/web/rpc_dsl.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** `(defmsg ...)` & `(defservice ...)` macros and projections (`ALNR`, JSON, JSON-RPC, gRPC, GraphQL)
- **`lib/web/live.aln`:**
  - **Cap Profile:** `--caps none`
  - **Responsibility:** Pure live-view reducer, audience-bound attach grants, tag-validated DOM patch ops
- **`lib/web/tls_split.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Single-owner TLS 1.3 ALPN (`"h2"`, `"http/1.1"`) server, `ConnSupervisor` close-once, FIFO `KeyUpdate`, crash teardown
- **`lib/web/server.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** `SO_REUSEPORT` multi-acceptor H1.1 & HTTPS server, WS/SSE upgrade, static bundles, rate limiting, `SocketBudget`
- **`lib/web/h3_server.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** HTTP/3 (RFC 9114) server over pure-Alien QUIC (`ALPN "h3"`)
- **`lib/web/unified.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Single-port unified HTTP/1.1 + HTTP/2 + HTTP/3 AlienWeb server
- **`lib/web/proxy.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Reverse proxy, trusted-proxy extraction, load balancer, circuit breaker, and graceful drain
- **`lib/web/rpc_net.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Raw multiplexed `ALNR` v1 loopback-TCP server & client, HTTP-encapsulated client, `GOAWAY`/credit flow control
- **`lib/web/live_acr.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Atomic `LiveAdmissionController`, supervised live-view actors, Origin-checked WS/SSE bridge, commit-atomic sticky-gap CDC broker
- **`lib/web/dev_host.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Startup-manifest static & Wasm dev host with live ACR WebSocket hot-reload and SSE
- **`lib/web/dev_reload.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Dev-only loopback hot-reload WebSocket server (`alien-dev-v1`)
- **`lib/web/data.aln`:**
  - **Cap Profile:** `--acr`
  - **Responsibility:** Hardened MVCC `LeaseAuthority`, caller-verified reads, safe force-kill, inline TTL sweep, and AlienDB snapshot adapter
- **`lib/web/wasm_rpc.aln` + `wasm_bridge.mjs`:**
  - **Cap Profile:** `wasm32-web`
  - **Responsibility:** Pure-Alien browser `ALNR` v1 / `ABV1` client (`export-c` disjoint return contract, `<= 1 MiB` frames, view-refresh & bounded-concurrency JS bridge)

### Phased Delivery Plan (Feature-Gated Conformance)

- **M0: Phase 0 Prerequisites & Verified Pure Core:**
  - **Deliverables:** `lib/acr_huff.aln` + `acr_h3` QPACK Huffman decode; `--acr` support for `--caps` and `--check-contracts` (x64 + AArch64); `lib/web/{types,proto,router,mw,html,aln_rpc,rpc_dsl,live}.aln`; `AlienWebSafety.lean` `HtmlEscapeSafety` wired into `make verify` & `run_verify.aln`
  - **Mandatory Verification & Benchmark Gates (Run Before Enabling Feature!):** Stage-2 == Stage-3 fixed point, unchanged stock ELF byte-parity; all pure modules pass `--caps none --strict-types`; `alien-fmt --check`; `./build/alien-test --only 0` PASS; QPACK Huffman RFC vectors PASS; `--acr --caps`/`--check-contracts` pos+neg tests PASS; HTML XSS + `ABV1` DoS fuzz + Lean `HtmlEscapeSafety` (`0 sorry`) PASS
- **M1: Unified Multi-Protocol ACR Server & Pure-Alien RPC:**
  - **Deliverables:** `lib/web/{tls_split,h2_srv,server,rpc_net,ops}.aln`; H1.1 fast path + TLS ALPN (`h2`+`h1`) + WS/SSE + unary/server-stream gRPC + JSON-over-HTTP + JSON-RPC + bounded GraphQL + full `ALNR` v1 streaming + Alien-to-Alien H3; Lean `AlpnTlsSafety` + `AlnrStreamSafety` + `WebSessionProto`; W1, W2a/b, W3a/b/c, W6, W7 benchmarks + optimization loop
  - **Mandatory Verification & Benchmark Gates (Run Before Enabling Feature!):** All protocol, smuggling, Rapid Reset, TLS split-ownership/crash, and cancel tests pass (`-O1`, `-O2`, `GC64K`, AArch64); Lean M1 proofs (`0 sorry`) PASS; W1-W3 & W6-W7 measured, optimized, and documented cleanly
- **M2: HTML SSR, Live Views, gRPC Client/Bidi & `wasm32-web` Client:**
  - **Deliverables:** `lib/web/{live_acr,cdc_broker,wasm_rpc}.aln` + `wasm_bridge.mjs`; gRPC client/bidi streaming on `h2_srv.aln`; Lean `LiveCdcFreshness` + `WebSessionProto` (live-view & bidi session extensions); W4 (SSR HTML) & W5 (Live-View WS fan-out) benchmarks + optimization; live Node v24 Wasm32 E2E test (plus headless browser check if present)
  - **Mandatory Verification & Benchmark Gates (Run Before Enabling Feature!):** XSS/DOM/CSWSH/CSRF/atomic-admission tests 0 bypasses; live-view disconnect/gap/final-drop/overlap stress leak-free; Lean M2 proofs (`LiveCdcFreshness` + `WebSessionProto`, `0 sorry`) in both `make verify` and `./bench/verify/run_verify.aln` PASS; `wasm32-web` live RPC round-trip PASS; W4 & W5 beat matched baselines
- **M3: AlienDB/AlienDW Binding, Full-Stack DST & W8:**
  - **Deliverables:** `lib/web/{data,db_aliendb}.aln`; Lean `ReaderFenceLease`; deterministic virtual-time/transport DST (`ALIEN_ACR_SIM_SEED`); W8a/b/c end-to-end Web+RPC+DB benchmarks + optimization; full cross-model adversarial review + merge to `origin/main`
  - **Mandatory Verification & Benchmark Gates (Run Before Enabling Feature!):** Complete `AlienWebSafety.lean` (`0 sorry`, `#print axioms` audited, incl. `ReaderFenceLease`) in both `make verify` and `./bench/verify/run_verify.aln` PASS; DST 100+ seeds 0 failures; W8 beats Go+SQLite3 & Node+SQLite3 on matched durability tiers; full `make check` + cross-model APPROVE + OSS provenance/hygiene scan PASS

---

## Higher-Level Application Layer: AlienMVC (`mvc`)

For full-stack CRUD, forms, migrations, background jobs, and cross-platform live sync built directly on top of `web` without weakening `SafeHtml` or session/CSRF invariants, see the **[AlienMVC User Guide](../../mvc.md)**, **[AlienMVC Design](alien-mvc-design.md)**, **[Universal AlienMVC Design](alien-mvc-universal-design.md)**, and **[Alien App Builder Guide](../../app-builder.md)**.
