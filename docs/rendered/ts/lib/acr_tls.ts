// [Alien pure view (ts) | 421 fns, 12 structs | 63 effectful]
// effects: spawn=3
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

import * as acr_net from "./acr_net";

export namespace acr_tls {
  // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

  /** Accumulate differences in four lanes where possible; the trip count depends only on length. */
  // local
  function bytesCtEqLoop(a: string, b: string, i: bigint, n: bigint, diff: bigint): boolean {
    if ((i >= n)) {
      return al_bool((diff === 0n));
    } else if ((al_wrap((i + 4n)) <= n)) {
      return bytesCtEqLoop(a, b, al_wrap((i + 4n)), n, (diff | (bytesU32At(a, i) ^ bytesU32At(b, i))));
    } else {
      return bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** Constant-time byte-string equality comparison for MAC/Finished verification. */
  // local
  function bytesCtEq(a: string, b: string): boolean {
    const na = al_len(a);
    const nb = al_len(b);
    if ((!(na === nb))) {
      return null;
    } else {
      return bytesCtEqLoop(a, b, 0n, na, 0n);
    }
  }

  /** Format a decimal length or HTTP status on the wire. */
  // local
  function numberToString(n: bigint): string {
    return al_str(n);
  }

  /** Lowercase one ASCII byte while leaving nonletters unchanged. */
  // local
  function asciiLowerByte(c: bigint): bigint {
    if (((c >= 65n) && (c <= 90n))) {
      return al_wrap((c + 32n));
    } else {
      return c;
    }
  }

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
  // local
  function hostnameIpLiteral(s: string): boolean {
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
  // local
  function x509EndpointMatch(host: string, sanDns: readonly string[], sanIps: readonly string[], commonName: string, sanPresent: boolean): boolean {
    if (al_truthy(hostnameIpLiteral(host))) {
      return hostnameIpAnyMatch(host, sanIps);
    } else if (al_truthy(sanPresent)) {
      return hostnameDnsAnyMatch(host, sanDns);
    } else {
      return hostnameDnsPatternMatch(host, commonName);
    }
  }

  /** Match a host against SAN identities, falling back to CN only when SAN is absent. */
  export function acrTlsHostnameMatch(host: string, sanNames: readonly string[], commonName: string, sanPresent: boolean): boolean {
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
  export function acrTlsParsePem(pem: string): readonly string[] {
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
  export function acrTlsLoadSystemCa(): string {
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

  /** Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure. */
  // local
  /** @caps !fs-ro */
  function randomUuid(): string {
    const u = readFile("/proc/sys/kernel/random/uuid");
    if ((al_len(u) === 37n)) {
      return u;
    } else {
      throw new Error("Could not read kernel random UUID");
    }
  }

  /** Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits. */
  // local
  /** @caps !fs-ro */
  function random32(): string {
    return sha256((randomUuid() + randomUuid() + randomUuid()));
  }

  /** XOR equal-length byte strings from end to front to produce a forward byte list. */
  // local
  function bytesXorLoop(a: string, b: string, i: bigint, acc: readonly string[]): string {
    if ((i < 0n)) {
      return bytesConcat(acc);
    } else {
      return bytesXorLoop(a, b, al_wrap((i - 1n)), cons(bytesByte((al_at(a, i) ^ al_at(b, i))), acc));
    }
  }

  /** XOR equal-length byte strings for the per-record nonce. */
  // local
  function bytesXor(a: string, b: string): string {
    return bytesXorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
  }

  /** Encode 16-bit big-endian. */
  // local
  function bytesU16Be(v: bigint): string {
    return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Encode 24-bit big-endian. */
  // local
  function bytesU24Be(v: bigint): string {
    return (bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Serialize an unsigned 32-bit word without shifting BigInts. */
  // local
  function bytesU32Be(v: bigint): string {
    return (bytesByte((v >> 24n)) + bytesByte((v >> 16n)) + bytesByte((v >> 8n)) + bytesByte(v));
  }

  /** Represent an unsigned 64-bit word as two independent fixnum lanes. */
  export interface Word64 {
    readonly hi: bigint;
    readonly lo: bigint;
  }

  /** Serialize the two lanes most-significant first, including values beyond the fixnum range. */
  // local
  function word64Be(v: Word64): string {
    return (bytesU32Be(word64Hi(v)) + bytesU32Be(word64Lo(v)));
  }

  /** Read 16-bit big-endian from string. */
  // local
  function u16BeAt(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
  }

  /** Read 24-bit big-endian from string. */
  // local
  function u24BeAt(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
  }

  /**
   * Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
   * local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
   */
  // local
  function decimalToLe32(dec: string): string {
    const number = al_int(dec);
    const radix = 18446744073709551616n;
    const hi = al_div(number, radix);
    const hi2 = al_div(hi, radix);
    return (bytesU64(al_mod(number, radix)) + bytesU64(al_mod(hi, radix)) + bytesU64(al_mod(hi2, radix)) + bytesU64(al_div(hi2, radix)));
  }

  /** Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value. */
  // local
  function le32Decimal(input: string): string {
    const radix = 18446744073709551616n;
    return al_str((bytesU64At(input, 0n) + (radix * (bytesU64At(input, 8n) + (radix * (bytesU64At(input, 16n) + (radix * bytesU64At(input, 24n))))))));
  }

  /** Mask a fixnum to the low 32 bits. */
  // local
  function u32(x: bigint): bigint {
    return (x & 4294967295n);
  }

  /** Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD. */
  // local
  function zeroBytes(n: bigint): string {
    if ((n <= 8n)) {
      return al_sub(bytesU64(0n), 0n, n);
    } else {
      return (bytesU64(0n) + zeroBytes(al_wrap((n - 8n))));
    }
  }

  /** Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p. */
  export type Field = bigint[] /* len=15 */;

  /** Reduce fifteen unreduced limb sums through three unrolled carry passes and materialize one Field vector. */
  // local
  function fpReduce(v0: bigint, v1: bigint, v2: bigint, v3: bigint, v4: bigint, v5: bigint, v6: bigint, v7: bigint, v8: bigint, v9: bigint, v10: bigint, v11: bigint, v12: bigint, v13: bigint, v14: bigint): Field {
    const c = (v0 >> 17n);
    const v0_2 = (v0 & 131071n);
    const v1_2 = al_wrap((v1 + c));
    const c_2 = (v1_2 >> 17n);
    const v1_3 = (v1_2 & 131071n);
    const v2_2 = al_wrap((v2 + c_2));
    const c_3 = (v2_2 >> 17n);
    const v2_3 = (v2_2 & 131071n);
    const v3_2 = al_wrap((v3 + c_3));
    const c_4 = (v3_2 >> 17n);
    const v3_3 = (v3_2 & 131071n);
    const v4_2 = al_wrap((v4 + c_4));
    const c_5 = (v4_2 >> 17n);
    const v4_3 = (v4_2 & 131071n);
    const v5_2 = al_wrap((v5 + c_5));
    const c_6 = (v5_2 >> 17n);
    const v5_3 = (v5_2 & 131071n);
    const v6_2 = al_wrap((v6 + c_6));
    const c_7 = (v6_2 >> 17n);
    const v6_3 = (v6_2 & 131071n);
    const v7_2 = al_wrap((v7 + c_7));
    const c_8 = (v7_2 >> 17n);
    const v7_3 = (v7_2 & 131071n);
    const v8_2 = al_wrap((v8 + c_8));
    const c_9 = (v8_2 >> 17n);
    const v8_3 = (v8_2 & 131071n);
    const v9_2 = al_wrap((v9 + c_9));
    const c_10 = (v9_2 >> 17n);
    const v9_3 = (v9_2 & 131071n);
    const v10_2 = al_wrap((v10 + c_10));
    const c_11 = (v10_2 >> 17n);
    const v10_3 = (v10_2 & 131071n);
    const v11_2 = al_wrap((v11 + c_11));
    const c_12 = (v11_2 >> 17n);
    const v11_3 = (v11_2 & 131071n);
    const v12_2 = al_wrap((v12 + c_12));
    const c_13 = (v12_2 >> 17n);
    const v12_3 = (v12_2 & 131071n);
    const v13_2 = al_wrap((v13 + c_13));
    const c_14 = (v13_2 >> 17n);
    const v13_3 = (v13_2 & 131071n);
    const v14_2 = al_wrap((v14 + c_14));
    const c_15 = (v14_2 >> 17n);
    const v14_3 = (v14_2 & 131071n);
    const v0_3 = al_wrap((v0_2 + al_wrap((c_15 * 19n))));
    const c_16 = (v0_3 >> 17n);
    const v0_4 = (v0_3 & 131071n);
    const v1_4 = al_wrap((v1_3 + c_16));
    const c_17 = (v1_4 >> 17n);
    const v1_5 = (v1_4 & 131071n);
    const v2_4 = al_wrap((v2_3 + c_17));
    const c_18 = (v2_4 >> 17n);
    const v2_5 = (v2_4 & 131071n);
    const v3_4 = al_wrap((v3_3 + c_18));
    const c_19 = (v3_4 >> 17n);
    const v3_5 = (v3_4 & 131071n);
    const v4_4 = al_wrap((v4_3 + c_19));
    const c_20 = (v4_4 >> 17n);
    const v4_5 = (v4_4 & 131071n);
    const v5_4 = al_wrap((v5_3 + c_20));
    const c_21 = (v5_4 >> 17n);
    const v5_5 = (v5_4 & 131071n);
    const v6_4 = al_wrap((v6_3 + c_21));
    const c_22 = (v6_4 >> 17n);
    const v6_5 = (v6_4 & 131071n);
    const v7_4 = al_wrap((v7_3 + c_22));
    const c_23 = (v7_4 >> 17n);
    const v7_5 = (v7_4 & 131071n);
    const v8_4 = al_wrap((v8_3 + c_23));
    const c_24 = (v8_4 >> 17n);
    const v8_5 = (v8_4 & 131071n);
    const v9_4 = al_wrap((v9_3 + c_24));
    const c_25 = (v9_4 >> 17n);
    const v9_5 = (v9_4 & 131071n);
    const v10_4 = al_wrap((v10_3 + c_25));
    const c_26 = (v10_4 >> 17n);
    const v10_5 = (v10_4 & 131071n);
    const v11_4 = al_wrap((v11_3 + c_26));
    const c_27 = (v11_4 >> 17n);
    const v11_5 = (v11_4 & 131071n);
    const v12_4 = al_wrap((v12_3 + c_27));
    const c_28 = (v12_4 >> 17n);
    const v12_5 = (v12_4 & 131071n);
    const v13_4 = al_wrap((v13_3 + c_28));
    const c_29 = (v13_4 >> 17n);
    const v13_5 = (v13_4 & 131071n);
    const v14_4 = al_wrap((v14_3 + c_29));
    const c_30 = (v14_4 >> 17n);
    const v14_5 = (v14_4 & 131071n);
    const v0_5 = al_wrap((v0_4 + al_wrap((c_30 * 19n))));
    const c_31 = (v0_5 >> 17n);
    const v0_6 = (v0_5 & 131071n);
    const v1_6 = al_wrap((v1_5 + c_31));
    const c_32 = (v1_6 >> 17n);
    const v1_7 = (v1_6 & 131071n);
    const v2_6 = al_wrap((v2_5 + c_32));
    const c_33 = (v2_6 >> 17n);
    const v2_7 = (v2_6 & 131071n);
    const v3_6 = al_wrap((v3_5 + c_33));
    const c_34 = (v3_6 >> 17n);
    const v3_7 = (v3_6 & 131071n);
    const v4_6 = al_wrap((v4_5 + c_34));
    const c_35 = (v4_6 >> 17n);
    const v4_7 = (v4_6 & 131071n);
    const v5_6 = al_wrap((v5_5 + c_35));
    const c_36 = (v5_6 >> 17n);
    const v5_7 = (v5_6 & 131071n);
    const v6_6 = al_wrap((v6_5 + c_36));
    const c_37 = (v6_6 >> 17n);
    const v6_7 = (v6_6 & 131071n);
    const v7_6 = al_wrap((v7_5 + c_37));
    const c_38 = (v7_6 >> 17n);
    const v7_7 = (v7_6 & 131071n);
    const v8_6 = al_wrap((v8_5 + c_38));
    const c_39 = (v8_6 >> 17n);
    const v8_7 = (v8_6 & 131071n);
    const v9_6 = al_wrap((v9_5 + c_39));
    const c_40 = (v9_6 >> 17n);
    const v9_7 = (v9_6 & 131071n);
    const v10_6 = al_wrap((v10_5 + c_40));
    const c_41 = (v10_6 >> 17n);
    const v10_7 = (v10_6 & 131071n);
    const v11_6 = al_wrap((v11_5 + c_41));
    const c_42 = (v11_6 >> 17n);
    const v11_7 = (v11_6 & 131071n);
    const v12_6 = al_wrap((v12_5 + c_42));
    const c_43 = (v12_6 >> 17n);
    const v12_7 = (v12_6 & 131071n);
    const v13_6 = al_wrap((v13_5 + c_43));
    const c_44 = (v13_6 >> 17n);
    const v13_7 = (v13_6 & 131071n);
    const v14_6 = al_wrap((v14_5 + c_44));
    const c_45 = (v14_6 >> 17n);
    const v14_7 = (v14_6 & 131071n);
    const v0_7 = al_wrap((v0_6 + al_wrap((c_45 * 19n))));
    const r: bigint[] /* len=15 */ = [...[v0_7, v1_7, v2_7, v3_7, v4_7, v5_7, v6_7, v7_7, v8_7, v9_7, v10_7, v11_7, v12_7, v13_7, v14_7]];
    return r;
  }

  /** Add two field elements modulo p. */
  // local
  function fpAdd(a: Field, b: Field): Field {
    return fpReduce(al_wrap((al_vec_ref(a, 0n) + al_vec_ref(b, 0n))), al_wrap((al_vec_ref(a, 1n) + al_vec_ref(b, 1n))), al_wrap((al_vec_ref(a, 2n) + al_vec_ref(b, 2n))), al_wrap((al_vec_ref(a, 3n) + al_vec_ref(b, 3n))), al_wrap((al_vec_ref(a, 4n) + al_vec_ref(b, 4n))), al_wrap((al_vec_ref(a, 5n) + al_vec_ref(b, 5n))), al_wrap((al_vec_ref(a, 6n) + al_vec_ref(b, 6n))), al_wrap((al_vec_ref(a, 7n) + al_vec_ref(b, 7n))), al_wrap((al_vec_ref(a, 8n) + al_vec_ref(b, 8n))), al_wrap((al_vec_ref(a, 9n) + al_vec_ref(b, 9n))), al_wrap((al_vec_ref(a, 10n) + al_vec_ref(b, 10n))), al_wrap((al_vec_ref(a, 11n) + al_vec_ref(b, 11n))), al_wrap((al_vec_ref(a, 12n) + al_vec_ref(b, 12n))), al_wrap((al_vec_ref(a, 13n) + al_vec_ref(b, 13n))), al_wrap((al_vec_ref(a, 14n) + al_vec_ref(b, 14n))));
  }

  /** Subtract two field elements modulo p; negative limbs are carried with arithmetic shifts. */
  // local
  function fpSub(a: Field, b: Field): Field {
    return fpReduce(al_wrap((al_vec_ref(a, 0n) - al_vec_ref(b, 0n))), al_wrap((al_vec_ref(a, 1n) - al_vec_ref(b, 1n))), al_wrap((al_vec_ref(a, 2n) - al_vec_ref(b, 2n))), al_wrap((al_vec_ref(a, 3n) - al_vec_ref(b, 3n))), al_wrap((al_vec_ref(a, 4n) - al_vec_ref(b, 4n))), al_wrap((al_vec_ref(a, 5n) - al_vec_ref(b, 5n))), al_wrap((al_vec_ref(a, 6n) - al_vec_ref(b, 6n))), al_wrap((al_vec_ref(a, 7n) - al_vec_ref(b, 7n))), al_wrap((al_vec_ref(a, 8n) - al_vec_ref(b, 8n))), al_wrap((al_vec_ref(a, 9n) - al_vec_ref(b, 9n))), al_wrap((al_vec_ref(a, 10n) - al_vec_ref(b, 10n))), al_wrap((al_vec_ref(a, 11n) - al_vec_ref(b, 11n))), al_wrap((al_vec_ref(a, 12n) - al_vec_ref(b, 12n))), al_wrap((al_vec_ref(a, 13n) - al_vec_ref(b, 13n))), al_wrap((al_vec_ref(a, 14n) - al_vec_ref(b, 14n))));
  }

  /**
   * Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
   * Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
   */
  // local
  function fpMul(a: Field, b: Field): Field {
    const a0 = al_vec_ref(a, 0n);
    const a1 = al_vec_ref(a, 1n);
    const a2 = al_vec_ref(a, 2n);
    const a3 = al_vec_ref(a, 3n);
    const a4 = al_vec_ref(a, 4n);
    const a5 = al_vec_ref(a, 5n);
    const a6 = al_vec_ref(a, 6n);
    const a7 = al_vec_ref(a, 7n);
    const a8 = al_vec_ref(a, 8n);
    const a9 = al_vec_ref(a, 9n);
    const a10 = al_vec_ref(a, 10n);
    const a11 = al_vec_ref(a, 11n);
    const a12 = al_vec_ref(a, 12n);
    const a13 = al_vec_ref(a, 13n);
    const a14 = al_vec_ref(a, 14n);
    const b0 = al_vec_ref(b, 0n);
    const b1 = al_vec_ref(b, 1n);
    const b2 = al_vec_ref(b, 2n);
    const b3 = al_vec_ref(b, 3n);
    const b4 = al_vec_ref(b, 4n);
    const b5 = al_vec_ref(b, 5n);
    const b6 = al_vec_ref(b, 6n);
    const b7 = al_vec_ref(b, 7n);
    const b8 = al_vec_ref(b, 8n);
    const b9 = al_vec_ref(b, 9n);
    const b10 = al_vec_ref(b, 10n);
    const b11 = al_vec_ref(b, 11n);
    const b12 = al_vec_ref(b, 12n);
    const b13 = al_vec_ref(b, 13n);
    const b14 = al_vec_ref(b, 14n);
    return fpReduce(al_wrap((al_wrap((a0 * b0)) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a1 * b14)) + al_wrap((al_wrap((a2 * b13)) + al_wrap((a3 * b12)))))) + al_wrap((al_wrap((al_wrap((a4 * b11)) + al_wrap((a5 * b10)))) + al_wrap((al_wrap((a6 * b9)) + al_wrap((a7 * b8)))))))) + al_wrap((al_wrap((al_wrap((a8 * b7)) + al_wrap((al_wrap((a9 * b6)) + al_wrap((a10 * b5)))))) + al_wrap((al_wrap((al_wrap((a11 * b4)) + al_wrap((a12 * b3)))) + al_wrap((al_wrap((a13 * b2)) + al_wrap((a14 * b1)))))))))))))), al_wrap((al_wrap((al_wrap((a0 * b1)) + al_wrap((a1 * b0)))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a2 * b14)) + al_wrap((al_wrap((a3 * b13)) + al_wrap((a4 * b12)))))) + al_wrap((al_wrap((a5 * b11)) + al_wrap((al_wrap((a6 * b10)) + al_wrap((a7 * b9)))))))) + al_wrap((al_wrap((al_wrap((a8 * b8)) + al_wrap((al_wrap((a9 * b7)) + al_wrap((a10 * b6)))))) + al_wrap((al_wrap((al_wrap((a11 * b5)) + al_wrap((a12 * b4)))) + al_wrap((al_wrap((a13 * b3)) + al_wrap((a14 * b2)))))))))))))), al_wrap((al_wrap((al_wrap((a0 * b2)) + al_wrap((al_wrap((a1 * b1)) + al_wrap((a2 * b0)))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a3 * b14)) + al_wrap((al_wrap((a4 * b13)) + al_wrap((a5 * b12)))))) + al_wrap((al_wrap((a6 * b11)) + al_wrap((al_wrap((a7 * b10)) + al_wrap((a8 * b9)))))))) + al_wrap((al_wrap((al_wrap((a9 * b8)) + al_wrap((al_wrap((a10 * b7)) + al_wrap((a11 * b6)))))) + al_wrap((al_wrap((a12 * b5)) + al_wrap((al_wrap((a13 * b4)) + al_wrap((a14 * b3)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b3)) + al_wrap((a1 * b2)))) + al_wrap((al_wrap((a2 * b1)) + al_wrap((a3 * b0)))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a4 * b14)) + al_wrap((a5 * b13)))) + al_wrap((al_wrap((a6 * b12)) + al_wrap((al_wrap((a7 * b11)) + al_wrap((a8 * b10)))))))) + al_wrap((al_wrap((al_wrap((a9 * b9)) + al_wrap((al_wrap((a10 * b8)) + al_wrap((a11 * b7)))))) + al_wrap((al_wrap((a12 * b6)) + al_wrap((al_wrap((a13 * b5)) + al_wrap((a14 * b4)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b4)) + al_wrap((a1 * b3)))) + al_wrap((al_wrap((a2 * b2)) + al_wrap((al_wrap((a3 * b1)) + al_wrap((a4 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a5 * b14)) + al_wrap((a6 * b13)))) + al_wrap((al_wrap((a7 * b12)) + al_wrap((al_wrap((a8 * b11)) + al_wrap((a9 * b10)))))))) + al_wrap((al_wrap((al_wrap((a10 * b9)) + al_wrap((a11 * b8)))) + al_wrap((al_wrap((a12 * b7)) + al_wrap((al_wrap((a13 * b6)) + al_wrap((a14 * b5)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b5)) + al_wrap((al_wrap((a1 * b4)) + al_wrap((a2 * b3)))))) + al_wrap((al_wrap((a3 * b2)) + al_wrap((al_wrap((a4 * b1)) + al_wrap((a5 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a6 * b14)) + al_wrap((a7 * b13)))) + al_wrap((al_wrap((a8 * b12)) + al_wrap((a9 * b11)))))) + al_wrap((al_wrap((al_wrap((a10 * b10)) + al_wrap((a11 * b9)))) + al_wrap((al_wrap((a12 * b8)) + al_wrap((al_wrap((a13 * b7)) + al_wrap((a14 * b6)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b6)) + al_wrap((al_wrap((a1 * b5)) + al_wrap((a2 * b4)))))) + al_wrap((al_wrap((al_wrap((a3 * b3)) + al_wrap((a4 * b2)))) + al_wrap((al_wrap((a5 * b1)) + al_wrap((a6 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a7 * b14)) + al_wrap((a8 * b13)))) + al_wrap((al_wrap((a9 * b12)) + al_wrap((a10 * b11)))))) + al_wrap((al_wrap((al_wrap((a11 * b10)) + al_wrap((a12 * b9)))) + al_wrap((al_wrap((a13 * b8)) + al_wrap((a14 * b7)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b7)) + al_wrap((a1 * b6)))) + al_wrap((al_wrap((a2 * b5)) + al_wrap((a3 * b4)))))) + al_wrap((al_wrap((al_wrap((a4 * b3)) + al_wrap((a5 * b2)))) + al_wrap((al_wrap((a6 * b1)) + al_wrap((a7 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a8 * b14)) + al_wrap((al_wrap((a9 * b13)) + al_wrap((a10 * b12)))))) + al_wrap((al_wrap((al_wrap((a11 * b11)) + al_wrap((a12 * b10)))) + al_wrap((al_wrap((a13 * b9)) + al_wrap((a14 * b8)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b8)) + al_wrap((a1 * b7)))) + al_wrap((al_wrap((a2 * b6)) + al_wrap((a3 * b5)))))) + al_wrap((al_wrap((al_wrap((a4 * b4)) + al_wrap((a5 * b3)))) + al_wrap((al_wrap((a6 * b2)) + al_wrap((al_wrap((a7 * b1)) + al_wrap((a8 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a9 * b14)) + al_wrap((al_wrap((a10 * b13)) + al_wrap((a11 * b12)))))) + al_wrap((al_wrap((a12 * b11)) + al_wrap((al_wrap((a13 * b10)) + al_wrap((a14 * b9)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b9)) + al_wrap((a1 * b8)))) + al_wrap((al_wrap((a2 * b7)) + al_wrap((al_wrap((a3 * b6)) + al_wrap((a4 * b5)))))))) + al_wrap((al_wrap((al_wrap((a5 * b4)) + al_wrap((a6 * b3)))) + al_wrap((al_wrap((a7 * b2)) + al_wrap((al_wrap((a8 * b1)) + al_wrap((a9 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a10 * b14)) + al_wrap((a11 * b13)))) + al_wrap((al_wrap((a12 * b12)) + al_wrap((al_wrap((a13 * b11)) + al_wrap((a14 * b10)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b10)) + al_wrap((a1 * b9)))) + al_wrap((al_wrap((a2 * b8)) + al_wrap((al_wrap((a3 * b7)) + al_wrap((a4 * b6)))))))) + al_wrap((al_wrap((al_wrap((a5 * b5)) + al_wrap((al_wrap((a6 * b4)) + al_wrap((a7 * b3)))))) + al_wrap((al_wrap((a8 * b2)) + al_wrap((al_wrap((a9 * b1)) + al_wrap((a10 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a11 * b14)) + al_wrap((a12 * b13)))) + al_wrap((al_wrap((a13 * b12)) + al_wrap((a14 * b11)))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b11)) + al_wrap((al_wrap((a1 * b10)) + al_wrap((a2 * b9)))))) + al_wrap((al_wrap((a3 * b8)) + al_wrap((al_wrap((a4 * b7)) + al_wrap((a5 * b6)))))))) + al_wrap((al_wrap((al_wrap((a6 * b5)) + al_wrap((al_wrap((a7 * b4)) + al_wrap((a8 * b3)))))) + al_wrap((al_wrap((a9 * b2)) + al_wrap((al_wrap((a10 * b1)) + al_wrap((a11 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((a12 * b14)) + al_wrap((al_wrap((a13 * b13)) + al_wrap((a14 * b12)))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b12)) + al_wrap((al_wrap((a1 * b11)) + al_wrap((a2 * b10)))))) + al_wrap((al_wrap((a3 * b9)) + al_wrap((al_wrap((a4 * b8)) + al_wrap((a5 * b7)))))))) + al_wrap((al_wrap((al_wrap((a6 * b6)) + al_wrap((al_wrap((a7 * b5)) + al_wrap((a8 * b4)))))) + al_wrap((al_wrap((al_wrap((a9 * b3)) + al_wrap((a10 * b2)))) + al_wrap((al_wrap((a11 * b1)) + al_wrap((a12 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((a13 * b14)) + al_wrap((a14 * b13)))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b13)) + al_wrap((al_wrap((a1 * b12)) + al_wrap((a2 * b11)))))) + al_wrap((al_wrap((al_wrap((a3 * b10)) + al_wrap((a4 * b9)))) + al_wrap((al_wrap((a5 * b8)) + al_wrap((a6 * b7)))))))) + al_wrap((al_wrap((al_wrap((a7 * b6)) + al_wrap((al_wrap((a8 * b5)) + al_wrap((a9 * b4)))))) + al_wrap((al_wrap((al_wrap((a10 * b3)) + al_wrap((a11 * b2)))) + al_wrap((al_wrap((a12 * b1)) + al_wrap((a13 * b0)))))))))) + al_wrap((19n * al_wrap((a14 * b14)))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b14)) + al_wrap((al_wrap((a1 * b13)) + al_wrap((a2 * b12)))))) + al_wrap((al_wrap((al_wrap((a3 * b11)) + al_wrap((a4 * b10)))) + al_wrap((al_wrap((a5 * b9)) + al_wrap((a6 * b8)))))))) + al_wrap((al_wrap((al_wrap((al_wrap((a7 * b7)) + al_wrap((a8 * b6)))) + al_wrap((al_wrap((a9 * b5)) + al_wrap((a10 * b4)))))) + al_wrap((al_wrap((al_wrap((a11 * b3)) + al_wrap((a12 * b2)))) + al_wrap((al_wrap((a13 * b1)) + al_wrap((a14 * b0)))))))))));
  }

  /** Multiply by the public Montgomery coefficient without a full convolution. */
  // local
  function fpScale(a: Field, k: bigint): Field {
    return fpReduce(al_wrap((k * al_vec_ref(a, 0n))), al_wrap((k * al_vec_ref(a, 1n))), al_wrap((k * al_vec_ref(a, 2n))), al_wrap((k * al_vec_ref(a, 3n))), al_wrap((k * al_vec_ref(a, 4n))), al_wrap((k * al_vec_ref(a, 5n))), al_wrap((k * al_vec_ref(a, 6n))), al_wrap((k * al_vec_ref(a, 7n))), al_wrap((k * al_vec_ref(a, 8n))), al_wrap((k * al_vec_ref(a, 9n))), al_wrap((k * al_vec_ref(a, 10n))), al_wrap((k * al_vec_ref(a, 11n))), al_wrap((k * al_vec_ref(a, 12n))), al_wrap((k * al_vec_ref(a, 13n))), al_wrap((k * al_vec_ref(a, 14n))));
  }

  /** Build the public field constants smaller than one limb. */
  // local
  function fpSmall(x: bigint): Field {
    return mapPut(new Array(al_idx(15n)).fill(0n), 0n, x);
  }

  /** Load successive 17-bit little-endian digits, ignoring bit 255. */
  // local
  function fpLoad(s: string, i: bigint, v: bigint[] /* len=15 */): Field {
    if ((i === 15n)) {
      return v;
    } else {
      const bit = al_wrap((i * 17n));
      const off = (bit >> 3n);
      const x = (al_at(s, off) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 8n)) | al_wrap((al_at(s, al_wrap((off + 2n))) << 16n))));
      const v_2: bigint[] /* len=15 */ = mapPut(v, i, ((x >> ((bit & 7n) & 63n)) & 131071n));
      return fpLoad(s, al_wrap((i + 1n)), v_2);
    }
  }

  /** Evaluate whether every limb above limb zero is all ones, without early exits. */
  // local
  function fpHighDifference(v: Field, i: bigint, d: bigint): bigint {
    if ((i === 15n)) {
      return d;
    } else {
      return fpHighDifference(v, al_wrap((i + 1n)), (d | (al_vec_ref(v, i) ^ 131071n)));
    }
  }

  /** Serialize the field value one byte at a time; the subtraction mask selects v or v-p. */
  // local
  function fpStore(v: Field, low: bigint, highMask: bigint, i: bigint, acc: readonly string[]): string {
    if ((i < 0n)) {
      return bytesConcat(acc);
    } else {
      const bit = al_wrap((i * 8n));
      const j = al_wrap(al_div(bit, 17n));
      const shift = al_mod(bit, 17n);
      const a = ((j === 0n) ? low : (highMask & al_vec_ref(v, j)));
      const b = ((j === 14n) ? 0n : (highMask & al_vec_ref(v, al_wrap((j + 1n)))));
      const x = (a | al_wrap((b << 17n)));
      return fpStore(v, low, highMask, al_wrap((i - 1n)), cons(bytesByte((x >> (shift & 63n))), acc));
    }
  }

  /** Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17. */
  // local
  function fpToBytes(v: Field): string {
    const lo = al_vec_ref(v, 0n);
    const subMask = ((al_wrap((fpHighDifference(v, 1n, 0n) - 1n)) >> 17n) & al_wrap((-(al_wrap((lo + 19n)) >> 17n))));
    const low = al_wrap((lo - (subMask & 131053n)));
    return fpStore(v, low, (subMask ^ -1n), 31n, null);
  }

  /** Public curve-point validation compares canonical field encodings. */
  // local
  function fpEq(a: Field, b: Field): boolean {
    return al_equal(fpToBytes(a), fpToBytes(b));
  }

  /** One limb of a masked coordinate selection. */
  // local
  function fpSelectLimb(a: Field, b: Field, mask: bigint, i: bigint): bigint {
    const x = al_vec_ref(a, i);
    return (x ^ (mask & (x ^ al_vec_ref(b, i))));
  }

  /**
   * Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
   * an X25519 scalar bit.
   */
  // local
  function fpSelect(a: Field, b: Field, bit: bigint): Field {
    const mask = al_wrap((-bit));
    const r: bigint[] /* len=15 */ = [...[
      fpSelectLimb(a, b, mask, 0n),
      fpSelectLimb(a, b, mask, 1n),
      fpSelectLimb(a, b, mask, 2n),
      fpSelectLimb(a, b, mask, 3n),
      fpSelectLimb(a, b, mask, 4n),
      fpSelectLimb(a, b, mask, 5n),
      fpSelectLimb(a, b, mask, 6n),
      fpSelectLimb(a, b, mask, 7n),
      fpSelectLimb(a, b, mask, 8n),
      fpSelectLimb(a, b, mask, 9n),
      fpSelectLimb(a, b, mask, 10n),
      fpSelectLimb(a, b, mask, 11n),
      fpSelectLimb(a, b, mask, 12n),
      fpSelectLimb(a, b, mask, 13n),
      fpSelectLimb(a, b, mask, 14n)
    ]];
    return r;
  }

  /**
   * Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
   * The access pattern is fixed and the coefficient bound matches fp-mul.
   */
  // local
  function fpSquare(a: Field): Field {
    const a0 = al_vec_ref(a, 0n);
    const a1 = al_vec_ref(a, 1n);
    const a2 = al_vec_ref(a, 2n);
    const a3 = al_vec_ref(a, 3n);
    const a4 = al_vec_ref(a, 4n);
    const a5 = al_vec_ref(a, 5n);
    const a6 = al_vec_ref(a, 6n);
    const a7 = al_vec_ref(a, 7n);
    const a8 = al_vec_ref(a, 8n);
    const a9 = al_vec_ref(a, 9n);
    const a10 = al_vec_ref(a, 10n);
    const a11 = al_vec_ref(a, 11n);
    const a12 = al_vec_ref(a, 12n);
    const a13 = al_vec_ref(a, 13n);
    const a14 = al_vec_ref(a, 14n);
    return fpReduce(al_wrap((al_wrap((a0 * a0)) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a1 * a14)) + al_wrap((al_wrap((a2 * a13)) + al_wrap((a3 * a12)))))) + al_wrap((al_wrap((al_wrap((a4 * a11)) + al_wrap((a5 * a10)))) + al_wrap((al_wrap((a6 * a9)) + al_wrap((a7 * a8)))))))))))), al_wrap((al_wrap((2n * al_wrap((a0 * a1)))) + al_wrap((al_wrap((19n * al_wrap((a8 * a8)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a2 * a14)) + al_wrap((al_wrap((a3 * a13)) + al_wrap((a4 * a12)))))) + al_wrap((al_wrap((a5 * a11)) + al_wrap((al_wrap((a6 * a10)) + al_wrap((a7 * a9)))))))))))))), al_wrap((al_wrap((a1 * a1)) + al_wrap((al_wrap((2n * al_wrap((a0 * a2)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a3 * a14)) + al_wrap((al_wrap((a4 * a13)) + al_wrap((a5 * a12)))))) + al_wrap((al_wrap((a6 * a11)) + al_wrap((al_wrap((a7 * a10)) + al_wrap((a8 * a9)))))))))))))), al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a3)) + al_wrap((a1 * a2)))))) + al_wrap((al_wrap((19n * al_wrap((a9 * a9)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a4 * a14)) + al_wrap((a5 * a13)))) + al_wrap((al_wrap((a6 * a12)) + al_wrap((al_wrap((a7 * a11)) + al_wrap((a8 * a10)))))))))))))), al_wrap((al_wrap((a2 * a2)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a4)) + al_wrap((a1 * a3)))))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a5 * a14)) + al_wrap((a6 * a13)))) + al_wrap((al_wrap((a7 * a12)) + al_wrap((al_wrap((a8 * a11)) + al_wrap((a9 * a10)))))))))))))), al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a5)) + al_wrap((al_wrap((a1 * a4)) + al_wrap((a2 * a3)))))))) + al_wrap((al_wrap((19n * al_wrap((a10 * a10)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a6 * a14)) + al_wrap((a7 * a13)))) + al_wrap((al_wrap((a8 * a12)) + al_wrap((a9 * a11)))))))))))), al_wrap((al_wrap((a3 * a3)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a6)) + al_wrap((al_wrap((a1 * a5)) + al_wrap((a2 * a4)))))))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a7 * a14)) + al_wrap((a8 * a13)))) + al_wrap((al_wrap((a9 * a12)) + al_wrap((a10 * a11)))))))))))), al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a7)) + al_wrap((a1 * a6)))) + al_wrap((al_wrap((a2 * a5)) + al_wrap((a3 * a4)))))))) + al_wrap((al_wrap((19n * al_wrap((a11 * a11)))) + al_wrap((38n * al_wrap((al_wrap((a8 * a14)) + al_wrap((al_wrap((a9 * a13)) + al_wrap((a10 * a12)))))))))))), al_wrap((al_wrap((a4 * a4)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a8)) + al_wrap((a1 * a7)))) + al_wrap((al_wrap((a2 * a6)) + al_wrap((a3 * a5)))))))) + al_wrap((38n * al_wrap((al_wrap((a9 * a14)) + al_wrap((al_wrap((a10 * a13)) + al_wrap((a11 * a12)))))))))))), al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a9)) + al_wrap((a1 * a8)))) + al_wrap((al_wrap((a2 * a7)) + al_wrap((al_wrap((a3 * a6)) + al_wrap((a4 * a5)))))))))) + al_wrap((al_wrap((19n * al_wrap((a12 * a12)))) + al_wrap((38n * al_wrap((al_wrap((a10 * a14)) + al_wrap((a11 * a13)))))))))), al_wrap((al_wrap((a5 * a5)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a10)) + al_wrap((a1 * a9)))) + al_wrap((al_wrap((a2 * a8)) + al_wrap((al_wrap((a3 * a7)) + al_wrap((a4 * a6)))))))))) + al_wrap((38n * al_wrap((al_wrap((a11 * a14)) + al_wrap((a12 * a13)))))))))), al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a11)) + al_wrap((al_wrap((a1 * a10)) + al_wrap((a2 * a9)))))) + al_wrap((al_wrap((a3 * a8)) + al_wrap((al_wrap((a4 * a7)) + al_wrap((a5 * a6)))))))))) + al_wrap((al_wrap((19n * al_wrap((a13 * a13)))) + al_wrap((38n * al_wrap((a12 * a14)))))))), al_wrap((al_wrap((a6 * a6)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a12)) + al_wrap((al_wrap((a1 * a11)) + al_wrap((a2 * a10)))))) + al_wrap((al_wrap((a3 * a9)) + al_wrap((al_wrap((a4 * a8)) + al_wrap((a5 * a7)))))))))) + al_wrap((38n * al_wrap((a13 * a14)))))))), al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a13)) + al_wrap((al_wrap((a1 * a12)) + al_wrap((a2 * a11)))))) + al_wrap((al_wrap((al_wrap((a3 * a10)) + al_wrap((a4 * a9)))) + al_wrap((al_wrap((a5 * a8)) + al_wrap((a6 * a7)))))))))) + al_wrap((19n * al_wrap((a14 * a14)))))), al_wrap((al_wrap((a7 * a7)) + al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a14)) + al_wrap((al_wrap((a1 * a13)) + al_wrap((a2 * a12)))))) + al_wrap((al_wrap((al_wrap((a3 * a11)) + al_wrap((a4 * a10)))) + al_wrap((al_wrap((a5 * a9)) + al_wrap((a6 * a8)))))))))))));
  }

  /** Repeated squares over a fixed field exponent or addition-chain segment. */
  // local
  function fpSquares(a: Field, count: bigint): Field {
    if ((count === 0n)) {
      return a;
    } else {
      return fpSquares(fpSquare(a), al_wrap((count - 1n)));
    }
  }

  /** Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root. */
  // local
  function fpChain250(z: Field): [Field, Field] {
    const z2 = fpSquare(z);
    const z8 = fpSquares(z2, 2n);
    const z9 = fpMul(z, z8);
    const z11 = fpMul(z2, z9);
    const p5 = fpMul(fpSquare(z11), z9);
    const p10 = fpMul(fpSquares(p5, 5n), p5);
    const p20 = fpMul(fpSquares(p10, 10n), p10);
    const p40 = fpMul(fpSquares(p20, 20n), p20);
    const p50 = fpMul(fpSquares(p40, 10n), p10);
    const p100 = fpMul(fpSquares(p50, 50n), p50);
    const p200 = fpMul(fpSquares(p100, 100n), p100);
    const p250 = fpMul(fpSquares(p200, 50n), p50);
    return cons(p250, z11);
  }

  /** Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder. */
  // local
  function fpInv(z: Field): Field {
    const chain = fpChain250(z);
    return fpMul(fpSquares(head(chain), 5n), tail(chain));
  }

  /** Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt. */
  // local
  function scalarBit(s: string, i: bigint): bigint {
    return ((al_at(s, (i >> 3n)) >> ((i & 7n) & 63n)) & 1n);
  }

  /** Clear the low three bits and top bit, then set bit 254 (RFC 7748). */
  // local
  function x25519ClampScalar(k: string): string {
    return (bytesByte((al_at(k, 0n) & 248n)) + al_sub(k, 1n, 31n) + bytesByte(((al_at(k, 31n) & 127n) | 64n)));
  }

  /**
   * Advance the RFC 7748 Montgomery ladder in projective coordinates.
   * The ladder uses fixed-width field operations and masked swaps on every scalar bit.
   */
  // local
  function x25519Ladder(scalar: string, u: Field, i: bigint, x2: Field, z2: Field, x3: Field, z3: Field, swap: bigint): string {
    if ((i < 0n)) {
      const x = fpSelect(x2, x3, swap);
      const z = fpSelect(z2, z3, swap);
      return fpToBytes(fpMul(x, fpInv(z)));
    } else {
      const bit = scalarBit(scalar, i);
      const s = (swap ^ bit);
      const nx2 = fpSelect(x2, x3, s);
      const nz2 = fpSelect(z2, z3, s);
      const nx3 = fpSelect(x3, x2, s);
      const nz3 = fpSelect(z3, z2, s);
      const a = fpAdd(nx2, nz2);
      const aa = fpSquare(a);
      const b = fpSub(nx2, nz2);
      const bb = fpSquare(b);
      const e = fpSub(aa, bb);
      const c = fpAdd(nx3, nz3);
      const d = fpSub(nx3, nz3);
      const da = fpMul(d, a);
      const cb = fpMul(c, b);
      const sum_2 = fpAdd(da, cb);
      const diff = fpSub(da, cb);
      return x25519Ladder(scalar, u, al_wrap((i - 1n)), fpMul(aa, bb), fpMul(e, fpAdd(aa, fpScale(e, 121665n))), fpSquare(sum_2), fpMul(u, fpSquare(diff)), bit);
    }
  }

  /** Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys. */
  export function x25519Scalarmult(k: string, u: string): string {
    if (((!(al_len(k) === 32n)) || (!(al_len(u) === 32n)))) {
      throw new Error("X25519 requires 32-byte inputs");
    } else {
      const coord = fpLoad(u, 0n, new Array(al_idx(15n)).fill(0n));
      return x25519Ladder(x25519ClampScalar(k), coord, 254n, fpSmall(1n), fpSmall(0n), coord, fpSmall(1n), 0n);
    }
  }

  /** X25519 base-point multiplication (u = 9). */
  export function x25519Base(k: string): string {
    const base9 = (bytesByte(9n) + zeroBytes(31n));
    return x25519Scalarmult(k, base9);
  }

  /**
   * XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
   * are unrolled directly in locals (zero defmacro overhead) so the state stays in registers/frame.
   */
  // local
  function chacha20Xor64(key: string, ctr: bigint, nonce: string, data: string, off: bigint): string {
    const k0 = bytesU32At(key, 0n);
    const k1 = bytesU32At(key, 4n);
    const k2 = bytesU32At(key, 8n);
    const k3 = bytesU32At(key, 12n);
    const k4 = bytesU32At(key, 16n);
    const k5 = bytesU32At(key, 20n);
    const k6 = bytesU32At(key, 24n);
    const k7 = bytesU32At(key, 28n);
    const n0 = bytesU32At(nonce, 0n);
    const n1 = bytesU32At(nonce, 4n);
    const n2 = bytesU32At(nonce, 8n);
    const x0 = 1634760805n;
    const x1 = 857760878n;
    const x2 = 2036477234n;
    const x3 = 1797285236n;
    const x4 = k0;
    const x5 = k1;
    const x6 = k2;
    const x7 = k3;
    const x8 = k4;
    const x9 = k5;
    const x10 = k6;
    const x11 = k7;
    const x12 = ctr;
    const x13 = n0;
    const x14 = n1;
    const x15 = n2;
    const x0_2 = (al_wrap((x0 + x4)) & 4294967295n);
    const x12_2 = (x12 ^ x0_2);
    const x12_3 = ((al_wrap((x12_2 << 16n)) | (x12_2 >> 16n)) & 4294967295n);
    const x8_2 = (al_wrap((x8 + x12_3)) & 4294967295n);
    const x4_2 = (x4 ^ x8_2);
    const x4_3 = ((al_wrap((x4_2 << 12n)) | (x4_2 >> 20n)) & 4294967295n);
    const x0_3 = (al_wrap((x0_2 + x4_3)) & 4294967295n);
    const x12_4 = (x12_3 ^ x0_3);
    const x12_5 = ((al_wrap((x12_4 << 8n)) | (x12_4 >> 24n)) & 4294967295n);
    const x8_3 = (al_wrap((x8_2 + x12_5)) & 4294967295n);
    const x4_4 = (x4_3 ^ x8_3);
    const x4_5 = ((al_wrap((x4_4 << 7n)) | (x4_4 >> 25n)) & 4294967295n);
    const x1_2 = (al_wrap((x1 + x5)) & 4294967295n);
    const x13_2 = (x13 ^ x1_2);
    const x13_3 = ((al_wrap((x13_2 << 16n)) | (x13_2 >> 16n)) & 4294967295n);
    const x9_2 = (al_wrap((x9 + x13_3)) & 4294967295n);
    const x5_2 = (x5 ^ x9_2);
    const x5_3 = ((al_wrap((x5_2 << 12n)) | (x5_2 >> 20n)) & 4294967295n);
    const x1_3 = (al_wrap((x1_2 + x5_3)) & 4294967295n);
    const x13_4 = (x13_3 ^ x1_3);
    const x13_5 = ((al_wrap((x13_4 << 8n)) | (x13_4 >> 24n)) & 4294967295n);
    const x9_3 = (al_wrap((x9_2 + x13_5)) & 4294967295n);
    const x5_4 = (x5_3 ^ x9_3);
    const x5_5 = ((al_wrap((x5_4 << 7n)) | (x5_4 >> 25n)) & 4294967295n);
    const x2_2 = (al_wrap((x2 + x6)) & 4294967295n);
    const x14_2 = (x14 ^ x2_2);
    const x14_3 = ((al_wrap((x14_2 << 16n)) | (x14_2 >> 16n)) & 4294967295n);
    const x10_2 = (al_wrap((x10 + x14_3)) & 4294967295n);
    const x6_2 = (x6 ^ x10_2);
    const x6_3 = ((al_wrap((x6_2 << 12n)) | (x6_2 >> 20n)) & 4294967295n);
    const x2_3 = (al_wrap((x2_2 + x6_3)) & 4294967295n);
    const x14_4 = (x14_3 ^ x2_3);
    const x14_5 = ((al_wrap((x14_4 << 8n)) | (x14_4 >> 24n)) & 4294967295n);
    const x10_3 = (al_wrap((x10_2 + x14_5)) & 4294967295n);
    const x6_4 = (x6_3 ^ x10_3);
    const x6_5 = ((al_wrap((x6_4 << 7n)) | (x6_4 >> 25n)) & 4294967295n);
    const x3_2 = (al_wrap((x3 + x7)) & 4294967295n);
    const x15_2 = (x15 ^ x3_2);
    const x15_3 = ((al_wrap((x15_2 << 16n)) | (x15_2 >> 16n)) & 4294967295n);
    const x11_2 = (al_wrap((x11 + x15_3)) & 4294967295n);
    const x7_2 = (x7 ^ x11_2);
    const x7_3 = ((al_wrap((x7_2 << 12n)) | (x7_2 >> 20n)) & 4294967295n);
    const x3_3 = (al_wrap((x3_2 + x7_3)) & 4294967295n);
    const x15_4 = (x15_3 ^ x3_3);
    const x15_5 = ((al_wrap((x15_4 << 8n)) | (x15_4 >> 24n)) & 4294967295n);
    const x11_3 = (al_wrap((x11_2 + x15_5)) & 4294967295n);
    const x7_4 = (x7_3 ^ x11_3);
    const x7_5 = ((al_wrap((x7_4 << 7n)) | (x7_4 >> 25n)) & 4294967295n);
    const x0_4 = (al_wrap((x0_3 + x5_5)) & 4294967295n);
    const x15_6 = (x15_5 ^ x0_4);
    const x15_7 = ((al_wrap((x15_6 << 16n)) | (x15_6 >> 16n)) & 4294967295n);
    const x10_4 = (al_wrap((x10_3 + x15_7)) & 4294967295n);
    const x5_6 = (x5_5 ^ x10_4);
    const x5_7 = ((al_wrap((x5_6 << 12n)) | (x5_6 >> 20n)) & 4294967295n);
    const x0_5 = (al_wrap((x0_4 + x5_7)) & 4294967295n);
    const x15_8 = (x15_7 ^ x0_5);
    const x15_9 = ((al_wrap((x15_8 << 8n)) | (x15_8 >> 24n)) & 4294967295n);
    const x10_5 = (al_wrap((x10_4 + x15_9)) & 4294967295n);
    const x5_8 = (x5_7 ^ x10_5);
    const x5_9 = ((al_wrap((x5_8 << 7n)) | (x5_8 >> 25n)) & 4294967295n);
    const x1_4 = (al_wrap((x1_3 + x6_5)) & 4294967295n);
    const x12_6 = (x12_5 ^ x1_4);
    const x12_7 = ((al_wrap((x12_6 << 16n)) | (x12_6 >> 16n)) & 4294967295n);
    const x11_4 = (al_wrap((x11_3 + x12_7)) & 4294967295n);
    const x6_6 = (x6_5 ^ x11_4);
    const x6_7 = ((al_wrap((x6_6 << 12n)) | (x6_6 >> 20n)) & 4294967295n);
    const x1_5 = (al_wrap((x1_4 + x6_7)) & 4294967295n);
    const x12_8 = (x12_7 ^ x1_5);
    const x12_9 = ((al_wrap((x12_8 << 8n)) | (x12_8 >> 24n)) & 4294967295n);
    const x11_5 = (al_wrap((x11_4 + x12_9)) & 4294967295n);
    const x6_8 = (x6_7 ^ x11_5);
    const x6_9 = ((al_wrap((x6_8 << 7n)) | (x6_8 >> 25n)) & 4294967295n);
    const x2_4 = (al_wrap((x2_3 + x7_5)) & 4294967295n);
    const x13_6 = (x13_5 ^ x2_4);
    const x13_7 = ((al_wrap((x13_6 << 16n)) | (x13_6 >> 16n)) & 4294967295n);
    const x8_4 = (al_wrap((x8_3 + x13_7)) & 4294967295n);
    const x7_6 = (x7_5 ^ x8_4);
    const x7_7 = ((al_wrap((x7_6 << 12n)) | (x7_6 >> 20n)) & 4294967295n);
    const x2_5 = (al_wrap((x2_4 + x7_7)) & 4294967295n);
    const x13_8 = (x13_7 ^ x2_5);
    const x13_9 = ((al_wrap((x13_8 << 8n)) | (x13_8 >> 24n)) & 4294967295n);
    const x8_5 = (al_wrap((x8_4 + x13_9)) & 4294967295n);
    const x7_8 = (x7_7 ^ x8_5);
    const x7_9 = ((al_wrap((x7_8 << 7n)) | (x7_8 >> 25n)) & 4294967295n);
    const x3_4 = (al_wrap((x3_3 + x4_5)) & 4294967295n);
    const x14_6 = (x14_5 ^ x3_4);
    const x14_7 = ((al_wrap((x14_6 << 16n)) | (x14_6 >> 16n)) & 4294967295n);
    const x9_4 = (al_wrap((x9_3 + x14_7)) & 4294967295n);
    const x4_6 = (x4_5 ^ x9_4);
    const x4_7 = ((al_wrap((x4_6 << 12n)) | (x4_6 >> 20n)) & 4294967295n);
    const x3_5 = (al_wrap((x3_4 + x4_7)) & 4294967295n);
    const x14_8 = (x14_7 ^ x3_5);
    const x14_9 = ((al_wrap((x14_8 << 8n)) | (x14_8 >> 24n)) & 4294967295n);
    const x9_5 = (al_wrap((x9_4 + x14_9)) & 4294967295n);
    const x4_8 = (x4_7 ^ x9_5);
    const x4_9 = ((al_wrap((x4_8 << 7n)) | (x4_8 >> 25n)) & 4294967295n);
    const x0_6 = (al_wrap((x0_5 + x4_9)) & 4294967295n);
    const x12_10 = (x12_9 ^ x0_6);
    const x12_11 = ((al_wrap((x12_10 << 16n)) | (x12_10 >> 16n)) & 4294967295n);
    const x8_6 = (al_wrap((x8_5 + x12_11)) & 4294967295n);
    const x4_10 = (x4_9 ^ x8_6);
    const x4_11 = ((al_wrap((x4_10 << 12n)) | (x4_10 >> 20n)) & 4294967295n);
    const x0_7 = (al_wrap((x0_6 + x4_11)) & 4294967295n);
    const x12_12 = (x12_11 ^ x0_7);
    const x12_13 = ((al_wrap((x12_12 << 8n)) | (x12_12 >> 24n)) & 4294967295n);
    const x8_7 = (al_wrap((x8_6 + x12_13)) & 4294967295n);
    const x4_12 = (x4_11 ^ x8_7);
    const x4_13 = ((al_wrap((x4_12 << 7n)) | (x4_12 >> 25n)) & 4294967295n);
    const x1_6 = (al_wrap((x1_5 + x5_9)) & 4294967295n);
    const x13_10 = (x13_9 ^ x1_6);
    const x13_11 = ((al_wrap((x13_10 << 16n)) | (x13_10 >> 16n)) & 4294967295n);
    const x9_6 = (al_wrap((x9_5 + x13_11)) & 4294967295n);
    const x5_10 = (x5_9 ^ x9_6);
    const x5_11 = ((al_wrap((x5_10 << 12n)) | (x5_10 >> 20n)) & 4294967295n);
    const x1_7 = (al_wrap((x1_6 + x5_11)) & 4294967295n);
    const x13_12 = (x13_11 ^ x1_7);
    const x13_13 = ((al_wrap((x13_12 << 8n)) | (x13_12 >> 24n)) & 4294967295n);
    const x9_7 = (al_wrap((x9_6 + x13_13)) & 4294967295n);
    const x5_12 = (x5_11 ^ x9_7);
    const x5_13 = ((al_wrap((x5_12 << 7n)) | (x5_12 >> 25n)) & 4294967295n);
    const x2_6 = (al_wrap((x2_5 + x6_9)) & 4294967295n);
    const x14_10 = (x14_9 ^ x2_6);
    const x14_11 = ((al_wrap((x14_10 << 16n)) | (x14_10 >> 16n)) & 4294967295n);
    const x10_6 = (al_wrap((x10_5 + x14_11)) & 4294967295n);
    const x6_10 = (x6_9 ^ x10_6);
    const x6_11 = ((al_wrap((x6_10 << 12n)) | (x6_10 >> 20n)) & 4294967295n);
    const x2_7 = (al_wrap((x2_6 + x6_11)) & 4294967295n);
    const x14_12 = (x14_11 ^ x2_7);
    const x14_13 = ((al_wrap((x14_12 << 8n)) | (x14_12 >> 24n)) & 4294967295n);
    const x10_7 = (al_wrap((x10_6 + x14_13)) & 4294967295n);
    const x6_12 = (x6_11 ^ x10_7);
    const x6_13 = ((al_wrap((x6_12 << 7n)) | (x6_12 >> 25n)) & 4294967295n);
    const x3_6 = (al_wrap((x3_5 + x7_9)) & 4294967295n);
    const x15_10 = (x15_9 ^ x3_6);
    const x15_11 = ((al_wrap((x15_10 << 16n)) | (x15_10 >> 16n)) & 4294967295n);
    const x11_6 = (al_wrap((x11_5 + x15_11)) & 4294967295n);
    const x7_10 = (x7_9 ^ x11_6);
    const x7_11 = ((al_wrap((x7_10 << 12n)) | (x7_10 >> 20n)) & 4294967295n);
    const x3_7 = (al_wrap((x3_6 + x7_11)) & 4294967295n);
    const x15_12 = (x15_11 ^ x3_7);
    const x15_13 = ((al_wrap((x15_12 << 8n)) | (x15_12 >> 24n)) & 4294967295n);
    const x11_7 = (al_wrap((x11_6 + x15_13)) & 4294967295n);
    const x7_12 = (x7_11 ^ x11_7);
    const x7_13 = ((al_wrap((x7_12 << 7n)) | (x7_12 >> 25n)) & 4294967295n);
    const x0_8 = (al_wrap((x0_7 + x5_13)) & 4294967295n);
    const x15_14 = (x15_13 ^ x0_8);
    const x15_15 = ((al_wrap((x15_14 << 16n)) | (x15_14 >> 16n)) & 4294967295n);
    const x10_8 = (al_wrap((x10_7 + x15_15)) & 4294967295n);
    const x5_14 = (x5_13 ^ x10_8);
    const x5_15 = ((al_wrap((x5_14 << 12n)) | (x5_14 >> 20n)) & 4294967295n);
    const x0_9 = (al_wrap((x0_8 + x5_15)) & 4294967295n);
    const x15_16 = (x15_15 ^ x0_9);
    const x15_17 = ((al_wrap((x15_16 << 8n)) | (x15_16 >> 24n)) & 4294967295n);
    const x10_9 = (al_wrap((x10_8 + x15_17)) & 4294967295n);
    const x5_16 = (x5_15 ^ x10_9);
    const x5_17 = ((al_wrap((x5_16 << 7n)) | (x5_16 >> 25n)) & 4294967295n);
    const x1_8 = (al_wrap((x1_7 + x6_13)) & 4294967295n);
    const x12_14 = (x12_13 ^ x1_8);
    const x12_15 = ((al_wrap((x12_14 << 16n)) | (x12_14 >> 16n)) & 4294967295n);
    const x11_8 = (al_wrap((x11_7 + x12_15)) & 4294967295n);
    const x6_14 = (x6_13 ^ x11_8);
    const x6_15 = ((al_wrap((x6_14 << 12n)) | (x6_14 >> 20n)) & 4294967295n);
    const x1_9 = (al_wrap((x1_8 + x6_15)) & 4294967295n);
    const x12_16 = (x12_15 ^ x1_9);
    const x12_17 = ((al_wrap((x12_16 << 8n)) | (x12_16 >> 24n)) & 4294967295n);
    const x11_9 = (al_wrap((x11_8 + x12_17)) & 4294967295n);
    const x6_16 = (x6_15 ^ x11_9);
    const x6_17 = ((al_wrap((x6_16 << 7n)) | (x6_16 >> 25n)) & 4294967295n);
    const x2_8 = (al_wrap((x2_7 + x7_13)) & 4294967295n);
    const x13_14 = (x13_13 ^ x2_8);
    const x13_15 = ((al_wrap((x13_14 << 16n)) | (x13_14 >> 16n)) & 4294967295n);
    const x8_8 = (al_wrap((x8_7 + x13_15)) & 4294967295n);
    const x7_14 = (x7_13 ^ x8_8);
    const x7_15 = ((al_wrap((x7_14 << 12n)) | (x7_14 >> 20n)) & 4294967295n);
    const x2_9 = (al_wrap((x2_8 + x7_15)) & 4294967295n);
    const x13_16 = (x13_15 ^ x2_9);
    const x13_17 = ((al_wrap((x13_16 << 8n)) | (x13_16 >> 24n)) & 4294967295n);
    const x8_9 = (al_wrap((x8_8 + x13_17)) & 4294967295n);
    const x7_16 = (x7_15 ^ x8_9);
    const x7_17 = ((al_wrap((x7_16 << 7n)) | (x7_16 >> 25n)) & 4294967295n);
    const x3_8 = (al_wrap((x3_7 + x4_13)) & 4294967295n);
    const x14_14 = (x14_13 ^ x3_8);
    const x14_15 = ((al_wrap((x14_14 << 16n)) | (x14_14 >> 16n)) & 4294967295n);
    const x9_8 = (al_wrap((x9_7 + x14_15)) & 4294967295n);
    const x4_14 = (x4_13 ^ x9_8);
    const x4_15 = ((al_wrap((x4_14 << 12n)) | (x4_14 >> 20n)) & 4294967295n);
    const x3_9 = (al_wrap((x3_8 + x4_15)) & 4294967295n);
    const x14_16 = (x14_15 ^ x3_9);
    const x14_17 = ((al_wrap((x14_16 << 8n)) | (x14_16 >> 24n)) & 4294967295n);
    const x9_9 = (al_wrap((x9_8 + x14_17)) & 4294967295n);
    const x4_16 = (x4_15 ^ x9_9);
    const x4_17 = ((al_wrap((x4_16 << 7n)) | (x4_16 >> 25n)) & 4294967295n);
    const x0_10 = (al_wrap((x0_9 + x4_17)) & 4294967295n);
    const x12_18 = (x12_17 ^ x0_10);
    const x12_19 = ((al_wrap((x12_18 << 16n)) | (x12_18 >> 16n)) & 4294967295n);
    const x8_10 = (al_wrap((x8_9 + x12_19)) & 4294967295n);
    const x4_18 = (x4_17 ^ x8_10);
    const x4_19 = ((al_wrap((x4_18 << 12n)) | (x4_18 >> 20n)) & 4294967295n);
    const x0_11 = (al_wrap((x0_10 + x4_19)) & 4294967295n);
    const x12_20 = (x12_19 ^ x0_11);
    const x12_21 = ((al_wrap((x12_20 << 8n)) | (x12_20 >> 24n)) & 4294967295n);
    const x8_11 = (al_wrap((x8_10 + x12_21)) & 4294967295n);
    const x4_20 = (x4_19 ^ x8_11);
    const x4_21 = ((al_wrap((x4_20 << 7n)) | (x4_20 >> 25n)) & 4294967295n);
    const x1_10 = (al_wrap((x1_9 + x5_17)) & 4294967295n);
    const x13_18 = (x13_17 ^ x1_10);
    const x13_19 = ((al_wrap((x13_18 << 16n)) | (x13_18 >> 16n)) & 4294967295n);
    const x9_10 = (al_wrap((x9_9 + x13_19)) & 4294967295n);
    const x5_18 = (x5_17 ^ x9_10);
    const x5_19 = ((al_wrap((x5_18 << 12n)) | (x5_18 >> 20n)) & 4294967295n);
    const x1_11 = (al_wrap((x1_10 + x5_19)) & 4294967295n);
    const x13_20 = (x13_19 ^ x1_11);
    const x13_21 = ((al_wrap((x13_20 << 8n)) | (x13_20 >> 24n)) & 4294967295n);
    const x9_11 = (al_wrap((x9_10 + x13_21)) & 4294967295n);
    const x5_20 = (x5_19 ^ x9_11);
    const x5_21 = ((al_wrap((x5_20 << 7n)) | (x5_20 >> 25n)) & 4294967295n);
    const x2_10 = (al_wrap((x2_9 + x6_17)) & 4294967295n);
    const x14_18 = (x14_17 ^ x2_10);
    const x14_19 = ((al_wrap((x14_18 << 16n)) | (x14_18 >> 16n)) & 4294967295n);
    const x10_10 = (al_wrap((x10_9 + x14_19)) & 4294967295n);
    const x6_18 = (x6_17 ^ x10_10);
    const x6_19 = ((al_wrap((x6_18 << 12n)) | (x6_18 >> 20n)) & 4294967295n);
    const x2_11 = (al_wrap((x2_10 + x6_19)) & 4294967295n);
    const x14_20 = (x14_19 ^ x2_11);
    const x14_21 = ((al_wrap((x14_20 << 8n)) | (x14_20 >> 24n)) & 4294967295n);
    const x10_11 = (al_wrap((x10_10 + x14_21)) & 4294967295n);
    const x6_20 = (x6_19 ^ x10_11);
    const x6_21 = ((al_wrap((x6_20 << 7n)) | (x6_20 >> 25n)) & 4294967295n);
    const x3_10 = (al_wrap((x3_9 + x7_17)) & 4294967295n);
    const x15_18 = (x15_17 ^ x3_10);
    const x15_19 = ((al_wrap((x15_18 << 16n)) | (x15_18 >> 16n)) & 4294967295n);
    const x11_10 = (al_wrap((x11_9 + x15_19)) & 4294967295n);
    const x7_18 = (x7_17 ^ x11_10);
    const x7_19 = ((al_wrap((x7_18 << 12n)) | (x7_18 >> 20n)) & 4294967295n);
    const x3_11 = (al_wrap((x3_10 + x7_19)) & 4294967295n);
    const x15_20 = (x15_19 ^ x3_11);
    const x15_21 = ((al_wrap((x15_20 << 8n)) | (x15_20 >> 24n)) & 4294967295n);
    const x11_11 = (al_wrap((x11_10 + x15_21)) & 4294967295n);
    const x7_20 = (x7_19 ^ x11_11);
    const x7_21 = ((al_wrap((x7_20 << 7n)) | (x7_20 >> 25n)) & 4294967295n);
    const x0_12 = (al_wrap((x0_11 + x5_21)) & 4294967295n);
    const x15_22 = (x15_21 ^ x0_12);
    const x15_23 = ((al_wrap((x15_22 << 16n)) | (x15_22 >> 16n)) & 4294967295n);
    const x10_12 = (al_wrap((x10_11 + x15_23)) & 4294967295n);
    const x5_22 = (x5_21 ^ x10_12);
    const x5_23 = ((al_wrap((x5_22 << 12n)) | (x5_22 >> 20n)) & 4294967295n);
    const x0_13 = (al_wrap((x0_12 + x5_23)) & 4294967295n);
    const x15_24 = (x15_23 ^ x0_13);
    const x15_25 = ((al_wrap((x15_24 << 8n)) | (x15_24 >> 24n)) & 4294967295n);
    const x10_13 = (al_wrap((x10_12 + x15_25)) & 4294967295n);
    const x5_24 = (x5_23 ^ x10_13);
    const x5_25 = ((al_wrap((x5_24 << 7n)) | (x5_24 >> 25n)) & 4294967295n);
    const x1_12 = (al_wrap((x1_11 + x6_21)) & 4294967295n);
    const x12_22 = (x12_21 ^ x1_12);
    const x12_23 = ((al_wrap((x12_22 << 16n)) | (x12_22 >> 16n)) & 4294967295n);
    const x11_12 = (al_wrap((x11_11 + x12_23)) & 4294967295n);
    const x6_22 = (x6_21 ^ x11_12);
    const x6_23 = ((al_wrap((x6_22 << 12n)) | (x6_22 >> 20n)) & 4294967295n);
    const x1_13 = (al_wrap((x1_12 + x6_23)) & 4294967295n);
    const x12_24 = (x12_23 ^ x1_13);
    const x12_25 = ((al_wrap((x12_24 << 8n)) | (x12_24 >> 24n)) & 4294967295n);
    const x11_13 = (al_wrap((x11_12 + x12_25)) & 4294967295n);
    const x6_24 = (x6_23 ^ x11_13);
    const x6_25 = ((al_wrap((x6_24 << 7n)) | (x6_24 >> 25n)) & 4294967295n);
    const x2_12 = (al_wrap((x2_11 + x7_21)) & 4294967295n);
    const x13_22 = (x13_21 ^ x2_12);
    const x13_23 = ((al_wrap((x13_22 << 16n)) | (x13_22 >> 16n)) & 4294967295n);
    const x8_12 = (al_wrap((x8_11 + x13_23)) & 4294967295n);
    const x7_22 = (x7_21 ^ x8_12);
    const x7_23 = ((al_wrap((x7_22 << 12n)) | (x7_22 >> 20n)) & 4294967295n);
    const x2_13 = (al_wrap((x2_12 + x7_23)) & 4294967295n);
    const x13_24 = (x13_23 ^ x2_13);
    const x13_25 = ((al_wrap((x13_24 << 8n)) | (x13_24 >> 24n)) & 4294967295n);
    const x8_13 = (al_wrap((x8_12 + x13_25)) & 4294967295n);
    const x7_24 = (x7_23 ^ x8_13);
    const x7_25 = ((al_wrap((x7_24 << 7n)) | (x7_24 >> 25n)) & 4294967295n);
    const x3_12 = (al_wrap((x3_11 + x4_21)) & 4294967295n);
    const x14_22 = (x14_21 ^ x3_12);
    const x14_23 = ((al_wrap((x14_22 << 16n)) | (x14_22 >> 16n)) & 4294967295n);
    const x9_12 = (al_wrap((x9_11 + x14_23)) & 4294967295n);
    const x4_22 = (x4_21 ^ x9_12);
    const x4_23 = ((al_wrap((x4_22 << 12n)) | (x4_22 >> 20n)) & 4294967295n);
    const x3_13 = (al_wrap((x3_12 + x4_23)) & 4294967295n);
    const x14_24 = (x14_23 ^ x3_13);
    const x14_25 = ((al_wrap((x14_24 << 8n)) | (x14_24 >> 24n)) & 4294967295n);
    const x9_13 = (al_wrap((x9_12 + x14_25)) & 4294967295n);
    const x4_24 = (x4_23 ^ x9_13);
    const x4_25 = ((al_wrap((x4_24 << 7n)) | (x4_24 >> 25n)) & 4294967295n);
    const x0_14 = (al_wrap((x0_13 + x4_25)) & 4294967295n);
    const x12_26 = (x12_25 ^ x0_14);
    const x12_27 = ((al_wrap((x12_26 << 16n)) | (x12_26 >> 16n)) & 4294967295n);
    const x8_14 = (al_wrap((x8_13 + x12_27)) & 4294967295n);
    const x4_26 = (x4_25 ^ x8_14);
    const x4_27 = ((al_wrap((x4_26 << 12n)) | (x4_26 >> 20n)) & 4294967295n);
    const x0_15 = (al_wrap((x0_14 + x4_27)) & 4294967295n);
    const x12_28 = (x12_27 ^ x0_15);
    const x12_29 = ((al_wrap((x12_28 << 8n)) | (x12_28 >> 24n)) & 4294967295n);
    const x8_15 = (al_wrap((x8_14 + x12_29)) & 4294967295n);
    const x4_28 = (x4_27 ^ x8_15);
    const x4_29 = ((al_wrap((x4_28 << 7n)) | (x4_28 >> 25n)) & 4294967295n);
    const x1_14 = (al_wrap((x1_13 + x5_25)) & 4294967295n);
    const x13_26 = (x13_25 ^ x1_14);
    const x13_27 = ((al_wrap((x13_26 << 16n)) | (x13_26 >> 16n)) & 4294967295n);
    const x9_14 = (al_wrap((x9_13 + x13_27)) & 4294967295n);
    const x5_26 = (x5_25 ^ x9_14);
    const x5_27 = ((al_wrap((x5_26 << 12n)) | (x5_26 >> 20n)) & 4294967295n);
    const x1_15 = (al_wrap((x1_14 + x5_27)) & 4294967295n);
    const x13_28 = (x13_27 ^ x1_15);
    const x13_29 = ((al_wrap((x13_28 << 8n)) | (x13_28 >> 24n)) & 4294967295n);
    const x9_15 = (al_wrap((x9_14 + x13_29)) & 4294967295n);
    const x5_28 = (x5_27 ^ x9_15);
    const x5_29 = ((al_wrap((x5_28 << 7n)) | (x5_28 >> 25n)) & 4294967295n);
    const x2_14 = (al_wrap((x2_13 + x6_25)) & 4294967295n);
    const x14_26 = (x14_25 ^ x2_14);
    const x14_27 = ((al_wrap((x14_26 << 16n)) | (x14_26 >> 16n)) & 4294967295n);
    const x10_14 = (al_wrap((x10_13 + x14_27)) & 4294967295n);
    const x6_26 = (x6_25 ^ x10_14);
    const x6_27 = ((al_wrap((x6_26 << 12n)) | (x6_26 >> 20n)) & 4294967295n);
    const x2_15 = (al_wrap((x2_14 + x6_27)) & 4294967295n);
    const x14_28 = (x14_27 ^ x2_15);
    const x14_29 = ((al_wrap((x14_28 << 8n)) | (x14_28 >> 24n)) & 4294967295n);
    const x10_15 = (al_wrap((x10_14 + x14_29)) & 4294967295n);
    const x6_28 = (x6_27 ^ x10_15);
    const x6_29 = ((al_wrap((x6_28 << 7n)) | (x6_28 >> 25n)) & 4294967295n);
    const x3_14 = (al_wrap((x3_13 + x7_25)) & 4294967295n);
    const x15_26 = (x15_25 ^ x3_14);
    const x15_27 = ((al_wrap((x15_26 << 16n)) | (x15_26 >> 16n)) & 4294967295n);
    const x11_14 = (al_wrap((x11_13 + x15_27)) & 4294967295n);
    const x7_26 = (x7_25 ^ x11_14);
    const x7_27 = ((al_wrap((x7_26 << 12n)) | (x7_26 >> 20n)) & 4294967295n);
    const x3_15 = (al_wrap((x3_14 + x7_27)) & 4294967295n);
    const x15_28 = (x15_27 ^ x3_15);
    const x15_29 = ((al_wrap((x15_28 << 8n)) | (x15_28 >> 24n)) & 4294967295n);
    const x11_15 = (al_wrap((x11_14 + x15_29)) & 4294967295n);
    const x7_28 = (x7_27 ^ x11_15);
    const x7_29 = ((al_wrap((x7_28 << 7n)) | (x7_28 >> 25n)) & 4294967295n);
    const x0_16 = (al_wrap((x0_15 + x5_29)) & 4294967295n);
    const x15_30 = (x15_29 ^ x0_16);
    const x15_31 = ((al_wrap((x15_30 << 16n)) | (x15_30 >> 16n)) & 4294967295n);
    const x10_16 = (al_wrap((x10_15 + x15_31)) & 4294967295n);
    const x5_30 = (x5_29 ^ x10_16);
    const x5_31 = ((al_wrap((x5_30 << 12n)) | (x5_30 >> 20n)) & 4294967295n);
    const x0_17 = (al_wrap((x0_16 + x5_31)) & 4294967295n);
    const x15_32 = (x15_31 ^ x0_17);
    const x15_33 = ((al_wrap((x15_32 << 8n)) | (x15_32 >> 24n)) & 4294967295n);
    const x10_17 = (al_wrap((x10_16 + x15_33)) & 4294967295n);
    const x5_32 = (x5_31 ^ x10_17);
    const x5_33 = ((al_wrap((x5_32 << 7n)) | (x5_32 >> 25n)) & 4294967295n);
    const x1_16 = (al_wrap((x1_15 + x6_29)) & 4294967295n);
    const x12_30 = (x12_29 ^ x1_16);
    const x12_31 = ((al_wrap((x12_30 << 16n)) | (x12_30 >> 16n)) & 4294967295n);
    const x11_16 = (al_wrap((x11_15 + x12_31)) & 4294967295n);
    const x6_30 = (x6_29 ^ x11_16);
    const x6_31 = ((al_wrap((x6_30 << 12n)) | (x6_30 >> 20n)) & 4294967295n);
    const x1_17 = (al_wrap((x1_16 + x6_31)) & 4294967295n);
    const x12_32 = (x12_31 ^ x1_17);
    const x12_33 = ((al_wrap((x12_32 << 8n)) | (x12_32 >> 24n)) & 4294967295n);
    const x11_17 = (al_wrap((x11_16 + x12_33)) & 4294967295n);
    const x6_32 = (x6_31 ^ x11_17);
    const x6_33 = ((al_wrap((x6_32 << 7n)) | (x6_32 >> 25n)) & 4294967295n);
    const x2_16 = (al_wrap((x2_15 + x7_29)) & 4294967295n);
    const x13_30 = (x13_29 ^ x2_16);
    const x13_31 = ((al_wrap((x13_30 << 16n)) | (x13_30 >> 16n)) & 4294967295n);
    const x8_16 = (al_wrap((x8_15 + x13_31)) & 4294967295n);
    const x7_30 = (x7_29 ^ x8_16);
    const x7_31 = ((al_wrap((x7_30 << 12n)) | (x7_30 >> 20n)) & 4294967295n);
    const x2_17 = (al_wrap((x2_16 + x7_31)) & 4294967295n);
    const x13_32 = (x13_31 ^ x2_17);
    const x13_33 = ((al_wrap((x13_32 << 8n)) | (x13_32 >> 24n)) & 4294967295n);
    const x8_17 = (al_wrap((x8_16 + x13_33)) & 4294967295n);
    const x7_32 = (x7_31 ^ x8_17);
    const x7_33 = ((al_wrap((x7_32 << 7n)) | (x7_32 >> 25n)) & 4294967295n);
    const x3_16 = (al_wrap((x3_15 + x4_29)) & 4294967295n);
    const x14_30 = (x14_29 ^ x3_16);
    const x14_31 = ((al_wrap((x14_30 << 16n)) | (x14_30 >> 16n)) & 4294967295n);
    const x9_16 = (al_wrap((x9_15 + x14_31)) & 4294967295n);
    const x4_30 = (x4_29 ^ x9_16);
    const x4_31 = ((al_wrap((x4_30 << 12n)) | (x4_30 >> 20n)) & 4294967295n);
    const x3_17 = (al_wrap((x3_16 + x4_31)) & 4294967295n);
    const x14_32 = (x14_31 ^ x3_17);
    const x14_33 = ((al_wrap((x14_32 << 8n)) | (x14_32 >> 24n)) & 4294967295n);
    const x9_17 = (al_wrap((x9_16 + x14_33)) & 4294967295n);
    const x4_32 = (x4_31 ^ x9_17);
    const x4_33 = ((al_wrap((x4_32 << 7n)) | (x4_32 >> 25n)) & 4294967295n);
    const x0_18 = (al_wrap((x0_17 + x4_33)) & 4294967295n);
    const x12_34 = (x12_33 ^ x0_18);
    const x12_35 = ((al_wrap((x12_34 << 16n)) | (x12_34 >> 16n)) & 4294967295n);
    const x8_18 = (al_wrap((x8_17 + x12_35)) & 4294967295n);
    const x4_34 = (x4_33 ^ x8_18);
    const x4_35 = ((al_wrap((x4_34 << 12n)) | (x4_34 >> 20n)) & 4294967295n);
    const x0_19 = (al_wrap((x0_18 + x4_35)) & 4294967295n);
    const x12_36 = (x12_35 ^ x0_19);
    const x12_37 = ((al_wrap((x12_36 << 8n)) | (x12_36 >> 24n)) & 4294967295n);
    const x8_19 = (al_wrap((x8_18 + x12_37)) & 4294967295n);
    const x4_36 = (x4_35 ^ x8_19);
    const x4_37 = ((al_wrap((x4_36 << 7n)) | (x4_36 >> 25n)) & 4294967295n);
    const x1_18 = (al_wrap((x1_17 + x5_33)) & 4294967295n);
    const x13_34 = (x13_33 ^ x1_18);
    const x13_35 = ((al_wrap((x13_34 << 16n)) | (x13_34 >> 16n)) & 4294967295n);
    const x9_18 = (al_wrap((x9_17 + x13_35)) & 4294967295n);
    const x5_34 = (x5_33 ^ x9_18);
    const x5_35 = ((al_wrap((x5_34 << 12n)) | (x5_34 >> 20n)) & 4294967295n);
    const x1_19 = (al_wrap((x1_18 + x5_35)) & 4294967295n);
    const x13_36 = (x13_35 ^ x1_19);
    const x13_37 = ((al_wrap((x13_36 << 8n)) | (x13_36 >> 24n)) & 4294967295n);
    const x9_19 = (al_wrap((x9_18 + x13_37)) & 4294967295n);
    const x5_36 = (x5_35 ^ x9_19);
    const x5_37 = ((al_wrap((x5_36 << 7n)) | (x5_36 >> 25n)) & 4294967295n);
    const x2_18 = (al_wrap((x2_17 + x6_33)) & 4294967295n);
    const x14_34 = (x14_33 ^ x2_18);
    const x14_35 = ((al_wrap((x14_34 << 16n)) | (x14_34 >> 16n)) & 4294967295n);
    const x10_18 = (al_wrap((x10_17 + x14_35)) & 4294967295n);
    const x6_34 = (x6_33 ^ x10_18);
    const x6_35 = ((al_wrap((x6_34 << 12n)) | (x6_34 >> 20n)) & 4294967295n);
    const x2_19 = (al_wrap((x2_18 + x6_35)) & 4294967295n);
    const x14_36 = (x14_35 ^ x2_19);
    const x14_37 = ((al_wrap((x14_36 << 8n)) | (x14_36 >> 24n)) & 4294967295n);
    const x10_19 = (al_wrap((x10_18 + x14_37)) & 4294967295n);
    const x6_36 = (x6_35 ^ x10_19);
    const x6_37 = ((al_wrap((x6_36 << 7n)) | (x6_36 >> 25n)) & 4294967295n);
    const x3_18 = (al_wrap((x3_17 + x7_33)) & 4294967295n);
    const x15_34 = (x15_33 ^ x3_18);
    const x15_35 = ((al_wrap((x15_34 << 16n)) | (x15_34 >> 16n)) & 4294967295n);
    const x11_18 = (al_wrap((x11_17 + x15_35)) & 4294967295n);
    const x7_34 = (x7_33 ^ x11_18);
    const x7_35 = ((al_wrap((x7_34 << 12n)) | (x7_34 >> 20n)) & 4294967295n);
    const x3_19 = (al_wrap((x3_18 + x7_35)) & 4294967295n);
    const x15_36 = (x15_35 ^ x3_19);
    const x15_37 = ((al_wrap((x15_36 << 8n)) | (x15_36 >> 24n)) & 4294967295n);
    const x11_19 = (al_wrap((x11_18 + x15_37)) & 4294967295n);
    const x7_36 = (x7_35 ^ x11_19);
    const x7_37 = ((al_wrap((x7_36 << 7n)) | (x7_36 >> 25n)) & 4294967295n);
    const x0_20 = (al_wrap((x0_19 + x5_37)) & 4294967295n);
    const x15_38 = (x15_37 ^ x0_20);
    const x15_39 = ((al_wrap((x15_38 << 16n)) | (x15_38 >> 16n)) & 4294967295n);
    const x10_20 = (al_wrap((x10_19 + x15_39)) & 4294967295n);
    const x5_38 = (x5_37 ^ x10_20);
    const x5_39 = ((al_wrap((x5_38 << 12n)) | (x5_38 >> 20n)) & 4294967295n);
    const x0_21 = (al_wrap((x0_20 + x5_39)) & 4294967295n);
    const x15_40 = (x15_39 ^ x0_21);
    const x15_41 = ((al_wrap((x15_40 << 8n)) | (x15_40 >> 24n)) & 4294967295n);
    const x10_21 = (al_wrap((x10_20 + x15_41)) & 4294967295n);
    const x5_40 = (x5_39 ^ x10_21);
    const x5_41 = ((al_wrap((x5_40 << 7n)) | (x5_40 >> 25n)) & 4294967295n);
    const x1_20 = (al_wrap((x1_19 + x6_37)) & 4294967295n);
    const x12_38 = (x12_37 ^ x1_20);
    const x12_39 = ((al_wrap((x12_38 << 16n)) | (x12_38 >> 16n)) & 4294967295n);
    const x11_20 = (al_wrap((x11_19 + x12_39)) & 4294967295n);
    const x6_38 = (x6_37 ^ x11_20);
    const x6_39 = ((al_wrap((x6_38 << 12n)) | (x6_38 >> 20n)) & 4294967295n);
    const x1_21 = (al_wrap((x1_20 + x6_39)) & 4294967295n);
    const x12_40 = (x12_39 ^ x1_21);
    const x12_41 = ((al_wrap((x12_40 << 8n)) | (x12_40 >> 24n)) & 4294967295n);
    const x11_21 = (al_wrap((x11_20 + x12_41)) & 4294967295n);
    const x6_40 = (x6_39 ^ x11_21);
    const x6_41 = ((al_wrap((x6_40 << 7n)) | (x6_40 >> 25n)) & 4294967295n);
    const x2_20 = (al_wrap((x2_19 + x7_37)) & 4294967295n);
    const x13_38 = (x13_37 ^ x2_20);
    const x13_39 = ((al_wrap((x13_38 << 16n)) | (x13_38 >> 16n)) & 4294967295n);
    const x8_20 = (al_wrap((x8_19 + x13_39)) & 4294967295n);
    const x7_38 = (x7_37 ^ x8_20);
    const x7_39 = ((al_wrap((x7_38 << 12n)) | (x7_38 >> 20n)) & 4294967295n);
    const x2_21 = (al_wrap((x2_20 + x7_39)) & 4294967295n);
    const x13_40 = (x13_39 ^ x2_21);
    const x13_41 = ((al_wrap((x13_40 << 8n)) | (x13_40 >> 24n)) & 4294967295n);
    const x8_21 = (al_wrap((x8_20 + x13_41)) & 4294967295n);
    const x7_40 = (x7_39 ^ x8_21);
    const x7_41 = ((al_wrap((x7_40 << 7n)) | (x7_40 >> 25n)) & 4294967295n);
    const x3_20 = (al_wrap((x3_19 + x4_37)) & 4294967295n);
    const x14_38 = (x14_37 ^ x3_20);
    const x14_39 = ((al_wrap((x14_38 << 16n)) | (x14_38 >> 16n)) & 4294967295n);
    const x9_20 = (al_wrap((x9_19 + x14_39)) & 4294967295n);
    const x4_38 = (x4_37 ^ x9_20);
    const x4_39 = ((al_wrap((x4_38 << 12n)) | (x4_38 >> 20n)) & 4294967295n);
    const x3_21 = (al_wrap((x3_20 + x4_39)) & 4294967295n);
    const x14_40 = (x14_39 ^ x3_21);
    const x14_41 = ((al_wrap((x14_40 << 8n)) | (x14_40 >> 24n)) & 4294967295n);
    const x9_21 = (al_wrap((x9_20 + x14_41)) & 4294967295n);
    const x4_40 = (x4_39 ^ x9_21);
    const x4_41 = ((al_wrap((x4_40 << 7n)) | (x4_40 >> 25n)) & 4294967295n);
    const x0_22 = (al_wrap((x0_21 + x4_41)) & 4294967295n);
    const x12_42 = (x12_41 ^ x0_22);
    const x12_43 = ((al_wrap((x12_42 << 16n)) | (x12_42 >> 16n)) & 4294967295n);
    const x8_22 = (al_wrap((x8_21 + x12_43)) & 4294967295n);
    const x4_42 = (x4_41 ^ x8_22);
    const x4_43 = ((al_wrap((x4_42 << 12n)) | (x4_42 >> 20n)) & 4294967295n);
    const x0_23 = (al_wrap((x0_22 + x4_43)) & 4294967295n);
    const x12_44 = (x12_43 ^ x0_23);
    const x12_45 = ((al_wrap((x12_44 << 8n)) | (x12_44 >> 24n)) & 4294967295n);
    const x8_23 = (al_wrap((x8_22 + x12_45)) & 4294967295n);
    const x4_44 = (x4_43 ^ x8_23);
    const x4_45 = ((al_wrap((x4_44 << 7n)) | (x4_44 >> 25n)) & 4294967295n);
    const x1_22 = (al_wrap((x1_21 + x5_41)) & 4294967295n);
    const x13_42 = (x13_41 ^ x1_22);
    const x13_43 = ((al_wrap((x13_42 << 16n)) | (x13_42 >> 16n)) & 4294967295n);
    const x9_22 = (al_wrap((x9_21 + x13_43)) & 4294967295n);
    const x5_42 = (x5_41 ^ x9_22);
    const x5_43 = ((al_wrap((x5_42 << 12n)) | (x5_42 >> 20n)) & 4294967295n);
    const x1_23 = (al_wrap((x1_22 + x5_43)) & 4294967295n);
    const x13_44 = (x13_43 ^ x1_23);
    const x13_45 = ((al_wrap((x13_44 << 8n)) | (x13_44 >> 24n)) & 4294967295n);
    const x9_23 = (al_wrap((x9_22 + x13_45)) & 4294967295n);
    const x5_44 = (x5_43 ^ x9_23);
    const x5_45 = ((al_wrap((x5_44 << 7n)) | (x5_44 >> 25n)) & 4294967295n);
    const x2_22 = (al_wrap((x2_21 + x6_41)) & 4294967295n);
    const x14_42 = (x14_41 ^ x2_22);
    const x14_43 = ((al_wrap((x14_42 << 16n)) | (x14_42 >> 16n)) & 4294967295n);
    const x10_22 = (al_wrap((x10_21 + x14_43)) & 4294967295n);
    const x6_42 = (x6_41 ^ x10_22);
    const x6_43 = ((al_wrap((x6_42 << 12n)) | (x6_42 >> 20n)) & 4294967295n);
    const x2_23 = (al_wrap((x2_22 + x6_43)) & 4294967295n);
    const x14_44 = (x14_43 ^ x2_23);
    const x14_45 = ((al_wrap((x14_44 << 8n)) | (x14_44 >> 24n)) & 4294967295n);
    const x10_23 = (al_wrap((x10_22 + x14_45)) & 4294967295n);
    const x6_44 = (x6_43 ^ x10_23);
    const x6_45 = ((al_wrap((x6_44 << 7n)) | (x6_44 >> 25n)) & 4294967295n);
    const x3_22 = (al_wrap((x3_21 + x7_41)) & 4294967295n);
    const x15_42 = (x15_41 ^ x3_22);
    const x15_43 = ((al_wrap((x15_42 << 16n)) | (x15_42 >> 16n)) & 4294967295n);
    const x11_22 = (al_wrap((x11_21 + x15_43)) & 4294967295n);
    const x7_42 = (x7_41 ^ x11_22);
    const x7_43 = ((al_wrap((x7_42 << 12n)) | (x7_42 >> 20n)) & 4294967295n);
    const x3_23 = (al_wrap((x3_22 + x7_43)) & 4294967295n);
    const x15_44 = (x15_43 ^ x3_23);
    const x15_45 = ((al_wrap((x15_44 << 8n)) | (x15_44 >> 24n)) & 4294967295n);
    const x11_23 = (al_wrap((x11_22 + x15_45)) & 4294967295n);
    const x7_44 = (x7_43 ^ x11_23);
    const x7_45 = ((al_wrap((x7_44 << 7n)) | (x7_44 >> 25n)) & 4294967295n);
    const x0_24 = (al_wrap((x0_23 + x5_45)) & 4294967295n);
    const x15_46 = (x15_45 ^ x0_24);
    const x15_47 = ((al_wrap((x15_46 << 16n)) | (x15_46 >> 16n)) & 4294967295n);
    const x10_24 = (al_wrap((x10_23 + x15_47)) & 4294967295n);
    const x5_46 = (x5_45 ^ x10_24);
    const x5_47 = ((al_wrap((x5_46 << 12n)) | (x5_46 >> 20n)) & 4294967295n);
    const x0_25 = (al_wrap((x0_24 + x5_47)) & 4294967295n);
    const x15_48 = (x15_47 ^ x0_25);
    const x15_49 = ((al_wrap((x15_48 << 8n)) | (x15_48 >> 24n)) & 4294967295n);
    const x10_25 = (al_wrap((x10_24 + x15_49)) & 4294967295n);
    const x5_48 = (x5_47 ^ x10_25);
    const x5_49 = ((al_wrap((x5_48 << 7n)) | (x5_48 >> 25n)) & 4294967295n);
    const x1_24 = (al_wrap((x1_23 + x6_45)) & 4294967295n);
    const x12_46 = (x12_45 ^ x1_24);
    const x12_47 = ((al_wrap((x12_46 << 16n)) | (x12_46 >> 16n)) & 4294967295n);
    const x11_24 = (al_wrap((x11_23 + x12_47)) & 4294967295n);
    const x6_46 = (x6_45 ^ x11_24);
    const x6_47 = ((al_wrap((x6_46 << 12n)) | (x6_46 >> 20n)) & 4294967295n);
    const x1_25 = (al_wrap((x1_24 + x6_47)) & 4294967295n);
    const x12_48 = (x12_47 ^ x1_25);
    const x12_49 = ((al_wrap((x12_48 << 8n)) | (x12_48 >> 24n)) & 4294967295n);
    const x11_25 = (al_wrap((x11_24 + x12_49)) & 4294967295n);
    const x6_48 = (x6_47 ^ x11_25);
    const x6_49 = ((al_wrap((x6_48 << 7n)) | (x6_48 >> 25n)) & 4294967295n);
    const x2_24 = (al_wrap((x2_23 + x7_45)) & 4294967295n);
    const x13_46 = (x13_45 ^ x2_24);
    const x13_47 = ((al_wrap((x13_46 << 16n)) | (x13_46 >> 16n)) & 4294967295n);
    const x8_24 = (al_wrap((x8_23 + x13_47)) & 4294967295n);
    const x7_46 = (x7_45 ^ x8_24);
    const x7_47 = ((al_wrap((x7_46 << 12n)) | (x7_46 >> 20n)) & 4294967295n);
    const x2_25 = (al_wrap((x2_24 + x7_47)) & 4294967295n);
    const x13_48 = (x13_47 ^ x2_25);
    const x13_49 = ((al_wrap((x13_48 << 8n)) | (x13_48 >> 24n)) & 4294967295n);
    const x8_25 = (al_wrap((x8_24 + x13_49)) & 4294967295n);
    const x7_48 = (x7_47 ^ x8_25);
    const x7_49 = ((al_wrap((x7_48 << 7n)) | (x7_48 >> 25n)) & 4294967295n);
    const x3_24 = (al_wrap((x3_23 + x4_45)) & 4294967295n);
    const x14_46 = (x14_45 ^ x3_24);
    const x14_47 = ((al_wrap((x14_46 << 16n)) | (x14_46 >> 16n)) & 4294967295n);
    const x9_24 = (al_wrap((x9_23 + x14_47)) & 4294967295n);
    const x4_46 = (x4_45 ^ x9_24);
    const x4_47 = ((al_wrap((x4_46 << 12n)) | (x4_46 >> 20n)) & 4294967295n);
    const x3_25 = (al_wrap((x3_24 + x4_47)) & 4294967295n);
    const x14_48 = (x14_47 ^ x3_25);
    const x14_49 = ((al_wrap((x14_48 << 8n)) | (x14_48 >> 24n)) & 4294967295n);
    const x9_25 = (al_wrap((x9_24 + x14_49)) & 4294967295n);
    const x4_48 = (x4_47 ^ x9_25);
    const x4_49 = ((al_wrap((x4_48 << 7n)) | (x4_48 >> 25n)) & 4294967295n);
    const x0_26 = (al_wrap((x0_25 + x4_49)) & 4294967295n);
    const x12_50 = (x12_49 ^ x0_26);
    const x12_51 = ((al_wrap((x12_50 << 16n)) | (x12_50 >> 16n)) & 4294967295n);
    const x8_26 = (al_wrap((x8_25 + x12_51)) & 4294967295n);
    const x4_50 = (x4_49 ^ x8_26);
    const x4_51 = ((al_wrap((x4_50 << 12n)) | (x4_50 >> 20n)) & 4294967295n);
    const x0_27 = (al_wrap((x0_26 + x4_51)) & 4294967295n);
    const x12_52 = (x12_51 ^ x0_27);
    const x12_53 = ((al_wrap((x12_52 << 8n)) | (x12_52 >> 24n)) & 4294967295n);
    const x8_27 = (al_wrap((x8_26 + x12_53)) & 4294967295n);
    const x4_52 = (x4_51 ^ x8_27);
    const x4_53 = ((al_wrap((x4_52 << 7n)) | (x4_52 >> 25n)) & 4294967295n);
    const x1_26 = (al_wrap((x1_25 + x5_49)) & 4294967295n);
    const x13_50 = (x13_49 ^ x1_26);
    const x13_51 = ((al_wrap((x13_50 << 16n)) | (x13_50 >> 16n)) & 4294967295n);
    const x9_26 = (al_wrap((x9_25 + x13_51)) & 4294967295n);
    const x5_50 = (x5_49 ^ x9_26);
    const x5_51 = ((al_wrap((x5_50 << 12n)) | (x5_50 >> 20n)) & 4294967295n);
    const x1_27 = (al_wrap((x1_26 + x5_51)) & 4294967295n);
    const x13_52 = (x13_51 ^ x1_27);
    const x13_53 = ((al_wrap((x13_52 << 8n)) | (x13_52 >> 24n)) & 4294967295n);
    const x9_27 = (al_wrap((x9_26 + x13_53)) & 4294967295n);
    const x5_52 = (x5_51 ^ x9_27);
    const x5_53 = ((al_wrap((x5_52 << 7n)) | (x5_52 >> 25n)) & 4294967295n);
    const x2_26 = (al_wrap((x2_25 + x6_49)) & 4294967295n);
    const x14_50 = (x14_49 ^ x2_26);
    const x14_51 = ((al_wrap((x14_50 << 16n)) | (x14_50 >> 16n)) & 4294967295n);
    const x10_26 = (al_wrap((x10_25 + x14_51)) & 4294967295n);
    const x6_50 = (x6_49 ^ x10_26);
    const x6_51 = ((al_wrap((x6_50 << 12n)) | (x6_50 >> 20n)) & 4294967295n);
    const x2_27 = (al_wrap((x2_26 + x6_51)) & 4294967295n);
    const x14_52 = (x14_51 ^ x2_27);
    const x14_53 = ((al_wrap((x14_52 << 8n)) | (x14_52 >> 24n)) & 4294967295n);
    const x10_27 = (al_wrap((x10_26 + x14_53)) & 4294967295n);
    const x6_52 = (x6_51 ^ x10_27);
    const x6_53 = ((al_wrap((x6_52 << 7n)) | (x6_52 >> 25n)) & 4294967295n);
    const x3_26 = (al_wrap((x3_25 + x7_49)) & 4294967295n);
    const x15_50 = (x15_49 ^ x3_26);
    const x15_51 = ((al_wrap((x15_50 << 16n)) | (x15_50 >> 16n)) & 4294967295n);
    const x11_26 = (al_wrap((x11_25 + x15_51)) & 4294967295n);
    const x7_50 = (x7_49 ^ x11_26);
    const x7_51 = ((al_wrap((x7_50 << 12n)) | (x7_50 >> 20n)) & 4294967295n);
    const x3_27 = (al_wrap((x3_26 + x7_51)) & 4294967295n);
    const x15_52 = (x15_51 ^ x3_27);
    const x15_53 = ((al_wrap((x15_52 << 8n)) | (x15_52 >> 24n)) & 4294967295n);
    const x11_27 = (al_wrap((x11_26 + x15_53)) & 4294967295n);
    const x7_52 = (x7_51 ^ x11_27);
    const x7_53 = ((al_wrap((x7_52 << 7n)) | (x7_52 >> 25n)) & 4294967295n);
    const x0_28 = (al_wrap((x0_27 + x5_53)) & 4294967295n);
    const x15_54 = (x15_53 ^ x0_28);
    const x15_55 = ((al_wrap((x15_54 << 16n)) | (x15_54 >> 16n)) & 4294967295n);
    const x10_28 = (al_wrap((x10_27 + x15_55)) & 4294967295n);
    const x5_54 = (x5_53 ^ x10_28);
    const x5_55 = ((al_wrap((x5_54 << 12n)) | (x5_54 >> 20n)) & 4294967295n);
    const x0_29 = (al_wrap((x0_28 + x5_55)) & 4294967295n);
    const x15_56 = (x15_55 ^ x0_29);
    const x15_57 = ((al_wrap((x15_56 << 8n)) | (x15_56 >> 24n)) & 4294967295n);
    const x10_29 = (al_wrap((x10_28 + x15_57)) & 4294967295n);
    const x5_56 = (x5_55 ^ x10_29);
    const x5_57 = ((al_wrap((x5_56 << 7n)) | (x5_56 >> 25n)) & 4294967295n);
    const x1_28 = (al_wrap((x1_27 + x6_53)) & 4294967295n);
    const x12_54 = (x12_53 ^ x1_28);
    const x12_55 = ((al_wrap((x12_54 << 16n)) | (x12_54 >> 16n)) & 4294967295n);
    const x11_28 = (al_wrap((x11_27 + x12_55)) & 4294967295n);
    const x6_54 = (x6_53 ^ x11_28);
    const x6_55 = ((al_wrap((x6_54 << 12n)) | (x6_54 >> 20n)) & 4294967295n);
    const x1_29 = (al_wrap((x1_28 + x6_55)) & 4294967295n);
    const x12_56 = (x12_55 ^ x1_29);
    const x12_57 = ((al_wrap((x12_56 << 8n)) | (x12_56 >> 24n)) & 4294967295n);
    const x11_29 = (al_wrap((x11_28 + x12_57)) & 4294967295n);
    const x6_56 = (x6_55 ^ x11_29);
    const x6_57 = ((al_wrap((x6_56 << 7n)) | (x6_56 >> 25n)) & 4294967295n);
    const x2_28 = (al_wrap((x2_27 + x7_53)) & 4294967295n);
    const x13_54 = (x13_53 ^ x2_28);
    const x13_55 = ((al_wrap((x13_54 << 16n)) | (x13_54 >> 16n)) & 4294967295n);
    const x8_28 = (al_wrap((x8_27 + x13_55)) & 4294967295n);
    const x7_54 = (x7_53 ^ x8_28);
    const x7_55 = ((al_wrap((x7_54 << 12n)) | (x7_54 >> 20n)) & 4294967295n);
    const x2_29 = (al_wrap((x2_28 + x7_55)) & 4294967295n);
    const x13_56 = (x13_55 ^ x2_29);
    const x13_57 = ((al_wrap((x13_56 << 8n)) | (x13_56 >> 24n)) & 4294967295n);
    const x8_29 = (al_wrap((x8_28 + x13_57)) & 4294967295n);
    const x7_56 = (x7_55 ^ x8_29);
    const x7_57 = ((al_wrap((x7_56 << 7n)) | (x7_56 >> 25n)) & 4294967295n);
    const x3_28 = (al_wrap((x3_27 + x4_53)) & 4294967295n);
    const x14_54 = (x14_53 ^ x3_28);
    const x14_55 = ((al_wrap((x14_54 << 16n)) | (x14_54 >> 16n)) & 4294967295n);
    const x9_28 = (al_wrap((x9_27 + x14_55)) & 4294967295n);
    const x4_54 = (x4_53 ^ x9_28);
    const x4_55 = ((al_wrap((x4_54 << 12n)) | (x4_54 >> 20n)) & 4294967295n);
    const x3_29 = (al_wrap((x3_28 + x4_55)) & 4294967295n);
    const x14_56 = (x14_55 ^ x3_29);
    const x14_57 = ((al_wrap((x14_56 << 8n)) | (x14_56 >> 24n)) & 4294967295n);
    const x9_29 = (al_wrap((x9_28 + x14_57)) & 4294967295n);
    const x4_56 = (x4_55 ^ x9_29);
    const x4_57 = ((al_wrap((x4_56 << 7n)) | (x4_56 >> 25n)) & 4294967295n);
    const x0_30 = (al_wrap((x0_29 + x4_57)) & 4294967295n);
    const x12_58 = (x12_57 ^ x0_30);
    const x12_59 = ((al_wrap((x12_58 << 16n)) | (x12_58 >> 16n)) & 4294967295n);
    const x8_30 = (al_wrap((x8_29 + x12_59)) & 4294967295n);
    const x4_58 = (x4_57 ^ x8_30);
    const x4_59 = ((al_wrap((x4_58 << 12n)) | (x4_58 >> 20n)) & 4294967295n);
    const x0_31 = (al_wrap((x0_30 + x4_59)) & 4294967295n);
    const x12_60 = (x12_59 ^ x0_31);
    const x12_61 = ((al_wrap((x12_60 << 8n)) | (x12_60 >> 24n)) & 4294967295n);
    const x8_31 = (al_wrap((x8_30 + x12_61)) & 4294967295n);
    const x4_60 = (x4_59 ^ x8_31);
    const x4_61 = ((al_wrap((x4_60 << 7n)) | (x4_60 >> 25n)) & 4294967295n);
    const x1_30 = (al_wrap((x1_29 + x5_57)) & 4294967295n);
    const x13_58 = (x13_57 ^ x1_30);
    const x13_59 = ((al_wrap((x13_58 << 16n)) | (x13_58 >> 16n)) & 4294967295n);
    const x9_30 = (al_wrap((x9_29 + x13_59)) & 4294967295n);
    const x5_58 = (x5_57 ^ x9_30);
    const x5_59 = ((al_wrap((x5_58 << 12n)) | (x5_58 >> 20n)) & 4294967295n);
    const x1_31 = (al_wrap((x1_30 + x5_59)) & 4294967295n);
    const x13_60 = (x13_59 ^ x1_31);
    const x13_61 = ((al_wrap((x13_60 << 8n)) | (x13_60 >> 24n)) & 4294967295n);
    const x9_31 = (al_wrap((x9_30 + x13_61)) & 4294967295n);
    const x5_60 = (x5_59 ^ x9_31);
    const x5_61 = ((al_wrap((x5_60 << 7n)) | (x5_60 >> 25n)) & 4294967295n);
    const x2_30 = (al_wrap((x2_29 + x6_57)) & 4294967295n);
    const x14_58 = (x14_57 ^ x2_30);
    const x14_59 = ((al_wrap((x14_58 << 16n)) | (x14_58 >> 16n)) & 4294967295n);
    const x10_30 = (al_wrap((x10_29 + x14_59)) & 4294967295n);
    const x6_58 = (x6_57 ^ x10_30);
    const x6_59 = ((al_wrap((x6_58 << 12n)) | (x6_58 >> 20n)) & 4294967295n);
    const x2_31 = (al_wrap((x2_30 + x6_59)) & 4294967295n);
    const x14_60 = (x14_59 ^ x2_31);
    const x14_61 = ((al_wrap((x14_60 << 8n)) | (x14_60 >> 24n)) & 4294967295n);
    const x10_31 = (al_wrap((x10_30 + x14_61)) & 4294967295n);
    const x6_60 = (x6_59 ^ x10_31);
    const x6_61 = ((al_wrap((x6_60 << 7n)) | (x6_60 >> 25n)) & 4294967295n);
    const x3_30 = (al_wrap((x3_29 + x7_57)) & 4294967295n);
    const x15_58 = (x15_57 ^ x3_30);
    const x15_59 = ((al_wrap((x15_58 << 16n)) | (x15_58 >> 16n)) & 4294967295n);
    const x11_30 = (al_wrap((x11_29 + x15_59)) & 4294967295n);
    const x7_58 = (x7_57 ^ x11_30);
    const x7_59 = ((al_wrap((x7_58 << 12n)) | (x7_58 >> 20n)) & 4294967295n);
    const x3_31 = (al_wrap((x3_30 + x7_59)) & 4294967295n);
    const x15_60 = (x15_59 ^ x3_31);
    const x15_61 = ((al_wrap((x15_60 << 8n)) | (x15_60 >> 24n)) & 4294967295n);
    const x11_31 = (al_wrap((x11_30 + x15_61)) & 4294967295n);
    const x7_60 = (x7_59 ^ x11_31);
    const x7_61 = ((al_wrap((x7_60 << 7n)) | (x7_60 >> 25n)) & 4294967295n);
    const x0_32 = (al_wrap((x0_31 + x5_61)) & 4294967295n);
    const x15_62 = (x15_61 ^ x0_32);
    const x15_63 = ((al_wrap((x15_62 << 16n)) | (x15_62 >> 16n)) & 4294967295n);
    const x10_32 = (al_wrap((x10_31 + x15_63)) & 4294967295n);
    const x5_62 = (x5_61 ^ x10_32);
    const x5_63 = ((al_wrap((x5_62 << 12n)) | (x5_62 >> 20n)) & 4294967295n);
    const x0_33 = (al_wrap((x0_32 + x5_63)) & 4294967295n);
    const x15_64 = (x15_63 ^ x0_33);
    const x15_65 = ((al_wrap((x15_64 << 8n)) | (x15_64 >> 24n)) & 4294967295n);
    const x10_33 = (al_wrap((x10_32 + x15_65)) & 4294967295n);
    const x5_64 = (x5_63 ^ x10_33);
    const x5_65 = ((al_wrap((x5_64 << 7n)) | (x5_64 >> 25n)) & 4294967295n);
    const x1_32 = (al_wrap((x1_31 + x6_61)) & 4294967295n);
    const x12_62 = (x12_61 ^ x1_32);
    const x12_63 = ((al_wrap((x12_62 << 16n)) | (x12_62 >> 16n)) & 4294967295n);
    const x11_32 = (al_wrap((x11_31 + x12_63)) & 4294967295n);
    const x6_62 = (x6_61 ^ x11_32);
    const x6_63 = ((al_wrap((x6_62 << 12n)) | (x6_62 >> 20n)) & 4294967295n);
    const x1_33 = (al_wrap((x1_32 + x6_63)) & 4294967295n);
    const x12_64 = (x12_63 ^ x1_33);
    const x12_65 = ((al_wrap((x12_64 << 8n)) | (x12_64 >> 24n)) & 4294967295n);
    const x11_33 = (al_wrap((x11_32 + x12_65)) & 4294967295n);
    const x6_64 = (x6_63 ^ x11_33);
    const x6_65 = ((al_wrap((x6_64 << 7n)) | (x6_64 >> 25n)) & 4294967295n);
    const x2_32 = (al_wrap((x2_31 + x7_61)) & 4294967295n);
    const x13_62 = (x13_61 ^ x2_32);
    const x13_63 = ((al_wrap((x13_62 << 16n)) | (x13_62 >> 16n)) & 4294967295n);
    const x8_32 = (al_wrap((x8_31 + x13_63)) & 4294967295n);
    const x7_62 = (x7_61 ^ x8_32);
    const x7_63 = ((al_wrap((x7_62 << 12n)) | (x7_62 >> 20n)) & 4294967295n);
    const x2_33 = (al_wrap((x2_32 + x7_63)) & 4294967295n);
    const x13_64 = (x13_63 ^ x2_33);
    const x13_65 = ((al_wrap((x13_64 << 8n)) | (x13_64 >> 24n)) & 4294967295n);
    const x8_33 = (al_wrap((x8_32 + x13_65)) & 4294967295n);
    const x7_64 = (x7_63 ^ x8_33);
    const x7_65 = ((al_wrap((x7_64 << 7n)) | (x7_64 >> 25n)) & 4294967295n);
    const x3_32 = (al_wrap((x3_31 + x4_61)) & 4294967295n);
    const x14_62 = (x14_61 ^ x3_32);
    const x14_63 = ((al_wrap((x14_62 << 16n)) | (x14_62 >> 16n)) & 4294967295n);
    const x9_32 = (al_wrap((x9_31 + x14_63)) & 4294967295n);
    const x4_62 = (x4_61 ^ x9_32);
    const x4_63 = ((al_wrap((x4_62 << 12n)) | (x4_62 >> 20n)) & 4294967295n);
    const x3_33 = (al_wrap((x3_32 + x4_63)) & 4294967295n);
    const x14_64 = (x14_63 ^ x3_33);
    const x14_65 = ((al_wrap((x14_64 << 8n)) | (x14_64 >> 24n)) & 4294967295n);
    const x9_33 = (al_wrap((x9_32 + x14_65)) & 4294967295n);
    const x4_64 = (x4_63 ^ x9_33);
    const x4_65 = ((al_wrap((x4_64 << 7n)) | (x4_64 >> 25n)) & 4294967295n);
    const x0_34 = (al_wrap((x0_33 + x4_65)) & 4294967295n);
    const x12_66 = (x12_65 ^ x0_34);
    const x12_67 = ((al_wrap((x12_66 << 16n)) | (x12_66 >> 16n)) & 4294967295n);
    const x8_34 = (al_wrap((x8_33 + x12_67)) & 4294967295n);
    const x4_66 = (x4_65 ^ x8_34);
    const x4_67 = ((al_wrap((x4_66 << 12n)) | (x4_66 >> 20n)) & 4294967295n);
    const x0_35 = (al_wrap((x0_34 + x4_67)) & 4294967295n);
    const x12_68 = (x12_67 ^ x0_35);
    const x12_69 = ((al_wrap((x12_68 << 8n)) | (x12_68 >> 24n)) & 4294967295n);
    const x8_35 = (al_wrap((x8_34 + x12_69)) & 4294967295n);
    const x4_68 = (x4_67 ^ x8_35);
    const x4_69 = ((al_wrap((x4_68 << 7n)) | (x4_68 >> 25n)) & 4294967295n);
    const x1_34 = (al_wrap((x1_33 + x5_65)) & 4294967295n);
    const x13_66 = (x13_65 ^ x1_34);
    const x13_67 = ((al_wrap((x13_66 << 16n)) | (x13_66 >> 16n)) & 4294967295n);
    const x9_34 = (al_wrap((x9_33 + x13_67)) & 4294967295n);
    const x5_66 = (x5_65 ^ x9_34);
    const x5_67 = ((al_wrap((x5_66 << 12n)) | (x5_66 >> 20n)) & 4294967295n);
    const x1_35 = (al_wrap((x1_34 + x5_67)) & 4294967295n);
    const x13_68 = (x13_67 ^ x1_35);
    const x13_69 = ((al_wrap((x13_68 << 8n)) | (x13_68 >> 24n)) & 4294967295n);
    const x9_35 = (al_wrap((x9_34 + x13_69)) & 4294967295n);
    const x5_68 = (x5_67 ^ x9_35);
    const x5_69 = ((al_wrap((x5_68 << 7n)) | (x5_68 >> 25n)) & 4294967295n);
    const x2_34 = (al_wrap((x2_33 + x6_65)) & 4294967295n);
    const x14_66 = (x14_65 ^ x2_34);
    const x14_67 = ((al_wrap((x14_66 << 16n)) | (x14_66 >> 16n)) & 4294967295n);
    const x10_34 = (al_wrap((x10_33 + x14_67)) & 4294967295n);
    const x6_66 = (x6_65 ^ x10_34);
    const x6_67 = ((al_wrap((x6_66 << 12n)) | (x6_66 >> 20n)) & 4294967295n);
    const x2_35 = (al_wrap((x2_34 + x6_67)) & 4294967295n);
    const x14_68 = (x14_67 ^ x2_35);
    const x14_69 = ((al_wrap((x14_68 << 8n)) | (x14_68 >> 24n)) & 4294967295n);
    const x10_35 = (al_wrap((x10_34 + x14_69)) & 4294967295n);
    const x6_68 = (x6_67 ^ x10_35);
    const x6_69 = ((al_wrap((x6_68 << 7n)) | (x6_68 >> 25n)) & 4294967295n);
    const x3_34 = (al_wrap((x3_33 + x7_65)) & 4294967295n);
    const x15_66 = (x15_65 ^ x3_34);
    const x15_67 = ((al_wrap((x15_66 << 16n)) | (x15_66 >> 16n)) & 4294967295n);
    const x11_34 = (al_wrap((x11_33 + x15_67)) & 4294967295n);
    const x7_66 = (x7_65 ^ x11_34);
    const x7_67 = ((al_wrap((x7_66 << 12n)) | (x7_66 >> 20n)) & 4294967295n);
    const x3_35 = (al_wrap((x3_34 + x7_67)) & 4294967295n);
    const x15_68 = (x15_67 ^ x3_35);
    const x15_69 = ((al_wrap((x15_68 << 8n)) | (x15_68 >> 24n)) & 4294967295n);
    const x11_35 = (al_wrap((x11_34 + x15_69)) & 4294967295n);
    const x7_68 = (x7_67 ^ x11_35);
    const x7_69 = ((al_wrap((x7_68 << 7n)) | (x7_68 >> 25n)) & 4294967295n);
    const x0_36 = (al_wrap((x0_35 + x5_69)) & 4294967295n);
    const x15_70 = (x15_69 ^ x0_36);
    const x15_71 = ((al_wrap((x15_70 << 16n)) | (x15_70 >> 16n)) & 4294967295n);
    const x10_36 = (al_wrap((x10_35 + x15_71)) & 4294967295n);
    const x5_70 = (x5_69 ^ x10_36);
    const x5_71 = ((al_wrap((x5_70 << 12n)) | (x5_70 >> 20n)) & 4294967295n);
    const x0_37 = (al_wrap((x0_36 + x5_71)) & 4294967295n);
    const x15_72 = (x15_71 ^ x0_37);
    const x15_73 = ((al_wrap((x15_72 << 8n)) | (x15_72 >> 24n)) & 4294967295n);
    const x10_37 = (al_wrap((x10_36 + x15_73)) & 4294967295n);
    const x5_72 = (x5_71 ^ x10_37);
    const x5_73 = ((al_wrap((x5_72 << 7n)) | (x5_72 >> 25n)) & 4294967295n);
    const x1_36 = (al_wrap((x1_35 + x6_69)) & 4294967295n);
    const x12_70 = (x12_69 ^ x1_36);
    const x12_71 = ((al_wrap((x12_70 << 16n)) | (x12_70 >> 16n)) & 4294967295n);
    const x11_36 = (al_wrap((x11_35 + x12_71)) & 4294967295n);
    const x6_70 = (x6_69 ^ x11_36);
    const x6_71 = ((al_wrap((x6_70 << 12n)) | (x6_70 >> 20n)) & 4294967295n);
    const x1_37 = (al_wrap((x1_36 + x6_71)) & 4294967295n);
    const x12_72 = (x12_71 ^ x1_37);
    const x12_73 = ((al_wrap((x12_72 << 8n)) | (x12_72 >> 24n)) & 4294967295n);
    const x11_37 = (al_wrap((x11_36 + x12_73)) & 4294967295n);
    const x6_72 = (x6_71 ^ x11_37);
    const x6_73 = ((al_wrap((x6_72 << 7n)) | (x6_72 >> 25n)) & 4294967295n);
    const x2_36 = (al_wrap((x2_35 + x7_69)) & 4294967295n);
    const x13_70 = (x13_69 ^ x2_36);
    const x13_71 = ((al_wrap((x13_70 << 16n)) | (x13_70 >> 16n)) & 4294967295n);
    const x8_36 = (al_wrap((x8_35 + x13_71)) & 4294967295n);
    const x7_70 = (x7_69 ^ x8_36);
    const x7_71 = ((al_wrap((x7_70 << 12n)) | (x7_70 >> 20n)) & 4294967295n);
    const x2_37 = (al_wrap((x2_36 + x7_71)) & 4294967295n);
    const x13_72 = (x13_71 ^ x2_37);
    const x13_73 = ((al_wrap((x13_72 << 8n)) | (x13_72 >> 24n)) & 4294967295n);
    const x8_37 = (al_wrap((x8_36 + x13_73)) & 4294967295n);
    const x7_72 = (x7_71 ^ x8_37);
    const x7_73 = ((al_wrap((x7_72 << 7n)) | (x7_72 >> 25n)) & 4294967295n);
    const x3_36 = (al_wrap((x3_35 + x4_69)) & 4294967295n);
    const x14_70 = (x14_69 ^ x3_36);
    const x14_71 = ((al_wrap((x14_70 << 16n)) | (x14_70 >> 16n)) & 4294967295n);
    const x9_36 = (al_wrap((x9_35 + x14_71)) & 4294967295n);
    const x4_70 = (x4_69 ^ x9_36);
    const x4_71 = ((al_wrap((x4_70 << 12n)) | (x4_70 >> 20n)) & 4294967295n);
    const x3_37 = (al_wrap((x3_36 + x4_71)) & 4294967295n);
    const x14_72 = (x14_71 ^ x3_37);
    const x14_73 = ((al_wrap((x14_72 << 8n)) | (x14_72 >> 24n)) & 4294967295n);
    const x9_37 = (al_wrap((x9_36 + x14_73)) & 4294967295n);
    const x4_72 = (x4_71 ^ x9_37);
    const x4_73 = ((al_wrap((x4_72 << 7n)) | (x4_72 >> 25n)) & 4294967295n);
    const x0_38 = (al_wrap((x0_37 + x4_73)) & 4294967295n);
    const x12_74 = (x12_73 ^ x0_38);
    const x12_75 = ((al_wrap((x12_74 << 16n)) | (x12_74 >> 16n)) & 4294967295n);
    const x8_38 = (al_wrap((x8_37 + x12_75)) & 4294967295n);
    const x4_74 = (x4_73 ^ x8_38);
    const x4_75 = ((al_wrap((x4_74 << 12n)) | (x4_74 >> 20n)) & 4294967295n);
    const x0_39 = (al_wrap((x0_38 + x4_75)) & 4294967295n);
    const x12_76 = (x12_75 ^ x0_39);
    const x12_77 = ((al_wrap((x12_76 << 8n)) | (x12_76 >> 24n)) & 4294967295n);
    const x8_39 = (al_wrap((x8_38 + x12_77)) & 4294967295n);
    const x4_76 = (x4_75 ^ x8_39);
    const x4_77 = ((al_wrap((x4_76 << 7n)) | (x4_76 >> 25n)) & 4294967295n);
    const x1_38 = (al_wrap((x1_37 + x5_73)) & 4294967295n);
    const x13_74 = (x13_73 ^ x1_38);
    const x13_75 = ((al_wrap((x13_74 << 16n)) | (x13_74 >> 16n)) & 4294967295n);
    const x9_38 = (al_wrap((x9_37 + x13_75)) & 4294967295n);
    const x5_74 = (x5_73 ^ x9_38);
    const x5_75 = ((al_wrap((x5_74 << 12n)) | (x5_74 >> 20n)) & 4294967295n);
    const x1_39 = (al_wrap((x1_38 + x5_75)) & 4294967295n);
    const x13_76 = (x13_75 ^ x1_39);
    const x13_77 = ((al_wrap((x13_76 << 8n)) | (x13_76 >> 24n)) & 4294967295n);
    const x9_39 = (al_wrap((x9_38 + x13_77)) & 4294967295n);
    const x5_76 = (x5_75 ^ x9_39);
    const x5_77 = ((al_wrap((x5_76 << 7n)) | (x5_76 >> 25n)) & 4294967295n);
    const x2_38 = (al_wrap((x2_37 + x6_73)) & 4294967295n);
    const x14_74 = (x14_73 ^ x2_38);
    const x14_75 = ((al_wrap((x14_74 << 16n)) | (x14_74 >> 16n)) & 4294967295n);
    const x10_38 = (al_wrap((x10_37 + x14_75)) & 4294967295n);
    const x6_74 = (x6_73 ^ x10_38);
    const x6_75 = ((al_wrap((x6_74 << 12n)) | (x6_74 >> 20n)) & 4294967295n);
    const x2_39 = (al_wrap((x2_38 + x6_75)) & 4294967295n);
    const x14_76 = (x14_75 ^ x2_39);
    const x14_77 = ((al_wrap((x14_76 << 8n)) | (x14_76 >> 24n)) & 4294967295n);
    const x10_39 = (al_wrap((x10_38 + x14_77)) & 4294967295n);
    const x6_76 = (x6_75 ^ x10_39);
    const x6_77 = ((al_wrap((x6_76 << 7n)) | (x6_76 >> 25n)) & 4294967295n);
    const x3_38 = (al_wrap((x3_37 + x7_73)) & 4294967295n);
    const x15_74 = (x15_73 ^ x3_38);
    const x15_75 = ((al_wrap((x15_74 << 16n)) | (x15_74 >> 16n)) & 4294967295n);
    const x11_38 = (al_wrap((x11_37 + x15_75)) & 4294967295n);
    const x7_74 = (x7_73 ^ x11_38);
    const x7_75 = ((al_wrap((x7_74 << 12n)) | (x7_74 >> 20n)) & 4294967295n);
    const x3_39 = (al_wrap((x3_38 + x7_75)) & 4294967295n);
    const x15_76 = (x15_75 ^ x3_39);
    const x15_77 = ((al_wrap((x15_76 << 8n)) | (x15_76 >> 24n)) & 4294967295n);
    const x11_39 = (al_wrap((x11_38 + x15_77)) & 4294967295n);
    const x7_76 = (x7_75 ^ x11_39);
    const x7_77 = ((al_wrap((x7_76 << 7n)) | (x7_76 >> 25n)) & 4294967295n);
    const x0_40 = (al_wrap((x0_39 + x5_77)) & 4294967295n);
    const x15_78 = (x15_77 ^ x0_40);
    const x15_79 = ((al_wrap((x15_78 << 16n)) | (x15_78 >> 16n)) & 4294967295n);
    const x10_40 = (al_wrap((x10_39 + x15_79)) & 4294967295n);
    const x5_78 = (x5_77 ^ x10_40);
    const x5_79 = ((al_wrap((x5_78 << 12n)) | (x5_78 >> 20n)) & 4294967295n);
    const x0_41 = (al_wrap((x0_40 + x5_79)) & 4294967295n);
    const x15_80 = (x15_79 ^ x0_41);
    const x15_81 = ((al_wrap((x15_80 << 8n)) | (x15_80 >> 24n)) & 4294967295n);
    const x10_41 = (al_wrap((x10_40 + x15_81)) & 4294967295n);
    const x5_80 = (x5_79 ^ x10_41);
    const x5_81 = ((al_wrap((x5_80 << 7n)) | (x5_80 >> 25n)) & 4294967295n);
    const x1_40 = (al_wrap((x1_39 + x6_77)) & 4294967295n);
    const x12_78 = (x12_77 ^ x1_40);
    const x12_79 = ((al_wrap((x12_78 << 16n)) | (x12_78 >> 16n)) & 4294967295n);
    const x11_40 = (al_wrap((x11_39 + x12_79)) & 4294967295n);
    const x6_78 = (x6_77 ^ x11_40);
    const x6_79 = ((al_wrap((x6_78 << 12n)) | (x6_78 >> 20n)) & 4294967295n);
    const x1_41 = (al_wrap((x1_40 + x6_79)) & 4294967295n);
    const x12_80 = (x12_79 ^ x1_41);
    const x12_81 = ((al_wrap((x12_80 << 8n)) | (x12_80 >> 24n)) & 4294967295n);
    const x11_41 = (al_wrap((x11_40 + x12_81)) & 4294967295n);
    const x6_80 = (x6_79 ^ x11_41);
    const x6_81 = ((al_wrap((x6_80 << 7n)) | (x6_80 >> 25n)) & 4294967295n);
    const x2_40 = (al_wrap((x2_39 + x7_77)) & 4294967295n);
    const x13_78 = (x13_77 ^ x2_40);
    const x13_79 = ((al_wrap((x13_78 << 16n)) | (x13_78 >> 16n)) & 4294967295n);
    const x8_40 = (al_wrap((x8_39 + x13_79)) & 4294967295n);
    const x7_78 = (x7_77 ^ x8_40);
    const x7_79 = ((al_wrap((x7_78 << 12n)) | (x7_78 >> 20n)) & 4294967295n);
    const x2_41 = (al_wrap((x2_40 + x7_79)) & 4294967295n);
    const x13_80 = (x13_79 ^ x2_41);
    const x13_81 = ((al_wrap((x13_80 << 8n)) | (x13_80 >> 24n)) & 4294967295n);
    const x8_41 = (al_wrap((x8_40 + x13_81)) & 4294967295n);
    const x7_80 = (x7_79 ^ x8_41);
    const x7_81 = ((al_wrap((x7_80 << 7n)) | (x7_80 >> 25n)) & 4294967295n);
    const x3_40 = (al_wrap((x3_39 + x4_77)) & 4294967295n);
    const x14_78 = (x14_77 ^ x3_40);
    const x14_79 = ((al_wrap((x14_78 << 16n)) | (x14_78 >> 16n)) & 4294967295n);
    const x9_40 = (al_wrap((x9_39 + x14_79)) & 4294967295n);
    const x4_78 = (x4_77 ^ x9_40);
    const x4_79 = ((al_wrap((x4_78 << 12n)) | (x4_78 >> 20n)) & 4294967295n);
    const x3_41 = (al_wrap((x3_40 + x4_79)) & 4294967295n);
    const x14_80 = (x14_79 ^ x3_41);
    const x14_81 = ((al_wrap((x14_80 << 8n)) | (x14_80 >> 24n)) & 4294967295n);
    const x9_41 = (al_wrap((x9_40 + x14_81)) & 4294967295n);
    const x4_80 = (x4_79 ^ x9_41);
    const x4_81 = ((al_wrap((x4_80 << 7n)) | (x4_80 >> 25n)) & 4294967295n);
    return (bytesU32((al_wrap((x0_41 + 1634760805n)) ^ bytesU32At(data, off))) + bytesU32((al_wrap((x1_41 + 857760878n)) ^ bytesU32At(data, al_wrap((off + 4n))))) + bytesU32((al_wrap((x2_41 + 2036477234n)) ^ bytesU32At(data, al_wrap((off + 8n))))) + bytesU32((al_wrap((x3_41 + 1797285236n)) ^ bytesU32At(data, al_wrap((off + 12n))))) + bytesU32((al_wrap((x4_81 + k0)) ^ bytesU32At(data, al_wrap((off + 16n))))) + bytesU32((al_wrap((x5_81 + k1)) ^ bytesU32At(data, al_wrap((off + 20n))))) + bytesU32((al_wrap((x6_81 + k2)) ^ bytesU32At(data, al_wrap((off + 24n))))) + bytesU32((al_wrap((x7_81 + k3)) ^ bytesU32At(data, al_wrap((off + 28n))))) + bytesU32((al_wrap((x8_41 + k4)) ^ bytesU32At(data, al_wrap((off + 32n))))) + bytesU32((al_wrap((x9_41 + k5)) ^ bytesU32At(data, al_wrap((off + 36n))))) + bytesU32((al_wrap((x10_41 + k6)) ^ bytesU32At(data, al_wrap((off + 40n))))) + bytesU32((al_wrap((x11_41 + k7)) ^ bytesU32At(data, al_wrap((off + 44n))))) + bytesU32((al_wrap((x12_81 + ctr)) ^ bytesU32At(data, al_wrap((off + 48n))))) + bytesU32((al_wrap((x13_81 + n0)) ^ bytesU32At(data, al_wrap((off + 52n))))) + bytesU32((al_wrap((x14_81 + n1)) ^ bytesU32At(data, al_wrap((off + 56n))))) + bytesU32((al_wrap((x15_81 + n2)) ^ bytesU32At(data, al_wrap((off + 60n))))));
  }

  /** Produce a block after the caller has checked key, nonce and counter bounds. */
  // local
  function chacha20BlockCore(key: string, counter: bigint, nonce: string): string {
    return chacha20Xor64(key, counter, nonce, zeroBytes(64n), 0n);
  }

  /** Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter. */
  // local
  function chacha20InputsOk(key: string, ctr: bigint, nonce: string, n: bigint): boolean {
    return (
      al_bool((al_len(key) === 32n)) &&
      (
        al_bool((al_len(nonce) === 12n)) &&
        (
          al_bool((ctr >= 0n)) &&
          (al_bool((ctr <= 4294967295n)) && al_bool((n <= ((4294967296n - ctr) * 64n))))
        )
      )
    );
  }

  /** Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic. */
  export function chacha20Block(key: string, counter: bigint, nonce: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, 64n))) {
      return chacha20BlockCore(key, counter, nonce);
    } else {
      throw new Error("Invalid ChaCha20 key, nonce or counter");
    }
  }

  /**
   * Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
   * Only a final partial block slices its input and keystream.
   */
  // local
  function chacha20Stream(key: string, ctr: bigint, nonce: string, data: string, off: bigint, end: bigint, acc: readonly string[]): string {
    const rem = al_wrap((end - off));
    if ((rem <= 0n)) {
      return bytesConcat(reverse(acc));
    } else if ((rem >= 64n)) {
      return chacha20Stream(key, al_wrap((ctr + 1n)), nonce, data, al_wrap((off + 64n)), end, cons(chacha20Xor64(key, ctr, nonce, data, off), acc));
    } else {
      return bytesConcat(reverse(cons(bytesXor(al_sub(data, off, end), al_sub((chacha20BlockCore(key, ctr, nonce)), 0n, rem)), acc)));
    }
  }

  /** Encrypt/decrypt a stream without ever reusing block counter zero on overflow. */
  export function chacha20Encrypt(key: string, counter: bigint, nonce: string, plaintext: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, al_len(plaintext)))) {
      return chacha20Stream(key, counter, nonce, plaintext, 0n, al_len(plaintext), null);
    } else {
      throw new Error("Invalid ChaCha20 key, nonce or counter range");
    }
  }

  /** Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s. */
  // local
  function poly1305Finish(key: string, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): string {
    const mask = 67108863n;
    const h2_2 = al_wrap((h2 + (h1 >> 26n)));
    const h1_2 = (h1 & mask);
    const h3_2 = al_wrap((h3 + (h2_2 >> 26n)));
    const h2_3 = (h2_2 & mask);
    const h4_2 = al_wrap((h4 + (h3_2 >> 26n)));
    const h3_3 = (h3_2 & mask);
    const h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26n) * 5n))));
    const h4_3 = (h4_2 & mask);
    const h1_3 = al_wrap((h1_2 + (h0_2 >> 26n)));
    const h0_3 = (h0_2 & mask);
    const g0 = al_wrap((h0_3 + 5n));
    const g1 = al_wrap((h1_3 + (g0 >> 26n)));
    const g2 = al_wrap((h2_3 + (g1 >> 26n)));
    const g3 = al_wrap((h3_3 + (g2 >> 26n)));
    const g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26n))) - 67108864n));
    const keep = (g4 >> 26n);
    const reduce = (keep ^ -1n);
    const h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce));
    const h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce));
    const h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce));
    const h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce));
    const h4_4 = ((h4_3 & keep) | (g4 & reduce));
    const f0 = al_wrap((u32((h0_4 | al_wrap((h1_4 << 26n)))) + bytesU32At(key, 16n)));
    const f1 = al_wrap((al_wrap((u32(((h1_4 >> 6n) | al_wrap((h2_4 << 20n)))) + bytesU32At(key, 20n))) + (f0 >> 32n)));
    const f2 = al_wrap((al_wrap((u32(((h2_4 >> 12n) | al_wrap((h3_4 << 14n)))) + bytesU32At(key, 24n))) + (f1 >> 32n)));
    const f3 = al_wrap((al_wrap((u32(((h3_4 >> 18n) | al_wrap((h4_4 << 8n)))) + bytesU32At(key, 28n))) + (f2 >> 32n)));
    return (bytesU32(f0) + bytesU32(f1) + bytesU32(f2) + bytesU32(f3));
  }

  /**
   * Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
   * then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
   * terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
   */
  // local
  function poly1305Loop(key: string, msg: string, i: bigint, n: bigint, segs: readonly [string, bigint][], padded: boolean, r0: bigint, r1: bigint, r2: bigint, r3: bigint, r4: bigint, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): string {
    const remaining = al_wrap((n - i));
    if ((remaining > 0n)) {
      const mask = 67108863n;
      const full = (al_truthy(padded) ? padded : al_bool((remaining >= 16n)));
      const block = ((remaining >= 16n) ? msg : (al_truthy(padded) ? (al_sub(msg, i, n) + zeroBytes(16n)) : (al_sub(msg, i, n) + bytesU64(1n) + bytesU64(0n))));
      const off = ((remaining >= 16n) ? i : 0n);
      const hibit = (al_truthy(full) ? 16777216n : 0n);
      const h0_2 = al_wrap((h0 + (bytesU32At(block, off) & mask)));
      const h1_2 = al_wrap((h1 + ((bytesU32At(block, al_wrap((off + 3n))) >> 2n) & mask)));
      const h2_2 = al_wrap((h2 + ((bytesU32At(block, al_wrap((off + 6n))) >> 4n) & mask)));
      const h3_2 = al_wrap((h3 + ((bytesU32At(block, al_wrap((off + 9n))) >> 6n) & mask)));
      const h4_2 = al_wrap((h4 + al_wrap(((bytesU32At(block, al_wrap((off + 12n))) >> 8n) + hibit))));
      const s1 = al_wrap((r1 * 5n));
      const s2 = al_wrap((r2 * 5n));
      const s3 = al_wrap((r3 * 5n));
      const s4 = al_wrap((r4 * 5n));
      const d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))));
      const d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))));
      const d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))));
      const d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))));
      const d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))));
      const d1_2 = al_wrap((d1 + (d0 >> 26n)));
      const d2_2 = al_wrap((d2 + (d1_2 >> 26n)));
      const d3_2 = al_wrap((d3 + (d2_2 >> 26n)));
      const d4_2 = al_wrap((d4 + (d3_2 >> 26n)));
      const a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26n) * 5n))));
      return poly1305Loop(key, msg, al_wrap((i + 16n)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26n))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask));
    } else if ((segs === null)) {
      return poly1305Finish(key, h0, h1, h2, h3, h4);
    } else {
      const seg = head(segs);
      return poly1305Loop(key, head(seg), 0n, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4);
    }
  }

  /** Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs. */
  // local
  function poly1305Run(key: string, msg: string, n: bigint, segs: readonly [string, bigint][], padded: boolean): string {
    return poly1305Loop(key, msg, 0n, n, segs, padded, (bytesU32At(key, 0n) & 67108863n), ((bytesU32At(key, 3n) >> 2n) & 67108611n), ((bytesU32At(key, 6n) >> 4n) & 67092735n), ((bytesU32At(key, 9n) >> 6n) & 66076671n), ((bytesU32At(key, 12n) >> 8n) & 1048575n), 0n, 0n, 0n, 0n, 0n);
  }

  /** Clamp r as five limbs and authenticate msg with a 32-byte one-time key. */
  export function poly1305Mac(key: string, msg: string): string {
    if ((!(al_len(key) === 32n))) {
      throw new Error("Poly1305 requires a 32-byte key");
    } else {
      return poly1305Run(key, msg, al_len(msg), null, null);
    }
  }

  /**
   * RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
   * in place instead of first concatenating the whole construction.
   */
  // local
  function aeadTag(polyKey: string, aad: string, ct: string, ctLen: bigint): string {
    return poly1305Run(polyKey, aad, al_len(aad), [cons(ct, ctLen), cons((bytesU64(al_len(aad)) + bytesU64(ctLen)), 16n)], true);
  }

  /** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag. */
  export function aeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    const polyKey = al_sub((chacha20Block(key, 0n, nonce)), 0n, 32n);
    const ct = chacha20Encrypt(key, 1n, nonce, plaintext);
    return (ct + aeadTag(polyKey, aad, ct, al_len(ct)));
  }

  /**
   * AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
   * time over the ciphertext prefix in place, before any plaintext is produced.
   */
  export function aeadDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      const ctLen = al_wrap((total - 16n));
      const polyKey = al_sub((chacha20Block(key, 0n, nonce)), 0n, 32n);
      const expected = aeadTag(polyKey, aad, ciphertextTag, ctLen);
      if (al_truthy(bytesCtEq(al_sub(ciphertextTag, ctLen, total), expected))) {
        return chacha20Stream(key, 1n, nonce, ciphertextTag, 0n, ctLen, null);
      } else {
        return null;
      }
    }
  }

  /** Concatenate 16 byte values into one S-box row. */
  // local
  function bytes16(a: bigint, b: bigint, c: bigint, d: bigint, e: bigint, f: bigint, g: bigint, h: bigint, i: bigint, j: bigint, k: bigint, l: bigint, m: bigint, n: bigint, o: bigint, p: bigint): string {
    return (bytesByte(a) + bytesByte(b) + bytesByte(c) + bytesByte(d) + bytesByte(e) + bytesByte(f) + bytesByte(g) + bytesByte(h) + bytesByte(i) + bytesByte(j) + bytesByte(k) + bytesByte(l) + bytesByte(m) + bytesByte(n) + bytesByte(o) + bytesByte(p));
  }

  /** FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte. */
  // local
  function aesSbox(): string {
    return bytesConcat(
      [
        bytes16(99n, 124n, 119n, 123n, 242n, 107n, 111n, 197n, 48n, 1n, 103n, 43n, 254n, 215n, 171n, 118n),
        bytes16(202n, 130n, 201n, 125n, 250n, 89n, 71n, 240n, 173n, 212n, 162n, 175n, 156n, 164n, 114n, 192n),
        bytes16(183n, 253n, 147n, 38n, 54n, 63n, 247n, 204n, 52n, 165n, 229n, 241n, 113n, 216n, 49n, 21n),
        bytes16(4n, 199n, 35n, 195n, 24n, 150n, 5n, 154n, 7n, 18n, 128n, 226n, 235n, 39n, 178n, 117n),
        bytes16(9n, 131n, 44n, 26n, 27n, 110n, 90n, 160n, 82n, 59n, 214n, 179n, 41n, 227n, 47n, 132n),
        bytes16(83n, 209n, 0n, 237n, 32n, 252n, 177n, 91n, 106n, 203n, 190n, 57n, 74n, 76n, 88n, 207n),
        bytes16(208n, 239n, 170n, 251n, 67n, 77n, 51n, 133n, 69n, 249n, 2n, 127n, 80n, 60n, 159n, 168n),
        bytes16(81n, 163n, 64n, 143n, 146n, 157n, 56n, 245n, 188n, 182n, 218n, 33n, 16n, 255n, 243n, 210n),
        bytes16(205n, 12n, 19n, 236n, 95n, 151n, 68n, 23n, 196n, 167n, 126n, 61n, 100n, 93n, 25n, 115n),
        bytes16(96n, 129n, 79n, 220n, 34n, 42n, 144n, 136n, 70n, 238n, 184n, 20n, 222n, 94n, 11n, 219n),
        bytes16(224n, 50n, 58n, 10n, 73n, 6n, 36n, 92n, 194n, 211n, 172n, 98n, 145n, 149n, 228n, 121n),
        bytes16(231n, 200n, 55n, 109n, 141n, 213n, 78n, 169n, 108n, 86n, 244n, 234n, 101n, 122n, 174n, 8n),
        bytes16(186n, 120n, 37n, 46n, 28n, 166n, 180n, 198n, 232n, 221n, 116n, 31n, 75n, 189n, 139n, 138n),
        bytes16(112n, 62n, 181n, 102n, 72n, 3n, 246n, 14n, 97n, 53n, 87n, 185n, 134n, 193n, 29n, 158n),
        bytes16(225n, 248n, 152n, 17n, 105n, 217n, 142n, 148n, 155n, 30n, 135n, 233n, 206n, 85n, 40n, 223n),
        bytes16(140n, 161n, 137n, 13n, 191n, 230n, 66n, 104n, 65n, 153n, 45n, 15n, 176n, 84n, 187n, 22n)
      ]
    );
  }

  /** GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte. */
  // local
  function aesXtime(a: bigint): bigint {
    return ((al_wrap((a << 1n)) & 255n) ^ (27n & al_wrap((0n - (a >> 7n)))));
  }

  /** Eleven AES-128 round keys as 44 little-endian 32-bit words. */
  export type AesKeys = bigint[];

  /** S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table. */
  // local
  function aesSubShift(sbox: string, a: bigint, b: bigint, c: bigint, d: bigint): bigint {
    return ((al_at(sbox, (a & 255n)) | al_wrap((al_at(sbox, ((b >> 8n) & 255n)) << 8n))) | (al_wrap((al_at(sbox, ((c >> 16n) & 255n)) << 16n)) | al_wrap((al_at(sbox, (d >> 24n)) << 24n))));
  }

  /** MixColumns of one little-endian packed column u, then AddRoundKey rk. */
  // local
  function aesMixColumn(u: bigint, rk: bigint): bigint {
    const r1 = (((u >> 8n) | al_wrap((u << 24n))) & 4294967295n);
    const t0 = (u ^ r1);
    const xt = (al_wrap(((t0 & 2139062143n) << 1n)) ^ al_wrap((((t0 >> 7n) & 16843009n) * 27n)));
    const r2 = (((t0 >> 16n) | al_wrap((t0 << 16n))) & 4294967295n);
    return ((xt ^ r1) ^ (r2 ^ rk));
  }

  /**
   * FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
   * one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
   */
  // local
  function aes128Expand(sbox: string, i: bigint, rcon: bigint, w0: bigint, w1: bigint, w2: bigint, w3: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((i === 44n)) {
      return reverse(acc);
    } else {
      const word0 = al_bool(((i & 3n) === 0n));
      const rot = ((w3 >> 8n) | al_wrap(((w3 & 255n) << 24n)));
      const w = (al_truthy(word0) ? ((w0 ^ rcon) ^ aesSubShift(sbox, rot, rot, rot, rot)) : (w0 ^ w3));
      return aes128Expand(sbox, al_wrap((i + 1n)), (al_truthy(word0) ? aesXtime(rcon) : rcon), w1, w2, w3, w, cons(w, acc));
    }
  }

  /** Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector. */
  // local
  function aes128KeySchedule(sbox: string, key: string): AesKeys {
    const k0 = bytesU32At(key, 0n);
    const k1 = bytesU32At(key, 4n);
    const k2 = bytesU32At(key, 8n);
    const k3 = bytesU32At(key, 12n);
    const ks = [...aes128Expand(sbox, 4n, 1n, k0, k1, k2, k3, [k3, k2, k1, k0])];
    return ks;
  }

  /**
   * Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
   * All ten rounds are unrolled directly in locals (zero defmacro overhead).
   */
  // local
  function aesXorBlock(sbox: string, ks: AesKeys, w0: bigint, w1: bigint, w2: bigint, w3: bigint, data: string, off: bigint): string {
    const s0 = (w0 ^ al_vec_ref(ks, 0n));
    const s1 = (w1 ^ al_vec_ref(ks, 1n));
    const s2 = (w2 ^ al_vec_ref(ks, 2n));
    const s3 = (w3 ^ al_vec_ref(ks, 3n));
    const t0 = aesMixColumn(aesSubShift(sbox, s0, s1, s2, s3), al_vec_ref(ks, 4n));
    const t1 = aesMixColumn(aesSubShift(sbox, s1, s2, s3, s0), al_vec_ref(ks, 5n));
    const t2 = aesMixColumn(aesSubShift(sbox, s2, s3, s0, s1), al_vec_ref(ks, 6n));
    const t3 = aesMixColumn(aesSubShift(sbox, s3, s0, s1, s2), al_vec_ref(ks, 7n));
    const s0_2 = t0;
    const s1_2 = t1;
    const s2_2 = t2;
    const s3_2 = t3;
    const t0_2 = aesMixColumn(aesSubShift(sbox, s0_2, s1_2, s2_2, s3_2), al_vec_ref(ks, 8n));
    const t1_2 = aesMixColumn(aesSubShift(sbox, s1_2, s2_2, s3_2, s0_2), al_vec_ref(ks, 9n));
    const t2_2 = aesMixColumn(aesSubShift(sbox, s2_2, s3_2, s0_2, s1_2), al_vec_ref(ks, 10n));
    const t3_2 = aesMixColumn(aesSubShift(sbox, s3_2, s0_2, s1_2, s2_2), al_vec_ref(ks, 11n));
    const s0_3 = t0_2;
    const s1_3 = t1_2;
    const s2_3 = t2_2;
    const s3_3 = t3_2;
    const t0_3 = aesMixColumn(aesSubShift(sbox, s0_3, s1_3, s2_3, s3_3), al_vec_ref(ks, 12n));
    const t1_3 = aesMixColumn(aesSubShift(sbox, s1_3, s2_3, s3_3, s0_3), al_vec_ref(ks, 13n));
    const t2_3 = aesMixColumn(aesSubShift(sbox, s2_3, s3_3, s0_3, s1_3), al_vec_ref(ks, 14n));
    const t3_3 = aesMixColumn(aesSubShift(sbox, s3_3, s0_3, s1_3, s2_3), al_vec_ref(ks, 15n));
    const s0_4 = t0_3;
    const s1_4 = t1_3;
    const s2_4 = t2_3;
    const s3_4 = t3_3;
    const t0_4 = aesMixColumn(aesSubShift(sbox, s0_4, s1_4, s2_4, s3_4), al_vec_ref(ks, 16n));
    const t1_4 = aesMixColumn(aesSubShift(sbox, s1_4, s2_4, s3_4, s0_4), al_vec_ref(ks, 17n));
    const t2_4 = aesMixColumn(aesSubShift(sbox, s2_4, s3_4, s0_4, s1_4), al_vec_ref(ks, 18n));
    const t3_4 = aesMixColumn(aesSubShift(sbox, s3_4, s0_4, s1_4, s2_4), al_vec_ref(ks, 19n));
    const s0_5 = t0_4;
    const s1_5 = t1_4;
    const s2_5 = t2_4;
    const s3_5 = t3_4;
    const t0_5 = aesMixColumn(aesSubShift(sbox, s0_5, s1_5, s2_5, s3_5), al_vec_ref(ks, 20n));
    const t1_5 = aesMixColumn(aesSubShift(sbox, s1_5, s2_5, s3_5, s0_5), al_vec_ref(ks, 21n));
    const t2_5 = aesMixColumn(aesSubShift(sbox, s2_5, s3_5, s0_5, s1_5), al_vec_ref(ks, 22n));
    const t3_5 = aesMixColumn(aesSubShift(sbox, s3_5, s0_5, s1_5, s2_5), al_vec_ref(ks, 23n));
    const s0_6 = t0_5;
    const s1_6 = t1_5;
    const s2_6 = t2_5;
    const s3_6 = t3_5;
    const t0_6 = aesMixColumn(aesSubShift(sbox, s0_6, s1_6, s2_6, s3_6), al_vec_ref(ks, 24n));
    const t1_6 = aesMixColumn(aesSubShift(sbox, s1_6, s2_6, s3_6, s0_6), al_vec_ref(ks, 25n));
    const t2_6 = aesMixColumn(aesSubShift(sbox, s2_6, s3_6, s0_6, s1_6), al_vec_ref(ks, 26n));
    const t3_6 = aesMixColumn(aesSubShift(sbox, s3_6, s0_6, s1_6, s2_6), al_vec_ref(ks, 27n));
    const s0_7 = t0_6;
    const s1_7 = t1_6;
    const s2_7 = t2_6;
    const s3_7 = t3_6;
    const t0_7 = aesMixColumn(aesSubShift(sbox, s0_7, s1_7, s2_7, s3_7), al_vec_ref(ks, 28n));
    const t1_7 = aesMixColumn(aesSubShift(sbox, s1_7, s2_7, s3_7, s0_7), al_vec_ref(ks, 29n));
    const t2_7 = aesMixColumn(aesSubShift(sbox, s2_7, s3_7, s0_7, s1_7), al_vec_ref(ks, 30n));
    const t3_7 = aesMixColumn(aesSubShift(sbox, s3_7, s0_7, s1_7, s2_7), al_vec_ref(ks, 31n));
    const s0_8 = t0_7;
    const s1_8 = t1_7;
    const s2_8 = t2_7;
    const s3_8 = t3_7;
    const t0_8 = aesMixColumn(aesSubShift(sbox, s0_8, s1_8, s2_8, s3_8), al_vec_ref(ks, 32n));
    const t1_8 = aesMixColumn(aesSubShift(sbox, s1_8, s2_8, s3_8, s0_8), al_vec_ref(ks, 33n));
    const t2_8 = aesMixColumn(aesSubShift(sbox, s2_8, s3_8, s0_8, s1_8), al_vec_ref(ks, 34n));
    const t3_8 = aesMixColumn(aesSubShift(sbox, s3_8, s0_8, s1_8, s2_8), al_vec_ref(ks, 35n));
    const s0_9 = t0_8;
    const s1_9 = t1_8;
    const s2_9 = t2_8;
    const s3_9 = t3_8;
    const t0_9 = aesMixColumn(aesSubShift(sbox, s0_9, s1_9, s2_9, s3_9), al_vec_ref(ks, 36n));
    const t1_9 = aesMixColumn(aesSubShift(sbox, s1_9, s2_9, s3_9, s0_9), al_vec_ref(ks, 37n));
    const t2_9 = aesMixColumn(aesSubShift(sbox, s2_9, s3_9, s0_9, s1_9), al_vec_ref(ks, 38n));
    const t3_9 = aesMixColumn(aesSubShift(sbox, s3_9, s0_9, s1_9, s2_9), al_vec_ref(ks, 39n));
    const s0_10 = t0_9;
    const s1_10 = t1_9;
    const s2_10 = t2_9;
    const s3_10 = t3_9;
    return (bytesU32(((aesSubShift(sbox, s0_10, s1_10, s2_10, s3_10) ^ al_vec_ref(ks, 40n)) ^ bytesU32At(data, off))) + bytesU32(((aesSubShift(sbox, s1_10, s2_10, s3_10, s0_10) ^ al_vec_ref(ks, 41n)) ^ bytesU32At(data, al_wrap((off + 4n))))) + bytesU32(((aesSubShift(sbox, s2_10, s3_10, s0_10, s1_10) ^ al_vec_ref(ks, 42n)) ^ bytesU32At(data, al_wrap((off + 8n))))) + bytesU32(((aesSubShift(sbox, s3_10, s0_10, s1_10, s2_10) ^ al_vec_ref(ks, 43n)) ^ bytesU32At(data, al_wrap((off + 12n))))));
  }

  /** Encrypt one 16-byte block. */
  // local
  function aes128Block(sbox: string, ks: AesKeys, input: string): string {
    return aesXorBlock(sbox, ks, bytesU32At(input, 0n), bytesU32At(input, 4n), bytesU32At(input, 8n), bytesU32At(input, 12n), zeroBytes(16n), 0n);
  }

  /** Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes. */
  // local
  function bswap32(v: bigint): bigint {
    return ((al_wrap(((v & 255n) << 24n)) | al_wrap(((v & 65280n) << 8n))) | (((v >> 8n) & 65280n) | (v >> 24n)));
  }

  /** XOR two 16-byte blocks in four 32-bit lanes. */
  // local
  function block16Xor(a: string, b: string): string {
    return (bytesU32((bytesU32At(a, 0n) ^ bytesU32At(b, 0n))) + bytesU32((bytesU32At(a, 4n) ^ bytesU32At(b, 4n))) + bytesU32((bytesU32At(a, 8n) ^ bytesU32At(b, 8n))) + bytesU32((bytesU32At(a, 12n) ^ bytesU32At(b, 12n))));
  }

  /** Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free. */
  // local
  function clmul32x16(xa: bigint, xb: bigint, xc: bigint, y: bigint): bigint {
    const ya = (y & 37449n);
    const yb = (y & 9362n);
    const yc = (y & 18724n);
    return (((((al_wrap((xa * ya)) ^ al_wrap((xb * yc))) ^ al_wrap((xc * yb))) & 40210710958665n) | (((al_wrap((xa * yb)) ^ al_wrap((xb * ya))) ^ al_wrap((xc * yc))) & 80421421917330n)) | (((al_wrap((xa * yc)) ^ al_wrap((xb * yb))) ^ al_wrap((xc * ya))) & 160842843834660n));
  }

  /** Right shift of a 128-bit value by s, for the word whose next higher word is hi. */
  // local
  function shr128Word(hi: bigint, lo: bigint, s: bigint): bigint {
    return (((lo >> (s & 63n)) | al_wrap((hi << (al_wrap((32n - s)) & 63n)))) & 4294967295n);
  }

  /**
   * Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
   * h0..h3, using branch-free table-free Karatsuba carry-less multiplication (zero defmacro overhead).
   */
  // local
  function ghashLoop(data: string, off: bigint, end: bigint, segs: readonly [string, bigint][], h0: bigint, h1: bigint, h2: bigint, h3: bigint, y0: bigint, y1: bigint, y2: bigint, y3: bigint): string {
    const rem = al_wrap((end - off));
    if ((rem >= 16n)) {
      const a0 = (y0 ^ bswap32(bytesU32At(data, off)));
      const a1 = (y1 ^ bswap32(bytesU32At(data, al_wrap((off + 4n)))));
      const a2 = (y2 ^ bswap32(bytesU32At(data, al_wrap((off + 8n)))));
      const a3 = (y3 ^ bswap32(bytesU32At(data, al_wrap((off + 12n)))));
      const pl_u1 = a2;
      const pl_u0 = a3;
      const pl_v1 = h2;
      const pl_v0 = h3;
      const pl_l_x = pl_u0;
      const pl_l_y = pl_v0;
      const pl_l_xa = (pl_l_x & 1227133513n);
      const pl_l_xb = (pl_l_x & 2454267026n);
      const pl_l_xc = (pl_l_x & 613566756n);
      const pl_l_rl = clmul32x16(pl_l_xa, pl_l_xb, pl_l_xc, (pl_l_y & 65535n));
      const pl_l_rh = clmul32x16(pl_l_xa, pl_l_xb, pl_l_xc, (pl_l_y >> 16n));
      const pl_l0 = ((pl_l_rl ^ al_wrap((pl_l_rh << 16n))) & 4294967295n);
      const pl_l1 = ((pl_l_rh >> 16n) ^ (pl_l_rl >> 32n));
      const pl_h_x = pl_u1;
      const pl_h_y = pl_v1;
      const pl_h_xa = (pl_h_x & 1227133513n);
      const pl_h_xb = (pl_h_x & 2454267026n);
      const pl_h_xc = (pl_h_x & 613566756n);
      const pl_h_rl = clmul32x16(pl_h_xa, pl_h_xb, pl_h_xc, (pl_h_y & 65535n));
      const pl_h_rh = clmul32x16(pl_h_xa, pl_h_xb, pl_h_xc, (pl_h_y >> 16n));
      const pl_h0 = ((pl_h_rl ^ al_wrap((pl_h_rh << 16n))) & 4294967295n);
      const pl_h1 = ((pl_h_rh >> 16n) ^ (pl_h_rl >> 32n));
      const pl_m_x = (pl_u0 ^ pl_u1);
      const pl_m_y = (pl_v0 ^ pl_v1);
      const pl_m_xa = (pl_m_x & 1227133513n);
      const pl_m_xb = (pl_m_x & 2454267026n);
      const pl_m_xc = (pl_m_x & 613566756n);
      const pl_m_rl = clmul32x16(pl_m_xa, pl_m_xb, pl_m_xc, (pl_m_y & 65535n));
      const pl_m_rh = clmul32x16(pl_m_xa, pl_m_xb, pl_m_xc, (pl_m_y >> 16n));
      const pl_m0 = ((pl_m_rl ^ al_wrap((pl_m_rh << 16n))) & 4294967295n);
      const pl_m1 = ((pl_m_rh >> 16n) ^ (pl_m_rl >> 32n));
      const pl3 = pl_h1;
      const pl2 = (pl_h0 ^ (pl_m1 ^ (pl_l1 ^ pl_h1)));
      const pl1 = (pl_l1 ^ (pl_m0 ^ (pl_l0 ^ pl_h0)));
      const pl0 = pl_l0;
      const ph_u1 = a0;
      const ph_u0 = a1;
      const ph_v1 = h0;
      const ph_v0 = h1;
      const ph_l_x = ph_u0;
      const ph_l_y = ph_v0;
      const ph_l_xa = (ph_l_x & 1227133513n);
      const ph_l_xb = (ph_l_x & 2454267026n);
      const ph_l_xc = (ph_l_x & 613566756n);
      const ph_l_rl = clmul32x16(ph_l_xa, ph_l_xb, ph_l_xc, (ph_l_y & 65535n));
      const ph_l_rh = clmul32x16(ph_l_xa, ph_l_xb, ph_l_xc, (ph_l_y >> 16n));
      const ph_l0 = ((ph_l_rl ^ al_wrap((ph_l_rh << 16n))) & 4294967295n);
      const ph_l1 = ((ph_l_rh >> 16n) ^ (ph_l_rl >> 32n));
      const ph_h_x = ph_u1;
      const ph_h_y = ph_v1;
      const ph_h_xa = (ph_h_x & 1227133513n);
      const ph_h_xb = (ph_h_x & 2454267026n);
      const ph_h_xc = (ph_h_x & 613566756n);
      const ph_h_rl = clmul32x16(ph_h_xa, ph_h_xb, ph_h_xc, (ph_h_y & 65535n));
      const ph_h_rh = clmul32x16(ph_h_xa, ph_h_xb, ph_h_xc, (ph_h_y >> 16n));
      const ph_h0 = ((ph_h_rl ^ al_wrap((ph_h_rh << 16n))) & 4294967295n);
      const ph_h1 = ((ph_h_rh >> 16n) ^ (ph_h_rl >> 32n));
      const ph_m_x = (ph_u0 ^ ph_u1);
      const ph_m_y = (ph_v0 ^ ph_v1);
      const ph_m_xa = (ph_m_x & 1227133513n);
      const ph_m_xb = (ph_m_x & 2454267026n);
      const ph_m_xc = (ph_m_x & 613566756n);
      const ph_m_rl = clmul32x16(ph_m_xa, ph_m_xb, ph_m_xc, (ph_m_y & 65535n));
      const ph_m_rh = clmul32x16(ph_m_xa, ph_m_xb, ph_m_xc, (ph_m_y >> 16n));
      const ph_m0 = ((ph_m_rl ^ al_wrap((ph_m_rh << 16n))) & 4294967295n);
      const ph_m1 = ((ph_m_rh >> 16n) ^ (ph_m_rl >> 32n));
      const ph3 = ph_h1;
      const ph2 = (ph_h0 ^ (ph_m1 ^ (ph_l1 ^ ph_h1)));
      const ph1 = (ph_l1 ^ (ph_m0 ^ (ph_l0 ^ ph_h0)));
      const ph0 = ph_l0;
      const pm_u1 = (a0 ^ a2);
      const pm_u0 = (a1 ^ a3);
      const pm_v1 = (h0 ^ h2);
      const pm_v0 = (h1 ^ h3);
      const pm_l_x = pm_u0;
      const pm_l_y = pm_v0;
      const pm_l_xa = (pm_l_x & 1227133513n);
      const pm_l_xb = (pm_l_x & 2454267026n);
      const pm_l_xc = (pm_l_x & 613566756n);
      const pm_l_rl = clmul32x16(pm_l_xa, pm_l_xb, pm_l_xc, (pm_l_y & 65535n));
      const pm_l_rh = clmul32x16(pm_l_xa, pm_l_xb, pm_l_xc, (pm_l_y >> 16n));
      const pm_l0 = ((pm_l_rl ^ al_wrap((pm_l_rh << 16n))) & 4294967295n);
      const pm_l1 = ((pm_l_rh >> 16n) ^ (pm_l_rl >> 32n));
      const pm_h_x = pm_u1;
      const pm_h_y = pm_v1;
      const pm_h_xa = (pm_h_x & 1227133513n);
      const pm_h_xb = (pm_h_x & 2454267026n);
      const pm_h_xc = (pm_h_x & 613566756n);
      const pm_h_rl = clmul32x16(pm_h_xa, pm_h_xb, pm_h_xc, (pm_h_y & 65535n));
      const pm_h_rh = clmul32x16(pm_h_xa, pm_h_xb, pm_h_xc, (pm_h_y >> 16n));
      const pm_h0 = ((pm_h_rl ^ al_wrap((pm_h_rh << 16n))) & 4294967295n);
      const pm_h1 = ((pm_h_rh >> 16n) ^ (pm_h_rl >> 32n));
      const pm_m_x = (pm_u0 ^ pm_u1);
      const pm_m_y = (pm_v0 ^ pm_v1);
      const pm_m_xa = (pm_m_x & 1227133513n);
      const pm_m_xb = (pm_m_x & 2454267026n);
      const pm_m_xc = (pm_m_x & 613566756n);
      const pm_m_rl = clmul32x16(pm_m_xa, pm_m_xb, pm_m_xc, (pm_m_y & 65535n));
      const pm_m_rh = clmul32x16(pm_m_xa, pm_m_xb, pm_m_xc, (pm_m_y >> 16n));
      const pm_m0 = ((pm_m_rl ^ al_wrap((pm_m_rh << 16n))) & 4294967295n);
      const pm_m1 = ((pm_m_rh >> 16n) ^ (pm_m_rl >> 32n));
      const pm3 = pm_h1;
      const pm2 = (pm_h0 ^ (pm_m1 ^ (pm_l1 ^ pm_h1)));
      const pm1 = (pm_l1 ^ (pm_m0 ^ (pm_l0 ^ pm_h0)));
      const pm0 = pm_l0;
      const p2 = (pl2 ^ (pm0 ^ (pl0 ^ ph0)));
      const p3 = (pl3 ^ (pm1 ^ (pl1 ^ ph1)));
      const p4 = (ph0 ^ (pm2 ^ (pl2 ^ ph2)));
      const p5 = (ph1 ^ (pm3 ^ (pl3 ^ ph3)));
      const d0 = (al_wrap((pl0 << 1n)) & 4294967295n);
      const d1 = ((al_wrap((pl1 << 1n)) | (pl0 >> 31n)) & 4294967295n);
      const d2 = ((al_wrap((p2 << 1n)) | (pl1 >> 31n)) & 4294967295n);
      const d3 = ((al_wrap((p3 << 1n)) | (p2 >> 31n)) & 4294967295n);
      const e3 = (((al_wrap((d0 << 31n)) ^ al_wrap((d0 << 30n))) ^ al_wrap((d0 << 25n))) & 4294967295n);
      const f0 = ((e3 ^ (e3 >> 1n)) ^ ((e3 >> 2n) ^ (e3 >> 7n)));
      const z0 = ((((al_wrap((ph3 << 1n)) | (ph2 >> 31n)) & 4294967295n) ^ f0) ^ ((d3 ^ (d3 >> 1n)) ^ ((d3 >> 2n) ^ (d3 >> 7n))));
      const z1 = (((al_wrap((ph2 << 1n)) | (p5 >> 31n)) & 4294967295n) ^ ((d2 ^ shr128Word(d3, d2, 1n)) ^ (shr128Word(d3, d2, 2n) ^ shr128Word(d3, d2, 7n))));
      const z2 = (((al_wrap((p5 << 1n)) | (p4 >> 31n)) & 4294967295n) ^ ((d1 ^ shr128Word(d2, d1, 1n)) ^ (shr128Word(d2, d1, 2n) ^ shr128Word(d2, d1, 7n))));
      const z3 = (((al_wrap((p4 << 1n)) | (p3 >> 31n)) & 4294967295n) ^ ((d0 ^ shr128Word(d1, d0, 1n)) ^ (shr128Word(d1, d0, 2n) ^ shr128Word(d1, d0, 7n))));
      return ghashLoop(data, al_wrap((off + 16n)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3);
    } else if ((rem > 0n)) {
      return ghashLoop((al_sub(data, off, end) + zeroBytes(al_wrap((16n - rem)))), 0n, 16n, segs, h0, h1, h2, h3, y0, y1, y2, y3);
    } else if ((segs === null)) {
      return (bytesU32(bswap32(y0)) + bytesU32(bswap32(y1)) + bytesU32(bswap32(y2)) + bytesU32(bswap32(y3)));
    } else {
      const seg = head(segs);
      return ghashLoop(head(seg), 0n, tail(seg), tail(segs), h0, h1, h2, h3, y0, y1, y2, y3);
    }
  }

  /** Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block. */
  // local
  function ghashBitLength(n: bigint): string {
    return (bytesU32Be((n >> 29n)) + bytesU32Be((al_wrap((n << 3n)) & 4294967295n)));
  }

  /** GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths. */
  // local
  function ghash(h: string, aad: string, ct: string, ctLen: bigint): string {
    return ghashLoop(aad, 0n, al_len(aad), [cons(ct, ctLen), cons((ghashBitLength(al_len(aad)) + ghashBitLength(ctLen)), 16n)], bswap32(bytesU32At(h, 0n)), bswap32(bytesU32At(h, 4n)), bswap32(bytesU32At(h, 8n)), bswap32(bytesU32At(h, 12n)), 0n, 0n, 0n, 0n);
  }

  /**
   * CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
   * incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
   */
  // local
  function aesGcmCtr(sbox: string, ks: AesKeys, n0: bigint, n1: bigint, n2: bigint, data: string, off: bigint, end: bigint, ctr: bigint, acc: readonly string[]): string {
    const rem = al_wrap((end - off));
    if ((rem <= 0n)) {
      return bytesConcat(reverse(acc));
    } else if ((rem >= 16n)) {
      return aesGcmCtr(sbox, ks, n0, n1, n2, data, al_wrap((off + 16n)), end, (al_wrap((ctr + 1n)) & 4294967295n), cons(aesXorBlock(sbox, ks, n0, n1, n2, bswap32(ctr), data, off), acc));
    } else {
      return bytesConcat(
        reverse(
          cons(
            bytesXor(al_sub(data, off, end), al_sub((aesXorBlock(sbox, ks, n0, n1, n2, bswap32(ctr), zeroBytes(16n), 0n)), 0n, rem)),
            acc
          )
        )
      );
    }
  }

  /** Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces. */
  // local
  function aesGcmTag(sbox: string, ks: AesKeys, nonce: string, aad: string, ct: string, ctLen: bigint): string {
    return block16Xor(ghash(aes128Block(sbox, ks, zeroBytes(16n)), aad, ct, ctLen), aes128Block(sbox, ks, (al_sub(nonce, 0n, 12n) + bytesU32Be(1n))));
  }

  /** Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks. */
  // local
  function aesGcmInputsOk(key: string, nonce: string, n: bigint): boolean {
    return (
      al_bool((al_len(key) === 16n)) &&
      (al_bool((al_len(nonce) === 12n)) && (al_bool((n >= 0n)) && al_bool((n <= 68719476704n))))
    );
  }

  /** AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length. */
  export function aes128GcmEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    if ((!(al_truthy(aesGcmInputsOk(key, nonce, al_len(plaintext)))))) {
      throw new Error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
    } else {
      const sbox = aesSbox();
      const ks = aes128KeySchedule(sbox, key);
      const ct = aesGcmCtr(sbox, ks, bytesU32At(nonce, 0n), bytesU32At(nonce, 4n), bytesU32At(nonce, 8n), plaintext, 0n, al_len(plaintext), 2n, null);
      return (ct + aesGcmTag(sbox, ks, nonce, aad, ct, al_len(ct)));
    }
  }

  /**
   * AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
   * constant time over the ciphertext prefix in place, before any plaintext is produced).
   */
  export function aes128GcmDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(aesGcmInputsOk(key, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      const ctLen = al_wrap((total - 16n));
      const sbox = aesSbox();
      const ks = aes128KeySchedule(sbox, key);
      if (al_truthy(bytesCtEq(al_sub(ciphertextTag, ctLen, total), aesGcmTag(sbox, ks, nonce, aad, ciphertextTag, ctLen)))) {
        return aesGcmCtr(sbox, ks, bytesU32At(nonce, 0n), bytesU32At(nonce, 4n), bytesU32At(nonce, 8n), ciphertextTag, 0n, ctLen, 2n, null);
      } else {
        return null;
      }
    }
  }

  /** Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305. */
  // local
  function tlsAeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    if ((al_len(key) === 16n)) {
      return aes128GcmEncrypt(key, nonce, aad, plaintext);
    } else {
      return aeadEncrypt(key, nonce, aad, plaintext);
    }
  }

  /** Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure. */
  // local
  function tlsAeadDecrypt(key: string, nonce: string, aad: string, ct: string): string | null {
    if ((al_len(key) === 16n)) {
      return aes128GcmDecrypt(key, nonce, aad, ct);
    } else {
      return aeadDecrypt(key, nonce, aad, ct);
    }
  }

  /** AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32. */
  // local
  function tlsCipherKeyLen(cipher: bigint): bigint {
    if ((cipher === 4865n)) {
      return 16n;
    } else {
      return 32n;
    }
  }

  /** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
  export function hkdfExtract(salt: string, ikm: string): string {
    return hmacSha256(salt, ikm);
  }

  /** Derive HKDF blocks with a one-byte counter that terminates before it can wrap. */
  // local
  function hkdfExpandLoop(prk: string, info: string, n: bigint, i: bigint, prev: string, acc: string): string {
    if ((al_len(acc) >= n)) {
      return al_sub(acc, 0n, n);
    } else {
      const block = hmacSha256(prk, (prev + info + bytesByte(i)));
      return hkdfExpandLoop(prk, info, n, al_wrap((i + 1n)), block, (acc + block));
    }
  }

  /** Expand up to 255 SHA-256 blocks as required by RFC 5869. */
  export function hkdfExpand(prk: string, info: string, length: bigint): string {
    if (((length < 0n) || (length > 8160n))) {
      throw new Error("Invalid HKDF output length");
    } else {
      return hkdfExpandLoop(prk, info, length, 1n, "", "");
    }
  }

  /** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding. */
  export function hkdfExpandLabel(secret: string, label: string, context: string, length: bigint): string {
    const tlsLabel = ("tls13 " + label);
    if ((al_equal(label, "") ||
      (al_len(tlsLabel) > 255n) ||
      (al_len(context) > 255n) ||
      (length < 0n) ||
      (length > 8160n))) {
      throw new Error("Invalid TLS HKDF label or length");
    } else {
      return hkdfExpand(secret, (bytesU16Be(length) + bytesByte(al_len(tlsLabel)) + tlsLabel + bytesByte(al_len(context)) + context), length);
    }
  }

  /** Derive-Secret for TLS 1.3 key schedule. */
  export function deriveSecret(secret: string, label: string, messages: string): string {
    return hkdfExpandLabel(secret, label, sha256(messages), 32n);
  }

  /** 32 zero bytes for HKDF inputs. */
  // local
  function zeroKey(): string {
    return zeroBytes(32n);
  }

  /** Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20). */
  // local
  function tls13DeriveHsSecrets(sharedSecret: string, helloHash: string, keyLen: bigint): ReadonlyMap<string, string> {
    const earlySecret = hkdfExtract(zeroKey(), zeroKey());
    const derived = deriveSecret(earlySecret, "derived", "");
    const hsSecret = hkdfExtract(derived, sharedSecret);
    const cHs = hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32n);
    const sHs = hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32n);
    const cKey = hkdfExpandLabel(cHs, "key", "", keyLen);
    const cIv = hkdfExpandLabel(cHs, "iv", "", 12n);
    const sKey = hkdfExpandLabel(sHs, "key", "", keyLen);
    const sIv = hkdfExpandLabel(sHs, "iv", "", 12n);
    return new Map([
      [sym("hs-secret"), hsSecret],
      [sym("c-hs"), cHs],
      [sym("s-hs"), sHs],
      [sym("c-key"), cKey],
      [sym("c-iv"), cIv],
      [sym("s-key"), sKey],
      [sym("s-iv"), sIv]
    ]);
  }

  /** Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len. */
  // local
  function tls13DeriveAppSecrets(hsSecret: string, fullHash: string, keyLen: bigint): ReadonlyMap<string, string> {
    const derived = deriveSecret(hsSecret, "derived", "");
    const master = hkdfExtract(derived, zeroKey());
    const cAp = hkdfExpandLabel(master, "c ap traffic", fullHash, 32n);
    const sAp = hkdfExpandLabel(master, "s ap traffic", fullHash, 32n);
    const cKey = hkdfExpandLabel(cAp, "key", "", keyLen);
    const cIv = hkdfExpandLabel(cAp, "iv", "", 12n);
    const sKey = hkdfExpandLabel(sAp, "key", "", keyLen);
    const sIv = hkdfExpandLabel(sAp, "iv", "", 12n);
    return new Map([
      [sym("c-key"), cKey],
      [sym("c-iv"), cIv],
      [sym("s-key"), sKey],
      [sym("s-iv"), sIv],
      [sym("c-ap"), cAp],
      [sym("s-ap"), sAp]
    ]);
  }

  /** Compute finished verify data. */
  // local
  function tls13FinishedVerify(baseKey: string, th: string): string {
    const fk = hkdfExpandLabel(baseKey, "finished", "", 32n);
    return hmacSha256(fk, th);
  }

  /** Add two SHA-512 words, propagating the low-lane carry before truncating. */
  // local
  function word64Add(a: Word64, b: Word64): Word64 {
    const lo = al_wrap((word64Lo(a) + word64Lo(b)));
    return makeWord64(u32(al_wrap((al_wrap((word64Hi(a) + word64Hi(b))) + (lo >> 32n)))), u32(lo));
  }

  /** Rotate right across the two lanes; SHA-512 never requests a multiple of 32. */
  // local
  function word64Rotr(v: Word64, n: bigint): Word64 {
    const lo = word64Lo(v);
    const hi = word64Hi(v);
    const a = ((n < 32n) ? hi : lo);
    const b = ((n < 32n) ? lo : hi);
    const k = (n & 31n);
    return makeWord64(
      u32(((a >> (k & 63n)) | al_wrap((b << (al_wrap((32n - k)) & 63n))))),
      u32(((b >> (k & 63n)) | al_wrap((a << (al_wrap((32n - k)) & 63n)))))
    );
  }

  /** Shift by the public schedule count, which is always strictly between zero and 32. */
  // local
  function word64Shr(v: Word64, n: bigint): Word64 {
    return makeWord64(
      (word64Hi(v) >> (n & 63n)),
      u32(((word64Lo(v) >> (n & 63n)) | al_wrap((word64Hi(v) << (al_wrap((32n - n)) & 63n)))))
    );
  }

  /** XOR the three outputs of a SHA-512 sigma function without extra intermediate words. */
  // local
  function word64Xor3(a: Word64, b: Word64, c: Word64): Word64 {
    return makeWord64(((word64Hi(a) ^ word64Hi(b)) ^ word64Hi(c)), ((word64Lo(a) ^ word64Lo(b)) ^ word64Lo(c)));
  }

  /** Select y or z bitwise with x as the per-lane mask. */
  // local
  function choose32(x: bigint, y: bigint, z: bigint): bigint {
    return (z ^ (x & (y ^ z)));
  }

  /** Apply SHA-512's choose operation independently to the two lanes. */
  // local
  function sha512Ch(x: Word64, y: Word64, z: Word64): Word64 {
    return makeWord64(
      choose32(word64Hi(x), word64Hi(y), word64Hi(z)),
      choose32(word64Lo(x), word64Lo(y), word64Lo(z))
    );
  }

  /** Take the majority of three bits in parallel across a lane. */
  // local
  function majority32(x: bigint, y: bigint, z: bigint): bigint {
    return ((x & y) | ((x | y) & z));
  }

  /** Apply SHA-512's majority operation independently to the two lanes. */
  // local
  function sha512Maj(x: Word64, y: Word64, z: Word64): Word64 {
    return makeWord64(
      majority32(word64Hi(x), word64Hi(y), word64Hi(z)),
      majority32(word64Lo(x), word64Lo(y), word64Lo(z))
    );
  }

  /** SHA-512 lowercase sigma0 combines shifts used by the message schedule. */
  // local
  function sha512S0(x: Word64): Word64 {
    return word64Xor3(word64Rotr(x, 1n), word64Rotr(x, 8n), word64Shr(x, 7n));
  }

  /** SHA-512 lowercase sigma1 combines shifts used by the message schedule. */
  // local
  function sha512S1(x: Word64): Word64 {
    return word64Xor3(word64Rotr(x, 19n), word64Rotr(x, 61n), word64Shr(x, 6n));
  }

  /** SHA-512 uppercase Sigma0 mixes the a lane of the compressor. */
  // local
  function sha512CapS0(x: Word64): Word64 {
    return word64Xor3(word64Rotr(x, 28n), word64Rotr(x, 34n), word64Rotr(x, 39n));
  }

  /** SHA-512 uppercase Sigma1 mixes the e lane of the compressor. */
  // local
  function sha512CapS1(x: Word64): Word64 {
    return word64Xor3(word64Rotr(x, 14n), word64Rotr(x, 18n), word64Rotr(x, 41n));
  }

  /** Read a 32-bit word in SHA-512's big-endian wire order. */
  // local
  function u32BeAt(s: string, i: bigint): bigint {
    return (al_wrap((u16BeAt(s, i) << 16n)) | u16BeAt(s, al_wrap((i + 2n))));
  }

  /** Read a full packed word without needing an unsigned integer type. */
  // local
  function getU64Be(s: string, i: bigint): Word64 {
    return makeWord64(u32BeAt(s, i), u32BeAt(s, al_wrap((i + 4n))));
  }

  /** SHA-512 round constants. */
  // local
  function sha512K(): readonly Word64[] /* len=80 */ {
    return [
      makeWord64(1116352408n, 3609767458n),
      makeWord64(1899447441n, 602891725n),
      makeWord64(3049323471n, 3964484399n),
      makeWord64(3921009573n, 2173295548n),
      makeWord64(961987163n, 4081628472n),
      makeWord64(1508970993n, 3053834265n),
      makeWord64(2453635748n, 2937671579n),
      makeWord64(2870763221n, 3664609560n),
      makeWord64(3624381080n, 2734883394n),
      makeWord64(310598401n, 1164996542n),
      makeWord64(607225278n, 1323610764n),
      makeWord64(1426881987n, 3590304994n),
      makeWord64(1925078388n, 4068182383n),
      makeWord64(2162078206n, 991336113n),
      makeWord64(2614888103n, 633803317n),
      makeWord64(3248222580n, 3479774868n),
      makeWord64(3835390401n, 2666613458n),
      makeWord64(4022224774n, 944711139n),
      makeWord64(264347078n, 2341262773n),
      makeWord64(604807628n, 2007800933n),
      makeWord64(770255983n, 1495990901n),
      makeWord64(1249150122n, 1856431235n),
      makeWord64(1555081692n, 3175218132n),
      makeWord64(1996064986n, 2198950837n),
      makeWord64(2554220882n, 3999719339n),
      makeWord64(2821834349n, 766784016n),
      makeWord64(2952996808n, 2566594879n),
      makeWord64(3210313671n, 3203337956n),
      makeWord64(3336571891n, 1034457026n),
      makeWord64(3584528711n, 2466948901n),
      makeWord64(113926993n, 3758326383n),
      makeWord64(338241895n, 168717936n),
      makeWord64(666307205n, 1188179964n),
      makeWord64(773529912n, 1546045734n),
      makeWord64(1294757372n, 1522805485n),
      makeWord64(1396182291n, 2643833823n),
      makeWord64(1695183700n, 2343527390n),
      makeWord64(1986661051n, 1014477480n),
      makeWord64(2177026350n, 1206759142n),
      makeWord64(2456956037n, 344077627n),
      makeWord64(2730485921n, 1290863460n),
      makeWord64(2820302411n, 3158454273n),
      makeWord64(3259730800n, 3505952657n),
      makeWord64(3345764771n, 106217008n),
      makeWord64(3516065817n, 3606008344n),
      makeWord64(3600352804n, 1432725776n),
      makeWord64(4094571909n, 1467031594n),
      makeWord64(275423344n, 851169720n),
      makeWord64(430227734n, 3100823752n),
      makeWord64(506948616n, 1363258195n),
      makeWord64(659060556n, 3750685593n),
      makeWord64(883997877n, 3785050280n),
      makeWord64(958139571n, 3318307427n),
      makeWord64(1322822218n, 3812723403n),
      makeWord64(1537002063n, 2003034995n),
      makeWord64(1747873779n, 3602036899n),
      makeWord64(1955562222n, 1575990012n),
      makeWord64(2024104815n, 1125592928n),
      makeWord64(2227730452n, 2716904306n),
      makeWord64(2361852424n, 442776044n),
      makeWord64(2428436474n, 593698344n),
      makeWord64(2756734187n, 3733110249n),
      makeWord64(3204031479n, 2999351573n),
      makeWord64(3329325298n, 3815920427n),
      makeWord64(3391569614n, 3928383900n),
      makeWord64(3515267271n, 566280711n),
      makeWord64(3940187606n, 3454069534n),
      makeWord64(4118630271n, 4000239992n),
      makeWord64(116418474n, 1914138554n),
      makeWord64(174292421n, 2731055270n),
      makeWord64(289380356n, 3203993006n),
      makeWord64(460393269n, 320620315n),
      makeWord64(685471733n, 587496836n),
      makeWord64(852142971n, 1086792851n),
      makeWord64(1017036298n, 365543100n),
      makeWord64(1126000580n, 2618297676n),
      makeWord64(1288033470n, 3409855158n),
      makeWord64(1501505948n, 4234509866n),
      makeWord64(1607167915n, 987167468n),
      makeWord64(1816402316n, 1246189591n)
    ];
  }

  /** SHA-512 initial hash values. */
  // local
  function sha512H0(): readonly Word64[] /* len=8 */ {
    return [
      makeWord64(1779033703n, 4089235720n),
      makeWord64(3144134277n, 2227873595n),
      makeWord64(1013904242n, 4271175723n),
      makeWord64(2773480762n, 1595750129n),
      makeWord64(1359893119n, 2917565137n),
      makeWord64(2600822924n, 725511199n),
      makeWord64(528734635n, 4215389547n),
      makeWord64(1541459225n, 327033209n)
    ];
  }

  /** Pad message for SHA-512. */
  // local
  function sha512Pad(msg: string): string {
    const ml = al_len(msg);
    const mlBits = (ml * 8n);
    const padded = (msg + bytesByte(128n));
    const pl = al_len(padded);
    const rem = al_mod(pl, 128n);
    const zerosNeeded = ((al_int(rem) > 112n) ? al_wrap((240n - al_int(rem))) : al_wrap((112n - al_int(rem))));
    const padded_2 = (padded + zeroBytes(zerosNeeded));
    const padded_3 = (padded_2 + bytesU64(0n) + bytesU32Be(al_div(mlBits, 4294967296n)) + bytesU32Be(al_mod(mlBits, 4294967296n)));
    return padded_3;
  }

  /** Fill the 80-word message schedule, with the first 16 words loaded from the block. */
  // local
  function sha512Schedule(msg: string, off: bigint, i: bigint, w: readonly Word64[] /* len=80 */): readonly Word64[] /* len=80 */ {
    if ((i === 80n)) {
      return w;
    } else {
      const x = (
        (i < 16n)
          ? getU64Be(msg, al_wrap((off + al_wrap((i * 8n)))))
          : word64Add(word64Add(sha512S1(al_at(w, al_wrap((i - 2n)))), al_at(w, al_wrap((i - 7n)))), word64Add(sha512S0(al_at(w, al_wrap((i - 15n)))), al_at(w, al_wrap((i - 16n)))))
      );
      return sha512Schedule(msg, off, al_wrap((i + 1n)), mapPut(w, i, x));
    }
  }

  /** Compress 80 rounds, then add the chaining state modulo 2^64. */
  // local
  function sha512Rounds(k: readonly Word64[] /* len=80 */, w: readonly Word64[] /* len=80 */, h: readonly Word64[] /* len=8 */, i: bigint, a: Word64, b: Word64, c: Word64, d: Word64, e: Word64, f: Word64, g: Word64, hh: Word64): readonly Word64[] /* len=8 */ {
    if ((i === 80n)) {
      return [
        word64Add(al_at(h, 0n), a),
        word64Add(al_at(h, 1n), b),
        word64Add(al_at(h, 2n), c),
        word64Add(al_at(h, 3n), d),
        word64Add(al_at(h, 4n), e),
        word64Add(al_at(h, 5n), f),
        word64Add(al_at(h, 6n), g),
        word64Add(al_at(h, 7n), hh)
      ];
    } else {
      const t1 = word64Add(word64Add(word64Add(hh, sha512CapS1(e)), sha512Ch(e, f, g)), word64Add(al_at(k, i), al_at(w, i)));
      const t2 = word64Add(sha512CapS0(a), sha512Maj(a, b, c));
      return sha512Rounds(k, w, h, al_wrap((i + 1n)), word64Add(t1, t2), a, b, c, word64Add(d, t1), e, f, g);
    }
  }

  /** Walk SHA-512 blocks without copying a block or rebuilding round constants. */
  // local
  function sha512Loop(msg: string, off: bigint, k: readonly Word64[] /* len=80 */, h: readonly Word64[] /* len=8 */): string {
    if ((off >= al_len(msg))) {
      return (word64Be(al_at(h, 0n)) + word64Be(al_at(h, 1n)) + word64Be(al_at(h, 2n)) + word64Be(al_at(h, 3n)) + word64Be(al_at(h, 4n)) + word64Be(al_at(h, 5n)) + word64Be(al_at(h, 6n)) + word64Be(al_at(h, 7n)));
    } else {
      const z = makeWord64(0n, 0n);
      const w = sha512Schedule(msg, off, 0n, [
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z,
        z
      ]);
      return sha512Loop(msg, al_wrap((off + 128n)), k, sha512Rounds(k, w, h, 0n, al_at(h, 0n), al_at(h, 1n), al_at(h, 2n), al_at(h, 3n), al_at(h, 4n), al_at(h, 5n), al_at(h, 6n), al_at(h, 7n)));
    }
  }

  /** Compute the raw, 64-byte SHA-512 digest. */
  export function sha512(msg: string): string {
    return sha512Loop(sha512Pad(msg), 0n, sha512K(), sha512H0());
  }

  /** Twice the Edwards constant, used in the extended-coordinate addition formula. */
  // local
  function edD2(): Field {
    return [...[
      61785n,
      4953n,
      108261n,
      56698n,
      15125n,
      54292n,
      98386n,
      24577n,
      62417n,
      31095n,
      25504n,
      105699n,
      93695n,
      52962n,
      36891n
    ]];
  }

  /** Ed25519 curve constant d = -121665 / 121666 mod p. */
  // local
  function edD(): Field {
    return [...[
      96419n,
      68012n,
      54130n,
      93885n,
      7562n,
      27146n,
      114729n,
      77824n,
      96744n,
      15547n,
      78288n,
      118385n,
      46847n,
      92017n,
      83981n
    ]];
  }

  /** Ed25519 base point y coordinate (4/5 mod p). */
  // local
  function edBy(): Field {
    return [...[
      26200n,
      78643n,
      104857n,
      52428n,
      26214n,
      78643n,
      104857n,
      52428n,
      26214n,
      78643n,
      104857n,
      52428n,
      26214n,
      78643n,
      104857n
    ]];
  }

  /** RFC 8032 square root of -1, used when the first root candidate has the opposite square. */
  // local
  function edSqrtMinusOne(): Field {
    return [...[
      41136n,
      107783n,
      100041n,
      71837n,
      65095n,
      13673n,
      68704n,
      85598n,
      130007n,
      19614n,
      54080n,
      123237n,
      64541n,
      74754n,
      44556n
    ]];
  }

  /** Compute v^((p-5)/8) using 251 squares and 11 general products. */
  // local
  function edPow22523(v: Field): Field {
    return fpMul(fpSquares(head(fpChain250(v)), 2n), v);
  }

  /** Ed25519 base point x coordinate. */
  // local
  function edBx(): Field {
    return [...[
      120090n,
      18322n,
      101208n,
      22826n,
      23163n,
      66729n,
      45853n,
      47314n,
      120540n,
      71934n,
      10552n,
      32728n,
      55013n,
      112286n,
      34212n
    ]];
  }

  /** Ed25519 base point in extended coordinates (x, y, z, t). */
  // local
  function edB(): readonly Field[] {
    return [edBx(), edBy(), fpSmall(1n), fpMul(edBx(), edBy())];
  }

  /** Ed25519 identity point. */
  // local
  function edIdentity(): readonly Field[] {
    return [fpSmall(0n), fpSmall(1n), fpSmall(1n), fpSmall(0n)];
  }

  /** Ed25519 extended point addition. */
  // local
  function edPointAdd(p1: readonly Field[], p2: readonly Field[]): readonly Field[] {
    const x1 = nth(0n, p1);
    const y1 = nth(1n, p1);
    const z1 = nth(2n, p1);
    const t1 = nth(3n, p1);
    const x2 = nth(0n, p2);
    const y2 = nth(1n, p2);
    const z2 = nth(2n, p2);
    const t2 = nth(3n, p2);
    const a = fpMul(fpSub(y1, x1), fpSub(y2, x2));
    const b = fpMul(fpAdd(y1, x1), fpAdd(y2, x2));
    const c = fpMul(edD2(), fpMul(t1, t2));
    const zz = fpMul(z1, z2);
    const dd = fpAdd(zz, zz);
    const e = fpSub(b, a);
    const f = fpSub(dd, c);
    const g = fpAdd(dd, c);
    const hv = fpAdd(b, a);
    const x3 = fpMul(e, f);
    const y3 = fpMul(g, hv);
    const t3 = fpMul(e, hv);
    const z3 = fpMul(f, g);
    return [x3, y3, z3, t3];
  }

  /** Double an extended Edwards point (a = -1) using four squares and four products. */
  // local
  function edPointDouble(p: readonly Field[]): readonly Field[] {
    const x = nth(0n, p);
    const y = nth(1n, p);
    const z = nth(2n, p);
    const a = fpSquare(x);
    const b = fpSquare(y);
    const z2 = fpSquare(z);
    const c = fpAdd(z2, z2);
    const d = fpSub(fpSmall(0n), a);
    const e = fpSub(fpSub(fpSquare(fpAdd(x, y)), a), b);
    const g = fpAdd(d, b);
    const f = fpSub(g, c);
    const h = fpSub(d, b);
    return [fpMul(e, f), fpMul(g, h), fpMul(f, g), fpMul(e, h)];
  }

  /** Copy the four 15-limb coordinates of one point into its 60-limb slot of a flat table. */
  // local
  function edTableStore(tbl: bigint[] /* len=960 */, pt: readonly Field[], base: bigint, i: bigint): bigint[] /* len=960 */ {
    if ((i === 60n)) {
      return tbl;
    } else {
      const tbl_2: bigint[] /* len=960 */ = mapPut(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap(al_div(i, 15n)), pt), al_mod(i, 15n)));
      return edTableStore(tbl_2, pt, base, al_wrap((i + 1n)));
    }
  }

  /** Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry. */
  // local
  function edTableFill(tbl: bigint[] /* len=960 */, p: readonly Field[], prev: readonly Field[], j: bigint): bigint[] /* len=960 */ {
    if ((j === 16n)) {
      return tbl;
    } else {
      const cur = ((j === 2n) ? edPointDouble(p) : edPointAdd(prev, p));
      const tbl_2: bigint[] /* len=960 */ = edTableStore(tbl, cur, al_wrap((j * 60n)), 0n);
      return edTableFill(tbl_2, p, cur, al_wrap((j + 1n)));
    }
  }

  /** Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication. */
  // local
  function edTable(p: readonly Field[]): bigint[] /* len=960 */ {
    const tbl: bigint[] /* len=960 */ = edTableStore(new Array(al_idx(960n)).fill(0n), edIdentity(), 0n, 0n);
    const tbl_2: bigint[] /* len=960 */ = edTableStore(tbl, p, 60n, 0n);
    return edTableFill(tbl_2, p, p, 2n);
  }

  /** Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches. */
  // local
  function edDigitMasks(digit: bigint, m: bigint[] /* len=16 */, j: bigint): bigint[] /* len=16 */ {
    if ((j === 16n)) {
      return m;
    } else {
      const m_2: bigint[] /* len=16 */ = mapPut(m, j, al_wrap((0n - ((al_wrap(((j ^ digit) - 1n)) >> 8n) & 1n))));
      return edDigitMasks(digit, m_2, al_wrap((j + 1n)));
    }
  }

  /** OR one limb of every table entry under its mask; all sixteen entries are read for every digit. */
  // local
  function edTableLimb(tbl: bigint[] /* len=960 */, masks: bigint[] /* len=16 */, off: bigint, j: bigint, acc: bigint): bigint {
    if ((j === 16n)) {
      return acc;
    } else {
      return edTableLimb(tbl, masks, al_wrap((off + 60n)), al_wrap((j + 1n)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))));
    }
  }

  /** Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index. */
  // local
  function edTableCoord(tbl: bigint[] /* len=960 */, masks: bigint[] /* len=16 */ | null, digit: bigint, c: bigint, v: bigint[] /* len=15 */, i: bigint): Field {
    if ((i === 15n)) {
      return v;
    } else {
      const off = al_wrap((al_wrap((c * 15n)) + i));
      const x = (
        (masks === null)
          ? al_vec_ref(tbl, al_wrap((al_wrap((digit * 60n)) + off)))
          : edTableLimb(tbl, masks, off, 0n, 0n)
      );
      const v_2: bigint[] /* len=15 */ = mapPut(v, i, x);
      return edTableCoord(tbl, masks, digit, c, v_2, al_wrap((i + 1n)));
    }
  }

  /** Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index. */
  // local
  function edTableEntry(tbl: bigint[] /* len=960 */, digit: bigint, secret: boolean): readonly Field[] {
    const masks = (al_truthy(secret) ? edDigitMasks(digit, new Array(al_idx(16n)).fill(0n), 0n) : null);
    return [
      edTableCoord(tbl, masks, digit, 0n, new Array(al_idx(15n)).fill(0n), 0n),
      edTableCoord(tbl, masks, digit, 1n, new Array(al_idx(15n)).fill(0n), 0n),
      edTableCoord(tbl, masks, digit, 2n, new Array(al_idx(15n)).fill(0n), 0n),
      edTableCoord(tbl, masks, digit, 3n, new Array(al_idx(15n)).fill(0n), 0n)
    ];
  }

  /** Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar. */
  // local
  function edWindowLoop(scalar: string, tbl: bigint[] /* len=960 */, secret: boolean, w: bigint, acc: readonly Field[]): readonly Field[] {
    if ((w < 0n)) {
      return acc;
    } else {
      const d = ((al_at(scalar, (w >> 1n)) >> (al_wrap(((w & 1n) << 2n)) & 63n)) & 15n);
      const acc_2 = edPointDouble(edPointDouble(edPointDouble(edPointDouble(acc))));
      return edWindowLoop(scalar, tbl, secret, al_wrap((w - 1n)), edPointAdd(acc_2, edTableEntry(tbl, d, secret)));
    }
  }

  /** Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value. */
  // local
  function edScalarmult(scalar: string, tbl: bigint[] /* len=960 */, secret: boolean): readonly Field[] {
    return edWindowLoop(scalar, tbl, secret, 63n, edIdentity());
  }

  /** The masked and direct table walks must agree, including the all-ones digit and [L]B = identity. */
  // local
  function edWindowSelfCheck(): boolean {
    const tbl = edTable(edB());
    const k = (bytesU64(-1n) + bytesU64(81985529216486895n) + zeroBytes(15n) + bytesByte(15n));
    const lb = decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
    return (
      al_equal(edEncodePoint(edScalarmult(k, tbl, true)), edEncodePoint(edScalarmult(k, tbl, null))) &&
      al_equal(edEncodePoint(edScalarmult(lb, tbl, true)), edEncodePoint(edIdentity()))
    );
  }

  /** Encode Ed25519 point to 32 bytes. */
  // local
  function edEncodePoint(pt: readonly Field[]): string {
    const x = nth(0n, pt);
    const y = nth(1n, pt);
    const z = nth(2n, pt);
    const zi = fpInv(z);
    const xn = fpToBytes(fpMul(x, zi));
    const yn = fpMul(y, zi);
    const enc = fpToBytes(yn);
    if (((al_at(xn, 0n) & 1n) === 1n)) {
      return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | 128n)));
    } else {
      return enc;
    }
  }

  /** Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding. */
  // local
  function edDecodePoint(s: string): readonly Field[] | null {
    const rawY = (al_sub(s, 0n, 31n) + bytesByte((al_at(s, 31n) & 127n)));
    const y = fpLoad(rawY, 0n, new Array(al_idx(15n)).fill(0n));
    const xSign = (al_at(s, 31n) & 128n);
    if ((!(al_equal(rawY, fpToBytes(y))))) {
      return null;
    } else {
      const y2 = fpMul(y, y);
      const num = fpSub(y2, fpSmall(1n));
      const den = fpAdd(fpMul(edD(), y2), fpSmall(1n));
      const v2 = fpMul(den, den);
      const v3 = fpMul(v2, den);
      const v7 = fpMul(fpMul(v3, v3), den);
      const x = fpMul(fpMul(num, v3), edPow22523(fpMul(num, v7)));
      const check = fpMul(den, fpMul(x, x));
      const x_2 = (al_truthy(fpEq(check, num)) ? x : (al_truthy(fpEq(check, fpSub(fpSmall(0n), num))) ? fpMul(x, edSqrtMinusOne()) : null));
      if ((x_2 === null)) {
        return null;
      } else if ((al_truthy(fpEq(x_2, fpSmall(0n))) && (!(xSign === 0n)))) {
        return null;
      } else {
        const x_3 = ((((al_at(fpToBytes(x_2), 0n) & 1n) === 0n) && (!(xSign === 0n))) ? fpSub(fpSmall(0n), x_2) : ((((al_at(fpToBytes(x_2), 0n) & 1n) === 1n) && (xSign === 0n)) ? fpSub(fpSmall(0n), x_2) : x_2));
        return [x_3, y, fpSmall(1n), fpMul(x_3, y)];
      }
    }
  }

  /** Expand Ed25519 secret: returns (cons scalar prefix). */
  // local
  function edExpandSecret(seed: string): [string, string] {
    const h = sha512(seed);
    const aBytes = al_sub(h, 0n, 32n);
    const b0 = (al_at(aBytes, 0n) & 248n);
    const b31 = ((al_at(aBytes, 31n) & 63n) | 64n);
    const a = (bytesByte(b0) + al_sub(aBytes, 1n, 31n) + bytesByte(b31));
    return cons(a, al_sub(h, 32n, 64n));
  }

  /** Compute Ed25519 public key from seed with the constant-time base-point multiplication. */
  // local
  function ed25519Pubkey(seed: string): string {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    return edEncodePoint(edScalarmult(a, edTable(edB()), true));
  }

  /** Reduce the 64-byte little-endian hash modulo the group order. */
  // local
  function edHashToScalar(h: string): string {
    return decimalToLe32(al_str(al_mod((al_int(le32Decimal(al_sub(h, 0n, 32n))) + (115792089237316195423570985008687907853269984665640564039457584007913129639936n * al_int(le32Decimal(al_sub(h, 32n, 64n))))), 7237005577332262213973186563042994240857116359379907606001950938285454250989n)));
  }

  /**
   * Sign a message with Ed25519 (returns 64-byte signature). Both secret scalar multiplications
   * share one base-point table and use the masked fixed-window lookup, so no table read depends on a key bit.
   */
  export function ed25519Sign(seed: string, msg: string): string {
    if ((!(al_len(seed) === 32n))) {
      throw new Error("Ed25519 requires a 32-byte seed");
    } else {
      const expanded = edExpandSecret(seed);
      const a = head(expanded);
      const prefix = tail(expanded);
      const btbl = edTable(edB());
      const pub = edEncodePoint(edScalarmult(a, btbl, true));
      const rHash = sha512((prefix + msg));
      const rSc = edHashToScalar(rHash);
      const rEnc = edEncodePoint(edScalarmult(rSc, btbl, true));
      const kHash = sha512((rEnc + pub + msg));
      const k = edHashToScalar(kHash);
      const sv = decimalToLe32(al_str(al_mod((al_int(le32Decimal(rSc)) + (al_int(le32Decimal(k)) * al_int(le32Decimal(a)))), 7237005577332262213973186563042994240857116359379907606001950938285454250989n)));
      return (rEnc + sv);
    }
  }

  /** Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding. */
  // local
  function edSmallOrder(p: readonly Field[]): boolean {
    const q = edPointDouble(p);
    const q_2 = edPointDouble(q);
    const q_3 = edPointDouble(q_2);
    return (al_truthy(fpEq(nth(0n, q_3), fpSmall(0n))) ? fpEq(nth(1n, q_3), nth(2n, q_3)) : null);
  }

  /** Compare two extended points projectively without computing two field inverses. */
  // local
  function edPointEq(a: readonly Field[], b: readonly Field[]): boolean {
    const az = nth(2n, a);
    const bz = nth(2n, b);
    return (
      al_truthy(fpEq(fpMul(nth(0n, a), bz), fpMul(nth(0n, b), az)))
        ? fpEq(fpMul(nth(1n, a), bz), fpMul(nth(1n, b), az))
        : null
    );
  }

  /** Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points. */
  export function ed25519Verify(pub: string, msg: string, sig: string): boolean {
    if (((!(al_len(pub) === 32n)) || (!(al_len(sig) === 64n)))) {
      return null;
    } else {
      const sv = al_sub(sig, 32n, 64n);
      if ((al_int(le32Decimal(sv)) >= 7237005577332262213973186563042994240857116359379907606001950938285454250989n)) {
        return null;
      } else {
        const rBytes = al_sub(sig, 0n, 32n);
        const r = edDecodePoint(rBytes);
        const a = edDecodePoint(pub);
        if (((r === null) || (a === null) || al_truthy(edSmallOrder(r)) || al_truthy(edSmallOrder(a)))) {
          return null;
        } else {
          const k = edHashToScalar(sha512((rBytes + pub + msg)));
          const sb = edScalarmult(sv, edTable(edB()), null);
          const ka = edScalarmult(k, edTable(a), null);
          return edPointEq(sb, edPointAdd(r, ka));
        }
      }
    }
  }

  /** Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits. */
  // local
  function decimalMulByteLoop(s: string, i: bigint, carry: bigint, acc: string): string {
    if ((i < 0n)) {
      if ((carry === 0n)) {
        return acc;
      } else {
        return (al_str(carry) + acc);
      }
    } else {
      const v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48n)) * 256n)) + carry));
      const digit = al_mod(v, 10n);
      return decimalMulByteLoop(s, al_wrap((i - 1n)), al_wrap(al_div(v, 10n)), (bytesByte(al_wrap((48n + digit))) + acc));
    }
  }

  /** Decode bytes to a decimal string so arbitrary integers never cross a typed boundary. */
  // local
  function beToDecimalLoop(s: string, i: bigint, v: string): string {
    if ((i >= al_len(s))) {
      return v;
    } else {
      return beToDecimalLoop(s, al_wrap((i + 1n)), decimalMulByteLoop(v, al_wrap((al_len(v) - 1n)), al_at(s, i), ""));
    }
  }

  /** Emit fixed-width bytes while carrying the exact value as a decimal string. */
  // local
  function intStringToBeLoop(v: string, n: bigint, acc: readonly string[]): string {
    if ((n === 0n)) {
      return bytesConcat(acc);
    } else {
      const number = al_int(v);
      return intStringToBeLoop(al_str(al_div(number, 256n)), al_wrap((n - 1n)), cons(bytesByte(al_int(al_mod(number, 256n))), acc));
    }
  }

  /** Count significant bits while carrying the exact value as decimal text. */
  // local
  function intBitLength(v: string, n: bigint): bigint {
    const number = al_int(v);
    if ((number === 0n)) {
      return n;
    } else {
      return intBitLength(al_str(al_div(number, 2n)), al_wrap((n + 1n)));
    }
  }

  /** Binary modular exponentiation with exact state serialized across recursive calls. */
  // local
  function modPowLoop(baseStr: string, expStr: string, mStr: string, accStr: string): string {
    const base = al_int(baseStr);
    const exp = al_int(expStr);
    const m = al_int(mStr);
    const acc = al_int(accStr);
    if ((exp === 0n)) {
      return accStr;
    } else {
      return modPowLoop(al_str(al_mod((base * base), m)), al_str(al_div(exp, 2n)), mStr, al_str(((al_mod(exp, 2n) === 1n) ? al_mod((acc * base), m) : acc)));
    }
  }

  /**
   * Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
   * it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
   */
  export interface P256Point {
    readonly x: string;
    readonly y: string;
    readonly z: string;
  }

  /** Return the P-256 identity point. */
  // local
  function p256Infinity(): P256Point {
    return makeP256point("0", "1", "0");
  }

  /** Double a Jacobian point using the a=-3 formulas from SEC 1. */
  // local
  function p256Double(p: P256Point): P256Point {
    const y = al_int(p256pointY(p));
    const z = al_int(p256pointZ(p));
    if (((z === 0n) || (y === 0n))) {
      return p256Infinity();
    } else {
      const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
      const x = al_int(p256pointX(p));
      const yy = al_mod((y * y), pp);
      const yyyy = al_mod((yy * yy), pp);
      const zz = al_mod((z * z), pp);
      const s = al_mod((4n * (x * yy)), pp);
      const m = al_mod((3n * (al_mod((x - zz), pp) * al_mod((x + zz), pp))), pp);
      const nx = al_mod(((m * m) - (2n * s)), pp);
      const ny = al_mod(((m * al_mod((s - nx), pp)) - (8n * yyyy)), pp);
      const nz = al_mod((2n * (y * z)), pp);
      return makeP256point(al_str(nx), al_str(ny), al_str(nz));
    }
  }

  /** Add two Jacobian points, handling identity, equality and opposite points explicitly. */
  // local
  function p256Add(p: P256Point, q: P256Point): P256Point {
    const pz = al_int(p256pointZ(p));
    const qz = al_int(p256pointZ(q));
    if ((pz === 0n)) {
      return q;
    } else if ((qz === 0n)) {
      return p;
    } else {
      const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
      const z1z1 = al_mod((pz * pz), pp);
      const z2z2 = al_mod((qz * qz), pp);
      const u1 = al_mod((al_int(p256pointX(p)) * z2z2), pp);
      const u2 = al_mod((al_int(p256pointX(q)) * z1z1), pp);
      const s1 = al_mod((al_int(p256pointY(p)) * (qz * z2z2)), pp);
      const s2 = al_mod((al_int(p256pointY(q)) * (pz * z1z1)), pp);
      if ((u1 === u2)) {
        if ((s1 === s2)) {
          return p256Double(p);
        } else {
          return p256Infinity();
        }
      } else {
        const h = al_mod((u2 - u1), pp);
        const r = al_mod((s2 - s1), pp);
        const hh = al_mod((h * h), pp);
        const hhh = al_mod((h * hh), pp);
        const v = al_mod((u1 * hh), pp);
        const nx = al_mod((((r * r) - hhh) - (2n * v)), pp);
        const ny = al_mod(((r * al_mod((v - nx), pp)) - (s1 * hhh)), pp);
        const nz = al_mod((h * (pz * qz)), pp);
        return makeP256point(al_str(nx), al_str(ny), al_str(nz));
      }
    }
  }

  /** Multiply a public P-256 point with double-and-add using a serialized scalar. */
  // local
  function p256MulLoop(kStr: string, p: P256Point, acc: P256Point): P256Point {
    const k = al_int(kStr);
    if ((k === 0n)) {
      return acc;
    } else {
      return p256MulLoop(al_str(al_div(k, 2n)), p256Double(p), ((al_mod(k, 2n) === 1n) ? p256Add(acc, p) : acc));
    }
  }

  /** Convert a non-infinity Jacobian x coordinate to serialized affine form. */
  // local
  function p256AffineX(p: P256Point): string {
    const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
    const zi = al_int(modPowLoop(al_str(al_mod(al_int(p256pointZ(p)), pp)), al_str((pp - 2n)), al_str(pp), "1"));
    const zi2 = al_mod((zi * zi), pp);
    return al_str(al_mod((al_int(p256pointX(p)) * zi2), pp));
  }

  /** Validate and decode an uncompressed SEC1 P-256 public point. */
  // local
  function p256DecodePublic(wire: string): P256Point | null {
    if (((!(al_len(wire) === 65n)) || (!(al_at(wire, 0n) === 4n)))) {
      return null;
    } else {
      const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
      const x = al_int(beToDecimalLoop(al_sub(wire, 1n, 33n), 0n, "0"));
      const y = al_int(beToDecimalLoop(al_sub(wire, 33n, 65n), 0n, "0"));
      if (((x >= pp) ||
        (y >= pp) ||
        (!(al_mod((y * y), pp) === al_mod(((((x * x) * x) - (3n * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291n), pp))))) {
        return null;
      } else {
        return makeP256point(al_str(x), al_str(y), "1");
      }
    }
  }

  /** Parse one canonical positive DER INTEGER and return its value and next offset. */
  // local
  function derPositiveInteger(s: string, off: bigint, end: bigint): [string, bigint] | null {
    if (((al_wrap((off + 2n)) > end) || (!(al_at(s, off) === 2n)))) {
      return null;
    } else {
      const n = al_at(s, al_wrap((off + 1n)));
      const start = al_wrap((off + 2n));
      const next = al_wrap((start + n));
      if (((n === 0n) ||
        (n >= 128n) ||
        (next > end) ||
        (!((al_at(s, start) & 128n) === 0n)) ||
        ((n > 1n) && (al_at(s, start) === 0n) && ((al_at(s, al_wrap((start + 1n))) & 128n) === 0n)))) {
        return null;
      } else {
        return cons(al_str(al_int(beToDecimalLoop(al_sub(s, start, next), 0n, "0"))), next);
      }
    }
  }

  /** Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s. */
  // local
  function ecdsaDerRs(sig: string): [string, string] | null {
    if (((al_len(sig) < 6n) ||
      (!(al_at(sig, 0n) === 48n)) ||
      (!(al_at(sig, 1n) === al_wrap((al_len(sig) - 2n)))) ||
      (al_len(sig) >= 128n))) {
      return null;
    } else {
      const r = derPositiveInteger(sig, 2n, al_len(sig));
      if ((r === null)) {
        return null;
      } else {
        const s = derPositiveInteger(sig, tail(r), al_len(sig));
        if (((s === null) || (!(tail(s) === al_len(sig))))) {
          return null;
        } else {
          return cons(head(r), head(s));
        }
      }
    }
  }

  /** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order). */
  export function ecdsaP256Verify(publicKey: string, msg: string, signature: string): boolean {
    const q = p256DecodePublic(publicKey);
    const rs = ecdsaDerRs(signature);
    if (((q === null) || (rs === null))) {
      return null;
    } else {
      const pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
      const r = al_int(head(rs));
      const s = al_int(tail(rs));
      if (((r <= 0n) || (r >= pn) || (s <= 0n) || (s >= pn))) {
        return null;
      } else {
        const w = al_int(modPowLoop(al_str(al_mod(s, pn)), al_str((pn - 2n)), al_str(pn), "1"));
        const z = al_int(beToDecimalLoop(sha256(msg), 0n, "0"));
        const u1 = al_mod((z * w), pn);
        const u2 = al_mod((r * w), pn);
        const g = makeP256point(
          "48439561293906451759052585252797914202762949526041747995844080717082404635286",
          "36134250956749795798585127919587881956611106672985015071877198253568414405109",
          "1"
        );
        const rpoint = p256Add(p256MulLoop(al_str(u1), g, p256Infinity()), p256MulLoop(al_str(u2), q, p256Infinity()));
        return (
          al_bool((!(al_int(p256pointZ(rpoint)) === 0n))) &&
          al_bool((al_mod(al_int(p256AffineX(rpoint)), pn) === r))
        );
      }
    }
  }

  /** The NIST P-256 base point G in Jacobian form. */
  // local
  function p256Generator(): P256Point {
    return makeP256point(
      "48439561293906451759052585252797914202762949526041747995844080717082404635286",
      "36134250956749795798585127919587881956611106672985015071877198253568414405109",
      "1"
    );
  }

  /**
   * Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
   * Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
   */
  // local
  function p256Ladder(kb: string, i: bigint, r0: P256Point, r1: P256Point): P256Point {
    if ((i < 0n)) {
      return r0;
    } else {
      const bit = ((al_at(kb, al_wrap((32n - (i >> 3n)))) >> ((i & 7n) & 63n)) & 1n);
      const sum_2 = p256Add(r0, r1);
      const dbl = p256Double(((bit === 1n) ? r1 : r0));
      if ((bit === 1n)) {
        return p256Ladder(kb, al_wrap((i - 1n)), sum_2, dbl);
      } else {
        return p256Ladder(kb, al_wrap((i - 1n)), dbl, sum_2);
      }
    }
  }

  /**
   * Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
   * congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
   */
  // local
  function p256MulBaseSecret(kb: string): P256Point {
    const pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
    const k1 = (al_int(beToDecimalLoop(kb, 0n, "0")) + pn);
    const k2 = (
      (k1 < 115792089237316195423570985008687907853269984665640564039457584007913129639936n)
        ? (k1 + pn)
        : k1
    );
    return p256Ladder(intStringToBeLoop(al_str(k2), 33n, null), 255n, p256Generator(), p256Double(p256Generator()));
  }

  /** Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime). */
  // local
  function p256EncodeAffine(p: P256Point): string {
    const pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
    const zi = al_int(modPowLoop(al_str(al_mod(al_int(p256pointZ(p)), pp)), al_str((pp - 2n)), al_str(pp), "1"));
    const zi2 = al_mod((zi * zi), pp);
    const zi3 = al_mod((zi2 * zi), pp);
    return (bytesByte(4n) + intStringToBeLoop(al_str(al_mod((al_int(p256pointX(p)) * zi2), pp)), 32n, null) + intStringToBeLoop(al_str(al_mod((al_int(p256pointY(p)) * zi3), pp)), 32n, null));
  }

  /** A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n. */
  // local
  function p256ScalarOk(d: string): boolean {
    return (
      (al_len(d) === 32n)
        ? (() => {
          const v = al_int(beToDecimalLoop(d, 0n, "0"));
          return (
            al_bool((v > 0n)) &&
            al_bool((v < 115792089210356248762697446949407573529996955224135760342422259061068512044369n))
          );
        })()
        : null
    );
  }

  /** Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range. */
  export function ecdsaP256PublicKey(privateKey: string): string | null {
    if ((!al_truthy(p256ScalarOk(privateKey)))) {
      return null;
    } else {
      return p256EncodeAffine(p256MulBaseSecret(privateKey));
    }
  }

  /** Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i). */
  // local
  function derUint32Bytes(v: string, i: bigint): string {
    if (((i < 31n) && (al_at(v, i) === 0n))) {
      return derUint32Bytes(v, al_wrap((i + 1n)));
    } else if ((al_at(v, i) >= 128n)) {
      return derWrap(2n, (bytesByte(0n) + al_sub(v, i, 32n)));
    } else {
      return derWrap(2n, al_sub(v, i, 32n));
    }
  }

  /** One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero. */
  // local
  function ecdsaP256SignWith(dBytes: string, zBytes: string, kb: string): string | null {
    const pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
    const d = al_int(beToDecimalLoop(dBytes, 0n, "0"));
    const z = al_int(beToDecimalLoop(zBytes, 0n, "0"));
    const k = al_int(beToDecimalLoop(kb, 0n, "0"));
    const r = al_mod(al_int(p256AffineX(p256MulBaseSecret(kb))), pn);
    const s = al_mod((al_int(modPowLoop(al_str(al_mod(k, pn)), al_str((pn - 2n)), al_str(pn), "1")) * (z + (r * d))), pn);
    if (((r === 0n) || (s === 0n))) {
      return null;
    } else {
      return derSeq((derUint32Bytes(intStringToBeLoop(al_str(r), 32n, null), 0n) + derUint32Bytes(intStringToBeLoop(al_str(s), 32n, null), 0n)));
    }
  }

  /**
   * RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
   * nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
   */
  // local
  function ecdsaRfc6979Loop(d: string, z: string, kk: string, v0: string, tries: bigint): string | null {
    if ((tries <= 0n)) {
      return null;
    } else {
      const v = hmacSha256(kk, v0);
      const sig = (al_truthy(p256ScalarOk(v)) ? ecdsaP256SignWith(d, z, v) : null);
      if ((!(sig === null))) {
        return sig;
      } else {
        const kk2 = hmacSha256(kk, (v + bytesByte(0n)));
        return ecdsaRfc6979Loop(d, z, kk2, hmacSha256(kk2, v), al_wrap((tries - 1n)));
      }
    }
  }

  /**
   * Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
   * outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
   */
  export function ecdsaP256Sign(privateKey: string, msg: string): string | null {
    if ((!al_truthy(p256ScalarOk(privateKey)))) {
      return null;
    } else {
      const h1 = intStringToBeLoop(al_str(al_mod(al_int(beToDecimalLoop(sha256(msg), 0n, "0")), 115792089210356248762697446949407573529996955224135760342422259061068512044369n)), 32n, null);
      const one = bytesU64(72340172838076673n);
      const v0 = (one + one + one + one);
      const k1 = hmacSha256(zeroBytes(32n), (v0 + bytesByte(0n) + privateKey + h1));
      const v1 = hmacSha256(k1, v0);
      const k2 = hmacSha256(k1, (v1 + bytesByte(1n) + privateKey + h1));
      return ecdsaRfc6979Loop(privateKey, h1, k2, hmacSha256(k2, v1), 64n);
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
                al_equal(al_sub(der, al_wrap((nth(1n, bits) + 1n)), nth(2n, bits)), ecdsaP256PublicKey(d))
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
   * (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
   */
  export function acrTlsParseEcKey(pem: string): [string, string] | null {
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

  /** Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced. */
  // local
  function mgf1Loop(seed: string, maskLen: bigint, counter: bigint, acc: string): string {
    if ((al_len(acc) >= maskLen)) {
      return al_sub(acc, 0n, maskLen);
    } else {
      return mgf1Loop(seed, maskLen, al_wrap((counter + 1n)), (acc + sha256((seed + bytesU32Be(counter)))));
    }
  }

  /** MGF1 with SHA-256. */
  // local
  function mgf1Sha256(seed: string, maskLen: bigint): string {
    return mgf1Loop(seed, maskLen, 0n, "");
  }

  /** Require a run of zero bytes followed by the PSS 0x01 delimiter. */
  // local
  function pssDbPrefixOk(db: string, i: bigint, one: bigint): boolean {
    if ((i === one)) {
      return al_bool((al_at(db, i) === 1n));
    } else if ((!(al_at(db, i) === 0n))) {
      return null;
    } else {
      return pssDbPrefixOk(db, al_wrap((i + 1n)), one);
    }
  }

  /** Recover a fixed-width RSA encoded message after checking signature range. */
  // local
  function rsaRecover(modulus: string, exponent: bigint, signature: string): string | null {
    const n = al_int(beToDecimalLoop(modulus, 0n, "0"));
    const s = al_int(beToDecimalLoop(signature, 0n, "0"));
    const k = al_len(modulus);
    if (((k < 256n) ||
      (k > 512n) ||
      (!(al_len(signature) === k)) ||
      (exponent <= 1n) ||
      ((exponent & 1n) === 0n) ||
      (s >= n) ||
      (n === 0n) ||
      (al_mod(n, 2n) === 0n) ||
      (!((al_at(modulus, 0n) & 128n) === 128n)))) {
      return null;
    } else {
      return intStringToBeLoop(modPowLoop(al_str(al_mod(s, n)), al_str(exponent), al_str(n), "1"), k, null);
    }
  }

  /** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
  export function rsaPssSha256Verify(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    const em = rsaRecover(modulus, exponent, signature);
    if ((em === null)) {
      return null;
    } else {
      const emLen = al_len(em);
      const emBits = al_wrap((intBitLength(beToDecimalLoop(modulus, 0n, "0"), 0n) - 1n));
      const unused = al_wrap((al_wrap((emLen * 8n)) - emBits));
      const dbLen = al_wrap((emLen - 33n));
      if (((dbLen <= 32n) ||
        (unused < 1n) ||
        (unused > 8n) ||
        (!(al_at(em, al_wrap((emLen - 1n))) === 188n)))) {
        return null;
      } else {
        const masked = al_sub(em, 0n, dbLen);
        const h = al_sub(em, dbLen, al_wrap((emLen - 1n)));
        const mask = mgf1Sha256(h, dbLen);
        const db0 = bytesXor(masked, mask);
        const topMask = (255n >> (unused & 63n));
        const db = (bytesByte((al_at(db0, 0n) & topMask)) + al_sub(db0, 1n, dbLen));
        const one = al_wrap((dbLen - 33n));
        const salt = al_sub(db, al_wrap((dbLen - 32n)), dbLen);
        const hp = sha256((zeroBytes(8n) + sha256(msg) + salt));
        return (
          ((al_at(masked, 0n) & (topMask ^ 255n)) === 0n)
            ? (al_truthy(pssDbPrefixOk(db, 0n, one)) ? bytesCtEq(h, hp) : null)
            : null
        );
      }
    }
  }

  /** Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block. */
  export function rsaPkcs1Sha256Verify(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    const em = rsaRecover(modulus, exponent, signature);
    const prefix = (bytesByte(48n) + bytesByte(49n) + bytesByte(48n) + bytesByte(13n) + bytesByte(6n) + bytesByte(9n) + bytesByte(96n) + bytesByte(134n) + bytesByte(72n) + bytesByte(1n) + bytesByte(101n) + bytesByte(3n) + bytesByte(4n) + bytesByte(2n) + bytesByte(1n) + bytesByte(5n) + bytesByte(0n) + bytesByte(4n) + bytesByte(32n));
    if ((em === null)) {
      return null;
    } else {
      const tail_2 = (prefix + sha256(msg));
      const sep = al_wrap((al_len(em) - al_len(tail_2)));
      const psEnd = al_wrap((sep - 1n));
      return (
        (psEnd >= 10n)
          ? (
            (al_at(em, 0n) === 0n)
              ? (
                (al_at(em, 1n) === 1n)
                  ? (
                    al_truthy(rsaPkcsPaddingOk(em, 2n, psEnd))
                      ? ((al_at(em, psEnd) === 0n) ? bytesCtEq(al_sub(em, sep, al_len(em)), tail_2) : null)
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

  /** Check every PKCS1 v1.5 padding byte is 0xff. */
  // local
  function rsaPkcsPaddingOk(em: string, i: bigint, end: bigint): boolean {
    return (
      (i >= end)
        ? true
        : ((al_at(em, i) === 255n) ? rsaPkcsPaddingOk(em, al_wrap((i + 1n)), end) : null)
    );
  }

  /** DER encode length. */
  // local
  function derLength(n: bigint): string {
    if ((n < 128n)) {
      return bytesByte(n);
    } else if ((n < 256n)) {
      return (bytesByte(129n) + bytesByte(n));
    } else {
      return (bytesByte(130n) + bytesU16Be(n));
    }
  }

  /** DER wrap content with tag. */
  // local
  function derWrap(tag: bigint, content: string): string {
    return (bytesByte(tag) + derLength(al_len(content)) + content);
  }

  /** DER SEQUENCE. */
  // local
  function derSeq(content: string): string {
    return derWrap(48n, content);
  }

  /** DER BIT STRING with 0 unused bits. */
  // local
  function derBitstring(content: string): string {
    return derWrap(3n, (bytesByte(0n) + content));
  }

  /** Ed25519 OID: 1.3.101.112. */
  // local
  function ed25519Oid(): string {
    return (bytesByte(6n) + bytesByte(3n) + bytesByte(43n) + bytesByte(101n) + bytesByte(112n));
  }

  /** Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed). */
  /** @caps !fs-ro */
  export function acrTlsSelfSignedCert(): [string, string] {
    const seed = random32();
    const pub = ed25519Pubkey(seed);
    const version = derWrap(160n, derWrap(2n, bytesByte(2n)));
    const serial = derWrap(2n, bytesByte(1n));
    const sigAlg = derSeq(ed25519Oid());
    const cnOid = (bytesByte(85n) + bytesByte(4n) + bytesByte(3n));
    const issuer = derSeq(derWrap(49n, derSeq((derWrap(6n, cnOid) + derWrap(12n, "alien")))));
    const validity = derSeq((derWrap(23n, "240101000000Z") + derWrap(23n, "340101000000Z")));
    const spki = derSeq((derSeq(ed25519Oid()) + derBitstring(pub)));
    const tbs = derSeq((version + serial + sigAlg + issuer + validity + issuer + spki));
    const sig = ed25519Sign(seed, tbs);
    const cert = derSeq((tbs + sigAlg + derBitstring(sig)));
    return cons(cert, seed);
  }

  /** Record tuple preserves the exact transmitted header for AEAD additional data. */
  export type TLSRecord = [bigint, string, string];

  /**
   * Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865 or
   * 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
   */
  export interface TLSMeta {
    readonly updateOwed: boolean;
    readonly cipher: bigint;
    readonly alpn: string;
    readonly peerCert: string;
  }

  /**
   * Opaque application traffic state; use only the latest returned state for each socket. It keeps
   * both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
   * interface: lib/acr_http.aln and tests match all 11 positions to read fd.
   */
  export interface TLSConnection {
    readonly fd: bigint;
    readonly client: boolean;
    readonly cKey: string;
    readonly cIv: string;
    readonly sKey: string;
    readonly sIv: string;
    readonly cSeq: Word64;
    readonly sSeq: Word64;
    readonly cSecret: string;
    readonly sSecret: string;
    readonly meta: TLSMeta;
  }

  /**
   * Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
   * suites in preference order, offered ALPN protocols, and the optional mTLS chain and signing key.
   */
  export interface TLSClientCfg {
    readonly sni: string;
    readonly pin: string;
    readonly caPem: string;
    readonly requireCa: boolean;
    readonly ciphers: readonly bigint[];
    readonly alpn: readonly string[];
    readonly certChain: readonly string[];
    readonly key: string;
    readonly keyKind: string;
  }

  /**
   * Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
   * server preference order, client trust anchors (non-empty requests a client certificate), whether a
   * client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
   */
  export interface TLSServerCfg {
    readonly chain: readonly string[];
    readonly key: string;
    readonly keyKind: string;
    readonly alpn: readonly string[];
    readonly clientRoots: readonly X509Certificate[];
    readonly requireClient: boolean;
    readonly cipherPref: bigint;
  }

  /**
   * Parsed ClientHello: X25519 share ("" asks for a retry), legacy session ID, supported offered suites in
   * client order, offered ALPN protocols, and the raw signature_algorithms extension.
   */
  export type TLSHello = [string, string, readonly bigint[], readonly string[], string];

  /** One reassembled handshake message, unconsumed data, and the next record sequence number. */
  export type TLSHandshake = [string, string, Word64];

  /** Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1. */
  export type TLSPostHs = [readonly string[], readonly string[], bigint, bigint];

  /** Build one record header, shared by framing and AEAD. */
  // local
  function tlsHeader(ct: bigint, n: bigint): string {
    return (bytesByte(ct) + bytesByte(3n) + bytesByte(3n) + bytesU16Be(n));
  }

  /** Write a bounded nonempty TLSPlaintext record. */
  // local
  /** @caps !io */
  function tlsWriteRecord(fd: bigint, ct: bigint, body: string): bigint | null {
    if (((al_len(body) === 0n) || (al_len(body) > 16384n))) {
      return null;
    } else {
      return acrTcpWrite(fd, (tlsHeader(ct, al_len(body)) + body), 10000n);
    }
  }

  /** Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping. */
  // local
  function tlsSeqOk(seq: Word64): boolean {
    return al_bool((!((word64Hi(seq) === 4294967295n) && (word64Lo(seq) === 4294967295n))));
  }

  /** Advance one record after checking the sequence is not exhausted. */
  // local
  function tlsSeqNext(seq: Word64): Word64 {
    return word64Add(seq, makeWord64(0n, 1n));
  }

  /** The first record at each encryption level uses the all-zero sequence number. */
  // local
  function tlsSeqZero(): Word64 {
    return makeWord64(0n, 0n);
  }

  /** XOR the 96-bit IV with four zero bytes followed by the network-order sequence number. */
  // local
  function tlsNonce(iv: string, seq: Word64): string {
    return bytesXor(iv, (bytesU32(0n) + word64Be(seq)));
  }

  /** Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header. */
  // local
  /** @caps !io */
  function tlsWriteEnc(fd: bigint, key: string, iv: string, seq: Word64, ct: bigint, body: string): bigint | null {
    if (((!al_truthy(tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
      return null;
    } else {
      const inner = (body + bytesByte(ct));
      const aad = tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
      const encrypted = tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner);
      return acrTcpWrite(fd, (aad + encrypted), 10000n);
    }
  }

  /** Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day). */
  // local
  /** @caps !io */
  function tlsDeadline(timeoutMs: bigint): bigint {
    if ((timeoutMs < 0n)) {
      return -1n;
    } else {
      return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
    }
  }

  /**
   * Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
   * attempt that only consumes bytes already received), otherwise at least 1.
   */
  // local
  /** @caps !io */
  function tlsMsLeft(deadline: bigint): bigint {
    if ((deadline < 0n)) {
      return -1n;
    } else {
      const left = al_wrap((deadline - sysTimeNs()));
      if ((left <= 0n)) {
        return 0n;
      } else {
        return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
      }
    }
  }

  /**
   * Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
   * peer that trickles bytes cannot keep the read alive past it.
   */
  // local
  /** @caps !io */
  function tcpReadExactLoop(fd: bigint, remaining: bigint, deadline: bigint, acc: readonly string[]): string | null {
    if ((remaining <= 0n)) {
      return bytesConcat(reverse(acc));
    } else {
      const chunk = acrTcpRead(fd, remaining, tlsMsLeft(deadline));
      if (((chunk === null) || al_equal(chunk, ""))) {
        return null;
      } else {
        return tcpReadExactLoop(fd, al_wrap((remaining - al_len(chunk))), deadline, cons(chunk, acc));
      }
    }
  }

  /** Check the framing bounds before allocating or reading an untrusted record body. */
  // local
  function tlsRecordHeaderOk(hdr: string): boolean {
    if ((!(al_len(hdr) === 5n))) {
      return null;
    } else {
      const ct = al_at(hdr, 0n);
      const n = u16BeAt(hdr, 3n);
      if ((ct === 20n)) {
        return al_bool((n === 1n));
      } else if ((ct === 21n)) {
        return al_bool((n === 2n));
      } else if ((ct === 22n)) {
        return (al_bool((n > 0n)) && al_bool((n <= 16384n)));
      } else if ((ct === 23n)) {
        return (al_bool((u16BeAt(hdr, 1n) === 771n)) && (al_bool((n >= 17n)) && al_bool((n <= 16640n))));
      } else {
        return null;
      }
    }
  }

  /** Read exactly one bounded record before deadline, retaining the original five header bytes. */
  // local
  /** @caps !io */
  function tlsReadRecord(fd: bigint, deadline: bigint): TLSRecord | null {
    const hdr = tcpReadExactLoop(fd, 5n, deadline, null);
    if (((hdr === null) || (!al_truthy(tlsRecordHeaderOk(hdr))))) {
      return null;
    } else {
      const body = tcpReadExactLoop(fd, u16BeAt(hdr, 3n), deadline, null);
      if ((body === null)) {
        return null;
      } else {
        return [al_at(hdr, 0n), hdr, body];
      }
    }
  }

  /** Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid. */
  // local
  function tlsStripInner(inner: string, i: bigint): [bigint, string] | null {
    if ((i < 0n)) {
      return null;
    } else {
      const ct = al_at(inner, i);
      if ((ct === 0n)) {
        return tlsStripInner(inner, al_wrap((i - 1n)));
      } else if (((i > 16384n) || ((!(ct === 23n)) && (i === 0n)))) {
        return null;
      } else if (((ct === 21n) || (ct === 22n) || (ct === 23n))) {
        return cons(ct, al_sub(inner, 0n, i));
      } else {
        return null;
      }
    }
  }

  /**
   * Authenticate and decode one encrypted record, including its exact wire header.
   * Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
   * tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
   */
  // local
  function tlsDecryptRecord(rec: TLSRecord, key: string, iv: string, seq: Word64): [bigint, string] | null {
    if (((!(al_at(rec, 0n) === 23n)) || (!al_truthy(tlsSeqOk(seq))))) {
      return null;
    } else {
      const inner = tlsAeadDecrypt(key, tlsNonce(iv, seq), al_at(rec, 1n), al_at(rec, 2n));
      if (((inner === null) || (al_len(inner) > 16624n))) {
        return null;
      } else {
        return tlsStripInner(inner, al_wrap((al_len(inner) - 1n)));
      }
    }
  }

  /** Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only. */
  // local
  function tlsDummyCcs(rec: TLSRecord): boolean {
    return (al_bool((al_at(rec, 0n) === 20n)) && al_bool((al_at(al_at(rec, 2n), 0n) === 1n)));
  }

  /**
   * Read one handshake fragment under the current traffic keys (empty key means plaintext).
   * When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
   */
  // local
  /** @caps !io */
  function tlsReadHsFragment(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, allowCcs: boolean): [Word64, string] | null {
    const rec = tlsReadRecord(fd, deadline);
    if ((rec === null)) {
      return null;
    } else if ((al_truthy(allowCcs) && al_truthy(tlsDummyCcs(rec)))) {
      return tlsReadHsFragment(fd, deadline, key, iv, seq, null);
    } else if (al_equal(key, "")) {
      if ((al_at(rec, 0n) === 22n)) {
        return cons(seq, al_at(rec, 2n));
      } else {
        return null;
      }
    } else {
      const dec = tlsDecryptRecord(rec, key, iv, seq);
      if (((!(dec === null)) && (head(dec) === 22n))) {
        return cons(tlsSeqNext(seq), tail(dec));
      } else {
        return null;
      }
    }
  }

  /**
   * Gather a known-length handshake body, copying all fragments only once at completion.
   * Disallows interleaved CCS records mid-message.
   */
  // local
  /** @caps !io */
  function tlsGatherHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, want: bigint, acc: readonly string[]): TLSHandshake | null {
    const part = tlsReadHsFragment(fd, deadline, key, iv, seq, null);
    if ((part === null)) {
      return null;
    } else {
      const seq_2 = head(part);
      const body = tail(part);
      const n = al_len(body);
      if ((n < want)) {
        return tlsGatherHs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc));
      } else {
        return [bytesConcat(reverse(cons(al_sub(body, 0n, want), acc))), al_sub(body, want, n), seq_2];
      }
    }
  }

  /** Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11). */
  // local
  function tlsHsTypeOk(got: bigint, want: bigint): boolean {
    return (
      al_bool((got === want)) ||
      (al_bool((want === 1311n)) && (al_bool((got === 13n)) || al_bool((got === 11n))))
    );
  }

  /**
   * Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
   * Only allows a single dummy CCS before the first byte of the expected message.
   */
  // local
  /** @caps !io */
  function tlsReadHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, buf: string, expectedType: bigint, allowCcs: boolean): TLSHandshake | null {
    const n = al_len(buf);
    if (((n > 0n) && (!(al_truthy(tlsHsTypeOk(al_at(buf, 0n), expectedType)))))) {
      return null;
    } else if ((n < 4n)) {
      const part = tlsReadHsFragment(fd, deadline, key, iv, seq, (al_truthy(allowCcs) ? al_bool((n === 0n)) : null));
      if ((part === null)) {
        return null;
      } else {
        return tlsReadHs(fd, deadline, key, iv, head(part), (buf + tail(part)), expectedType, null);
      }
    } else {
      const end = al_wrap((4n + u24BeAt(buf, 1n)));
      if ((end > 262144n)) {
        return null;
      } else if ((n >= end)) {
        return [al_sub(buf, 0n, end), al_sub(buf, end, n), seq];
      } else {
        return tlsGatherHs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf]);
      }
    }
  }

  /** Bound an outgoing record to at most 16 KiB of source bytes. */
  // local
  function tlsChunkEnd(data: string, off: bigint): bigint {
    const end = al_wrap((off + 16384n));
    if ((end < al_len(data))) {
      return end;
    } else {
      return al_len(data);
    }
  }

  /** Send a handshake message in one or more encrypted TLS records, returning the next sequence. */
  // local
  /** @caps !io */
  function tlsWriteHs(fd: bigint, key: string, iv: string, seq: Word64, msg: string, off: bigint): Word64 | null {
    if ((off === al_len(msg))) {
      return seq;
    } else {
      const end = tlsChunkEnd(msg, off);
      if ((tlsWriteEnc(fd, key, iv, seq, 22n, al_sub(msg, off, end)) === null)) {
        return null;
      } else {
        return tlsWriteHs(fd, key, iv, tlsSeqNext(seq), msg, end);
      }
    }
  }

  /** Close an unsuccessful handshake exactly once and return failure to its owner. */
  // local
  /** @caps !io */
  function tlsAbort<R>(fd: bigint): R | null {
    acrTcpClose(fd);
    return null;
  }

  /** Encode u16 identifiers in order. */
  // local
  function tlsU16List(ids: readonly bigint[], acc: readonly string[]): string {
    if ((ids === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return tlsU16List(tail(ids), cons(bytesU16Be(head(ids)), acc));
    }
  }

  /** A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries. */
  // local
  function tlsAlpnCsvOk(s: string, off: bigint): boolean {
    return (
      (al_len(s) === 0n)
        ? true
        : (() => {
          const comma = bytesFindByte(s, off, 44n);
          const stop = ((comma < 0n) ? al_len(s) : comma);
          const n = al_wrap((stop - off));
          return (
            (n > 0n)
              ? ((n <= 255n) ? ((comma < 0n) ? true : tlsAlpnCsvOk(s, al_wrap((comma + 1n)))) : null)
              : null
          );
        })()
    );
  }

  /** Split a validated comma-separated ALPN option into protocol names in order. */
  // local
  function tlsAlpnCsv(s: string, off: bigint, acc: readonly string[]): readonly string[] {
    if ((al_len(s) === 0n)) {
      return null;
    } else {
      const comma = bytesFindByte(s, off, 44n);
      if ((comma < 0n)) {
        return reverse(cons(al_sub(s, off, al_len(s)), acc));
      } else {
        return tlsAlpnCsv(s, al_wrap((comma + 1n)), cons(al_sub(s, off, comma), acc));
      }
    }
  }

  /** RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes. */
  // local
  function tlsAlpnWire(names: readonly string[], acc: readonly string[]): string {
    if ((names === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return tlsAlpnWire(tail(names), cons((bytesByte(al_len(head(names))) + head(names)), acc));
    }
  }

  /** The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty. */
  // local
  function tlsAlpnExt(names: readonly string[]): string {
    if ((names === null)) {
      return "";
    } else {
      const body = tlsAlpnWire(names, null);
      return (bytesU16Be(16n) + bytesU16Be(al_wrap((2n + al_len(body)))) + bytesU16Be(al_len(body)) + body);
    }
  }

  /** Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector. */
  // local
  function tlsAlpnNames(s: string, off: bigint, end: bigint, acc: readonly string[]): readonly string[] | null {
    if ((off === end)) {
      return reverse(acc);
    } else {
      const n = al_at(s, off);
      const next = al_wrap((al_wrap((off + 1n)) + n));
      if (((n === 0n) || (next > end))) {
        return null;
      } else {
        return tlsAlpnNames(s, next, end, cons(al_sub(s, al_wrap((off + 1n)), next), acc));
      }
    }
  }

  /** Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil. */
  // local
  function tlsAlpnParse(body: string): readonly string[] | null {
    const n = al_len(body);
    if (((n < 3n) || (!(u16BeAt(body, 0n) === al_wrap((n - 2n)))))) {
      return null;
    } else {
      return tlsAlpnNames(body, 2n, n, null);
    }
  }

  /** Exact string membership. */
  // local
  function strMember(x: string, xs: readonly string[]): boolean {
    return ((!(xs === null)) ? (al_equal(x, head(xs)) ? true : strMember(x, tail(xs))) : null);
  }

  /** RFC 7301 server selection: the first server protocol the client also offered, else "". */
  // local
  function tlsAlpnSelect(server: readonly string[], client: readonly string[]): string {
    if ((server === null)) {
      return "";
    } else if (al_truthy(strMember(head(server), client))) {
      return head(server);
    } else {
      return tlsAlpnSelect(tail(server), client);
    }
  }

  /**
   * Build ClientHello offering ciphers in preference order and ALPN names, omitting RFC 6066 SNI for
   * empty or IP-literal hosts.
   */
  // local
  function tlsBuildClientHello(random: string, pubKey: string, sniHost: string, cipherIds: readonly bigint[], alpn: readonly string[]): string {
    const ciphers = (bytesU16Be(al_wrap((2n * al_len(cipherIds)))) + tlsU16List(cipherIds, null));
    const comp = (bytesByte(1n) + bytesByte(0n));
    const extVer = (bytesU16Be(43n) + bytesU16Be(3n) + bytesByte(2n) + bytesByte(3n) + bytesByte(4n));
    const extGrp = (bytesU16Be(10n) + bytesU16Be(4n) + bytesU16Be(2n) + bytesU16Be(29n));
    const extSig = (bytesU16Be(13n) + bytesU16Be(8n) + bytesU16Be(6n) + bytesByte(8n) + bytesByte(7n) + bytesByte(4n) + bytesByte(3n) + bytesByte(8n) + bytesByte(4n));
    const ke = (bytesU16Be(29n) + bytesU16Be(32n) + pubKey);
    const extKs = (bytesU16Be(51n) + bytesU16Be(al_wrap((2n + al_len(ke)))) + bytesU16Be(al_len(ke)) + ke);
    const extSni = (
      ((al_len(sniHost) === 0n) || al_truthy(hostnameIpLiteral(sniHost)))
        ? ""
        : (() => {
          const sniE = (bytesByte(0n) + bytesU16Be(al_len(sniHost)) + sniHost);
          return (bytesU16Be(0n) + bytesU16Be(al_wrap((2n + al_len(sniE)))) + bytesU16Be(al_len(sniE)) + sniE);
        })()
    );
    const exts = (extSni + extVer + extGrp + extSig + extKs + tlsAlpnExt(alpn));
    const chBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(0n) + ciphers + comp + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(1n) + bytesU24Be(al_len(chBody)) + chBody);
  }

  /** Build ServerHello selecting cipher. */
  // local
  function tlsBuildServerHello(random: string, pubKey: string, sessionId: string, cipher: bigint): string {
    const extVer = (bytesU16Be(43n) + bytesU16Be(2n) + bytesByte(3n) + bytesByte(4n));
    const extKs = (bytesU16Be(51n) + bytesU16Be(36n) + bytesU16Be(29n) + bytesU16Be(32n) + pubKey);
    const exts = (extVer + extKs);
    const shBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(al_len(sessionId)) + sessionId + bytesU16Be(cipher) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(2n) + bytesU24Be(al_len(shBody)) + shBody);
  }

  /** Parse a vector of TLS extensions into a duplicate-free map of its raw contents. */
  // local
  function tlsExtensions(s: string, off: bigint, end: bigint, out: ReadonlyMap<bigint, string>): ReadonlyMap<bigint, string> | null {
    if ((off === end)) {
      return out;
    } else if ((al_wrap((off + 4n)) > end)) {
      return null;
    } else {
      const tag = u16BeAt(s, off);
      const start = al_wrap((off + 4n));
      const next = al_wrap((start + u16BeAt(s, al_wrap((off + 2n)))));
      if (((next > end) || out.has(tag))) {
        return null;
      } else {
        return tlsExtensions(s, next, end, mapPut(out, tag, al_sub(s, start, next)));
      }
    }
  }

  /** Read the extension vector only when it consumes the remainder of the enclosing message. */
  // local
  function tlsExtAt(s: string, off: bigint): ReadonlyMap<bigint, string> | null {
    const start = al_wrap((off + 2n));
    if (((start > al_len(s)) || (!(u16BeAt(s, off) === al_wrap((al_len(s) - start)))))) {
      return null;
    } else {
      return tlsExtensions(s, start, al_len(s), new Map());
    }
  }

  /** Scan aligned big-endian identifiers in a vector that has already been bounds checked. */
  // local
  function tlsU16Member(s: string, off: bigint, end: bigint, code: bigint): boolean {
    return (
      (off < end)
        ? ((u16BeAt(s, off) === code) ? true : tlsU16Member(s, al_wrap((off + 2n)), end, code))
        : null
    );
  }

  /** Validate a one- or two-byte length prefixed vector of identifiers and check membership. */
  // local
  function tlsIdOffered(wire: string, prefix: bigint, id: bigint): boolean {
    const n = al_len(wire);
    return (
      (n >= al_wrap((prefix + 2n)))
        ? (
          ((al_wrap((n - prefix)) & 1n) === 0n)
            ? (
              (((prefix === 1n) ? al_at(wire, 0n) : u16BeAt(wire, 0n)) === al_wrap((n - prefix)))
                ? tlsU16Member(wire, prefix, n, id)
                : null
            )
            : null
        )
        : null
    );
  }

  /**
   * Select a correctly sized X25519 share only after validating the entire key_share vector.
   * A well-formed vector without an X25519 entry yields "", which the server answers with HelloRetryRequest.
   */
  // local
  function tlsChShare(s: string, off: bigint, pub: string, seen: ReadonlyMap<bigint, boolean>): string | null {
    const end = al_len(s);
    const start = al_wrap((off + 4n));
    if ((off === end)) {
      return pub;
    } else if ((start > end)) {
      return null;
    } else {
      const group = u16BeAt(s, off);
      const n = u16BeAt(s, al_wrap((off + 2n)));
      const next = al_wrap((start + n));
      if (((next > end) || (n === 0n) || seen.has(group) || ((group === 29n) && (!(n === 32n))))) {
        return null;
      } else {
        return tlsChShare(s, next, ((group === 29n) ? al_sub(s, start, next) : pub), mapPut(seen, group, true));
      }
    }
  }

  /** Collect the supported suites (0x1301 AES-128-GCM, 0x1303 ChaCha20-Poly1305) in client order. */
  // local
  function tlsSupportedSuites(s: string, off: bigint, end: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((off >= end)) {
      return reverse(acc);
    } else {
      const id = u16BeAt(s, off);
      return tlsSupportedSuites(s, al_wrap((off + 2n)), end, (
        (((id === 4865n) || (id === 4867n)) && (!(al_truthy(i64Member(id, acc)))))
          ? cons(id, acc)
          : acc
      ));
    }
  }

  /** Fixnum membership. */
  // local
  function i64Member(x: bigint, xs: readonly bigint[]): boolean {
    return ((!(xs === null)) ? ((x === head(xs)) ? true : i64Member(x, tail(xs))) : null);
  }

  /**
   * Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
   * The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
   * A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
   * vector, rejects the hello; the caller checks the offered schemes against its key.
   */
  // local
  function tlsParseClientHello(ch: string): TLSHello | null {
    if (((al_len(ch) < 45n) || (!(u16BeAt(ch, 4n) === 771n)))) {
      return null;
    } else {
      const sidLen = al_at(ch, 38n);
      const off = al_wrap((39n + sidLen));
      const csStart = al_wrap((off + 2n));
      if (((sidLen > 32n) || (csStart > al_len(ch)))) {
        return null;
      } else {
        const csLen = u16BeAt(ch, off);
        const cm = al_wrap((csStart + csLen));
        const suites = ((cm > al_len(ch)) ? null : tlsSupportedSuites(ch, csStart, cm, null));
        if (((csLen < 2n) ||
          ((csLen & 1n) === 1n) ||
          (al_wrap((cm + 4n)) > al_len(ch)) ||
          (suites === null) ||
          (!(u16BeAt(ch, cm) === 256n)))) {
          return null;
        } else {
          const ext = tlsExtAt(ch, al_wrap((cm + 2n)));
          if (((ext === null) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 43n, ""), 1n, 772n)))) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 10n, ""), 2n, 29n)))) ||
            (!(al_truthy(tlsSigalgsOk(al_map_get_or(ext, 13n, ""))))))) {
            return null;
          } else {
            const shares = al_map_get_or(ext, 51n, "");
            const pub = (
              ((al_len(shares) >= 2n) && (u16BeAt(shares, 0n) === al_wrap((al_len(shares) - 2n))))
                ? tlsChShare(shares, 2n, "", new Map())
                : null
            );
            const alpn = (ext.has(16n) ? tlsAlpnParse(ext.get(16n)) : null);
            if (((pub === null) || (ext.has(16n) && (alpn === null)))) {
              return null;
            } else {
              return [pub, al_sub(ch, 39n, off), suites, alpn, ext.get(13n)];
            }
          }
        }
      }
    }
  }

  /** A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body. */
  // local
  function tlsSigalgsOk(body: string): boolean {
    const n = al_len(body);
    return (
      al_bool((n >= 4n)) &&
      (al_bool(((n & 1n) === 0n)) && al_bool((u16BeAt(body, 0n) === al_wrap((n - 2n)))))
    );
  }

  /** The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256 or ed25519. */
  // local
  function tlsKeyScheme(kind: string): bigint {
    if (al_eq(kind, sym("p256"))) {
      return 1027n;
    } else {
      return 2055n;
    }
  }

  /** RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest"). */
  // local
  function tlsHrrRandom(): string {
    return bytesConcat(
      [
        bytesByte(207n),
        bytesByte(33n),
        bytesByte(173n),
        bytesByte(116n),
        bytesByte(229n),
        bytesByte(154n),
        bytesByte(97n),
        bytesByte(17n),
        bytesByte(190n),
        bytesByte(29n),
        bytesByte(140n),
        bytesByte(2n),
        bytesByte(30n),
        bytesByte(101n),
        bytesByte(184n),
        bytesByte(145n),
        bytesByte(194n),
        bytesByte(162n),
        bytesByte(17n),
        bytesByte(22n),
        bytesByte(122n),
        bytesByte(187n),
        bytesByte(140n),
        bytesByte(94n),
        bytesByte(7n),
        bytesByte(158n),
        bytesByte(9n),
        bytesByte(226n),
        bytesByte(200n),
        bytesByte(168n),
        bytesByte(51n),
        bytesByte(156n)
      ]
    );
  }

  /**
   * Build a HelloRetryRequest (RFC 8446 4.1.4) that selects X25519 and echoes the legacy session ID.
   * Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
   * The suite is the one the ServerHello will repeat.
   */
  // local
  function tlsBuildHrr(sessionId: string, cipher: bigint): string {
    const exts = (bytesU16Be(43n) + bytesU16Be(2n) + bytesU16Be(772n) + bytesU16Be(51n) + bytesU16Be(2n) + bytesU16Be(29n));
    const body = (bytesU16Be(771n) + tlsHrrRandom() + bytesByte(al_len(sessionId)) + sessionId + bytesU16Be(cipher) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(2n) + bytesU24Be(al_len(body)) + body);
  }

  /** Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels. */
  // local
  function tlsShRandomOk(sh: string): boolean {
    const rand = al_sub(sh, 6n, 38n);
    const tail8 = al_sub(sh, 30n, 38n);
    return (
      al_bool((!(al_equal(rand, tlsHrrRandom())))) &&
      (
        al_bool((!(al_equal(tail8, ("DOWNGRD" + bytesByte(1n)))))) &&
        al_bool((!(al_equal(tail8, ("DOWNGRD" + bytesByte(0n))))))
      )
    );
  }

  /**
   * Require the offered TLS version, one of the offered suites, group, and valid random; this client sent
   * an empty legacy session ID. Returns (cons suite server-share).
   */
  // local
  function tlsParseServerHello(sh: string, offered: readonly bigint[]): [bigint, string] | null {
    if (((al_len(sh) < 44n) ||
      (!(u16BeAt(sh, 4n) === 771n)) ||
      (!(al_at(sh, 38n) === 0n)) ||
      (!(al_truthy(i64Member(u16BeAt(sh, 39n), offered)))) ||
      (!(al_at(sh, 41n) === 0n)) ||
      (!al_truthy(tlsShRandomOk(sh))))) {
      return null;
    } else {
      const ext = tlsExtAt(sh, 42n);
      if (((ext === null) ||
        (!(al_len(ext) === 2n)) ||
        (!(al_equal(al_map_get_or(ext, 43n, ""), bytesU16Be(772n)))))) {
        return null;
      } else {
        const share = al_map_get_or(ext, 51n, "");
        if (((al_len(share) === 36n) && (u16BeAt(share, 0n) === 29n) && (u16BeAt(share, 2n) === 32n))) {
          return cons(u16BeAt(sh, 39n), al_sub(share, 4n, 36n));
        } else {
          return null;
        }
      }
    }
  }

  /** Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes. */
  // local
  function tlsSharedSecret(priv: string, peer: string): string | null {
    const shared = x25519Scalarmult(priv, peer);
    if (al_truthy(bytesCtEq(shared, zeroKey()))) {
      return null;
    } else {
      return shared;
    }
  }

  /**
   * Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
   * Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
   * post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
   * X.509 extension DER, identity matching and the certificate validity window.
   */
  export function acrTlsSelfCheck(): boolean {
    const last = makeWord64(4294967295n, 4294967294n);
    const spent = tlsSeqNext(last);
    const carry = tlsSeqNext(makeWord64(0n, 4294967295n));
    const pad = (bytesByte(0n) + "abc" + bytesByte(23n) + zeroBytes(5n));
    const inner = tlsStripInner(pad, al_wrap((al_len(pad) - 1n)));
    const full = tlsStripInner((zeroBytes(16384n) + bytesByte(23n) + zeroBytes(239n)), 16623n);
    const priv = ("abcd" + zeroBytes(28n));
    return (
      al_truthy(tlsRecordHeaderOk(tlsHeader(22n, 16384n)))
        ? (
          (!(al_truthy(tlsRecordHeaderOk(tlsHeader(22n, 16385n)))))
            ? (
              al_truthy(tlsRecordHeaderOk(tlsHeader(23n, 16640n)))
                ? (
                  (!(al_truthy(tlsRecordHeaderOk(tlsHeader(23n, 16641n)))))
                    ? (
                      (!(al_truthy(tlsRecordHeaderOk(tlsHeader(23n, 16n)))))
                        ? (
                          al_truthy(tlsSeqOk(last))
                            ? (
                              (!al_truthy(tlsSeqOk(spent)))
                                ? (
                                  al_equal(word64Be(carry), (bytesU32Be(1n) + bytesU32Be(0n)))
                                    ? (
                                      (!(inner === null))
                                        ? (
                                          (head(inner) === 23n)
                                            ? (
                                              al_equal(tail(inner), (bytesByte(0n) + "abc"))
                                                ? (
                                                  (tlsStripInner(zeroBytes(16n), 15n) === null)
                                                    ? (
                                                      (tlsStripInner(bytesByte(20n), 0n) === null)
                                                        ? (
                                                          (!(full === null))
                                                            ? (
                                                              (head(full) === 23n)
                                                                ? (
                                                                  (al_len(tail(full)) === 16384n)
                                                                    ? (
                                                                      (tlsStripInner((zeroBytes(16385n) + bytesByte(23n)), 16385n) === null)
                                                                        ? (
                                                                          (tlsSharedSecret(priv, zeroKey()) === null)
                                                                            ? (
                                                                              (tlsSharedSecret(priv, (bytesByte(1n) + zeroBytes(31n))) === null)
                                                                                ? (
                                                                                  al_equal(tlsHrrRandom(), sha256("HelloRetryRequest"))
                                                                                    ? (
                                                                                      al_truthy(edWindowSelfCheck())
                                                                                        ? (
                                                                                          al_truthy(tlsPostHsSelfCheck())
                                                                                            ? (
                                                                                              al_truthy(httpsSelfCheck())
                                                                                                ? (
                                                                                                  al_truthy(tlsCertMsgSelfCheck())
                                                                                                    ? (al_truthy(tlsAesAlpnSelfCheck()) ? x509SelfCheck() : null)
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

  /** Pack four big-endian 32-bit words, for fixed test vectors. */
  // local
  function beWords(a: bigint, b: bigint, c: bigint, d: bigint): string {
    return (bytesU32Be(a) + bytesU32Be(b) + bytesU32Be(c) + bytesU32Be(d));
  }

  /** NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules. */
  // local
  function tlsAesAlpnSelfCheck(): boolean {
    const k = zeroBytes(16n);
    const iv = zeroBytes(12n);
    const tc1 = aes128GcmEncrypt(k, iv, "", "");
    const tc2 = aes128GcmEncrypt(k, iv, "", zeroBytes(16n));
    const bad = (al_sub(tc2, 0n, 31n) + bytesByte((al_at(tc2, 31n) ^ 1n)));
    const wire = tlsAlpnWire(["h2", "http/1.1"], null);
    return (
      al_equal(tc1, beWords(1491270862n, 4202573921n, 914300247n, 2766619994n))
        ? (
          al_equal(tc2, (beWords(59300558n, 1622582162n, 4079534777n, 1907555960n) + beWords(2876131284n, 753669053n, 4114245554n, 307740127n)))
            ? (
              al_equal(aes128GcmDecrypt(k, iv, "", tc2), zeroBytes(16n))
                ? (
                  (aes128GcmDecrypt(k, iv, "", bad) === null)
                    ? (
                      (aes128GcmDecrypt(k, iv, "x", tc2) === null)
                        ? (
                          al_truthy(tlsAlpnCsvOk("", 0n))
                            ? (
                              al_truthy(tlsAlpnCsvOk("h2,http/1.1", 0n))
                                ? (
                                  (!(al_truthy(tlsAlpnCsvOk(",h2", 0n))))
                                    ? (
                                      (!(al_truthy(tlsAlpnCsvOk("h2,", 0n))))
                                        ? (
                                          (!(al_truthy(tlsAlpnCsvOk("a,,b", 0n))))
                                            ? (
                                              al_equal(tlsAlpnCsv("h2,http/1.1", 0n, null), ["h2", "http/1.1"])
                                                ? (
                                                  al_equal(tlsAlpnParse((bytesU16Be(al_len(wire)) + wire)), ["h2", "http/1.1"])
                                                    ? (
                                                      (tlsAlpnParse((bytesU16Be(3n) + bytesByte(0n) + "h2")) === null)
                                                        ? (
                                                          (tlsAlpnParse((bytesU16Be(3n) + bytesByte(3n) + "h2")) === null)
                                                            ? (
                                                              (tlsAlpnParse(bytesU16Be(0n)) === null)
                                                                ? (
                                                                  al_equal(tlsAlpnSelect(["h2", "http/1.1"], ["http/1.1", "h2"]), "h2")
                                                                    ? (al_equal(tlsAlpnSelect(["h2"], ["http/1.1"]), "") ? tlsNegotiationSelfCheck() : null)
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

  /**
   * Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
   * ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
   */
  // local
  function tlsNegotiationSelfCheck(): boolean {
    const h2 = tlsAlpnExt(["h2"]);
    const h2Body = al_sub(h2, 4n, al_len(h2));
    const two = tlsAlpnExt(["h2", "http/1.1"]);
    const twoBody = al_sub(two, 4n, al_len(two));
    const sh = tlsBuildServerHello(zeroBytes(32n), zeroBytes(32n), "", 4865n);
    const cr = tlsBuildCertRequest();
    return (
      al_equal(tlsEeAlpn(new Map(), null), "")
        ? (
          al_equal(tlsEeAlpn(new Map(), ["h2"]), "")
            ? (
              al_equal(tlsEeAlpn(new Map([[16n, h2Body]]), ["http/1.1", "h2"]), "h2")
                ? (
                  (tlsEeAlpn(new Map([[16n, h2Body]]), ["http/1.1"]) === null)
                    ? (
                      (tlsEeAlpn(new Map([[16n, h2Body]]), null) === null)
                        ? (
                          (tlsEeAlpn(new Map([[16n, twoBody]]), ["h2", "http/1.1"]) === null)
                            ? (
                              (tlsEeAlpn(new Map([[5n, ""]]), null) === null)
                                ? (
                                  (!(tlsParseServerHello(sh, [4867n, 4865n]) === null))
                                    ? (
                                      (tlsParseServerHello(sh, [4867n]) === null)
                                        ? (
                                          al_equal(tlsParseCertRequest(cr), al_sub(cr, 11n, al_len(cr)))
                                            ? (
                                              (tlsParseCertRequest((al_sub(cr, 0n, 4n) + bytesByte(1n) + al_sub(cr, 5n, al_len(cr)))) === null)
                                                ? (
                                                  (tlsParseCertRequest((bytesByte(13n) + bytesU24Be(3n) + bytesByte(0n) + bytesU16Be(0n))) === null)
                                                    ? (
                                                      al_truthy(tlsEmptyCertMsg(tlsBuildCert(null)))
                                                        ? al_bool((!al_truthy(tlsEmptyCertMsg(tlsBuildCert(["x"])))))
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

  /** Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector. */
  // local
  function tlsCertMsgFixture(der: string, ext: string): string {
    const entry = (bytesU24Be(al_len(der)) + der + bytesU16Be(al_len(ext)) + ext);
    const body = (bytesByte(0n) + bytesU24Be(al_len(entry)) + entry);
    return (bytesByte(11n) + bytesU24Be(al_len(body)) + body);
  }

  /** A Certificate entry may not carry extensions this client never requested; an empty vector is accepted. */
  // local
  function tlsCertMsgSelfCheck(): boolean {
    const der = (bytesByte(48n) + bytesByte(1n) + bytesByte(0n));
    return (
      al_equal(tlsExtractLeafCert(tlsCertMsgFixture(der, "")), der) &&
      (
        al_bool((tlsExtractLeafCert(tlsCertMsgFixture(der, (bytesU16Be(18n) + bytesU16Be(0n)))) === null)) &&
        al_bool((tlsExtractCertChain(tlsCertMsgFixture(der, (bytesU16Be(5n) + bytesU16Be(0n)))) === null))
      )
    );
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
  // local
  function x509SelfCheck(): boolean {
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

  /** Build EncryptedExtensions carrying only the selected ALPN protocol, if any. */
  // local
  function tlsBuildEe(alpn: string): string {
    const exts = (al_equal(alpn, "") ? "" : tlsAlpnExt([alpn]));
    const body = (bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(8n) + bytesU24Be(al_len(body)) + body);
  }

  /** CertificateEntry list for a leaf-first DER chain, each with an empty extension vector. */
  // local
  function tlsCertEntries(ders: readonly string[], acc: readonly string[]): string {
    if ((ders === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return tlsCertEntries(tail(ders), cons((bytesU24Be(al_len(head(ders))) + head(ders) + bytesU16Be(0n)), acc));
    }
  }

  /** Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate". */
  // local
  function tlsBuildCert(ders: readonly string[]): string {
    const entries = tlsCertEntries(ders, null);
    const clist = (bytesByte(0n) + bytesU24Be(al_len(entries)) + entries);
    return (bytesByte(11n) + bytesU24Be(al_len(clist)) + clist);
  }

  /**
   * Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
   * ECDSA-P256-SHA256; nil when the signing key is unusable.
   */
  // local
  function tlsBuildCv(key: string, kind: string, th: string, client: boolean): string | null {
    const ctx = tlsCvContext(th, client);
    const sig = (al_eq(kind, sym("p256")) ? ecdsaP256Sign(key, ctx) : ((al_len(key) === 32n) ? ed25519Sign(key, ctx) : null));
    if ((sig === null)) {
      return null;
    } else {
      const body = (bytesU16Be(tlsKeyScheme(kind)) + bytesU16Be(al_len(sig)) + sig);
      return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
    }
  }

  /**
   * CertificateRequest with an empty context and the schemes this server verifies: ed25519,
   * ecdsa_secp256r1_sha256 and rsa_pss_rsae_sha256.
   */
  // local
  function tlsBuildCertRequest(): string {
    const algs = (bytesU16Be(6n) + bytesU16Be(2055n) + bytesU16Be(1027n) + bytesU16Be(2052n));
    const exts = (bytesU16Be(13n) + bytesU16Be(al_len(algs)) + algs);
    const body = (bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(13n) + bytesU24Be(al_len(body)) + body);
  }

  /** Build Finished message. */
  // local
  function tlsBuildFinished(baseKey: string, th: string): string {
    const verify = tls13FinishedVerify(baseKey, th);
    return (bytesByte(20n) + bytesU24Be(al_len(verify)) + verify);
  }

  /**
   * Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
   * Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
   * timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsConnectImpl(host: string, port: bigint, cfg: TLSClientCfg, timeoutMs: bigint): TLSConnection | null {
    if ((al_truthy(tlsclientcfgRequireCa(cfg)) &&
      ((!al_truthy(httpsWireAtomP(tlsclientcfgSni(cfg)))) ||
        al_equal(tlsclientcfgCaPem(cfg), "") ||
        (x509ParseRoots(acrTlsParsePem(tlsclientcfgCaPem(cfg)), null) === null)))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const fd = acrTcpConnect(host, port, timeoutMs);
      if ((fd === null)) {
        return null;
      } else {
        const priv = random32();
        const pub = x25519Base(priv);
        const ch = tlsBuildClientHello(random32(), pub, tlsclientcfgSni(cfg), tlsclientcfgCiphers(cfg), tlsclientcfgAlpn(cfg));
        const wr = tlsWriteRecord(fd, 22n, ch);
        const rec = ((wr === null) ? null : tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2n, null));
        if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
          return tlsAbort(fd);
        } else {
          const sh = al_at(rec, 0n);
          const parsed = tlsParseServerHello(sh, tlsclientcfgCiphers(cfg));
          if ((parsed === null)) {
            return tlsAbort(fd);
          } else {
            const shared = tlsSharedSecret(priv, tail(parsed));
            const cipher = head(parsed);
            if ((shared === null)) {
              return tlsAbort(fd);
            } else {
              const tr = (ch + sh);
              const hk = tls13DeriveHsSecrets(shared, sha256(tr), tlsCipherKeyLen(cipher));
              return tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher);
            }
          }
        }
      }
    }
  }

  /** Default client profile: both suites (ChaCha20-Poly1305 preferred), no ALPN and no client certificate. */
  // local
  function tlsClientCfg(sni: string, pin: string, caPem: string, requireCa: boolean): TLSClientCfg {
    return makeTlsclientcfg(sni, pin, caPem, requireCa, [4867n, 4865n], null, null, "", sym("none"));
  }

  /**
   * Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
   * Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectPinned(host: string, port: bigint, expectedPub: string, timeoutMs: bigint): TLSConnection | null {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return tlsConnectImpl(host, port, tlsClientCfg(host, expectedPub, "", null), timeoutMs);
    }
  }

  /**
   * Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
   * Use acr-tls-connect-pinned when authenticating a specific server identity.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnect(host: string, port: bigint, timeoutMs: bigint): TLSConnection | null {
    return tlsConnectImpl(host, port, tlsClientCfg(host, "", "", null), timeoutMs);
  }

  /**
   * Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
   * Always fails closed when the CA bundle is empty or contains no usable trust anchors.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectCa(host: string, port: bigint, sni: string, caPemOrPath: string): TLSConnection | null {
    if ((!al_truthy(httpsWireAtomP(sni)))) {
      return null;
    } else {
      const pem = x509LoadCaArgument(caPemOrPath);
      return tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), 15000n);
    }
  }

  /** Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits. */
  // local
  function tlsOptMs(opts: ReadonlyMap<string, string>, key: string, default_: bigint): bigint {
    const s = al_map_get_or(opts, key, "");
    if ((al_len(s) === 0n)) {
      return default_;
    } else if (((al_len(s) > 9n) || (!(al_truthy(httpDigitsOk(s, 0n)))))) {
      return -2n;
    } else {
      return decimalAt(s, 0n, 0n);
    }
  }

  /** Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "". */
  // local
  /** @caps !fs-ro */
  function tlsLoadPemArgument(pemOrPath: string): string {
    if ((al_len(pemOrPath) === 0n)) {
      return "";
    } else if ((stringFind(pemOrPath, "-----BEGIN ", 0n) >= 0n)) {
      return pemOrPath;
    } else {
      return readFile(pemOrPath);
    }
  }

  /** Client suite option: "" offers both (ChaCha20 first), "aes128gcm" or "chacha20" offer one; nil if unknown. */
  // local
  function tlsClientSuites(s: string): readonly bigint[] | null {
    if (al_equal(s, "")) {
      return [4867n, 4865n];
    } else if (al_equal(s, "aes128gcm")) {
      return [4865n];
    } else if (al_equal(s, "chacha20")) {
      return [4867n];
    } else {
      return null;
    }
  }

  /** Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown. */
  // local
  function tlsServerSuite(s: string): bigint {
    if (al_equal(s, "")) {
      return 0n;
    } else if (al_equal(s, "aes128gcm")) {
      return 4865n;
    } else if (al_equal(s, "chacha20")) {
      return 4867n;
    } else {
      return -1n;
    }
  }

  /**
   * Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
   * (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
   * identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
   */
  // local
  /** @caps !fs-ro */
  function tlsClientIdentity(opts: ReadonlyMap<string, string>): [[string, string], readonly string[]] | null {
    const certPem = tlsLoadPemArgument(al_map_get_or(opts, sym("client-cert-pem"), ""));
    const keyPem = tlsLoadPemArgument(al_map_get_or(opts, sym("client-key-pem"), ""));
    const certDer = al_map_get_or(opts, sym("client-cert-der"), "");
    const rawKey = al_map_get_or(opts, sym("client-key"), "");
    const kindS = al_map_get_or(opts, sym("client-key-kind"), "");
    const chain = (al_equal(certPem, "") ? (al_equal(certDer, "") ? null : [certDer]) : acrTlsParsePem(certPem));
    const key = ((!(al_equal(keyPem, ""))) ? acrTlsParseEcKey(keyPem) : (al_equal(rawKey, "") ? null : (al_equal(kindS, "p256") ? cons(sym("p256"), rawKey) : ((al_equal(kindS, "") || al_equal(kindS, "ed25519")) ? cons(sym("ed25519"), rawKey) : null))));
    if (((chain === null) && al_equal(keyPem, "") && al_equal(rawKey, ""))) {
      return cons(cons(sym("none"), ""), null);
    } else if (((chain === null) || (key === null) || (!(al_len(tail(key)) === 32n)))) {
      return null;
    } else if ((al_eq(head(key), sym("p256")) && (!al_truthy(p256ScalarOk(tail(key)))))) {
      return null;
    } else {
      return cons(key, chain);
    }
  }

  /**
   * Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
   * sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
   * ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
   * Invalid options return nil before connecting.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectOpts(host: string, port: bigint, sni: string, opts: ReadonlyMap<string, string>): TLSConnection | null {
    const caArg = al_map_get_or(opts, sym("ca-pem"), "");
    const pin = al_map_get_or(opts, sym("pin"), "");
    const alpnS = al_map_get_or(opts, sym("alpn"), "");
    const suites = tlsClientSuites(al_map_get_or(opts, sym("cipher-pref"), ""));
    const timeout = tlsOptMs(opts, sym("timeout-ms"), 15000n);
    const ident = tlsClientIdentity(opts);
    if (((suites === null) ||
      (ident === null) ||
      (timeout < 0n) ||
      (!(al_truthy(tlsAlpnCsvOk(alpnS, 0n)))) ||
      (!(al_equal(pin, "") || (al_len(pin) === 32n))) ||
      ((!(al_equal(caArg, ""))) && (!al_truthy(httpsWireAtomP(sni)))))) {
      return null;
    } else {
      const pem = (al_equal(caArg, "") ? "" : x509LoadCaArgument(caArg));
      const hasId = al_bool((!(al_eq(head(head(ident)), sym("none")))));
      const cfg = makeTlsclientcfg(
        sni,
        pin,
        pem,
        al_bool((!(al_equal(caArg, "")))),
        suites,
        tlsAlpnCsv(alpnS, 0n, null),
        (al_truthy(hasId) ? tail(ident) : null),
        (al_truthy(hasId) ? tail(head(ident)) : ""),
        (al_truthy(hasId) ? head(head(ident)) : sym("none"))
      );
      return tlsConnectImpl(host, port, cfg, timeout);
    }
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

  /** Map supported X.509 signature OIDs to internal names. */
  // local
  function x509SignatureKind(buf: string, alg: readonly bigint[]): string | null {
    const oid = derReadTlv(buf, nth(1n, alg), nth(2n, alg));
    if ((oid === null)) {
      return null;
    } else {
      const v = al_sub(buf, nth(1n, oid), nth(2n, oid));
      if (al_equal(v, (bytesByte(43n) + bytesByte(101n) + bytesByte(112n)))) {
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

  /** Decode Ed25519, P-256 or RSA SubjectPublicKeyInfo. */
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
      if ((oid === null)) {
        return null;
      } else {
        const ov = al_sub(buf, nth(1n, oid), nth(2n, oid));
        if (al_equal(ov, (bytesByte(43n) + bytesByte(101n) + bytesByte(112n)))) {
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
  // local
  function tlsExtractCertEd25519Pub(certDer: string): string | null {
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
  export function acrTlsCertPubkey(certDer: string): string | null {
    return tlsExtractCertEd25519Pub(certDer);
  }

  /** Parse a decimal integer beginning at off, stopping at the first nondigit. */
  // local
  function decimalAt(s: string, off: bigint, v: bigint): bigint {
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
   * /sys/class/rtc/rtc0/since_epoch when present and within 2s (eliminating floor(btime)+floor(uptime)
   * 0..1.99s truncation lag without trusting an unsynced or local-time hardware RTC).
   */
  // local
  /** @caps !fs-ro */
  function x509NowSeconds(): bigint {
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
        if (((rtc >= procNow) && (al_wrap((rtc - procNow)) <= 2n))) {
          return rtc;
        } else {
          return procNow;
        }
      } else {
        return procNow;
      }
    }
  }

  /** Verify one certificate signature with the issuer public key. */
  // local
  function x509VerifySignature(cert: X509Certificate, issuer: X509Certificate): boolean {
    const key = x509certificatePublicKey(issuer);
    const kind = x509certificateSigAlg(cert);
    const msg = x509certificateTbs(cert);
    const sig = x509certificateSignature(cert);
    if ((al_eq(kind, sym("ed25519")) && al_eq(x509publickeyKind(key), sym("ed25519")))) {
      return ed25519Verify(x509publickeyKey(key), msg, sig);
    } else if ((al_eq(kind, sym("ecdsa-sha256")) && al_eq(x509publickeyKind(key), sym("p256")))) {
      return ecdsaP256Verify(x509publickeyKey(key), msg, sig);
    } else if ((al_eq(kind, sym("rsa-sha256")) && al_eq(x509publickeyKind(key), sym("rsa")))) {
      return rsaPkcs1Sha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig);
    } else if ((al_eq(kind, sym("rsa-pss-sha256")) && al_eq(x509publickeyKind(key), sym("rsa")))) {
      return rsaPssSha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig);
    } else {
      return null;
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
  // local
  function x509TimeValid(cert: X509Certificate, now: bigint): boolean {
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
  // local
  function x509MaxSigChecks(): bigint {
    return 100n;
  }

  /** Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint. */
  // local
  function x509IssuerEligible(cert: X509Certificate, issuer: X509Certificate, now: bigint, caBelow: bigint): boolean {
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
  // local
  function x509EkuPermits(cert: X509Certificate, clientAuth: boolean): boolean {
    if (al_truthy(clientAuth)) {
      return x509certificateEkuClientAuth(cert);
    } else {
      return x509certificateEkuServerAuth(cert);
    }
  }

  /**
   * Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
   * enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
   */
  // local
  function x509TryRoots(cert: X509Certificate, roots: readonly X509Certificate[], now: bigint, caBelow: bigint, clientAuth: boolean, budget: bigint): X509PathRes {
    if ((roots === null)) {
      return makeX509pathres(null, budget);
    } else if ((budget <= 0n)) {
      return makeX509pathres(null, 0n);
    } else if (((!(al_truthy(x509EkuPermits(head(roots), clientAuth)))) ||
      (!(al_truthy(x509IssuerEligible(cert, head(roots), now, caBelow)))))) {
      return x509TryRoots(cert, tail(roots), now, caBelow, clientAuth, budget);
    } else if (al_truthy(x509VerifySignature(cert, head(roots)))) {
      return makeX509pathres(true, al_wrap((budget - 1n)));
    } else {
      return x509TryRoots(cert, tail(roots), now, caBelow, clientAuth, al_wrap((budget - 1n)));
    }
  }

  /** Drop every intermediate whose DER equals used, so a path never revisits a certificate. */
  // local
  function x509Without(certs: readonly X509Certificate[], used: X509Certificate, acc: readonly X509Certificate[]): readonly X509Certificate[] {
    if ((certs === null)) {
      return reverse(acc);
    } else if (al_equal(x509certificateDer(head(certs)), x509certificateDer(used))) {
      return x509Without(tail(certs), used, acc);
    } else {
      return x509Without(tail(certs), used, cons(head(certs), acc));
    }
  }

  /**
   * Try every matching intermediate candidate in cands and continue path building toward roots; each
   * intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
   * from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
   * is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
   * rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
   * or renewed intermediate sharing a subject and key with a rejected one is still tried.
   */
  // local
  function x509TryIntermediates(cert: X509Certificate, cands: readonly X509Certificate[], allInter: readonly X509Certificate[], roots: readonly X509Certificate[], now: bigint, caBelow: bigint, depth: bigint, clientAuth: boolean, budget: bigint): X509PathRes {
    if ((cands === null)) {
      return makeX509pathres(null, budget);
    } else if ((budget <= 0n)) {
      return makeX509pathres(null, 0n);
    } else {
      const cand = head(cands);
      if (((!(al_truthy(x509EkuPermits(cand, clientAuth)))) ||
        (!(al_truthy(x509IssuerEligible(cert, cand, now, caBelow)))))) {
        return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, budget);
      } else if ((!(al_truthy(x509VerifySignature(cert, cand))))) {
        return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, al_wrap((budget - 1n)));
      } else {
        const deeper = x509ValidatePathLoop(cand, x509Without(allInter, cand, null), roots, now, al_wrap((caBelow + 1n)), al_wrap((depth + 1n)), clientAuth, al_wrap((budget - 1n)));
        if (al_truthy(x509pathresOk(deeper))) {
          return deeper;
        } else {
          return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, x509pathresBudget(deeper));
        }
      }
    }
  }

  /**
   * Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
   * constraints, bounded by the depth limit and the shared signature-verification budget.
   */
  // local
  function x509ValidatePathLoop(cert: X509Certificate, intermediates: readonly X509Certificate[], roots: readonly X509Certificate[], now: bigint, caBelow: bigint, depth: bigint, clientAuth: boolean, budget: bigint): X509PathRes {
    if (((depth > 16n) || (budget <= 0n))) {
      return makeX509pathres(null, ((budget <= 0n) ? 0n : budget));
    } else {
      const r = x509TryRoots(cert, roots, now, caBelow, clientAuth, budget);
      if (al_truthy(x509pathresOk(r))) {
        return r;
      } else {
        return x509TryIntermediates(cert, intermediates, intermediates, roots, now, caBelow, depth, clientAuth, x509pathresBudget(r));
      }
    }
  }

  /** Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present. */
  // local
  function x509LeafUsageOk(cert: X509Certificate, clientAuth: boolean): boolean {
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

  /**
   * Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
   * spending at most x509-max-sig-checks signature verifications on the whole search.
   */
  // local
  function x509ValidateChain(chain: readonly X509Certificate[], roots: readonly X509Certificate[], hostname: string, now: bigint): boolean {
    return (
      (!(chain === null))
        ? (
          (!(roots === null))
            ? (
              (now >= 0n)
                ? (
                  (al_len(chain) <= tlsMaxPeerChain())
                    ? (() => {
                      const leaf = head(chain);
                      return (
                        al_truthy(x509TimeValid(leaf, now))
                          ? (
                            al_truthy(x509LeafUsageOk(leaf, null))
                              ? (
                                al_truthy(x509EndpointMatch(hostname, x509certificateSanDnsNames(leaf), x509certificateSanIpNames(leaf), x509certificateCommonName(leaf), x509certificateSanPresent(leaf)))
                                  ? x509pathresOk(x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, null, x509MaxSigChecks()))
                                  : null
                              )
                              : null
                          )
                          : null
                      );
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /**
   * Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
   * and a path to one client trust anchor whose intermediates also permit clientAuth.
   */
  // local
  function x509ValidateClientChain(chain: readonly X509Certificate[], roots: readonly X509Certificate[], now: bigint): boolean {
    return (
      (!(chain === null))
        ? (
          (!(roots === null))
            ? (
              (now >= 0n)
                ? (
                  (al_len(chain) <= tlsMaxPeerChain())
                    ? (() => {
                      const leaf = head(chain);
                      return (
                        al_truthy(x509TimeValid(leaf, now))
                          ? (
                            al_truthy(x509LeafUsageOk(leaf, true))
                              ? x509pathresOk(x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, true, x509MaxSigChecks()))
                              : null
                          )
                          : null
                      );
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /** Parse all certificates in a DER list, failing closed if any is malformed. */
  // local
  function x509ParseList(ders: readonly string[], acc: readonly X509Certificate[]): readonly X509Certificate[] | null {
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
  // local
  function x509ParseRoots(ders: readonly string[], acc: readonly X509Certificate[]): readonly X509Certificate[] {
    if ((ders === null)) {
      return reverse(acc);
    } else {
      const cert = x509ParseCertificate(head(ders));
      return x509ParseRoots(tail(ders), ((cert === null) ? acc : cons(cert, acc)));
    }
  }

  /** Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path. */
  // local
  /** @caps !fs-ro */
  function x509LoadCaArgument(pemOrPath: string): string {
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
  // local
  function tlsExtractLeafCert(msg: string): string | null {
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
  // local
  function tlsExtractCertChain(msg: string): readonly string[] | null {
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

  /** Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash. */
  // local
  function tlsCvContext(thHash: string, client: boolean): string {
    return ("                                                                " + (al_truthy(client) ? "TLS 1.3, client CertificateVerify" : "TLS 1.3, server CertificateVerify") + bytesByte(0n) + thHash);
  }

  /**
   * Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
   * context when client is true (mTLS) and the server context otherwise.
   */
  // local
  function tlsVerifyCv(msg: string, certPub: X509PublicKey, transcript: string, client: boolean): boolean {
    if ((al_len(msg) < 8n)) {
      return null;
    } else {
      const scheme = u16BeAt(msg, 4n);
      const sigLen = u16BeAt(msg, 6n);
      if ((!(al_len(msg) === al_wrap((8n + sigLen))))) {
        return null;
      } else {
        const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
        const ctx = tlsCvContext(sha256(transcript), client);
        if (((scheme === 2055n) && al_eq(x509publickeyKind(certPub), sym("ed25519")) && (sigLen === 64n))) {
          return ed25519Verify(x509publickeyKey(certPub), ctx, sig);
        } else if (((scheme === 1027n) && al_eq(x509publickeyKind(certPub), sym("p256")))) {
          return ecdsaP256Verify(x509publickeyKey(certPub), ctx, sig);
        } else if (((scheme === 2052n) && al_eq(x509publickeyKind(certPub), sym("rsa")))) {
          return rsaPssSha256Verify(x509publickeyKey(certPub), x509publickeyExponent(certPub), ctx, sig);
        } else {
          return null;
        }
      }
    }
  }

  /**
   * Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
   * in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
   * Each complete message is hashed once, regardless of where records split or coalesce it.
   * Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
   * alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
   * and peer the server leaf DER.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientFlight(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, cfg: TLSClientCfg, deadline: bigint, expected: bigint, seq: Word64, buf: string, pub: X509PublicKey, cipher: bigint, alpn: string, creq: string, peer: string): TLSConnection | null {
    const allowCcs = (
      al_bool((expected === 8n)) &&
      (al_bool((word64Hi(seq) === 0n)) && (al_bool((word64Lo(seq) === 0n)) && al_equal(buf, "")))
    );
    const part = tlsReadHs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allowCcs);
    if ((part === null)) {
      return tlsAbort(fd);
    } else {
      const msg = al_at(part, 0n);
      const rest = al_at(part, 1n);
      const next = al_at(part, 2n);
      if ((expected === 8n)) {
        const ext = tlsExtAt(msg, 4n);
        const sel = ((ext === null) ? null : tlsEeAlpn(ext, tlsclientcfgAlpn(cfg)));
        if ((sel === null)) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 1311n, next, rest, pub, cipher, sel, creq, peer);
        }
      } else if ((al_at(msg, 0n) === 13n)) {
        const algs = tlsParseCertRequest(msg);
        if ((algs === null)) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 11n, next, rest, pub, cipher, alpn, algs, peer);
        }
      } else if ((al_at(msg, 0n) === 11n)) {
        const requireCa = tlsclientcfgRequireCa(cfg);
        const pin = tlsclientcfgPin(cfg);
        const ders0 = tlsExtractCertChain(msg);
        const ders = (((ders0 === null) || (al_len(ders0) > tlsMaxPeerChain())) ? null : ders0);
        const edKey = ((ders === null) ? null : tlsExtractCertEd25519Pub(head(ders)));
        const fastKey = ((edKey === null) ? null : makeX509publickey(sym("ed25519"), edKey, 0n));
        const chain = (
          (al_truthy(requireCa) || (fastKey === null))
            ? ((ders === null) ? null : x509ParseList(ders, null))
            : null
        );
        const leaf = ((chain === null) ? null : head(chain));
        const key = ((fastKey === null) ? ((leaf === null) ? null : x509certificatePublicKey(leaf)) : fastKey);
        const roots = ((!al_truthy(requireCa)) ? null : x509ParseRoots(acrTlsParsePem(tlsclientcfgCaPem(cfg)), null));
        const trusted = (
          (!al_truthy(requireCa))
            ? true
            : (
              (!(roots === null))
                ? x509ValidateChain(chain, roots, tlsclientcfgSni(cfg), x509NowSeconds())
                : null
            )
        );
        const pinned = (
          al_equal(pin, "")
            ? true
            : (
              (!(key === null))
                ? (al_eq(x509publickeyKind(key), sym("ed25519")) ? bytesCtEq(x509publickeyKey(key), pin) : null)
                : null
            )
        );
        if (((key === null) || (!al_truthy(trusted)) || (!al_truthy(pinned)))) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 15n, next, rest, key, cipher, alpn, creq, head(ders));
        }
      } else if ((expected === 15n)) {
        if (al_truthy(tlsVerifyCv(msg, pub, tr, null))) {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 20n, next, rest, pub, cipher, alpn, creq, peer);
        } else {
          return tlsAbort(fd);
        }
      } else if ((expected === 20n)) {
        if ((al_equal(rest, "") && al_truthy(tlsFinishedOk(msg, hk.get(sym("s-hs")), sha256(tr))))) {
          return tlsClientSendFinished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer);
        } else {
          return tlsAbort(fd);
        }
      } else {
        return tlsAbort(fd);
      }
    }
  }

  /**
   * Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
   * supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
   * protocol ("" when none) or nil to reject.
   */
  // local
  function tlsEeAlpn(ext: ReadonlyMap<bigint, string>, offered: readonly string[]): string | null {
    const sni = al_bool(ext.has(0n));
    const groups = al_bool(ext.has(10n));
    const alpn = al_bool(ext.has(16n));
    if (((al_len(ext) === al_wrap((al_wrap(((al_truthy(sni) ? 1n : 0n) + (al_truthy(groups) ? 1n : 0n))) + (al_truthy(alpn) ? 1n : 0n)))) &&
      ((!al_truthy(sni)) || al_equal(ext.get(0n), "")) &&
      ((!al_truthy(groups)) ||
        al_truthy((() => {
          const ids = ext.get(10n);
          const n = al_len(ids);
          return (
            al_bool((n >= 4n)) &&
            (al_bool(((n & 1n) === 0n)) && al_bool((u16BeAt(ids, 0n) === al_wrap((n - 2n)))))
          );
        })())))) {
      if ((!al_truthy(alpn))) {
        return "";
      } else {
        const names = tlsAlpnParse(ext.get(16n));
        if (((!(names === null)) && (tail(names) === null) && al_truthy(strMember(head(names), offered)))) {
          return head(names);
        } else {
          return null;
        }
      }
    } else {
      return null;
    }
  }

  /**
   * Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
   * signature_algorithms. Returns that extension body, or nil to reject.
   */
  // local
  function tlsParseCertRequest(msg: string): string | null {
    if (((al_len(msg) < 7n) || (!(al_at(msg, 4n) === 0n)))) {
      return null;
    } else {
      const ext = tlsExtAt(msg, 5n);
      if (((!(ext === null)) && ext.has(13n) && al_truthy(tlsSigalgsOk(ext.get(13n))))) {
        return ext.get(13n);
      } else {
        return null;
      }
    }
  }

  /** Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes. */
  // local
  function tlsFinishedOk(msg: string, key: string, th: string): boolean {
    return ((al_len(msg) === 36n) ? bytesCtEq(al_sub(msg, 4n, 36n), tls13FinishedVerify(key, th)) : null);
  }

  /** Start the authenticated server flight with EncryptedExtensions, before accepting any certificate. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientProcessHs(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, cfg: TLSClientCfg, deadline: bigint, cipher: bigint): TLSConnection | null {
    return tlsClientFlight(fd, hk, tr, cfg, deadline, 8n, tlsSeqZero(), "", makeX509publickey(sym("none"), "", 0n), cipher, "", "", "");
  }

  /** Install application traffic keys and secrets only after the expected Finished is verified. */
  // local
  function tlsAppConnection(fd: bigint, ak: ReadonlyMap<string, string>, client: boolean, cipher: bigint, alpn: string, peer: string): TLSConnection {
    return makeTlsconnection(
      fd,
      client,
      ak.get(sym("c-key")),
      ak.get(sym("c-iv")),
      ak.get(sym("s-key")),
      ak.get(sym("s-iv")),
      tlsSeqZero(),
      tlsSeqZero(),
      ak.get(sym("c-ap")),
      ak.get(sym("s-ap")),
      makeTlsmeta(null, cipher, alpn, peer)
    );
  }

  /**
   * Send the client's second flight, then install application keys derived from the transcript through
   * server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
   * configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
   */
  // local
  /** @caps !io */
  function tlsClientSendFinished(fd: bigint, hk: ReadonlyMap<string, string>, cfg: TLSClientCfg, tr: string, cipher: bigint, alpn: string, creq: string, peer: string): TLSConnection | null {
    const kind = tlsclientcfgKeyKind(cfg);
    const asked = al_bool((!(al_equal(creq, ""))));
    const useCert = (
      al_truthy(asked)
        ? ((!(tlsclientcfgCertChain(cfg) === null)) ? tlsIdOffered(creq, 2n, tlsKeyScheme(kind)) : null)
        : null
    );
    const certMsg = ((!al_truthy(asked)) ? "" : (al_truthy(useCert) ? tlsBuildCert(tlsclientcfgCertChain(cfg)) : tlsBuildCert(null)));
    const tr2 = (tr + certMsg);
    const cv = (al_truthy(useCert) ? tlsBuildCv(tlsclientcfgKey(cfg), kind, sha256(tr2), true) : "");
    if ((cv === null)) {
      return tlsAbort(fd);
    } else {
      const ck = hk.get(sym("c-key"));
      const civ = hk.get(sym("c-iv"));
      const fin = tlsBuildFinished(hk.get(sym("c-hs")), sha256((tr2 + cv)));
      const s1 = tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0n);
      const s2 = ((s1 === null) ? null : tlsWriteHs(fd, ck, civ, s1, cv, 0n));
      const s3 = ((s2 === null) ? null : tlsWriteHs(fd, ck, civ, s2, fin, 0n));
      if ((s3 === null)) {
        return tlsAbort(fd);
      } else {
        return tlsAppConnection(fd, tls13DeriveAppSecrets(hk.get(sym("hs-secret")), sha256(tr), tlsCipherKeyLen(cipher)), true, cipher, alpn, peer);
      }
    }
  }

  /** Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order. */
  // local
  function tlsServerCfg(certDer: string, seed: string): TLSServerCfg {
    return makeTlsservercfg([certDer], seed, sym("ed25519"), null, null, null, 0n);
  }

  /**
   * Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
   * timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAccept(lfd: bigint, certDer: string, privSeed: string, timeoutMs: bigint): TLSConnection | null {
    const fd = acrTcpAccept(lfd, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs));
    }
  }

  /** A boolean option is set unless absent, "0", "false" or "no". */
  // local
  function tlsOptFlag(opts: ReadonlyMap<string, string>, key: string): boolean {
    const s = al_map_get_or(opts, key, "");
    return al_bool((!(al_equal(s, "") || al_equal(s, "0") || al_equal(s, "false") || al_equal(s, "no"))));
  }

  /**
   * Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
   * 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
   * ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
   * CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
   * clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAcceptOpts(lfd: bigint, certDer: string, key: string, opts: ReadonlyMap<string, string>): TLSConnection | null {
    const cfg = acrTlsServerCfgOpts(certDer, key, opts);
    const timeout = tlsOptMs(opts, sym("timeout-ms"), 10000n);
    if (((cfg === null) || (timeout < 0n))) {
      return null;
    } else {
      const fd = acrTcpAccept(lfd, timeout);
      if ((fd === null)) {
        return null;
      } else {
        return tlsServerHs(fd, cfg, tlsDeadline(timeout));
      }
    }
  }

  /**
   * Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
   * client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
   * acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsServerCfgOpts(certDer: string, key: string, opts: ReadonlyMap<string, string>): TLSServerCfg | null {
    const kindS = al_map_get_or(opts, sym("key-kind"), "ed25519");
    const kind = (al_equal(kindS, "p256") ? sym("p256") : (al_equal(kindS, "ed25519") ? sym("ed25519") : sym("none")));
    const alpnS = al_map_get_or(opts, sym("alpn"), "");
    const caArg = al_map_get_or(opts, sym("client-ca-pem"), "");
    const roots = (al_equal(caArg, "") ? null : x509ParseRoots(acrTlsParsePem(x509LoadCaArgument(caArg)), null));
    const required = tlsOptFlag(opts, sym("require-client-cert"));
    const pref = tlsServerSuite(al_map_get_or(opts, sym("cipher-pref"), ""));
    const timeout = tlsOptMs(opts, sym("timeout-ms"), 10000n);
    if ((al_eq(kind, sym("none")) ||
      (!(al_len(key) === 32n)) ||
      (al_eq(kind, sym("p256")) && (!al_truthy(p256ScalarOk(key)))) ||
      al_equal(certDer, "") ||
      (!(al_truthy(tlsAlpnCsvOk(alpnS, 0n)))) ||
      (pref < 0n) ||
      (timeout < 0n) ||
      ((!(al_equal(caArg, ""))) && (roots === null)) ||
      (al_truthy(required) && (roots === null)))) {
      return null;
    } else {
      return makeTlsservercfg([certDer], key, kind, tlsAlpnCsv(alpnS, 0n, null), roots, required, pref);
    }
  }

  /**
   * Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
   * accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
   * timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAcceptFdOpts(fd: bigint, cfg: TLSServerCfg, timeoutMs: bigint): TLSConnection | null {
    return tlsServerHs(fd, cfg, tlsDeadline(timeoutMs));
  }

  /**
   * Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
   * configured one if offered), provided it offers this key's signature scheme and, when both sides list
   * ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
   */
  // local
  function tlsServerPick(hello: TLSHello, cfg: TLSServerCfg): bigint {
    const suites = al_at(hello, 2n);
    const pref = tlsservercfgCipherPref(cfg);
    const cipher = ((pref === 0n) ? head(suites) : (al_truthy(i64Member(pref, suites)) ? pref : 0n));
    const salpn = tlsservercfgAlpn(cfg);
    const calpn = al_at(hello, 3n);
    if (((cipher === 0n) ||
      (!(al_truthy(tlsIdOffered(al_at(hello, 4n), 2n, tlsKeyScheme(tlsservercfgKeyKind(cfg)))))))) {
      return 0n;
    } else if (((!(salpn === null)) && (!(calpn === null)) && al_equal(tlsAlpnSelect(salpn, calpn), ""))) {
      return 0n;
    } else {
      return cipher;
    }
  }

  /**
   * Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
   * so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
   * the socket is closed and nil returned.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAcceptFd(fd: bigint, certDer: string, privSeed: string, timeoutMs: bigint): TLSConnection | null {
    return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs));
  }

  /**
   * Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
   * supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHs(fd: bigint, cfg: TLSServerCfg, deadline: bigint): TLSConnection | null {
    const rec = tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, null);
    if (((rec === null) ||
      (!(al_equal(al_at(rec, 1n), ""))) ||
      (al_len(tlsBuildCert(tlsservercfgChain(cfg))) > 262144n) ||
      (!(al_len(tlsservercfgKey(cfg)) === 32n)))) {
      return tlsAbort(fd);
    } else {
      const ch = al_at(rec, 0n);
      const hello = tlsParseClientHello(ch);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else {
        const cipher = tlsServerPick(hello, cfg);
        if ((cipher === 0n)) {
          return tlsAbort(fd);
        } else if (al_equal(al_at(hello, 0n), "")) {
          return tlsServerRetry(fd, cfg, deadline, ch, hello, cipher);
        } else {
          return tlsServerHello(fd, cfg, deadline, ch, hello, cipher, null);
        }
      }
    }
  }

  /**
   * Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
   * X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerRetry(fd: bigint, cfg: TLSServerCfg, deadline: bigint, ch1: string, hello1: TLSHello, cipher: bigint): TLSConnection | null {
    const sid = al_at(hello1, 1n);
    const hrr = tlsBuildHrr(sid, cipher);
    const sent = (
      al_bool((!(tlsWriteRecord(fd, 22n, hrr) === null))) &&
      (al_equal(sid, "") || al_bool((!(tlsWriteRecord(fd, 20n, bytesByte(1n)) === null))))
    );
    const rec = (al_truthy(sent) ? tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, true) : null);
    if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
      return tlsAbort(fd);
    } else {
      const ch2 = al_at(rec, 0n);
      const hello = tlsParseClientHello(ch2);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else if ((al_equal(al_at(hello, 0n), "") ||
        (!(al_equal(al_at(hello, 1n), sid))) ||
        (tlsServerPick(hello, cfg) === 0n) ||
        (!(al_truthy(i64Member(cipher, al_at(hello, 2n))))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerHello(fd, cfg, deadline, (bytesByte(254n) + bytesU24Be(32n) + sha256(ch1) + hrr + ch2), hello, cipher, true);
      }
    }
  }

  /**
   * Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
   * retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHello(fd: bigint, cfg: TLSServerCfg, deadline: bigint, prefix: string, hello: TLSHello, cipher: bigint, ccsSent: boolean): TLSConnection | null {
    const priv = random32();
    const shared = tlsSharedSecret(priv, al_at(hello, 0n));
    const sid = al_at(hello, 1n);
    if ((shared === null)) {
      return tlsAbort(fd);
    } else {
      const sh = tlsBuildServerHello(random32(), x25519Base(priv), sid, cipher);
      const tr = (prefix + sh);
      const hk = tls13DeriveHsSecrets(shared, sha256(tr), tlsCipherKeyLen(cipher));
      if (((tlsWriteRecord(fd, 22n, sh) === null) ||
        ((!al_truthy(ccsSent)) &&
          (!(al_equal(sid, ""))) &&
          (tlsWriteRecord(fd, 20n, bytesByte(1n)) === null)))) {
        return tlsAbort(fd);
      } else {
        return tlsServerSendFlight(fd, cfg, hk, tr, deadline, cipher, tlsAlpnSelect(tlsservercfgAlpn(cfg), al_at(hello, 3n)));
      }
    }
  }

  /**
   * Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
   * CertificateVerify and Finished, splitting large messages without resetting their sequence number.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerSendFlight(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cipher: bigint, alpn: string): TLSConnection | null {
    const sk = hk.get(sym("s-key"));
    const iv = hk.get(sym("s-iv"));
    const ee = tlsBuildEe(alpn);
    const cr = ((tlsservercfgClientRoots(cfg) === null) ? "" : tlsBuildCertRequest());
    const cert = tlsBuildCert(tlsservercfgChain(cfg));
    const tr_2 = (tr + ee + cr + cert);
    const cv = tlsBuildCv(tlsservercfgKey(cfg), tlsservercfgKeyKind(cfg), sha256(tr_2), null);
    if ((cv === null)) {
      return tlsAbort(fd);
    } else {
      const tr_3 = (tr_2 + cv);
      const fin = tlsBuildFinished(hk.get(sym("s-hs")), sha256(tr_3));
      const seq = tlsWriteHs(fd, sk, iv, tlsSeqZero(), ee, 0n);
      const seq_2 = ((seq === null) ? null : tlsWriteHs(fd, sk, iv, seq, cr, 0n));
      const seq_3 = ((seq_2 === null) ? null : tlsWriteHs(fd, sk, iv, seq_2, cert, 0n));
      const seq_4 = ((seq_3 === null) ? null : tlsWriteHs(fd, sk, iv, seq_3, cv, 0n));
      const seq_5 = ((seq_4 === null) ? null : tlsWriteHs(fd, sk, iv, seq_4, fin, 0n));
      if ((seq_5 === null)) {
        return tlsAbort(fd);
      } else {
        return tlsServerReadFin(fd, cfg, hk, (tr_3 + fin), deadline, cipher, alpn);
      }
    }
  }

  /** True for the mTLS "no certificate" Certificate: empty context and empty certificate_list. */
  // local
  function tlsEmptyCertMsg(msg: string): boolean {
    return (
      al_bool((al_len(msg) === 8n)) &&
      (al_bool((al_at(msg, 4n) === 0n)) && al_bool((u24BeAt(msg, 5n) === 0n)))
    );
  }

  /**
   * Read the client's second flight. Without client authentication only Finished is expected; otherwise
   * Certificate comes first, and an empty one is accepted only when a client certificate is optional.
   * tr runs through server Finished and keys the application secrets.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerReadFin(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cipher: bigint, alpn: string): TLSConnection | null {
    if ((tlsservercfgClientRoots(cfg) === null)) {
      return tlsServerClientFin(fd, hk, tr, tr, deadline, tlsSeqZero(), "", true, cipher, alpn, "");
    } else {
      const cm = tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tlsSeqZero(), "", 11n, true);
      if ((cm === null)) {
        return tlsAbort(fd);
      } else if (al_truthy(tlsEmptyCertMsg(al_at(cm, 0n)))) {
        if (al_truthy(tlsservercfgRequireClient(cfg))) {
          return tlsAbort(fd);
        } else {
          return tlsServerClientFin(fd, hk, tr, (tr + al_at(cm, 0n)), deadline, al_at(cm, 2n), al_at(cm, 1n), null, cipher, alpn, "");
        }
      } else {
        return tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn);
      }
    }
  }

  /**
   * Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
   * path-building work done before any client signature is checked.
   */
  // local
  function tlsMaxClientChain(): bigint {
    return 5n;
  }

  /**
   * Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
   * chain of colliding CA candidates cannot drive path building at all.
   */
  // local
  function tlsMaxPeerChain(): bigint {
    return 16n;
  }

  /**
   * Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
   * CertificateVerify must sign the transcript through that Certificate with the client context.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerClientCert(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cm: TLSHandshake, cipher: bigint, alpn: string): TLSConnection | null {
    const msg = al_at(cm, 0n);
    const ders = tlsExtractCertChain(msg);
    const chain = (((ders === null) || (al_len(ders) > tlsMaxClientChain())) ? null : x509ParseList(ders, null));
    const trusted = (
      (!(chain === null))
        ? x509ValidateClientChain(chain, tlsservercfgClientRoots(cfg), x509NowSeconds())
        : null
    );
    if ((!al_truthy(trusted))) {
      return tlsAbort(fd);
    } else {
      const tr2 = (tr + msg);
      const cv = tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2n), al_at(cm, 1n), 15n, null);
      if (((cv === null) ||
        (!(al_truthy(tlsVerifyCv(al_at(cv, 0n), x509certificatePublicKey(head(chain)), tr2, true)))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerClientFin(fd, hk, tr, (tr2 + al_at(cv, 0n)), deadline, al_at(cv, 2n), al_at(cv, 1n), null, cipher, alpn, head(ders));
      }
    }
  }

  /**
   * Verify the reassembled client Finished over ftr (the transcript through the client's last message),
   * then derive application keys from tr (through server Finished).
   */
  // local
  /** @caps !io */
  function tlsServerClientFin(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, ftr: string, deadline: bigint, seq: Word64, buf: string, allowCcs: boolean, cipher: bigint, alpn: string, peer: string): TLSConnection | null {
    const fin = tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20n, allowCcs);
    if (((!(fin === null)) &&
      al_equal(al_at(fin, 1n), "") &&
      al_truthy(tlsFinishedOk(al_at(fin, 0n), hk.get(sym("c-hs")), sha256(ftr))))) {
      return tlsAppConnection(fd, tls13DeriveAppSecrets(hk.get(sym("hs-secret")), sha256(tr), tlsCipherKeyLen(cipher)), null, cipher, alpn, peer);
    } else {
      return tlsAbort(fd);
    }
  }

  /** Whether this side still owes the peer its own KeyUpdate. */
  // local
  function tlsUpdateOwed(c: TLSConnection): boolean {
    return tlsmetaUpdateOwed(tlsconnectionMeta(c));
  }

  /** Copy the state with one direction's traffic secret, key, IV and sequence replaced. */
  // local
  function tlsSetDir(c: TLSConnection, clientDir: boolean, secret: string, key: string, iv: string, seq: Word64, owed: boolean): TLSConnection {
    return makeTlsconnection(
      tlsconnectionFd(c),
      tlsconnectionClient(c),
      (al_truthy(clientDir) ? key : tlsconnectionCKey(c)),
      (al_truthy(clientDir) ? iv : tlsconnectionCIv(c)),
      (al_truthy(clientDir) ? tlsconnectionSKey(c) : key),
      (al_truthy(clientDir) ? tlsconnectionSIv(c) : iv),
      (al_truthy(clientDir) ? seq : tlsconnectionCSeq(c)),
      (al_truthy(clientDir) ? tlsconnectionSSeq(c) : seq),
      (al_truthy(clientDir) ? secret : tlsconnectionCSecret(c)),
      (al_truthy(clientDir) ? tlsconnectionSSecret(c) : secret),
      (() => {
        const m = tlsconnectionMeta(c);
        return makeTlsmeta(owed, tlsmetaCipher(m), tlsmetaAlpn(m), tlsmetaPeerCert(m));
      })()
    );
  }

  /** Copy the state with one current direction's record sequence advanced. */
  // local
  function tlsUpdateSeq(c: TLSConnection, clientDir: boolean, seq: Word64): TLSConnection {
    return tlsSetDir(c, clientDir, (al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)), (al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), (al_truthy(clientDir) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), seq, tlsUpdateOwed(c));
  }

  /**
   * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
   * sequence at zero, and record whether this side now owes the peer a KeyUpdate.
   */
  // local
  function tlsRotate(c: TLSConnection, clientDir: boolean, owed: boolean): TLSConnection {
    const next = hkdfExpandLabel((al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)), "traffic upd", "", 32n);
    return tlsSetDir(c, clientDir, next, hkdfExpandLabel(next, "key", "", tlsCipherKeyLen(tlsmetaCipher(tlsconnectionMeta(c)))), hkdfExpandLabel(next, "iv", "", 12n), tlsSeqZero(), owed);
  }

  /** This endpoint's write sequence (the client direction for a client). */
  // local
  function tlsWriteSeq(c: TLSConnection): Word64 {
    if (al_truthy(tlsconnectionClient(c))) {
      return tlsconnectionCSeq(c);
    } else {
      return tlsconnectionSSeq(c);
    }
  }

  /** Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3). */
  // local
  /** @caps !io */
  function tlsSendKeyUpdate(c: TLSConnection, request: boolean): TLSConnection | null {
    const client = tlsconnectionClient(c);
    const seq = tlsWriteSeq(c);
    if (((!al_truthy(tlsSeqOk(seq))) ||
      (tlsWriteEnc(tlsconnectionFd(c), (al_truthy(client) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), (al_truthy(client) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), seq, 22n, (bytesByte(24n) + bytesU24Be(1n) + bytesByte((al_truthy(request) ? 1n : 0n)))) === null))) {
      return null;
    } else {
      return tlsRotate(c, client, null);
    }
  }

  /** Write application records without wrapping or resetting the current key's sequence. */
  // local
  /** @caps !io */
  function tlsWriteLoop(conn: TLSConnection, key: string, iv: string, data: string, off: bigint, seq: Word64): TLSConnection | null {
    if ((off >= al_len(data))) {
      return tlsUpdateSeq(conn, tlsconnectionClient(conn), seq);
    } else {
      const fd = tlsconnectionFd(conn);
      const end = tlsChunkEnd(data, off);
      const wr = tlsWriteEnc(fd, key, iv, seq, 23n, al_sub(data, off, end));
      if ((wr === null)) {
        return tlsAbort(fd);
      } else {
        return tlsWriteLoop(conn, key, iv, data, end, tlsSeqNext(seq));
      }
    }
  }

  /**
   * Write application data, first sending any KeyUpdate the peer requested.
   * Use only the returned state; nil is terminal and already closes the socket.
   */
  /** @caps !io */
  export function acrTlsWrite(conn: TLSConnection, data: string): TLSConnection | null {
    const c = (al_truthy(tlsUpdateOwed(conn)) ? tlsSendKeyUpdate(conn, null) : conn);
    if (((c === null) || (!al_truthy(tlsSeqOk(tlsWriteSeq(c)))))) {
      return tlsAbort(tlsconnectionFd(conn));
    } else {
      const client = tlsconnectionClient(c);
      return tlsWriteLoop(c, (al_truthy(client) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), (al_truthy(client) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), data, 0n, tlsWriteSeq(c));
    }
  }

  /**
   * Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
   * Use only the returned state; nil is terminal and already closes the socket.
   */
  /** @caps !io */
  export function acrTlsKeyUpdate(conn: TLSConnection, requestPeer: boolean): TLSConnection | null {
    const c = tlsSendKeyUpdate(conn, requestPeer);
    if ((c === null)) {
      return tlsAbort(tlsconnectionFd(conn));
    } else {
      return c;
    }
  }

  /** Validate one NewSessionTicket's vectors. This profile intentionally discards tickets. */
  // local
  function tlsTicketOk(msg: string): boolean {
    const n = al_len(msg);
    return (
      (n >= 17n)
        ? (() => {
          const ticket = al_wrap((13n + al_at(msg, 12n)));
          return (
            (al_wrap((ticket + 2n)) <= n)
              ? (() => {
                const size = u16BeAt(msg, ticket);
                return (
                  al_bool((size > 0n)) &&
                  al_bool((!(tlsExtAt(msg, al_wrap((al_wrap((ticket + 2n)) + size))) === null)))
                );
              })()
              : null
          );
        })()
        : null
    );
  }

  /**
   * Split one post-handshake record into complete messages, holding at most one partial message as
   * fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
   * KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
   */
  // local
  function tlsPhSplit(body: string, off: bigint, pend: readonly string[], have: bigint, want: bigint, msgs: readonly string[], client: boolean): TLSPostHs | null {
    const n = al_len(body);
    if ((off === n)) {
      return [reverse(msgs), pend, have, want];
    } else if ((want < 0n)) {
      const take = ((al_wrap((n - off)) < al_wrap((4n - have))) ? al_wrap((n - off)) : al_wrap((4n - have)));
      const hdr = (bytesConcat(reverse(pend)) + al_sub(body, off, al_wrap((off + take))));
      if ((al_len(hdr) < 4n)) {
        return [reverse(msgs), [hdr], al_len(hdr), -1n];
      } else {
        const typ = al_at(hdr, 0n);
        const total = al_wrap((4n + u24BeAt(hdr, 1n)));
        if ((((typ === 4n) && al_truthy(client) && (total <= 131850n)) || ((typ === 24n) && (total === 5n)))) {
          return tlsPhSplit(body, al_wrap((off + take)), [hdr], 4n, total, msgs, client);
        } else {
          return null;
        }
      }
    } else {
      const take = ((al_wrap((n - off)) < al_wrap((want - have))) ? al_wrap((n - off)) : al_wrap((want - have)));
      const pend_2 = cons(al_sub(body, off, al_wrap((off + take))), pend);
      const have_2 = al_wrap((have + take));
      if ((have_2 < want)) {
        return [reverse(msgs), pend_2, have_2, want];
      } else {
        return tlsPhSplit(body, al_wrap((off + take)), null, 0n, -1n, cons(bytesConcat(reverse(pend_2)), msgs), client);
      }
    }
  }

  /**
   * Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
   * with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
   * this side owe its own KeyUpdate before its next application data.
   */
  // local
  function tlsPhApply(c: TLSConnection, msgs: readonly string[], aligned: boolean): TLSConnection | null {
    if ((msgs === null)) {
      return c;
    } else {
      const m = head(msgs);
      if ((al_at(m, 0n) === 4n)) {
        if (al_truthy(tlsTicketOk(m))) {
          return tlsPhApply(c, tail(msgs), aligned);
        } else {
          return null;
        }
      } else if (((al_at(m, 0n) === 24n) && al_truthy(aligned) && (tail(msgs) === null) && (al_at(m, 4n) <= 1n))) {
        return tlsRotate(c, al_bool((!al_truthy(tlsconnectionClient(c)))), al_or(tlsUpdateOwed(c), () => al_bool((al_at(m, 4n) === 1n))));
      } else {
        return null;
      }
    }
  }

  /**
   * Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
   * reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
   * budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
   */
  // local
  /** @caps !io */
  function tlsReadLoop<R>(conn: TLSConnection, deadline: bigint, pend: readonly string[], have: bigint, want: bigint, budget: bigint): [TLSConnection, R] | null {
    const client = tlsconnectionClient(conn);
    const seq = (al_truthy(client) ? tlsconnectionSSeq(conn) : tlsconnectionCSeq(conn));
    if (((budget <= 0n) || (!al_truthy(tlsSeqOk(seq))))) {
      return null;
    } else {
      const rec = tlsReadRecord(tlsconnectionFd(conn), deadline);
      const dec = (
        (rec === null)
          ? null
          : tlsDecryptRecord(rec, (al_truthy(client) ? tlsconnectionSKey(conn) : tlsconnectionCKey(conn)), (al_truthy(client) ? tlsconnectionSIv(conn) : tlsconnectionCIv(conn)), seq)
      );
      if ((dec === null)) {
        return null;
      } else {
        const ct = head(dec);
        const body = tail(dec);
        const next = tlsUpdateSeq(conn, al_bool((!al_truthy(client))), tlsSeqNext(seq));
        if ((ct === 22n)) {
          const sp = tlsPhSplit(body, 0n, pend, have, want, null, client);
          if ((sp === null)) {
            return null;
          } else {
            const c2 = tlsPhApply(next, al_at(sp, 0n), al_bool((al_at(sp, 2n) === 0n)));
            if ((c2 === null)) {
              return null;
            } else {
              return tlsReadLoop(c2, deadline, al_at(sp, 1n), al_at(sp, 2n), al_at(sp, 3n), al_wrap((budget - 1n)));
            }
          }
        } else if ((!(have === 0n))) {
          return null;
        } else if (((ct === 23n) ||
          ((ct === 21n) && (al_len(body) === 2n) && (al_at(body, 0n) === 1n) && (al_at(body, 1n) === 0n)))) {
          return cons(next, ((ct === 23n) ? body : sym("eof")));
        } else {
          return null;
        }
      }
    }
  }

  /**
   * Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
   * its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
   */
  // local
  function tlsPostHsSelfCheck(): boolean {
    const sec = zeroBytes(32n);
    const iv = zeroBytes(12n);
    const conn = makeTlsconnection(
      -1n,
      true,
      sec,
      iv,
      sec,
      iv,
      tlsSeqZero(),
      makeWord64(0n, 7n),
      sec,
      sec,
      makeTlsmeta(null, 4867n, "", "")
    );
    const ku = (bytesByte(24n) + bytesU24Be(1n) + bytesByte(1n));
    const nst = (bytesByte(4n) + bytesU24Be(15n) + bytesU32Be(3600n) + bytesU32Be(0n) + bytesByte(1n) + "a" + bytesU16Be(1n) + "b" + bytesU16Be(0n));
    const both = tlsPhSplit((nst + ku), 0n, null, 0n, -1n, null, true);
    const rot = ((both === null) ? null : tlsPhApply(conn, al_at(both, 0n), al_bool((al_at(both, 2n) === 0n))));
    const half = tlsPhSplit(al_sub(ku, 0n, 2n), 0n, null, 0n, -1n, null, true);
    const rest = (
      (half === null)
        ? null
        : tlsPhSplit(al_sub(ku, 2n, 5n), 0n, al_at(half, 1n), al_at(half, 2n), al_at(half, 3n), null, true)
    );
    const late = tlsPhSplit((ku + nst), 0n, null, 0n, -1n, null, true);
    return (
      (!(rot === null))
        ? (
          al_truthy(tlsUpdateOwed(rot))
            ? (
              al_equal(tlsconnectionSSecret(rot), hkdfExpandLabel(sec, "traffic upd", "", 32n)) &&
              (
                al_equal(word64Be(tlsconnectionSSeq(rot)), word64Be(tlsSeqZero())) &&
                (
                  al_equal(tlsconnectionCSecret(rot), sec) &&
                  (
                    al_bool((!(half === null))) &&
                    (
                      al_bool((al_at(half, 0n) === null)) &&
                      (
                        al_bool((al_at(half, 2n) === 2n)) &&
                        (
                          al_bool((!(rest === null))) &&
                          (
                            al_bool((al_len(al_at(rest, 0n)) === 1n)) &&
                            (
                              al_bool((al_at(rest, 2n) === 0n)) &&
                              (
                                al_bool((!(late === null))) &&
                                (
                                  al_bool((tlsPhApply(conn, al_at(late, 0n), true) === null)) &&
                                  (
                                    al_bool((tlsPhApply(conn, [(bytesByte(24n) + bytesU24Be(1n) + bytesByte(2n))], true) === null)) &&
                                    (
                                      al_bool((tlsPhSplit(nst, 0n, null, 0n, -1n, null, null) === null)) &&
                                      (
                                        al_bool((tlsPhSplit((bytesByte(13n) + bytesU24Be(1n) + bytesByte(0n)), 0n, null, 0n, -1n, null, true) === null)) &&
                                        al_bool((tlsPhSplit((bytesByte(24n) + bytesU24Be(2n) + bytesU16Be(0n)), 0n, null, 0n, -1n, null, true) === null))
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
            : null
        )
        : null
    );
  }

  /**
   * Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
   * timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
   */
  /** @caps !io */
  export function acrTlsRead<R>(conn: TLSConnection, timeoutMs: bigint): [TLSConnection, R] | null {
    return tlsReadLoop(conn, tlsDeadline(timeoutMs), null, 0n, -1n, 32n);
  }

  /** Send close_notify when the write sequence is still usable, then release the socket once. */
  /** @caps !io */
  export function acrTlsClose(conn: TLSConnection): boolean {
    const fd = tlsconnectionFd(conn);
    const client = tlsconnectionClient(conn);
    tlsWriteEnc(fd, (al_truthy(client) ? tlsconnectionCKey(conn) : tlsconnectionSKey(conn)), (al_truthy(client) ? tlsconnectionCIv(conn) : tlsconnectionSIv(conn)), tlsWriteSeq(conn), 21n, bytesU16Be(256n));
    return acrTcpClose(fd);
  }

  /** Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256). */
  export function acrTlsCipher(conn: TLSConnection): bigint {
    return tlsmetaCipher(tlsconnectionMeta(conn));
  }

  /** Negotiated ALPN protocol, or "" when none was agreed. */
  export function acrTlsAlpn(conn: TLSConnection): string {
    return tlsmetaAlpn(tlsconnectionMeta(conn));
  }

  /** Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response. */
  export function acrTlsUpdateOwed(conn: TLSConnection): boolean {
    return tlsmetaUpdateOwed(tlsconnectionMeta(conn));
  }

  /**
   * DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
   * verified client certificate on an mTLS server connection, or "" when the peer sent none.
   */
  export function acrTlsPeerCert(conn: TLSConnection): string {
    return tlsmetaPeerCert(tlsconnectionMeta(conn));
  }

  /** Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default). */
  // local
  function httpsMaxHeader(): bigint {
    return 65536n;
  }

  /** Empty mailbox marker for an HTTPS worker actor monitored by https-reaper. */
  export type HttpsWorkerMsg = { tag: "HttpsWorkerUnused" };
  export function HttpsWorkerUnused(): HttpsWorkerMsg { return { tag: "HttpsWorkerUnused" }; }

  /** Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid). */
  export type TlsHttpsReaperMsg = string | readonly (string | bigint | Pid<HttpsWorkerMsg>)[];

  /** Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsConnActor<R>(fd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), reaper: Pid<TlsHttpsReaperMsg>): boolean {
    acrHttpsHandleConn(fd, certDer, privSeed, handler);
    {
      const me: Pid<HttpsWorkerMsg> = self();
      send(reaper, cons(sym("closed"), cons(me, null)));
    }
    return true;
  }

  /**
   * Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
   * killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
   * After 'stop it exits once every worker has finished.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsReaper<R>(certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), active: ReadonlyMap<Pid<HttpsWorkerMsg>, bigint>, stopping: boolean): boolean {
    if ((al_truthy(stopping) && (al_len(active) === 0n))) {
      return true;
    } else {
      const msg = recv();
      if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
        const fd = nth(1n, msg);
        const me: Pid<TlsHttpsReaperMsg> = self();
        const w: Pid<HttpsWorkerMsg> = spawn(
          (() => {
            return httpsConnActor(fd, certDer, privSeed, handler, me);
          }),
          null
        );
        monitor(w);
        return httpsReaper(certDer, privSeed, handler, mapPut(active, w, fd), stopping);
      } else if ((pairp(msg) &&
        (al_eq(head(msg), sym("closed")) || al_eq(head(msg), sym("down"))) &&
        active.has(nth(1n, msg)))) {
        if (al_eq(head(msg), sym("down"))) {
          acrTcpClose(active.get(nth(1n, msg)));
        }
        return httpsReaper(certDer, privSeed, handler, mapDel(active, nth(1n, msg)), stopping);
      } else if (al_eq(msg, sym("stop"))) {
        return httpsReaper(certDer, privSeed, handler, active, true);
      } else {
        return httpsReaper(certDer, privSeed, handler, active, stopping);
      }
    }
  }

  /**
   * Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
   * still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
   * silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
   */
  // local
  /** @caps (!io !actors) */
  function acrHttpsAcceptLoop(lfd: bigint, reaper: Pid<TlsHttpsReaperMsg>): boolean {
    const fd = acrTcpAccept(lfd, -1n);
    if ((!(fd === null))) {
      send(reaper, cons(sym("accept"), cons(fd, null)));
      return acrHttpsAcceptLoop(lfd, reaper);
    } else if ((acrTcpRead(lfd, 0n, 0n) === null)) {
      send(reaper, sym("stop"));
      return true;
    } else {
      {
        const __xar_msg = recvTimeout(20n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
        }
      }
      return acrHttpsAcceptLoop(lfd, reaper);
    }
  }

  /**
   * Start HTTPS with a handler receiving :method, :path, :query and :body strings.
   * The returned listener handle supplies the bound port and supports stop.
   */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrHttpsStart<R>(port: bigint, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), certDer: string, privSeed: string): ReadonlyMap<string, bigint> {
    const lr = acrTcpListen(port);
    if ((lr === null)) {
      throw new Error("acr-https-start: cannot listen");
    } else {
      const lfd = head(lr);
      const actualPort = tail(lr);
      const parent = self();
      const reaper = spawn(
        (() => {
          return httpsReaper(certDer, privSeed, handler, new Map(), null);
        }),
        null
      );
      const srvPid = spawn(
        (() => {
          send(parent, [sym("ready"), actualPort]);
          return acrHttpsAcceptLoop(lfd, reaper);
        }),
        null
      );
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        throw new Error("acr-https-start timeout");
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("ready")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
          const p = head(tail(__xar_m));
          return new Map([[sym("lfd"), lfd], [sym("port"), p]]);
        }
        return null;
      }
    }
  }

  /** Get HTTPS server port. */
  export function acrHttpsPort(handle: ReadonlyMap<string, bigint>): bigint {
    return handle.get(sym("port"));
  }

  /** Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper. */
  /** @caps (!io !actors) */
  export function acrHttpsStop(handle: ReadonlyMap<string, bigint>): boolean {
    acrTcpClose(handle.get(sym("lfd")));
    return true;
  }

  /**
   * Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
   * seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
   */
  export interface HttpAcc {
    readonly chunks: readonly string[];
    readonly total: bigint;
    readonly tail: string;
    readonly bodyStart: bigint;
    readonly want: bigint;
  }

  /** An empty reader. */
  // local
  function httpAccNew(): HttpAcc {
    return makeHttpacc(null, 0n, "", -1n, -1n);
  }

  /**
   * Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
   * Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
   */
  // local
  function httpAccFindEnd(tail_2: string, data: string, base: bigint): bigint {
    const j = stringFind((tail_2 + al_sub(data, 0n, ((al_len(data) < 3n) ? al_len(data) : 3n))), "\r\n\r\n", 0n);
    if ((j >= 0n)) {
      return al_wrap((al_wrap((base - al_len(tail_2))) + al_wrap((j + 4n))));
    } else {
      const k = stringFind(data, "\r\n\r\n", 0n);
      if ((k < 0n)) {
        return -1n;
      } else {
        return al_wrap((base + al_wrap((k + 4n))));
      }
    }
  }

  /** The last three stream bytes after appending data. */
  // local
  function httpAccTail(tail_2: string, data: string): string {
    if ((al_len(data) >= 3n)) {
      return al_sub(data, al_wrap((al_len(data) - 3n)), al_len(data));
    } else {
      const j = (tail_2 + data);
      return al_sub(j, ((al_len(j) > 3n) ? al_wrap((al_len(j) - 3n)) : 0n), al_len(j));
    }
  }

  /** Join the received chunks once. */
  // local
  function httpAccBytes(a: HttpAcc): string {
    return bytesConcat(reverse(httpaccChunks(a)));
  }

  /**
   * Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
   * An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
   * rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
   * Transfer-Encoding.
   */
  // local
  function httpAccPush(a: HttpAcc, data: string, maxLen: bigint): HttpAcc | null {
    if ((al_len(data) === 0n)) {
      return a;
    } else {
      const base = httpaccTotal(a);
      const total = al_wrap((base + al_len(data)));
      const chunks = cons(data, httpaccChunks(a));
      if ((total > maxLen)) {
        return null;
      } else if ((httpaccBodyStart(a) >= 0n)) {
        return makeHttpacc(chunks, total, "", httpaccBodyStart(a), httpaccWant(a));
      } else {
        const bs = httpAccFindEnd(httpaccTail(a), data, base);
        if ((bs < 0n)) {
          if ((total > httpsMaxHeader())) {
            return null;
          } else {
            return makeHttpacc(chunks, total, httpAccTail(httpaccTail(a), data), -1n, -1n);
          }
        } else if ((bs > httpsMaxHeader())) {
          return null;
        } else {
          const buf = bytesConcat(reverse(chunks));
          const cl = parseHttpContentLength(buf, 0n, bs, -2n);
          if ((cl === -1n)) {
            return null;
          } else if ((cl === -2n)) {
            return makeHttpacc([buf], total, "", bs, -2n);
          } else if ((al_wrap((bs + cl)) > maxLen)) {
            return null;
          } else {
            return makeHttpacc([buf], total, "", bs, al_wrap((bs + cl)));
          }
        }
      }
    }
  }

  /**
   * Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
   * Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
   * Application Data records are tolerated, so an empty-record peer fails fast.
   */
  // local
  /** @caps !io */
  function acrHttpsReadReqLoop(conn: TLSConnection, deadline: bigint, acc: HttpAcc, maxLen: bigint, remEmpty: bigint): [TLSConnection, string] | null {
    if ((httpaccWant(acc) === -2n)) {
      return cons(conn, httpAccBytes(acc));
    } else if (((httpaccWant(acc) >= 0n) && (httpaccTotal(acc) >= httpaccWant(acc)))) {
      return cons(conn, al_sub(httpAccBytes(acc), 0n, httpaccWant(acc)));
    } else {
      const rd = acrTlsRead(conn, tlsMsLeft(deadline));
      if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
        return null;
      } else if ((al_len(tail(rd)) === 0n)) {
        if ((remEmpty <= 0n)) {
          return null;
        } else {
          return acrHttpsReadReqLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
        }
      } else {
        const next = httpAccPush(acc, tail(rd), maxLen);
        if ((next === null)) {
          return null;
        } else {
          return acrHttpsReadReqLoop(head(rd), deadline, next, maxLen, 16n);
        }
      }
    }
  }

  /** Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function acrHttpsHandleConn<R>(fd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)): boolean {
    const conn = tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(10000n));
    if ((conn === null)) {
      return null;
    } else {
      const rd = acrHttpsReadReqLoop(conn, tlsDeadline(30000n), httpAccNew(), 4194304n, 16n);
      if ((rd === null)) {
        return acrTcpClose(tlsconnectionFd(conn));
      } else {
        const conn2 = head(rd);
        const respWire = buildHttpResp(callHttpHandler(handler, tail(rd)));
        const conn3 = acrTlsWrite(conn2, respWire);
        if ((conn3 === null)) {
          return null;
        } else {
          return acrTlsClose(conn3);
        }
      }
    }
  }

  /** Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile. */
  // local
  /** @caps !e */
  function callHttpHandler<R>(handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), data: string): ReadonlyMap<string, R> {
    const nl = stringFind(data, "\r\n", 0n);
    const line = ((nl < 0n) ? "" : al_sub(data, 0n, nl));
    const sp1 = bytesFindByte(line, 0n, 32n);
    const sp2 = ((sp1 < 0n) ? -1n : bytesFindByte(line, al_wrap((sp1 + 1n)), 32n));
    const method = ((sp1 < 0n) ? "" : al_sub(line, 0n, sp1));
    const fpath = ((sp2 < 0n) ? "" : al_sub(line, al_wrap((sp1 + 1n)), sp2));
    const qpos = bytesFindByte(fpath, 0n, 63n);
    const path = ((qpos < 0n) ? fpath : al_sub(fpath, 0n, qpos));
    const query = ((qpos < 0n) ? "" : al_sub(fpath, al_wrap((qpos + 1n)), al_len(fpath)));
    const start = findHttpBodyStart(data, 0n);
    const body = ((start < 0n) ? "" : al_sub(data, start, al_len(data)));
    return handler(new Map([
      [sym(":method"), method],
      [sym(":path"), path],
      [sym(":query"), query],
      [sym(":body"), body]
    ]));
  }

  /** Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF. */
  // local
  function httpValueOk(s: string, i: bigint): boolean {
    return (
      (i >= al_len(s))
        ? true
        : (() => {
          const c = al_at(s, i);
          return (((c === 9n) || ((c >= 32n) && (!(c === 127n)))) ? httpValueOk(s, al_wrap((i + 1n))) : null);
        })()
    );
  }

  /** True when s[i..) is all ASCII digits. */
  // local
  function httpDigitsOk(s: string, i: bigint): boolean {
    return (
      (i >= al_len(s))
        ? true
        : (
          (al_at(s, i) >= 48n)
            ? ((al_at(s, i) <= 57n) ? httpDigitsOk(s, al_wrap((i + 1n))) : null)
            : null
        )
    );
  }

  /** Standard reason phrases for common codes; other valid codes get a neutral phrase. */
  // local
  function httpReason(code: bigint): string {
    if ((code === 200n)) {
      return "OK";
    } else if ((code === 201n)) {
      return "Created";
    } else if ((code === 204n)) {
      return "No Content";
    } else if ((code === 301n)) {
      return "Moved Permanently";
    } else if ((code === 302n)) {
      return "Found";
    } else if ((code === 304n)) {
      return "Not Modified";
    } else if ((code === 400n)) {
      return "Bad Request";
    } else if ((code === 401n)) {
      return "Unauthorized";
    } else if ((code === 403n)) {
      return "Forbidden";
    } else if ((code === 404n)) {
      return "Not Found";
    } else if ((code === 405n)) {
      return "Method Not Allowed";
    } else if ((code === 413n)) {
      return "Content Too Large";
    } else if ((code === 500n)) {
      return "Internal Server Error";
    } else if ((code === 503n)) {
      return "Service Unavailable";
    } else {
      return "Status";
    }
  }

  /** Serialize a validated status line, Content-Type, exact Content-Length and body. */
  // local
  function httpRespWire(code: bigint, ct: string, body: string): string {
    return ("HTTP/1.1 " + numberToString(code) + " " + httpReason(code) + "\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
  }

  /**
   * Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string), a Content-Type
   * that is not one header field value, or a non-string body becomes a 500, so handler output that echoes
   * request data can never split the response or inject headers.
   */
  // local
  function buildHttpResp<V>(resp: ReadonlyMap<string, V>): string {
    const status = (resp.has(sym(":status")) ? resp.get(sym(":status")) : 200n);
    const body = (resp.has(sym(":body")) ? resp.get(sym(":body")) : "");
    const ct = (resp.has(sym(":content-type")) ? resp.get(sym(":content-type")) : "text/plain");
    const code = ((numberp(status) && (status >= 100n) && (status <= 999n)) ? al_int(status) : ((stringp(status) &&
      (al_len(status) === 3n) &&
      al_truthy(httpDigitsOk(status, 0n)) &&
      (!(al_at(status, 0n) === 48n))) ? al_int(status) : -1n));
    if (((code > 0n) &&
      stringp(body) &&
      stringp(ct) &&
      (al_len(ct) > 0n) &&
      al_truthy(httpValueOk(ct, 0n)))) {
      return httpRespWire(code, ct, body);
    } else {
      return httpRespWire(500n, "text/plain", "Internal Server Error");
    }
  }

  /** Make HTTPS GET request (unpinned). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGet(host: string, port: bigint, path: string): string | null {
    return acrHttpsRequest(host, port, "GET", path, "", 10000n);
  }

  /** Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGetPinned(host: string, port: bigint, path: string, expectedPub: string): string | null {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000n);
    }
  }

  /** Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity. */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGetCa(host: string, port: bigint, path: string, caPemOrPath: string): string | null {
    return acrHttpsRequestCa(host, port, host, "GET", path, "", caPemOrPath, 10000n);
  }

  /** Find the offset after the HTTP header terminator, or -1 when incomplete. */
  // local
  function findHttpBodyStart(resp: string, i: bigint): bigint {
    const end = stringFind(resp, "\r\n\r\n", i);
    if ((end < 0n)) {
      return -1n;
    } else {
      return al_wrap((end + 4n));
    }
  }

  /** Accept only trailing spaces/tabs after the decimal header value. */
  // local
  function httpOwsOnly(s: string, i: bigint, end: bigint): boolean {
    return (
      (i === end)
        ? true
        : (() => {
          const c = al_at(s, i);
          return (((c === 32n) || (c === 9n)) ? httpOwsOnly(s, al_wrap((i + 1n)), end) : null);
        })()
    );
  }

  /** Parse a bounded decimal Content-Length with optional whitespace on either side. */
  // local
  function parseClDigits(s: string, i: bigint, end: bigint, acc: bigint, seen: boolean): bigint {
    if ((i >= end)) {
      if (al_truthy(seen)) {
        return acc;
      } else {
        return -1n;
      }
    } else {
      const c = al_at(s, i);
      if (((c >= 48n) && (c <= 57n))) {
        if ((acc > 419430n)) {
          return -1n;
        } else {
          const v = al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n))));
          if ((v > 4194304n)) {
            return -1n;
          } else {
            return parseClDigits(s, al_wrap((i + 1n)), end, v, true);
          }
        }
      } else if (((c === 32n) || (c === 9n))) {
        if (al_truthy(seen)) {
          if (al_truthy(httpOwsOnly(s, al_wrap((i + 1n)), end))) {
            return acc;
          } else {
            return -1n;
          }
        } else {
          return parseClDigits(s, al_wrap((i + 1n)), end, acc, null);
        }
      } else {
        return -1n;
      }
    }
  }

  /** Case-insensitive prefix check for "content-length:" at s[i..end). */
  // local
  function isClHeaderAt(s: string, i: bigint, end: bigint, pat: string, j: bigint): boolean {
    if ((j >= al_len(pat))) {
      return true;
    } else if ((al_wrap((i + j)) >= end)) {
      return null;
    } else {
      const c = al_at(s, al_wrap((i + j)));
      const lc = (((c >= 65n) && (c <= 90n)) ? al_wrap((c + 32n)) : c);
      if ((lc === al_at(pat, j))) {
        return isClHeaderAt(s, i, end, pat, al_wrap((j + 1n)));
      } else {
        return null;
      }
    }
  }

  /**
   * Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
   * Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
   */
  // local
  function parseHttpContentLength(hdrs: string, i: bigint, end: bigint, found: bigint): bigint {
    if ((i >= end)) {
      return found;
    } else {
      const nl0 = bytesFindByte(hdrs, i, 10n);
      const nextI = (((nl0 < 0n) || (nl0 >= end)) ? end : al_wrap((nl0 + 1n)));
      if (al_truthy(isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0n))) {
        return -1n;
      } else if (al_truthy(isClHeaderAt(hdrs, i, end, "content-length:", 0n))) {
        if ((!(found === -2n))) {
          return -1n;
        } else {
          const v = (
            ((nl0 < al_wrap((i + 16n))) || (!(al_at(hdrs, al_wrap((nl0 - 1n))) === 13n)))
              ? -1n
              : parseClDigits(hdrs, al_wrap((i + 15n)), al_wrap((nl0 - 1n)), 0n, null)
          );
          if ((v < 0n)) {
            return -1n;
          } else {
            return parseHttpContentLength(hdrs, nextI, end, v);
          }
        }
      } else {
        return parseHttpContentLength(hdrs, nextI, end, found);
      }
    }
  }

  /** Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host). */
  // local
  function httpsWireAtomLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const b = al_at(s, i);
      return (al_bool((b <= 32n)) || al_bool((b === 127n)));
    })())) {
      return null;
    } else {
      return httpsWireAtomLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes. */
  // local
  function httpsWireAtomP(s: string): boolean {
    return ((al_len(s) > 0n) ? httpsWireAtomLoop(s, 0n, al_len(s)) : null);
  }

  /**
   * Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
   * linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
   */
  // local
  /** @caps !io */
  function acrHttpsReadLoop(conn: TLSConnection, deadline: bigint, acc: HttpAcc, maxLen: bigint, remEmpty: bigint): [TLSConnection, string] | null {
    if (((httpaccWant(acc) >= 0n) && (httpaccTotal(acc) >= httpaccWant(acc)))) {
      return cons(conn, httpAccBytes(acc));
    } else {
      const rd = acrTlsRead(conn, tlsMsLeft(deadline));
      if ((rd === null)) {
        return null;
      } else if (al_eq(tail(rd), sym("eof"))) {
        return cons(head(rd), httpAccBytes(acc));
      } else if ((al_len(tail(rd)) === 0n)) {
        if ((remEmpty <= 0n)) {
          return null;
        } else {
          return acrHttpsReadLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
        }
      } else {
        const next = httpAccPush(acc, tail(rd), maxLen);
        if ((next === null)) {
          return null;
        } else {
          return acrHttpsReadLoop(head(rd), deadline, next, maxLen, 16n);
        }
      }
    }
  }

  /**
   * A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
   * empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
   * request or response line.
   */
  // local
  function httpsSelfCheck(): boolean {
    const a1 = httpAccPush(httpAccNew(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304n);
    const a2 = ((a1 === null) ? null : httpAccPush(a1, "\n\r", 4194304n));
    const a3 = ((a2 === null) ? null : httpAccPush(a2, "\nab", 4194304n));
    const a4 = ((a3 === null) ? null : httpAccPush(a3, "c", 4194304n));
    const a5 = ((a4 === null) ? null : httpAccPush(a4, "", 4194304n));
    const badCt = buildHttpResp(new Map([
      [sym(":status"), "200"],
      [sym(":content-type"), "text/html\r\nSet-Cookie: a=b"],
      [sym(":body"), "x"]
    ]));
    const ok = buildHttpResp(new Map([[sym(":status"), "404"], [sym(":body"), "none"]]));
    return (
      (!(a2 === null))
        ? (
          (httpaccBodyStart(a2) < 0n)
            ? (
              (!(a3 === null))
                ? (
                  (httpaccBodyStart(a3) === 37n)
                    ? (
                      (httpaccWant(a3) === 40n)
                        ? (
                          (httpaccTotal(a3) === 39n)
                            ? (
                              (!(a4 === null))
                                ? (
                                  al_equal(al_sub(httpAccBytes(a4), 0n, 40n), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc")
                                    ? (
                                      (!(a5 === null))
                                        ? (
                                          (httpaccTotal(a5) === 40n)
                                            ? (
                                              (al_len(httpaccChunks(a5)) === al_len(httpaccChunks(a4)))
                                                ? (
                                                  (httpAccPush(httpAccNew(), zeroBytes(65537n), 4194304n) === null)
                                                    ? (
                                                      (httpAccPush(httpAccNew(), "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n", 4194304n) === null)
                                                        ? (
                                                          (httpAccPush(httpAccNew(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304n) === null)
                                                            ? (
                                                              (stringFind(badCt, "HTTP/1.1 500 ", 0n) === 0n)
                                                                ? (
                                                                  (stringFind(badCt, "Set-Cookie", 0n) < 0n)
                                                                    ? (
                                                                      (stringFind(ok, "HTTP/1.1 404 Not Found\r\n", 0n) === 0n)
                                                                        ? (
                                                                          (stringFind(
                                                                            buildHttpResp(new Map([[sym(":status"), "2x0"], [sym(":body"), ""]])),
                                                                            "HTTP/1.1 500 ",
                                                                            0n
                                                                          ) === 0n)
                                                                            ? (
                                                                              al_truthy(httpsWireAtomP("/ok?x=1"))
                                                                                ? (
                                                                                  al_bool((!(al_truthy(httpsWireAtomP("/a\r\nX: y"))))) &&
                                                                                  al_bool((!(al_truthy(httpsWireAtomP("GE T")))))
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

  /**
   * Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
   * whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
   */
  // local
  /** @caps (!io !fs-ro) */
  function acrHttpsRequestImpl(host: string, port: bigint, method: string, path: string, body: string, pinPub: string, timeoutMs: bigint): string | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if ((!(al_truthy(httpsWireAtomP(host)) &&
      al_truthy(httpsWireAtomP(method)) &&
      al_truthy(httpsWireAtomP(reqPath))))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const conn = (
        (al_len(pinPub) > 0n)
          ? acrTlsConnectPinned(host, port, pinPub, timeoutMs)
          : acrTlsConnect(host, port, timeoutMs)
      );
      return acrHttpsRequestConnection(conn, host, method, reqPath, body, deadline);
    }
  }

  /** Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline. */
  // local
  /** @caps !io */
  function acrHttpsRequestConnection(conn: TLSConnection | null, host: string, method: string, path: string, body: string, deadline: bigint): string | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if (((conn === null) ||
      (!(al_truthy(httpsWireAtomP(host)) &&
        al_truthy(httpsWireAtomP(method)) &&
        al_truthy(httpsWireAtomP(reqPath)))))) {
      if ((conn === null)) {
        return null;
      } else {
        const _ = acrTcpClose(tlsconnectionFd(conn));
        return null;
      }
    } else {
      const req = (method + " " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
      const conn2 = acrTlsWrite(conn, req);
      if ((conn2 === null)) {
        return null;
      } else {
        const rdResult = acrHttpsReadLoop(conn2, deadline, httpAccNew(), 4194304n, 16n);
        if ((rdResult === null)) {
          const _ = acrTcpClose(tlsconnectionFd(conn2));
          return null;
        } else {
          const conn3 = head(rdResult);
          const resp = tail(rdResult);
          acrTlsClose(conn3);
          const bs = findHttpBodyStart(resp, 0n);
          if ((bs < 0n)) {
            return null;
          } else {
            const cl = parseHttpContentLength(resp, 0n, bs, -2n);
            const gotBody = al_sub(resp, bs, al_len(resp));
            if ((cl === -1n)) {
              return null;
            } else if (((cl >= 0n) && (!(al_len(gotBody) === cl)))) {
              return null;
            } else {
              return gotBody;
            }
          }
        }
      }
    }
  }

  /** Make HTTPS request (unpinned). Returns verified response body or nil. */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequest(host: string, port: bigint, method: string, path: string, body: string, timeoutMs: bigint): string | null {
    return acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs);
  }

  /** Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequestPinned(host: string, port: bigint, method: string, path: string, body: string, expectedPub: string, timeoutMs: bigint): string | null {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs);
    }
  }

  /** Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110. */
  // local
  function httpsHostHeader(sni: string): string {
    if (((bytesFindByte(sni, 0n, 58n) >= 0n) &&
      (!((al_len(sni) >= 2n) &&
        (al_at(sni, 0n) === 91n) &&
        (al_at(sni, al_wrap((al_len(sni) - 1n))) === 93n))))) {
      return ("[" + sni + "]");
    } else {
      return sni;
    }
  }

  /**
   * Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
   * Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
   */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequestCa(host: string, port: bigint, sni: string, method: string, path: string, body: string, caPemOrPath: string, timeoutMs: bigint): string | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if ((!(al_truthy(httpsWireAtomP(host)) &&
      al_truthy(httpsWireAtomP(sni)) &&
      al_truthy(httpsWireAtomP(method)) &&
      al_truthy(httpsWireAtomP(reqPath))))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const pem = x509LoadCaArgument(caPemOrPath);
      return acrHttpsRequestConnection(tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), timeoutMs), httpsHostHeader(sni), method, reqPath, body, deadline);
    }
  }

}

