<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-web-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-web-banner-light.svg">
    <img src="assets/alien-web-banner-light.svg" alt="AlienWeb: High-Performance Verified Web Stack" width="440">
  </picture>
</p>

# AlienWeb User Guide (`web`)

AlienWeb is an opt-in web stack built on [ACR](ACR.md). Use the same typed request and response values for a JSON API, server-rendered HTML, or HTTP-encapsulated RPC, served over HTTP/1.1, TLS 1.3 + HTTP/2 or HTTP/3 over QUIC.

The native server and wire codecs are written in Alien and need no C library or reverse proxy. The browser client uses an Alien Wasm codec and a small JavaScript transport bridge.

Pure modules add JWT, CSRF, PKCE and rate limiting, streaming multipart uploads, byte ranges with precompressed variants, and W3C Trace Context with Prometheus metrics and health probes.

This guide describes the checked-in APIs. The [design](ALIEN-WEB-DESIGN.md) also describes proposed integrations and protocols that are not turnkey in the current implementation.

## Quick Start: HTTP/1.1, JSON, and HTML

Run from the repository root on Linux with `build/alien` available. See the [repository quickstart](../README.md#quickstart) if you need to build the compiler first. Save this as `web-demo.aln`:

```lisp
(import result :as res)
(import web.types :as web)
(import web.router :as route)
(import web.html :as html)
(import web.server :as server)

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

Stop the demo with Ctrl+C. [`web-server-start`](../lib/web/server.aln) creates four `SO_REUSEPORT` listeners by default, with one acceptor actor per listener, so it is not necessary to run four processes.

The handler itself is pure; the server owns networking, time and actor lifecycle. In a longer-running application, keep the handle and use `web-server-stop` to request shutdown of the acceptors.

## Typed Routing and Canonical Paths

[`web.router`](../lib/web/router.aln) compiles a list of method, pattern and handler-ID triples at startup. Dispatch returns a `RouteHit` with the ID and captured strings, `RouteMethodNotAllowed` with an `Allow` value, or `RouteNotFound`.

The router does not invoke your handler or rewrite the request. The quick start dispatches by ID; the digit-only constraint is what makes its direct JSON interpolation safe. Use a JSON encoder for general strings.

- **`/users/me`:**
  - **Matches:** Exact literal path
  - **Captures:** None
- **`/users/:id<i64>`:**
  - **Matches:** One segment of 1 to 18 ASCII digits
  - **Captures:** `id` as a string, not an integer
- **`/users/:slug` or `/users/:slug<str>`:**
  - **Matches:** One nonempty segment
  - **Captures:** `slug` as a string
- **`/static/*path`:**
  - **Matches:** A trailing path such as `/static/css/app.css`
  - **Captures:** `path` as `css/app.css`

Exact routes take precedence over parameter routes, which take precedence over wildcard routes when both match. The builder rejects duplicate routes and ambiguous sibling parameter patterns for the same method.

`router-match-with-head` tries an explicit `HEAD` route, then falls back to `GET`; the server suppresses the body for `HEAD`.

Pass the path without the query string. Paths with `//`, literal `.` or `..` segments, or a trailing slash other than `/` are rejected before route selection, not redirected.

This is not a filesystem safety check or a URL decoding API. Don't decode a wildcard into a filename; use a startup asset manifest instead. To see a literal dot segment reach the router (curl otherwise removes it):

```bash
curl --path-as-is -si "http://127.0.0.1:$PORT/api/./users/42"
# 404
```

The [pure web suite](../tests/web/pure_web_test.aln) has runnable route registrations for all four forms, precedence, and conflict checks.

## Safe Server-Rendered HTML

[`web.html`](../lib/web/html.aln) exposes the `SafeHtml` type, but not its constructor. `RespHtml` requires that type, so an ordinary string cannot be passed to this response variant. Escaping and checks on dynamic values happen at render time.

This version uses constructors rather than an HTML template macro. Treat rendered values as opaque and use them unchanged: the current boxed representation is not a security boundary against application code that deliberately manipulates struct fields with generic vector operations.

- **`h-text`:** Literal text, including untrusted user input. The renderer escapes it.
- **`h-el`:** An element with a symbol tag, typed attributes and child nodes. Tags and attributes are allowlisted.
- **`h-frag`:** A list of sibling nodes without a wrapper tag.
- **`h-json-script`:** Non-executable JSON data with a reserved `aw-` ID. JSON is validated and script-sensitive characters are escaped.
- **`h-bootstrap`:** An external script looked up by asset symbol in an operator-owned `ScriptManifest`. Only approved local URLs and a valid CSP nonce are accepted.

The closed `HtmlNode` ADT has no raw HTML branch. Use `html-render-safe` with `resp-html-safe` as in the quick start, or use `resp-html` with a node, manifest and request environment so the renderer takes the nonce from the request:

- **ID & name prefixing:** ordinary `id` and `name` values are stripped of control bytes and prefixed with `u-` (with special handling for recognized `meta` names), keeping them out of the reserved `aw-` namespace.
- **URL allowlisting (`AUrl`):** admits HTTP(S), `mailto:`, single-slash local paths, `./`, `../`, fragments and query references; substitutes `#blocked-url` for disallowed input, including control bytes, backslashes and protocol-relative URLs.

The HTTP serializers reject active HTML, XML and SVG content types on ordinary byte responses. `resp-raw-html-unsafe` is an explicit opt-out, not a sanitizer; keep it out of untrusted data paths. Vetted static assets have a separate opt-in for active formats.

### Streaming `SafeHtmlBuilder`

For hot pages, `SafeHtmlBuilder` emits the same escaped output as the tree renderer without allocating an `HtmlNode` tree. Each call returns a new builder value, and `html-sb-finish` closes any open elements and seals the result as `SafeHtml`.

The builder applies the same tag and attribute allowlists, void and RCDATA rules, `u-` ID prefixing, URL gate and depth bound as `html-render-safe`; the [HTML equivalence suite](../tests/web/html_perf_test.aln) checks that the two paths produce the same bytes.

- **`html-builder-new`:** Empty builder.
- **`html-sb-open` / `html-sb-end-open`:** Start an element by symbol tag, then finish its start tag. Disallowed tags drop their whole subtree.
- **`html-sb-attr` / `html-sb-attr-url` / `html-sb-attr-id`:** Plain (`AAttr` rules), URL (`AUrl` rules) and `u-`-prefixed `id` attributes, all attribute-escaped.
- **`html-sb-text` / `html-sb-int`:** Escaped text and decimal integers.
- **`html-sb-close` / `html-sb-finish`:** Close the innermost element; close everything and seal to `SafeHtml`.

`html-render-table-page-safe` renders a whole escaped table page straight into one presized `!strbuf` (the W4 benchmark path). Save as `builder.aln`:

```lisp
(import web.html :as html)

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

[`web.mw`](../lib/web/mw.aln) wraps a handler without adding effects. Put authentication and authorization before protected business logic; the presence of a middleware module does not enable it globally.

- **CORS:** Build a policy with `cors-cfg-build`, then wrap with `mw-cors`.
  - Prefer exact origin strings including scheme and port; wildcard with credentials is rejected.
  - Ordinary denied requests lose downstream `Access-Control-Allow-*` headers; denied preflights get `403`. CORS does not authenticate a request or prevent all cross-origin writes.
- **Security headers and CSP:** `mw-security-headers` adds `nosniff`, frame denial, referrer policy and CSP, with HSTS when configured for TLS.
  - The TLS server derives a per-request 128-bit nonce value from kernel CSPRNG output; if there is no valid nonce (including on the plain HTTP listener), CSP uses `script-src 'none'`. Render bootstrap scripts using the same request environment that the middleware sees.
- **Profile A Wasm CSP (opt-in):** a `CspCfg` selects the policy (`default-csp-cfg` keeps the strict policy above).
  - `wasm-csp-cfg` sets `allow-wasm-eval` and produces `default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; ...` (never `'unsafe-eval'`).
  - Pass a port from 1 to 65535 to add `ws://127.0.0.1`, `ws://localhost` and `ws://[::1]` on that port to `connect-src` for a dev reload socket; `0` adds none. Use `mw-security-headers-opt` or `mw-csp-header-wasm` to apply it, and `csp-policy-str-opt` to inspect the exact string. Enable it only for routes that load Wasm.
- **JWT:** `mw-jwt-auth` uses a pinned `JwtProfile` and a separate application authorization predicate.
  - Configure nonempty issuer and audience expectations; the verifier requires expiration and a subject, and refuses tokens when trusted Unix time is unavailable. A valid signature is not authorization to access an object.
- **Cookies:** `cookie-seal` and `cookie-open` use ChaCha20-Poly1305 AEAD. Configure TLS for `__Host-` naming and secure attributes, bind to the expected host, and supply a fresh 12-byte CSPRNG nonce to each seal. The app owns the key ring and session lookup. Do not use example fixture keys or nonces in deployments.
- **CSRF:** Wrap cookie-authenticated mutations with `mw-csrf`.
  - Provide a way to resolve the authenticated session ID and issue masked tokens with `csrf-make-token`.
  - The middleware checks the token in `X-CSRF-Token`, enforces same-origin Fetch Metadata when present, and checks any supplied Origin (requiring the expected Origin without Fetch Metadata). Keep `GET`, `HEAD` and `OPTIONS` non-mutating.
- **Compression:** Enable `mw-gzip` only for public byte responses; eligible gzip and identity variants carry `Vary: Accept-Encoding`.
  - Auth state, cookies, credentials, peer certs and recognized sensitive response headers (including `Set-Cookie`, `X-CSRF-Token` and `X-Aw-Grant`) suppress compression.
  - The guard cannot identify a secret embedded only in a body; don't opt such routes in. HTML and asset response variants are not compressed by this middleware.
- **Static assets:** Build a startup map of public asset IDs to `VerifiedAsset` values with `verified-asset-create` and pass it through `web-opts-with-assets` to `web-server-start-opts`.
  - Return `resp-asset-id` for an allowlisted ID, not a user-provided filesystem path. The plain HTTP server uses `sendfile`, manifest MIME type and ETag.
  - The builder checks metadata and path syntax, not the on-disk bytes or symlink targets: use an operator-owned immutable directory and verify file size/content at deployment. The TLS frontend does not serve this asset variant; for whole Wasm or SPA bundles, use `web.static_bundle` below.

For HS256 tokens, double-submit CSRF, OAuth2 PKCE and rate limiting without the `JwtProfile` machinery, see the pure [`web.auth`](#auth-csrf-pkce-and-rate-limiting) module below.

### Opt-in response compression and request decoding

- Use [`web.compress`](../lib/web/compress.aln) with a validated `CompressCfg` and a method-qualified route audit from `route-inventory`. Unclassified routes do not compress. `CompressPublic` is a claim that the response is identical across clients and contains no secrets; only this policy permits HTML. `CompressExplicitOptInNoSecrets` allows private or no-store non-HTML responses, but still refuses credentials, sensitive headers, CSRF markers and `no-transform`. A marker scan is not a proof of safety.
- Install `mw-compress` outside the router as the only owner of `GET` and `HEAD` validators. Never stack it with `mw-gzip` (which could encode a secret marker before the new guard sees it) or `mw-conditional` (which would run preconditions twice). Use standalone `mw-conditional` on a stack without compression. For a `HEAD` with matching `GET` metadata and length, leave the body for the transport to suppress.
- The shared negotiator joins repeated `Accept-Encoding` fields, excludes `q=0`, and picks identity for absent, empty or oversized input. It deliberately sends identity instead of `406` when no offered coding is acceptable. Eligible responses merge `Vary: Accept-Encoding` even when sent uncompressed. `EtagWeaken` shares one weak validator; use `EtagVariantHash` to hash the exact encoded bytes. Compression removes the identity body's `Content-Length`, `Content-Digest` and `Repr-Digest` from both headers and trailers.
- [`web.compress_req`](../lib/web/compress_req.aln) is a separate opt-in. Install `mw-decompress-req` after rate admission and never inside `with-arena`. The same arena restriction applies to `req-decode` and `req-decode-body`; decode with trap mode 0 or 3. Reject active codings in pre-body hooks that bypass the decoder. The decoder refuses stacked codings, accepts one gzip member, one non-skippable zstd frame, or (when explicitly opted in via `CodingBr` in `ReqDecodeCfg.allow`) one RFC 7932 Brotli stream via [`brotli`](../lib/brotli.aln), and enforces input, output, window, ratio and work limits. `req-decode-cfg-default` keeps `br` off by default.
  - The default 100:1 ratio can refuse legitimate highly repetitive bodies with `413`. The ratio-derived output cap has a 64-byte floor. Data blocks are limited to `1 + cap / 1024`; very frequent flushes can reach that limit. Ordinary empty stored and fixed DEFLATE flush blocks do not spend the empty table-building budget. After a successful decode, the middleware sets one decoded `Content-Length` and removes `Transfer-Encoding` and the old digests.
  - **Brotli budget compatibility limit:** [`brotli`](../lib/brotli.aln) enforces output (`<= 64 MiB`), window (`1 KiB..16 MiB`, `WBITS 10..24`; large-window extension headers return `BrotliUnsupported "large-window"`), peak auxiliary-table + scratch (`1,048,576` entries / 8 MiB), empty/metadata block (`0..64`, default `8`), and unified work (`8 * len(s) + 4 * max-out + 65536`) budgets. These budgets intentionally reject hostile or extreme streams, including otherwise valid RFC 7932 streams whose prefix-table work, inverse move-to-front work, repeat expansion, auxiliary-table footprint, or empty/metadata meta-block count exceeds the configured limit.
  - The [hostile decode benchmark](../bench/web/w7_hostile_decode_bench.aln) checks seven 256 KiB workloads at the default limits. It uses the native `--bench` and `--gc-stats` flags to measure elapsed time and process GC statistics, with a fixture-only control and an optional small-nursery run. These counters do not attribute allocations to the decoder's builder or prove zero-copy finalization.

### Verified Static Bundles

[`web.static_bundle`](../lib/web/static_bundle.aln) serves a pure, startup-manifest bundle for Alien-UI and WebAssembly apps:

- **Registration:** start from `static-bundle-empty` (Profile A Wasm CSP on, `/` mapped to `/index.html`) and register assets with `static-bundle-add-asset` (in-memory body) or `static-bundle-add-manifest-asset` (disk-backed, served through `resp-asset-id`).
  - Both go through `verified-asset-create`, so traversal and raw SVG are rejected at startup, and HTML must be opted in per asset.
- **Responses & caching:** `static-bundle-handle-req` (or the `static-bundle-handler` adapter for `web-server-start`) answers `GET` and `HEAD` with exact MIME types, `nosniff`, `ETag`, frame denial, and the bundle's `CspCfg`. `If-Match` uses strong comparison and can return `412`; `If-None-Match` uses weak comparison and can return `304`.
  - Sets generation-aware `Cache-Control`: `no-cache` for HTML, manifests and service-worker files, and immutable for hashed `/v/` assets.
- **Policy setters & aliases:** `static-bundle-with-csp`, `static-bundle-with-sw-scope` and `static-bundle-with-default-index` adjust the policy (`static-bundle-new` and `static-bundle-serve` are aliases of `static-bundle-empty` and `static-bundle-handle-req`).

In-memory assets also support byte ranges and precompressed variants:

- **Range (RFC 9110):**
  - A `GET` with one `Range: bytes=S-E`, `S-` or `-N` range gets `206 Partial Content` with `Content-Range: bytes S-E/TOTAL`; a range starting at or past the end gets `416` with `Content-Range: bytes */TOTAL`.
  - Multi-range, malformed or reversed specs, and two or more `Range` field lines (RFC 9110 5.3 joins them into one multi-range list), fall back to a full `200`, and so does an `If-Range` that is weak or does not match the strong ETag.
  - A non-zero suffix range of an empty asset is satisfiable per RFC 9110 but has no `206` form, so it also gets the full `200`; `bytes=-0` and every `S-` or `S-E` range of an empty asset get `416`. `static-parse-byte-range` returns the `ByteRange` ADT (`RangeValid`, `RangeUnsatisfiable`, `RangeIgnore`) for your own handlers.
- **Pre-compressed br, zstd and gzip:**
  - [`static-bundle-add-precompressed`](../lib/web/compress_static.aln) requires registered in-memory identity bytes. It creates gzip and can verify an offline zstd variant. [`static-bundle-add-precompressed-br`](../lib/web/compress_static.aln) verifies an offline Brotli variant against the identity bytes using [`brotli`](../lib/brotli.aln) (`brotli-decompress-limits`). Only strictly smaller variants that decode to the exact identity bytes are registered, with strong tags of their encoded bytes. A verified variant that is not smaller removes any old variant of the same coding, without affecting sibling codings.
  - `static-bundle-add-encoded` (deprecated for `br`; prefer `static-bundle-add-precompressed-br`) attaches an unverified variant with a derived weak tag such as `W/"v1-js-br"`, which never satisfies `If-Range`. `static-bundle-add-encoded-tagged` instead accepts a distinct strong tag whose byte accuracy is the caller's responsibility.
  - **Bounded-chunk streaming compression & offline sidecars:** [`web.compress_stream`](../lib/web/compress_stream.aln) provides an affine `!record` `CStream` (`cstream-new`, `cstream-push!`, `cstream-finish!`) over `deflate/deflate-compress-chunk` (carrying 0..7 trailing bits between 1..65,535-byte chunks with zero spurious empty blocks), `compress-stream-decide` (enforcing `CompressPublic` and the BREACH Tier-1 floor), RFC 9112 chunked framing, and the O(1)-memory chained 64 KiB SHA-256 identity digest. [`web.compress_stream_io`](../lib/web/compress_stream_io.aln) generates atomic content-addressed gzip sidecars (`compress-stream-file`) and admits them at boot (`compress-stream-register-sidecar` / `compress-stream-register-sidecar-routes`) only when the path is under explicit `SidecarPolicy.public-prefixes`, the path's route policy is `CompressPublic` (refusing `CompressNever` and `CompressExplicitOptInNoSecrets` even under `public-prefixes`), and a bounded streaming [`inflate_stream`](../lib/inflate_stream.aln) decompression proves byte-for-byte equality with the identity file. Pass `(sidecar-server-assets bundle)` into `WebServerOpts.assets` (`web-opts-with-assets`) so the plaintext HTTP/1.1 `sendfile` path serves registered manifest variants while preserving all `StaticBundle` security headers (`Cache-Control`, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Content-Security-Policy`, and `Service-Worker-Allowed`).
  - **Sidecar deployment & transport invariants:**
    - Nothing user-specific, generated per request, or confidential may live under `SidecarPolicy.public-prefixes`.
    - The static root directory must remain immutable while the server runs and serves sidecars (identity and sidecar files are read from disk at request time after boot-time verification).
    - `RespAssetId` manifest sidecars are served on the plaintext HTTP/1.1 server only; TLS 1.3, HTTP/2, and HTTP/3 frontends answer `501 Not Implemented` for `RespAssetId`.
  - The shared negotiator uses the lowest weight among duplicates and prefers `br`, then `zstd`, then `gzip` for equal weights. The selected representation's headers include canonical `Vary: Accept-Encoding`; a `304` retains that field and the selected ETag, not `Content-Encoding`. Re-registering the base asset invalidates its encoded variants.

Save as `bundle.aln`:

```lisp
(import result :as res)
(import web.static_bundle :as sb)
(import web.server :as server)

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

[`web.tls_split`](../lib/web/tls_split.aln) advertises `h2` and `http/1.1` via ALPN and routes both to the same `WebReq` and `WebResp` handler. HTTP/2 uses the [ACR HPACK implementation](../lib/acr_h2_hpack.aln) with RFC 7541 Huffman coding.

The standalone [`acr_huff`](../lib/acr_huff.aln) codec implements the same Huffman codebook and is independently exercised by the web tests.

The TLS entry point here is for buffered requests and responses, not a promise of every streaming mode in the design. Use `Content-Length` for HTTPS HTTP/1.1 uploads; chunked uploads are not implemented on that frontend.

Save as `tls-demo.aln`. The self-signed certificate and `curl -k` are **only for this loopback demo**.

This entry point accepts a single DER certificate and the matching 32-byte Ed25519 seed, not PEM files, alternate key algorithms or a configurable intermediate chain. Use a certificate your clients can verify before deploying, and leave client verification enabled.

```lisp
(import result :as res)
(import acr_tls :as tls)
(import web.types :as web)
(import web.tls_split :as server)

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

## HTTP/3 over QUIC

[`web.h3_server`](../lib/web/h3_server.aln) serves the same `WebHandler` over RFC 9114 HTTP/3 (ALPN `h3`) on the pure-Alien [`acr_quic`](../lib/acr_quic.aln) and [`acr_h3`](../lib/acr_h3.aln) transports.

Start from `h3-default-cfg` (loopback host, ephemeral port, fresh Ed25519 identity, 64 connections x 100 streams, 30 s idle timeout, the default body limit, `Alt-Svc` `ma=86400`, security headers with the default CSP) and adjust it with the `h3servercfg-with-*` setters; `h3-validate-cfg` checks every bound. Save as `h3-demo.aln`:

```lisp
(import result :as res)
(import acr_h3 :as h3)
(import web.types :as web)
(import web.h3_server :as h3s)

;; Serve one AlienWeb handler over HTTP/3, then fetch it with the pinned in-process client.
(def xa-cli-main () -> i64 (!io !fs-ro !actors !try)
  (match (h3s/h3-server-start (h3s/h3-default-cfg)
           (lambda ((req web/WebReq) (env web/ReqEnv)) -> web/WebResp
             (web/resp-json 200 "{\"proto\":\"h3\"}")))
    ((res/Err e) (print e) 1)
    ((res/Ok srv)
     (let ((cl (h3s/h3-client-connect "127.0.0.1" (h3s/h3-server-port srv) (h3s/h3-server-pub srv) 5000)))
       (if (null cl)
         (progn (print "connect failed") 1)
         (let ((r (h3s/h3-client-get cl "/" 5000)))
           (print (if (null r) "no response" (cat (str (h3/h3response-status r)) " " (h3/h3response-body r))))
           (h3s/h3-client-close cl)
           (h3s/h3-server-stop srv)
           0))))))
```

```bash
./build/alien --acr --strict-types --lib-dir lib --file h3-demo.aln --out-elf h3-demo
./h3-demo
# 200 {"proto":"h3"}
```

Every request is admitted fail closed by `h3-admit-request`, in this order:

1. **Method filter (`405` / `501`):** `TRACE` returns `405`; `CONNECT` returns `501`.
2. **Request target (`400`):** rejects targets in neither origin-form (a path starting with `/`) nor `*` for an `OPTIONS` request without a query (RFC 9114 Section 4.3.1, checked here for every `:scheme`; `acr_h3` checks it only for `http` and `https`).
   - Also rejects a path or query outside visible ASCII or with a `%` not followed by two hex digits, matching the HTTP/1.1 server's rule (RFC 3986 Section 2.1).
3. **RFC 9114 fields (`400`):** `h3-validate-fields` / `h3-forbidden-header-p` enforce lowercase token names, no connection-specific fields, `te` only `trailers`, no CR/LF/NUL/CTL, and known unique pseudo-headers first.
4. **RFC 8470 replay gate (`425`):** `h3-check-early-data` / `h3-0rtt-safe-p` allow early data, or any `Early-Data` field, only for `GET`, `HEAD` and `OPTIONS` when `allow-0rtt-idempotent` is set.
5. **Authority allowlist (`421`):** rejects `:authority` outside a nonempty `strict-host-allowlist` (`h3-host-allowed-p`).
6. **Body limit (`413`):** rejects bodies above `max-body-bytes`.
7. **Concurrency cap (`503`):** rejects in-flight handler calls above `max-conns x max-streams-per-conn`.

Handler execution and lifecycle helpers:

- **Fault isolation:** each handler call, together with rendering and finalizing its response (a deferred `SafeHtml` table page runs its cell functions only then), runs under `xa-try`, so a crash yields `500` on its own stream only.
- **Finalization (`h3-finalize-resp`):** maps a status outside 200..599 (`h3-final-status`), invalid header bytes or active HTML outside `RespHtml` to `500` and `RespAssetId` to `501`, strips hop-by-hop fields, and sets `nosniff` and `Alt-Svc`.
- **Routing & requests:** `h3-routed` dispatches through an `web.router` with `404` and `405` plus `Allow`; `h3-to-webreq` builds a `ProtoH3` request, splitting a query off origin-form targets only.
- **Telemetry, shutdown & `Alt-Svc`:** `h3-server-stats` returns an `H3Stats` snapshot (requests, in-flight and peak, status classes, panics, `425`/`413`/`503`/`421`/`400` counts), and `h3-server-stop` sends `GOAWAY`, drains, and closes the UDP socket.
  - To advertise HTTP/3 from an HTTP/1.1 or TLS listener, wrap its handler with `h3-mw-alt-svc` (or format the value with `h3-alt-svc-header`).

Limits today and test coverage:

- **0-RTT, connection cap & oversized bodies:** `acr_quic` does not implement 0-RTT, so every request arrives as 1-RTT data and the replay gate applies to forwarded `Early-Data` fields.
  - `max-conns` bounds in-flight handler calls rather than QUIC connections, and bodies far above the limit are reset with `H3_EXCESSIVE_LOAD` instead of answered with `413`.
- **Test client & suite:** the client helpers (`h3-client-connect` with a raw Ed25519 key pin, `h3-client-req`, `h3-client-get`, `h3-client-close`) are for tests and benchmarks. The [HTTP/3 suite](../tests/web/h3_server_test.aln) covers small-frame streaming and live loopback requests, including 24 multiplexed streams with a crashing sibling.
- **Frame budget:** only empty DATA and ignored extension frames count toward the 8,192-frame limit. Nonempty DATA remains subject to byte caps. [`acr-h3-request-cap-result`](../lib/acr_h3.aln) reports `Err 'frame-budget` separately from the byte cap and cancels only the affected stream. The optional-response client API still returns `nil` on failure.
  - With dynamic QPACK, the field sections of every interim response, of the final response and of its trailers decode under the request deadline, so a peer that unblocks one section after another cannot hold the client past it; a parse cut short this way reports `Err 'timeout`.

## Production Batteries: Auth, Uploads and Observability

Three pure modules (`--caps none --strict-types`) cover the usual production needs without new effects. Each one returns `Result` values or plain responses and is wired in as `PureMiddleware` or as a route handler.

### Auth, CSRF, PKCE and rate limiting

[`web.auth`](../lib/web/auth.aln) is fail closed throughout and compares secrets with the constant-time `auth-ct-eq`:

- **HS256 JWT:** `jwt-sign-hs256` and `jwt-verify-hs256` (secret, token, trusted Unix time, optional expected issuer and audience) require a secret of at least 32 bytes, `alg` exactly `HS256`, canonical base64url, an `exp` claim, valid `nbf`, and a positive trusted clock.
  - `none`, a wrong algorithm or extra segments are rejected. A valid token is still not object authorization.
- **CSRF:** `csrf-cfg-build` takes a 32-byte-plus secret, cookie name, header name and expected Origin.
  - `csrf-token-make` mints an HMAC-bound `<nonce>.<mac>` token for a session ID and a fresh nonce of at least 16 bytes, and `csrf-verify` checks it in constant time.
  - `csrf-middleware` passes `GET`, `HEAD` and `OPTIONS` (`csrf-safe-method-p`), requires same-origin `Sec-Fetch-Site` or the exact Origin, and answers `403` unless the cookie and header (or `csrf_token` form field) tokens match and verify for the session your function returns.
- **OAuth2 PKCE (RFC 7636):** `pkce-verifier-valid-p` enforces 43 to 128 unreserved characters, `pkce-code-challenge-s256` computes `BASE64URL(SHA256(verifier))`, and `pkce-verify-s256` compares in constant time.
- **Rate limiting:** `rate-limiter-new` validates a `RateLimitCfg` (capacity, refill per second, at most 65,536 keys) into an immutable `RateLimiter`.
  - `rate-limiter-check` returns a `RateLimitRes` with the allowed flag, the next limiter, `retry-after-ms` and remaining tokens; the oldest key is evicted at `max-keys`.
  - `rate-limit-handle` and `rate-limit-middleware` thread the limiter through a handler and answer `429` with `Retry-After` and `X-RateLimit-Remaining`. Keep the limiter in the actor that owns the listener state.

### Streaming multipart uploads

[`web.upload`](../lib/web/upload.aln) parses RFC 7578 `multipart/form-data` incrementally:

- **Streaming & one-shot API:** `multipart-extract-boundary` validates the `Content-Type` boundary; `multipart-stream-new`, `multipart-stream-feed` (any chunk size down to one byte; tiny feeds are merged so dribbling costs no per-feed heap), and `multipart-stream-finish` parse incrementally.
  - Returns the `MultipartPart` list (name, sanitized filename, content type, data); `multipart-parse` does it in one call.
- **Bounds & errors (`MultipartCfg`):** bounds parts, bytes per part, total bytes and header bytes and can restrict content types. `multipart-default-cfg` allows 64 parts, 1 MiB per part, 4 MiB total and 8 KiB of headers; errors are a `MultipartErr` with status `400` or `413`.
- **Strict parameter & header grammar:** quoted parameter values may contain `;` (`filename="a;b.txt"`), and every `Content-Type` and `Content-Disposition` parameter, known or not, must be a token name with a token or quoted-string value.
  - An unclosed or misplaced quote is a `400`, so no parameter can hide a later `boundary=` or `filename=` that a `;`-splitting proxy would see.
  - Part headers containing control bytes are rejected, and RFC 2046 transport padding (up to 256 spaces or tabs) after a boundary delimiter is accepted.
- **Filename sanitization:** `upload-sanitize-filename` strips path separators, `..` (also when it only appears after other bytes are stripped), control bytes, quotes and angle brackets. Never use a client filename as a path; store uploads under your own generated names.

### Trace Context, Prometheus and probes

[`web.otel`](../lib/web/otel.aln) implements W3C Trace Context Level 1, metrics, and probes:

- **Trace Context:** `otel-parse-traceparent` accepts only lowercase `00-<32 hex>-<16 hex>-<2 hex>` (exactly 55 bytes) with nonzero IDs, parses a future version `01` to `fe` by its version-00 prefix keeping only the sampled flag, and rejects the reserved `ff`.
  - `otel-format-traceparent` prints a `TraceContext`, and `otel-middleware` continues an incoming trace (or starts one) with a deterministic child span from `otel-new-trace-id` / `otel-new-span-id` and echoes a valid `tracestate`.
- **Metrics registry (`OtelRegistry`):** `otel-registry-new`, `otel-record-req`, `otel-set-active-conns`, and `otel-inc-active-conns` keep request counts per method, route and status class (at most 2,048 label sets, then one bounded `__overflow__` series), a 14-bucket latency histogram with saturating counters and an active-connection gauge.
- **Prometheus & probes:** `otel-render-prometheus` emits text format 0.0.4 with escaped labels (`otel-prom-escape-label`), and `otel-metrics-handler`, `otel-healthz-handler` and `otel-readyz-handler` (`200` or `503`) serve `/metrics` and probes with `no-store` and `nosniff`.
  - The registry is a value: record into it from the actor that owns it, then hand a snapshot to the metrics handler.

Save as `batteries.aln` to try the three modules together:

```lisp
(import result :as res)
(import web.auth :as auth)
(import web.upload :as up)
(import web.static_bundle :as sb)
(import web.otel :as otel)

;; Exercise PKCE, rate limiting, a split multipart upload, byte ranges and Prometheus output in pure code.
(def main () -> (list str)
  (let* ((rl (match (auth/rate-limiter-new (auth/make-ratelimitcfg 2 1 1024)) ((res/Ok r) r) ((res/Err e) (error e))))
         (r1 (auth/rate-limiter-check rl "ip:1" 1000 1))
         (r2 (auth/rate-limiter-check (auth/ratelimitres-limiter r1) "ip:1" 1000 1))
         (r3 (auth/rate-limiter-check (auth/ratelimitres-limiter r2) "ip:1" 1000 1))
         (body "--XB\r\nContent-Disposition: form-data; name=\"f\"; filename=\"../../etc/passwd\"\r\nContent-Type: text/plain\r\n\r\nhello\r\n--XB--\r\n")
         (st0 (match (up/multipart-stream-new (up/multipart-default-cfg) "XB") ((res/Ok s) s) ((res/Err e) (error (up/multiparterr-msg e)))))
         (st1 (match (up/multipart-stream-feed st0 (sub body 0 40)) ((res/Ok s) s) ((res/Err e) (error (up/multiparterr-msg e)))))
         (st2 (match (up/multipart-stream-feed st1 (sub body 40 (len body))) ((res/Ok s) s) ((res/Err e) (error (up/multiparterr-msg e)))))
         (parts (match (up/multipart-stream-finish st2) ((res/Ok ps) ps) ((res/Err e) (error (up/multiparterr-msg e)))))
         (reg (otel/otel-record-req (otel/otel-registry-new) "/api" "GET" "2xx" 1200)))
    (list (str (auth/pkce-verify-s256 "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
                                      "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"))
          (str (list (auth/ratelimitres-allowed r1) (auth/ratelimitres-allowed r2) (auth/ratelimitres-allowed r3)))
          (cat (up/multipartpart-filename (car parts)) "=" (up/multipartpart-data (car parts)))
          (match (sb/static-parse-byte-range "bytes=2-4" 10) ((sb/RangeValid s e) (cat (str s) "-" (str e))) (_ "other"))
          (match (sb/static-parse-byte-range "bytes=20-" 10) ((sb/RangeUnsatisfiable) "416") (_ "other"))
          (let ((p (otel/otel-render-prometheus reg))) (sub p (string-find p "http_requests_total{" 0) (string-find p "\n# HELP http_request_duration" 0))))))
```

```bash
./build/alien --strict-types --caps none --lib-dir lib --file batteries.aln --run main
# ("t" "(t t nil)" "passwd=hello" "2-4" "416" "http_requests_total{method=\"GET\",route=\"/api\",status_class=\"2xx\"} 1")
```

The third call is denied because the bucket of capacity 2 is empty at the same timestamp, and the traversal filename is reduced to `passwd`.

## Standalone signed webhooks

Use [`web.webhook_core`](../lib/web/webhook_core.aln) to verify the **raw** request body before decoding it. `webhook-verify-request` rejects duplicate signature or ID headers and returns the authenticated `X-Alien-Webhook-Id`. A sender signs `id.timestamp.payload` with HMAC-SHA256 using a distinct secret of at least 32 bytes per subscription. To authorize on metadata outside the payload, both peers must supply the same canonical metadata bytes; that variant signs a separate, length-framed input (`.<byte-count>:<metadata>.id.timestamp.payload`). The verifier accepts the previous key only through its configured Unix expiry. The default freshness window is 300 seconds, with 30 seconds of future skew.

Freshness does not stop replay within the window. Before producing side effects, atomically deduplicate on **(subscription scope, authenticated delivery ID)** in durable storage. Retain the ID for the whole supported retry and manual replay horizon. `webhook-dedup-check` is an immutable check-and-insert transition for a single owner; it rejects new IDs if full and does not replace durable storage or coordinate replicas.

[`web.webhook`](../lib/web/webhook.aln) is an opt-in `--acr` client with no AlienMVC dependency. Use `webhook-breaker-start` with the desired global and per-tenant concurrency limits. Stop the pool with `webhook-breaker-stop` after its active leases have drained. Call `webhook-deliver` once per attempt with an unchanged logical ID; it obtains a fresh timestamp and signs with the supplied active key. The caller owns queuing and retry scheduling. Schedule `WebhookRetryable` with `webhook-backoff-ms`, optionally honoring a `Retry-After` delay in seconds. Do not schedule `WebhookPermanentFail` or `WebhookDelivered` for retry. A valid final `2xx` head is accepted even if the bounded response snippet is incomplete or empty.

The default policy permits HTTPS on port 443 only, with no redirects. If enabled, at most three same-origin `307`/`308` hops can follow a single `Location`. Every hop validates the entire DNS answer set and connects to a checked IP, retaining the original TLS identity and HTTP authority. Configure extras such as VPC CIDRs in the denylist and enforce network egress rules independently: a public IP can still route to a private service, and the resolver cannot report every upstream truncation. An empty CA argument selects the system trust store and fails closed if it is unavailable. IPv6-only TLS endpoints fail closed until the TLS client can dial IPv6. Never enable the HTTP and loopback test options or `ALIEN_WEBHOOK_ALLOW_LOOPBACK_TEST=1` in production.

Each pool tracks up to 1,024 canonical origins, with at most 64 slots charged to any one tenant. At its quota, a tenant adding a new origin can only recycle one of its own eligible slots. Below quota, it takes a free slot if one exists. If the table is full, it first looks for an eligible slot from another tenant, preferring the tenant with the most slots among those that can yield one. If no other tenant has an eligible slot, it can recycle one of its own. A slot is eligible only with no active connections and an available circuit (healthy or past its cooldown). If no eligible slot is found under these rules, the new origin is busy. Use a tenant ID from trusted subscription configuration.

The default circuit opens after three failures for 30 seconds, with a 3-second connect budget, 10-second attempt deadline and 16 KiB response snippet cap. The deadline bounds the response read loop, not outer return time: the existing TLS handshake, write and close APIs have fixed per-write/flush timeouts that cannot be shortened by the webhook client.

## Resilient Outbound HTTP/1.1+TLS Client

[`web.client_core`](../lib/web/client_core.aln) (pure, `--caps none --strict-types` and `wasm32`) and [`web.client`](../lib/web/client.aln) (`--acr --strict-types`, built over [`acr_http_pool`](../lib/acr_http_pool.aln) `http-pool-request-pinned-ex`) provide a bounded, SSRF-hardened outbound HTTP/1.1 and HTTPS client with zero `monitor` registrations.

- **Configuration and validation (`client-cfg-default`, `client-cfg-validate`):** defaults to HTTPS port 443 only, up to 5 redirects, 2 retries (200 ms to 10 s capped jitter), a 30 s absolute request deadline, 16 KiB wire header cap, 4 MiB response cap, 1 MiB request cap, 8 workers, 64 queued calls, 16 MiB queued bytes, 64 global / 16 per-scope physical keys, and 4 concurrent hops per physical key.
- **Request validation and credential partitioning (`client-req-validate`):** lowercases header names once, rejects case-folded duplicates, rejects framing/tracing headers (`host`, `content-length`, `transfer-encoding`, `connection`, `te`, `upgrade`, `trailer`, `proxy-*`, `traceparent`), and isolates credentialed hops. Callers carrying credentials in the body or custom headers (such as OIDC `ClientSecretPost`) must set trusted `ClientReq.cred-scope` so sockets stay partitioned under `"aw8c:<cred-scope>"`; credentialed requests without `cred-scope` run with `no-reuse = t`.
- **Single cross-origin redirect invariant (`client-redirect-next`):** follows `301`/`302`/`303`/`307`/`308` with exactly one `Location`, refuses HTTPS-to-HTTP downgrades (`ClientErrRedirect "downgrade"`) regardless of test flags, rewrites `POST` to bodiless `GET` on `301`/`302`/`303` (dropping representation and `Expect` headers), and on any cross-origin hop refuses unsafe methods (`PUT`, `PATCH`, `DELETE`, and `307`/`308` `POST`, with or without a body) and any non-empty body (`ClientErrRedirect "unsafe-resend"`), forwarding only the fixed allowlist minus `sensitive-headers` from the previous hop's sanitized headers into the uncredentialed `"aw8"` partition.
- **Retries (`client-retry-next`):** only idempotent methods (`GET`, `HEAD`, `OPTIONS`, `PUT`, `DELETE`) retry under the shared request budget. Eligible outcomes are plaintext `PoolErrConnect`, `PoolErrReset0` (no response bytes), and `429`/`502`/`503`/`504`. Retries honor `Retry-After` outside worker slots. If the retry-timer table is full, a received response is returned as is. A reset after response bytes arrive (`PoolErrReset`), TLS connector failure, trust refusal, timeout, oversize response, or local refusal is never retried.
- **Per-hop circuit breakers (`breaker-admit`, `breaker-record`):** up to `CLIENT-MAX-BREAKERS` (1,024) entries, with deterministic eviction preferring idle closed origins. Generation-fenced half-open probes are released on worker exit or `breaker-tick`.
- **Per-hop SSRF, explicit reservation handoff and wedged-worker retirement (`client-start`, `client-request`, `client-stop`, `client-stats`):** every redirect hop and retry re-validates literals and DNS answers (wrapping literals, unwrapping IPv4-mapped IPv6 addresses, and mapping `> 16` answers to `ClientErrSsrf`) before dialing the validated IPv4 literal, emitting a fresh W3C `traceparent` span ID on every traced call and hop. Body-bearing calls reserve bytes before enqueuing `CgCall` and route timed-out waits or refused sends through an acknowledged `CgCancel` handoff with a 256-entry early-cancel tombstone table. Workers complete a fenced `(worker-id, assign-gen)` `CgAck` closing handshake, and workers wedged past `deadline + 1 s` are replaced up to cap `K` while keeping their transport permits and pinning `CgAckRetire` inside their wedged entry until `__acr_rt_pid_alive` confirms exit. `client-stop(c, deadline-ms)` takes a relative drain duration in milliseconds, closes the underlying pool once, and caches the exact first stop result (`t` vs `nil`) permanently via a zero-capture sentinel actor. Never enable `allow-http-for-test` or `ALIEN_WEB_CLIENT_ALLOW_LOOPBACK_TEST=1` in production.

## Pure-Alien Typed RPC

[`web.aln_rpc`](../lib/web/aln_rpc.aln) provides `ALNR` v1 binary framing, stream-state and credit primitives, and bounded `ABV1` codecs. The 16-byte little-endian frame header carries magic, version, kind, flags, stream ID and payload length.

Multiplexing is part of the framing model. The checked-in [`web.rpc_net`](../lib/web/rpc_net.aln) server/client implement **unary** calls over loopback TCP with stream IDs, not a general streaming or raw TLS deployment path.

[`web.rpc_dsl`](../lib/web/rpc_dsl.aln) provides `defmsg` for a typed struct and its ABV1 encoder, and `rpc-service-build` for a registry of explicitly declared methods. The registry invokes handlers on payload bytes; keep validation and decoding at the boundary and pass typed values to business logic.

`rpc-call-local` skips the network hop but still takes a payload string; call your underlying typed business function directly to skip serialization too. Method authority and idempotency fields describe policy, not an automatic authorization or retry mechanism.

- **ALNR over HTTP:** `rpc-dispatch-alnr-http` handles unary ABV1 bodies with `application/x-alien-rpc`; the app mounts the POST route.
- **JSON over HTTP:** `rpc-dispatch-json-http` checks `application/json` and dispatches a unary payload. The app supplies the JSON handler.
- **JSON-RPC 2.0:** `rpc-dispatch-jsonrpc` processes a single request with an ID and validates the JSON result.
- **gRPC:** `rpc-dispatch-grpc-frame` converts a unary, uncompressed gRPC message frame to a handler call. Mounting a gRPC service and defining its Protobuf messages are separate steps.
- **GraphQL:** `rpc-dispatch-graphql-guarded` parses and validates a document and checks depth and complexity before invoking your resolver.
- **OpenAPI 3.1:** `openapi-render-service` emits JSON from service metadata. It does not derive complete request/response schemas from arbitrary Alien types.

The [shared Web status table](../lib/web/types.aln) uses gRPC-compatible `RpcCode` numbers `0..16` plus AlienWeb's `17` (`SCHEMA_MISMATCH`). The ALNR transport checks the service fingerprint.

For HTTP, send the hash as **decimal text** in `x-alien-schema-hash`; a missing or mismatched value returns HTTP `412` with `x-alien-rpc-status: 17`.

The registry currently fingerprints the package, service and registered method IDs, names and kinds, not the ABV1 field layouts. Version the service or change its registered identity when making incompatible payload changes. Do not use the hash as a security credential.

For a native raw TCP server/client and a local schema-mismatch check, run the [ACR integration suite](../tests/web/acr_web_test.aln):

```bash
./build/alien --acr --strict-types --lib-dir lib --file tests/web/acr_web_test.aln --run main
# ALL ACR WEB INTEGRATION & SECURITY TESTS PASSED!
# 42
```

## Browser RPC with `wasm32-web`

Compile the [i61 Wasm codec](../lib/web/wasm_rpc.aln) and the [local math server](../tests/web/wasm_rpc_srv.aln). Use `--out-obj` for Wasm; the current codec uses untyped FFI buffer parameters, so leave off `--strict-types` **for the Wasm build only**.

```bash
./build/alien --target wasm32-web --lib-dir lib --file lib/web/wasm_rpc.aln --out-obj client.wasm
./build/alien --acr --strict-types --lib-dir lib --file tests/web/wasm_rpc_srv.aln --out-elf rpc-demo
./rpc-demo
# READY <port> <schema_hash>
```

Set `PORT` and `SCHEMA_HASH` from that line. With Node.js and `fetch` available, run this round trip from a second terminal:

```bash
node tests/web/wasm_rpc_e2e.mjs client.wasm "http://127.0.0.1:$PORT" "$SCHEMA_HASH"
```

In a browser, serve the `.wasm` and [`wasm_bridge.mjs`](../lib/web/wasm_bridge.mjs) as assets. Import `createAlienRpcWasmClient` from the bridge, pass it the Wasm bytes, and call `callHttpUnaryI61` with the endpoint URL, a BigInt, the schema hash as a string, and an optional timeout in milliseconds.

Use same-origin hosting where possible; otherwise you must provide CORS for the custom request header. This particular bridge is an i61 unary client, not a generator for arbitrary schemas or a WebSocket client.

A signed 61-bit value is in `[-2^60, 2^60 - 1]`. Use `BigInt` for exact inputs outside JS's safe integer range; the bridge returns decoded decimal **text**, not a JS number. Bound the input further when the method does arithmetic that could overflow, as the triple demo does in its test inputs.

The bridge uses `AbortController` to bound fetch and body reads, caps response bytes while reading the stream at 1 MiB, and permits up to 16 calls in flight per client. The test checks concurrent unary calls, missing/mismatched schema hashes and rejection of an out-of-range BigInt.

The client object returned by `createAlienRpcWasmClient` exposes `encodeI61`, `encodeI61Into`, `decodeI61Text`, `callHttpUnaryI61`, `createHttpKeepAlivePool` and `close`.

For Node.js load generators and server-side callers, `createHttpKeepAlivePool(url, schemaHash, poolSize, timeoutMs)` opens up to 16 persistent `http:` HTTP/1.1 sockets (via `node:net`, so not in a browser) with prebuilt request headers and returns `{ callSlot(slotIdx, value), close() }`.

Each slot carries one call at a time under the same timeout, size cap and i61 checks; the W7 benchmark uses it for the Wasm arm.

## WebSocket, SSE and Dev Hosting

### RFC 6455 WebSocket codec

[`web.ws`](../lib/web/ws.aln) is a pure codec with no effect tags; the socket loop belongs to your actor. It includes RFC 3174 SHA-1 and Base64 (`ws-sha1`, `ws-base64`, `ws-base64-decode`) for `ws-accept-key`.

- **Upgrade:** `ws-upgrade-validate` checks a `WebReq` against a mandatory, fail-closed Origin allowlist and returns the accept key or a `WebErr`. Serialize the answer with `ws-upgrade-response-bytes` (canonical `101 Switching Protocols`) or `ws-upgrade-error-response-bytes`.
- **Frames:** `ws-encode-frame` writes unmasked server frames with 7-, 16- and 64-bit lengths (control payloads capped at 125 bytes); `ws-encode-masked-frame` writes client frames.
  - `ws-decode-frame` takes a buffer, a require-mask flag and a size cap and returns `WsFrame`, `WsNeedMore` or `WsErr`; `ws-encode-close-payload` builds Close bodies.
- **Messages:** thread a `WsFragment` from `ws-fragment-new` through `ws-fragment-step` (or use `ws-decode-message-frame`) to enforce continuation order and a message size cap; control frames may interleave.

The module imports the ACR WebSocket wire helpers, so compile programs that use it without `--caps none`.

### Server-Sent Events

[`web.sse`](../lib/web/sse.aln) is pure and builds under `--caps none`. `sse-event-bytes` splits multi-line data into `data:` lines and rejects CR, LF or NUL in the event and ID fields (`sse-field-safe-p`).

`sse-comment-bytes` and `sse-retry-bytes` frame heartbeats and reconnection hints, each returning a `Result`. `sse-resp-headers` and `sse-resp-head-bytes` provide the hardened stream headers. Save as `sse.aln`:

```lisp
(import result :as res)
(import web.sse :as sse)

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

[`web.dev_host`](../lib/web/dev_host.aln) is a development server for Alien-UI, AlienPic and SPA work:

- **Setup & ports:** build a `DevHostCfg` from `dev-host-default-cfg`, register in-memory assets with `dev-host-add-asset` (a startup `VerifiedAsset` manifest, MIME types from `dev-mime-for-path`), and start it with `dev-host-ws-start` on port `0` or a fixed port.
  - Pass `0` or a positive port: like the other ACR listeners, a negative port binds all interfaces.
- **HTTP & headers:** serves `GET` and `HEAD` with ETag and `304`, rejects non-loopback `Host` headers (`dev-host-valid-host-p`), and optionally adds `wasm-unsafe-eval` to CSP and COOP/COEP headers.
- **Reload & SSE:** accepts RFC 6455 reload clients on `/__alien_dev/ws` from a loopback Origin allowlist.
  - Push reloads with `dev-reload-notify` on the `dev-host-ws-hub` PID, stream events to a TCP client with `dev-host-send-sse`, and stop with `dev-host-ws-stop`. The [WS and dev-host suite](../tests/web/ws_devhost_test.aln) runs these paths over live sockets.

### Hot-reload server (`alien-dev-v1`)

[`web.dev_reload`](../lib/web/dev_reload.aln) is a dev-only WebSocket server that pushes AMBC bytecode revisions to Alien-UI clients:

- `dev-reload-start` (revision 0) or `dev-reload-start-with` (initial revision and bytecode) binds **127.0.0.1 only** and refuses negative ports.
- Host and Origin must match the bound port, and the client must negotiate `Sec-WebSocket-Protocol: alien-dev-v1` on `/__alien_dev/ws` (`DEV-RELOAD-SUBPROTO`, `DEV-RELOAD-WS-PATH`).
- A new client subscribes and receives the current snapshot atomically. `dev-reload-publish` broadcasts a binary `[rev:u32 LE][ambc]` frame with a monotonic revision; `dev-reload-publish-error` broadcasts a JSON compile error under a new revision. Both return the new revision and the number of clients notified.
- At most 8 clients (`DEV-RELOAD-MAX-CLIENTS`); a client that sends more than 1,024 bytes in total (`DEV-RELOAD-MAX-RX-BYTES`) is closed with code 1009.
- `dev-reload-stop` closes the listener, sends Close 1000 to every client, and waits for the hub to exit.

The [dev-reload suite](../tests/web/slice_w_dev_reload_test.aln) covers the handshake rules, payload codec, revision ordering and clean shutdown.

## Reactive Live Views and Commit-Atomic CDC

Use [`web.live`](../lib/web/live.aln) to validate events and serialize revisioned DOM patches. Keep state transitions pure. Save this as `patch.aln` to emit one text patch for an element with ID `u-count`:

```lisp
(import result :as res)
(import web.live :as live)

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

The encoding has an expected revision (`exp`), a new revision (`rev`), and an `ops` array. On a mismatch, reload or resync from a full render instead of applying a patch to the wrong state. Replacement HTML is rendered from `HtmlNode`; don't treat arbitrary JSON received over a socket as a trusted patch.

The supplied browser bootstrap expects a reserved `aw-live-root` element, which ordinary `h-el` ID attributes cannot produce because the renderer prefixes them with `u-`. To use it as written, provide that root in a trusted application shell; otherwise supply an applier that targets your own rendered root.

Mounting an authenticated live endpoint is also application work, not an implicit server route; use the `web.ws` or `web.sse` codecs above for the transport.

[`web.live_acr`](../lib/web/live_acr.aln) supplies two supervised-workflow building blocks, both exercised by the ACR suite above:

1. **Admission:**
   - After authentication and an origin check, mint a short-lived, audience-bound `AttachGrant` and send it as attach data, not in the URL.
   - `LiveAdmissionController` consumes the grant and reserves a bounded `SlotLease` in one actor turn. Bind the lease to the live worker so a monitored exit frees the slot; release it explicitly if startup fails.
2. **Change data capture (CDC):**
   - Publish each committed transaction as a single `DbCommitBatch` with shard, transaction ID, predecessor and all rows; the broker sends whole batches under subscriber credit.
   - A skipped predecessor, exhausted credit or a newer authoritative shard watermark can produce a sticky `CdcGap`. Feed watermarks via `cdc-watermark-sweep` to catch a dropped final commit.
   - Subscribe before reading a resync snapshot, discard already covered commits, and don't acknowledge resync until the snapshot reaches the newest advertised target without moving backwards. Restore credits after processing; if a subscriber's mailbox cannot receive a delivery, it may be dropped and must subscribe and resync again.

`CdcBroker` scaling and shard eviction:

- **Single broker (`cdc-broker-start`):** holds at most 1,024 subscribers in a dense slot table, so one commit fans out in O(N) without per-subscriber map copies.
- **Sharded broker (`CdcShardedBroker`):** for more subscribers, either start one broker per 1,024 (as the W5 benchmark does; faster on W5) or use `cdc-broker-start-sharded` to spawn 1 to 64 relay brokers.
  - `cdc-sharded-subscribe`, `cdc-sharded-ack-credits` and `cdc-sharded-ack-resync` route by subscriber ID; `cdc-sharded-publish-commit`, `cdc-sharded-watermark-sweep` and `cdc-sharded-stop` go to every shard, preserving exact `CdcBroker` ordering, credit and gap invariants. Measure both layouts on your workload.
- **Shard eviction (8,191-shard cap):** a broker keeps delivery state for at most 8,191 shards in its table; past that it evicts the oldest shard and saves each subscriber's state (last delivered transaction and any pending gap) in a per-subscriber sparse side table until the shard returns.
  - Eviction never changes what a subscriber is sent, a stale resync acknowledgement for an evicted shard is still answered with the newer gap target, and a subscriber's exit costs time in proportion to its own saved state.

## In-Process Data and MVCC Leases

[`web.data`](../lib/web/data.aln) provides a `LeaseAuthority` actor and a small in-memory `MvccStore`. Use it as a starting point for an in-process adapter: call typed functions on an immutable snapshot in the same actor as the Web request, rather than round-tripping database values through RPC, SQL text or JSON.

Cross-actor messages may still copy values. The module does not automatically connect to [AlienDB](../lib/db/) shards, enforce application row policies, or ship a durable write adapter.

For fenced reads, authorize the principal first, acquire a `DbReadCap` for the chosen snapshot with `lease-acquire`, and check `lease-check-read` at the data boundary. The lease owner registers helper actors with `lease-add-reader` before they read; each helper calls `lease-done-reader` when finished.

Release the lease at the end of the request, not when a keep-alive connection closes. Revocation denies new reads; the authority keeps the pin until registered readers have finished or been fenced.

Your adapter must tie real storage reclamation to that pin lifecycle. The [ACR test](../tests/web/acr_web_test.aln) demonstrates a live helper holding a pin across owner release and TTL fencing freeing it.

A long-lived owner, such as an actor that owns a database root, can avoid a round trip per read with the lease fast paths:

- **`lease-renew`:** extend the TTL of an active, unrevoked lease without dropping the MVCC pin or re-monitoring readers. One round trip.
- **`lease-advance`:** move the pinned `snap-tx` forward (never backward) and refresh the TTL in one round trip.
- **`lease-advance-async`:** fire-and-forget watermark advance that returns the updated `DbReadCap` at once. The older snapshot stays pinned until the authority processes the message in mailbox order; calls from non-owners are ignored.
- **`lease-refresh`:** owner fence refresh in one authority turn and one round trip: advance the lease in place, or replace a revoked, expired or helper-pinned lease with a fresh one after dropping the owner from its readers.
  - An error leaves the old cap untouched, including a request the authority reaches after the caller stopped waiting.
- **`lease-cap-valid-local-p`:** zero-hop local check: true when the snapshot is at or after the cap's `snap-tx` and `now-ms + margin-ms` is within the deadline.

`lease-cap-valid-local-p` is sound **only** inside the monitored lease owner's own actor loop, with a fresh monotonic `now-ms` sample and a nonnegative margin; anywhere else, call `lease-check-read`.

The [W6 benchmark](../bench/web/bench_w6_db.aln) shows the full pattern (local check per read, `lease-refresh` near the deadline, `lease-advance-async` every 64 commits), and the [lease fast-path suite](../tests/web/data_perf_test.aln) checks the safety invariants.

Save as `snapshot.aln` to see an in-process read at a previous commit. This example needs no actor lease because the store is local and immutable. Compile with `--acr` because the module also imports the actor and lease machinery.

```lisp
(import web.data :as data)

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

## Wave 7 Production Batteries: Compression, Bounded Caching & GCRA Rate Limiting

Wave 7 adds three strictly opt-in production batteries (see [the Wave 7 design](ALIEN-WEB-WAVE7-DESIGN.md)):

- **BREACH-safe compression & conditional HTTP (`web.http_cond`, `web.compress_core`, `web.conditional`, `web.compress`, `web.compress_static`, `web.compress_req`):**
  - Shared RFC 9110 `Accept-Encoding` negotiation, canonical `Vary` merging, strict entity-tag parsing (`if-list-parse`), and `cond-eval` / `cond-write-plan`.
  - Dynamic response compression (`mw-compress`) applies only to affirmatively audited routes (`CompressPublic` or `CompressExplicitOptInNoSecrets`) above a non-overridable BREACH floor (rejecting authenticated/cookie/secret headers, `no-transform`, and the seven wire CSRF markers). Never stack `mw-compress` with `mw-conditional` or legacy `mw-gzip`.
  - Bounded request decoding (`mw-decompress-req` / `req-decode-body`) caps compressed bytes, decoded bytes, expansion ratio, empty dynamic blocks, and single-member/single-frame structure.
- **Bounded S3-FIFO/TTL cache & HTTP response caching (`web.cache_core`, `web.cache_http`, `web.cache`):**
  - Fixed-K two-actor slot-gate shell (`cache-start`, `cache-get!`, `cache-put!`, `cache-del!`, `cache-purge!`, `cache-stop`) with zero per-call actor spawns or monitors, dual-half slot liveness probes on bind and recycle, hard shard mailbox bounds (`K + persist-window + 64`), and fail-closed `/proc/self/environ` limit checks.
  - `web.cache_http` provides validated `Cache-Control` construction (`cache-control-build`), `response-cache-validate` (checking `max-value-bytes`, per-principal `authz` + `realm`, and explicit `HEAD` route overlap), length-framed HTTP keys, binary `AWC1` envelopes, and zero-`!dyn` middleware macros (`mw-response-cache`, `cache-with-response-cache`).
  - `CacheShared` refuses credentials, TLS peer certificates, `Set-Cookie`, secret markers, CSP nonces, `private`, `no-store`, `no-cache`, `max-age=0`, and pre-encoded responses; `CachePerPrincipal` runs `authz` before lookup and never persists entries; `HEAD` hits a `GET` entry only when `head-equivalent-to-get = t` and never populates the cache.
  - Durable persistence (`mvc.cache_repo`) reclaims expired rows on disk during warm-start (in bounded solo batches while streaming 3-row pages directly into shards); for long-running persistent caches, operators should use `cache-purge!` and bounded key spaces (for example avoiding unbounded raw query strings on shared persistent routes).
- **Exact-integer GCRA rate limiting (`web.ratelimit_core`, `web.ratelimit`):**
  - Per-policy isolated tables with idle-only eviction, keyed overflow buckets, HMAC-SHA256 56-bit sharding, and a single joint stage plan (`rl-stages-plan`) enforcing disjoint network and principal policies.
  - Default middleware order (outermost first): `mw-security-headers -> [mw-ratelimit-network] -> mw-jwt-auth -> mw-ratelimit-principal -> mw-decompress-req -> mw-compress -> mw-response-cache -> handler`.

## Wave 7.5 Transport Conformance: HEAD Framing, Byte Ranges & 103 Early Hints

- **RFC 9110 8.6 `HEAD` framing (`RespHeadLen`):**
  - `(wt/RespHeadLen n)` is a bodyless `HEAD` reply: `n >= 0` sends `Content-Length: n` (the length the matching `GET` carries) and zero body bytes, and a negative `n` omits `Content-Length`.
  - The H1 server (`web-serialize-h1-response`, `web-serialize-h1-parts`, the keep-alive writer), H2 over TLS (`content-length` in the final `HEADERS` with `END_STREAM`, no `DATA`) and H3 (`h3-finalize-resp-for`) all honor it.
  - It is valid only for `HEAD`: a handler that returns it for any other method gets a fail-closed `500`.
  - `wt/resp-head-body` maps a `GET` body to its `HEAD` form: exact byte counts for bytes and HTML, `-1` (omitted length) for a deferred table page.
- **Shared byte ranges (`web.http_cond`):**
  - `range-field`, `range-spec-parse`, `range-resolve`, `range-select`, `if-range-permits-p` and the `Content-Range` helpers implement single byte ranges (`bytes=S-E`, `S-`, `-N`), the one-field-line rule and strong-ETag `If-Range` once; `content-range-parse` and `content-range-unsatisfied-parse` match the range unit case-insensitively.
  - `static-parse-byte-range` and MVC blob storage both use them, so a static asset and a stored blob give the same `206`, `416` or `200` answer for the same fields.
- **RFC 8297 `103 Early Hints`:**
  - Validate `Link` values with `wt/early-hints-validate` (CR, LF, NUL, other controls, a trailing space, empty values, more than 16 hints or a hint over 2,048 bytes fail closed, so H2 never drops a validated hint), then attach them with `wt/resp-with-early-hints`.
  - HTTP/1.1 (plain and TLS) writes `HTTP/1.1 103 Early Hints` with one `link` line per hint immediately before the final response on the same keep-alive connection; H2 sends an interim `HEADERS` frame (`:status 103`, joined `link`, no `END_STREAM`) before the final `HEADERS` and `DATA`.
  - Hints are never sent to HTTP/1.0 clients or before a `304`, `4xx` or `5xx`; H3 and the legacy MVC H1 listener drop them (the unified MVC path serves through `web.server` and `web.tls_split`, so it sends them). Responses without hints take the unchanged hot path; `web-serialize-h1-early-hints` returns the H1 block for custom transports.

```lisp
(import result :as res)
(import web.types :as wt)
(import web.server :as srv)
(def main () -> i64 !io
  (match (wt/early-hints-validate (list "</app.css>; rel=preload; as=style"))
    ((res/Ok hs)
     (let ((r (wt/resp-with-early-hints (wt/resp-text 200 "ok") hs))
           (h (wt/make-webresp 200 nil nil (wt/RespHeadLen 1234) nil)))
       (print (srv/web-serialize-h1-early-hints r))
       (match (srv/web-serialize-h1-response h t nil) ((res/Ok w) (print w)) ((res/Err e) (print e)))
       0))
    ((res/Err e) (print e) 1)))
```

## Full-Stack Demo

[`examples/web/alienweb_fullstack.aln`](../examples/web/alienweb_fullstack.aln) serves a whole app from one native binary: SSR with `SafeHtml` and `SafeHtmlBuilder` over MVCC state, a JSON REST API at `/api/items`, `ALNR` v1 binary RPC at `/rpc`, an RFC 6455 WebSocket at `/ws`, and live SSE at `/events`.

It also serves a `StaticBundle` hosting `/app.js`, `/wasm_bridge.mjs` and `/wasm_rpc.wasm` under the Profile A Wasm CSP. Its `--self-test` mode probes every route live and exits nonzero on failure:

```bash
./build/alien --acr --strict-types -O2 --lib-dir lib --file examples/web/alienweb_fullstack.aln --out-elf fullstack
./fullstack --self-test
# [PASS] alienweb_fullstack self-test passed
./build/alien --target wasm32-web --lib-dir lib --file lib/web/wasm_rpc.aln --out-obj wasm_rpc.wasm
./fullstack --serve --port 0 --wasm-path wasm_rpc.wasm --bridge-path lib/web/wasm_bridge.mjs
```

[`tests/web/browser_e2e_test.mjs`](../tests/web/browser_e2e_test.mjs) drives the same binary end to end:

- **Default Node.js 24 mode (native `fetch`, `WebSocket` and `WebAssembly`):** compiles the server and `wasm32-web` client, then checks SSR escaping, the CSP, `StaticBundle` ETag/`304` and Wasm serving.
  - Also checks 105 live Wasm `ALNR` calls (61-bit BigInt boundaries and fail-closed `412`/`415`/`400` errors), WebSocket and SSE fan-out with Origin gating, and clean `SIGTERM` shutdown.
- **Headless Chromium mode (`--chromium` or `ALIEN_E2E_CHROMIUM=1`):** drives headless Chromium through Playwright and requires zero CSP or console errors; missing Playwright or Chromium is reported as `[SKIP]`.

```bash
node tests/web/browser_e2e_test.mjs
node tests/web/browser_e2e_test.mjs --chromium
```

## Formal Verification

The [AlienWeb Lean 4 file](../bench/verify/web/AlienWebSafety.lean) proves **153 public theorems across 13 models** with Lean core only (no Mathlib, 0 `sorry`, 0 custom axioms; 153 `#print axioms` reports):

1. **`HtmlEscapeSafety` (10 theorems):** HTML text and JSON-script escaping, URL scheme allowlist, `u-` ID prefixing.
2. **`AlpnTlsSafety` (7 theorems):** Unique monotonic TLS write sequence, FIFO KeyUpdate, close-once supervision.
3. **`AlnrStreamSafety` (7 theorems):** Odd monotonic stream IDs, stream phase machine, `GOAWAY` freeze, credit bounds.
4. **`WebSessionProto` (3 theorems):** Session protocol duality for unary, server-stream and live-view sessions.
5. **`LiveCdcFreshness` (5 theorems):** Monotonic CDC watermarks, watermark sweep and resync convergence.
6. **`ReaderFenceLease` (5 theorems):** A pin is released only after revocation and with zero active readers.
7. **`Http1FramingSafety` (17 theorems):** HTTP/1.1 request framing as in `server.aln` (CL/TE classification, strict decimal lengths, smuggling rejections, `411` for chunked without length) and path canonicalization as in `router.aln`.
8. **`SafeHtmlStreamingSoundness` (13 theorems):** The streaming `!strbuf` escapers and URL gate in `html.aln` emit no raw specials and match `HtmlEscapeSafety` byte for byte.
9. **`WsRfc6455FramingSafety` (20 theorems):** Canonical 7/16/64-bit payload lengths, header acceptance as in `ws.aln` (RSV, reserved opcodes, control frames, masking), fragmentation, close codes, XOR mask involution, fail-closed Origin gate.
10. **`StaticBundleCspSafety` (12 theorems):** `static_bundle.aln` path safety and exact-key lookup (no traversal or decoding), `nosniff` on every branch, `no-cache` service-worker files, Profile A CSP script sources, distinct raw and compressed ETags.
11. **`DevReloadProtocolSafety` (12 theorems):** `dev_reload.aln` loopback Host/Origin allowlists, `alien-dev-v1` negotiation, monotonic revisions, atomic subscribe plus snapshot, client and inbound byte caps, Close 1000 shutdown.
12. **`ByteRangeAndRateLimitSafety` (10 theorems):** RFC 9110 single byte-range bounds (`0 <= start <= end < total`, no partial response for an empty body) and token-bucket capacity, capped refill, exact deduction and positive `retry_after` on deny.
13. **`JwtAuthAndMultipartSafety` (32 theorems):**
    - HS256 JWT acceptance (pinned `alg`, 32-byte secret floor, trusted clock, `exp`/`nbf`, MAC non-forgery), PKCE, and constant-time equality.
    - Fail-closed multipart framing and caps, filename sanitizer, non-colliding per-encoding ETags, `q=0` exclusion, traceparent version gating, and 61-bit fixnum-safe rate limiter.

Wave 4 also fixed 11 security and RFC-conformance bugs found in review:

- **`otel.aln`:** overflow-series cardinality bound, histogram saturation, traceparent versions `01` to `fe` and `tracestate` validation.
- **`auth.aln`:** 61-bit fixnum saturation in the rate limiter and a strict constant-time form-token compare.
- **`upload.aln`:** part-header control bytes, `..` across stripped bytes and RFC 2046 transport padding.
- **`static_bundle.aln`:** `q=0.` and malformed-weight exclusion and quote-aware `If-None-Match`.
- **`ws.aln`:** UTF-8-safe clamping of close reasons in control payloads.
- **`h3_server.aln` & acceptors:** Host and `Content-Length` framing consistency; all four TCP acceptors also drain correctly when an at-cap connection goes down.

They are hand-written models, not a proof of every line of the native server or of an application's policies. The Alien tests exercise the implementation separately.

With Lean 4 installed and `alien-run` on `PATH`, run the narrow proof gate from the repository root:

```bash
PATH="$PWD/build:$PATH" ./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebSafety.lean
```

The gate checks the file, runs Lean with warnings treated as errors, and audits axiom reports. A missing Lean binary is not a pass.

The Wave 6 production-battery models (SSRF classifier, webhook dual-key replay, telemetry cardinality, mail header CRLF safety, upload key containment, drain termination and the unified nonce allocator; see [the Wave 6 design](ALIEN-WEB-WAVE6-DESIGN.md)) live in [`bench/verify/web/AlienWebWave6Safety.lean`](../bench/verify/web/AlienWebWave6Safety.lean) (**194** public theorems) and run with `make verify-wave6`, which is part of `make verify`.

The Wave 7 production-battery models (BREACH-safe compression and conditional responses, GCRA rate limiting, bounded S3-FIFO/TTL cache eviction, and OpenAPI secret exclusion; see [the Wave 7 design](ALIEN-WEB-WAVE7-DESIGN.md)) live in [`bench/verify/web/AlienWebWave7Safety.lean`](../bench/verify/web/AlienWebWave7Safety.lean) (**235** public / **381** total theorems) and run with `make verify-wave7`.

The Wave 7.5 transport and storage range models (RFC 9110 §8.6 `HEAD` framing across H1/H2/H3, RFC 9110 §14 single byte-range / `If-Range` / bounded pread slicing across LocalFs/Memory/S3, and RFC 8297 `103 Early Hints` injection freedom and protocol suppression) live in [`bench/verify/web/AlienWebWave75Safety.lean`](../bench/verify/web/AlienWebWave75Safety.lean) (**49** public / **50** total theorems) and run with `make verify-wave75`.

The Wave 8 models (W8-M1 `LivePatchSafety`, W8-M2 `AuthReplaySafety`, W8-M3 `AdminDisclosureSafety`, W8-M4 `ClientRedirectSafety`, and W8-M5 `BrotliStreamSafety`, plus 44 kernel-checked conformance vectors generated from [`tests/web/w8_vectors.sexp`](../tests/web/w8_vectors.sexp); see [the Wave 8 design](ALIEN-WEB-WAVE8-DESIGN.md)) live in [`bench/verify/web/AlienWebWave8Safety.lean`](../bench/verify/web/AlienWebWave8Safety.lean) (**294** public / **379** total theorems, explicit `#print axioms` on every public theorem, whole-prefix SHA-256 pinned in [`bench/verify/web/AlienWebWave8Safety.pins`](../bench/verify/web/AlienWebWave8Safety.pins)) and run with `make verify-wave8`, bringing `bench/verify/web/` to **925 public / 1,167 total** theorems (`0 sorry`).

## Test Suites

Run the consolidated AlienWeb suite via `make test-web` or `build/alien-runner web` (backed by [`tests/web/run_web_tests.aln`](../tests/web/run_web_tests.aln): **49** suites by default / `--fast`, **52** suites with `--full` adding the long fuzz and 20-seed DST stress suites, and `-j N` for parallel pure suites):

```bash
make test-web                                            # 49 default suites
make test-web WEB_TEST_ARGS="--full -j 4"                # 52 full suites
build/alien-runner web                                   # standalone no-make runner (49 default)
build/alien-runner web --full -j 4                       # standalone no-make runner (52 full)
```

Or run individual suites from the repository root. Pure suites build under `--caps none`; the others need `--acr`. Most headers also list `-O1`, `-O2` and `ALIEN_ACR_SIM_SEED` variants; keep `-O1` and `-O2` results identical.

- **[`pure_web_test`](../tests/web/pure_web_test.aln)**
  - **Covers:** Routing, HTML, middleware (JWT, cookies, CSRF, gzip), RPC projections
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/pure_web_test.aln --run main`
- **[`html_perf_test`](../tests/web/html_perf_test.aln)**
  - **Covers:** Fast escapers, URL gate, `SafeHtmlBuilder` and table renderer match the tree renderer bit for bit
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/html_perf_test.aln --run main`
- **[`auth_test`](../tests/web/auth_test.aln)**
  - **Covers:** HS256 JWT, CSRF tokens and middleware, PKCE, rate limiter
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/auth_test.aln --run main`
- **[`upload_test`](../tests/web/upload_test.aln)**
  - **Covers:** Boundary grammar, limits, content-type allowlist, filename sanitization, 1-byte chunk splits, quoted `;` in parameter values, malformed-parameter smuggling
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/upload_test.aln --run main`
- **[`upload_mem_test`](../tests/web/upload_mem_test.aln)**
  - **Covers:** Peak RSS of a 4 MiB part streamed in 1-byte feeds (under 96 MiB growth)
  - **Command:** `./build/alien --strict-types --caps fs-ro --lib-dir lib --file tests/web/upload_mem_test.aln --run main`
- **[`otel_test`](../tests/web/otel_test.aln)**
  - **Covers:** Trace Context parsing and propagation, histogram, Prometheus text, probes
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/otel_test.aln --run main`
- **[`w75_transport_rfc_test`](../tests/web/w75_transport_rfc_test.aln)**
  - **Covers:** Live H1/H2/H3 RFC 9110 8.6 `HEAD` framing (`RespHeadLen` exact length and omitted `Content-Length`), RFC 8297 `103 Early Hints` (HTTP/1.1 keep-alive, HTTP/1.0 suppression, H2 interim `HEADERS`, CR/LF and trailing-space rejection), static-bundle `Range`/`If-Range`/`416` parity and repeated `Range` lines
  - **Command:** `./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/w75_transport_rfc_test.aln --run main`
- **[`static_bundle_range_test`](../tests/web/static_bundle_range_test.aln)**
  - **Covers:** `206`/`416` ranges, empty-asset suffix ranges, `If-Range`, br/gzip negotiation, per-encoding ETags
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/static_bundle_range_test.aln --run main`
- **[`fuzz_proto_huff_test`](../tests/web/fuzz_proto_huff_test.aln)**
  - **Covers:** Deterministic property and mutation fuzzing of Huffman, middleware, RPC, header and patch codecs
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/fuzz_proto_huff_test.aln --run main`
- **[`fuzz_ws_autobahn_test`](../tests/web/fuzz_ws_autobahn_test.aln)**
  - **Covers:** 184 Autobahn-style RFC 6455 cases (sections 1 to 7 and 9 plus upgrade handshakes), each multi-frame case run frame by frame and as one stream
  - **Command:** `./build/alien --strict-types --caps none -O2 --lib-dir lib --file tests/web/fuzz_ws_autobahn_test.aln --run main`
- **[`acr_web_test`](../tests/web/acr_web_test.aln)**
  - **Covers:** Live server, smuggling, TLS 1.3 ALPN, ALNR, CDC, leases
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/acr_web_test.aln --run main`
- **[`h3_server_test`](../tests/web/h3_server_test.aln)**
  - **Covers:** HTTP/3 admission and finalization units, live QUIC loopback, 24 multiplexed streams, `503` bound, clean stop
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/h3_server_test.aln --run xa-cli-main`
- **[`perf_http_alnr_test`](../tests/web/perf_http_alnr_test.aln)**
  - **Covers:** Buffered HTTP/1.1 and ALNR v1 response ordering over loopback
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/perf_http_alnr_test.aln --run main`
- **[`tls_perf_test`](../tests/web/tls_perf_test.aln)**
  - **Covers:** TLS request dispatch and single-owner shutdown
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/tls_perf_test.aln --out-elf tls-perf && ./tls-perf`
- **[`data_perf_test`](../tests/web/data_perf_test.aln)**
  - **Covers:** `LeaseAuthority` fast paths and fencing invariants
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/data_perf_test.aln --run main`
- **[`cdc_perf_test`](../tests/web/cdc_perf_test.aln)**
  - **Covers:** `CdcBroker` subscriber table churn, credit exhaustion, sticky gaps, resync acks, the 1,024 cap
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/cdc_perf_test.aln --run main`
- **[`r101_cdc_columns_regress_test`](../tests/web/r101_cdc_columns_regress_test.aln)**
  - **Covers:** `CdcBroker` shard columns: geometric growth, 8,194 shards with 1,024-slot capacity, eviction that keeps subscriber state
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/r101_cdc_columns_regress_test.aln --run main`
- **[`r101_web_typing_regress_test`](../tests/web/r101_web_typing_regress_test.aln)**
  - **Covers:** Deferred `SafeHtml` table pages over HTTP/1.1 and HTTP/3 in both typing modes, crash while rendering is a 500
  - **Command:** `./build/alien --acr --lib-dir lib --file tests/web/r101_web_typing_regress_test.aln --run xa-cli-main` (and again with `--strict-types`)
- **[`r101_h3_target_regress_test`](../tests/web/r101_h3_target_regress_test.aln)**
  - **Covers:** HTTP/1.1 and HTTP/3 give malformed request targets the same `400`; HTTP/3 refuses targets that are not origin-form or `OPTIONS *`, also on raw request streams with `:scheme` `ftp`
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/r101_h3_target_regress_test.aln --run xa-cli-main`
- **[`r103_cdc_evict_regress_test`](../tests/web/r103_cdc_evict_regress_test.aln)**
  - **Covers:** `CdcBroker` eviction keeps pending gaps (stale resync acks for an evicted shard are re-gapped), the same events with and without eviction over a scripted run, exit cost independent of other subscribers' saved state
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/r103_cdc_evict_regress_test.aln --run main`
- **[`ws_devhost_test`](../tests/web/ws_devhost_test.aln)**
  - **Covers:** RFC 6455 WebSocket, SSE and the Wasm dev host over live sockets
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/ws_devhost_test.aln --run main`
- **[`slice_w_dev_reload_test`](../tests/web/slice_w_dev_reload_test.aln)**
  - **Covers:** `alien-dev-v1` handshake rules, payload codec, revisions, shutdown
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/slice_w_dev_reload_test.aln --run main`
- **[`fuzz_smuggling_test`](../tests/web/fuzz_smuggling_test.aln)**
  - **Covers:** Hostile HTTP/1.1 wire bytes (CL/TE desync, obs-fold, limits) and ALNR frame fuzzing over real sockets
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/fuzz_smuggling_test.aln --run main`
- **[`dst_chaos_test`](../tests/web/dst_chaos_test.aln)**
  - **Covers:** Multi-seed chaos for TLS, admission, CDC and leases: no hangs, no FD leaks
  - **Command:** `for s in 1 42 1337 99999 314159; do ALIEN_ACR_SIM_SEED=$s ./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/dst_chaos_test.aln --run main; done`
- **[`dst_stress_20seed_test`](../tests/web/dst_stress_20seed_test.aln)**
  - **Covers:** 20 fault-injection workload seeds per scheduler seed (half-closed sockets, slowloris, cap bursts, abrupt disconnects, garbage frames) over ALNR, dev reload, dev host and SSE; 5 scheduler seeds give 100 rounds with zero panics, FD leaks or hangs
  - **Command:** `for s in 1 7 42 1337 99999; do ALIEN_ACR_SIM_SEED=$s ./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/dst_stress_20seed_test.aln --run main; done`
- **[`fuzz_ws_html_builder_test`](../tests/web/fuzz_ws_html_builder_test.aln)**
  - **Covers:** WebSocket, SSE, HTML builder and socket-lifecycle regressions
  - **Command:** `./build/alien --acr --strict-types --lib-dir lib --file tests/web/fuzz_ws_html_builder_test.aln --run main`
- **[`fuzz_wave5_adversarial_test`](../tests/web/fuzz_wave5_adversarial_test.aln)**
  - **Covers:** Wave 5 adversarial fuzzing of proxy IP/CIDR/authority/Forwarded/hop-by-hop, H1 smuggling, Alt-Svc, OpenAPI explorer XSS, OIDC alg confusion and clock skew, multipart framing, `SafeHtml` URL/escape/16 MiB cap/fragments, and live ACR `DrainCoord`/`ProxyPool` leak reclamation
  - **Command:** `./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/fuzz_wave5_adversarial_test.aln --run main`
- **[`webhook_pure_test`](../tests/web/webhook_pure_test.aln)**
  - **Covers:** `X-Alien-Webhook-Id` + `X-Alien-Signature` HMAC dual-key rotation, replay window, eager `ct-eq`, 5-stage SSRF URL/IP classifier (mapped-IPv4, `extra-blocked-cidrs`, >16 DNS fail-closed), overflow-safe backoff
  - **Command:** `./build/alien --strict-types --caps none --lib-dir lib --file tests/web/webhook_pure_test.aln --run main`
- **[`webhook_acr_test`](../tests/web/webhook_acr_test.aln)**
  - **Covers:** Live IP-pinned TLS delivery, fail-closed `load-ca-or-system`, `307`/`308` redirect SSRF re-check, PID-monitored two-tier `WebhookBreakerPool` (64/tenant quota + cross-tenant idle eviction), `2xx` accepted-on-headers snippet rule, dedup cache
  - **Command:** `./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/webhook_acr_test.aln --run main`
- **[`w8_client_pure_test`](../tests/web/w8_client_pure_test.aln)**
  - **Covers:** Pure `web.client_core` config/request validation, duplicate case-folded header rejection, single cross-origin redirect invariant, sensitive-header override, idempotent retry classifier, bounded 1,024-entry per-origin exact-integer breaker with eviction and probe release, IPv4-mapped IPv6 and `> 16` DNS SSRF validation, and pure gate reservation/tombstone/wedged-pinning accounting (`-O2`, `-O1`, `--gc-size 65536`)
  - **Command:** `./build/alien --strict-types --caps none -O2 --lib-dir lib --file tests/web/w8_client_pure_test.aln --run main`
- **[`w8_client_acr_test`](../tests/web/w8_client_acr_test.aln)**
  - **Covers:** Live loopback redirect chains, live HTTPS-to-HTTP downgrade refusal, cross-origin stripping and sensitive override, literal/mapped/DNS SSRF on hops 1 and 2, retry on hop `k > 0` after redirect, distinct per-call `traceparent` span IDs on 1 worker, per-hop breaker and half-open probe release after worker crash, per-scope physical keys, TLS `PoolErrTlsOrConnect` non-retry vs plaintext retry, backoff outside worker slots, retry-timer-full fallback response, late `CgFree` ignoring, dead-caller reservation reap, dropped `CgReserved`/`CgAck`/`CgAckRetire` fault injection with 2-lease ring turnover, refused `CgCall` cancel handoff, slow-trickle deadline, and permanently cached idempotent `client-stop` (`t` and `nil`)
  - **Command:** `ALIEN_WEB_CLIENT_ALLOW_LOOPBACK_TEST=1 ./build/alien --acr --strict-types -O2 --lib-dir lib --file tests/web/w8_client_acr_test.aln --run main`
- **[`fuzz_w8_hostile_test`](../tests/web/fuzz_w8_hostile_test.aln)**
  - **Covers:** Seeded hostile inputs (more than 5,000 checks, each naming its reproduction seed) for every Wave 8 pure parser: `mvc.auth_cbor` with a `lib/cbor` differential, Brotli, DEFLATE and `inflate_stream` bombs, truncation and chunk-split round trips, AlienLive slot bodies, events, replay and diff budgets, `web.client_core` SSRF literals, header injection and redirect chains, `mvc.admin_core` allowlists and secret noninterference, and `AW8E` envelopes, framing and OIDC bodies
  - **Command:** `./build/alien --caps none --strict-types -O2 --lib-dir lib --file tests/web/fuzz_w8_hostile_test.aln --run main` (`--run report` prints the per-family counts; also `-O1` and `--gc-size 65536`)
- **[`w8_static_gates_test`](../tests/web/w8_static_gates_test.aln)**
  - **Covers:** Wave 8 source gates: `web.compress` never names `brotli`, `zstd` or `compress_req`; browser asset byte caps and forbidden sinks; every `lib/web` and `lib/mvc` source within 2,000 lines with no `static` forms or retired-directory imports; no `monitor` call in a Wave 8 module; no `U+2014`
  - **Command:** `./build/alien --caps fs-ro --strict-types -O2 --lib-dir lib --file tests/web/w8_static_gates_test.aln --run main`

The HTTP/1.1 differential fuzzer [`fuzz_http_diff_test.mjs`](../tests/web/fuzz_http_diff_test.mjs) sends the same 551 adversarial wire requests to an AlienWeb echo server and a Go `net/http` echo server.

Those 551 inputs (151 structured and 400 seeded random) cover malformed request lines, obs-fold, bare LF, control bytes, conflicting `Content-Length` and `Transfer-Encoding`, pipelined smuggling, and bad percent-encoding.

It fails if AlienWeb ever accepts a request Go rejects, or if both accept a request but disagree on its method or body; AlienWeb being stricter is informational. Run it with `/usr/bin/node tests/web/fuzz_http_diff_test.mjs [--seed N] [--random N]`; it prints `[SKIP]` without `build/alien` or `/usr/bin/go`.

Other Node.js end-to-end checks (need `node`; report as skipped when missing):
- [`browser_e2e_test.mjs`](../tests/web/browser_e2e_test.mjs), [`wasm_rpc_e2e.mjs`](../tests/web/wasm_rpc_e2e.mjs), [`slice_w_wasm_test.mjs`](../tests/web/slice_w_wasm_test.mjs)
- [`slice_w_host_test.mjs`](../tests/web/slice_w_host_test.mjs), [`alienpic_e2e_test.mjs`](../tests/web/alienpic_e2e_test.mjs)

## Benchmarks and Tuning

The [published web benchmark snapshot](../bench/web/README.md) has the full rates, latency, memory, checksums and methodology. Every arm uses four workers on Linux x86-64 and every response checksum is verified on every run.

Numbers below were measured on commit `944d1f30` (Wave 4). The core suite is the median of 5 runs; the 14-stack and extended suites are the median of 3. The C and Rust columns are minimal hand-written `epoll` baselines with hard-coded routes, not feature-complete stacks.

### Core suite (median of 5)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web-1-light.svg"><img src="assets/bench/web-1-light.svg" alt="AlienWeb W1: Dynamic JSON API (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web-2-light.svg"><img src="assets/bench/web-2-light.svg" alt="AlienWeb W3: Typed Binary RPC (RPC/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web-3-light.svg"><img src="assets/bench/web-3-light.svg" alt="AlienWeb W4: Escaped SSR HTML (pages/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/web-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/web-4-light.svg"><img src="assets/bench/web-4-light.svg" alt="AlienWeb W8a: HTTP + 10k KV (req/s)" width="390"></picture>
</p>

**Headline results:**
- **Beats C `-O3` on W3 & W4:** **574,845 RPC/s** on W3 (**1.04x** C, **1.17x** Go, **2.27x** Node) and **110,372 pages/s** on W4 with 64 KiB nursery (**1.23x** C, **18.01x** Go, **7.34x** Node).
- **W1 & W8a vs Go/Node/C:** **474,594 req/s** on W1 (**2.21x** Go, **3.66x** Node, 0.84x C) and **498,802 req/s** on W8a (**2.24x** Go, **3.94x** Node, 0.89x C).

<details>
<summary>Full core suite benchmark table (median of 5)</summary>

- **W1: Dynamic routed JSON API:**
  - **Unit:** req/s
  - **AlienWeb (`--acr -O2`):** **474,594**
  - **C `-O3`:** 562,457
  - **Go 1.27:** 215,173
  - **Node.js v24:** 129,528
  - **AlienWeb vs. C / Go / Node:** 0.84x / 2.21x / 3.66x
- **W3: ALNR v1 unary binary RPC:**
  - **Unit:** RPC/s
  - **AlienWeb (`--acr -O2`):** **574,845**
  - **C `-O3`:** 552,367
  - **Go 1.27:** 489,425
  - **Node.js v24:** 253,270
  - **AlienWeb vs. C / Go / Node:** 1.04x / 1.17x / 2.27x
- **W4: Escaped SSR, 100-row table (16 KiB nursery):**
  - **Unit:** pages/s
  - **AlienWeb (`--acr -O2`):** 86,447
  - **C `-O3`:** 89,961
  - **Go 1.27:** 6,127
  - **Node.js v24:** 15,047
  - **AlienWeb vs. C / Go / Node:** 0.96x / 14.11x / 5.75x
- **W4: Escaped SSR, 100-row table (64 KiB nursery):**
  - **Unit:** pages/s
  - **AlienWeb (`--acr -O2`):** **110,372**
  - **C `-O3`:** 89,961
  - **Go 1.27:** 6,127
  - **Node.js v24:** 15,047
  - **AlienWeb vs. C / Go / Node:** 1.23x / 18.01x / 7.34x
- **W8a: HTTP plus 10k in-memory KV:**
  - **Unit:** req/s
  - **AlienWeb (`--acr -O2`):** **498,802**
  - **C `-O3`:** 562,751
  - **Go 1.27:** 223,040
  - **Node.js v24:** 126,503
  - **AlienWeb vs. C / Go / Node:** 0.89x / 2.24x / 3.94x

</details>

- **Memory footprint:** AlienWeb peaks at 3.44 to 6.31 MB per workload.
- **W3 latency & Wave-4 optimizations:** W3 beats C with a lower `p99` (121.5 vs. 122.5 us) after the Wave-4 inline word codec, 1-entry unary method cache and 5-register fast path cut user-space instructions by 22.8%.
- **W4 SWAR escaper & paired A/B:** default-nursery W4 has a 32% lower `p99` than C (536.5 vs. 791.3 us); the Wave-4 7-byte SWAR HTML escaper (`bytes-u56-at` plus `strbuf-push-u56!`) cut user cycles per page by 25% to 31%.
  - In a paired 9-round interleaved A/B, the default 16 KiB nursery served 114,580 pages/s, **1.41x** C `-O3` (81,440) and **1.03x** Rust `-O3` (111,647).

### Popular web frameworks (14 stacks, median of 3)

Same load generator, request budgets and checksums for every stack (`./bench/web/run_stacks_bench.sh`). W3 is raw-TCP only and is reported in the core suite above. The Ruby gems were absent on the `944d1f30` sweep, so the Ruby rows (`*`) are the prior matched `W=4` run on `57b7f135`.

**Headline results:**
- **Leads every managed runtime & framework on all 3 workloads:** W1 **571,058 req/s** (**1.79x** Bun, **2.71x** Go, **5.28x** Fastify, **6.94x** aiohttp, **46.9x** FastAPI, **262x** Django), W4 **79,994 pages/s**, W8a **455,294 req/s**.
- **Vs. bare-metal C `-O3` & Rust `-O3`:** beats Rust on W1 (**1.01x**, `p99` 318.6 vs. 402.9 us) and C on W4 (**1.06x**); trails C on W1/W8a and Rust on W4/W8a (0.82x to 0.93x).

<details>
<summary>Full 14-stack web framework benchmark table (median of 3)</summary>

- **AlienWeb-O2:**
  - **W1 JSON (req/s):** **571,058**
  - **W4 SSR (pages/s):** **79,994**
  - **W8a HTTP + KV (req/s):** **455,294**
- **C `-O3` (GCC 11.5):**
  - **W1 JSON (req/s):** 615,541
  - **W4 SSR (pages/s):** 75,236
  - **W8a HTTP + KV (req/s):** 557,202
- **Rust `-O3` (rustc 1.99):**
  - **W1 JSON (req/s):** 563,998
  - **W4 SSR (pages/s):** 88,826
  - **W8a HTTP + KV (req/s):** 516,890
- **Bun 1.3.11:**
  - **W1 JSON (req/s):** 319,158
  - **W4 SSR (pages/s):** 22,725
  - **W8a HTTP + KV (req/s):** 257,832
- **Go 1.27 `net/http`:**
  - **W1 JSON (req/s):** 210,552
  - **W4 SSR (pages/s):** 5,914
  - **W8a HTTP + KV (req/s):** 211,010
- **Node.js v24 raw:**
  - **W1 JSON (req/s):** 93,492
  - **W4 SSR (pages/s):** 14,476
  - **W8a HTTP + KV (req/s):** 75,002
- **Node.js v24 + Fastify 5:**
  - **W1 JSON (req/s):** 108,061
  - **W4 SSR (pages/s):** 14,983
  - **W8a HTTP + KV (req/s):** 101,941
- **Node.js v24 + Express 5:**
  - **W1 JSON (req/s):** 69,927
  - **W4 SSR (pages/s):** 13,427
  - **W8a HTTP + KV (req/s):** 93,446
- **Python aiohttp:**
  - **W1 JSON (req/s):** 82,291
  - **W4 SSR (pages/s):** 4,755
  - **W8a HTTP + KV (req/s):** 77,806
- **Python FastAPI + Uvicorn:**
  - **W1 JSON (req/s):** 12,185
  - **W4 SSR (pages/s):** 2,344
  - **W8a HTTP + KV (req/s):** 15,554
- **Python Flask + Gunicorn:**
  - **W1 JSON (req/s):** 2,325
  - **W4 SSR (pages/s):** 1,071
  - **W8a HTTP + KV (req/s):** 3,541
- **Python Django + Gunicorn:**
  - **W1 JSON (req/s):** 2,179
  - **W4 SSR (pages/s):** 306
  - **W8a HTTP + KV (req/s):** 2,952
- **Ruby 3.4 + YJIT, Puma + Rack `*`:**
  - **W1 JSON (req/s):** 39,112
  - **W4 SSR (pages/s):** 10,251
  - **W8a HTTP + KV (req/s):** 41,963
- **Ruby 3.4 + YJIT, Puma + Sinatra `*`:**
  - **W1 JSON (req/s):** 15,876
  - **W4 SSR (pages/s):** 7,273
  - **W8a HTTP + KV (req/s):** 20,889

</details>

AlienWeb beats every managed-runtime and framework arm on every workload (on W1: **1.79x** Bun, **2.71x** Go, **5.28x** Fastify, **6.94x** aiohttp, **46.9x** FastAPI and **262x** Django).

It beats Rust on W1 (1.01x, `p99` 318.6 vs. 402.9 us) and C on W4 (1.06x, with a lower `p99` than both C and Rust), and trails C on W1 and W8a and Rust on W4 and W8a (0.82x to 0.93x). AlienWeb peaks at 3.69 to 6.30 MB. Python is CPython 3.9.25, so treat it as a lower bound for newer Python.

### Extended protocols & core sweep (`RUNS=5`, pinned)

<p align="center">
  <img src="assets/alienweb-protocols.svg" alt="AlienWeb Extended Protocol and Core HTTP/1.1 Benchmark Results (640px mobile-friendly)" width="640">
</p>

Pinned `RUNS=5` sweep (`W=4` workers, ran under ~180 1m background host load on 192 vCPUs where min/max ranges overlap on W2, W5, W6, and W3-vs-C, so ratios reflect in-sweep medians rather than noise-free statistical significance; byte-identical response checksums across arms except W4 Go, which emits equivalent HTML entities checked for determinism; full per-round samples in [`bench/web/results_protocols.json`](../bench/web/results_protocols.json), rendered via [`bench/web/render_svg.aln`](../bench/web/render_svg.aln)):

- **Higher in-sweep median across all 5 extended arms + pure-Alien HTTP/3 (ranges overlap on W2/W5/W6 under ~180 host load):**
  - **W2 (TLS 1.3 + HTTP/2 JSON):** **22,288 req/s** (**1.50x** Go 1.27 median at **2.07x** less memory: `7.05` vs. `14.60 MB`).
  - **W2b (HTTP/3 + QUIC JSON):** **11,333 req/s** (peak `14,350`, `7.44 MB` server RSS with pooled H3 workers).
  - **W5 (Live CDC fan-out):** **542,918 deliv/s** at 1,000 subscribers (**1.23x** Go median, 58% lower `p99`) and **591,250 deliv/s** at 5,000 subscribers (**1.11x** Go median; Go uses less RSS at 5k actors: `83.2` vs. `160.4 MB`).
  - **W6 (Web + DB MVCC, 10k rows):** **53,213 req/s** (**1.12x** Go median at 19% less memory: `11.33` vs. `13.97 MB`).
  - **W7 (`wasm32-web` Browser RPC):** **51,125 req/s** (**2.86x** Node.js JSON median at **24.9x** less server memory: `3.20` vs. `79.70 MB`).
- **Core HTTP/1.1 & Binary RPC (same pinned sweep):** higher in-sweep medians than Bun (`1.35x` to `2.52x`), Go (`1.20x` to `13.08x`), and Node.js (`2.46x` to `4.89x`) on all four workloads, and higher in-sweep medians than minimal hand-written C `-O3` on W3 (**1.03x** median, overlapping min/max ranges) and W4 (**1.61x**).

<details>
<summary>Full pinned extended &amp; core protocol table (RUNS=5)</summary>

- **W2: TLS 1.3 + HTTP/2 JSON, 16 streams:**
  - **Unit:** req/s
  - **AlienWeb:** **22,288** (`7.05 MB`)
  - **Reference baseline:** Go 1.27: 14,864 (`14.60 MB`)
  - **AlienWeb vs. reference:** **1.50x** (2.07x less RSS)
- **W2b: HTTP/3 + QUIC JSON, 16 lanes (`h3_server`):**
  - **Unit:** req/s
  - **AlienWeb:** **11,333** (`7.44 MB`)
  - **Reference baseline:** pure-Alien client & server
  - **AlienWeb vs. reference:** pooled H3 workers
- **W5: Live CDC, 1,000 subscribers (1:1 actors):**
  - **Unit:** deliv/s
  - **AlienWeb:** **542,918** (`48.7 MB`)
  - **Reference baseline:** Go 1.27: 441,858 (`21.1 MB`)
  - **AlienWeb vs. reference:** **1.23x** (58% lower p99)
- **W5: Live CDC, 5,000 subscribers (1:1 actors):**
  - **Unit:** deliv/s
  - **AlienWeb:** **591,250** (`160.4 MB`)
  - **Reference baseline:** Go 1.27: 534,399 (`83.2 MB`)
  - **AlienWeb vs. reference:** **1.11x** (lower p99; Go lower RSS)
- **W6: AlienWeb + AlienDB MVCC (10k rows):**
  - **Unit:** req/s
  - **AlienWeb:** **53,213** (`11.3 MB`)
  - **Reference baseline:** Go 1.27: 47,452 (`14.0 MB`)
  - **AlienWeb vs. reference:** **1.12x** (19% less RSS)
- **W7: `wasm32-web` ALNR RPC vs. Node JSON:**
  - **Unit:** req/s
  - **AlienWeb:** **51,125** (`3.20 MB`)
  - **Reference baseline:** Node.js: 17,870 (`79.7 MB`)
  - **AlienWeb vs. reference:** **2.86x** (24.9x less server RSS)
- **W1: Dynamic JSON API (HTTP/1.1):**
  - **Unit:** req/s
  - **AlienWeb:** 254,062 (`5.90 MB`)
  - **Reference baseline:** C -O3: 275,240 / Go: 116,658
  - **AlienWeb vs. reference:** 0.92x C / **2.18x** Go / **1.55x** Bun
- **W3: Typed Binary RPC (`ALNR` v1):**
  - **Unit:** RPC/s
  - **AlienWeb:** **295,752** (`4.25 MB`)
  - **Reference baseline:** C -O3: 287,529 / Go: 247,210
  - **AlienWeb vs. reference:** **1.03x** C / **1.20x** Go / **1.35x** Bun
- **W4: Escaped SSR HTML (100-Row Table):**
  - **Unit:** pages/s
  - **AlienWeb:** **42,486** (`5.03 MB`)
  - **Reference baseline:** C -O3: 26,447 / Go: 3,249
  - **AlienWeb vs. reference:** **1.61x** C / **13.08x** Go / **2.52x** Bun
- **W8a: HTTP/1.1 + 10k In-Memory KV:**
  - **Unit:** req/s
  - **AlienWeb:** 216,344 (`6.89 MB`)
  - **Reference baseline:** C -O3: 277,479 / Go: 98,725
  - **AlienWeb vs. reference:** 0.78x C / **2.19x** Go / **1.41x** Bun

</details>

Go emits different but equivalent HTML entities on W4 (as do Jinja2 and Ruby `CGI.escapeHTML`); each entity group is checked for run-to-run determinism. W8a exercises an in-memory KV lookup; W6 is the durable AlienDB plus lease-fence measurement.

W2 overtook Go once pooled H2 handler workers, response HPACK caching, and batched writer events landed; W2b adopted the same pooled-worker design. W5 at 5,000 subscribers still uses more memory than Go (`160.4` vs. `83.2 MB`). See the [remaining gaps](../bench/web/README.md#remaining-runtime-level-gaps).

### TechEmpower-Style 5-Endpoint HTTP + AlienDB Benchmark & Starter API

See the [TechEmpower-style benchmark](../bench/web/techempower/README.md) and the [AlienWeb benchmark overview chart](assets/alienweb-benchmarks.svg) for a 5-endpoint HTTP/1.1 + database suite (`/json`, `/db`, `/queries?queries=20`, `/fortunes`, `/updates?queries=20`).

It compares AlienWeb + AlienDB against Go, Bun, Node.js, and Python + SQLite on matched `W=4` workers.

For a standalone strict-typed AlienWeb + AlienDB starter service with a built-in `--self-test`, see [`examples/web/starter_api.aln`](../examples/web/starter_api.aln).

```bash
./bench/web/run_web_bench.sh              # W1, W3, W4 (default and 64 KiB nursery), W8a
./bench/web/run_stacks_bench.sh           # 14 stacks: W1, W3, W4, W8a
RUNS=3 ./bench/web/run_extended_bench.sh  # W2, W5, W6, W7
./build/alien --acr --strict-types -O2 --lib-dir lib --file bench/web/bench_w2b_h3.aln --out-elf /tmp/w2b && /tmp/w2b  # W2b
./bench/web/profile_web.aln w1 w3 w4 w8a  # perf/strace profile of AlienWeb vs. C -O3
./bench/web/techempower/run_te_bench.aln -- /tmp/te-results.json  # 5-endpoint TechEmpower-style HTTP+DB suite
```

Benchmark prerequisites and runtime tuning:

- **Tools & methodology:** you need Go for the shared load generator and the W2, W5 and W6 baselines; every other stack is optional and a missing tool prints `[SKIP] <stack>: <tool> not found`. Compare throughput together with p50/p99 latency and peak memory, using the same worker and request budgets.
- **Worker & nursery tuning:** tune `ALIEN_ACR_WORKERS` for the standalone binary and measure `ALIEN_ACR_NURSERY_KB` on allocation-heavy pages rather than assuming a bigger nursery always wins (W4 gains 28% from 64 KiB; other workloads may not). See [ACR runtime tuning](ACR.md) for the worker and nursery controls.
- **Resource budgets:** for plain HTTP, set body, socket and timeout budgets through `WebServerOpts`; do not increase them solely to meet a throughput target. The TLS entry point does not expose those options.

---

## Building Full-Stack Web Apps with AlienMVC (`mvc`)

`web` gives you direct control over HTTP/1.1, TLS 1.3 + HTTP/2, `SafeHtml`, `ALNR` RPC, and live streams.

When you are building a full-stack web application (models, forms, sessions, CSRF, migrations, background jobs, and real-time updates) or sharing domain schemas and live sync across Web, AlienTouch, Native Desktop, and AlienOS, use **[AlienMVC (`mvc`)](ALIEN-MVC-GUIDE.md)** on top of `web`:

- **Compile-time MVC macros**: `defschema`/`defmodel` (`db` MVCC + delta-replicated `MvcRepo`), `defview`/`deflayout` (single-pass `SafeHtmlBuilder` with zero raw-HTML escape hatch), `defroutes` (path-first `BearerScopeTable`), `defcontroller` (inlined `before-action` chains), `defjob`, and `defapp`.
- **Multi-platform live sync**: pair `mvc.stream` (HTML DOM patches for browsers) with `mvc.sync_broker` (`mvc-delta-v1` SSE with session `sid` or Bearer `"jwt:" + jti` grants) so one AlienWeb server synchronizes AlienTouch, Native Desktop, and AlienOS clients from the same AlienDB store.
- **Wave 6.5 real kernel `WebReq.peer-addr` & production wiring**: [`web.server`](../lib/web/server.aln) (H1) and [`web.tls_split`](../lib/web/tls_split.aln) (TLS 1.3 H1 and H2) populate `WebReq.peer-addr` once per accepted TCP socket via `acr_net/acr-tcp-peer-addr` (zero per-request syscall overhead; [`web.h3_server`](../lib/web/h3_server.aln) keeps `""` fail-closed until `acr_h3` exposes QUIC peer addresses). This unlocks live `web.proxy/proxy-extract-client` trusted CIDR attribution and loopback `/metrics` authentication in [`mvc.prod`](../lib/mvc/prod.aln) alongside cooperative `SIGTERM`/`SIGINT` graceful drain (`acr-signal-wait`).
- **Next steps**: see the **[AlienMVC User Guide](ALIEN-MVC-GUIDE.md)**, the **[Alien App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, the **[Flagship Multi-Tenant SaaS Showcase](../examples/mvc/alienmvc_saas.aln)**, and the runnable **[Universal AlienPic Web Server](../examples/alienpic/mvc/web_app.aln)**.
