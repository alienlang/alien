// [Alien pure view (js) | 113 fns, 7 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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

// module acr_h3_qpack

// export: qpackentry, make-qpackentry, qpackentry-abs-idx, qpackentry-name, qpackentry-value, qpackentry-size, qpacksecref, make-qpacksecref, qpacksecref-ric, qpacksecref-min-ref, qpacktable, make-qpacktable, qpacktable-max-cap, qpacktable-peer-max-cap, qpacktable-cap, qpacktable-size, qpacktable-insert-count, qpacktable-dropped-count, qpacktable-known-received, qpacktable-max-blocked, qpacktable-entries, qpacktable-unacked, qpacktable-unacked-count, qpacktable-huff, qpackstreamres, qpackstreamres-tbl, qpackstreamres-rest, qpackstreamres-err, qpackencres, qpackencres-tbl, qpackencres-enc-insts, qpackencres-block, qpackencres-ric, qpackdecres, qpackdecres-status, qpackdecres-fields, qpackdecres-ric, qpackdecres-err, qpack-static-count, qpack-static-name, qpack-static-val, qpack-static-entry, qpack-static-find, qpack-encode-int, qpack-decode-int, qpack-encode-str, qpack-decode-str, qpack-entry-size, qpack-table-new, qpack-table-new-encoder, qpack-table-set-cap, qpack-table-insert, qpack-table-get-abs, qpack-table-find, qpack-table-blocked-count, qpack-encode-ric, qpack-decode-ric, qpack-enc-set-cap, qpack-enc-insert-name-ref, qpack-enc-insert-literal, qpack-enc-duplicate, qpack-enc-section-ack, qpack-enc-stream-cancel, qpack-enc-ic-inc, qpack-enc-stream-need, qpack-apply-encoder-stream, qpack-apply-decoder-stream, qpack-encode-field-section-static, qpack-decode-field-section-static, qpack-encode-section-dyn, qpack-encode-section-stream, qpack-decode-section-dyn

// import acr_huff as huff

// import result as res

/** Largest prefix integer accepted (2^53 - 1) so arithmetic never overflows 61-bit fixnums. */
// local
/** @returns {bigint} */
function acr_h3_qpack__qintMax() {
  return 9007199254740991n;
}

/** Maximum uncompressed field section size (RFC 9114 Section 4.2.2) and field line count. */
// local
/** @returns {bigint} */
function acr_h3_qpack__maxFieldSectionSize() {
  return 65536n;
}

// local
/** @returns {bigint} */
function acr_h3_qpack__maxFieldLines() {
  return 1024n;
}

/** Hard ceiling on dynamic table capacity to prevent unbounded memory claims. */
// local
/** @returns {bigint} */
function acr_h3_qpack__hardMaxTableCap() {
  return 65536n;
}

/** Maximum tracked unacknowledged dynamic field sections per connection (RFC 9204 DoS bound). */
// local
/** @returns {bigint} */
function acr_h3_qpack__maxUnackedSections() {
  return 256n;
}

/** Emit the continuation bytes of a prefix integer, 7 bits at a time. */
// local
/** @param {bigint} v @param {readonly string[]} acc @returns {string} */
function acr_h3_qpack__qintTail(v, acc) {
  if ((v < 128n)) {
    return bytesConcat(reverse(cons(bytesByte(v), acc)));
  } else {
    return acr_h3_qpack__qintTail((v >> 7n), cons(bytesByte((128n | (v & 127n))), acc));
  }
}

/** Encode v with an n-bit prefix (clamped to 1..8, v >= 0); flags supplies the bits above the prefix. */
/** @param {bigint} flags @param {bigint} n @param {bigint} v @returns {string} */
function acr_h3_qpack__qpackEncodeInt(flags, n, v) {
  const nb = ((n < 1n) ? 1n : ((n > 8n) ? 8n : n));
  const val = ((v < 0n) ? 0n : v);
  const maxp = al_wrap((al_wrap((1n << (nb & 63n))) - 1n));
  const fmask = (flags & (255n ^ maxp));
  if ((val < maxp)) {
    return bytesByte((fmask | val));
  } else {
    return (bytesByte((fmask | maxp)) + acr_h3_qpack__qintTail(al_wrap((val - maxp)), null));
  }
}

/** Fold continuation bytes, rejecting shifts beyond 49 bits and values above qint-max. */
// local
/** @param {string} s @param {bigint} off @param {bigint} acc @param {bigint} shift @returns {([bigint, bigint] | null)} */
function acr_h3_qpack__qintLoop(s, off, acc, shift) {
  if (((off >= al_len(s)) || (shift > 49n))) {
    return null;
  } else if ((al_at(s, off) < 128n)) {
    const v = al_wrap((acc + al_wrap((al_at(s, off) << (shift & 63n)))));
    if (((v < 0n) || (v > acr_h3_qpack__qintMax()))) {
      return null;
    } else {
      return cons(v, al_wrap((off + 1n)));
    }
  } else {
    return acr_h3_qpack__qintLoop(s, al_wrap((off + 1n)), al_wrap((acc + al_wrap(((al_at(s, off) & 127n) << (shift & 63n))))), al_wrap((shift + 7n)));
  }
}

/** Decode an n-bit prefix integer at off as (value . next-offset), or nil when truncated/oversized. */
/** @param {string} s @param {bigint} off @param {bigint} n @returns {([bigint, bigint] | null)} */
function acr_h3_qpack__qpackDecodeInt(s, off, n) {
  if (((off < 0n) || (off >= al_len(s)) || (n < 1n) || (n > 8n))) {
    return null;
  } else {
    const maxp = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
    const v = (al_at(s, off) & maxp);
    if ((v < maxp)) {
      return cons(v, al_wrap((off + 1n)));
    } else {
      return acr_h3_qpack__qintLoop(s, al_wrap((off + 1n)), maxp, 0n);
    }
  }
}

/**
 * Encode a string literal with an n-bit length prefix under flags, optionally using Huffman coding
 * when use-huff is set and the Huffman form is strictly shorter than raw bytes.
 */
/** @param {bigint} flags @param {bigint} n @param {string} s @param {boolean} useHuff @param {(huff.Hufftable | null)} ht @returns {string} */
function acr_h3_qpack__qpackEncodeStr(flags, n, s, useHuff, ht) {
  if ((al_truthy(useHuff) && (!(ht === null)) && (al_len(s) > 0n))) {
    const hs = huff.acrHuffEncodeWith(ht, s);
    if ((al_len(hs) < al_len(s))) {
      return (acr_h3_qpack__qpackEncodeInt((flags | al_wrap((1n << (n & 63n)))), n, al_len(hs)) + hs);
    } else {
      return (acr_h3_qpack__qpackEncodeInt(flags, n, al_len(s)) + s);
    }
  } else {
    return (acr_h3_qpack__qpackEncodeInt(flags, n, al_len(s)) + s);
  }
}

/**
 * Decode a string literal whose H bit is bit n of the first byte, enforcing max-out decoded bytes.
 * Rejects Huffman strings when allow-huff is nil, and rejects invalid RFC 7541 padding/EOS when t.
 */
/** @param {string} s @param {bigint} off @param {bigint} n @param {boolean} allowHuff @param {(huff.Hufftable | null)} ht @param {bigint} maxOut @returns {([string, bigint] | null)} */
function acr_h3_qpack__qpackDecodeStr(s, off, n, allowHuff, ht, maxOut) {
  if (((off < 0n) || (off >= al_len(s)) || (n < 1n) || (n > 7n))) {
    return null;
  } else {
    const hbit = al_bool((!((al_at(s, off) & al_wrap((1n << (n & 63n)))) === 0n)));
    if ((al_truthy(hbit) && (!al_truthy(allowHuff)))) {
      return null;
    } else {
      const r = acr_h3_qpack__qpackDecodeInt(s, off, n);
      if (((r === null) || (head(r) < 0n) || (head(r) > al_wrap((al_len(s) - tail(r)))))) {
        return null;
      } else {
        const start = tail(r);
        const end = al_wrap((start + head(r)));
        if ((!al_truthy(hbit))) {
          if ((head(r) > maxOut)) {
            return null;
          } else {
            return cons(al_sub(s, start, end), end);
          }
        } else {
          const tbl = ((ht === null) ? huff.acrHuffBuildTable() : ht);
          const __xar_m = huff.acrHuffDecodeRangeWith(tbl, s, start, end, maxOut);
          if (false) {
            return cons(v, end);
          }
          if (false) {
            return null;
          }
          return null;
        }
      }
    }
  }
}

/** Number of RFC 9204 static table entries. */
/** @returns {bigint} */
function acr_h3_qpack__qpackStaticCount() {
  return 99n;
}

/** Zero-allocation O(1) lookup of static table field name for indices 0..49. */
// local
/** @param {bigint} i @returns {string} */
function acr_h3_qpack__stNameLo(i) {
  switch (i) {
    case 0n:
    {
      return ":authority";
    }
    case 1n:
    {
      return ":path";
    }
    case 2n:
    {
      return "age";
    }
    case 3n:
    {
      return "content-disposition";
    }
    case 4n:
    {
      return "content-length";
    }
    case 5n:
    {
      return "cookie";
    }
    case 6n:
    {
      return "date";
    }
    case 7n:
    {
      return "etag";
    }
    case 8n:
    {
      return "if-modified-since";
    }
    case 9n:
    {
      return "if-none-match";
    }
    case 10n:
    {
      return "last-modified";
    }
    case 11n:
    {
      return "link";
    }
    case 12n:
    {
      return "location";
    }
    case 13n:
    {
      return "referer";
    }
    case 14n:
    {
      return "set-cookie";
    }
    case 15n:
    {
      return ":method";
    }
    case 16n:
    {
      return ":method";
    }
    case 17n:
    {
      return ":method";
    }
    case 18n:
    {
      return ":method";
    }
    case 19n:
    {
      return ":method";
    }
    case 20n:
    {
      return ":method";
    }
    case 21n:
    {
      return ":method";
    }
    case 22n:
    {
      return ":scheme";
    }
    case 23n:
    {
      return ":scheme";
    }
    case 24n:
    {
      return ":status";
    }
    case 25n:
    {
      return ":status";
    }
    case 26n:
    {
      return ":status";
    }
    case 27n:
    {
      return ":status";
    }
    case 28n:
    {
      return ":status";
    }
    case 29n:
    {
      return "accept";
    }
    case 30n:
    {
      return "accept";
    }
    case 31n:
    {
      return "accept-encoding";
    }
    case 32n:
    {
      return "accept-ranges";
    }
    case 33n:
    {
      return "access-control-allow-headers";
    }
    case 34n:
    {
      return "access-control-allow-headers";
    }
    case 35n:
    {
      return "access-control-allow-origin";
    }
    case 36n:
    {
      return "cache-control";
    }
    case 37n:
    {
      return "cache-control";
    }
    case 38n:
    {
      return "cache-control";
    }
    case 39n:
    {
      return "cache-control";
    }
    case 40n:
    {
      return "cache-control";
    }
    case 41n:
    {
      return "cache-control";
    }
    case 42n:
    {
      return "content-encoding";
    }
    case 43n:
    {
      return "content-encoding";
    }
    case 44n:
    {
      return "content-type";
    }
    case 45n:
    {
      return "content-type";
    }
    case 46n:
    {
      return "content-type";
    }
    case 47n:
    {
      return "content-type";
    }
    case 48n:
    {
      return "content-type";
    }
    case 49n:
    {
      return "content-type";
    }
    default:
    {
      return "";
    }
  }
}

/** Zero-allocation O(1) lookup of static table field name for indices 50..98. */
// local
/** @param {bigint} i @returns {string} */
function acr_h3_qpack__stNameHi(i) {
  switch (i) {
    case 50n:
    {
      return "content-type";
    }
    case 51n:
    {
      return "content-type";
    }
    case 52n:
    {
      return "content-type";
    }
    case 53n:
    {
      return "content-type";
    }
    case 54n:
    {
      return "content-type";
    }
    case 55n:
    {
      return "range";
    }
    case 56n:
    {
      return "strict-transport-security";
    }
    case 57n:
    {
      return "strict-transport-security";
    }
    case 58n:
    {
      return "strict-transport-security";
    }
    case 59n:
    {
      return "vary";
    }
    case 60n:
    {
      return "vary";
    }
    case 61n:
    {
      return "x-content-type-options";
    }
    case 62n:
    {
      return "x-xss-protection";
    }
    case 63n:
    {
      return ":status";
    }
    case 64n:
    {
      return ":status";
    }
    case 65n:
    {
      return ":status";
    }
    case 66n:
    {
      return ":status";
    }
    case 67n:
    {
      return ":status";
    }
    case 68n:
    {
      return ":status";
    }
    case 69n:
    {
      return ":status";
    }
    case 70n:
    {
      return ":status";
    }
    case 71n:
    {
      return ":status";
    }
    case 72n:
    {
      return "accept-language";
    }
    case 73n:
    {
      return "access-control-allow-credentials";
    }
    case 74n:
    {
      return "access-control-allow-credentials";
    }
    case 75n:
    {
      return "access-control-allow-headers";
    }
    case 76n:
    {
      return "access-control-allow-methods";
    }
    case 77n:
    {
      return "access-control-allow-methods";
    }
    case 78n:
    {
      return "access-control-allow-methods";
    }
    case 79n:
    {
      return "access-control-expose-headers";
    }
    case 80n:
    {
      return "access-control-request-headers";
    }
    case 81n:
    {
      return "access-control-request-method";
    }
    case 82n:
    {
      return "access-control-request-method";
    }
    case 83n:
    {
      return "alt-svc";
    }
    case 84n:
    {
      return "authorization";
    }
    case 85n:
    {
      return "content-security-policy";
    }
    case 86n:
    {
      return "early-data";
    }
    case 87n:
    {
      return "expect-ct";
    }
    case 88n:
    {
      return "forwarded";
    }
    case 89n:
    {
      return "if-range";
    }
    case 90n:
    {
      return "origin";
    }
    case 91n:
    {
      return "purpose";
    }
    case 92n:
    {
      return "server";
    }
    case 93n:
    {
      return "timing-allow-origin";
    }
    case 94n:
    {
      return "upgrade-insecure-requests";
    }
    case 95n:
    {
      return "user-agent";
    }
    case 96n:
    {
      return "x-forwarded-for";
    }
    case 97n:
    {
      return "x-frame-options";
    }
    case 98n:
    {
      return "x-frame-options";
    }
    default:
    {
      return "";
    }
  }
}

/** Zero-allocation O(1) lookup of static table field value for indices 0..49. */
// local
/** @param {bigint} i @returns {string} */
function acr_h3_qpack__stValLo(i) {
  switch (i) {
    case 1n:
    {
      return "/";
    }
    case 2n:
    {
      return "0";
    }
    case 4n:
    {
      return "0";
    }
    case 15n:
    {
      return "CONNECT";
    }
    case 16n:
    {
      return "DELETE";
    }
    case 17n:
    {
      return "GET";
    }
    case 18n:
    {
      return "HEAD";
    }
    case 19n:
    {
      return "OPTIONS";
    }
    case 20n:
    {
      return "POST";
    }
    case 21n:
    {
      return "PUT";
    }
    case 22n:
    {
      return "http";
    }
    case 23n:
    {
      return "https";
    }
    case 24n:
    {
      return "103";
    }
    case 25n:
    {
      return "200";
    }
    case 26n:
    {
      return "304";
    }
    case 27n:
    {
      return "404";
    }
    case 28n:
    {
      return "503";
    }
    case 29n:
    {
      return "*/*";
    }
    case 30n:
    {
      return "application/dns-message";
    }
    case 31n:
    {
      return "gzip, deflate, br";
    }
    case 32n:
    {
      return "bytes";
    }
    case 33n:
    {
      return "cache-control";
    }
    case 34n:
    {
      return "content-type";
    }
    case 35n:
    {
      return "*";
    }
    case 36n:
    {
      return "max-age=0";
    }
    case 37n:
    {
      return "max-age=2592000";
    }
    case 38n:
    {
      return "max-age=604800";
    }
    case 39n:
    {
      return "no-cache";
    }
    case 40n:
    {
      return "no-store";
    }
    case 41n:
    {
      return "public, max-age=31536000";
    }
    case 42n:
    {
      return "br";
    }
    case 43n:
    {
      return "gzip";
    }
    case 44n:
    {
      return "application/dns-message";
    }
    case 45n:
    {
      return "application/javascript";
    }
    case 46n:
    {
      return "application/json";
    }
    case 47n:
    {
      return "application/x-www-form-urlencoded";
    }
    case 48n:
    {
      return "image/gif";
    }
    case 49n:
    {
      return "image/jpeg";
    }
    default:
    {
      return "";
    }
  }
}

/** Zero-allocation O(1) lookup of static table field value for indices 50..98. */
// local
/** @param {bigint} i @returns {string} */
function acr_h3_qpack__stValHi(i) {
  switch (i) {
    case 50n:
    {
      return "image/png";
    }
    case 51n:
    {
      return "text/css";
    }
    case 52n:
    {
      return "text/html; charset=utf-8";
    }
    case 53n:
    {
      return "text/plain";
    }
    case 54n:
    {
      return "text/plain;charset=utf-8";
    }
    case 55n:
    {
      return "bytes=0-";
    }
    case 56n:
    {
      return "max-age=31536000";
    }
    case 57n:
    {
      return "max-age=31536000; includesubdomains";
    }
    case 58n:
    {
      return "max-age=31536000; includesubdomains; preload";
    }
    case 59n:
    {
      return "accept-encoding";
    }
    case 60n:
    {
      return "origin";
    }
    case 61n:
    {
      return "nosniff";
    }
    case 62n:
    {
      return "1; mode=block";
    }
    case 63n:
    {
      return "100";
    }
    case 64n:
    {
      return "204";
    }
    case 65n:
    {
      return "206";
    }
    case 66n:
    {
      return "302";
    }
    case 67n:
    {
      return "400";
    }
    case 68n:
    {
      return "403";
    }
    case 69n:
    {
      return "421";
    }
    case 70n:
    {
      return "425";
    }
    case 71n:
    {
      return "500";
    }
    case 73n:
    {
      return "FALSE";
    }
    case 74n:
    {
      return "TRUE";
    }
    case 75n:
    {
      return "*";
    }
    case 76n:
    {
      return "get";
    }
    case 77n:
    {
      return "get, post, options";
    }
    case 78n:
    {
      return "options";
    }
    case 79n:
    {
      return "content-length";
    }
    case 80n:
    {
      return "content-type";
    }
    case 81n:
    {
      return "get";
    }
    case 82n:
    {
      return "post";
    }
    case 83n:
    {
      return "clear";
    }
    case 85n:
    {
      return "script-src 'none'; object-src 'none'; base-uri 'none'";
    }
    case 86n:
    {
      return "1";
    }
    case 91n:
    {
      return "prefetch";
    }
    case 93n:
    {
      return "*";
    }
    case 94n:
    {
      return "1";
    }
    case 97n:
    {
      return "deny";
    }
    case 98n:
    {
      return "sameorigin";
    }
    default:
    {
      return "";
    }
  }
}

/** Static table field name for index i (0..98). */
/** @param {bigint} i @returns {string} */
function acr_h3_qpack__qpackStaticName(i) {
  if ((i < 50n)) {
    return acr_h3_qpack__stNameLo(i);
  } else {
    return acr_h3_qpack__stNameHi(i);
  }
}

/** Static table field value for index i (0..98). */
/** @param {bigint} i @returns {string} */
function acr_h3_qpack__qpackStaticVal(i) {
  if ((i < 50n)) {
    return acr_h3_qpack__stValLo(i);
  } else {
    return acr_h3_qpack__stValHi(i);
  }
}

/** Static table entry i (0..98) as (name . value). */
/** @param {bigint} i @returns {[string, string]} */
function acr_h3_qpack__qpackStaticEntry(i) {
  return cons(acr_h3_qpack__qpackStaticName(i), acr_h3_qpack__qpackStaticVal(i));
}

/** Match a single static index against optional value. */
// local
/** @param {bigint} idx @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__stMatchOne(idx, value, wantValue) {
  if (((!al_truthy(wantValue)) || al_equal(acr_h3_qpack__qpackStaticVal(idx), value))) {
    return idx;
  } else {
    return -1n;
  }
}

/** Scan a small contiguous static-table range [lo..hi] for an exact value match (returns lo immediately when not want-value). */
// local
/** @param {bigint} lo @param {bigint} hi @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__stMatchSpan(lo, hi, value, wantValue) {
  if ((!al_truthy(wantValue))) {
    return lo;
  } else if ((lo > hi)) {
    return -1n;
  } else if (al_equal(acr_h3_qpack__qpackStaticVal(lo), value)) {
    return lo;
  } else {
    return acr_h3_qpack__stMatchSpan(al_wrap((lo + 1n)), hi, value, wantValue);
  }
}

/** O(1) dispatch for static pseudo-headers (`:` = 58). */
// local
/** @param {string} name @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__stFindColon(name, value, wantValue) {
  if (al_equal(name, ":status")) {
    if ((!al_truthy(wantValue))) {
      return 24n;
    } else {
      const r = acr_h3_qpack__stMatchSpan(24n, 28n, value, true);
      if ((r >= 0n)) {
        return r;
      } else {
        return acr_h3_qpack__stMatchSpan(63n, 71n, value, true);
      }
    }
  } else if (al_equal(name, ":method")) {
    return acr_h3_qpack__stMatchSpan(15n, 21n, value, wantValue);
  } else if (al_equal(name, ":path")) {
    return acr_h3_qpack__stMatchOne(1n, value, wantValue);
  } else if (al_equal(name, ":scheme")) {
    return acr_h3_qpack__stMatchSpan(22n, 23n, value, wantValue);
  } else if (al_equal(name, ":authority")) {
    return acr_h3_qpack__stMatchOne(0n, value, wantValue);
  } else {
    return -1n;
  }
}

/** O(1) dispatch for static headers starting with 'a' (97). */
// local
/** @param {string} name @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__stFindA(name, value, wantValue) {
  if (al_equal(name, "accept")) {
    return acr_h3_qpack__stMatchSpan(29n, 30n, value, wantValue);
  } else if (al_equal(name, "accept-encoding")) {
    return acr_h3_qpack__stMatchOne(31n, value, wantValue);
  } else if (al_equal(name, "accept-ranges")) {
    return acr_h3_qpack__stMatchOne(32n, value, wantValue);
  } else if (al_equal(name, "accept-language")) {
    return acr_h3_qpack__stMatchOne(72n, value, wantValue);
  } else if (al_equal(name, "age")) {
    return acr_h3_qpack__stMatchOne(2n, value, wantValue);
  } else if (al_equal(name, "alt-svc")) {
    return acr_h3_qpack__stMatchOne(83n, value, wantValue);
  } else if (al_equal(name, "authorization")) {
    return acr_h3_qpack__stMatchOne(84n, value, wantValue);
  } else if (al_equal(name, "access-control-allow-origin")) {
    return acr_h3_qpack__stMatchOne(35n, value, wantValue);
  } else if (al_equal(name, "access-control-allow-headers")) {
    if ((!al_truthy(wantValue))) {
      return 33n;
    } else {
      const r = acr_h3_qpack__stMatchSpan(33n, 34n, value, true);
      if ((r >= 0n)) {
        return r;
      } else {
        return acr_h3_qpack__stMatchOne(75n, value, true);
      }
    }
  } else if (al_equal(name, "access-control-allow-credentials")) {
    return acr_h3_qpack__stMatchSpan(73n, 74n, value, wantValue);
  } else if (al_equal(name, "access-control-allow-methods")) {
    return acr_h3_qpack__stMatchSpan(76n, 78n, value, wantValue);
  } else if (al_equal(name, "access-control-expose-headers")) {
    return acr_h3_qpack__stMatchOne(79n, value, wantValue);
  } else if (al_equal(name, "access-control-request-headers")) {
    return acr_h3_qpack__stMatchOne(80n, value, wantValue);
  } else if (al_equal(name, "access-control-request-method")) {
    return acr_h3_qpack__stMatchSpan(81n, 82n, value, wantValue);
  } else {
    return -1n;
  }
}

/** O(1) dispatch for static headers starting with 'c' (99). */
// local
/** @param {string} name @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__stFindC(name, value, wantValue) {
  if (al_equal(name, "content-type")) {
    if ((!al_truthy(wantValue))) {
      return 44n;
    } else if ((al_len(value) === 0n)) {
      return -1n;
    } else {
      switch (al_at(value, 0n)) {
        case 97n:
        {
          return acr_h3_qpack__stMatchSpan(44n, 47n, value, true);
        }
        case 105n:
        {
          return acr_h3_qpack__stMatchSpan(48n, 50n, value, true);
        }
        case 116n:
        {
          return acr_h3_qpack__stMatchSpan(51n, 54n, value, true);
        }
        default:
        {
          return -1n;
        }
      }
    }
  } else if (al_equal(name, "content-length")) {
    return acr_h3_qpack__stMatchOne(4n, value, wantValue);
  } else if (al_equal(name, "cache-control")) {
    return acr_h3_qpack__stMatchSpan(36n, 41n, value, wantValue);
  } else if (al_equal(name, "content-encoding")) {
    return acr_h3_qpack__stMatchSpan(42n, 43n, value, wantValue);
  } else if (al_equal(name, "cookie")) {
    return acr_h3_qpack__stMatchOne(5n, value, wantValue);
  } else if (al_equal(name, "content-disposition")) {
    return acr_h3_qpack__stMatchOne(3n, value, wantValue);
  } else if (al_equal(name, "content-security-policy")) {
    return acr_h3_qpack__stMatchOne(85n, value, wantValue);
  } else {
    return -1n;
  }
}

/** Find first static table entry matching name (and value when want-value) in O(1), or -1. */
/** @param {string} name @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__qpackStaticFind(name, value, wantValue) {
  if ((al_len(name) === 0n)) {
    return -1n;
  } else {
    switch (al_at(name, 0n)) {
      case 58n:
      {
        return acr_h3_qpack__stFindColon(name, value, wantValue);
      }
      case 97n:
      {
        return acr_h3_qpack__stFindA(name, value, wantValue);
      }
      case 99n:
      {
        return acr_h3_qpack__stFindC(name, value, wantValue);
      }
      case 100n:
      {
        if (al_equal(name, "date")) {
          return acr_h3_qpack__stMatchOne(6n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 101n:
      {
        if (al_equal(name, "etag")) {
          return acr_h3_qpack__stMatchOne(7n, value, wantValue);
        } else if (al_equal(name, "early-data")) {
          return acr_h3_qpack__stMatchOne(86n, value, wantValue);
        } else if (al_equal(name, "expect-ct")) {
          return acr_h3_qpack__stMatchOne(87n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 102n:
      {
        if (al_equal(name, "forwarded")) {
          return acr_h3_qpack__stMatchOne(88n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 105n:
      {
        if (al_equal(name, "if-modified-since")) {
          return acr_h3_qpack__stMatchOne(8n, value, wantValue);
        } else if (al_equal(name, "if-none-match")) {
          return acr_h3_qpack__stMatchOne(9n, value, wantValue);
        } else if (al_equal(name, "if-range")) {
          return acr_h3_qpack__stMatchOne(89n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 108n:
      {
        if (al_equal(name, "last-modified")) {
          return acr_h3_qpack__stMatchOne(10n, value, wantValue);
        } else if (al_equal(name, "link")) {
          return acr_h3_qpack__stMatchOne(11n, value, wantValue);
        } else if (al_equal(name, "location")) {
          return acr_h3_qpack__stMatchOne(12n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 111n:
      {
        if (al_equal(name, "origin")) {
          return acr_h3_qpack__stMatchOne(90n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 112n:
      {
        if (al_equal(name, "purpose")) {
          return acr_h3_qpack__stMatchOne(91n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 114n:
      {
        if (al_equal(name, "referer")) {
          return acr_h3_qpack__stMatchOne(13n, value, wantValue);
        } else if (al_equal(name, "range")) {
          return acr_h3_qpack__stMatchOne(55n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 115n:
      {
        if (al_equal(name, "set-cookie")) {
          return acr_h3_qpack__stMatchOne(14n, value, wantValue);
        } else if (al_equal(name, "strict-transport-security")) {
          return acr_h3_qpack__stMatchSpan(56n, 58n, value, wantValue);
        } else if (al_equal(name, "server")) {
          return acr_h3_qpack__stMatchOne(92n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 116n:
      {
        if (al_equal(name, "timing-allow-origin")) {
          return acr_h3_qpack__stMatchOne(93n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 117n:
      {
        if (al_equal(name, "upgrade-insecure-requests")) {
          return acr_h3_qpack__stMatchOne(94n, value, wantValue);
        } else if (al_equal(name, "user-agent")) {
          return acr_h3_qpack__stMatchOne(95n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 118n:
      {
        if (al_equal(name, "vary")) {
          return acr_h3_qpack__stMatchSpan(59n, 60n, value, wantValue);
        } else {
          return -1n;
        }
      }
      case 120n:
      {
        if (al_equal(name, "x-content-type-options")) {
          return acr_h3_qpack__stMatchOne(61n, value, wantValue);
        } else if (al_equal(name, "x-xss-protection")) {
          return acr_h3_qpack__stMatchOne(62n, value, wantValue);
        } else if (al_equal(name, "x-forwarded-for")) {
          return acr_h3_qpack__stMatchOne(96n, value, wantValue);
        } else if (al_equal(name, "x-frame-options")) {
          return acr_h3_qpack__stMatchSpan(97n, 98n, value, wantValue);
        } else {
          return -1n;
        }
      }
      default:
      {
        return -1n;
      }
    }
  }
}

/** One entry stored in the QPACK dynamic table with its RFC 9204 Section 3.2.1 byte size. */
class AcrH3Qpack__QpackEntry {
  constructor(absIdx, name, value, size) {
    this.absIdx = absIdx;
    this.name = name;
    this.value = value;
    this.size = size;
    Object.freeze(this);
  }
}

/**
 * One unacknowledged field section sent on a stream: its Required Insert Count (> 0) and lowest
 * referenced absolute dynamic entry index (>= 0, < ric).
 */
class AcrH3Qpack__QpackSecRef {
  constructor(ric, minRef) {
    this.ric = ric;
    this.minRef = minRef;
    Object.freeze(this);
  }
}

/**
 * AVL set of live absolute indices for one (name, value) pair, caching subtree max for O(1) newest lookup
 * and supporting O(log d) insert-max, delete-min, and bounded predecessor queries (qpack-table-find-upto).
 */
/** @typedef {{ tag: "AcrH3Qpack__IdxEmpty" } | { tag: "AcrH3Qpack__IdxNode", h: bigint, val: bigint, mx: bigint, l: AcrH3Qpack__IdxSet, r: AcrH3Qpack__IdxSet }} AcrH3Qpack__IdxSet */
/** @returns {AcrH3Qpack__IdxSet} */
function AcrH3Qpack__IdxEmpty() { return { tag: "AcrH3Qpack__IdxEmpty" }; }
/** @param {bigint} h @param {bigint} val @param {bigint} mx @param {AcrH3Qpack__IdxSet} l @param {AcrH3Qpack__IdxSet} r @returns {AcrH3Qpack__IdxSet} */
function AcrH3Qpack__IdxNode(h, val, mx, l, r) { return { tag: "AcrH3Qpack__IdxNode", h, val, mx, l, r }; }

/** Height of an IdxSet AVL node (0 for empty). */
// local
/** @param {AcrH3Qpack__IdxSet} s @returns {bigint} */
function acr_h3_qpack__idxsH(s) {
  const __xar_m = s;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
    return 0n;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode")) {
    const h = __xar_m.h;
    return h;
  }
  return null;
}

/** Maximum absolute index stored in an IdxSet in O(1), or -1 when empty. */
// local
/** @param {AcrH3Qpack__IdxSet} s @returns {bigint} */
function acr_h3_qpack__idxsMx(s) {
  const __xar_m = s;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
    return -1n;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode")) {
    const mx = __xar_m.mx;
    return mx;
  }
  return null;
}

/** True when an IdxSet holds no live absolute indices. */
// local
/** @param {AcrH3Qpack__IdxSet} s @returns {boolean} */
function acr_h3_qpack__idxsEmptyP(s) {
  const __xar_m = s;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
    return true;
  }
  return null;
}

/** Construct an IdxNode from root value v and balanced subtrees l, r. */
// local
/** @param {bigint} v @param {AcrH3Qpack__IdxSet} l @param {AcrH3Qpack__IdxSet} r @returns {AcrH3Qpack__IdxSet} */
function acr_h3_qpack__idxsMk(v, l, r) {
  const hl = acr_h3_qpack__idxsH(l);
  const hr = acr_h3_qpack__idxsH(r);
  const rm = acr_h3_qpack__idxsMx(r);
  return AcrH3Qpack__IdxNode(al_wrap((1n + ((hl > hr) ? hl : hr))), v, ((rm >= 0n) ? rm : v), l, r);
}

/** Rebalance an AVL node whose right subtree is at most 2 taller than left (covers insert-max and delete-min). */
// local
/** @param {bigint} v @param {AcrH3Qpack__IdxSet} l @param {AcrH3Qpack__IdxSet} r @returns {AcrH3Qpack__IdxSet} */
function acr_h3_qpack__idxsBalR(v, l, r) {
  if ((al_wrap((acr_h3_qpack__idxsH(r) - acr_h3_qpack__idxsH(l))) <= 1n)) {
    return acr_h3_qpack__idxsMk(v, l, r);
  } else {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
      return acr_h3_qpack__idxsMk(v, l, r);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode")) {
      const rv = __xar_m.val;
      const rl = __xar_m.l;
      const rr = __xar_m.r;
      if ((acr_h3_qpack__idxsH(rl) <= acr_h3_qpack__idxsH(rr))) {
        return acr_h3_qpack__idxsMk(rv, acr_h3_qpack__idxsMk(v, l, rl), rr);
      } else {
        const __xar_m_2 = rl;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH3Qpack__IdxEmpty")) {
          return acr_h3_qpack__idxsMk(rv, acr_h3_qpack__idxsMk(v, l, rl), rr);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH3Qpack__IdxNode")) {
          const rlv = __xar_m_2.val;
          const rll = __xar_m_2.l;
          const rlr = __xar_m_2.r;
          return acr_h3_qpack__idxsMk(rlv, acr_h3_qpack__idxsMk(v, l, rll), acr_h3_qpack__idxsMk(rv, rlr, rr));
        }
        return null;
      }
    }
    return null;
  }
}

/** Insert x strictly greater than all keys in s in O(log d) (O(1) on empty). */
// local
/** @param {AcrH3Qpack__IdxSet} s @param {bigint} x @returns {AcrH3Qpack__IdxSet} */
function acr_h3_qpack__idxsInsMax(s, x) {
  const __xar_m = s;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
    return AcrH3Qpack__IdxNode(1n, x, x, AcrH3Qpack__IdxEmpty(), AcrH3Qpack__IdxEmpty());
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode")) {
    const v = __xar_m.val;
    const l = __xar_m.l;
    const r = __xar_m.r;
    return acr_h3_qpack__idxsBalR(v, l, acr_h3_qpack__idxsInsMax(r, x));
  }
  return null;
}

/** Delete the minimum key from s when it equals abs in O(log d) (O(1) on singleton). */
// local
/** @param {AcrH3Qpack__IdxSet} s @param {bigint} abs_2 @returns {AcrH3Qpack__IdxSet} */
function acr_h3_qpack__idxsDelMinEq(s, abs_2) {
  const __xar_m = s;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
    return AcrH3Qpack__IdxEmpty();
  }
  if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode") && (__xar_m.l !== null && typeof __xar_m.l === "object" && __xar_m.l.tag === "AcrH3Qpack__IdxEmpty"))) {
    const v = __xar_m.val;
    const r = __xar_m.r;
    if ((v === abs_2)) {
      return r;
    } else {
      return s;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode")) {
    const v = __xar_m.val;
    const l = __xar_m.l;
    const r = __xar_m.r;
    return acr_h3_qpack__idxsBalR(v, acr_h3_qpack__idxsDelMinEq(l, abs_2), r);
  }
  return null;
}

/** Largest key <= max-ref in s, or best (-1 initially), in O(log d) worst case and O(1) when mx <= max-ref. */
// local
/** @param {AcrH3Qpack__IdxSet} s @param {bigint} maxRef @param {bigint} best @returns {bigint} */
function acr_h3_qpack__idxsPred(s, maxRef, best) {
  const __xar_m = s;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxEmpty")) {
    return best;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH3Qpack__IdxNode")) {
    const v = __xar_m.val;
    const mx = __xar_m.mx;
    const l = __xar_m.l;
    const r = __xar_m.r;
    if ((mx <= maxRef)) {
      return mx;
    } else if ((v <= maxRef)) {
      return acr_h3_qpack__idxsPred(r, maxRef, v);
    } else {
      return acr_h3_qpack__idxsPred(l, maxRef, best);
    }
  }
  return null;
}

/**
 * Internal QPACK dynamic table state with O(1)/O(log d) reverse lookup indexes by-name and by-pair
 * (indexed starts nil so decoder-only tables pay zero map cost; once t, all inserts maintain maps incrementally).
 */
class AcrH3Qpack__QpackTableRaw {
  constructor(maxCap, peerMaxCap, cap, size, insertCount, droppedCount, knownReceived, maxBlocked, entries, unacked, unackedCount, huff, byName, byPair, indexed) {
    this.maxCap = maxCap;
    this.peerMaxCap = peerMaxCap;
    this.cap = cap;
    this.size = size;
    this.insertCount = insertCount;
    this.droppedCount = droppedCount;
    this.knownReceived = knownReceived;
    this.maxBlocked = maxBlocked;
    this.entries = entries;
    this.unacked = unacked;
    this.unackedCount = unackedCount;
    this.huff = huff;
    this.byName = byName;
    this.byPair = byPair;
    this.indexed = indexed;
    Object.freeze(this);
  }
}

/** Public QPACK dynamic table type alias preserving the 12-argument make-qpacktable and accessor API. */
/** @typedef {AcrH3Qpack__QpackTableRaw} AcrH3Qpack__QpackTable */

/** Insert abs (strictly greater than existing live indices) for (name, val) into by-pair. */
// local
/** @param {ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>} bp @param {string} name @param {string} val @param {bigint} abs_2 @returns {ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>} */
function acr_h3_qpack__qpackIndexPair(bp, name, val, abs_2) {
  const vm = (bp.has(name) ? (bp.get(name) ?? null) : new Map());
  const s0 = (vm.has(val) ? (vm.get(val) ?? null) : AcrH3Qpack__IdxEmpty());
  return mapPut(bp, name, mapPut(vm, val, acr_h3_qpack__idxsInsMax(s0, abs_2)));
}

/** Populate reverse lookup maps across contiguous live range [abs..ic) in ascending order in O(N) (no key sort). */
// local
/** @param {ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>} entries @param {bigint} abs_2 @param {bigint} ic @param {ReadonlyMap<string, bigint>} bn @param {ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>} bp @returns {[ReadonlyMap<string, bigint>, ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>]} */
function acr_h3_qpack__qpackReindexRange(entries, abs_2, ic, bn, bp) {
  if ((abs_2 >= ic)) {
    return cons(bn, bp);
  } else if ((!entries.has(abs_2))) {
    return acr_h3_qpack__qpackReindexRange(entries, al_wrap((abs_2 + 1n)), ic, bn, bp);
  } else {
    const e = (entries.get(abs_2) ?? null);
    const nm = acr_h3_qpack__qpackentryName(e);
    const vl = acr_h3_qpack__qpackentryValue(e);
    return acr_h3_qpack__qpackReindexRange(entries, al_wrap((abs_2 + 1n)), ic, mapPut(bn, nm, abs_2), acr_h3_qpack__qpackIndexPair(bp, nm, vl, abs_2));
  }
}

/** Construct a QpackTable from its 12 public fields, building reverse maps across [dropped-count..insert-count). */
/** @param {bigint} maxCap @param {bigint} peerMaxCap @param {bigint} cap @param {bigint} size @param {bigint} insertCount @param {bigint} droppedCount @param {bigint} knownReceived @param {bigint} maxBlocked @param {ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>} entries @param {ReadonlyMap<bigint, readonly AcrH3Qpack__QpackSecRef[]>} unacked @param {bigint} unackedCount @param {huff.Hufftable} huff @returns {AcrH3Qpack__QpackTable} */
function acr_h3_qpack__makeQpacktable(maxCap, peerMaxCap, cap, size, insertCount, droppedCount, knownReceived, maxBlocked, entries, unacked, unackedCount, huff) {
  if ((al_len(entries) === 0n)) {
    return acr_h3_qpack__makeQpacktableraw(
      maxCap,
      peerMaxCap,
      cap,
      size,
      insertCount,
      droppedCount,
      knownReceived,
      maxBlocked,
      entries,
      unacked,
      unackedCount,
      huff,
      new Map(),
      new Map(),
      null
    );
  } else if (((droppedCount >= 0n) &&
    (insertCount >= droppedCount) &&
    (al_len(entries) === al_wrap((insertCount - droppedCount))))) {
    const idx = acr_h3_qpack__qpackReindexRange(entries, droppedCount, insertCount, new Map(), new Map());
    return acr_h3_qpack__makeQpacktableraw(
      maxCap,
      peerMaxCap,
      cap,
      size,
      insertCount,
      droppedCount,
      knownReceived,
      maxBlocked,
      entries,
      unacked,
      unackedCount,
      huff,
      head(idx),
      tail(idx),
      true
    );
  } else {
    return acr_h3_qpack__makeQpacktableraw(
      maxCap,
      peerMaxCap,
      cap,
      size,
      insertCount,
      droppedCount,
      knownReceived,
      maxBlocked,
      entries,
      unacked,
      unackedCount,
      huff,
      new Map(),
      new Map(),
      null
    );
  }
}

/** Public field accessors of QpackTable. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableMaxCap(t) {
  return acr_h3_qpack__qpacktablerawMaxCap(t);
}

/** Public accessor for peer-max-cap. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktablePeerMaxCap(t) {
  return acr_h3_qpack__qpacktablerawPeerMaxCap(t);
}

/** Public accessor for active cap. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableCap(t) {
  return acr_h3_qpack__qpacktablerawCap(t);
}

/** Public accessor for byte size. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableSize(t) {
  return acr_h3_qpack__qpacktablerawSize(t);
}

/** Public accessor for insert-count. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableInsertCount(t) {
  return acr_h3_qpack__qpacktablerawInsertCount(t);
}

/** Public accessor for dropped-count. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableDroppedCount(t) {
  return acr_h3_qpack__qpacktablerawDroppedCount(t);
}

/** Public accessor for known-received. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableKnownReceived(t) {
  return acr_h3_qpack__qpacktablerawKnownReceived(t);
}

/** Public accessor for max-blocked. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableMaxBlocked(t) {
  return acr_h3_qpack__qpacktablerawMaxBlocked(t);
}

/** Public accessor for entries map. */
/** @param {AcrH3Qpack__QpackTable} t @returns {ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>} */
function acr_h3_qpack__qpacktableEntries(t) {
  return acr_h3_qpack__qpacktablerawEntries(t);
}

/** Public accessor for unacked stream section refs. */
/** @param {AcrH3Qpack__QpackTable} t @returns {ReadonlyMap<bigint, readonly AcrH3Qpack__QpackSecRef[]>} */
function acr_h3_qpack__qpacktableUnacked(t) {
  return acr_h3_qpack__qpacktablerawUnacked(t);
}

/** Public accessor for unacked section count. */
/** @param {AcrH3Qpack__QpackTable} t @returns {bigint} */
function acr_h3_qpack__qpacktableUnackedCount(t) {
  return acr_h3_qpack__qpacktablerawUnackedCount(t);
}

/** Public accessor for Huffman table. */
/** @param {AcrH3Qpack__QpackTable} t @returns {huff.Hufftable} */
function acr_h3_qpack__qpacktableHuff(t) {
  return acr_h3_qpack__qpacktablerawHuff(t);
}

/** Internal updater for unacked map. */
// local
/** @param {AcrH3Qpack__QpackTable} t @param {ReadonlyMap<bigint, readonly AcrH3Qpack__QpackSecRef[]>} u @returns {AcrH3Qpack__QpackTable} */
function acr_h3_qpack__qpacktableWithUnacked(t, u) {
  return acr_h3_qpack__qpacktablerawWithUnacked(t, u);
}

/** Internal updater for known-received count. */
// local
/** @param {AcrH3Qpack__QpackTable} t @param {bigint} kr @returns {AcrH3Qpack__QpackTable} */
function acr_h3_qpack__qpacktableWithKnownReceived(t, kr) {
  return acr_h3_qpack__qpacktablerawWithKnownReceived(t, kr);
}

/** Internal updater for unacked section count. */
// local
/** @param {AcrH3Qpack__QpackTable} t @param {bigint} uc @returns {AcrH3Qpack__QpackTable} */
function acr_h3_qpack__qpacktableWithUnackedCount(t, uc) {
  return acr_h3_qpack__qpacktablerawWithUnackedCount(t, uc);
}

/** Result of applying an encoder or decoder unidirectional stream buffer. */
class AcrH3Qpack__QpackStreamRes {
  constructor(tbl, rest, err) {
    this.tbl = tbl;
    this.rest = rest;
    this.err = err;
    Object.freeze(this);
  }
}

/** Result of dynamic QPACK field section encoding: updated table, encoder stream bytes, block, and RIC. */
class AcrH3Qpack__QpackEncRes {
  constructor(tbl, encInsts, block, ric) {
    this.tbl = tbl;
    this.encInsts = encInsts;
    this.block = block;
    this.ric = ric;
    Object.freeze(this);
  }
}

/** Result of dynamic QPACK field section decoding: status 0 ok, 1 blocked (needs ric), 2 error (512). */
class AcrH3Qpack__QpackDecRes {
  constructor(status, fields, ric, err) {
    this.status = status;
    this.fields = fields;
    this.ric = ric;
    this.err = err;
    Object.freeze(this);
  }
}

/** RFC 9204 Section 3.2.1 entry size: len(name) + len(value) + 32. */
/** @param {string} name @param {string} value @returns {bigint} */
function acr_h3_qpack__qpackEntrySize(name, value) {
  return al_wrap((32n + al_wrap((al_len(name) + al_len(value)))));
}

/** Construct an empty QPACK dynamic table bounded by max-cap and max-blocked streams. */
/** @param {bigint} maxCap @param {bigint} maxBlocked @returns {AcrH3Qpack__QpackTable} */
function acr_h3_qpack__qpackTableNew(maxCap, maxBlocked) {
  const mc = ((maxCap < 0n) ? 0n : ((maxCap > acr_h3_qpack__hardMaxTableCap()) ? acr_h3_qpack__hardMaxTableCap() : maxCap));
  const mb = ((maxBlocked < 0n) ? 0n : ((maxBlocked > 1024n) ? 1024n : maxBlocked));
  return acr_h3_qpack__makeQpacktableraw(
    mc,
    mc,
    0n,
    0n,
    0n,
    0n,
    0n,
    mb,
    new Map(),
    new Map(),
    0n,
    huff.acrHuffBuildTable(),
    new Map(),
    new Map(),
    null
  );
}

/**
 * Construct an encoder QPACK dynamic table storing peer's advertised SETTINGS_QPACK_MAX_TABLE_CAPACITY
 * separately from the active capacity eff-cap (RFC 9204 Section 3.2.3 & Section 4.5.1.1).
 */
/** @param {bigint} peerMaxCap @param {bigint} effCap @param {bigint} maxBlocked @returns {(AcrH3Qpack__QpackTable | null)} */
function acr_h3_qpack__qpackTableNewEncoder(peerMaxCap, effCap, maxBlocked) {
  if (((peerMaxCap < 0n) || (effCap < 0n))) {
    return null;
  } else {
    const pmc = ((peerMaxCap > acr_h3_qpack__qintMax()) ? acr_h3_qpack__qintMax() : peerMaxCap);
    const lim = ((pmc < acr_h3_qpack__hardMaxTableCap()) ? pmc : acr_h3_qpack__hardMaxTableCap());
    const ec = ((effCap > lim) ? lim : effCap);
    const mb = ((maxBlocked < 0n) ? 0n : ((maxBlocked > 1024n) ? 1024n : maxBlocked));
    return acr_h3_qpack__makeQpacktableraw(
      ec,
      pmc,
      ec,
      0n,
      0n,
      0n,
      0n,
      mb,
      new Map(),
      new Map(),
      0n,
      huff.acrHuffBuildTable(),
      new Map(),
      new Map(),
      null
    );
  }
}

/** True when a QpackTable's counters, caps, and entry map length are structurally consistent. */
// local
/** @param {AcrH3Qpack__QpackTable} t @returns {boolean} */
function acr_h3_qpack__tableConsistentP(t) {
  const mc = acr_h3_qpack__qpacktableMaxCap(t);
  const cap = acr_h3_qpack__qpacktableCap(t);
  const sz = acr_h3_qpack__qpacktableSize(t);
  const ic = acr_h3_qpack__qpacktableInsertCount(t);
  const dr = acr_h3_qpack__qpacktableDroppedCount(t);
  return (
    al_bool((mc >= 0n)) &&
    (
      al_bool((mc <= acr_h3_qpack__hardMaxTableCap())) &&
      (
        al_bool((cap >= 0n)) &&
        (
          al_bool((cap <= mc)) &&
          (
            al_bool((sz >= 0n)) &&
            (
              al_bool((dr >= 0n)) &&
              (
                al_bool((ic >= dr)) &&
                al_bool((al_len(acr_h3_qpack__qpacktableEntries(t)) === al_wrap((ic - dr))))
              )
            )
          )
        )
      )
    )
  );
}

/** Remove evicted abs from by-pair (abs is always the minimum live index in its IdxSet). */
// local
/** @param {ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>} bp @param {string} name @param {string} val @param {bigint} abs_2 @returns {ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>} */
function acr_h3_qpack__qpackUnindexPair(bp, name, val, abs_2) {
  if ((!bp.has(name))) {
    return bp;
  } else {
    const vm = (bp.get(name) ?? null);
    if ((!vm.has(val))) {
      return bp;
    } else {
      const s1 = acr_h3_qpack__idxsDelMinEq((vm.get(val) ?? null), abs_2);
      const vm1 = (al_truthy(acr_h3_qpack__idxsEmptyP(s1)) ? mapDel(vm, val) : mapPut(vm, val, s1));
      if ((al_len(vm1) === 0n)) {
        return mapDel(bp, name);
      } else {
        return mapPut(bp, name, vm1);
      }
    }
  }
}

/** Evict oldest entries (lowest absolute indices) until current size <= target-size, keeping reverse maps synced. */
// local
/** @param {ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>} entries @param {ReadonlyMap<string, bigint>} bn @param {ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>} bp @param {bigint} size @param {bigint} dropped @param {bigint} ic @param {bigint} target @returns {[ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>, ReadonlyMap<string, bigint>, ReadonlyMap<string, ReadonlyMap<string, AcrH3Qpack__IdxSet>>, bigint, bigint]} */
function acr_h3_qpack__evictLoop(entries, bn, bp, size, dropped, ic, target) {
  if (((size <= target) || (dropped >= ic))) {
    return [entries, bn, bp, ((size < 0n) ? 0n : size), dropped];
  } else if ((!entries.has(dropped))) {
    return [entries, bn, bp, 0n, ic];
  } else {
    const e = (entries.get(dropped) ?? null);
    const en = acr_h3_qpack__qpackentryName(e);
    const ev = acr_h3_qpack__qpackentryValue(e);
    const ns = al_wrap((size - acr_h3_qpack__qpackentrySize(e)));
    const bn1 = ((al_map_get_or(bn, en, -1n) === dropped) ? mapDel(bn, en) : bn);
    const bp1 = acr_h3_qpack__qpackUnindexPair(bp, en, ev, dropped);
    return acr_h3_qpack__evictLoop(mapDel(entries, dropped), bn1, bp1, ((ns < 0n) ? 0n : ns), al_wrap((dropped + 1n)), ic, target);
  }
}

/** Rebuild reverse maps once in O(N) when encoder-side lookup/encoding touches an unindexed decoder table. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @returns {AcrH3Qpack__QpackTable} */
function acr_h3_qpack__qpackEnsureIndexed(tbl) {
  if ((al_truthy(acr_h3_qpack__qpacktablerawIndexed(tbl)) ||
    (!al_truthy(acr_h3_qpack__tableConsistentP(tbl))))) {
    return tbl;
  } else if ((acr_h3_qpack__qpacktableDroppedCount(tbl) >= acr_h3_qpack__qpacktableInsertCount(tbl))) {
    return acr_h3_qpack__makeQpacktableraw(
      acr_h3_qpack__qpacktableMaxCap(tbl),
      acr_h3_qpack__qpacktablePeerMaxCap(tbl),
      acr_h3_qpack__qpacktableCap(tbl),
      acr_h3_qpack__qpacktableSize(tbl),
      acr_h3_qpack__qpacktableInsertCount(tbl),
      acr_h3_qpack__qpacktableDroppedCount(tbl),
      acr_h3_qpack__qpacktableKnownReceived(tbl),
      acr_h3_qpack__qpacktableMaxBlocked(tbl),
      acr_h3_qpack__qpacktableEntries(tbl),
      acr_h3_qpack__qpacktableUnacked(tbl),
      acr_h3_qpack__qpacktableUnackedCount(tbl),
      acr_h3_qpack__qpacktableHuff(tbl),
      new Map(),
      new Map(),
      true
    );
  } else {
    const idx = acr_h3_qpack__qpackReindexRange(acr_h3_qpack__qpacktableEntries(tbl), acr_h3_qpack__qpacktableDroppedCount(tbl), acr_h3_qpack__qpacktableInsertCount(tbl), new Map(), new Map());
    return acr_h3_qpack__makeQpacktableraw(
      acr_h3_qpack__qpacktableMaxCap(tbl),
      acr_h3_qpack__qpacktablePeerMaxCap(tbl),
      acr_h3_qpack__qpacktableCap(tbl),
      acr_h3_qpack__qpacktableSize(tbl),
      acr_h3_qpack__qpacktableInsertCount(tbl),
      acr_h3_qpack__qpacktableDroppedCount(tbl),
      acr_h3_qpack__qpacktableKnownReceived(tbl),
      acr_h3_qpack__qpacktableMaxBlocked(tbl),
      acr_h3_qpack__qpacktableEntries(tbl),
      acr_h3_qpack__qpacktableUnacked(tbl),
      acr_h3_qpack__qpacktableUnackedCount(tbl),
      acr_h3_qpack__qpacktableHuff(tbl),
      head(idx),
      tail(idx),
      true
    );
  }
}

/** Set active dynamic table capacity (0 <= new-cap <= max-cap), evicting oldest entries as needed. */
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} newCap @returns {(AcrH3Qpack__QpackTable | null)} */
function acr_h3_qpack__qpackTableSetCap(tbl, newCap) {
  if (((!al_truthy(acr_h3_qpack__tableConsistentP(tbl))) ||
    (newCap < 0n) ||
    (newCap > acr_h3_qpack__qpacktableMaxCap(tbl)))) {
    return null;
  } else {
    const ic = acr_h3_qpack__qpacktableInsertCount(tbl);
    const [ents, bn, bp, nsz, ndr] = acr_h3_qpack__evictLoop(acr_h3_qpack__qpacktableEntries(tbl), acr_h3_qpack__qpacktablerawByName(tbl), acr_h3_qpack__qpacktablerawByPair(tbl), acr_h3_qpack__qpacktableSize(tbl), acr_h3_qpack__qpacktableDroppedCount(tbl), ic, newCap);
    const empty = al_bool((ndr >= ic));
    return acr_h3_qpack__makeQpacktableraw(
      acr_h3_qpack__qpacktableMaxCap(tbl),
      acr_h3_qpack__qpacktablePeerMaxCap(tbl),
      newCap,
      nsz,
      ic,
      ndr,
      acr_h3_qpack__qpacktableKnownReceived(tbl),
      acr_h3_qpack__qpacktableMaxBlocked(tbl),
      ents,
      acr_h3_qpack__qpacktableUnacked(tbl),
      acr_h3_qpack__qpacktableUnackedCount(tbl),
      acr_h3_qpack__qpacktableHuff(tbl),
      (al_truthy(empty) ? new Map() : bn),
      (al_truthy(empty) ? new Map() : bp),
      acr_h3_qpack__qpacktablerawIndexed(tbl)
    );
  }
}

/** Insert (name, value) into the dynamic table; returns nil if entry size exceeds active capacity. */
/** @param {AcrH3Qpack__QpackTable} tb @param {string} name @param {string} value @returns {(AcrH3Qpack__QpackTable | null)} */
function acr_h3_qpack__qpackTableInsert(tb, name, value) {
  return acr_h3_qpack__qpackTableInsertX(tb, name, value, true);
}

/**
 * qpack-table-insert maintaining reverse maps when idx or already indexed; fresh decoder-only tables
 * stay unindexed at zero map cost, while already-indexed tables update incrementally in O(log d).
 */
// local
/** @param {AcrH3Qpack__QpackTable} t @param {string} name @param {string} value @param {boolean} idx @returns {(AcrH3Qpack__QpackTable | null)} */
function acr_h3_qpack__qpackTableInsertX(t, name, value, idx) {
  if ((!al_truthy(acr_h3_qpack__tableConsistentP(t)))) {
    return null;
  } else {
    const esz = acr_h3_qpack__qpackEntrySize(name, value);
    const cap = acr_h3_qpack__qpacktableCap(t);
    if ((esz > cap)) {
      return null;
    } else {
      const ic = acr_h3_qpack__qpacktableInsertCount(t);
      const wasIdx = acr_h3_qpack__qpacktablerawIndexed(t);
      const maint = (al_truthy(idx) ? idx : wasIdx);
      const [ents, bn, bp, nsz, ndr] = acr_h3_qpack__evictLoop(acr_h3_qpack__qpacktableEntries(t), (al_truthy(wasIdx) ? acr_h3_qpack__qpacktablerawByName(t) : new Map()), (al_truthy(wasIdx) ? acr_h3_qpack__qpacktablerawByPair(t) : new Map()), acr_h3_qpack__qpacktableSize(t), acr_h3_qpack__qpacktableDroppedCount(t), ic, al_wrap((cap - esz)));
      const ent = acr_h3_qpack__makeQpackentry(ic, name, value, esz);
      const rebuilt = (
        (al_truthy(idx) && (!al_truthy(wasIdx)) && (ndr < ic))
          ? acr_h3_qpack__qpackReindexRange(ents, ndr, ic, new Map(), new Map())
          : cons(bn, bp)
      );
      const bn0 = head(rebuilt);
      const bp0 = tail(rebuilt);
      const bn1 = (al_truthy(maint) ? mapPut(bn0, name, ic) : new Map());
      const bp1 = (al_truthy(maint) ? acr_h3_qpack__qpackIndexPair(bp0, name, value, ic) : new Map());
      return acr_h3_qpack__makeQpacktableraw(
        acr_h3_qpack__qpacktableMaxCap(t),
        acr_h3_qpack__qpacktablePeerMaxCap(t),
        cap,
        al_wrap((nsz + esz)),
        al_wrap((ic + 1n)),
        ndr,
        acr_h3_qpack__qpacktableKnownReceived(t),
        acr_h3_qpack__qpacktableMaxBlocked(t),
        mapPut(ents, ic, ent),
        acr_h3_qpack__qpacktableUnacked(t),
        acr_h3_qpack__qpacktableUnackedCount(t),
        acr_h3_qpack__qpacktableHuff(t),
        bn1,
        bp1,
        maint
      );
    }
  }
}

/** Look up a live dynamic table entry by absolute index, or nil if evicted or out of range. */
/** @param {AcrH3Qpack__QpackTable} t @param {bigint} abs_2 @returns {(AcrH3Qpack__QpackEntry | null)} */
function acr_h3_qpack__qpackTableGetAbs(t, abs_2) {
  if (((abs_2 < acr_h3_qpack__qpacktableDroppedCount(t)) ||
    (abs_2 >= acr_h3_qpack__qpacktableInsertCount(t)))) {
    return null;
  } else if (acr_h3_qpack__qpacktableEntries(t).has(abs_2)) {
    return (acr_h3_qpack__qpacktableEntries(t).get(abs_2) ?? null);
  } else {
    return null;
  }
}

/** Scan dynamic entries from newest (abs) down to dropped for exact or name-only match; -1 on miss. */
// local
/** @param {ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>} entries @param {bigint} abs_2 @param {bigint} dropped @param {string} name @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__dynFindLoop(entries, abs_2, dropped, name, value, wantValue) {
  if (((abs_2 < dropped) || (!entries.has(abs_2)))) {
    return -1n;
  } else {
    const e = (entries.get(abs_2) ?? null);
    if ((al_equal(acr_h3_qpack__qpackentryName(e), name) &&
      ((!al_truthy(wantValue)) || al_equal(acr_h3_qpack__qpackentryValue(e), value)))) {
      return abs_2;
    } else {
      return acr_h3_qpack__dynFindLoop(entries, al_wrap((abs_2 - 1n)), dropped, name, value, wantValue);
    }
  }
}

/**
 * Find the newest live dynamic table entry matching name (and value when want-value) in O(1), or -1;
 * tables with unindexed decoder-side inserts fall back to the newest-first scan.
 */
/** @param {AcrH3Qpack__QpackTable} t @param {string} name @param {string} value @param {boolean} wantValue @returns {bigint} */
function acr_h3_qpack__qpackTableFind(t, name, value, wantValue) {
  if ((!al_truthy(acr_h3_qpack__tableConsistentP(t)))) {
    return -1n;
  } else {
    const abs_2 = ((!al_truthy(acr_h3_qpack__qpacktablerawIndexed(t))) ? acr_h3_qpack__dynFindLoop(acr_h3_qpack__qpacktableEntries(t), al_wrap((acr_h3_qpack__qpacktableInsertCount(t) - 1n)), acr_h3_qpack__qpacktableDroppedCount(t), name, value, wantValue) : (al_truthy(wantValue) ? (() => {
      const bp = acr_h3_qpack__qpacktablerawByPair(t);
      if ((!bp.has(name))) {
        return -1n;
      } else {
        const vm = (bp.get(name) ?? null);
        if (vm.has(value)) {
          return acr_h3_qpack__idxsMx((vm.get(value) ?? null));
        } else {
          return -1n;
        }
      }
    })() : (al_truthy(else_) ? al_map_get_or(acr_h3_qpack__qpacktablerawByName(t), name, -1n) : null)));
    if (((abs_2 >= acr_h3_qpack__qpacktableDroppedCount(t)) &&
      (abs_2 < acr_h3_qpack__qpacktableInsertCount(t)))) {
      return abs_2;
    } else {
      return -1n;
    }
  }
}

/**
 * Find the newest live dynamic entry <= max-ref matching (name, value) in O(log d) (O(1) when newest <= max-ref)
 * via the per-pair IdxSet predecessor tree, never scanning unrelated entries on indexed tables.
 */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} maxRef @param {string} name @param {string} value @returns {bigint} */
function acr_h3_qpack__qpackTableFindUpto(tbl, maxRef, name, value) {
  const dropped = acr_h3_qpack__qpacktableDroppedCount(tbl);
  if (((!al_truthy(acr_h3_qpack__tableConsistentP(tbl))) || (maxRef < dropped))) {
    return -1n;
  } else if ((!al_truthy(acr_h3_qpack__qpacktablerawIndexed(tbl)))) {
    return acr_h3_qpack__dynFindLoop(acr_h3_qpack__qpacktableEntries(tbl), maxRef, dropped, name, value, true);
  } else {
    const bp = acr_h3_qpack__qpacktablerawByPair(tbl);
    if ((!bp.has(name))) {
      return -1n;
    } else {
      const vm = (bp.get(name) ?? null);
      if ((!vm.has(value))) {
        return -1n;
      } else {
        const abs_2 = acr_h3_qpack__idxsPred((vm.get(value) ?? null), maxRef, -1n);
        if (((abs_2 >= dropped) && (abs_2 <= maxRef))) {
          return abs_2;
        } else {
          return -1n;
        }
      }
    }
  }
}

/** RFC 9204 Section 4.5.1.1 wire encoding of Required Insert Count. */
/** @param {bigint} maxCap @param {bigint} ric @returns {bigint} */
function acr_h3_qpack__qpackEncodeRic(maxCap, ric) {
  const me = al_wrap(al_div(maxCap, 32n));
  if (((ric <= 0n) || (me <= 0n))) {
    return 0n;
  } else {
    return al_wrap((al_mod(ric, al_wrap((2n * me))) + 1n));
  }
}

/** RFC 9204 Section 4.5.1.1 wire decoding of Encoded Insert Count; returns decoded RIC >= 0, or -1 on error. */
/** @param {bigint} maxCap @param {bigint} totalInserts @param {bigint} encRic @returns {bigint} */
function acr_h3_qpack__qpackDecodeRic(maxCap, totalInserts, encRic) {
  if ((encRic === 0n)) {
    return 0n;
  } else if (((maxCap < 0n) || (totalInserts < 0n))) {
    return -1n;
  } else {
    const me = al_wrap(al_div(maxCap, 32n));
    if (((me <= 0n) || (totalInserts > al_wrap((1152921504606846975n - me))))) {
      return -1n;
    } else {
      const fr = al_wrap((2n * me));
      if (((encRic < 0n) || (encRic > fr))) {
        return -1n;
      } else {
        const maxv = al_wrap((totalInserts + me));
        const maxw = al_wrap((al_wrap(al_div(maxv, fr)) * fr));
        if ((al_wrap((encRic - 1n)) > al_wrap((1152921504606846975n - maxw)))) {
          return -1n;
        } else {
          const r0 = al_wrap((maxw + al_wrap((encRic - 1n))));
          if ((r0 <= maxv)) {
            if ((r0 === 0n)) {
              return -1n;
            } else {
              return r0;
            }
          } else if ((r0 <= fr)) {
            return -1n;
          } else {
            const r1 = al_wrap((r0 - fr));
            if ((r1 <= 0n)) {
              return -1n;
            } else {
              return r1;
            }
          }
        }
      }
    }
  }
}

/** Encode Set Dynamic Table Capacity (001xxxxx, 5-bit prefix). */
/** @param {bigint} cap @returns {string} */
function acr_h3_qpack__qpackEncSetCap(cap) {
  return acr_h3_qpack__qpackEncodeInt(32n, 5n, cap);
}

/** Encode Insert With Name Reference (1Txxxxxx, 6-bit prefix + value string literal). */
/** @param {boolean} static_ @param {bigint} idx @param {string} val @param {boolean} useHuff @param {huff.Hufftable} ht @returns {string} */
function acr_h3_qpack__qpackEncInsertNameRef(static_, idx, val, useHuff, ht) {
  return (acr_h3_qpack__qpackEncodeInt((al_truthy(static_) ? 192n : 128n), 6n, idx) + acr_h3_qpack__qpackEncodeStr(0n, 7n, val, useHuff, ht));
}

/** Encode Insert With Literal Name (01Hxxxxx, 5-bit prefix name + 7-bit prefix value). */
/** @param {string} name @param {string} val @param {boolean} useHuff @param {huff.Hufftable} ht @returns {string} */
function acr_h3_qpack__qpackEncInsertLiteral(name, val, useHuff, ht) {
  return (acr_h3_qpack__qpackEncodeStr(64n, 5n, name, useHuff, ht) + acr_h3_qpack__qpackEncodeStr(0n, 7n, val, useHuff, ht));
}

/** Encode Duplicate (000xxxxx, 5-bit prefix relative dynamic index). */
/** @param {bigint} relIdx @returns {string} */
function acr_h3_qpack__qpackEncDuplicate(relIdx) {
  return acr_h3_qpack__qpackEncodeInt(0n, 5n, relIdx);
}

/** Encode Section Acknowledgment (1xxxxxxx, 7-bit prefix stream id). */
/** @param {bigint} sid @returns {string} */
function acr_h3_qpack__qpackEncSectionAck(sid) {
  return acr_h3_qpack__qpackEncodeInt(128n, 7n, sid);
}

/** Encode Stream Cancellation (01xxxxxx, 6-bit prefix stream id). */
/** @param {bigint} sid @returns {string} */
function acr_h3_qpack__qpackEncStreamCancel(sid) {
  return acr_h3_qpack__qpackEncodeInt(64n, 6n, sid);
}

/** Encode Insert Count Increment (00xxxxxx, 6-bit prefix increment > 0). */
/** @param {bigint} inc @returns {string} */
function acr_h3_qpack__qpackEncIcInc(inc) {
  return acr_h3_qpack__qpackEncodeInt(0n, 6n, inc);
}

/** Walk continuation bytes to distinguish truncation from shift overflow or value > max-val. */
// local
/** @param {string} s @param {bigint} off @param {bigint} acc @param {bigint} shift @param {bigint} maxVal @returns {boolean} */
function acr_h3_qpack__intTruncLoop(s, off, acc, shift, maxVal) {
  if (((shift > 49n) || (acc > maxVal))) {
    return null;
  } else if ((off >= al_len(s))) {
    return true;
  } else if ((al_at(s, off) < 128n)) {
    return null;
  } else {
    const nextAcc = al_wrap((acc + al_wrap(((al_at(s, off) & 127n) << (shift & 63n)))));
    if (((nextAcc < 0n) || (nextAcc > maxVal))) {
      return null;
    } else {
      return acr_h3_qpack__intTruncLoop(s, al_wrap((off + 1n)), nextAcc, al_wrap((shift + 7n)), maxVal);
    }
  }
}

/** True when a prefix integer starting at off is truncated and can still decode <= max-val. */
// local
/** @param {string} s @param {bigint} off @param {bigint} n @param {bigint} maxVal @returns {boolean} */
function acr_h3_qpack__intTruncatedBoundedP(s, off, n, maxVal) {
  const lim = al_len(s);
  if ((maxVal < 0n)) {
    return null;
  } else if ((off >= lim)) {
    return true;
  } else {
    const maxp = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
    if ((((al_at(s, off) & maxp) < maxp) || (maxp > maxVal))) {
      return null;
    } else {
      return acr_h3_qpack__intTruncLoop(s, al_wrap((off + 1n)), maxp, 0n, maxVal);
    }
  }
}

/** True when a prefix integer starting at off is merely truncated (more stream bytes may complete it). */
// local
/** @param {string} s @param {bigint} off @param {bigint} n @returns {boolean} */
function acr_h3_qpack__intTruncatedP(s, off, n) {
  return acr_h3_qpack__intTruncatedBoundedP(s, off, n, acr_h3_qpack__qintMax());
}

/**
 * Maximum wire bytes for a string literal of at most max-len decoded bytes.
 * When the Huffman H bit (bit n) is set, RFC 7541 Appendix B codes use up to 30 bits/byte + 7 pad bits.
 */
// local
/** @param {string} s @param {bigint} off @param {bigint} n @param {bigint} maxLen @returns {bigint} */
function acr_h3_qpack__strWireMax(s, off, n, maxLen) {
  if (((off >= 0n) && (off < al_len(s)) && (!((al_at(s, off) & al_wrap((1n << (n & 63n)))) === 0n)))) {
    return al_wrap(al_div(al_wrap((al_wrap((maxLen * 30n)) + 7n)), 8n));
  } else {
    return maxLen;
  }
}

/** True when a string literal starting at off is truncated and its declared wire length fits in str-wire-max. */
// local
/** @param {string} s @param {bigint} off @param {bigint} n @param {bigint} maxLen @returns {boolean} */
function acr_h3_qpack__strTruncatedP(s, off, n, maxLen) {
  if ((maxLen < 0n)) {
    return null;
  } else if ((off >= al_len(s))) {
    return true;
  } else {
    const wmax = acr_h3_qpack__strWireMax(s, off, n, maxLen);
    const r = acr_h3_qpack__qpackDecodeInt(s, off, n);
    if ((r === null)) {
      return acr_h3_qpack__intTruncatedBoundedP(s, off, n, wmax);
    } else {
      return (
        al_bool((head(r) >= 0n)) &&
        (al_bool((head(r) <= wmax)) && al_bool((head(r) > al_wrap((al_len(s) - tail(r))))))
      );
    }
  }
}

/** Resolve a QPACK encoder name reference: fixed table when is-st, else relative dynamic index; nil if invalid. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {boolean} isSt @param {bigint} idx @returns {(string | null)} */
function acr_h3_qpack__encRefName(tbl, isSt, idx) {
  if (al_truthy(isSt)) {
    if (((idx < 0n) || (idx >= 99n))) {
      return null;
    } else {
      return acr_h3_qpack__qpackStaticName(idx);
    }
  } else {
    const e = acr_h3_qpack__qpackTableGetAbs(tbl, al_wrap((al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - 1n)) - idx)));
    if ((e === null)) {
      return null;
    } else {
      return acr_h3_qpack__qpackentryName(e);
    }
  }
}

/**
 * Minimum total buffer length needed for a string literal at off (plus tail following bytes),
 * 0 when all bytes are already present, or -1 if invalid/oversized for str-wire-max.
 */
// local
/** @param {string} s @param {bigint} off @param {bigint} n @param {bigint} maxLen @param {bigint} tail_2 @returns {bigint} */
function acr_h3_qpack__strNeedBytes(s, off, n, maxLen, tail_2) {
  const slen = al_len(s);
  if ((maxLen < 0n)) {
    return -1n;
  } else if ((off >= slen)) {
    return al_wrap((off + al_wrap((1n + tail_2))));
  } else {
    const wmax = acr_h3_qpack__strWireMax(s, off, n, maxLen);
    const r = acr_h3_qpack__qpackDecodeInt(s, off, n);
    if ((r === null)) {
      if (al_truthy(acr_h3_qpack__intTruncatedBoundedP(s, off, n, wmax))) {
        return al_wrap((slen + 1n));
      } else {
        return -1n;
      }
    } else {
      const dlen = head(r);
      const start = tail(r);
      if (((dlen < 0n) || (dlen > wmax))) {
        return -1n;
      } else {
        const need = al_wrap((al_wrap((start + dlen)) + tail_2));
        if ((need > slen)) {
          return need;
        } else {
          return 0n;
        }
      }
    }
  }
}

/**
 * Minimum total bytes required before the pending encoder stream instruction at offset 0 of buf
 * can complete: returns > len(buf) when more bytes are needed, 0 when ready to decode, or -1 on error 513.
 */
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} buf @returns {bigint} */
function acr_h3_qpack__qpackEncStreamNeed(tbl, buf) {
  const slen = al_len(buf);
  if ((slen === 0n)) {
    return 0n;
  } else {
    const b = al_at(buf, 0n);
    const cap = acr_h3_qpack__qpacktableCap(tbl);
    if (((b & 128n) === 128n)) {
      if ((cap < 32n)) {
        return -1n;
      } else {
        const isSt = al_bool(((b & 64n) === 64n));
        const ri = acr_h3_qpack__qpackDecodeInt(buf, 0n, 6n);
        if ((ri === null)) {
          if (al_truthy(acr_h3_qpack__intTruncatedBoundedP(buf, 0n, 6n, (al_truthy(isSt) ? 98n : al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - 1n)))))) {
            return al_wrap((slen + 1n));
          } else {
            return -1n;
          }
        } else {
          const nm = acr_h3_qpack__encRefName(tbl, isSt, head(ri));
          if ((nm === null)) {
            return -1n;
          } else {
            return acr_h3_qpack__strNeedBytes(buf, tail(ri), 7n, al_wrap((al_wrap((cap - 32n)) - al_len(nm))), 0n);
          }
        }
      }
    } else if (((b & 192n) === 64n)) {
      const nameMax = al_wrap((cap - 32n));
      const nn = acr_h3_qpack__strNeedBytes(buf, 0n, 5n, nameMax, 1n);
      if ((!(nn === 0n))) {
        return nn;
      } else {
        const rn = acr_h3_qpack__qpackDecodeStr(buf, 0n, 5n, true, acr_h3_qpack__qpacktableHuff(tbl), nameMax);
        if ((rn === null)) {
          return -1n;
        } else {
          return acr_h3_qpack__strNeedBytes(buf, tail(rn), 7n, al_wrap((nameMax - al_len(head(rn)))), 0n);
        }
      }
    } else if (((b & 224n) === 32n)) {
      const rc = acr_h3_qpack__qpackDecodeInt(buf, 0n, 5n);
      if ((rc === null)) {
        if (al_truthy(acr_h3_qpack__intTruncatedBoundedP(buf, 0n, 5n, acr_h3_qpack__qpacktableMaxCap(tbl)))) {
          return al_wrap((slen + 1n));
        } else {
          return -1n;
        }
      } else if (((head(rc) < 0n) || (head(rc) > acr_h3_qpack__qpacktableMaxCap(tbl)))) {
        return -1n;
      } else {
        return 0n;
      }
    } else {
      const rd = acr_h3_qpack__qpackDecodeInt(buf, 0n, 5n);
      if ((rd === null)) {
        if (al_truthy(acr_h3_qpack__intTruncatedBoundedP(buf, 0n, 5n, al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - 1n))))) {
          return al_wrap((slen + 1n));
        } else {
          return -1n;
        }
      } else {
        return 0n;
      }
    }
  }
}

/** Apply Insert With Name Reference (1Txxxxxx) at off; status 0=ok, 1=need-more, 2=error 513. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} s @param {bigint} off @param {boolean} isSt @returns {[bigint, [AcrH3Qpack__QpackTable, bigint]]} */
function acr_h3_qpack__encInstNameRef(tbl, s, off, isSt) {
  const cap = acr_h3_qpack__qpacktableCap(tbl);
  const ht = acr_h3_qpack__qpacktableHuff(tbl);
  if ((cap < 32n)) {
    return cons(2n, cons(tbl, off));
  } else {
    const ri = acr_h3_qpack__qpackDecodeInt(s, off, 6n);
    if ((ri === null)) {
      return cons(
        (
          al_truthy(acr_h3_qpack__intTruncatedBoundedP(s, off, 6n, (al_truthy(isSt) ? 98n : al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - 1n)))))
            ? 1n
            : 2n
        ),
        cons(tbl, off)
      );
    } else {
      const nm = acr_h3_qpack__encRefName(tbl, isSt, head(ri));
      if ((nm === null)) {
        return cons(2n, cons(tbl, off));
      } else {
        const valMax = al_wrap((al_wrap((cap - 32n)) - al_len(nm)));
        if ((valMax < 0n)) {
          return cons(2n, cons(tbl, off));
        } else {
          const rv = acr_h3_qpack__qpackDecodeStr(s, tail(ri), 7n, true, ht, valMax);
          if ((rv === null)) {
            return cons((al_truthy(acr_h3_qpack__strTruncatedP(s, tail(ri), 7n, valMax)) ? 1n : 2n), cons(tbl, off));
          } else {
            const t2 = acr_h3_qpack__qpackTableInsertX(tbl, nm, head(rv), null);
            if ((t2 === null)) {
              return cons(2n, cons(tbl, off));
            } else {
              return cons(0n, cons(t2, tail(rv)));
            }
          }
        }
      }
    }
  }
}

/** Apply Insert With Literal Name (01Hxxxxx) at off; status 0=ok, 1=need-more, 2=error 513. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} s @param {bigint} off @returns {[bigint, [AcrH3Qpack__QpackTable, bigint]]} */
function acr_h3_qpack__encInstLitName(tbl, s, off) {
  const nameMax = al_wrap((acr_h3_qpack__qpacktableCap(tbl) - 32n));
  const ht = acr_h3_qpack__qpacktableHuff(tbl);
  if ((nameMax < 0n)) {
    return cons(2n, cons(tbl, off));
  } else {
    const rn = acr_h3_qpack__qpackDecodeStr(s, off, 5n, true, ht, nameMax);
    if ((rn === null)) {
      return cons((al_truthy(acr_h3_qpack__strTruncatedP(s, off, 5n, nameMax)) ? 1n : 2n), cons(tbl, off));
    } else {
      const valMax = al_wrap((nameMax - al_len(head(rn))));
      if ((valMax < 0n)) {
        return cons(2n, cons(tbl, off));
      } else {
        const rv = acr_h3_qpack__qpackDecodeStr(s, tail(rn), 7n, true, ht, valMax);
        if ((rv === null)) {
          return cons((al_truthy(acr_h3_qpack__strTruncatedP(s, tail(rn), 7n, valMax)) ? 1n : 2n), cons(tbl, off));
        } else {
          const t2 = acr_h3_qpack__qpackTableInsertX(tbl, head(rn), head(rv), null);
          if ((t2 === null)) {
            return cons(2n, cons(tbl, off));
          } else {
            return cons(0n, cons(t2, tail(rv)));
          }
        }
      }
    }
  }
}

/**
 * Apply one QPACK encoder stream instruction at off; returns (status . (tbl . next-off)) where
 * status 0 = consumed, 1 = need more bytes, 2 = QPACK_ENCODER_STREAM_ERROR (513).
 */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} s @param {bigint} off @returns {[bigint, [AcrH3Qpack__QpackTable, bigint]]} */
function acr_h3_qpack__encInstStep(tbl, s, off) {
  const b = al_at(s, off);
  if (((b & 128n) === 128n)) {
    return acr_h3_qpack__encInstNameRef(tbl, s, off, al_bool(((b & 64n) === 64n)));
  } else if (((b & 192n) === 64n)) {
    return acr_h3_qpack__encInstLitName(tbl, s, off);
  } else if (((b & 224n) === 32n)) {
    const rc = acr_h3_qpack__qpackDecodeInt(s, off, 5n);
    if ((rc === null)) {
      return cons(
        (
          al_truthy(acr_h3_qpack__intTruncatedBoundedP(s, off, 5n, acr_h3_qpack__qpacktableMaxCap(tbl)))
            ? 1n
            : 2n
        ),
        cons(tbl, off)
      );
    } else {
      const t2 = acr_h3_qpack__qpackTableSetCap(tbl, head(rc));
      if ((t2 === null)) {
        return cons(2n, cons(tbl, off));
      } else {
        return cons(0n, cons(t2, tail(rc)));
      }
    }
  } else {
    const rd = acr_h3_qpack__qpackDecodeInt(s, off, 5n);
    if ((rd === null)) {
      return cons(
        (
          al_truthy(acr_h3_qpack__intTruncatedBoundedP(s, off, 5n, al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - 1n))))
            ? 1n
            : 2n
        ),
        cons(tbl, off)
      );
    } else {
      const e = acr_h3_qpack__qpackTableGetAbs(tbl, al_wrap((al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - 1n)) - head(rd))));
      if ((e === null)) {
        return cons(2n, cons(tbl, off));
      } else {
        const t2 = acr_h3_qpack__qpackTableInsertX(tbl, acr_h3_qpack__qpackentryName(e), acr_h3_qpack__qpackentryValue(e), null);
        if ((t2 === null)) {
          return cons(2n, cons(tbl, off));
        } else {
          return cons(0n, cons(t2, tail(rd)));
        }
      }
    }
  }
}

/** Fold encoder stream instructions over buf[off..len(buf)). */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} buf @param {bigint} off @returns {AcrH3Qpack__QpackStreamRes} */
function acr_h3_qpack__encStreamLoop(tbl, buf, off) {
  if ((off >= al_len(buf))) {
    return acr_h3_qpack__makeQpackstreamres(tbl, "", 0n);
  } else {
    const r = acr_h3_qpack__encInstStep(tbl, buf, off);
    if ((head(r) === 0n)) {
      return acr_h3_qpack__encStreamLoop(head(tail(r)), buf, tail(tail(r)));
    } else if ((head(r) === 1n)) {
      return acr_h3_qpack__makeQpackstreamres(tbl, al_sub(buf, off, al_len(buf)), 0n);
    } else {
      return acr_h3_qpack__makeQpackstreamres(tbl, "", 513n);
    }
  }
}

/** Apply incoming bytes from the peer's QPACK encoder stream (0x02); err=513 on protocol violation. */
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} buf @returns {AcrH3Qpack__QpackStreamRes} */
function acr_h3_qpack__qpackApplyEncoderStream(tbl, buf) {
  return acr_h3_qpack__encStreamLoop(tbl, buf, 0n);
}

/** Fold decoder stream (0x03) instructions over buf[off..len(buf)); err=514 on protocol violation. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} buf @param {bigint} off @returns {AcrH3Qpack__QpackStreamRes} */
function acr_h3_qpack__decStreamLoop(tbl, buf, off) {
  if ((off >= al_len(buf))) {
    return acr_h3_qpack__makeQpackstreamres(tbl, "", 0n);
  } else {
    const b = al_at(buf, off);
    if (((b & 128n) === 128n)) {
      const r = acr_h3_qpack__qpackDecodeInt(buf, off, 7n);
      if ((r === null)) {
        if (al_truthy(acr_h3_qpack__intTruncatedP(buf, off, 7n))) {
          return acr_h3_qpack__makeQpackstreamres(tbl, al_sub(buf, off, al_len(buf)), 0n);
        } else {
          return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
        }
      } else if ((head(r) < 0n)) {
        return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
      } else {
        const sid = head(r);
        const ua = acr_h3_qpack__qpacktableUnacked(tbl);
        if (((!ua.has(sid)) || ((ua.get(sid) ?? null) === null))) {
          return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
        } else {
          const refs = (ua.get(sid) ?? null);
          const ref = head(refs);
          const restRefs = tail(refs);
          const ua2 = ((restRefs === null) ? mapDel(ua, sid) : mapPut(ua, sid, restRefs));
          const uc2 = (() => {
            const n = al_wrap((acr_h3_qpack__qpacktableUnackedCount(tbl) - 1n));
            if ((n < 0n)) {
              return 0n;
            } else {
              return n;
            }
          })();
          const kr = acr_h3_qpack__qpacktableKnownReceived(tbl);
          const kr2 = ((acr_h3_qpack__qpacksecrefRic(ref) > kr) ? acr_h3_qpack__qpacksecrefRic(ref) : kr);
          const tbl2 = acr_h3_qpack__qpacktableWithUnackedCount(acr_h3_qpack__qpacktableWithKnownReceived(acr_h3_qpack__qpacktableWithUnacked(tbl, ua2), kr2), uc2);
          return acr_h3_qpack__decStreamLoop(tbl2, buf, tail(r));
        }
      }
    } else if (((b & 192n) === 64n)) {
      const r = acr_h3_qpack__qpackDecodeInt(buf, off, 6n);
      if ((r === null)) {
        if (al_truthy(acr_h3_qpack__intTruncatedP(buf, off, 6n))) {
          return acr_h3_qpack__makeQpackstreamres(tbl, al_sub(buf, off, al_len(buf)), 0n);
        } else {
          return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
        }
      } else if ((head(r) < 0n)) {
        return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
      } else {
        const sid = head(r);
        const ua = acr_h3_qpack__qpacktableUnacked(tbl);
        const tbl2 = (
          ua.has(sid)
            ? (() => {
              const dropN = al_len((ua.get(sid) ?? null));
              const uc2 = al_wrap((acr_h3_qpack__qpacktableUnackedCount(tbl) - dropN));
              return acr_h3_qpack__qpacktableWithUnackedCount(acr_h3_qpack__qpacktableWithUnacked(tbl, mapDel(ua, sid)), ((uc2 < 0n) ? 0n : uc2));
            })()
            : tbl
        );
        return acr_h3_qpack__decStreamLoop(tbl2, buf, tail(r));
      }
    } else {
      const r = acr_h3_qpack__qpackDecodeInt(buf, off, 6n);
      if ((r === null)) {
        if (al_truthy(acr_h3_qpack__intTruncatedP(buf, off, 6n))) {
          return acr_h3_qpack__makeQpackstreamres(tbl, al_sub(buf, off, al_len(buf)), 0n);
        } else {
          return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
        }
      } else if (((head(r) <= 0n) ||
        (head(r) > al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl) - acr_h3_qpack__qpacktableKnownReceived(tbl)))))) {
        return acr_h3_qpack__makeQpackstreamres(tbl, "", 514n);
      } else {
        return acr_h3_qpack__decStreamLoop(acr_h3_qpack__qpacktableWithKnownReceived(tbl, al_wrap((acr_h3_qpack__qpacktableKnownReceived(tbl) + head(r)))), buf, tail(r));
      }
    }
  }
}

/** Apply incoming bytes from the peer's QPACK decoder stream (0x03); err=514 on protocol violation. */
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} buf @returns {AcrH3Qpack__QpackStreamRes} */
function acr_h3_qpack__qpackApplyDecoderStream(tbl, buf) {
  return acr_h3_qpack__decStreamLoop(tbl, buf, 0n);
}

/** Fast-path static QPACK encoding for common HTTP/3 headers (zero static-table linear scan). */
// local
/** @param {string} name @param {string} value @returns {string} */
function acr_h3_qpack__encFieldFast(name, value) {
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
    return (bytesByte(81n) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, null, null));
  } else if ((al_equal(name, ":authority") && (al_len(value) > 0n))) {
    return (bytesByte(80n) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, null, null));
  } else if (al_equal(name, "content-length")) {
    if (al_equal(value, "0")) {
      return bytesByte(196n);
    } else {
      return (bytesByte(84n) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, null, null));
    }
  } else if ((al_equal(name, "x-content-type-options") && al_equal(value, "nosniff"))) {
    return bytesByte(253n);
  } else if (al_equal(name, "content-type")) {
    if (al_equal(value, "application/json")) {
      return bytesByte(238n);
    } else if (al_equal(value, "text/html; charset=utf-8")) {
      return bytesByte(244n);
    } else if (al_equal(value, "text/plain")) {
      return bytesByte(245n);
    } else if ((al_equal(value, "application/json; charset=utf-8") ||
      al_equal(value, "text/plain; charset=utf-8"))) {
      return (bytesByte(95n) + bytesByte(29n) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, null, null));
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Encode one field line using only the static table and raw literals. */
// local
/** @param {string} name @param {string} value @returns {string} */
function acr_h3_qpack__encFieldStatic(name, value) {
  const fast = acr_h3_qpack__encFieldFast(name, value);
  if ((al_len(fast) > 0n)) {
    return fast;
  } else {
    const exact = acr_h3_qpack__qpackStaticFind(name, value, true);
    if ((exact >= 0n)) {
      return acr_h3_qpack__qpackEncodeInt(192n, 6n, exact);
    } else {
      const ni = acr_h3_qpack__qpackStaticFind(name, "", null);
      if ((ni >= 0n)) {
        return (acr_h3_qpack__qpackEncodeInt(80n, 4n, ni) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, null, null));
      } else {
        return (acr_h3_qpack__qpackEncodeStr(32n, 3n, name, null, null) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, null, null));
      }
    }
  }
}

/** Encode static-only field lines in order. */
// local
/** @param {readonly [string, string][]} fs @param {readonly string[]} acc @returns {string} */
function acr_h3_qpack__encFieldsStatic(fs, acc) {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_h3_qpack__encFieldsStatic(tail(fs), cons(acr_h3_qpack__encFieldStatic(head(head(fs)), tail(head(fs))), acc));
  }
}

/** Encode a static-only field section (Required Insert Count = 0, Delta Base = 0). */
/** @param {readonly [string, string][]} fields @returns {string} */
function acr_h3_qpack__qpackEncodeFieldSectionStatic(fields) {
  return (bytesByte(0n) + bytesByte(0n) + acr_h3_qpack__encFieldsStatic(fields, null));
}

/** Decode one static-only field line at off (rejecting dynamic refs and Huffman literals), bounded by rem bytes. */
// local
/** @param {string} s @param {bigint} off @param {bigint} rem @returns {([[string, string], bigint] | null)} */
function acr_h3_qpack__decFieldStatic(s, off, rem) {
  if ((rem < 0n)) {
    return null;
  } else {
    const b = al_at(s, off);
    if (((b & 192n) === 192n)) {
      const r = acr_h3_qpack__qpackDecodeInt(s, off, 6n);
      if (((r === null) || (head(r) < 0n) || (head(r) >= 99n))) {
        return null;
      } else {
        return cons(cons(acr_h3_qpack__qpackStaticName(head(r)), acr_h3_qpack__qpackStaticVal(head(r))), tail(r));
      }
    } else if (((b & 208n) === 80n)) {
      const r = acr_h3_qpack__qpackDecodeInt(s, off, 4n);
      if (((r === null) || (head(r) < 0n) || (head(r) >= 99n))) {
        return null;
      } else {
        const nm = acr_h3_qpack__qpackStaticName(head(r));
        const vbud = al_wrap((rem - al_len(nm)));
        if ((vbud < 0n)) {
          return null;
        } else {
          const v = acr_h3_qpack__qpackDecodeStr(s, tail(r), 7n, null, null, vbud);
          if ((v === null)) {
            return null;
          } else {
            return cons(cons(nm, head(v)), tail(v));
          }
        }
      }
    } else if (((b & 224n) === 32n)) {
      const nm = acr_h3_qpack__qpackDecodeStr(s, off, 3n, null, null, rem);
      if ((nm === null)) {
        return null;
      } else {
        const vbud = al_wrap((rem - al_len(head(nm))));
        if ((vbud < 0n)) {
          return null;
        } else {
          const v = acr_h3_qpack__qpackDecodeStr(s, tail(nm), 7n, null, null, vbud);
          if ((v === null)) {
            return null;
          } else {
            return cons(cons(head(nm), head(v)), tail(v));
          }
        }
      }
    } else {
      return null;
    }
  }
}

/** Decode static-only field lines enforcing RFC 9114 field section size and line limits before allocating literals. */
// local
/** @param {string} s @param {bigint} off @param {bigint} size @param {bigint} n @param {readonly [string, string][]} acc @returns {(readonly [string, string][] | null)} */
function acr_h3_qpack__decFieldsStatic(s, off, size, n, acc) {
  if ((off >= al_len(s))) {
    return reverse(acc);
  } else if ((n >= acr_h3_qpack__maxFieldLines())) {
    return null;
  } else {
    const r = acr_h3_qpack__decFieldStatic(s, off, al_wrap((al_wrap((acr_h3_qpack__maxFieldSectionSize() - size)) - 32n)));
    if ((r === null)) {
      return null;
    } else {
      const sz = al_wrap((size + al_wrap((32n + al_wrap((al_len(head(head(r))) + al_len(tail(head(r)))))))));
      if ((sz > acr_h3_qpack__maxFieldSectionSize())) {
        return null;
      } else {
        return acr_h3_qpack__decFieldsStatic(s, tail(r), sz, al_wrap((n + 1n)), cons(head(r), acc));
      }
    }
  }
}

/** Decode a static-only field section (zero RIC, non-negative base, no dynamic refs or Huffman). */
/** @param {string} s @returns {(readonly [string, string][] | null)} */
function acr_h3_qpack__qpackDecodeFieldSectionStatic(s) {
  const ric = acr_h3_qpack__qpackDecodeInt(s, 0n, 8n);
  if (((ric === null) ||
    (!(head(ric) === 0n)) ||
    (tail(ric) >= al_len(s)) ||
    ((al_at(s, tail(ric)) & 128n) === 128n))) {
    return null;
  } else {
    const base = acr_h3_qpack__qpackDecodeInt(s, tail(ric), 7n);
    if ((base === null)) {
      return null;
    } else {
      return acr_h3_qpack__decFieldsStatic(s, tail(base), 0n, 0n, null);
    }
  }
}

/** Minimum referenced absolute index across a stream's unacknowledged sections. */
// local
/** @param {readonly AcrH3Qpack__QpackSecRef[]} rs @param {bigint} best @returns {bigint} */
function acr_h3_qpack__refsMinAbs(rs, best) {
  if ((rs === null)) {
    return best;
  } else {
    const m = acr_h3_qpack__qpacksecrefMinRef(head(rs));
    return acr_h3_qpack__refsMinAbs(tail(rs), ((m < best) ? m : best));
  }
}

/** Minimum referenced absolute index across all streams in unacked, bounded above by best. */
// local
/** @param {ReadonlyMap<bigint, readonly AcrH3Qpack__QpackSecRef[]>} ua @param {readonly bigint[]} ks @param {bigint} best @returns {bigint} */
function acr_h3_qpack__unackedMinAbs(ua, ks, best) {
  if ((ks === null)) {
    return best;
  } else {
    return acr_h3_qpack__unackedMinAbs(ua, tail(ks), acr_h3_qpack__refsMinAbs((ua.get(head(ks)) ?? null), best));
  }
}

/** Exclusive upper bound on absolute indices safe to evict (never evict unacked or >= known-received). */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} curMinAbs @returns {bigint} */
function acr_h3_qpack__safeEvictLimit(tbl, curMinAbs) {
  const kr = acr_h3_qpack__qpacktableKnownReceived(tbl);
  const u = (
    (acr_h3_qpack__qpacktableUnackedCount(tbl) <= 0n)
      ? kr
      : acr_h3_qpack__unackedMinAbs(acr_h3_qpack__qpacktableUnacked(tbl), mapKeys(acr_h3_qpack__qpacktableUnacked(tbl)), kr)
  );
  if (((curMinAbs >= 0n) && (curMinAbs < u))) {
    return curMinAbs;
  } else {
    return u;
  }
}

/** True when evicting only entries strictly below lim suffices to bring table size <= target. */
// local
/** @param {ReadonlyMap<bigint, AcrH3Qpack__QpackEntry>} entries @param {bigint} size @param {bigint} dropped @param {bigint} lim @param {bigint} target @returns {boolean} */
function acr_h3_qpack__canEvictTo(entries, size, dropped, lim, target) {
  if ((size <= target)) {
    return true;
  } else if (((dropped >= lim) || (!entries.has(dropped)))) {
    return null;
  } else {
    const ns = al_wrap((size - acr_h3_qpack__qpackentrySize((entries.get(dropped) ?? null))));
    return acr_h3_qpack__canEvictTo(entries, ((ns < 0n) ? 0n : ns), al_wrap((dropped + 1n)), lim, target);
  }
}

/** True when any unacknowledged section in rs has Required Insert Count > known-received. */
// local
/** @param {readonly AcrH3Qpack__QpackSecRef[]} rs @param {bigint} kr @returns {boolean} */
function acr_h3_qpack__refsBlockingP(rs, kr) {
  if ((rs === null)) {
    return null;
  } else if ((acr_h3_qpack__qpacksecrefRic(head(rs)) > kr)) {
    return true;
  } else {
    return acr_h3_qpack__refsBlockingP(tail(rs), kr);
  }
}

/** Count streams with at least one potentially blocking unacknowledged section. */
// local
/** @param {ReadonlyMap<bigint, readonly AcrH3Qpack__QpackSecRef[]>} ua @param {readonly bigint[]} ks @param {bigint} kr @param {bigint} acc @returns {bigint} */
function acr_h3_qpack__countBlockedLoop(ua, ks, kr, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return acr_h3_qpack__countBlockedLoop(ua, tail(ks), kr, (
      al_truthy(acr_h3_qpack__refsBlockingP((ua.get(head(ks)) ?? null), kr))
        ? al_wrap((acc + 1n))
        : acc
    ));
  }
}

/** Number of currently potentially-blocking streams tracked by encoder table tbl (RFC 9204 Section 2.1.2). */
/** @param {AcrH3Qpack__QpackTable} tbl @returns {bigint} */
function acr_h3_qpack__qpackTableBlockedCount(tbl) {
  if ((acr_h3_qpack__qpacktableUnackedCount(tbl) <= 0n)) {
    return 0n;
  } else {
    return acr_h3_qpack__countBlockedLoop(acr_h3_qpack__qpacktableUnacked(tbl), mapKeys(acr_h3_qpack__qpacktableUnacked(tbl)), acr_h3_qpack__qpacktableKnownReceived(tbl), 0n);
  }
}

/** True when stream sid is permitted to emit a blocking section (RIC > known-received) under max-blocked. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} sid @returns {boolean} */
function acr_h3_qpack__canBlockStream(tbl, sid) {
  const mb = acr_h3_qpack__qpacktableMaxBlocked(tbl);
  if ((mb <= 0n)) {
    return null;
  } else if (((sid >= 0n) &&
    acr_h3_qpack__qpacktableUnacked(tbl).has(sid) &&
    al_truthy(acr_h3_qpack__refsBlockingP((acr_h3_qpack__qpacktableUnacked(tbl).get(sid) ?? null), acr_h3_qpack__qpacktableKnownReceived(tbl))))) {
    return true;
  } else {
    return al_bool((acr_h3_qpack__qpackTableBlockedCount(tbl) < mb));
  }
}

/** Encode a literal field line with static name ref when available, else literal name. */
// local
/** @param {bigint} sni @param {string} name @param {string} value @param {boolean} useHuff @param {huff.Hufftable} ht @returns {string} */
function acr_h3_qpack__encLitField(sni, name, value, useHuff, ht) {
  if ((sni >= 0n)) {
    return (acr_h3_qpack__qpackEncodeInt(80n, 4n, sni) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, useHuff, ht));
  } else {
    return (acr_h3_qpack__qpackEncodeStr(32n, 3n, name, useHuff, ht) + acr_h3_qpack__qpackEncodeStr(0n, 7n, value, useHuff, ht));
  }
}

/**
 * Encode one field line with safe eviction and peer blocked-stream enforcement; tracks (max-abs . min-abs).
 * Returns (tbl . (inst-str . (field-line-str . (max-abs . min-abs)))).
 */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} base @param {string} name @param {string} value @param {boolean} useHuff @param {boolean} canBlock @param {bigint} maxAbs @param {bigint} minAbs @returns {[AcrH3Qpack__QpackTable, [string, [string, [bigint, bigint]]]]} */
function acr_h3_qpack__encFieldDyn(tbl, base, name, value, useHuff, canBlock, maxAbs, minAbs) {
  const ht = acr_h3_qpack__qpacktableHuff(tbl);
  const fast = acr_h3_qpack__encFieldFast(name, value);
  const mm = cons(maxAbs, minAbs);
  if ((al_len(fast) > 0n)) {
    return cons(tbl, cons("", cons(fast, mm)));
  } else {
    const sexact = acr_h3_qpack__qpackStaticFind(name, value, true);
    if ((sexact >= 0n)) {
      return cons(tbl, cons("", cons(acr_h3_qpack__qpackEncodeInt(192n, 6n, sexact), mm)));
    } else {
      const tbl1 = acr_h3_qpack__qpackEnsureIndexed(tbl);
      const maxRef = (
        al_truthy(canBlock)
          ? al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl1) - 1n))
          : al_wrap((acr_h3_qpack__qpacktableKnownReceived(tbl1) - 1n))
      );
      const dexact = acr_h3_qpack__qpackTableFindUpto(tbl1, maxRef, name, value);
      if ((dexact >= 0n)) {
        const line = (
          (dexact < base)
            ? acr_h3_qpack__qpackEncodeInt(128n, 6n, al_wrap((al_wrap((base - 1n)) - dexact)))
            : acr_h3_qpack__qpackEncodeInt(16n, 4n, al_wrap((dexact - base)))
        );
        const nmax = ((dexact > maxAbs) ? dexact : maxAbs);
        const nmin = (((minAbs < 0n) || (dexact < minAbs)) ? dexact : minAbs);
        return cons(tbl1, cons("", cons(line, cons(nmax, nmin))));
      } else {
        const esz = acr_h3_qpack__qpackEntrySize(name, value);
        const cap = acr_h3_qpack__qpacktableCap(tbl1);
        const sni = acr_h3_qpack__qpackStaticFind(name, "", null);
        const lit = acr_h3_qpack__encLitField(sni, name, value, useHuff, ht);
        const already = (
          al_bool((!al_truthy(canBlock))) &&
          al_bool((acr_h3_qpack__qpackTableFind(tbl1, name, value, true) >= 0n))
        );
        const evLim = acr_h3_qpack__safeEvictLimit(tbl1, minAbs);
        const safeIns = (
          (!al_truthy(already))
            ? (
              (cap > 0n)
                ? (
                  (esz <= cap)
                    ? acr_h3_qpack__canEvictTo(acr_h3_qpack__qpacktableEntries(tbl1), acr_h3_qpack__qpacktableSize(tbl1), acr_h3_qpack__qpacktableDroppedCount(tbl1), evLim, al_wrap((cap - esz)))
                    : null
                )
                : null
            )
            : null
        );
        if ((!al_truthy(safeIns))) {
          return cons(tbl1, cons("", cons(lit, mm)));
        } else {
          const dni = ((sni >= 0n) ? -1n : acr_h3_qpack__qpackTableFind(tbl1, name, "", null));
          const inst = ((sni >= 0n) ? acr_h3_qpack__qpackEncInsertNameRef(true, sni, value, useHuff, ht) : ((dni >= 0n) ? acr_h3_qpack__qpackEncInsertNameRef(null, al_wrap((al_wrap((acr_h3_qpack__qpacktableInsertCount(tbl1) - 1n)) - dni)), value, useHuff, ht) : acr_h3_qpack__qpackEncInsertLiteral(name, value, useHuff, ht)));
          const t2 = acr_h3_qpack__qpackTableInsert(tbl1, name, value);
          if ((t2 === null)) {
            return cons(tbl1, cons("", cons(lit, mm)));
          } else if ((!al_truthy(canBlock))) {
            return cons(t2, cons(inst, cons(lit, mm)));
          } else {
            const nabs = al_wrap((acr_h3_qpack__qpacktableInsertCount(t2) - 1n));
            const line = acr_h3_qpack__qpackEncodeInt(16n, 4n, al_wrap((nabs - base)));
            const nmax = ((nabs > maxAbs) ? nabs : maxAbs);
            const nmin = (((minAbs < 0n) || (nabs < minAbs)) ? nabs : minAbs);
            return cons(t2, cons(inst, cons(line, cons(nmax, nmin))));
          }
        }
      }
    }
  }
}

/** Fold dynamic field line encoding across fields with fixed Base = initial insert-count. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} sid @param {bigint} base @param {readonly [string, string][]} fs @param {boolean} useHuff @param {boolean} canBlock @param {readonly string[]} insts @param {readonly string[]} lines @param {bigint} maxAbs @param {bigint} minAbs @returns {AcrH3Qpack__QpackEncRes} */
function acr_h3_qpack__encFieldsDynLoop(tbl, sid, base, fs, useHuff, canBlock, insts, lines, maxAbs, minAbs) {
  if ((fs === null)) {
    const ric = ((maxAbs < 0n) ? 0n : al_wrap((maxAbs + 1n)));
    const eric = acr_h3_qpack__qpackEncodeRic(acr_h3_qpack__qpacktablePeerMaxCap(tbl), ric);
    const prefix = ((ric === 0n) ? (bytesByte(0n) + bytesByte(0n)) : ((base >= ric) ? (acr_h3_qpack__qpackEncodeInt(0n, 8n, eric) + acr_h3_qpack__qpackEncodeInt(0n, 7n, al_wrap((base - ric)))) : (acr_h3_qpack__qpackEncodeInt(0n, 8n, eric) + acr_h3_qpack__qpackEncodeInt(128n, 7n, al_wrap((al_wrap((ric - base)) - 1n))))));
    const tbl2 = (
      (ric <= 0n)
        ? tbl
        : (() => {
          const ua = acr_h3_qpack__qpacktableUnacked(tbl);
          const prev = (ua.has(sid) ? (ua.get(sid) ?? null) : null);
          return acr_h3_qpack__qpacktableWithUnackedCount(acr_h3_qpack__qpacktableWithUnacked(tbl, mapPut(ua, sid, append(prev, [acr_h3_qpack__makeQpacksecref(ric, minAbs)]))), al_wrap((acr_h3_qpack__qpacktableUnackedCount(tbl) + 1n)));
        })()
    );
    return acr_h3_qpack__makeQpackencres(
      tbl2,
      bytesConcat(reverse(insts)),
      (prefix + bytesConcat(reverse(lines))),
      ric
    );
  } else {
    const f = head(fs);
    const r = acr_h3_qpack__encFieldDyn(tbl, base, head(f), tail(f), useHuff, canBlock, maxAbs, minAbs);
    const t2 = head(r);
    const inst = head(tail(r));
    const line = head(tail(tail(r)));
    const mm = tail(tail(tail(r)));
    return acr_h3_qpack__encFieldsDynLoop(t2, sid, base, tail(fs), useHuff, canBlock, ((al_len(inst) > 0n) ? cons(inst, insts) : insts), cons(line, lines), head(mm), tail(mm));
  }
}

/**
 * Encode a field section for stream sid using QPACK dynamic table tbl (static-only when cap == 0
 * or when tracked unacknowledged sections reach max-unacked-sections).
 */
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} sid @param {readonly [string, string][]} fields @param {boolean} useHuff @returns {AcrH3Qpack__QpackEncRes} */
function acr_h3_qpack__qpackEncodeSectionStream(tbl, sid, fields, useHuff) {
  if (((acr_h3_qpack__qpacktableCap(tbl) <= 0n) ||
    (acr_h3_qpack__qpacktableUnackedCount(tbl) >= acr_h3_qpack__maxUnackedSections()))) {
    return acr_h3_qpack__makeQpackencres(tbl, "", acr_h3_qpack__qpackEncodeFieldSectionStatic(fields), 0n);
  } else {
    return acr_h3_qpack__encFieldsDynLoop(tbl, sid, acr_h3_qpack__qpacktableInsertCount(tbl), fields, useHuff, acr_h3_qpack__canBlockStream(tbl, sid), null, null, -1n, -1n);
  }
}

/** Encode a field section using QPACK dynamic table tbl without an explicit stream id (sid = -1). */
/** @param {AcrH3Qpack__QpackTable} tbl @param {readonly [string, string][]} fields @param {boolean} useHuff @returns {AcrH3Qpack__QpackEncRes} */
function acr_h3_qpack__qpackEncodeSectionDyn(tbl, fields, useHuff) {
  return acr_h3_qpack__qpackEncodeSectionStream(tbl, -1n, fields, useHuff);
}

/** Look up a dynamic entry at abs-idx, verifying it is strictly below ric and not evicted. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} abs_2 @param {bigint} ric @returns {(AcrH3Qpack__QpackEntry | null)} */
function acr_h3_qpack__dynChecked(tbl, abs_2, ric) {
  if (((abs_2 < 0n) || (abs_2 >= ric))) {
    return null;
  } else {
    return acr_h3_qpack__qpackTableGetAbs(tbl, abs_2);
  }
}

/**
 * Decode one dynamic-capable RFC 9204 Section 4.5 field line at off, validating indices and enforcing rem budget first.
 * Returns ((name . value) . (next-off . ref-abs)), with ref-abs = -1 when no dynamic entry is referenced.
 */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} base @param {bigint} ric @param {string} s @param {bigint} off @param {bigint} rem @returns {([[string, string], [bigint, bigint]] | null)} */
function acr_h3_qpack__decFieldDyn(tbl, base, ric, s, off, rem) {
  if ((rem < 0n)) {
    return null;
  } else {
    const b = al_at(s, off);
    const ht = acr_h3_qpack__qpacktableHuff(tbl);
    if (((b & 128n) === 128n)) {
      const isSt = al_bool(((b & 64n) === 64n));
      const r = acr_h3_qpack__qpackDecodeInt(s, off, 6n);
      if ((r === null)) {
        return null;
      } else if (al_truthy(isSt)) {
        if (((head(r) < 0n) || (head(r) >= 99n))) {
          return null;
        } else {
          return cons(
            cons(acr_h3_qpack__qpackStaticName(head(r)), acr_h3_qpack__qpackStaticVal(head(r))),
            cons(tail(r), -1n)
          );
        }
      } else {
        const abs_2 = al_wrap((al_wrap((base - 1n)) - head(r)));
        const e = acr_h3_qpack__dynChecked(tbl, abs_2, ric);
        if ((e === null)) {
          return null;
        } else {
          return cons(cons(acr_h3_qpack__qpackentryName(e), acr_h3_qpack__qpackentryValue(e)), cons(tail(r), abs_2));
        }
      }
    } else if (((b & 240n) === 16n)) {
      const r = acr_h3_qpack__qpackDecodeInt(s, off, 4n);
      if ((r === null)) {
        return null;
      } else {
        const abs_2 = al_wrap((base + head(r)));
        const e = acr_h3_qpack__dynChecked(tbl, abs_2, ric);
        if ((e === null)) {
          return null;
        } else {
          return cons(cons(acr_h3_qpack__qpackentryName(e), acr_h3_qpack__qpackentryValue(e)), cons(tail(r), abs_2));
        }
      }
    } else if (((b & 192n) === 64n)) {
      const isSt = al_bool(((b & 16n) === 16n));
      const r = acr_h3_qpack__qpackDecodeInt(s, off, 4n);
      if ((r === null)) {
        return null;
      } else {
        const abs_2 = (al_truthy(isSt) ? -1n : al_wrap((al_wrap((base - 1n)) - head(r))));
        const nm = (
          al_truthy(isSt)
            ? (((head(r) < 0n) || (head(r) >= 99n)) ? null : acr_h3_qpack__qpackStaticName(head(r)))
            : (() => {
              const e = acr_h3_qpack__dynChecked(tbl, abs_2, ric);
              if ((e === null)) {
                return null;
              } else {
                return acr_h3_qpack__qpackentryName(e);
              }
            })()
        );
        if ((nm === null)) {
          return null;
        } else {
          const vbud = al_wrap((rem - al_len(nm)));
          if ((vbud < 0n)) {
            return null;
          } else {
            const v = acr_h3_qpack__qpackDecodeStr(s, tail(r), 7n, true, ht, vbud);
            if ((v === null)) {
              return null;
            } else {
              return cons(cons(nm, head(v)), cons(tail(v), abs_2));
            }
          }
        }
      }
    } else if (((b & 224n) === 32n)) {
      const nm = acr_h3_qpack__qpackDecodeStr(s, off, 3n, true, ht, rem);
      if ((nm === null)) {
        return null;
      } else {
        const vbud = al_wrap((rem - al_len(head(nm))));
        if ((vbud < 0n)) {
          return null;
        } else {
          const v = acr_h3_qpack__qpackDecodeStr(s, tail(nm), 7n, true, ht, vbud);
          if ((v === null)) {
            return null;
          } else {
            return cons(cons(head(nm), head(v)), cons(tail(v), -1n));
          }
        }
      }
    } else if (((b & 240n) === 0n)) {
      const r = acr_h3_qpack__qpackDecodeInt(s, off, 3n);
      if ((r === null)) {
        return null;
      } else {
        const abs_2 = al_wrap((base + head(r)));
        const e = acr_h3_qpack__dynChecked(tbl, abs_2, ric);
        if ((e === null)) {
          return null;
        } else {
          const vbud = al_wrap((rem - al_len(acr_h3_qpack__qpackentryName(e))));
          if ((vbud < 0n)) {
            return null;
          } else {
            const v = acr_h3_qpack__qpackDecodeStr(s, tail(r), 7n, true, ht, vbud);
            if ((v === null)) {
              return null;
            } else {
              return cons(cons(acr_h3_qpack__qpackentryName(e), head(v)), cons(tail(v), abs_2));
            }
          }
        }
      }
    } else {
      return null;
    }
  }
}

/** Decode dynamic field lines until end of section, enforcing size, line-count, and exact RFC 9204 Section 4.5.1.1 RIC. */
// local
/** @param {AcrH3Qpack__QpackTable} tbl @param {bigint} base @param {bigint} ric @param {string} s @param {bigint} off @param {bigint} size @param {bigint} n @param {bigint} maxRef @param {readonly [string, string][]} acc @returns {AcrH3Qpack__QpackDecRes} */
function acr_h3_qpack__decFieldsDynLoop(tbl, base, ric, s, off, size, n, maxRef, acc) {
  if ((off >= al_len(s))) {
    if ((al_wrap((maxRef + 1n)) === ric)) {
      return acr_h3_qpack__makeQpackdecres(0n, reverse(acc), ric, 0n);
    } else {
      return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
    }
  } else if ((n >= acr_h3_qpack__maxFieldLines())) {
    return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
  } else {
    const r = acr_h3_qpack__decFieldDyn(tbl, base, ric, s, off, al_wrap((al_wrap((acr_h3_qpack__maxFieldSectionSize() - size)) - 32n)));
    if ((r === null)) {
      return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
    } else {
      const fld = head(r);
      const nxt = head(tail(r));
      const ref = tail(tail(r));
      const m2 = ((ref > maxRef) ? ref : maxRef);
      const sz = al_wrap((size + al_wrap((32n + al_wrap((al_len(head(fld)) + al_len(tail(fld))))))));
      if ((sz > acr_h3_qpack__maxFieldSectionSize())) {
        return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
      } else {
        return acr_h3_qpack__decFieldsDynLoop(tbl, base, ric, s, nxt, sz, al_wrap((n + 1n)), m2, cons(fld, acc));
      }
    }
  }
}

/**
 * Decode a QPACK field section against dynamic table tbl: returns status 0 (ok), 1 (blocked on ric),
 * or 2 (QPACK_DECOMPRESSION_FAILED = 512).
 */
/** @param {AcrH3Qpack__QpackTable} tbl @param {string} s @returns {AcrH3Qpack__QpackDecRes} */
function acr_h3_qpack__qpackDecodeSectionDyn(tbl, s) {
  const eric = acr_h3_qpack__qpackDecodeInt(s, 0n, 8n);
  if (((eric === null) || (tail(eric) >= al_len(s)))) {
    return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
  } else {
    const ric = acr_h3_qpack__qpackDecodeRic(acr_h3_qpack__qpacktableMaxCap(tbl), acr_h3_qpack__qpacktableInsertCount(tbl), head(eric));
    if ((ric < 0n)) {
      return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
    } else if ((ric > acr_h3_qpack__qpacktableInsertCount(tbl))) {
      return acr_h3_qpack__makeQpackdecres(1n, null, ric, 0n);
    } else {
      const sb = al_at(s, tail(eric));
      const neg = al_bool(((sb & 128n) === 128n));
      const db = acr_h3_qpack__qpackDecodeInt(s, tail(eric), 7n);
      if ((db === null)) {
        return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
      } else {
        const base = (al_truthy(neg) ? al_wrap((al_wrap((ric - head(db))) - 1n)) : al_wrap((ric + head(db))));
        if ((base < 0n)) {
          return acr_h3_qpack__makeQpackdecres(2n, null, 0n, 512n);
        } else {
          return acr_h3_qpack__decFieldsDynLoop(tbl, base, ric, s, tail(db), 0n, 0n, -1n, null);
        }
      }
    }
  }
}

