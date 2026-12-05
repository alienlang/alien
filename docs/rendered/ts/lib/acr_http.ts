// [Alien pure view (ts) | 189 fns, 9 structs | 105 effectful]
// effects: spawn=10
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as net from "./acr_net";

import * as sup from "./acr_supervisor";

import * as tls from "./acr_tls";

export namespace acr_http {
  // export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

  /**
   * Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
   * detail), and rest the bytes already buffered past them.
   */
  export type RdRes = [string, string, string];

  /** Parsed request line #(tag method path query version); an 'err result carries its detail as method. */
  export type ReqLine = [string, string, string, string, string];

  /** Parsed status line #(tag version status reason); an 'err result carries its detail as version. */
  export type StatusLine = [string, string, bigint, string];

  /** Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host). */
  export type HdrState = [readonly string[], boolean, boolean, boolean, boolean];

  /** Result of reading an HTTP header block over TLS 1.3 (threading latest TLSConnection). */
  export type TlsHdrRes = { _tag: "TlsHdrOk"; conn: tls.Tlsconnection; block: string; rest: string } | { _tag: "TlsHdrErr"; conn: tls.Tlsconnection; tag: string; detail: string };
  export function TlsHdrOk(conn: tls.Tlsconnection, block: string, rest: string): TlsHdrRes { return { _tag: "TlsHdrOk", conn, block, rest }; }
  export function TlsHdrErr(conn: tls.Tlsconnection, tag: string, detail: string): TlsHdrRes { return { _tag: "TlsHdrErr", conn, tag, detail }; }

  /** Result of reading a body/chunked body/line over TLS 1.3 (threading latest TLSConnection). */
  export type TlsBufRes = { tag: "TlsBufOk"; conn: tls.Tlsconnection; data: string; rest: string } | { tag: "TlsBufTooLarge"; conn: tls.Tlsconnection; detail: string } | { tag: "TlsBufErr"; conn: tls.Tlsconnection; detail: string };
  export function TlsBufOk(conn: tls.Tlsconnection, data: string, rest: string): TlsBufRes { return { tag: "TlsBufOk", conn, data, rest }; }
  export function TlsBufTooLarge(conn: tls.Tlsconnection, detail: string): TlsBufRes { return { tag: "TlsBufTooLarge", conn, detail }; }
  export function TlsBufErr(conn: tls.Tlsconnection, detail: string): TlsBufRes { return { tag: "TlsBufErr", conn, detail }; }

  /** Messages sent to the per-stream TLS writer actor backing chunked/SSE responses over HTTPS. */
  export type TlsStreamCmd = { tag: "TlsStreamWrite"; replyTo: Pid<TlsStreamAns>; wire: string } | { tag: "TlsStreamFinish"; replyTo: Pid<TlsStreamAns>; wire: string } | { tag: "TlsStreamFinishAck" } | { tag: "TlsStreamCancel" };
  export function TlsStreamWrite(replyTo: Pid<TlsStreamAns>, wire: string): TlsStreamCmd { return { tag: "TlsStreamWrite", replyTo, wire }; }
  export function TlsStreamFinish(replyTo: Pid<TlsStreamAns>, wire: string): TlsStreamCmd { return { tag: "TlsStreamFinish", replyTo, wire }; }
  export function TlsStreamFinishAck(): TlsStreamCmd { return { tag: "TlsStreamFinishAck" }; }
  export function TlsStreamCancel(): TlsStreamCmd { return { tag: "TlsStreamCancel" }; }

  /**
   * Replies from the per-stream TLS writer actor, plus the marker acr-http-stream-start leaves in its
   * caller's mailbox the moment it hands that connection's TLSConnection to a stream writer actor.
   * From then on the caller's own copy of the TLS state is stale: encrypting with it would reuse an
   * AEAD sequence number, so https-conn-serve-loop checks for this marker before writing a response.
   * TlsStreamGone is the self-addressed stand-in for the stream writer's one down notice (the writer is monitored
   * once, at stream start), left by whichever stream wait consumed that notice. TlsStreamProxyWrite and
   * TlsStreamProxyFinish carry replies from the one-shot linked proxy used by non-starter callers.
   */
  export type TlsStreamAns = { tag: "TlsStreamWriteRes"; from: Pid<TlsStreamCmd>; ok: boolean } | { tag: "TlsStreamFinishRes"; from: Pid<TlsStreamCmd>; ok: boolean; conn: tls.Tlsconnection | null } | { tag: "TlsStreamTaken"; writer: Pid<TlsStreamCmd> } | { tag: "TlsStreamGone"; writer: Pid<TlsStreamCmd> } | { tag: "TlsStreamProxyWrite"; from: Pid<TlsStreamAns>; ok: boolean } | { tag: "TlsStreamProxyFinish"; from: Pid<TlsStreamAns>; ok: boolean; conn: tls.Tlsconnection | null };
  export function TlsStreamWriteRes(from: Pid<TlsStreamCmd>, ok: boolean): TlsStreamAns { return { tag: "TlsStreamWriteRes", from, ok }; }
  export function TlsStreamFinishRes(from: Pid<TlsStreamCmd>, ok: boolean, conn: tls.Tlsconnection | null): TlsStreamAns { return { tag: "TlsStreamFinishRes", from, ok, conn }; }
  export function TlsStreamTaken(writer: Pid<TlsStreamCmd>): TlsStreamAns { return { tag: "TlsStreamTaken", writer }; }
  export function TlsStreamGone(writer: Pid<TlsStreamCmd>): TlsStreamAns { return { tag: "TlsStreamGone", writer }; }
  export function TlsStreamProxyWrite(from: Pid<TlsStreamAns>, ok: boolean): TlsStreamAns { return { tag: "TlsStreamProxyWrite", from, ok }; }
  export function TlsStreamProxyFinish(from: Pid<TlsStreamAns>, ok: boolean, conn: tls.Tlsconnection | null): TlsStreamAns { return { tag: "TlsStreamProxyFinish", from, ok, conn }; }

  /**
   * Mailbox protocol of a per-connection HTTP/HTTPS actor: the reaper only monitors and kills it, so no
   * module message is ever sent to the handle. The marker names that empty protocol and closes the reaper
   * alias chain; no value of it is built or sent.
   */
  export type HttpConnMsg = { tag: "HttpConnUnmodelled" };
  export function HttpConnUnmodelled(): HttpConnMsg { return { tag: "HttpConnUnmodelled" }; }

  /**
   * Handles the HTTPS reaper tracks in its active map: per-connection actors and the per-stream TLS
   * writers registered by 'track-writer, which it likewise only monitors and kills.
   */
  export type HttpsTracked = HttpConnMsg | TlsStreamCmd;

  /**
   * Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'track-writer wpid),
   * (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to) and (list 'stop reply-to).
   * The accept loop hands over a raw accepted socket; its TLS handshake runs inside the per-connection actor
   * the reaper spawns.
   */
  export type HttpsReaperMsg = readonly (string | bigint | Pid<HttpsTracked> | Pid<TlsStreamCmd> | Pid<sup.Supnotice> | sup.Suppid)[];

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

  /** Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF). */
  // local
  function owsByteP(b: bigint): boolean {
    return (
      al_bool((b === 32n)) ||
      (al_bool((b === 9n)) || (al_bool((b === 13n)) || al_bool((b === 10n))))
    );
  }

  /** Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n. */
  // local
  function findUpperLoop(s: string, i: bigint, n: bigint): bigint {
    if ((i >= n)) {
      return n;
    } else if (al_truthy((() => {
      const b = al_at(s, i);
      return (al_bool((b >= 65n)) && al_bool((b <= 90n)));
    })())) {
      return i;
    } else {
      return findUpperLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices. */
  // local
  function lowerChunksLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const u = findUpperLoop(s, i, n);
      if ((u >= n)) {
        return bytesConcat(reverse(((n > i) ? cons(al_sub(s, i, n), acc) : acc)));
      } else {
        const acc1 = ((u > i) ? cons(al_sub(s, i, u), acc) : acc);
        const lb = bytesByte(al_wrap((al_at(s, u) + 32n)));
        return lowerChunksLoop(s, al_wrap((u + 1n)), n, cons(lb, acc1));
      }
    }
  }

  /** Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase. */
  // local
  function asciiLower(s: string): string {
    const n = al_len(s);
    const u = findUpperLoop(s, 0n, n);
    if ((u >= n)) {
      return s;
    } else {
      return lowerChunksLoop(s, 0n, n, null);
    }
  }

  /** Advances index i past leading HTTP optional whitespace. */
  // local
  function trimLeftIdx(s: string, i: bigint, n: bigint): bigint {
    if (((i >= n) || (!(al_truthy(owsByteP(al_at(s, i))))))) {
      return i;
    } else {
      return trimLeftIdx(s, al_wrap((i + 1n)), n);
    }
  }

  /** Retreats index hi past trailing HTTP optional whitespace. */
  // local
  function trimRightIdx(s: string, lo: bigint, hi: bigint): bigint {
    if (((hi <= lo) || (!(al_truthy(owsByteP(al_at(s, al_wrap((hi - 1n))))))))) {
      return hi;
    } else {
      return trimRightIdx(s, lo, al_wrap((hi - 1n)));
    }
  }

  /** Trims leading and trailing HTTP optional whitespace from s. */
  // local
  function trimOws(s: string): string {
    const n = al_len(s);
    const lo = trimLeftIdx(s, 0n, n);
    const hi = trimRightIdx(s, lo, n);
    if (((lo === 0n) && (hi === n))) {
      return s;
    } else {
      return al_sub(s, lo, hi);
    }
  }

  /**
   * Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
   * Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
   */
  // local
  function parseUintLoop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      return acc;
    } else {
      const b = al_at(s, i);
      if (((b < 48n) || (b > 57n))) {
        return -1n;
      } else {
        const d = al_wrap((b - 48n));
        if (((acc > 115292150460684697n) || ((acc === 115292150460684697n) && (d > 5n)))) {
          return -1n;
        } else {
          return parseUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
        }
      }
    }
  }

  /** Parses a trimmed non-negative decimal integer string, returning -1 on invalid input. */
  // local
  function parseNonnegInt(raw: string): bigint {
    const s = trimOws(raw);
    const n = al_len(s);
    if ((n === 0n)) {
      return -1n;
    } else {
      return parseUintLoop(s, 0n, n, 0n);
    }
  }

  /** Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit. */
  // local
  function hexDigitVal(b: bigint): bigint {
    if (((b >= 48n) && (b <= 57n))) {
      return al_wrap((b - 48n));
    } else if (((b >= 97n) && (b <= 102n))) {
      return al_wrap((b - 87n));
    } else if (((b >= 65n) && (b <= 70n))) {
      return al_wrap((b - 55n));
    } else {
      return -1n;
    }
  }

  /** Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions). */
  // local
  function ctlByteP(b: bigint): boolean {
    return ((al_bool((b < 32n)) && al_bool((!(b === 9n)))) || al_bool((b === 127n)));
  }

  /**
   * Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
   * With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
   * adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
   */
  // local
  function visibleAsciiWordP(w: bigint): boolean {
    const high = 2155905152n;
    return (
      al_bool(((w & high) === 0n)) &&
      (
        al_bool(((al_wrap(((w | high) - 538976288n)) & high) === high)) &&
        al_bool(((al_wrap((w + 16843009n)) & high) === 0n))
      )
    );
  }

  /** Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid). */
  // local
  function noCtlLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (((al_wrap((i + 4n)) <= n) && al_truthy(visibleAsciiWordP(bytesU32At(s, i))))) {
      return noCtlLoop(s, al_wrap((i + 4n)), n);
    } else if (al_truthy(ctlByteP(al_at(s, i)))) {
      return null;
    } else {
      return noCtlLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /**
   * Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
   * Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
   */
  // local
  function chunkExtOkP(s: string, i: bigint, n: bigint, sawWs: boolean): boolean {
    if ((i >= n)) {
      return al_bool((!al_truthy(sawWs)));
    } else {
      const b = al_at(s, i);
      if (((b === 32n) || (b === 9n))) {
        return chunkExtOkP(s, al_wrap((i + 1n)), n, true);
      } else if ((b === 59n)) {
        return noCtlLoop(s, al_wrap((i + 1n)), n);
      } else {
        return null;
      }
    }
  }

  /**
   * Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
   * above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
   */
  // local
  function parseHexLoop(s: string, i: bigint, n: bigint, acc: bigint, digits: bigint): bigint {
    if ((i >= n)) {
      if ((digits > 0n)) {
        return acc;
      } else {
        return -1n;
      }
    } else {
      const v = hexDigitVal(al_at(s, i));
      if ((v >= 0n)) {
        if ((acc > 72057594037927935n)) {
          return -1n;
        } else {
          return parseHexLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 16n)) + v)), al_wrap((digits + 1n)));
        }
      } else if (((digits > 0n) && al_truthy(chunkExtOkP(s, i, n, null)))) {
        return acc;
      } else {
        return -1n;
      }
    }
  }

  /** Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error. */
  // local
  function parseHexInt(s: string): bigint {
    const n = al_len(s);
    if ((n === 0n)) {
      return -1n;
    } else {
      return parseHexLoop(s, 0n, n, 0n, 0n);
    }
  }

  /** Encodes a single 0..15 nibble into its lowercase ASCII hex byte string. */
  // local
  function nibbleToHex(d: bigint): string {
    return bytesByte(((d < 10n) ? al_wrap((48n + d)) : al_wrap((87n + d))));
  }

  /** Builds reversed lowercase hex digit chunks for positive integer n. */
  // local
  function intToHexLoop(n: bigint, acc: readonly string[]): string {
    if ((n === 0n)) {
      return bytesConcat(acc);
    } else {
      return intToHexLoop(al_div(n, 16n), cons(nibbleToHex(al_mod(n, 16n)), acc));
    }
  }

  /** Formats a non-negative integer as a lowercase hexadecimal string. */
  // local
  function intToHex(n: bigint): string {
    if ((n <= 0n)) {
      return "0";
    } else {
      return intToHexLoop(n, null);
    }
  }

  /** Returns t if string s begins with prefix. */
  // local
  function startsWithP(s: string, prefix: string): boolean {
    const ns = al_len(s);
    const np = al_len(prefix);
    return ((np <= ns) ? stringEqAt(s, 0n, prefix) : null);
  }

  /** Returns the standard HTTP/1.1 reason phrase for status code. */
  // local
  function statusReason(code: bigint): string {
    switch (code) {
      case 200n:
      {
        return "OK";
      }
      case 201n:
      {
        return "Created";
      }
      case 202n:
      {
        return "Accepted";
      }
      case 204n:
      {
        return "No Content";
      }
      case 301n:
      {
        return "Moved Permanently";
      }
      case 302n:
      {
        return "Found";
      }
      case 304n:
      {
        return "Not Modified";
      }
      case 307n:
      {
        return "Temporary Redirect";
      }
      case 308n:
      {
        return "Permanent Redirect";
      }
      case 400n:
      {
        return "Bad Request";
      }
      case 401n:
      {
        return "Unauthorized";
      }
      case 403n:
      {
        return "Forbidden";
      }
      case 404n:
      {
        return "Not Found";
      }
      case 405n:
      {
        return "Method Not Allowed";
      }
      case 408n:
      {
        return "Request Timeout";
      }
      case 409n:
      {
        return "Conflict";
      }
      case 413n:
      {
        return "Content Too Large";
      }
      case 422n:
      {
        return "Unprocessable Content";
      }
      case 429n:
      {
        return "Too Many Requests";
      }
      case 431n:
      {
        return "Request Header Fields Too Large";
      }
      case 500n:
      {
        return "Internal Server Error";
      }
      case 501n:
      {
        return "Not Implemented";
      }
      case 502n:
      {
        return "Bad Gateway";
      }
      case 503n:
      {
        return "Service Unavailable";
      }
      case 504n:
      {
        return "Gateway Timeout";
      }
      default:
      {
        return "OK";
      }
    }
  }

  /** Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand. */
  // local
  function formatStatusLine(code: bigint): string {
    switch (code) {
      case 200n:
      {
        return "HTTP/1.1 200 OK\r\n";
      }
      case 201n:
      {
        return "HTTP/1.1 201 Created\r\n";
      }
      case 202n:
      {
        return "HTTP/1.1 202 Accepted\r\n";
      }
      case 204n:
      {
        return "HTTP/1.1 204 No Content\r\n";
      }
      case 301n:
      {
        return "HTTP/1.1 301 Moved Permanently\r\n";
      }
      case 302n:
      {
        return "HTTP/1.1 302 Found\r\n";
      }
      case 304n:
      {
        return "HTTP/1.1 304 Not Modified\r\n";
      }
      case 400n:
      {
        return "HTTP/1.1 400 Bad Request\r\n";
      }
      case 401n:
      {
        return "HTTP/1.1 401 Unauthorized\r\n";
      }
      case 403n:
      {
        return "HTTP/1.1 403 Forbidden\r\n";
      }
      case 404n:
      {
        return "HTTP/1.1 404 Not Found\r\n";
      }
      case 405n:
      {
        return "HTTP/1.1 405 Method Not Allowed\r\n";
      }
      case 413n:
      {
        return "HTTP/1.1 413 Content Too Large\r\n";
      }
      case 431n:
      {
        return "HTTP/1.1 431 Request Header Fields Too Large\r\n";
      }
      case 500n:
      {
        return "HTTP/1.1 500 Internal Server Error\r\n";
      }
      case 503n:
      {
        return "HTTP/1.1 503 Service Unavailable\r\n";
      }
      default:
      {
        return ("HTTP/1.1 " + al_str(code) + " " + statusReason(code) + "\r\n");
      }
    }
  }

  /** Extracts an integer option from opts map or returns default-val (non-integer values fall back too). */
  // local
  function optI64<U>(opts: ReadonlyMap<string, U> | null, key: string, defaultVal: bigint): bigint {
    if ((mapp(opts) && opts.has(key))) {
      const v = ((0n === 1n) ? sym("opt") : opts.get(key));
      if ((numberp(v) && (!f64p(v)))) {
        return v;
      } else {
        return defaultVal;
      }
    } else {
      return defaultVal;
    }
  }

  /** Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target. */
  // local
  function eqCiSliceLoop(raw: string, lo: bigint, target: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else {
      const b0 = al_at(raw, al_wrap((lo + i)));
      const b = (((b0 >= 65n) && (b0 <= 90n)) ? al_wrap((b0 + 32n)) : b0);
      if ((b === al_at(target, i))) {
        return eqCiSliceLoop(raw, lo, target, al_wrap((i + 1n)), n);
      } else {
        return null;
      }
    }
  }

  /** Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively. */
  // local
  function eqCiSliceP(raw: string, lo: bigint, hi: bigint, target: string): boolean {
    const n = al_len(target);
    return (
      (al_wrap((hi - lo)) === n)
        ? al_or(stringEqAt(raw, lo, target), () => eqCiSliceLoop(raw, lo, target, 0n, n))
        : null
    );
  }

  /** Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies. */
  // local
  function internHeaderName(raw: string, lo: bigint, hi: bigint): string {
    const n = al_wrap((hi - lo));
    if ((n === 4n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "host"))) {
        return "host";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else if ((n === 6n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "accept"))) {
        return "accept";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else if ((n === 10n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "connection"))) {
        return "connection";
      } else if (al_truthy(eqCiSliceP(raw, lo, hi, "user-agent"))) {
        return "user-agent";
      } else if (al_truthy(eqCiSliceP(raw, lo, hi, "set-cookie"))) {
        return "set-cookie";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else if ((n === 12n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "content-type"))) {
        return "content-type";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else if ((n === 14n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "content-length"))) {
        return "content-length";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else if ((n === 15n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "accept-encoding"))) {
        return "accept-encoding";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else if ((n === 17n)) {
      if (al_truthy(eqCiSliceP(raw, lo, hi, "transfer-encoding"))) {
        return "transfer-encoding";
      } else {
        return asciiLower(al_sub(raw, lo, hi));
      }
    } else {
      return asciiLower(al_sub(raw, lo, hi));
    }
  }

  /** Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent). */
  // local
  function tcharP(b: bigint): boolean {
    return (
      (al_bool((b >= 97n)) && al_bool((b <= 122n))) ||
      (
        (al_bool((b >= 65n)) && al_bool((b <= 90n))) ||
        (
          (al_bool((b >= 48n)) && al_bool((b <= 57n))) ||
          (
            al_bool((b === 45n)) ||
            (
              al_bool((b === 95n)) ||
              (
                al_bool((b === 46n)) ||
                (
                  al_bool((b === 33n)) ||
                  (
                    al_bool((b === 35n)) ||
                    (
                      al_bool((b === 36n)) ||
                      (
                        al_bool((b === 37n)) ||
                        (
                          al_bool((b === 38n)) ||
                          (
                            al_bool((b === 39n)) ||
                            (
                              al_bool((b === 42n)) ||
                              (
                                al_bool((b === 43n)) ||
                                (
                                  al_bool((b === 94n)) ||
                                  (al_bool((b === 96n)) || (al_bool((b === 124n)) || al_bool((b === 126n))))
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    );
  }

  /** Returns t if every byte of s[i..n) is a tchar. */
  // local
  function tokenLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy(tcharP(al_at(s, i)))) {
      return tokenLoop(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }

  /** Returns t if s[lo..hi) is a non-empty RFC 9110 token. */
  // local
  function tokenRangeP(s: string, lo: bigint, hi: bigint): boolean {
    return ((lo < hi) ? tokenLoop(s, lo, hi) : null);
  }

  /** Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL). */
  // local
  function atomLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const b = al_at(s, i);
      return (al_bool((b <= 32n)) || al_bool((b === 127n)));
    })())) {
      return null;
    } else {
      return atomLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host. */
  // local
  function wireAtomP(s: string): boolean {
    return (stringp(s) ? ((al_len(s) > 0n) ? atomLoop(s, 0n, al_len(s)) : null) : null);
  }

  /** Returns t if every LF found in s at or after pos is directly preceded by CR. */
  // local
  function lfPairedLoop(s: string, pos: bigint): boolean {
    const i = bytesFindByte(s, pos, 10n);
    if ((i < 0n)) {
      return true;
    } else if (((i === 0n) || (!(al_at(s, al_wrap((i - 1n))) === 13n)))) {
      return null;
    } else {
      return lfPairedLoop(s, al_wrap((i + 1n)));
    }
  }

  /** Returns t if every CR found in s[pos..n) is directly followed by LF. */
  // local
  function crPairedLoop(s: string, pos: bigint, n: bigint): boolean {
    const i = bytesFindByte(s, pos, 13n);
    if ((i < 0n)) {
      return true;
    } else if (((al_wrap((i + 1n)) >= n) || (!(al_at(s, al_wrap((i + 1n))) === 10n)))) {
      return null;
    } else {
      return crPairedLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /**
   * Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
   * honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
   */
  // local
  function headFramingOkP(blk: string): boolean {
    return (
      (bytesFindByte(blk, 0n, 0n) < 0n)
        ? (al_truthy(crPairedLoop(blk, 0n, al_len(blk))) ? lfPairedLoop(blk, 0n) : null)
        : null
    );
  }

  /** Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order. */
  // local
  function dupChunksLoop(revExtras: readonly string[], acc: readonly string[]): readonly string[] {
    if ((revExtras === null)) {
      return acc;
    } else {
      return dupChunksLoop(tail(revExtras), cons(", ", cons(head(revExtras), acc)));
    }
  }

  /**
   * Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
   * a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
   */
  // local
  function mergeDupsLoop<V>(acc0: ReadonlyMap<string, V>, dups: ReadonlyMap<string, readonly string[]>, keys: readonly string[]): ReadonlyMap<string, V> {
    const acc = ((0n === 1n) ? sym("acc") : acc0);
    if ((keys === null)) {
      return acc;
    } else {
      const k = head(keys);
      const nv = (
        al_equal(k, "set-cookie")
          ? cons(acc.get(k), reverse(dups.get(k)))
          : bytesConcat(cons(acc.get(k), dupChunksLoop(dups.get(k), null)))
      );
      return mergeDupsLoop(mapPut(acc, k, nv), dups, tail(keys));
    }
  }

  /**
   * Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
   * fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
   * Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
   * whitespace before the colon), a control byte in a value, or duplicate Host; lenient mode
   * (client responses) skips lines without a colon and trims whitespace around names.
   */
  // local
  function parseHeadersLoop(raw: string, pos: bigint, n: bigint, acc: ReadonlyMap<string, string>, dups: ReadonlyMap<string, readonly string[]>, ndups: bigint, strict: boolean): ReadonlyMap<string, string> | null {
    if ((pos >= n)) {
      if ((ndups === 0n)) {
        return acc;
      } else {
        return mergeDupsLoop(acc, dups, mapKeys(dups));
      }
    } else {
      const crlf = stringFind(raw, "\r\n", pos);
      const eol = ((crlf >= 0n) ? crlf : n);
      const nextPos = ((crlf >= 0n) ? al_wrap((crlf + 2n)) : n);
      if ((eol === pos)) {
        return parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict);
      } else {
        const colon = bytesFindByte(raw, pos, 58n);
        if ((al_truthy(strict) &&
          ((colon < 0n) ||
            (colon >= eol) ||
            (!(al_truthy(tokenRangeP(raw, pos, colon)))) ||
            (!(al_truthy(noCtlLoop(raw, al_wrap((colon + 1n)), eol))))))) {
          return null;
        } else if (((colon < 0n) || (colon >= eol))) {
          return parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict);
        } else {
          const klo = (al_truthy(strict) ? pos : trimLeftIdx(raw, pos, colon));
          const khi = (al_truthy(strict) ? colon : trimRightIdx(raw, klo, colon));
          if ((khi <= klo)) {
            return parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict);
          } else {
            const k = internHeaderName(raw, klo, khi);
            const vlo = trimLeftIdx(raw, al_wrap((colon + 1n)), eol);
            const vhi = trimRightIdx(raw, vlo, eol);
            const v = ((vlo < vhi) ? al_sub(raw, vlo, vhi) : "");
            if (acc.has(k)) {
              if ((al_truthy(strict) && al_equal(k, "host"))) {
                return null;
              } else {
                return parseHeadersLoop(raw, nextPos, n, acc, mapPut(dups, k, cons(v, (dups.has(k) ? dups.get(k) : null))), al_wrap((ndups + 1n)), strict);
              }
            } else {
              return parseHeadersLoop(raw, nextPos, n, mapPut(acc, k, v), dups, ndups, strict);
            }
          }
        }
      }
    }
  }

  /** Returns a canonical static method string when raw[lo..hi) matches a common HTTP method. */
  // local
  function internMethod(raw: string, lo: bigint, hi: bigint): string {
    const n = al_wrap((hi - lo));
    if (((n === 3n) && al_truthy(stringEqAt(raw, lo, "GET")))) {
      return "GET";
    } else if (((n === 4n) && al_truthy(stringEqAt(raw, lo, "POST")))) {
      return "POST";
    } else if (((n === 4n) && al_truthy(stringEqAt(raw, lo, "HEAD")))) {
      return "HEAD";
    } else if (((n === 3n) && al_truthy(stringEqAt(raw, lo, "PUT")))) {
      return "PUT";
    } else if (((n === 6n) && al_truthy(stringEqAt(raw, lo, "DELETE")))) {
      return "DELETE";
    } else {
      return al_sub(raw, lo, hi);
    }
  }

  /** Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0. */
  // local
  function internVersion(raw: string, lo: bigint, hi: bigint): string {
    const n = al_wrap((hi - lo));
    if (((n === 8n) && al_truthy(stringEqAt(raw, lo, "HTTP/1.1")))) {
      return "HTTP/1.1";
    } else if (((n === 8n) && al_truthy(stringEqAt(raw, lo, "HTTP/1.0")))) {
      return "HTTP/1.0";
    } else {
      return al_sub(raw, lo, hi);
    }
  }

  /** Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit. */
  // local
  function http1VersionRangeP(raw: string, lo: bigint, hi: bigint): boolean {
    return (
      (al_wrap((hi - lo)) === 8n)
        ? (
          al_truthy(stringEqAt(raw, lo, "HTTP/1."))
            ? (() => {
              const d = al_at(raw, al_wrap((lo + 7n)));
              return (al_bool((d >= 48n)) && al_bool((d <= 57n)));
            })()
            : null
        )
        : null
    );
  }

  /**
   * Parses a request line in place, recognizing literal GET/HEAD without scanning their method token.
   * Other methods still require a token, and all targets and versions receive the same checks.
   */
  // local
  function parseRequestLineRange(raw: string, start: bigint, n: bigint): ReqLine {
    const known = (al_truthy(stringEqAt(raw, start, "GET ")) ? "GET" : (al_truthy(stringEqAt(raw, start, "HEAD ")) ? "HEAD" : null));
    const sp1 = ((known === null) ? bytesFindByte(raw, start, 32n) : al_wrap((start + al_len(known))));
    if (((sp1 <= start) || (sp1 >= n))) {
      return [sym("err"), "bad request line", "", "", ""];
    } else {
      const sp2 = bytesFindByte(raw, al_wrap((sp1 + 1n)), 32n);
      if (((sp2 <= al_wrap((sp1 + 1n))) || (al_wrap((sp2 + 1n)) >= n))) {
        return [sym("err"), "bad request line", "", "", ""];
      } else {
        const tlo = al_wrap((sp1 + 1n));
        if ((!(((!(known === null)) || al_truthy(tokenRangeP(raw, start, sp1))) &&
          al_truthy(atomLoop(raw, tlo, sp2)) &&
          al_truthy(http1VersionRangeP(raw, al_wrap((sp2 + 1n)), n))))) {
          return [sym("err"), "bad request line", "", "", ""];
        } else {
          const method = ((known === null) ? internMethod(raw, start, sp1) : known);
          const qidx = bytesFindByte(raw, tlo, 63n);
          const hasQ = (al_bool((qidx >= tlo)) && al_bool((qidx < sp2)));
          const path = (al_truthy(hasQ) ? al_sub(raw, tlo, qidx) : al_sub(raw, tlo, sp2));
          const query = (al_truthy(hasQ) ? al_sub(raw, al_wrap((qidx + 1n)), sp2) : "");
          const version = internVersion(raw, al_wrap((sp2 + 1n)), n);
          return [sym("ok"), method, path, query, version];
        }
      }
    }
  }

  /** Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 ""). */
  // local
  function parseStatusLine(line: string): StatusLine {
    const n = al_len(line);
    const sp1 = bytesFindByte(line, 0n, 32n);
    if ((sp1 <= 0n)) {
      return [sym("err"), "bad status line", 0n, ""];
    } else {
      const version = al_sub(line, 0n, sp1);
      const sp2 = bytesFindByte(line, al_wrap((sp1 + 1n)), 32n);
      const codeStr = ((sp2 >= 0n) ? al_sub(line, al_wrap((sp1 + 1n)), sp2) : al_sub(line, al_wrap((sp1 + 1n)), n));
      const reason = (((sp2 >= 0n) && (al_wrap((sp2 + 1n)) < n)) ? al_sub(line, al_wrap((sp2 + 1n)), n) : "");
      const code = parseNonnegInt(codeStr);
      if (((code < 100n) || (code > 999n))) {
        return [sym("err"), "invalid status code", 0n, ""];
      } else {
        return [sym("ok"), version, code, reason];
      }
    }
  }

  /** Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower. */
  // local
  function headerHasTokenCiLoop(val: string, pos: bigint, n: bigint, targetLower: string): boolean {
    if ((pos >= n)) {
      return null;
    } else {
      const comma = bytesFindByte(val, pos, 44n);
      const segEnd = ((comma >= 0n) ? comma : n);
      const lo = trimLeftIdx(val, pos, segEnd);
      const hi = trimRightIdx(val, lo, segEnd);
      if (al_truthy(eqCiSliceP(val, lo, hi, targetLower))) {
        return true;
      } else if ((comma < 0n)) {
        return null;
      } else {
        return headerHasTokenCiLoop(val, al_wrap((comma + 1n)), n, targetLower);
      }
    }
  }

  /** Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive). */
  // local
  function headerHasTokenCiP(val: string, targetLower: string): boolean {
    return headerHasTokenCiLoop(val, 0n, al_len(val), targetLower);
  }

  /** Determines whether an HTTP connection should be kept alive given version and lowercased headers. */
  // local
  function shouldKeepAliveP(version: string, headers: ReadonlyMap<string, string>): boolean {
    const conn = (headers.has("connection") ? headers.get("connection") : "");
    if ((al_len(conn) === 0n)) {
      return al_bool((!(al_equal(version, "HTTP/1.0"))));
    } else if ((al_equal(conn, "keep-alive") || al_equal(conn, "Keep-Alive"))) {
      return true;
    } else if ((al_equal(conn, "close") || al_equal(conn, "Close"))) {
      return null;
    } else if (al_truthy(headerHasTokenCiP(conn, "close"))) {
      return null;
    } else if (al_equal(version, "HTTP/1.0")) {
      return headerHasTokenCiP(conn, "keep-alive");
    } else {
      return true;
    }
  }

  /** Accepts URI unreserved and sub-delimiter bytes; duplicate Host lines are rejected separately. */
  // local
  function hostNameByteP(b: bigint): boolean {
    return (
      (al_bool((b >= 65n)) && al_bool((b <= 90n))) ||
      (
        (al_bool((b >= 97n)) && al_bool((b <= 122n))) ||
        (
          (al_bool((b >= 48n)) && al_bool((b <= 57n))) ||
          (
            al_bool((b === 45n)) ||
            (
              al_bool((b === 46n)) ||
              (
                al_bool((b === 95n)) ||
                (
                  al_bool((b === 126n)) ||
                  (
                    al_bool((b === 33n)) ||
                    (
                      al_bool((b === 36n)) ||
                      (
                        al_bool((b === 38n)) ||
                        (
                          al_bool((b === 39n)) ||
                          (
                            al_bool((b === 40n)) ||
                            (
                              al_bool((b === 41n)) ||
                              (
                                al_bool((b === 42n)) ||
                                (
                                  al_bool((b === 43n)) ||
                                  (al_bool((b === 44n)) || (al_bool((b === 59n)) || al_bool((b === 61n))))
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    );
  }

  /** Validates a URI registered name in place, including well-formed percent escapes. */
  // local
  function hostNameLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else {
      const b = al_at(s, i);
      if (al_truthy(hostNameByteP(b))) {
        return hostNameLoop(s, al_wrap((i + 1n)), n);
      } else if ((b === 37n)) {
        return (
          (al_wrap((i + 2n)) < n)
            ? (
              (hexDigitVal(al_at(s, al_wrap((i + 1n)))) >= 0n)
                ? (
                  (hexDigitVal(al_at(s, al_wrap((i + 2n)))) >= 0n)
                    ? hostNameLoop(s, al_wrap((i + 3n)), n)
                    : null
                )
                : null
            )
            : null
        );
      } else {
        return null;
      }
    }
  }

  /** Checks a URI port's decimal syntax without imposing a machine-integer limit on the grammar. */
  // local
  function hostPortLoop(s: string, i: bigint, n: bigint): boolean {
    return (
      (i >= n)
        ? true
        : (() => {
          const b = al_at(s, i);
          return ((b >= 48n) ? ((b <= 57n) ? hostPortLoop(s, al_wrap((i + 1n)), n) : null) : null);
        })()
    );
  }

  /** Checks the nonempty address suffix of an IPvFuture literal. */
  // local
  function hostFutureAddressLoop(s: string, i: bigint, end: bigint): boolean {
    return (
      (i >= end)
        ? true
        : (() => {
          const b = al_at(s, i);
          return (
            al_truthy(al_or(hostNameByteP(b), () => al_bool((b === 58n))))
              ? hostFutureAddressLoop(s, al_wrap((i + 1n)), end)
              : null
          );
        })()
    );
  }

  /** Checks the hex version before the separating dot in a bracketed IPvFuture literal. */
  // local
  function hostFutureVersionLoop(s: string, i: bigint, end: bigint): boolean {
    return (
      (i < end)
        ? (() => {
          const b = al_at(s, i);
          if ((hexDigitVal(b) >= 0n)) {
            return hostFutureVersionLoop(s, al_wrap((i + 1n)), end);
          } else if ((b === 46n)) {
            return (
              (i > 2n)
                ? ((al_wrap((i + 1n)) < end) ? hostFutureAddressLoop(s, al_wrap((i + 1n)), end) : null)
                : null
            );
          } else {
            return null;
          }
        })()
        : null
    );
  }

  /** Reuses TLS's IPv6 parser via exact IP identity matching rather than accepting malformed literals. */
  // local
  function hostIpLiteralP(s: string, end: bigint): boolean {
    const first = al_at(s, 1n);
    if (((first === 86n) || (first === 118n))) {
      return hostFutureVersionLoop(s, 2n, end);
    } else {
      const literal = al_sub(s, 0n, al_wrap((end + 1n)));
      return (
        (bytesFindByte(literal, 1n, 58n) >= 0n)
          ? tls.acrTlsHostnameMatch(literal, [literal], "", true)
          : null
      );
    }
  }

  /** Detects an explicit target authority, for which an empty Host field is not valid. */
  // local
  function targetAuthorityP(method: string, path: string): boolean {
    return (
      al_equal(method, "CONNECT")
        ? true
        : (
          (!(al_truthy(startsWithP(path, "/"))))
            ? (() => {
              const colon = bytesFindByte(path, 0n, 58n);
              const first = al_wrap((colon + 3n));
              return (
                (colon > 0n)
                  ? (
                    al_truthy(stringEqAt(path, colon, "://"))
                      ? (al_bool((first < al_len(path))) && al_bool((!(al_at(path, first) === 47n))))
                      : null
                  )
                  : null
              );
            })()
            : null
        )
    );
  }

  /**
   * Validates the single Host field. HTTP/1.0 may omit it, and a target with no authority
   * may carry an explicitly empty value. The header parser has already removed outer OWS.
   */
  // local
  function requestHostOkP(version: string, method: string, path: string, headers: ReadonlyMap<string, string>): boolean {
    const host = headers.get("host");
    if ((host === null)) {
      return al_equal(version, "HTTP/1.0");
    } else {
      const n = al_len(host);
      if ((n === 0n)) {
        return al_bool((!(al_truthy(targetAuthorityP(method, path)))));
      } else if ((al_at(host, 0n) === 91n)) {
        const end = bytesFindByte(host, 1n, 93n);
        const after = al_wrap((end + 1n));
        return (
          (end > 1n)
            ? (
              al_truthy(hostIpLiteralP(host, end))
                ? (
                  (after === n)
                    ? true
                    : ((al_at(host, after) === 58n) ? hostPortLoop(host, al_wrap((after + 1n)), n) : null)
                )
                : null
            )
            : null
        );
      } else {
        const colon = bytesFindByte(host, 0n, 58n);
        const end = ((colon < 0n) ? n : colon);
        return (
          (end > 0n)
            ? (
              al_truthy(hostNameLoop(host, 0n, end))
                ? ((end === n) ? true : hostPortLoop(host, al_wrap((end + 1n)), n))
                : null
            )
            : null
        );
      }
    }
  }

  /**
   * Finds the delimiter from a pipeline cursor without copying the head. The returned start belongs
   * to the returned buffer: a split read compacts the unread suffix before appending new bytes.
   */
  // local
  /** @caps !io */
  function readHeaderRange(fd: bigint, buf: string, start: bigint, maxBytes: bigint, timeoutMs: bigint, scanFrom: bigint): [string, string, bigint, bigint] {
    const blen = al_len(buf);
    const pending = al_wrap((blen - start));
    const idx = ((pending === 0n) ? -1n : stringFind(buf, "\r\n\r\n", scanFrom));
    if ((idx >= 0n)) {
      if ((al_wrap((idx - start)) > maxBytes)) {
        return [sym("too-large"), "header too large", 0n, 0n];
      } else {
        return [sym("ok"), buf, idx, start];
      }
    } else if ((pending >= al_wrap((maxBytes + 4n)))) {
      return [sym("too-large"), "header too large", 0n, 0n];
    } else {
      const rem = al_wrap((al_wrap((maxBytes + 4n)) - pending));
      const want = ((rem < 4096n) ? rem : 4096n);
      const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
      if ((chunk === null)) {
        return [sym("timeout"), "header read timeout", 0n, 0n];
      } else if ((al_len(chunk) === 0n)) {
        if ((pending === 0n)) {
          return [sym("eof"), "clean eof", 0n, 0n];
        } else {
          return [sym("eof-partial"), "unexpected eof in headers", 0n, 0n];
        }
      } else if ((pending === 0n)) {
        return readHeaderRange(fd, chunk, 0n, maxBytes, timeoutMs, 0n);
      } else {
        const nextBuf = (((start === 0n) ? buf : al_sub(buf, start, blen)) + chunk);
        const nextScan = ((pending > 3n) ? al_wrap((pending - 3n)) : 0n);
        return readHeaderRange(fd, nextBuf, 0n, maxBytes, timeoutMs, nextScan);
      }
    }
  }

  /** Extracts the body or pipeline bytes after the delimiter, sharing the empty string when possible. */
  // local
  function afterHeader(buf: string, idx: bigint): string {
    const start = al_wrap((idx + 4n));
    const n = al_len(buf);
    if ((start === n)) {
      return "";
    } else {
      return al_sub(buf, start, n);
    }
  }

  /** Materializes both parts for consumers that need an independent header string. */
  // local
  /** @caps !io */
  function readHeaderBlock(fd: bigint, buf: string, maxBytes: bigint, timeoutMs: bigint, scanFrom: bigint): RdRes {
    const hr = readHeaderRange(fd, buf, 0n, maxBytes, timeoutMs, scanFrom);
    if (al_eq(al_at(hr, 0n), sym("ok"))) {
      return [sym("ok"), al_sub((al_at(hr, 1n)), 0n, al_at(hr, 2n)), afterHeader(al_at(hr, 1n), al_at(hr, 2n))];
    } else {
      return [al_at(hr, 0n), al_at(hr, 1n), ""];
    }
  }

  /** Reads remaining bytes into reversed chunk list until exactly want bytes are collected. */
  // local
  /** @caps !io */
  function readExactLoop(fd: bigint, want: bigint, got: bigint, timeoutMs: bigint, chunks: readonly string[]): RdRes {
    if ((got >= want)) {
      return [sym("ok"), bytesConcat(reverse(chunks)), ""];
    } else {
      const rem = al_wrap((want - got));
      const ask = ((rem < 16384n) ? rem : 16384n);
      const chunk = net.acrTcpReadOpt(fd, ask, timeoutMs);
      if (((chunk === null) || (al_len(chunk) === 0n))) {
        return [sym("err"), "unexpected eof or timeout reading body", ""];
      } else {
        return readExactLoop(fd, want, al_wrap((got + al_len(chunk))), timeoutMs, cons(chunk, chunks));
      }
    }
  }

  /** Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail ""). */
  // local
  /** @caps !io */
  function readExactBody(fd: bigint, buf: string, want: bigint, timeoutMs: bigint): RdRes {
    const blen = al_len(buf);
    if ((want <= 0n)) {
      return [sym("ok"), "", buf];
    } else if ((blen >= want)) {
      return [sym("ok"), al_sub(buf, 0n, want), al_sub(buf, want, blen)];
    } else if ((blen === 0n)) {
      return readExactLoop(fd, want, 0n, timeoutMs, null);
    } else {
      return readExactLoop(fd, want, blen, timeoutMs, [buf]);
    }
  }

  /** Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail ""). */
  // local
  /** @caps !io */
  function readLineCrlf(fd: bigint, buf: string, maxLine: bigint, timeoutMs: bigint, scanFrom: bigint): RdRes {
    const idx = stringFind(buf, "\r\n", scanFrom);
    if ((idx >= 0n)) {
      if ((idx > maxLine)) {
        return [sym("err"), "line too long", ""];
      } else {
        return [sym("ok"), al_sub(buf, 0n, idx), al_sub(buf, al_wrap((idx + 2n)), al_len(buf))];
      }
    } else {
      const blen = al_len(buf);
      if ((blen >= al_wrap((maxLine + 2n)))) {
        return [sym("err"), "line too long", ""];
      } else {
        const rem = al_wrap((al_wrap((maxLine + 2n)) - blen));
        const want = ((rem < 1024n) ? rem : 1024n);
        const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
        if (((chunk === null) || (al_len(chunk) === 0n))) {
          return [sym("err"), "unexpected eof or timeout reading line", ""];
        } else {
          const nextBuf = ((blen === 0n) ? chunk : (buf + chunk));
          const nextScan = ((blen > 1n) ? al_wrap((blen - 1n)) : 0n);
          return readLineCrlf(fd, nextBuf, maxLine, timeoutMs, nextScan);
        }
      }
    }
  }

  /**
   * Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
   * Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
   * cannot end at a different offset for a recipient that honors bare LF.
   */
  // local
  /** @caps !io */
  function consumeTrailers(fd: bigint, buf: string, timeoutMs: bigint, maxLines: bigint): RdRes {
    if ((maxLines <= 0n)) {
      return [sym("err"), "too many trailer lines", ""];
    } else {
      const lr = readLineCrlf(fd, buf, 8192n, timeoutMs, 0n);
      if ((!(al_eq(al_at(lr, 0n), sym("ok"))))) {
        return lr;
      } else {
        const line = al_at(lr, 1n);
        const rest = al_at(lr, 2n);
        if ((al_len(line) === 0n)) {
          return [sym("ok"), "", rest];
        } else if ((!(al_truthy(noCtlLoop(line, 0n, al_len(line)))))) {
          return [sym("err"), "invalid trailer line", ""];
        } else {
          return consumeTrailers(fd, rest, timeoutMs, al_wrap((maxLines - 1n)));
        }
      }
    }
  }

  /**
   * Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
   * #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
   */
  // local
  /** @caps !io */
  function readChunkedLoop(fd: bigint, buf: string, maxBody: bigint, timeoutMs: bigint, total: bigint, parts: readonly string[]): RdRes {
    const lr = readLineCrlf(fd, buf, 1024n, timeoutMs, 0n);
    if ((!(al_eq(al_at(lr, 0n), sym("ok"))))) {
      return lr;
    } else {
      const szLine = al_at(lr, 1n);
      const buf1 = al_at(lr, 2n);
      const sz = parseHexInt(szLine);
      if ((sz < 0n)) {
        return [sym("err"), "invalid chunk size", ""];
      } else if ((sz === 0n)) {
        const tr = consumeTrailers(fd, buf1, timeoutMs, 64n);
        if ((!(al_eq(al_at(tr, 0n), sym("ok"))))) {
          return tr;
        } else {
          return [sym("ok"), bytesConcat(reverse(parts)), al_at(tr, 2n)];
        }
      } else if ((sz > al_wrap((1152921504606846975n - total)))) {
        return [sym("err"), "chunk size overflow", ""];
      } else if ((sz > al_wrap((maxBody - total)))) {
        return [sym("body-too-large"), "chunked body too large", ""];
      } else {
        const br = readExactBody(fd, buf1, sz, timeoutMs);
        if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
          return br;
        } else {
          const chunkData = al_at(br, 1n);
          const buf2 = al_at(br, 2n);
          const cr = readExactBody(fd, buf2, 2n, timeoutMs);
          if ((!(al_eq(al_at(cr, 0n), sym("ok"))))) {
            return cr;
          } else if ((!(al_equal(al_at(cr, 1n), "\r\n")))) {
            return [sym("err"), "missing chunk CRLF", ""];
          } else {
            return readChunkedLoop(fd, al_at(cr, 2n), maxBody, timeoutMs, al_wrap((total + sz)), cons(chunkData, parts));
          }
        }
      }
    }
  }

  /** Reads all remaining bytes from fd until clean EOF, bounded by max-body. */
  // local
  /** @caps !io */
  function readUntilEofLoop(fd: bigint, maxBody: bigint, timeoutMs: bigint, total: bigint, chunks: readonly string[]): RdRes {
    if ((total >= maxBody)) {
      return [sym("err"), "body too large", ""];
    } else {
      const rem = al_wrap((maxBody - total));
      const ask = ((rem < 16384n) ? rem : 16384n);
      const chunk = net.acrTcpReadOpt(fd, ask, timeoutMs);
      if ((chunk === null)) {
        return [sym("err"), "timeout reading body", ""];
      } else if ((al_len(chunk) === 0n)) {
        return [sym("ok"), bytesConcat(reverse(chunks)), ""];
      } else {
        return readUntilEofLoop(fd, maxBody, timeoutMs, al_wrap((total + al_len(chunk))), cons(chunk, chunks));
      }
    }
  }

  /** Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely). */
  // local
  /** @caps !io */
  function tlsChunkDeadline(timeoutMs: bigint): bigint {
    if ((timeoutMs < 0n)) {
      return -1n;
    } else {
      return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
    }
  }

  /** Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired. */
  // local
  /** @caps !io */
  function tlsChunkMsLeft(deadlineNs: bigint): bigint {
    if ((deadlineNs < 0n)) {
      return -1n;
    } else {
      const left = al_wrap((deadlineNs - sysTimeNs()));
      if ((left <= 0n)) {
        return 0n;
      } else {
        return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
      }
    }
  }

  /**
   * Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
   * inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
   * stream, so it must keep the reader going rather than close the request like an authenticated
   * close_notify would.
   */
  // local
  /** @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) */
  function tlsReadChunkLoop(conn: tls.Tlsconnection, deadlineNs: bigint, remEmpty: bigint): P {
    const rd = tls.acrTlsRead(conn, tlsChunkMsLeft(deadlineNs));
    if ((rd === null)) {
      return null;
    } else if (al_eq(tail(rd), sym("eof"))) {
      return cons(head(rd), "");
    } else if ((!stringp(tail(rd)))) {
      return null;
    } else if ((al_len(tail(rd)) === 0n)) {
      if ((remEmpty <= 0n)) {
        return null;
      } else {
        return tlsReadChunkLoop(head(rd), deadlineNs, al_wrap((remEmpty - 1n)));
      }
    } else {
      return cons(head(rd), tail(rd));
    }
  }

  /**
   * Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
   * means authenticated close_notify EOF (never an empty record).
   */
  // local
  /** @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) */
  function tlsReadChunk(conn: tls.Tlsconnection, timeoutMs: bigint): P {
    return tlsReadChunkLoop(conn, tlsChunkDeadline(timeoutMs), 16n);
  }

  /** Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes. */
  // local
  /** @caps !io */
  function tlsReadHeaderBlock(conn: tls.Tlsconnection, buf: string, maxBytes: bigint, timeoutMs: bigint, scanFrom: bigint): TlsHdrRes {
    const blen = al_len(buf);
    if ((blen === 0n)) {
      const rd = tlsReadChunk(conn, timeoutMs);
      if ((rd === null)) {
        return TlsHdrErr(conn, sym("timeout"), "header read timeout");
      } else if ((al_len(tail(rd)) === 0n)) {
        return TlsHdrErr(head(rd), sym("eof"), "clean eof");
      } else {
        return tlsReadHeaderBlock(head(rd), tail(rd), maxBytes, timeoutMs, 0n);
      }
    } else {
      const idx = stringFind(buf, "\r\n\r\n", scanFrom);
      if ((idx >= 0n)) {
        if ((idx > maxBytes)) {
          return TlsHdrErr(conn, sym("too-large"), "header too large");
        } else {
          const after = al_wrap((idx + 4n));
          return TlsHdrOk(conn, al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen)));
        }
      } else if ((blen >= al_wrap((maxBytes + 4n)))) {
        return TlsHdrErr(conn, sym("too-large"), "header too large");
      } else {
        const rd = tlsReadChunk(conn, timeoutMs);
        if ((rd === null)) {
          return TlsHdrErr(conn, sym("timeout"), "header read timeout");
        } else if ((al_len(tail(rd)) === 0n)) {
          return TlsHdrErr(head(rd), sym("eof-partial"), "unexpected eof in headers");
        } else {
          const nextBuf = (buf + tail(rd));
          const nextScan = ((blen > 3n) ? al_wrap((blen - 3n)) : 0n);
          return tlsReadHeaderBlock(head(rd), nextBuf, maxBytes, timeoutMs, nextScan);
        }
      }
    }
  }

  /** Reads remaining TLS bytes into reversed chunk list until at least want bytes are collected. */
  // local
  /** @caps !io */
  function tlsReadExactLoop(conn: tls.Tlsconnection, want: bigint, got: bigint, timeoutMs: bigint, chunks: readonly string[]): TlsBufRes {
    if ((got >= want)) {
      const joined = bytesConcat(reverse(chunks));
      const jlen = al_len(joined);
      return TlsBufOk(conn, al_sub(joined, 0n, want), ((jlen === want) ? "" : al_sub(joined, want, jlen)));
    } else {
      const rd = tlsReadChunk(conn, timeoutMs);
      if ((rd === null)) {
        return TlsBufErr(conn, "unexpected eof or timeout reading body");
      } else if ((al_len(tail(rd)) === 0n)) {
        return TlsBufErr(head(rd), "unexpected eof reading body");
      } else {
        return tlsReadExactLoop(head(rd), want, al_wrap((got + al_len(tail(rd)))), timeoutMs, cons(tail(rd), chunks));
      }
    }
  }

  /** Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes. */
  // local
  /** @caps !io */
  function tlsReadExactBody(conn: tls.Tlsconnection, buf: string, want: bigint, timeoutMs: bigint): TlsBufRes {
    const blen = al_len(buf);
    if ((want <= 0n)) {
      return TlsBufOk(conn, "", buf);
    } else if ((blen >= want)) {
      return TlsBufOk(conn, al_sub(buf, 0n, want), al_sub(buf, want, blen));
    } else if ((blen === 0n)) {
      return tlsReadExactLoop(conn, want, 0n, timeoutMs, null);
    } else {
      return tlsReadExactLoop(conn, want, blen, timeoutMs, [buf]);
    }
  }

  /** Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes. */
  // local
  /** @caps !io */
  function tlsReadLineCrlf(conn: tls.Tlsconnection, buf: string, maxLine: bigint, timeoutMs: bigint, scanFrom: bigint): TlsBufRes {
    const idx = stringFind(buf, "\r\n", scanFrom);
    if ((idx >= 0n)) {
      if ((idx > maxLine)) {
        return TlsBufErr(conn, "line too long");
      } else {
        return TlsBufOk(conn, al_sub(buf, 0n, idx), al_sub(buf, al_wrap((idx + 2n)), al_len(buf)));
      }
    } else {
      const blen = al_len(buf);
      if ((blen >= al_wrap((maxLine + 2n)))) {
        return TlsBufErr(conn, "line too long");
      } else {
        const rd = tlsReadChunk(conn, timeoutMs);
        if ((rd === null)) {
          return TlsBufErr(conn, "unexpected eof or timeout reading line");
        } else if ((al_len(tail(rd)) === 0n)) {
          return TlsBufErr(head(rd), "unexpected eof reading line");
        } else {
          const nextBuf = ((blen === 0n) ? tail(rd) : (buf + tail(rd)));
          const nextScan = ((blen > 1n) ? al_wrap((blen - 1n)) : 0n);
          return tlsReadLineCrlf(head(rd), nextBuf, maxLine, timeoutMs, nextScan);
        }
      }
    }
  }

  /** Consumes trailing chunked headers over TLS until an empty CRLF line. */
  // local
  /** @caps !io */
  function tlsConsumeTrailers(conn: tls.Tlsconnection, buf: string, timeoutMs: bigint, maxLines: bigint): TlsBufRes {
    if ((maxLines <= 0n)) {
      return TlsBufErr(conn, "too many trailer lines");
    } else {
      const __xar_m = tlsReadLineCrlf(conn, buf, 8192n, timeoutMs, 0n);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsBufErr")) {
        const c1 = __xar_m.conn;
        const msg = __xar_m.detail;
        return TlsBufErr(c1, msg);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsBufTooLarge")) {
        const c1 = __xar_m.conn;
        const msg = __xar_m.detail;
        return TlsBufTooLarge(c1, msg);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsBufOk")) {
        const c1 = __xar_m.conn;
        const line = __xar_m.data;
        const rest = __xar_m.rest;
        if ((al_len(line) === 0n)) {
          return TlsBufOk(c1, "", rest);
        } else if ((!(al_truthy(noCtlLoop(line, 0n, al_len(line)))))) {
          return TlsBufErr(c1, "invalid trailer line");
        } else {
          return tlsConsumeTrailers(c1, rest, timeoutMs, al_wrap((maxLines - 1n)));
        }
      }
      return null;
    }
  }

  /**
   * Reads HTTP/1.1 chunked transfer-encoded body chunks over TLS 1.3.
   * Checks 61-bit sum wrap before max-body - total and distinguishes body-too-large (413) from parse errors.
   */
  // local
  /** @caps !io */
  function tlsReadChunkedLoop(conn: tls.Tlsconnection, buf: string, maxBody: bigint, timeoutMs: bigint, total: bigint, parts: readonly string[]): TlsBufRes {
    const __xar_m = tlsReadLineCrlf(conn, buf, 1024n, timeoutMs, 0n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsBufErr")) {
      const c1 = __xar_m.conn;
      const msg = __xar_m.detail;
      return TlsBufErr(c1, msg);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsBufTooLarge")) {
      const c1 = __xar_m.conn;
      const msg = __xar_m.detail;
      return TlsBufTooLarge(c1, msg);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsBufOk")) {
      const c1 = __xar_m.conn;
      const szLine = __xar_m.data;
      const buf1 = __xar_m.rest;
      const sz = parseHexInt(szLine);
      if ((sz < 0n)) {
        return TlsBufErr(c1, "invalid chunk size");
      } else if ((sz === 0n)) {
        const __xar_m_2 = tlsConsumeTrailers(c1, buf1, timeoutMs, 64n);
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
          const c2 = __xar_m_2.conn;
          const msg = __xar_m_2.detail;
          return TlsBufErr(c2, msg);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
          const c2 = __xar_m_2.conn;
          const msg = __xar_m_2.detail;
          return TlsBufTooLarge(c2, msg);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
          const c2 = __xar_m_2.conn;
          const rest = __xar_m_2.rest;
          return TlsBufOk(c2, bytesConcat(reverse(parts)), rest);
        }
        return null;
      } else if ((sz > al_wrap((1152921504606846975n - total)))) {
        return TlsBufErr(c1, "chunk size overflow");
      } else if ((sz > al_wrap((maxBody - total)))) {
        return TlsBufTooLarge(c1, "chunked body too large");
      } else {
        const __xar_m_2 = tlsReadExactBody(c1, buf1, sz, timeoutMs);
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
          const c2 = __xar_m_2.conn;
          const msg = __xar_m_2.detail;
          return TlsBufErr(c2, msg);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
          const c2 = __xar_m_2.conn;
          const msg = __xar_m_2.detail;
          return TlsBufTooLarge(c2, msg);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
          const c2 = __xar_m_2.conn;
          const chunkData = __xar_m_2.data;
          const buf2 = __xar_m_2.rest;
          const __xar_m_3 = tlsReadExactBody(c2, buf2, 2n, timeoutMs);
          if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "TlsBufErr")) {
            const c3 = __xar_m_3.conn;
            const msg = __xar_m_3.detail;
            return TlsBufErr(c3, msg);
          }
          if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "TlsBufTooLarge")) {
            const c3 = __xar_m_3.conn;
            const msg = __xar_m_3.detail;
            return TlsBufTooLarge(c3, msg);
          }
          if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "TlsBufOk")) {
            const c3 = __xar_m_3.conn;
            const crlf = __xar_m_3.data;
            const buf3 = __xar_m_3.rest;
            if ((!(al_equal(crlf, "\r\n")))) {
              return TlsBufErr(c3, "missing chunk CRLF");
            } else {
              return tlsReadChunkedLoop(c3, buf3, maxBody, timeoutMs, al_wrap((total + sz)), cons(chunkData, parts));
            }
          }
          return null;
        }
        return null;
      }
    }
    return null;
  }

  /** Reads all remaining TLS application data until authenticated close_notify EOF, bounded by max-body. */
  // local
  /** @caps !io */
  function tlsReadUntilEofLoop(conn: tls.Tlsconnection, maxBody: bigint, timeoutMs: bigint, total: bigint, chunks: readonly string[]): TlsBufRes {
    if ((total >= maxBody)) {
      return TlsBufTooLarge(conn, "body too large");
    } else {
      const rd = tlsReadChunk(conn, timeoutMs);
      if ((rd === null)) {
        return TlsBufErr(conn, "timeout reading body");
      } else if ((al_len(tail(rd)) === 0n)) {
        return TlsBufOk(head(rd), bytesConcat(reverse(chunks)), "");
      } else {
        const c1 = head(rd);
        const d1 = tail(rd);
        if ((al_wrap((total + al_len(d1))) > maxBody)) {
          return TlsBufTooLarge(c1, "body too large");
        } else {
          return tlsReadUntilEofLoop(c1, maxBody, timeoutMs, al_wrap((total + al_len(d1))), cons(d1, chunks));
        }
      }
    }
  }

  /** Builds an HTTP response map with :status, :headers, and :body fields. */
  export function acrHttpResponse<K, U, V>(status: bigint, headers: ReadonlyMap<K, U> | null, body: string): ReadonlyMap<string, V> {
    return hrec(new Map([
      [sym(":status"), status],
      [sym(":headers"), (mapp(headers) ? headers : new Map())],
      [sym(":body"), (stringp(body) ? body : "")]
    ]));
  }

  /** Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8. */
  export function acrHttpJson<V>(status: bigint, body: string): ReadonlyMap<string, V> {
    return acrHttpResponse(status, new Map([["content-type", "application/json; charset=utf-8"]]), body);
  }

  /** Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8. */
  export function acrHttpText<V>(status: bigint, body: string): ReadonlyMap<string, V> {
    return acrHttpResponse(status, new Map([["content-type", "text/plain; charset=utf-8"]]), body);
  }

  /** Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection. */
  // local
  function stripCrlfLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const c = al_at(s, i);
      if (((c === 13n) || (c === 10n) || (c === 0n))) {
        return stripCrlfLoop(s, al_wrap((i + 1n)), n, acc);
      } else {
        return stripCrlfLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(c), acc));
      }
    }
  }

  /**
   * Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
   * bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
   */
  // local
  function sanitizeHdrStr(s: string): string {
    if (((bytesFindByte(s, 0n, 13n) < 0n) &&
      (bytesFindByte(s, 0n, 10n) < 0n) &&
      (bytesFindByte(s, 0n, 0n) < 0n))) {
      return s;
    } else {
      return stripCrlfLoop(s, 0n, al_len(s), null);
    }
  }

  /**
   * Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
   * cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
   */
  // local
  function formatCookiesLoop<C>(ks: string, cookies0: C, acc: readonly string[]): readonly string[] {
    const cookies = ((0n === 1n) ? sym("cs") : cookies0);
    if (pairp(cookies)) {
      return formatCookiesLoop(ks, tail(cookies), cons((ks + ": " + sanitizeHdrStr(al_str(head(cookies))) + "\r\n"), acc));
    } else {
      return acc;
    }
  }

  /**
   * Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
   * Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
   */
  // local
  function formatHeadersTracked<K, U>(hdrs: ReadonlyMap<K, U>, keys: readonly K[], acc: readonly string[], hasCl: boolean, hasConn: boolean, hasTe: boolean, hasHost: boolean, dropCl: boolean, dropTe: boolean): HdrState {
    if ((keys === null)) {
      return [acc, hasCl, hasConn, hasTe, hasHost];
    } else {
      const k0 = head(keys);
      const name = trimOws(al_str(k0));
      const n = al_len(name);
      const cl = ((n === 14n) ? eqCiSliceP(name, 0n, 14n, "content-length") : null);
      const te = ((n === 17n) ? eqCiSliceP(name, 0n, 17n, "transfer-encoding") : null);
      if (((al_truthy(cl) && (al_truthy(dropCl) || al_truthy(hasCl))) ||
        (al_truthy(te) && al_truthy(dropTe)) ||
        (!(al_truthy(tokenRangeP(name, 0n, n)))))) {
        return formatHeadersTracked(hdrs, tail(keys), acc, hasCl, hasConn, hasTe, hasHost, dropCl, dropTe);
      } else {
        const v = ((0n === 1n) ? sym("v") : hdrs.get(k0));
        const lines = (
          ((n === 10n) &&
            al_truthy(eqCiSliceP(name, 0n, 10n, "set-cookie")) &&
            ((v === null) || pairp(v)))
            ? formatCookiesLoop(name, v, acc)
            : cons((name + ": " + sanitizeHdrStr(al_str(v)) + "\r\n"), acc)
        );
        return formatHeadersTracked(hdrs, tail(keys), lines, (al_truthy(hasCl) ? hasCl : cl), (al_truthy(hasConn) ? hasConn : ((n === 10n) ? eqCiSliceP(name, 0n, 10n, "connection") : null)), (al_truthy(hasTe) ? hasTe : te), (al_truthy(hasHost) ? hasHost : ((n === 4n) ? eqCiSliceP(name, 0n, 4n, "host") : null)), dropCl, dropTe);
      }
    }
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
      const name = trimOws(al_str(k0));
      if (((al_len(name) === 10n) &&
        al_truthy(eqCiSliceP(name, 0n, 10n, "connection")) &&
        al_truthy(headerHasTokenCiP(sanitizeHdrStr(al_str(hdrs.get(k0))), "close")))) {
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
    const hdrs = resp.get(sym(":headers"));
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
    const status0 = resp.get(sym(":status"));
    const status = (((status0 === null) && (!resp.has(sym(":status")))) ? 200n : status0);
    const hdrs = resp.get(sym(":headers"));
    const rawBody = resp.get(sym(":body"));
    const body0 = (stringp(rawBody) ? rawBody : "");
    const noBody = statusNoBodyP(status);
    const body = ((al_truthy(headP) || al_truthy(noBody)) ? "" : body0);
    const statusLine = formatStatusLine(status);
    const hlen = (mapp(hdrs) ? al_len(hdrs) : 0n);
    const connHdr = (al_truthy(keepAlive) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
    if ((hlen === 0n)) {
      return formatSimpleResponse(statusLine, "", connHdr, body, al_len(body0), noBody);
    } else if (((hlen === 1n) && hdrs.has("content-type"))) {
      const ct = hdrs.get("content-type");
      const line = canonicalContentTypeLine(ct);
      return formatSimpleResponse(statusLine, ((line === null) ? ("content-type: " + sanitizeHdrStr(al_str(ct)) + "\r\n") : line), connHdr, body, al_len(body0), noBody);
    } else {
      const keepCl = al_or(
        (al_truthy(headP) ? al_bool((!al_truthy(noBody))) : null),
        () => (numberp(status) && (al_bool((!f64p(status))) && al_bool((status === 304n))))
      );
      const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [statusLine], null, null, null, null, al_bool((!al_truthy(keepCl))), true);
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

  /** Close a TLSConnection's underlying TCP fd directly without emitting a TLS record. */
  // local
  /** @caps !io */
  function tlsCloseRawFd(conn: tls.Tlsconnection | null): boolean {
    if ((!(conn === null))) {
      return net.acrTcpClose(tlsConnFd(conn));
    } else {
      return true;
    }
  }

  /**
   * Per-stream TLS writer actor advancing TLSConnection sequence numbers across chunked/SSE writes.
   * Monitors owner and honors TlsStreamCancel so timeouts or orphaned streams never leak an open TLS socket.
   * When reaper-owned is nil, closes the raw fd on any owner exit (normal or crash); when reaper-owned is t,
   * closes on normal exit while the HTTPS reaper owns crash cleanup so the fd is closed exactly once.
   */
  // local
  /** @caps (!io !actors) */
  function tlsStreamWriterLoop(conn: tls.Tlsconnection | null, owner: Pid<TlsStreamAns>, reaperOwned: boolean): string {
    const wself = self();
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      if (al_equal(p, owner)) {
        if (((!al_truthy(reaperOwned)) || al_eq(reason, sym("normal")))) {
          tlsCloseRawFd(conn);
        }
        return sym("owner-down");
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsStreamCancel")) {
      tlsCloseRawFd(conn);
      return sym("cancelled");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsStreamWrite")) {
      const replyTo = __xar_msg.replyTo;
      const wire = __xar_msg.wire;
      if ((conn === null)) {
        send(replyTo, TlsStreamWriteRes(wself, null));
        return tlsStreamWriterLoop(null, owner, reaperOwned);
      } else {
        const c2 = tls.acrTlsWrite(conn, wire);
        send(replyTo, TlsStreamWriteRes(wself, al_bool((!(c2 === null)))));
        return tlsStreamWriterLoop(c2, owner, reaperOwned);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsStreamFinish")) {
      const replyTo = __xar_msg.replyTo;
      const wire = __xar_msg.wire;
      const c2 = ((conn === null) ? null : ((al_len(wire) === 0n) ? conn : tls.acrTlsWrite(conn, wire)));
      if ((c2 === null)) {
        send(replyTo, TlsStreamFinishRes(wself, null, null));
        return sym("done");
      } else {
        send(replyTo, TlsStreamFinishRes(wself, true, c2));
        const __xar_msg_2 = recv(); // recv-match
        if ((__xar_msg_2 !== null && typeof __xar_msg_2 === "object" && __xar_msg_2.tag === "TlsStreamFinishAck")) {
          return sym("done");
        }
        if ((__xar_msg_2 !== null && typeof __xar_msg_2 === "object" && __xar_msg_2.tag === "TlsStreamCancel")) {
          tlsCloseRawFd(c2);
          return sym("cancelled");
        }
        if ((isPair(__xar_msg_2) && (head(__xar_msg_2) === sym("down")) && (isPair(tail(__xar_msg_2)) && true && (isPair(tail(tail(__xar_msg_2))) && true && (tail(tail(tail(__xar_msg_2))) === null))))) {
          const p = head(tail(__xar_msg_2));
          const reason = head(tail(tail(__xar_msg_2)));
          if (al_equal(p, owner)) {
            if (((!al_truthy(reaperOwned)) || al_eq(reason, sym("normal")))) {
              tlsCloseRawFd(c2);
            }
            return sym("owner-down");
          }
        }
        return null;
      }
    }
    return tlsStreamWriterLoop(conn, owner, reaperOwned);
  }

  /**
   * A stream wait consumed writer wpid's one down notice: leave a TlsStreamGone marker in its place so every later
   * wait on this stream fails at once instead of timing out, and fail this one (nil).
   */
  // local
  /** @caps !actors */
  function tlsWriterGone(me: Pid<TlsStreamAns>, wpid: Pid<TlsStreamCmd>): boolean {
    send(me, TlsStreamGone(wpid));
    return null;
  }

  /**
   * Consume writer wpid's down notice (or the TlsStreamGone marker standing in for it) once the writer is exiting,
   * so a finished or cancelled stream leaves nothing behind in the connection actor's mailbox.
   */
  // local
  /** @caps !actors */
  function tlsWriterReap(wpid: Pid<TlsStreamCmd>): boolean {
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, wpid)) {
          return true;
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamGone")) {
        const w = __xar_m.writer;
        if (al_equal(w, wpid)) {
          return true;
        }
      }
      return null;
    }
  }

  /** Consume a one-shot non-starter stream proxy's single down notice once it has replied. */
  // local
  /** @caps !actors */
  function tlsProxyReap(proxy: Pid<TlsStreamAns>): boolean {
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, proxy)) {
          return true;
        }
      }
      return null;
    }
  }

  /** Wait for a linked stream writer's exit signal once it has been finished or cancelled. */
  // local
  /** @caps !actors */
  function tlsProxyAwaitExit(wpid: Pid<TlsStreamCmd>): boolean {
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, wpid)) {
          return true;
        }
      }
      return null;
    }
  }

  /**
   * One-shot proxy for a non-starter actor's HTTPS stream chunk write: links wpid while trapping exits
   * so writer death wakes immediately, then unlinks before exiting so neither wpid's link/monitor list
   * nor the caller's mailbox accumulates state across chunks.
   */
  // local
  /** @caps !actors */
  function tlsStreamProxyWrite(wpid: Pid<TlsStreamCmd>, caller: Pid<TlsStreamAns>, waitMs: bigint): string {
    sup.trapExit(true);
    sup.link(wpid);
    const pself: Pid<TlsStreamAns> = self();
    const ok = (() => {
      const __xar_msg = recvTimeout(waitMs); // recv-match
      if (__xar_msg === null) {
        send(wpid, TlsStreamCancel());
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamWriteRes")) {
          const from = __xar_m.from;
          const wok = __xar_m.ok;
          if (al_equal(from, wpid)) {
            if (al_truthy(wok)) {
              return true;
            } else {
              send(wpid, TlsStreamCancel());
              return null;
            }
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, wpid)) {
            return null;
          }
        }
        return null;
      }
    })();
    sup.unlink(wpid);
    send(caller, TlsStreamProxyWrite(pself, ok));
    return sym("done");
  }

  /**
   * One-shot proxy for a non-starter actor's HTTPS stream finish (or cancel when cancel-only is set),
   * waiting for wpid to exit before unlinking and replying so FD cleanup and keep-alive handoff stay prompt.
   */
  // local
  /** @caps !actors */
  function tlsStreamProxyFinish(wpid: Pid<TlsStreamCmd>, caller: Pid<TlsStreamAns>, waitMs: bigint, cancelOnly: boolean): string {
    sup.trapExit(true);
    sup.link(wpid);
    const pself: Pid<TlsStreamAns> = self();
    if (al_truthy(cancelOnly)) {
      send(wpid, TlsStreamCancel());
      tlsProxyAwaitExit(wpid);
      sup.unlink(wpid);
      send(caller, TlsStreamProxyFinish(pself, null, null));
      return sym("done");
    } else {
      const __xar_msg = recvTimeout(waitMs); // recv-match
      if (__xar_msg === null) {
        send(wpid, TlsStreamCancel());
        tlsProxyAwaitExit(wpid);
        sup.unlink(wpid);
        send(caller, TlsStreamProxyFinish(pself, null, null));
        return sym("done");
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamFinishRes")) {
          const from = __xar_m.from;
          const ok = __xar_m.ok;
          const finalConn = __xar_m.conn;
          if (al_equal(from, wpid)) {
            if ((!(finalConn === null))) {
              send(wpid, TlsStreamFinishAck());
            }
            tlsProxyAwaitExit(wpid);
            sup.unlink(wpid);
            send(caller, TlsStreamProxyFinish(pself, ok, finalConn));
            return sym("done");
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, wpid)) {
            sup.unlink(wpid);
            send(caller, TlsStreamProxyFinish(pself, null, null));
            return sym("done");
          }
        }
        return null;
      }
    }
  }

  /**
   * Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
   * Handler framing fields are replaced; an informational status never keeps the connection alive.
   * For HTTPS requests, only the connection actor may call acr-http-stream-start, passing the unmodified
   * map of the current request (missing or mismatched :tls-owner is refused fail-closed without writing);
   * the returned stream handle may then be written and ended from another actor.
   * RFC 9112 Section 6.1: an HTTP/1.0 request never gets Transfer-Encoding, so its body streams raw and the
   * connection closes to delimit it (:raw), while HTTP/1.1 (and any bare fd) keeps chunked framing.
   */
  /** @caps (!io !actors) */
  export function acrHttpStreamStart<A, K, U, V>(reqOrFd: A, status: bigint, headers: ReadonlyMap<K, U> | null): ReadonlyMap<string, V> {
    const rq = ((0n === 1n) ? sym("req") : reqOrFd);
    const isReq = mapp(rq);
    const fd = (al_truthy(isReq) ? rq.get(sym(":fd")) : rq);
    const noBody = al_or(
      statusNoBodyP(status),
      () => (al_truthy(isReq) ? al_equal(rq.get(sym(":method")), "HEAD") : null)
    );
    const raw = (
      al_truthy(isReq)
        ? (al_bool((!al_truthy(noBody))) && al_equal(rq.get(sym(":version")), "HTTP/1.0"))
        : null
    );
    const ka = (
      (al_truthy(isReq) && rq.has(sym(":keep-alive")) && (!al_truthy(statusInterimP(status))))
        ? rq.get(sym(":keep-alive"))
        : null
    );
    const tmo = (
      (al_truthy(isReq) && rq.has(sym(":write-timeout-ms")))
        ? rq.get(sym(":write-timeout-ms"))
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
      const me: Pid<TlsStreamAns> = self();
      if (((!rq.has(sym(":tls-owner"))) || (!(al_equal(me, rq.get(sym(":tls-owner"))))))) {
        return hrec(new Map([
          [sym(":fd"), fd],
          [sym(":keep-alive"), null],
          [sym(":timeout-ms"), tmo],
          [sym(":ok"), null],
          [sym(":no-body"), noBody]
        ]));
      } else {
        const prior = (() => {
          const __xar_msg = recvTimeout(0n); // recv-match
          if (__xar_msg === null) {
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamTaken")) {
              const w = __xar_m.writer;
              return w;
            }
            return null;
          }
        })();
        if ((!(prior === null))) {
          send(me, TlsStreamTaken(prior));
          return hrec(new Map([
            [sym(":fd"), fd],
            [sym(":keep-alive"), null],
            [sym(":timeout-ms"), tmo],
            [sym(":ok"), null],
            [sym(":no-body"), noBody]
          ]));
        } else {
          const tlsConn = rq.get(sym(":tls-conn"));
          const reaperOpt = (
            (rq.has(sym(":tls-reaper")) && al_truthy(pidp(rq.get(sym(":tls-reaper")))))
              ? rq.get(sym(":tls-reaper"))
              : null
          );
          const reaperOwned = al_bool((!(reaperOpt === null)));
          const waitMs = ((tmo > 0n) ? tmo : 15000n);
          const wpid = spawn(
            (() => {
              monitor(me);
              return tlsStreamWriterLoop(tlsConn, me, reaperOwned);
            }),
            null
          );
          const _reg = (al_truthy(reaperOwned) ? send(reaperOpt, [sym("track-writer"), wpid]) : null);
          const _m = monitor(wpid);
          const _taken = send(me, TlsStreamTaken(wpid));
          const _s = send(wpid, TlsStreamWrite(me, wire));
          const ok = (() => {
            const __xar_msg = recvTimeout(waitMs); // recv-match
            if (__xar_msg === null) {
              send(wpid, TlsStreamCancel());
              return null;
            } else {
              const __xar_m = __xar_msg[1];
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamWriteRes")) {
                const from = __xar_m.from;
                const wok = __xar_m.ok;
                if (al_equal(from, wpid)) {
                  if (al_truthy(wok)) {
                    return true;
                  } else {
                    send(wpid, TlsStreamCancel());
                    return null;
                  }
                }
              }
              if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
                const p = head(tail(__xar_m));
                if (al_equal(p, wpid)) {
                  return tlsWriterGone(me, wpid);
                }
              }
              return null;
            }
          })();
          return hrec(new Map([
            [sym(":fd"), fd],
            [sym(":keep-alive"), kaEff],
            [sym(":timeout-ms"), tmo],
            [sym(":ok"), ok],
            [sym(":no-body"), noBody],
            [sym(":raw"), raw],
            [sym(":tls-writer"), wpid],
            [sym(":tls-starter"), me]
          ]));
        }
      }
    } else {
      const nw = net.acrTcpWriteOpt(fd, wire, tmo);
      const ok = (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
      return hrec(new Map([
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
    if ((!al_truthy(st.get(sym(":ok"))))) {
      return null;
    } else {
      const n = al_len(data);
      if ((al_truthy(st.get(sym(":no-body"))) || (n === 0n))) {
        return true;
      } else {
        const tmo = st.get(sym(":timeout-ms"));
        const frame = (al_truthy(st.get(sym(":raw"))) ? data : (intToHex(n) + "\r\n" + data + "\r\n"));
        if (st.has(sym(":tls-writer"))) {
          const me: Pid<TlsStreamAns> = self();
          const wpid = st.get(sym(":tls-writer"));
          const own = (al_bool(st.has(sym(":tls-starter"))) && al_equal(me, st.get(sym(":tls-starter"))));
          const waitMs = ((tmo > 0n) ? tmo : 15000n);
          if (al_truthy(own)) {
            send(wpid, TlsStreamWrite(me, frame));
            const __xar_msg = recvTimeout(waitMs); // recv-match
            if (__xar_msg === null) {
              send(wpid, TlsStreamCancel());
              return null;
            } else {
              const __xar_m = __xar_msg[1];
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamWriteRes")) {
                const from = __xar_m.from;
                const wok = __xar_m.ok;
                if (al_equal(from, wpid)) {
                  if (al_truthy(wok)) {
                    return true;
                  } else {
                    send(wpid, TlsStreamCancel());
                    return null;
                  }
                }
              }
              if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
                const p = head(tail(__xar_m));
                if (al_equal(p, wpid)) {
                  return tlsWriterGone(me, wpid);
                }
              }
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamGone")) {
                const w = __xar_m.writer;
                if (al_equal(w, wpid)) {
                  return tlsWriterGone(me, wpid);
                }
              }
              return null;
            }
          } else {
            const proxy: Pid<TlsStreamAns> = spawn(
              (() => {
                return tlsStreamProxyWrite(wpid, me, waitMs);
              }),
              null
            );
            const _m = monitor(proxy);
            send(wpid, TlsStreamWrite(proxy, frame));
            const __xar_msg = recv(); // recv-match
            if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsStreamProxyWrite")) {
              const from = __xar_msg.from;
              const wok = __xar_msg.ok;
              if (al_equal(from, proxy)) {
                tlsProxyReap(proxy);
                return wok;
              }
            }
            if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
              const p = head(tail(__xar_msg));
              if (al_equal(p, proxy)) {
                return null;
              }
            }
            return null;
          }
        } else {
          const fd = st.get(sym(":fd"));
          const nw = net.acrTcpWriteOpt(fd, frame, tmo);
          return (al_bool((!(nw === null))) && al_bool((nw === al_len(frame))));
        }
      }
    }
  }

  /**
   * Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the
   * body) and hand back any TLS state. Returns a streamed completion marker map so handlers can return it directly.
   */
  /** @caps (!io !actors) */
  export function acrHttpStreamEnd<U, V>(st0: ReadonlyMap<string, U>): ReadonlyMap<string, V> {
    const st = ((0n === 1n) ? sym("stream") : st0);
    if (st.has(sym(":tls-writer"))) {
      const me: Pid<TlsStreamAns> = self();
      const wpid = st.get(sym(":tls-writer"));
      const own = (al_bool(st.has(sym(":tls-starter"))) && al_equal(me, st.get(sym(":tls-starter"))));
      const tmo = st.get(sym(":timeout-ms"));
      if ((al_truthy(own) && (!al_truthy(st.get(sym(":ok")))))) {
        send(wpid, TlsStreamCancel());
        tlsWriterReap(wpid);
        return hrec(new Map([
          [sym(":streamed"), true],
          [sym(":keep-alive"), null],
          [sym(":ok"), null],
          [sym(":tls-conn"), null]
        ]));
      } else if (al_truthy(own)) {
        const waitMs = ((tmo > 0n) ? tmo : 15000n);
        send(
          wpid,
          TlsStreamFinish(
            me,
            ((al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) ? "" : "0\r\n\r\n")
          )
        );
        const __xar_msg = recvTimeout(waitMs); // recv-match
        if (__xar_msg === null) {
          send(wpid, TlsStreamCancel());
          tlsWriterReap(wpid);
          return hrec(new Map([
            [sym(":streamed"), true],
            [sym(":keep-alive"), null],
            [sym(":ok"), null],
            [sym(":tls-conn"), null]
          ]));
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamFinishRes")) {
            const from = __xar_m.from;
            const ok = __xar_m.ok;
            const finalConn = __xar_m.conn;
            if (al_equal(from, wpid)) {
              if ((!(finalConn === null))) {
                send(wpid, TlsStreamFinishAck());
              }
              tlsWriterReap(wpid);
              return hrec(new Map([
                [sym(":streamed"), true],
                [sym(":keep-alive"), (al_truthy(ok) ? st.get(sym(":keep-alive")) : null)],
                [sym(":ok"), ok],
                [sym(":tls-conn"), finalConn],
                [sym(":tls-reaped"), true]
              ]));
            }
          }
          if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            if (al_equal(p, wpid)) {
              return hrec(new Map([
                [sym(":streamed"), true],
                [sym(":keep-alive"), null],
                [sym(":ok"), null],
                [sym(":tls-conn"), null]
              ]));
            }
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamGone")) {
            const w = __xar_m.writer;
            if (al_equal(w, wpid)) {
              return hrec(new Map([
                [sym(":streamed"), true],
                [sym(":keep-alive"), null],
                [sym(":ok"), null],
                [sym(":tls-conn"), null]
              ]));
            }
          }
          return null;
        }
      } else if ((!al_truthy(st.get(sym(":ok"))))) {
        const proxy: Pid<TlsStreamAns> = spawn(
          (() => {
            return tlsStreamProxyFinish(wpid, me, 0n, true);
          }),
          null
        );
        const _m = monitor(proxy);
        const __xar_msg = recv(); // recv-match
        if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsStreamProxyFinish")) {
          const from = __xar_msg.from;
          const _ok_2 = __xar_msg.ok;
          const _fc = __xar_msg.conn;
          if (al_equal(from, proxy)) {
            tlsProxyReap(proxy);
            return hrec(new Map([
              [sym(":streamed"), true],
              [sym(":keep-alive"), null],
              [sym(":ok"), null],
              [sym(":tls-conn"), null]
            ]));
          }
        }
        if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
          const p = head(tail(__xar_msg));
          if (al_equal(p, proxy)) {
            return hrec(new Map([
              [sym(":streamed"), true],
              [sym(":keep-alive"), null],
              [sym(":ok"), null],
              [sym(":tls-conn"), null]
            ]));
          }
        }
        return null;
      } else {
        const waitMs = ((tmo > 0n) ? tmo : 15000n);
        const proxy: Pid<TlsStreamAns> = spawn(
          (() => {
            return tlsStreamProxyFinish(wpid, me, waitMs, null);
          }),
          null
        );
        const _m = monitor(proxy);
        send(
          wpid,
          TlsStreamFinish(
            proxy,
            ((al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) ? "" : "0\r\n\r\n")
          )
        );
        const __xar_msg = recv(); // recv-match
        if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TlsStreamProxyFinish")) {
          const from = __xar_msg.from;
          const ok = __xar_msg.ok;
          const finalConn = __xar_msg.conn;
          if (al_equal(from, proxy)) {
            tlsProxyReap(proxy);
            return hrec(new Map([
              [sym(":streamed"), true],
              [sym(":keep-alive"), (al_truthy(ok) ? st.get(sym(":keep-alive")) : null)],
              [sym(":ok"), ok],
              [sym(":tls-conn"), finalConn],
              [sym(":tls-reaped"), null]
            ]));
          }
        }
        if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
          const p = head(tail(__xar_msg));
          if (al_equal(p, proxy)) {
            return hrec(new Map([
              [sym(":streamed"), true],
              [sym(":keep-alive"), null],
              [sym(":ok"), null],
              [sym(":tls-conn"), null]
            ]));
          }
        }
        return null;
      }
    } else if ((!al_truthy(st.get(sym(":ok"))))) {
      return hrec(new Map([[sym(":streamed"), true], [sym(":keep-alive"), null], [sym(":ok"), null]]));
    } else if ((al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw"))))) {
      return hrec(new Map([
        [sym(":streamed"), true],
        [sym(":keep-alive"), st.get(sym(":keep-alive"))],
        [sym(":ok"), true]
      ]));
    } else {
      const fd = st.get(sym(":fd"));
      const tmo = st.get(sym(":timeout-ms"));
      const nw = net.acrTcpWriteOpt(fd, "0\r\n\r\n", tmo);
      const ok = (al_bool((!(nw === null))) && al_bool((nw === 5n)));
      return hrec(new Map([
        [sym(":streamed"), true],
        [sym(":keep-alive"), (al_truthy(ok) ? st.get(sym(":keep-alive")) : null)],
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
      const name = trimOws(al_str(k0));
      const n = al_len(name);
      const drop = al_or(
        ((n === 14n) ? eqCiSliceP(name, 0n, 14n, "content-length") : null),
        () => al_or(
          ((n === 17n) ? eqCiSliceP(name, 0n, 17n, "transfer-encoding") : null),
          () => ((n === 10n) ? eqCiSliceP(name, 0n, 10n, "connection") : null)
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
      return copyStrHeaders(hdrs, tail(keys), mapPut(acc, al_str(k0), al_str(hdrs.get(k0))));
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
      const hdrsTls = copyStrHeaders(hdrs, mapKeys(hdrs), (al_truthy(closes) ? new Map([["connection", "close"]]) : new Map()));
      if ((vecp(rd) && al_eq(al_at(rd, 0n), sym("ok")) && stringp(al_at(rd, 1n)))) {
        return acrHttpResponse(status, hdrsTls, al_at(rd, 1n));
      } else {
        return acrHttpText(404n, "Not Found");
      }
    } else {
      const size = head(st);
      const fd = rq.get(sym(":fd"));
      const bodyless = al_or(statusNoBodyP(status), () => al_equal(rq.get(sym(":method")), "HEAD"));
      const ka = (
        (rq.has(sym(":keep-alive")) && (!al_truthy(statusInterimP(status))))
          ? rq.get(sym(":keep-alive"))
          : null
      );
      const tmo = (rq.has(sym(":write-timeout-ms")) ? rq.get(sym(":write-timeout-ms")) : 15000n);
      const kaEff = (al_truthy(ka) ? al_bool((!al_truthy(closes))) : null);
      const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [formatStatusLine(status)], null, null, null, null, true, true);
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
          return hrec(new Map([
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
        const old = exact.get(method);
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
        if (((al_truthy(anyMethod) || al_equal(method, rq.get(sym(":method")))) &&
          al_equal(path, rq.get(sym(":path"))))) {
          return action(req);
        } else {
          return acrHttpText(404n, "Not Found");
        }
      });
    } else {
      const table = indexRoutes(routes, 0n, new Map(), null);
      const exact = head(table);
      const dynamic = tail(table);
      const entries: readonly Route<V, W>[] = vec(...routes);
      return ((req: ReadonlyMap<string, V>): ReadonlyMap<string, W> => {
        const rq = ((0n === 1n) ? sym("req") : req);
        const method = rq.get(sym(":method"));
        const path = rq.get(sym(":path"));
        const byPath = exact.get(method);
        const hit = ((byPath === null) ? null : byPath.get(path));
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

  /** Request result carries a cursor into the unread buffer and whether the complete head can be reused. */
  export type TcpReq<V> = [string, string, ReadonlyMap<string, V> | null, string, bigint, boolean];

  /** Reports a framing failure without retaining the rejected input. */
  // local
  function tcpReqError<V>(tag: string, detail: string): TcpReq<V> {
    return [tag, detail, null, "", 0n, null];
  }

  /** Resolves framing before reading a request body. An empty field still counts as present. */
  // local
  /** @caps !io */
  function readTcpRequestBody(fd: bigint, rest: string, te: string | null, cl: string | null, maxBody: bigint, timeoutMs: bigint): RdRes {
    if (((!(te === null)) && (!(cl === null)))) {
      return [sym("bad-request"), "conflicting transfer-encoding and content-length", ""];
    } else if ((!(te === null))) {
      if (al_equal(asciiLower(trimOws(te)), "chunked")) {
        return readChunkedLoop(fd, rest, maxBody, timeoutMs, 0n, null);
      } else {
        return [sym("bad-request"), "unsupported transfer-encoding", ""];
      }
    } else if ((!(cl === null))) {
      const size = parseNonnegInt(cl);
      if ((size < 0n)) {
        return [sym("bad-request"), "invalid content-length", ""];
      } else if ((size > maxBody)) {
        return [sym("body-too-large"), "body too large", ""];
      } else {
        return readExactBody(fd, rest, size, timeoutMs);
      }
    } else {
      return [sym("ok"), "", rest];
    }
  }

  /** Validates a delimited head and copies the unread suffix only for a framed body. */
  // local
  /** @caps !io */
  function parseTcpRequest<V>(fd: bigint, raw: string, base: bigint, end: bigint, rdTmo: bigint, cfg: ReadonlyMap<string, bigint>): TcpReq<V> {
    const rlineEnd = stringFind(raw, "\r\n", base);
    const rl = parseRequestLineRange(raw, base, rlineEnd);
    const headers = (
      al_eq(al_at(rl, 0n), sym("ok"))
        ? parseHeadersLoop(raw, al_wrap((rlineEnd + 2n)), end, new Map(), new Map(), 0n, true)
        : null
    );
    if ((!(al_eq(al_at(rl, 0n), sym("ok"))))) {
      return tcpReqError(sym("bad-request"), al_at(rl, 1n));
    } else if ((headers === null)) {
      return tcpReqError(sym("bad-request"), "invalid header field");
    } else if ((!(al_truthy(requestHostOkP(al_at(rl, 4n), al_at(rl, 1n), al_at(rl, 2n), headers))))) {
      return tcpReqError(sym("bad-request"), "missing or invalid Host");
    } else {
      const method = al_at(rl, 1n);
      const version = al_at(rl, 4n);
      const te = headers.get("transfer-encoding");
      const hasTe = al_bool((!(te === null)));
      const ka = (
        (al_truthy(hasTe) && al_equal(version, "HTTP/1.0"))
          ? null
          : shouldKeepAliveP(version, headers)
      );
      const cl = headers.get("content-length");
      const framed = (al_truthy(hasTe) ? hasTe : al_bool((!(cl === null))));
      const next = al_wrap((end + 4n));
      const br = (
        al_truthy(framed)
          ? readTcpRequestBody(fd, afterHeader(raw, end), te, cl, cfg.get(sym(":max-body-bytes")), rdTmo)
          : null
      );
      if (((!(br === null)) && (!(al_eq(al_at(br, 0n), sym("ok")))))) {
        return tcpReqError((al_eq(al_at(br, 0n), sym("body-too-large")) ? sym("body-too-large") : sym("bad-request")), al_at(br, 1n));
      } else {
        return [
          sym("ok"),
          "",
          hrec(new Map([
            [sym(":method"), method],
            [sym(":path"), al_at(rl, 2n)],
            [sym(":query"), al_at(rl, 3n)],
            [sym(":version"), version],
            [sym(":headers"), headers],
            [sym(":body"), ((br === null) ? "" : al_at(br, 1n))],
            [sym(":fd"), fd],
            [sym(":keep-alive"), ka],
            [sym(":write-timeout-ms"), cfg.get(sym(":write-timeout-ms"))]
          ])),
          ((br === null) ? raw : al_at(br, 2n)),
          ((br === null) ? next : 0n),
          (
            (!al_truthy(framed))
              ? (
                al_truthy(ka)
                  ? (
                    al_bool((base === 0n)) &&
                    (
                      al_bool((next <= 256n)) &&
                      (
                        al_bool((next === al_len(raw))) &&
                        (al_equal(version, "HTTP/1.1") && (al_equal(method, "GET") || al_equal(method, "HEAD")))
                      )
                    )
                  )
                  : null
              )
              : null
          )
        ];
      }
    }
  }

  /** Delimits the current request and dispatches it to the strict parser without copying the head. */
  // local
  /** @caps !io */
  function readHttpRequest<V>(fd: bigint, buf: string, start: bigint, cfg: ReadonlyMap<string, bigint>): TcpReq<V> {
    const rdTmo = cfg.get(sym(":read-timeout-ms"));
    const hr = readHeaderRange(fd, buf, start, cfg.get(sym(":max-header-bytes")), rdTmo, start);
    if (al_eq(al_at(hr, 0n), sym("ok"))) {
      return parseTcpRequest(fd, al_at(hr, 1n), al_at(hr, 3n), al_at(hr, 2n), rdTmo, cfg);
    } else {
      return tcpReqError(al_at(hr, 0n), al_at(hr, 1n));
    }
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
    } else if (al_truthy(resp.get(sym(":streamed")))) {
      if ((al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))))) {
        return true;
      } else {
        return null;
      }
    } else {
      const status = resp.get(sym(":status"));
      const line = (al_eq(status, 200n) ? "HTTP/1.1 200 OK\r\n" : (al_eq(status, 404n) ? "HTTP/1.1 404 Not Found\r\n" : null));
      const hdrs = resp.get(sym(":headers"));
      const typeLine = (
        ((!(line === null)) && mapp(hdrs) && (al_len(hdrs) === 1n))
          ? canonicalContentTypeLine(hdrs.get("content-type"))
          : null
      );
      if (((!(typeLine === null)) && (!(line === null)))) {
        const body0 = resp.get(sym(":body"));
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
    if (((!mapp(resp)) || al_truthy(resp.get(sym(":streamed"))))) {
      if (al_truthy(serveResponse(fd, resp, true, headP, wrTmo))) {
        return cache;
      } else {
        return null;
      }
    } else {
      const status = resp.get(sym(":status"));
      const hdrs = resp.get(sym(":headers"));
      const body0 = resp.get(sym(":body"));
      const ct = ((mapp(hdrs) && (al_len(hdrs) === 1n)) ? hdrs.get("content-type") : null);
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
        const wrTmo = cfg.get(sym(":write-timeout-ms"));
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
        const reqKa = req1.get(sym(":keep-alive"));
        const ka = (al_truthy(reqKa) ? al_bool((remReqs > 1n)) : null);
        const req = (al_eq(reqKa, ka) ? req1 : mapPut(req1, sym(":keep-alive"), ka));
        const wrTmo = cfg.get(sym(":write-timeout-ms"));
        const headP = al_equal(req.get(sym(":method")), "HEAD");
        if ((!(al_truthy(serveTcpRequest(fd, handler, req, ka, headP, wrTmo))))) {
          return sym("done");
        } else if (al_truthy(al_at(rr, 5n))) {
          const lim = al_wrap((cfg.get(sym(":max-header-bytes")) + 4n));
          return connServeRepeated(fd, handler, cfg, al_wrap((remReqs - 1n)), nextBuf, req, headP, ((lim < 4096n) ? lim : 4096n), cfg.get(sym(":read-timeout-ms")), wrTmo, emptyWireCache());
        } else {
          return connServeLoop(fd, nextBuf, nextStart, handler, cfg, al_wrap((remReqs - 1n)));
        }
      }
    }
  }

  /** Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting. */
  // local
  /** @caps (!io !actors !e) */
  function connActor<V, W>(fd: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaper: Pid<HttpReaperMsg>): string {
    connServeLoop(fd, "", 0n, handler, cfg, cfg.get(sym(":max-keep-alive-requests")));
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
      const cfd = active.get(cpid);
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
   * exits and stream writers are tracked as usual. Other requests are set aside for reaper-drain-finish.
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
            const cfd = active.get(cpid);
            if (((!(al_eq(nth(2n, msg), sym("normal")))) && (cfd >= 0n))) {
              net.acrTcpClose(cfd);
            }
            return reaperDrain(mapDel(active, cpid), pending, acked, deadlineNs, held);
          } else {
            return reaperDrain(active, pending, acked, deadlineNs, held);
          }
        } else if ((pairp(msg) && al_eq(head(msg), sym("track-writer")))) {
          const wpid = nth(1n, msg);
          monitor(wpid);
          return reaperDrain(mapPut(active, wpid, -1n), pending, acked, deadlineNs, held);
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
          net.acrTcpClose(active.get(cpid));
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
        const cfg = new Map([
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
        const handle = hrec(new Map([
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
      (al_bool(opts.has(sym(":reuseport"))) && al_bool((!(opts.get(sym(":reuseport")) === null))))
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
    return h.get(sym(":port"));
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
    const supPid = handle.get(sym(":sup"));
    const lfd = handle.get(sym(":lfd"));
    const reaper = handle.get(sym(":reaper"));
    const me = self();
    send(
      reaper,
      [sym("drain"), (handle.has(sym(":acceptors")) ? handle.get(sym(":acceptors")) : 1n), me]
    );
    if (handle.has(sym(":listeners"))) {
      closeHttpListeners(handle.get(sym(":listeners")));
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
   * Parses one complete HTTP/1.1 request over TLS 1.3, returning #('ok "" req next-buf conn1)
   * or #(err-tag detail nil "" conn1). Enforces identical strict RFC 9112 validation as plain HTTP.
   */
  // local
  /** @caps !io */
  function tlsReadHttpRequest<V>(conn: tls.Tlsconnection, buf: string, cfg: ReadonlyMap<string, bigint>): [string, string, ReadonlyMap<string, V> | null, string, tls.Tlsconnection] {
    const maxHdr = cfg.get(sym(":max-header-bytes"));
    const maxBody = cfg.get(sym(":max-body-bytes"));
    const rdTmo = cfg.get(sym(":read-timeout-ms"));
    const wrTmo = cfg.get(sym(":write-timeout-ms"));
    const __xar_m = tlsReadHeaderBlock(conn, buf, maxHdr, rdTmo, 0n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "TlsHdrErr")) {
      const c1 = __xar_m.conn;
      const tag = __xar_m.tag;
      const detail = __xar_m.detail;
      return [tag, detail, null, "", c1];
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "TlsHdrOk")) {
      const c1 = __xar_m.conn;
      const hdrBlock = __xar_m.block;
      const rest0 = __xar_m.rest;
      const hblen = al_len(hdrBlock);
      const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
      const rlineEnd = ((firstCrlf >= 0n) ? firstCrlf : hblen);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
      const rl = (
        al_truthy(headFramingOkP(hdrBlock))
          ? parseRequestLineRange(hdrBlock, 0n, rlineEnd)
          : [sym("err"), "invalid header framing", "", "", ""]
      );
      const headers = (
        al_eq(al_at(rl, 0n), sym("ok"))
          ? parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, true)
          : null
      );
      if ((!(al_eq(al_at(rl, 0n), sym("ok"))))) {
        return [sym("bad-request"), al_at(rl, 1n), null, "", c1];
      } else if ((headers === null)) {
        return [sym("bad-request"), "invalid header field", null, "", c1];
      } else if ((!(al_truthy(requestHostOkP(al_at(rl, 4n), al_at(rl, 1n), al_at(rl, 2n), headers))))) {
        return [sym("bad-request"), "missing or invalid Host", null, "", c1];
      } else {
        const method = al_at(rl, 1n);
        const path = al_at(rl, 2n);
        const query = al_at(rl, 3n);
        const version = al_at(rl, 4n);
        const hasTe = al_bool(headers.has("transfer-encoding"));
        const ka = (
          (al_truthy(hasTe) && al_equal(version, "HTTP/1.0"))
            ? null
            : shouldKeepAliveP(version, headers)
        );
        const te = (al_truthy(hasTe) ? headers.get("transfer-encoding") : "");
        const hasCl = al_bool(headers.has("content-length"));
        if ((al_truthy(hasTe) && al_truthy(hasCl))) {
          return [sym("bad-request"), "conflicting transfer-encoding and content-length", null, "", c1];
        } else if (al_truthy(hasTe)) {
          if ((!(al_equal(asciiLower(trimOws(te)), "chunked")))) {
            return [sym("bad-request"), "unsupported transfer-encoding", null, "", c1];
          } else {
            const __xar_m_2 = tlsReadChunkedLoop(c1, rest0, maxBody, rdTmo, 0n, null);
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
              const c2 = __xar_m_2.conn;
              const msg = __xar_m_2.detail;
              return [sym("body-too-large"), msg, null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
              const c2 = __xar_m_2.conn;
              const msg = __xar_m_2.detail;
              return [sym("bad-request"), msg, null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
              const c2 = __xar_m_2.conn;
              const body = __xar_m_2.data;
              const rest1 = __xar_m_2.rest;
              return [
                sym("ok"),
                "",
                hrec(new Map([
                  [sym(":method"), method],
                  [sym(":path"), path],
                  [sym(":query"), query],
                  [sym(":version"), version],
                  [sym(":headers"), headers],
                  [sym(":body"), body],
                  [sym(":fd"), -1n],
                  [sym(":tls-conn"), c2],
                  [sym(":keep-alive"), ka],
                  [sym(":write-timeout-ms"), wrTmo]
                ])),
                rest1,
                c2
              ];
            }
            return null;
          }
        } else if (al_truthy(hasCl)) {
          const cl = parseNonnegInt(headers.get("content-length"));
          if ((cl < 0n)) {
            return [sym("bad-request"), "invalid content-length", null, "", c1];
          } else if ((cl > maxBody)) {
            return [sym("body-too-large"), "body too large", null, "", c1];
          } else {
            const __xar_m_2 = tlsReadExactBody(c1, rest0, cl, rdTmo);
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
              const c2 = __xar_m_2.conn;
              const msg = __xar_m_2.detail;
              return [sym("body-too-large"), msg, null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
              const c2 = __xar_m_2.conn;
              const msg = __xar_m_2.detail;
              return [sym("bad-request"), msg, null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
              const c2 = __xar_m_2.conn;
              const body = __xar_m_2.data;
              const rest1 = __xar_m_2.rest;
              return [
                sym("ok"),
                "",
                hrec(new Map([
                  [sym(":method"), method],
                  [sym(":path"), path],
                  [sym(":query"), query],
                  [sym(":version"), version],
                  [sym(":headers"), headers],
                  [sym(":body"), body],
                  [sym(":fd"), -1n],
                  [sym(":tls-conn"), c2],
                  [sym(":keep-alive"), ka],
                  [sym(":write-timeout-ms"), wrTmo]
                ])),
                rest1,
                c2
              ];
            }
            return null;
          }
        } else {
          return [
            sym("ok"),
            "",
            hrec(new Map([
              [sym(":method"), method],
              [sym(":path"), path],
              [sym(":query"), query],
              [sym(":version"), version],
              [sym(":headers"), headers],
              [sym(":body"), ""],
              [sym(":fd"), -1n],
              [sym(":tls-conn"), c1],
              [sym(":keep-alive"), ka],
              [sym(":write-timeout-ms"), wrTmo]
            ])),
            rest0,
            c1
          ];
        }
      }
    }
    return null;
  }

  /**
   * Drain every TlsStreamTaken marker acr-http-stream-start left in this actor's mailbox, returning the
   * most recent stream writer that took over the connection's TLS state (nil when none did). The serve
   * loop's own TLSConnection is stale from that moment on: reusing it would repeat an AES-GCM nonce.
   */
  // local
  /** @caps !actors */
  function tlsDrainTaken(last: Pid<TlsStreamCmd> | null): Pid<TlsStreamCmd> | null {
    const w = (() => {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TlsStreamTaken")) {
          const wpid = __xar_m.writer;
          return wpid;
        }
        return null;
      }
    })();
    if ((w === null)) {
      return last;
    } else {
      return tlsDrainTaken(w);
    }
  }

  /**
   * Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
   * Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
   */
  // local
  /** @caps (!io !actors !e) */
  function httpsConnServeLoop<V, W>(conn: tls.Tlsconnection, buf: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, remReqs: bigint, reaper: Pid<HttpsReaperMsg>): tls.Tlsconnection | null {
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
        const req1 = ((0n === 1n) ? sym("req") : req0);
        const nextBuf = al_at(rr, 3n);
        const ka = (al_truthy(req1.get(sym(":keep-alive"))) ? al_bool((remReqs > 1n)) : null);
        const req2 = (al_eq(req1.get(sym(":keep-alive")), ka) ? req1 : mapPut(req1, sym(":keep-alive"), ka));
        const req = mapPut(mapPut(req2, sym(":tls-reaper"), reaper), sym(":tls-owner"), self());
        const headP = al_equal(req.get(sym(":method")), "HEAD");
        const resp = ((0n === 1n) ? sym("resp") : handler(req));
        const taken = tlsDrainTaken(null);
        if ((mapp(resp) && al_truthy(resp.get(sym(":streamed"))))) {
          const c2 = (resp.has(sym(":tls-conn")) ? resp.get(sym(":tls-conn")) : null);
          if ((al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))) && (!(c2 === null)))) {
            if (((!(taken === null)) &&
              (!(resp.has(sym(":tls-reaped")) && al_truthy(resp.get(sym(":tls-reaped"))))))) {
              tlsWriterReap(taken);
            }
            return httpsConnServeLoop(c2, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), reaper);
          } else if ((!(c2 === null))) {
            return c2;
          } else {
            if ((!(taken === null))) {
              send(taken, TlsStreamCancel());
            }
            return null;
          }
        } else if ((!(taken === null))) {
          send(taken, TlsStreamCancel());
          return null;
        } else if (mapp(resp)) {
          const ka2 = (
            al_truthy(ka)
              ? (
                al_bool((!al_truthy(statusInterimP(resp.get(sym(":status")))))) &&
                al_bool((!al_truthy(respClosesConnP(resp))))
              )
              : null
          );
          const c2 = tlsWriteHttpResponse(c1, resp, ka2, headP);
          if ((c2 === null)) {
            return null;
          } else if (al_truthy(ka2)) {
            return httpsConnServeLoop(c2, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), reaper);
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
   * keep-alive requests, sends close_notify, and notifies the reaper.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsConnActor<V, W>(cfd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaper: Pid<HttpsReaperMsg>): string {
    const conn = tls.acrTlsAcceptFd(cfd, certDer, privSeed, cfg.get(sym(":handshake-timeout-ms")));
    if ((conn === null)) {
      net.acrTcpClose(cfd);
      send(reaper, cons(sym("closed"), cons(self(), null)));
      return sym("bad-handshake");
    } else {
      const finalConn = httpsConnServeLoop(conn, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")), reaper);
      if ((!(finalConn === null))) {
        tls.acrTlsClose(finalConn);
      } else {
        net.acrTcpClose(cfd);
      }
      send(reaper, cons(sym("closed"), cons(self(), null)));
      return sym("ok");
    }
  }

  /** Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets. */
  // local
  /** @caps (!io !actors) */
  function httpsReaperAwaitDowns(active: ReadonlyMap<Pid<HttpsTracked>, bigint>, deadlineNs: bigint): boolean {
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
   * Connection spawner & crash-cleanup reaper for HTTPS connections.
   * Tracks only raw TCP fds (never stale TLSConnection seq state) so crash/stop cleanup cannot reuse an AEAD nonce.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsReaperLoop<V, W>(certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaperSelf: Pid<HttpsReaperMsg>, active: ReadonlyMap<Pid<HttpsTracked>, bigint>): string {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("accept-fd")))) {
      const cfd = nth(1n, msg);
      const cpid = spawn(
        (() => {
          return httpsConnActor(cfd, certDer, privSeed, handler, cfg, reaperSelf);
        }),
        null
      );
      monitor(cpid);
      return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
    } else if ((pairp(msg) && al_eq(head(msg), sym("track-writer")))) {
      const wpid = nth(1n, msg);
      monitor(wpid);
      return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, mapPut(active, wpid, -1n));
    } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
      const cpid = nth(1n, msg);
      const nextActive = (active.has(cpid) ? mapDel(active, cpid) : active);
      return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, nextActive);
    } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const cpid = nth(1n, msg);
      const reason = nth(2n, msg);
      if (active.has(cpid)) {
        const cfd = active.get(cpid);
        if (((!(al_eq(reason, sym("normal")))) && (cfd >= 0n))) {
          net.acrTcpClose(cfd);
        }
        return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, mapDel(active, cpid));
      } else {
        return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active);
      }
    } else if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
      const nextActive = reaperDrain(active, nth(1n, msg), null, (sysTimeNs() + 3000000000n), null);
      send(nth(2n, msg), [sym("reaper-drained"), reaperSelf]);
      return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, nextActive);
    } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
      reaperKillAll(active, mapKeys(active));
      httpsReaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
      send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
      return sym("stopped");
    } else {
      return httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active);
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
      const cfg = new Map([
        [sym(":read-timeout-ms"), rdTmo],
        [sym(":write-timeout-ms"), optI64(opts, sym(":write-timeout-ms"), 15000n)],
        [sym(":max-header-bytes"), optI64(opts, sym(":max-header-bytes"), 65536n)],
        [sym(":max-body-bytes"), optI64(opts, sym(":max-body-bytes"), 16777216n)],
        [sym(":max-keep-alive-requests"), optI64(opts, sym(":max-keep-alive-requests"), 1000n)],
        [sym(":handshake-timeout-ms"), optI64(opts, sym(":handshake-timeout-ms"), rdTmo)]
      ]);
      const pollMs = optI64(opts, sym(":accept-poll-ms"), 200n);
      const reaper = spawn(
        (() => {
          return httpsReaperLoop(certDer, privSeed, handler, cfg, self(), new Map());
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
      return hrec(new Map([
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
   * Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
   * Suppresses Content-Length when Transfer-Encoding is already supplied.
   */
  // local
  function formatHttpRequestWire<K, U>(host: string, port: bigint, method: string, reqPath: string, headers: ReadonlyMap<K, U> | null, body: string, keepAlive: boolean): string {
    const hdrs = (mapp(headers) ? headers : new Map());
    const reqBody = (stringp(body) ? body : "");
    const reqLine = (method + " " + reqPath + " HTTP/1.1\r\n");
    const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [reqLine], null, null, null, null, true, null);
    const h1 = al_at(ft, 0n);
    const hasCl = al_at(ft, 1n);
    const hasConn = al_at(ft, 2n);
    const hasTe = al_at(ft, 3n);
    const hasHost = al_at(ft, 4n);
    const h2 = (al_truthy(hasHost) ? h1 : cons(("Host: " + host + ":" + al_str(port) + "\r\n"), h1));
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
  // local
  /** @caps !io */
  function readHttpResponseLoop<V>(fd: bigint, buf: string, method: string, timeoutMs: bigint, rem1xx: bigint): [ReadonlyMap<string, V> | null, boolean] {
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
      const sl = parseStatusLine(sline);
      if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
        return cons(null, null);
      } else {
        const version = al_at(sl, 1n);
        const status = al_at(sl, 2n);
        const reason = al_at(sl, 3n);
        const headers0 = parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, null);
        const headers = ((headers0 === null) ? new Map() : headers0);
        const hasTe = al_bool(headers.has("transfer-encoding"));
        const te = (al_truthy(hasTe) ? headers.get("transfer-encoding") : "");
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
        if (al_truthy(isInterim)) {
          if ((rem1xx <= 0n)) {
            return cons(null, null);
          } else {
            return readHttpResponseLoop(fd, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
          }
        } else if ((headers0 === null)) {
          return cons(null, null);
        } else if (al_truthy(noBody)) {
          return cons(
            hrec(new Map([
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
          const cl = (al_truthy(hasCl) ? parseNonnegInt(headers.get("content-length")) : -1n);
          const br = (al_truthy(hasTe) ? (
            al_equal(asciiLower(trimOws(te)), "chunked")
              ? readChunkedLoop(fd, rest0, 16777216n, timeoutMs, 0n, null)
              : [sym("err"), "unsupported transfer encoding", ""]
          ) : (al_truthy(hasCl) ? (
            ((cl >= 0n) && (cl <= 16777216n))
              ? readExactBody(fd, rest0, cl, timeoutMs)
              : [sym("err"), "invalid content length", ""]
          ) : ((al_len(rest0) > 0n) ? readUntilEofLoop(fd, 16777216n, timeoutMs, al_len(rest0), [rest0]) : readUntilEofLoop(fd, 16777216n, timeoutMs, 0n, null))));
          if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
            return cons(null, null);
          } else {
            return cons(
              hrec(new Map([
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
                          ? shouldKeepAliveP(version, headers)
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
  /** @caps !io */
  function readHttpResponse<V>(fd: bigint, method: string, timeoutMs: bigint): ReadonlyMap<string, V> | null {
    return head(readHttpResponseLoop(fd, "", method, timeoutMs, 16n));
  }

  /** Validates the request target and performs the request for acr-http-request, returning the response or nil. */
  // local
  /** @caps !io */
  function httpRequestImpl<K, U, V>(host: string, port: bigint, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): ReadonlyMap<string, V> | null {
    const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
    if ((!(stringp(method) &&
      al_truthy(tokenRangeP(method, 0n, al_len(method))) &&
      al_truthy(wireAtomP(reqPath)) &&
      al_truthy(wireAtomP(host))))) {
      return null;
    } else {
      return acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs);
    }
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

  /** Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request. */
  // local
  /** @caps !io */
  function acrHttpSendRequest<K, U, V>(host: string, port: bigint, method: string, reqPath: string, headers: ReadonlyMap<K, U> | null, body: string, timeoutMs: bigint): ReadonlyMap<string, V> | null {
    const fd = net.acrTcpConnectOpt(host, port, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      const wire = formatHttpRequestWire(host, port, method, reqPath, headers, body, null);
      const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
      if (((nw === null) || (!(nw === al_len(wire))))) {
        net.acrTcpClose(fd);
        return null;
      } else {
        const resp = readHttpResponse(fd, method, timeoutMs);
        net.acrTcpClose(fd);
        return resp;
      }
    }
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
   * Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
   * (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
   * or #('err nil "" conn1).
   */
  // local
  /** @caps !io */
  function tlsReadHttpResponseLoop<V>(conn: tls.Tlsconnection, buf: string, method: string, timeoutMs: bigint, rem1xx: bigint): [string, ReadonlyMap<string, V> | null, string, tls.Tlsconnection] {
    const __xar_m = tlsReadHeaderBlock(conn, buf, 65536n, timeoutMs, 0n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "TlsHdrErr")) {
      const c1 = __xar_m.conn;
      return [sym("err"), null, "", c1];
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "TlsHdrOk")) {
      const c1 = __xar_m.conn;
      const hdrBlock = __xar_m.block;
      const rest0 = __xar_m.rest;
      const hblen = al_len(hdrBlock);
      const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
      const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
      const sl = parseStatusLine(sline);
      if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
        return [sym("err"), null, "", c1];
      } else {
        const version = al_at(sl, 1n);
        const status = al_at(sl, 2n);
        const reason = al_at(sl, 3n);
        const headers0 = parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, null);
        const headers = ((headers0 === null) ? new Map() : headers0);
        const hasTe = al_bool(headers.has("transfer-encoding"));
        const te = (al_truthy(hasTe) ? headers.get("transfer-encoding") : "");
        const hasCl = al_bool(headers.has("content-length"));
        const isInterim = (al_bool((status >= 100n)) && (al_bool((status < 200n)) && al_bool((!(status === 101n)))));
        const noBody = (
          al_equal(method, "HEAD") ||
          (al_bool((status === 101n)) || (al_bool((status === 204n)) || al_bool((status === 304n))))
        );
        if (al_truthy(isInterim)) {
          if ((rem1xx <= 0n)) {
            return [sym("err"), null, "", c1];
          } else {
            return tlsReadHttpResponseLoop(c1, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
          }
        } else if (al_truthy(noBody)) {
          return [
            sym("ok"),
            hrec(new Map([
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
          if ((!(al_equal(asciiLower(trimOws(te)), "chunked")))) {
            return [sym("err"), null, "", c1];
          } else {
            const __xar_m_2 = tlsReadChunkedLoop(c1, rest0, 16777216n, timeoutMs, 0n, null);
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
              const c2 = __xar_m_2.conn;
              return [sym("err"), null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
              const c2 = __xar_m_2.conn;
              return [sym("err"), null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
              const c2 = __xar_m_2.conn;
              const body = __xar_m_2.data;
              const rest1 = __xar_m_2.rest;
              return [
                sym("ok"),
                hrec(new Map([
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
          const cl = parseNonnegInt(headers.get("content-length"));
          if (((cl < 0n) || (cl > 16777216n))) {
            return [sym("err"), null, "", c1];
          } else {
            const __xar_m_2 = tlsReadExactBody(c1, rest0, cl, timeoutMs);
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
              const c2 = __xar_m_2.conn;
              return [sym("err"), null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
              const c2 = __xar_m_2.conn;
              return [sym("err"), null, "", c2];
            }
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
              const c2 = __xar_m_2.conn;
              const body = __xar_m_2.data;
              const rest1 = __xar_m_2.rest;
              return [
                sym("ok"),
                hrec(new Map([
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
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufErr")) {
            const c2 = __xar_m_2.conn;
            return [sym("err"), null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufTooLarge")) {
            const c2 = __xar_m_2.conn;
            return [sym("err"), null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "TlsBufOk")) {
            const c2 = __xar_m_2.conn;
            const body = __xar_m_2.data;
            const rest1 = __xar_m_2.rest;
            return [
              sym("ok"),
              hrec(new Map([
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
  // local
  /** @caps (!io !fs-ro) */
  function httpsFetchPinnedImpl<K, U, V>(host: string, port: bigint, method: string, path: string, headers: ReadonlyMap<K, U> | null, body: string, expectedPub: string, timeoutMs: bigint): ReadonlyMap<string, V> | null {
    const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
    if ((!(stringp(method) &&
      al_truthy(tokenRangeP(method, 0n, al_len(method))) &&
      al_truthy(wireAtomP(reqPath)) &&
      al_truthy(wireAtomP(host)) &&
      (al_len(expectedPub) === 32n)))) {
      return null;
    } else {
      const conn = tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs);
      if ((conn === null)) {
        return null;
      } else {
        const wire = formatHttpRequestWire(host, port, method, reqPath, headers, body, null);
        const c2 = tls.acrTlsWrite(conn, wire);
        if ((c2 === null)) {
          return null;
        } else {
          const rr = tlsReadHttpResponseLoop(c2, "", method, timeoutMs, 16n);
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
      al_truthy(tokenRangeP(method, 0n, al_len(method))) &&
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
    } else if ((al_truthy(stop) || (tail(head(entries)) <= now))) {
      net.acrTcpClose(head(head(entries)));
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
      const entry = pending.get(head(keys));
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
      return al_wrap((al_len(idle.get(head(keys))) + poolIdleCount(idle, tail(keys))));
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
      const entries = poolExpireEntries(idle.get(key), nowNs, stop);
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
    } else if ((tail(head(entries)) <= now)) {
      net.acrTcpClose(head(head(entries)));
      return poolPopLive(tail(entries), now);
    } else {
      return cons(head(head(entries)), tail(entries));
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
      const cached = head(popped);
      const remEntries = tail(popped);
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
      const nextIdle = (al_truthy(retain) ? mapPut(idle, key, cons(cons(fd, al_wrap((now + idleNs))), live)) : (((!(entries === null)) && (live === null)) ? mapDel(idle, key) : (((!(entries === null)) && (al_len(live) < al_len(entries))) ? mapPut(idle, key, live) : idle)));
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
          new Map([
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
      const name = asciiLower(trimOws(al_str(head(keys))));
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
    if ((!(al_truthy(tokenRangeP(method, 0n, al_len(method))) &&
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
      return new Map([[sym("hits"), 0n], [sym("misses"), 0n], [sym("idle"), 0n]]);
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

