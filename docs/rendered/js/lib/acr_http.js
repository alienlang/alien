// [Alien pure view (js) | 189 fns, 9 structs | 105 effectful]
// effects: spawn=10
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_http

// export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

// import acr_net as net

// import acr_supervisor as sup

// import acr_tls as tls

/**
 * Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
 * detail), and rest the bytes already buffered past them.
 */
/** @typedef {[string, string, string]} AcrHttp__RdRes */

/** Parsed request line #(tag method path query version); an 'err result carries its detail as method. */
/** @typedef {[string, string, string, string, string]} AcrHttp__ReqLine */

/** Parsed status line #(tag version status reason); an 'err result carries its detail as version. */
/** @typedef {[string, string, bigint, string]} AcrHttp__StatusLine */

/** Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host). */
/** @typedef {[readonly string[], boolean, boolean, boolean, boolean]} AcrHttp__HdrState */

/** Result of reading an HTTP header block over TLS 1.3 (threading latest TLSConnection). */
/** @typedef {{ _tag: "AcrHttp__TlsHdrOk", conn: tls.Tlsconnection, block: string, rest: string } | { _tag: "AcrHttp__TlsHdrErr", conn: tls.Tlsconnection, tag: string, detail: string }} AcrHttp__TlsHdrRes */
/** @param {tls.Tlsconnection} conn @param {string} block @param {string} rest @returns {AcrHttp__TlsHdrRes} */
function AcrHttp__TlsHdrOk(conn, block, rest) { return { _tag: "AcrHttp__TlsHdrOk", conn, block, rest }; }
/** @param {tls.Tlsconnection} conn @param {string} tag @param {string} detail @returns {AcrHttp__TlsHdrRes} */
function AcrHttp__TlsHdrErr(conn, tag, detail) { return { _tag: "AcrHttp__TlsHdrErr", conn, tag, detail }; }

/** Result of reading a body/chunked body/line over TLS 1.3 (threading latest TLSConnection). */
/** @typedef {{ tag: "AcrHttp__TlsBufOk", conn: tls.Tlsconnection, data: string, rest: string } | { tag: "AcrHttp__TlsBufTooLarge", conn: tls.Tlsconnection, detail: string } | { tag: "AcrHttp__TlsBufErr", conn: tls.Tlsconnection, detail: string }} AcrHttp__TlsBufRes */
/** @param {tls.Tlsconnection} conn @param {string} data @param {string} rest @returns {AcrHttp__TlsBufRes} */
function AcrHttp__TlsBufOk(conn, data, rest) { return { tag: "AcrHttp__TlsBufOk", conn, data, rest }; }
/** @param {tls.Tlsconnection} conn @param {string} detail @returns {AcrHttp__TlsBufRes} */
function AcrHttp__TlsBufTooLarge(conn, detail) { return { tag: "AcrHttp__TlsBufTooLarge", conn, detail }; }
/** @param {tls.Tlsconnection} conn @param {string} detail @returns {AcrHttp__TlsBufRes} */
function AcrHttp__TlsBufErr(conn, detail) { return { tag: "AcrHttp__TlsBufErr", conn, detail }; }

/** Messages sent to the per-stream TLS writer actor backing chunked/SSE responses over HTTPS. */
/** @typedef {{ tag: "AcrHttp__TlsStreamWrite", replyTo: Pid<AcrHttp__TlsStreamAns>, wire: string } | { tag: "AcrHttp__TlsStreamFinish", replyTo: Pid<AcrHttp__TlsStreamAns>, wire: string } | { tag: "AcrHttp__TlsStreamFinishAck" } | { tag: "AcrHttp__TlsStreamCancel" }} AcrHttp__TlsStreamCmd */
/** @param {Pid<AcrHttp__TlsStreamAns>} replyTo @param {string} wire @returns {AcrHttp__TlsStreamCmd} */
function AcrHttp__TlsStreamWrite(replyTo, wire) { return { tag: "AcrHttp__TlsStreamWrite", replyTo, wire }; }
/** @param {Pid<AcrHttp__TlsStreamAns>} replyTo @param {string} wire @returns {AcrHttp__TlsStreamCmd} */
function AcrHttp__TlsStreamFinish(replyTo, wire) { return { tag: "AcrHttp__TlsStreamFinish", replyTo, wire }; }
/** @returns {AcrHttp__TlsStreamCmd} */
function AcrHttp__TlsStreamFinishAck() { return { tag: "AcrHttp__TlsStreamFinishAck" }; }
/** @returns {AcrHttp__TlsStreamCmd} */
function AcrHttp__TlsStreamCancel() { return { tag: "AcrHttp__TlsStreamCancel" }; }

/**
 * Replies from the per-stream TLS writer actor, plus the marker acr-http-stream-start leaves in its
 * caller's mailbox the moment it hands that connection's TLSConnection to a stream writer actor.
 * From then on the caller's own copy of the TLS state is stale: encrypting with it would reuse an
 * AEAD sequence number, so https-conn-serve-loop checks for this marker before writing a response.
 * TlsStreamGone is the self-addressed stand-in for the stream writer's one down notice (the writer is monitored
 * once, at stream start), left by whichever stream wait consumed that notice. TlsStreamProxyWrite and
 * TlsStreamProxyFinish carry replies from the one-shot linked proxy used by non-starter callers.
 */
/** @typedef {{ tag: "AcrHttp__TlsStreamWriteRes", from: Pid<AcrHttp__TlsStreamCmd>, ok: boolean } | { tag: "AcrHttp__TlsStreamFinishRes", from: Pid<AcrHttp__TlsStreamCmd>, ok: boolean, conn: (tls.Tlsconnection | null) } | { tag: "AcrHttp__TlsStreamTaken", writer: Pid<AcrHttp__TlsStreamCmd> } | { tag: "AcrHttp__TlsStreamGone", writer: Pid<AcrHttp__TlsStreamCmd> } | { tag: "AcrHttp__TlsStreamProxyWrite", from: Pid<AcrHttp__TlsStreamAns>, ok: boolean } | { tag: "AcrHttp__TlsStreamProxyFinish", from: Pid<AcrHttp__TlsStreamAns>, ok: boolean, conn: (tls.Tlsconnection | null) }} AcrHttp__TlsStreamAns */
/** @param {Pid<AcrHttp__TlsStreamCmd>} from @param {boolean} ok @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamWriteRes(from, ok) { return { tag: "AcrHttp__TlsStreamWriteRes", from, ok }; }
/** @param {Pid<AcrHttp__TlsStreamCmd>} from @param {boolean} ok @param {(tls.Tlsconnection | null)} conn @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamFinishRes(from, ok, conn) { return { tag: "AcrHttp__TlsStreamFinishRes", from, ok, conn }; }
/** @param {Pid<AcrHttp__TlsStreamCmd>} writer @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamTaken(writer) { return { tag: "AcrHttp__TlsStreamTaken", writer }; }
/** @param {Pid<AcrHttp__TlsStreamCmd>} writer @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamGone(writer) { return { tag: "AcrHttp__TlsStreamGone", writer }; }
/** @param {Pid<AcrHttp__TlsStreamAns>} from @param {boolean} ok @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamProxyWrite(from, ok) { return { tag: "AcrHttp__TlsStreamProxyWrite", from, ok }; }
/** @param {Pid<AcrHttp__TlsStreamAns>} from @param {boolean} ok @param {(tls.Tlsconnection | null)} conn @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamProxyFinish(from, ok, conn) { return { tag: "AcrHttp__TlsStreamProxyFinish", from, ok, conn }; }

/**
 * Mailbox protocol of a per-connection HTTP/HTTPS actor: the reaper only monitors and kills it, so no
 * module message is ever sent to the handle. The marker names that empty protocol and closes the reaper
 * alias chain; no value of it is built or sent.
 */
/** @typedef {{ tag: "AcrHttp__HttpConnUnmodelled" }} AcrHttp__HttpConnMsg */
/** @returns {AcrHttp__HttpConnMsg} */
function AcrHttp__HttpConnUnmodelled() { return { tag: "AcrHttp__HttpConnUnmodelled" }; }

/**
 * Handles the HTTPS reaper tracks in its active map: per-connection actors and the per-stream TLS
 * writers registered by 'track-writer, which it likewise only monitors and kills.
 */
/** @typedef {(AcrHttp__HttpConnMsg | AcrHttp__TlsStreamCmd)} AcrHttp__HttpsTracked */

/**
 * Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'track-writer wpid),
 * (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to) and (list 'stop reply-to).
 * The accept loop hands over a raw accepted socket; its TLS handshake runs inside the per-connection actor
 * the reaper spawns.
 */
/** @typedef {readonly (string | bigint | Pid<AcrHttp__HttpsTracked> | Pid<AcrHttp__TlsStreamCmd> | Pid<sup.Supnotice> | sup.Suppid)[]} AcrHttp__HttpsReaperMsg */

/**
 * Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
 * list commands (list 'accept fd), (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to)
 * and (list 'stop reply-to). Typed senders build those commands with cons so the wire list keeps one
 * closed-union element type.
 */
/** @typedef {(bigint | readonly (string | bigint | Pid<AcrHttp__HttpConnMsg> | Pid<sup.Supnotice> | sup.Suppid)[])} AcrHttp__HttpReaperMsg */

/** The manager transfers idle sockets; callers perform all connect/write/read operations. */
/** @typedef {{ tag: "AcrHttp__HttpPoolCheckout", replyTo: Pid<AcrHttp__HttpPoolReply>, nonce: bigint, key: string, deadline: bigint } | { tag: "AcrHttp__HttpPoolClaim", replyTo: Pid<AcrHttp__HttpPoolReply>, claimNonce: bigint } | { tag: "AcrHttp__HttpPoolRelease", replyTo: Pid<AcrHttp__HttpPoolReply>, claimNonce: bigint } | { tag: "AcrHttp__HttpPoolCheckin", replyTo: Pid<AcrHttp__HttpPoolReply>, nonce: bigint, key: string, fd: (bigint | null), hit: boolean, miss: boolean } | { tag: "AcrHttp__HttpPoolStats", replyTo: Pid<AcrHttp__HttpPoolReply>, nonce: bigint } | { tag: "AcrHttp__HttpPoolStop", replyTo: Pid<AcrHttp__HttpPoolReply>, nonce: bigint }} AcrHttp__HttpPoolCmd */
/** @param {Pid<AcrHttp__HttpPoolReply>} replyTo @param {bigint} nonce @param {string} key @param {bigint} deadline @returns {AcrHttp__HttpPoolCmd} */
function AcrHttp__HttpPoolCheckout(replyTo, nonce, key, deadline) { return { tag: "AcrHttp__HttpPoolCheckout", replyTo, nonce, key, deadline }; }
/** @param {Pid<AcrHttp__HttpPoolReply>} replyTo @param {bigint} claimNonce @returns {AcrHttp__HttpPoolCmd} */
function AcrHttp__HttpPoolClaim(replyTo, claimNonce) { return { tag: "AcrHttp__HttpPoolClaim", replyTo, claimNonce }; }
/** @param {Pid<AcrHttp__HttpPoolReply>} replyTo @param {bigint} claimNonce @returns {AcrHttp__HttpPoolCmd} */
function AcrHttp__HttpPoolRelease(replyTo, claimNonce) { return { tag: "AcrHttp__HttpPoolRelease", replyTo, claimNonce }; }
/** @param {Pid<AcrHttp__HttpPoolReply>} replyTo @param {bigint} nonce @param {string} key @param {(bigint | null)} fd @param {boolean} hit @param {boolean} miss @returns {AcrHttp__HttpPoolCmd} */
function AcrHttp__HttpPoolCheckin(replyTo, nonce, key, fd, hit, miss) { return { tag: "AcrHttp__HttpPoolCheckin", replyTo, nonce, key, fd, hit, miss }; }
/** @param {Pid<AcrHttp__HttpPoolReply>} replyTo @param {bigint} nonce @returns {AcrHttp__HttpPoolCmd} */
function AcrHttp__HttpPoolStats(replyTo, nonce) { return { tag: "AcrHttp__HttpPoolStats", replyTo, nonce }; }
/** @param {Pid<AcrHttp__HttpPoolReply>} replyTo @param {bigint} nonce @returns {AcrHttp__HttpPoolCmd} */
function AcrHttp__HttpPoolStop(replyTo, nonce) { return { tag: "AcrHttp__HttpPoolStop", replyTo, nonce }; }

/** A client response has textual fields, a numeric status, and normalized response headers. */
/** @typedef {(string | bigint | ReadonlyMap<string, (string | readonly string[])>)} AcrHttp__HttpResponseValue */

/** Replies are correlated with the pool PID so independent pools can share a caller mailbox. */
/** @typedef {{ tag: "AcrHttp__HttpPoolSocket", from: Pid<AcrHttp__HttpPoolCmd>, nonce: bigint, claimNonce: bigint, fd: (bigint | null) } | { tag: "AcrHttp__HttpPoolReturned", from: Pid<AcrHttp__HttpPoolCmd>, nonce: bigint } | { tag: "AcrHttp__HttpPoolCounts", from: Pid<AcrHttp__HttpPoolCmd>, nonce: bigint, counts: ReadonlyMap<string, bigint> } | { tag: "AcrHttp__HttpPoolStopped", from: Pid<AcrHttp__HttpPoolCmd>, nonce: bigint }} AcrHttp__HttpPoolReply */
/** @param {Pid<AcrHttp__HttpPoolCmd>} from @param {bigint} nonce @param {bigint} claimNonce @param {(bigint | null)} fd @returns {AcrHttp__HttpPoolReply} */
function AcrHttp__HttpPoolSocket(from, nonce, claimNonce, fd) { return { tag: "AcrHttp__HttpPoolSocket", from, nonce, claimNonce, fd }; }
/** @param {Pid<AcrHttp__HttpPoolCmd>} from @param {bigint} nonce @returns {AcrHttp__HttpPoolReply} */
function AcrHttp__HttpPoolReturned(from, nonce) { return { tag: "AcrHttp__HttpPoolReturned", from, nonce }; }
/** @param {Pid<AcrHttp__HttpPoolCmd>} from @param {bigint} nonce @param {ReadonlyMap<string, bigint>} counts @returns {AcrHttp__HttpPoolReply} */
function AcrHttp__HttpPoolCounts(from, nonce, counts) { return { tag: "AcrHttp__HttpPoolCounts", from, nonce, counts }; }
/** @param {Pid<AcrHttp__HttpPoolCmd>} from @param {bigint} nonce @returns {AcrHttp__HttpPoolReply} */
function AcrHttp__HttpPoolStopped(from, nonce) { return { tag: "AcrHttp__HttpPoolStopped", from, nonce }; }

/** Persistent keep-alive pinned HTTPS client session (thread latest returned value per request). */
class AcrHttp__HttpsSession {
  constructor(conn, host, port, buf) {
    this.conn = conn;
    this.host = host;
    this.port = port;
    this.buf = buf;
    Object.freeze(this);
  }
}

/**
 * Extract the underlying raw TCP file descriptor from an opaque TLSConnection without touching acr_tls.
 * The pattern lists every TLSConnection field (fd first, then keys, sequences, traffic secrets, KeyUpdate flag).
 */
// local
/** @param {tls.Tlsconnection} conn @returns {bigint} */
function acr_http__tlsConnFd(conn) {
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
/** @template U, V @param {ReadonlyMap<string, U>} m @returns {ReadonlyMap<string, V>} */
function acr_http__hrec(m) {
  const e = ((0n === 1n) ? sym("hrec") : m);
  return e;
}

/** Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF). */
// local
/** @param {bigint} b @returns {boolean} */
function acr_http__owsByteP(b) {
  return (
    al_bool((b === 32n)) ||
    (al_bool((b === 9n)) || (al_bool((b === 13n)) || al_bool((b === 10n))))
  );
}

/** Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function acr_http__findUpperLoop(s, i, n) {
  if ((i >= n)) {
    return n;
  } else if (al_truthy((() => {
    const b = al_at(s, i);
    return (al_bool((b >= 65n)) && al_bool((b <= 90n)));
  })())) {
    return i;
  } else {
    return acr_http__findUpperLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_http__lowerChunksLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const u = acr_http__findUpperLoop(s, i, n);
    if ((u >= n)) {
      return bytesConcat(reverse(((n > i) ? cons(al_sub(s, i, n), acc) : acc)));
    } else {
      const acc1 = ((u > i) ? cons(al_sub(s, i, u), acc) : acc);
      const lb = bytesByte(al_wrap((al_at(s, u) + 32n)));
      return acr_http__lowerChunksLoop(s, al_wrap((u + 1n)), n, cons(lb, acc1));
    }
  }
}

/** Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase. */
// local
/** @param {string} s @returns {string} */
function acr_http__asciiLower(s) {
  const n = al_len(s);
  const u = acr_http__findUpperLoop(s, 0n, n);
  if ((u >= n)) {
    return s;
  } else {
    return acr_http__lowerChunksLoop(s, 0n, n, null);
  }
}

/** Advances index i past leading HTTP optional whitespace. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function acr_http__trimLeftIdx(s, i, n) {
  if (((i >= n) || (!(al_truthy(acr_http__owsByteP(al_at(s, i))))))) {
    return i;
  } else {
    return acr_http__trimLeftIdx(s, al_wrap((i + 1n)), n);
  }
}

/** Retreats index hi past trailing HTTP optional whitespace. */
// local
/** @param {string} s @param {bigint} lo @param {bigint} hi @returns {bigint} */
function acr_http__trimRightIdx(s, lo, hi) {
  if (((hi <= lo) || (!(al_truthy(acr_http__owsByteP(al_at(s, al_wrap((hi - 1n))))))))) {
    return hi;
  } else {
    return acr_http__trimRightIdx(s, lo, al_wrap((hi - 1n)));
  }
}

/** Trims leading and trailing HTTP optional whitespace from s. */
// local
/** @param {string} s @returns {string} */
function acr_http__trimOws(s) {
  const n = al_len(s);
  const lo = acr_http__trimLeftIdx(s, 0n, n);
  const hi = acr_http__trimRightIdx(s, lo, n);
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
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function acr_http__parseUintLoop(s, i, n, acc) {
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
        return acr_http__parseUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
      }
    }
  }
}

/** Parses a trimmed non-negative decimal integer string, returning -1 on invalid input. */
// local
/** @param {string} raw @returns {bigint} */
function acr_http__parseNonnegInt(raw) {
  const s = acr_http__trimOws(raw);
  const n = al_len(s);
  if ((n === 0n)) {
    return -1n;
  } else {
    return acr_http__parseUintLoop(s, 0n, n, 0n);
  }
}

/** Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit. */
// local
/** @param {bigint} b @returns {bigint} */
function acr_http__hexDigitVal(b) {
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
/** @param {bigint} b @returns {boolean} */
function acr_http__ctlByteP(b) {
  return ((al_bool((b < 32n)) && al_bool((!(b === 9n)))) || al_bool((b === 127n)));
}

/**
 * Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
 * With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
 * adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
 */
// local
/** @param {bigint} w @returns {boolean} */
function acr_http__visibleAsciiWordP(w) {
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
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_http__noCtlLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (((al_wrap((i + 4n)) <= n) && al_truthy(acr_http__visibleAsciiWordP(bytesU32At(s, i))))) {
    return acr_http__noCtlLoop(s, al_wrap((i + 4n)), n);
  } else if (al_truthy(acr_http__ctlByteP(al_at(s, i)))) {
    return null;
  } else {
    return acr_http__noCtlLoop(s, al_wrap((i + 1n)), n);
  }
}

/**
 * Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
 * Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
 */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {boolean} sawWs @returns {boolean} */
function acr_http__chunkExtOkP(s, i, n, sawWs) {
  if ((i >= n)) {
    return al_bool((!al_truthy(sawWs)));
  } else {
    const b = al_at(s, i);
    if (((b === 32n) || (b === 9n))) {
      return acr_http__chunkExtOkP(s, al_wrap((i + 1n)), n, true);
    } else if ((b === 59n)) {
      return acr_http__noCtlLoop(s, al_wrap((i + 1n)), n);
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
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @param {bigint} digits @returns {bigint} */
function acr_http__parseHexLoop(s, i, n, acc, digits) {
  if ((i >= n)) {
    if ((digits > 0n)) {
      return acc;
    } else {
      return -1n;
    }
  } else {
    const v = acr_http__hexDigitVal(al_at(s, i));
    if ((v >= 0n)) {
      if ((acc > 72057594037927935n)) {
        return -1n;
      } else {
        return acr_http__parseHexLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 16n)) + v)), al_wrap((digits + 1n)));
      }
    } else if (((digits > 0n) && al_truthy(acr_http__chunkExtOkP(s, i, n, null)))) {
      return acc;
    } else {
      return -1n;
    }
  }
}

/** Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error. */
// local
/** @param {string} s @returns {bigint} */
function acr_http__parseHexInt(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return -1n;
  } else {
    return acr_http__parseHexLoop(s, 0n, n, 0n, 0n);
  }
}

/** Encodes a single 0..15 nibble into its lowercase ASCII hex byte string. */
// local
/** @param {bigint} d @returns {string} */
function acr_http__nibbleToHex(d) {
  return bytesByte(((d < 10n) ? al_wrap((48n + d)) : al_wrap((87n + d))));
}

/** Builds reversed lowercase hex digit chunks for positive integer n. */
// local
/** @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_http__intToHexLoop(n, acc) {
  if ((n === 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_http__intToHexLoop(al_div(n, 16n), cons(acr_http__nibbleToHex(al_mod(n, 16n)), acc));
  }
}

/** Formats a non-negative integer as a lowercase hexadecimal string. */
// local
/** @param {bigint} n @returns {string} */
function acr_http__intToHex(n) {
  if ((n <= 0n)) {
    return "0";
  } else {
    return acr_http__intToHexLoop(n, null);
  }
}

/** Returns t if string s begins with prefix. */
// local
/** @param {string} s @param {string} prefix @returns {boolean} */
function acr_http__startsWithP(s, prefix) {
  const ns = al_len(s);
  const np = al_len(prefix);
  return ((np <= ns) ? stringEqAt(s, 0n, prefix) : null);
}

/** Returns the standard HTTP/1.1 reason phrase for status code. */
// local
/** @param {bigint} code @returns {string} */
function acr_http__statusReason(code) {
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
/** @param {bigint} code @returns {string} */
function acr_http__formatStatusLine(code) {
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
      return ("HTTP/1.1 " + al_str(code) + " " + acr_http__statusReason(code) + "\r\n");
    }
  }
}

/** Extracts an integer option from opts map or returns default-val (non-integer values fall back too). */
// local
/** @template U @param {(ReadonlyMap<string, U> | null)} opts @param {string} key @param {bigint} defaultVal @returns {bigint} */
function acr_http__optI64(opts, key, defaultVal) {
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
/** @param {string} raw @param {bigint} lo @param {string} target @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_http__eqCiSliceLoop(raw, lo, target, i, n) {
  if ((i >= n)) {
    return true;
  } else {
    const b0 = al_at(raw, al_wrap((lo + i)));
    const b = (((b0 >= 65n) && (b0 <= 90n)) ? al_wrap((b0 + 32n)) : b0);
    if ((b === al_at(target, i))) {
      return acr_http__eqCiSliceLoop(raw, lo, target, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively. */
// local
/** @param {string} raw @param {bigint} lo @param {bigint} hi @param {string} target @returns {boolean} */
function acr_http__eqCiSliceP(raw, lo, hi, target) {
  const n = al_len(target);
  return (
    (al_wrap((hi - lo)) === n)
      ? al_or(stringEqAt(raw, lo, target), () => acr_http__eqCiSliceLoop(raw, lo, target, 0n, n))
      : null
  );
}

/** Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies. */
// local
/** @param {string} raw @param {bigint} lo @param {bigint} hi @returns {string} */
function acr_http__internHeaderName(raw, lo, hi) {
  const n = al_wrap((hi - lo));
  if ((n === 4n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "host"))) {
      return "host";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else if ((n === 6n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "accept"))) {
      return "accept";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else if ((n === 10n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "connection"))) {
      return "connection";
    } else if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "user-agent"))) {
      return "user-agent";
    } else if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "set-cookie"))) {
      return "set-cookie";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else if ((n === 12n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "content-type"))) {
      return "content-type";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else if ((n === 14n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "content-length"))) {
      return "content-length";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else if ((n === 15n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "accept-encoding"))) {
      return "accept-encoding";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else if ((n === 17n)) {
    if (al_truthy(acr_http__eqCiSliceP(raw, lo, hi, "transfer-encoding"))) {
      return "transfer-encoding";
    } else {
      return acr_http__asciiLower(al_sub(raw, lo, hi));
    }
  } else {
    return acr_http__asciiLower(al_sub(raw, lo, hi));
  }
}

/** Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent). */
// local
/** @param {bigint} b @returns {boolean} */
function acr_http__tcharP(b) {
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
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_http__tokenLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(acr_http__tcharP(al_at(s, i)))) {
    return acr_http__tokenLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Returns t if s[lo..hi) is a non-empty RFC 9110 token. */
// local
/** @param {string} s @param {bigint} lo @param {bigint} hi @returns {boolean} */
function acr_http__tokenRangeP(s, lo, hi) {
  return ((lo < hi) ? acr_http__tokenLoop(s, lo, hi) : null);
}

/** Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_http__atomLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const b = al_at(s, i);
    return (al_bool((b <= 32n)) || al_bool((b === 127n)));
  })())) {
    return null;
  } else {
    return acr_http__atomLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host. */
// local
/** @param {string} s @returns {boolean} */
function acr_http__wireAtomP(s) {
  return (stringp(s) ? ((al_len(s) > 0n) ? acr_http__atomLoop(s, 0n, al_len(s)) : null) : null);
}

/** Returns t if every LF found in s at or after pos is directly preceded by CR. */
// local
/** @param {string} s @param {bigint} pos @returns {boolean} */
function acr_http__lfPairedLoop(s, pos) {
  const i = bytesFindByte(s, pos, 10n);
  if ((i < 0n)) {
    return true;
  } else if (((i === 0n) || (!(al_at(s, al_wrap((i - 1n))) === 13n)))) {
    return null;
  } else {
    return acr_http__lfPairedLoop(s, al_wrap((i + 1n)));
  }
}

/** Returns t if every CR found in s[pos..n) is directly followed by LF. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @returns {boolean} */
function acr_http__crPairedLoop(s, pos, n) {
  const i = bytesFindByte(s, pos, 13n);
  if ((i < 0n)) {
    return true;
  } else if (((al_wrap((i + 1n)) >= n) || (!(al_at(s, al_wrap((i + 1n))) === 10n)))) {
    return null;
  } else {
    return acr_http__crPairedLoop(s, al_wrap((i + 1n)), n);
  }
}

/**
 * Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
 * honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
 */
// local
/** @param {string} blk @returns {boolean} */
function acr_http__headFramingOkP(blk) {
  return (
    (bytesFindByte(blk, 0n, 0n) < 0n)
      ? (
        al_truthy(acr_http__crPairedLoop(blk, 0n, al_len(blk)))
          ? acr_http__lfPairedLoop(blk, 0n)
          : null
      )
      : null
  );
}

/** Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order. */
// local
/** @param {readonly string[]} revExtras @param {readonly string[]} acc @returns {readonly string[]} */
function acr_http__dupChunksLoop(revExtras, acc) {
  if ((revExtras === null)) {
    return acc;
  } else {
    return acr_http__dupChunksLoop(tail(revExtras), cons(", ", cons(head(revExtras), acc)));
  }
}

/**
 * Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
 * a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
 */
// local
/** @template V @param {ReadonlyMap<string, V>} acc0 @param {ReadonlyMap<string, readonly string[]>} dups @param {readonly string[]} keys @returns {ReadonlyMap<string, V>} */
function acr_http__mergeDupsLoop(acc0, dups, keys) {
  const acc = ((0n === 1n) ? sym("acc") : acc0);
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const nv = (
      al_equal(k, "set-cookie")
        ? cons(acc.get(k), reverse(dups.get(k)))
        : bytesConcat(cons(acc.get(k), acr_http__dupChunksLoop(dups.get(k), null)))
    );
    return acr_http__mergeDupsLoop(mapPut(acc, k, nv), dups, tail(keys));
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
/** @param {string} raw @param {bigint} pos @param {bigint} n @param {ReadonlyMap<string, string>} acc @param {ReadonlyMap<string, readonly string[]>} dups @param {bigint} ndups @param {boolean} strict @returns {(ReadonlyMap<string, string> | null)} */
function acr_http__parseHeadersLoop(raw, pos, n, acc, dups, ndups, strict) {
  if ((pos >= n)) {
    if ((ndups === 0n)) {
      return acc;
    } else {
      return acr_http__mergeDupsLoop(acc, dups, mapKeys(dups));
    }
  } else {
    const crlf = stringFind(raw, "\r\n", pos);
    const eol = ((crlf >= 0n) ? crlf : n);
    const nextPos = ((crlf >= 0n) ? al_wrap((crlf + 2n)) : n);
    if ((eol === pos)) {
      return acr_http__parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict);
    } else {
      const colon = bytesFindByte(raw, pos, 58n);
      if ((al_truthy(strict) &&
        ((colon < 0n) ||
          (colon >= eol) ||
          (!(al_truthy(acr_http__tokenRangeP(raw, pos, colon)))) ||
          (!(al_truthy(acr_http__noCtlLoop(raw, al_wrap((colon + 1n)), eol))))))) {
        return null;
      } else if (((colon < 0n) || (colon >= eol))) {
        return acr_http__parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict);
      } else {
        const klo = (al_truthy(strict) ? pos : acr_http__trimLeftIdx(raw, pos, colon));
        const khi = (al_truthy(strict) ? colon : acr_http__trimRightIdx(raw, klo, colon));
        if ((khi <= klo)) {
          return acr_http__parseHeadersLoop(raw, nextPos, n, acc, dups, ndups, strict);
        } else {
          const k = acr_http__internHeaderName(raw, klo, khi);
          const vlo = acr_http__trimLeftIdx(raw, al_wrap((colon + 1n)), eol);
          const vhi = acr_http__trimRightIdx(raw, vlo, eol);
          const v = ((vlo < vhi) ? al_sub(raw, vlo, vhi) : "");
          if (acc.has(k)) {
            if ((al_truthy(strict) && al_equal(k, "host"))) {
              return null;
            } else {
              return acr_http__parseHeadersLoop(raw, nextPos, n, acc, mapPut(dups, k, cons(v, (dups.has(k) ? dups.get(k) : null))), al_wrap((ndups + 1n)), strict);
            }
          } else {
            return acr_http__parseHeadersLoop(raw, nextPos, n, mapPut(acc, k, v), dups, ndups, strict);
          }
        }
      }
    }
  }
}

/** Returns a canonical static method string when raw[lo..hi) matches a common HTTP method. */
// local
/** @param {string} raw @param {bigint} lo @param {bigint} hi @returns {string} */
function acr_http__internMethod(raw, lo, hi) {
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
/** @param {string} raw @param {bigint} lo @param {bigint} hi @returns {string} */
function acr_http__internVersion(raw, lo, hi) {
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
/** @param {string} raw @param {bigint} lo @param {bigint} hi @returns {boolean} */
function acr_http__http1VersionRangeP(raw, lo, hi) {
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
/** @param {string} raw @param {bigint} start @param {bigint} n @returns {AcrHttp__ReqLine} */
function acr_http__parseRequestLineRange(raw, start, n) {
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
      if ((!(((!(known === null)) || al_truthy(acr_http__tokenRangeP(raw, start, sp1))) &&
        al_truthy(acr_http__atomLoop(raw, tlo, sp2)) &&
        al_truthy(acr_http__http1VersionRangeP(raw, al_wrap((sp2 + 1n)), n))))) {
        return [sym("err"), "bad request line", "", "", ""];
      } else {
        const method = ((known === null) ? acr_http__internMethod(raw, start, sp1) : known);
        const qidx = bytesFindByte(raw, tlo, 63n);
        const hasQ = (al_bool((qidx >= tlo)) && al_bool((qidx < sp2)));
        const path = (al_truthy(hasQ) ? al_sub(raw, tlo, qidx) : al_sub(raw, tlo, sp2));
        const query = (al_truthy(hasQ) ? al_sub(raw, al_wrap((qidx + 1n)), sp2) : "");
        const version = acr_http__internVersion(raw, al_wrap((sp2 + 1n)), n);
        return [sym("ok"), method, path, query, version];
      }
    }
  }
}

/** Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 ""). */
// local
/** @param {string} line @returns {AcrHttp__StatusLine} */
function acr_http__parseStatusLine(line) {
  const n = al_len(line);
  const sp1 = bytesFindByte(line, 0n, 32n);
  if ((sp1 <= 0n)) {
    return [sym("err"), "bad status line", 0n, ""];
  } else {
    const version = al_sub(line, 0n, sp1);
    const sp2 = bytesFindByte(line, al_wrap((sp1 + 1n)), 32n);
    const codeStr = ((sp2 >= 0n) ? al_sub(line, al_wrap((sp1 + 1n)), sp2) : al_sub(line, al_wrap((sp1 + 1n)), n));
    const reason = (((sp2 >= 0n) && (al_wrap((sp2 + 1n)) < n)) ? al_sub(line, al_wrap((sp2 + 1n)), n) : "");
    const code = acr_http__parseNonnegInt(codeStr);
    if (((code < 100n) || (code > 999n))) {
      return [sym("err"), "invalid status code", 0n, ""];
    } else {
      return [sym("ok"), version, code, reason];
    }
  }
}

/** Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower. */
// local
/** @param {string} val @param {bigint} pos @param {bigint} n @param {string} targetLower @returns {boolean} */
function acr_http__headerHasTokenCiLoop(val, pos, n, targetLower) {
  if ((pos >= n)) {
    return null;
  } else {
    const comma = bytesFindByte(val, pos, 44n);
    const segEnd = ((comma >= 0n) ? comma : n);
    const lo = acr_http__trimLeftIdx(val, pos, segEnd);
    const hi = acr_http__trimRightIdx(val, lo, segEnd);
    if (al_truthy(acr_http__eqCiSliceP(val, lo, hi, targetLower))) {
      return true;
    } else if ((comma < 0n)) {
      return null;
    } else {
      return acr_http__headerHasTokenCiLoop(val, al_wrap((comma + 1n)), n, targetLower);
    }
  }
}

/** Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive). */
// local
/** @param {string} val @param {string} targetLower @returns {boolean} */
function acr_http__headerHasTokenCiP(val, targetLower) {
  return acr_http__headerHasTokenCiLoop(val, 0n, al_len(val), targetLower);
}

/** Determines whether an HTTP connection should be kept alive given version and lowercased headers. */
// local
/** @param {string} version @param {ReadonlyMap<string, string>} headers @returns {boolean} */
function acr_http__shouldKeepAliveP(version, headers) {
  const conn = (headers.has("connection") ? headers.get("connection") : "");
  if ((al_len(conn) === 0n)) {
    return al_bool((!(al_equal(version, "HTTP/1.0"))));
  } else if ((al_equal(conn, "keep-alive") || al_equal(conn, "Keep-Alive"))) {
    return true;
  } else if ((al_equal(conn, "close") || al_equal(conn, "Close"))) {
    return null;
  } else if (al_truthy(acr_http__headerHasTokenCiP(conn, "close"))) {
    return null;
  } else if (al_equal(version, "HTTP/1.0")) {
    return acr_http__headerHasTokenCiP(conn, "keep-alive");
  } else {
    return true;
  }
}

/** Accepts URI unreserved and sub-delimiter bytes; duplicate Host lines are rejected separately. */
// local
/** @param {bigint} b @returns {boolean} */
function acr_http__hostNameByteP(b) {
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
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_http__hostNameLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else {
    const b = al_at(s, i);
    if (al_truthy(acr_http__hostNameByteP(b))) {
      return acr_http__hostNameLoop(s, al_wrap((i + 1n)), n);
    } else if ((b === 37n)) {
      return (
        (al_wrap((i + 2n)) < n)
          ? (
            (acr_http__hexDigitVal(al_at(s, al_wrap((i + 1n)))) >= 0n)
              ? (
                (acr_http__hexDigitVal(al_at(s, al_wrap((i + 2n)))) >= 0n)
                  ? acr_http__hostNameLoop(s, al_wrap((i + 3n)), n)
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
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_http__hostPortLoop(s, i, n) {
  return (
    (i >= n)
      ? true
      : (() => {
        const b = al_at(s, i);
        return ((b >= 48n) ? ((b <= 57n) ? acr_http__hostPortLoop(s, al_wrap((i + 1n)), n) : null) : null);
      })()
  );
}

/** Checks the nonempty address suffix of an IPvFuture literal. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_http__hostFutureAddressLoop(s, i, end) {
  return (
    (i >= end)
      ? true
      : (() => {
        const b = al_at(s, i);
        return (
          al_truthy(al_or(acr_http__hostNameByteP(b), () => al_bool((b === 58n))))
            ? acr_http__hostFutureAddressLoop(s, al_wrap((i + 1n)), end)
            : null
        );
      })()
  );
}

/** Checks the hex version before the separating dot in a bracketed IPvFuture literal. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_http__hostFutureVersionLoop(s, i, end) {
  return (
    (i < end)
      ? (() => {
        const b = al_at(s, i);
        if ((acr_http__hexDigitVal(b) >= 0n)) {
          return acr_http__hostFutureVersionLoop(s, al_wrap((i + 1n)), end);
        } else if ((b === 46n)) {
          return (
            (i > 2n)
              ? ((al_wrap((i + 1n)) < end) ? acr_http__hostFutureAddressLoop(s, al_wrap((i + 1n)), end) : null)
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
/** @param {string} s @param {bigint} end @returns {boolean} */
function acr_http__hostIpLiteralP(s, end) {
  const first = al_at(s, 1n);
  if (((first === 86n) || (first === 118n))) {
    return acr_http__hostFutureVersionLoop(s, 2n, end);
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
/** @param {string} method @param {string} path @returns {boolean} */
function acr_http__targetAuthorityP(method, path) {
  return (
    al_equal(method, "CONNECT")
      ? true
      : (
        (!(al_truthy(acr_http__startsWithP(path, "/"))))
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
/** @param {string} version @param {string} method @param {string} path @param {ReadonlyMap<string, string>} headers @returns {boolean} */
function acr_http__requestHostOkP(version, method, path, headers) {
  const host = headers.get("host");
  if ((host === null)) {
    return al_equal(version, "HTTP/1.0");
  } else {
    const n = al_len(host);
    if ((n === 0n)) {
      return al_bool((!(al_truthy(acr_http__targetAuthorityP(method, path)))));
    } else if ((al_at(host, 0n) === 91n)) {
      const end = bytesFindByte(host, 1n, 93n);
      const after = al_wrap((end + 1n));
      return (
        (end > 1n)
          ? (
            al_truthy(acr_http__hostIpLiteralP(host, end))
              ? (
                (after === n)
                  ? true
                  : ((al_at(host, after) === 58n) ? acr_http__hostPortLoop(host, al_wrap((after + 1n)), n) : null)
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
            al_truthy(acr_http__hostNameLoop(host, 0n, end))
              ? ((end === n) ? true : acr_http__hostPortLoop(host, al_wrap((end + 1n)), n))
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
/** @param {bigint} fd @param {string} buf @param {bigint} start @param {bigint} maxBytes @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {[string, string, bigint, bigint]} */
function acr_http__readHeaderRange(fd, buf, start, maxBytes, timeoutMs, scanFrom) {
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
      return acr_http__readHeaderRange(fd, chunk, 0n, maxBytes, timeoutMs, 0n);
    } else {
      const nextBuf = (((start === 0n) ? buf : al_sub(buf, start, blen)) + chunk);
      const nextScan = ((pending > 3n) ? al_wrap((pending - 3n)) : 0n);
      return acr_http__readHeaderRange(fd, nextBuf, 0n, maxBytes, timeoutMs, nextScan);
    }
  }
}

/** Extracts the body or pipeline bytes after the delimiter, sharing the empty string when possible. */
// local
/** @param {string} buf @param {bigint} idx @returns {string} */
function acr_http__afterHeader(buf, idx) {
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
/** @param {bigint} fd @param {string} buf @param {bigint} maxBytes @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readHeaderBlock(fd, buf, maxBytes, timeoutMs, scanFrom) {
  const hr = acr_http__readHeaderRange(fd, buf, 0n, maxBytes, timeoutMs, scanFrom);
  if (al_eq(al_at(hr, 0n), sym("ok"))) {
    return [
      sym("ok"),
      al_sub((al_at(hr, 1n)), 0n, al_at(hr, 2n)),
      acr_http__afterHeader(al_at(hr, 1n), al_at(hr, 2n))
    ];
  } else {
    return [al_at(hr, 0n), al_at(hr, 1n), ""];
  }
}

/** Reads remaining bytes into reversed chunk list until exactly want bytes are collected. */
// local
/** @param {bigint} fd @param {bigint} want @param {bigint} got @param {bigint} timeoutMs @param {readonly string[]} chunks @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readExactLoop(fd, want, got, timeoutMs, chunks) {
  if ((got >= want)) {
    return [sym("ok"), bytesConcat(reverse(chunks)), ""];
  } else {
    const rem = al_wrap((want - got));
    const ask = ((rem < 16384n) ? rem : 16384n);
    const chunk = net.acrTcpReadOpt(fd, ask, timeoutMs);
    if (((chunk === null) || (al_len(chunk) === 0n))) {
      return [sym("err"), "unexpected eof or timeout reading body", ""];
    } else {
      return acr_http__readExactLoop(fd, want, al_wrap((got + al_len(chunk))), timeoutMs, cons(chunk, chunks));
    }
  }
}

/** Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail ""). */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} want @param {bigint} timeoutMs @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readExactBody(fd, buf, want, timeoutMs) {
  const blen = al_len(buf);
  if ((want <= 0n)) {
    return [sym("ok"), "", buf];
  } else if ((blen >= want)) {
    return [sym("ok"), al_sub(buf, 0n, want), al_sub(buf, want, blen)];
  } else if ((blen === 0n)) {
    return acr_http__readExactLoop(fd, want, 0n, timeoutMs, null);
  } else {
    return acr_http__readExactLoop(fd, want, blen, timeoutMs, [buf]);
  }
}

/** Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail ""). */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} maxLine @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readLineCrlf(fd, buf, maxLine, timeoutMs, scanFrom) {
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
        return acr_http__readLineCrlf(fd, nextBuf, maxLine, timeoutMs, nextScan);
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
/** @param {bigint} fd @param {string} buf @param {bigint} timeoutMs @param {bigint} maxLines @caps !io @returns {AcrHttp__RdRes} */
function acr_http__consumeTrailers(fd, buf, timeoutMs, maxLines) {
  if ((maxLines <= 0n)) {
    return [sym("err"), "too many trailer lines", ""];
  } else {
    const lr = acr_http__readLineCrlf(fd, buf, 8192n, timeoutMs, 0n);
    if ((!(al_eq(al_at(lr, 0n), sym("ok"))))) {
      return lr;
    } else {
      const line = al_at(lr, 1n);
      const rest = al_at(lr, 2n);
      if ((al_len(line) === 0n)) {
        return [sym("ok"), "", rest];
      } else if ((!(al_truthy(acr_http__noCtlLoop(line, 0n, al_len(line)))))) {
        return [sym("err"), "invalid trailer line", ""];
      } else {
        return acr_http__consumeTrailers(fd, rest, timeoutMs, al_wrap((maxLines - 1n)));
      }
    }
  }
}

/**
 * Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
 * #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
 */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} maxBody @param {bigint} timeoutMs @param {bigint} total @param {readonly string[]} parts @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readChunkedLoop(fd, buf, maxBody, timeoutMs, total, parts) {
  const lr = acr_http__readLineCrlf(fd, buf, 1024n, timeoutMs, 0n);
  if ((!(al_eq(al_at(lr, 0n), sym("ok"))))) {
    return lr;
  } else {
    const szLine = al_at(lr, 1n);
    const buf1 = al_at(lr, 2n);
    const sz = acr_http__parseHexInt(szLine);
    if ((sz < 0n)) {
      return [sym("err"), "invalid chunk size", ""];
    } else if ((sz === 0n)) {
      const tr = acr_http__consumeTrailers(fd, buf1, timeoutMs, 64n);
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
      const br = acr_http__readExactBody(fd, buf1, sz, timeoutMs);
      if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
        return br;
      } else {
        const chunkData = al_at(br, 1n);
        const buf2 = al_at(br, 2n);
        const cr = acr_http__readExactBody(fd, buf2, 2n, timeoutMs);
        if ((!(al_eq(al_at(cr, 0n), sym("ok"))))) {
          return cr;
        } else if ((!(al_equal(al_at(cr, 1n), "\r\n")))) {
          return [sym("err"), "missing chunk CRLF", ""];
        } else {
          return acr_http__readChunkedLoop(fd, al_at(cr, 2n), maxBody, timeoutMs, al_wrap((total + sz)), cons(chunkData, parts));
        }
      }
    }
  }
}

/** Reads all remaining bytes from fd until clean EOF, bounded by max-body. */
// local
/** @param {bigint} fd @param {bigint} maxBody @param {bigint} timeoutMs @param {bigint} total @param {readonly string[]} chunks @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readUntilEofLoop(fd, maxBody, timeoutMs, total, chunks) {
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
      return acr_http__readUntilEofLoop(fd, maxBody, timeoutMs, al_wrap((total + al_len(chunk))), cons(chunk, chunks));
    }
  }
}

/** Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely). */
// local
/** @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_http__tlsChunkDeadline(timeoutMs) {
  if ((timeoutMs < 0n)) {
    return -1n;
  } else {
    return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
  }
}

/** Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired. */
// local
/** @param {bigint} deadlineNs @caps !io @returns {bigint} */
function acr_http__tlsChunkMsLeft(deadlineNs) {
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
/** @param {tls.Tlsconnection} conn @param {bigint} deadlineNs @param {bigint} remEmpty @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_http__tlsReadChunkLoop(conn, deadlineNs, remEmpty) {
  const rd = tls.acrTlsRead(conn, acr_http__tlsChunkMsLeft(deadlineNs));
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
      return acr_http__tlsReadChunkLoop(head(rd), deadlineNs, al_wrap((remEmpty - 1n)));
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
/** @param {tls.Tlsconnection} conn @param {bigint} timeoutMs @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_http__tlsReadChunk(conn, timeoutMs) {
  return acr_http__tlsReadChunkLoop(conn, acr_http__tlsChunkDeadline(timeoutMs), 16n);
}

/** Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes. */
// local
/** @param {tls.Tlsconnection} conn @param {string} buf @param {bigint} maxBytes @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {AcrHttp__TlsHdrRes} */
function acr_http__tlsReadHeaderBlock(conn, buf, maxBytes, timeoutMs, scanFrom) {
  const blen = al_len(buf);
  if ((blen === 0n)) {
    const rd = acr_http__tlsReadChunk(conn, timeoutMs);
    if ((rd === null)) {
      return AcrHttp__TlsHdrErr(conn, sym("timeout"), "header read timeout");
    } else if ((al_len(tail(rd)) === 0n)) {
      return AcrHttp__TlsHdrErr(head(rd), sym("eof"), "clean eof");
    } else {
      return acr_http__tlsReadHeaderBlock(head(rd), tail(rd), maxBytes, timeoutMs, 0n);
    }
  } else {
    const idx = stringFind(buf, "\r\n\r\n", scanFrom);
    if ((idx >= 0n)) {
      if ((idx > maxBytes)) {
        return AcrHttp__TlsHdrErr(conn, sym("too-large"), "header too large");
      } else {
        const after = al_wrap((idx + 4n));
        return AcrHttp__TlsHdrOk(conn, al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen)));
      }
    } else if ((blen >= al_wrap((maxBytes + 4n)))) {
      return AcrHttp__TlsHdrErr(conn, sym("too-large"), "header too large");
    } else {
      const rd = acr_http__tlsReadChunk(conn, timeoutMs);
      if ((rd === null)) {
        return AcrHttp__TlsHdrErr(conn, sym("timeout"), "header read timeout");
      } else if ((al_len(tail(rd)) === 0n)) {
        return AcrHttp__TlsHdrErr(head(rd), sym("eof-partial"), "unexpected eof in headers");
      } else {
        const nextBuf = (buf + tail(rd));
        const nextScan = ((blen > 3n) ? al_wrap((blen - 3n)) : 0n);
        return acr_http__tlsReadHeaderBlock(head(rd), nextBuf, maxBytes, timeoutMs, nextScan);
      }
    }
  }
}

/** Reads remaining TLS bytes into reversed chunk list until at least want bytes are collected. */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} want @param {bigint} got @param {bigint} timeoutMs @param {readonly string[]} chunks @caps !io @returns {AcrHttp__TlsBufRes} */
function acr_http__tlsReadExactLoop(conn, want, got, timeoutMs, chunks) {
  if ((got >= want)) {
    const joined = bytesConcat(reverse(chunks));
    const jlen = al_len(joined);
    return AcrHttp__TlsBufOk(
      conn,
      al_sub(joined, 0n, want),
      ((jlen === want) ? "" : al_sub(joined, want, jlen))
    );
  } else {
    const rd = acr_http__tlsReadChunk(conn, timeoutMs);
    if ((rd === null)) {
      return AcrHttp__TlsBufErr(conn, "unexpected eof or timeout reading body");
    } else if ((al_len(tail(rd)) === 0n)) {
      return AcrHttp__TlsBufErr(head(rd), "unexpected eof reading body");
    } else {
      return acr_http__tlsReadExactLoop(head(rd), want, al_wrap((got + al_len(tail(rd)))), timeoutMs, cons(tail(rd), chunks));
    }
  }
}

/** Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes. */
// local
/** @param {tls.Tlsconnection} conn @param {string} buf @param {bigint} want @param {bigint} timeoutMs @caps !io @returns {AcrHttp__TlsBufRes} */
function acr_http__tlsReadExactBody(conn, buf, want, timeoutMs) {
  const blen = al_len(buf);
  if ((want <= 0n)) {
    return AcrHttp__TlsBufOk(conn, "", buf);
  } else if ((blen >= want)) {
    return AcrHttp__TlsBufOk(conn, al_sub(buf, 0n, want), al_sub(buf, want, blen));
  } else if ((blen === 0n)) {
    return acr_http__tlsReadExactLoop(conn, want, 0n, timeoutMs, null);
  } else {
    return acr_http__tlsReadExactLoop(conn, want, blen, timeoutMs, [buf]);
  }
}

/** Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes. */
// local
/** @param {tls.Tlsconnection} conn @param {string} buf @param {bigint} maxLine @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {AcrHttp__TlsBufRes} */
function acr_http__tlsReadLineCrlf(conn, buf, maxLine, timeoutMs, scanFrom) {
  const idx = stringFind(buf, "\r\n", scanFrom);
  if ((idx >= 0n)) {
    if ((idx > maxLine)) {
      return AcrHttp__TlsBufErr(conn, "line too long");
    } else {
      return AcrHttp__TlsBufOk(conn, al_sub(buf, 0n, idx), al_sub(buf, al_wrap((idx + 2n)), al_len(buf)));
    }
  } else {
    const blen = al_len(buf);
    if ((blen >= al_wrap((maxLine + 2n)))) {
      return AcrHttp__TlsBufErr(conn, "line too long");
    } else {
      const rd = acr_http__tlsReadChunk(conn, timeoutMs);
      if ((rd === null)) {
        return AcrHttp__TlsBufErr(conn, "unexpected eof or timeout reading line");
      } else if ((al_len(tail(rd)) === 0n)) {
        return AcrHttp__TlsBufErr(head(rd), "unexpected eof reading line");
      } else {
        const nextBuf = ((blen === 0n) ? tail(rd) : (buf + tail(rd)));
        const nextScan = ((blen > 1n) ? al_wrap((blen - 1n)) : 0n);
        return acr_http__tlsReadLineCrlf(head(rd), nextBuf, maxLine, timeoutMs, nextScan);
      }
    }
  }
}

/** Consumes trailing chunked headers over TLS until an empty CRLF line. */
// local
/** @param {tls.Tlsconnection} conn @param {string} buf @param {bigint} timeoutMs @param {bigint} maxLines @caps !io @returns {AcrHttp__TlsBufRes} */
function acr_http__tlsConsumeTrailers(conn, buf, timeoutMs, maxLines) {
  if ((maxLines <= 0n)) {
    return AcrHttp__TlsBufErr(conn, "too many trailer lines");
  } else {
    const __xar_m = acr_http__tlsReadLineCrlf(conn, buf, 8192n, timeoutMs, 0n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsBufErr")) {
      const c1 = __xar_m.conn;
      const msg = __xar_m.detail;
      return AcrHttp__TlsBufErr(c1, msg);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsBufTooLarge")) {
      const c1 = __xar_m.conn;
      const msg = __xar_m.detail;
      return AcrHttp__TlsBufTooLarge(c1, msg);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsBufOk")) {
      const c1 = __xar_m.conn;
      const line = __xar_m.data;
      const rest = __xar_m.rest;
      if ((al_len(line) === 0n)) {
        return AcrHttp__TlsBufOk(c1, "", rest);
      } else if ((!(al_truthy(acr_http__noCtlLoop(line, 0n, al_len(line)))))) {
        return AcrHttp__TlsBufErr(c1, "invalid trailer line");
      } else {
        return acr_http__tlsConsumeTrailers(c1, rest, timeoutMs, al_wrap((maxLines - 1n)));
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
/** @param {tls.Tlsconnection} conn @param {string} buf @param {bigint} maxBody @param {bigint} timeoutMs @param {bigint} total @param {readonly string[]} parts @caps !io @returns {AcrHttp__TlsBufRes} */
function acr_http__tlsReadChunkedLoop(conn, buf, maxBody, timeoutMs, total, parts) {
  const __xar_m = acr_http__tlsReadLineCrlf(conn, buf, 1024n, timeoutMs, 0n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsBufErr")) {
    const c1 = __xar_m.conn;
    const msg = __xar_m.detail;
    return AcrHttp__TlsBufErr(c1, msg);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsBufTooLarge")) {
    const c1 = __xar_m.conn;
    const msg = __xar_m.detail;
    return AcrHttp__TlsBufTooLarge(c1, msg);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsBufOk")) {
    const c1 = __xar_m.conn;
    const szLine = __xar_m.data;
    const buf1 = __xar_m.rest;
    const sz = acr_http__parseHexInt(szLine);
    if ((sz < 0n)) {
      return AcrHttp__TlsBufErr(c1, "invalid chunk size");
    } else if ((sz === 0n)) {
      const __xar_m_2 = acr_http__tlsConsumeTrailers(c1, buf1, timeoutMs, 64n);
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
        const c2 = __xar_m_2.conn;
        const msg = __xar_m_2.detail;
        return AcrHttp__TlsBufErr(c2, msg);
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
        const c2 = __xar_m_2.conn;
        const msg = __xar_m_2.detail;
        return AcrHttp__TlsBufTooLarge(c2, msg);
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
        const c2 = __xar_m_2.conn;
        const rest = __xar_m_2.rest;
        return AcrHttp__TlsBufOk(c2, bytesConcat(reverse(parts)), rest);
      }
      return null;
    } else if ((sz > al_wrap((1152921504606846975n - total)))) {
      return AcrHttp__TlsBufErr(c1, "chunk size overflow");
    } else if ((sz > al_wrap((maxBody - total)))) {
      return AcrHttp__TlsBufTooLarge(c1, "chunked body too large");
    } else {
      const __xar_m_2 = acr_http__tlsReadExactBody(c1, buf1, sz, timeoutMs);
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
        const c2 = __xar_m_2.conn;
        const msg = __xar_m_2.detail;
        return AcrHttp__TlsBufErr(c2, msg);
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
        const c2 = __xar_m_2.conn;
        const msg = __xar_m_2.detail;
        return AcrHttp__TlsBufTooLarge(c2, msg);
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
        const c2 = __xar_m_2.conn;
        const chunkData = __xar_m_2.data;
        const buf2 = __xar_m_2.rest;
        const __xar_m_3 = acr_http__tlsReadExactBody(c2, buf2, 2n, timeoutMs);
        if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "AcrHttp__TlsBufErr")) {
          const c3 = __xar_m_3.conn;
          const msg = __xar_m_3.detail;
          return AcrHttp__TlsBufErr(c3, msg);
        }
        if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "AcrHttp__TlsBufTooLarge")) {
          const c3 = __xar_m_3.conn;
          const msg = __xar_m_3.detail;
          return AcrHttp__TlsBufTooLarge(c3, msg);
        }
        if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "AcrHttp__TlsBufOk")) {
          const c3 = __xar_m_3.conn;
          const crlf = __xar_m_3.data;
          const buf3 = __xar_m_3.rest;
          if ((!(al_equal(crlf, "\r\n")))) {
            return AcrHttp__TlsBufErr(c3, "missing chunk CRLF");
          } else {
            return acr_http__tlsReadChunkedLoop(c3, buf3, maxBody, timeoutMs, al_wrap((total + sz)), cons(chunkData, parts));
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
/** @param {tls.Tlsconnection} conn @param {bigint} maxBody @param {bigint} timeoutMs @param {bigint} total @param {readonly string[]} chunks @caps !io @returns {AcrHttp__TlsBufRes} */
function acr_http__tlsReadUntilEofLoop(conn, maxBody, timeoutMs, total, chunks) {
  if ((total >= maxBody)) {
    return AcrHttp__TlsBufTooLarge(conn, "body too large");
  } else {
    const rd = acr_http__tlsReadChunk(conn, timeoutMs);
    if ((rd === null)) {
      return AcrHttp__TlsBufErr(conn, "timeout reading body");
    } else if ((al_len(tail(rd)) === 0n)) {
      return AcrHttp__TlsBufOk(head(rd), bytesConcat(reverse(chunks)), "");
    } else {
      const c1 = head(rd);
      const d1 = tail(rd);
      if ((al_wrap((total + al_len(d1))) > maxBody)) {
        return AcrHttp__TlsBufTooLarge(c1, "body too large");
      } else {
        return acr_http__tlsReadUntilEofLoop(c1, maxBody, timeoutMs, al_wrap((total + al_len(d1))), cons(d1, chunks));
      }
    }
  }
}

/** Builds an HTTP response map with :status, :headers, and :body fields. */
/** @template K, U, V @param {bigint} status @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpResponse(status, headers, body) {
  return acr_http__hrec(new Map([
    [sym(":status"), status],
    [sym(":headers"), (mapp(headers) ? headers : new Map())],
    [sym(":body"), (stringp(body) ? body : "")]
  ]));
}

/** Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8. */
/** @template V @param {bigint} status @param {string} body @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpJson(status, body) {
  return acr_http__acrHttpResponse(status, new Map([["content-type", "application/json; charset=utf-8"]]), body);
}

/** Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8. */
/** @template V @param {bigint} status @param {string} body @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpText(status, body) {
  return acr_http__acrHttpResponse(status, new Map([["content-type", "text/plain; charset=utf-8"]]), body);
}

/** Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_http__stripCrlfLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    if (((c === 13n) || (c === 10n) || (c === 0n))) {
      return acr_http__stripCrlfLoop(s, al_wrap((i + 1n)), n, acc);
    } else {
      return acr_http__stripCrlfLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(c), acc));
    }
  }
}

/**
 * Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
 * bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
 */
// local
/** @param {string} s @returns {string} */
function acr_http__sanitizeHdrStr(s) {
  if (((bytesFindByte(s, 0n, 13n) < 0n) &&
    (bytesFindByte(s, 0n, 10n) < 0n) &&
    (bytesFindByte(s, 0n, 0n) < 0n))) {
    return s;
  } else {
    return acr_http__stripCrlfLoop(s, 0n, al_len(s), null);
  }
}

/**
 * Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
 * cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
 */
// local
/** @template C @param {string} ks @param {C} cookies0 @param {readonly string[]} acc @returns {readonly string[]} */
function acr_http__formatCookiesLoop(ks, cookies0, acc) {
  const cookies = ((0n === 1n) ? sym("cs") : cookies0);
  if (pairp(cookies)) {
    return acr_http__formatCookiesLoop(ks, tail(cookies), cons((ks + ": " + acr_http__sanitizeHdrStr(al_str(head(cookies))) + "\r\n"), acc));
  } else {
    return acc;
  }
}

/**
 * Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
 * Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
 */
// local
/** @template K, U @param {ReadonlyMap<K, U>} hdrs @param {readonly K[]} keys @param {readonly string[]} acc @param {boolean} hasCl @param {boolean} hasConn @param {boolean} hasTe @param {boolean} hasHost @param {boolean} dropCl @param {boolean} dropTe @returns {AcrHttp__HdrState} */
function acr_http__formatHeadersTracked(hdrs, keys, acc, hasCl, hasConn, hasTe, hasHost, dropCl, dropTe) {
  if ((keys === null)) {
    return [acc, hasCl, hasConn, hasTe, hasHost];
  } else {
    const k0 = head(keys);
    const name = acr_http__trimOws(al_str(k0));
    const n = al_len(name);
    const cl = ((n === 14n) ? acr_http__eqCiSliceP(name, 0n, 14n, "content-length") : null);
    const te = ((n === 17n) ? acr_http__eqCiSliceP(name, 0n, 17n, "transfer-encoding") : null);
    if (((al_truthy(cl) && (al_truthy(dropCl) || al_truthy(hasCl))) ||
      (al_truthy(te) && al_truthy(dropTe)) ||
      (!(al_truthy(acr_http__tokenRangeP(name, 0n, n)))))) {
      return acr_http__formatHeadersTracked(hdrs, tail(keys), acc, hasCl, hasConn, hasTe, hasHost, dropCl, dropTe);
    } else {
      const v = ((0n === 1n) ? sym("v") : hdrs.get(k0));
      const lines = (
        ((n === 10n) &&
          al_truthy(acr_http__eqCiSliceP(name, 0n, 10n, "set-cookie")) &&
          ((v === null) || pairp(v)))
          ? acr_http__formatCookiesLoop(name, v, acc)
          : cons((name + ": " + acr_http__sanitizeHdrStr(al_str(v)) + "\r\n"), acc)
      );
      return acr_http__formatHeadersTracked(hdrs, tail(keys), lines, (al_truthy(hasCl) ? hasCl : cl), (
        al_truthy(hasConn)
          ? hasConn
          : ((n === 10n) ? acr_http__eqCiSliceP(name, 0n, 10n, "connection") : null)
      ), (al_truthy(hasTe) ? hasTe : te), (
        al_truthy(hasHost)
          ? hasHost
          : ((n === 4n) ? acr_http__eqCiSliceP(name, 0n, 4n, "host") : null)
      ), dropCl, dropTe);
    }
  }
}

/** Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304). */
// local
/** @template A @param {A} status @returns {boolean} */
function acr_http__statusNoBodyP(status) {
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
/** @template A @param {A} status @returns {boolean} */
function acr_http__statusInterimP(status) {
  const s = ((0n === 1n) ? sym("status") : status);
  return (numberp(s) && (al_bool((!f64p(s))) && (al_bool((s >= 100n)) && al_bool((s < 200n)))));
}

/** Returns t if any header entry in hdrs specifies Connection containing exact token "close". */
// local
/** @template K, U @param {ReadonlyMap<K, U>} hdrs @param {readonly K[]} keys @returns {boolean} */
function acr_http__headersCloseLoop(hdrs, keys) {
  if ((keys === null)) {
    return null;
  } else {
    const k0 = head(keys);
    const name = acr_http__trimOws(al_str(k0));
    if (((al_len(name) === 10n) &&
      al_truthy(acr_http__eqCiSliceP(name, 0n, 10n, "connection")) &&
      al_truthy(acr_http__headerHasTokenCiP(acr_http__sanitizeHdrStr(al_str(hdrs.get(k0))), "close")))) {
      return true;
    } else {
      return acr_http__headersCloseLoop(hdrs, tail(keys));
    }
  }
}

/** Returns t if headers map hdrs explicitly sets a Connection header with exact token "close". */
// local
/** @template K, U @param {ReadonlyMap<K, U>} hdrs @returns {boolean} */
function acr_http__headersClosesConnP(hdrs) {
  return acr_http__headersCloseLoop(hdrs, mapKeys(hdrs));
}

/** Returns t if response map resp explicitly sets a Connection header with exact token "close". */
// local
/** @template V @param {ReadonlyMap<string, V>} resp0 @returns {boolean} */
function acr_http__respClosesConnP(resp0) {
  const resp = ((0n === 1n) ? sym("resp") : resp0);
  const hdrs = resp.get(sym(":headers"));
  return (
    mapp(hdrs)
      ? (
        (al_len(hdrs) > 0n)
          ? (
            (!((al_len(hdrs) === 1n) && hdrs.has("content-type")))
              ? acr_http__headersClosesConnP(hdrs)
              : null
          )
          : null
      )
      : null
  );
}

/** Returns a complete wire line for either built-in media type without converting or sanitizing it. */
// local
/** @template U @param {U} ct @returns {(string | null)} */
function acr_http__canonicalContentTypeLine(ct) {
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
/** @param {bigint} size @returns {string} */
function acr_http__bodyLengthText(size) {
  if ((size < 100n)) {
    return al_at(["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24", "25", "26", "27", "28", "29", "30", "31", "32", "33", "34", "35", "36", "37", "38", "39", "40", "41", "42", "43", "44", "45", "46", "47", "48", "49", "50", "51", "52", "53", "54", "55", "56", "57", "58", "59", "60", "61", "62", "63", "64", "65", "66", "67", "68", "69", "70", "71", "72", "73", "74", "75", "76", "77", "78", "79", "80", "81", "82", "83", "84", "85", "86", "87", "88", "89", "90", "91", "92", "93", "94", "95", "96", "97", "98", "99"], size);
  } else {
    return al_str(size);
  }
}

/** Emits default framing and a canonical Content-Type (or no type) directly into one buffer. */
// local
/** @param {string} statusLine @param {string} typeLine @param {string} connLine @param {string} body @param {bigint} bodySize @param {boolean} noBody @returns {string} */
function acr_http__formatSimpleResponse(statusLine, typeLine, connLine, body, bodySize, noBody) {
  if (al_truthy(noBody)) {
    return (statusLine + typeLine + connLine);
  } else {
    return (statusLine + typeLine + "content-length: " + acr_http__bodyLengthText(bodySize) + "\r\n" + connLine + body);
  }
}

/**
 * Serializes a complete non-chunked HTTP/1.1 response map into a single wire string. For HEAD
 * requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
 * carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
 * response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
 */
// local
/** @template V @param {ReadonlyMap<string, V>} resp0 @param {boolean} keepAlive @param {boolean} headP @returns {string} */
function acr_http__formatHttpResponseWire(resp0, keepAlive, headP) {
  const resp = ((0n === 1n) ? sym("resp") : resp0);
  const status0 = resp.get(sym(":status"));
  const status = (((status0 === null) && (!resp.has(sym(":status")))) ? 200n : status0);
  const hdrs = resp.get(sym(":headers"));
  const rawBody = resp.get(sym(":body"));
  const body0 = (stringp(rawBody) ? rawBody : "");
  const noBody = acr_http__statusNoBodyP(status);
  const body = ((al_truthy(headP) || al_truthy(noBody)) ? "" : body0);
  const statusLine = acr_http__formatStatusLine(status);
  const hlen = (mapp(hdrs) ? al_len(hdrs) : 0n);
  const connHdr = (al_truthy(keepAlive) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
  if ((hlen === 0n)) {
    return acr_http__formatSimpleResponse(statusLine, "", connHdr, body, al_len(body0), noBody);
  } else if (((hlen === 1n) && hdrs.has("content-type"))) {
    const ct = hdrs.get("content-type");
    const line = acr_http__canonicalContentTypeLine(ct);
    return acr_http__formatSimpleResponse(statusLine, ((line === null) ? ("content-type: " + acr_http__sanitizeHdrStr(al_str(ct)) + "\r\n") : line), connHdr, body, al_len(body0), noBody);
  } else {
    const keepCl = al_or(
      (al_truthy(headP) ? al_bool((!al_truthy(noBody))) : null),
      () => (numberp(status) && (al_bool((!f64p(status))) && al_bool((status === 304n))))
    );
    const ft = acr_http__formatHeadersTracked(hdrs, mapKeys(hdrs), [statusLine], null, null, null, null, al_bool((!al_truthy(keepCl))), true);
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
/** @param {bigint} fd @param {string} wire @param {bigint} timeoutMs @caps !io @returns {boolean} */
function acr_http__writeHttpWire(fd, wire, timeoutMs) {
  const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
  return (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
}

/** Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. */
// local
/** @template V @param {bigint} fd @param {ReadonlyMap<string, V>} resp0 @param {boolean} keepAlive @param {bigint} timeoutMs @param {boolean} headP @caps !io @returns {boolean} */
function acr_http__writeHttpResponse(fd, resp0, keepAlive, timeoutMs, headP) {
  return acr_http__writeHttpWire(fd, acr_http__formatHttpResponseWire(resp0, keepAlive, headP), timeoutMs);
}

/** Serializes and writes a complete non-chunked HTTP/1.1 response over TLS 1.3, returning updated TLSConnection or nil. */
// local
/** @template V @param {tls.Tlsconnection} conn @param {ReadonlyMap<string, V>} resp0 @param {boolean} keepAlive @param {boolean} headP @caps !io @returns {(tls.Tlsconnection | null)} */
function acr_http__tlsWriteHttpResponse(conn, resp0, keepAlive, headP) {
  const wire = acr_http__formatHttpResponseWire(resp0, keepAlive, headP);
  return tls.acrTlsWrite(conn, wire);
}

/** Close a TLSConnection's underlying TCP fd directly without emitting a TLS record. */
// local
/** @param {(tls.Tlsconnection | null)} conn @caps !io @returns {boolean} */
function acr_http__tlsCloseRawFd(conn) {
  if ((!(conn === null))) {
    return net.acrTcpClose(acr_http__tlsConnFd(conn));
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
/** @param {(tls.Tlsconnection | null)} conn @param {Pid<AcrHttp__TlsStreamAns>} owner @param {boolean} reaperOwned @caps (!io !actors) @returns {string} */
function acr_http__tlsStreamWriterLoop(conn, owner, reaperOwned) {
  const wself = self();
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if (al_equal(p, owner)) {
      if (((!al_truthy(reaperOwned)) || al_eq(reason, sym("normal")))) {
        acr_http__tlsCloseRawFd(conn);
      }
      return sym("owner-down");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrHttp__TlsStreamCancel")) {
    acr_http__tlsCloseRawFd(conn);
    return sym("cancelled");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrHttp__TlsStreamWrite")) {
    const replyTo = __xar_msg.replyTo;
    const wire = __xar_msg.wire;
    if ((conn === null)) {
      send(replyTo, AcrHttp__TlsStreamWriteRes(wself, null));
      return acr_http__tlsStreamWriterLoop(null, owner, reaperOwned);
    } else {
      const c2 = tls.acrTlsWrite(conn, wire);
      send(replyTo, AcrHttp__TlsStreamWriteRes(wself, al_bool((!(c2 === null)))));
      return acr_http__tlsStreamWriterLoop(c2, owner, reaperOwned);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrHttp__TlsStreamFinish")) {
    const replyTo = __xar_msg.replyTo;
    const wire = __xar_msg.wire;
    const c2 = ((conn === null) ? null : ((al_len(wire) === 0n) ? conn : tls.acrTlsWrite(conn, wire)));
    if ((c2 === null)) {
      send(replyTo, AcrHttp__TlsStreamFinishRes(wself, null, null));
      return sym("done");
    } else {
      send(replyTo, AcrHttp__TlsStreamFinishRes(wself, true, c2));
      const __xar_msg_2 = recv(); // recv-match
      if ((__xar_msg_2 !== null && typeof __xar_msg_2 === "object" && __xar_msg_2.tag === "AcrHttp__TlsStreamFinishAck")) {
        return sym("done");
      }
      if ((__xar_msg_2 !== null && typeof __xar_msg_2 === "object" && __xar_msg_2.tag === "AcrHttp__TlsStreamCancel")) {
        acr_http__tlsCloseRawFd(c2);
        return sym("cancelled");
      }
      if ((isPair(__xar_msg_2) && (head(__xar_msg_2) === sym("down")) && (isPair(tail(__xar_msg_2)) && true && (isPair(tail(tail(__xar_msg_2))) && true && (tail(tail(tail(__xar_msg_2))) === null))))) {
        const p = head(tail(__xar_msg_2));
        const reason = head(tail(tail(__xar_msg_2)));
        if (al_equal(p, owner)) {
          if (((!al_truthy(reaperOwned)) || al_eq(reason, sym("normal")))) {
            acr_http__tlsCloseRawFd(c2);
          }
          return sym("owner-down");
        }
      }
      return null;
    }
  }
  return acr_http__tlsStreamWriterLoop(conn, owner, reaperOwned);
}

/**
 * A stream wait consumed writer wpid's one down notice: leave a TlsStreamGone marker in its place so every later
 * wait on this stream fails at once instead of timing out, and fail this one (nil).
 */
// local
/** @param {Pid<AcrHttp__TlsStreamAns>} me @param {Pid<AcrHttp__TlsStreamCmd>} wpid @caps !actors @returns {boolean} */
function acr_http__tlsWriterGone(me, wpid) {
  send(me, AcrHttp__TlsStreamGone(wpid));
  return null;
}

/**
 * Consume writer wpid's down notice (or the TlsStreamGone marker standing in for it) once the writer is exiting,
 * so a finished or cancelled stream leaves nothing behind in the connection actor's mailbox.
 */
// local
/** @param {Pid<AcrHttp__TlsStreamCmd>} wpid @caps !actors @returns {boolean} */
function acr_http__tlsWriterReap(wpid) {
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
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamGone")) {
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
/** @param {Pid<AcrHttp__TlsStreamAns>} proxy @caps !actors @returns {boolean} */
function acr_http__tlsProxyReap(proxy) {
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
/** @param {Pid<AcrHttp__TlsStreamCmd>} wpid @caps !actors @returns {boolean} */
function acr_http__tlsProxyAwaitExit(wpid) {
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
/** @param {Pid<AcrHttp__TlsStreamCmd>} wpid @param {Pid<AcrHttp__TlsStreamAns>} caller @param {bigint} waitMs @caps !actors @returns {string} */
function acr_http__tlsStreamProxyWrite(wpid, caller, waitMs) {
  sup.trapExit(true);
  sup.link(wpid);
  const pself = self();
  const ok = (() => {
    const __xar_msg = recvTimeout(waitMs); // recv-match
    if (__xar_msg === null) {
      send(wpid, AcrHttp__TlsStreamCancel());
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamWriteRes")) {
        const from = __xar_m.from;
        const wok = __xar_m.ok;
        if (al_equal(from, wpid)) {
          if (al_truthy(wok)) {
            return true;
          } else {
            send(wpid, AcrHttp__TlsStreamCancel());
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
  send(caller, AcrHttp__TlsStreamProxyWrite(pself, ok));
  return sym("done");
}

/**
 * One-shot proxy for a non-starter actor's HTTPS stream finish (or cancel when cancel-only is set),
 * waiting for wpid to exit before unlinking and replying so FD cleanup and keep-alive handoff stay prompt.
 */
// local
/** @param {Pid<AcrHttp__TlsStreamCmd>} wpid @param {Pid<AcrHttp__TlsStreamAns>} caller @param {bigint} waitMs @param {boolean} cancelOnly @caps !actors @returns {string} */
function acr_http__tlsStreamProxyFinish(wpid, caller, waitMs, cancelOnly) {
  sup.trapExit(true);
  sup.link(wpid);
  const pself = self();
  if (al_truthy(cancelOnly)) {
    send(wpid, AcrHttp__TlsStreamCancel());
    acr_http__tlsProxyAwaitExit(wpid);
    sup.unlink(wpid);
    send(caller, AcrHttp__TlsStreamProxyFinish(pself, null, null));
    return sym("done");
  } else {
    const __xar_msg = recvTimeout(waitMs); // recv-match
    if (__xar_msg === null) {
      send(wpid, AcrHttp__TlsStreamCancel());
      acr_http__tlsProxyAwaitExit(wpid);
      sup.unlink(wpid);
      send(caller, AcrHttp__TlsStreamProxyFinish(pself, null, null));
      return sym("done");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamFinishRes")) {
        const from = __xar_m.from;
        const ok = __xar_m.ok;
        const finalConn = __xar_m.conn;
        if (al_equal(from, wpid)) {
          if ((!(finalConn === null))) {
            send(wpid, AcrHttp__TlsStreamFinishAck());
          }
          acr_http__tlsProxyAwaitExit(wpid);
          sup.unlink(wpid);
          send(caller, AcrHttp__TlsStreamProxyFinish(pself, ok, finalConn));
          return sym("done");
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, wpid)) {
          sup.unlink(wpid);
          send(caller, AcrHttp__TlsStreamProxyFinish(pself, null, null));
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
/** @template A, K, U, V @param {A} reqOrFd @param {bigint} status @param {(ReadonlyMap<K, U> | null)} headers @caps (!io !actors) @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpStreamStart(reqOrFd, status, headers) {
  const rq = ((0n === 1n) ? sym("req") : reqOrFd);
  const isReq = mapp(rq);
  const fd = (al_truthy(isReq) ? rq.get(sym(":fd")) : rq);
  const noBody = al_or(
    acr_http__statusNoBodyP(status),
    () => (al_truthy(isReq) ? al_equal(rq.get(sym(":method")), "HEAD") : null)
  );
  const raw = (
    al_truthy(isReq)
      ? (al_bool((!al_truthy(noBody))) && al_equal(rq.get(sym(":version")), "HTTP/1.0"))
      : null
  );
  const ka = (
    (al_truthy(isReq) &&
      rq.has(sym(":keep-alive")) &&
      (!al_truthy(acr_http__statusInterimP(status))))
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
      ? (al_bool((!al_truthy(raw))) && al_bool((!al_truthy(acr_http__headersClosesConnP(hdrs)))))
      : null
  );
  const statusLine = acr_http__formatStatusLine(status);
  const hdrsOut = (al_truthy(raw) ? acr_http__stripFramingLoop(hdrs, mapKeys(hdrs)) : hdrs);
  const ft = acr_http__formatHeadersTracked(hdrsOut, mapKeys(hdrsOut), [statusLine], null, null, null, null, true, true);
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
    const me = self();
    if (((!rq.has(sym(":tls-owner"))) || (!(al_equal(me, rq.get(sym(":tls-owner"))))))) {
      return acr_http__hrec(new Map([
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
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamTaken")) {
            const w = __xar_m.writer;
            return w;
          }
          return null;
        }
      })();
      if ((!(prior === null))) {
        send(me, AcrHttp__TlsStreamTaken(prior));
        return acr_http__hrec(new Map([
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
            return acr_http__tlsStreamWriterLoop(tlsConn, me, reaperOwned);
          }),
          null
        );
        const _reg = (al_truthy(reaperOwned) ? send(reaperOpt, [sym("track-writer"), wpid]) : null);
        const _m = monitor(wpid);
        const _taken = send(me, AcrHttp__TlsStreamTaken(wpid));
        const _s = send(wpid, AcrHttp__TlsStreamWrite(me, wire));
        const ok = (() => {
          const __xar_msg = recvTimeout(waitMs); // recv-match
          if (__xar_msg === null) {
            send(wpid, AcrHttp__TlsStreamCancel());
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamWriteRes")) {
              const from = __xar_m.from;
              const wok = __xar_m.ok;
              if (al_equal(from, wpid)) {
                if (al_truthy(wok)) {
                  return true;
                } else {
                  send(wpid, AcrHttp__TlsStreamCancel());
                  return null;
                }
              }
            }
            if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
              const p = head(tail(__xar_m));
              if (al_equal(p, wpid)) {
                return acr_http__tlsWriterGone(me, wpid);
              }
            }
            return null;
          }
        })();
        return acr_http__hrec(new Map([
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
    return acr_http__hrec(new Map([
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
/** @template V @param {ReadonlyMap<string, V>} st0 @param {string} data @caps (!io !actors) @returns {boolean} */
function acr_http__acrHttpStreamChunk(st0, data) {
  const st = ((0n === 1n) ? sym("stream") : st0);
  if ((!al_truthy(st.get(sym(":ok"))))) {
    return null;
  } else {
    const n = al_len(data);
    if ((al_truthy(st.get(sym(":no-body"))) || (n === 0n))) {
      return true;
    } else {
      const tmo = st.get(sym(":timeout-ms"));
      const frame = (al_truthy(st.get(sym(":raw"))) ? data : (acr_http__intToHex(n) + "\r\n" + data + "\r\n"));
      if (st.has(sym(":tls-writer"))) {
        const me = self();
        const wpid = st.get(sym(":tls-writer"));
        const own = (al_bool(st.has(sym(":tls-starter"))) && al_equal(me, st.get(sym(":tls-starter"))));
        const waitMs = ((tmo > 0n) ? tmo : 15000n);
        if (al_truthy(own)) {
          send(wpid, AcrHttp__TlsStreamWrite(me, frame));
          const __xar_msg = recvTimeout(waitMs); // recv-match
          if (__xar_msg === null) {
            send(wpid, AcrHttp__TlsStreamCancel());
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamWriteRes")) {
              const from = __xar_m.from;
              const wok = __xar_m.ok;
              if (al_equal(from, wpid)) {
                if (al_truthy(wok)) {
                  return true;
                } else {
                  send(wpid, AcrHttp__TlsStreamCancel());
                  return null;
                }
              }
            }
            if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
              const p = head(tail(__xar_m));
              if (al_equal(p, wpid)) {
                return acr_http__tlsWriterGone(me, wpid);
              }
            }
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamGone")) {
              const w = __xar_m.writer;
              if (al_equal(w, wpid)) {
                return acr_http__tlsWriterGone(me, wpid);
              }
            }
            return null;
          }
        } else {
          const proxy = spawn(
            (() => {
              return acr_http__tlsStreamProxyWrite(wpid, me, waitMs);
            }),
            null
          );
          const _m = monitor(proxy);
          send(wpid, AcrHttp__TlsStreamWrite(proxy, frame));
          const __xar_msg = recv(); // recv-match
          if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrHttp__TlsStreamProxyWrite")) {
            const from = __xar_msg.from;
            const wok = __xar_msg.ok;
            if (al_equal(from, proxy)) {
              acr_http__tlsProxyReap(proxy);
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
/** @template U, V @param {ReadonlyMap<string, U>} st0 @caps (!io !actors) @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpStreamEnd(st0) {
  const st = ((0n === 1n) ? sym("stream") : st0);
  if (st.has(sym(":tls-writer"))) {
    const me = self();
    const wpid = st.get(sym(":tls-writer"));
    const own = (al_bool(st.has(sym(":tls-starter"))) && al_equal(me, st.get(sym(":tls-starter"))));
    const tmo = st.get(sym(":timeout-ms"));
    if ((al_truthy(own) && (!al_truthy(st.get(sym(":ok")))))) {
      send(wpid, AcrHttp__TlsStreamCancel());
      acr_http__tlsWriterReap(wpid);
      return acr_http__hrec(new Map([
        [sym(":streamed"), true],
        [sym(":keep-alive"), null],
        [sym(":ok"), null],
        [sym(":tls-conn"), null]
      ]));
    } else if (al_truthy(own)) {
      const waitMs = ((tmo > 0n) ? tmo : 15000n);
      send(
        wpid,
        AcrHttp__TlsStreamFinish(
          me,
          ((al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) ? "" : "0\r\n\r\n")
        )
      );
      const __xar_msg = recvTimeout(waitMs); // recv-match
      if (__xar_msg === null) {
        send(wpid, AcrHttp__TlsStreamCancel());
        acr_http__tlsWriterReap(wpid);
        return acr_http__hrec(new Map([
          [sym(":streamed"), true],
          [sym(":keep-alive"), null],
          [sym(":ok"), null],
          [sym(":tls-conn"), null]
        ]));
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamFinishRes")) {
          const from = __xar_m.from;
          const ok = __xar_m.ok;
          const finalConn = __xar_m.conn;
          if (al_equal(from, wpid)) {
            if ((!(finalConn === null))) {
              send(wpid, AcrHttp__TlsStreamFinishAck());
            }
            acr_http__tlsWriterReap(wpid);
            return acr_http__hrec(new Map([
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
            return acr_http__hrec(new Map([
              [sym(":streamed"), true],
              [sym(":keep-alive"), null],
              [sym(":ok"), null],
              [sym(":tls-conn"), null]
            ]));
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamGone")) {
          const w = __xar_m.writer;
          if (al_equal(w, wpid)) {
            return acr_http__hrec(new Map([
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
      const proxy = spawn(
        (() => {
          return acr_http__tlsStreamProxyFinish(wpid, me, 0n, true);
        }),
        null
      );
      const _m = monitor(proxy);
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrHttp__TlsStreamProxyFinish")) {
        const from = __xar_msg.from;
        const _ok_2 = __xar_msg.ok;
        const _fc = __xar_msg.conn;
        if (al_equal(from, proxy)) {
          acr_http__tlsProxyReap(proxy);
          return acr_http__hrec(new Map([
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
          return acr_http__hrec(new Map([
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
      const proxy = spawn(
        (() => {
          return acr_http__tlsStreamProxyFinish(wpid, me, waitMs, null);
        }),
        null
      );
      const _m = monitor(proxy);
      send(
        wpid,
        AcrHttp__TlsStreamFinish(
          proxy,
          ((al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) ? "" : "0\r\n\r\n")
        )
      );
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrHttp__TlsStreamProxyFinish")) {
        const from = __xar_msg.from;
        const ok = __xar_msg.ok;
        const finalConn = __xar_msg.conn;
        if (al_equal(from, proxy)) {
          acr_http__tlsProxyReap(proxy);
          return acr_http__hrec(new Map([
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
          return acr_http__hrec(new Map([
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
    return acr_http__hrec(new Map([[sym(":streamed"), true], [sym(":keep-alive"), null], [sym(":ok"), null]]));
  } else if ((al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw"))))) {
    return acr_http__hrec(new Map([
      [sym(":streamed"), true],
      [sym(":keep-alive"), st.get(sym(":keep-alive"))],
      [sym(":ok"), true]
    ]));
  } else {
    const fd = st.get(sym(":fd"));
    const tmo = st.get(sym(":timeout-ms"));
    const nw = net.acrTcpWriteOpt(fd, "0\r\n\r\n", tmo);
    const ok = (al_bool((!(nw === null))) && al_bool((nw === 5n)));
    return acr_http__hrec(new Map([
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
/** @template K, U @param {ReadonlyMap<K, U>} hdrs @param {readonly K[]} keys @returns {ReadonlyMap<K, U>} */
function acr_http__stripFramingLoop(hdrs, keys) {
  if ((keys === null)) {
    return hdrs;
  } else {
    const k0 = head(keys);
    const name = acr_http__trimOws(al_str(k0));
    const n = al_len(name);
    const drop = al_or(
      ((n === 14n) ? acr_http__eqCiSliceP(name, 0n, 14n, "content-length") : null),
      () => al_or(
        ((n === 17n) ? acr_http__eqCiSliceP(name, 0n, 17n, "transfer-encoding") : null),
        () => ((n === 10n) ? acr_http__eqCiSliceP(name, 0n, 10n, "connection") : null)
      )
    );
    return acr_http__stripFramingLoop((al_truthy(drop) ? mapDel(hdrs, k0) : hdrs), tail(keys));
  }
}

/** Copy headers into a canonical (map str str) so HTTPS fallback can attach canonical framing headers. */
// local
/** @template K, U @param {ReadonlyMap<K, U>} hdrs @param {readonly K[]} keys @param {ReadonlyMap<string, string>} acc @returns {ReadonlyMap<string, string>} */
function acr_http__copyStrHeaders(hdrs, keys, acc) {
  if ((keys === null)) {
    return acc;
  } else {
    const k0 = head(keys);
    return acr_http__copyStrHeaders(hdrs, tail(keys), mapPut(acc, al_str(k0), al_str(hdrs.get(k0))));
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
/** @template K, U, V @param {ReadonlyMap<string, V>} req @param {bigint} status @param {(ReadonlyMap<K, U> | null)} headers @param {string} path @caps (!io !actors !fs-ro !try) @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpSendFile(req, status, headers, path) {
  const rq = ((0n === 1n) ? sym("req") : req);
  const st = sysStat(path);
  const hdrs0 = (mapp(headers) ? headers : new Map());
  const closes = acr_http__headersClosesConnP(hdrs0);
  const hdrs = acr_http__stripFramingLoop(hdrs0, mapKeys(hdrs0));
  if (((st === null) || (!((nth(2n, st) & 61440n) === 32768n)))) {
    return acr_http__acrHttpText(404n, "Not Found");
  } else if ((head(st) > 1152921504606846975n)) {
    return acr_http__acrHttpText(500n, "Internal Server Error");
  } else if ((rq.has(sym(":tls-conn")) || (!rq.has(sym(":fd"))))) {
    const rd = xaTry(
      (() => {
        return readFile(path);
      })
    );
    const hdrsTls = acr_http__copyStrHeaders(hdrs, mapKeys(hdrs), (al_truthy(closes) ? new Map([["connection", "close"]]) : new Map()));
    if ((vecp(rd) && al_eq(al_at(rd, 0n), sym("ok")) && stringp(al_at(rd, 1n)))) {
      return acr_http__acrHttpResponse(status, hdrsTls, al_at(rd, 1n));
    } else {
      return acr_http__acrHttpText(404n, "Not Found");
    }
  } else {
    const size = head(st);
    const fd = rq.get(sym(":fd"));
    const bodyless = al_or(acr_http__statusNoBodyP(status), () => al_equal(rq.get(sym(":method")), "HEAD"));
    const ka = (
      (rq.has(sym(":keep-alive")) && (!al_truthy(acr_http__statusInterimP(status))))
        ? rq.get(sym(":keep-alive"))
        : null
    );
    const tmo = (rq.has(sym(":write-timeout-ms")) ? rq.get(sym(":write-timeout-ms")) : 15000n);
    const kaEff = (al_truthy(ka) ? al_bool((!al_truthy(closes))) : null);
    const ft = acr_http__formatHeadersTracked(hdrs, mapKeys(hdrs), [acr_http__formatStatusLine(status)], null, null, null, null, true, true);
    const h1 = al_at(ft, 0n);
    const h2 = (
      al_truthy(acr_http__statusNoBodyP(status))
        ? h1
        : cons(("content-length: " + al_str(size) + "\r\n"), h1)
    );
    const h3 = cons((al_truthy(kaEff) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2);
    const wire = bytesConcat(reverse(cons("\r\n", h3)));
    const bodyCnt = (al_truthy(bodyless) ? 0n : size);
    if (((bodyCnt + al_len(wire)) > 1152921504606846975n)) {
      return acr_http__acrHttpText(500n, "Internal Server Error");
    } else {
      const nw = net.acrNetSendfileStatus(fd, wire, path, 0n, bodyCnt, tmo);
      if (((!(nw === null)) && (nw < 0n))) {
        return acr_http__acrHttpText(404n, "Not Found");
      } else {
        const ok = (al_bool((!(nw === null))) && al_bool((nw === al_wrap((al_len(wire) + bodyCnt)))));
        return acr_http__hrec(new Map([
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
/** @param {string} routeMethod @param {string} reqMethod @returns {boolean} */
function acr_http__routeMethodOkP(routeMethod, reqMethod) {
  return (al_equal(routeMethod, "*") || al_equal(routeMethod, reqMethod));
}

/**
 * One dispatch entry: its method ("*" matches any), match path, prefix flag and request handler.
 * The !e parameter publishes the handler's capabilities, so dispatch needs no dynamic call.
 */
/** @template V, W */
class AcrHttp__Route {
  constructor(method, path, prefix, handler) {
    this.method = method;
    this.path = path;
    this.prefix = prefix;
    this.handler = handler;
    Object.freeze(this);
  }
}

/** Builds an exact-path route for acr-http-router-typed ("*" as the method matches every method). */
/** @template V, W @param {string} method @param {string} path @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @caps !e @returns {AcrHttp__Route<V, W>} */
function acr_http__acrHttpRoute(method, path, handler) {
  return acr_http__makeRoute(method, path, null, handler);
}

/** Builds a prefix route matching every request path that starts with path. */
/** @template V, W @param {string} method @param {string} path @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @caps !e @returns {AcrHttp__Route<V, W>} */
function acr_http__acrHttpRoutePrefix(method, path, handler) {
  return acr_http__makeRoute(method, path, true, handler);
}

/** The rank lets earlier prefix and wildcard routes retain precedence over an exact hit. */
/** @typedef {ReadonlyMap<string, ReadonlyMap<string, bigint>>} AcrHttp__ExactRoutes */

/**
 * Index exact routes once, retaining the first declaration for each method/path pair.
 * Two map levels avoid allocating a composite string at dispatch or conflating keys with spaces.
 */
// local
/** @template V, W @param {readonly AcrHttp__Route<V, W>[]} routes @param {bigint} rank @param {AcrHttp__ExactRoutes} exact @param {readonly bigint[]} dynamic @caps !e @returns {[AcrHttp__ExactRoutes, readonly bigint[]]} */
function acr_http__indexRoutes(routes, rank, exact, dynamic) {
  if ((routes === null)) {
    return cons(exact, reverse(dynamic));
  } else {
    const r = head(routes);
    const method = acr_http__routeMethod(r);
    const path = acr_http__routePath(r);
    if ((al_truthy(acr_http__routePrefix(r)) || al_equal(method, "*"))) {
      return acr_http__indexRoutes(tail(routes), al_wrap((rank + 1n)), exact, cons(rank, dynamic));
    } else {
      const old = exact.get(method);
      const paths = ((old === null) ? new Map() : old);
      return acr_http__indexRoutes(tail(routes), al_wrap((rank + 1n)), (paths.has(path) ? exact : mapPut(exact, method, mapPut(paths, path, rank))), dynamic);
    }
  }
}

/** Only prefix or wildcard routes declared before an exact match can override it. */
// local
/** @template V, W @param {readonly AcrHttp__Route<V, W>[]} routes @param {readonly bigint[]} dynamic @param {ReadonlyMap<string, V>} req @param {string} method @param {string} path @param {(bigint | null)} exact @caps (!io !actors !e) @returns {ReadonlyMap<string, W>} */
function acr_http__routeDispatchLoop(routes, dynamic, req, method, path, exact) {
  if (((dynamic === null) || ((!(exact === null)) && (head(dynamic) >= exact)))) {
    if ((exact === null)) {
      return acr_http__acrHttpText(404n, "Not Found");
    } else {
      return (acr_http__routeHandler(al_at(routes, exact)))(req);
    }
  } else {
    const r = al_at(routes, head(dynamic));
    if ((al_truthy(acr_http__routeMethodOkP(acr_http__routeMethod(r), method)) &&
      al_truthy((
        al_truthy(acr_http__routePrefix(r))
          ? acr_http__startsWithP(path, acr_http__routePath(r))
          : al_equal(path, acr_http__routePath(r))
      )))) {
      return acr_http__routeHandler(r)(req);
    } else {
      return acr_http__routeDispatchLoop(routes, tail(dynamic), req, method, path, exact);
    }
  }
}

/** Builds a typed handler with constant-time exact lookup and declaration-order fallback. */
/** @template V, W @param {readonly AcrHttp__Route<V, W>[]} routes @caps (!io !actors !e) @returns {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} */
function acr_http__acrHttpRouterTyped(routes) {
  if (((!(routes === null)) &&
    (tail(routes) === null) &&
    (!al_truthy(acr_http__routePrefix(head(routes)))))) {
    const r = head(routes);
    const method = acr_http__routeMethod(r);
    const path = acr_http__routePath(r);
    const action = acr_http__routeHandler(r);
    const anyMethod = al_equal(method, "*");
    return ((req) => {
      const rq = ((0n === 1n) ? sym("req") : req);
      if (((al_truthy(anyMethod) || al_equal(method, rq.get(sym(":method")))) &&
        al_equal(path, rq.get(sym(":path"))))) {
        return action(req);
      } else {
        return acr_http__acrHttpText(404n, "Not Found");
      }
    });
  } else {
    const table = acr_http__indexRoutes(routes, 0n, new Map(), null);
    const exact = head(table);
    const dynamic = tail(table);
    const entries = vec(...routes);
    return ((req) => {
      const rq = ((0n === 1n) ? sym("req") : req);
      const method = rq.get(sym(":method"));
      const path = rq.get(sym(":path"));
      const byPath = exact.get(method);
      const hit = ((byPath === null) ? null : byPath.get(path));
      return acr_http__routeDispatchLoop(entries, dynamic, req, method, path, hit);
    });
  }
}

/**
 * Route table built from a legacy untyped route list: its handlers publish no effects, so the
 * table is instantiated at !dyn and only the legacy adapter below pays for dynamic dispatch.
 */
/** @template V, W @typedef {AcrHttp__Route<V, W>} AcrHttp__LegacyRoute */

/** Keeps a legacy route's method/path typed: a non-string field can never match a request. */
// local
/** @template A @param {A} field0 @returns {string} */
function acr_http__routeFieldStr(field0) {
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
/** @template R, V, W @param {R} route0 @caps !dyn @returns {(AcrHttp__LegacyRoute<V, W> | null)} */
function acr_http__legacyRoute(route0) {
  const route = ((0n === 1n) ? sym("route") : route0);
  if ((!pairp(route))) {
    return null;
  } else if (al_eq(head(route), sym("prefix"))) {
    return acr_http__makeRoute(
      acr_http__routeFieldStr(nth(1n, route)),
      acr_http__routeFieldStr(nth(2n, route)),
      true,
      nth(3n, route)
    );
  } else {
    const pattern = acr_http__routeFieldStr(nth(1n, route));
    const n = al_len(pattern);
    if (((n > 0n) && (al_at(pattern, al_wrap((n - 1n))) === 42n))) {
      return acr_http__makeRoute(
        acr_http__routeFieldStr(nth(0n, route)),
        al_sub(pattern, 0n, al_wrap((n - 1n))),
        true,
        nth(2n, route)
      );
    } else {
      return acr_http__makeRoute(acr_http__routeFieldStr(nth(0n, route)), pattern, null, nth(2n, route));
    }
  }
}

/**
 * Builds the typed route table of a legacy route list, preserving declaration order and
 * skipping malformed entries exactly as the untyped dispatcher used to skip them.
 */
// local
/** @template R, V, W @param {readonly R[]} routes @param {readonly AcrHttp__LegacyRoute<V, W>[]} acc @caps !dyn @returns {readonly AcrHttp__LegacyRoute<V, W>[]} */
function acr_http__legacyRoutes(routes, acc) {
  if ((routes === null)) {
    return reverse(acc);
  } else {
    const rt = acr_http__legacyRoute(head(routes));
    return acr_http__legacyRoutes(tail(routes), ((rt === null) ? acc : cons(rt, acc)));
  }
}

/**
 * Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
 * Legacy route lists carry untyped handlers, so their effects stay dynamic; acr-http-router-typed
 * takes the same tables statically.
 */
/** @template R, V, W @param {readonly R[]} routes @caps (!io !actors !dyn) @returns {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} */
function acr_http__acrHttpRouter(routes) {
  return acr_http__acrHttpRouterTyped(acr_http__legacyRoutes(routes, null));
}

/** Request result carries a cursor into the unread buffer and whether the complete head can be reused. */
/** @template V @typedef {[string, string, (ReadonlyMap<string, V> | null), string, bigint, boolean]} AcrHttp__TcpReq */

/** Reports a framing failure without retaining the rejected input. */
// local
/** @template V @param {string} tag @param {string} detail @returns {AcrHttp__TcpReq<V>} */
function acr_http__tcpReqError(tag, detail) {
  return [tag, detail, null, "", 0n, null];
}

/** Resolves framing before reading a request body. An empty field still counts as present. */
// local
/** @param {bigint} fd @param {string} rest @param {(string | null)} te @param {(string | null)} cl @param {bigint} maxBody @param {bigint} timeoutMs @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readTcpRequestBody(fd, rest, te, cl, maxBody, timeoutMs) {
  if (((!(te === null)) && (!(cl === null)))) {
    return [sym("bad-request"), "conflicting transfer-encoding and content-length", ""];
  } else if ((!(te === null))) {
    if (al_equal(acr_http__asciiLower(acr_http__trimOws(te)), "chunked")) {
      return acr_http__readChunkedLoop(fd, rest, maxBody, timeoutMs, 0n, null);
    } else {
      return [sym("bad-request"), "unsupported transfer-encoding", ""];
    }
  } else if ((!(cl === null))) {
    const size = acr_http__parseNonnegInt(cl);
    if ((size < 0n)) {
      return [sym("bad-request"), "invalid content-length", ""];
    } else if ((size > maxBody)) {
      return [sym("body-too-large"), "body too large", ""];
    } else {
      return acr_http__readExactBody(fd, rest, size, timeoutMs);
    }
  } else {
    return [sym("ok"), "", rest];
  }
}

/** Validates a delimited head and copies the unread suffix only for a framed body. */
// local
/** @template V @param {bigint} fd @param {string} raw @param {bigint} base @param {bigint} end @param {bigint} rdTmo @param {ReadonlyMap<string, bigint>} cfg @caps !io @returns {AcrHttp__TcpReq<V>} */
function acr_http__parseTcpRequest(fd, raw, base, end, rdTmo, cfg) {
  const rlineEnd = stringFind(raw, "\r\n", base);
  const rl = acr_http__parseRequestLineRange(raw, base, rlineEnd);
  const headers = (
    al_eq(al_at(rl, 0n), sym("ok"))
      ? acr_http__parseHeadersLoop(raw, al_wrap((rlineEnd + 2n)), end, new Map(), new Map(), 0n, true)
      : null
  );
  if ((!(al_eq(al_at(rl, 0n), sym("ok"))))) {
    return acr_http__tcpReqError(sym("bad-request"), al_at(rl, 1n));
  } else if ((headers === null)) {
    return acr_http__tcpReqError(sym("bad-request"), "invalid header field");
  } else if ((!(al_truthy(acr_http__requestHostOkP(al_at(rl, 4n), al_at(rl, 1n), al_at(rl, 2n), headers))))) {
    return acr_http__tcpReqError(sym("bad-request"), "missing or invalid Host");
  } else {
    const method = al_at(rl, 1n);
    const version = al_at(rl, 4n);
    const te = headers.get("transfer-encoding");
    const hasTe = al_bool((!(te === null)));
    const ka = (
      (al_truthy(hasTe) && al_equal(version, "HTTP/1.0"))
        ? null
        : acr_http__shouldKeepAliveP(version, headers)
    );
    const cl = headers.get("content-length");
    const framed = (al_truthy(hasTe) ? hasTe : al_bool((!(cl === null))));
    const next = al_wrap((end + 4n));
    const br = (
      al_truthy(framed)
        ? acr_http__readTcpRequestBody(fd, acr_http__afterHeader(raw, end), te, cl, cfg.get(sym(":max-body-bytes")), rdTmo)
        : null
    );
    if (((!(br === null)) && (!(al_eq(al_at(br, 0n), sym("ok")))))) {
      return acr_http__tcpReqError((al_eq(al_at(br, 0n), sym("body-too-large")) ? sym("body-too-large") : sym("bad-request")), al_at(br, 1n));
    } else {
      return [
        sym("ok"),
        "",
        acr_http__hrec(new Map([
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
/** @template V @param {bigint} fd @param {string} buf @param {bigint} start @param {ReadonlyMap<string, bigint>} cfg @caps !io @returns {AcrHttp__TcpReq<V>} */
function acr_http__readHttpRequest(fd, buf, start, cfg) {
  const rdTmo = cfg.get(sym(":read-timeout-ms"));
  const hr = acr_http__readHeaderRange(fd, buf, start, cfg.get(sym(":max-header-bytes")), rdTmo, start);
  if (al_eq(al_at(hr, 0n), sym("ok"))) {
    return acr_http__parseTcpRequest(fd, al_at(hr, 1n), al_at(hr, 3n), al_at(hr, 2n), rdTmo, cfg);
  } else {
    return acr_http__tcpReqError(al_at(hr, 0n), al_at(hr, 1n));
  }
}

/** Invokes the handler on every request, including cache hits, and reports whether to read again. */
// local
/** @template V, W @param {bigint} fd @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, V>} req @param {boolean} ka @param {boolean} headP @param {bigint} wrTmo @caps (!io !actors !e) @returns {boolean} */
function acr_http__serveTcpRequest(fd, handler, req, ka, headP, wrTmo) {
  return acr_http__serveResponse(fd, ((0n === 1n) ? sym("resp") : handler(req)), ka, headP, wrTmo);
}

/**
 * Writes one handler response and reports whether to read again.
 * An informational response ends the connection: it cannot be followed by another final response.
 */
// local
/** @template W @param {bigint} fd @param {ReadonlyMap<string, W>} resp0 @param {boolean} ka @param {boolean} headP @param {bigint} wrTmo @caps !io @returns {boolean} */
function acr_http__serveResponse(fd, resp0, ka, headP, wrTmo) {
  const resp = ((0n === 1n) ? sym("resp") : resp0);
  if ((!mapp(resp))) {
    acr_http__writeHttpResponse(fd, acr_http__acrHttpText(500n, "Invalid Handler Response"), null, wrTmo, null);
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
        ? acr_http__canonicalContentTypeLine(hdrs.get("content-type"))
        : null
    );
    if (((!(typeLine === null)) && (!(line === null)))) {
      const body0 = resp.get(sym(":body"));
      const body = (stringp(body0) ? body0 : "");
      const conn = (al_truthy(ka) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
      const wire = acr_http__formatSimpleResponse(line, typeLine, conn, (al_truthy(headP) ? "" : body), al_len(body), null);
      return (al_truthy(acr_http__writeHttpWire(fd, wire, wrTmo)) ? ka : null);
    } else {
      const keep = (
        al_truthy(ka)
          ? (
            al_bool((!al_truthy(acr_http__statusInterimP(status)))) &&
            al_bool((!al_truthy(acr_http__respClosesConnP(resp))))
          )
          : null
      );
      return (al_truthy(acr_http__writeHttpResponse(fd, resp, keep, wrTmo, headP)) ? keep : null);
    }
  }
}

/**
 * Last canonical keep-alive response of a repeated request: #(status body content-type wire), where body and
 * content-type are the exact string objects the handler returned and wire their framed bytes ("" = none).
 */
/** @typedef {[bigint, string, string, string]} AcrHttp__WireCache */

/** Placeholder cache that never matches: an empty wire marks it unused. */
// local
/** @returns {AcrHttp__WireCache} */
function acr_http__emptyWireCache() {
  return [0n, "", "", ""];
}

/**
 * Runs the handler for a repeated keep-alive request (every request still reaches it) and writes the response.
 * A response with the identical status, body string and content-type objects as the cached one reuses its wire
 * bytes: strings are immutable, so the framing is byte-identical. Returns the next cache, or nil to stop.
 */
// local
/** @template V, W @param {bigint} fd @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, V>} req @param {boolean} headP @param {bigint} wrTmo @param {AcrHttp__WireCache} cache @caps (!io !actors !e) @returns {(AcrHttp__WireCache | null)} */
function acr_http__serveRepeatRequest(fd, handler, req, headP, wrTmo, cache) {
  const resp = ((0n === 1n) ? sym("resp") : handler(req));
  if (((!mapp(resp)) || al_truthy(resp.get(sym(":streamed"))))) {
    if (al_truthy(acr_http__serveResponse(fd, resp, true, headP, wrTmo))) {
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
      if (al_truthy(acr_http__writeHttpWire(fd, al_at(cache, 3n), wrTmo))) {
        return cache;
      } else {
        return null;
      }
    } else {
      const line = (al_eq(status, 200n) ? "HTTP/1.1 200 OK\r\n" : (al_eq(status, 404n) ? "HTTP/1.1 404 Not Found\r\n" : null));
      const typeLine = (((!(line === null)) && (!(ct === null))) ? acr_http__canonicalContentTypeLine(ct) : null);
      if (((!(line === null)) && (!(typeLine === null)) && stringp(body0) && stringp(ct))) {
        const wire = acr_http__formatSimpleResponse(line, typeLine, "connection: keep-alive\r\n\r\n", (al_truthy(headP) ? "" : body0), al_len(body0), null);
        if (al_truthy(acr_http__writeHttpWire(fd, wire, wrTmo))) {
          return [(al_eq(status, 200n) ? 200n : 404n), body0, ct, wire];
        } else {
          return null;
        }
      } else if (al_truthy(acr_http__serveResponse(fd, resp, true, headP, wrTmo))) {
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
/** @template V, W @param {bigint} fd @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {bigint} remReqs @param {string} wire @param {ReadonlyMap<string, V>} req @param {boolean} headP @param {bigint} want @param {bigint} rdTmo @param {bigint} wrTmo @param {AcrHttp__WireCache} cache @caps (!io !actors !e) @returns {string} */
function acr_http__connServeRepeated(fd, handler, cfg, remReqs, wire, req, headP, want, rdTmo, wrTmo, cache) {
  const chunk = net.acrTcpReadOpt(fd, want, rdTmo);
  if ((chunk === null)) {
    return sym("timeout");
  } else if ((al_len(chunk) === 0n)) {
    return sym("eof");
  } else if (((remReqs > 1n) && al_equal(chunk, wire))) {
    const next = acr_http__serveRepeatRequest(fd, handler, req, headP, wrTmo, cache);
    if ((next === null)) {
      return sym("done");
    } else {
      return acr_http__connServeRepeated(fd, handler, cfg, al_wrap((remReqs - 1n)), wire, req, headP, want, rdTmo, wrTmo, next);
    }
  } else {
    return acr_http__connServeLoop(fd, chunk, 0n, handler, cfg, remReqs);
  }
}

/** Serves sequential requests, retaining an unread pipeline suffix via its cursor. */
// local
/** @template V, W @param {bigint} fd @param {string} buf @param {bigint} start @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {bigint} remReqs @caps (!io !actors !e) @returns {string} */
function acr_http__connServeLoop(fd, buf, start, handler, cfg, remReqs) {
  if ((remReqs <= 0n)) {
    return sym("max-requests");
  } else {
    const rr = acr_http__readHttpRequest(fd, buf, start, cfg);
    const req0 = al_at(rr, 2n);
    if (((!(al_eq(al_at(rr, 0n), sym("ok")))) || (req0 === null))) {
      const tag = al_at(rr, 0n);
      const wrTmo = cfg.get(sym(":write-timeout-ms"));
      if (al_eq(tag, sym("too-large"))) {
        acr_http__writeHttpResponse(fd, acr_http__acrHttpText(431n, "Request Header Fields Too Large"), null, wrTmo, null);
      } else if (al_eq(tag, sym("body-too-large"))) {
        acr_http__writeHttpResponse(fd, acr_http__acrHttpText(413n, "Content Too Large"), null, wrTmo, null);
      } else if (al_eq(tag, sym("bad-request"))) {
        acr_http__writeHttpResponse(fd, acr_http__acrHttpText(400n, "Bad Request"), null, wrTmo, null);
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
      if ((!(al_truthy(acr_http__serveTcpRequest(fd, handler, req, ka, headP, wrTmo))))) {
        return sym("done");
      } else if (al_truthy(al_at(rr, 5n))) {
        const lim = al_wrap((cfg.get(sym(":max-header-bytes")) + 4n));
        return acr_http__connServeRepeated(fd, handler, cfg, al_wrap((remReqs - 1n)), nextBuf, req, headP, ((lim < 4096n) ? lim : 4096n), cfg.get(sym(":read-timeout-ms")), wrTmo, acr_http__emptyWireCache());
      } else {
        return acr_http__connServeLoop(fd, nextBuf, nextStart, handler, cfg, al_wrap((remReqs - 1n)));
      }
    }
  }
}

/** Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting. */
// local
/** @template V, W @param {bigint} fd @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpReaperMsg>} reaper @caps (!io !actors !e) @returns {string} */
function acr_http__connActor(fd, handler, cfg, reaper) {
  acr_http__connServeLoop(fd, "", 0n, handler, cfg, cfg.get(sym(":max-keep-alive-requests")));
  net.acrTcpClose(fd);
  send(reaper, cons(sym("closed"), cons(self(), null)));
  return sym("ok");
}

/** Close every active connection socket (when fd >= 0) and forcefully kill its actor during server shutdown. */
// local
/** @template M @param {ReadonlyMap<Pid<M>, bigint>} active @param {readonly Pid<M>[]} pids @caps (!io !actors) @returns {boolean} */
function acr_http__reaperKillAll(active, pids) {
  if ((pids === null)) {
    return true;
  } else {
    const cpid = head(pids);
    const cfd = active.get(cpid);
    if ((cfd >= 0n)) {
      net.acrTcpClose(cfd);
    }
    sup.exitActor(cpid, sym("kill"));
    return acr_http__reaperKillAll(active, tail(pids));
  }
}

/** Wait for 'down from every killed plain-HTTP connection actor (or deadline), closing any late accepted sockets. */
// local
/** @param {ReadonlyMap<Pid<AcrHttp__HttpConnMsg>, bigint>} active @param {bigint} deadlineNs @caps (!io !actors) @returns {boolean} */
function acr_http__reaperAwaitDowns(active, deadlineNs) {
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
          return acr_http__reaperAwaitDowns(((al_truthy(pidp(cpid)) && active.has(cpid)) ? mapDel(active, cpid) : active), deadlineNs);
        } else if ((numberp(msg) && (!f64p(msg)))) {
          net.acrTcpClose(msg);
          return acr_http__reaperAwaitDowns(active, deadlineNs);
        } else if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
          net.acrTcpClose(nth(1n, msg));
          return acr_http__reaperAwaitDowns(active, deadlineNs);
        } else {
          return acr_http__reaperAwaitDowns(active, deadlineNs);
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
/** @template H @param {readonly H[]} held @caps !actors @returns {boolean} */
function acr_http__reaperDrainFinish(held) {
  if ((held === null)) {
    return true;
  } else {
    const msg = ((0n === 1n) ? sym("held") : head(held));
    if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
      send(nth(2n, msg), [sym("reaper-drained"), self()]);
    } else {
      send(self(), msg);
    }
    return acr_http__reaperDrainFinish(tail(held));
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
/** @template M, A, H @param {ReadonlyMap<Pid<M>, bigint>} active @param {bigint} pending @param {readonly A[]} acked @param {bigint} deadlineNs @param {readonly H[]} held @caps (!io !actors) @returns {ReadonlyMap<Pid<M>, bigint>} */
function acr_http__reaperDrain(active, pending, acked, deadlineNs, held) {
  const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
  if (((pending <= 0n) || (remMs <= 0n))) {
    acr_http__reaperDrainFinish(reverse(held));
    return active;
  } else {
    const got = recvTimeout(remMs);
    if ((got === null)) {
      acr_http__reaperDrainFinish(reverse(held));
      return active;
    } else {
      const msg = tail(got);
      if ((numberp(msg) && (!f64p(msg)))) {
        net.acrTcpClose(msg);
        return acr_http__reaperDrain(active, pending, acked, deadlineNs, held);
      } else if ((pairp(msg) && (al_eq(head(msg), sym("accept")) || al_eq(head(msg), sym("accept-fd"))))) {
        net.acrTcpClose(nth(1n, msg));
        return acr_http__reaperDrain(active, pending, acked, deadlineNs, held);
      } else if ((pairp(msg) && al_eq(head(msg), sym("drained")))) {
        const from = nth(1n, msg);
        if (al_truthy(member(from, acked))) {
          return acr_http__reaperDrain(active, pending, acked, deadlineNs, held);
        } else {
          return acr_http__reaperDrain(active, al_wrap((pending - 1n)), cons(from, acked), deadlineNs, held);
        }
      } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
        const cpid = nth(1n, msg);
        return acr_http__reaperDrain((active.has(cpid) ? mapDel(active, cpid) : active), pending, acked, deadlineNs, held);
      } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
        const cpid = nth(1n, msg);
        if (active.has(cpid)) {
          const cfd = active.get(cpid);
          if (((!(al_eq(nth(2n, msg), sym("normal")))) && (cfd >= 0n))) {
            net.acrTcpClose(cfd);
          }
          return acr_http__reaperDrain(mapDel(active, cpid), pending, acked, deadlineNs, held);
        } else {
          return acr_http__reaperDrain(active, pending, acked, deadlineNs, held);
        }
      } else if ((pairp(msg) && al_eq(head(msg), sym("track-writer")))) {
        const wpid = nth(1n, msg);
        monitor(wpid);
        return acr_http__reaperDrain(mapPut(active, wpid, -1n), pending, acked, deadlineNs, held);
      } else {
        return acr_http__reaperDrain(active, pending, acked, deadlineNs, cons(msg, held));
      }
    }
  }
}

/**
 * Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
 * and immediately closes any client fd whose connection actor crashed before normal cleanup.
 */
// local
/** @template V, W @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpReaperMsg>} reaperSelf @param {ReadonlyMap<Pid<AcrHttp__HttpConnMsg>, bigint>} active @caps (!io !actors !e) @returns {string} */
function acr_http__connReaperLoop(handler, cfg, reaperSelf, active) {
  const msg = recv();
  if ((numberp(msg) && (!f64p(msg)))) {
    const cfd = msg;
    const cpid = spawn(
      (() => {
        return acr_http__connActor(cfd, handler, cfg, reaperSelf);
      }),
      null
    );
    monitor(cpid);
    return acr_http__connReaperLoop(handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
  } else if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
    const cfd = nth(1n, msg);
    const cpid = spawn(
      (() => {
        return acr_http__connActor(cfd, handler, cfg, reaperSelf);
      }),
      null
    );
    monitor(cpid);
    return acr_http__connReaperLoop(handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
  } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
    const cpid = nth(1n, msg);
    const nextActive = (active.has(cpid) ? mapDel(active, cpid) : active);
    return acr_http__connReaperLoop(handler, cfg, reaperSelf, nextActive);
  } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
    const cpid = nth(1n, msg);
    const reason = nth(2n, msg);
    if (active.has(cpid)) {
      if ((!(al_eq(reason, sym("normal"))))) {
        net.acrTcpClose(active.get(cpid));
      }
      return acr_http__connReaperLoop(handler, cfg, reaperSelf, mapDel(active, cpid));
    } else {
      return acr_http__connReaperLoop(handler, cfg, reaperSelf, active);
    }
  } else if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
    const nextActive = acr_http__reaperDrain(active, nth(1n, msg), null, (sysTimeNs() + 3000000000n), null);
    send(nth(2n, msg), [sym("reaper-drained"), reaperSelf]);
    return acr_http__connReaperLoop(handler, cfg, reaperSelf, nextActive);
  } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
    acr_http__reaperKillAll(active, mapKeys(active));
    acr_http__reaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
    send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
    return sym("stopped");
  } else {
    return acr_http__connReaperLoop(handler, cfg, reaperSelf, active);
  }
}

/**
 * True once listener handle lfd has been closed (acr-http-stop closes every listener before its acceptors drain).
 * A zero-byte read only borrows the handle, never touching the socket: "" while it is open, nil once closed.
 */
// local
/** @param {bigint} lfd @caps !io @returns {boolean} */
function acr_http__listenerClosedP(lfd) {
  return al_bool((net.acrTcpReadOpt(lfd, 0n, 0n) === null));
}

/** A drained acceptor holds no socket and only waits for the supervisor to terminate it. */
// local
/** @caps !actors @returns {string} */
function acr_http__acceptorPark() {
  const _m = recv();
  return acr_http__acceptorPark();
}

/**
 * Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. It drains on its own
 * once its listener is closed: every fd it accepted has then been handed over, so it reports (drained self) to
 * the reaper behind its last fd and parks, and the supervisor's stop never kills it while it holds a socket.
 */
// local
/** @param {bigint} lfd @param {Pid<AcrHttp__HttpReaperMsg>} reaper @param {bigint} pollMs @caps (!io !actors) @returns {string} */
function acr_http__acceptLoopActor(lfd, reaper, pollMs) {
  const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
  if ((!(cfd === null))) {
    send(reaper, cfd);
    return acr_http__acceptLoopActor(lfd, reaper, pollMs);
  } else if (al_truthy(acr_http__listenerClosedP(lfd))) {
    send(reaper, cons(sym("drained"), cons(self(), null)));
    return acr_http__acceptorPark();
  } else {
    return acr_http__acceptLoopActor(lfd, reaper, pollMs);
  }
}

/** Closes every listener acquired by this server, including partial groups on bind failure. */
// local
/** @param {readonly bigint[]} listeners @caps !io @returns {boolean} */
function acr_http__closeHttpListeners(listeners) {
  if ((listeners === null)) {
    return true;
  } else {
    net.acrTcpClose(head(listeners));
    return acr_http__closeHttpListeners(tail(listeners));
  }
}

/** Binds the rest of a reuseport group to the first socket's address and actual port. */
// local
/** @param {bigint} port @param {bigint} remaining @param {readonly bigint[]} listeners @caps !io @returns {readonly bigint[]} */
function acr_http__bindHttpListeners(port, remaining, listeners) {
  if ((remaining <= 0n)) {
    return reverse(listeners);
  } else {
    const lp = net.acrTcpListenReuseportOpt(port);
    if ((lp === null)) {
      acr_http__closeHttpListeners(listeners);
      return null;
    } else {
      return acr_http__bindHttpListeners(port, al_wrap((remaining - 1n)), cons(head(lp), listeners));
    }
  }
}

/** Repeats a shared listener for concurrent accept actors without binding the port again. */
// local
/** @param {bigint} fd @param {bigint} n @returns {readonly bigint[]} */
function acr_http__httpSharedListeners(fd, n) {
  if ((n <= 0n)) {
    return null;
  } else {
    return cons(fd, acr_http__httpSharedListeners(fd, al_wrap((n - 1n))));
  }
}

/**
 * Builds supervisor specs for all listeners so shutdown covers the entire group; each listener child gets a
 * distinct id (http-listener-<i>) because the supervisor rejects duplicate child ids.
 * Each spec carries the listener's accept-actor thunk, so the supervisor starts it statically.
 */
// local
/** @param {readonly bigint[]} listeners @param {Pid<AcrHttp__HttpReaperMsg>} reaper @param {bigint} pollMs @param {bigint} idx @caps (!io !actors !e) @ensures al_truthy(sup.childspec(sym, sym, Bange)) @returns {readonly unknown[]} */
function acr_http__httpListenerSpecs(listeners, reaper, pollMs, idx) {
  if ((listeners === null)) {
    return null;
  } else {
    return cons(
      sup.acrChildSpec(
        stringToSymbol(("http-listener-" + al_str(idx))),
        (() => {
          return acr_http__acceptLoopActor(head(listeners), reaper, pollMs);
        })
      ),
      acr_http__httpListenerSpecs(tail(listeners), reaper, pollMs, al_wrap((idx + 1n)))
    );
  }
}

/** Acquires all listeners before starting actors, returning nil if any bind fails. */
// local
/** @template U, V, W, X @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {(ReadonlyMap<string, U> | null)} opts @param {bigint} n @param {boolean} reuseport @caps (!io !actors !e) @returns {(ReadonlyMap<string, X> | null)} */
function acr_http__httpStartImpl(port, handler, opts, n, reuseport) {
  const lp = (al_truthy(reuseport) ? net.acrTcpListenReuseportOpt(port) : net.acrTcpListenOpt(port));
  if ((lp === null)) {
    return null;
  } else {
    const lfd = head(lp);
    const boundPort = tail(lp);
    const listeners = (
      al_truthy(reuseport)
        ? acr_http__bindHttpListeners(((port < 0n) ? al_wrap((0n - boundPort)) : boundPort), al_wrap((n - 1n)), [lfd])
        : [lfd]
    );
    const acceptListeners = (al_truthy(reuseport) ? listeners : acr_http__httpSharedListeners(lfd, n));
    if ((listeners === null)) {
      return null;
    } else {
      const cfg = new Map([
        [sym(":read-timeout-ms"), acr_http__optI64(opts, sym(":read-timeout-ms"), 15000n)],
        [sym(":write-timeout-ms"), acr_http__optI64(opts, sym(":write-timeout-ms"), 15000n)],
        [sym(":max-header-bytes"), acr_http__optI64(opts, sym(":max-header-bytes"), 65536n)],
        [sym(":max-body-bytes"), acr_http__optI64(opts, sym(":max-body-bytes"), 16777216n)],
        [sym(":max-keep-alive-requests"), acr_http__optI64(opts, sym(":max-keep-alive-requests"), 1000n)]
      ]);
      const pollMs = acr_http__optI64(opts, sym(":accept-poll-ms"), 200n);
      const reaper = spawn(
        (() => {
          return acr_http__connReaperLoop(handler, cfg, self(), new Map());
        }),
        null
      );
      const specs = acr_http__httpListenerSpecs(acceptListeners, reaper, pollMs, 0n);
      const supPid = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
      const handle = acr_http__hrec(new Map([
        [sym(":lfd"), lfd],
        [sym(":listeners"), listeners],
        [sym(":port"), boundPort],
        [sym(":sup"), supPid],
        [sym(":reaper"), reaper],
        [sym(":acceptors"), al_len(acceptListeners)]
      ]));
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        acr_http__acrHttpStop(handle);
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
/** @template U, V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !actors !e) @returns {R} */
function acr_http__acrHttpStart(port, handler, opts) {
  const n = acr_http__optI64(opts, sym(":acceptors"), ((port < 0n) ? 1n : 4n));
  const reuseport = (
    mapp(opts) &&
    (al_bool(opts.has(sym(":reuseport"))) && al_bool((!(opts.get(sym(":reuseport")) === null))))
  );
  const srv = (
    (0n === 1n)
      ? sym("server")
      : acr_http__httpStartImpl(port, handler, opts, ((n < 1n) ? 1n : ((n > 16n) ? 16n : n)), reuseport)
  );
  return srv;
}

/** Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map. */
/** @template V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @caps (!io !actors !e) @returns {R} */
function acr_http__acrHttpListen(port, handler) {
  return acr_http__acrHttpStart(port, handler, new Map());
}

/** Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options. */
/** @template V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @caps (!io !actors !e) @returns {R} */
function acr_http__acrHttpServe(port, handler) {
  return acr_http__acrHttpStart(port, handler, new Map());
}

/** Returns the bound TCP port number of a running HTTP server handle. */
/** @template V @param {ReadonlyMap<string, V>} handle @returns {bigint} */
function acr_http__acrHttpPort(handle) {
  const h = ((0n === 1n) ? sym("handle") : handle);
  return h.get(sym(":port"));
}

/**
 * Drains the acceptors, then requests supervisor/reaper shutdown, returning t after bounded acknowledgement waits.
 * Every accepted socket reaches the reaper (which closes the late ones) before any acceptor is killed: the reaper
 * learns how many 'drained reports to await before the listeners close, closing them wakes acceptors parked in
 * accept and makes each drain (accept-loop-actor), and the supervisor's kill follows the reaper's acknowledgement.
 */
/** @template V @param {ReadonlyMap<string, V>} handle0 @caps (!io !actors) @returns {boolean} */
function acr_http__acrHttpStop(handle0) {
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
    acr_http__closeHttpListeners(handle.get(sym(":listeners")));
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
/** @template V @param {tls.Tlsconnection} conn @param {string} buf @param {ReadonlyMap<string, bigint>} cfg @caps !io @returns {[string, string, (ReadonlyMap<string, V> | null), string, tls.Tlsconnection]} */
function acr_http__tlsReadHttpRequest(conn, buf, cfg) {
  const maxHdr = cfg.get(sym(":max-header-bytes"));
  const maxBody = cfg.get(sym(":max-body-bytes"));
  const rdTmo = cfg.get(sym(":read-timeout-ms"));
  const wrTmo = cfg.get(sym(":write-timeout-ms"));
  const __xar_m = acr_http__tlsReadHeaderBlock(conn, buf, maxHdr, rdTmo, 0n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrHttp__TlsHdrErr")) {
    const c1 = __xar_m.conn;
    const tag = __xar_m.tag;
    const detail = __xar_m.detail;
    return [tag, detail, null, "", c1];
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrHttp__TlsHdrOk")) {
    const c1 = __xar_m.conn;
    const hdrBlock = __xar_m.block;
    const rest0 = __xar_m.rest;
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const rlineEnd = ((firstCrlf >= 0n) ? firstCrlf : hblen);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const rl = (
      al_truthy(acr_http__headFramingOkP(hdrBlock))
        ? acr_http__parseRequestLineRange(hdrBlock, 0n, rlineEnd)
        : [sym("err"), "invalid header framing", "", "", ""]
    );
    const headers = (
      al_eq(al_at(rl, 0n), sym("ok"))
        ? acr_http__parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, true)
        : null
    );
    if ((!(al_eq(al_at(rl, 0n), sym("ok"))))) {
      return [sym("bad-request"), al_at(rl, 1n), null, "", c1];
    } else if ((headers === null)) {
      return [sym("bad-request"), "invalid header field", null, "", c1];
    } else if ((!(al_truthy(acr_http__requestHostOkP(al_at(rl, 4n), al_at(rl, 1n), al_at(rl, 2n), headers))))) {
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
          : acr_http__shouldKeepAliveP(version, headers)
      );
      const te = (al_truthy(hasTe) ? headers.get("transfer-encoding") : "");
      const hasCl = al_bool(headers.has("content-length"));
      if ((al_truthy(hasTe) && al_truthy(hasCl))) {
        return [sym("bad-request"), "conflicting transfer-encoding and content-length", null, "", c1];
      } else if (al_truthy(hasTe)) {
        if ((!(al_equal(acr_http__asciiLower(acr_http__trimOws(te)), "chunked")))) {
          return [sym("bad-request"), "unsupported transfer-encoding", null, "", c1];
        } else {
          const __xar_m_2 = acr_http__tlsReadChunkedLoop(c1, rest0, maxBody, rdTmo, 0n, null);
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
            const c2 = __xar_m_2.conn;
            const msg = __xar_m_2.detail;
            return [sym("body-too-large"), msg, null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
            const c2 = __xar_m_2.conn;
            const msg = __xar_m_2.detail;
            return [sym("bad-request"), msg, null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
            const c2 = __xar_m_2.conn;
            const body = __xar_m_2.data;
            const rest1 = __xar_m_2.rest;
            return [
              sym("ok"),
              "",
              acr_http__hrec(new Map([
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
        const cl = acr_http__parseNonnegInt(headers.get("content-length"));
        if ((cl < 0n)) {
          return [sym("bad-request"), "invalid content-length", null, "", c1];
        } else if ((cl > maxBody)) {
          return [sym("body-too-large"), "body too large", null, "", c1];
        } else {
          const __xar_m_2 = acr_http__tlsReadExactBody(c1, rest0, cl, rdTmo);
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
            const c2 = __xar_m_2.conn;
            const msg = __xar_m_2.detail;
            return [sym("body-too-large"), msg, null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
            const c2 = __xar_m_2.conn;
            const msg = __xar_m_2.detail;
            return [sym("bad-request"), msg, null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
            const c2 = __xar_m_2.conn;
            const body = __xar_m_2.data;
            const rest1 = __xar_m_2.rest;
            return [
              sym("ok"),
              "",
              acr_http__hrec(new Map([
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
          acr_http__hrec(new Map([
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
/** @param {(Pid<AcrHttp__TlsStreamCmd> | null)} last @caps !actors @returns {(Pid<AcrHttp__TlsStreamCmd> | null)} */
function acr_http__tlsDrainTaken(last) {
  const w = (() => {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__TlsStreamTaken")) {
        const wpid = __xar_m.writer;
        return wpid;
      }
      return null;
    }
  })();
  if ((w === null)) {
    return last;
  } else {
    return acr_http__tlsDrainTaken(w);
  }
}

/**
 * Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
 * Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
 */
// local
/** @template V, W @param {tls.Tlsconnection} conn @param {string} buf @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {bigint} remReqs @param {Pid<AcrHttp__HttpsReaperMsg>} reaper @caps (!io !actors !e) @returns {(tls.Tlsconnection | null)} */
function acr_http__httpsConnServeLoop(conn, buf, handler, cfg, remReqs, reaper) {
  if ((remReqs <= 0n)) {
    return conn;
  } else {
    const rr = acr_http__tlsReadHttpRequest(conn, buf, cfg);
    const req0 = al_at(rr, 2n);
    const c1 = al_at(rr, 4n);
    if (((!(al_eq(al_at(rr, 0n), sym("ok")))) || (req0 === null))) {
      const tag = al_at(rr, 0n);
      if (al_eq(tag, sym("too-large"))) {
        return acr_http__tlsWriteHttpResponse(c1, acr_http__acrHttpText(431n, "Request Header Fields Too Large"), null, null);
      } else if (al_eq(tag, sym("body-too-large"))) {
        return acr_http__tlsWriteHttpResponse(c1, acr_http__acrHttpText(413n, "Content Too Large"), null, null);
      } else if (al_eq(tag, sym("bad-request"))) {
        return acr_http__tlsWriteHttpResponse(c1, acr_http__acrHttpText(400n, "Bad Request"), null, null);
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
      const taken = acr_http__tlsDrainTaken(null);
      if ((mapp(resp) && al_truthy(resp.get(sym(":streamed"))))) {
        const c2 = (resp.has(sym(":tls-conn")) ? resp.get(sym(":tls-conn")) : null);
        if ((al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))) && (!(c2 === null)))) {
          if (((!(taken === null)) &&
            (!(resp.has(sym(":tls-reaped")) && al_truthy(resp.get(sym(":tls-reaped"))))))) {
            acr_http__tlsWriterReap(taken);
          }
          return acr_http__httpsConnServeLoop(c2, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), reaper);
        } else if ((!(c2 === null))) {
          return c2;
        } else {
          if ((!(taken === null))) {
            send(taken, AcrHttp__TlsStreamCancel());
          }
          return null;
        }
      } else if ((!(taken === null))) {
        send(taken, AcrHttp__TlsStreamCancel());
        return null;
      } else if (mapp(resp)) {
        const ka2 = (
          al_truthy(ka)
            ? (
              al_bool((!al_truthy(acr_http__statusInterimP(resp.get(sym(":status")))))) &&
              al_bool((!al_truthy(acr_http__respClosesConnP(resp))))
            )
            : null
        );
        const c2 = acr_http__tlsWriteHttpResponse(c1, resp, ka2, headP);
        if ((c2 === null)) {
          return null;
        } else if (al_truthy(ka2)) {
          return acr_http__httpsConnServeLoop(c2, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), reaper);
        } else {
          return c2;
        }
      } else {
        return acr_http__tlsWriteHttpResponse(c1, acr_http__acrHttpText(500n, "Invalid Handler Response"), null, null);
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
/** @template V, W @param {bigint} cfd @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpsReaperMsg>} reaper @caps (!io !fs-ro !actors !e) @returns {string} */
function acr_http__httpsConnActor(cfd, certDer, privSeed, handler, cfg, reaper) {
  const conn = tls.acrTlsAcceptFd(cfd, certDer, privSeed, cfg.get(sym(":handshake-timeout-ms")));
  if ((conn === null)) {
    net.acrTcpClose(cfd);
    send(reaper, cons(sym("closed"), cons(self(), null)));
    return sym("bad-handshake");
  } else {
    const finalConn = acr_http__httpsConnServeLoop(conn, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")), reaper);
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
/** @param {ReadonlyMap<Pid<AcrHttp__HttpsTracked>, bigint>} active @param {bigint} deadlineNs @caps (!io !actors) @returns {boolean} */
function acr_http__httpsReaperAwaitDowns(active, deadlineNs) {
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
          return acr_http__httpsReaperAwaitDowns(((al_truthy(pidp(cpid)) && active.has(cpid)) ? mapDel(active, cpid) : active), deadlineNs);
        } else if ((pairp(msg) && al_eq(head(msg), sym("accept-fd")))) {
          net.acrTcpClose(nth(1n, msg));
          return acr_http__httpsReaperAwaitDowns(active, deadlineNs);
        } else {
          return acr_http__httpsReaperAwaitDowns(active, deadlineNs);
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
/** @template V, W @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpsReaperMsg>} reaperSelf @param {ReadonlyMap<Pid<AcrHttp__HttpsTracked>, bigint>} active @caps (!io !fs-ro !actors !e) @returns {string} */
function acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active) {
  const msg = recv();
  if ((pairp(msg) && al_eq(head(msg), sym("accept-fd")))) {
    const cfd = nth(1n, msg);
    const cpid = spawn(
      (() => {
        return acr_http__httpsConnActor(cfd, certDer, privSeed, handler, cfg, reaperSelf);
      }),
      null
    );
    monitor(cpid);
    return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
  } else if ((pairp(msg) && al_eq(head(msg), sym("track-writer")))) {
    const wpid = nth(1n, msg);
    monitor(wpid);
    return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, mapPut(active, wpid, -1n));
  } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
    const cpid = nth(1n, msg);
    const nextActive = (active.has(cpid) ? mapDel(active, cpid) : active);
    return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, nextActive);
  } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
    const cpid = nth(1n, msg);
    const reason = nth(2n, msg);
    if (active.has(cpid)) {
      const cfd = active.get(cpid);
      if (((!(al_eq(reason, sym("normal")))) && (cfd >= 0n))) {
        net.acrTcpClose(cfd);
      }
      return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, mapDel(active, cpid));
    } else {
      return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active);
    }
  } else if ((pairp(msg) && al_eq(head(msg), sym("drain")))) {
    const nextActive = acr_http__reaperDrain(active, nth(1n, msg), null, (sysTimeNs() + 3000000000n), null);
    send(nth(2n, msg), [sym("reaper-drained"), reaperSelf]);
    return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, nextActive);
  } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
    acr_http__reaperKillAll(active, mapKeys(active));
    acr_http__httpsReaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
    send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
    return sym("stopped");
  } else {
    return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, reaperSelf, active);
  }
}

/**
 * Supervised TCP accept loop handing each accepted socket to the HTTPS reaper. Only the raw accept
 * happens here: the TLS handshake runs in the per-connection actor, so an idle or stalled client
 * cannot hold up every other connection for the handshake timeout. Drains like accept-loop-actor.
 */
// local
/** @param {bigint} lfd @param {Pid<AcrHttp__HttpsReaperMsg>} reaper @param {bigint} pollMs @caps (!io !actors) @returns {string} */
function acr_http__httpsAcceptLoopActor(lfd, reaper, pollMs) {
  const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
  if ((!(cfd === null))) {
    send(reaper, cons(sym("accept-fd"), cons(cfd, null)));
    return acr_http__httpsAcceptLoopActor(lfd, reaper, pollMs);
  } else if (al_truthy(acr_http__listenerClosedP(lfd))) {
    send(reaper, cons(sym("drained"), cons(self(), null)));
    return acr_http__acceptorPark();
  } else {
    return acr_http__httpsAcceptLoopActor(lfd, reaper, pollMs);
  }
}

/** Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil. */
// local
/** @template U, V, W, X @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {string} certDer @param {string} privSeed @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !fs-ro !actors !e) @returns {(ReadonlyMap<string, X> | null)} */
function acr_http__httpsStartImpl(port, handler, certDer, privSeed, opts) {
  const lp = net.acrTcpListenOpt(port);
  if ((lp === null)) {
    return null;
  } else {
    const lfd = head(lp);
    const boundPort = tail(lp);
    const rdTmo = acr_http__optI64(opts, sym(":read-timeout-ms"), 15000n);
    const cfg = new Map([
      [sym(":read-timeout-ms"), rdTmo],
      [sym(":write-timeout-ms"), acr_http__optI64(opts, sym(":write-timeout-ms"), 15000n)],
      [sym(":max-header-bytes"), acr_http__optI64(opts, sym(":max-header-bytes"), 65536n)],
      [sym(":max-body-bytes"), acr_http__optI64(opts, sym(":max-body-bytes"), 16777216n)],
      [sym(":max-keep-alive-requests"), acr_http__optI64(opts, sym(":max-keep-alive-requests"), 1000n)],
      [sym(":handshake-timeout-ms"), acr_http__optI64(opts, sym(":handshake-timeout-ms"), rdTmo)]
    ]);
    const pollMs = acr_http__optI64(opts, sym(":accept-poll-ms"), 200n);
    const reaper = spawn(
      (() => {
        return acr_http__httpsReaperLoop(certDer, privSeed, handler, cfg, self(), new Map());
      }),
      null
    );
    const specs = [
      sup.acrChildSpec(
        sym("https-listener"),
        (() => {
          return acr_http__httpsAcceptLoopActor(lfd, reaper, pollMs);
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
    return acr_http__hrec(new Map([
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
/** @template U, V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {string} certDer @param {string} privSeed @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !fs-ro !actors !e) @returns {R} */
function acr_http__acrHttpsServeOpts(port, handler, certDer, privSeed, opts) {
  const srv = ((0n === 1n) ? sym("server") : acr_http__httpsStartImpl(port, handler, certDer, privSeed, opts));
  return srv;
}

/** Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options. */
/** @template V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !e) @returns {R} */
function acr_http__acrHttpsServe(port, handler, certDer, privSeed) {
  return acr_http__acrHttpsServeOpts(port, handler, certDer, privSeed, new Map());
}

/** Starts a supervised HTTPS server dispatching routes via acr-http-router with custom options. */
/** @template E, U, R @param {bigint} port @param {readonly E[]} routes @param {string} certDer @param {string} privSeed @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !fs-ro !actors !dyn) @returns {R} */
function acr_http__acrHttpsServeRoutesOpts(port, routes, certDer, privSeed, opts) {
  return acr_http__acrHttpsServeOpts(port, acr_http__acrHttpRouter(routes), certDer, privSeed, opts);
}

/** Starts a supervised HTTPS server dispatching routes via acr-http-router with default options. */
/** @template E, R @param {bigint} port @param {readonly E[]} routes @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !dyn) @returns {R} */
function acr_http__acrHttpsServeRoutes(port, routes, certDer, privSeed) {
  return acr_http__acrHttpsServeOpts(port, acr_http__acrHttpRouter(routes), certDer, privSeed, new Map());
}

/**
 * Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
 * Suppresses Content-Length when Transfer-Encoding is already supplied.
 */
// local
/** @template K, U @param {string} host @param {bigint} port @param {string} method @param {string} reqPath @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {boolean} keepAlive @returns {string} */
function acr_http__formatHttpRequestWire(host, port, method, reqPath, headers, body, keepAlive) {
  const hdrs = (mapp(headers) ? headers : new Map());
  const reqBody = (stringp(body) ? body : "");
  const reqLine = (method + " " + reqPath + " HTTP/1.1\r\n");
  const ft = acr_http__formatHeadersTracked(hdrs, mapKeys(hdrs), [reqLine], null, null, null, null, true, null);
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
/** @template V @param {bigint} fd @param {string} buf @param {string} method @param {bigint} timeoutMs @param {bigint} rem1xx @caps !io @returns {[(ReadonlyMap<string, V> | null), boolean]} */
function acr_http__readHttpResponseLoop(fd, buf, method, timeoutMs, rem1xx) {
  const hr = acr_http__readHeaderBlock(fd, buf, 65536n, timeoutMs, 0n);
  if ((!(al_eq(al_at(hr, 0n), sym("ok"))))) {
    return cons(null, null);
  } else {
    const hdrBlock = al_at(hr, 1n);
    const rest0 = al_at(hr, 2n);
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const sl = acr_http__parseStatusLine(sline);
    if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
      return cons(null, null);
    } else {
      const version = al_at(sl, 1n);
      const status = al_at(sl, 2n);
      const reason = al_at(sl, 3n);
      const headers0 = acr_http__parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, null);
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
          return acr_http__readHttpResponseLoop(fd, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
        }
      } else if ((headers0 === null)) {
        return cons(null, null);
      } else if (al_truthy(noBody)) {
        return cons(
          acr_http__hrec(new Map([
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
        const cl = (al_truthy(hasCl) ? acr_http__parseNonnegInt(headers.get("content-length")) : -1n);
        const br = (al_truthy(hasTe) ? (
          al_equal(acr_http__asciiLower(acr_http__trimOws(te)), "chunked")
            ? acr_http__readChunkedLoop(fd, rest0, 16777216n, timeoutMs, 0n, null)
            : [sym("err"), "unsupported transfer encoding", ""]
        ) : (al_truthy(hasCl) ? (
          ((cl >= 0n) && (cl <= 16777216n))
            ? acr_http__readExactBody(fd, rest0, cl, timeoutMs)
            : [sym("err"), "invalid content length", ""]
        ) : ((al_len(rest0) > 0n) ? acr_http__readUntilEofLoop(fd, 16777216n, timeoutMs, al_len(rest0), [rest0]) : acr_http__readUntilEofLoop(fd, 16777216n, timeoutMs, 0n, null))));
        if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
          return cons(null, null);
        } else {
          return cons(
            acr_http__hrec(new Map([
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
                        ? acr_http__shouldKeepAliveP(version, headers)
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
function acr_http__readHttpResponse(fd, method, timeoutMs) {
  return head(acr_http__readHttpResponseLoop(fd, "", method, timeoutMs, 16n));
}

/** Validates the request target and performs the request for acr-http-request, returning the response or nil. */
// local
/** @template K, U, V @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http__httpRequestImpl(host, port, method, path, headers, body, timeoutMs) {
  const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
  if ((!(stringp(method) &&
    al_truthy(acr_http__tokenRangeP(method, 0n, al_len(method))) &&
    al_truthy(acr_http__wireAtomP(reqPath)) &&
    al_truthy(acr_http__wireAtomP(host))))) {
    return null;
  } else {
    return acr_http__acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs);
  }
}

/**
 * Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
 * Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
 * (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
 * Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
 * so caller-supplied strings can never inject extra header lines or a second pipelined request.
 */
/** @template K, U, R @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_http__acrHttpRequest(host, port, method, path, headers, body, timeoutMs) {
  const resp = (
    (0n === 1n)
      ? sym("resp")
      : acr_http__httpRequestImpl(host, port, method, path, headers, body, timeoutMs)
  );
  return resp;
}

/** Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request. */
// local
/** @template K, U, V @param {string} host @param {bigint} port @param {string} method @param {string} reqPath @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http__acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs) {
  const fd = net.acrTcpConnectOpt(host, port, timeoutMs);
  if ((fd === null)) {
    return null;
  } else {
    const wire = acr_http__formatHttpRequestWire(host, port, method, reqPath, headers, body, null);
    const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
    if (((nw === null) || (!(nw === al_len(wire))))) {
      net.acrTcpClose(fd);
      return null;
    } else {
      const resp = acr_http__readHttpResponse(fd, method, timeoutMs);
      net.acrTcpClose(fd);
      return resp;
    }
  }
}

/** Convenience HTTP/1.1 GET client returning response map or nil on error. */
/** @template R @param {string} host @param {bigint} port @param {string} path @caps !io @returns {R} */
function acr_http__acrHttpGet(host, port, path) {
  return acr_http__acrHttpRequest(host, port, "GET", path, new Map(), "", 10000n);
}

/** Convenience HTTP/1.1 POST client returning response map or nil on error. */
/** @template K, U, R @param {string} host @param {bigint} port @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @caps !io @returns {R} */
function acr_http__acrHttpPost(host, port, path, headers, body) {
  return acr_http__acrHttpRequest(host, port, "POST", path, headers, body, 10000n);
}

/**
 * Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
 * (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
 * or #('err nil "" conn1).
 */
// local
/** @template V @param {tls.Tlsconnection} conn @param {string} buf @param {string} method @param {bigint} timeoutMs @param {bigint} rem1xx @caps !io @returns {[string, (ReadonlyMap<string, V> | null), string, tls.Tlsconnection]} */
function acr_http__tlsReadHttpResponseLoop(conn, buf, method, timeoutMs, rem1xx) {
  const __xar_m = acr_http__tlsReadHeaderBlock(conn, buf, 65536n, timeoutMs, 0n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrHttp__TlsHdrErr")) {
    const c1 = __xar_m.conn;
    return [sym("err"), null, "", c1];
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrHttp__TlsHdrOk")) {
    const c1 = __xar_m.conn;
    const hdrBlock = __xar_m.block;
    const rest0 = __xar_m.rest;
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const sl = acr_http__parseStatusLine(sline);
    if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
      return [sym("err"), null, "", c1];
    } else {
      const version = al_at(sl, 1n);
      const status = al_at(sl, 2n);
      const reason = al_at(sl, 3n);
      const headers0 = acr_http__parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, null);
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
          return acr_http__tlsReadHttpResponseLoop(c1, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
        }
      } else if (al_truthy(noBody)) {
        return [
          sym("ok"),
          acr_http__hrec(new Map([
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
        if ((!(al_equal(acr_http__asciiLower(acr_http__trimOws(te)), "chunked")))) {
          return [sym("err"), null, "", c1];
        } else {
          const __xar_m_2 = acr_http__tlsReadChunkedLoop(c1, rest0, 16777216n, timeoutMs, 0n, null);
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
            const c2 = __xar_m_2.conn;
            return [sym("err"), null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
            const c2 = __xar_m_2.conn;
            return [sym("err"), null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
            const c2 = __xar_m_2.conn;
            const body = __xar_m_2.data;
            const rest1 = __xar_m_2.rest;
            return [
              sym("ok"),
              acr_http__hrec(new Map([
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
        const cl = acr_http__parseNonnegInt(headers.get("content-length"));
        if (((cl < 0n) || (cl > 16777216n))) {
          return [sym("err"), null, "", c1];
        } else {
          const __xar_m_2 = acr_http__tlsReadExactBody(c1, rest0, cl, timeoutMs);
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
            const c2 = __xar_m_2.conn;
            return [sym("err"), null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
            const c2 = __xar_m_2.conn;
            return [sym("err"), null, "", c2];
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
            const c2 = __xar_m_2.conn;
            const body = __xar_m_2.data;
            const rest1 = __xar_m_2.rest;
            return [
              sym("ok"),
              acr_http__hrec(new Map([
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
            ? acr_http__tlsReadUntilEofLoop(c1, 16777216n, timeoutMs, al_len(rest0), [rest0])
            : acr_http__tlsReadUntilEofLoop(c1, 16777216n, timeoutMs, 0n, null)
        );
        const __xar_m_2 = br;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufErr")) {
          const c2 = __xar_m_2.conn;
          return [sym("err"), null, "", c2];
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufTooLarge")) {
          const c2 = __xar_m_2.conn;
          return [sym("err"), null, "", c2];
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrHttp__TlsBufOk")) {
          const c2 = __xar_m_2.conn;
          const body = __xar_m_2.data;
          const rest1 = __xar_m_2.rest;
          return [
            sym("ok"),
            acr_http__hrec(new Map([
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
/** @template K, U, V @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(ReadonlyMap<string, V> | null)} */
function acr_http__httpsFetchPinnedImpl(host, port, method, path, headers, body, expectedPub, timeoutMs) {
  const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
  if ((!(stringp(method) &&
    al_truthy(acr_http__tokenRangeP(method, 0n, al_len(method))) &&
    al_truthy(acr_http__wireAtomP(reqPath)) &&
    al_truthy(acr_http__wireAtomP(host)) &&
    (al_len(expectedPub) === 32n)))) {
    return null;
  } else {
    const conn = tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs);
    if ((conn === null)) {
      return null;
    } else {
      const wire = acr_http__formatHttpRequestWire(host, port, method, reqPath, headers, body, null);
      const c2 = tls.acrTlsWrite(conn, wire);
      if ((c2 === null)) {
        return null;
      } else {
        const rr = acr_http__tlsReadHttpResponseLoop(c2, "", method, timeoutMs, 16n);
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
/** @template K, U, R @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {R} */
function acr_http__acrHttpsFetchPinned(host, port, method, path, headers, body, expectedPub, timeoutMs) {
  const resp = (
    (0n === 1n)
      ? sym("resp")
      : acr_http__httpsFetchPinnedImpl(host, port, method, path, headers, body, expectedPub, timeoutMs)
  );
  return resp;
}

/** Opens a persistent pinned TLS 1.3 HTTPS keep-alive session to host:port. */
/** @param {string} host @param {bigint} port @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrHttp__HttpsSession | null)} */
function acr_http__acrHttpsConnectPinned(host, port, expectedPub, timeoutMs) {
  if ((!(al_truthy(acr_http__wireAtomP(host)) && (al_len(expectedPub) === 32n)))) {
    return null;
  } else {
    const conn = tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs);
    if ((conn === null)) {
      return null;
    } else {
      return acr_http__makeHttpssession(conn, host, port, "");
    }
  }
}

/**
 * Internal implementation of acr-https-session-request returning (? (pair HttpsSession (map sym v))).
 * Always closes the session TLS connection on invalid inputs or framing/read error before returning nil.
 */
// local
/** @template K, U, V @param {AcrHttp__HttpsSession} sess @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {([AcrHttp__HttpsSession, ReadonlyMap<string, V>] | null)} */
function acr_http__httpsSessionRequestImpl(sess, method, path, headers, body, timeoutMs) {
  const reqPath = ((stringp(path) && (al_len(path) > 0n)) ? path : "/");
  if ((!(stringp(method) &&
    al_truthy(acr_http__tokenRangeP(method, 0n, al_len(method))) &&
    al_truthy(acr_http__wireAtomP(reqPath))))) {
    tls.acrTlsClose(acr_http__httpssessionConn(sess));
    return null;
  } else {
    const conn = acr_http__httpssessionConn(sess);
    const host = acr_http__httpssessionHost(sess);
    const port = acr_http__httpssessionPort(sess);
    const buf = acr_http__httpssessionBuf(sess);
    const wire = acr_http__formatHttpRequestWire(host, port, method, reqPath, headers, body, true);
    const c2 = tls.acrTlsWrite(conn, wire);
    if ((c2 === null)) {
      return null;
    } else {
      const rr = acr_http__tlsReadHttpResponseLoop(c2, buf, method, timeoutMs, 16n);
      const resp = al_at(rr, 1n);
      if ((al_eq(al_at(rr, 0n), sym("ok")) && (!(resp === null)))) {
        return cons(acr_http__makeHttpssession(al_at(rr, 3n), host, port, al_at(rr, 2n)), resp);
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
/** @template K, U, R @param {AcrHttp__HttpsSession} sess @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_http__acrHttpsSessionRequest(sess, method, path, headers, body, timeoutMs) {
  const res = (
    (0n === 1n)
      ? sym("res")
      : acr_http__httpsSessionRequestImpl(sess, method, path, headers, body, timeoutMs)
  );
  return res;
}

/** Cleanly closes a persistent pinned HttpsSession with authenticated TLS 1.3 close_notify. */
/** @param {AcrHttp__HttpsSession} sess @caps !io @returns {boolean} */
function acr_http__acrHttpsSessionClose(sess) {
  return tls.acrTlsClose(acr_http__httpssessionConn(sess));
}

/** Starts a supervised HTTP/1.1 server with 1..16 listeners on the same bind address. */
/** @template U, V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {bigint} nAcceptors @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !actors !e) @returns {R} */
function acr_http__acrHttpServeMulti(port, handler, nAcceptors, opts) {
  const srv = (
    (0n === 1n)
      ? sym("server")
      : acr_http__httpStartImpl(port, handler, opts, ((nAcceptors < 1n) ? 1n : ((nAcceptors > 16n) ? 16n : nAcceptors)), true)
  );
  return srv;
}

/** Each origin has a bounded list of truly idle sockets with monotonic expiries. */
/** @typedef {ReadonlyMap<string, readonly [bigint, bigint][]>} AcrHttp__HttpPoolIdle */

/** Closes expired entries without probing TCP or waiting for network activity. */
// local
/** @param {readonly [bigint, bigint][]} entries @param {bigint} now @param {boolean} stop @caps !io @returns {readonly [bigint, bigint][]} */
function acr_http__poolExpireEntries(entries, now, stop) {
  if ((entries === null)) {
    return null;
  } else if ((al_truthy(stop) || (tail(head(entries)) <= now))) {
    net.acrTcpClose(head(head(entries)));
    return acr_http__poolExpireEntries(tail(entries), now, stop);
  } else {
    return cons(head(entries), acr_http__poolExpireEntries(tail(entries), now, stop));
  }
}

/**
 * Unclaimed checkouts are retained until reconciliation, release, or sweep expiry.
 * Each pending entry stores #(fd deadline claim-nonce) keyed by caller PID.
 */
/** @typedef {ReadonlyMap<Pid<AcrHttp__HttpPoolReply>, [bigint, bigint, bigint]>} AcrHttp__HttpPoolPending */

/**
 * Sweeps unclaimed checkouts 30 s after their deadline so queued claims have time to land.
 * Checkout reconciliation, explicit release and graceful stop still close immediately.
 */
// local
/** @param {AcrHttp__HttpPoolPending} pending @param {readonly Pid<AcrHttp__HttpPoolReply>[]} keys @param {bigint} now @param {boolean} stop @caps !io @returns {AcrHttp__HttpPoolPending} */
function acr_http__poolExpirePending(pending, keys, now, stop) {
  if ((keys === null)) {
    return pending;
  } else {
    const entry = pending.get(head(keys));
    if ((al_truthy(stop) || (al_wrap((al_at(entry, 1n) + 30000000000n)) <= now))) {
      net.acrTcpClose(al_at(entry, 0n));
      return acr_http__poolExpirePending(mapDel(pending, head(keys)), tail(keys), now, stop);
    } else {
      return acr_http__poolExpirePending(pending, tail(keys), now, stop);
    }
  }
}

/** Counts sockets rather than origins for the public idle statistic. */
// local
/** @param {AcrHttp__HttpPoolIdle} idle @param {readonly string[]} keys @returns {bigint} */
function acr_http__poolIdleCount(idle, keys) {
  if ((keys === null)) {
    return 0n;
  } else {
    return al_wrap((al_len(idle.get(head(keys))) + acr_http__poolIdleCount(idle, tail(keys))));
  }
}

/** Releases expired sockets during a sweep, or all sockets on graceful stop. */
// local
/** @param {AcrHttp__HttpPoolIdle} idle @param {readonly string[]} keys @param {bigint} nowNs @param {boolean} stop @caps !io @returns {AcrHttp__HttpPoolIdle} */
function acr_http__poolExpireIdle(idle, keys, nowNs, stop) {
  if ((keys === null)) {
    return idle;
  } else {
    const key = head(keys);
    const entries = acr_http__poolExpireEntries(idle.get(key), nowNs, stop);
    return acr_http__poolExpireIdle(((entries === null) ? mapDel(idle, key) : mapPut(idle, key, entries)), tail(keys), nowNs, stop);
  }
}

/** Reports write completion separately so stale-cache failures are not counted as hits. */
// local
/** @param {bigint} fd @param {string} wire @param {string} method @param {bigint} timeoutMs @caps !io @returns {[(ReadonlyMap<string, AcrHttp__HttpResponseValue> | null), boolean, boolean]} */
function acr_http__poolExchange(fd, wire, method, timeoutMs) {
  const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
  if (((!(nw === null)) && (nw === al_len(wire)))) {
    const result = ((0n === 1n) ? sym("response") : acr_http__readHttpResponseLoop(fd, "", method, timeoutMs, 16n));
    return [head(result), tail(result), true];
  } else {
    return [null, null, null];
  }
}

/** Pops the first non-expired idle socket for an origin, closing any expired entries found. */
// local
/** @param {readonly [bigint, bigint][]} entries @param {bigint} now @caps !io @returns {[(bigint | null), readonly [bigint, bigint][]]} */
function acr_http__poolPopLive(entries, now) {
  if ((entries === null)) {
    return cons(null, null);
  } else if ((tail(head(entries)) <= now)) {
    net.acrTcpClose(head(head(entries)));
    return acr_http__poolPopLive(tail(entries), now);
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
/** @param {bigint} limit @param {bigint} idleNs @param {AcrHttp__HttpPoolIdle} oldIdle @param {AcrHttp__HttpPoolPending} oldPending @param {bigint} hits @param {bigint} misses @param {bigint} sweepCnt @param {bigint} seq @caps (!io !actors) @returns {string} */
function acr_http__poolActorLoop(limit, idleNs, oldIdle, oldPending, hits, misses, sweepCnt, seq) {
  const got = recvTimeout(1000n);
  const now = net.acrMonotonicNs();
  const sweepDue = (al_bool((got === null)) || al_bool((sweepCnt >= 63n)));
  const nextSweep = (al_truthy(sweepDue) ? 0n : al_wrap((sweepCnt + 1n)));
  const idle = (
    (al_truthy(sweepDue) && (al_len(oldIdle) > 0n))
      ? acr_http__poolExpireIdle(oldIdle, mapKeys(oldIdle), now, null)
      : oldIdle
  );
  const pending = (
    (al_truthy(sweepDue) && (al_len(oldPending) > 0n))
      ? acr_http__poolExpirePending(oldPending, mapKeys(oldPending), now, null)
      : oldPending
  );
  const __xar_m = ((got === null) ? null : tail(got));
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolCheckout")) {
    const replyTo = __xar_m.replyTo;
    const nonce = __xar_m.nonce;
    const key = __xar_m.key;
    const deadline = __xar_m.deadline;
    const entries = al_map_get_or(idle, key, null);
    const popped = (
      ((entries === null) || (now >= deadline))
        ? cons(null, entries)
        : acr_http__poolPopLive(entries, now)
    );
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
    send(replyTo, AcrHttp__HttpPoolSocket(self(), nonce, ((cached === null) ? 0n : nextSeq), cached));
    return acr_http__poolActorLoop(limit, idleNs, rest, nextPending, hits, misses, nextSweep, nextSeq);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolClaim")) {
    const replyTo = __xar_m.replyTo;
    const claimNonce = __xar_m.claimNonce;
    const cur = al_map_get_or(pending, replyTo, null);
    return acr_http__poolActorLoop(limit, idleNs, idle, (((!(cur === null)) && (al_at(cur, 2n) === claimNonce)) ? mapDel(pending, replyTo) : pending), hits, misses, nextSweep, seq);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolRelease")) {
    const replyTo = __xar_m.replyTo;
    const claimNonce = __xar_m.claimNonce;
    const cur = al_map_get_or(pending, replyTo, null);
    if (((!(cur === null)) && (al_at(cur, 2n) === claimNonce))) {
      net.acrTcpClose(al_at(cur, 0n));
      return acr_http__poolActorLoop(limit, idleNs, idle, mapDel(pending, replyTo), hits, misses, nextSweep, seq);
    } else {
      return acr_http__poolActorLoop(limit, idleNs, idle, pending, hits, misses, nextSweep, seq);
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolCheckin")) {
    const replyTo = __xar_m.replyTo;
    const nonce = __xar_m.nonce;
    const key = __xar_m.key;
    const fd = __xar_m.fd;
    const hit = __xar_m.hit;
    const miss = __xar_m.miss;
    const entries = al_map_get_or(idle, key, null);
    const live = (
      ((!(fd === null)) && (idleNs > 0n) && (al_len(entries) >= limit))
        ? acr_http__poolExpireEntries(entries, now, null)
        : entries
    );
    const retain = (al_bool((!(fd === null))) && (al_bool((idleNs > 0n)) && al_bool((al_len(live) < limit))));
    const nextIdle = (al_truthy(retain) ? mapPut(idle, key, cons(cons(fd, al_wrap((now + idleNs))), live)) : (((!(entries === null)) && (live === null)) ? mapDel(idle, key) : (((!(entries === null)) && (al_len(live) < al_len(entries))) ? mapPut(idle, key, live) : idle)));
    if (((!(fd === null)) && (!al_truthy(retain)))) {
      net.acrTcpClose(fd);
    }
    send(replyTo, AcrHttp__HttpPoolReturned(self(), nonce));
    return acr_http__poolActorLoop(limit, idleNs, nextIdle, pending, (al_truthy(hit) ? al_wrap((hits + 1n)) : hits), (al_truthy(miss) ? al_wrap((misses + 1n)) : misses), nextSweep, seq);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolStats")) {
    const replyTo = __xar_m.replyTo;
    const nonce = __xar_m.nonce;
    const sIdle = (
      ((!al_truthy(sweepDue)) && (al_len(idle) > 0n))
        ? acr_http__poolExpireIdle(idle, mapKeys(idle), now, null)
        : idle
    );
    const sPending = (
      ((!al_truthy(sweepDue)) && (al_len(pending) > 0n))
        ? acr_http__poolExpirePending(pending, mapKeys(pending), now, null)
        : pending
    );
    send(
      replyTo,
      AcrHttp__HttpPoolCounts(
        self(),
        nonce,
        new Map([
          [sym("hits"), hits],
          [sym("misses"), misses],
          [sym("idle"), acr_http__poolIdleCount(sIdle, mapKeys(sIdle))]
        ])
      )
    );
    return acr_http__poolActorLoop(limit, idleNs, sIdle, sPending, hits, misses, 0n, seq);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolStop")) {
    const replyTo = __xar_m.replyTo;
    const nonce = __xar_m.nonce;
    acr_http__poolExpireIdle(idle, mapKeys(idle), now, true);
    acr_http__poolExpirePending(pending, mapKeys(pending), now, true);
    send(replyTo, AcrHttp__HttpPoolStopped(self(), nonce));
    return sym("stopped");
  }
  return acr_http__poolActorLoop(limit, idleNs, idle, pending, hits, misses, nextSweep, seq);
}

/** Rejects caller-controlled framing and connection headers, including case aliases and lists. */
// local
/** @template K, U @param {ReadonlyMap<K, U>} headers @param {readonly K[]} keys @returns {boolean} */
function acr_http__poolHeadersSafeP(headers, keys) {
  if ((keys === null)) {
    return true;
  } else {
    const name = acr_http__asciiLower(acr_http__trimOws(al_str(head(keys))));
    return (
      (!(al_equal(name, "transfer-encoding") ||
        al_equal(name, "content-length") ||
        al_equal(name, "connection")))
        ? acr_http__poolHeadersSafeP(headers, tail(keys))
        : null
    );
  }
}

/** Runs caller-owned I/O and retries a failed cached exchange once, only for GET/HEAD/OPTIONS. */
// local
/** @param {Pid<AcrHttp__HttpPoolCmd>} pool @param {string} key @param {(bigint | null)} cached @param {string} host @param {bigint} port @param {string} method @param {string} wire @param {bigint} timeoutMs @caps (!io !actors) @returns {(ReadonlyMap<string, AcrHttp__HttpResponseValue> | null)} */
function acr_http__poolCallerExchange(pool, key, cached, host, port, method, wire, timeoutMs) {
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
  const first = ((fd === null) ? [null, null, null] : acr_http__poolExchange(fd, wire, method, timeoutMs));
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
      ? ((fresh === null) ? [null, null, null] : acr_http__poolExchange(fresh, wire, method, timeoutMs))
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
      AcrHttp__HttpPoolCheckin(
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
      if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolReturned") &&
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
/** @param {bigint} maxIdlePerHost @param {bigint} idleTimeoutMs @caps (!io !actors) @returns {Pid<AcrHttp__HttpPoolCmd>} */
function acr_http__acrHttpPoolStart(maxIdlePerHost, idleTimeoutMs) {
  const idleMs = (((maxIdlePerHost <= 0n) || (idleTimeoutMs < 0n)) ? 0n : ((idleTimeoutMs > 86400000n) ? 86400000n : idleTimeoutMs));
  return spawn(
    (() => {
      return acr_http__poolActorLoop(maxIdlePerHost, al_wrap((idleMs * 1000000n)), new Map(), new Map(), 0n, 0n, 0n, 0n);
    }),
    null
  );
}

/** Validates framing, checks out an idle socket, then performs TCP I/O in the caller. */
// local
/** @template K, U @param {Pid<AcrHttp__HttpPoolCmd>} pool @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps (!io !actors) @returns {(ReadonlyMap<string, AcrHttp__HttpResponseValue> | null)} */
function acr_http__poolRequestImpl(pool, host, port, method, path, headers, body, timeoutMs) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if ((!(al_truthy(acr_http__tokenRangeP(method, 0n, al_len(method))) &&
    al_truthy(acr_http__wireAtomP(reqPath)) &&
    al_truthy(acr_http__wireAtomP(host)) &&
    ((headers === null) || al_truthy(acr_http__poolHeadersSafeP(headers, mapKeys(headers))))))) {
    return null;
  } else {
    const wire = acr_http__formatHttpRequestWire(host, port, method, reqPath, headers, body, true);
    const nonce = net.acrMonotonicNs();
    const key = (host + ":" + al_str(port));
    const ioMs = ((timeoutMs < 0n) ? 15000n : ((timeoutMs > 86400000n) ? 86400000n : timeoutMs));
    const deadline = al_wrap((nonce + 2000000000n));
    send(pool, AcrHttp__HttpPoolCheckout(self(), nonce, key, deadline));
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolSocket")) {
        const from = __xar_m.from;
        const tag = __xar_m.nonce;
        const claimNonce = __xar_m.claimNonce;
        const fd = __xar_m.fd;
        if ((al_equal(from, pool) && (tag === nonce))) {
          if ((net.acrMonotonicNs() >= al_wrap((deadline - 50000000n)))) {
            if ((!(fd === null))) {
              send(pool, AcrHttp__HttpPoolRelease(self(), claimNonce));
            }
            return null;
          } else {
            if ((!(fd === null))) {
              send(pool, AcrHttp__HttpPoolClaim(self(), claimNonce));
            }
            return acr_http__poolCallerExchange(pool, key, fd, host, port, method, wire, ioMs);
          }
        }
      }
      return null;
    }
  }
}

/** Returns the response or nil; rejects caller Transfer-Encoding, Content-Length and Connection headers. */
/** @template K, U, R @param {Pid<AcrHttp__HttpPoolCmd>} pool @param {string} host @param {bigint} port @param {string} method @param {string} path @param {(ReadonlyMap<K, U> | null)} headers @param {string} body @param {bigint} timeoutMs @caps (!io !actors) @returns {R} */
function acr_http__acrHttpPoolRequest(pool, host, port, method, path, headers, body, timeoutMs) {
  const response = (
    (0n === 1n)
      ? sym("response")
      : acr_http__poolRequestImpl(pool, host, port, method, path, headers, body, timeoutMs)
  );
  return response;
}

/** Returns counts of reused, newly opened, and currently cached sockets. */
/** @param {Pid<AcrHttp__HttpPoolCmd>} pool @caps (!io !actors) @returns {ReadonlyMap<string, bigint>} */
function acr_http__acrHttpPoolStats(pool) {
  const nonce = sysTimeNs();
  send(pool, AcrHttp__HttpPoolStats(self(), nonce));
  const __xar_msg = recvTimeout(2000n); // recv-match
  if (__xar_msg === null) {
    return new Map([[sym("hits"), 0n], [sym("misses"), 0n], [sym("idle"), 0n]]);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolCounts")) {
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
/** @param {Pid<AcrHttp__HttpPoolCmd>} pool @caps (!io !actors) @returns {boolean} */
function acr_http__acrHttpPoolStop(pool) {
  const nonce = sysTimeNs();
  send(pool, AcrHttp__HttpPoolStop(self(), nonce));
  const __xar_msg = recvTimeout(2000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrHttp__HttpPoolStopped")) {
      const from = __xar_m.from;
      const tag = __xar_m.nonce;
      if ((al_equal(from, pool) && (tag === nonce))) {
        return true;
      }
    }
    return null;
  }
}

