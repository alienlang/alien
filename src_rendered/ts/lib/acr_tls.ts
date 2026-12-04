// [Alien pure view (ts) | 327 fns, 8 structs | 54 effectful]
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
  // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-key-update, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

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
    return String(n);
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

  /** Parse an RFC 4291 IPv6 literal (supporting :: compression and optional brackets) to 16 bytes, or nil. */
  // local
  function parseIpv6Bytes(s0: string): string | null {
    const n0 = al_len(s0);
    const s = (
      ((n0 >= 2n) && (al_at(s0, 0n) === 91n) && (al_at(s0, al_wrap((n0 - 1n))) === 93n))
        ? al_sub(s0, 1n, al_wrap((n0 - 1n)))
        : s0
    );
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

  /** Match one RFC 6125 DNS identity (exact or single left-most wildcard), rejecting IP literals and NULs. */
  // local
  function hostnameDnsPatternMatch(host: string, pattern: string): boolean {
    if (((al_len(host) === 0n) ||
      (al_len(pattern) === 0n) ||
      (bytesFindByte(host, 0n, 0n) >= 0n) ||
      (bytesFindByte(pattern, 0n, 0n) >= 0n) ||
      al_truthy(hostnameIpLiteral(host)) ||
      al_truthy(hostnameIpLiteral(pattern)))) {
      return null;
    } else if ((!((al_len(pattern) > 2n) && (al_at(pattern, 0n) === 42n) && (al_at(pattern, 1n) === 46n)))) {
      return dnsEqual(host, pattern);
    } else {
      const suffix = al_sub(pattern, 1n, al_len(pattern));
      const dot2 = bytesFindByte(suffix, 1n, 46n);
      const split = bytesFindByte(host, 0n, 46n);
      return (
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
   * Ed25519 scalar reduction uses exact local arithmetic and crosses function boundaries as bytes.
   * Each macro evaluates its input once; field arithmetic itself uses bounded fixnums.
   */
  // macro
  export function exactToBytes32(value: unknown): unknown {
    return [sym("let*"), [[sym("number#"), value], [sym("radix#"), 18446744073709551616n], [sym("hi#"), [sym("/"), sym("number#"), sym("radix#")]], [sym("hi2#"), [sym("/"), sym("hi#"), sym("radix#")]]], [sym("cat"), [sym("bytes-u64"), [sym("mod"), sym("number#"), sym("radix#")]], [sym("bytes-u64"), [sym("mod"), sym("hi#"), sym("radix#")]], [sym("bytes-u64"), [sym("mod"), sym("hi2#"), sym("radix#")]], [sym("bytes-u64"), [sym("/"), sym("hi2#"), sym("radix#")]]]];
  }

  /** Load four exact little-endian words, without introducing a fixnum guard on the result. */
  // macro
  export function bytes32ToExact(value: unknown): unknown {
    return [sym("let"), [[sym("input#"), value], [sym("radix#"), 18446744073709551616n]], [sym("+"), [sym("bytes-u64-at"), sym("input#"), 0n], [sym("*"), sym("radix#"), [sym("+"), [sym("bytes-u64-at"), sym("input#"), 8n], [sym("*"), sym("radix#"), [sym("+"), [sym("bytes-u64-at"), sym("input#"), 16n], [sym("*"), sym("radix#"), [sym("bytes-u64-at"), sym("input#"), 24n]]]]]]]];
  }

  /** Mask a fixnum to the low 32 bits. */
  // local
  function u32(x: bigint): bigint {
    return (x & 4294967295n);
  }

  /** Add words modulo 2^32 while staying in the fixnum range. */
  // local
  function u32Plus(a: bigint, b: bigint): bigint {
    return u32(al_wrap((a + b)));
  }

  /** Rotate the 32-bit ChaCha word within the fixnum range. */
  // local
  function u32Rotl(v: bigint, n: bigint): bigint {
    return u32((al_wrap((v << (n & 63n))) | (v >> (al_wrap((32n - n)) & 63n))));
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
  export type Field = bigint[];

  /** Carry base-2^17 digits toward the high limb, wrapping the final carry at coefficient 19. */
  // local
  /** @unique v: !i64-vec, -> !i64-vec */
  function fpCarry(v: bigint[], i: bigint, c: bigint): bigint[] {
    if ((i === 15n)) {
      return mapPut(v, 0n, al_wrap((al_vec_ref(v, 0n) + al_wrap((c * 19n)))));
    } else {
      const x = al_wrap((al_vec_ref(v, i) + c));
      const v_2: bigint[] = mapPut(v, i, (x & 131071n)); // !unique
      return fpCarry(v_2, al_wrap((i + 1n)), (x >> 17n));
    }
  }

  /** Normalize a convolution without any secret-dependent carry termination. */
  // local
  /** @unique v: !i64-vec */
  function fpNormalize(v: bigint[]): bigint[] {
    const v_2: bigint[] = fpCarry(v, 0n, 0n); // !unique
    const v_3: bigint[] = fpCarry(v_2, 0n, 0n); // !unique
    return fpCarry(v_3, 0n, 0n);
  }

  /** Add or subtract limbs, keeping the intermediate within the fixed carry-pass bounds. */
  // local
  /** @unique v: !i64-vec */
  function fpAddsub(a: Field, b: Field, sign: bigint, v: bigint[], i: bigint): Field {
    if ((i === 15n)) {
      return fpNormalize(v);
    } else {
      const x = al_wrap((al_vec_ref(a, i) + al_wrap((sign * al_vec_ref(b, i)))));
      const v_2: bigint[] = mapPut(v, i, x); // !unique
      return fpAddsub(a, b, sign, v_2, al_wrap((i + 1n)));
    }
  }

  /** Add two field elements modulo p. */
  // local
  function fpAdd(a: Field, b: Field): Field {
    return fpAddsub(a, b, 1n, new Array(al_idx(15n)).fill(0n), 0n);
  }

  /** Subtract two field elements modulo p. */
  // local
  function fpSub(a: Field, b: Field): Field {
    return fpAddsub(a, b, -1n, new Array(al_idx(15n)).fill(0n), 0n);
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
    const v: bigint[] = [...[
      al_wrap((al_wrap((a0 * b0)) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a1 * b14)) + al_wrap((al_wrap((a2 * b13)) + al_wrap((a3 * b12)))))) + al_wrap((al_wrap((al_wrap((a4 * b11)) + al_wrap((a5 * b10)))) + al_wrap((al_wrap((a6 * b9)) + al_wrap((a7 * b8)))))))) + al_wrap((al_wrap((al_wrap((a8 * b7)) + al_wrap((al_wrap((a9 * b6)) + al_wrap((a10 * b5)))))) + al_wrap((al_wrap((al_wrap((a11 * b4)) + al_wrap((a12 * b3)))) + al_wrap((al_wrap((a13 * b2)) + al_wrap((a14 * b1)))))))))))))),
      al_wrap((al_wrap((al_wrap((a0 * b1)) + al_wrap((a1 * b0)))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a2 * b14)) + al_wrap((al_wrap((a3 * b13)) + al_wrap((a4 * b12)))))) + al_wrap((al_wrap((a5 * b11)) + al_wrap((al_wrap((a6 * b10)) + al_wrap((a7 * b9)))))))) + al_wrap((al_wrap((al_wrap((a8 * b8)) + al_wrap((al_wrap((a9 * b7)) + al_wrap((a10 * b6)))))) + al_wrap((al_wrap((al_wrap((a11 * b5)) + al_wrap((a12 * b4)))) + al_wrap((al_wrap((a13 * b3)) + al_wrap((a14 * b2)))))))))))))),
      al_wrap((al_wrap((al_wrap((a0 * b2)) + al_wrap((al_wrap((a1 * b1)) + al_wrap((a2 * b0)))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a3 * b14)) + al_wrap((al_wrap((a4 * b13)) + al_wrap((a5 * b12)))))) + al_wrap((al_wrap((a6 * b11)) + al_wrap((al_wrap((a7 * b10)) + al_wrap((a8 * b9)))))))) + al_wrap((al_wrap((al_wrap((a9 * b8)) + al_wrap((al_wrap((a10 * b7)) + al_wrap((a11 * b6)))))) + al_wrap((al_wrap((a12 * b5)) + al_wrap((al_wrap((a13 * b4)) + al_wrap((a14 * b3)))))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((a0 * b3)) + al_wrap((a1 * b2)))) + al_wrap((al_wrap((a2 * b1)) + al_wrap((a3 * b0)))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a4 * b14)) + al_wrap((a5 * b13)))) + al_wrap((al_wrap((a6 * b12)) + al_wrap((al_wrap((a7 * b11)) + al_wrap((a8 * b10)))))))) + al_wrap((al_wrap((al_wrap((a9 * b9)) + al_wrap((al_wrap((a10 * b8)) + al_wrap((a11 * b7)))))) + al_wrap((al_wrap((a12 * b6)) + al_wrap((al_wrap((a13 * b5)) + al_wrap((a14 * b4)))))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((a0 * b4)) + al_wrap((a1 * b3)))) + al_wrap((al_wrap((a2 * b2)) + al_wrap((al_wrap((a3 * b1)) + al_wrap((a4 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a5 * b14)) + al_wrap((a6 * b13)))) + al_wrap((al_wrap((a7 * b12)) + al_wrap((al_wrap((a8 * b11)) + al_wrap((a9 * b10)))))))) + al_wrap((al_wrap((al_wrap((a10 * b9)) + al_wrap((a11 * b8)))) + al_wrap((al_wrap((a12 * b7)) + al_wrap((al_wrap((a13 * b6)) + al_wrap((a14 * b5)))))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((a0 * b5)) + al_wrap((al_wrap((a1 * b4)) + al_wrap((a2 * b3)))))) + al_wrap((al_wrap((a3 * b2)) + al_wrap((al_wrap((a4 * b1)) + al_wrap((a5 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a6 * b14)) + al_wrap((a7 * b13)))) + al_wrap((al_wrap((a8 * b12)) + al_wrap((a9 * b11)))))) + al_wrap((al_wrap((al_wrap((a10 * b10)) + al_wrap((a11 * b9)))) + al_wrap((al_wrap((a12 * b8)) + al_wrap((al_wrap((a13 * b7)) + al_wrap((a14 * b6)))))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((a0 * b6)) + al_wrap((al_wrap((a1 * b5)) + al_wrap((a2 * b4)))))) + al_wrap((al_wrap((al_wrap((a3 * b3)) + al_wrap((a4 * b2)))) + al_wrap((al_wrap((a5 * b1)) + al_wrap((a6 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((al_wrap((a7 * b14)) + al_wrap((a8 * b13)))) + al_wrap((al_wrap((a9 * b12)) + al_wrap((a10 * b11)))))) + al_wrap((al_wrap((al_wrap((a11 * b10)) + al_wrap((a12 * b9)))) + al_wrap((al_wrap((a13 * b8)) + al_wrap((a14 * b7)))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b7)) + al_wrap((a1 * b6)))) + al_wrap((al_wrap((a2 * b5)) + al_wrap((a3 * b4)))))) + al_wrap((al_wrap((al_wrap((a4 * b3)) + al_wrap((a5 * b2)))) + al_wrap((al_wrap((a6 * b1)) + al_wrap((a7 * b0)))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a8 * b14)) + al_wrap((al_wrap((a9 * b13)) + al_wrap((a10 * b12)))))) + al_wrap((al_wrap((al_wrap((a11 * b11)) + al_wrap((a12 * b10)))) + al_wrap((al_wrap((a13 * b9)) + al_wrap((a14 * b8)))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b8)) + al_wrap((a1 * b7)))) + al_wrap((al_wrap((a2 * b6)) + al_wrap((a3 * b5)))))) + al_wrap((al_wrap((al_wrap((a4 * b4)) + al_wrap((a5 * b3)))) + al_wrap((al_wrap((a6 * b2)) + al_wrap((al_wrap((a7 * b1)) + al_wrap((a8 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a9 * b14)) + al_wrap((al_wrap((a10 * b13)) + al_wrap((a11 * b12)))))) + al_wrap((al_wrap((a12 * b11)) + al_wrap((al_wrap((a13 * b10)) + al_wrap((a14 * b9)))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b9)) + al_wrap((a1 * b8)))) + al_wrap((al_wrap((a2 * b7)) + al_wrap((al_wrap((a3 * b6)) + al_wrap((a4 * b5)))))))) + al_wrap((al_wrap((al_wrap((a5 * b4)) + al_wrap((a6 * b3)))) + al_wrap((al_wrap((a7 * b2)) + al_wrap((al_wrap((a8 * b1)) + al_wrap((a9 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a10 * b14)) + al_wrap((a11 * b13)))) + al_wrap((al_wrap((a12 * b12)) + al_wrap((al_wrap((a13 * b11)) + al_wrap((a14 * b10)))))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b10)) + al_wrap((a1 * b9)))) + al_wrap((al_wrap((a2 * b8)) + al_wrap((al_wrap((a3 * b7)) + al_wrap((a4 * b6)))))))) + al_wrap((al_wrap((al_wrap((a5 * b5)) + al_wrap((al_wrap((a6 * b4)) + al_wrap((a7 * b3)))))) + al_wrap((al_wrap((a8 * b2)) + al_wrap((al_wrap((a9 * b1)) + al_wrap((a10 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((al_wrap((a11 * b14)) + al_wrap((a12 * b13)))) + al_wrap((al_wrap((a13 * b12)) + al_wrap((a14 * b11)))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b11)) + al_wrap((al_wrap((a1 * b10)) + al_wrap((a2 * b9)))))) + al_wrap((al_wrap((a3 * b8)) + al_wrap((al_wrap((a4 * b7)) + al_wrap((a5 * b6)))))))) + al_wrap((al_wrap((al_wrap((a6 * b5)) + al_wrap((al_wrap((a7 * b4)) + al_wrap((a8 * b3)))))) + al_wrap((al_wrap((a9 * b2)) + al_wrap((al_wrap((a10 * b1)) + al_wrap((a11 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((a12 * b14)) + al_wrap((al_wrap((a13 * b13)) + al_wrap((a14 * b12)))))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b12)) + al_wrap((al_wrap((a1 * b11)) + al_wrap((a2 * b10)))))) + al_wrap((al_wrap((a3 * b9)) + al_wrap((al_wrap((a4 * b8)) + al_wrap((a5 * b7)))))))) + al_wrap((al_wrap((al_wrap((a6 * b6)) + al_wrap((al_wrap((a7 * b5)) + al_wrap((a8 * b4)))))) + al_wrap((al_wrap((al_wrap((a9 * b3)) + al_wrap((a10 * b2)))) + al_wrap((al_wrap((a11 * b1)) + al_wrap((a12 * b0)))))))))) + al_wrap((19n * al_wrap((al_wrap((a13 * b14)) + al_wrap((a14 * b13)))))))),
      al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b13)) + al_wrap((al_wrap((a1 * b12)) + al_wrap((a2 * b11)))))) + al_wrap((al_wrap((al_wrap((a3 * b10)) + al_wrap((a4 * b9)))) + al_wrap((al_wrap((a5 * b8)) + al_wrap((a6 * b7)))))))) + al_wrap((al_wrap((al_wrap((a7 * b6)) + al_wrap((al_wrap((a8 * b5)) + al_wrap((a9 * b4)))))) + al_wrap((al_wrap((al_wrap((a10 * b3)) + al_wrap((a11 * b2)))) + al_wrap((al_wrap((a12 * b1)) + al_wrap((a13 * b0)))))))))) + al_wrap((19n * al_wrap((a14 * b14)))))),
      al_wrap((al_wrap((al_wrap((al_wrap((a0 * b14)) + al_wrap((al_wrap((a1 * b13)) + al_wrap((a2 * b12)))))) + al_wrap((al_wrap((al_wrap((a3 * b11)) + al_wrap((a4 * b10)))) + al_wrap((al_wrap((a5 * b9)) + al_wrap((a6 * b8)))))))) + al_wrap((al_wrap((al_wrap((al_wrap((a7 * b7)) + al_wrap((a8 * b6)))) + al_wrap((al_wrap((a9 * b5)) + al_wrap((a10 * b4)))))) + al_wrap((al_wrap((al_wrap((a11 * b3)) + al_wrap((a12 * b2)))) + al_wrap((al_wrap((a13 * b1)) + al_wrap((a14 * b0))))))))))
    ]]; // !unique
    return fpNormalize(v);
  }

  /** Multiply by the public Montgomery coefficient without a full convolution. */
  // local
  /** @unique v: !i64-vec */
  function fpScaleLoop(a: Field, k: bigint, v: bigint[], i: bigint): Field {
    if ((i === 15n)) {
      return fpNormalize(v);
    } else {
      const v_2: bigint[] = mapPut(v, i, al_wrap((k * al_vec_ref(a, i)))); // !unique
      return fpScaleLoop(a, k, v_2, al_wrap((i + 1n)));
    }
  }

  /** Build the public field constants smaller than one limb. */
  // local
  function fpSmall(x: bigint): Field {
    return mapPut(new Array(al_idx(15n)).fill(0n), 0n, x);
  }

  /** Load successive 17-bit little-endian digits, ignoring bit 255. */
  // local
  /** @unique v: !i64-vec */
  function fpLoad(s: string, i: bigint, v: bigint[]): Field {
    if ((i === 15n)) {
      return v;
    } else {
      const bit = al_wrap((i * 17n));
      const off = (bit >> 3n);
      const x = (al_at(s, off) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 8n)) | al_wrap((al_at(s, al_wrap((off + 2n))) << 16n))));
      const v_2: bigint[] = mapPut(v, i, ((x >> ((bit & 7n) & 63n)) & 131071n)); // !unique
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

  /** Select complete field coordinates with a mask, not a branch on an X25519 scalar bit. */
  // local
  /** @unique v: !i64-vec */
  function fpSelectLoop(a: Field, b: Field, mask: bigint, v: bigint[], i: bigint): Field {
    if ((i === 15n)) {
      return v;
    } else {
      const x = al_vec_ref(a, i);
      const y = al_vec_ref(b, i);
      const v_2: bigint[] = mapPut(v, i, (x ^ (mask & (x ^ y)))); // !unique
      return fpSelectLoop(a, b, mask, v_2, al_wrap((i + 1n)));
    }
  }

  /** Keep the first coordinate for bit zero or the second for bit one. */
  // local
  function fpSelect(a: Field, b: Field, bit: bigint): Field {
    return fpSelectLoop(a, b, al_wrap((-bit)), new Array(al_idx(15n)).fill(0n), 0n);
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
    const v: bigint[] = [...[
      al_wrap((al_wrap((a0 * a0)) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a1 * a14)) + al_wrap((al_wrap((a2 * a13)) + al_wrap((a3 * a12)))))) + al_wrap((al_wrap((al_wrap((a4 * a11)) + al_wrap((a5 * a10)))) + al_wrap((al_wrap((a6 * a9)) + al_wrap((a7 * a8)))))))))))),
      al_wrap((al_wrap((2n * al_wrap((a0 * a1)))) + al_wrap((al_wrap((19n * al_wrap((a8 * a8)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a2 * a14)) + al_wrap((al_wrap((a3 * a13)) + al_wrap((a4 * a12)))))) + al_wrap((al_wrap((a5 * a11)) + al_wrap((al_wrap((a6 * a10)) + al_wrap((a7 * a9)))))))))))))),
      al_wrap((al_wrap((a1 * a1)) + al_wrap((al_wrap((2n * al_wrap((a0 * a2)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a3 * a14)) + al_wrap((al_wrap((a4 * a13)) + al_wrap((a5 * a12)))))) + al_wrap((al_wrap((a6 * a11)) + al_wrap((al_wrap((a7 * a10)) + al_wrap((a8 * a9)))))))))))))),
      al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a3)) + al_wrap((a1 * a2)))))) + al_wrap((al_wrap((19n * al_wrap((a9 * a9)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a4 * a14)) + al_wrap((a5 * a13)))) + al_wrap((al_wrap((a6 * a12)) + al_wrap((al_wrap((a7 * a11)) + al_wrap((a8 * a10)))))))))))))),
      al_wrap((al_wrap((a2 * a2)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a4)) + al_wrap((a1 * a3)))))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a5 * a14)) + al_wrap((a6 * a13)))) + al_wrap((al_wrap((a7 * a12)) + al_wrap((al_wrap((a8 * a11)) + al_wrap((a9 * a10)))))))))))))),
      al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a5)) + al_wrap((al_wrap((a1 * a4)) + al_wrap((a2 * a3)))))))) + al_wrap((al_wrap((19n * al_wrap((a10 * a10)))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a6 * a14)) + al_wrap((a7 * a13)))) + al_wrap((al_wrap((a8 * a12)) + al_wrap((a9 * a11)))))))))))),
      al_wrap((al_wrap((a3 * a3)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((a0 * a6)) + al_wrap((al_wrap((a1 * a5)) + al_wrap((a2 * a4)))))))) + al_wrap((38n * al_wrap((al_wrap((al_wrap((a7 * a14)) + al_wrap((a8 * a13)))) + al_wrap((al_wrap((a9 * a12)) + al_wrap((a10 * a11)))))))))))),
      al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a7)) + al_wrap((a1 * a6)))) + al_wrap((al_wrap((a2 * a5)) + al_wrap((a3 * a4)))))))) + al_wrap((al_wrap((19n * al_wrap((a11 * a11)))) + al_wrap((38n * al_wrap((al_wrap((a8 * a14)) + al_wrap((al_wrap((a9 * a13)) + al_wrap((a10 * a12)))))))))))),
      al_wrap((al_wrap((a4 * a4)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a8)) + al_wrap((a1 * a7)))) + al_wrap((al_wrap((a2 * a6)) + al_wrap((a3 * a5)))))))) + al_wrap((38n * al_wrap((al_wrap((a9 * a14)) + al_wrap((al_wrap((a10 * a13)) + al_wrap((a11 * a12)))))))))))),
      al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a9)) + al_wrap((a1 * a8)))) + al_wrap((al_wrap((a2 * a7)) + al_wrap((al_wrap((a3 * a6)) + al_wrap((a4 * a5)))))))))) + al_wrap((al_wrap((19n * al_wrap((a12 * a12)))) + al_wrap((38n * al_wrap((al_wrap((a10 * a14)) + al_wrap((a11 * a13)))))))))),
      al_wrap((al_wrap((a5 * a5)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a10)) + al_wrap((a1 * a9)))) + al_wrap((al_wrap((a2 * a8)) + al_wrap((al_wrap((a3 * a7)) + al_wrap((a4 * a6)))))))))) + al_wrap((38n * al_wrap((al_wrap((a11 * a14)) + al_wrap((a12 * a13)))))))))),
      al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a11)) + al_wrap((al_wrap((a1 * a10)) + al_wrap((a2 * a9)))))) + al_wrap((al_wrap((a3 * a8)) + al_wrap((al_wrap((a4 * a7)) + al_wrap((a5 * a6)))))))))) + al_wrap((al_wrap((19n * al_wrap((a13 * a13)))) + al_wrap((38n * al_wrap((a12 * a14)))))))),
      al_wrap((al_wrap((a6 * a6)) + al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a12)) + al_wrap((al_wrap((a1 * a11)) + al_wrap((a2 * a10)))))) + al_wrap((al_wrap((a3 * a9)) + al_wrap((al_wrap((a4 * a8)) + al_wrap((a5 * a7)))))))))) + al_wrap((38n * al_wrap((a13 * a14)))))))),
      al_wrap((al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a13)) + al_wrap((al_wrap((a1 * a12)) + al_wrap((a2 * a11)))))) + al_wrap((al_wrap((al_wrap((a3 * a10)) + al_wrap((a4 * a9)))) + al_wrap((al_wrap((a5 * a8)) + al_wrap((a6 * a7)))))))))) + al_wrap((19n * al_wrap((a14 * a14)))))),
      al_wrap((al_wrap((a7 * a7)) + al_wrap((2n * al_wrap((al_wrap((al_wrap((a0 * a14)) + al_wrap((al_wrap((a1 * a13)) + al_wrap((a2 * a12)))))) + al_wrap((al_wrap((al_wrap((a3 * a11)) + al_wrap((a4 * a10)))) + al_wrap((al_wrap((a5 * a9)) + al_wrap((a6 * a8))))))))))))
    ]]; // !unique
    return fpNormalize(v);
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
      return x25519Ladder(scalar, u, al_wrap((i - 1n)), fpMul(aa, bb), fpMul(e, fpAdd(aa, fpScaleLoop(e, 121665n, new Array(al_idx(15n)).fill(0n), 0n))), fpSquare(sum_2), fpMul(u, fpSquare(diff)), bit);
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

  /** Update one ChaCha20 quarter-round in a uniquely owned, packed state. */
  // local
  /** @unique s: !i64-vec, -> !i64-vec */
  function qrState(s: bigint[], a: bigint, b: bigint, c: bigint, d: bigint): bigint[] {
    const x = al_vec_ref(s, a);
    const y = al_vec_ref(s, b);
    const z = al_vec_ref(s, c);
    const w = al_vec_ref(s, d);
    const x_2 = u32Plus(x, y);
    const w_2 = u32Rotl((w ^ x_2), 16n);
    const z_2 = u32Plus(z, w_2);
    const y_2 = u32Rotl((y ^ z_2), 12n);
    const x_3 = u32Plus(x_2, y_2);
    const w_3 = u32Rotl((w_2 ^ x_3), 8n);
    const z_3 = u32Plus(z_2, w_3);
    const y_3 = u32Rotl((y_2 ^ z_3), 7n);
    return i64VecSet(i64VecSet(i64VecSet(i64VecSet(s, a, x_3), b, y_3), c, z_3), d, w_3);
  }

  /** Pack constants, key, counter and nonce into the RFC 8439 layout. */
  // local
  /** @unique -> !i64-vec */
  function chacha20InitState(key: string, counter: bigint, nonce: string): bigint[] {
    return [...[
      1634760805n,
      857760878n,
      2036477234n,
      1797285236n,
      bytesU32At(key, 0n),
      bytesU32At(key, 4n),
      bytesU32At(key, 8n),
      bytesU32At(key, 12n),
      bytesU32At(key, 16n),
      bytesU32At(key, 20n),
      bytesU32At(key, 24n),
      bytesU32At(key, 28n),
      counter,
      bytesU32At(nonce, 0n),
      bytesU32At(nonce, 4n),
      bytesU32At(nonce, 8n)
    ]];
  }

  /** Apply ten column/diagonal double rounds without allocating intermediate states. */
  // local
  /** @unique s: !i64-vec, -> !i64-vec */
  function chacha20Rounds(r: bigint, s: bigint[]): bigint[] {
    if ((r === 10n)) {
      return s;
    } else {
      const s_2: bigint[] = qrState(s, 0n, 4n, 8n, 12n); // !unique
      const s_3: bigint[] = qrState(s_2, 1n, 5n, 9n, 13n); // !unique
      const s_4: bigint[] = qrState(s_3, 2n, 6n, 10n, 14n); // !unique
      const s_5: bigint[] = qrState(s_4, 3n, 7n, 11n, 15n); // !unique
      const s_6: bigint[] = qrState(s_5, 0n, 5n, 10n, 15n); // !unique
      const s_7: bigint[] = qrState(s_6, 1n, 6n, 11n, 12n); // !unique
      const s_8: bigint[] = qrState(s_7, 2n, 7n, 8n, 13n); // !unique
      const s_9: bigint[] = qrState(s_8, 3n, 4n, 9n, 14n); // !unique
      return chacha20Rounds(al_wrap((r + 1n)), s_9);
    }
  }

  /** Add the initial state back into the mixed state and serialize little-endian. */
  // local
  function chacha20Serialize(init: bigint[], mixed: bigint[], i: bigint, acc: readonly string[]): string {
    if ((i === 16n)) {
      return bytesConcat(reverse(acc));
    } else {
      return chacha20Serialize(init, mixed, al_wrap((i + 1n)), cons(bytesU32(u32Plus(al_vec_ref(init, i), al_vec_ref(mixed, i))), acc));
    }
  }

  /** Produce a block after the caller has checked key, nonce and counter bounds. */
  // local
  function chacha20BlockCore(key: string, counter: bigint, nonce: string): string {
    return chacha20Serialize(chacha20InitState(key, counter, nonce), chacha20Rounds(0n, chacha20InitState(key, counter, nonce)), 0n, null);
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

  /** XOR four stream bytes at a time, using byte-sized work only for the final short word. */
  // local
  function chacha20XorBlock(data: string, block: string, off: bigint, i: bigint, n: bigint, acc: readonly string[]): readonly string[] {
    if ((i >= n)) {
      return acc;
    } else if ((al_wrap((i + 4n)) <= n)) {
      return chacha20XorBlock(data, block, al_wrap((off + 4n)), al_wrap((i + 4n)), n, cons(bytesU32((bytesU32At(data, off) ^ bytesU32At(block, i))), acc));
    } else {
      return chacha20XorBlock(data, block, al_wrap((off + 1n)), al_wrap((i + 1n)), n, cons(bytesByte((al_at(data, off) ^ al_at(block, i))), acc));
    }
  }

  /** Encrypt/decrypt without slicing or copying each input block. */
  // local
  function chacha20Stream(key: string, ctr: bigint, nonce: string, data: string, off: bigint, acc: readonly string[]): string {
    const rem = al_wrap((al_len(data) - off));
    if ((rem <= 0n)) {
      return bytesConcat(reverse(acc));
    } else {
      return chacha20Stream(key, al_wrap((ctr + 1n)), nonce, data, al_wrap((off + 64n)), chacha20XorBlock(data, chacha20BlockCore(key, ctr, nonce), off, 0n, ((rem < 64n) ? rem : 64n), acc));
    }
  }

  /** Encrypt/decrypt a stream without ever reusing block counter zero on overflow. */
  export function chacha20Encrypt(key: string, counter: bigint, nonce: string, plaintext: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, al_len(plaintext)))) {
      return chacha20Stream(key, counter, nonce, plaintext, 0n, null);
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

  /** Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. */
  // local
  function poly1305Loop(key: string, msg: string, i: bigint, r0: bigint, r1: bigint, r2: bigint, r3: bigint, r4: bigint, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): string {
    const remaining = al_wrap((al_len(msg) - i));
    if ((remaining <= 0n)) {
      return poly1305Finish(key, h0, h1, h2, h3, h4);
    } else {
      const mask = 67108863n;
      const full = al_bool((remaining >= 16n));
      const block = (al_truthy(full) ? msg : (al_sub(msg, i, al_len(msg)) + bytesU64(1n) + bytesU64(0n)));
      const off = (al_truthy(full) ? i : 0n);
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
      return poly1305Loop(key, msg, al_wrap((i + 16n)), r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26n))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask));
    }
  }

  /** Clamp r as five limbs and authenticate msg with a 32-byte one-time key. */
  export function poly1305Mac(key: string, msg: string): string {
    if ((!(al_len(key) === 32n))) {
      throw new Error("Poly1305 requires a 32-byte key");
    } else {
      return poly1305Loop(key, msg, 0n, (bytesU32At(key, 0n) & 67108863n), ((bytesU32At(key, 3n) >> 2n) & 67108611n), ((bytesU32At(key, 6n) >> 4n) & 67092735n), ((bytesU32At(key, 9n) >> 6n) & 66076671n), ((bytesU32At(key, 12n) >> 8n) & 1048575n), 0n, 0n, 0n, 0n, 0n);
    }
  }

  /** Pad to 16-byte boundary. */
  // local
  function aeadPad16(data: string): string {
    const rem = al_mod(al_len(data), 16n);
    if ((rem === 0n)) {
      return "";
    } else {
      return zeroBytes(al_wrap((16n - al_int(rem))));
    }
  }

  /** Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct). */
  // local
  function aeadConstruct(aad: string, ct: string): string {
    return (aad + aeadPad16(aad) + ct + aeadPad16(ct) + bytesU64(al_len(aad)) + bytesU64(al_len(ct)));
  }

  /** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag. */
  export function aeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    const polyKey = al_sub((chacha20Block(key, 0n, nonce)), 0n, 32n);
    const ct = chacha20Encrypt(key, 1n, nonce, plaintext);
    const __th_1 = ct;
    const __th_2 = aeadConstruct(aad, __th_1);
    const __th_3 = poly1305Mac(polyKey, __th_2);
    return (ct + __th_3);
  }

  /** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. */
  export function aeadDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      const ctLen = al_wrap((total - 16n));
      const ct = al_sub(ciphertextTag, 0n, ctLen);
      const tag = al_sub(ciphertextTag, ctLen, total);
      const polyKey = al_sub((chacha20Block(key, 0n, nonce)), 0n, 32n);
      const macData = aeadConstruct(aad, ct);
      const expected = poly1305Mac(polyKey, macData);
      if (al_truthy(bytesCtEq(tag, expected))) {
        return chacha20Encrypt(key, 1n, nonce, ct);
      } else {
        return null;
      }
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

  /** Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash. */
  // local
  function tls13DeriveHsSecrets(sharedSecret: string, helloHash: string): ReadonlyMap<string, string> {
    const earlySecret = hkdfExtract(zeroKey(), zeroKey());
    const derived = deriveSecret(earlySecret, "derived", "");
    const hsSecret = hkdfExtract(derived, sharedSecret);
    const cHs = hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32n);
    const sHs = hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32n);
    const cKey = hkdfExpandLabel(cHs, "key", "", 32n);
    const cIv = hkdfExpandLabel(cHs, "iv", "", 12n);
    const sKey = hkdfExpandLabel(sHs, "key", "", 32n);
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

  /** Derive TLS 1.3 application secrets. */
  // local
  function tls13DeriveAppSecrets(hsSecret: string, fullHash: string): ReadonlyMap<string, string> {
    const derived = deriveSecret(hsSecret, "derived", "");
    const master = hkdfExtract(derived, zeroKey());
    const cAp = hkdfExpandLabel(master, "c ap traffic", fullHash, 32n);
    const sAp = hkdfExpandLabel(master, "s ap traffic", fullHash, 32n);
    const cKey = hkdfExpandLabel(cAp, "key", "", 32n);
    const cIv = hkdfExpandLabel(cAp, "iv", "", 12n);
    const sKey = hkdfExpandLabel(sAp, "key", "", 32n);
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
  function sha512K(): readonly Word64[] {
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
  function sha512H0(): readonly Word64[] {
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
  function sha512Schedule(msg: string, off: bigint, i: bigint, w: readonly Word64[]): readonly Word64[] {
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
  function sha512Rounds(k: readonly Word64[], w: readonly Word64[], h: readonly Word64[], i: bigint, a: Word64, b: Word64, c: Word64, d: Word64, e: Word64, f: Word64, g: Word64, hh: Word64): readonly Word64[] {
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
  function sha512Loop(msg: string, off: bigint, k: readonly Word64[], h: readonly Word64[]): string {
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

  /** Ed25519 group order L. */
  // macro
  export function edL(): unknown {
    return 7237005577332262213973186563042994240857116359379907606001950938285454250989n;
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
  /** @unique tbl: !i64-vec, -> !i64-vec */
  function edTableStore(tbl: bigint[], pt: readonly Field[], base: bigint, i: bigint): bigint[] {
    if ((i === 60n)) {
      return tbl;
    } else {
      const tbl_2: bigint[] = mapPut(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap(al_div(i, 15n)), pt), al_mod(i, 15n))); // !unique
      return edTableStore(tbl_2, pt, base, al_wrap((i + 1n)));
    }
  }

  /** Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry. */
  // local
  /** @unique tbl: !i64-vec */
  function edTableFill(tbl: bigint[], p: readonly Field[], prev: readonly Field[], j: bigint): bigint[] {
    if ((j === 16n)) {
      return tbl;
    } else {
      const cur = ((j === 2n) ? edPointDouble(p) : edPointAdd(prev, p));
      const tbl_2: bigint[] = edTableStore(tbl, cur, al_wrap((j * 60n)), 0n); // !unique
      return edTableFill(tbl_2, p, cur, al_wrap((j + 1n)));
    }
  }

  /** Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication. */
  // local
  function edTable(p: readonly Field[]): bigint[] {
    const tbl: bigint[] = edTableStore(new Array(al_idx(960n)).fill(0n), edIdentity(), 0n, 0n); // !unique
    const tbl_2: bigint[] = edTableStore(tbl, p, 60n, 0n); // !unique
    return edTableFill(tbl_2, p, p, 2n);
  }

  /** Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches. */
  // local
  /** @unique m: !i64-vec */
  function edDigitMasks(digit: bigint, m: bigint[], j: bigint): bigint[] {
    if ((j === 16n)) {
      return m;
    } else {
      const m_2: bigint[] = mapPut(m, j, al_wrap((0n - ((al_wrap(((j ^ digit) - 1n)) >> 8n) & 1n)))); // !unique
      return edDigitMasks(digit, m_2, al_wrap((j + 1n)));
    }
  }

  /** OR one limb of every table entry under its mask; all sixteen entries are read for every digit. */
  // local
  function edTableLimb(tbl: bigint[], masks: bigint[], off: bigint, j: bigint, acc: bigint): bigint {
    if ((j === 16n)) {
      return acc;
    } else {
      return edTableLimb(tbl, masks, al_wrap((off + 60n)), al_wrap((j + 1n)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))));
    }
  }

  /** Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index. */
  // local
  /** @unique v: !i64-vec */
  function edTableCoord(tbl: bigint[], masks: bigint[] | null, digit: bigint, c: bigint, v: bigint[], i: bigint): Field {
    if ((i === 15n)) {
      return v;
    } else {
      const off = al_wrap((al_wrap((c * 15n)) + i));
      const x = (
        (masks === null)
          ? al_vec_ref(tbl, al_wrap((al_wrap((digit * 60n)) + off)))
          : edTableLimb(tbl, masks, off, 0n, 0n)
      );
      const v_2: bigint[] = mapPut(v, i, x); // !unique
      return edTableCoord(tbl, masks, digit, c, v_2, al_wrap((i + 1n)));
    }
  }

  /** Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index. */
  // local
  function edTableEntry(tbl: bigint[], digit: bigint, secret: boolean): readonly Field[] {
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
  function edWindowLoop(scalar: string, tbl: bigint[], secret: boolean, w: bigint, acc: readonly Field[]): readonly Field[] {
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
  function edScalarmult(scalar: string, tbl: bigint[], secret: boolean): readonly Field[] {
    return edWindowLoop(scalar, tbl, secret, 63n, edIdentity());
  }

  /** The masked and direct table walks must agree, including the all-ones digit and [L]B = identity. */
  // local
  function edWindowSelfCheck(): boolean {
    const tbl = edTable(edB());
    const k = (bytesU64(-1n) + bytesU64(81985529216486895n) + zeroBytes(15n) + bytesByte(15n));
    const lb = exactToBytes32(edL());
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
    return exactToBytes32(al_mod((bytes32ToExact(al_sub(h, 0n, 32n)) + (115792089237316195423570985008687907853269984665640564039457584007913129639936n * bytes32ToExact(al_sub(h, 32n, 64n)))), edL()));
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
      const sv = exactToBytes32(al_mod((bytes32ToExact(rSc) + (bytes32ToExact(k) * bytes32ToExact(a))), edL()));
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
      if ((bytes32ToExact(sv) >= edL())) {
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
        return (String(carry) + acc);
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

  /** Decode an unsigned big-endian value inside its caller, preserving BigInt promotion. */
  // macro
  export function beToInt(value: unknown): unknown {
    return [sym("int"), [sym("be-to-decimal-loop"), value, 0n, "0"]];
  }

  /** Emit fixed-width bytes while carrying the exact value as a decimal string. */
  // local
  function intStringToBeLoop(v: string, n: bigint, acc: readonly string[]): string {
    if ((n === 0n)) {
      return bytesConcat(acc);
    } else {
      const number = al_int(v);
      return intStringToBeLoop(String(al_div(number, 256n)), al_wrap((n - 1n)), cons(bytesByte(al_int(al_mod(number, 256n))), acc));
    }
  }

  /** Encode an unsigned local exact integer without imposing an i64 function guard. */
  // macro
  export function intToBe(value: unknown, count: unknown): unknown {
    return [sym("int-string-to-be-loop"), [sym("str"), value], count, null];
  }

  /** Count significant bits while carrying the exact value as decimal text. */
  // local
  function intBitLength(v: string, n: bigint): bigint {
    const number = al_int(v);
    if ((number === 0n)) {
      return n;
    } else {
      return intBitLength(String(al_div(number, 2n)), al_wrap((n + 1n)));
    }
  }

  /** NIST P-256 field prime. */
  // macro
  export function p256P(): unknown {
    return 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
  }

  /** NIST P-256 subgroup order. */
  // macro
  export function p256N(): unknown {
    return 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
  }

  /** Reduce a local exact integer to its canonical P-256 field representative. */
  // macro
  export function p256Mod(value: unknown): unknown {
    return [sym("mod"), value, [sym("p256-p")]];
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
      return modPowLoop(String(al_mod((base * base), m)), String(al_div(exp, 2n)), mStr, String(((al_mod(exp, 2n) === 1n) ? al_mod((acc * base), m) : acc)));
    }
  }

  /** Raise a value modulo m without applying an i64 guard to exact operands. */
  // macro
  export function modPow(base: unknown, exp: unknown, modulus: unknown): unknown {
    return [sym("int"), [sym("mod-pow-loop"), [sym("str"), [sym("mod"), base, modulus]], [sym("str"), exp], [sym("str"), modulus], "1"]];
  }

  /** Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields. */
  export interface P256Point {
    readonly x: string;
    readonly y: string;
    readonly z: string;
  }

  /** Read a serialized Jacobian x coordinate as a local exact integer. */
  // macro
  export function p256X(point: unknown): unknown {
    return [sym("int"), [sym("p256point-x"), point]];
  }

  /** Read a serialized Jacobian y coordinate as a local exact integer. */
  // macro
  export function p256Y(point: unknown): unknown {
    return [sym("int"), [sym("p256point-y"), point]];
  }

  /** Read a serialized Jacobian z coordinate as a local exact integer. */
  // macro
  export function p256Z(point: unknown): unknown {
    return [sym("int"), [sym("p256point-z"), point]];
  }

  /** Return the P-256 identity point. */
  // local
  function p256Infinity(): P256Point {
    return makeP256point("0", "1", "0");
  }

  /** Double a Jacobian point using the a=-3 formulas from SEC 1. */
  // local
  function p256Double(p: P256Point): P256Point {
    if (((p256Z(p) === 0n) || (p256Y(p) === 0n))) {
      return p256Infinity();
    } else {
      const x = p256X(p);
      const y = p256Y(p);
      const z = p256Z(p);
      const yy = p256Mod((y * y));
      const yyyy = p256Mod((yy * yy));
      const zz = p256Mod((z * z));
      const s = p256Mod((4n * (x * yy)));
      const m = p256Mod((3n * (p256Mod((x - zz)) * p256Mod((x + zz)))));
      const nx = p256Mod(((m * m) - (2n * s)));
      const ny = p256Mod(((m * p256Mod((s - nx))) - (8n * yyyy)));
      const nz = p256Mod((2n * (y * z)));
      return makeP256point(String(nx), String(ny), String(nz));
    }
  }

  /** Add two Jacobian points, handling identity, equality and opposite points explicitly. */
  // local
  function p256Add(p: P256Point, q: P256Point): P256Point {
    if ((p256Z(p) === 0n)) {
      return q;
    } else if ((p256Z(q) === 0n)) {
      return p;
    } else {
      const z1z1 = p256Mod((p256Z(p) * p256Z(p)));
      const z2z2 = p256Mod((p256Z(q) * p256Z(q)));
      const u1 = p256Mod((p256X(p) * z2z2));
      const u2 = p256Mod((p256X(q) * z1z1));
      const s1 = p256Mod((p256Y(p) * (p256Z(q) * z2z2)));
      const s2 = p256Mod((p256Y(q) * (p256Z(p) * z1z1)));
      if ((u1 === u2)) {
        if ((s1 === s2)) {
          return p256Double(p);
        } else {
          return p256Infinity();
        }
      } else {
        const h = p256Mod((u2 - u1));
        const r = p256Mod((s2 - s1));
        const hh = p256Mod((h * h));
        const hhh = p256Mod((h * hh));
        const v = p256Mod((u1 * hh));
        const nx = p256Mod((((r * r) - hhh) - (2n * v)));
        const ny = p256Mod(((r * p256Mod((v - nx))) - (s1 * hhh)));
        const nz = p256Mod((h * (p256Z(p) * p256Z(q))));
        return makeP256point(String(nx), String(ny), String(nz));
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
      return p256MulLoop(String(al_div(k, 2n)), p256Double(p), ((al_mod(k, 2n) === 1n) ? p256Add(acc, p) : acc));
    }
  }

  /** Multiply a P-256 point by a local exact scalar. */
  // macro
  export function p256Mul(scalar: unknown, point: unknown): unknown {
    return [sym("p256-mul-loop"), [sym("str"), scalar], point, [sym("p256-infinity")]];
  }

  /** Convert a non-infinity Jacobian x coordinate to serialized affine form. */
  // local
  function p256AffineX(p: P256Point): string {
    const zi = modPow(p256Z(p), (p256P() - 2n), p256P());
    const zi2 = p256Mod((zi * zi));
    return String(p256Mod((p256X(p) * zi2)));
  }

  /** Validate and decode an uncompressed SEC1 P-256 public point. */
  // local
  function p256DecodePublic(wire: string): P256Point | null {
    if (((!(al_len(wire) === 65n)) || (!(al_at(wire, 0n) === 4n)))) {
      return null;
    } else {
      const x = beToInt(al_sub(wire, 1n, 33n));
      const y = beToInt(al_sub(wire, 33n, 65n));
      if (((x >= p256P()) ||
        (y >= p256P()) ||
        (!(p256Mod((y * y)) === p256Mod(((((x * x) * x) - (3n * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291n)))))) {
        return null;
      } else {
        return makeP256point(String(x), String(y), "1");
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
        return cons(String(beToInt(al_sub(s, start, next))), next);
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

  /** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation. */
  export function ecdsaP256Verify(publicKey: string, msg: string, signature: string): boolean {
    const q = p256DecodePublic(publicKey);
    const rs = ecdsaDerRs(signature);
    if (((q === null) || (rs === null))) {
      return null;
    } else {
      const r = al_int(head(rs));
      const s = al_int(tail(rs));
      if (((r <= 0n) || (r >= p256N()) || (s <= 0n) || (s >= p256N()))) {
        return null;
      } else {
        const w = modPow(s, (p256N() - 2n), p256N());
        const z = beToInt(sha256(msg));
        const u1 = al_mod((z * w), p256N());
        const u2 = al_mod((r * w), p256N());
        const g = makeP256point(
          "48439561293906451759052585252797914202762949526041747995844080717082404635286",
          "36134250956749795798585127919587881956611106672985015071877198253568414405109",
          "1"
        );
        const rpoint = p256Add(p256Mul(u1, g), p256Mul(u2, q));
        return (
          al_bool((!(p256Z(rpoint) === 0n))) &&
          al_bool((al_mod(al_int(p256AffineX(rpoint)), p256N()) === r))
        );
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
    const n = beToInt(modulus);
    const s = beToInt(signature);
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
      return intToBe(modPow(s, exponent, n), k);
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
   * Opaque application traffic state; use only the latest returned state for each socket. It keeps
   * both traffic secrets for KeyUpdate and whether this side still owes the peer its own KeyUpdate.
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
    readonly updateOwed: boolean;
  }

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
      const encrypted = aeadEncrypt(key, tlsNonce(iv, seq), aad, inner);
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
      const inner = aeadDecrypt(key, tlsNonce(iv, seq), al_at(rec, 1n), al_at(rec, 2n));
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

  /**
   * Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
   * Only allows a single dummy CCS before the first byte of the expected message.
   */
  // local
  /** @caps !io */
  function tlsReadHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, buf: string, expectedType: bigint, allowCcs: boolean): TLSHandshake | null {
    const n = al_len(buf);
    if (((n > 0n) && (!(al_at(buf, 0n) === expectedType)))) {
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

  /** Build ClientHello handshake message, omitting RFC 6066 SNI for empty or IP-literal hosts. */
  // local
  function tlsBuildClientHello(random: string, pubKey: string, sniHost: string): string {
    const ciphers = (bytesU16Be(2n) + bytesByte(19n) + bytesByte(3n));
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
    const exts = (extSni + extVer + extGrp + extSig + extKs);
    const chBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(0n) + ciphers + comp + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(1n) + bytesU24Be(al_len(chBody)) + chBody);
  }

  /** Build ServerHello handshake message. */
  // local
  function tlsBuildServerHello(random: string, pubKey: string, sessionId: string): string {
    const extVer = (bytesU16Be(43n) + bytesU16Be(2n) + bytesByte(3n) + bytesByte(4n));
    const extKs = (bytesU16Be(51n) + bytesU16Be(36n) + bytesU16Be(29n) + bytesU16Be(32n) + pubKey);
    const exts = (extVer + extKs);
    const shBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(al_len(sessionId)) + sessionId + bytesByte(19n) + bytesByte(3n) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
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

  /**
   * Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
   * The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
   */
  // local
  function tlsParseClientHello(ch: string): [string, string] | null {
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
        if (((csLen < 2n) ||
          ((csLen & 1n) === 1n) ||
          (al_wrap((cm + 4n)) > al_len(ch)) ||
          (!(al_truthy(tlsU16Member(ch, csStart, cm, 4867n)))) ||
          (!(u16BeAt(ch, cm) === 256n)))) {
          return null;
        } else {
          const ext = tlsExtAt(ch, al_wrap((cm + 2n)));
          if (((ext === null) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 43n, ""), 1n, 772n)))) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 10n, ""), 2n, 29n)))) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 13n, ""), 2n, 2055n)))))) {
            return null;
          } else {
            const shares = al_map_get_or(ext, 51n, "");
            const pub = (
              ((al_len(shares) >= 2n) && (u16BeAt(shares, 0n) === al_wrap((al_len(shares) - 2n))))
                ? tlsChShare(shares, 2n, "", new Map())
                : null
            );
            if ((pub === null)) {
              return null;
            } else {
              return cons(pub, al_sub(ch, 39n, off));
            }
          }
        }
      }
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
   */
  // local
  function tlsBuildHrr(sessionId: string): string {
    const exts = (bytesU16Be(43n) + bytesU16Be(2n) + bytesU16Be(772n) + bytesU16Be(51n) + bytesU16Be(2n) + bytesU16Be(29n));
    const body = (bytesU16Be(771n) + tlsHrrRandom() + bytesByte(al_len(sessionId)) + sessionId + bytesU16Be(4867n) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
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

  /** Require the offered TLS version, cipher, group, and valid random; this client sent an empty legacy session ID. */
  // local
  function tlsParseServerHello(sh: string): string | null {
    if (((al_len(sh) < 44n) ||
      (!(u16BeAt(sh, 4n) === 771n)) ||
      (!(al_at(sh, 38n) === 0n)) ||
      (!(u16BeAt(sh, 39n) === 4867n)) ||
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
          return al_sub(share, 4n, 36n);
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
   * post-handshake reassembly, the HTTP reader and validators, and CertificateEntry extensions.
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
                                                                                            ? (al_truthy(httpsSelfCheck()) ? tlsCertMsgSelfCheck() : null)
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

  /** Build EncryptedExtensions (empty). */
  // local
  function tlsBuildEe(): string {
    const body = bytesU16Be(0n);
    return (bytesByte(8n) + bytesU24Be(al_len(body)) + body);
  }

  /** Build Certificate message. */
  // local
  function tlsBuildCert(certDer: string): string {
    const entry = (bytesU24Be(al_len(certDer)) + certDer + bytesU16Be(0n));
    const clist = (bytesByte(0n) + bytesU24Be(al_len(entry)) + entry);
    return (bytesByte(11n) + bytesU24Be(al_len(clist)) + clist);
  }

  /** Build CertificateVerify message. */
  // local
  function tlsBuildCv(seed: string, th: string): string {
    const ctx = tlsCvContext(th);
    const sig = ed25519Sign(seed, ctx);
    const body = (bytesByte(8n) + bytesByte(7n) + bytesU16Be(al_len(sig)) + sig);
    return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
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
  function tlsConnectImpl(host: string, port: bigint, sni: string, pinPub: string, caPem: string, requireCa: boolean, timeoutMs: bigint): TLSConnection | null {
    if ((al_truthy(requireCa) &&
      ((!al_truthy(httpsWireAtomP(sni))) ||
        al_equal(caPem, "") ||
        (x509ParseRoots(acrTlsParsePem(caPem), null) === null)))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const fd = acrTcpConnect(host, port, timeoutMs);
      if ((fd === null)) {
        return null;
      } else {
        const priv = random32();
        const pub = x25519Base(priv);
        const ch = tlsBuildClientHello(random32(), pub, sni);
        const wr = tlsWriteRecord(fd, 22n, ch);
        const rec = ((wr === null) ? null : tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2n, null));
        if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
          return tlsAbort(fd);
        } else {
          const sh = al_at(rec, 0n);
          const spub = tlsParseServerHello(sh);
          const shared = ((spub === null) ? null : tlsSharedSecret(priv, spub));
          if ((shared === null)) {
            return tlsAbort(fd);
          } else {
            const tr = (ch + sh);
            const hk = tls13DeriveHsSecrets(shared, sha256(tr));
            return tlsClientProcessHs(fd, hk, tr, pinPub, caPem, requireCa, sni, deadline);
          }
        }
      }
    }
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
      return tlsConnectImpl(host, port, host, expectedPub, "", null, timeoutMs);
    }
  }

  /**
   * Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
   * Use acr-tls-connect-pinned when authenticating a specific server identity.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnect(host: string, port: bigint, timeoutMs: bigint): TLSConnection | null {
    return tlsConnectImpl(host, port, host, "", "", null, timeoutMs);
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
      return tlsConnectImpl(host, port, sni, "", pem, true, 15000n);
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

  /** Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature, EKU. */
  // local
  function x509ExtensionDefaults(): X509Extensions {
    return makeX509extensions(null, null, null, null, -1n, null, null, null, true);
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
            (String(al_at(buf, nth(1n, name))) + "." + String(al_at(buf, al_wrap((nth(1n, name) + 1n)))) + "." + String(al_at(buf, al_wrap((nth(1n, name) + 2n)))) + "." + String(al_at(buf, al_wrap((nth(1n, name) + 3n))))),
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

  /** Validate all EKU OID TLVs in a SEQUENCE and return (cons t has-server-auth), or nil on malformed DER. */
  // local
  function x509EkuWalk(buf: string, off: bigint, end: bigint, found: boolean): [boolean, boolean] | null {
    if ((off >= end)) {
      return cons(true, found);
    } else {
      const tlv = derReadTlv(buf, off, end);
      if (((tlv === null) ||
        (!(nth(0n, tlv) === 6n)) ||
        (nth(1n, tlv) >= nth(2n, tlv)) ||
        (!(al_truthy(derOidValidLoop(buf, nth(1n, tlv), nth(2n, tlv), true)))))) {
        return null;
      } else {
        const ov = al_sub(buf, nth(1n, tlv), nth(2n, tlv));
        const hit = (
          al_truthy(found)
            ? found
            : (
              al_equal(ov, (bytesByte(43n) + bytesByte(6n) + bytesByte(1n) + bytesByte(5n) + bytesByte(5n) + bytesByte(7n) + bytesByte(3n) + bytesByte(1n))) ||
              al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(37n) + bytesByte(0n)))
            )
        );
        return x509EkuWalk(buf, nth(3n, tlv), end, hit);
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
              x509extensionsEkuServerAuth(state)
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
              x509extensionsEkuServerAuth(state)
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
          const ek = x509EkuWalk(buf, nth(1n, seq), nth(2n, seq), null);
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

  /** Decode BasicConstraints cA and optional pathLenConstraint. */
  // local
  function x509ParseBasicConstraints(buf: string, start: bigint, end: bigint, state: X509Extensions): X509Extensions | null {
    const seq = derReadTlv(buf, start, end);
    if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === end)))) {
      return null;
    } else {
      const first = ((nth(1n, seq) === nth(2n, seq)) ? null : derReadTlv(buf, nth(1n, seq), nth(2n, seq)));
      const ca = (
        al_bool((!(first === null))) &&
        (
          al_bool((nth(0n, first) === 1n)) &&
          (
            al_bool((al_wrap((nth(2n, first) - nth(1n, first))) === 1n)) &&
            al_bool((!(al_at(buf, nth(1n, first)) === 0n)))
          )
        )
      );
      const poff = (((!(first === null)) && (nth(0n, first) === 1n)) ? nth(3n, first) : nth(1n, seq));
      const pt = ((poff === nth(2n, seq)) ? null : derReadTlv(buf, poff, nth(2n, seq)));
      const pv = ((pt === null) ? -1n : derUnsignedValue(buf, pt));
      if ((((!(pt === null)) && (pv === null)) || ((!(pt === null)) && (!(nth(3n, pt) === nth(2n, seq)))))) {
        return null;
      } else {
        return makeX509extensions(
          x509extensionsSanDnsNames(state),
          x509extensionsSanIpNames(state),
          x509extensionsSanPresent(state),
          ca,
          ((pt === null) ? -1n : al_int(pv)),
          x509extensionsKeyUsagePresent(state),
          x509extensionsKeyCertSign(state),
          x509extensionsDigitalSignature(state),
          x509extensionsEkuServerAuth(state)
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
              key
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

  /** Require current validity and CA/keyCertSign constraints for an issuing certificate. */
  // local
  function x509IssuerValid(cert: X509Certificate, now: bigint): boolean {
    return (
      (now >= x509certificateNotBefore(cert))
        ? (
          (now <= x509certificateNotAfter(cert))
            ? (
              al_truthy(x509certificateIsCa(cert))
                ? ((!al_truthy(x509certificateKeyUsagePresent(cert))) ? true : x509certificateKeyCertSign(cert))
                : null
            )
            : null
        )
        : null
    );
  }

  /** Return t if issuer is a valid CA within pathLenConstraint that verifies cert's signature. */
  // local
  function x509IssuerSignsCert(cert: X509Certificate, issuer: X509Certificate, now: bigint, caBelow: bigint): boolean {
    return (
      al_equal(x509certificateIssuer(cert), x509certificateSubject(issuer))
        ? (
          al_truthy(x509IssuerValid(issuer, now))
            ? (
              ((x509certificatePathLen(issuer) < 0n) || (caBelow <= x509certificatePathLen(issuer)))
                ? x509VerifySignature(cert, issuer)
                : null
            )
            : null
        )
        : null
    );
  }

  /** Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed. */
  // local
  function x509TryRoots(cert: X509Certificate, roots: readonly X509Certificate[], now: bigint, caBelow: bigint): boolean {
    if ((roots === null)) {
      return null;
    } else if (al_truthy(x509IssuerSignsCert(cert, head(roots), now, caBelow))) {
      return true;
    } else {
      return x509TryRoots(cert, tail(roots), now, caBelow);
    }
  }

  /** Try every matching intermediate candidate in cands and continue path building toward roots. */
  // local
  function x509TryIntermediates(cert: X509Certificate, cands: readonly X509Certificate[], allInter: readonly X509Certificate[], roots: readonly X509Certificate[], now: bigint, caBelow: bigint, depth: bigint): boolean {
    if ((cands === null)) {
      return null;
    } else if ((al_truthy(x509certificateEkuServerAuth(head(cands))) &&
      al_truthy(x509IssuerSignsCert(cert, head(cands), now, caBelow)) &&
      al_truthy(x509ValidatePathLoop(head(cands), allInter, roots, now, al_wrap((caBelow + 1n)), al_wrap((depth + 1n)))))) {
      return true;
    } else {
      return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth);
    }
  }

  /** Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen constraints. */
  // local
  function x509ValidatePathLoop(cert: X509Certificate, intermediates: readonly X509Certificate[], roots: readonly X509Certificate[], now: bigint, caBelow: bigint, depth: bigint): boolean {
    if ((depth > 16n)) {
      return null;
    } else {
      return al_or(
        x509TryRoots(cert, roots, now, caBelow),
        () => x509TryIntermediates(cert, intermediates, intermediates, roots, now, caBelow, depth)
      );
    }
  }

  /** Require leaf digitalSignature when keyUsage is present and EKU serverAuth when EKU is present. */
  // local
  function x509LeafUsageOk(cert: X509Certificate): boolean {
    return (
      al_truthy((
        (!al_truthy(x509certificateKeyUsagePresent(cert)))
          ? true
          : x509certificateDigitalSignature(cert)
      ))
        ? x509certificateEkuServerAuth(cert)
        : null
    );
  }

  /** Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor. */
  // local
  function x509ValidateChain(chain: readonly X509Certificate[], roots: readonly X509Certificate[], hostname: string, now: bigint): boolean {
    return (
      (!(chain === null))
        ? (
          (!(roots === null))
            ? (
              (now >= 0n)
                ? (() => {
                  const leaf = head(chain);
                  return (
                    (now >= x509certificateNotBefore(leaf))
                      ? (
                        (now <= x509certificateNotAfter(leaf))
                          ? (
                            al_truthy(x509LeafUsageOk(leaf))
                              ? (
                                al_truthy(x509EndpointMatch(hostname, x509certificateSanDnsNames(leaf), x509certificateSanIpNames(leaf), x509certificateCommonName(leaf), x509certificateSanPresent(leaf)))
                                  ? x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n)
                                  : null
                              )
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

  /** Bind the signature to the RFC 8446 server context and handshake hash. */
  // local
  function tlsCvContext(thHash: string): string {
    return ("                                                                " + "TLS 1.3, server CertificateVerify" + bytesByte(0n) + thHash);
  }

  /** Parse and verify a supported TLS 1.3 CertificateVerify signature. */
  // local
  function tlsVerifyCv(msg: string, certPub: X509PublicKey, transcript: string): boolean {
    if ((al_len(msg) < 8n)) {
      return null;
    } else {
      const scheme = u16BeAt(msg, 4n);
      const sigLen = u16BeAt(msg, 6n);
      if ((!(al_len(msg) === al_wrap((8n + sigLen))))) {
        return null;
      } else {
        const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
        const ctx = tlsCvContext(sha256(transcript));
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
   * Read EncryptedExtensions, Certificate, CertificateVerify and Finished in exactly that order.
   * Each complete message is hashed once, regardless of where records split or coalesce it.
   * Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientFlight(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, pin: string, caPem: string, requireCa: boolean, sni: string, deadline: bigint, expected: bigint, seq: Word64, buf: string, pub: X509PublicKey): TLSConnection | null {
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
        if (((ext === null) || (!al_truthy(tlsEeValid(ext))))) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), pin, caPem, requireCa, sni, deadline, 11n, next, rest, pub);
        }
      } else if ((expected === 11n)) {
        const ders = tlsExtractCertChain(msg);
        const edKey = ((ders === null) ? null : tlsExtractCertEd25519Pub(head(ders)));
        const fastKey = ((edKey === null) ? null : makeX509publickey(sym("ed25519"), edKey, 0n));
        const chain = (
          (al_truthy(requireCa) || (fastKey === null))
            ? ((ders === null) ? null : x509ParseList(ders, null))
            : null
        );
        const leaf = ((chain === null) ? null : head(chain));
        const key = ((fastKey === null) ? ((leaf === null) ? null : x509certificatePublicKey(leaf)) : fastKey);
        const roots = ((!al_truthy(requireCa)) ? null : x509ParseRoots(acrTlsParsePem(caPem), null));
        const trusted = (
          (!al_truthy(requireCa))
            ? true
            : ((!(roots === null)) ? x509ValidateChain(chain, roots, sni, x509NowSeconds()) : null)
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
          return tlsClientFlight(fd, hk, (tr + msg), pin, caPem, requireCa, sni, deadline, 15n, next, rest, key);
        }
      } else if ((expected === 15n)) {
        if (al_truthy(tlsVerifyCv(msg, pub, tr))) {
          return tlsClientFlight(fd, hk, (tr + msg), pin, caPem, requireCa, sni, deadline, 20n, next, rest, pub);
        } else {
          return tlsAbort(fd);
        }
      } else if ((expected === 20n)) {
        if ((al_equal(rest, "") && al_truthy(tlsFinishedOk(msg, hk.get(sym("s-hs")), sha256(tr))))) {
          return tlsClientSendFinished(fd, hk, sha256((tr + msg)));
        } else {
          return tlsAbort(fd);
        }
      } else {
        return tlsAbort(fd);
      }
    }
  }

  /** This ClientHello requests only the optional SNI acknowledgement or supported group hint in EE. */
  // local
  function tlsEeValid(ext: ReadonlyMap<bigint, string>): boolean {
    const sni = al_bool(ext.has(0n));
    const groups = al_bool(ext.has(10n));
    return (
      (al_len(ext) === al_wrap(((al_truthy(sni) ? 1n : 0n) + (al_truthy(groups) ? 1n : 0n))))
        ? (
          ((!al_truthy(sni)) || al_equal(ext.get(0n), ""))
            ? (
              (!al_truthy(groups))
                ? true
                : (() => {
                  const ids = ext.get(10n);
                  const n = al_len(ids);
                  return (
                    al_bool((n >= 4n)) &&
                    (al_bool(((n & 1n) === 0n)) && al_bool((u16BeAt(ids, 0n) === al_wrap((n - 2n)))))
                  );
                })()
            )
            : null
        )
        : null
    );
  }

  /** Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes. */
  // local
  function tlsFinishedOk(msg: string, key: string, th: string): boolean {
    return ((al_len(msg) === 36n) ? bytesCtEq(al_sub(msg, 4n, 36n), tls13FinishedVerify(key, th)) : null);
  }

  /** Start the authenticated server flight with EncryptedExtensions, before accepting any certificate. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientProcessHs(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, pin: string, caPem: string, requireCa: boolean, sni: string, deadline: bigint): TLSConnection | null {
    return tlsClientFlight(fd, hk, tr, pin, caPem, requireCa, sni, deadline, 8n, tlsSeqZero(), "", makeX509publickey(sym("none"), "", 0n));
  }

  /** Install application traffic keys and secrets only after the expected Finished is verified. */
  // local
  function tlsAppConnection(fd: bigint, ak: ReadonlyMap<string, string>, client: boolean): TLSConnection {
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
      null
    );
  }

  /** Send the client Finished before installing application keys. */
  // local
  /** @caps !io */
  function tlsClientSendFinished(fd: bigint, hk: ReadonlyMap<string, string>, fh: string): TLSConnection | null {
    const msg = tlsBuildFinished(hk.get(sym("c-hs")), fh);
    if ((tlsWriteEnc(fd, hk.get(sym("c-key")), hk.get(sym("c-iv")), tlsSeqZero(), 22n, msg) === null)) {
      return tlsAbort(fd);
    } else {
      return tlsAppConnection(fd, tls13DeriveAppSecrets(hk.get(sym("hs-secret")), fh), true);
    }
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
      return tlsServerHs(fd, certDer, privSeed, tlsDeadline(timeoutMs));
    }
  }

  /**
   * Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
   * supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHs(fd: bigint, certDer: string, seed: string, deadline: bigint): TLSConnection | null {
    const rec = tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, null);
    if (((rec === null) ||
      (!(al_equal(al_at(rec, 1n), ""))) ||
      (al_len(certDer) > 262131n) ||
      (!(al_len(seed) === 32n)))) {
      return tlsAbort(fd);
    } else {
      const ch = al_at(rec, 0n);
      const hello = tlsParseClientHello(ch);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else if (al_equal(head(hello), "")) {
        return tlsServerRetry(fd, certDer, seed, deadline, ch, tail(hello));
      } else {
        return tlsServerHello(fd, certDer, seed, deadline, ch, hello, null);
      }
    }
  }

  /**
   * Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
   * X25519 share and the same session ID. The transcript restarts with message_hash(ClientHello1).
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerRetry(fd: bigint, certDer: string, seed: string, deadline: bigint, ch1: string, sid: string): TLSConnection | null {
    const hrr = tlsBuildHrr(sid);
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
      if (((hello === null) || al_equal(head(hello), "") || (!(al_equal(tail(hello), sid))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerHello(fd, certDer, seed, deadline, (bytesByte(254n) + bytesU24Be(32n) + sha256(ch1) + hrr + ch2), hello, true);
      }
    }
  }

  /**
   * Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
   * retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHello(fd: bigint, certDer: string, seed: string, deadline: bigint, prefix: string, hello: [string, string], ccsSent: boolean): TLSConnection | null {
    const priv = random32();
    const shared = tlsSharedSecret(priv, head(hello));
    if ((shared === null)) {
      return tlsAbort(fd);
    } else {
      const sh = tlsBuildServerHello(random32(), x25519Base(priv), tail(hello));
      const tr = (prefix + sh);
      const hk = tls13DeriveHsSecrets(shared, sha256(tr));
      if (((tlsWriteRecord(fd, 22n, sh) === null) ||
        ((!al_truthy(ccsSent)) &&
          (!(al_equal(tail(hello), ""))) &&
          (tlsWriteRecord(fd, 20n, bytesByte(1n)) === null)))) {
        return tlsAbort(fd);
      } else {
        return tlsServerSendFlight(fd, hk, tr, certDer, seed, deadline);
      }
    }
  }

  /** Write server flight messages, splitting large messages without resetting their sequence number. */
  // local
  /** @caps !io */
  function tlsServerSendFlight(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, der: string, seed: string, deadline: bigint): TLSConnection | null {
    const sk = hk.get(sym("s-key"));
    const iv = hk.get(sym("s-iv"));
    const ee = tlsBuildEe();
    const cert = tlsBuildCert(der);
    const tr_2 = (tr + ee + cert);
    const cv = tlsBuildCv(seed, sha256(tr_2));
    const tr_3 = (tr_2 + cv);
    const fin = tlsBuildFinished(hk.get(sym("s-hs")), sha256(tr_3));
    const seq = tlsWriteHs(fd, sk, iv, tlsSeqZero(), ee, 0n);
    const seq_2 = ((seq === null) ? null : tlsWriteHs(fd, sk, iv, seq, cert, 0n));
    const seq_3 = ((seq_2 === null) ? null : tlsWriteHs(fd, sk, iv, seq_2, cv, 0n));
    const seq_4 = ((seq_3 === null) ? null : tlsWriteHs(fd, sk, iv, seq_3, fin, 0n));
    if ((seq_4 === null)) {
      return tlsAbort(fd);
    } else {
      return tlsServerReadFin(fd, hk, sha256((tr_3 + fin)), deadline);
    }
  }

  /** Verify the reassembled client Finished, then derive application keys up to server Finished. */
  // local
  /** @caps !io */
  function tlsServerReadFin(fd: bigint, hk: ReadonlyMap<string, string>, fh: string, deadline: bigint): TLSConnection | null {
    const fin = tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tlsSeqZero(), "", 20n, true);
    if (((!(fin === null)) &&
      al_equal(al_at(fin, 1n), "") &&
      al_truthy(tlsFinishedOk(al_at(fin, 0n), hk.get(sym("c-hs")), fh)))) {
      return tlsAppConnection(fd, tls13DeriveAppSecrets(hk.get(sym("hs-secret")), fh), null);
    } else {
      return tlsAbort(fd);
    }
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
      owed
    );
  }

  /** Copy the state with one current direction's record sequence advanced. */
  // local
  function tlsUpdateSeq(c: TLSConnection, clientDir: boolean, seq: Word64): TLSConnection {
    return tlsSetDir(c, clientDir, (al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)), (al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), (al_truthy(clientDir) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), seq, tlsconnectionUpdateOwed(c));
  }

  /**
   * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
   * sequence at zero, and record whether this side now owes the peer a KeyUpdate.
   */
  // local
  function tlsRotate(c: TLSConnection, clientDir: boolean, owed: boolean): TLSConnection {
    const next = hkdfExpandLabel((al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)), "traffic upd", "", 32n);
    return tlsSetDir(c, clientDir, next, hkdfExpandLabel(next, "key", "", 32n), hkdfExpandLabel(next, "iv", "", 12n), tlsSeqZero(), owed);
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
    const c = (al_truthy(tlsconnectionUpdateOwed(conn)) ? tlsSendKeyUpdate(conn, null) : conn);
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
        return tlsRotate(c, al_bool((!al_truthy(tlsconnectionClient(c)))), al_or(tlsconnectionUpdateOwed(c), () => al_bool((al_at(m, 4n) === 1n))));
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
    const conn = makeTlsconnection(-1n, true, sec, iv, sec, iv, tlsSeqZero(), makeWord64(0n, 7n), sec, sec, null);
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
          al_truthy(tlsconnectionUpdateOwed(rot))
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
  /** @caps (!io !fs-ro !actors !dyn) */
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
  /** @caps (!io !fs-ro !actors !dyn) */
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
  /** @caps (!io !fs-ro !actors !dyn) */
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
  /** @caps (!io !fs-ro !actors !dyn) */
  function acrHttpsHandleConn<R>(fd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)): boolean {
    const conn = tlsServerHs(fd, certDer, privSeed, tlsDeadline(10000n));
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
  /** @caps !dyn */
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
      return acrHttpsRequestConnection(tlsConnectImpl(host, port, sni, "", pem, true, timeoutMs), httpsHostHeader(sni), method, reqPath, body, deadline);
    }
  }

}

