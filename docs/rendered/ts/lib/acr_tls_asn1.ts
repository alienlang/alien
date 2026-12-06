// [Alien pure view (ts) | 88 fns, 4 structs | 3 effectful]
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
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as acr_net from "./acr_net";

import * as acr_tls_crypto from "./acr_tls_crypto";

import * as r from "./result";

import * as pqc from "./exp/x509_pqc";

export namespace acr_tls_asn1 {
  // export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

  /** Compare ASCII DNS names case-insensitively without allocating normalized copies. */
  // local
  function dnsEqualLoop(a: string, b: string, i: bigint): boolean {
    return (
      (i === al_len(a))
        ? true
        : (
          (asciiLowerByte(al_at(a, i)) === asciiLowerByte(al_at(b, i)))
            ? dnsEqualLoop(a, b, al_wrap((i + 1n)))
            : null
        )
    );
  }

  /** Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes. */
  // local
  function dnsEqual(a: string, b: string): boolean {
    return (
      (al_len(a) === al_len(b))
        ? (
          (bytesFindByte(a, 0n, 0n) < 0n)
            ? ((bytesFindByte(b, 0n, 0n) < 0n) ? dnsEqualLoop(a, b, 0n) : null)
            : null
        )
        : null
    );
  }

  /** Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end). */
  // local
  function parseIpv4Octet(s: string, off: bigint, end: bigint, val: bigint, digits: bigint): [bigint, bigint] | null {
    if ((off >= end)) {
      if ((digits > 0n)) {
        return cons(val, off);
      } else {
        return null;
      }
    } else {
      const c = al_at(s, off);
      if ((c === 46n)) {
        if ((digits > 0n)) {
          return cons(val, off);
        } else {
          return null;
        }
      } else if (((c >= 48n) && (c <= 57n))) {
        if (((digits >= 3n) || ((digits > 0n) && (val === 0n)))) {
          return null;
        } else {
          const next = al_wrap((al_wrap((val * 10n)) + al_wrap((c - 48n))));
          if ((next > 255n)) {
            return null;
          } else {
            return parseIpv4Octet(s, al_wrap((off + 1n)), end, next, al_wrap((digits + 1n)));
          }
        }
      } else {
        return null;
      }
    }
  }

  /** Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4. */
  // local
  function parseIpv4Bytes(s: string): string | null {
    const n = al_len(s);
    const o1 = parseIpv4Octet(s, 0n, n, 0n, 0n);
    if (((o1 === null) || (tail(o1) >= n) || (!(al_at(s, tail(o1)) === 46n)))) {
      return null;
    } else {
      const o2 = parseIpv4Octet(s, al_wrap((tail(o1) + 1n)), n, 0n, 0n);
      if (((o2 === null) || (tail(o2) >= n) || (!(al_at(s, tail(o2)) === 46n)))) {
        return null;
      } else {
        const o3 = parseIpv4Octet(s, al_wrap((tail(o2) + 1n)), n, 0n, 0n);
        if (((o3 === null) || (tail(o3) >= n) || (!(al_at(s, tail(o3)) === 46n)))) {
          return null;
        } else {
          const o4 = parseIpv4Octet(s, al_wrap((tail(o3) + 1n)), n, 0n, 0n);
          if (((o4 === null) || (!(tail(o4) === n)))) {
            return null;
          } else {
            return (bytesByte(head(o1)) + bytesByte(head(o2)) + bytesByte(head(o3)) + bytesByte(head(o4)));
          }
        }
      }
    }
  }

  /** Decode one ASCII hexadecimal digit to 0..15, or -1 on invalid input. */
  // local
  function ipv6HexNibble(c: bigint): bigint {
    if (((c >= 48n) && (c <= 57n))) {
      return al_wrap((c - 48n));
    } else if (((c >= 65n) && (c <= 70n))) {
      return al_wrap((c - 55n));
    } else if (((c >= 97n) && (c <= 102n))) {
      return al_wrap((c - 87n));
    } else {
      return -1n;
    }
  }

  /** Format one nibble 0..15 as a lowercase ASCII hex byte. */
  // local
  function ipv6NibbleChar(n: bigint): string {
    return bytesByte(((n < 10n) ? al_wrap((48n + n)) : al_wrap((87n + n))));
  }

  /** Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups. */
  // local
  function formatIpv6Hex(raw: string, i: bigint, acc: readonly string[]): string {
    if ((i >= 16n)) {
      return bytesConcat(reverse(acc));
    } else {
      const hi = al_at(raw, i);
      const lo = al_at(raw, al_wrap((i + 1n)));
      const grp = (ipv6NibbleChar((hi >> 4n)) + ipv6NibbleChar((hi & 15n)) + ipv6NibbleChar((lo >> 4n)) + ipv6NibbleChar((lo & 15n)));
      const acc2 = ((i === 0n) ? cons(grp, acc) : cons(grp, cons(":", acc)));
      return formatIpv6Hex(raw, al_wrap((i + 2n)), acc2);
    }
  }

  /** Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil. */
  // local
  function parseIpv6Group(s: string, off: bigint, end: bigint, val: bigint, digits: bigint): [bigint, bigint] | null {
    if ((off >= end)) {
      if ((digits > 0n)) {
        return cons(val, off);
      } else {
        return null;
      }
    } else {
      const c = al_at(s, off);
      if ((c === 58n)) {
        if ((digits > 0n)) {
          return cons(val, off);
        } else {
          return null;
        }
      } else {
        const d = ipv6HexNibble(c);
        if (((d < 0n) || (digits >= 4n))) {
          return null;
        } else {
          return parseIpv6Group(s, al_wrap((off + 1n)), end, (al_wrap((val << 4n)) | d), al_wrap((digits + 1n)));
        }
      }
    }
  }

  /** Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error. */
  // local
  function parseIpv6Groups(s: string, off: bigint, end: bigint, acc: readonly bigint[]): readonly bigint[] | null {
    const g = parseIpv6Group(s, off, end, 0n, 0n);
    if ((g === null)) {
      return null;
    } else {
      const next = tail(g);
      const acc2 = cons(head(g), acc);
      if ((next === end)) {
        return reverse(acc2);
      } else if (((al_at(s, next) === 58n) && (al_wrap((next + 1n)) < end))) {
        return parseIpv6Groups(s, al_wrap((next + 1n)), end, acc2);
      } else {
        return null;
      }
    }
  }

  /** Prepend count zero 16-bit groups onto acc. */
  // local
  function prependZeros(count: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((count <= 0n)) {
      return acc;
    } else {
      return prependZeros(al_wrap((count - 1n)), cons(0n, acc));
    }
  }

  /** Serialize a list of 16-bit big-endian IPv6 groups into a binary string. */
  // local
  function encodeIpv6Groups(gs: readonly bigint[], acc: readonly string[]): string {
    if ((gs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return encodeIpv6Groups(tail(gs), cons(bytesU16Be(head(gs)), acc));
    }
  }

  /** Format a 16-bit value as four lowercase hex digits (one IPv6 group). */
  // local
  function ipv6Hex16(v: bigint): string {
    return (ipv6NibbleChar(((v >> 12n) & 15n)) + ipv6NibbleChar(((v >> 8n) & 15n)) + ipv6NibbleChar(((v >> 4n) & 15n)) + ipv6NibbleChar((v & 15n)));
  }

  /** Index of the last ":" in s at or before byte i, or -1. */
  // local
  function ipv6LastColon(s: string, i: bigint): bigint {
    if ((i < 0n)) {
      return -1n;
    } else if ((al_at(s, i) === 58n)) {
      return i;
    } else {
      return ipv6LastColon(s, al_wrap((i - 1n)));
    }
  }

  /**
   * Rewrite the RFC 4291 section 2.2 trailing dotted quad (x:x:x:x:x:x:d.d.d.d, e.g. ::ffff:127.0.0.1) as its two
   * 16-bit groups. Returns s unchanged when it has no dot, and "" (never a valid literal) when the text after the
   * last colon is not a canonical IPv4 literal.
   */
  // local
  function ipv6ExpandDottedTail(s: string): string {
    if ((bytesFindByte(s, 0n, 46n) < 0n)) {
      return s;
    } else {
      const c = ipv6LastColon(s, al_wrap((al_len(s) - 1n)));
      const v4 = ((c < 0n) ? null : parseIpv4Bytes(al_sub(s, al_wrap((c + 1n)), al_len(s))));
      if ((v4 === null)) {
        return "";
      } else {
        return (al_sub(s, 0n, al_wrap((c + 1n))) + ipv6Hex16((al_wrap((al_at(v4, 0n) << 8n)) | al_at(v4, 1n))) + ":" + ipv6Hex16((al_wrap((al_at(v4, 2n) << 8n)) | al_at(v4, 3n))));
      }
    }
  }

  /**
   * Parse an RFC 4291 IPv6 literal (supporting :: compression, a trailing dotted-quad IPv4 part and optional
   * brackets) to 16 bytes, or nil.
   */
  // local
  function parseIpv6Bytes(s0: string): string | null {
    const n0 = al_len(s0);
    const s = ipv6ExpandDottedTail((
      ((n0 >= 2n) && (al_at(s0, 0n) === 91n) && (al_at(s0, al_wrap((n0 - 1n))) === 93n))
        ? al_sub(s0, 1n, al_wrap((n0 - 1n)))
        : s0
    ));
    const n = al_len(s);
    const dpos = stringFind(s, "::", 0n);
    if ((dpos < 0n)) {
      const gs = ((n === 0n) ? null : parseIpv6Groups(s, 0n, n, null));
      if (((gs === null) || (!(al_len(gs) === 8n)))) {
        return null;
      } else {
        return encodeIpv6Groups(gs, null);
      }
    } else if ((stringFind(s, "::", al_wrap((dpos + 2n))) >= 0n)) {
      return null;
    } else {
      const rstart = al_wrap((dpos + 2n));
      const leftOk = al_bool((dpos === 0n));
      const rightOk = al_bool((rstart === n));
      const left = (al_truthy(leftOk) ? null : parseIpv6Groups(s, 0n, dpos, null));
      const right = (al_truthy(rightOk) ? null : parseIpv6Groups(s, rstart, n, null));
      if ((((!al_truthy(leftOk)) && (left === null)) || ((!al_truthy(rightOk)) && (right === null)))) {
        return null;
      } else {
        const missing = al_wrap((8n - al_wrap((al_len(left) + al_len(right)))));
        if ((missing <= 0n)) {
          return null;
        } else {
          return encodeIpv6Groups(append(left, prependZeros(missing, right)), null);
        }
      }
    }
  }

  /** Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names. */
  export function hostnameIpLiteral(s: string): boolean {
    return (
      al_bool((bytesFindByte(s, 0n, 58n) >= 0n)) ||
      (al_bool((!(parseIpv4Bytes(s) === null))) || al_bool((!(parseIpv6Bytes(s) === null))))
    );
  }

  /** Drop one trailing root dot from an absolute DNS name; RFC 6125 compares names without it. */
  // local
  function dnsStripRootDot(s: string): string {
    if (((al_len(s) > 0n) && (al_at(s, al_wrap((al_len(s) - 1n))) === 46n))) {
      return al_sub(s, 0n, al_wrap((al_len(s) - 1n)));
    } else {
      return s;
    }
  }

  /** Return t if DNS name s is empty or has an empty label (a leading or trailing dot, or two adjacent dots). */
  // local
  function dnsEmptyLabelP(s: string): boolean {
    return (
      al_bool((al_len(s) === 0n)) ||
      (
        al_bool((al_at(s, 0n) === 46n)) ||
        (
          al_bool((al_at(s, al_wrap((al_len(s) - 1n))) === 46n)) ||
          al_bool((stringFind(s, "..", 0n) >= 0n))
        )
      )
    );
  }

  /**
   * Match one RFC 6125 DNS identity after dropping one trailing root dot from each side: an exact name, or a
   * single left-most "*" label standing for one non-empty host label over a suffix of at least two labels.
   * Empty labels, NULs, IP literals (as host or pattern), a "*" in the host and any other "*" never match.
   */
  // local
  function hostnameDnsPatternMatch(host0: string, pattern0: string): boolean {
    const host = dnsStripRootDot(host0);
    const pattern = dnsStripRootDot(pattern0);
    if ((al_truthy(dnsEmptyLabelP(host)) ||
      al_truthy(dnsEmptyLabelP(pattern)) ||
      (bytesFindByte(host, 0n, 0n) >= 0n) ||
      (bytesFindByte(pattern, 0n, 0n) >= 0n) ||
      (bytesFindByte(host, 0n, 42n) >= 0n) ||
      al_truthy(hostnameIpLiteral(host)) ||
      al_truthy(hostnameIpLiteral(pattern)))) {
      return null;
    } else if ((!((al_len(pattern) > 2n) && (al_at(pattern, 0n) === 42n) && (al_at(pattern, 1n) === 46n)))) {
      return ((bytesFindByte(pattern, 0n, 42n) < 0n) ? dnsEqual(host, pattern) : null);
    } else {
      const suffix = al_sub(pattern, 1n, al_len(pattern));
      const dot2 = bytesFindByte(suffix, 1n, 46n);
      const split = bytesFindByte(host, 0n, 46n);
      return (
        (bytesFindByte(suffix, 0n, 42n) < 0n)
          ? (
            (dot2 >= 0n)
              ? (
                (split > 0n)
                  ? (
                    (al_wrap((al_len(host) - split)) === al_len(suffix))
                      ? dnsEqual(al_sub(host, split, al_len(host)), suffix)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    }
  }

  /** Match one IPv4 or IPv6 literal against a presented iPAddress SAN string. */
  // local
  function hostnameIpPatternMatch(host: string, pattern: string): boolean {
    if (((al_len(host) === 0n) ||
      (al_len(pattern) === 0n) ||
      (bytesFindByte(host, 0n, 0n) >= 0n) ||
      (bytesFindByte(pattern, 0n, 0n) >= 0n))) {
      return null;
    } else if ((!(parseIpv6Bytes(host) === null))) {
      const hb = parseIpv6Bytes(host);
      const pb = parseIpv6Bytes(pattern);
      return (al_bool((!(hb === null))) && (al_bool((!(pb === null))) && al_equal(hb, pb)));
    } else if ((!(parseIpv4Bytes(host) === null))) {
      const hb = parseIpv4Bytes(host);
      const pb = parseIpv4Bytes(pattern);
      return (al_bool((!(hb === null))) && (al_bool((!(pb === null))) && al_equal(hb, pb)));
    } else {
      return null;
    }
  }

  /** Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names. */
  // local
  function hostnamePatternMatch(host: string, pattern: string): boolean {
    if (al_truthy(hostnameIpLiteral(host))) {
      return hostnameIpPatternMatch(host, pattern);
    } else {
      return hostnameDnsPatternMatch(host, pattern);
    }
  }

  /** Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4. */
  export function x509EndpointMatch(host: string, sanDns: readonly string[], sanIps: readonly string[], commonName: string, sanPresent: boolean): boolean {
    if (al_truthy(hostnameIpLiteral(host))) {
      return hostnameIpAnyMatch(host, sanIps);
    } else if (al_truthy(sanPresent)) {
      return hostnameDnsAnyMatch(host, sanDns);
    } else {
      return hostnameDnsPatternMatch(host, commonName);
    }
  }

  /** Match a host against SAN identities, falling back to CN only when SAN is absent. */
  export function x509HostnameMatch(host: string, sanNames: readonly string[], commonName: string, sanPresent: boolean): boolean {
    if (al_truthy(hostnameIpLiteral(host))) {
      return (al_truthy(sanPresent) ? hostnameIpAnyMatch(host, sanNames) : null);
    } else if (al_truthy(sanPresent)) {
      return hostnameDnsAnyMatch(host, sanNames);
    } else {
      return hostnameDnsPatternMatch(host, commonName);
    }
  }

  /** Match a DNS host against any presented dNSName SAN identity. */
  // local
  function hostnameDnsAnyMatch(host: string, names: readonly string[]): boolean {
    return (
      (!(names === null))
        ? al_or(hostnameDnsPatternMatch(host, head(names)), () => hostnameDnsAnyMatch(host, tail(names)))
        : null
    );
  }

  /** Match an IP literal against any presented iPAddress SAN identity. */
  // local
  function hostnameIpAnyMatch(host: string, names: readonly string[]): boolean {
    return (
      (!(names === null))
        ? al_or(hostnameIpPatternMatch(host, head(names)), () => hostnameIpAnyMatch(host, tail(names)))
        : null
    );
  }

  /** Decode one Base64 character, returning -1 for whitespace and -2 for invalid input. */
  // local
  function base64Value(c: bigint): bigint {
    if (((c >= 65n) && (c <= 90n))) {
      return al_wrap((c - 65n));
    } else if (((c >= 97n) && (c <= 122n))) {
      return al_wrap((c - 71n));
    } else if (((c >= 48n) && (c <= 57n))) {
      return al_wrap((al_wrap((c - 48n)) + 52n));
    } else if ((c === 43n)) {
      return 62n;
    } else if ((c === 47n)) {
      return 63n;
    } else if (((c === 9n) || (c === 10n) || (c === 13n) || (c === 32n))) {
      return -1n;
    } else {
      return -2n;
    }
  }

  /** Decode strict padded Base64 while ignoring ASCII whitespace. */
  // local
  function base64DecodeLoop(s: string, i: bigint, bits: bigint, nbits: bigint, padded: boolean, acc: readonly string[]): string | null {
    if ((i >= al_len(s))) {
      if (((nbits >= 6n) ||
        ((nbits > 0n) && (!((bits & al_wrap((al_wrap((1n << (nbits & 63n))) - 1n))) === 0n))))) {
        return null;
      } else {
        return bytesConcat(reverse(acc));
      }
    } else {
      const c = al_at(s, i);
      if ((c === 61n)) {
        return base64PaddingOnly(s, al_wrap((i + 1n)), bits, nbits, acc);
      } else {
        const v = base64Value(c);
        if ((v === -1n)) {
          return base64DecodeLoop(s, al_wrap((i + 1n)), bits, nbits, padded, acc);
        } else if (((v < 0n) || al_truthy(padded))) {
          return null;
        } else {
          const next = (al_wrap((bits << 6n)) | v);
          const count = al_wrap((nbits + 6n));
          if ((count >= 8n)) {
            return base64DecodeLoop(s, al_wrap((i + 1n)), next, al_wrap((count - 8n)), null, cons(bytesByte(((next >> (al_wrap((count - 8n)) & 63n)) & 255n)), acc));
          } else {
            return base64DecodeLoop(s, al_wrap((i + 1n)), next, count, null, acc);
          }
        }
      }
    }
  }

  /** Accept only padding and whitespace after the first Base64 equals sign. */
  // local
  function base64PaddingOnly(s: string, i: bigint, bits: bigint, nbits: bigint, acc: readonly string[]): string | null {
    if ((i >= al_len(s))) {
      if (((nbits === 0n) ||
        (nbits >= 6n) ||
        (!((bits & al_wrap((al_wrap((1n << (nbits & 63n))) - 1n))) === 0n)))) {
        return null;
      } else {
        return bytesConcat(reverse(acc));
      }
    } else {
      const c = al_at(s, i);
      if (((c === 61n) || (base64Value(c) === -1n))) {
        return base64PaddingOnly(s, al_wrap((i + 1n)), bits, nbits, acc);
      } else {
        return null;
      }
    }
  }

  /** Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body. */
  export function pemParseCerts(pem: string): readonly string[] {
    return pemCertLoop(pem, 0n, null);
  }

  /** Scan a PEM bundle without accepting unterminated or mislabeled blocks. */
  // local
  function pemCertLoop(pem: string, off: bigint, acc: readonly string[]): readonly string[] {
    const begin = "-----BEGIN CERTIFICATE-----";
    const finish = "-----END CERTIFICATE-----";
    const start = stringFind(pem, begin, off);
    if ((start < 0n)) {
      return reverse(acc);
    } else {
      const body = al_wrap((start + al_len(begin)));
      const end = stringFind(pem, finish, body);
      if ((end < 0n)) {
        return reverse(acc);
      } else {
        const der = base64DecodeLoop(al_sub(pem, body, end), 0n, 0n, 0n, null, null);
        return pemCertLoop(pem, al_wrap((end + al_len(finish))), ((der === null) ? acc : cons(der, acc)));
      }
    }
  }

  /** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
  /** @caps (!fs-ro !try) */
  export function pemLoadSystemCa(): string {
    const first = xaTry(
      (() => {
        return readFile("/etc/ssl/certs/ca-certificates.crt");
      })
    );
    if (al_eq(al_at(first, 0n), sym("ok"))) {
      return al_at(first, 1n);
    } else {
      const second = xaTry(
        (() => {
          return readFile("/etc/pki/tls/certs/ca-bundle.crt");
        })
      );
      if (al_eq(al_at(second, 0n), sym("ok"))) {
        return al_at(second, 1n);
      } else {
        return "";
      }
    }
  }

  /** DER OID value octets for id-ecPublicKey (1.2.840.10045.2.1). */
  // local
  function oidEcPublicKey(): string {
    return (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(2n) + bytesByte(1n));
  }

  /** DER OID value octets for prime256v1 / secp256r1 (1.2.840.10045.3.1.7). */
  // local
  function oidPrime256v1(): string {
    return (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(3n) + bytesByte(1n) + bytesByte(7n));
  }

  /** True when tlv is an OID TLV whose value octets equal oid. */
  // local
  function derTlvOidIs(der: string, tlv: readonly bigint[] | null, oid: string): boolean {
    return (
      al_bool((!(tlv === null))) &&
      (al_bool((nth(0n, tlv) === 6n)) && al_equal(al_sub(der, nth(1n, tlv), nth(2n, tlv)), oid))
    );
  }

  /** Check optional ECPrivateKey [1] publicKey: absent, or a BIT STRING holding exactly d*G. */
  // local
  function sec1PublicOk(der: string, tlv: readonly bigint[] | null, end: bigint, d: string): boolean {
    if ((tlv === null)) {
      return true;
    } else if (((!(nth(0n, tlv) === 161n)) || (!(nth(3n, tlv) === end)))) {
      return null;
    } else {
      const bits = derReadTlv(der, nth(1n, tlv), nth(2n, tlv));
      return (
        al_bool((!(bits === null))) &&
        (
          al_bool((nth(0n, bits) === 3n)) &&
          (
            al_bool((nth(3n, bits) === nth(2n, tlv))) &&
            (
              al_bool((al_wrap((nth(2n, bits) - nth(1n, bits))) === 66n)) &&
              (
                al_bool((al_at(der, nth(1n, bits)) === 0n)) &&
                al_equal(al_sub(der, al_wrap((nth(1n, bits) + 1n)), nth(2n, bits)), ecdsaP256PublicKeyImpl(d))
              )
            )
          )
        )
      );
    }
  }

  /**
   * Parse a SEC 1 ECPrivateKey spanning der[start..end) on prime256v1: version 1, a 32-byte scalar in
   * [1, n), optional [0] curve (required unless curve-known) and optional [1] matching public key.
   */
  // local
  function parseSec1P256(der: string, start: bigint, end: bigint, curveKnown: boolean): string | null {
    const seq = derReadTlv(der, start, end);
    const okSeq = (
      al_bool((!(seq === null))) &&
      (al_bool((nth(0n, seq) === 48n)) && al_bool((nth(3n, seq) === end)))
    );
    const ver = (al_truthy(okSeq) ? derReadTlv(der, nth(1n, seq), nth(2n, seq)) : null);
    const okVer = (
      al_bool((!(ver === null))) &&
      (
        al_bool((nth(0n, ver) === 2n)) &&
        (
          al_bool((al_wrap((nth(2n, ver) - nth(1n, ver))) === 1n)) &&
          al_bool((al_at(der, nth(1n, ver)) === 1n))
        )
      )
    );
    const key = (al_truthy(okVer) ? derReadTlv(der, nth(3n, ver), nth(2n, seq)) : null);
    if (((key === null) ||
      (!(nth(0n, key) === 4n)) ||
      (!(al_wrap((nth(2n, key) - nth(1n, key))) === 32n)))) {
      return null;
    } else {
      const d = al_sub(der, nth(1n, key), nth(2n, key));
      const stop = nth(2n, seq);
      const afterKey = nth(3n, key);
      const t0 = ((afterKey === stop) ? null : derReadTlv(der, afterKey, stop));
      const params = (((!(t0 === null)) && (nth(0n, t0) === 160n)) ? t0 : null);
      const afterParams = ((params === null) ? afterKey : nth(3n, params));
      const t1 = ((afterParams === stop) ? null : derReadTlv(der, afterParams, stop));
      const curve = ((params === null) ? null : derReadTlv(der, nth(1n, params), nth(2n, params)));
      const curveOk = (
        (params === null)
          ? curveKnown
          : (
            al_truthy(derTlvOidIs(der, curve, oidPrime256v1()))
              ? al_bool((nth(3n, curve) === nth(2n, params)))
              : null
          )
      );
      if ((((afterParams === stop) || (!(t1 === null))) &&
        al_truthy(curveOk) &&
        al_truthy(p256ScalarOk(d)) &&
        al_truthy(sec1PublicOk(der, t1, stop, d)))) {
        return d;
      } else {
        return null;
      }
    }
  }

  /** Parse a PKCS #8 PrivateKeyInfo for Ed25519 (32-byte CurvePrivateKey) or id-ecPublicKey on prime256v1. */
  // local
  function parsePkcs8Key(der: string): [string, string] | null {
    const seq = derReadTlv(der, 0n, al_len(der));
    const okSeq = (
      al_bool((!(seq === null))) &&
      (al_bool((nth(0n, seq) === 48n)) && al_bool((nth(3n, seq) === al_len(der))))
    );
    const ver = (al_truthy(okSeq) ? derReadTlv(der, nth(1n, seq), nth(2n, seq)) : null);
    const okVer = (
      al_bool((!(ver === null))) &&
      (
        al_bool((nth(0n, ver) === 2n)) &&
        (
          al_bool((al_wrap((nth(2n, ver) - nth(1n, ver))) === 1n)) &&
          al_bool((al_at(der, nth(1n, ver)) <= 1n))
        )
      )
    );
    const alg = (al_truthy(okVer) ? derReadTlv(der, nth(3n, ver), nth(2n, seq)) : null);
    const oid = (
      ((alg === null) || (!(nth(0n, alg) === 48n)))
        ? null
        : derReadTlv(der, nth(1n, alg), nth(2n, alg))
    );
    const key = ((oid === null) ? null : derReadTlv(der, nth(3n, alg), nth(2n, seq)));
    if (((key === null) || (!(nth(0n, key) === 4n)))) {
      return null;
    } else if ((x509MldsaAlgLevel(der, alg) > 0n)) {
      return parsePkcs8Mldsa(der);
    } else if ((al_truthy(derTlvOidIs(der, oid, (bytesByte(43n) + bytesByte(101n) + bytesByte(112n)))) &&
      (nth(3n, oid) === nth(2n, alg)))) {
      const inner = derReadTlv(der, nth(1n, key), nth(2n, key));
      if (((!(inner === null)) &&
        (nth(0n, inner) === 4n) &&
        (nth(3n, inner) === nth(2n, key)) &&
        (al_wrap((nth(2n, inner) - nth(1n, inner))) === 32n))) {
        return cons(sym("ed25519"), al_sub(der, nth(1n, inner), nth(2n, inner)));
      } else {
        return null;
      }
    } else if (al_truthy(derTlvOidIs(der, oid, oidEcPublicKey()))) {
      const curve = ((nth(3n, oid) === nth(2n, alg)) ? null : derReadTlv(der, nth(3n, oid), nth(2n, alg)));
      if ((al_truthy(derTlvOidIs(der, curve, oidPrime256v1())) && (nth(3n, curve) === nth(2n, alg)))) {
        const d = parseSec1P256(der, nth(1n, key), nth(2n, key), true);
        if ((d === null)) {
          return null;
        } else {
          return cons(sym("p256"), d);
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }

  /**
   * Decode an ML-DSA PKCS #8 key (seed, expandedKey or both, checked by exp.x509_pqc) to (cons 'mldsaNN seed);
   * nil for an expanded-only key, since TLS signing needs the 32-byte seed.
   */
  // local
  function parsePkcs8Mldsa(der: string): [string, string] | null {
    const __xar_m = pqc.mldsaPkcs8Decode(der);
    if (false) {
      if ((al_len(pqc.mldsaprivkeySeed(k)) === 32n)) {
        return cons(pqc.mldsaKind(pqc.mldsaprivkeyLevel(k)), pqc.mldsaprivkeySeed(k));
      } else {
        return null;
      }
    }
    if (false) {
      return null;
    }
    return null;
  }

  /** Base64-decode the body of the first PEM block labelled label, or nil if absent, unterminated or malformed. */
  // local
  function pemBlock(pem: string, label: string): string | null {
    const begin = ("-----BEGIN " + label + "-----");
    const finish = ("-----END " + label + "-----");
    const at = stringFind(pem, begin, 0n);
    if ((at < 0n)) {
      return null;
    } else {
      const body = al_wrap((at + al_len(begin)));
      const stop = stringFind(pem, finish, body);
      if ((stop < 0n)) {
        return null;
      } else {
        return base64DecodeLoop(al_sub(pem, body, stop), 0n, 0n, 0n, null, null);
      }
    }
  }

  /**
   * Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
   * (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
   * (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
   */
  export function pemParseEcKey(pem: string): [string, string] | null {
    const sec1 = pemBlock(pem, "EC PRIVATE KEY");
    if ((!(sec1 === null))) {
      const d = parseSec1P256(sec1, 0n, al_len(sec1), null);
      if ((d === null)) {
        return null;
      } else {
        return cons(sym("p256"), d);
      }
    } else {
      const pk8 = pemBlock(pem, "PRIVATE KEY");
      if ((pk8 === null)) {
        return null;
      } else {
        return parsePkcs8Key(pk8);
      }
    }
  }

  /** Decode a BasicConstraints extnValue given as a byte list, or nil when x509-parse-basic-constraints rejects it. */
  // local
  function x509BcProbe(bytes: readonly bigint[], acc: readonly string[]): X509Extensions | null {
    if ((bytes === null)) {
      const der = bytesConcat(reverse(acc));
      return x509ParseBasicConstraints(der, 0n, al_len(der), x509ExtensionDefaults());
    } else {
      return x509BcProbe(tail(bytes), cons(bytesByte(head(bytes)), acc));
    }
  }

  /** A CA certificate stub valid from nb through na, for validity-window checks. */
  // local
  function x509WindowCert(nb: bigint, na: bigint): X509Certificate {
    return makeX509certificate(
      "",
      "",
      sym("none"),
      "",
      "",
      "",
      nb,
      na,
      "",
      null,
      null,
      null,
      true,
      -1n,
      null,
      null,
      null,
      true,
      makeX509publickey(sym("none"), "", 0n),
      true
    );
  }

  /**
   * Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
   * certificate validity window under the trailing epoch clock.
   */
  export function x509SelfCheck(): boolean {
    const empty = x509BcProbe([48n, 0n], null);
    const ca = x509BcProbe([48n, 3n, 1n, 1n, 255n], null);
    const ca0 = x509BcProbe([48n, 6n, 1n, 1n, 255n, 2n, 1n, 0n], null);
    const v6 = parseIpv6Bytes("::ffff:127.0.0.1");
    return (
      (!(empty === null))
        ? (
          (!al_truthy(x509extensionsIsCa(empty)))
            ? (
              (x509extensionsPathLen(empty) === -1n)
                ? (
                  (!(ca === null))
                    ? (
                      al_truthy(x509extensionsIsCa(ca))
                        ? (
                          (x509extensionsPathLen(ca) === -1n)
                            ? (
                              (!(ca0 === null))
                                ? (
                                  al_truthy(x509extensionsIsCa(ca0))
                                    ? (
                                      (x509extensionsPathLen(ca0) === 0n)
                                        ? (
                                          (x509BcProbe([48n, 2n, 255n, 255n], null) === null)
                                            ? (
                                              (x509BcProbe([48n, 3n, 1n, 1n, 1n], null) === null)
                                                ? (
                                                  (x509BcProbe([48n, 4n, 1n, 2n, 255n, 255n], null) === null)
                                                    ? (
                                                      (x509BcProbe([48n, 5n, 1n, 1n, 255n, 255n, 255n], null) === null)
                                                        ? (
                                                          (x509BcProbe([48n, 8n, 1n, 1n, 255n, 2n, 1n, 0n, 5n, 0n], null) === null)
                                                            ? (
                                                              (x509BcProbe([48n, 3n, 4n, 1n, 0n], null) === null)
                                                                ? (
                                                                  (!(al_truthy(hostnameDnsPatternMatch("bank.com.", "*.com."))))
                                                                    ? (
                                                                      (!(al_truthy(hostnameDnsPatternMatch("bank.com", "*.com"))))
                                                                        ? (
                                                                          (!(al_truthy(hostnameDnsPatternMatch("a..com", "*..com"))))
                                                                            ? (
                                                                              (!(al_truthy(hostnameDnsPatternMatch("a.b.com", "*.*.com"))))
                                                                                ? (
                                                                                  (!(al_truthy(hostnameDnsPatternMatch("127.0.0.1.", "127.0.0.1."))))
                                                                                    ? (
                                                                                      (!(al_truthy(hostnameDnsPatternMatch("www.example.com..", "www.example.com"))))
                                                                                        ? (
                                                                                          al_truthy(hostnameDnsPatternMatch("www.example.com.", "www.example.com"))
                                                                                            ? (
                                                                                              al_truthy(hostnameDnsPatternMatch("a.example.com", "*.example.com."))
                                                                                                ? (
                                                                                                  (!(v6 === null))
                                                                                                    ? (
                                                                                                      al_equal(v6, parseIpv6Bytes("0:0:0:0:0:ffff:7f00:1"))
                                                                                                        ? (
                                                                                                          (!(parseIpv6Bytes("[::1.2.3.4]") === null))
                                                                                                            ? (
                                                                                                              al_equal(parseIpv6Bytes("[::1.2.3.4]"), parseIpv6Bytes("::102:304"))
                                                                                                                ? (
                                                                                                                  (parseIpv6Bytes("::ffff:127.0.0.256") === null)
                                                                                                                    ? (
                                                                                                                      (parseIpv6Bytes("1:2:3:4:5:6:7:1.2.3.4") === null)
                                                                                                                        ? (
                                                                                                                          (parseIpv6Bytes("::ffff:1.2.3.4:5") === null)
                                                                                                                            ? (
                                                                                                                              (parseIpv6Bytes("1.2.3.4") === null)
                                                                                                                                ? (
                                                                                                                                  al_truthy(x509IssuerValid(x509WindowCert(1001n, 2000n), 1000n))
                                                                                                                                    ? (
                                                                                                                                      (!(al_truthy(x509IssuerValid(x509WindowCert(1002n, 2000n), 1000n))))
                                                                                                                                        ? (
                                                                                                                                          al_truthy(x509IssuerValid(x509WindowCert(0n, 1000n), 1000n))
                                                                                                                                            ? al_bool((!(al_truthy(x509IssuerValid(x509WindowCert(0n, 999n), 1000n)))))
                                                                                                                                            : null
                                                                                                                                        )
                                                                                                                                        : null
                                                                                                                                    )
                                                                                                                                    : null
                                                                                                                                )
                                                                                                                                : null
                                                                                                                            )
                                                                                                                            : null
                                                                                                                        )
                                                                                                                        : null
                                                                                                                    )
                                                                                                                    : null
                                                                                                                )
                                                                                                                : null
                                                                                                            )
                                                                                                            : null
                                                                                                        )
                                                                                                        : null
                                                                                                    )
                                                                                                    : null
                                                                                                )
                                                                                                : null
                                                                                            )
                                                                                            : null
                                                                                        )
                                                                                        : null
                                                                                    )
                                                                                    : null
                                                                                )
                                                                                : null
                                                                            )
                                                                            : null
                                                                        )
                                                                        : null
                                                                    )
                                                                    : null
                                                                )
                                                                : null
                                                            )
                                                            : null
                                                        )
                                                        : null
                                                    )
                                                    : null
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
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

  /** Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil. */
  // local
  function derReadTlv(buf: string, off: bigint, end: bigint): readonly bigint[] | null {
    if ((al_wrap((off + 2n)) > end)) {
      return null;
    } else {
      const tag = al_at(buf, off);
      const l0 = al_at(buf, al_wrap((off + 1n)));
      if ((l0 < 128n)) {
        const vstart = al_wrap((off + 2n));
        const vend = al_wrap((al_wrap((off + 2n)) + l0));
        if ((vend > end)) {
          return null;
        } else {
          return [tag, vstart, vend, vend];
        }
      } else if ((l0 === 129n)) {
        if ((al_wrap((off + 3n)) > end)) {
          return null;
        } else {
          const vlen = al_at(buf, al_wrap((off + 2n)));
          const vstart = al_wrap((off + 3n));
          const vend = al_wrap((vstart + vlen));
          if (((vlen < 128n) || (vend > end))) {
            return null;
          } else {
            return [tag, vstart, vend, vend];
          }
        }
      } else if ((l0 === 130n)) {
        if ((al_wrap((off + 4n)) > end)) {
          return null;
        } else {
          const vlen = (al_wrap((al_at(buf, al_wrap((off + 2n))) << 8n)) | al_at(buf, al_wrap((off + 3n))));
          const vstart = al_wrap((off + 4n));
          const vend = al_wrap((vstart + vlen));
          if (((vlen < 256n) || (vend > end))) {
            return null;
          } else {
            return [tag, vstart, vend, vend];
          }
        }
      } else {
        return null;
      }
    }
  }

  /** Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER. */
  // local
  function derSkipN(buf: string, off: bigint, end: bigint, n: bigint): bigint {
    if ((n <= 0n)) {
      return off;
    } else {
      const tlv = derReadTlv(buf, off, end);
      if ((tlv === null)) {
        return -1n;
      } else {
        return derSkipN(buf, nth(3n, tlv), end, al_wrap((n - 1n)));
      }
    }
  }

  /** Public-key material decoded from SubjectPublicKeyInfo. */
  export interface X509PublicKey {
    readonly kind: string;
    readonly key: string;
    readonly exponent: bigint;
  }

  /** Parsed extension state accumulated while walking an Extensions sequence. */
  export interface X509Extensions {
    readonly sanDnsNames: readonly string[];
    readonly sanIpNames: readonly string[];
    readonly sanPresent: boolean;
    readonly isCa: boolean;
    readonly pathLen: bigint;
    readonly keyUsagePresent: boolean;
    readonly keyCertSign: boolean;
    readonly digitalSignature: boolean;
    readonly ekuServerAuth: boolean;
    readonly ekuClientAuth: boolean;
  }

  /** Parsed certificate fields required by path and endpoint validation. */
  export interface X509Certificate {
    readonly der: string;
    readonly tbs: string;
    readonly sigAlg: string;
    readonly signature: string;
    readonly issuer: string;
    readonly subject: string;
    readonly notBefore: bigint;
    readonly notAfter: bigint;
    readonly commonName: string;
    readonly sanDnsNames: readonly string[];
    readonly sanIpNames: readonly string[];
    readonly sanPresent: boolean;
    readonly isCa: boolean;
    readonly pathLen: bigint;
    readonly keyUsagePresent: boolean;
    readonly keyCertSign: boolean;
    readonly digitalSignature: boolean;
    readonly ekuServerAuth: boolean;
    readonly publicKey: X509PublicKey;
    readonly ekuClientAuth: boolean;
  }

  /** Compare an OID value against its compact DER value octets. */
  // local
  function derOidEqual(buf: string, tlv: readonly bigint[], value: string): boolean {
    return (al_bool((nth(0n, tlv) === 6n)) && al_equal(al_sub(buf, nth(1n, tlv), nth(2n, tlv)), value));
  }

  /**
   * ML-DSA level (44, 65 or 87) of an AlgorithmIdentifier TLV holding exactly an id-ml-dsa-* OID with absent
   * parameters, else 0.
   */
  // local
  function x509MldsaAlgLevel(buf: string, alg: readonly bigint[]): bigint {
    const v = al_sub(buf, nth(1n, alg), nth(2n, alg));
    if ((!(al_len(v) === 11n))) {
      return 0n;
    } else if (al_equal(v, al_sub(pqc.mldsaAlgIdDer(44n), 2n, 13n))) {
      return 44n;
    } else if (al_equal(v, al_sub(pqc.mldsaAlgIdDer(65n), 2n, 13n))) {
      return 65n;
    } else if (al_equal(v, al_sub(pqc.mldsaAlgIdDer(87n), 2n, 13n))) {
      return 87n;
    } else {
      return 0n;
    }
  }

  /** Map supported X.509 signature OIDs to internal names ('mldsa44/'mldsa65/'mldsa87 for pure ML-DSA). */
  // local
  function x509SignatureKind(buf: string, alg: readonly bigint[]): string | null {
    const oid = derReadTlv(buf, nth(1n, alg), nth(2n, alg));
    const lvl = x509MldsaAlgLevel(buf, alg);
    if ((oid === null)) {
      return null;
    } else {
      const v = al_sub(buf, nth(1n, oid), nth(2n, oid));
      if ((lvl > 0n)) {
        return pqc.mldsaKind(lvl);
      } else if (al_equal(v, (bytesByte(43n) + bytesByte(101n) + bytesByte(112n)))) {
        return sym("ed25519");
      } else if (al_equal(v, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(4n) + bytesByte(3n) + bytesByte(2n)))) {
        return sym("ecdsa-sha256");
      } else if (al_equal(v, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(134n) + bytesByte(247n) + bytesByte(13n) + bytesByte(1n) + bytesByte(1n) + bytesByte(11n)))) {
        return sym("rsa-sha256");
      } else if (al_equal(v, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(134n) + bytesByte(247n) + bytesByte(13n) + bytesByte(1n) + bytesByte(1n) + bytesByte(10n)))) {
        return sym("rsa-pss-sha256");
      } else {
        return null;
      }
    }
  }

  /** Read a small nonnegative DER INTEGER, rejecting values outside fixnum range. */
  // local
  function derSmallUintLoop(buf: string, off: bigint, end: bigint, v: bigint): bigint | null {
    if ((off === end)) {
      return v;
    } else if ((v > 4503599627370495n)) {
      return null;
    } else {
      return derSmallUintLoop(buf, al_wrap((off + 1n)), end, al_wrap((al_wrap((v * 256n)) + al_at(buf, off))));
    }
  }

  /** Decode one canonical DER INTEGER used for exponents and path lengths. */
  // local
  function derUnsignedValue(buf: string, tlv: readonly bigint[]): bigint | null {
    const start = nth(1n, tlv);
    const end = nth(2n, tlv);
    const n = al_wrap((end - start));
    if (((!(nth(0n, tlv) === 2n)) ||
      (n === 0n) ||
      (!((al_at(buf, start) & 128n) === 0n)) ||
      ((n > 1n) && (al_at(buf, start) === 0n) && ((al_at(buf, al_wrap((start + 1n))) & 128n) === 0n)))) {
      return null;
    } else {
      return derSmallUintLoop(buf, start, end, 0n);
    }
  }

  /** Decode Ed25519, P-256, RSA or exact-length ML-DSA-44/65/87 SubjectPublicKeyInfo. */
  // local
  function x509ParseSpki(buf: string, spki: readonly bigint[]): X509PublicKey | null {
    const alg = derReadTlv(buf, nth(1n, spki), nth(2n, spki));
    const bits = ((alg === null) ? null : derReadTlv(buf, nth(3n, alg), nth(2n, spki)));
    if (((alg === null) ||
      (bits === null) ||
      (!(nth(0n, alg) === 48n)) ||
      (!(nth(0n, bits) === 3n)) ||
      (nth(2n, bits) <= nth(1n, bits)) ||
      (!(al_at(buf, nth(1n, bits)) === 0n)) ||
      (!(nth(3n, bits) === nth(2n, spki))))) {
      return null;
    } else {
      const oid = derReadTlv(buf, nth(1n, alg), nth(2n, alg));
      const key = al_sub(buf, al_wrap((nth(1n, bits) + 1n)), nth(2n, bits));
      const lvl = x509MldsaAlgLevel(buf, alg);
      if ((oid === null)) {
        return null;
      } else {
        const ov = al_sub(buf, nth(1n, oid), nth(2n, oid));
        if ((lvl > 0n)) {
          if ((al_len(key) === pqc.mldsaPkLen(lvl))) {
            return makeX509publickey(pqc.mldsaKind(lvl), key, 0n);
          } else {
            return null;
          }
        } else if (al_equal(ov, (bytesByte(43n) + bytesByte(101n) + bytesByte(112n)))) {
          if (((al_len(key) === 32n) && (nth(3n, oid) === nth(2n, alg)))) {
            return makeX509publickey(sym("ed25519"), key, 0n);
          } else {
            return null;
          }
        } else if (al_equal(ov, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(2n) + bytesByte(1n)))) {
          const curve = derReadTlv(buf, nth(3n, oid), nth(2n, alg));
          if (((!(curve === null)) &&
            al_truthy(derOidEqual(buf, curve, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(3n) + bytesByte(1n) + bytesByte(7n)))) &&
            (!(p256DecodePublic(key) === null)))) {
            return makeX509publickey(sym("p256"), key, 0n);
          } else {
            return null;
          }
        } else if (al_equal(ov, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(134n) + bytesByte(247n) + bytesByte(13n) + bytesByte(1n) + bytesByte(1n) + bytesByte(1n)))) {
          return x509ParseRsaKey(key);
        } else {
          return null;
        }
      }
    }
  }

  /** Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string. */
  // local
  function x509ParseRsaKey(wire: string): X509PublicKey | null {
    const seq = derReadTlv(wire, 0n, al_len(wire));
    if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === al_len(wire))))) {
      return null;
    } else {
      const nt = derReadTlv(wire, nth(1n, seq), nth(2n, seq));
      const et = ((nt === null) ? null : derReadTlv(wire, nth(3n, nt), nth(2n, seq)));
      if (((nt === null) || (et === null) || (!(nth(3n, et) === nth(2n, seq))))) {
        return null;
      } else {
        const e = derUnsignedValue(wire, et);
        const nStart = nth(1n, nt);
        const nStart_2 = (((nth(2n, nt) > nStart) && (al_at(wire, nStart) === 0n)) ? al_wrap((nStart + 1n)) : nStart);
        const nLen = al_wrap((nth(2n, nt) - nStart_2));
        if (((e === null) ||
          (!(nth(0n, nt) === 2n)) ||
          (nLen < 256n) ||
          (nLen > 512n) ||
          (al_wrap((nth(2n, nt) - nth(1n, nt))) <= 1n) ||
          (!(al_at(wire, nth(1n, nt)) === 0n)) ||
          (!((al_at(wire, nStart_2) & 128n) === 128n)) ||
          ((al_at(wire, al_wrap((nth(1n, nt) + 1n))) & 128n) === 0n) ||
          (e <= 1n) ||
          ((e & 1n) === 0n))) {
          return null;
        } else {
          return makeX509publickey(sym("rsa"), al_sub(wire, nStart_2, nth(2n, nt)), e);
        }
      }
    }
  }

  /** Parse two decimal digits at a fixed offset, returning -1 on malformed input. */
  // local
  function decimal2(s: string, off: bigint): bigint {
    if (((al_wrap((off + 2n)) > al_len(s)) ||
      (al_at(s, off) < 48n) ||
      (al_at(s, off) > 57n) ||
      (al_at(s, al_wrap((off + 1n))) < 48n) ||
      (al_at(s, al_wrap((off + 1n))) > 57n))) {
      return -1n;
    } else {
      return al_wrap((al_wrap((al_wrap((al_at(s, off) - 48n)) * 10n)) + al_wrap((al_at(s, al_wrap((off + 1n))) - 48n))));
    }
  }

  /** Gregorian leap-year predicate. */
  // local
  function leapYear(year: bigint): boolean {
    return (
      al_bool((al_mod(year, 400n) === 0n)) ||
      (al_bool((!(al_mod(year, 100n) === 0n))) && al_bool((al_mod(year, 4n) === 0n)))
    );
  }

  /** Count complete days before a year from the Unix epoch. */
  // local
  function daysBeforeYear(year: bigint, cur: bigint, days: bigint): bigint {
    if ((cur >= year)) {
      return days;
    } else {
      return daysBeforeYear(year, al_wrap((cur + 1n)), al_wrap((days + (al_truthy(leapYear(cur)) ? 366n : 365n))));
    }
  }

  /** Days in one Gregorian month. */
  // local
  function monthDays(year: bigint, month: bigint): bigint {
    if (((month === 1n) ||
      (month === 3n) ||
      (month === 5n) ||
      (month === 7n) ||
      (month === 8n) ||
      (month === 10n) ||
      (month === 12n))) {
      return 31n;
    } else if ((month === 2n)) {
      if (al_truthy(leapYear(year))) {
        return 29n;
      } else {
        return 28n;
      }
    } else {
      return 30n;
    }
  }

  /** Count complete days before a month. */
  // local
  function daysBeforeMonth(year: bigint, month: bigint, cur: bigint, days: bigint): bigint {
    if ((cur >= month)) {
      return days;
    } else {
      return daysBeforeMonth(year, month, al_wrap((cur + 1n)), al_wrap((days + monthDays(year, cur))));
    }
  }

  /** Convert a validated UTC calendar tuple to Unix seconds. */
  // local
  function calendarToEpoch(year: bigint, month: bigint, day: bigint, hour: bigint, minute: bigint, second: bigint): bigint {
    if (((year < 1970n) ||
      (year > 9999n) ||
      (month < 1n) ||
      (month > 12n) ||
      (day < 1n) ||
      (day > monthDays(year, month)) ||
      (hour < 0n) ||
      (hour > 23n) ||
      (minute < 0n) ||
      (minute > 59n) ||
      (second < 0n) ||
      (second > 59n))) {
      return -1n;
    } else {
      return al_wrap((al_wrap((al_wrap((daysBeforeYear(year, 1970n, 0n) + al_wrap((daysBeforeMonth(year, month, 1n, 0n) + al_wrap((day - 1n)))))) * 86400n)) + al_wrap((al_wrap((hour * 3600n)) + al_wrap((al_wrap((minute * 60n)) + second))))));
    }
  }

  /** Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years. */
  // local
  function x509Time(buf: string, tlv: readonly bigint[]): bigint {
    const s = al_sub(buf, nth(1n, tlv), nth(2n, tlv));
    const tag = nth(0n, tlv);
    const general = al_bool((tag === 24n));
    const want = (al_truthy(general) ? 15n : 13n);
    if (((!(al_truthy(general) || (tag === 23n))) ||
      (!(al_len(s) === want)) ||
      (!(al_at(s, al_wrap((want - 1n))) === 90n)))) {
      return -1n;
    } else {
      const yy = decimal2(s, 0n);
      const ylo = (al_truthy(general) ? decimal2(s, 2n) : 0n);
      if (((yy < 0n) || (ylo < 0n))) {
        return -1n;
      } else {
        const year = (al_truthy(general) ? al_wrap((al_wrap((yy * 100n)) + ylo)) : ((yy >= 50n) ? al_wrap((1900n + yy)) : al_wrap((2000n + yy))));
        const off = (al_truthy(general) ? 4n : 2n);
        return calendarToEpoch(year, decimal2(s, off), decimal2(s, al_wrap((off + 2n))), decimal2(s, al_wrap((off + 4n))), decimal2(s, al_wrap((off + 6n))), decimal2(s, al_wrap((off + 8n))));
      }
    }
  }

  /** Extract the first commonName value from a Name. */
  // local
  function x509NameCn(buf: string, name: readonly bigint[], off: bigint): string {
    if ((off >= nth(2n, name))) {
      return "";
    } else {
      const setv = derReadTlv(buf, off, nth(2n, name));
      if (((setv === null) || (!(nth(0n, setv) === 49n)))) {
        return "";
      } else {
        const seq = derReadTlv(buf, nth(1n, setv), nth(2n, setv));
        if (((seq === null) || (!(nth(0n, seq) === 48n)))) {
          return x509NameCn(buf, name, nth(3n, setv));
        } else {
          const oid = derReadTlv(buf, nth(1n, seq), nth(2n, seq));
          const val = ((oid === null) ? null : derReadTlv(buf, nth(3n, oid), nth(2n, seq)));
          if (((!(oid === null)) &&
            (!(val === null)) &&
            al_truthy(derOidEqual(buf, oid, (bytesByte(85n) + bytesByte(4n) + bytesByte(3n)))))) {
            return al_sub(buf, nth(1n, val), nth(2n, val));
          } else {
            return x509NameCn(buf, name, nth(3n, setv));
          }
        }
      }
    }
  }

  /**
   * Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature,
   * EKU serverAuth and EKU clientAuth (an absent EKU permits every purpose).
   */
  // local
  function x509ExtensionDefaults(): X509Extensions {
    return makeX509extensions(null, null, null, null, -1n, null, null, null, true, true);
  }

  /** Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER. */
  // local
  function x509SanLoop(buf: string, off: bigint, end: bigint, dnsAcc: readonly string[], ipAcc: readonly string[]): [readonly string[], readonly string[]] | null {
    if ((off === end)) {
      return cons(reverse(dnsAcc), reverse(ipAcc));
    } else {
      const name = derReadTlv(buf, off, end);
      if ((name === null)) {
        return null;
      } else if ((nth(0n, name) === 130n)) {
        return x509SanLoop(buf, nth(3n, name), end, cons(al_sub(buf, nth(1n, name), nth(2n, name)), dnsAcc), ipAcc);
      } else if ((nth(0n, name) === 135n)) {
        const n = al_wrap((nth(2n, name) - nth(1n, name)));
        if ((n === 4n)) {
          return x509SanLoop(buf, nth(3n, name), end, dnsAcc, cons(
            (al_str(al_at(buf, nth(1n, name))) + "." + al_str(al_at(buf, al_wrap((nth(1n, name) + 1n)))) + "." + al_str(al_at(buf, al_wrap((nth(1n, name) + 2n)))) + "." + al_str(al_at(buf, al_wrap((nth(1n, name) + 3n))))),
            ipAcc
          ));
        } else if ((n === 16n)) {
          return x509SanLoop(buf, nth(3n, name), end, dnsAcc, cons(formatIpv6Hex(al_sub(buf, nth(1n, name), nth(2n, name)), 0n, null), ipAcc));
        } else {
          return null;
        }
      } else {
        return x509SanLoop(buf, nth(3n, name), end, dnsAcc, ipAcc);
      }
    }
  }

  /** Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding. */
  // local
  function derOidValidLoop(buf: string, off: bigint, end: bigint, atStart: boolean): boolean {
    if ((off >= end)) {
      return atStart;
    } else {
      const b = al_at(buf, off);
      if ((al_truthy(atStart) && (b === 128n))) {
        return null;
      } else if ((b >= 128n)) {
        return derOidValidLoop(buf, al_wrap((off + 1n)), end, null);
      } else {
        return derOidValidLoop(buf, al_wrap((off + 1n)), end, true);
      }
    }
  }

  /**
   * Validate all EKU OID TLVs in a SEQUENCE and return (cons has-server-auth has-client-auth), where
   * anyExtendedKeyUsage grants both, or nil on malformed DER.
   */
  // local
  function x509EkuWalk(buf: string, off: bigint, end: bigint, server: boolean, client: boolean): [boolean, boolean] | null {
    if ((off >= end)) {
      return cons(server, client);
    } else {
      const tlv = derReadTlv(buf, off, end);
      if (((tlv === null) ||
        (!(nth(0n, tlv) === 6n)) ||
        (nth(1n, tlv) >= nth(2n, tlv)) ||
        (!(al_truthy(derOidValidLoop(buf, nth(1n, tlv), nth(2n, tlv), true)))))) {
        return null;
      } else {
        const ov = al_sub(buf, nth(1n, tlv), nth(2n, tlv));
        const kp = (bytesByte(43n) + bytesByte(6n) + bytesByte(1n) + bytesByte(5n) + bytesByte(5n) + bytesByte(7n) + bytesByte(3n));
        const any = al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(37n) + bytesByte(0n)));
        return x509EkuWalk(buf, nth(3n, tlv), end, (al_truthy(server) ? server : (al_truthy(any) ? any : al_equal(ov, (kp + bytesByte(1n))))), (al_truthy(client) ? client : (al_truthy(any) ? any : al_equal(ov, (kp + bytesByte(2n))))));
      }
    }
  }

  /** Apply one recognized X.509 extension to the path-validation state. */
  // local
  function x509ApplyExtension(buf: string, ext: readonly bigint[], state: X509Extensions): X509Extensions | null {
    const oid = derReadTlv(buf, nth(1n, ext), nth(2n, ext));
    const next0 = ((oid === null) ? null : derReadTlv(buf, nth(3n, oid), nth(2n, ext)));
    const critical = (al_bool((!(next0 === null))) && al_bool((nth(0n, next0) === 1n)));
    const value = (al_truthy(critical) ? derReadTlv(buf, nth(3n, next0), nth(2n, ext)) : next0);
    if (((oid === null) ||
      (value === null) ||
      (!(nth(0n, value) === 4n)) ||
      (!(nth(3n, value) === nth(2n, ext))))) {
      return null;
    } else {
      const ov = al_sub(buf, nth(1n, oid), nth(2n, oid));
      const innerStart = nth(1n, value);
      const innerEnd = nth(2n, value);
      if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(17n)))) {
        const seq = derReadTlv(buf, innerStart, innerEnd);
        if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === innerEnd)))) {
          return null;
        } else {
          const parsed = x509SanLoop(buf, nth(1n, seq), nth(2n, seq), null, null);
          if ((parsed === null)) {
            return null;
          } else {
            return makeX509extensions(
              head(parsed),
              tail(parsed),
              true,
              x509extensionsIsCa(state),
              x509extensionsPathLen(state),
              x509extensionsKeyUsagePresent(state),
              x509extensionsKeyCertSign(state),
              x509extensionsDigitalSignature(state),
              x509extensionsEkuServerAuth(state),
              x509extensionsEkuClientAuth(state)
            );
          }
        }
      } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(19n)))) {
        return x509ParseBasicConstraints(buf, innerStart, innerEnd, state);
      } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(30n)))) {
        return null;
      } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(15n)))) {
        const bits = derReadTlv(buf, innerStart, innerEnd);
        if (((bits === null) ||
          (!(nth(0n, bits) === 3n)) ||
          (!(nth(3n, bits) === innerEnd)) ||
          (al_wrap((nth(2n, bits) - nth(1n, bits))) < 2n))) {
          return null;
        } else {
          const unused = al_at(buf, nth(1n, bits));
          const last = al_at(buf, al_wrap((nth(2n, bits) - 1n)));
          const b0 = al_at(buf, al_wrap((nth(1n, bits) + 1n)));
          if (((unused > 7n) ||
            (!((last & al_wrap((al_wrap((1n << (unused & 63n))) - 1n))) === 0n)) ||
            ((last & al_wrap((1n << (unused & 63n)))) === 0n))) {
            return null;
          } else {
            return makeX509extensions(
              x509extensionsSanDnsNames(state),
              x509extensionsSanIpNames(state),
              x509extensionsSanPresent(state),
              x509extensionsIsCa(state),
              x509extensionsPathLen(state),
              true,
              al_bool((!((b0 & 4n) === 0n))),
              al_bool((!((b0 & 128n) === 0n))),
              x509extensionsEkuServerAuth(state),
              x509extensionsEkuClientAuth(state)
            );
          }
        }
      } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(37n)))) {
        const seq = derReadTlv(buf, innerStart, innerEnd);
        if (((seq === null) ||
          (!(nth(0n, seq) === 48n)) ||
          (!(nth(3n, seq) === innerEnd)) ||
          (nth(1n, seq) >= nth(2n, seq)))) {
          return null;
        } else {
          const ek = x509EkuWalk(buf, nth(1n, seq), nth(2n, seq), null, null);
          if ((ek === null)) {
            return null;
          } else {
            return makeX509extensions(
              x509extensionsSanDnsNames(state),
              x509extensionsSanIpNames(state),
              x509extensionsSanPresent(state),
              x509extensionsIsCa(state),
              x509extensionsPathLen(state),
              x509extensionsKeyUsagePresent(state),
              x509extensionsKeyCertSign(state),
              x509extensionsDigitalSignature(state),
              head(ek),
              tail(ek)
            );
          }
        }
      } else if (al_truthy(critical)) {
        return null;
      } else {
        return state;
      }
    }
  }

  /**
   * Decode BasicConstraints strictly: the SEQUENCE holds an optional cA BOOLEAN (exactly one 0x00 or 0xFF octet)
   * and then an optional canonical pathLenConstraint INTEGER, nothing else; any other or trailing content is nil.
   */
  // local
  function x509ParseBasicConstraints(buf: string, start: bigint, end: bigint, state: X509Extensions): X509Extensions | null {
    const seq = derReadTlv(buf, start, end);
    if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === end)))) {
      return null;
    } else {
      const cend = nth(2n, seq);
      const first = ((nth(1n, seq) === cend) ? null : derReadTlv(buf, nth(1n, seq), cend));
      const boolP = (al_bool((!(first === null))) && al_bool((nth(0n, first) === 1n)));
      const bval = (
        (al_truthy(boolP) && (al_wrap((nth(2n, first) - nth(1n, first))) === 1n))
          ? al_at(buf, nth(1n, first))
          : -1n
      );
      const poff = (al_truthy(boolP) ? nth(3n, first) : nth(1n, seq));
      const pt = ((poff === cend) ? null : derReadTlv(buf, poff, cend));
      const pv = ((pt === null) ? -1n : derUnsignedValue(buf, pt));
      if ((((first === null) && (!(nth(1n, seq) === cend))) ||
        (al_truthy(boolP) && (!(bval === 0n)) && (!(bval === 255n))) ||
        ((pt === null) && (!(poff === cend))) ||
        ((!(pt === null)) && ((pv === null) || (!(nth(3n, pt) === cend)))))) {
        return null;
      } else {
        return makeX509extensions(
          x509extensionsSanDnsNames(state),
          x509extensionsSanIpNames(state),
          x509extensionsSanPresent(state),
          al_bool((bval === 255n)),
          ((pt === null) ? -1n : al_int(pv)),
          x509extensionsKeyUsagePresent(state),
          x509extensionsKeyCertSign(state),
          x509extensionsDigitalSignature(state),
          x509extensionsEkuServerAuth(state),
          x509extensionsEkuClientAuth(state)
        );
      }
    }
  }

  /** Walk the Extensions SEQUENCE and reject duplicates. */
  // local
  function x509ExtensionsLoop(buf: string, off: bigint, end: bigint, seen: ReadonlyMap<string, boolean>, state: X509Extensions): X509Extensions | null {
    if ((off === end)) {
      return state;
    } else {
      const ext = derReadTlv(buf, off, end);
      if (((ext === null) || (!(nth(0n, ext) === 48n)))) {
        return null;
      } else {
        const oid = derReadTlv(buf, nth(1n, ext), nth(2n, ext));
        if ((oid === null)) {
          return null;
        } else {
          const ov = al_sub(buf, nth(1n, oid), nth(2n, oid));
          if (seen.has(ov)) {
            return null;
          } else {
            const next = x509ApplyExtension(buf, ext, state);
            if ((next === null)) {
              return null;
            } else {
              return x509ExtensionsLoop(buf, nth(3n, ext), end, mapPut(seen, ov, true), next);
            }
          }
        }
      }
    }
  }

  /** Decode the optional v3 Extensions wrapper. */
  // local
  function x509ParseExtensions(buf: string, off: bigint, end: bigint): X509Extensions | null {
    if ((off === end)) {
      return x509ExtensionDefaults();
    } else {
      const wrap = derReadTlv(buf, off, end);
      if (((wrap === null) || (!(nth(0n, wrap) === 163n)) || (!(nth(3n, wrap) === end)))) {
        return null;
      } else {
        const seq = derReadTlv(buf, nth(1n, wrap), nth(2n, wrap));
        if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === nth(2n, wrap))))) {
          return null;
        } else {
          return x509ExtensionsLoop(buf, nth(1n, seq), nth(2n, seq), new Map(), x509ExtensionDefaults());
        }
      }
    }
  }

  /** Parse the X.509 fields needed for TLS authentication and path validation. */
  // local
  function x509ParseCertificate(der: string): X509Certificate | null {
    const cert = derReadTlv(der, 0n, al_len(der));
    if (((cert === null) || (!(nth(0n, cert) === 48n)) || (!(nth(3n, cert) === al_len(der))))) {
      return null;
    } else {
      const tbs = derReadTlv(der, nth(1n, cert), nth(2n, cert));
      const outerAlg = ((tbs === null) ? null : derReadTlv(der, nth(3n, tbs), nth(2n, cert)));
      const sigbits = ((outerAlg === null) ? null : derReadTlv(der, nth(3n, outerAlg), nth(2n, cert)));
      if (((tbs === null) ||
        (outerAlg === null) ||
        (sigbits === null) ||
        (!(nth(0n, tbs) === 48n)) ||
        (!(nth(0n, outerAlg) === 48n)) ||
        (!(nth(0n, sigbits) === 3n)) ||
        (nth(2n, sigbits) <= nth(1n, sigbits)) ||
        (!(nth(3n, sigbits) === nth(2n, cert))) ||
        (!(al_at(der, nth(1n, sigbits)) === 0n)))) {
        return null;
      } else {
        const first = derReadTlv(der, nth(1n, tbs), nth(2n, tbs));
        const base = (((!(first === null)) && (nth(0n, first) === 160n)) ? nth(3n, first) : nth(1n, tbs));
        const serial = derReadTlv(der, base, nth(2n, tbs));
        const innerAlg = ((serial === null) ? null : derReadTlv(der, nth(3n, serial), nth(2n, tbs)));
        const issuer = ((innerAlg === null) ? null : derReadTlv(der, nth(3n, innerAlg), nth(2n, tbs)));
        const validity = ((issuer === null) ? null : derReadTlv(der, nth(3n, issuer), nth(2n, tbs)));
        const subject = ((validity === null) ? null : derReadTlv(der, nth(3n, validity), nth(2n, tbs)));
        const spki = ((subject === null) ? null : derReadTlv(der, nth(3n, subject), nth(2n, tbs)));
        if (((serial === null) ||
          (innerAlg === null) ||
          (issuer === null) ||
          (validity === null) ||
          (subject === null) ||
          (spki === null) ||
          (!(nth(0n, issuer) === 48n)) ||
          (!(nth(0n, validity) === 48n)) ||
          (!(nth(0n, subject) === 48n)) ||
          (!(nth(0n, spki) === 48n)) ||
          (!(al_equal(al_sub(der, nth(3n, serial), nth(3n, innerAlg)), al_sub(der, nth(3n, tbs), nth(3n, outerAlg))))))) {
          return null;
        } else {
          const nb = derReadTlv(der, nth(1n, validity), nth(2n, validity));
          const na = ((nb === null) ? null : derReadTlv(der, nth(3n, nb), nth(2n, validity)));
          const key = x509ParseSpki(der, spki);
          const ext = x509ParseExtensions(der, nth(3n, spki), nth(2n, tbs));
          const kind = x509SignatureKind(der, outerAlg);
          const nbSec = ((nb === null) ? -1n : x509Time(der, nb));
          const naSec = ((na === null) ? -1n : x509Time(der, na));
          if (((nb === null) ||
            (na === null) ||
            (key === null) ||
            (ext === null) ||
            (kind === null) ||
            (nbSec < 0n) ||
            (naSec < 0n) ||
            (nbSec > naSec) ||
            (!(nth(3n, na) === nth(2n, validity))))) {
            return null;
          } else {
            return makeX509certificate(
              der,
              al_sub(der, nth(1n, cert), nth(3n, tbs)),
              kind,
              al_sub(der, al_wrap((nth(1n, sigbits) + 1n)), nth(2n, sigbits)),
              al_sub(der, nth(3n, innerAlg), nth(3n, issuer)),
              al_sub(der, nth(3n, validity), nth(3n, subject)),
              nbSec,
              naSec,
              x509NameCn(der, subject, nth(1n, subject)),
              x509extensionsSanDnsNames(ext),
              x509extensionsSanIpNames(ext),
              x509extensionsSanPresent(ext),
              x509extensionsIsCa(ext),
              x509extensionsPathLen(ext),
              x509extensionsKeyUsagePresent(ext),
              x509extensionsKeyCertSign(ext),
              x509extensionsDigitalSignature(ext),
              x509extensionsEkuServerAuth(ext),
              key,
              x509extensionsEkuClientAuth(ext)
            );
          }
        }
      }
    }
  }

  /** Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo. */
  export function tlsExtractCertEd25519Pub(certDer: string): string | null {
    const n = al_len(certDer);
    const cTlv = derReadTlv(certDer, 0n, n);
    if (((cTlv === null) || (!(nth(0n, cTlv) === 48n)) || (!(nth(3n, cTlv) === n)))) {
      return null;
    } else {
      const tbs = derReadTlv(certDer, nth(1n, cTlv), nth(2n, cTlv));
      if (((tbs === null) || (!(nth(0n, tbs) === 48n)))) {
        return null;
      } else {
        const tstart = nth(1n, tbs);
        const tend = nth(2n, tbs);
        const first = derReadTlv(certDer, tstart, tend);
        if ((first === null)) {
          return null;
        } else {
          const afterVer = ((nth(0n, first) === 160n) ? nth(3n, first) : tstart);
          const spkiOff = derSkipN(certDer, afterVer, tend, 5n);
          if ((spkiOff < 0n)) {
            return null;
          } else {
            const spki = derReadTlv(certDer, spkiOff, tend);
            if (((spki === null) || (!(nth(0n, spki) === 48n)))) {
              return null;
            } else {
              const alg = derReadTlv(certDer, nth(1n, spki), nth(2n, spki));
              const bs = ((alg === null) ? null : derReadTlv(certDer, nth(3n, alg), nth(2n, spki)));
              if (((alg === null) || (!(nth(0n, alg) === 48n)) || (bs === null) || (!(nth(0n, bs) === 3n)))) {
                return null;
              } else {
                const oidTlv = derReadTlv(certDer, nth(1n, alg), nth(2n, alg));
                const bsStart = nth(1n, bs);
                const bsEnd = nth(2n, bs);
                if (((oidTlv === null) ||
                  (!(nth(0n, oidTlv) === 6n)) ||
                  (!(nth(3n, oidTlv) === nth(2n, alg))) ||
                  (!(nth(3n, bs) === nth(2n, spki))) ||
                  (!(al_equal(al_sub(certDer, nth(1n, oidTlv), nth(2n, oidTlv)), bytesConcat([bytesByte(43n), bytesByte(101n), bytesByte(112n)])))) ||
                  (!(al_wrap((bsEnd - bsStart)) === 33n)) ||
                  (!(al_at(certDer, bsStart) === 0n)))) {
                  return null;
                } else {
                  return al_sub(certDer, al_wrap((bsStart + 1n)), bsEnd);
                }
              }
            }
          }
        }
      }
    }
  }

  /** Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil). */
  export function x509CertPubkey(certDer: string): string | null {
    return tlsExtractCertEd25519Pub(certDer);
  }

  /** Parse a decimal integer beginning at off, stopping at the first nondigit. */
  export function decimalAt(s: string, off: bigint, v: bigint): bigint {
    if ((off >= al_len(s))) {
      return v;
    } else {
      const c = al_at(s, off);
      if (((c >= 48n) && (c <= 57n))) {
        return decimalAt(s, al_wrap((off + 1n)), al_wrap((al_wrap((v * 10n)) + al_wrap((c - 48n)))));
      } else {
        return v;
      }
    }
  }

  /**
   * Obtain current Unix epoch seconds: combines /proc/stat btime + /proc/uptime and refines with
   * /sys/class/rtc/rtc0/since_epoch when present and within [-1, +3]s (eliminating floor(btime)+floor(uptime)
   * 0..1.99s truncation lag and preventing a +2s->+3s boundary flap back to proc-now, while still rejecting
   * unsynced or local-time hardware RTCs).
   */
  /** @caps !fs-ro */
  export function x509NowSeconds(): bigint {
    const stat = readFile("/proc/stat");
    const at = stringFind(stat, "btime ", 0n);
    const uptime = readFile("/proc/uptime");
    const procNow = (
      (at < 0n)
        ? -1n
        : al_wrap((decimalAt(stat, al_wrap((at + 6n)), 0n) + decimalAt(uptime, 0n, 0n)))
    );
    if (((procNow < 0n) || (sysStat("/sys/class/rtc/rtc0/since_epoch") === null))) {
      return procNow;
    } else {
      const rtcS = readFile("/sys/class/rtc/rtc0/since_epoch");
      if (((al_len(rtcS) > 0n) && (al_at(rtcS, 0n) >= 48n) && (al_at(rtcS, 0n) <= 57n))) {
        const rtc = decimalAt(rtcS, 0n, 0n);
        const diff = al_wrap((rtc - procNow));
        if (((diff >= -1n) && (diff <= 3n))) {
          return rtc;
        } else {
          return procNow;
        }
      } else {
        return procNow;
      }
    }
  }

  /**
   * Whole seconds the true time may exceed x509-now-seconds: that clock is floor(btime) + floor(uptime), trailing
   * true time by under 2 s, so a certificate whose notBefore is the next second may already be valid.
   */
  // local
  function x509ClockSlack(): bigint {
    return 1n;
  }

  /**
   * Return t if cert's validity period can contain the true time, which lies in [now, now + 2) seconds: a
   * certificate issued within the last 2 s is never read as not yet valid (notAfter keeps the lower bound).
   */
  export function x509TimeValid(cert: X509Certificate, now: bigint): boolean {
    return (
      al_bool((al_wrap((now + x509ClockSlack())) >= x509certificateNotBefore(cert))) &&
      al_bool((now <= x509certificateNotAfter(cert)))
    );
  }

  /** Require current validity and CA/keyCertSign constraints for an issuing certificate. */
  // local
  function x509IssuerValid(cert: X509Certificate, now: bigint): boolean {
    return (
      al_truthy(x509TimeValid(cert, now))
        ? (
          al_truthy(x509certificateIsCa(cert))
            ? ((!al_truthy(x509certificateKeyUsagePresent(cert))) ? true : x509certificateKeyCertSign(cert))
            : null
        )
        : null
    );
  }

  /**
   * Outcome of one path search: ok when a trusted path was found, budget the signature-verification
   * allowance left, so an exhaustive search can never cost more checks than it started with.
   */
  export interface X509PathRes {
    readonly ok: boolean;
    readonly budget: bigint;
  }

  /**
   * Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
   * Colliding CA candidates would otherwise make path building factorial in the chain length.
   */
  export function x509MaxSigChecks(): bigint {
    return 100n;
  }

  /** Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint. */
  export function x509IssuerEligible(cert: X509Certificate, issuer: X509Certificate, now: bigint, caBelow: bigint): boolean {
    return (
      al_equal(x509certificateIssuer(cert), x509certificateSubject(issuer))
        ? (
          al_truthy(x509IssuerValid(issuer, now))
            ? (
              al_bool((x509certificatePathLen(issuer) < 0n)) ||
              al_bool((caBelow <= x509certificatePathLen(issuer)))
            )
            : null
        )
        : null
    );
  }

  /** EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent). */
  export function x509EkuPermits(cert: X509Certificate, clientAuth: boolean): boolean {
    if (al_truthy(clientAuth)) {
      return x509certificateEkuClientAuth(cert);
    } else {
      return x509certificateEkuServerAuth(cert);
    }
  }

  /** Drop every intermediate whose DER equals used, so a path never revisits a certificate. */
  export function x509Without(certs: readonly X509Certificate[], used: X509Certificate, acc: readonly X509Certificate[]): readonly X509Certificate[] {
    if ((certs === null)) {
      return reverse(acc);
    } else if (al_equal(x509certificateDer(head(certs)), x509certificateDer(used))) {
      return x509Without(tail(certs), used, acc);
    } else {
      return x509Without(tail(certs), used, cons(head(certs), acc));
    }
  }

  /** Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present. */
  export function x509LeafUsageOk(cert: X509Certificate, clientAuth: boolean): boolean {
    return (
      al_truthy((
        (!al_truthy(x509certificateKeyUsagePresent(cert)))
          ? true
          : x509certificateDigitalSignature(cert)
      ))
        ? x509EkuPermits(cert, clientAuth)
        : null
    );
  }

  /** Parse all certificates in a DER list, failing closed if any is malformed. */
  export function x509ParseList(ders: readonly string[], acc: readonly X509Certificate[]): readonly X509Certificate[] | null {
    if ((ders === null)) {
      return reverse(acc);
    } else {
      const cert = x509ParseCertificate(head(ders));
      if ((cert === null)) {
        return null;
      } else {
        return x509ParseList(tail(ders), cons(cert, acc));
      }
    }
  }

  /** Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms. */
  export function x509ParseRoots(ders: readonly string[], acc: readonly X509Certificate[]): readonly X509Certificate[] {
    if ((ders === null)) {
      return reverse(acc);
    } else {
      const cert = x509ParseCertificate(head(ders));
      return x509ParseRoots(tail(ders), ((cert === null) ? acc : cons(cert, acc)));
    }
  }

  /** Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path. */
  /** @caps !fs-ro */
  export function x509LoadCaArgument(pemOrPath: string): string {
    if ((al_len(pemOrPath) === 0n)) {
      return "";
    } else if ((stringFind(pemOrPath, "-----BEGIN CERTIFICATE-----", 0n) >= 0n)) {
      return pemOrPath;
    } else {
      return readFile(pemOrPath);
    }
  }

  /**
   * Check each CertificateEntry length without treating the chain as PKI trust. This client requests
   * no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
   */
  // local
  function tlsCertEntriesOk(msg: string, i: bigint, end: bigint): boolean {
    if ((i === end)) {
      return true;
    } else if ((al_wrap((i + 5n)) > end)) {
      return null;
    } else {
      const n = u24BeAt(msg, i);
      const ext = al_wrap((al_wrap((i + 3n)) + n));
      const off = al_wrap((ext + 2n));
      return (
        (n > 0n)
          ? ((off <= end) ? ((u16BeAt(msg, ext) === 0n) ? tlsCertEntriesOk(msg, off, end) : null) : null)
          : null
      );
    }
  }

  /** Extract leaf DER only from a well-framed server Certificate with an empty request context. */
  export function tlsExtractLeafCert(msg: string): string | null {
    const n = al_len(msg);
    if (((n >= 14n) &&
      (al_at(msg, 4n) === 0n) &&
      (u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
      al_truthy(tlsCertEntriesOk(msg, 8n, n)))) {
      return al_sub(msg, 11n, al_wrap((11n + u24BeAt(msg, 8n))));
    } else {
      return null;
    }
  }

  /** Collect every DER certificate from a validated TLS Certificate list. */
  // local
  function tlsCertListLoop(msg: string, i: bigint, end: bigint, acc: readonly string[]): readonly string[] {
    if ((i === end)) {
      return reverse(acc);
    } else {
      const n = u24BeAt(msg, i);
      const certEnd = al_wrap((al_wrap((i + 3n)) + n));
      const next = al_wrap((al_wrap((certEnd + 2n)) + u16BeAt(msg, certEnd)));
      return tlsCertListLoop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3n)), certEnd), acc));
    }
  }

  /** Extract a complete, nonempty DER chain from a framed TLS Certificate message. */
  export function tlsExtractCertChain(msg: string): readonly string[] | null {
    const n = al_len(msg);
    if (((n >= 14n) &&
      (al_at(msg, 4n) === 0n) &&
      (u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
      al_truthy(tlsCertEntriesOk(msg, 8n, n)))) {
      const out = tlsCertListLoop(msg, 8n, n, null);
      if ((out === null)) {
        return null;
      } else {
        return out;
      }
    } else {
      return null;
    }
  }

}

