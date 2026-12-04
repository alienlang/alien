// [Alien pure view (ts) | 91 fns, 0 structs | 30 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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

export namespace acr_http {
  // export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-router, acr-http-request, acr-http-get, acr-http-post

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

  /** Returns t if lowercase needle appears inside haystack (case-insensitive). */
  // local
  function strContainsCi(haystack: string, needleLower: string): boolean {
    return al_bool((stringFind(asciiLower(haystack), needleLower, 0n) >= 0n));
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
        return ("HTTP/1.1 " + String(code) + " " + statusReason(code) + "\r\n");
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
   * whitespace before the colon), or a control byte in a value; lenient mode (client responses)
   * skips lines without a colon and trims whitespace around names.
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
              return parseHeadersLoop(raw, nextPos, n, acc, mapPut(dups, k, cons(v, (dups.has(k) ? dups.get(k) : null))), al_wrap((ndups + 1n)), strict);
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
   * Parses an HTTP/1.1 request line from raw[0..n) into #('ok method path query version) or
   * #('err detail "" "" ""), requiring a token method, a target without SP or control bytes, and HTTP/1.x.
   */
  // local
  function parseRequestLineRange(raw: string, n: bigint): ReqLine {
    const sp1 = bytesFindByte(raw, 0n, 32n);
    if (((sp1 <= 0n) || (sp1 >= n))) {
      return [sym("err"), "bad request line", "", "", ""];
    } else {
      const sp2 = bytesFindByte(raw, al_wrap((sp1 + 1n)), 32n);
      if (((sp2 <= al_wrap((sp1 + 1n))) || (al_wrap((sp2 + 1n)) >= n))) {
        return [sym("err"), "bad request line", "", "", ""];
      } else {
        const tlo = al_wrap((sp1 + 1n));
        if ((!(al_truthy(tokenRangeP(raw, 0n, sp1)) &&
          al_truthy(atomLoop(raw, tlo, sp2)) &&
          al_truthy(http1VersionRangeP(raw, al_wrap((sp2 + 1n)), n))))) {
          return [sym("err"), "bad request line", "", "", ""];
        } else {
          const method = internMethod(raw, 0n, sp1);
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

  /**
   * Reads bytes from fd until "\r\n\r\n" is found (bounded by max-bytes), returning
   * #('ok header-block rest-buf) or #(err-tag detail "").
   */
  // local
  /** @caps !io */
  function readHeaderBlock(fd: bigint, buf: string, maxBytes: bigint, timeoutMs: bigint, scanFrom: bigint): RdRes {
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
        return readHeaderBlock(fd, chunk, maxBytes, timeoutMs, 0n);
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
          return readHeaderBlock(fd, nextBuf, maxBytes, timeoutMs, nextScan);
        }
      }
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
      return formatCookiesLoop(ks, tail(cookies), cons((ks + ": " + sanitizeHdrStr(String(head(cookies))) + "\r\n"), acc));
    } else {
      return acc;
    }
  }

  /**
   * Serializes a headers map into reversed "Name: Value\r\n" chunks, one line per cookie for a Set-Cookie list,
   * and returns #(chunks has-cl has-conn has-te has-host). drop-cl / drop-te omit Content-Length /
   * Transfer-Encoding fields (names compared OWS-trimmed) of a message whose framing the caller writes itself.
   */
  // local
  function formatHeadersTracked<K, U>(hdrs: ReadonlyMap<K, U>, keys: readonly K[], acc: readonly string[], hasCl: boolean, hasConn: boolean, hasTe: boolean, hasHost: boolean, dropCl: boolean, dropTe: boolean): HdrState {
    if ((keys === null)) {
      return [acc, hasCl, hasConn, hasTe, hasHost];
    } else {
      const k0 = head(keys);
      const ks = sanitizeHdrStr(String(k0));
      const v = ((0n === 1n) ? sym("v") : hdrs.get(k0));
      const klen = al_len(ks);
      const kt = trimOws(ks);
      const ktlen = al_len(kt);
      if (((al_truthy(dropCl) && (ktlen === 14n) && al_truthy(eqCiSliceP(kt, 0n, 14n, "content-length"))) ||
        (al_truthy(dropTe) &&
          (ktlen === 17n) &&
          al_truthy(eqCiSliceP(kt, 0n, 17n, "transfer-encoding"))))) {
        return formatHeadersTracked(hdrs, tail(keys), acc, hasCl, hasConn, hasTe, hasHost, dropCl, dropTe);
      } else {
        const lines = (
          ((klen === 10n) &&
            al_truthy(eqCiSliceP(ks, 0n, 10n, "set-cookie")) &&
            ((v === null) || pairp(v)))
            ? formatCookiesLoop(ks, v, acc)
            : cons((ks + ": " + sanitizeHdrStr(String(v)) + "\r\n"), acc)
        );
        return formatHeadersTracked(hdrs, tail(keys), lines, (al_truthy(hasCl) ? hasCl : ((klen === 14n) ? eqCiSliceP(ks, 0n, 14n, "content-length") : null)), (al_truthy(hasConn) ? hasConn : ((klen === 10n) ? eqCiSliceP(ks, 0n, 10n, "connection") : null)), (
          al_truthy(hasTe)
            ? hasTe
            : ((klen === 17n) ? eqCiSliceP(ks, 0n, 17n, "transfer-encoding") : null)
        ), (al_truthy(hasHost) ? hasHost : ((klen === 4n) ? eqCiSliceP(ks, 0n, 4n, "host") : null)), dropCl, dropTe);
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
      const ks = sanitizeHdrStr(String(k0));
      if (((al_len(ks) === 10n) &&
        al_truthy(eqCiSliceP(ks, 0n, 10n, "connection")) &&
        al_truthy(headerHasTokenCiP(sanitizeHdrStr(String(hdrs.get(k0))), "close")))) {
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
    if ((resp.has(sym(":headers")) && mapp(resp.get(sym(":headers"))))) {
      return headersClosesConnP(resp.get(sym(":headers")));
    } else {
      return null;
    }
  }

  /**
   * Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. For HEAD
   * requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
   * carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
   * response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
   */
  // local
  /** @caps !io */
  function writeHttpResponse<V>(fd: bigint, resp0: ReadonlyMap<string, V>, keepAlive: boolean, timeoutMs: bigint, headP: boolean): boolean {
    const resp = ((0n === 1n) ? sym("resp") : resp0);
    const status = (resp.has(sym(":status")) ? resp.get(sym(":status")) : 200n);
    const hdrs = (
      (resp.has(sym(":headers")) && mapp(resp.get(sym(":headers"))))
        ? resp.get(sym(":headers"))
        : new Map()
    );
    const body0 = ((resp.has(sym(":body")) && stringp(resp.get(sym(":body")))) ? resp.get(sym(":body")) : "");
    const noBody = statusNoBodyP(status);
    const body = ((al_truthy(headP) || al_truthy(noBody)) ? "" : body0);
    const clLine = (al_truthy(noBody) ? "" : ("content-length: " + String(al_len(body0)) + "\r\n"));
    const statusLine = formatStatusLine(status);
    const hlen = al_len(hdrs);
    const connHdr = (al_truthy(keepAlive) ? "connection: keep-alive\r\n\r\n" : "connection: close\r\n\r\n");
    const wire = ((hlen === 0n) ? (statusLine + clLine + connHdr + body) : (((hlen === 1n) && hdrs.has("content-type")) ? (statusLine + "content-type: " + sanitizeHdrStr(String(hdrs.get("content-type"))) + "\r\n" + clLine + connHdr + body) : (() => {
      const keepCl = (
        al_truthy(headP)
          ? headP
          : (numberp(status) && (al_bool((!f64p(status))) && al_bool((status === 304n))))
      );
      const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [statusLine], null, null, null, null, al_bool((!al_truthy(keepCl))), true);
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
    })()));
    const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
    return (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
  }

  /**
   * Starts a chunked HTTP/1.1 or SSE response stream on req (or raw socket fd), writing headers immediately
   * (handler Content-Length / Transfer-Encoding are replaced by chunked framing; a 1xx status never keeps the
   * connection alive). Returns a stream handle map to pass to acr-http-stream-chunk and acr-http-stream-end.
   */
  /** @caps !io */
  export function acrHttpStreamStart<A, K, U, V>(reqOrFd: A, status: bigint, headers: ReadonlyMap<K, U> | null): ReadonlyMap<string, V> {
    const rq = ((0n === 1n) ? sym("req") : reqOrFd);
    const isReq = mapp(rq);
    const fd = (al_truthy(isReq) ? rq.get(sym(":fd")) : rq);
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
    const kaEff = (al_truthy(ka) ? al_bool((!al_truthy(headersClosesConnP(hdrs)))) : null);
    const statusLine = formatStatusLine(status);
    const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [statusLine], null, null, null, null, true, true);
    const h1 = al_at(ft, 0n);
    const hasConn = al_at(ft, 2n);
    const h2 = cons("transfer-encoding: chunked\r\n", h1);
    const h3 = (
      al_truthy(hasConn)
        ? h2
        : cons((al_truthy(kaEff) ? "connection: keep-alive\r\n" : "connection: close\r\n"), h2)
    );
    const wire = bytesConcat(reverse(cons("\r\n", h3)));
    const nw = net.acrTcpWriteOpt(fd, wire, tmo);
    const ok = (al_bool((!(nw === null))) && al_bool((nw === al_len(wire))));
    return hrec(new Map([
      [sym(":fd"), fd],
      [sym(":keep-alive"), kaEff],
      [sym(":timeout-ms"), tmo],
      [sym(":ok"), ok]
    ]));
  }

  /** Writes one HTTP/1.1 chunked transfer-encoding frame to stream handle st, returning t on success or nil on error. */
  /** @caps !io */
  export function acrHttpStreamChunk<V>(st0: ReadonlyMap<string, V>, data: string): boolean {
    const st = ((0n === 1n) ? sym("stream") : st0);
    if ((!al_truthy(st.get(sym(":ok"))))) {
      return null;
    } else {
      const n = al_len(data);
      if ((n === 0n)) {
        return true;
      } else {
        const fd = st.get(sym(":fd"));
        const tmo = st.get(sym(":timeout-ms"));
        const frame = (intToHex(n) + "\r\n" + data + "\r\n");
        const nw = net.acrTcpWriteOpt(fd, frame, tmo);
        return (al_bool((!(nw === null))) && al_bool((nw === al_len(frame))));
      }
    }
  }

  /**
   * Finalizes a chunked HTTP/1.1 stream by writing the terminating "0\r\n\r\n" chunk.
   * Returns a streamed completion marker map so handlers can return it directly.
   */
  /** @caps !io */
  export function acrHttpStreamEnd<U, V>(st0: ReadonlyMap<string, U>): ReadonlyMap<string, V> {
    const st = ((0n === 1n) ? sym("stream") : st0);
    if ((!al_truthy(st.get(sym(":ok"))))) {
      return hrec(new Map([[sym(":streamed"), true], [sym(":keep-alive"), null], [sym(":ok"), null]]));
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

  /** Checks whether route method matches request method ("*" matches any method). */
  // local
  function routeMethodOkP(routeMethod: string, reqMethod: string): boolean {
    return (al_equal(routeMethod, "*") || al_equal(routeMethod, reqMethod));
  }

  /**
   * Dispatches req against routes list: supports (list 'prefix method prefix handler)
   * and (list method pattern handler) where trailing "*" denotes a prefix route.
   */
  // local
  /** @caps (!io !actors !dyn) */
  function routerDispatchLoop<R, V, W>(routes: readonly R[], req: ReadonlyMap<string, V>, method: string, path: string): ReadonlyMap<string, W> {
    if ((routes === null)) {
      return acrHttpText(404n, "Not Found");
    } else {
      const r0 = ((0n === 1n) ? sym("route") : head(routes));
      if ((pairp(r0) && al_eq(head(r0), sym("prefix")))) {
        const rm = nth(1n, r0);
        const rp = nth(2n, r0);
        const rfn = nth(3n, r0);
        if ((al_truthy(routeMethodOkP(rm, method)) && al_truthy(startsWithP(path, rp)))) {
          return rfn(req);
        } else {
          return routerDispatchLoop(tail(routes), req, method, path);
        }
      } else if (pairp(r0)) {
        const rm = nth(0n, r0);
        const rp = nth(1n, r0);
        const rfn = nth(2n, r0);
        const rplen = al_len(rp);
        const matched = ((!(al_truthy(routeMethodOkP(rm, method)))) ? null : (((rplen > 0n) && (al_at(rp, al_wrap((rplen - 1n))) === 42n)) ? startsWithP(path, al_sub(rp, 0n, al_wrap((rplen - 1n)))) : al_equal(path, rp)));
        if (al_truthy(matched)) {
          return rfn(req);
        } else {
          return routerDispatchLoop(tail(routes), req, method, path);
        }
      } else {
        return routerDispatchLoop(tail(routes), req, method, path);
      }
    }
  }

  /** Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback. */
  /** @caps (!io !actors !dyn) */
  export function acrHttpRouter<R, V, W>(routes: readonly R[]): ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>) {
    return ((req: ReadonlyMap<string, V>): ReadonlyMap<string, W> => {
      const rq = ((0n === 1n) ? sym("req") : req);
      return routerDispatchLoop(routes, req, rq.get(sym(":method")), rq.get(sym(":path")));
    });
  }

  /**
   * Parses one complete HTTP/1.1 request from fd + leftover buf, returning #('ok "" req next-buf)
   * or #(err-tag detail nil ""). The request head is validated strictly (CRLF-only framing, no NUL,
   * token field names, no obs-fold) before any framing decision is taken from its fields.
   */
  // local
  /** @caps !io */
  function readHttpRequest<V>(fd: bigint, buf: string, cfg: ReadonlyMap<string, bigint>): [string, string, ReadonlyMap<string, V> | null, string] {
    const maxHdr = cfg.get(sym(":max-header-bytes"));
    const maxBody = cfg.get(sym(":max-body-bytes"));
    const rdTmo = cfg.get(sym(":read-timeout-ms"));
    const wrTmo = cfg.get(sym(":write-timeout-ms"));
    const hr = readHeaderBlock(fd, buf, maxHdr, rdTmo, 0n);
    if ((!(al_eq(al_at(hr, 0n), sym("ok"))))) {
      return [al_at(hr, 0n), al_at(hr, 1n), null, ""];
    } else {
      const hdrBlock = al_at(hr, 1n);
      const rest0 = al_at(hr, 2n);
      const hblen = al_len(hdrBlock);
      const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
      const rlineEnd = ((firstCrlf >= 0n) ? firstCrlf : hblen);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
      const rl = (
        al_truthy(headFramingOkP(hdrBlock))
          ? parseRequestLineRange(hdrBlock, rlineEnd)
          : [sym("err"), "invalid header framing", "", "", ""]
      );
      const headers = (
        al_eq(al_at(rl, 0n), sym("ok"))
          ? parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, true)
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
        const ka = shouldKeepAliveP(version, headers);
        const hasTe = al_bool(headers.has("transfer-encoding"));
        const te = (al_truthy(hasTe) ? headers.get("transfer-encoding") : "");
        const hasCl = al_bool(headers.has("content-length"));
        if ((al_truthy(hasTe) && al_truthy(hasCl))) {
          return [sym("bad-request"), "conflicting transfer-encoding and content-length", null, ""];
        } else if (al_truthy(hasTe)) {
          if ((!(al_equal(asciiLower(trimOws(te)), "chunked")))) {
            return [sym("bad-request"), "unsupported transfer-encoding", null, ""];
          } else {
            const br = readChunkedLoop(fd, rest0, maxBody, rdTmo, 0n, null);
            if (al_eq(al_at(br, 0n), sym("body-too-large"))) {
              return [sym("body-too-large"), al_at(br, 1n), null, ""];
            } else if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
              return [sym("bad-request"), al_at(br, 1n), null, ""];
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
          const cl = parseNonnegInt(headers.get("content-length"));
          if ((cl < 0n)) {
            return [sym("bad-request"), "invalid content-length", null, ""];
          } else if ((cl > maxBody)) {
            return [sym("body-too-large"), "body too large", null, ""];
          } else {
            const br = readExactBody(fd, rest0, cl, rdTmo);
            if ((!(al_eq(al_at(br, 0n), sym("ok"))))) {
              return [sym("bad-request"), al_at(br, 1n), null, ""];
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
            hrec(new Map([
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
  /** @caps (!io !actors !dyn) */
  function connServeLoop<V, W>(fd: bigint, buf: string, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, remReqs: bigint): string {
    if ((remReqs <= 0n)) {
      return sym("max-requests");
    } else {
      const rr = readHttpRequest(fd, buf, cfg);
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
        const ka = (al_truthy(req1.get(sym(":keep-alive"))) ? al_bool((remReqs > 1n)) : null);
        const req = (al_eq(req1.get(sym(":keep-alive")), ka) ? req1 : mapPut(req1, sym(":keep-alive"), ka));
        const wrTmo = cfg.get(sym(":write-timeout-ms"));
        const headP = al_equal(req.get(sym(":method")), "HEAD");
        const resp = ((0n === 1n) ? sym("resp") : handler(req));
        if ((mapp(resp) && al_truthy(resp.get(sym(":streamed"))))) {
          if ((al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))))) {
            return connServeLoop(fd, nextBuf, handler, cfg, al_wrap((remReqs - 1n)));
          } else {
            return sym("stream-done");
          }
        } else if (mapp(resp)) {
          const ka2 = (
            al_truthy(ka)
              ? (
                al_bool((!al_truthy(statusInterimP(resp.get(sym(":status")))))) &&
                al_bool((!al_truthy(respClosesConnP(resp))))
              )
              : null
          );
          const wok = writeHttpResponse(fd, resp, ka2, wrTmo, headP);
          if ((al_truthy(wok) && al_truthy(ka2))) {
            return connServeLoop(fd, nextBuf, handler, cfg, al_wrap((remReqs - 1n)));
          } else {
            return sym("done");
          }
        } else {
          writeHttpResponse(fd, acrHttpText(500n, "Invalid Handler Response"), null, wrTmo, null);
          return sym("bad-resp");
        }
      }
    }
  }

  /** Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting. */
  // local
  /** @caps (!io !actors !dyn) */
  function connActor<V, W>(fd: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaper: Pid): string {
    connServeLoop(fd, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")));
    net.acrTcpClose(fd);
    send(reaper, [sym("closed"), self()]);
    return sym("ok");
  }

  /**
   * Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
   * and immediately closes any client fd whose connection actor crashed before normal cleanup.
   */
  // local
  /** @caps (!io !actors !dyn) */
  function connReaperLoop<V, W>(handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), cfg: ReadonlyMap<string, bigint>, reaperSelf: Pid, active: ReadonlyMap<Pid, bigint>): string {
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
    } else if ((pairp(msg) && al_eq(head(msg), sym("stop")))) {
      send(nth(1n, msg), [sym("reaper-stopped"), reaperSelf]);
      return sym("stopped");
    } else {
      return connReaperLoop(handler, cfg, reaperSelf, active);
    }
  }

  /** Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. */
  // local
  /** @caps (!io !actors) */
  function acceptLoopActor(lfd: bigint, reaper: Pid, pollMs: bigint): string {
    const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
    if ((!(cfd === null))) {
      send(reaper, cfd);
    }
    return acceptLoopActor(lfd, reaper, pollMs);
  }

  /** Binds, supervises and wires the server actors for acr-http-start, returning the handle map or nil. */
  // local
  /** @caps (!io !actors !dyn) */
  function httpStartImpl<U, V, W, X>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), opts: ReadonlyMap<string, U> | null): ReadonlyMap<string, X> | null {
    const lp = net.acrTcpListenOpt(port);
    if ((lp === null)) {
      return null;
    } else {
      const lfd = head(lp);
      const boundPort = tail(lp);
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
      const specs = [[sym("http-listener"), acceptLoopActor, [lfd, reaper, pollMs]]];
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
      return hrec(new Map([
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
  /** @caps (!io !actors !dyn) */
  export function acrHttpStart<U, V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>), opts: ReadonlyMap<string, U> | null): R {
    const srv = ((0n === 1n) ? sym("server") : httpStartImpl(port, handler, opts));
    return srv;
  }

  /** Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map. */
  /** @caps (!io !actors !dyn) */
  export function acrHttpListen<V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)): R {
    return acrHttpStart(port, handler, new Map());
  }

  /** Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options. */
  /** @caps (!io !actors !dyn) */
  export function acrHttpServe<V, W, R>(port: bigint, handler: ((a0: ReadonlyMap<string, V>) => ReadonlyMap<string, W>)): R {
    return acrHttpStart(port, handler, new Map());
  }

  /** Returns the bound TCP port number of a running HTTP server handle. */
  export function acrHttpPort<V>(handle: ReadonlyMap<string, V>): bigint {
    const h = ((0n === 1n) ? sym("handle") : handle);
    return h.get(sym(":port"));
  }

  /** Cleanly stops a running HTTP server: shuts down supervisor, closes listener socket, and stops reaper. */
  /** @caps (!io !actors) */
  export function acrHttpStop<V>(handle0: ReadonlyMap<string, V>): boolean {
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
   * Reads a final response body from buf then fd: none for HEAD/101/204/304, else chunked, Content-Length,
   * or until EOF. Returns #(ok body rest) or #(err msg "").
   */
  // local
  /** @caps !io */
  function readResponseBody(fd: bigint, method: string, status: bigint, headers: ReadonlyMap<string, string>, buf: string, timeoutMs: bigint): [string, string, string] {
    const te = (headers.has("transfer-encoding") ? headers.get("transfer-encoding") : "");
    if ((al_equal(method, "HEAD") || (status === 101n) || (status === 204n) || (status === 304n))) {
      return [sym("ok"), "", buf];
    } else if (((al_len(te) > 0n) && al_truthy(strContainsCi(te, "chunked")))) {
      return readChunkedLoop(fd, buf, 16777216n, timeoutMs, 0n, null);
    } else if (headers.has("content-length")) {
      const cl = parseNonnegInt(headers.get("content-length"));
      if (((cl < 0n) || (cl > 16777216n))) {
        return [sym("err"), "invalid content-length", ""];
      } else {
        return readExactBody(fd, buf, cl, timeoutMs);
      }
    } else if ((al_len(buf) > 0n)) {
      return readUntilEofLoop(fd, 16777216n, timeoutMs, al_len(buf), [buf]);
    } else {
      return readUntilEofLoop(fd, 16777216n, timeoutMs, 0n, null);
    }
  }

  /**
   * Reads the final HTTP/1.1 response from buf then fd, skipping up to remaining 1xx interim responses (100,
   * 103, ...) and keeping the bytes after each; 101 is final with no body. Returns the response map or nil.
   */
  // local
  /** @caps !io */
  function readHttpResponse<V>(fd: bigint, method: string, timeoutMs: bigint, buf: string, remaining: bigint): ReadonlyMap<string, V> | null {
    const hr = readHeaderBlock(fd, buf, 65536n, timeoutMs, 0n);
    if ((!(al_eq(al_at(hr, 0n), sym("ok"))))) {
      return null;
    } else {
      const hdrBlock = al_at(hr, 1n);
      const rest0 = al_at(hr, 2n);
      const hblen = al_len(hdrBlock);
      const firstCrlf = stringFind(hdrBlock, "\r\n", 0n);
      const sline = ((firstCrlf >= 0n) ? al_sub(hdrBlock, 0n, firstCrlf) : hdrBlock);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : hblen);
      const sl = parseStatusLine(sline);
      if ((!(al_eq(al_at(sl, 0n), sym("ok"))))) {
        return null;
      } else if (((al_at(sl, 2n) < 200n) && (!(al_at(sl, 2n) === 101n)))) {
        if ((remaining > 0n)) {
          return readHttpResponse(fd, method, timeoutMs, rest0, al_wrap((remaining - 1n)));
        } else {
          return null;
        }
      } else {
        const status = al_at(sl, 2n);
        const headers0 = parseHeadersLoop(hdrBlock, hdrStart, hblen, new Map(), new Map(), 0n, null);
        const headers = ((headers0 === null) ? new Map() : headers0);
        const br = readResponseBody(fd, method, status, headers, rest0, timeoutMs);
        if (al_eq(al_at(br, 0n), sym("ok"))) {
          return hrec(new Map([
            [sym(":status"), status],
            [sym(":reason"), al_at(sl, 3n)],
            [sym(":version"), al_at(sl, 1n)],
            [sym(":headers"), headers],
            [sym(":body"), al_at(br, 1n)]
          ]));
        } else {
          return null;
        }
      }
    }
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
      const hdrs = (mapp(headers) ? headers : new Map());
      const reqBody = (stringp(body) ? body : "");
      const reqLine = (method + " " + reqPath + " HTTP/1.1\r\n");
      const ft = formatHeadersTracked(hdrs, mapKeys(hdrs), [reqLine], null, null, null, null, true, null);
      const h1 = al_at(ft, 0n);
      const hasCl = al_at(ft, 1n);
      const hasConn = al_at(ft, 2n);
      const hasTe = al_at(ft, 3n);
      const hasHost = al_at(ft, 4n);
      const h2 = (al_truthy(hasHost) ? h1 : cons(("Host: " + host + ":" + String(port) + "\r\n"), h1));
      const h3 = (al_truthy(hasConn) ? h2 : cons("Connection: close\r\n", h2));
      const h4 = (
        (al_truthy(hasCl) ||
          al_truthy(hasTe) ||
          ((al_len(reqBody) === 0n) && (al_equal(method, "GET") || al_equal(method, "HEAD"))))
          ? h3
          : cons(("Content-Length: " + String(al_len(reqBody)) + "\r\n"), h3)
      );
      const parts = ((al_len(reqBody) > 0n) ? cons(reqBody, cons("\r\n", h4)) : cons("\r\n", h4));
      const wire = bytesConcat(reverse(parts));
      const nw = net.acrTcpWriteOpt(fd, wire, timeoutMs);
      if (((nw === null) || (!(nw === al_len(wire))))) {
        net.acrTcpClose(fd);
        return null;
      } else {
        const resp = readHttpResponse(fd, method, timeoutMs, "", 16n);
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

}

