// [Alien pure view (js) | 125 fns, 6 structs | 61 effectful]
// effects: spawn=6
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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

// export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-router, acr-http-request, acr-http-get, acr-http-post, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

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

/** Replies from the per-stream TLS writer actor. */
/** @typedef {{ tag: "AcrHttp__TlsStreamWriteRes", from: Pid<AcrHttp__TlsStreamCmd>, ok: boolean } | { tag: "AcrHttp__TlsStreamFinishRes", from: Pid<AcrHttp__TlsStreamCmd>, ok: boolean, conn: (tls.Tlsconnection | null) }} AcrHttp__TlsStreamAns */
/** @param {Pid<AcrHttp__TlsStreamCmd>} from @param {boolean} ok @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamWriteRes(from, ok) { return { tag: "AcrHttp__TlsStreamWriteRes", from, ok }; }
/** @param {Pid<AcrHttp__TlsStreamCmd>} from @param {boolean} ok @param {(tls.Tlsconnection | null)} conn @returns {AcrHttp__TlsStreamAns} */
function AcrHttp__TlsStreamFinishRes(from, ok, conn) { return { tag: "AcrHttp__TlsStreamFinishRes", from, ok, conn }; }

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
 * Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
 * list commands (list 'accept fd), (list 'closed conn-pid) and (list 'stop reply-to). Typed senders
 * build those commands with cons so the wire list keeps one closed-union element type.
 */
/** @typedef {(bigint | readonly (string | bigint | Pid<AcrHttp__HttpConnMsg> | Pid<sup.Supnotice>)[])} AcrHttp__HttpReaperMsg */

/**
 * Messages accepted by the HTTPS connection reaper: (list 'accept-tls conn), (list 'track-writer wpid),
 * (list 'closed conn-pid) and (list 'stop reply-to).
 */
/** @typedef {readonly (string | tls.Tlsconnection | Pid<AcrHttp__HttpsTracked> | Pid<AcrHttp__TlsStreamCmd> | Pid<sup.Supnotice>)[]} AcrHttp__HttpsReaperMsg */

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
      return ("HTTP/1.1 " + String(code) + " " + acr_http__statusReason(code) + "\r\n");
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
 * whitespace before the colon), or a control byte in a value; lenient mode (client responses)
 * skips lines without a colon and trims whitespace around names.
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
            return acr_http__parseHeadersLoop(raw, nextPos, n, acc, mapPut(dups, k, cons(v, (dups.has(k) ? dups.get(k) : null))), al_wrap((ndups + 1n)), strict);
          } else {
            return acr_http__parseHeadersLoop(raw, nextPos, n, mapPut(acc, k, v), dups, ndups, strict);
          }
        }
      }
    }
  }
}

/**
 * Recognizes the dominant two-header keep-alive request shape. Trim Host identically to the general
 * parser; the exact Connection line proves there are no body-framing fields or close tokens.
 */
// local
/** @param {string} raw @param {bigint} pos @param {bigint} n @returns {(ReadonlyMap<string, string> | null)} */
function acr_http__parseCommonRequestHeaders(raw, pos, n) {
  if ((!(al_truthy(stringEqAt(raw, pos, "Host: "))))) {
    return null;
  } else {
    const valueStart = al_wrap((pos + 6n));
    const hostEol = stringFind(raw, "\r\n", valueStart);
    const connPos = al_wrap((hostEol + 2n));
    if (((hostEol >= valueStart) &&
      (n === al_wrap((connPos + 22n))) &&
      al_truthy(stringEqAt(raw, connPos, "Connection: keep-alive")) &&
      al_truthy(acr_http__noCtlLoop(raw, valueStart, hostEol)))) {
      const lo = acr_http__trimLeftIdx(raw, valueStart, hostEol);
      const hi = acr_http__trimRightIdx(raw, lo, hostEol);
      return new Map([["host", ((lo === hi) ? "" : al_sub(raw, lo, hi))], ["connection", "keep-alive"]]);
    } else {
      return null;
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
 * Parses an HTTP/1.1 request line from raw[0..n) into #('ok method path query version) or
 * #('err detail "" "" ""), requiring a token method, a target without SP or control bytes, and HTTP/1.x.
 */
// local
/** @param {string} raw @param {bigint} n @returns {AcrHttp__ReqLine} */
function acr_http__parseRequestLineRange(raw, n) {
  const sp1 = bytesFindByte(raw, 0n, 32n);
  if (((sp1 <= 0n) || (sp1 >= n))) {
    return [sym("err"), "bad request line", "", "", ""];
  } else {
    const sp2 = bytesFindByte(raw, al_wrap((sp1 + 1n)), 32n);
    if (((sp2 <= al_wrap((sp1 + 1n))) || (al_wrap((sp2 + 1n)) >= n))) {
      return [sym("err"), "bad request line", "", "", ""];
    } else {
      const tlo = al_wrap((sp1 + 1n));
      if ((!(al_truthy(acr_http__tokenRangeP(raw, 0n, sp1)) &&
        al_truthy(acr_http__atomLoop(raw, tlo, sp2)) &&
        al_truthy(acr_http__http1VersionRangeP(raw, al_wrap((sp2 + 1n)), n))))) {
        return [sym("err"), "bad request line", "", "", ""];
      } else {
        const method = acr_http__internMethod(raw, 0n, sp1);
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

/**
 * Reads bytes from fd until "\r\n\r\n" is found (bounded by max-bytes), returning
 * #('ok header-block rest-buf) or #(err-tag detail "").
 */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} maxBytes @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {AcrHttp__RdRes} */
function acr_http__readHeaderBlock(fd, buf, maxBytes, timeoutMs, scanFrom) {
  const blen = al_len(buf);
  if ((blen === 0n)) {
    const rem = al_wrap((maxBytes + 4n));
    const want = ((rem < 4096n) ? rem : 4096n);
    const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
    if ((chunk === null)) {
      return [sym("timeout"), "header read timeout", ""];
    } else if ((al_len(chunk) === 0n)) {
      return [sym("eof"), "clean eof", ""];
    } else {
      return acr_http__readHeaderBlock(fd, chunk, maxBytes, timeoutMs, 0n);
    }
  } else {
    const idx = stringFind(buf, "\r\n\r\n", scanFrom);
    if ((idx >= 0n)) {
      if ((idx > maxBytes)) {
        return [sym("too-large"), "header too large", ""];
      } else {
        const after = al_wrap((idx + 4n));
        return [sym("ok"), al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen))];
      }
    } else if ((blen >= al_wrap((maxBytes + 4n)))) {
      return [sym("too-large"), "header too large", ""];
    } else {
      const rem = al_wrap((al_wrap((maxBytes + 4n)) - blen));
      const want = ((rem < 4096n) ? rem : 4096n);
      const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
      if ((chunk === null)) {
        return [sym("timeout"), "header read timeout", ""];
      } else if ((al_len(chunk) === 0n)) {
        return [sym("eof-partial"), "unexpected eof in headers", ""];
      } else {
        const nextBuf = (buf + chunk);
        const nextScan = ((blen > 3n) ? al_wrap((blen - 3n)) : 0n);
        return acr_http__readHeaderBlock(fd, nextBuf, maxBytes, timeoutMs, nextScan);
      }
    }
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

/** Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where "" means EOF. */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} timeoutMs @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_http__tlsReadChunk(conn, timeoutMs) {
  const rd = tls.acrTlsRead(conn, timeoutMs);
  if ((rd === null)) {
    return null;
  } else if (al_eq(tail(rd), sym("eof"))) {
    return cons(head(rd), "");
  } else if (stringp(tail(rd))) {
    return cons(head(rd), tail(rd));
  } else {
    return null;
  }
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
    return acr_http__formatCookiesLoop(ks, tail(cookies), cons((ks + ": " + acr_http__sanitizeHdrStr(String(head(cookies))) + "\r\n"), acc));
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
    const name = acr_http__trimOws(String(k0));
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
          : cons((name + ": " + acr_http__sanitizeHdrStr(String(v)) + "\r\n"), acc)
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
    const name = acr_http__trimOws(String(k0));
    if (((al_len(name) === 10n) &&
      al_truthy(acr_http__eqCiSliceP(name, 0n, 10n, "connection")) &&
      al_truthy(acr_http__headerHasTokenCiP(acr_http__sanitizeHdrStr(String(hdrs.get(k0))), "close")))) {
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
  if ((resp.has(sym(":headers")) && mapp(resp.get(sym(":headers"))))) {
    const hdrs = resp.get(sym(":headers"));
    if (((al_len(hdrs) === 0n) || ((al_len(hdrs) === 1n) && hdrs.has("content-type")))) {
      return null;
    } else {
      return acr_http__headersClosesConnP(hdrs);
    }
  } else {
    return null;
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
  const status = (resp.has(sym(":status")) ? resp.get(sym(":status")) : 200n);
  const hdrs = (
    (resp.has(sym(":headers")) && mapp(resp.get(sym(":headers"))))
      ? resp.get(sym(":headers"))
      : new Map()
  );
  const body0 = ((resp.has(sym(":body")) && stringp(resp.get(sym(":body")))) ? resp.get(sym(":body")) : "");
  const noBody = acr_http__statusNoBodyP(status);
  const body = ((al_truthy(headP) || al_truthy(noBody)) ? "" : body0);
  const clLine = (al_truthy(noBody) ? "" : ("content-length: " + String(al_len(body0)) + "\r\n"));
  const statusLine = acr_http__formatStatusLine(status);
  const hlen = al_len(hdrs);
  const connHdr = (al_truthy(keepAlive) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
  if ((hlen === 0n)) {
    return (statusLine + clLine + connHdr + body);
  } else if (((hlen === 1n) && hdrs.has("content-type"))) {
    const ct = String(hdrs.get("content-type"));
    if (al_equal(ct, "application/json; charset=utf-8")) {
      return (statusLine + "content-type: application/json; charset=utf-8\r\n" + clLine + connHdr + body);
    } else {
      return (statusLine + "content-type: " + acr_http__sanitizeHdrStr(ct) + "\r\n" + clLine + connHdr + body);
    }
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
    const h2 = ((al_truthy(noBody) || al_truthy(hasCl) || al_truthy(hasTe)) ? h1 : cons(clLine, h1));
    const h3 = (
      al_truthy(hasConn)
        ? h2
        : cons((al_truthy(keepAlive) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2)
    );
    const parts = ((al_len(body) > 0n) ? cons(body, cons("\r\n", h3)) : cons("\r\n", h3));
    return bytesConcat(reverse(parts));
  }
}

/** Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. */
// local
/** @template V @param {bigint} fd @param {ReadonlyMap<string, V>} resp0 @param {boolean} keepAlive @param {bigint} timeoutMs @param {boolean} headP @caps !io @returns {boolean} */
function acr_http__writeHttpResponse(fd, resp0, keepAlive, timeoutMs, headP) {
  const wire = acr_http__formatHttpResponseWire(resp0, keepAlive, headP);
  const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
  return (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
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
 * Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
 * Handler framing fields are replaced; an informational status never keeps the connection alive.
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
  const kaEff = (al_truthy(ka) ? al_bool((!al_truthy(acr_http__headersClosesConnP(hdrs)))) : null);
  const statusLine = acr_http__formatStatusLine(status);
  const ft = acr_http__formatHeadersTracked(hdrs, mapKeys(hdrs), [statusLine], null, null, null, null, true, true);
  const h1 = al_at(ft, 0n);
  const hasConn = al_at(ft, 2n);
  const h2 = (al_truthy(noBody) ? h1 : cons("transfer-encoding: chunked\r\n", h1));
  const h3 = (
    al_truthy(hasConn)
      ? h2
      : cons((al_truthy(kaEff) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2)
  );
  const wire = bytesConcat(reverse(cons("\r\n", h3)));
  if ((al_truthy(isReq) && rq.has(sym(":tls-conn")))) {
    const me = self();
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
            return null;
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
      [sym(":tls-writer"), wpid]
    ]));
  } else {
    const nw = net.acrTcpWriteOpt(fd, wire, tmo);
    const ok = (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
    return acr_http__hrec(new Map([
      [sym(":fd"), fd],
      [sym(":keep-alive"), kaEff],
      [sym(":timeout-ms"), tmo],
      [sym(":ok"), ok],
      [sym(":no-body"), noBody]
    ]));
  }
}

/** Writes one HTTP/1.1 chunked transfer-encoding frame to stream handle st (HTTP or HTTPS), returning t on success. */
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
      const frame = (acr_http__intToHex(n) + "\r\n" + data + "\r\n");
      if (st.has(sym(":tls-writer"))) {
        const me = self();
        const wpid = st.get(sym(":tls-writer"));
        const waitMs = ((tmo > 0n) ? tmo : 15000n);
        monitor(wpid);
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
 * Finish a chunked stream (no terminator on header-only responses) and hand back any TLS state.
 * Returns a streamed completion marker map so handlers can return it directly.
 */
/** @template U, V @param {ReadonlyMap<string, U>} st0 @caps (!io !actors) @returns {ReadonlyMap<string, V>} */
function acr_http__acrHttpStreamEnd(st0) {
  const st = ((0n === 1n) ? sym("stream") : st0);
  if (st.has(sym(":tls-writer"))) {
    const me = self();
    const wpid = st.get(sym(":tls-writer"));
    const tmo = st.get(sym(":timeout-ms"));
    if ((!al_truthy(st.get(sym(":ok"))))) {
      send(wpid, AcrHttp__TlsStreamCancel());
      return acr_http__hrec(new Map([
        [sym(":streamed"), true],
        [sym(":keep-alive"), null],
        [sym(":ok"), null],
        [sym(":tls-conn"), null]
      ]));
    } else {
      const waitMs = ((tmo > 0n) ? tmo : 15000n);
      monitor(wpid);
      send(wpid, AcrHttp__TlsStreamFinish(me, (al_truthy(st.get(sym(":no-body"))) ? "" : "0\r\n\r\n")));
      const __xar_msg = recvTimeout(waitMs); // recv-match
      if (__xar_msg === null) {
        send(wpid, AcrHttp__TlsStreamCancel());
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
            {
              const __xar_msg_2 = recvTimeout(200n); // recv-match
              if (__xar_msg_2 === null) {
                null;
              } else {
                const __xar_m_2 = __xar_msg_2[1];
                if (((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null)))) &&
                  ((p) => al_equal(p, wpid))(head(tail(__xar_m_2))))) {
                  const p = head(tail(__xar_m_2));
                  true;
                }
              }
            }
            return acr_http__hrec(new Map([
              [sym(":streamed"), true],
              [sym(":keep-alive"), (al_truthy(ok) ? st.get(sym(":keep-alive")) : null)],
              [sym(":ok"), ok],
              [sym(":tls-conn"), finalConn]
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
        return null;
      }
    }
  } else if ((!al_truthy(st.get(sym(":ok"))))) {
    return acr_http__hrec(new Map([[sym(":streamed"), true], [sym(":keep-alive"), null], [sym(":ok"), null]]));
  } else if (al_truthy(st.get(sym(":no-body")))) {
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

/** Checks whether route method matches request method ("*" matches any method). */
// local
/** @param {string} routeMethod @param {string} reqMethod @returns {boolean} */
function acr_http__routeMethodOkP(routeMethod, reqMethod) {
  return (al_equal(routeMethod, "*") || al_equal(routeMethod, reqMethod));
}

/**
 * Dispatches req against routes list: supports (list 'prefix method prefix handler)
 * and (list method pattern handler) where trailing "*" denotes a prefix route.
 */
// local
/** @template R, V, W @param {readonly R[]} routes @param {ReadonlyMap<string, V>} req @param {string} method @param {string} path @caps (!io !actors !dyn) @returns {ReadonlyMap<string, W>} */
function acr_http__routerDispatchLoop(routes, req, method, path) {
  if ((routes === null)) {
    return acr_http__acrHttpText(404n, "Not Found");
  } else {
    const r0 = ((0n === 1n) ? sym("route") : head(routes));
    if ((pairp(r0) && al_eq(head(r0), sym("prefix")))) {
      const rm = nth(1n, r0);
      const rp = nth(2n, r0);
      const rfn = nth(3n, r0);
      if ((al_truthy(acr_http__routeMethodOkP(rm, method)) && al_truthy(acr_http__startsWithP(path, rp)))) {
        return rfn(req);
      } else {
        return acr_http__routerDispatchLoop(tail(routes), req, method, path);
      }
    } else if (pairp(r0)) {
      const rm = nth(0n, r0);
      const rp = nth(1n, r0);
      const rfn = nth(2n, r0);
      const rplen = al_len(rp);
      const matched = ((!(al_truthy(acr_http__routeMethodOkP(rm, method)))) ? null : (((rplen > 0n) && (al_at(rp, al_wrap((rplen - 1n))) === 42n)) ? acr_http__startsWithP(path, al_sub(rp, 0n, al_wrap((rplen - 1n)))) : al_equal(path, rp)));
      if (al_truthy(matched)) {
        return rfn(req);
      } else {
        return acr_http__routerDispatchLoop(tail(routes), req, method, path);
      }
    } else {
      return acr_http__routerDispatchLoop(tail(routes), req, method, path);
    }
  }
}

/** Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback. */
/** @template R, V, W @param {readonly R[]} routes @caps (!io !actors !dyn) @returns {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} */
function acr_http__acrHttpRouter(routes) {
  return ((req) => {
    const rq = ((0n === 1n) ? sym("req") : req);
    return acr_http__routerDispatchLoop(routes, req, rq.get(sym(":method")), rq.get(sym(":path")));
  });
}

/**
 * Parses one complete HTTP/1.1 request from fd + leftover buf, returning #('ok "" req next-buf)
 * or #(err-tag detail nil ""). The request head is validated strictly (CRLF-only framing, no NUL,
 * token field names, no obs-fold) before any framing decision is taken from its fields.
 */
// local
/** @template V @param {bigint} fd @param {string} buf @param {ReadonlyMap<string, bigint>} cfg @caps !io @returns {[string, string, (ReadonlyMap<string, V> | null), string]} */
function acr_http__readHttpRequest(fd, buf, cfg) {
  const maxHdr = cfg.get(sym(":max-header-bytes"));
  const maxBody = cfg.get(sym(":max-body-bytes"));
  const rdTmo = cfg.get(sym(":read-timeout-ms"));
  const wrTmo = cfg.get(sym(":write-timeout-ms"));
  const hr = acr_http__readHeaderBlock(fd, buf, maxHdr, rdTmo, 0n);
  if ((!(al_eq(al_at(hr, 0n), sym("ok"))))) {
    return [al_at(hr, 0n), al_at(hr, 1n), null, ""];
  } else {
    const hdrBlock = al_at(hr, 1n);
    const rest0 = al_at(hr, 2n);
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const rlineEnd = ((firstCrlf >= 0n) ? firstCrlf : hblen);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const commonHeaders = acr_http__parseCommonRequestHeaders(hdrBlock, hdrStart, hblen);
    const rl = (
      ((!(commonHeaders === null)) || al_truthy(acr_http__headFramingOkP(hdrBlock)))
        ? acr_http__parseRequestLineRange(hdrBlock, rlineEnd)
        : [sym("err"), "invalid header framing", "", "", ""]
    );
    const headers = (
      al_eq(al_at(rl, 0n), sym("ok"))
        ? (
          (commonHeaders === null)
            ? acr_http__parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, true)
            : commonHeaders
        )
        : null
    );
    if ((!(al_eq(al_at(rl, 0n), sym("ok"))))) {
      return [sym("bad-request"), al_at(rl, 1n), null, ""];
    } else if ((headers === null)) {
      return [sym("bad-request"), "invalid header field", null, ""];
    } else {
      const method = al_at(rl, 1n);
      const path = al_at(rl, 2n);
      const query = al_at(rl, 3n);
      const version = al_at(rl, 4n);
      const ka = ((!(commonHeaders === null)) ? true : acr_http__shouldKeepAliveP(version, headers));
      const hasTe = (al_bool((commonHeaders === null)) && al_bool(headers.has("transfer-encoding")));
      const te = (al_truthy(hasTe) ? headers.get("transfer-encoding") : "");
      const hasCl = (al_bool((commonHeaders === null)) && al_bool(headers.has("content-length")));
      if ((al_truthy(hasTe) && al_truthy(hasCl))) {
        return [sym("bad-request"), "conflicting transfer-encoding and content-length", null, ""];
      } else if (al_truthy(hasTe)) {
        if ((!(al_equal(acr_http__asciiLower(acr_http__trimOws(te)), "chunked")))) {
          return [sym("bad-request"), "unsupported transfer-encoding", null, ""];
        } else {
          const br = acr_http__readChunkedLoop(fd, rest0, maxBody, rdTmo, 0n, null);
          if (al_eq(al_at(br, 0n), sym("body-too-large"))) {
            return [sym("body-too-large"), al_at(br, 1n), null, ""];
          } else if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
            return [sym("bad-request"), al_at(br, 1n), null, ""];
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
                [sym(":body"), al_at(br, 1n)],
                [sym(":fd"), fd],
                [sym(":keep-alive"), ka],
                [sym(":write-timeout-ms"), wrTmo]
              ])),
              al_at(br, 2n)
            ];
          }
        }
      } else if (al_truthy(hasCl)) {
        const cl = acr_http__parseNonnegInt(headers.get("content-length"));
        if ((cl < 0n)) {
          return [sym("bad-request"), "invalid content-length", null, ""];
        } else if ((cl > maxBody)) {
          return [sym("body-too-large"), "body too large", null, ""];
        } else {
          const br = acr_http__readExactBody(fd, rest0, cl, rdTmo);
          if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
            return [sym("bad-request"), al_at(br, 1n), null, ""];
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
                [sym(":body"), al_at(br, 1n)],
                [sym(":fd"), fd],
                [sym(":keep-alive"), ka],
                [sym(":write-timeout-ms"), wrTmo]
              ])),
              al_at(br, 2n)
            ];
          }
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
            [sym(":fd"), fd],
            [sym(":keep-alive"), ka],
            [sym(":write-timeout-ms"), wrTmo]
          ])),
          rest0
        ];
      }
    }
  }
}

/**
 * Serves sequential HTTP/1.1 keep-alive requests on one accepted TCP connection. A 1xx handler response
 * ends it, or the peer would take the answer to its next pipelined request as this one's final response.
 */
// local
/** @template V, W @param {bigint} fd @param {string} buf @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {bigint} remReqs @caps (!io !actors !dyn) @returns {string} */
function acr_http__connServeLoop(fd, buf, handler, cfg, remReqs) {
  if ((remReqs <= 0n)) {
    return sym("max-requests");
  } else {
    const rr = acr_http__readHttpRequest(fd, buf, cfg);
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
      const ka = (al_truthy(req1.get(sym(":keep-alive"))) ? al_bool((remReqs > 1n)) : null);
      const req = (al_eq(req1.get(sym(":keep-alive")), ka) ? req1 : mapPut(req1, sym(":keep-alive"), ka));
      const wrTmo = cfg.get(sym(":write-timeout-ms"));
      const headP = al_equal(req.get(sym(":method")), "HEAD");
      const resp = ((0n === 1n) ? sym("resp") : handler(req));
      if ((mapp(resp) && al_truthy(resp.get(sym(":streamed"))))) {
        if ((al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))))) {
          return acr_http__connServeLoop(fd, nextBuf, handler, cfg, al_wrap((remReqs - 1n)));
        } else {
          return sym("stream-done");
        }
      } else if (mapp(resp)) {
        const ka2 = (
          al_truthy(ka)
            ? (
              al_bool((!al_truthy(acr_http__statusInterimP(resp.get(sym(":status")))))) &&
              al_bool((!al_truthy(acr_http__respClosesConnP(resp))))
            )
            : null
        );
        const wok = acr_http__writeHttpResponse(fd, resp, ka2, wrTmo, headP);
        if ((al_truthy(wok) && al_truthy(ka2))) {
          return acr_http__connServeLoop(fd, nextBuf, handler, cfg, al_wrap((remReqs - 1n)));
        } else {
          return sym("done");
        }
      } else {
        acr_http__writeHttpResponse(fd, acr_http__acrHttpText(500n, "Invalid Handler Response"), null, wrTmo, null);
        return sym("bad-resp");
      }
    }
  }
}

/** Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting. */
// local
/** @template V, W @param {bigint} fd @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpReaperMsg>} reaper @caps (!io !actors !dyn) @returns {string} */
function acr_http__connActor(fd, handler, cfg, reaper) {
  acr_http__connServeLoop(fd, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")));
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
 * Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
 * and immediately closes any client fd whose connection actor crashed before normal cleanup.
 */
// local
/** @template V, W @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpReaperMsg>} reaperSelf @param {ReadonlyMap<Pid<AcrHttp__HttpConnMsg>, bigint>} active @caps (!io !actors !dyn) @returns {string} */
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
  } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
    acr_http__reaperKillAll(active, mapKeys(active));
    acr_http__reaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
    send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
    return sym("stopped");
  } else {
    return acr_http__connReaperLoop(handler, cfg, reaperSelf, active);
  }
}

/** Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. */
// local
/** @param {bigint} lfd @param {Pid<AcrHttp__HttpReaperMsg>} reaper @param {bigint} pollMs @caps (!io !actors) @returns {string} */
function acr_http__acceptLoopActor(lfd, reaper, pollMs) {
  const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
  if ((!(cfd === null))) {
    send(reaper, cfd);
  }
  return acr_http__acceptLoopActor(lfd, reaper, pollMs);
}

/** Binds, supervises and wires the server actors for acr-http-start, returning the handle map or nil. */
// local
/** @template U, V, W, X @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !actors !dyn) @returns {(ReadonlyMap<string, X> | null)} */
function acr_http__httpStartImpl(port, handler, opts) {
  const lp = net.acrTcpListenOpt(port);
  if ((lp === null)) {
    return null;
  } else {
    const lfd = head(lp);
    const boundPort = tail(lp);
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
    const specs = [[sym("http-listener"), acr_http__acceptLoopActor, [lfd, reaper, pollMs]]];
    const supPid = sup.startSupervisorOpts(sym("one-for-one"), specs, 100n, 60n);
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
      [sym(":reaper"), reaper]
    ]));
  }
}

/**
 * Starts a supervised green-actor HTTP/1.1 server on port (0 for ephemeral 127.0.0.1 port) with opts map.
 * Returns a server handle map on success, or nil if binding fails (gradual result, like acr_net's compat API).
 */
/** @template U, V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !actors !dyn) @returns {R} */
function acr_http__acrHttpStart(port, handler, opts) {
  const srv = ((0n === 1n) ? sym("server") : acr_http__httpStartImpl(port, handler, opts));
  return srv;
}

/** Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map. */
/** @template V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @caps (!io !actors !dyn) @returns {R} */
function acr_http__acrHttpListen(port, handler) {
  return acr_http__acrHttpStart(port, handler, new Map());
}

/** Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options. */
/** @template V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @caps (!io !actors !dyn) @returns {R} */
function acr_http__acrHttpServe(port, handler) {
  return acr_http__acrHttpStart(port, handler, new Map());
}

/** Returns the bound TCP port number of a running HTTP server handle. */
/** @template V @param {ReadonlyMap<string, V>} handle @returns {bigint} */
function acr_http__acrHttpPort(handle) {
  const h = ((0n === 1n) ? sym("handle") : handle);
  return h.get(sym(":port"));
}

/** Cleanly stops a running HTTP server: shuts down supervisor, closes listener socket, and stops reaper. */
/** @template V @param {ReadonlyMap<string, V>} handle0 @caps (!io !actors) @returns {boolean} */
function acr_http__acrHttpStop(handle0) {
  const handle = ((0n === 1n) ? sym("handle") : handle0);
  const supPid = handle.get(sym(":sup"));
  const lfd = handle.get(sym(":lfd"));
  const reaper = handle.get(sym(":reaper"));
  const me = self();
  send(supPid, [sym("stop"), me]);
  net.acrTcpClose(lfd);
  {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      sym("timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if (((isPair(__xar_m) && (head(__xar_m) === sym("sup-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null))) &&
        ((p) => al_equal(p, supPid))(head(tail(__xar_m))))) {
        const p = head(tail(__xar_m));
        sym("ok");
      }
    }
  }
  send(reaper, [sym("stop"), me]);
  {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      sym("timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if (((isPair(__xar_m) && (head(__xar_m) === sym("reaper-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null))) &&
        ((p) => al_equal(p, reaper))(head(tail(__xar_m))))) {
        const p = head(tail(__xar_m));
        sym("ok");
      }
    }
  }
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
        ? acr_http__parseRequestLineRange(hdrBlock, rlineEnd)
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
    } else {
      const method = al_at(rl, 1n);
      const path = al_at(rl, 2n);
      const query = al_at(rl, 3n);
      const version = al_at(rl, 4n);
      const ka = acr_http__shouldKeepAliveP(version, headers);
      const hasTe = al_bool(headers.has("transfer-encoding"));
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
 * Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
 * Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
 */
// local
/** @template V, W @param {tls.Tlsconnection} conn @param {string} buf @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {bigint} remReqs @param {Pid<AcrHttp__HttpsReaperMsg>} reaper @caps (!io !actors !dyn) @returns {(tls.Tlsconnection | null)} */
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
      const req = mapPut(req2, sym(":tls-reaper"), reaper);
      const headP = al_equal(req.get(sym(":method")), "HEAD");
      const resp = ((0n === 1n) ? sym("resp") : handler(req));
      if ((mapp(resp) && al_truthy(resp.get(sym(":streamed"))))) {
        const c2 = (resp.has(sym(":tls-conn")) ? resp.get(sym(":tls-conn")) : null);
        if ((al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))) && (!(c2 === null)))) {
          return acr_http__httpsConnServeLoop(c2, nextBuf, handler, cfg, al_wrap((remReqs - 1n)), reaper);
        } else {
          return c2;
        }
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

/** Per-connection green actor for HTTPS: serves keep-alive requests, sends close_notify, and notifies reaper. */
// local
/** @template V, W @param {tls.Tlsconnection} conn @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpsReaperMsg>} reaper @caps (!io !actors !dyn) @returns {string} */
function acr_http__httpsConnActor(conn, handler, cfg, reaper) {
  const finalConn = acr_http__httpsConnServeLoop(conn, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")), reaper);
  if ((!(finalConn === null))) {
    tls.acrTlsClose(finalConn);
  }
  send(reaper, cons(sym("closed"), cons(self(), null)));
  return sym("ok");
}

/** Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late TLS sockets raw. */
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
        } else if ((pairp(msg) && al_eq(head(msg), sym("accept-tls")))) {
          net.acrTcpClose(acr_http__tlsConnFd(nth(1n, msg)));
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
/** @template V, W @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {ReadonlyMap<string, bigint>} cfg @param {Pid<AcrHttp__HttpsReaperMsg>} reaperSelf @param {ReadonlyMap<Pid<AcrHttp__HttpsTracked>, bigint>} active @caps (!io !actors !dyn) @returns {string} */
function acr_http__httpsReaperLoop(handler, cfg, reaperSelf, active) {
  const msg = recv();
  if ((pairp(msg) && al_eq(head(msg), sym("accept-tls")))) {
    const conn = nth(1n, msg);
    const cfd = acr_http__tlsConnFd(conn);
    const cpid = spawn(
      (() => {
        return acr_http__httpsConnActor(conn, handler, cfg, reaperSelf);
      }),
      null
    );
    monitor(cpid);
    return acr_http__httpsReaperLoop(handler, cfg, reaperSelf, mapPut(active, cpid, cfd));
  } else if ((pairp(msg) && al_eq(head(msg), sym("track-writer")))) {
    const wpid = nth(1n, msg);
    monitor(wpid);
    return acr_http__httpsReaperLoop(handler, cfg, reaperSelf, mapPut(active, wpid, -1n));
  } else if ((pairp(msg) && al_eq(head(msg), sym("closed")))) {
    const cpid = nth(1n, msg);
    const nextActive = (active.has(cpid) ? mapDel(active, cpid) : active);
    return acr_http__httpsReaperLoop(handler, cfg, reaperSelf, nextActive);
  } else if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
    const cpid = nth(1n, msg);
    const reason = nth(2n, msg);
    if (active.has(cpid)) {
      const cfd = active.get(cpid);
      if (((!(al_eq(reason, sym("normal")))) && (cfd >= 0n))) {
        net.acrTcpClose(cfd);
      }
      return acr_http__httpsReaperLoop(handler, cfg, reaperSelf, mapDel(active, cpid));
    } else {
      return acr_http__httpsReaperLoop(handler, cfg, reaperSelf, active);
    }
  } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
    acr_http__reaperKillAll(active, mapKeys(active));
    acr_http__httpsReaperAwaitDowns(active, (sysTimeNs() + 2000000000n));
    send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
    return sym("stopped");
  } else {
    return acr_http__httpsReaperLoop(handler, cfg, reaperSelf, active);
  }
}

/** Supervised TLS 1.3 accept loop forwarding each authenticated TLSConnection to the HTTPS reaper. */
// local
/** @param {bigint} lfd @param {string} certDer @param {string} privSeed @param {Pid<AcrHttp__HttpsReaperMsg>} reaper @param {bigint} hsTmo @caps (!io !fs-ro !actors) @returns {string} */
function acr_http__httpsAcceptLoopActor(lfd, certDer, privSeed, reaper, hsTmo) {
  const conn = tls.acrTlsAccept(lfd, certDer, privSeed, hsTmo);
  if ((!(conn === null))) {
    send(reaper, cons(sym("accept-tls"), cons(conn, null)));
  }
  return acr_http__httpsAcceptLoopActor(lfd, certDer, privSeed, reaper, hsTmo);
}

/** Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil. */
// local
/** @template U, V, W, X @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {string} certDer @param {string} privSeed @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !fs-ro !actors !dyn) @returns {(ReadonlyMap<string, X> | null)} */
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
      [sym(":max-keep-alive-requests"), acr_http__optI64(opts, sym(":max-keep-alive-requests"), 1000n)]
    ]);
    const hsTmo = acr_http__optI64(opts, sym(":handshake-timeout-ms"), rdTmo);
    const reaper = spawn(
      (() => {
        return acr_http__httpsReaperLoop(handler, cfg, self(), new Map());
      }),
      null
    );
    const specs = [[sym("https-listener"), acr_http__httpsAcceptLoopActor, [lfd, certDer, privSeed, reaper, hsTmo]]];
    const supPid = sup.startSupervisorOpts(sym("one-for-one"), specs, 100n, 60n);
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
      [sym(":reaper"), reaper]
    ]));
  }
}

/**
 * Starts a supervised green-actor HTTPS (TLS 1.3) server on port with handler, Ed25519 cert/seed, and opts.
 * Returned server handle works with acr-http-port and acr-http-stop.
 */
/** @template U, V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {string} certDer @param {string} privSeed @param {(ReadonlyMap<string, U> | null)} opts @caps (!io !fs-ro !actors !dyn) @returns {R} */
function acr_http__acrHttpsServeOpts(port, handler, certDer, privSeed, opts) {
  const srv = ((0n === 1n) ? sym("server") : acr_http__httpsStartImpl(port, handler, certDer, privSeed, opts));
  return srv;
}

/** Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options. */
/** @template V, W, R @param {bigint} port @param {((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)} handler @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !dyn) @returns {R} */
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
  const h2 = (al_truthy(hasHost) ? h1 : cons(("Host: " + host + ":" + String(port) + "\r\n"), h1));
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
      : cons(("Content-Length: " + String(al_len(reqBody)) + "\r\n"), h3)
  );
  const parts = ((al_len(reqBody) > 0n) ? cons(reqBody, cons("\r\n", h4)) : cons("\r\n", h4));
  return bytesConcat(reverse(parts));
}

/**
 * Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
 * responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
 */
// local
/** @template V @param {bigint} fd @param {string} buf @param {string} method @param {bigint} timeoutMs @param {bigint} rem1xx @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http__readHttpResponseLoop(fd, buf, method, timeoutMs, rem1xx) {
  const hr = acr_http__readHeaderBlock(fd, buf, 65536n, timeoutMs, 0n);
  if ((!(al_eq(al_at(hr, 0n), sym("ok"))))) {
    return null;
  } else {
    const hdrBlock = al_at(hr, 1n);
    const rest0 = al_at(hr, 2n);
    const hblen = al_len(hdrBlock);
    const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
    const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
    const sl = acr_http__parseStatusLine(sline);
    if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
      return null;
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
          return null;
        } else {
          return acr_http__readHttpResponseLoop(fd, rest0, method, timeoutMs, al_wrap((rem1xx - 1n)));
        }
      } else if (al_truthy(noBody)) {
        return acr_http__hrec(new Map([
          [sym(":status"), status],
          [sym(":reason"), reason],
          [sym(":version"), version],
          [sym(":headers"), headers],
          [sym(":body"), ""]
        ]));
      } else if ((al_truthy(hasTe) && al_truthy(hasCl))) {
        return null;
      } else if (al_truthy(hasTe)) {
        if ((!(al_equal(acr_http__asciiLower(acr_http__trimOws(te)), "chunked")))) {
          return null;
        } else {
          const br = acr_http__readChunkedLoop(fd, rest0, 16777216n, timeoutMs, 0n, null);
          if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
            return null;
          } else {
            return acr_http__hrec(new Map([
              [sym(":status"), status],
              [sym(":reason"), reason],
              [sym(":version"), version],
              [sym(":headers"), headers],
              [sym(":body"), al_at(br, 1n)]
            ]));
          }
        }
      } else if (al_truthy(hasCl)) {
        const cl = acr_http__parseNonnegInt(headers.get("content-length"));
        if (((cl < 0n) || (cl > 16777216n))) {
          return null;
        } else {
          const br = acr_http__readExactBody(fd, rest0, cl, timeoutMs);
          if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
            return null;
          } else {
            return acr_http__hrec(new Map([
              [sym(":status"), status],
              [sym(":reason"), reason],
              [sym(":version"), version],
              [sym(":headers"), headers],
              [sym(":body"), al_at(br, 1n)]
            ]));
          }
        }
      } else {
        const br = (
          (al_len(rest0) > 0n)
            ? acr_http__readUntilEofLoop(fd, 16777216n, timeoutMs, al_len(rest0), [rest0])
            : acr_http__readUntilEofLoop(fd, 16777216n, timeoutMs, 0n, null)
        );
        if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
          return null;
        } else {
          return acr_http__hrec(new Map([
            [sym(":status"), status],
            [sym(":reason"), reason],
            [sym(":version"), version],
            [sym(":headers"), headers],
            [sym(":body"), al_at(br, 1n)]
          ]));
        }
      }
    }
  }
}

/** Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil. */
// local
/** @template V @param {bigint} fd @param {string} method @param {bigint} timeoutMs @caps !io @returns {(ReadonlyMap<string, V> | null)} */
function acr_http__readHttpResponse(fd, method, timeoutMs) {
  return acr_http__readHttpResponseLoop(fd, "", method, timeoutMs, 16n);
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

