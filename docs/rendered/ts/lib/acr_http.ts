// [Alien pure view (ts) | 103 fns, 7 structs | 77 effectful]
// effects: spawn=7
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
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
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as net from "./acr_net";

import * as sup from "./acr_supervisor";

import * as tls from "./acr_tls";

import * as acr_http_parse from "./acr_http_parse";

import * as acr_http_client from "./acr_http_client";

export namespace acr_http {
  // export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

  /**
   * Commands to a connection's TLS stream gate, the only encrypter of streamed HTTPS records: Claim hands over the
   * request's TLSConnection and head for one epoch, Write sends a chunk (or the terminator) of stream sid, Close
   * ends the epoch. Claim and Close come only from the connection actor; each command gets one keyed reply.
   */
  export type TlsGateCmd = { tag: "TlsGateClaim"; replyTo: Pid<TlsGateAns>; epoch: bigint; nonce: bigint; conn: tls.Tlsconnection; wire: string; ka: boolean } | { tag: "TlsGateWrite"; replyTo: Pid<TlsGateAns>; sid: bigint; nonce: bigint; wire: string; finish: boolean } | { tag: "TlsGateClose"; replyTo: Pid<TlsGateAns>; epoch: bigint; nonce: bigint };
  export function TlsGateClaim(replyTo: Pid<TlsGateAns>, epoch: bigint, nonce: bigint, conn: tls.Tlsconnection, wire: string, ka: boolean): TlsGateCmd { return { tag: "TlsGateClaim", replyTo, epoch, nonce, conn, wire, ka }; }
  export function TlsGateWrite(replyTo: Pid<TlsGateAns>, sid: bigint, nonce: bigint, wire: string, finish: boolean): TlsGateCmd { return { tag: "TlsGateWrite", replyTo, sid, nonce, wire, finish }; }
  export function TlsGateClose(replyTo: Pid<TlsGateAns>, epoch: bigint, nonce: bigint): TlsGateCmd { return { tag: "TlsGateClose", replyTo, epoch, nonce }; }

  /**
   * Gate replies: 'ok or 'fail for Claim and Write; for Close 'free (no stream, the connection's own state is
   * current), 'done (finished: continue with conn) or 'abort (close without another record).
   */
  export type TlsGateAns = { tag: "TlsGateReply"; from: Pid<TlsGateCmd>; key: bigint; nonce: bigint; outcome: string; conn: tls.Tlsconnection | null; ka: boolean };
  export function TlsGateReply(from: Pid<TlsGateCmd>, key: bigint, nonce: bigint, outcome: string, conn: tls.Tlsconnection | null, ka: boolean): TlsGateAns { return { tag: "TlsGateReply", from, key, nonce, outcome, conn, ka }; }

  /** A waited gate reply #(outcome conn ka); outcome is also 'gone (the gate is dead) or 'timeout. */
  export type GateRes = [string, tls.Tlsconnection | null, boolean];

  /**
   * Mailbox protocol of a per-connection HTTP/HTTPS actor as the reaper sees it: the reaper only monitors and
   * kills it, so it never sends a module message through this handle. The marker names that empty protocol and
   * closes the reaper alias chain; no value of it is built or sent.
   */
  export type HttpConnMsg = { tag: "HttpConnUnmodelled" };
  export function HttpConnUnmodelled(): HttpConnMsg { return { tag: "HttpConnUnmodelled" }; }

  /**
   * Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'closed conn-pid), (list 'drained
   * acceptor), (list 'drain n reply-to) and (list 'stop reply-to). The accept loop hands over a raw accepted
   * socket; its TLS handshake runs inside the per-connection actor the reaper spawns.
   */
  export type HttpsReaperMsg = readonly (string | bigint | Pid<HttpConnMsg> | Pid<sup.Supnotice> | sup.Suppid)[];

  /**
   * Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
   * list commands (list 'accept fd), (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to)
   * and (list 'stop reply-to). Typed senders build those commands with cons so the wire list keeps one
   * closed-union element type.
   */
  export type HttpReaperMsg = bigint | readonly (string | bigint | Pid<HttpConnMsg> | Pid<sup.Supnotice> | sup.Suppid)[];

  /** The manager transfers idle sockets; callers perform all connect/write/read operations. */
  export type HttpPoolCmd = { tag: "HttpPoolCheckout"; replyTo: Pid<HttpPoolReply>; nonce: bigint; key: string; deadline: bigint } | { tag: "HttpPoolClaim"; replyTo: Pid<HttpPoolReply>; claimNonce: bigint } | { tag: "HttpPoolRelease"; replyTo: Pid<HttpPoolReply>; claimNonce: bigint } | { tag: "HttpPoolCheckin"; replyTo: Pid<HttpPoolReply>; nonce: bigint; key: string; fd: bigint | null; hit: boolean; miss: boolean } | { tag: "HttpPoolStats"; replyTo: Pid<HttpPoolReply>; nonce: bigint } | { tag: "HttpPoolStop"; replyTo: Pid<HttpPoolReply>; nonce: bigint };
  export function HttpPoolCheckout(replyTo: Pid<HttpPoolReply>, nonce: bigint, key: string, deadline: bigint): HttpPoolCmd { return { tag: "HttpPoolCheckout", replyTo, nonce, key, deadline }; }
  export function HttpPoolClaim(replyTo: Pid<HttpPoolReply>, claimNonce: bigint): HttpPoolCmd { return { tag: "HttpPoolClaim", replyTo, claimNonce }; }
  export function HttpPoolRelease(replyTo: Pid<HttpPoolReply>, claimNonce: bigint): HttpPoolCmd { return { tag: "HttpPoolRelease", replyTo, claimNonce }; }
  export function HttpPoolCheckin(replyTo: Pid<HttpPoolReply>, nonce: bigint, key: string, fd: bigint | null, hit: boolean, miss: boolean): HttpPoolCmd { return { tag: "HttpPoolCheckin", replyTo, nonce, key, fd, hit, miss }; }
  export function HttpPoolStats(replyTo: Pid<HttpPoolReply>, nonce: bigint): HttpPoolCmd { return { tag: "HttpPoolStats", replyTo, nonce }; }
  export function HttpPoolStop(replyTo: Pid<HttpPoolReply>, nonce: bigint): HttpPoolCmd { return { tag: "HttpPoolStop", replyTo, nonce }; }

  /** A client response has textual fields, a numeric status, and normalized response headers. */
  export type HttpResponseValue = string | bigint | ReadonlyMap<string, string | readonly string[]>;

  /** Replies are correlated with the pool PID so independent pools can share a caller mailbox. */
  export type HttpPoolReply = { tag: "HttpPoolSocket"; from: Pid<HttpPoolCmd>; nonce: bigint; claimNonce: bigint; fd: bigint | null } | { tag: "HttpPoolReturned"; from: Pid<HttpPoolCmd>; nonce: bigint } | { tag: "HttpPoolCounts"; from: Pid<HttpPoolCmd>; nonce: bigint; counts: ReadonlyMap<string, bigint> } | { tag: "HttpPoolStopped"; from: Pid<HttpPoolCmd>; nonce: bigint };
  export function HttpPoolSocket(from: Pid<HttpPoolCmd>, nonce: bigint, claimNonce: bigint, fd: bigint | null): HttpPoolReply { return { tag: "HttpPoolSocket", from, nonce, claimNonce, fd }; }
  export function HttpPoolReturned(from: Pid<HttpPoolCmd>, nonce: bigint): HttpPoolReply { return { tag: "HttpPoolReturned", from, nonce }; }
  export function HttpPoolCounts(from: Pid<HttpPoolCmd>, nonce: bigint, counts: ReadonlyMap<string, bigint>): HttpPoolReply { return { tag: "HttpPoolCounts", from, nonce, counts }; }
  export function HttpPoolStopped(from: Pid<HttpPoolCmd>, nonce: bigint): HttpPoolReply { return { tag: "HttpPoolStopped", from, nonce }; }

  /** Persistent keep-alive pinned HTTPS client session (thread latest returned value per request). */
  export interface HttpsSession {
    readonly conn: tls.Tlsconnection;
    readonly host: string;
    readonly port: bigint;
    readonly buf: string;
  }

  /**
   * Extract the underlying raw TCP file descriptor from an opaque TLSConnection without touching acr_tls.
   * The pattern lists every TLSConnection field (fd first, then keys, sequences, traffic secrets, KeyUpdate flag).
   */
  // local
  function tlsConnFd(conn: tls.Tlsconnection): bigint {
    const __xar_m = conn;
    if (false) {
      return fd;
    }
    return null;
  }

  /**
   * Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
   * --strict-types their value type is a type parameter: a record is built as a mixed literal, then
   * widened here at zero cost (the constant-false join only steers the type checker).
   */
  // local
  function hrec<U, V>(m: ReadonlyMap<string, U>): ReadonlyMap<string, V> {
    const e = ((0n === 1n) ? sym("hrec") : m);
    return e;
  }

  /** Extracts an integer option from opts map or returns default-val (non-integer values fall back too). */
  // local
  function optI64<U>(opts: ReadonlyMap<string, U> | null, key: string, defaultVal: bigint): bigint {
    if ((mapp(opts) && opts.has(key))) {
      const v = ((0n === 1n) ? sym("opt") : (opts.get(key) ?? null));
      if ((numberp(v) && (!f64p(v)))) {
        return v;
      } else {
        return defaultVal;
      }
    } else {
      return defaultVal;
    }
  }

  /** Builds an HTTP response map with :status, :headers, and :body fields. */
  export function acrHttpResponse<K, U, V>(status: bigint, headers: ReadonlyMap<K, U> | null, body: string): ReadonlyMap<string, V> {
    return hrec(new Map<any, any>([
      [sym(":status"), status],
      [sym(":headers"), (mapp(headers) ? headers : new Map())],
      [sym(":body"), (stringp(body) ? body : "")]
    ]));
  }

  /** Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8. */
  export function acrHttpJson<V>(status: bigint, body: string): ReadonlyMap<string, V> {
    return acrHttpResponse(status, new Map<any, any>([["content-type", "application/json; charset=utf-8"]]), body);
  }

  /** Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8. */
  export function acrHttpText<V>(status: bigint, body: string): ReadonlyMap<string, V> {
    return acrHttpResponse(status, new Map<any, any>([["content-type", "text/plain; charset=utf-8"]]), body);
  }

  /** Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304). */
  // local
  function statusNoBodyP<A>(status: A): boolean {
    const s = ((0n === 1n) ? sym("status") : status);
    return (
      numberp(s) &&
      (
        al_bool((!f64p(s))) &&
        (
          (al_bool((s >= 100n)) && al_bool((s < 200n))) ||
          (al_bool((s === 204n)) || al_bool((s === 304n)))
        )
      )
    );
  }

  /** Returns t if status is informational (1xx), which a client never takes as the final response to a request. */
  // local
  function statusInterimP<A>(status: A): boolean {
    const s = ((0n === 1n) ? sym("status") : status);
    return (numberp(s) && (al_bool((!f64p(s))) && (al_bool((s >= 100n)) && al_bool((s < 200n)))));
  }

  /** Returns t if any header entry in hdrs specifies Connection containing exact token "close". */
  // local
  function headersCloseLoop<K, U>(hdrs: ReadonlyMap<K, U>, keys: readonly K[]): boolean {
    if ((keys === null)) {
      return null;
    } else {
      const k0 = head(keys);
      const name = httpTrimOws(al_str(k0));
      if (((al_len(name) === 10n) &&
        al_truthy(httpEqCiSliceP(name, 0n, 10n, "connection")) &&
        al_truthy(httpHeaderHasTokenCiP(sanitizeHdrStr(al_str((hdrs.get(k0) ?? null))), "close")))) {
        return true;
      } else {
        return headersCloseLoop(hdrs, tail(keys));
      }
    }
  }

  /** Returns t if headers map hdrs explicitly sets a Connection header with exact token "close". */
  // local
  function headersClosesConnP<K, U>(hdrs: ReadonlyMap<K, U>): boolean {
    return headersCloseLoop(hdrs, mapKeys(hdrs));
  }

  /** Returns t if response map resp explicitly sets a Connection header with exact token "close". */
  // local
  function respClosesConnP<V>(resp0: ReadonlyMap<string, V>): boolean {
    const resp = ((0n === 1n) ? sym("resp") : resp0);
    const hdrs = (resp.get(sym(":headers")) ?? null);
    return (
      mapp(hdrs)
        ? (
          (al_len(hdrs) > 0n)
            ? ((!((al_len(hdrs) === 1n) && hdrs.has("content-type"))) ? headersClosesConnP(hdrs) : null)
            : null
        )
        : null
    );
  }

  /** Returns a complete wire line for either built-in media type without converting or sanitizing it. */
  // local
  function canonicalContentTypeLine<U>(ct: U): string | null {
    if (al_equal(ct, "application/json; charset=utf-8")) {
      return "content-type: application/json; charset=utf-8\r\n";
    } else if (al_equal(ct, "text/plain; charset=utf-8")) {
      return "content-type: text/plain; charset=utf-8\r\n";
    } else {
      return null;
    }
  }

  /** Small responses can reuse decimal length strings instead of allocating a conversion per write. */
  // local
  function bodyLengthText(size: bigint): string {
    if ((size < 100n)) {
      return al_at(["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24", "25", "26", "27", "28", "29", "30", "31", "32", "33", "34", "35", "36", "37", "38", "39", "40", "41", "42", "43", "44", "45", "46", "47", "48", "49", "50", "51", "52", "53", "54", "55", "56", "57", "58", "59", "60", "61", "62", "63", "64", "65", "66", "67", "68", "69", "70", "71", "72", "73", "74", "75", "76", "77", "78", "79", "80", "81", "82", "83", "84", "85", "86", "87", "88", "89", "90", "91", "92", "93", "94", "95", "96", "97", "98", "99"], size);
    } else {
      return al_str(size);
    }
  }

  /** Emits default framing and a canonical Content-Type (or no type) directly into one buffer. */
  // local
  function formatSimpleResponse(statusLine: string, typeLine: string, connLine: string, body: string, bodySize: bigint, noBody: boolean): string {
    if (al_truthy(noBody)) {
      return (statusLine + typeLine + connLine);
    } else {
      return (statusLine + typeLine + "content-length: " + bodyLengthText(bodySize) + "\r\n" + connLine + body);
    }
  }

  /**
   * Serializes a complete non-chunked HTTP/1.1 response map into a single wire string. For HEAD
   * requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
   * carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
   * response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
   */
  // local
  function formatHttpResponseWire<V>(resp0: ReadonlyMap<string, V>, keepAlive: boolean, headP: boolean): string {
    const resp = ((0n === 1n) ? sym("resp") : resp0);
    const status0 = (resp.get(sym(":status")) ?? null);
    const status = (((status0 === null) && (!resp.has(sym(":status")))) ? 200n : status0);
    const hdrs = (resp.get(sym(":headers")) ?? null);
    const rawBody = (resp.get(sym(":body")) ?? null);
    const body0 = (stringp(rawBody) ? rawBody : "");
    const noBody = statusNoBodyP(status);
    const body = ((al_truthy(headP) || al_truthy(noBody)) ? "" : body0);
    const statusLine = formatStatusLine(status);
    const hlen = (mapp(hdrs) ? al_len(hdrs) : 0n);
    const connHdr = (al_truthy(keepAlive) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
    if ((hlen === 0n)) {
      return formatSimpleResponse(statusLine, "", connHdr, body, al_len(body0), noBody);
    } else if (((hlen === 1n) && hdrs.has("content-type"))) {
      const ct = (hdrs.get("content-type") ?? null);
      const line = canonicalContentTypeLine(ct);
      return formatSimpleResponse(statusLine, ((line === null) ? ("content-type: " + sanitizeHdrStr(al_str(ct)) + "\r\n") : line), connHdr, body, al_len(body0), noBody);
    } else {
      const keepCl = al_or(
        (al_truthy(headP) ? al_bool((!al_truthy(noBody))) : null),
        () => (numberp(status) && (al_bool((!f64p(status))) && al_bool((status === 304n))))
      );
      const ft = formatHeadersTracked(
        hdrs,
        mapKeys(hdrs),
        [statusLine],
        null,
        null,
        null,
        null,
        al_bool((!al_truthy(keepCl))),
        true
      );
      const h1 = al_at(ft, 0n);
      const hasCl = al_at(ft, 1n);
      const hasConn = al_at(ft, 2n);
      const hasTe = al_at(ft, 3n);
      const h2 = (
        (al_truthy(noBody) || al_truthy(hasCl) || al_truthy(hasTe))
          ? h1
          : cons(("content-length: " + al_str(al_len(body0)) + "\r\n"), h1)
      );
      const h3 = (
        al_truthy(hasConn)
          ? h2
          : cons((al_truthy(keepAlive) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2)
      );
      const parts = ((al_len(body) > 0n) ? cons(body, cons("\r\n", h3)) : cons("\r\n", h3));
      return bytesConcat(reverse(parts));
    }
  }

  /** Writes an already framed response, checking that no partial write is reported as success. */
  // local
  /** @caps !io */
  function writeHttpWire(fd: bigint, wire: string, timeoutMs: bigint): boolean {
    const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
    return (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
  }

  /** Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. */
  // local
  /** @caps !io */
  function writeHttpResponse<V>(fd: bigint, resp0: ReadonlyMap<string, V>, keepAlive: boolean, timeoutMs: bigint, headP: boolean): boolean {
    return writeHttpWire(fd, formatHttpResponseWire(resp0, keepAlive, headP), timeoutMs);
  }

  /** Serializes and writes a complete non-chunked HTTP/1.1 response over TLS 1.3, returning updated TLSConnection or nil. */
  // local
  /** @caps !io */
  function tlsWriteHttpResponse<V>(conn: tls.Tlsconnection, resp0: ReadonlyMap<string, V>, keepAlive: boolean, headP: boolean): tls.Tlsconnection | null {
    const wire = formatHttpResponseWire(resp0, keepAlive, headP);
    return tls.acrTlsWrite(conn, wire);
  }

  /**
   * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_pid_alive) p): whether a
   * local pid names a live actor, with no monitor, spawn or allocation. Calls (self) so stock -O2 leaf inlining
   * never eliminates the direct call site.
   */
  // local
  /** @caps !actors */
  function __acr_rt_pid_alive<M>(p: Pid<M>): boolean {
    const _s = self();
    if (al_eq(p, _s)) {
      return true;
    } else {
      return pidp(p);
    }
  }

  /**
   * Connection-scoped TLS stream gate. Holding the stream's TLSConnection here, not as a marker in the handler's
   * mailbox, means no drain (recv, recv-timeout, wildcard recv-match) or ALIEN_ACR_MAX_MBOX can hide a hand-off:
   * one Claim per epoch, and Close tells the connection actor whether its own state is still current.
   * st: 'idle, 'open (streaming), 'done (conn kept for Close) or 'dead; used: some stream was ever granted.
   */
  // local
  /** @caps (!io !actors) */
  function tlsGateLoop(owner: Pid<TlsGateAns>, epoch: bigint, st: string, conn: tls.Tlsconnection | null, ka: boolean, used: boolean): string {
    const me: Pid<TlsGateCmd> = self();
    if ((!al_truthy(__acr_rt_pid_alive(owner)))) {
      return tlsGateOwnerDown(me, used);
    } else {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsGateClaim")) {
        const r = __xar_msg.replyTo;
        const e = __xar_msg.epoch;
        const n = __xar_msg.nonce;
        const c = __xar_msg.conn;
        const wire = __xar_msg.wire;
        const k = __xar_msg.ka;
        if ((al_eq(st, sym("idle")) && (e === epoch) && al_equal(r, owner))) {
          const c2 = tls.acrTlsWrite(c, wire);
          send(r, TlsGateReply(me, e, n, ((c2 === null) ? sym("fail") : sym("ok")), null, null));
          return tlsGateLoop(owner, epoch, ((c2 === null) ? sym("dead") : sym("open")), c2, k, true);
        } else {
          send(r, TlsGateReply(me, e, n, sym("fail"), null, null));
          return tlsGateLoop(owner, epoch, st, conn, ka, used);
        }
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsGateWrite")) {
        const r = __xar_msg.replyTo;
        const sid = __xar_msg.sid;
        const n = __xar_msg.nonce;
        const wire = __xar_msg.wire;
        const fin = __xar_msg.finish;
        if ((al_eq(st, sym("open")) && (sid === epoch) && (!(conn === null)))) {
          const c2 = ((al_len(wire) === 0n) ? conn : tls.acrTlsWrite(conn, wire));
          send(r, TlsGateReply(me, sid, n, ((c2 === null) ? sym("fail") : sym("ok")), null, null));
          return tlsGateLoop(owner, epoch, ((c2 === null) ? sym("dead") : (al_truthy(fin) ? sym("done") : sym("open"))), c2, ka, used);
        } else {
          send(r, TlsGateReply(me, sid, n, sym("fail"), null, null));
          return tlsGateLoop(owner, epoch, st, conn, ka, used);
        }
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsGateClose")) {
        const r = __xar_msg.replyTo;
        const e = __xar_msg.epoch;
        const n = __xar_msg.nonce;
        if ((!(al_equal(r, owner) && (e === epoch)))) {
          send(r, TlsGateReply(me, e, n, sym("abort"), null, null));
          return tlsGateLoop(owner, epoch, st, conn, ka, used);
        } else if (al_eq(st, sym("idle"))) {
          send(r, TlsGateReply(me, e, n, sym("free"), null, null));
          return tlsGateLoop(owner, al_wrap((epoch + 1n)), sym("idle"), null, null, used);
        } else if (al_eq(st, sym("done"))) {
          send(r, TlsGateReply(me, e, n, sym("done"), conn, ka));
          return tlsGateLoop(owner, al_wrap((epoch + 1n)), sym("idle"), null, null, used);
        } else {
          send(r, TlsGateReply(me, e, n, sym("abort"), null, null));
          return tlsGateLoop(owner, epoch, sym("dead"), null, null, used);
        }
      }
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        const p = head(tail(__xar_msg));
        if (al_equal(p, owner)) {
          return tlsGateOwnerDown(me, used);
        }
      }
      return tlsGateLoop(owner, epoch, st, conn, ka, used);
    }
  }

  /**
   * The gate's connection actor exited: a gate that never streamed exits at once (no producer can hold one of
   * its handles); one that streamed lingers 500 ms first.
   */
  // local
  /** @caps (!io !actors) */
  function tlsGateOwnerDown(me: Pid<TlsGateCmd>, used: boolean): string {
    if (al_truthy(used)) {
      return tlsGateLinger(me, al_wrap((sysTimeNs() + 500000000n)));
    } else {
      return sym("owner-down");
    }
  }

  /**
   * Linger until deadline-ns, failing every command (queued ones first) so a late producer returns at once; the
   * deadline is checked before each receive, so continuous producer traffic cannot extend it. Later callers find
   * the gate dead through the runtime's liveness check.
   */
  // local
  /** @caps (!io !actors) */
  function tlsGateLinger(me: Pid<TlsGateCmd>, deadlineNs: bigint): string {
    const leftMs = al_wrap(al_div(al_wrap((deadlineNs - sysTimeNs())), 1000000n));
    if ((leftMs <= 0n)) {
      return sym("owner-down");
    } else {
      const __xar_msg = recvTimeout(leftMs); // recv-match
      if (__xar_msg === null) {
        return sym("owner-down");
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsGateWrite")) {
          const r = __xar_m.replyTo;
          const sid = __xar_m.sid;
          const n = __xar_m.nonce;
          const _w = __xar_m.wire;
          const _f = __xar_m.finish;
          send(r, TlsGateReply(me, sid, n, sym("fail"), null, null));
          return tlsGateLinger(me, deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsGateClaim")) {
          const r = __xar_m.replyTo;
          const e = __xar_m.epoch;
          const n = __xar_m.nonce;
          const _c = __xar_m.conn;
          const _w = __xar_m.wire;
          const _k = __xar_m.ka;
          send(r, TlsGateReply(me, e, n, sym("fail"), null, null));
          return tlsGateLinger(me, deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsGateClose")) {
          const r = __xar_m.replyTo;
          const e = __xar_m.epoch;
          const n = __xar_m.nonce;
          send(r, TlsGateReply(me, e, n, sym("abort"), null, null));
          return tlsGateLinger(me, deadlineNs);
        }
        return tlsGateLinger(me, deadlineNs);
      }
    }
  }

  /** Spawn the gate for connection actor owner; it exits with owner (after the grace period if it streamed). */
  // local
  /** @caps (!io !actors) */
  function tlsGateSpawn(owner: Pid<TlsGateAns>): Pid<TlsGateCmd> {
    return spawn(
      (() => {
        monitor(owner);
        return tlsGateLoop(owner, 1n, sym("idle"), null, null, null);
      }),
      null
    );
  }

  /** Build a GateRes; the typed signature carries the tuple type out of recv-match clauses. */
  // local
  function gateRes(outcome: string, conn: tls.Tlsconnection | null, ka: boolean): GateRes {
    return [outcome, conn, ka];
  }

  /**
   * Wait for the gate's reply to (key, nonce) without monitoring it: after each silent slice (doubling to 1 s) ask
   * the runtime whether the gate still lives. Returns the reply, 'gone (gate dead) or 'timeout at deadline-ns.
   */
  // local
  /** @caps (!io !actors) */
  function tlsGateAwait(gate: Pid<TlsGateCmd>, key: bigint, nonce: bigint, sliceMs: bigint, deadlineNs: bigint): GateRes {
    const leftMs = al_wrap(al_div(al_wrap((deadlineNs - sysTimeNs())), 1000000n));
    const last = al_bool((leftMs <= sliceMs));
    const waitMs = ((!al_truthy(last)) ? sliceMs : ((leftMs > 0n) ? leftMs : 0n));
    const res: GateRes = (() => {
      const __xar_msg = recvTimeout(waitMs); // recv-match
      if (__xar_msg === null) {
        return gateRes((al_truthy(last) ? sym("timeout") : sym("slow")), null, null);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsGateReply")) {
          const from = __xar_m.from;
          const k = __xar_m.key;
          const n = __xar_m.nonce;
          const outcome = __xar_m.outcome;
          const conn = __xar_m.conn;
          const ka = __xar_m.ka;
          if ((al_equal(from, gate) && (k === key) && (n === nonce))) {
            return gateRes(outcome, conn, ka);
          }
        }
        return null;
      }
    })();
    if ((!(al_eq(al_at(res, 0n), sym("slow"))))) {
      return res;
    } else if (al_truthy(__acr_rt_pid_alive(gate))) {
      return tlsGateAwait(gate, key, nonce, ((sliceMs < 500n) ? al_wrap((sliceMs * 2n)) : 1000n), deadlineNs);
    } else {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return gateRes(sym("gone"), null, null);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsGateReply")) {
          const from = __xar_m.from;
          const k = __xar_m.key;
          const n = __xar_m.nonce;
          const outcome = __xar_m.outcome;
          const conn = __xar_m.conn;
          const ka = __xar_m.ka;
          if ((al_equal(from, gate) && (k === key) && (n === nonce))) {
            return gateRes(outcome, conn, ka);
          }
        }
        return null;
      }
    }
  }

  /**
   * Send cmd, keyed by key and nonce, to gate and wait up to wait-ms (1 ms to one day) for its reply; a gate that
   * already exited answers 'gone at once. A timeout aborts the connection by closing raw-fd, which fails any
   * blocked gate write at once, then collects that late reply.
   */
  // local
  /** @caps (!io !actors) */
  function tlsGateRequest(gate: Pid<TlsGateCmd>, cmd: TlsGateCmd, key: bigint, nonce: bigint, waitMs: bigint, rawFd: bigint): GateRes {
    if ((!al_truthy(__acr_rt_pid_alive(gate)))) {
      return gateRes(sym("gone"), null, null);
    } else {
      const ms = ((waitMs > 86400000n) ? 86400000n : ((waitMs < 1n) ? 1n : waitMs));
      const _s = send(gate, cmd);
      const res = tlsGateAwait(gate, key, nonce, 1n, al_wrap((sysTimeNs() + al_wrap((ms * 1000000n)))));
      if (al_eq(al_at(res, 0n), sym("timeout"))) {
        net.acrTcpClose(rawFd);
        tlsGateAwait(gate, key, nonce, 1n, al_wrap((sysTimeNs() + 1000000000n)));
        return res;
      } else {
        return res;
      }
    }
  }

  /**
   * Write one chunk (finish nil) or the terminator (finish t) of HTTPS stream st through its gate, from the
   * connection actor or any other actor, returning whether the gate encrypted and sent it.
   */
  // local
  /** @caps (!io !actors) */
  function tlsGateCall<V>(st: ReadonlyMap<string, V>, wire: string, finish: boolean): boolean {
    const me: Pid<TlsGateAns> = self();
    const sid = (st.get(sym(":tls-sid")) ?? null);
    const tmo = (st.get(sym(":timeout-ms")) ?? null);
    const nonce = sysTimeNs();
    const res = tlsGateRequest((st.get(sym(":tls-gate")) ?? null), TlsGateWrite(me, sid, nonce, wire, finish), sid, nonce, ((tmo > 0n) ? tmo : 15000n), (st.get(sym(":tls-fd")) ?? null));
    return al_eq(al_at(res, 0n), sym("ok"));
  }

  /**
   * Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
   * Handler framing fields are replaced; an informational status never keeps the connection alive. Over HTTPS
   * only the connection actor may start, with the unmodified current request map (anything else is refused
   * without writing); its TLS gate grants one stream per request, whose handle any actor may write and end.
   * RFC 9112 Section 6.1: an HTTP/1.0 request never gets Transfer-Encoding, so its body streams raw and the
   * connection closes to delimit it (:raw), while HTTP/1.1 (and any bare fd) keeps chunked framing.
   */
  /** @caps (!io !actors) */
  export function acrHttpStreamStart<A, K, U, V>(reqOrFd: A, status: bigint, headers: ReadonlyMap<K, U> | null): ReadonlyMap<string, V> {
    const rq = ((0n === 1n) ? sym("req") : reqOrFd);
    const isReq = mapp(rq);
    const fd = (al_truthy(isReq) ? (rq.get(sym(":fd")) ?? null) : rq);
    const noBody = al_or(
      statusNoBodyP(status),
      () => (al_truthy(isReq) ? al_equal((rq.get(sym(":method")) ?? null), "HEAD") : null)
    );
    const raw = (
      al_truthy(isReq)
        ? (al_bool((!al_truthy(noBody))) && al_equal((rq.get(sym(":version")) ?? null), "HTTP/1.0"))
        : null
    );
    const ka = (
      (al_truthy(isReq) && rq.has(sym(":keep-alive")) && (!al_truthy(statusInterimP(status))))
        ? (rq.get(sym(":keep-alive")) ?? null)
        : null
    );
    const tmo = (
      (al_truthy(isReq) && rq.has(sym(":write-timeout-ms")))
        ? (rq.get(sym(":write-timeout-ms")) ?? null)
        : 15000n
    );
    const hdrs = (mapp(headers) ? headers : new Map());
    const kaEff = (
      al_truthy(ka)
        ? (al_bool((!al_truthy(raw))) && al_bool((!al_truthy(headersClosesConnP(hdrs)))))
        : null
    );
    const statusLine = formatStatusLine(status);
    const hdrsOut = (al_truthy(raw) ? stripFramingLoop(hdrs, mapKeys(hdrs)) : hdrs);
    const ft = formatHeadersTracked(hdrsOut, mapKeys(hdrsOut), [statusLine], null, null, null, null, true, true);
    const h1 = al_at(ft, 0n);
    const hasConn = al_at(ft, 2n);
    const h2 = ((al_truthy(noBody) || al_truthy(raw)) ? h1 : cons("transfer-encoding: chunked\r\n", h1));
    const h3 = (
      al_truthy(hasConn)
        ? h2
        : cons((al_truthy(kaEff) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2)
    );
    const wire = bytesConcat(reverse(cons("\r\n", h3)));
    if ((al_truthy(isReq) && rq.has(sym(":tls-conn")))) {
      const me: Pid<TlsGateAns> = self();
      if (((!rq.has(sym(":tls-owner"))) ||
        (!(al_equal(me, (rq.get(sym(":tls-owner")) ?? null)))) ||
        (!(al_truthy(pidp((rq.get(sym(":tls-gate")) ?? null))))) ||
        (!(numberp((rq.get(sym(":tls-epoch")) ?? null)))) ||
        f64p((rq.get(sym(":tls-epoch")) ?? null)))) {
        return hrec(new Map<any, any>([
          [sym(":fd"), fd],
          [sym(":keep-alive"), null],
          [sym(":timeout-ms"), tmo],
          [sym(":ok"), null],
          [sym(":no-body"), noBody]
        ]));
      } else {
        const gate = (rq.get(sym(":tls-gate")) ?? null);
        const epoch = (rq.get(sym(":tls-epoch")) ?? null);
        const tlsConn = (rq.get(sym(":tls-conn")) ?? null);
        const rawFd = tlsConnFd(tlsConn);
        const nonce = sysTimeNs();
        const res = tlsGateRequest(gate, TlsGateClaim(me, epoch, nonce, tlsConn, wire, kaEff), epoch, nonce, ((tmo > 0n) ? tmo : 15000n), rawFd);
        return hrec(new Map<any, any>([
          [sym(":fd"), fd],
          [sym(":keep-alive"), kaEff],
          [sym(":timeout-ms"), tmo],
          [sym(":ok"), al_eq(al_at(res, 0n), sym("ok"))],
          [sym(":no-body"), noBody],
          [sym(":raw"), raw],
          [sym(":tls-gate"), gate],
          [sym(":tls-sid"), epoch],
          [sym(":tls-fd"), rawFd],
          [sym(":tls-starter"), me]
        ]));
      }
    } else {
      const nw = net.acrTcpWriteOpt(fd, wire, tmo);
      const ok = (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
      return hrec(new Map<any, any>([
        [sym(":fd"), fd],
        [sym(":keep-alive"), kaEff],
        [sym(":timeout-ms"), tmo],
        [sym(":ok"), ok],
        [sym(":no-body"), noBody],
        [sym(":raw"), raw]
      ]));
    }
  }

  /**
   * Writes one HTTP/1.1 chunked transfer-encoding frame (raw bytes for an HTTP/1.0 :raw stream) to stream
   * handle st (HTTP or HTTPS), returning t on success.
   */
  /** @caps (!io !actors) */
  export function acrHttpStreamChunk<V>(st0: ReadonlyMap<string, V>, data: string): boolean {
    const st = ((0n === 1n) ? sym("stream") : st0);
    if ((!(al_truthy((st.get(sym(":ok")) ?? null))))) {
      return null;
    } else {
      const n = al_len(data);
      if ((al_truthy((st.get(sym(":no-body")) ?? null)) || (n === 0n))) {
        return true;
      } else {
        const tmo = (st.get(sym(":timeout-ms")) ?? null);
        const frame = (al_truthy((st.get(sym(":raw")) ?? null)) ? data : (intToHex(n) + "\r\n" + data + "\r\n"));
        if (st.has(sym(":tls-gate"))) {
          return tlsGateCall(st, frame, null);
        } else {
          const fd = (st.get(sym(":fd")) ?? null);
          const nw = net.acrTcpWriteOpt(fd, frame, tmo);
          return (al_bool((!(nw === null))) && al_bool((nw === al_len(frame))));
        }
      }
    }
  }

  /**
   * Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the body),
   * returning a streamed completion marker map handlers can return directly; HTTPS final state stays at the gate.
   */
  /** @caps (!io !actors) */
  export function acrHttpStreamEnd<U, V>(st0: ReadonlyMap<string, U>): ReadonlyMap<string, V> {
    const st = ((0n === 1n) ? sym("stream") : st0);
    if ((!(al_truthy((st.get(sym(":ok")) ?? null))))) {
      return hrec(new Map<any, any>([[sym(":streamed"), true], [sym(":keep-alive"), null], [sym(":ok"), null]]));
    } else if (st.has(sym(":tls-gate"))) {
      const ok = tlsGateCall(st, (
        (al_truthy((st.get(sym(":no-body")) ?? null)) || al_truthy((st.get(sym(":raw")) ?? null)))
          ? ""
          : "0\r\n\r\n"
      ), true);
      return hrec(new Map<any, any>([
        [sym(":streamed"), true],
        [sym(":keep-alive"), (al_truthy(ok) ? (st.get(sym(":keep-alive")) ?? null) : null)],
        [sym(":ok"), ok]
      ]));
    } else if ((al_truthy((st.get(sym(":no-body")) ?? null)) || al_truthy((st.get(sym(":raw")) ?? null)))) {
      return hrec(new Map<any, any>([
        [sym(":streamed"), true],
        [sym(":keep-alive"), (st.get(sym(":keep-alive")) ?? null)],
        [sym(":ok"), true]
      ]));
    } else {
      const fd = (st.get(sym(":fd")) ?? null);
      const tmo = (st.get(sym(":timeout-ms")) ?? null);
      const nw = net.acrTcpWriteOpt(fd, "0\r\n\r\n", tmo);
      const ok = (al_bool((!(nw === null))) && al_bool((nw === 5n)));
      return hrec(new Map<any, any>([
        [sym(":streamed"), true],
        [sym(":keep-alive"), (al_truthy(ok) ? (st.get(sym(":keep-alive")) ?? null) : null)],
        [sym(":ok"), ok]
      ]));
    }
  }

  /**
   * Drops Content-Length, Transfer-Encoding and every Connection header variant from handler headers
   * hdrs, so a send-file response emits one canonical Connection value across plain TCP and HTTPS.
   */
  // local
  function stripFramingLoop<K, U>(hdrs: ReadonlyMap<K, U>, keys: readonly K[]): ReadonlyMap<K, U> {
    if ((keys === null)) {
      return hdrs;
    } else {
      const k0 = head(keys);
      const name = httpTrimOws(al_str(k0));
      const n = al_len(name);
      const drop = al_or(
        ((n === 14n) ? httpEqCiSliceP(name, 0n, 14n, "content-length") : null),
        () => al_or(
          ((n === 17n) ? httpEqCiSliceP(name, 0n, 17n, "transfer-encoding") : null),
          () => ((n === 10n) ? httpEqCiSliceP(name, 0n, 10n, "connection") : null)
        )
      );
      return stripFramingLoop((al_truthy(drop) ? mapDel(hdrs, k0) : hdrs), tail(keys));
    }
  }

  /** Copy headers into a canonical (map str str) so HTTPS fallback can attach canonical framing headers. */
  // local
  function copyStrHeaders<K, U>(hdrs: ReadonlyMap<K, U>, keys: readonly K[], acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    if ((keys === null)) {
      return acc;
    } else {
      const k0 = head(keys);
      return copyStrHeaders(hdrs, tail(keys), mapPut(acc, al_str(k0), al_str((hdrs.get(k0) ?? null))));
    }
  }

  /**
   * Serves regular file path as a complete response from inside a handler. Handler Content-Length,
   * Transfer-Encoding and Connection entries are normalized (one canonical Connection: close is emitted
   * if closing), on both transports. Over plain TCP (including HEAD/304) the runtime reopens path
   * non-blocking and validates regular-file mode & size before writing headers + zero-copy body; over
   * HTTPS the fallback catches open/read failures cleanly as 404. A missing, unreadable, or non-regular
   * path (directory, FIFO, socket, device) yields a 404 map; a size beyond the fixnum range yields 500.
   */
  /** @caps (!io !actors !fs-ro !try) */
  export function acrHttpSendFile<K, U, V>(req: ReadonlyMap<string, V>, status: bigint, headers: ReadonlyMap<K, U> | null, path: string): ReadonlyMap<string, V> {
    const rq = ((0n === 1n) ? sym("req") : req);
    const st = sysStat(path);
    const hdrs0 = (mapp(headers) ? headers : new Map());
    const closes = headersClosesConnP(hdrs0);
    const hdrs = stripFramingLoop(hdrs0, mapKeys(hdrs0));
    if (((st === null) || (!((nth(2n, st) & 61440n) === 32768n)))) {
      return acrHttpText(404n, "Not Found");
    } else if ((head(st) > 1152921504606846975n)) {
      return acrHttpText(500n, "Internal Server Error");
    } else if ((rq.has(sym(":tls-conn")) || (!rq.has(sym(":fd"))))) {
      const rd = xaTry(
        ((): string => {
          return readFile(path);
        })
      );
      const hdrsTls = copyStrHeaders(hdrs, mapKeys(hdrs), (al_truthy(closes) ? new Map<any, any>([["connection", "close"]]) : new Map()));
      if ((vecp(rd) && al_eq(al_at(rd, 0n), sym("ok")) && stringp(al_at(rd, 1n)))) {
        return acrHttpResponse(status, hdrsTls, al_at(rd, 1n));
      } else {
        return acrHttpText(404n, "Not Found");
      }
    } else {
      const size = head(st);
      const fd = (rq.get(sym(":fd")) ?? null);
      const bodyless = al_or(statusNoBodyP(status), () => al_equal((rq.get(sym(":method")) ?? null), "HEAD"));
      const ka = (
        (rq.has(sym(":keep-alive")) && (!al_truthy(statusInterimP(status))))
          ? (rq.get(sym(":keep-alive")) ?? null)
          : null
      );
      const tmo = (rq.has(sym(":write-timeout-ms")) ? (rq.get(sym(":write-timeout-ms")) ?? null) : 15000n);
      const kaEff = (al_truthy(ka) ? al_bool((!al_truthy(closes))) : null);
      const ft = formatHeadersTracked(
        hdrs,
        mapKeys(hdrs),
        [formatStatusLine(status)],
        null,
        null,
        null,
        null,
        true,
        true
      );
      const h1 = al_at(ft, 0n);
      const h2 = (al_truthy(statusNoBodyP(status)) ? h1 : cons(("content-length: " + al_str(size) + "\r\n"), h1));
      const h3 = cons((al_truthy(kaEff) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2);
      const wire = bytesConcat(reverse(cons("\r\n", h3)));
      const bodyCnt = (al_truthy(bodyless) ? 0n : size);
      if (((bodyCnt + al_len(wire)) > 1152921504606846975n)) {
        return acrHttpText(500n, "Internal Server Error");
      } else {
        const nw = net.acrNetSendfileStatus(fd, wire, path, 0n, bodyCnt, tmo);
        if (((!(nw === null)) && (nw < 0n))) {
          return acrHttpText(404n, "Not Found");
        } else {
          const ok = (al_bool((!(nw === null))) && al_bool((nw === al_wrap((al_len(wire) + bodyCnt)))));
          return hrec(new Map<any, any>([
            [sym(":streamed"), true],
            [sym(":keep-alive"), (al_truthy(ok) ? kaEff : null)],
            [sym(":ok"), ok]
          ]));
        }
      }
    }
  }

  /** Checks whether route method matches request method ("*" matches any method). */
  // local
  function routeMethodOkP(routeMethod: string, reqMethod: string): boolean {
    return (al_equal(routeMethod, "*") || al_equal(routeMethod, reqMethod));
  }

  /**
   * One dispatch entry: its method ("*" matches any), match path, prefix flag and request handler.
   * The !e parameter publishes the handler's capabilities, so dispatch needs no dynamic call.
   */
  export interface Route<V, W> {
    readonly method: string;
    readonly path: string;
    readonly prefix: boolean;
    readonly handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>);
  }

  /** Builds an exact-path route for acr-http-router-typed ("*" as the method matches every method). */
  /** @caps !e */
  export function acrHttpRoute<V, W>(method: string, path: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)): Route<V, W> {
    return makeRoute(method, path, null, handler);
  }

  /** Builds a prefix route matching every request path that starts with path. */
  /** @caps !e */
  export function acrHttpRoutePrefix<V, W>(method: string, path: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)): Route<V, W> {
    return makeRoute(method, path, true, handler);
  }

  /** The rank lets earlier prefix and wildcard routes retain precedence over an exact hit. */
  export type ExactRoutes = ReadonlyMap<string, ReadonlyMap<string, bigint>>;

  /**
   * Index exact routes once, retaining the first declaration for each method/path pair.
   * Two map levels avoid allocating a composite string at dispatch or conflating keys with spaces.
   */
  // local
  /** @caps !e */
  function indexRoutes<V, W>(routes: readonly Route<V, W>[], rank: bigint, exact: ExactRoutes, dynamic: readonly bigint[]): [ExactRoutes, readonly bigint[]] {
    if ((routes === null)) {
      return cons(exact, reverse(dynamic));
    } else {
      const r = head(routes);
      const method = routeMethod(r);
      const path = routePath(r);
      if ((al_truthy(routePrefix(r)) || al_equal(method, "*"))) {
        return indexRoutes(tail(routes), al_wrap((rank + 1n)), exact, cons(rank, dynamic));
      } else {
        const old = (exact.get(method) ?? null);
        const paths = ((old === null) ? new Map() : old);
        return indexRoutes(tail(routes), al_wrap((rank + 1n)), (paths.has(path) ? exact : mapPut(exact, method, mapPut(paths, path, rank))), dynamic);
      }
    }
  }

  /** Only prefix or wildcard routes declared before an exact match can override it. */
  // local
  /** @caps (!io !actors !e) */
  function routeDispatchLoop<V, W>(routes: readonly Route<V, W>[], dynamic: readonly bigint[], req: ReadonlyMap<string, V>, method: string, path: string, exact: bigint | null): ReadonlyMap<string, W> {
    if (((dynamic === null) || ((!(exact === null)) && (head(dynamic) >= exact)))) {
      if ((exact === null)) {
        return acrHttpText(404n, "Not Found");
      } else {
        return (routeHandler(al_at(routes, exact)))(req);
      }
    } else {
      const r = al_at(routes, head(dynamic));
      if ((al_truthy(routeMethodOkP(routeMethod(r), method)) &&
        al_truthy((al_truthy(routePrefix(r)) ? startsWithP(path, routePath(r)) : al_equal(path, routePath(r)))))) {
        return routeHandler(r)(req);
      } else {
        return routeDispatchLoop(routes, tail(dynamic), req, method, path, exact);
      }
    }
  }

  /** Builds a typed handler with constant-time exact lookup and declaration-order fallback. */
  /** @caps (!io !actors !e) */
  export function acrHttpRouterTyped<V, W>(routes: readonly Route<V, W>[]): ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>) {
    if (((!(routes === null)) && (tail(routes) === null) && (!al_truthy(routePrefix(head(routes)))))) {
      const r = head(routes);
      const method = routeMethod(r);
      const path = routePath(r);
      const action = routeHandler(r);
      const anyMethod = al_equal(method, "*");
      return ((req: ReadonlyMap<string, V>): ReadonlyMap<string, W> => {
        const rq = ((0n === 1n) ? sym("req") : req);
        if (((al_truthy(anyMethod) || al_equal(method, (rq.get(sym(":method")) ?? null))) &&
          al_equal(path, (rq.get(sym(":path")) ?? null)))) {
          return action(req);
        } else {
          return acrHttpText(404n, "Not Found");
        }
      });
    } else {
      const table = indexRoutes(routes, 0n, new Map(), null);
      const exact = table[0];
      const dynamic = table[1];
      const entries: readonly Route<V, W>[] = vec(...routes);
      return ((req: ReadonlyMap<string, V>): ReadonlyMap<string, W> => {
        const rq = ((0n === 1n) ? sym("req") : req);
        const method = (rq.get(sym(":method")) ?? null);
        const path = (rq.get(sym(":path")) ?? null);
        const byPath = (exact.get(method) ?? null);
        const hit = ((byPath === null) ? null : (byPath.get(path) ?? null));
        return routeDispatchLoop(entries, dynamic, req, method, path, hit);
      });
    }
  }

  /**
   * Route table built from a legacy untyped route list: its handlers publish no effects, so the
   * table is instantiated at !dyn and only the legacy adapter below pays for dynamic dispatch.
   */
  export type LegacyRoute<V, W> = Route<V, W>;

  /** Keeps a legacy route's method/path typed: a non-string field can never match a request. */
  // local
  function routeFieldStr<A>(field0: A): string {
    const field = ((0n === 1n) ? sym("field") : field0);
    if (stringp(field)) {
      return field;
    } else {
      return "";
    }
  }

  /**
   * Converts one legacy (method path handler) or ('prefix method path handler) list into a Route,
   * normalizing a trailing-star pattern to a prefix match; nil for a malformed entry.
   */
  // local
  /** @caps !dyn */
  function legacyRoute<R, V, W>(route0: R): LegacyRoute<V, W> | null {
    const route = ((0n === 1n) ? sym("route") : route0);
    if ((!pairp(route))) {
      return null;
    } else if (al_eq(head(route), sym("prefix"))) {
      return makeRoute(routeFieldStr(nth(1n, route)), routeFieldStr(nth(2n, route)), true, nth(3n, route));
    } else {
      const pattern = routeFieldStr(nth(1n, route));
      const n = al_len(pattern);
      if (((n > 0n) && (al_at(pattern, al_wrap((n - 1n))) === 42n))) {
        return makeRoute(
          routeFieldStr(nth(0n, route)),
          al_sub(pattern, 0n, al_wrap((n - 1n))),
          true,
          nth(2n, route)
        );
      } else {
        return makeRoute(routeFieldStr(nth(0n, route)), pattern, null, nth(2n, route));
      }
    }
  }

  /**
   * Builds the typed route table of a legacy route list, preserving declaration order and
   * skipping malformed entries exactly as the untyped dispatcher used to skip them.
   */
  // local
  /** @caps !dyn */
  function legacyRoutes<R, V, W>(routes: readonly R[], acc: readonly LegacyRoute<V, W>[]): readonly LegacyRoute<V, W>[] {
    if ((routes === null)) {
      return reverse(acc);
    } else {
      const rt = legacyRoute(head(routes));
      return legacyRoutes(tail(routes), ((rt === null) ? acc : cons(rt, acc)));
    }
  }

  /**
   * Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
   * Legacy route lists carry untyped handlers, so their effects stay dynamic; acr-http-router-typed
   * takes the same tables statically.
   */
  /** @caps (!io !actors !dyn) */
  export function acrHttpRouter<R, V, W>(routes: readonly R[]): ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>) {
    return acrHttpRouterTyped(legacyRoutes(routes, null));
  }

  /** Invokes the handler on every request, including cache hits, and reports whether to read again. */
  // local
  /** @caps (!io !actors !e) */
  function serveTcpRequest<V, W>(fd: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), req: ReadonlyMap<string, V>, ka: boolean, headP: boolean, wrTmo: bigint): boolean {
    return serveResponse(fd, ((0n === 1n) ? sym("resp") : handler(req)), ka, headP, wrTmo);
  }

  /**
   * Writes one handler response and reports whether to read again.
   * An informational response ends the connection: it cannot be followed by another final response.
   */
  // local
  /** @caps !io */
  function serveResponse<W>(fd: bigint, resp0: ReadonlyMap<string, W>, ka: boolean, headP: boolean, wrTmo: bigint): boolean {
    const resp = ((0n === 1n) ? sym("resp") : resp0);
    if ((!mapp(resp))) {
      writeHttpResponse(fd, acrHttpText(500n, "Invalid Handler Response"), null, wrTmo, null);
      return null;
    } else if (al_truthy((resp.get(sym(":streamed")) ?? null))) {
      if ((al_truthy(ka) && al_truthy((resp.get(sym(":keep-alive")) ?? null)))) {
        return true;
      } else {
        return null;
      }
    } else {
      const status = (resp.get(sym(":status")) ?? null);
      const line = (al_eq(status, 200n) ? "HTTP/1.1 200 OK\r\n" : (al_eq(status, 404n) ? "HTTP/1.1 404 Not Found\r\n" : null));
      const hdrs = (resp.get(sym(":headers")) ?? null);
      const typeLine = (
        ((!(line === null)) && mapp(hdrs) && (al_len(hdrs) === 1n))
          ? canonicalContentTypeLine((hdrs.get("content-type") ?? null))
          : null
      );
      if (((!(typeLine === null)) && (!(line === null)))) {
        const body0 = (resp.get(sym(":body")) ?? null);
        const body = (stringp(body0) ? body0 : "");
        const conn = (al_truthy(ka) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
        const wire = formatSimpleResponse(line, typeLine, conn, (al_truthy(headP) ? "" : body), al_len(body), null);
        return (al_truthy(writeHttpWire(fd, wire, wrTmo)) ? ka : null);
      } else {
        const keep = (
          al_truthy(ka)
            ? (al_bool((!al_truthy(statusInterimP(status)))) && al_bool((!al_truthy(respClosesConnP(resp)))))
            : null
        );
        return (al_truthy(writeHttpResponse(fd, resp, keep, wrTmo, headP)) ? keep : null);
      }
    }
  }

  /**
   * Last canonical keep-alive response of a repeated request: #(status body content-type wire), where body and
   * content-type are the exact string objects the handler returned and wire their framed bytes ("" = none).
   */
  export type WireCache = [bigint, string, string, string];

  /** Placeholder cache that never matches: an empty wire marks it unused. */
  // local
  function emptyWireCache(): WireCache {
    return [0n, "", "", ""];
  }

  /**
   * Runs the handler for a repeated keep-alive request (every request still reaches it) and writes the response.
   * A response with the identical status, body string and content-type objects as the cached one reuses its wire
   * bytes: strings are immutable, so the framing is byte-identical. Returns the next cache, or nil to stop.
   */
  // local
  /** @caps (!io !actors !e) */
  function serveRepeatRequest<V, W>(fd: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), req: ReadonlyMap<string, V>, headP: boolean, wrTmo: bigint, cache: WireCache): WireCache | null {
    const resp = ((0n === 1n) ? sym("resp") : handler(req));
    if (((!mapp(resp)) || al_truthy((resp.get(sym(":streamed")) ?? null)))) {
      if (al_truthy(serveResponse(fd, resp, true, headP, wrTmo))) {
        return cache;
      } else {
        return null;
      }
    } else {
      const status = (resp.get(sym(":status")) ?? null);
      const hdrs = (resp.get(sym(":headers")) ?? null);
      const body0 = (resp.get(sym(":body")) ?? null);
      const ct = ((mapp(hdrs) && (al_len(hdrs) === 1n)) ? (hdrs.get("content-type") ?? null) : null);
      if (((al_len(al_at(cache, 3n)) > 0n) &&
        al_eq(status, al_at(cache, 0n)) &&
        al_eq(body0, al_at(cache, 1n)) &&
        al_eq(ct, al_at(cache, 2n)))) {
        if (al_truthy(writeHttpWire(fd, al_at(cache, 3n), wrTmo))) {
          return cache;
        } else {
          return null;
        }
      } else {
        const line = (al_eq(status, 200n) ? "HTTP/1.1 200 OK\r\n" : (al_eq(status, 404n) ? "HTTP/1.1 404 Not Found\r\n" : null));
        const typeLine = (((!(line === null)) && (!(ct === null))) ? canonicalContentTypeLine(ct) : null);
        if (((!(line === null)) && (!(typeLine === null)) && stringp(body0) && stringp(ct))) {
          const wire = formatSimpleResponse(line, typeLine, "connection: keep-alive\r\n\r\n", (al_truthy(headP) ? "" : body0), al_len(body0), null);
          if (al_truthy(writeHttpWire(fd, wire, wrTmo))) {
            return [(al_eq(status, 200n) ? 200n : 404n), body0, ct, wire];
          } else {
            return null;
          }
        } else if (al_truthy(serveResponse(fd, resp, true, headP, wrTmo))) {
          return cache;
        } else {
          return null;
        }
      }
    }
  }

  /**
   * Byte-identical, standalone GET/HEAD heads need no reparsing. On a miss the entire read falls
   * back to the cursor loop, including pipelined requests and partial headers, without discarding bytes.
   */
  // local
  /** @caps (!io !actors !e) */
  function connServeRepeated<V, W>(fd: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, remReqs: bigint, wire: string, req: ReadonlyMap<string, V>, headP: boolean, want: bigint, rdTmo: bigint, wrTmo: bigint, cache: WireCache): string {
    const chunk = net.acrTcpReadOpt(fd, want, rdTmo);
    if ((chunk === null)) {
      return sym("timeout");
    } else if ((al_len(chunk) === 0n)) {
      return sym("eof");
    } else if (((remReqs > 1n) && al_equal(chunk, wire))) {
      const next = serveRepeatRequest(fd, handler, req, headP, wrTmo, cache);
      if ((next === null)) {
        return sym("done");
      } else {
        return connServeRepeated(fd, handler, cfg, al_wrap((remReqs - 1n)), wire, req, headP, want, rdTmo, wrTmo, next);
      }
    } else {
      return connServeLoop(fd, chunk, 0n, handler, cfg, remReqs);
    }
  }

  /** Serves sequential requests, retaining an unread pipeline suffix via its cursor. */
  // local
  /** @caps (!io !actors !e) */
  function connServeLoop<V, W>(fd: bigint, buf: string, start: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, remReqs: bigint): string {
    if ((remReqs <= 0n)) {
      return sym("max-requests");
    } else {
      const rr = readHttpRequest(fd, buf, start, cfg);
      const req0 = al_at(rr, 2n);
      if (((!(al_eq(al_at(rr, 0n), sym("ok")))) || (req0 === null))) {
        const tag = al_at(rr, 0n);
        const wrTmo = (cfg.get(sym(":write-timeout-ms")) ?? null);
        if (al_eq(tag, sym("too-large"))) {
          writeHttpResponse(fd, acrHttpText(431n, "Request Header Fields Too Large"), null, wrTmo, null);
        } else if (al_eq(tag, sym("body-too-large"))) {
          writeHttpResponse(fd, acrHttpText(413n, "Content Too Large"), null, wrTmo, null);
        } else if (al_eq(tag, sym("bad-request"))) {
          writeHttpResponse(fd, acrHttpText(400n, "Bad Request"), null, wrTmo, null);
        } else {
          null;
        }
        return tag;
      } else {
        const req1 = ((0n === 1n) ? sym("req") : req0);
        const nextBuf = al_at(rr, 3n);
        const nextStart = al_at(rr, 4n);
        const reqKa = (req1.get(sym(":keep-alive")) ?? null);
        const ka = (al_truthy(reqKa) ? al_bool((remReqs > 1n)) : null);
        const req = (al_eq(reqKa, ka) ? req1 : mapPut(req1, sym(":keep-alive"), ka));
        const wrTmo = (cfg.get(sym(":write-timeout-ms")) ?? null);
        const headP = al_equal((req.get(sym(":method")) ?? null), "HEAD");
        if ((!(al_truthy(serveTcpRequest(fd, handler, req, ka, headP, wrTmo))))) {
          return sym("done");
        } else if (al_truthy(al_at(rr, 5n))) {
          const lim = al_wrap(((cfg.get(sym(":max-header-bytes")) ?? null) + 4n));
          return connServeRepeated(fd, handler, cfg, al_wrap((remReqs - 1n)), nextBuf, req, headP, ((lim < 4096n) ? lim : 4096n), (cfg.get(sym(":read-timeout-ms")) ?? null), wrTmo, emptyWireCache());
        } else {
          return connServeLoop(fd, nextBuf, nextStart, handler, cfg, al_wrap((remReqs - 1n)));
        }
      }
    }
  }

  /**
   * RFC 9112 9.6: closing a socket that still holds unread input makes the kernel reset the connection, which drops
   * response bytes still queued for the client. Wait up to first-ms for input (0 only takes what is pending); once
   * some arrives, discard input until the client closes or goes quiet for 100 ms (1 s at most) so the caller's close
   * is graceful. Returns nil only when that budget ran out.
   */
  // local
  /** @caps !io */
  function lingerDrain(fd: bigint, firstMs: bigint): boolean {
    const first = net.acrTcpReadOpt(fd, 65536n, firstMs);
    if (((first === null) || (al_len(first) === 0n))) {
      return true;
    } else {
      return lingerDrainLoop(fd, al_wrap((sysTimeNs() + 1000000000n)));
    }
  }

  /** Discard input in 64 KiB reads until EOF, an error, a 100 ms lull or deadline-ns. */
  // local
  /** @caps !io */
  function lingerDrainLoop(fd: bigint, deadlineNs: bigint): boolean {
    const leftMs = al_wrap(al_div(al_wrap((deadlineNs - sysTimeNs())), 1000000n));
    if ((leftMs <= 0n)) {
      return null;
    } else {
      const chunk = net.acrTcpReadOpt(fd, 65536n, ((leftMs < 100n) ? leftMs : 100n));
      if (((chunk === null) || (al_len(chunk) === 0n))) {
        return true;
      } else {
        return lingerDrainLoop(fd, deadlineNs);
      }
    }
  }

  /**
   * Per-connection green actor: serves requests, closes fd cleanly (draining pipelined input the server will not
   * answer unless the client already closed), and notifies reaper before exiting.
   */
  // local
  /** @caps (!io !actors !e) */
  function connActor<V, W>(fd: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaper: Pid<HttpReaperMsg>): string {
    {
      const tag = connServeLoop(fd, "", 0n, handler, cfg, (cfg.get(sym(":max-keep-alive-requests")) ?? null));
      if ((al_eq(tag, sym("eof")) || al_eq(tag, sym("eof-partial")))) {
        null;
      } else {
        lingerDrain(fd, 0n);
      }
    }
    net.acrTcpClose(fd);
    send(reaper, cons(sym("closed"), cons(self(), null)));
    return sym("ok");
  }

  /** Close every active connection socket (when fd >= 0) and forcefully kill its actor during server shutdown. */
  // local
  /** @caps (!io !actors) */
  function reaperKillAll<M>(active: ReadonlyMap<Pid<M>, bigint>, pids: readonly Pid<M>[]): boolean {
    if ((pids === null)) {
      return true;
    } else {
      const cpid = head(pids);
      const cfd = (active.get(cpid) ?? null);
      if ((cfd >= 0n)) {
        net.acrTcpClose(cfd);
      }
      sup.exitActor(cpid, sym("kill"));
      return reaperKillAll(active, tail(pids));
    }
  }

  /** Wait for 'down from every killed plain-HTTP connection actor (or deadline), closing any late accepted sockets. */
  // local
  /** @caps (!io !actors) */
  function reaperAwaitDowns(active: ReadonlyMap<Pid<HttpConnMsg>, bigint>, deadlineNs: bigint): boolean {
    if ((al_len(active) === 0n)) {
      return true;
    } else {
      const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
      if ((remMs <= 0n)) {
        return null;
      } else {
        const got = recvTimeout(remMs);
        if ((got === null)) {
          return null;
        } else {
          const msg = tail(got);
          if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
            const cpid = nth(1n, msg);
            return reaperAwaitDowns(((al_truthy(pidp(cpid)) && active.has(cpid)) ? mapDel(active, cpid) : active), deadlineNs);
          } else if ((numberp(msg) && (!f64p(msg)))) {
            net.acrTcpClose(msg);
            return reaperAwaitDowns(active, deadlineNs);
          } else if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
            net.acrTcpClose(nth(1n, msg));
            return reaperAwaitDowns(active, deadlineNs);
          } else {
            return reaperAwaitDowns(active, deadlineNs);
          }
        }
      }
    }
  }

  /**
   * Ends a reaper drain: in their original order, every request set aside while draining is re-queued, except
   * that a concurrent stop's own drain request is answered at once (this drain has just covered it).
   */
  // local
  /** @caps !actors */
  function reaperDrainFinish<H>(held: readonly H[]): boolean {
    if ((held === null)) {
      return true;
    } else {
      const msg = ((0n === 1n) ? sym("held") : head(held));
      if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
        send(nth(2n, msg), [sym("reaper-drained"), self()]);
      } else {
        send(self(), msg);
      }
      return reaperDrainFinish(tail(held));
    }
  }

  /**
   * Stop-time drain of a plain or HTTPS reaper (acr-http-stop): until pending distinct acceptors have reported
   * 'drained (each after handing over its last accepted fd; acked lists them, so a repeated report never counts
   * twice) or deadline-ns passes, every accepted socket still arriving is closed instead of served, and connection
   * exits are tracked as usual. Other requests are set aside for reaper-drain-finish.
   * Returns the updated active map.
   */
  // local
  /** @caps (!io !actors) */
  function reaperDrain<M, A, H>(active: ReadonlyMap<Pid<M>, bigint>, pending: bigint, acked: readonly A[], deadlineNs: bigint, held: readonly H[]): ReadonlyMap<Pid<M>, bigint> {
    const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
    if (((pending <= 0n) || (remMs <= 0n))) {
      reaperDrainFinish(reverse(held));
      return active;
    } else {
      const got = recvTimeout(remMs);
      if ((got === null)) {
        reaperDrainFinish(reverse(held));
        return active;
      } else {
        const msg = tail(got);
        if ((numberp(msg) && (!f64p(msg)))) {
          net.acrTcpClose(msg);
          return reaperDrain(active, pending, acked, deadlineNs, held);
        } else if ((pairp(msg) && (al_eq(head(msg), sym("accept")) || al_eq(head(msg), sym("accept-fd"))))) {
          net.acrTcpClose(nth(1n, msg));
          return reaperDrain(active, pending, acked, deadlineNs, held);
        } else if ((pairp(msg) && al_eq(head(msg), sym("drained")))) {
          const from = nth(1n, msg);
          if (al_truthy(member(from, acked))) {
            return reaperDrain(active, pending, acked, deadlineNs, held);
          } else {
            return reaperDrain(active, al_wrap((pending - 1n)), cons(from, acked), deadlineNs, held);
          }
        } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
          const cpid = nth(1n, msg);
          return reaperDrain((active.has(cpid) ? mapDel(active, cpid) : active), pending, acked, deadlineNs, held);
        } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
          const cpid = nth(1n, msg);
          if (active.has(cpid)) {
            const cfd = (active.get(cpid) ?? null);
            if (((!(al_eq(nth(2n, msg), sym("normal")))) && (cfd >= 0n))) {
              net.acrTcpClose(cfd);
            }
            return reaperDrain(mapDel(active, cpid), pending, acked, deadlineNs, held);
          } else {
            return reaperDrain(active, pending, acked, deadlineNs, held);
          }
        } else {
          return reaperDrain(active, pending, acked, deadlineNs, cons(msg, held));
        }
      }
    }
  }

  /**
   * Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
   * and immediately closes any client fd whose connection actor crashed before normal cleanup.
   */
  // local
  /** @caps (!io !actors !e) */
  function connReaperLoop<V, W>(handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaperSelf: Pid<HttpReaperMsg>, active: ReadonlyMap<Pid<HttpConnMsg>, bigint>): string {
    const msg = recv();
    if ((numberp(msg) && (!f64p(msg)))) {
      const cfd = msg;
      const cpid = spawn(
        (() => {
          return connActor(cfd, handler, cfg, reaperSelf);
        }),
        null
      );
      monitor(cpid);
      return connReaperLoop(handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
    } else if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
      const cfd = nth(1n, msg);
      const cpid = spawn(
        (() => {
          return connActor(cfd, handler, cfg, reaperSelf);
        }),
        null
      );
      monitor(cpid);
      return connReaperLoop(handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
    } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
      const cpid = nth(1n, msg);
      const nextActive = (active.has(cpid) ? mapDel(active, cpid) : active);
      return connReaperLoop(handler, cfg, reaperSelf, nextActive);
    } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const cpid = nth(1n, msg);
      const reason = nth(2n, msg);
      if (active.has(cpid)) {
        if ((!(al_eq(reason, sym("normal"))))) {
          net.acrTcpClose((active.get(cpid) ?? null));
        }
        return connReaperLoop(handler, cfg, reaperSelf, mapDel(active, cpid));
      } else {
        return connReaperLoop(handler, cfg, reaperSelf, active);
      }
    } else if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
      const nextActive = reaperDrain(active, nth(1n, msg), null, (sysTimeNs() + 3000000000n), null);
      send(nth(2n, msg), [sym("reaper-drained"), reaperSelf]);
      return connReaperLoop(handler, cfg, reaperSelf, nextActive);
    } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
      reaperKillAll(active, mapKeys(active));
      reaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
      send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
      return sym("stopped");
    } else {
      return connReaperLoop(handler, cfg, reaperSelf, active);
    }
  }

  /**
   * True once listener handle lfd has been closed (acr-http-stop closes every listener before its acceptors drain).
   * A zero-byte read only borrows the handle, never touching the socket: "" while it is open, nil once closed.
   */
  // local
  /** @caps !io */
  function listenerClosedP(lfd: bigint): boolean {
    return al_bool((net.acrTcpReadOpt(lfd, 0n, 0n) === null));
  }

  /** A drained acceptor holds no socket and only waits for the supervisor to terminate it. */
  // local
  /** @caps !actors */
  function acceptorPark(): string {
    const _m = recv();
    return acceptorPark();
  }

  /**
   * Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. It drains on its own
   * once its listener is closed: every fd it accepted has then been handed over, so it reports (drained self) to
   * the reaper behind its last fd and parks, and the supervisor's stop never kills it while it holds a socket.
   */
  // local
  /** @caps (!io !actors) */
  function acceptLoopActor(lfd: bigint, reaper: Pid<HttpReaperMsg>, pollMs: bigint): string {
    const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
    if ((!(cfd === null))) {
      send(reaper, cfd);
      return acceptLoopActor(lfd, reaper, pollMs);
    } else if (al_truthy(listenerClosedP(lfd))) {
      send(reaper, cons(sym("drained"), cons(self(), null)));
      return acceptorPark();
    } else {
      return acceptLoopActor(lfd, reaper, pollMs);
    }
  }

  /** Closes every listener acquired by this server, including partial groups on bind failure. */
  // local
  /** @caps !io */
  function closeHttpListeners(listeners: readonly bigint[]): boolean {
    if ((listeners === null)) {
      return true;
    } else {
      net.acrTcpClose(head(listeners));
      return closeHttpListeners(tail(listeners));
    }
  }

  /** Binds the rest of a reuseport group to the first socket's address and actual port. */
  // local
  /** @caps !io */
  function bindHttpListeners(port: bigint, remaining: bigint, listeners: readonly bigint[]): readonly bigint[] {
    if ((remaining <= 0n)) {
      return reverse(listeners);
    } else {
      const lp = net.acrTcpListenReuseportOpt(port);
      if ((lp === null)) {
        closeHttpListeners(listeners);
        return null;
      } else {
        return bindHttpListeners(port, al_wrap((remaining - 1n)), cons(head(lp), listeners));
      }
    }
  }

  /** Repeats a shared listener for concurrent accept actors without binding the port again. */
  // local
  function httpSharedListeners(fd: bigint, n: bigint): readonly bigint[] {
    if ((n <= 0n)) {
      return null;
    } else {
      return cons(fd, httpSharedListeners(fd, al_wrap((n - 1n))));
    }
  }

  /**
   * Builds supervisor specs for all listeners so shutdown covers the entire group; each listener child gets a
   * distinct id (http-listener-<i>) because the supervisor rejects duplicate child ids.
   * Each spec carries the listener's accept-actor thunk, so the supervisor starts it statically.
   */
  // local
  /** @caps (!io !actors !e) @ensures al_truthy(sup.childspec(sym, sym, Bange)) */
  function httpListenerSpecs(listeners: readonly bigint[], reaper: Pid<HttpReaperMsg>, pollMs: bigint, idx: bigint): readonly unknown[] {
    if ((listeners === null)) {
      return null;
    } else {
      return cons(
        sup.acrChildSpec(
          stringToSymbol(("http-listener-" + al_str(idx))),
          (() => {
            return acceptLoopActor(head(listeners), reaper, pollMs);
          })
        ),
        httpListenerSpecs(tail(listeners), reaper, pollMs, al_wrap((idx + 1n)))
      );
    }
  }

  /** Acquires all listeners before starting actors, returning nil if any bind fails. */
  // local
  /** @caps (!io !actors !e) */
  function httpStartImpl<U, V, W, X>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), opts: ReadonlyMap<string, U> | null, n: bigint, reuseport: boolean): ReadonlyMap<string, X> | null {
    const lp = (al_truthy(reuseport) ? net.acrTcpListenReuseportOpt(port) : net.acrTcpListenOpt(port));
    if ((lp === null)) {
      return null;
    } else {
      const lfd = head(lp);
      const boundPort = tail(lp);
      const listeners = (
        al_truthy(reuseport)
          ? bindHttpListeners(((port < 0n) ? al_wrap((0n - boundPort)) : boundPort), al_wrap((n - 1n)), [lfd])
          : [lfd]
      );
      const acceptListeners = (al_truthy(reuseport) ? listeners : httpSharedListeners(lfd, n));
      if ((listeners === null)) {
        return null;
      } else {
        const cfg = new Map<any, any>([
          [sym(":read-timeout-ms"), optI64(opts, sym(":read-timeout-ms"), 15000n)],
          [sym(":write-timeout-ms"), optI64(opts, sym(":write-timeout-ms"), 15000n)],
          [sym(":max-header-bytes"), optI64(opts, sym(":max-header-bytes"), 65536n)],
          [sym(":max-body-bytes"), optI64(opts, sym(":max-body-bytes"), 16777216n)],
          [sym(":max-keep-alive-requests"), optI64(opts, sym(":max-keep-alive-requests"), 1000n)]
        ]);
        const pollMs = optI64(opts, sym(":accept-poll-ms"), 200n);
        const reaper = spawn(
          (() => {
            return connReaperLoop(handler, cfg, self(), new Map());
          }),
          null
        );
        const specs = httpListenerSpecs(acceptListeners, reaper, pollMs, 0n);
        const supPid = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
        const handle = hrec(new Map<any, any>([
          [sym(":lfd"), lfd],
          [sym(":listeners"), listeners],
          [sym(":port"), boundPort],
          [sym(":sup"), supPid],
          [sym(":reaper"), reaper],
          [sym(":acceptors"), al_len(acceptListeners)]
        ]));
        const __xar_msg = recvTimeout(5000n); // recv-match
        if (__xar_msg === null) {
          acrHttpStop(handle);
          return null;
        } else {
          const __xar_m = __xar_msg[1];
          if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-ready")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            if (al_equal(p, supPid)) {
              return handle;
            }
          }
          return null;
        }
      }
    }
  }

  /**
   * Starts an exclusive HTTP server with concurrent acceptors sharing one listener by default.
   * :reuseport t explicitly permits kernel port sharing; :acceptors sets the count (1..16).
   */
  /** @caps (!io !actors !e) */
  export function acrHttpStart<U, V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), opts: ReadonlyMap<string, U> | null): R {
    const n = optI64(opts, sym(":acceptors"), ((port < 0n) ? 1n : 4n));
    const reuseport = (
      mapp(opts) &&
      (
        al_bool(opts.has(sym(":reuseport"))) &&
        al_bool((!((opts.get(sym(":reuseport")) ?? null) === null)))
      )
    );
    const srv = (
      (0n === 1n)
        ? sym("server")
        : httpStartImpl(port, handler, opts, ((n < 1n) ? 1n : ((n > 16n) ? 16n : n)), reuseport)
    );
    return srv;
  }

  /** Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map. */
  /** @caps (!io !actors !e) */
  export function acrHttpListen<V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)): R {
    return acrHttpStart(port, handler, new Map());
  }

  /** Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options. */
  /** @caps (!io !actors !e) */
  export function acrHttpServe<V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)): R {
    return acrHttpStart(port, handler, new Map());
  }

  /** Returns the bound TCP port number of a running HTTP server handle. */
  export function acrHttpPort<V>(handle: ReadonlyMap<string, V>): bigint {
    const h = ((0n === 1n) ? sym("handle") : handle);
    return (h.get(sym(":port")) ?? null);
  }

  /**
   * Drains the acceptors, then requests supervisor/reaper shutdown, returning t after bounded acknowledgement waits.
   * Every accepted socket reaches the reaper (which closes the late ones) before any acceptor is killed: the reaper
   * learns how many 'drained reports to await before the listeners close, closing them wakes acceptors parked in
   * accept and makes each drain (accept-loop-actor), and the supervisor's kill follows the reaper's acknowledgement.
   */
  /** @caps (!io !actors) */
  export function acrHttpStop<V>(handle0: ReadonlyMap<string, V>): boolean {
    const handle = ((0n === 1n) ? sym("handle") : handle0);
    const supPid = (handle.get(sym(":sup")) ?? null);
    const lfd = (handle.get(sym(":lfd")) ?? null);
    const reaper = (handle.get(sym(":reaper")) ?? null);
    const me = self();
    send(
      reaper,
      [sym("drain"), (handle.has(sym(":acceptors")) ? (handle.get(sym(":acceptors")) ?? null) : 1n), me]
    );
    if (handle.has(sym(":listeners"))) {
      closeHttpListeners((handle.get(sym(":listeners")) ?? null));
    } else {
      net.acrTcpClose(lfd);
    }
    {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        null;
      } else {
        const __xar_m = __xar_msg[1];
        if (((isPair(__xar_m) && (head(__xar_m) === sym("reaper-drained")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null))) &&
          ((p) => al_equal(p, reaper))(head(tail(__xar_m))))) {
          const p = head(tail(__xar_m));
          true;
        }
      }
    }
    send(supPid, [sym("stop"), me]);
    const acceptorsStopped = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, supPid)) {
            return true;
          }
        }
        return null;
      }
    })();
    send(reaper, [sym("stop"), me]);
    const reaperStopped = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("reaper-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, reaper)) {
            return true;
          }
        }
        return null;
      }
    })();
    return true;
  }

  /**
   * Serves sequential keep-alive requests over one TLS 1.3 connection, closing each request's epoch at the
   * connection's TLS gate (spawned with the first request) before writing: its own state only on 'free, the
   * gate's final state on 'done, nothing otherwise. Returns the TLSConnection for close_notify, or nil.
   */
  // local
  /** @caps (!io !actors !e) */
  function httpsConnServeLoop<V, W>(conn: tls.Tlsconnection, buf: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, remReqs: bigint, gate0: Pid<TlsGateCmd> | null, epoch: bigint): tls.Tlsconnection | null {
    if ((remReqs <= 0n)) {
      return conn;
    } else {
      const rr = tlsReadHttpRequest(conn, buf, cfg);
      const req0 = al_at(rr, 2n);
      const c1 = al_at(rr, 4n);
      if (((!(al_eq(al_at(rr, 0n), sym("ok")))) || (req0 === null))) {
        const tag = al_at(rr, 0n);
        if (al_eq(tag, sym("too-large"))) {
          return tlsWriteHttpResponse(c1, acrHttpText(431n, "Request Header Fields Too Large"), null, null);
        } else if (al_eq(tag, sym("body-too-large"))) {
          return tlsWriteHttpResponse(c1, acrHttpText(413n, "Content Too Large"), null, null);
        } else if (al_eq(tag, sym("bad-request"))) {
          return tlsWriteHttpResponse(c1, acrHttpText(400n, "Bad Request"), null, null);
        } else {
          return c1;
        }
      } else {
        const me: Pid<TlsGateAns> = self();
        const gate = ((gate0 === null) ? tlsGateSpawn(me) : gate0);
        const req1 = ((0n === 1n) ? sym("req") : req0);
        const nextBuf = al_at(rr, 3n);
        const ka = (al_truthy((req1.get(sym(":keep-alive")) ?? null)) ? al_bool((remReqs > 1n)) : null);
        const req2 = (
          al_eq((req1.get(sym(":keep-alive")) ?? null), ka)
            ? req1
            : mapPut(req1, sym(":keep-alive"), ka)
        );
        const req = mapPut(mapPut(mapPut(req2, sym(":tls-owner"), me), sym(":tls-gate"), gate), sym(":tls-epoch"), epoch);
        const headP = al_equal((req.get(sym(":method")) ?? null), "HEAD");
        const resp = ((0n === 1n) ? sym("resp") : handler(req));
        const tmo = (cfg.get(sym(":write-timeout-ms")) ?? null);
        const nonce = sysTimeNs();
        const closed = tlsGateRequest(gate, TlsGateClose(me, epoch, nonce), epoch, nonce, ((tmo > 0n) ? tmo : 15000n), tlsConnFd(c1));
        const outcome = al_at(closed, 0n);
        if (al_eq(outcome, sym("done"))) {
          const cf = al_at(closed, 1n);
          if ((cf === null)) {
            return null;
          } else if ((al_truthy(ka) &&
            al_truthy(al_at(closed, 2n)) &&
            mapp(resp) &&
            al_truthy((resp.get(sym(":streamed")) ?? null)) &&
            al_truthy((resp.get(sym(":keep-alive")) ?? null)))) {
            return httpsConnServeLoop(cf, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), gate, al_wrap((epoch + 1n)));
          } else {
            return cf;
          }
        } else if ((!(al_eq(outcome, sym("free"))))) {
          return null;
        } else if ((mapp(resp) && al_truthy((resp.get(sym(":streamed")) ?? null)))) {
          return null;
        } else if (mapp(resp)) {
          const ka2 = (
            al_truthy(ka)
              ? (
                al_bool((!(al_truthy(statusInterimP((resp.get(sym(":status")) ?? null)))))) &&
                al_bool((!al_truthy(respClosesConnP(resp))))
              )
              : null
          );
          const c2 = tlsWriteHttpResponse(c1, resp, ka2, headP);
          if ((c2 === null)) {
            return null;
          } else if (al_truthy(ka2)) {
            return httpsConnServeLoop(c2, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), gate, al_wrap((epoch + 1n)));
          } else {
            return c2;
          }
        } else {
          return tlsWriteHttpResponse(c1, acrHttpText(500n, "Invalid Handler Response"), null, null);
        }
      }
    }
  }

  /**
   * Per-connection green actor for HTTPS: runs the TLS 1.3 handshake on the raw socket the reaper
   * already tracks (so one slow or idle client blocks only itself, never the accept loop), then serves
   * keep-alive requests, sends close_notify, lingers over unanswered input, closes, and notifies the reaper.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsConnActor<V, W>(cfd: bigint, tcfg: tls.Tlsservercfg | null, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaper: Pid<HttpsReaperMsg>): string {
    const conn = (
      (tcfg === null)
        ? null
        : tls.acrTlsAcceptFdOpts(cfd, tcfg, (cfg.get(sym(":handshake-timeout-ms")) ?? null))
    );
    if ((conn === null)) {
      net.acrTcpClose(cfd);
      send(reaper, cons(sym("closed"), cons(self(), null)));
      return sym("bad-handshake");
    } else {
      const finalConn = httpsConnServeLoop(conn, "", handler, cfg, (cfg.get(sym(":max-keep-alive-requests")) ?? null), null, 1n);
      if ((!(finalConn === null))) {
        tls.acrTlsCloseNotify(finalConn);
        lingerDrain(cfd, 20n);
      }
      net.acrTcpClose(cfd);
      send(reaper, cons(sym("closed"), cons(self(), null)));
      return sym("ok");
    }
  }

  /** Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets. */
  // local
  /** @caps (!io !actors) */
  function httpsReaperAwaitDowns(active: ReadonlyMap<Pid<HttpConnMsg>, bigint>, deadlineNs: bigint): boolean {
    if ((al_len(active) === 0n)) {
      return true;
    } else {
      const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
      if ((remMs <= 0n)) {
        return null;
      } else {
        const got = recvTimeout(remMs);
        if ((got === null)) {
          return null;
        } else {
          const msg = tail(got);
          if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
            const cpid = nth(1n, msg);
            return httpsReaperAwaitDowns(((al_truthy(pidp(cpid)) && active.has(cpid)) ? mapDel(active, cpid) : active), deadlineNs);
          } else if ((pairp(msg) && al_eq(head(msg), sym("accept-fd")))) {
            net.acrTcpClose(nth(1n, msg));
            return httpsReaperAwaitDowns(active, deadlineNs);
          } else {
            return httpsReaperAwaitDowns(active, deadlineNs);
          }
        }
      }
    }
  }

  /**
   * Connection spawner & crash-cleanup reaper for HTTPS connections. Tracks only raw TCP fds (never TLS seq state),
   * so cleanup cannot reuse an AEAD nonce; each TLS gate monitors its connection actor and ends with it.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsReaperLoop<V, W>(tcfg: tls.Tlsservercfg | null, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaperSelf: Pid<HttpsReaperMsg>, active: ReadonlyMap<Pid<HttpConnMsg>, bigint>): string {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("accept-fd")))) {
      const cfd = nth(1n, msg);
      const cpid = spawn(
        (() => {
          return httpsConnActor(cfd, tcfg, handler, cfg, reaperSelf);
        }),
        null
      );
      monitor(cpid);
      return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
    } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
      const cpid = nth(1n, msg);
      const nextActive = (active.has(cpid) ? mapDel(active, cpid) : active);
      return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, nextActive);
    } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const cpid = nth(1n, msg);
      const reason = nth(2n, msg);
      if (active.has(cpid)) {
        if ((!(al_eq(reason, sym("normal"))))) {
          net.acrTcpClose((active.get(cpid) ?? null));
        }
        return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, mapDel(active, cpid));
      } else {
        return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, active);
      }
    } else if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
      const nextActive = reaperDrain(active, nth(1n, msg), null, (sysTimeNs() + 3000000000n), null);
      send(nth(2n, msg), [sym("reaper-drained"), reaperSelf]);
      return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, nextActive);
    } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
      reaperKillAll(active, mapKeys(active));
      httpsReaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
      send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
      return sym("stopped");
    } else {
      return httpsReaperLoop(tcfg, handler, cfg, reaperSelf, active);
    }
  }

  /**
   * Supervised TCP accept loop handing each accepted socket to the HTTPS reaper. Only the raw accept
   * happens here: the TLS handshake runs in the per-connection actor, so an idle or stalled client
   * cannot hold up every other connection for the handshake timeout. Drains like accept-loop-actor.
   */
  // local
  /** @caps (!io !actors) */
  function httpsAcceptLoopActor(lfd: bigint, reaper: Pid<HttpsReaperMsg>, pollMs: bigint): string {
    const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
    if ((!(cfd === null))) {
      send(reaper, cons(sym("accept-fd"), cons(cfd, null)));
      return httpsAcceptLoopActor(lfd, reaper, pollMs);
    } else if (al_truthy(listenerClosedP(lfd))) {
      send(reaper, cons(sym("drained"), cons(self(), null)));
      return acceptorPark();
    } else {
      return httpsAcceptLoopActor(lfd, reaper, pollMs);
    }
  }

  /** Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsStartImpl<U, V, W, X>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), certDer: string, privSeed: string, opts: ReadonlyMap<string, U> | null): ReadonlyMap<string, X> | null {
    const lp = net.acrTcpListenOpt(port);
    if ((lp === null)) {
      return null;
    } else {
      const lfd = head(lp);
      const boundPort = tail(lp);
      const rdTmo = optI64(opts, sym(":read-timeout-ms"), 15000n);
      const cfg = new Map<any, any>([
        [sym(":read-timeout-ms"), rdTmo],
        [sym(":write-timeout-ms"), optI64(opts, sym(":write-timeout-ms"), 15000n)],
        [sym(":max-header-bytes"), optI64(opts, sym(":max-header-bytes"), 65536n)],
        [sym(":max-body-bytes"), optI64(opts, sym(":max-body-bytes"), 16777216n)],
        [sym(":max-keep-alive-requests"), optI64(opts, sym(":max-keep-alive-requests"), 1000n)],
        [sym(":handshake-timeout-ms"), optI64(opts, sym(":handshake-timeout-ms"), rdTmo)]
      ]);
      const pollMs = optI64(opts, sym(":accept-poll-ms"), 200n);
      const tcfg = tls.acrTlsServerCfgOpts(certDer, privSeed, new Map());
      const reaper = spawn(
        (() => {
          return httpsReaperLoop(tcfg, handler, cfg, self(), new Map());
        }),
        null
      );
      const specs = [
        sup.acrChildSpec(
          sym("https-listener"),
          (() => {
            return httpsAcceptLoopActor(lfd, reaper, pollMs);
          })
        )
      ];
      const supPid = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
      const _ready = (() => {
        const __xar_msg = recvTimeout(5000n); // recv-match
        if (__xar_msg === null) {
          return sym("timeout");
        } else {
          const __xar_m = __xar_msg[1];
          if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-ready")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            if (al_equal(p, supPid)) {
              return sym("ok");
            }
          }
          return null;
        }
      })();
      return hrec(new Map<any, any>([
        [sym(":lfd"), lfd],
        [sym(":port"), boundPort],
        [sym(":sup"), supPid],
        [sym(":reaper"), reaper],
        [sym(":acceptors"), 1n]
      ]));
    }
  }

  /**
   * Starts a supervised green-actor HTTPS (TLS 1.3) server on port with handler, Ed25519 cert/seed, and opts.
   * Returned server handle works with acr-http-port and acr-http-stop.
   */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrHttpsServeOpts<U, V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), certDer: string, privSeed: string, opts: ReadonlyMap<string, U> | null): R {
    const srv = ((0n === 1n) ? sym("server") : httpsStartImpl(port, handler, certDer, privSeed, opts));
    return srv;
  }

  /** Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options. */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrHttpsServe<V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), certDer: string, privSeed: string): R {
    return acrHttpsServeOpts(port, handler, certDer, privSeed, new Map());
  }

  /** Starts a supervised HTTPS server dispatching routes via acr-http-router with custom options. */
  /** @caps (!io !fs-ro !actors !dyn) */
  export function acrHttpsServeRoutesOpts<E, U, R>(port: bigint, routes: readonly E[], certDer: string, privSeed: string, opts: ReadonlyMap<string, U> | null): R {
    return acrHttpsServeOpts(port, acrHttpRouter(routes), certDer, privSeed, opts);
  }

  /** Starts a supervised HTTPS server dispatching routes via acr-http-router with default options. */
  /** @caps (!io !fs-ro !actors !dyn) */
  export function acrHttpsServeRoutes<E, R>(port: bigint, routes: readonly E[], certDer: string, privSeed: string): R {
    return acrHttpsServeOpts(port, acrHttpRouter(routes), certDer, privSeed, new Map());
  }

  /**
   * Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
   * Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
   * (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
   * Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
   * so caller-supplied strings can never inject extra header lines or a second pipelined request.
   */
  /** @caps !io */
  export function acrHttpRequest<K, U, R>(host: string, port: bigint, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): R {
    const resp = (
      (0n === 1n)
        ? sym("resp")
        : httpRequestImpl(host, port, method, path, headers, body, timeoutMs)
    );
    return resp;
  }

  /** Convenience HTTP/1.1 GET client returning response map or nil on error. */
  /** @caps !io */
  export function acrHttpGet<R>(host: string, port: bigint, path: string): R {
    return acrHttpRequest(host, port, "GET", path, new Map(), "", 10000n);
  }

  /** Convenience HTTP/1.1 POST client returning response map or nil on error. */
  /** @caps !io */
  export function acrHttpPost<K, U, R>(host: string, port: bigint, path: string, headers: ReadonlyMap<K, U> | null, body: string): R {
    return acrHttpRequest(host, port, "POST", path, headers, body, 10000n);
  }

  /**
   * Performs a one-shot pinned HTTPS/1.1 request returning the full HTTP response map or nil.
   * Pins server identity to the 32-byte Ed25519 public key expected-pub and validates request inputs.
   */
  /** @caps (!io !fs-ro) */
  export function acrHttpsFetchPinned<K, U, R>(host: string, port: bigint, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, expectedPub: string, timeoutMs: bigint): R {
    const resp = (
      (0n === 1n)
        ? sym("resp")
        : httpsFetchPinnedImpl(host, port, method, path, headers, body, expectedPub, timeoutMs)
    );
    return resp;
  }

  /** Opens a persistent pinned TLS 1.3 HTTPS keep-alive session to host:port. */
  /** @caps (!io !fs-ro) */
  export function acrHttpsConnectPinned(host: string, port: bigint, expectedPub: string, timeoutMs: bigint): HttpsSession | null {
    if ((!(al_truthy(wireAtomP(host)) && (al_len(expectedPub) === 32n)))) {
      return null;
    } else {
      const conn = tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs);
      if ((conn === null)) {
        return null;
      } else {
        return makeHttpssession(conn, host, port, "");
      }
    }
  }

  /**
   * Internal implementation of acr-https-session-request returning (? (pair HttpsSession (map sym v))).
   * Always closes the session TLS connection on invalid inputs or framing/read error before returning nil.
   */
  // local
  /** @caps !io */
  function httpsSessionRequestImpl<K, U, V>(sess: HttpsSession, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): [HttpsSession, ReadonlyMap<string, V>] | null {
    const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
    if ((!(stringp(method) &&
      al_truthy(httpTokenRangeP(method, 0n, al_len(method))) &&
      al_truthy(wireAtomP(reqPath))))) {
      tls.acrTlsClose(httpssessionConn(sess));
      return null;
    } else {
      const conn = httpssessionConn(sess);
      const host = httpssessionHost(sess);
      const port = httpssessionPort(sess);
      const buf = httpssessionBuf(sess);
      const wire = formatHttpRequestWire(host, port, method, reqPath, headers, body, true);
      const c2 = tls.acrTlsWrite(conn, wire);
      if ((c2 === null)) {
        return null;
      } else {
        const rr = tlsReadHttpResponseLoop(c2, buf, method, timeoutMs, 16n);
        const resp = al_at(rr, 1n);
        if ((al_eq(al_at(rr, 0n), sym("ok")) && (!(resp === null)))) {
          return cons(makeHttpssession(al_at(rr, 3n), host, port, al_at(rr, 2n)), resp);
        } else {
          tls.acrTlsClose(al_at(rr, 3n));
          return null;
        }
      }
    }
  }

  /**
   * Sends one HTTP/1.1 keep-alive request on an open pinned HttpsSession.
   * Returns (cons updated-session response-map) on success, or nil on error (closing the session socket).
   */
  /** @caps !io */
  export function acrHttpsSessionRequest<K, U, R>(sess: HttpsSession, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): R {
    const res = (
      (0n === 1n)
        ? sym("res")
        : httpsSessionRequestImpl(sess, method, path, headers, body, timeoutMs)
    );
    return res;
  }

  /** Cleanly closes a persistent pinned HttpsSession with authenticated TLS 1.3 close_notify. */
  /** @caps !io */
  export function acrHttpsSessionClose(sess: HttpsSession): boolean {
    return tls.acrTlsClose(httpssessionConn(sess));
  }

  /** Starts a supervised HTTP/1.1 server with 1..16 listeners on the same bind address. */
  /** @caps (!io !actors !e) */
  export function acrHttpServeMulti<U, V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), nAcceptors: bigint, opts: ReadonlyMap<string, U> | null): R {
    const srv = (
      (0n === 1n)
        ? sym("server")
        : httpStartImpl(port, handler, opts, ((nAcceptors < 1n) ? 1n : ((nAcceptors > 16n) ? 16n : nAcceptors)), true)
    );
    return srv;
  }

  /** Each origin has a bounded list of truly idle sockets with monotonic expiries. */
  export type HttpPoolIdle = ReadonlyMap<string, readonly [bigint, bigint][]>;

  /** Closes expired entries without probing TCP or waiting for network activity. */
  // local
  /** @caps !io */
  function poolExpireEntries(entries: readonly [bigint, bigint][], now: bigint, stop: boolean): readonly [bigint, bigint][] {
    if ((entries === null)) {
      return null;
    } else if ((al_truthy(stop) || (head(entries)[1] <= now))) {
      net.acrTcpClose(head(entries)[0]);
      return poolExpireEntries(tail(entries), now, stop);
    } else {
      return cons(head(entries), poolExpireEntries(tail(entries), now, stop));
    }
  }

  /**
   * Unclaimed checkouts are retained until reconciliation, release, or sweep expiry.
   * Each pending entry stores #(fd deadline claim-nonce) keyed by caller PID.
   */
  export type HttpPoolPending = ReadonlyMap<Pid<HttpPoolReply>, [bigint, bigint, bigint]>;

  /**
   * Sweeps unclaimed checkouts 30 s after their deadline so queued claims have time to land.
   * Checkout reconciliation, explicit release and graceful stop still close immediately.
   */
  // local
  /** @caps !io */
  function poolExpirePending(pending: HttpPoolPending, keys: readonly Pid<HttpPoolReply>[], now: bigint, stop: boolean): HttpPoolPending {
    if ((keys === null)) {
      return pending;
    } else {
      const entry = (pending.get(head(keys)) ?? null);
      if ((al_truthy(stop) || (al_wrap((al_at(entry, 1n) + 30000000000n)) <= now))) {
        net.acrTcpClose(al_at(entry, 0n));
        return poolExpirePending(mapDel(pending, head(keys)), tail(keys), now, stop);
      } else {
        return poolExpirePending(pending, tail(keys), now, stop);
      }
    }
  }

  /** Counts sockets rather than origins for the public idle statistic. */
  // local
  function poolIdleCount(idle: HttpPoolIdle, keys: readonly string[]): bigint {
    if ((keys === null)) {
      return 0n;
    } else {
      return al_wrap((al_len((idle.get(head(keys)) ?? null)) + poolIdleCount(idle, tail(keys))));
    }
  }

  /** Releases expired sockets during a sweep, or all sockets on graceful stop. */
  // local
  /** @caps !io */
  function poolExpireIdle(idle: HttpPoolIdle, keys: readonly string[], nowNs: bigint, stop: boolean): HttpPoolIdle {
    if ((keys === null)) {
      return idle;
    } else {
      const key = head(keys);
      const entries = poolExpireEntries((idle.get(key) ?? null), nowNs, stop);
      return poolExpireIdle(((entries === null) ? mapDel(idle, key) : mapPut(idle, key, entries)), tail(keys), nowNs, stop);
    }
  }

  /** Reports write completion separately so stale-cache failures are not counted as hits. */
  // local
  /** @caps !io */
  function poolExchange(fd: bigint, wire: string, method: string, timeoutMs: bigint): [ReadonlyMap<string, HttpResponseValue> | null, boolean, boolean] {
    const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
    if (((!(nw === null)) && (nw === al_len(wire)))) {
      const result = ((0n === 1n) ? sym("response") : readHttpResponseLoop(fd, "", method, timeoutMs, 16n));
      return [head(result), tail(result), true];
    } else {
      return [null, null, null];
    }
  }

  /** Pops the first non-expired idle socket for an origin, closing any expired entries found. */
  // local
  /** @caps !io */
  function poolPopLive(entries: readonly [bigint, bigint][], now: bigint): [bigint | null, readonly [bigint, bigint][]] {
    if ((entries === null)) {
      return cons(null, null);
    } else if ((head(entries)[1] <= now)) {
      net.acrTcpClose(head(entries)[0]);
      return poolPopLive(tail(entries), now);
    } else {
      return cons(head(entries)[0], tail(entries));
    }
  }

  /**
   * Only manages idle ownership and statistics; no connect/read/write can stall other callers.
   * Full map sweeps run on idle timeout, every 64 messages, or on stats/stop; checkout and
   * full-origin checkin still enforce exact per-entry expiry and pending reconciliation immediately.
   */
  // local
  /** @caps (!io !actors) */
  function poolActorLoop(limit: bigint, idleNs: bigint, oldIdle: HttpPoolIdle, oldPending: HttpPoolPending, hits: bigint, misses: bigint, sweepCnt: bigint, seq: bigint): string {
    const got = recvTimeout(1000n);
    const now = net.acrMonotonicNs();
    const sweepDue = (al_bool((got === null)) || al_bool((sweepCnt >= 63n)));
    const nextSweep = (al_truthy(sweepDue) ? 0n : al_wrap((sweepCnt + 1n)));
    const idle = (
      (al_truthy(sweepDue) && (al_len(oldIdle) > 0n))
        ? poolExpireIdle(oldIdle, mapKeys(oldIdle), now, null)
        : oldIdle
    );
    const pending = (
      (al_truthy(sweepDue) && (al_len(oldPending) > 0n))
        ? poolExpirePending(oldPending, mapKeys(oldPending), now, null)
        : oldPending
    );
    const __xar_m = ((got === null) ? null : tail(got));
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolCheckout")) {
      const replyTo = __xar_m.replyTo;
      const nonce = __xar_m.nonce;
      const key = __xar_m.key;
      const deadline = __xar_m.deadline;
      const entries = al_map_get_or(idle, key, null);
      const popped = (((entries === null) || (now >= deadline)) ? cons(null, entries) : poolPopLive(entries, now));
      const cached = popped[0];
      const remEntries = popped[1];
      const rest = ((entries === null) ? idle : ((remEntries === null) ? mapDel(idle, key) : (((cached === null) && (now >= deadline)) ? idle : mapPut(idle, key, remEntries))));
      const prevPend = al_map_get_or(pending, replyTo, null);
      const pending1 = (
        (prevPend === null)
          ? pending
          : (() => {
            net.acrTcpClose(al_at(prevPend, 0n));
            return mapDel(pending, replyTo);
          })()
      );
      const nextSeq = ((cached === null) ? seq : al_wrap((seq + 1n)));
      const nextPending = ((cached === null) ? pending1 : mapPut(pending1, replyTo, [cached, deadline, nextSeq]));
      send(replyTo, HttpPoolSocket(self(), nonce, ((cached === null) ? 0n : nextSeq), cached));
      return poolActorLoop(limit, idleNs, rest, nextPending, hits, misses, nextSweep, nextSeq);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolClaim")) {
      const replyTo = __xar_m.replyTo;
      const claimNonce = __xar_m.claimNonce;
      const cur = al_map_get_or(pending, replyTo, null);
      return poolActorLoop(limit, idleNs, idle, (((!(cur === null)) && (al_at(cur, 2n) === claimNonce)) ? mapDel(pending, replyTo) : pending), hits, misses, nextSweep, seq);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolRelease")) {
      const replyTo = __xar_m.replyTo;
      const claimNonce = __xar_m.claimNonce;
      const cur = al_map_get_or(pending, replyTo, null);
      if (((!(cur === null)) && (al_at(cur, 2n) === claimNonce))) {
        net.acrTcpClose(al_at(cur, 0n));
        return poolActorLoop(limit, idleNs, idle, mapDel(pending, replyTo), hits, misses, nextSweep, seq);
      } else {
        return poolActorLoop(limit, idleNs, idle, pending, hits, misses, nextSweep, seq);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolCheckin")) {
      const replyTo = __xar_m.replyTo;
      const nonce = __xar_m.nonce;
      const key = __xar_m.key;
      const fd = __xar_m.fd;
      const hit = __xar_m.hit;
      const miss = __xar_m.miss;
      const entries = al_map_get_or(idle, key, null);
      const live = (
        ((!(fd === null)) && (idleNs > 0n) && (al_len(entries) >= limit))
          ? poolExpireEntries(entries, now, null)
          : entries
      );
      const retain = (al_bool((!(fd === null))) && (al_bool((idleNs > 0n)) && al_bool((al_len(live) < limit))));
      const nextIdle = (al_truthy(retain) ? ((fd === null) ? idle : mapPut(idle, key, cons(cons(fd, al_wrap((now + idleNs))), live))) : (((!(entries === null)) && (live === null)) ? mapDel(idle, key) : (((!(entries === null)) && (al_len(live) < al_len(entries))) ? mapPut(idle, key, live) : idle)));
      if (((!(fd === null)) && (!al_truthy(retain)))) {
        net.acrTcpClose(fd);
      }
      send(replyTo, HttpPoolReturned(self(), nonce));
      return poolActorLoop(limit, idleNs, nextIdle, pending, (al_truthy(hit) ? al_wrap((hits + 1n)) : hits), (al_truthy(miss) ? al_wrap((misses + 1n)) : misses), nextSweep, seq);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolStats")) {
      const replyTo = __xar_m.replyTo;
      const nonce = __xar_m.nonce;
      const sIdle = (
        ((!al_truthy(sweepDue)) && (al_len(idle) > 0n))
          ? poolExpireIdle(idle, mapKeys(idle), now, null)
          : idle
      );
      const sPending = (
        ((!al_truthy(sweepDue)) && (al_len(pending) > 0n))
          ? poolExpirePending(pending, mapKeys(pending), now, null)
          : pending
      );
      send(
        replyTo,
        HttpPoolCounts(
          self(),
          nonce,
          new Map<any, any>([
            [sym("hits"), hits],
            [sym("misses"), misses],
            [sym("idle"), poolIdleCount(sIdle, mapKeys(sIdle))]
          ])
        )
      );
      return poolActorLoop(limit, idleNs, sIdle, sPending, hits, misses, 0n, seq);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolStop")) {
      const replyTo = __xar_m.replyTo;
      const nonce = __xar_m.nonce;
      poolExpireIdle(idle, mapKeys(idle), now, true);
      poolExpirePending(pending, mapKeys(pending), now, true);
      send(replyTo, HttpPoolStopped(self(), nonce));
      return sym("stopped");
    }
    return poolActorLoop(limit, idleNs, idle, pending, hits, misses, nextSweep, seq);
  }

  /** Rejects caller-controlled framing and connection headers, including case aliases and lists. */
  // local
  function poolHeadersSafeP<K, U>(headers: ReadonlyMap<K, U>, keys: readonly K[]): boolean {
    if ((keys === null)) {
      return true;
    } else {
      const name = httpAsciiLower(httpTrimOws(al_str(head(keys))));
      return (
        (!(al_equal(name, "transfer-encoding") ||
          al_equal(name, "content-length") ||
          al_equal(name, "connection")))
          ? poolHeadersSafeP(headers, tail(keys))
          : null
      );
    }
  }

  /** Runs caller-owned I/O and retries a failed cached exchange once, only for GET/HEAD/OPTIONS. */
  // local
  /** @caps (!io !actors) */
  function poolCallerExchange(pool: Pid<HttpPoolCmd>, key: string, cached: bigint | null, host: string, port: bigint, method: string, wire: string, timeoutMs: bigint): ReadonlyMap<string, HttpResponseValue> | null {
    const clean = (al_bool((!(cached === null))) && al_bool((net.acrTcpReadOpt(cached, 1n, 0n) === null)));
    const fd = (
      al_truthy(clean)
        ? cached
        : (() => {
          if ((!(cached === null))) {
            net.acrTcpClose(cached);
          }
          return net.acrTcpConnectOpt(host, port, timeoutMs);
        })()
    );
    const first = ((fd === null) ? [null, null, null] : poolExchange(fd, wire, method, timeoutMs));
    const retry = (
      al_truthy(clean)
        ? (
          (al_bool((!(al_truthy(al_at(first, 2n))))) || al_bool((al_at(first, 0n) === null))) &&
          (al_equal(method, "GET") || (al_equal(method, "HEAD") || al_equal(method, "OPTIONS")))
        )
        : null
    );
    const fresh = (
      al_truthy(retry)
        ? (() => {
          if ((!(fd === null))) {
            net.acrTcpClose(fd);
          }
          return net.acrTcpConnectOpt(host, port, timeoutMs);
        })()
        : fd
    );
    const result = (
      al_truthy(retry)
        ? ((fresh === null) ? [null, null, null] : poolExchange(fresh, wire, method, timeoutMs))
        : first
    );
    const retain = ((!(fresh === null)) ? al_at(result, 1n) : null);
    const hit = (
      al_truthy(clean)
        ? (al_truthy(al_at(first, 2n)) ? al_bool((!(al_at(first, 0n) === null))) : null)
        : null
    );
    if (((!(fresh === null)) && (!al_truthy(retain)))) {
      net.acrTcpClose(fresh);
    }
    {
      const nonce = net.acrMonotonicNs();
      send(
        pool,
        HttpPoolCheckin(
          self(),
          nonce,
          key,
          (al_truthy(retain) ? fresh : null),
          hit,
          ((!al_truthy(clean)) ? true : retry)
        )
      );
      const __xar_msg = recvTimeout(2000n); // recv-match
      if (__xar_msg === null) {
        if ((al_truthy(retain) && (!(fresh === null)))) {
          net.acrTcpClose(fresh);
        }
        null;
      } else {
        const __xar_m = __xar_msg[1];
        if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolReturned") &&
          ((from, tag) => (al_equal(from, pool) && (tag === nonce)))(__xar_m.from, __xar_m.nonce))) {
          const from = __xar_m.from;
          const tag = __xar_m.nonce;
          true;
        }
      }
    }
    return al_at(result, 0n);
  }

  /** Starts a bounded per-origin idle pool; caller actors perform exchanges concurrently. */
  /** @caps (!io !actors) */
  export function acrHttpPoolStart(maxIdlePerHost: bigint, idleTimeoutMs: bigint): Pid<HttpPoolCmd> {
    const idleMs = (((maxIdlePerHost <= 0n) || (idleTimeoutMs < 0n)) ? 0n : ((idleTimeoutMs > 86400000n) ? 86400000n : idleTimeoutMs));
    return spawn(
      (() => {
        return poolActorLoop(maxIdlePerHost, al_wrap((idleMs * 1000000n)), new Map(), new Map(), 0n, 0n, 0n, 0n);
      }),
      null
    );
  }

  /** Validates framing, checks out an idle socket, then performs TCP I/O in the caller. */
  // local
  /** @caps (!io !actors) */
  function poolRequestImpl<K, U>(pool: Pid<HttpPoolCmd>, host: string, port: bigint, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): ReadonlyMap<string, HttpResponseValue> | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if ((!(al_truthy(httpTokenRangeP(method, 0n, al_len(method))) &&
      al_truthy(wireAtomP(reqPath)) &&
      al_truthy(wireAtomP(host)) &&
      ((headers === null) || al_truthy(poolHeadersSafeP(headers, mapKeys(headers))))))) {
      return null;
    } else {
      const wire = formatHttpRequestWire(host, port, method, reqPath, headers, body, true);
      const nonce = net.acrMonotonicNs();
      const key = (host + ":" + al_str(port));
      const ioMs = ((timeoutMs < 0n) ? 15000n : ((timeoutMs > 86400000n) ? 86400000n : timeoutMs));
      const deadline = al_wrap((nonce + 2000000000n));
      send(pool, HttpPoolCheckout(self(), nonce, key, deadline));
      const __xar_msg = recvTimeout(2000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolSocket")) {
          const from = __xar_m.from;
          const tag = __xar_m.nonce;
          const claimNonce = __xar_m.claimNonce;
          const fd = __xar_m.fd;
          if ((al_equal(from, pool) && (tag === nonce))) {
            if ((net.acrMonotonicNs() >= al_wrap((deadline - 50000000n)))) {
              if ((!(fd === null))) {
                send(pool, HttpPoolRelease(self(), claimNonce));
              }
              return null;
            } else {
              if ((!(fd === null))) {
                send(pool, HttpPoolClaim(self(), claimNonce));
              }
              return poolCallerExchange(pool, key, fd, host, port, method, wire, ioMs);
            }
          }
        }
        return null;
      }
    }
  }

  /** Returns the response or nil; rejects caller Transfer-Encoding, Content-Length and Connection headers. */
  /** @caps (!io !actors) */
  export function acrHttpPoolRequest<K, U, R>(pool: Pid<HttpPoolCmd>, host: string, port: bigint, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): R {
    const response = (
      (0n === 1n)
        ? sym("response")
        : poolRequestImpl(pool, host, port, method, path, headers, body, timeoutMs)
    );
    return response;
  }

  /** Returns counts of reused, newly opened, and currently cached sockets. */
  /** @caps (!io !actors) */
  export function acrHttpPoolStats(pool: Pid<HttpPoolCmd>): ReadonlyMap<string, bigint> {
    const nonce = sysTimeNs();
    send(pool, HttpPoolStats(self(), nonce));
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return new Map<any, any>([[sym("hits"), 0n], [sym("misses"), 0n], [sym("idle"), 0n]]);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolCounts")) {
        const from = __xar_m.from;
        const tag = __xar_m.nonce;
        const counts = __xar_m.counts;
        if ((al_equal(from, pool) && (tag === nonce))) {
          return counts;
        }
      }
      return null;
    }
  }

  /** Stops the pool, releasing idle sockets before acknowledging completion. */
  /** @caps (!io !actors) */
  export function acrHttpPoolStop(pool: Pid<HttpPoolCmd>): boolean {
    const nonce = sysTimeNs();
    send(pool, HttpPoolStop(self(), nonce));
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HttpPoolStopped")) {
        const from = __xar_m.from;
        const tag = __xar_m.nonce;
        if ((al_equal(from, pool) && (tag === nonce))) {
          return true;
        }
      }
      return null;
    }
  }

}

