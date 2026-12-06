// [Alien pure view (js) | 8 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_http_client

// export: format-http-request-wire, read-http-response-loop, http-request-impl, tls-read-http-response-loop, https-fetch-pinned-impl

// import acr_net as net

// import acr_tls as tls

// import acr_http_parse

/**
 * Response maps are heterogeneous maps keyed by symbols; under --strict-types this widens a mixed literal
 * to the caller's value type parameter at zero cost (the constant-false join only steers the type checker).
 */
// local
/** @template U, V @param {ReadonlyMap<string, U>} m @returns {ReadonlyMap<string, V>} */
function acr_http_client__hrec(m) {
  const e = ((0n === 1n) ? sym("hrec") : m);
  return e;
}

/**
 * Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
 * Suppresses Content-Length when Transfer-Encoding is already supplied.
 */
/** @template K, U @param {string} host @param {bigint} port @param {string} method @param {string} reqPath @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {boolean} keepAlive @returns {string} */
function acr_http_client__formatHttpRequestWire(host, port, method, reqPath, headers, body, keepAlive) {
  const hdrs = (mapp(headers) ? headers : new Map());
  const reqBody = (stringp(body) ? body : "");
  const reqLine = (method + " " + reqPath + " HTTP/1.1\r\n");
  const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [reqLine], null, null, null, null, true, null);
  const h1 = al_at(ft, 0n);
  const hasCl = al_at(ft, 1n);
  const hasConn = al_at(ft, 2n);
  const hasTe = al_at(ft, 3n);
  const hasHost = al_at(ft, 4n);
  const hostHdr = (
    ((al_len(host) > 0n) && (bytesFindByte(host, 0n, 58n) >= 0n) && (!(al_at(host, 0n) === 91n)))
      ? ("[" + host + "]")
      : host
  );
  const h2 = (al_truthy(hasHost) ? h1 : cons(("Host: " + hostHdr + ":" + al_str(port) + "\r\n"), h1));
  const h3 = (
    al_truthy(hasConn)
      ? h2
      : cons((al_truthy(keepAlive) ? "Connection: keep-alive\r\n" : "Connection: close\r\n"), h2)
  );
  const h4 = (
    (al_truthy(hasCl) ||
      al_truthy(hasTe) ||
      ((al_len(reqBody) === 0n) && (al_equal(method, "GET") || al_equal(method, "HEAD"))))
      ? h3
      : cons(("Content-Length: " + al_str(al_len(reqBody)) + "\r\n"), h3)
  );
  const parts = ((al_len(reqBody) > 0n) ? cons(reqBody, cons("\r\n", h4)) : cons("\r\n", h4));
  return bytesConcat(reverse(parts));
}

/**
 * Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
 * responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
 */
/** @template V @param {bigint} fd @param {string} buf @param {string} method @param {bigint} timeoutMs @param {bigint} rem1xx @caps !io @returns {[(ReadonlyMap<string, V> | null), boolean]} */
function acr_http_client__readHttpResponseLoop(fd, buf, method, timeoutMs, rem1xx) {
  const hr = readHeaderBlock(fd, buf, 65536n, timeoutMs, 0n);
  if ((!(al_eq(al_at(hr, 0n), sym("ok"))))) {
    return cons(null, null);
  } else {
    const hdrBlock = al_at(hr, 1n);
    const rest0 = al_at(hr, 2n);
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const sl = (
      al_truthy(httpHeadFramingOkP(hdrBlock))
        ? parseStatusLine(sline)
        : [sym("err"), "invalid header framing", 0n, ""]
    );
    if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
      return cons(null, null);
    } else {
      const version = al_at(sl, 1n);
      const status = al_at(sl, 2n);
      const reason = al_at(sl, 3n);
      const headers0 = httpParseHeaders(hdrBlock, hdrStart, hblen);
      const headers = ((headers0 === null) ? new Map() : headers0);
      const hasTe = al_bool(headers.has("transfer-encoding"));
      const te = (al_truthy(hasTe) ? (headers.get("transfer-encoding") ?? null) : "");
      const hasCl = al_bool(headers.has("content-length"));
      const isInterim = (al_bool((status >= 100n)) && (al_bool((status < 200n)) && al_bool((!(status === 101n)))));
      const upgrade = (
        al_bool((status === 101n)) ||
        (al_equal(method, "CONNECT") && (al_bool((status >= 200n)) && al_bool((status < 300n))))
      );
      const noBody = (
        al_truthy(upgrade)
          ? upgrade
          : (al_equal(method, "HEAD") || (al_bool((status === 204n)) || al_bool((status === 304n))))
      );
      if ((headers0 === null)) {
        return cons(null, null);
      } else if (al_truthy(isInterim)) {
        if ((rem1xx <= 0n)) {
          return cons(null, null);
        } else {
          return acr_http_client__readHttpResponseLoop(fd, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
        }
      } else if (al_truthy(noBody)) {
        return cons(
          acr_http_client__hrec(new Map([
            [sym(":status"), status],
            [sym(":reason"), reason],
            [sym(":version"), version],
            [sym(":headers"), headers],
            [sym(":body"), ""]
          ])),
          null
        );
      } else if ((al_truthy(hasTe) && al_truthy(hasCl))) {
        return cons(null, null);
      } else {
        const cl = (al_truthy(hasCl) ? httpParseNonnegInt((headers.get("content-length") ?? null)) : -1n);
        const br = (al_truthy(hasTe) ? (
          al_equal(httpAsciiLower(httpTrimOws(te)), "chunked")
            ? httpReadChunked(fd, rest0, 16777216n, timeoutMs)
            : [sym("err"), "unsupported transfer encoding", ""]
        ) : (al_truthy(hasCl) ? (
          ((cl >= 0n) && (cl <= 16777216n))
            ? httpReadExactBody(fd, rest0, cl, timeoutMs)
            : [sym("err"), "invalid content length", ""]
        ) : ((al_len(rest0) > 0n) ? readUntilEofLoop(fd, 16777216n, timeoutMs, al_len(rest0), [rest0]) : readUntilEofLoop(fd, 16777216n, timeoutMs, 0n, null))));
        if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
          return cons(null, null);
        } else {
          return cons(
            acr_http_client__hrec(new Map([
              [sym(":status"), status],
              [sym(":reason"), reason],
              [sym(":version"), version],
              [sym(":headers"), headers],
              [sym(":body"), al_at(br, 1n)]
            ])),
            (
              al_truthy((al_truthy(hasTe) ? hasTe : hasCl))
                ? (
                  (al_len(al_at(br, 2n)) === 0n)
                    ? (
                      (!(al_truthy(hasTe) && al_equal(version, "HTTP/1.0")))
                        ? httpShouldKeepAliveP(version, headers)
                        : null
                    )
                    : null
                )
                : null
            )
          );
        }
      }
    }
  }
}

/** Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil. */
// local
/** @template V @param {bigint} fd @param {string} method @param {bigint} timeoutMs @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http_client__readHttpResponse(fd, method, timeoutMs) {
  return head(acr_http_client__readHttpResponseLoop(fd, "", method, timeoutMs, 16n));
}

/** Validates the request target and performs the request for acr-http-request, returning the response or nil. */
/** @template K, U, V @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http_client__httpRequestImpl(host, port, method, path, headers, body, timeoutMs) {
  const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
  if ((!(stringp(method) &&
    al_truthy(httpTokenRangeP(method, 0n, al_len(method))) &&
    al_truthy(wireAtomP(reqPath)) &&
    al_truthy(wireAtomP(host))))) {
    return null;
  } else {
    return acr_http_client__acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs);
  }
}

/** Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request. */
// local
/** @template K, U, V @param {string} host @param {bigint} port @param {string} method @param {string} reqPath @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http_client__acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs) {
  const fd = net.acrTcpConnectOpt(host, port, timeoutMs);
  if ((fd === null)) {
    return null;
  } else {
    const wire = acr_http_client__formatHttpRequestWire(host, port, method, reqPath, headers, body, null);
    const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
    if (((nw === null) || (!(nw === al_len(wire))))) {
      net.acrTcpClose(fd);
      return null;
    } else {
      const resp = acr_http_client__readHttpResponse(fd, method, timeoutMs);
      net.acrTcpClose(fd);
      return resp;
    }
  }
}

/**
 * Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
 * (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
 * or #('err nil "" conn1).
 */
/** @template V @param {tls.Tlsconnection} conn @param {string} buf @param {string} method @param {bigint} timeoutMs @param {bigint} rem1xx @caps !io @returns {[string, (ReadonlyMap<string, V> | null), string, tls.Tlsconnection]} */
function acr_http_client__tlsReadHttpResponseLoop(conn, buf, method, timeoutMs, rem1xx) {
  const __xar_m = tlsReadHeaderBlock(conn, buf, 65536n, timeoutMs, 0n);
  if (false) {
    return [sym("err"), null, "", c1];
  }
  if (false) {
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const sl = (
      al_truthy(httpHeadFramingOkP(hdrBlock))
        ? parseStatusLine(sline)
        : [sym("err"), "invalid header framing", 0n, ""]
    );
    if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
      return [sym("err"), null, "", c1];
    } else {
      const version = al_at(sl, 1n);
      const status = al_at(sl, 2n);
      const reason = al_at(sl, 3n);
      const headers0 = httpParseHeaders(hdrBlock, hdrStart, hblen);
      const headers = ((headers0 === null) ? new Map() : headers0);
      const hasTe = al_bool(headers.has("transfer-encoding"));
      const te = (al_truthy(hasTe) ? (headers.get("transfer-encoding") ?? null) : "");
      const hasCl = al_bool(headers.has("content-length"));
      const isInterim = (al_bool((status >= 100n)) && (al_bool((status < 200n)) && al_bool((!(status === 101n)))));
      const upgrade = (
        al_bool((status === 101n)) ||
        (al_equal(method, "CONNECT") && (al_bool((status >= 200n)) && al_bool((status < 300n))))
      );
      const noBody = (
        al_truthy(upgrade)
          ? upgrade
          : (al_equal(method, "HEAD") || (al_bool((status === 204n)) || al_bool((status === 304n))))
      );
      if ((headers0 === null)) {
        return [sym("err"), null, "", c1];
      } else if (al_truthy(isInterim)) {
        if ((rem1xx <= 0n)) {
          return [sym("err"), null, "", c1];
        } else {
          return acr_http_client__tlsReadHttpResponseLoop(c1, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
        }
      } else if (al_truthy(noBody)) {
        return [
          sym("ok"),
          acr_http_client__hrec(new Map([
            [sym(":status"), status],
            [sym(":reason"), reason],
            [sym(":version"), version],
            [sym(":headers"), headers],
            [sym(":body"), ""]
          ])),
          rest0,
          c1
        ];
      } else if ((al_truthy(hasTe) && al_truthy(hasCl))) {
        return [sym("err"), null, "", c1];
      } else if (al_truthy(hasTe)) {
        if ((!(al_equal(httpAsciiLower(httpTrimOws(te)), "chunked")))) {
          return [sym("err"), null, "", c1];
        } else {
          const __xar_m_2 = tlsReadChunkedLoop(c1, rest0, 16777216n, timeoutMs, 0n, null);
          if (false) {
            return [sym("err"), null, "", c2];
          }
          if (false) {
            return [sym("err"), null, "", c2];
          }
          if (false) {
            return [
              sym("ok"),
              acr_http_client__hrec(new Map([
                [sym(":status"), status],
                [sym(":reason"), reason],
                [sym(":version"), version],
                [sym(":headers"), headers],
                [sym(":body"), body]
              ])),
              rest1,
              c2
            ];
          }
          return null;
        }
      } else if (al_truthy(hasCl)) {
        const cl = httpParseNonnegInt((headers.get("content-length") ?? null));
        if (((cl < 0n) || (cl > 16777216n))) {
          return [sym("err"), null, "", c1];
        } else {
          const __xar_m_2 = tlsReadExactBody(c1, rest0, cl, timeoutMs);
          if (false) {
            return [sym("err"), null, "", c2];
          }
          if (false) {
            return [sym("err"), null, "", c2];
          }
          if (false) {
            return [
              sym("ok"),
              acr_http_client__hrec(new Map([
                [sym(":status"), status],
                [sym(":reason"), reason],
                [sym(":version"), version],
                [sym(":headers"), headers],
                [sym(":body"), body]
              ])),
              rest1,
              c2
            ];
          }
          return null;
        }
      } else {
        const br = (
          (al_len(rest0) > 0n)
            ? tlsReadUntilEofLoop(c1, 16777216n, timeoutMs, al_len(rest0), [rest0])
            : tlsReadUntilEofLoop(c1, 16777216n, timeoutMs, 0n, null)
        );
        const __xar_m_2 = br;
        if (false) {
          return [sym("err"), null, "", c2];
        }
        if (false) {
          return [sym("err"), null, "", c2];
        }
        if (false) {
          return [
            sym("ok"),
            acr_http_client__hrec(new Map([
              [sym(":status"), status],
              [sym(":reason"), reason],
              [sym(":version"), version],
              [sym(":headers"), headers],
              [sym(":body"), body]
            ])),
            rest1,
            c2
          ];
        }
        return null;
      }
    }
  }
  return null;
}

/** Internal implementation of acr-https-fetch-pinned returning (? (map sym v)). */
/** @template K, U, V @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(ReadonlyMap<string, V> | null)} */
function acr_http_client__httpsFetchPinnedImpl(host, port, method, path, headers, body, expectedPub, timeoutMs) {
  const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
  if ((!(stringp(method) &&
    al_truthy(httpTokenRangeP(method, 0n, al_len(method))) &&
    al_truthy(wireAtomP(reqPath)) &&
    al_truthy(wireAtomP(host)) &&
    (al_len(expectedPub) === 32n)))) {
    return null;
  } else {
    const conn = tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs);
    if ((conn === null)) {
      return null;
    } else {
      const wire = acr_http_client__formatHttpRequestWire(host, port, method, reqPath, headers, body, null);
      const c2 = tls.acrTlsWrite(conn, wire);
      if ((c2 === null)) {
        return null;
      } else {
        const rr = acr_http_client__tlsReadHttpResponseLoop(c2, "", method, timeoutMs, 16n);
        tls.acrTlsClose(al_at(rr, 3n));
        if (al_eq(al_at(rr, 0n), sym("ok"))) {
          return al_at(rr, 1n);
        } else {
          return null;
        }
      }
    }
  }
}

