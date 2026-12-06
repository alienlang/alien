// [Alien pure view (ts) | 124 fns, 10 structs | 28 effectful]
// effects: spawn=6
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

import * as q from "./acr_quic";

export namespace acr_h3 {
  // export: h3frame, h3data, h3headers, h3settings, h3goaway, h3cancelpush, h3maxpushid, h3unknown, h3request, h3response, h3server, h3client, make-h3request, h3request-method, h3request-path, h3request-authority, h3request-headers, h3request-body, make-h3response, h3response-status, h3response-headers, h3response-body, h3client-conn, qpack-static-count, qpack-static-entry, qpack-encode-int, qpack-decode-int, qpack-encode-field-section, qpack-decode-field-section, h3-encode-frame, h3-encode-frames, h3-decode-frames, h3-header-get, h3-parse-request, h3-parse-response, h3-control-check, h3-control-check-client, h3-request-frame-check, h3-uni-check, acr-h3-start, acr-h3-start-opts, acr-h3-port, acr-h3-stop, acr-h3-connect, acr-h3-request, acr-h3-goaway, acr-h3-client-polling, acr-h3-close

  /** Emit the continuation bytes of a prefix integer, 7 bits at a time. */
  // local
  function qintTail(v: bigint, acc: readonly string[]): string {
    if ((v < 128n)) {
      return bytesConcat(reverse(cons(bytesByte(v), acc)));
    } else {
      return qintTail((v >> 7n), cons(bytesByte((128n | (v & 127n))), acc));
    }
  }

  /** Encode v with an n-bit prefix; flags supplies the bits above the prefix in the first byte. */
  export function qpackEncodeInt(flags: bigint, n: bigint, v: bigint): string {
    const maxp = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
    if ((v < maxp)) {
      return bytesByte((flags | v));
    } else {
      return (bytesByte((flags | maxp)) + qintTail(al_wrap((v - maxp)), null));
    }
  }

  /** Largest prefix integer accepted (2^53 - 1), far below the fixnum range so sums never wrap. */
  // local
  function qintMax(): bigint {
    return 9007199254740991n;
  }

  /**
   * Fold continuation bytes, rejecting a shift beyond 49 bits and any value above qint-max, so a
   * hostile encoding can never wrap into a negative index or length.
   */
  // local
  function qintLoop(s: string, off: bigint, acc: bigint, shift: bigint): [bigint, bigint] | null {
    if (((off >= al_len(s)) || (shift > 49n))) {
      return null;
    } else if ((al_at(s, off) < 128n)) {
      const v = al_wrap((acc + al_wrap((al_at(s, off) << (shift & 63n)))));
      if (((v < 0n) || (v > qintMax()))) {
        return null;
      } else {
        return cons(v, al_wrap((off + 1n)));
      }
    } else {
      return qintLoop(s, al_wrap((off + 1n)), al_wrap((acc + al_wrap(((al_at(s, off) & 127n) << (shift & 63n))))), al_wrap((shift + 7n)));
    }
  }

  /** Decode an n-bit prefix integer at off as (value . next-offset), or nil when truncated/oversized. */
  export function qpackDecodeInt(s: string, off: bigint, n: bigint): [bigint, bigint] | null {
    if (((off < 0n) || (off >= al_len(s)) || (n < 1n) || (n > 8n))) {
      return null;
    } else {
      const maxp = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
      const v = (al_at(s, off) & maxp);
      if ((v < maxp)) {
        return cons(v, al_wrap((off + 1n)));
      } else {
        return qintLoop(s, al_wrap((off + 1n)), maxp, 0n);
      }
    }
  }

  /** Encode a raw (non-Huffman) string literal with an n-bit length prefix under flags. */
  // local
  function qstr(flags: bigint, n: bigint, s: string): string {
    return (qpackEncodeInt(flags, n, al_len(s)) + s);
  }

  /** Decode a string literal whose H bit is bit n of the first byte; Huffman strings are rejected. */
  // local
  function qstrDec(s: string, off: bigint, n: bigint): [string, bigint] | null {
    if (((off >= al_len(s)) ||
      ((al_at(s, off) & al_wrap((1n << (n & 63n)))) === al_wrap((1n << (n & 63n)))))) {
      return null;
    } else {
      const r = qpackDecodeInt(s, off, n);
      if (((r === null) || (head(r) < 0n) || (al_wrap((tail(r) + head(r))) > al_len(s)))) {
        return null;
      } else {
        return cons(al_sub(s, tail(r), al_wrap((tail(r) + head(r)))), al_wrap((tail(r) + head(r))));
      }
    }
  }

  /** Static table names, indexed 0..98. */
  // local
  function stNames(): readonly string[] {
    return [
      ":authority",
      ":path",
      "age",
      "content-disposition",
      "content-length",
      "cookie",
      "date",
      "etag",
      "if-modified-since",
      "if-none-match",
      "last-modified",
      "link",
      "location",
      "referer",
      "set-cookie",
      ":method",
      ":method",
      ":method",
      ":method",
      ":method",
      ":method",
      ":method",
      ":scheme",
      ":scheme",
      ":status",
      ":status",
      ":status",
      ":status",
      ":status",
      "accept",
      "accept",
      "accept-encoding",
      "accept-ranges",
      "access-control-allow-headers",
      "access-control-allow-headers",
      "access-control-allow-origin",
      "cache-control",
      "cache-control",
      "cache-control",
      "cache-control",
      "cache-control",
      "cache-control",
      "content-encoding",
      "content-encoding",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "content-type",
      "range",
      "strict-transport-security",
      "strict-transport-security",
      "strict-transport-security",
      "vary",
      "vary",
      "x-content-type-options",
      "x-xss-protection",
      ":status",
      ":status",
      ":status",
      ":status",
      ":status",
      ":status",
      ":status",
      ":status",
      ":status",
      "accept-language",
      "access-control-allow-credentials",
      "access-control-allow-credentials",
      "access-control-allow-headers",
      "access-control-allow-methods",
      "access-control-allow-methods",
      "access-control-allow-methods",
      "access-control-expose-headers",
      "access-control-request-headers",
      "access-control-request-method",
      "access-control-request-method",
      "alt-svc",
      "authorization",
      "content-security-policy",
      "early-data",
      "expect-ct",
      "forwarded",
      "if-range",
      "origin",
      "purpose",
      "server",
      "timing-allow-origin",
      "upgrade-insecure-requests",
      "user-agent",
      "x-forwarded-for",
      "x-frame-options",
      "x-frame-options"
    ];
  }

  /** Static table values, indexed 0..98. */
  // local
  function stValues(): readonly string[] {
    return [
      "",
      "/",
      "0",
      "",
      "0",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "CONNECT",
      "DELETE",
      "GET",
      "HEAD",
      "OPTIONS",
      "POST",
      "PUT",
      "http",
      "https",
      "103",
      "200",
      "304",
      "404",
      "503",
      "*/*",
      "application/dns-message",
      "gzip, deflate, br",
      "bytes",
      "cache-control",
      "content-type",
      "*",
      "max-age=0",
      "max-age=2592000",
      "max-age=604800",
      "no-cache",
      "no-store",
      "public, max-age=31536000",
      "br",
      "gzip",
      "application/dns-message",
      "application/javascript",
      "application/json",
      "application/x-www-form-urlencoded",
      "image/gif",
      "image/jpeg",
      "image/png",
      "text/css",
      "text/html; charset=utf-8",
      "text/plain",
      "text/plain;charset=utf-8",
      "bytes=0-",
      "max-age=31536000",
      "max-age=31536000; includesubdomains",
      "max-age=31536000; includesubdomains; preload",
      "accept-encoding",
      "origin",
      "nosniff",
      "1; mode=block",
      "100",
      "204",
      "206",
      "302",
      "400",
      "403",
      "421",
      "425",
      "500",
      "",
      "FALSE",
      "TRUE",
      "*",
      "get",
      "get, post, options",
      "options",
      "content-length",
      "content-type",
      "get",
      "post",
      "clear",
      "",
      "script-src 'none'; object-src 'none'; base-uri 'none'",
      "1",
      "",
      "",
      "",
      "",
      "prefetch",
      "",
      "*",
      "1",
      "",
      "",
      "deny",
      "sameorigin"
    ];
  }

  /** Number of static table entries. */
  export function qpackStaticCount(): bigint {
    return 99n;
  }

  /** Static table entry i as (name . value); i must be 0..98. */
  export function qpackStaticEntry(i: bigint): [string, string] {
    return cons(al_at(stNames(), i), al_at(stValues(), i));
  }

  /** Index of the first entry matching name (and value when want-value), or -1. */
  // local
  function stFind(ns: readonly string[], vs: readonly string[], name: string, value: string, wantValue: boolean, i: bigint): bigint {
    if ((i >= 99n)) {
      return -1n;
    } else if ((al_equal(al_at(ns, i), name) && ((!al_truthy(wantValue)) || al_equal(al_at(vs, i), value)))) {
      return i;
    } else {
      return stFind(ns, vs, name, value, wantValue, al_wrap((i + 1n)));
    }
  }

  /** Fast-path static QPACK encoding for the common HTTP/3 pseudo-headers, returning "" on miss. */
  // local
  function encFieldFast(name: string, value: string): string {
    if ((al_equal(name, ":method") && al_equal(value, "GET"))) {
      return bytesByte(209n);
    } else if ((al_equal(name, ":method") && al_equal(value, "POST"))) {
      return bytesByte(212n);
    } else if ((al_equal(name, ":scheme") && al_equal(value, "https"))) {
      return bytesByte(215n);
    } else if ((al_equal(name, ":status") && al_equal(value, "200"))) {
      return bytesByte(217n);
    } else if ((al_equal(name, ":path") && al_equal(value, "/"))) {
      return bytesByte(193n);
    } else if (al_equal(name, ":path")) {
      return (bytesByte(81n) + qstr(0n, 7n, value));
    } else if ((al_equal(name, ":authority") && (al_len(value) > 0n))) {
      return (bytesByte(80n) + qstr(0n, 7n, value));
    } else {
      return "";
    }
  }

  /**
   * Encode one field line: indexed (static) when exact, else literal with static name reference,
   * else literal with literal name; values are never Huffman coded and N (never-index) stays clear.
   */
  // local
  function encField(ns: readonly string[], vs: readonly string[], name: string, value: string): string {
    const fast = encFieldFast(name, value);
    if ((al_len(fast) > 0n)) {
      return fast;
    } else {
      const exact = stFind(ns, vs, name, value, true, 0n);
      if ((exact >= 0n)) {
        return qpackEncodeInt(192n, 6n, exact);
      } else {
        const ni = stFind(ns, vs, name, "", null, 0n);
        if ((ni >= 0n)) {
          return (qpackEncodeInt(80n, 4n, ni) + qstr(0n, 7n, value));
        } else {
          return (qstr(32n, 3n, name) + qstr(0n, 7n, value));
        }
      }
    }
  }

  /** Encode field lines in order. */
  // local
  function encFields(ns: readonly string[], vs: readonly string[], fs: readonly [string, string][], acc: readonly string[]): string {
    if ((fs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return encFields(ns, vs, tail(fs), cons(encField(ns, vs, head(head(fs)), tail(head(fs))), acc));
    }
  }

  /** Encode a field section: zero Required Insert Count and Delta Base prefix, then the field lines. */
  export function qpackEncodeFieldSection(fields: readonly [string, string][]): string {
    return (bytesByte(0n) + bytesByte(0n) + encFields(stNames(), stValues(), fields, null));
  }

  /**
   * Decode one field line at off as ((name . value) . next), or nil for dynamic references or errors; the
   * never-index N bit (0x20 of a name reference, 0x10 of a literal name) is accepted either way.
   */
  // local
  function decField(ns: readonly string[], vs: readonly string[], s: string, off: bigint): [[string, string], bigint] | null {
    const b = al_at(s, off);
    if (((b & 192n) === 192n)) {
      const r = qpackDecodeInt(s, off, 6n);
      if (((r === null) || (head(r) < 0n) || (head(r) >= 99n))) {
        return null;
      } else {
        return cons(cons(al_at(ns, head(r)), al_at(vs, head(r))), tail(r));
      }
    } else if (((b & 208n) === 80n)) {
      const r = qpackDecodeInt(s, off, 4n);
      if (((r === null) || (head(r) < 0n) || (head(r) >= 99n))) {
        return null;
      } else {
        const v = qstrDec(s, tail(r), 7n);
        if ((v === null)) {
          return null;
        } else {
          return cons(cons(al_at(ns, head(r)), head(v)), tail(v));
        }
      }
    } else if (((b & 224n) === 32n)) {
      const nm = qstrDec(s, off, 3n);
      if ((nm === null)) {
        return null;
      } else {
        const v = qstrDec(s, tail(nm), 7n);
        if ((v === null)) {
          return null;
        } else {
          return cons(cons(head(nm), head(v)), tail(v));
        }
      }
    } else {
      return null;
    }
  }

  /**
   * Advertised SETTINGS_MAX_FIELD_SECTION_SIZE: the most uncompressed field section bytes accepted,
   * counted as name + value + 32 per field line (RFC 9114 Section 4.2.2).
   */
  // local
  function maxFieldSectionSize(): bigint {
    return 65536n;
  }

  /** Most field lines accepted in one field section. */
  // local
  function maxFieldLines(): bigint {
    return 1024n;
  }

  /**
   * Decode field lines until the end of the section, failing as soon as the decoded size (size so far)
   * or the line count passes its limit, so a small encoded block cannot expand without bound.
   */
  // local
  function decFields(ns: readonly string[], vs: readonly string[], s: string, off: bigint, size: bigint, n: bigint, acc: readonly [string, string][]): readonly [string, string][] | null {
    if ((off >= al_len(s))) {
      return reverse(acc);
    } else {
      const r = decField(ns, vs, s, off);
      if ((r === null)) {
        return null;
      } else {
        const sz = al_wrap((size + al_wrap((32n + al_wrap((al_len(head(head(r))) + al_len(tail(head(r)))))))));
        if (((sz > maxFieldSectionSize()) || (n >= maxFieldLines()))) {
          return null;
        } else {
          return decFields(ns, vs, s, tail(r), sz, al_wrap((n + 1n)), cons(head(r), acc));
        }
      }
    }
  }

  /**
   * Decode a field section; a nonzero Required Insert Count (dynamic table use) is rejected, as is a
   * Sign bit of 1, whose Base would be negative (RFC 9204 Section 4.5.1.2); any Delta Base with Sign 0 is
   * allowed since the section references no dynamic entry. Sections larger than the advertised
   * field section size are rejected, and an empty section decodes to the empty list.
   */
  export function qpackDecodeFieldSection(s: string): readonly [string, string][] | null {
    const ric = qpackDecodeInt(s, 0n, 8n);
    if (((ric === null) ||
      (!(head(ric) === 0n)) ||
      (tail(ric) >= al_len(s)) ||
      ((al_at(s, tail(ric)) & 128n) === 128n))) {
      return null;
    } else {
      const base = qpackDecodeInt(s, tail(ric), 7n);
      if ((base === null)) {
        return null;
      } else {
        return decFields(stNames(), stValues(), s, tail(base), 0n, 0n, null);
      }
    }
  }

  /** Value of the first field named name, or "". */
  export function h3HeaderGet(fs: readonly [string, string][], name: string): string {
    if ((fs === null)) {
      return "";
    } else if (al_equal(head(head(fs)), name)) {
      return tail(head(fs));
    } else {
      return h3HeaderGet(tail(fs), name);
    }
  }

  /** HTTP/3 frames; H3Unknown keeps reserved/unknown frame types so receivers can skip them. */
  export type H3Frame = { tag: "H3Data"; data: string } | { tag: "H3Headers"; block: string } | { tag: "H3Settings"; pairs: readonly [bigint, bigint][] } | { tag: "H3Goaway"; id: bigint } | { tag: "H3CancelPush"; id: bigint } | { tag: "H3MaxPushId"; id: bigint } | { tag: "H3Unknown"; ftype: bigint; payload: string };
  export function H3Data(data: string): H3Frame { return { tag: "H3Data", data }; }
  export function H3Headers(block: string): H3Frame { return { tag: "H3Headers", block }; }
  export function H3Settings(pairs: readonly [bigint, bigint][]): H3Frame { return { tag: "H3Settings", pairs }; }
  export function H3Goaway(id: bigint): H3Frame { return { tag: "H3Goaway", id }; }
  export function H3CancelPush(id: bigint): H3Frame { return { tag: "H3CancelPush", id }; }
  export function H3MaxPushId(id: bigint): H3Frame { return { tag: "H3MaxPushId", id }; }
  export function H3Unknown(ftype: bigint, payload: string): H3Frame { return { tag: "H3Unknown", ftype, payload }; }

  /** Encode a varint the library produced itself; an out-of-range value is a bug. */
  // local
  function vlq(v: bigint): string {
    const e = q.quicVlqEncode(v);
    if ((e === null)) {
      throw new Error("acr_h3: varint out of range");
    } else {
      return e;
    }
  }

  /** Encode SETTINGS identifier/value pairs. */
  // local
  function encSettings(ps: readonly [bigint, bigint][], acc: readonly string[]): string {
    if ((ps === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return encSettings(tail(ps), cons((vlq(head(head(ps))) + vlq(tail(head(ps)))), acc));
    }
  }

  /** Frame type and payload of a frame. */
  // local
  function frameParts(f: H3Frame): [bigint, string] {
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Data")) {
      const d = __xar_m.data;
      return cons(0n, d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Headers")) {
      const b = __xar_m.block;
      return cons(1n, b);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Settings")) {
      const ps = __xar_m.pairs;
      return cons(4n, encSettings(ps, null));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Goaway")) {
      const id = __xar_m.id;
      return cons(7n, vlq(id));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3CancelPush")) {
      const id = __xar_m.id;
      return cons(3n, vlq(id));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3MaxPushId")) {
      const id = __xar_m.id;
      return cons(13n, vlq(id));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Unknown")) {
      const ft = __xar_m.ftype;
      const p = __xar_m.payload;
      return cons(ft, p);
    }
    return null;
  }

  /** Wire encoding: type varint, length varint, payload. */
  export function h3EncodeFrame(f: H3Frame): string {
    const p = frameParts(f);
    return (vlq(head(p)) + vlq(al_len(tail(p))) + tail(p));
  }

  /** Concatenated wire encoding of several frames. */
  export function h3EncodeFrames(fs: readonly H3Frame[]): string {
    return bytesConcat(h3EncList(fs, null));
  }

  /** Encode frames into an ordered chunk list. */
  // local
  function h3EncList(fs: readonly H3Frame[], acc: readonly string[]): readonly string[] {
    if ((fs === null)) {
      return reverse(acc);
    } else {
      return h3EncList(tail(fs), cons(h3EncodeFrame(head(fs)), acc));
    }
  }

  /** True for identifiers reserved for greasing (0x1f * N + 0x21). */
  // local
  function reservedId(v: bigint): boolean {
    return (al_bool((v >= 33n)) && al_bool((al_mod(al_wrap((v - 33n)), 31n) === 0n)));
  }

  /**
   * True when a SETTINGS payload is a complete list of pairs with no duplicate and no HTTP/2-only ids;
   * seen ids live in a map so the duplicate check stays linear.
   */
  // local
  function settingsValid(s: string, off: bigint, seen: ReadonlyMap<bigint, boolean>): boolean {
    if ((off >= al_len(s))) {
      return true;
    } else {
      const k = q.quicVlqDecode(s, off);
      if ((k === null)) {
        return null;
      } else {
        const v = q.quicVlqDecode(s, tail(k));
        if ((v === null)) {
          return null;
        } else if (((head(k) === 0n) || ((head(k) >= 2n) && (head(k) <= 5n)))) {
          return null;
        } else if (seen.has(head(k))) {
          return null;
        } else {
          return settingsValid(s, tail(v), mapPut(seen, head(k), true));
        }
      }
    }
  }

  /** Bind adjacent QUIC varint results without attempting the second read when the first fails. */
  // macro
  export function withVlqPair(names: unknown, s: unknown, off: unknown, ...body: readonly unknown[]): unknown {
    const fst = head(names);
    const snd = head(tail(names));
    return [sym("let*"), [[fst, [sym("q/quic-vlq-decode"), s, off]], [snd, [sym("if"), [sym("null"), fst], null, [sym("q/quic-vlq-decode"), s, [sym("cdr"), fst]]]]], ...body];
  }

  /** Decode the pairs of a validated SETTINGS payload. */
  // local
  function decSettings(s: string, off: bigint, acc: readonly [bigint, bigint][]): readonly [bigint, bigint][] {
    return withVlqPair(k(v), s, off, (
      ((k === null) || (v === null))
        ? reverse(acc)
        : decSettings(s, tail(v), cons(cons(head(k), head(v)), acc))
    ));
  }

  /** Decode a payload that must be exactly one varint. */
  // local
  function decOne(p: string): bigint {
    const r = q.quicVlqDecode(p, 0n);
    if (((!(r === null)) && (tail(r) === al_len(p)))) {
      return head(r);
    } else {
      return -1n;
    }
  }

  /** Build a frame of type ft from its payload; nil for malformed payloads, PUSH_PROMISE and HTTP/2 types. */
  // local
  function makeFrame(ft: bigint, p: string): H3Frame | null {
    if ((ft === 0n)) {
      return H3Data(p);
    } else if ((ft === 1n)) {
      return H3Headers(p);
    } else if ((ft === 4n)) {
      if (al_truthy(settingsValid(p, 0n, new Map()))) {
        return H3Settings(decSettings(p, 0n, null));
      } else {
        return null;
      }
    } else if (((ft === 3n) || (ft === 7n) || (ft === 13n))) {
      const v = decOne(p);
      if ((v < 0n)) {
        return null;
      } else if ((ft === 3n)) {
        return H3CancelPush(v);
      } else if ((ft === 7n)) {
        return H3Goaway(v);
      } else {
        return H3MaxPushId(v);
      }
    } else if (((ft === 2n) || (ft === 5n) || (ft === 6n) || (ft === 8n) || (ft === 9n))) {
      return null;
    } else {
      return H3Unknown(ft, p);
    }
  }

  /**
   * Status of the frame at off: 1 complete, 0 incomplete, -1 malformed (a varint that does not decode
   * although 8 bytes are present); bounds use subtraction so a huge length cannot wrap.
   */
  // local
  function frameStatus(s: string, off: bigint): bigint {
    const t1 = q.quicVlqDecode(s, off);
    if ((t1 === null)) {
      if ((8n <= al_wrap((al_len(s) - off)))) {
        return -1n;
      } else {
        return 0n;
      }
    } else {
      const l1 = q.quicVlqDecode(s, tail(t1));
      if ((l1 === null)) {
        if ((8n <= al_wrap((al_len(s) - tail(t1))))) {
          return -1n;
        } else {
          return 0n;
        }
      } else if (((head(l1) < 0n) || (head(l1) > al_wrap((al_len(s) - tail(l1)))))) {
        return 0n;
      } else {
        return 1n;
      }
    }
  }

  /** Decode the complete frame at off as (frame . next). */
  // local
  function frameAt(s: string, off: bigint): [H3Frame, bigint] | null {
    return withVlqPair(t1(l1), s, off, (
      ((t1 === null) || (l1 === null))
        ? null
        : (() => {
          const p0 = tail(l1);
          const n = head(l1);
          const f = (
            ((n < 0n) || (n > al_wrap((al_len(s) - p0))))
              ? null
              : makeFrame(head(t1), al_sub(s, p0, al_wrap((p0 + n))))
          );
          if ((f === null)) {
            return null;
          } else {
            return cons(f, al_wrap((p0 + n)));
          }
        })()
    ));
  }

  /** Decode every frame in a complete buffer. */
  // local
  function decFrames(s: string, off: bigint, acc: readonly H3Frame[]): readonly H3Frame[] | null {
    if ((off >= al_len(s))) {
      return reverse(acc);
    } else {
      const r = frameAt(s, off);
      if ((r === null)) {
        return null;
      } else {
        return decFrames(s, tail(r), cons(head(r), acc));
      }
    }
  }

  /** Decode a complete sequence of frames (a finished request or response stream), or nil. */
  export function h3DecodeFrames(s: string): readonly H3Frame[] | null {
    return decFrames(s, 0n, null);
  }

  /** An HTTP/3 request as seen by handlers (headers exclude pseudo-header fields). */
  export interface H3Request {
    readonly method: string;
    readonly path: string;
    readonly authority: string;
    readonly headers: readonly [string, string][];
    readonly body: string;
  }

  /** An HTTP/3 response (headers exclude :status). */
  export interface H3Response {
    readonly status: bigint;
    readonly headers: readonly [string, string][];
    readonly body: string;
  }

  /**
   * Control protocol of HTTP/3 server and client helper actors. H3Charge asks a server connection
   * actor to reserve n buffered request-body bytes for the sending stream (n <= 0 releases, unanswered).
   */
  export type H3Ctl = { _tag: "H3Stop"; reply: Pid<H3Ack>; tag: bigint } | { _tag: "H3GoawaySeen"; id: bigint } | { _tag: "H3Query"; reply: Pid<H3Ack>; tag: bigint } | { _tag: "H3Polling"; reply: Pid<H3Ack>; tag: bigint } | { _tag: "H3Claim"; reply: Pid<H3Ack>; tag: bigint; ty: bigint } | { _tag: "H3Charge"; reply: Pid<H3Ack>; tag: bigint; n: bigint };
  export function H3Stop(reply: Pid<H3Ack>, tag: bigint): H3Ctl { return { _tag: "H3Stop", reply, tag }; }
  export function H3GoawaySeen(id: bigint): H3Ctl { return { _tag: "H3GoawaySeen", id }; }
  export function H3Query(reply: Pid<H3Ack>, tag: bigint): H3Ctl { return { _tag: "H3Query", reply, tag }; }
  export function H3Polling(reply: Pid<H3Ack>, tag: bigint): H3Ctl { return { _tag: "H3Polling", reply, tag }; }
  export function H3Claim(reply: Pid<H3Ack>, tag: bigint, ty: bigint): H3Ctl { return { _tag: "H3Claim", reply, tag, ty }; }
  export function H3Charge(reply: Pid<H3Ack>, tag: bigint, n: bigint): H3Ctl { return { _tag: "H3Charge", reply, tag, n }; }

  /** Replies to H3Stop, H3Query, H3Polling, H3Claim and a positive H3Charge (1 granted, 0 refused). */
  export type H3Ack = { _tag: "H3Ok"; tag: bigint; v: bigint };
  export function H3Ok(tag: bigint, v: bigint): H3Ack { return { _tag: "H3Ok", tag, v }; }

  /** Running HTTP/3 server handle. */
  export interface H3Server {
    readonly lst: q.Quiclistener;
    readonly pid: Pid<H3Ctl>;
    readonly port: bigint;
  }

  /** Connected HTTP/3 client handle: QUIC connection, control stream id and helper actor. */
  export interface H3Client {
    readonly conn: q.Quicconn;
    readonly ctlSid: bigint;
    readonly ctl: Pid<H3Ctl>;
    readonly host: string;
  }

  /** Our SETTINGS: no dynamic table, no blocked streams, 64 KiB field sections, plus one grease pair. */
  // local
  function ourSettings(): H3Frame {
    return H3Settings([cons(1n, 0n), cons(7n, 0n), cons(6n, 65536n), cons(64n, 7n)]);
  }

  /** Control stream preface: stream type 0x00, SETTINGS, then a reserved frame receivers must skip. */
  // local
  function controlPreface(): string {
    return (bytesByte(0n) + h3EncodeFrame(ourSettings()) + h3EncodeFrame(H3Unknown(33n, "grease")));
  }

  /** Lowercase ASCII header names (RFC 9114 Section 4.2 requires lowercase field names). */
  // local
  function lowerLoop(s: string, i: bigint, acc: readonly string[]): string {
    if ((i >= al_len(s))) {
      return bytesConcat(reverse(acc));
    } else {
      const c = al_at(s, i);
      return lowerLoop(s, al_wrap((i + 1n)), cons(bytesByte((((c >= 65n) && (c <= 90n)) ? al_wrap((c + 32n)) : c)), acc));
    }
  }

  /** Lowercase every header name. */
  // local
  function lowerHeaders(hs: readonly [string, string][], acc: readonly [string, string][]): readonly [string, string][] {
    if ((hs === null)) {
      return reverse(acc);
    } else {
      return lowerHeaders(tail(hs), cons(cons(lowerLoop(head(head(hs)), 0n, null), tail(head(hs))), acc));
    }
  }

  /**
   * True for an RFC 9110 tchar that may appear in an HTTP/3 field name: lowercase letters, digits and
   * !#$%&'*+-.^_`|~ (uppercase is malformed in HTTP/3, RFC 9114 Section 4.2).
   */
  // local
  function tcharLower(c: bigint): boolean {
    return (
      (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
      (
        (al_bool((c >= 48n)) && al_bool((c <= 57n))) ||
        (
          al_bool((c === 33n)) ||
          (
            al_bool((c === 35n)) ||
            (
              al_bool((c === 36n)) ||
              (
                al_bool((c === 37n)) ||
                (
                  al_bool((c === 38n)) ||
                  (
                    al_bool((c === 39n)) ||
                    (
                      al_bool((c === 42n)) ||
                      (
                        al_bool((c === 43n)) ||
                        (
                          al_bool((c === 45n)) ||
                          (
                            al_bool((c === 46n)) ||
                            (
                              al_bool((c === 94n)) ||
                              (
                                al_bool((c === 95n)) ||
                                (al_bool((c === 96n)) || (al_bool((c === 124n)) || al_bool((c === 126n))))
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

  /** True when s[i..] is non-empty and made only of lowercase tchar bytes (an RFC 9110 token). */
  // local
  function tokenLower(s: string, i: bigint): boolean {
    if ((i >= al_len(s))) {
      return al_bool((i > 0n));
    } else if (al_truthy(tcharLower(al_at(s, i)))) {
      return tokenLower(s, al_wrap((i + 1n)));
    } else {
      return null;
    }
  }

  /** True for any RFC 9110 tchar byte (including uppercase letters, used to validate :method). */
  // local
  function tchar(c: bigint): boolean {
    return (((c >= 65n) && (c <= 90n)) ? true : tcharLower(c));
  }

  /** True when s[i..] is non-empty and made only of RFC 9110 tchar bytes. */
  // local
  function tokenOk(s: string, i: bigint): boolean {
    if ((i >= al_len(s))) {
      return al_bool((i > 0n));
    } else if (al_truthy(tchar(al_at(s, i)))) {
      return tokenOk(s, al_wrap((i + 1n)));
    } else {
      return null;
    }
  }

  /** True for an ASCII letter (A-Z or a-z). */
  // local
  function alphaP(c: bigint): boolean {
    return ((al_bool((c >= 65n)) && al_bool((c <= 90n))) || (al_bool((c >= 97n)) && al_bool((c <= 122n))));
  }

  /** True when s[i..] matches RFC 3986 Section 3.1 scheme tail characters (ALPHA / DIGIT / "+" / "-" / "."). */
  // local
  function schemeTail(s: string, i: bigint): boolean {
    if ((i >= al_len(s))) {
      return true;
    } else {
      const c = al_at(s, i);
      if ((al_truthy(alphaP(c)) ||
        ((c >= 48n) && (c <= 57n)) ||
        (c === 43n) ||
        (c === 45n) ||
        (c === 46n))) {
        return schemeTail(s, al_wrap((i + 1n)));
      } else {
        return null;
      }
    }
  }

  /** True when s is a valid RFC 3986 URI scheme. */
  // local
  function schemeOk(s: string): boolean {
    return ((al_len(s) > 0n) ? (al_truthy(alphaP(al_at(s, 0n))) ? schemeTail(s, 1n) : null) : null);
  }

  /** True when s contains ASCII space or horizontal tab. */
  // local
  function hasWs(s: string): boolean {
    return (al_bool((bytesFindByte(s, 0n, 32n) >= 0n)) || al_bool((bytesFindByte(s, 0n, 9n) >= 0n)));
  }

  /** True when s is a well-formed :authority or host value (non-empty, no whitespace, userinfo or path/query/fragment). */
  // local
  function authorityOk(s: string): boolean {
    return (
      al_bool((al_len(s) > 0n)) &&
      (
        al_bool((!al_truthy(hasWs(s)))) &&
        (
          al_bool((bytesFindByte(s, 0n, 64n) < 0n)) &&
          (
            al_bool((bytesFindByte(s, 0n, 47n) < 0n)) &&
            (al_bool((bytesFindByte(s, 0n, 63n) < 0n)) && al_bool((bytesFindByte(s, 0n, 35n) < 0n)))
          )
        )
      )
    );
  }

  /** True when n is a valid field name: a lowercase token, or ':' followed by one for pseudo-headers. */
  // local
  function nameOk(n: string): boolean {
    if (al_truthy(pseudoP(n))) {
      return ((al_len(n) > 1n) ? tokenLower(al_sub(n, 1n, al_len(n)), 0n) : null);
    } else {
      return tokenLower(n, 0n);
    }
  }

  /** True for a byte allowed in a field value: HTAB, SP, VCHAR or obs-text (RFC 9110 Section 5.5). */
  // local
  function valueByte(b: bigint): boolean {
    return (al_bool((b === 9n)) || ((al_bool((b >= 32n)) && al_bool((b <= 126n))) || al_bool((b >= 128n))));
  }

  /** True when s[i..] holds only field value bytes. */
  // local
  function valueBytes(s: string, i: bigint): boolean {
    if ((i >= al_len(s))) {
      return true;
    } else if (al_truthy(valueByte(al_at(s, i)))) {
      return valueBytes(s, al_wrap((i + 1n)));
    } else {
      return null;
    }
  }

  /** True when b is SP or HTAB. */
  // local
  function owsByte(b: bigint): boolean {
    return (al_bool((b === 32n)) || al_bool((b === 9n)));
  }

  /**
   * True when s is not a valid field-content sequence: a control byte (NUL, CR, LF and other CTLs, DEL)
   * or leading/trailing SP/HTAB makes the field malformed (RFC 9114 Sections 4.2 and 10.3).
   */
  // local
  function hasCtl(s: string): boolean {
    return (
      (!(al_truthy(valueBytes(s, 0n))))
        ? true
        : (
          (al_len(s) > 0n)
            ? al_or(owsByte(al_at(s, 0n)), () => owsByte(al_at(s, al_wrap((al_len(s) - 1n)))))
            : null
        )
    );
  }

  /**
   * True when field names are lowercase RFC 9110 tokens, every value is valid field-content and every
   * pseudo-header precedes the regular fields.
   */
  // local
  function fieldsValid(fs: readonly [string, string][], seenRegular: boolean): boolean {
    if ((fs === null)) {
      return true;
    } else {
      const n = head(head(fs));
      const pseudo = pseudoP(n);
      if (((!al_truthy(nameOk(n))) || al_truthy(hasCtl(tail(head(fs)))))) {
        return null;
      } else if ((al_truthy(pseudo) && al_truthy(seenRegular))) {
        return null;
      } else {
        return fieldsValid(tail(fs), (al_truthy(seenRegular) ? seenRegular : al_bool((!al_truthy(pseudo)))));
      }
    }
  }

  /** True for a pseudo-header field name (leading colon). */
  // local
  function pseudoP(n: string): boolean {
    return (al_bool((al_len(n) > 0n)) && al_bool((al_at(n, 0n) === 58n)));
  }

  /**
   * True for connection-specific fields that make an HTTP/3 message malformed (RFC 9114 Section 4.2);
   * te is allowed only with the value "trailers".
   */
  // local
  function connSpecific(n: string, v: string): boolean {
    return (
      al_equal(n, "connection") ||
      (
        al_equal(n, "keep-alive") ||
        (
          al_equal(n, "proxy-connection") ||
          (
            al_equal(n, "transfer-encoding") ||
            (al_equal(n, "upgrade") || (al_equal(n, "te") && al_bool((!(al_equal(v, "trailers"))))))
          )
        )
      )
    );
  }

  /**
   * True when every pseudo-header is one of allowed and appears once, and no connection-specific
   * field is present (RFC 9114 Sections 4.2 and 4.3).
   */
  // local
  function fieldsAllowed(fs: readonly [string, string][], allowed: readonly string[], seen: readonly string[]): boolean {
    if ((fs === null)) {
      return true;
    } else {
      const n = head(head(fs));
      if (al_truthy(connSpecific(n, tail(head(fs))))) {
        return null;
      } else if (al_truthy(pseudoP(n))) {
        if (((member(n, allowed) === null) || (!(member(n, seen) === null)))) {
          return null;
        } else {
          return fieldsAllowed(tail(fs), allowed, cons(n, seen));
        }
      } else {
        return fieldsAllowed(tail(fs), allowed, seen);
      }
    }
  }

  /** Number of fields named name. */
  // local
  function countField(fs: readonly [string, string][], name: string, acc: bigint): bigint {
    if ((fs === null)) {
      return acc;
    } else {
      return countField(tail(fs), name, (al_equal(head(head(fs)), name) ? al_wrap((acc + 1n)) : acc));
    }
  }

  /** True when :authority and host headers (when present) are valid and consistent (RFC 9114 Section 4.3.1). */
  // local
  function hostAuthorityOk(fs: readonly [string, string][]): boolean {
    const ac = countField(fs, ":authority", 0n);
    const hc = countField(fs, "host", 0n);
    const au = h3HeaderGet(fs, ":authority");
    const ho = h3HeaderGet(fs, "host");
    return (
      (hc <= 1n)
        ? (
          al_truthy(((ac === 0n) ? true : authorityOk(au)))
            ? (
              (hc === 0n)
                ? true
                : (
                  al_truthy(authorityOk(ho))
                    ? (al_bool((ac === 0n)) || al_equal(lowerLoop(au, 0n, null), lowerLoop(ho, 0n, null)))
                    : null
                )
            )
            : null
        )
        : null
    );
  }

  /** True when :path is valid for the request scheme and method (RFC 9114 Section 4.3.1). */
  // local
  function pathOk(m: string, sc: string, p: string): boolean {
    const sl = lowerLoop(sc, 0n, null);
    return (
      al_bool((al_len(p) > 0n)) &&
      (
        al_bool((!al_truthy(hasWs(p)))) &&
        (
          al_bool((!(al_equal(sl, "http") || al_equal(sl, "https")))) ||
          (al_bool((al_at(p, 0n) === 47n)) || (al_equal(m, "OPTIONS") && al_equal(p, "*")))
        )
      )
    );
  }

  /**
   * True for a well-formed request header section: valid names/values, only request pseudo-headers, each at
   * most once, valid :method token, consistent :authority/host, and :scheme plus :path for every method but CONNECT.
   */
  // local
  function requestFieldsOk(fs: readonly [string, string][]): boolean {
    const m = h3HeaderGet(fs, ":method");
    const sc = h3HeaderGet(fs, ":scheme");
    const p = h3HeaderGet(fs, ":path");
    return (
      al_truthy(fieldsValid(fs, null))
        ? (
          al_truthy(fieldsAllowed(fs, [":method", ":scheme", ":authority", ":path"], null))
            ? (
              al_truthy(tokenOk(m, 0n))
                ? (
                  al_truthy(hostAuthorityOk(fs))
                    ? (
                      al_equal(m, "CONNECT")
                        ? (
                          al_bool((countField(fs, ":scheme", 0n) === 0n)) &&
                          (
                            al_bool((countField(fs, ":path", 0n) === 0n)) &&
                            al_bool((countField(fs, ":authority", 0n) === 1n))
                          )
                        )
                        : (al_truthy(schemeOk(sc)) ? pathOk(m, sc, p) : null)
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /** True for a well-formed response header section: valid names and exactly one :status pseudo-header. */
  // local
  function responseFieldsOk(fs: readonly [string, string][]): boolean {
    return (
      al_truthy(fieldsValid(fs, null))
        ? (
          al_truthy(fieldsAllowed(fs, [":status"], null))
            ? al_bool((countField(fs, ":status", 0n) === 1n))
            : null
        )
        : null
    );
  }

  /**
   * True when a trailer section decodes and is well formed: valid names, no pseudo-headers and no
   * connection-specific fields (RFC 9114 Section 4.1).
   */
  // local
  function trailersOk(blk: string): boolean {
    const fs = qpackDecodeFieldSection(blk);
    return (
      (!(fs === null))
        ? (al_truthy(fieldsValid(fs, null)) ? fieldsAllowed(fs, null, null) : null)
        : null
    );
  }

  /** Regular (non-pseudo) fields in order. */
  // local
  function regularFields(fs: readonly [string, string][], acc: readonly [string, string][]): readonly [string, string][] {
    if ((fs === null)) {
      return reverse(acc);
    } else {
      return regularFields(tail(fs), (al_truthy(pseudoP(head(head(fs)))) ? acc : cons(head(fs), acc)));
    }
  }

  /**
   * Concatenate DATA payloads, skipping unknown frames; nil when HEADERS appear after DATA except one
   * valid trailer section, or when anything follows the trailers.
   */
  // local
  function dataBody(fs: readonly H3Frame[], acc: readonly string[], trailers: boolean): string | null {
    if ((fs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      const __xar_m = head(fs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Data")) {
        const d = __xar_m.data;
        if (al_truthy(trailers)) {
          return null;
        } else {
          return dataBody(tail(fs), cons(d, acc), null);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Headers")) {
        const b = __xar_m.block;
        if ((al_truthy(trailers) || (!al_truthy(trailersOk(b))))) {
          return null;
        } else {
          return dataBody(tail(fs), acc, true);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Unknown")) {
        return dataBody(tail(fs), acc, trailers);
      }
      return null;
    }
  }

  /** Drop leading unknown frames. */
  // local
  function skipUnknown(fs: readonly H3Frame[]): readonly H3Frame[] {
    if ((fs === null)) {
      return fs;
    } else {
      const __xar_m = head(fs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Unknown")) {
        return skipUnknown(tail(fs));
      }
      return fs;
    }
  }

  /** Split DATA bodies into frames of at most 16 KiB. */
  // local
  function dataFrames(body: string, off: bigint, acc: readonly H3Frame[]): readonly H3Frame[] {
    if ((off >= al_len(body))) {
      return reverse(acc);
    } else {
      const e = ((al_wrap((off + 16384n)) < al_len(body)) ? al_wrap((off + 16384n)) : al_len(body));
      return dataFrames(body, e, cons(H3Data(al_sub(body, off, e)), acc));
    }
  }

  /** Parse a complete request stream into an H3Request, or nil when malformed (H3_MESSAGE_ERROR). */
  export function h3ParseRequest(wire: string): H3Request | null {
    const fs0 = h3DecodeFrames(wire);
    if ((fs0 === null)) {
      return null;
    } else {
      const fs = skipUnknown(fs0);
      if ((fs === null)) {
        return null;
      } else {
        const __xar_m = head(fs);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Headers")) {
          const blk = __xar_m.block;
          const fields = qpackDecodeFieldSection(blk);
          const body = dataBody(tail(fs), null, null);
          if (((fields === null) ||
            (body === null) ||
            (!al_truthy(requestFieldsOk(fields))) ||
            (!(al_truthy(lengthOk(fields, al_len(body), true)))))) {
            return null;
          } else {
            return makeH3request(
              h3HeaderGet(fields, ":method"),
              h3HeaderGet(fields, ":path"),
              h3HeaderGet(fields, ":authority"),
              regularFields(fields, null),
              body
            );
          }
        }
        return null;
      }
    }
  }

  /** Parse a decimal string of 1..18 digits, or -1. */
  // local
  function parseDec(s: string, i: bigint, acc: bigint): bigint {
    if (((al_len(s) === 0n) || (al_len(s) > 18n))) {
      return -1n;
    } else if ((i >= al_len(s))) {
      return acc;
    } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
      return parseDec(s, al_wrap((i + 1n)), al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n)))));
    } else {
      return -1n;
    }
  }

  /**
   * True when content-length appears at most once with a decimal value that (when check) equals the
   * received body length; duplicate, empty or non-numeric values are malformed.
   */
  // local
  function lengthOk(fields: readonly [string, string][], n: bigint, check: boolean): boolean {
    const k = countField(fields, "content-length", 0n);
    if ((k === 0n)) {
      return true;
    } else if ((k > 1n)) {
      return null;
    } else {
      const v = parseDec(h3HeaderGet(fields, "content-length"), 0n, 0n);
      return (al_bool((v >= 0n)) && (al_bool((!al_truthy(check))) || al_bool((v === n))));
    }
  }

  /** Parse a three-digit :status value, or -1. */
  // local
  function parseStatus(s: string): bigint {
    if ((!(al_len(s) === 3n))) {
      return -1n;
    } else {
      const a = al_wrap((al_at(s, 0n) - 48n));
      const b = al_wrap((al_at(s, 1n) - 48n));
      const c = al_wrap((al_at(s, 2n) - 48n));
      if (((a < 1n) || (a > 9n) || (b < 0n) || (b > 9n) || (c < 0n) || (c > 9n))) {
        return -1n;
      } else {
        return al_wrap((al_wrap((a * 100n)) + al_wrap((al_wrap((b * 10n)) + c))));
      }
    }
  }

  /**
   * Skip interim (1xx) response header blocks after validating them; 101 is not valid in HTTP/3 and
   * content-length or transfer-encoding on a 1xx response is malformed (RFC 9110 Sections 8.6, 15.2).
   */
  // local
  function finalResponse(fs: readonly H3Frame[]): [readonly [string, string][], readonly H3Frame[]] | null {
    const fs1 = skipUnknown(fs);
    if ((fs1 === null)) {
      return null;
    } else {
      const __xar_m = head(fs1);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Headers")) {
        const blk = __xar_m.block;
        const fields = qpackDecodeFieldSection(blk);
        if (((fields === null) || (!al_truthy(responseFieldsOk(fields))))) {
          return null;
        } else {
          const st = parseStatus(h3HeaderGet(fields, ":status"));
          if (((st < 0n) || (st === 101n))) {
            return null;
          } else if ((st < 200n)) {
            if (((countField(fields, "content-length", 0n) > 0n) ||
              (countField(fields, "transfer-encoding", 0n) > 0n))) {
              return null;
            } else {
              return finalResponse(tail(fs1));
            }
          } else {
            return cons(fields, tail(fs1));
          }
        }
      }
      return null;
    }
  }

  /**
   * True for a final response that never has content: any response to HEAD, 204 and 304 (RFC 9110
   * Section 6.4.1); its DATA must be empty and its content-length is not compared with the body.
   */
  // local
  function noContent(status: bigint, head_2: boolean): boolean {
    return (al_truthy(head_2) ? head_2 : (al_bool((status === 204n)) || al_bool((status === 304n))));
  }

  /**
   * Parse a complete response stream (interim 1xx blocks skipped; HEAD, 204 and 304 responses must
   * carry no DATA bytes and skip the content-length body comparison) into an H3Response, or nil when
   * malformed.
   */
  export function h3ParseResponse(wire: string, head_2: boolean): H3Response | null {
    const fs = h3DecodeFrames(wire);
    if ((fs === null)) {
      return null;
    } else {
      const fr = finalResponse(fs);
      if ((fr === null)) {
        return null;
      } else {
        const fields = head(fr);
        const body = dataBody(tail(fr), null, null);
        const status = parseStatus(h3HeaderGet(fields, ":status"));
        if (((body === null) ||
          (status < 0n) ||
          (al_truthy(noContent(status, head_2)) && (al_len(body) > 0n)) ||
          (!(al_truthy(lengthOk(fields, al_len(body), al_bool((!(al_truthy(noContent(status, head_2))))))))))) {
          return null;
        } else {
          return makeH3response(status, regularFields(fields, null), body);
        }
      }
    }
  }

  /**
   * Drop pseudo-headers, content-length and connection-specific fields from application headers so
   * the library-generated message stays well formed.
   */
  // local
  function userHeaders(hs: readonly [string, string][], acc: readonly [string, string][]): readonly [string, string][] {
    if ((hs === null)) {
      return reverse(acc);
    } else {
      const n = head(head(hs));
      return userHeaders(tail(hs), (
        (al_truthy(pseudoP(n)) ||
          al_equal(n, "content-length") ||
          al_equal(n, "te") ||
          al_truthy(connSpecific(n, tail(head(hs)))))
          ? acc
          : cons(head(hs), acc)
      ));
    }
  }

  /**
   * Wire form of a response: HEADERS (with :status and content-length) and DATA frames; 204 and 304
   * responses carry neither content-length nor DATA (RFC 9110 Sections 8.6, 15.3.5, 15.4.5) and HEAD
   * responses keep content-length without DATA.
   */
  // local
  function responseWire(r: H3Response, head_2: boolean): string {
    const body = h3responseBody(r);
    const st = h3responseStatus(r);
    const bare = (al_bool((st === 204n)) || al_bool((st === 304n)));
    const fields = append(
      [cons(":status", al_str(st))],
      userHeaders(lowerHeaders(h3responseHeaders(r), null), null),
      (al_truthy(bare) ? null : [cons("content-length", al_str(al_len(body)))])
    );
    return h3EncodeFrames(cons(
      H3Headers(qpackEncodeFieldSection(fields)),
      ((al_truthy(head_2) || al_truthy(bare)) ? null : dataFrames(body, 0n, null))
    ));
  }

  /**
   * H3 connection error for the first frame that may not appear on a request stream (RFC 9114 Sections
   * 7.1, 7.2): HTTP/2-only types (0x02, 0x06, 0x08, 0x09) and control-only frames (CANCEL_PUSH,
   * SETTINGS, GOAWAY, MAX_PUSH_ID) are H3_FRAME_UNEXPECTED (261), as is a client's PUSH_PROMISE; a
   * server's PUSH_PROMISE is H3_ID_ERROR (264) since push is never enabled, and a frame truncated by the
   * end of the stream is H3_FRAME_ERROR (262). Returns 0 when every frame is permitted.
   */
  // local
  function requestFrameCode(s: string, off: bigint, fromServer: boolean): bigint {
    if ((off >= al_len(s))) {
      return 0n;
    } else {
      return withVlqPair(t1(l1), s, off, (() => {
        const ft = ((t1 === null) ? -1n : head(t1));
        if (((ft === 2n) ||
          (ft === 3n) ||
          (ft === 4n) ||
          (ft === 6n) ||
          (ft === 7n) ||
          (ft === 8n) ||
          (ft === 9n) ||
          (ft === 13n))) {
          return 261n;
        } else if ((ft === 5n)) {
          if (al_truthy(fromServer)) {
            return 264n;
          } else {
            return 261n;
          }
        } else if (((l1 === null) || (head(l1) > al_wrap((al_len(s) - tail(l1)))))) {
          return 262n;
        } else {
          return requestFrameCode(s, al_wrap((tail(l1) + head(l1))), fromServer);
        }
      })());
    }
  }

  /** Test hook: the H3 connection error for a complete request (from-server nil) or response stream, or 0. */
  export function h3RequestFrameCheck(wire: string, fromServer: boolean): bigint {
    return requestFrameCode(wire, 0n, fromServer);
  }

  /** Read a stream to FIN within deadline-ns, refusing more than limit bytes; nil on error or timeout. */
  // local
  /** @caps (!io !actors) */
  function readToFin(c: q.Quicconn, sid: bigint, acc: readonly string[], total: bigint, limit: bigint, deadline: bigint): string | null {
    const left = al_wrap(al_div(al_wrap((deadline - sysTimeNs())), 1000000n));
    if ((left <= 0n)) {
      return null;
    } else {
      const r = q.quicStreamRecv(c, sid, ((left < 5000n) ? left : 5000n));
      if ((r === null)) {
        return null;
      } else if ((al_wrap((total + al_len(head(r)))) > limit)) {
        return null;
      } else if (al_truthy(tail(r))) {
        return bytesConcat(reverse(cons(head(r), acc)));
      } else {
        return readToFin(c, sid, cons(head(r), acc), al_wrap((total + al_len(head(r)))), limit, deadline);
      }
    }
  }

  /**
   * Outcome of examining the start of a control stream buffer: code 0 means more data is needed, 1
   * means one frame was consumed (next offset, GOAWAY id or -1, SETTINGS flag), and any code >= 256
   * is the H3 error to close the connection with.
   */
  export interface H3CtlStep {
    readonly code: bigint;
    readonly next: bigint;
    readonly goaway: bigint;
    readonly settings: boolean;
  }

  /** Largest control stream buffer kept while waiting for a frame to complete (64 KiB). */
  // local
  function ctlBufMax(): bigint {
    return 65536n;
  }

  /**
   * H3 error for a complete control frame that failed to decode: malformed SETTINGS is
   * H3_SETTINGS_ERROR, other malformed known frames H3_FRAME_ERROR and reserved HTTP/2 or
   * PUSH_PROMISE types H3_FRAME_UNEXPECTED, all preceded by the SETTINGS-first rule.
   */
  // local
  function badCtlCode(buf: string, got: boolean): bigint {
    const t1 = q.quicVlqDecode(buf, 0n);
    const ft = ((t1 === null) ? -1n : head(t1));
    if ((ft === 4n)) {
      if (al_truthy(got)) {
        return 261n;
      } else {
        return 265n;
      }
    } else if ((!al_truthy(got))) {
      return 266n;
    } else if (((ft === 3n) || (ft === 7n) || (ft === 13n))) {
      return 262n;
    } else {
      return 261n;
    }
  }

  /** Declared payload length of the frame at the start of buf, or -1 while its header is incomplete. */
  // local
  function declaredLen(buf: string): bigint {
    return withVlqPair(t1(l1), buf, 0n, ((l1 === null) ? -1n : head(l1)));
  }

  /**
   * Apply the control stream rules (RFC 9114 Sections 5.2, 6.2.1, 7.2) to the first frame in buf:
   * SETTINGS must come first and only once, DATA/HEADERS are unexpected, and a buffer or declared frame
   * payload over 64 KiB is H3_EXCESSIVE_LOAD before anything is decoded. A GOAWAY id may never exceed
   * the previous one (last, -1 = none) and a client (the receiving side is a client) needs a
   * client-initiated bidirectional stream id in GOAWAY (else H3_ID_ERROR) and never accepts MAX_PUSH_ID.
   */
  // local
  function controlNext(buf: string, got: boolean, client: boolean, last: bigint): H3CtlStep {
    const st = frameStatus(buf, 0n);
    if ((st < 0n)) {
      return makeH3ctlstep(262n, 0n, -1n, null);
    } else if ((declaredLen(buf) > ctlBufMax())) {
      return makeH3ctlstep(263n, 0n, -1n, null);
    } else if ((st === 0n)) {
      if ((al_len(buf) > al_wrap((ctlBufMax() + 16n)))) {
        return makeH3ctlstep(263n, 0n, -1n, null);
      } else {
        return makeH3ctlstep(0n, 0n, -1n, null);
      }
    } else {
      const r = frameAt(buf, 0n);
      if ((r === null)) {
        return makeH3ctlstep(badCtlCode(buf, got), 0n, -1n, null);
      } else {
        const nx = tail(r);
        const __xar_m = head(r);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Settings")) {
          if (al_truthy(got)) {
            return makeH3ctlstep(261n, 0n, -1n, null);
          } else {
            return makeH3ctlstep(1n, nx, -1n, true);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Goaway")) {
          const id = __xar_m.id;
          if ((!al_truthy(got))) {
            return makeH3ctlstep(266n, 0n, -1n, null);
          } else if (((al_truthy(client) && (!((id & 3n) === 0n))) || ((last >= 0n) && (id > last)))) {
            return makeH3ctlstep(264n, 0n, -1n, null);
          } else {
            return makeH3ctlstep(1n, nx, id, null);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3Unknown")) {
          if (al_truthy(got)) {
            return makeH3ctlstep(1n, nx, -1n, null);
          } else {
            return makeH3ctlstep(266n, 0n, -1n, null);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3MaxPushId")) {
          if ((!al_truthy(got))) {
            return makeH3ctlstep(266n, 0n, -1n, null);
          } else if (al_truthy(client)) {
            return makeH3ctlstep(261n, 0n, -1n, null);
          } else {
            return makeH3ctlstep(1n, nx, -1n, null);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H3CancelPush")) {
          if (al_truthy(got)) {
            return makeH3ctlstep(1n, nx, -1n, null);
          } else {
            return makeH3ctlstep(266n, 0n, -1n, null);
          }
        }
        return makeH3ctlstep((al_truthy(got) ? 261n : 266n), 0n, -1n, null);
      }
    }
  }

  /** Fold control-next over a whole buffer, returning the first H3 error code or 0. */
  // local
  function ctlCheck(buf: string, got: boolean, client: boolean, last: bigint): bigint {
    const s = controlNext(buf, got, client, last);
    if ((h3ctlstepCode(s) === 1n)) {
      return ctlCheck(al_sub(buf, h3ctlstepNext(s), al_len(buf)), (al_truthy(got) ? got : h3ctlstepSettings(s)), client, ((h3ctlstepGoaway(s) >= 0n) ? h3ctlstepGoaway(s) : last));
    } else {
      return h3ctlstepCode(s);
    }
  }

  /**
   * Test hook: run the control stream rules a server applies to a client's control stream bytes
   * (after the stream type); returns the H3 error code the connection would close with, or 0.
   */
  export function h3ControlCheck(buf: string): bigint {
    return ctlCheck(buf, null, null, -1n);
  }

  /** Test hook: the control stream rules a client applies to a server's control stream bytes. */
  export function h3ControlCheckClient(buf: string): bigint {
    return ctlCheck(buf, null, true, -1n);
  }

  /**
   * H3 error for a new peer unidirectional stream of type ty given the critical types already seen:
   * push streams and duplicate control/QPACK streams are H3_STREAM_CREATION_ERROR (259), else 0.
   */
  export function h3UniCheck(claimed: readonly bigint[], ty: bigint): bigint {
    if ((ty === 1n)) {
      return 259n;
    } else if ((((ty === 0n) || (ty === 2n) || (ty === 3n)) && (!(member(ty, claimed) === null)))) {
      return 259n;
    } else {
      return 0n;
    }
  }

  /** True while the QUIC connection is still open (a closed or vanished connection ends reads quietly). */
  // local
  /** @caps (!io !actors) */
  function connOpen(c: q.Quicconn): boolean {
    const st = q.quicStats(c);
    return (al_bool((!(st === null))) && al_bool((q.quicstatsState(st) < 2n)));
  }

  /** A critical stream ended: close with H3_CLOSED_CRITICAL_STREAM unless the connection is already closing. */
  // local
  /** @caps (!io !actors) */
  function criticalClosed(c: q.Quicconn): string {
    if (al_truthy(connOpen(c))) {
      q.quicClose(c, 260n, "critical stream closed");
      return sym("error");
    } else {
      return sym("closed");
    }
  }

  /**
   * Read and act on a peer control stream: SETTINGS first, GOAWAY reported to owner; violations close
   * the connection with the H3 error from control-next, and the stream ending closes it with 260.
   */
  // local
  /** @caps (!io !actors) */
  function controlLoop(c: q.Quicconn, sid: bigint, buf: string, gotSettings: boolean, owner: Pid<H3Ctl>, client: boolean, last: bigint): string {
    const s = controlNext(buf, gotSettings, client, last);
    const code = h3ctlstepCode(s);
    if ((code >= 256n)) {
      q.quicClose(c, code, "control stream error");
      return sym("error");
    } else if ((code === 1n)) {
      if ((h3ctlstepGoaway(s) >= 0n)) {
        send(owner, H3GoawaySeen(h3ctlstepGoaway(s)));
      }
      return controlLoop(c, sid, al_sub(buf, h3ctlstepNext(s), al_len(buf)), (al_truthy(gotSettings) ? gotSettings : h3ctlstepSettings(s)), owner, client, ((h3ctlstepGoaway(s) >= 0n) ? h3ctlstepGoaway(s) : last));
    } else {
      const r = q.quicStreamRecv(c, sid, 30000n);
      if ((r === null)) {
        return criticalClosed(c);
      } else if (al_truthy(tail(r))) {
        return criticalClosed(c);
      } else {
        return controlLoop(c, sid, (buf + head(r)), gotSettings, owner, client, last);
      }
    }
  }

  /** Discard the rest of an unknown unidirectional stream. */
  // local
  /** @caps (!io !actors) */
  function drainLoop(c: q.Quicconn, sid: bigint): string {
    const r = q.quicStreamRecv(c, sid, 30000n);
    if (((r === null) || al_truthy(tail(r)))) {
      return sym("done");
    } else {
      return drainLoop(c, sid);
    }
  }

  /**
   * Discard QPACK encoder/decoder instructions (the dynamic table is disabled); the stream ending is
   * H3_CLOSED_CRITICAL_STREAM.
   */
  // local
  /** @caps (!io !actors) */
  function criticalDrain(c: q.Quicconn, sid: bigint): string {
    const r = q.quicStreamRecv(c, sid, 30000n);
    if (((r === null) || al_truthy(tail(r)))) {
      return criticalClosed(c);
    } else {
      return criticalDrain(c, sid);
    }
  }

  /**
   * Ask the connection owner to register a critical stream type; returns the H3 error code (0 = ok,
   * -1 when the owner did not answer).
   */
  // local
  /** @caps (!io !actors) */
  function claimType(owner: Pid<H3Ctl>, ty: bigint): bigint {
    const tag = sysTimeNs();
    send(owner, H3Claim(self(), tag, ty));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return -1n;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok")) {
        const tg = __xar_m.tag;
        const v = __xar_m.v;
        if ((tg === tag)) {
          return v;
        }
      }
      return null;
    }
  }

  /**
   * Peer unidirectional stream: dispatch on the stream type varint (at most 8 bytes; larger types
   * are unknown and drained); control and QPACK streams are registered with the owner first.
   */
  // local
  /** @caps (!io !actors) */
  function uniStream(c: q.Quicconn, sid: bigint, owner: Pid<H3Ctl>, buf: string, client: boolean): string {
    const ty = q.quicVlqDecode(buf, 0n);
    if (((ty === null) && (al_len(buf) >= 8n))) {
      return drainLoop(c, sid);
    } else if ((ty === null)) {
      const r = q.quicStreamRecv(c, sid, 30000n);
      if (((r === null) || (al_truthy(tail(r)) && (al_len(head(r)) === 0n)))) {
        return sym("closed");
      } else {
        return uniStream(c, sid, owner, (buf + head(r)), client);
      }
    } else if ((head(ty) > 3n)) {
      return drainLoop(c, sid);
    } else {
      const code = claimType(owner, head(ty));
      const rest = al_sub(buf, tail(ty), al_len(buf));
      if ((code < 0n)) {
        return sym("closed");
      } else if ((code > 0n)) {
        q.quicClose(c, code, "unidirectional stream not allowed");
        return sym("error");
      } else if ((head(ty) === 0n)) {
        return controlLoop(c, sid, rest, null, owner, client, -1n);
      } else {
        return criticalDrain(c, sid);
      }
    }
  }

  /** Largest request (frames as received) one stream may buffer before it is refused (16 MiB). */
  // local
  function maxRequestBytes(): bigint {
    return 16777216n;
  }

  /**
   * Default request-body bytes one server connection may buffer across all of its unfinished request
   * streams (16 MiB, the acr_h2 per-connection cap; acr-h3-start-opts sets another); without it a single peer
   * could pin up to 100 streams x 16 MiB, since QUIC keeps granting credit while each stream's reader consumes.
   */
  // local
  function connBodyBudget(): bigint {
    return 16777216n;
  }

  /**
   * Bytes each request stream buffers before charging the connection budget, and the reservation step
   * after that, so requests up to 64 KiB never message the connection actor.
   */
  // local
  function bodyQuantum(): bigint {
    return 65536n;
  }

  /**
   * Ask the connection actor to reserve n more buffered request bytes for this stream; nil when the
   * connection budget is exhausted or the actor does not answer.
   */
  // local
  /** @caps (!io !actors) */
  function reserve(owner: Pid<H3Ctl>, n: bigint): boolean {
    const tag = sysTimeNs();
    send(owner, H3Charge(self(), tag, n));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok")) {
        const tg = __xar_m.tag;
        const v = __xar_m.v;
        if ((tg === tag)) {
          return al_bool((v === 1n));
        }
      }
      return null;
    }
  }

  /**
   * Outcome of reading one request stream: the frames (nil on error, timeout, size limit or refusal),
   * the bytes reserved from the connection budget (to release) and whether the budget refused it.
   */
  export interface H3Body {
    readonly wire: string | null;
    readonly held: bigint;
    readonly refused: boolean;
  }

  /**
   * Server read-to-fin: past the free first quantum, buffered bytes are reserved from the connection
   * budget one quantum at a time, and a refusal stops buffering at once.
   */
  // local
  /** @caps (!io !actors) */
  function readRequest(c: q.Quicconn, sid: bigint, owner: Pid<H3Ctl>, acc: readonly string[], total: bigint, held: bigint, deadline: bigint): H3Body {
    const left = al_wrap(al_div(al_wrap((deadline - sysTimeNs())), 1000000n));
    if ((left <= 0n)) {
      return makeH3body(null, held, null);
    } else {
      const r = q.quicStreamRecv(c, sid, ((left < 5000n) ? left : 5000n));
      if ((r === null)) {
        return makeH3body(null, held, null);
      } else {
        const n = al_wrap((total + al_len(head(r))));
        const need = al_wrap((n - al_wrap((bodyQuantum() + held))));
        const grant = (
          (need <= 0n)
            ? 0n
            : al_wrap((bodyQuantum() * al_wrap(al_div(al_wrap((need + al_wrap((bodyQuantum() - 1n)))), bodyQuantum()))))
        );
        if ((n > maxRequestBytes())) {
          return makeH3body(null, held, null);
        } else if (((grant > 0n) && (!(al_truthy(reserve(owner, grant)))))) {
          return makeH3body(null, held, true);
        } else if (al_truthy(tail(r))) {
          return makeH3body(bytesConcat(reverse(cons(head(r), acc))), al_wrap((held + grant)), null);
        } else {
          return readRequest(c, sid, owner, cons(head(r), acc), n, al_wrap((held + grant)), deadline);
        }
      }
    }
  }

  /**
   * Discard the rest of a refused request stream until FIN, reset or the deadline: without
   * STOP_SENDING the peer keeps sending, and only reading returns that flow-control credit.
   */
  // local
  /** @caps (!io !actors) */
  function drainUntil(c: q.Quicconn, sid: bigint, deadline: bigint): string {
    const left = al_wrap(al_div(al_wrap((deadline - sysTimeNs())), 1000000n));
    if ((left <= 0n)) {
      return sym("drained");
    } else {
      const r = q.quicStreamRecv(c, sid, ((left < 5000n) ? left : 5000n));
      if (((r === null) || al_truthy(tail(r)))) {
        return sym("drained");
      } else {
        return drainUntil(c, sid, deadline);
      }
    }
  }

  /**
   * Request stream actor: read within the connection budget, release the reservation, run the
   * handler and write the response with FIN. A frame that may not appear on a request stream closes the
   * connection with its H3 error code; a malformed or oversized request resets the stream with
   * H3_MESSAGE_ERROR and a budget refusal with H3_EXCESSIVE_LOAD, then the rest is drained.
   * The !e parameter publishes the handler's capabilities, so calling it needs no dynamic dispatch.
   */
  // local
  /** @caps (!io !actors !e) */
  function requestActor(c: q.Quicconn, sid: bigint, owner: Pid<H3Ctl>, handler: ((a0: H3Request) => H3Response)): string {
    const deadline = al_wrap((sysTimeNs() + 30000000000n));
    const rd = readRequest(c, sid, owner, null, 0n, 0n, deadline);
    const _rel = (
      (h3bodyHeld(rd) > 0n)
        ? send(owner, H3Charge(self(), 0n, al_wrap((0n - h3bodyHeld(rd)))))
        : null
    );
    const wire = h3bodyWire(rd);
    const code = ((wire === null) ? 0n : requestFrameCode(wire, 0n, null));
    const req = (((wire === null) || (code > 0n)) ? null : h3ParseRequest(wire));
    if ((code > 0n)) {
      q.quicClose(c, code, "frame not allowed on request stream");
      return sym("error");
    } else if ((req === null)) {
      q.quicStreamReset(c, sid, (al_truthy(h3bodyRefused(rd)) ? 263n : 270n));
      if ((wire === null)) {
        return drainUntil(c, sid, deadline);
      } else {
        return sym("malformed");
      }
    } else {
      const resp = handler(req);
      q.quicStreamSend(c, sid, responseWire(resp, al_equal(h3requestMethod(req), "HEAD")), true);
      return sym("served");
    }
  }

  /**
   * Per-connection request-body accounting: the byte cap, the bytes currently reserved and each request
   * actor's share (released when its body is complete or the actor exits).
   */
  export interface H3Budget {
    readonly cap: bigint;
    readonly held: bigint;
    readonly charged: ReadonlyMap<Pid<H3Ack>, bigint>;
  }

  /**
   * Apply one H3Charge of n bytes from requester r (n <= 0 releases at most what r holds): returns
   * (reply . budget), reply 1 when granted and 0 when the cap would be exceeded.
   */
  // local
  function budgetStep(b: H3Budget, r: Pid<H3Ack>, n: bigint): [bigint, H3Budget] {
    const charged = h3budgetCharged(b);
    const held = h3budgetHeld(b);
    const have = al_map_get_or(charged, r, 0n);
    const d = ((n > 0n) ? ((al_wrap((held + n)) <= h3budgetCap(b)) ? n : 0n) : ((have < al_wrap((0n - n))) ? al_wrap((0n - have)) : n));
    const left = al_wrap((have + d));
    return cons(
      (((n <= 0n) || (d > 0n)) ? 1n : 0n),
      makeH3budget(
        h3budgetCap(b),
        al_wrap((held + d)),
        ((left > 0n) ? mapPut(charged, r, left) : (charged.has(r) ? mapDel(charged, r) : charged))
      )
    );
  }

  /** Release whatever an exited request actor p still held. */
  // local
  function budgetDrop(b: H3Budget, p: Pid<H3Ack>): H3Budget {
    const charged = h3budgetCharged(b);
    if (charged.has(p)) {
      return makeH3budget(h3budgetCap(b), al_wrap((h3budgetHeld(b) - charged.get(p))), mapDel(charged, p));
    } else {
      return b;
    }
  }

  /** Remove one entry from a request tracking map if present. */
  // local
  function untrack(active: ReadonlyMap<Pid<H3Ctl>, bigint>, p: Pid<H3Ctl>): ReadonlyMap<Pid<H3Ctl>, bigint> {
    if (active.has(p)) {
      return mapDel(active, p);
    } else {
      return active;
    }
  }

  /**
   * Wait for in-flight requests to finish (bounded), then close with H3_NO_ERROR. Budget requests keep
   * being answered so uploads already in flight can complete during the drain.
   */
  // local
  /** @caps (!io !actors) */
  function connDrain(c: q.Quicconn, active: ReadonlyMap<Pid<H3Ctl>, bigint>, deadline: bigint, bud: H3Budget): boolean {
    if (((al_len(mapKeys(active)) === 0n) || (sysTimeNs() >= deadline))) {
      return q.quicClose(c, 256n, "server shutdown");
    } else {
      const __xar_msg = recvTimeout(50n); // recv-match
      if (__xar_msg === null) {
        return connDrain(c, active, deadline, bud);
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          return connDrain(c, untrack(active, p), deadline, budgetDrop(bud, p));
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Charge")) {
          const reply = __xar_m.reply;
          const rtag = __xar_m.tag;
          const n = __xar_m.n;
          const r = budgetStep(bud, reply, n);
          if ((n > 0n)) {
            send(reply, H3Ok(rtag, head(r)));
          }
          return connDrain(c, active, deadline, tail(r));
        }
        return null;
      }
    }
  }

  /**
   * Per-connection server actor: control stream, request dispatch, critical unidirectional stream
   * registration (claimed types), the request-body budget and graceful GOAWAY shutdown.
   */
  // local
  /** @caps (!io !actors !e) */
  function serverConn(c: q.Quicconn, handler: ((a0: H3Request) => H3Response), ctlSid: bigint, tag: bigint, active: ReadonlyMap<Pid<H3Ctl>, bigint>, maxBidi: bigint, claimed: readonly bigint[], bud: H3Budget): string {
    const __xar_msg = recvTimeout(60000n); // recv-match
    if (__xar_msg === null) {
      return serverConn(c, handler, ctlSid, tag, active, maxBidi, claimed, bud);
    } else {
      const __xar_m = __xar_msg[1];
      if (false) {
        if ((tg === tag)) {
          if ((sid >= 0n)) {
            const me = self();
            const p = (
              ((sid & 2n) === 2n)
                ? spawn(
                  (() => {
                    return uniStream(c, sid, me, "", null);
                  }),
                  null
                )
                : spawn(
                  (() => {
                    return requestActor(c, sid, me, handler);
                  }),
                  null
                )
            );
            const ntag = sysTimeNs();
            monitor(p);
            q.quicAcceptStreamAsync(c, ntag, 1000n);
            return serverConn(c, handler, ctlSid, ntag, (((sid & 2n) === 2n) ? active : mapPut(active, p, sid)), (((sid & 2n) === 2n) ? maxBidi : ((sid > maxBidi) ? sid : maxBidi)), claimed, bud);
          } else {
            if ((!al_truthy(connOpen(c)))) {
              return sym("closed");
            } else {
              const ntag = sysTimeNs();
              q.quicAcceptStreamAsync(c, ntag, 1000n);
              return serverConn(c, handler, ctlSid, ntag, active, maxBidi, claimed, bud);
            }
          }
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Claim")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        const ty = __xar_m.ty;
        const code = h3UniCheck(claimed, ty);
        send(reply, H3Ok(rtag, code));
        return serverConn(c, handler, ctlSid, tag, active, maxBidi, ((code === 0n) ? cons(ty, claimed) : claimed), bud);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Charge")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        const n = __xar_m.n;
        const r = budgetStep(bud, reply, n);
        if ((n > 0n)) {
          send(reply, H3Ok(rtag, head(r)));
        }
        return serverConn(c, handler, ctlSid, tag, active, maxBidi, claimed, tail(r));
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        const reason = head(tail(tail(__xar_m)));
        if ((active.has(p) && (!(al_eq(reason, sym("normal")))))) {
          q.quicStreamReset(c, active.get(p), 258n);
        }
        return serverConn(c, handler, ctlSid, tag, untrack(active, p), maxBidi, claimed, budgetDrop(bud, p));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Stop")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        const goaway = ((maxBidi < 0n) ? 0n : al_wrap((maxBidi + 4n)));
        q.quicStreamSend(c, ctlSid, h3EncodeFrame(H3Goaway(goaway)), null);
        connDrain(c, active, al_wrap((sysTimeNs() + 5000000000n)), bud);
        send(reply, H3Ok(rtag, goaway));
        return sym("stopped");
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3GoawaySeen")) {
        return serverConn(c, handler, ctlSid, tag, active, maxBidi, claimed, bud);
      }
      return null;
    }
  }

  /** Per-connection actor entry: open the control stream, then serve with a request-body budget of cap bytes. */
  // local
  /** @caps (!io !actors !e) */
  function serverConnStart(c: q.Quicconn, handler: ((a0: H3Request) => H3Response), cap: bigint): string {
    const ctl = q.quicOpenStream(c, null);
    const tag = sysTimeNs();
    if ((ctl < 0n)) {
      q.quicClose(c, 259n, "cannot open control stream");
      return sym("error");
    } else {
      q.quicStreamSend(c, ctl, controlPreface(), null);
      q.quicAcceptStreamAsync(c, tag, 1000n);
      return serverConn(c, handler, ctl, tag, new Map(), -1n, null, makeH3budget(cap, 0n, new Map()));
    }
  }

  /** Ask every connection actor to shut down gracefully, all at once. */
  // local
  /** @caps !actors */
  function sendStops(ps: readonly Pid<H3Ctl>[], tag: bigint): boolean {
    if ((ps === null)) {
      return true;
    } else {
      send(head(ps), H3Stop(self(), tag));
      return sendStops(tail(ps), tag);
    }
  }

  /** Wait (bounded by deadline) until every connection actor acknowledged or exited. */
  // local
  /** @caps (!io !actors) */
  function awaitStops(ps: readonly Pid<H3Ctl>[], tag: bigint, deadline: bigint): boolean {
    const left = al_wrap(al_div(al_wrap((deadline - sysTimeNs())), 1000000n));
    if (((ps === null) || (left <= 0n))) {
      return al_bool((ps === null));
    } else {
      const __xar_msg = recvTimeout(left); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          return awaitStops(removePid(ps, p, null), tag, deadline);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok")) {
          const tg = __xar_m.tag;
          if ((tg === tag)) {
            return awaitStops(ps, tag, deadline);
          }
        }
        return null;
      }
    }
  }

  /** Remove a pid from a list. */
  // local
  function removePid(ps: readonly Pid<H3Ctl>[], p: Pid<H3Ctl>, acc: readonly Pid<H3Ctl>[]): readonly Pid<H3Ctl>[] {
    if ((ps === null)) {
      return reverse(acc);
    } else if (al_equal(head(ps), p)) {
      return removePid(tail(ps), p, acc);
    } else {
      return removePid(tail(ps), p, cons(head(ps), acc));
    }
  }

  /**
   * Acceptor actor: accept QUIC connections and spawn a server actor (request-body budget cap) for each
   * until stopped.
   */
  // local
  /** @caps (!io !actors !e) */
  function acceptor(l: q.Quiclistener, handler: ((a0: H3Request) => H3Response), tag: bigint, conns: readonly Pid<H3Ctl>[], cap: bigint): string {
    const __xar_msg = recvTimeout(60000n); // recv-match
    if (__xar_msg === null) {
      return acceptor(l, handler, tag, conns, cap);
    } else {
      const __xar_m = __xar_msg[1];
      if (false) {
        if ((tg === tag)) {
          const ntag = sysTimeNs();
          q.quicAcceptAsync(l, ntag, 1000n);
          if (al_truthy(pidp(p))) {
            const qc = q.makeQuicconn(p, null);
            const cp = spawn(
              (() => {
                return serverConnStart(qc, handler, cap);
              }),
              null
            );
            monitor(cp);
            return acceptor(l, handler, ntag, cons(cp, conns), cap);
          } else {
            return acceptor(l, handler, ntag, conns, cap);
          }
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        return acceptor(l, handler, tag, removePid(conns, p, null), cap);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Stop")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        {
          const tag2 = sysTimeNs();
          sendStops(conns, tag2);
          awaitStops(conns, tag2, al_wrap((sysTimeNs() + 20000000000n)));
        }
        q.quicListenerClose(l);
        send(reply, H3Ok(rtag, al_len(conns)));
        return sym("stopped");
      }
      return null;
    }
  }

  /**
   * Start an HTTP/3 server on 127.0.0.1-or-any host:port with an Ed25519 identity config, holding at most
   * max-buffered bytes of unfinished request bodies per connection (a request past it is refused with
   * H3_EXCESSIVE_LOAD, so it also bounds the largest request body).
   */
  /** @caps (!io !actors !fs-ro !e) */
  export function acrH3StartOpts(host: string, port: bigint, cfg: q.Quicconfig, handler: ((a0: H3Request) => H3Response), maxBuffered: bigint): H3Server | null {
    const l = q.quicListen(host, port, cfg);
    const cap = ((maxBuffered < 0n) ? 0n : maxBuffered);
    if ((l === null)) {
      return null;
    } else {
      const p = spawn(
        (() => {
          const tag = sysTimeNs();
          q.quicAcceptAsync(l, tag, 1000n);
          return acceptor(l, handler, tag, null, cap);
        }),
        null
      );
      return makeH3server(l, p, q.quicListenerPort(l));
    }
  }

  /** Start an HTTP/3 server with the default 16 MiB per-connection request-body budget. */
  /** @caps (!io !actors !fs-ro !e) */
  export function acrH3Start(host: string, port: bigint, cfg: q.Quicconfig, handler: ((a0: H3Request) => H3Response)): H3Server | null {
    return acrH3StartOpts(host, port, cfg, handler, connBodyBudget());
  }

  /** Bound UDP port of a server. */
  export function acrH3Port(s: H3Server): bigint {
    return h3serverPort(s);
  }

  /**
   * Gracefully stop: GOAWAY on every connection, drain in-flight requests, CONNECTION_CLOSE
   * with H3_NO_ERROR, then close the listener. Returns t once stopped.
   */
  /** @caps (!io !actors) */
  export function acrH3Stop(s: H3Server): boolean {
    const tag = sysTimeNs();
    send(h3serverPid(s), H3Stop(self(), tag));
    const __xar_msg = recvTimeout(30000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok")) {
        const tg = __xar_m.tag;
        if ((tg === tag)) {
          return true;
        }
      }
      return null;
    }
  }

  /**
   * Client helper actor: read server unidirectional streams (a server-initiated bidirectional stream is
   * H3_STREAM_CREATION_ERROR, RFC 9114 Section 6.1), register critical stream types and remember the
   * GOAWAY id (-1 = none, validated by control-next); once the QUIC connection is gone (negative accept reply, :DOWN
   * of the monitored QUIC actor, or a failed liveness check on the idle timeout) it stops polling.
   */
  // local
  /** @caps (!io !actors) */
  function clientCtl(c: q.Quicconn, tag: bigint, goaway: bigint, claimed: readonly bigint[]): string {
    const __xar_msg = recvTimeout(60000n); // recv-match
    if (__xar_msg === null) {
      if (al_truthy(connOpen(c))) {
        return clientCtl(c, tag, goaway, claimed);
      } else {
        return clientCtlClosed(goaway);
      }
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, q.quicconnPid(c))) {
          return clientCtlClosed(goaway);
        }
      }
      if (false) {
        if ((tg === tag)) {
          if (((sid < 0n) && (!al_truthy(connOpen(c))))) {
            return clientCtlClosed(goaway);
          } else if (((sid >= 0n) && ((sid & 2n) === 0n))) {
            q.quicClose(c, 259n, "server-initiated bidirectional stream");
            return clientCtlClosed(goaway);
          } else {
            const ntag = sysTimeNs();
            const me = self();
            if ((sid >= 0n)) {
              spawn(
                (() => {
                  return uniStream(c, sid, me, "", true);
                }),
                null
              );
            }
            q.quicAcceptStreamAsync(c, ntag, 1000n);
            return clientCtl(c, ntag, goaway, claimed);
          }
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Claim")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        const ty = __xar_m.ty;
        const code = h3UniCheck(claimed, ty);
        send(reply, H3Ok(rtag, code));
        return clientCtl(c, tag, goaway, ((code === 0n) ? cons(ty, claimed) : claimed));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3GoawaySeen")) {
        const id = __xar_m.id;
        if (((goaway >= 0n) && (id > goaway))) {
          q.quicClose(c, 264n, "GOAWAY id increased");
          return clientCtl(c, tag, goaway, claimed);
        } else {
          return clientCtl(c, tag, id, claimed);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Query")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, goaway));
        return clientCtl(c, tag, goaway, claimed);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Polling")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, 1n));
        return clientCtl(c, tag, goaway, claimed);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Stop")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, goaway));
        return sym("stopped");
      }
      return null;
    }
  }

  /**
   * Client helper after the QUIC connection closed: answer queries without polling the connection and
   * exit on H3Stop or after 60 s without messages.
   */
  // local
  /** @caps !actors */
  function clientCtlClosed(goaway: bigint): string {
    const __xar_msg = recvTimeout(60000n); // recv-match
    if (__xar_msg === null) {
      return sym("closed");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3GoawaySeen")) {
        const id = __xar_m.id;
        return clientCtlClosed(((goaway < 0n) ? id : goaway));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Claim")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, 0n));
        return clientCtlClosed(goaway);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Query")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, goaway));
        return clientCtlClosed(goaway);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Polling")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, 0n));
        return clientCtlClosed(goaway);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Stop")) {
        const reply = __xar_m.reply;
        const rtag = __xar_m.tag;
        send(reply, H3Ok(rtag, goaway));
        return sym("closed");
      }
      return null;
    }
  }

  /** Connect to an HTTP/3 server: QUIC handshake (ALPN from cfg), control stream with SETTINGS. */
  /** @caps (!io !actors !fs-ro) */
  export function acrH3Connect(host: string, port: bigint, cfg: q.Quicconfig, tmo: bigint): H3Client | null {
    const c = q.quicConnect(host, port, cfg, tmo);
    if ((c === null)) {
      return null;
    } else {
      const ctl = q.quicOpenStream(c, null);
      if (((ctl < 0n) || (!(al_truthy(q.quicStreamSend(c, ctl, controlPreface(), null)))))) {
        q.quicClose(c, 258n, "control stream");
        return null;
      } else {
        const p = spawn(
          (() => {
            const tag = sysTimeNs();
            monitor(q.quicconnPid(c));
            q.quicAcceptStreamAsync(c, tag, 1000n);
            return clientCtl(c, tag, -1n, null);
          }),
          null
        );
        return makeH3client(c, ctl, p, host);
      }
    }
  }

  /** GOAWAY stream id received from the server, or -1 when none arrived yet. */
  /** @caps (!io !actors) */
  export function acrH3Goaway(cl: H3Client): bigint {
    const tag = sysTimeNs();
    send(h3clientCtl(cl), H3Query(self(), tag));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return -1n;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok")) {
        const tg = __xar_m.tag;
        const v = __xar_m.v;
        if ((tg === tag)) {
          return v;
        }
      }
      return null;
    }
  }

  /**
   * Diagnostic hook: 1 while the client helper still polls the QUIC connection for peer streams, 0
   * once it noticed the connection is gone, -1 when the helper does not answer.
   */
  /** @caps (!io !actors) */
  export function acrH3ClientPolling(cl: H3Client): bigint {
    const tag = sysTimeNs();
    send(h3clientCtl(cl), H3Polling(self(), tag));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return -1n;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok")) {
        const tg = __xar_m.tag;
        const v = __xar_m.v;
        if ((tg === tag)) {
          return v;
        }
      }
      return null;
    }
  }

  /**
   * Send one request on a new bidirectional stream and wait up to tmo ms for the full response.
   * Returns nil after GOAWAY, on stream errors, malformed responses or timeout; a frame that may not
   * appear on a request stream also closes the connection with its H3 error code.
   */
  /** @caps (!io !actors) */
  export function acrH3Request(cl: H3Client, method: string, path: string, headers: readonly [string, string][], body: string, tmo: bigint): H3Response | null {
    if ((acrH3Goaway(cl) >= 0n)) {
      return null;
    } else {
      const c = h3clientConn(cl);
      const sid = q.quicOpenStream(c, true);
      const fields = append(
        [
          cons(":method", method),
          cons(":scheme", "https"),
          cons(":authority", h3clientHost(cl)),
          cons(":path", path)
        ],
        userHeaders(lowerHeaders(headers, null), null),
        ((al_len(body) > 0n) ? [cons("content-length", al_str(al_len(body)))] : null)
      );
      const wire = h3EncodeFrames(cons(H3Headers(qpackEncodeFieldSection(fields)), dataFrames(body, 0n, null)));
      if (((sid < 0n) || (!(al_truthy(q.quicStreamSend(c, sid, wire, true)))))) {
        return null;
      } else {
        const resp = readToFin(c, sid, null, 0n, 67108864n, al_wrap((sysTimeNs() + al_wrap((tmo * 1000000n)))));
        const code = ((resp === null) ? 0n : requestFrameCode(resp, 0n, true));
        if ((resp === null)) {
          return null;
        } else if ((code > 0n)) {
          q.quicClose(c, code, "frame not allowed on request stream");
          return null;
        } else {
          return h3ParseResponse(resp, al_equal(method, "HEAD"));
        }
      }
    }
  }

  /** Close the client: GOAWAY on the control stream, then CONNECTION_CLOSE with H3_NO_ERROR. */
  /** @caps (!io !actors) */
  export function acrH3Close(cl: H3Client): boolean {
    const c = h3clientConn(cl);
    const tag = sysTimeNs();
    q.quicStreamSend(c, h3clientCtlSid(cl), h3EncodeFrame(H3Goaway(0n)), null);
    send(h3clientCtl(cl), H3Stop(self(), tag));
    {
      const __xar_msg = recvTimeout(2000n); // recv-match
      if (__xar_msg === null) {
        null;
      } else {
        const __xar_m = __xar_msg[1];
        if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "H3Ok") &&
          ((tg) => (tg === tag))(__xar_m.tag))) {
          const tg = __xar_m.tag;
          true;
        }
      }
    }
    return q.quicClose(c, 256n, "client done");
  }

}

