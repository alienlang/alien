# AlienWeb User Guide (`exp.web`)

AlienWeb is an opt-in web stack built on [ACR](ACR.md). Use the same typed request and response values for a JSON API, server-rendered HTML, or HTTP-encapsulated RPC. The native server and wire codecs are written in Alien and need no C library or reverse proxy. The browser client uses an Alien Wasm codec and a small JavaScript transport bridge.

This guide describes the checked-in APIs. The [design](ALIEN-WEB-DESIGN.md) also describes proposed integrations and protocols that are not turnkey in the current implementation.

## Quick Start: HTTP/1.1, JSON, and HTML

Run from the repository root on Linux with `build/alien` available. See the [repository quickstart](../README.md#quickstart) if you need to build the compiler first. Save this as `web-demo.aln`:

```lisp
(import result :as res)
(import exp.web.types :as web)
(import exp.web.router :as route)
(import exp.web.html :as html)
(import exp.web.server :as server)

;; Compile routes once, then serve escaped HTML and a JSON endpoint.
(def xa-cli-main () -> i64 (!io !fs-ro !actors)
  (match (route/router-build
           (list (route/make-routespec "GET" "/" 1)
                 (route/make-routespec "GET" "/api/users/:id<i64>" 2)))
    ((res/Err e) (print (web/web-err-msg e)) 1)
    ((res/Ok routes)
     (match (server/web-server-start 0
              (lambda ((req web/WebReq) (env web/ReqEnv)) -> web/WebResp
                (match (route/router-match-with-head routes (web/webreq-method req) (web/webreq-path req))
                  ((route/RouteHit m)
                   (if (fx= (route/routematch-id m) 1)
                     (web/resp-html-safe 200 nil (html/html-render-safe
                       (html/h-el 'h1 nil (list (html/h-text "Hello <AlienWeb>")))))
                     (web/resp-json 200 (cat "{\"id\":\"" (cdr (at (route/routematch-params m) 0)) "\"}"))))
                  ((route/RouteMethodNotAllowed allow)
                   (web/resp-with-header (web/resp-text 405 "Method Not Allowed") "allow" allow))
                  ((route/RouteNotFound) (web/resp-text 404 "Not Found")))))
       ((res/Err e) (print e) 1)
       ((res/Ok srv)
        (print (cat "Listening on port " (str (server/web-server-port srv))))
        (recv-match ('stop 0)))))))
```

```bash
./build/alien --acr --strict-types --lib-dir lib --file web-demo.aln --out-elf web-demo
ALIEN_ACR_WORKERS=4 ./web-demo
```

Port `0` chooses a free loopback port. In another terminal, set `PORT` to the printed number, then try:

```bash
curl -fsS "http://127.0.0.1:$PORT/"
# <h1>Hello &lt;AlienWeb&gt;</h1>
curl -fsS "http://127.0.0.1:$PORT/api/users/42"
# {"id":"42"}
curl -fsSI "http://127.0.0.1:$PORT/"
# 200, no body
curl -si -X POST "http://127.0.0.1:$PORT/api/users/42"
# 405, Allow: GET
```

Stop the demo with Ctrl+C. [`web-server-start`](../lib/exp/web/server.aln) creates four `SO_REUSEPORT` listeners by default, with one acceptor actor per listener. It is not necessary to run four processes. The handler itself is pure; the server owns networking, time and actor lifecycle. In a longer-running application, keep the handle and use `web-server-stop` to request shutdown of the acceptors.

## Typed Routing and Canonical Paths

[`exp.web.router`](../lib/exp/web/router.aln) compiles a list of method, pattern and handler-ID triples at startup. Dispatch returns a `RouteHit` with the ID and captured strings, `RouteMethodNotAllowed` with an `Allow` value, or `RouteNotFound`. The router does not invoke your handler or rewrite the request. The quick start dispatches by ID; the digit-only constraint is what makes its direct JSON interpolation safe. Use a JSON encoder for general strings.

| Pattern | Matches | Captures |
|---|---|---|
| `/users/me` | Exact literal path | None |
| `/users/:id<i64>` | One segment of 1 to 18 ASCII digits | `id` as a string, not an integer |
| `/users/:slug` or `/users/:slug<str>` | One nonempty segment | `slug` as a string |
| `/static/*path` | A trailing path such as `/static/css/app.css` | `path` as `css/app.css` |

Exact routes take precedence over parameter routes, which take precedence over wildcard routes when both match. The builder rejects duplicate routes and ambiguous sibling parameter patterns for the same method. `router-match-with-head` tries an explicit `HEAD` route, then falls back to `GET`; the server suppresses the body for `HEAD`.

Pass the path without the query string. Paths with `//`, literal `.` or `..` segments, or a trailing slash other than `/` are rejected before route selection, not redirected. This is not a filesystem safety check or a URL decoding API. Don't decode a wildcard into a filename; use a startup asset manifest instead. To see a literal dot segment reach the router (curl otherwise removes it):

```bash
curl --path-as-is -si "http://127.0.0.1:$PORT/api/./users/42"
# 404
```

The [pure web suite](../tests/web/pure_web_test.aln) has runnable route registrations for all four forms, precedence, and conflict checks.

## Safe Server-Rendered HTML

[`exp.web.html`](../lib/exp/web/html.aln) exposes the `SafeHtml` type, but not its constructor. `RespHtml` requires that type, so an ordinary string cannot be passed to this response variant. Escaping and checks on dynamic values happen at render time. This version uses constructors rather than an HTML template macro. Treat rendered values as opaque and use them unchanged: the current boxed representation is not a security boundary against application code that deliberately manipulates struct fields with generic vector operations.

| Builder | Use it for |
|---|---|
| `h-text` | Literal text, including untrusted user input. The renderer escapes it. |
| `h-el` | An element with a symbol tag, typed attributes and child nodes. Tags and attributes are allowlisted. |
| `h-frag` | A list of sibling nodes without a wrapper tag. |
| `h-json-script` | Non-executable JSON data with a reserved `aw-` ID. JSON is validated and script-sensitive characters are escaped. |
| `h-bootstrap` | An external script looked up by asset symbol in an operator-owned `ScriptManifest`. Only approved local URLs and a valid CSP nonce are accepted. |

The closed `HtmlNode` ADT has no raw HTML branch. Use `html-render-safe` with `resp-html-safe` as in the quick start, or use `resp-html` with a node, manifest and request environment so the renderer takes the nonce from the request. Ordinary `id` and `name` values are stripped of control bytes and prefixed with `u-` (with special handling for recognized `meta` names). That keeps them out of the reserved `aw-` namespace. URL attributes use `AUrl`: the allowlist admits HTTP(S), `mailto:`, single-slash local paths, `./`, `../`, fragments and query references. It substitutes `#blocked-url` for disallowed input, including control bytes, backslashes and protocol-relative URLs.

The HTTP serializers reject active HTML, XML and SVG content types on ordinary byte responses. `resp-raw-html-unsafe` is an explicit opt-out, not a sanitizer; keep it out of untrusted data paths. Vetted static assets have a separate opt-in for active formats.

### Streaming `SafeHtmlBuilder`

For hot pages, `SafeHtmlBuilder` emits the same escaped output as the tree renderer without allocating an `HtmlNode` tree. Each call returns a new builder value, and `html-sb-finish` closes any open elements and seals the result as `SafeHtml`. The builder applies the same tag and attribute allowlists, void and RCDATA rules, `u-` ID prefixing, URL gate and depth bound as `html-render-safe`; the [HTML equivalence suite](../tests/web/html_perf_test.aln) checks that the two paths produce the same bytes.

| Call | Effect |
|---|---|
| `html-builder-new` | Empty builder. |
| `html-sb-open` / `html-sb-end-open` | Start an element by symbol tag, then finish its start tag. Disallowed tags drop their whole subtree. |
| `html-sb-attr` / `html-sb-attr-url` / `html-sb-attr-id` | Plain (`AAttr` rules), URL (`AUrl` rules) and `u-`-prefixed `id` attributes, all attribute-escaped. |
| `html-sb-text` / `html-sb-int` | Escaped text and decimal integers. |
| `html-sb-close` / `html-sb-finish` | Close the innermost element; close everything and seal to `SafeHtml`. |

`html-render-table-page-safe` renders a whole escaped table page straight into one presized `!strbuf` (the W4 benchmark path). Save as `builder.aln`:

```lisp
(import exp.web.html :as html)

;; Stream an escaped list straight into a sealed SafeHtml without building an HtmlNode tree.
(def main () -> str
  (let* ((b0 (html/html-sb-end-open (html/html-sb-attr-id (html/html-sb-open (html/html-builder-new) 'ul) "users")))
         (b1 (html/html-sb-close (html/html-sb-text (html/html-sb-end-open (html/html-sb-open b0 'li)) "Ada <admin>")))
         (b2 (html/html-sb-end-open (html/html-sb-attr-url (html/html-sb-open b1 'a) 'href "javascript:alert(1)")))
         (b3 (html/html-sb-int (html/html-sb-text b2 "row ") 2)))
    (html/safehtml-bytes (html/html-sb-finish b3))))
```

```bash
./build/alien --strict-types --caps none --lib-dir lib --file builder.aln --run main
# "<ul id=\"u-users\"><li>Ada &lt;admin&gt;</li><a href=\"#blocked-url\">row 2</a></ul>"
```

## Security Middleware and Static Assets

[`exp.web.mw`](../lib/exp/web/mw.aln) wraps a handler without adding effects. Put authentication and authorization before protected business logic; the presence of a middleware module does not enable it globally.

- **CORS:** Build a policy with `cors-cfg-build`, then wrap with `mw-cors`. Prefer exact origin strings including scheme and port. Wildcard with credentials is rejected. Ordinary denied requests lose downstream `Access-Control-Allow-*` headers; denied preflights get `403`. CORS does not authenticate a request or prevent all cross-origin writes.
- **Security headers and CSP:** `mw-security-headers` adds `nosniff`, frame denial, referrer policy and CSP, with HSTS when configured for TLS. The TLS server derives a per-request 128-bit nonce value from kernel CSPRNG output. If there is no valid nonce (including on the plain HTTP listener), CSP uses `script-src 'none'`. Render bootstrap scripts using the same request environment that the middleware sees.
- **Profile A Wasm CSP (opt-in):** a `CspCfg` selects the policy. `default-csp-cfg` keeps the strict policy above. `wasm-csp-cfg` sets `allow-wasm-eval` and produces `default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; ...` (never `'unsafe-eval'`). Pass a port from 1 to 65535 to add `ws://127.0.0.1`, `ws://localhost` and `ws://[::1]` on that port to `connect-src` for a dev reload socket; `0` adds none. Use `mw-security-headers-opt` or `mw-csp-header-wasm` to apply it, and `csp-policy-str-opt` to inspect the exact string. Enable it only for routes that load Wasm.
- **JWT:** `mw-jwt-auth` uses a pinned `JwtProfile` and a separate application authorization predicate. Configure nonempty issuer and audience expectations; the verifier requires expiration and a subject, and refuses tokens when trusted Unix time is unavailable. A valid signature is not authorization to access an object.
- **Cookies:** `cookie-seal` and `cookie-open` use ChaCha20-Poly1305 AEAD. Configure TLS for `__Host-` naming and secure attributes, bind to the expected host, and supply a fresh 12-byte CSPRNG nonce to each seal. The app owns the key ring and session lookup. Do not use example fixture keys or nonces in deployments.
- **CSRF:** Wrap cookie-authenticated mutations with `mw-csrf`. Provide a way to resolve the authenticated session ID and issue masked tokens with `csrf-make-token`. The middleware checks the token in `X-CSRF-Token`, enforces same-origin Fetch Metadata when present, and checks any supplied Origin. Without Fetch Metadata it requires the expected Origin. Keep `GET`, `HEAD` and `OPTIONS` non-mutating.
- **Compression:** Enable `mw-gzip` only for public byte responses. Eligible gzip and identity variants carry `Vary: Accept-Encoding`. Auth state, cookies, credentials, peer certs and recognized sensitive response headers (including `Set-Cookie`, `X-CSRF-Token` and `X-Aw-Grant`) suppress compression. The guard cannot identify a secret embedded only in a body; don't opt such routes in. HTML and asset response variants are not compressed by this middleware.
- **Static assets:** Build a startup map of public asset IDs to `VerifiedAsset` values with `verified-asset-create` and pass it through `web-opts-with-assets` to `web-server-start-opts`. Return `resp-asset-id` for an allowlisted ID, not a user-provided filesystem path. The plain HTTP server uses `sendfile`, manifest MIME type and ETag. The builder checks metadata and path syntax, not the on-disk bytes or symlink targets. Use an operator-owned immutable directory and verify file size/content at deployment. The TLS frontend does not serve this asset variant. For whole Wasm or SPA bundles, use `exp.web.static_bundle` below.

### Verified Static Bundles

[`exp.web.static_bundle`](../lib/exp/web/static_bundle.aln) serves a pure, startup-manifest bundle for Alien-UI and WebAssembly apps. Start from `static-bundle-empty` (Profile A Wasm CSP on, `/` mapped to `/index.html`) and register assets with `static-bundle-add-asset` (in-memory body) or `static-bundle-add-manifest-asset` (disk-backed, served through `resp-asset-id`). Both go through `verified-asset-create`, so traversal and raw SVG are rejected at startup, and HTML must be opted in per asset. `static-bundle-handle-req` (or the `static-bundle-handler` adapter for `web-server-start`) answers `GET` and `HEAD` with exact MIME types, `nosniff`, `ETag` plus `If-None-Match` `304`, frame denial, the bundle's `CspCfg`, and generation-aware `Cache-Control` (`no-cache` for HTML, manifests and service-worker files, immutable for hashed `/v/` assets). `static-bundle-with-csp`, `static-bundle-with-sw-scope` and `static-bundle-with-default-index` adjust the policy. Save as `bundle.aln`:

```lisp
(import result :as res)
(import exp.web.static_bundle :as sb)
(import exp.web.server :as server)

;; Register two in-memory assets at startup, then serve them with ETag, nosniff and the Wasm CSP.
(def- build-bundle () -> (res/Result sb/StaticBundle str)
  (match (sb/static-bundle-add-asset (sb/static-bundle-empty) "/srv/app" "/index.html"
           "<!doctype html><script type=\"module\" src=\"/app.js\"></script>" "\"v1-index\"" t)
    ((res/Err e) (res/Err e))
    ((res/Ok b) (sb/static-bundle-add-asset b "/srv/app" "/app.js" "console.log('hi')" "\"v1-js\"" nil))))

;; Start the plain HTTP server with the bundle as its pure handler.
(def xa-cli-main () -> i64 (!io !fs-ro !actors)
  (match (build-bundle)
    ((res/Err e) (print e) 1)
    ((res/Ok b)
     (match (server/web-server-start 0 (sb/static-bundle-handler b))
       ((res/Err e) (print e) 1)
       ((res/Ok srv)
        (print (cat "Listening on port " (str (server/web-server-port srv))))
        (recv-match ('stop 0)))))))
```

```bash
./build/alien --acr --strict-types --lib-dir lib --file bundle.aln --out-elf bundle
./bundle
# In another terminal, with PORT set to the printed port:
curl -si "http://127.0.0.1:$PORT/"                                # 200, Profile A CSP, etag: "v1-index"
curl -si -H 'If-None-Match: "v1-js"' "http://127.0.0.1:$PORT/app.js" # 304 Not Modified
```

To exercise the policies in isolation, run the [pure web suite](../tests/web/pure_web_test.aln). It includes independent clock, entropy and request fixtures for JWT, encrypted cookies, CSRF and gzip, so it does not need a listener or credentials:

```bash
./build/alien --strict-types --caps none --lib-dir lib --file tests/web/pure_web_test.aln --run main
# 42
```

## Native TLS 1.3 and HTTP/2

[`exp.web.tls_split`](../lib/exp/web/tls_split.aln) advertises `h2` and `http/1.1` via ALPN and routes both to the same `WebReq` and `WebResp` handler. HTTP/2 uses the [ACR HPACK implementation](../lib/acr_h2_hpack.aln) with RFC 7541 Huffman coding. The standalone [`acr_huff`](../lib/acr_huff.aln) codec implements the same Huffman codebook and is independently exercised by the web tests. The TLS entry point here is for buffered requests and responses, not a promise of every streaming mode in the design. Use `Content-Length` for HTTPS HTTP/1.1 uploads; chunked uploads are not implemented on that frontend.

Save as `tls-demo.aln`. The self-signed certificate and `curl -k` are **only for this loopback demo**. This entry point accepts a single DER certificate and the matching 32-byte Ed25519 seed, not PEM files, alternate key algorithms or a configurable intermediate chain. Use a certificate your clients can verify before deploying, and leave client verification enabled.

```lisp
(import result :as res)
(import acr_tls :as tls)
(import exp.web.types :as web)
(import exp.web.tls_split :as server)

;; Stand up a local TLS listener with the same handler for both ALPN protocols.
(def xa-cli-main () -> i64 (!io !fs-ro !actors !try)
  (let ((cert-key (tls/acr-tls-self-signed-cert)))
    (match (server/tls-web-server-start 0 2 (car cert-key) (cdr cert-key)
             (lambda ((req web/WebReq) (env web/ReqEnv)) -> web/WebResp
               (web/resp-text 200 "Hello over TLS")))
      ((res/Err e) (print e) 1)
      ((res/Ok srv)
       (print (cat "Listening on port " (str (server/tls-web-server-port srv))))
       (recv-match ('stop 0))))))
```

```bash
./build/alien --acr --strict-types --lib-dir lib --file tls-demo.aln --out-elf tls-demo
./tls-demo
```

Set `PORT` to the TLS port in another terminal. Use `curl -V` to check for the `HTTP2` feature before using the second command.

```bash
curl -ksi --http1.1 "https://127.0.0.1:$PORT/"
curl -ksi --http2 "https://127.0.0.1:$PORT/"
```

Both should return `Hello over TLS`; check that the second status line says `HTTP/2`. Stop the demo with Ctrl+C.

## Pure-Alien Typed RPC

[`exp.web.aln_rpc`](../lib/exp/web/aln_rpc.aln) provides `ALNR` v1 binary framing, stream-state and credit primitives, and bounded `ABV1` codecs. The 16-byte little-endian frame header carries magic, version, kind, flags, stream ID and payload length. Multiplexing is part of the framing model. The checked-in [`exp.web.rpc_net`](../lib/exp/web/rpc_net.aln) server/client implement **unary** calls over loopback TCP with stream IDs, not a general streaming or raw TLS deployment path.

[`exp.web.rpc_dsl`](../lib/exp/web/rpc_dsl.aln) provides `defmsg` for a typed struct and its ABV1 encoder, and `rpc-service-build` for a registry of explicitly declared methods. The registry invokes handlers on payload bytes; keep validation and decoding at the boundary and pass typed values to business logic. `rpc-call-local` skips the network hop but still takes a payload string; call your underlying typed business function directly to skip serialization too. Method authority and idempotency fields describe policy, not an automatic authorization or retry mechanism.

| Projection | What the current helper does |
|---|---|
| ALNR over HTTP | `rpc-dispatch-alnr-http` handles unary ABV1 bodies with `application/x-alien-rpc`; the app mounts the POST route. |
| JSON over HTTP | `rpc-dispatch-json-http` checks `application/json` and dispatches a unary payload. The app supplies the JSON handler. |
| JSON-RPC 2.0 | `rpc-dispatch-jsonrpc` processes a single request with an ID and validates the JSON result. |
| gRPC | `rpc-dispatch-grpc-frame` converts a unary, uncompressed gRPC message frame to a handler call. Mounting a gRPC service and defining its Protobuf messages are separate steps. |
| GraphQL | `rpc-dispatch-graphql-guarded` parses and validates a document and checks depth and complexity before invoking your resolver. |
| OpenAPI 3.1 | `openapi-render-service` emits JSON from service metadata. It does not derive complete request/response schemas from arbitrary Alien types. |

The [shared Web status table](../lib/exp/web/types.aln) uses gRPC-compatible `RpcCode` numbers `0..16` plus AlienWeb's `17` (`SCHEMA_MISMATCH`). The ALNR transport checks the service fingerprint. For HTTP, send the hash as **decimal text** in `x-alien-schema-hash`; a missing or mismatched value returns HTTP `412` with `x-alien-rpc-status: 17`. The registry currently fingerprints the package, service and registered method IDs, names and kinds, not the ABV1 field layouts. Version the service or change its registered identity when making incompatible payload changes. Do not use the hash as a security credential.

For a native raw TCP server/client and a local schema-mismatch check, run the [ACR integration suite](../tests/web/acr_web_test.aln):

```bash
./build/alien --acr --strict-types --lib-dir lib --file tests/web/acr_web_test.aln --run main
# ALL ACR WEB INTEGRATION & SECURITY TESTS PASSED!
# 42
```

## Browser RPC with `wasm32-web`

Compile the [i61 Wasm codec](../lib/exp/web/wasm_rpc.aln) and the [local math server](../tests/web/wasm_rpc_srv.aln). Use `--out-obj` for Wasm; the current codec uses untyped FFI buffer parameters, so leave off `--strict-types` **for the Wasm build only**.

```bash
./build/alien --target wasm32-web --lib-dir lib --file lib/exp/web/wasm_rpc.aln --out-obj client.wasm
./build/alien --acr --strict-types --lib-dir lib --file tests/web/wasm_rpc_srv.aln --out-elf rpc-demo
./rpc-demo
# READY <port> <schema_hash>
```

Set `PORT` and `SCHEMA_HASH` from that line. With Node.js and `fetch` available, run this round trip from a second terminal:

```bash
node tests/web/wasm_rpc_e2e.mjs client.wasm "http://127.0.0.1:$PORT" "$SCHEMA_HASH"
```

In a browser, serve the `.wasm` and [`wasm_bridge.mjs`](../lib/exp/web/wasm_bridge.mjs) as assets. Import `createAlienRpcWasmClient` from the bridge and pass it the Wasm bytes. Call `callHttpUnaryI61` with the endpoint URL, a BigInt, the schema hash as a string, and an optional timeout in milliseconds. Use same-origin hosting where possible; otherwise you must provide CORS for the custom request header. This particular bridge is an i61 unary client, not a generator for arbitrary schemas or a WebSocket client.

A signed 61-bit value is in `[-2^60, 2^60 - 1]`. Use `BigInt` for exact inputs outside JS's safe integer range; the bridge returns decoded decimal **text**, not a JS number. Bound the input further when the method does arithmetic that could overflow, as the triple demo does in its test inputs. The bridge uses `AbortController` to bound fetch and body reads, caps response bytes while reading the stream at 1 MiB, and permits up to 16 calls in flight per client. The test checks concurrent unary calls, missing/mismatched schema hashes and rejection of an out-of-range BigInt.

## WebSocket, SSE and Dev Hosting

### RFC 6455 WebSocket codec

[`exp.web.ws`](../lib/exp/web/ws.aln) is a pure codec with no effect tags; the socket loop belongs to your actor. It includes RFC 3174 SHA-1 and Base64 (`ws-sha1`, `ws-base64`, `ws-base64-decode`) for `ws-accept-key`.

- **Upgrade:** `ws-upgrade-validate` checks a `WebReq` against a mandatory, fail-closed Origin allowlist and returns the accept key or a `WebErr`. Serialize the answer with `ws-upgrade-response-bytes` (canonical `101 Switching Protocols`) or `ws-upgrade-error-response-bytes`.
- **Frames:** `ws-encode-frame` writes unmasked server frames with 7-, 16- and 64-bit lengths (control payloads capped at 125 bytes); `ws-encode-masked-frame` writes client frames. `ws-decode-frame` takes a buffer, a require-mask flag and a size cap and returns `WsFrame`, `WsNeedMore` or `WsErr`. `ws-encode-close-payload` builds Close bodies.
- **Messages:** thread a `WsFragment` from `ws-fragment-new` through `ws-fragment-step` (or use `ws-decode-message-frame`) to enforce continuation order and a message size cap; control frames may interleave.

The module imports the ACR WebSocket wire helpers, so compile programs that use it without `--caps none`.

### Server-Sent Events

[`exp.web.sse`](../lib/exp/web/sse.aln) is pure and builds under `--caps none`. `sse-event-bytes` splits multi-line data into `data:` lines and rejects CR, LF or NUL in the event and ID fields (`sse-field-safe-p`); `sse-comment-bytes` and `sse-retry-bytes` frame heartbeats and reconnection hints. Each returns a `Result`. `sse-resp-headers` and `sse-resp-head-bytes` provide the hardened stream headers. Save as `sse.aln`:

```lisp
(import result :as res)
(import exp.web.sse :as sse)

;; Frame one multi-line SSE event and show that a CR/LF in the event name is refused.
(def main () -> (list str)
  (list (match (sse/sse-event-bytes "tick" "line 1\nline 2" "7") ((res/Ok s) s) ((res/Err e) e))
        (match (sse/sse-event-bytes "bad\nname" "x" "") ((res/Ok s) s) ((res/Err e) (cat "rejected: " e)))))
```

```bash
./build/alien --strict-types --caps none --lib-dir lib --file sse.aln --run main
# ("event: tick\nid: 7\ndata: line 1\ndata: line 2\n\n" "rejected: sse: event must be UTF-8 without CR, LF or NUL")
```

### Wasm dev host

[`exp.web.dev_host`](../lib/exp/web/dev_host.aln) is a development server for Alien-UI, AlienPic and SPA work. Build a `DevHostCfg` from `dev-host-default-cfg`, register in-memory assets with `dev-host-add-asset` (a startup `VerifiedAsset` manifest, MIME types from `dev-mime-for-path`), and start it with `dev-host-ws-start` on port `0` or a fixed port. Pass `0` or a positive port: like the other ACR listeners, a negative port binds all interfaces. It serves `GET` and `HEAD` with ETag and `304`, rejects non-loopback `Host` headers (`dev-host-valid-host-p`), optionally adds `wasm-unsafe-eval` to CSP and COOP/COEP headers, and accepts RFC 6455 reload clients on `/__alien_dev/ws` from a loopback Origin allowlist. Push reloads with `dev-reload-notify` on the `dev-host-ws-hub` PID; stream events to a TCP client with `dev-host-send-sse`. Stop with `dev-host-ws-stop`. The [WS and dev-host suite](../tests/web/ws_devhost_test.aln) runs these paths over live sockets.

### Hot-reload server (`alien-dev-v1`)

[`exp.web.dev_reload`](../lib/exp/web/dev_reload.aln) is a dev-only WebSocket server that pushes AMBC bytecode revisions to Alien-UI clients:

- `dev-reload-start` (revision 0) or `dev-reload-start-with` (initial revision and bytecode) binds **127.0.0.1 only** and refuses negative ports.
- Host and Origin must match the bound port, and the client must negotiate `Sec-WebSocket-Protocol: alien-dev-v1` on `/__alien_dev/ws` (`DEV-RELOAD-SUBPROTO`, `DEV-RELOAD-WS-PATH`).
- A new client subscribes and receives the current snapshot atomically. `dev-reload-publish` broadcasts a binary `[rev:u32 LE][ambc]` frame with a monotonic revision; `dev-reload-publish-error` broadcasts a JSON compile error under a new revision. Both return the new revision and the number of clients notified.
- At most 8 clients (`DEV-RELOAD-MAX-CLIENTS`); a client that sends more than 1,024 bytes in total (`DEV-RELOAD-MAX-RX-BYTES`) is closed with code 1009.
- `dev-reload-stop` closes the listener, sends Close 1000 to every client, and waits for the hub to exit.

The [dev-reload suite](../tests/web/slice_w_dev_reload_test.aln) covers the handshake rules, payload codec, revision ordering and clean shutdown.

## Reactive Live Views and Commit-Atomic CDC

Use [`exp.web.live`](../lib/exp/web/live.aln) to validate events and serialize revisioned DOM patches. Keep state transitions pure. Save this as `patch.aln` to emit one text patch for an element with ID `u-count`:

```lisp
(import result :as res)
(import exp.web.live :as live)

;; Encode the change from revision 0 to revision 1.
(def main () -> str
  (match (live/live-patch-encode-json
           (live/make-livepatch 0 1 (list (live/PatchSetText "u-count" "Count: 1"))))
    ((res/Ok json) json)
    ((res/Err e) (error e))))
```

```bash
./build/alien --strict-types --caps none --lib-dir lib --file patch.aln --run main
```

The encoding has an expected revision (`exp`), a new revision (`rev`), and an `ops` array. On a mismatch, reload or resync from a full render instead of applying a patch to the wrong state. Replacement HTML is rendered from `HtmlNode`; don't treat arbitrary JSON received over a socket as a trusted patch. The supplied browser bootstrap expects a reserved `aw-live-root` element, which ordinary `h-el` ID attributes cannot produce because the renderer prefixes them with `u-`. To use it as written, provide that root in a trusted application shell; otherwise supply an applier that targets your own rendered root. Mounting an authenticated live endpoint is also application work, not an implicit server route; use the `exp.web.ws` or `exp.web.sse` codecs above for the transport.

[`exp.web.live_acr`](../lib/exp/web/live_acr.aln) supplies two supervised-workflow building blocks, both exercised by the ACR suite above:

1. **Admission:** After authentication and an origin check, mint a short-lived, audience-bound `AttachGrant`. Send it as attach data, not in the URL. The `LiveAdmissionController` consumes the grant and reserves a bounded `SlotLease` in one actor turn. Bind the lease to the live worker so a monitored exit frees the slot; release it explicitly if startup fails.
2. **Change data capture (CDC):** Publish each committed transaction as a single `DbCommitBatch` with shard, transaction ID, predecessor and all rows. The broker sends whole batches under subscriber credit. A skipped predecessor, exhausted credit or a newer authoritative shard watermark can produce a sticky `CdcGap`. The application must feed those watermarks via `cdc-watermark-sweep` to catch a dropped final commit. Subscribe before reading a resync snapshot; discard already covered commits and don't acknowledge resync until the snapshot reaches the newest advertised target without moving backwards. Restore credits after processing. If a subscriber's mailbox cannot receive a delivery, it may be dropped and must subscribe and resync again.

## In-Process Data and MVCC Leases

[`exp.web.data`](../lib/exp/web/data.aln) provides a `LeaseAuthority` actor and a small in-memory `MvccStore`. Use it as a starting point for an in-process adapter: call typed functions on an immutable snapshot in the same actor as the Web request, rather than round-tripping database values through RPC, SQL text or JSON. Cross-actor messages may still copy values. The module does not automatically connect to [AlienDB](../lib/exp/db/) shards, enforce application row policies, or ship a durable write adapter.

For fenced reads, authorize the principal first, acquire a `DbReadCap` for the chosen snapshot with `lease-acquire`, and check `lease-check-read` at the data boundary. The lease owner registers helper actors with `lease-add-reader` before they read; each helper calls `lease-done-reader` when finished. Release the lease at the end of the request, not when a keep-alive connection closes. Revocation denies new reads; the authority keeps the pin until registered readers have finished or been fenced. Your adapter must tie real storage reclamation to that pin lifecycle. The [ACR test](../tests/web/acr_web_test.aln) demonstrates a live helper holding a pin across owner release and TTL fencing freeing it.

A long-lived owner, such as an actor that owns a database root, can avoid a round trip per read with the lease fast paths:

| Call | Use it for |
|---|---|
| `lease-renew` | Extend the TTL of an active, unrevoked lease without dropping the MVCC pin or re-monitoring readers. One round trip. |
| `lease-advance` | Move the pinned `snap-tx` forward (never backward) and refresh the TTL in one round trip. |
| `lease-advance-async` | Fire-and-forget watermark advance that returns the updated `DbReadCap` at once. The older snapshot stays pinned until the authority processes the message in mailbox order; calls from non-owners are ignored. |
| `lease-refresh` | Owner fence refresh in one authority turn and one round trip: advance the lease in place, or replace a revoked, expired or helper-pinned lease with a fresh one after dropping the owner from its readers. An error leaves the old cap untouched, including a request the authority reaches after the caller stopped waiting. |
| `lease-cap-valid-local-p` | Zero-hop local check: true when the snapshot is at or after the cap's `snap-tx` and `now-ms + margin-ms` is within the deadline. |

`lease-cap-valid-local-p` is sound **only** inside the monitored lease owner's own actor loop, with a fresh monotonic `now-ms` sample and a nonnegative margin; anywhere else, call `lease-check-read`. The [W6 benchmark](../bench/web/bench_w6_db.aln) shows the full pattern (local check per read, `lease-refresh` near the deadline, `lease-advance-async` every 64 commits), and the [lease fast-path suite](../tests/web/data_perf_test.aln) checks the safety invariants.

Save as `snapshot.aln` to see an in-process read at a previous commit. This example needs no actor lease because the store is local and immutable. Compile with `--acr` because the module also imports the actor and lease machinery.

```lisp
(import exp.web.data :as data)

;; Read the same key at two committed versions without encoding either value.
(def main () -> (list (? str))
  (let* ((first (data/mvcc-put (data/mvcc-new) "theme" "light"))
         (latest (data/mvcc-put (cdr first) "theme" "dark")))
    (list (data/mvcc-get-at (cdr latest) "theme" (car first))
          (data/mvcc-get-at (cdr latest) "theme" (car latest)))))
```

```bash
./build/alien --acr --strict-types --lib-dir lib --file snapshot.aln --run main
# ("light" "dark")
```

## Full-Stack Demo

[`examples/web/alienweb_fullstack.aln`](../examples/web/alienweb_fullstack.aln) wires the pieces together in one program: SafeHtml server rendering from MVCC state, a lease-fenced read, a typed RPC call, CDC delivery, SSE and WebSocket framing, and the Wasm dev host with reload. Its `--self-test` mode runs every path end to end and exits nonzero on failure:

```bash
./build/alien --acr --strict-types --lib-dir lib --file examples/web/alienweb_fullstack.aln --out-elf fullstack
./fullstack --self-test
# [PASS] alienweb_fullstack self-test passed
```

## Formal Verification

The [AlienWeb Lean 4 file](../bench/verify/web/AlienWebSafety.lean) proves **67 public theorems across 8 models** with Lean core only (no Mathlib, 0 `sorry`, 0 custom axioms):

| Model | Theorems | What it covers |
|---|---:|---|
| 1. `HtmlEscapeSafety` | 10 | HTML text and JSON-script escaping, URL scheme allowlist, `u-` ID prefixing |
| 2. `AlpnTlsSafety` | 7 | Unique monotonic TLS write sequence, FIFO KeyUpdate, close-once supervision |
| 3. `AlnrStreamSafety` | 7 | Odd monotonic stream IDs, stream phase machine, `GOAWAY` freeze, credit bounds |
| 4. `WebSessionProto` | 3 | Session protocol duality for unary, server-stream and live-view sessions |
| 5. `LiveCdcFreshness` | 5 | Monotonic CDC watermarks, watermark sweep and resync convergence |
| 6. `ReaderFenceLease` | 5 | A pin is released only after revocation and with zero active readers |
| 7. `Http1FramingSafety` | 17 | HTTP/1.1 request framing as in `server.aln` (CL/TE classification, strict decimal lengths, smuggling rejections, `411` for chunked without length) and path canonicalization as in `router.aln` |
| 8. `SafeHtmlStreamingSoundness` | 13 | The streaming `!strbuf` escapers and URL gate in `html.aln` emit no raw specials and match `HtmlEscapeSafety` byte for byte |

They are hand-written models, not a proof of every line of the native server or of an application's policies. The Alien tests exercise the implementation separately.

With Lean 4 installed and `alien-run` on `PATH`, run the narrow proof gate from the repository root:

```bash
PATH="$PWD/build:$PATH" ./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebSafety.lean
```

The gate checks the file, runs Lean with warnings treated as errors, and audits axiom reports. A missing Lean binary is not a pass.

## Test Suites

Run each suite from the repository root. Pure suites build under `--caps none`; the others need `--acr`. Most headers also list `-O1`, `-O2` and `ALIEN_ACR_SIM_SEED` variants; keep `-O1` and `-O2` results identical.

| Suite | Covers | Command |
|---|---|---|
| [`pure_web_test`](../tests/web/pure_web_test.aln) | Routing, HTML, middleware (JWT, cookies, CSRF, gzip), RPC projections | `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/pure_web_test.aln --run main` |
| [`html_perf_test`](../tests/web/html_perf_test.aln) | Fast escapers, URL gate, `SafeHtmlBuilder` and table renderer match the tree renderer bit for bit | `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/html_perf_test.aln --run main` |
| [`fuzz_proto_huff_test`](../tests/web/fuzz_proto_huff_test.aln) | Deterministic property and mutation fuzzing of Huffman, middleware, RPC, header and patch codecs | `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/fuzz_proto_huff_test.aln --run main` |
| [`acr_web_test`](../tests/web/acr_web_test.aln) | Live server, smuggling, TLS 1.3 ALPN, ALNR, CDC, leases | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/acr_web_test.aln --run main` |
| [`perf_http_alnr_test`](../tests/web/perf_http_alnr_test.aln) | Buffered HTTP/1.1 and ALNR v1 response ordering over loopback | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/perf_http_alnr_test.aln --run main` |
| [`tls_perf_test`](../tests/web/tls_perf_test.aln) | TLS request dispatch and single-owner shutdown | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/tls_perf_test.aln --out-elf tls-perf && ./tls-perf` |
| [`data_perf_test`](../tests/web/data_perf_test.aln) | `LeaseAuthority` fast paths and fencing invariants | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/data_perf_test.aln --run main` |
| [`cdc_perf_test`](../tests/web/cdc_perf_test.aln) | `CdcBroker` subscriber table churn, credit exhaustion, sticky gaps, resync acks, the 1,024 cap | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/cdc_perf_test.aln --run main` |
| [`ws_devhost_test`](../tests/web/ws_devhost_test.aln) | RFC 6455 WebSocket, SSE and the Wasm dev host over live sockets | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/ws_devhost_test.aln --run main` |
| [`slice_w_dev_reload_test`](../tests/web/slice_w_dev_reload_test.aln) | `alien-dev-v1` handshake rules, payload codec, revisions, shutdown | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/slice_w_dev_reload_test.aln --run main` |
| [`fuzz_smuggling_test`](../tests/web/fuzz_smuggling_test.aln) | Hostile HTTP/1.1 wire bytes (CL/TE desync, obs-fold, limits) and ALNR frame fuzzing over real sockets | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/fuzz_smuggling_test.aln --run main` |
| [`dst_chaos_test`](../tests/web/dst_chaos_test.aln) | Multi-seed chaos for TLS, admission, CDC and leases: no hangs, no FD leaks | `for s in 1 42 1337 99999 314159; do ALIEN_ACR_SIM_SEED=$s ./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/dst_chaos_test.aln --run main; done` |
| [`fuzz_ws_html_builder_test`](../tests/web/fuzz_ws_html_builder_test.aln) | WebSocket, SSE, HTML builder and socket-lifecycle regressions | `./build/alien --acr --strict-types --lib-dir lib --file tests/web/fuzz_ws_html_builder_test.aln --run main` |

The Node.js end-to-end checks ([`wasm_rpc_e2e.mjs`](../tests/web/wasm_rpc_e2e.mjs), [`slice_w_wasm_test.mjs`](../tests/web/slice_w_wasm_test.mjs), [`slice_w_host_test.mjs`](../tests/web/slice_w_host_test.mjs), [`alienpic_e2e_test.mjs`](../tests/web/alienpic_e2e_test.mjs)) need `node`; report them as skipped when it is missing.

## Benchmarks and Tuning

The [published web benchmark snapshot](../bench/web/README.md) has the full rates, latency, memory, checksums and methodology. All arms use four workers on Linux x86-64. The core suite is the median of 5 runs; the extended suite is the median of 3. The C column is a minimal hand-written `gcc -O3` epoll baseline, not an equivalent feature-complete stack.

| Workload | Unit | AlienWeb (`--acr -O2`) | C `-O3` | Go 1.27 | Node.js v24 | AlienWeb vs. C / Go / Node |
|---|---|---:|---:|---:|---:|---:|
| W1: Dynamic routed JSON API | req/s | **501,739** | 536,903 | 219,928 | 158,705 | 0.93x / 2.28x / 3.16x |
| W3: ALNR v1 unary binary RPC | RPC/s | **603,642** | 596,785 | 526,033 | 321,170 | 1.01x / 1.15x / 1.88x |
| W4: Escaped SSR, 100-row table (16 KiB nursery) | pages/s | 53,778 | 83,615 | 6,664 | 19,998 | 0.64x / 8.07x / 2.69x |
| W4: Escaped SSR, 100-row table (64 KiB nursery) | pages/s | **87,102** | 83,615 | 6,664 | 19,998 | 1.04x / 13.07x / 4.36x |
| W8a: HTTP plus 10k in-memory KV | req/s | **561,562** | 650,270 | 260,201 | 150,763 | 0.86x / 2.16x / 3.72x |
| W2: TLS 1.3 + HTTP/2 JSON, 16 streams | req/s | 13,058 | | 32,071 | | 0.41x vs. Go |
| W5: Live CDC, 1,000 subscribers | deliveries/s | **903,986** | | 686,268 | | 1.32x vs. Go |
| W5: Live CDC, 5,000 subscribers | deliveries/s | 302,615 | | 848,799 | | 0.36x vs. Go |
| W6: AlienWeb + AlienDB MVCC (10k rows) | req/s | **107,636** | | 101,552 | | 1.06x vs. Go |
| W7: `wasm32-web` ALNR RPC vs. Node `fetch` JSON | req/s | **7,930** | | | 7,883 | 1.01x vs. Node |

Go emits different but equivalent HTML entities on W4 and is checked for run-to-run determinism; every other arm matches the AlienWeb checksum. W8a exercises an in-memory KV lookup; W6 is the durable AlienDB plus lease-fence measurement. W7 is at parity within noise. W2 and W5-5000 are behind Go for runtime-level reasons outside `lib/exp/web/` (H2 frame coalescing in `acr_h2`, and the ACR compact park-block and message-node cache); W6 has headroom in a reusable amortized lease fence. See the [remaining gaps](../bench/web/README.md#remaining-runtime-level-gaps).

```bash
./bench/web/run_web_bench.sh              # W1, W3, W4 (default and 64 KiB nursery), W8a
RUNS=3 ./bench/web/run_extended_bench.sh  # W2, W5, W6, W7
./bench/web/profile_web.aln w1 w3 w4 w8a  # perf/strace profile of AlienWeb vs. C -O3
```

You need Go for the core load generator and the W2, W5 and W6 baselines; the C arm needs `gcc` and the Node.js arms and W7 need Node.js. The scripts print `[SKIP]` for missing tools. Compare throughput together with p50/p99 latency and peak memory, using the same worker and request budgets. Tune `ALIEN_ACR_WORKERS` for the standalone binary and measure `ALIEN_ACR_NURSERY_KB` on allocation-heavy pages rather than assuming a bigger nursery always wins (W4 gains 62% from 64 KiB; other workloads may not). For plain HTTP, set body, socket and timeout budgets through `WebServerOpts`; do not increase them solely to meet a throughput target. The TLS entry point does not expose those options. See [ACR runtime tuning](ACR.md) for the worker and nursery controls.
