// [Alien pure view (ts) | 21 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

export namespace acr_observer_http {
  // export: queryparamres, qpmissing, qpfound, qpduplicate, parse-nonneg-i64, parse-pos-i64, const-time-eq-p, origin-loopback-syntax-p, allowed-origin-p, host-header-ok-p, parse-unique-query-param, json-escape-str, json-str, html-escape-str, bytes-to-hex

  /** Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate). */
  export type QueryParamRes = { tag: "QpMissing" } | { tag: "QpFound"; val: string } | { tag: "QpDuplicate" };
  export function QpMissing(): QueryParamRes { return { tag: "QpMissing" }; }
  export function QpFound(val: string): QueryParamRes { return { tag: "QpFound", val }; }
  export function QpDuplicate(): QueryParamRes { return { tag: "QpDuplicate" }; }

  /** Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character. */
  // local
  function hexDigit(n: bigint): string {
    return bytesByte(((n < 10n) ? al_wrap((48n + n)) : al_wrap((87n + n))));
  }

  /** Escape a single byte according to RFC 8259 JSON string rules. */
  // local
  function jsonEscapeByte(b: bigint): string {
    if ((b === 34n)) {
      return "\\\"";
    } else if ((b === 92n)) {
      return "\\\\";
    } else if ((b === 8n)) {
      return "\\b";
    } else if ((b === 12n)) {
      return "\\f";
    } else if ((b === 10n)) {
      return "\\n";
    } else if ((b === 13n)) {
      return "\\r";
    } else if ((b === 9n)) {
      return "\\t";
    } else if ((b < 32n)) {
      return ("\\u00" + hexDigit((b >> 4n)) + hexDigit((b & 15n)));
    } else {
      return bytesByte(b);
    }
  }

  /** Tail-recursively escape bytes of s for RFC 8259 JSON string output. */
  // local
  function jsonEscapeLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      return jsonEscapeLoop(s, al_wrap((i + 1n)), n, cons(jsonEscapeByte(al_at(s, i)), acc));
    }
  }

  /** Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings. */
  export function jsonEscapeStr(s: string): string {
    return jsonEscapeLoop(s, 0n, al_len(s), null);
  }

  /** Wrap string s in double quotes with full RFC 8259 JSON escaping. */
  export function jsonStr(s: string): string {
    return ("\"" + jsonEscapeStr(s) + "\"");
  }

  /** Escape a single byte for safe HTML text and attribute rendering (XSS prevention). */
  // local
  function htmlEscapeByte(b: bigint): string {
    if ((b === 38n)) {
      return "&amp;";
    } else if ((b === 60n)) {
      return "&lt;";
    } else if ((b === 62n)) {
      return "&gt;";
    } else if ((b === 34n)) {
      return "&quot;";
    } else if ((b === 39n)) {
      return "&#39;";
    } else {
      return bytesByte(b);
    }
  }

  /** Tail-recursively escape bytes of s for HTML XSS safety. */
  // local
  function htmlEscapeLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      return htmlEscapeLoop(s, al_wrap((i + 1n)), n, cons(htmlEscapeByte(al_at(s, i)), acc));
    }
  }

  /** Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection. */
  export function htmlEscapeStr(s: string): string {
    return htmlEscapeLoop(s, 0n, al_len(s), null);
  }

  /** Encode raw binary bytes as a lowercase hexadecimal string. */
  // local
  function bytesToHexLoop(b: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const v = al_at(b, i);
      return bytesToHexLoop(b, al_wrap((i + 1n)), n, cons(hexDigit((v & 15n)), cons(hexDigit((v >> 4n)), acc)));
    }
  }

  /** Encode raw bytes as lowercase hexadecimal (two characters per byte, high nibble first). */
  export function bytesToHex(b: string): string {
    return bytesToHexLoop(b, 0n, al_len(b), null);
  }

  /** Constant-time byte comparison loop accumulating XOR differences across all bytes. */
  // local
  function constTimeEqLoop(a: string, b: string, i: bigint, n: bigint, diff: bigint): boolean {
    if ((i >= n)) {
      return al_bool((diff === 0n));
    } else {
      return constTimeEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs. */
  export function constTimeEqP(a: string, b: string): boolean {
    const na = al_len(a);
    const nb = al_len(b);
    if (((na <= 0n) || (!(na === nb)))) {
      return null;
    } else {
      return constTimeEqLoop(a, b, 0n, na, 0n);
    }
  }

  /**
   * Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
   * Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
   */
  // local
  function parseNonnegI64Loop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      return acc;
    } else {
      const c = al_at(s, i);
      if (((c < 48n) || (c > 57n))) {
        return -1n;
      } else {
        const d = al_wrap((c - 48n));
        if (((acc > 115292150460684697n) || ((acc === 115292150460684697n) && (d > 5n)))) {
          return -1n;
        } else {
          return parseNonnegI64Loop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
        }
      }
    }
  }

  /** Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow. */
  export function parseNonnegI64(s: string): bigint {
    if ((al_len(s) <= 0n)) {
      return -1n;
    } else {
      return parseNonnegI64Loop(s, 0n, al_len(s), 0n);
    }
  }

  /** Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow. */
  export function parsePosI64(s: string): bigint {
    const v = parseNonnegI64(s);
    if ((v <= 0n)) {
      return -1n;
    } else {
      return v;
    }
  }

  /** Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535. */
  export function originLoopbackSyntaxP(origin: string): boolean {
    const n = al_len(origin);
    if ((n === 0n)) {
      return true;
    } else {
      const portStr = (((n > 17n) && al_equal(al_sub(origin, 0n, 17n), "http://127.0.0.1:")) ? al_sub(origin, 17n, n) : (((n > 17n) && al_equal(al_sub(origin, 0n, 17n), "http://localhost:")) ? al_sub(origin, 17n, n) : (((n > 13n) && al_equal(al_sub(origin, 0n, 13n), "http://[::1]:")) ? al_sub(origin, 13n, n) : ((al_equal(origin, "http://127.0.0.1") ||
        al_equal(origin, "http://localhost") ||
        al_equal(origin, "http://[::1]")) ? "80" : ""))));
      const p = parsePosI64(portStr);
      return (al_bool((p >= 1n)) && al_bool((p <= 65535n)));
    }
  }

  /** Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin. */
  export function allowedOriginP(origin: string, httpPort: bigint): boolean {
    if ((al_len(origin) === 0n)) {
      return true;
    } else if (((httpPort <= 0n) || (httpPort > 65535n))) {
      return null;
    } else {
      const pstr = al_str(httpPort);
      return (
        al_equal(origin, ("http://127.0.0.1:" + pstr)) ||
        (
          al_equal(origin, ("http://localhost:" + pstr)) ||
          (
            al_equal(origin, ("http://[::1]:" + pstr)) ||
            (
              al_bool((httpPort === 80n)) &&
              (
                al_equal(origin, "http://127.0.0.1") ||
                (al_equal(origin, "http://localhost") || al_equal(origin, "http://[::1]"))
              )
            )
          )
        )
      );
    }
  }

  /**
   * Accept a non-empty loopback Host (127.0.0.1, localhost, [::1], optional port 1..65535) so a
   * DNS-rebinding page (Host: attacker.example) cannot read the dashboard, its kill token, or the JSON APIs.
   */
  // local
  function loopbackHostP(host0: string): boolean {
    const host = stringDowncase(host0);
    const n = al_len(host);
    const c = (al_truthy(stringEqAt(host, 0n, "127.0.0.1")) ? 9n : (al_truthy(stringEqAt(host, 0n, "localhost")) ? 9n : (al_truthy(stringEqAt(host, 0n, "[::1]")) ? 5n : -1n)));
    return (
      al_bool((c >= 0n)) &&
      (
        al_bool((n === c)) ||
        (
          al_bool((al_at(host, c) === 58n)) &&
          (
            al_bool((parsePosI64(al_sub(host, al_wrap((c + 1n)), n)) <= 65535n)) &&
            al_bool((parsePosI64(al_sub(host, al_wrap((c + 1n)), n)) > 0n))
          )
        )
      )
    );
  }

  /**
   * Accept an absent Host field (HTTP/1.0, already gated by the HTTP parser) or a loopback one, and refuse
   * an explicitly empty "Host:" value, which carries no authority the loopback check could vouch for.
   */
  export function hostHeaderOkP(present: boolean, host: string): boolean {
    return ((!al_truthy(present)) ? true : ((al_len(host) > 0n) ? loopbackHostP(host) : null));
  }

  /** Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences. */
  // local
  function findUniqueQueryParamLoop(q: string, pos: bigint, qlen: bigint, key: string, klen: bigint, prefix: string, plen: bigint, found: boolean, val: string): QueryParamRes {
    if ((pos >= qlen)) {
      if (al_truthy(found)) {
        return QpFound(val);
      } else {
        return QpMissing();
      }
    } else {
      const amp = stringFind(q, "&", pos);
      const segEnd = ((amp >= 0n) ? amp : qlen);
      const segLen = al_wrap((segEnd - pos));
      const nextPos = ((amp >= 0n) ? al_wrap((amp + 1n)) : qlen);
      const isKv = (al_bool((segLen >= plen)) && al_equal(al_sub(q, pos, al_wrap((pos + plen))), prefix));
      const isBare = (al_bool((segLen === klen)) && al_equal(al_sub(q, pos, segEnd), key));
      if ((al_truthy(isKv) || al_truthy(isBare))) {
        if (al_truthy(found)) {
          return QpDuplicate();
        } else {
          return findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, true, (al_truthy(isKv) ? al_sub(q, al_wrap((pos + plen)), segEnd) : ""));
        }
      } else {
        return findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, found, val);
      }
    }
  }

  /** Extract a unique query parameter value for key, returning QpDuplicate if repeated. */
  export function parseUniqueQueryParam(q: string, key: string): QueryParamRes {
    const prefix = (key + "=");
    return findUniqueQueryParamLoop(q, 0n, al_len(q), key, al_len(key), prefix, al_len(prefix), null, "");
  }

}

