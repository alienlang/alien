// [Alien pure view (js) | 327 fns, 8 structs | 54 effectful]
// effects: spawn=3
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
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

// module acr_tls

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-key-update, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// import acr_net

/** Accumulate differences in four lanes where possible; the trip count depends only on length. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {bigint} diff @returns {boolean} */
function acr_tls__bytesCtEqLoop(a, b, i, n, diff) {
  if ((i >= n)) {
    return al_bool((diff === 0n));
  } else if ((al_wrap((i + 4n)) <= n)) {
    return acr_tls__bytesCtEqLoop(a, b, al_wrap((i + 4n)), n, (diff | (bytesU32At(a, i) ^ bytesU32At(b, i))));
  } else {
    return acr_tls__bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time byte-string equality comparison for MAC/Finished verification. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_tls__bytesCtEq(a, b) {
  const na = al_len(a);
  const nb = al_len(b);
  if ((!(na === nb))) {
    return null;
  } else {
    return acr_tls__bytesCtEqLoop(a, b, 0n, na, 0n);
  }
}

/** Format a decimal length or HTTP status on the wire. */
// local
/** @param {bigint} n @returns {string} */
function acr_tls__numberToString(n) {
  return String(n);
}

/** Lowercase one ASCII byte while leaving nonletters unchanged. */
// local
/** @param {bigint} c @returns {bigint} */
function acr_tls__asciiLowerByte(c) {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** Compare ASCII DNS names case-insensitively without allocating normalized copies. */
// local
/** @param {string} a @param {string} b @param {bigint} i @returns {boolean} */
function acr_tls__dnsEqualLoop(a, b, i) {
  return (
    (i === al_len(a))
      ? true
      : (
        (acr_tls__asciiLowerByte(al_at(a, i)) === acr_tls__asciiLowerByte(al_at(b, i)))
          ? acr_tls__dnsEqualLoop(a, b, al_wrap((i + 1n)))
          : null
      )
  );
}

/** Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_tls__dnsEqual(a, b) {
  return (
    (al_len(a) === al_len(b))
      ? (
        (bytesFindByte(a, 0n, 0n) < 0n)
          ? ((bytesFindByte(b, 0n, 0n) < 0n) ? acr_tls__dnsEqualLoop(a, b, 0n) : null)
          : null
      )
      : null
  );
}

/** Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end). */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {bigint} val @param {bigint} digits @returns {([bigint, bigint] | null)} */
function acr_tls__parseIpv4Octet(s, off, end, val, digits) {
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
          return acr_tls__parseIpv4Octet(s, al_wrap((off + 1n)), end, next, al_wrap((digits + 1n)));
        }
      }
    } else {
      return null;
    }
  }
}

/** Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4. */
// local
/** @param {string} s @returns {(string | null)} */
function acr_tls__parseIpv4Bytes(s) {
  const n = al_len(s);
  const o1 = acr_tls__parseIpv4Octet(s, 0n, n, 0n, 0n);
  if (((o1 === null) || (tail(o1) >= n) || (!(al_at(s, tail(o1)) === 46n)))) {
    return null;
  } else {
    const o2 = acr_tls__parseIpv4Octet(s, al_wrap((tail(o1) + 1n)), n, 0n, 0n);
    if (((o2 === null) || (tail(o2) >= n) || (!(al_at(s, tail(o2)) === 46n)))) {
      return null;
    } else {
      const o3 = acr_tls__parseIpv4Octet(s, al_wrap((tail(o2) + 1n)), n, 0n, 0n);
      if (((o3 === null) || (tail(o3) >= n) || (!(al_at(s, tail(o3)) === 46n)))) {
        return null;
      } else {
        const o4 = acr_tls__parseIpv4Octet(s, al_wrap((tail(o3) + 1n)), n, 0n, 0n);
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
/** @param {bigint} c @returns {bigint} */
function acr_tls__ipv6HexNibble(c) {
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
/** @param {bigint} n @returns {string} */
function acr_tls__ipv6NibbleChar(n) {
  return bytesByte(((n < 10n) ? al_wrap((48n + n)) : al_wrap((87n + n))));
}

/** Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups. */
// local
/** @param {string} raw @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls__formatIpv6Hex(raw, i, acc) {
  if ((i >= 16n)) {
    return bytesConcat(reverse(acc));
  } else {
    const hi = al_at(raw, i);
    const lo = al_at(raw, al_wrap((i + 1n)));
    const grp = (acr_tls__ipv6NibbleChar((hi >> 4n)) + acr_tls__ipv6NibbleChar((hi & 15n)) + acr_tls__ipv6NibbleChar((lo >> 4n)) + acr_tls__ipv6NibbleChar((lo & 15n)));
    const acc2 = ((i === 0n) ? cons(grp, acc) : cons(grp, cons(":", acc)));
    return acr_tls__formatIpv6Hex(raw, al_wrap((i + 2n)), acc2);
  }
}

/** Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {bigint} val @param {bigint} digits @returns {([bigint, bigint] | null)} */
function acr_tls__parseIpv6Group(s, off, end, val, digits) {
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
      const d = acr_tls__ipv6HexNibble(c);
      if (((d < 0n) || (digits >= 4n))) {
        return null;
      } else {
        return acr_tls__parseIpv6Group(s, al_wrap((off + 1n)), end, (al_wrap((val << 4n)) | d), al_wrap((digits + 1n)));
      }
    }
  }
}

/** Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {readonly bigint[]} acc @returns {(readonly bigint[] | null)} */
function acr_tls__parseIpv6Groups(s, off, end, acc) {
  const g = acr_tls__parseIpv6Group(s, off, end, 0n, 0n);
  if ((g === null)) {
    return null;
  } else {
    const next = tail(g);
    const acc2 = cons(head(g), acc);
    if ((next === end)) {
      return reverse(acc2);
    } else if (((al_at(s, next) === 58n) && (al_wrap((next + 1n)) < end))) {
      return acr_tls__parseIpv6Groups(s, al_wrap((next + 1n)), end, acc2);
    } else {
      return null;
    }
  }
}

/** Prepend count zero 16-bit groups onto acc. */
// local
/** @param {bigint} count @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_tls__prependZeros(count, acc) {
  if ((count <= 0n)) {
    return acc;
  } else {
    return acr_tls__prependZeros(al_wrap((count - 1n)), cons(0n, acc));
  }
}

/** Serialize a list of 16-bit big-endian IPv6 groups into a binary string. */
// local
/** @param {readonly bigint[]} gs @param {readonly string[]} acc @returns {string} */
function acr_tls__encodeIpv6Groups(gs, acc) {
  if ((gs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_tls__encodeIpv6Groups(tail(gs), cons(acr_tls__bytesU16Be(head(gs)), acc));
  }
}

/** Parse an RFC 4291 IPv6 literal (supporting :: compression and optional brackets) to 16 bytes, or nil. */
// local
/** @param {string} s0 @returns {(string | null)} */
function acr_tls__parseIpv6Bytes(s0) {
  const n0 = al_len(s0);
  const s = (
    ((n0 >= 2n) && (al_at(s0, 0n) === 91n) && (al_at(s0, al_wrap((n0 - 1n))) === 93n))
      ? al_sub(s0, 1n, al_wrap((n0 - 1n)))
      : s0
  );
  const n = al_len(s);
  const dpos = stringFind(s, "::", 0n);
  if ((dpos < 0n)) {
    const gs = ((n === 0n) ? null : acr_tls__parseIpv6Groups(s, 0n, n, null));
    if (((gs === null) || (!(al_len(gs) === 8n)))) {
      return null;
    } else {
      return acr_tls__encodeIpv6Groups(gs, null);
    }
  } else if ((stringFind(s, "::", al_wrap((dpos + 2n))) >= 0n)) {
    return null;
  } else {
    const rstart = al_wrap((dpos + 2n));
    const leftOk = al_bool((dpos === 0n));
    const rightOk = al_bool((rstart === n));
    const left = (al_truthy(leftOk) ? null : acr_tls__parseIpv6Groups(s, 0n, dpos, null));
    const right = (al_truthy(rightOk) ? null : acr_tls__parseIpv6Groups(s, rstart, n, null));
    if ((((!al_truthy(leftOk)) && (left === null)) || ((!al_truthy(rightOk)) && (right === null)))) {
      return null;
    } else {
      const missing = al_wrap((8n - al_wrap((al_len(left) + al_len(right)))));
      if ((missing <= 0n)) {
        return null;
      } else {
        return acr_tls__encodeIpv6Groups(append(left, acr_tls__prependZeros(missing, right)), null);
      }
    }
  }
}

/** Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names. */
// local
/** @param {string} s @returns {boolean} */
function acr_tls__hostnameIpLiteral(s) {
  return (
    al_bool((bytesFindByte(s, 0n, 58n) >= 0n)) ||
    (
      al_bool((!(acr_tls__parseIpv4Bytes(s) === null))) ||
      al_bool((!(acr_tls__parseIpv6Bytes(s) === null)))
    )
  );
}

/** Match one RFC 6125 DNS identity (exact or single left-most wildcard), rejecting IP literals and NULs. */
// local
/** @param {string} host @param {string} pattern @returns {boolean} */
function acr_tls__hostnameDnsPatternMatch(host, pattern) {
  if (((al_len(host) === 0n) ||
    (al_len(pattern) === 0n) ||
    (bytesFindByte(host, 0n, 0n) >= 0n) ||
    (bytesFindByte(pattern, 0n, 0n) >= 0n) ||
    al_truthy(acr_tls__hostnameIpLiteral(host)) ||
    al_truthy(acr_tls__hostnameIpLiteral(pattern)))) {
    return null;
  } else if ((!((al_len(pattern) > 2n) && (al_at(pattern, 0n) === 42n) && (al_at(pattern, 1n) === 46n)))) {
    return acr_tls__dnsEqual(host, pattern);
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
                ? acr_tls__dnsEqual(al_sub(host, split, al_len(host)), suffix)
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
/** @param {string} host @param {string} pattern @returns {boolean} */
function acr_tls__hostnameIpPatternMatch(host, pattern) {
  if (((al_len(host) === 0n) ||
    (al_len(pattern) === 0n) ||
    (bytesFindByte(host, 0n, 0n) >= 0n) ||
    (bytesFindByte(pattern, 0n, 0n) >= 0n))) {
    return null;
  } else if ((!(acr_tls__parseIpv6Bytes(host) === null))) {
    const hb = acr_tls__parseIpv6Bytes(host);
    const pb = acr_tls__parseIpv6Bytes(pattern);
    return (al_bool((!(hb === null))) && (al_bool((!(pb === null))) && al_equal(hb, pb)));
  } else if ((!(acr_tls__parseIpv4Bytes(host) === null))) {
    const hb = acr_tls__parseIpv4Bytes(host);
    const pb = acr_tls__parseIpv4Bytes(pattern);
    return (al_bool((!(hb === null))) && (al_bool((!(pb === null))) && al_equal(hb, pb)));
  } else {
    return null;
  }
}

/** Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names. */
// local
/** @param {string} host @param {string} pattern @returns {boolean} */
function acr_tls__hostnamePatternMatch(host, pattern) {
  if (al_truthy(acr_tls__hostnameIpLiteral(host))) {
    return acr_tls__hostnameIpPatternMatch(host, pattern);
  } else {
    return acr_tls__hostnameDnsPatternMatch(host, pattern);
  }
}

/** Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4. */
// local
/** @param {string} host @param {readonly string[]} sanDns @param {readonly string[]} sanIps @param {string} commonName @param {boolean} sanPresent @returns {boolean} */
function acr_tls__x509EndpointMatch(host, sanDns, sanIps, commonName, sanPresent) {
  if (al_truthy(acr_tls__hostnameIpLiteral(host))) {
    return acr_tls__hostnameIpAnyMatch(host, sanIps);
  } else if (al_truthy(sanPresent)) {
    return acr_tls__hostnameDnsAnyMatch(host, sanDns);
  } else {
    return acr_tls__hostnameDnsPatternMatch(host, commonName);
  }
}

/** Match a host against SAN identities, falling back to CN only when SAN is absent. */
/** @param {string} host @param {readonly string[]} sanNames @param {string} commonName @param {boolean} sanPresent @returns {boolean} */
function acr_tls__acrTlsHostnameMatch(host, sanNames, commonName, sanPresent) {
  if (al_truthy(acr_tls__hostnameIpLiteral(host))) {
    return (al_truthy(sanPresent) ? acr_tls__hostnameIpAnyMatch(host, sanNames) : null);
  } else if (al_truthy(sanPresent)) {
    return acr_tls__hostnameDnsAnyMatch(host, sanNames);
  } else {
    return acr_tls__hostnameDnsPatternMatch(host, commonName);
  }
}

/** Match a DNS host against any presented dNSName SAN identity. */
// local
/** @param {string} host @param {readonly string[]} names @returns {boolean} */
function acr_tls__hostnameDnsAnyMatch(host, names) {
  return (
    (!(names === null))
      ? al_or(
        acr_tls__hostnameDnsPatternMatch(host, head(names)),
        () => acr_tls__hostnameDnsAnyMatch(host, tail(names))
      )
      : null
  );
}

/** Match an IP literal against any presented iPAddress SAN identity. */
// local
/** @param {string} host @param {readonly string[]} names @returns {boolean} */
function acr_tls__hostnameIpAnyMatch(host, names) {
  return (
    (!(names === null))
      ? al_or(
        acr_tls__hostnameIpPatternMatch(host, head(names)),
        () => acr_tls__hostnameIpAnyMatch(host, tail(names))
      )
      : null
  );
}

/** Decode one Base64 character, returning -1 for whitespace and -2 for invalid input. */
// local
/** @param {bigint} c @returns {bigint} */
function acr_tls__base64Value(c) {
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
/** @param {string} s @param {bigint} i @param {bigint} bits @param {bigint} nbits @param {boolean} padded @param {readonly string[]} acc @returns {(string | null)} */
function acr_tls__base64DecodeLoop(s, i, bits, nbits, padded, acc) {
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
      return acr_tls__base64PaddingOnly(s, al_wrap((i + 1n)), bits, nbits, acc);
    } else {
      const v = acr_tls__base64Value(c);
      if ((v === -1n)) {
        return acr_tls__base64DecodeLoop(s, al_wrap((i + 1n)), bits, nbits, padded, acc);
      } else if (((v < 0n) || al_truthy(padded))) {
        return null;
      } else {
        const next = (al_wrap((bits << 6n)) | v);
        const count = al_wrap((nbits + 6n));
        if ((count >= 8n)) {
          return acr_tls__base64DecodeLoop(s, al_wrap((i + 1n)), next, al_wrap((count - 8n)), null, cons(bytesByte(((next >> (al_wrap((count - 8n)) & 63n)) & 255n)), acc));
        } else {
          return acr_tls__base64DecodeLoop(s, al_wrap((i + 1n)), next, count, null, acc);
        }
      }
    }
  }
}

/** Accept only padding and whitespace after the first Base64 equals sign. */
// local
/** @param {string} s @param {bigint} i @param {bigint} bits @param {bigint} nbits @param {readonly string[]} acc @returns {(string | null)} */
function acr_tls__base64PaddingOnly(s, i, bits, nbits, acc) {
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
    if (((c === 61n) || (acr_tls__base64Value(c) === -1n))) {
      return acr_tls__base64PaddingOnly(s, al_wrap((i + 1n)), bits, nbits, acc);
    } else {
      return null;
    }
  }
}

/** Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body. */
/** @param {string} pem @returns {readonly string[]} */
function acr_tls__acrTlsParsePem(pem) {
  return acr_tls__pemCertLoop(pem, 0n, null);
}

/** Scan a PEM bundle without accepting unterminated or mislabeled blocks. */
// local
/** @param {string} pem @param {bigint} off @param {readonly string[]} acc @returns {readonly string[]} */
function acr_tls__pemCertLoop(pem, off, acc) {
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
      const der = acr_tls__base64DecodeLoop(al_sub(pem, body, end), 0n, 0n, 0n, null, null);
      return acr_tls__pemCertLoop(pem, al_wrap((end + al_len(finish))), ((der === null) ? acc : cons(der, acc)));
    }
  }
}

/** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
/** @caps (!fs-ro !try) @returns {string} */
function acr_tls__acrTlsLoadSystemCa() {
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
/** @caps !fs-ro @returns {string} */
function acr_tls__randomUuid() {
  const u = readFile("/proc/sys/kernel/random/uuid");
  if ((al_len(u) === 37n)) {
    return u;
  } else {
    throw new Error("Could not read kernel random UUID");
  }
}

/** Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits. */
// local
/** @caps !fs-ro @returns {string} */
function acr_tls__random32() {
  return sha256((acr_tls__randomUuid() + acr_tls__randomUuid() + acr_tls__randomUuid()));
}

/** XOR equal-length byte strings from end to front to produce a forward byte list. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls__bytesXorLoop(a, b, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_tls__bytesXorLoop(a, b, al_wrap((i - 1n)), cons(bytesByte((al_at(a, i) ^ al_at(b, i))), acc));
  }
}

/** XOR equal-length byte strings for the per-record nonce. */
// local
/** @param {string} a @param {string} b @returns {string} */
function acr_tls__bytesXor(a, b) {
  return acr_tls__bytesXorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
}

/** Encode 16-bit big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_tls__bytesU16Be(v) {
  return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Encode 24-bit big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_tls__bytesU24Be(v) {
  return (bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Serialize an unsigned 32-bit word without shifting BigInts. */
// local
/** @param {bigint} v @returns {string} */
function acr_tls__bytesU32Be(v) {
  return (bytesByte((v >> 24n)) + bytesByte((v >> 16n)) + bytesByte((v >> 8n)) + bytesByte(v));
}

/** Represent an unsigned 64-bit word as two independent fixnum lanes. */
class AcrTls__Word64 {
  constructor(hi, lo) {
    this.hi = hi;
    this.lo = lo;
    Object.freeze(this);
  }
}

/** Serialize the two lanes most-significant first, including values beyond the fixnum range. */
// local
/** @param {AcrTls__Word64} v @returns {string} */
function acr_tls__word64Be(v) {
  return (acr_tls__bytesU32Be(acr_tls__word64Hi(v)) + acr_tls__bytesU32Be(acr_tls__word64Lo(v)));
}

/** Read 16-bit big-endian from string. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls__u16BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
}

/** Read 24-bit big-endian from string. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls__u24BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
}

/**
 * Ed25519 scalar reduction uses exact local arithmetic and crosses function boundaries as bytes.
 * Each macro evaluates its input once; field arithmetic itself uses bounded fixnums.
 */
// macro
function acr_tls__exactToBytes32(value) {
  return [sym("let*"), [[sym("number#"), value], [sym("radix#"), 18446744073709551616n], [sym("hi#"), [sym("/"), sym("number#"), sym("radix#")]], [sym("hi2#"), [sym("/"), sym("hi#"), sym("radix#")]]], [sym("cat"), [sym("bytes-u64"), [sym("mod"), sym("number#"), sym("radix#")]], [sym("bytes-u64"), [sym("mod"), sym("hi#"), sym("radix#")]], [sym("bytes-u64"), [sym("mod"), sym("hi2#"), sym("radix#")]], [sym("bytes-u64"), [sym("/"), sym("hi2#"), sym("radix#")]]]];
}

/** Load four exact little-endian words, without introducing a fixnum guard on the result. */
// macro
function acr_tls__bytes32ToExact(value) {
  return [sym("let"), [[sym("input#"), value], [sym("radix#"), 18446744073709551616n]], [sym("+"), [sym("bytes-u64-at"), sym("input#"), 0n], [sym("*"), sym("radix#"), [sym("+"), [sym("bytes-u64-at"), sym("input#"), 8n], [sym("*"), sym("radix#"), [sym("+"), [sym("bytes-u64-at"), sym("input#"), 16n], [sym("*"), sym("radix#"), [sym("bytes-u64-at"), sym("input#"), 24n]]]]]]]];
}

/** Mask a fixnum to the low 32 bits. */
// local
/** @param {bigint} x @returns {bigint} */
function acr_tls__u32(x) {
  return (x & 4294967295n);
}

/** Add words modulo 2^32 while staying in the fixnum range. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_tls__u32Plus(a, b) {
  return acr_tls__u32(al_wrap((a + b)));
}

/** Rotate the 32-bit ChaCha word within the fixnum range. */
// local
/** @param {bigint} v @param {bigint} n @returns {bigint} */
function acr_tls__u32Rotl(v, n) {
  return acr_tls__u32((al_wrap((v << (n & 63n))) | (v >> (al_wrap((32n - n)) & 63n))));
}

/** Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD. */
// local
/** @param {bigint} n @returns {string} */
function acr_tls__zeroBytes(n) {
  if ((n <= 8n)) {
    return al_sub(bytesU64(0n), 0n, n);
  } else {
    return (bytesU64(0n) + acr_tls__zeroBytes(al_wrap((n - 8n))));
  }
}

/** Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p. */
/** @typedef {bigint[]} AcrTls__Field */

/** Carry base-2^17 digits toward the high limb, wrapping the final carry at coefficient 19. */
// local
/** @param {bigint[]} v @param {bigint} i @param {bigint} c @unique v: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_tls__fpCarry(v, i, c) {
  if ((i === 15n)) {
    return mapPut(v, 0n, al_wrap((al_vec_ref(v, 0n) + al_wrap((c * 19n)))));
  } else {
    const x = al_wrap((al_vec_ref(v, i) + c));
    const v_2 = mapPut(v, i, (x & 131071n)); // !unique
    return acr_tls__fpCarry(v_2, al_wrap((i + 1n)), (x >> 17n));
  }
}

/** Normalize a convolution without any secret-dependent carry termination. */
// local
/** @param {bigint[]} v @unique v: !i64-vec @returns {bigint[]} */
function acr_tls__fpNormalize(v) {
  const v_2 = acr_tls__fpCarry(v, 0n, 0n); // !unique
  const v_3 = acr_tls__fpCarry(v_2, 0n, 0n); // !unique
  return acr_tls__fpCarry(v_3, 0n, 0n);
}

/** Add or subtract limbs, keeping the intermediate within the fixed carry-pass bounds. */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @param {bigint} sign @param {bigint[]} v @param {bigint} i @unique v: !i64-vec @returns {AcrTls__Field} */
function acr_tls__fpAddsub(a, b, sign, v, i) {
  if ((i === 15n)) {
    return acr_tls__fpNormalize(v);
  } else {
    const x = al_wrap((al_vec_ref(a, i) + al_wrap((sign * al_vec_ref(b, i)))));
    const v_2 = mapPut(v, i, x); // !unique
    return acr_tls__fpAddsub(a, b, sign, v_2, al_wrap((i + 1n)));
  }
}

/** Add two field elements modulo p. */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @returns {AcrTls__Field} */
function acr_tls__fpAdd(a, b) {
  return acr_tls__fpAddsub(a, b, 1n, new Array(al_idx(15n)).fill(0n), 0n);
}

/** Subtract two field elements modulo p. */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @returns {AcrTls__Field} */
function acr_tls__fpSub(a, b) {
  return acr_tls__fpAddsub(a, b, -1n, new Array(al_idx(15n)).fill(0n), 0n);
}

/**
 * Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
 * Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
 */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @returns {AcrTls__Field} */
function acr_tls__fpMul(a, b) {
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
  const v = [...[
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
  return acr_tls__fpNormalize(v);
}

/** Multiply by the public Montgomery coefficient without a full convolution. */
// local
/** @param {AcrTls__Field} a @param {bigint} k @param {bigint[]} v @param {bigint} i @unique v: !i64-vec @returns {AcrTls__Field} */
function acr_tls__fpScaleLoop(a, k, v, i) {
  if ((i === 15n)) {
    return acr_tls__fpNormalize(v);
  } else {
    const v_2 = mapPut(v, i, al_wrap((k * al_vec_ref(a, i)))); // !unique
    return acr_tls__fpScaleLoop(a, k, v_2, al_wrap((i + 1n)));
  }
}

/** Build the public field constants smaller than one limb. */
// local
/** @param {bigint} x @returns {AcrTls__Field} */
function acr_tls__fpSmall(x) {
  return mapPut(new Array(al_idx(15n)).fill(0n), 0n, x);
}

/** Load successive 17-bit little-endian digits, ignoring bit 255. */
// local
/** @param {string} s @param {bigint} i @param {bigint[]} v @unique v: !i64-vec @returns {AcrTls__Field} */
function acr_tls__fpLoad(s, i, v) {
  if ((i === 15n)) {
    return v;
  } else {
    const bit = al_wrap((i * 17n));
    const off = (bit >> 3n);
    const x = (al_at(s, off) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 8n)) | al_wrap((al_at(s, al_wrap((off + 2n))) << 16n))));
    const v_2 = mapPut(v, i, ((x >> ((bit & 7n) & 63n)) & 131071n)); // !unique
    return acr_tls__fpLoad(s, al_wrap((i + 1n)), v_2);
  }
}

/** Evaluate whether every limb above limb zero is all ones, without early exits. */
// local
/** @param {AcrTls__Field} v @param {bigint} i @param {bigint} d @returns {bigint} */
function acr_tls__fpHighDifference(v, i, d) {
  if ((i === 15n)) {
    return d;
  } else {
    return acr_tls__fpHighDifference(v, al_wrap((i + 1n)), (d | (al_vec_ref(v, i) ^ 131071n)));
  }
}

/** Serialize the field value one byte at a time; the subtraction mask selects v or v-p. */
// local
/** @param {AcrTls__Field} v @param {bigint} low @param {bigint} highMask @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls__fpStore(v, low, highMask, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    const bit = al_wrap((i * 8n));
    const j = al_wrap(al_div(bit, 17n));
    const shift = al_mod(bit, 17n);
    const a = ((j === 0n) ? low : (highMask & al_vec_ref(v, j)));
    const b = ((j === 14n) ? 0n : (highMask & al_vec_ref(v, al_wrap((j + 1n)))));
    const x = (a | al_wrap((b << 17n)));
    return acr_tls__fpStore(v, low, highMask, al_wrap((i - 1n)), cons(bytesByte((x >> (shift & 63n))), acc));
  }
}

/** Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17. */
// local
/** @param {AcrTls__Field} v @returns {string} */
function acr_tls__fpToBytes(v) {
  const lo = al_vec_ref(v, 0n);
  const subMask = ((al_wrap((acr_tls__fpHighDifference(v, 1n, 0n) - 1n)) >> 17n) & al_wrap((-(al_wrap((lo + 19n)) >> 17n))));
  const low = al_wrap((lo - (subMask & 131053n)));
  return acr_tls__fpStore(v, low, (subMask ^ -1n), 31n, null);
}

/** Public curve-point validation compares canonical field encodings. */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @returns {boolean} */
function acr_tls__fpEq(a, b) {
  return al_equal(acr_tls__fpToBytes(a), acr_tls__fpToBytes(b));
}

/** Select complete field coordinates with a mask, not a branch on an X25519 scalar bit. */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @param {bigint} mask @param {bigint[]} v @param {bigint} i @unique v: !i64-vec @returns {AcrTls__Field} */
function acr_tls__fpSelectLoop(a, b, mask, v, i) {
  if ((i === 15n)) {
    return v;
  } else {
    const x = al_vec_ref(a, i);
    const y = al_vec_ref(b, i);
    const v_2 = mapPut(v, i, (x ^ (mask & (x ^ y)))); // !unique
    return acr_tls__fpSelectLoop(a, b, mask, v_2, al_wrap((i + 1n)));
  }
}

/** Keep the first coordinate for bit zero or the second for bit one. */
// local
/** @param {AcrTls__Field} a @param {AcrTls__Field} b @param {bigint} bit @returns {AcrTls__Field} */
function acr_tls__fpSelect(a, b, bit) {
  return acr_tls__fpSelectLoop(a, b, al_wrap((-bit)), new Array(al_idx(15n)).fill(0n), 0n);
}

/**
 * Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
 * The access pattern is fixed and the coefficient bound matches fp-mul.
 */
// local
/** @param {AcrTls__Field} a @returns {AcrTls__Field} */
function acr_tls__fpSquare(a) {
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
  const v = [...[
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
  return acr_tls__fpNormalize(v);
}

/** Repeated squares over a fixed field exponent or addition-chain segment. */
// local
/** @param {AcrTls__Field} a @param {bigint} count @returns {AcrTls__Field} */
function acr_tls__fpSquares(a, count) {
  if ((count === 0n)) {
    return a;
  } else {
    return acr_tls__fpSquares(acr_tls__fpSquare(a), al_wrap((count - 1n)));
  }
}

/** Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root. */
// local
/** @param {AcrTls__Field} z @returns {[AcrTls__Field, AcrTls__Field]} */
function acr_tls__fpChain250(z) {
  const z2 = acr_tls__fpSquare(z);
  const z8 = acr_tls__fpSquares(z2, 2n);
  const z9 = acr_tls__fpMul(z, z8);
  const z11 = acr_tls__fpMul(z2, z9);
  const p5 = acr_tls__fpMul(acr_tls__fpSquare(z11), z9);
  const p10 = acr_tls__fpMul(acr_tls__fpSquares(p5, 5n), p5);
  const p20 = acr_tls__fpMul(acr_tls__fpSquares(p10, 10n), p10);
  const p40 = acr_tls__fpMul(acr_tls__fpSquares(p20, 20n), p20);
  const p50 = acr_tls__fpMul(acr_tls__fpSquares(p40, 10n), p10);
  const p100 = acr_tls__fpMul(acr_tls__fpSquares(p50, 50n), p50);
  const p200 = acr_tls__fpMul(acr_tls__fpSquares(p100, 100n), p100);
  const p250 = acr_tls__fpMul(acr_tls__fpSquares(p200, 50n), p50);
  return cons(p250, z11);
}

/** Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder. */
// local
/** @param {AcrTls__Field} z @returns {AcrTls__Field} */
function acr_tls__fpInv(z) {
  const chain = acr_tls__fpChain250(z);
  return acr_tls__fpMul(acr_tls__fpSquares(head(chain), 5n), tail(chain));
}

/** Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls__scalarBit(s, i) {
  return ((al_at(s, (i >> 3n)) >> ((i & 7n) & 63n)) & 1n);
}

/** Clear the low three bits and top bit, then set bit 254 (RFC 7748). */
// local
/** @param {string} k @returns {string} */
function acr_tls__x25519ClampScalar(k) {
  return (bytesByte((al_at(k, 0n) & 248n)) + al_sub(k, 1n, 31n) + bytesByte(((al_at(k, 31n) & 127n) | 64n)));
}

/**
 * Advance the RFC 7748 Montgomery ladder in projective coordinates.
 * The ladder uses fixed-width field operations and masked swaps on every scalar bit.
 */
// local
/** @param {string} scalar @param {AcrTls__Field} u @param {bigint} i @param {AcrTls__Field} x2 @param {AcrTls__Field} z2 @param {AcrTls__Field} x3 @param {AcrTls__Field} z3 @param {bigint} swap @returns {string} */
function acr_tls__x25519Ladder(scalar, u, i, x2, z2, x3, z3, swap) {
  if ((i < 0n)) {
    const x = acr_tls__fpSelect(x2, x3, swap);
    const z = acr_tls__fpSelect(z2, z3, swap);
    return acr_tls__fpToBytes(acr_tls__fpMul(x, acr_tls__fpInv(z)));
  } else {
    const bit = acr_tls__scalarBit(scalar, i);
    const s = (swap ^ bit);
    const nx2 = acr_tls__fpSelect(x2, x3, s);
    const nz2 = acr_tls__fpSelect(z2, z3, s);
    const nx3 = acr_tls__fpSelect(x3, x2, s);
    const nz3 = acr_tls__fpSelect(z3, z2, s);
    const a = acr_tls__fpAdd(nx2, nz2);
    const aa = acr_tls__fpSquare(a);
    const b = acr_tls__fpSub(nx2, nz2);
    const bb = acr_tls__fpSquare(b);
    const e = acr_tls__fpSub(aa, bb);
    const c = acr_tls__fpAdd(nx3, nz3);
    const d = acr_tls__fpSub(nx3, nz3);
    const da = acr_tls__fpMul(d, a);
    const cb = acr_tls__fpMul(c, b);
    const sum_2 = acr_tls__fpAdd(da, cb);
    const diff = acr_tls__fpSub(da, cb);
    return acr_tls__x25519Ladder(scalar, u, al_wrap((i - 1n)), acr_tls__fpMul(aa, bb), acr_tls__fpMul(e, acr_tls__fpAdd(aa, acr_tls__fpScaleLoop(e, 121665n, new Array(al_idx(15n)).fill(0n), 0n))), acr_tls__fpSquare(sum_2), acr_tls__fpMul(u, acr_tls__fpSquare(diff)), bit);
  }
}

/** Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys. */
/** @param {string} k @param {string} u @returns {string} */
function acr_tls__x25519Scalarmult(k, u) {
  if (((!(al_len(k) === 32n)) || (!(al_len(u) === 32n)))) {
    throw new Error("X25519 requires 32-byte inputs");
  } else {
    const coord = acr_tls__fpLoad(u, 0n, new Array(al_idx(15n)).fill(0n));
    return acr_tls__x25519Ladder(acr_tls__x25519ClampScalar(k), coord, 254n, acr_tls__fpSmall(1n), acr_tls__fpSmall(0n), coord, acr_tls__fpSmall(1n), 0n);
  }
}

/** X25519 base-point multiplication (u = 9). */
/** @param {string} k @returns {string} */
function acr_tls__x25519Base(k) {
  const base9 = (bytesByte(9n) + acr_tls__zeroBytes(31n));
  return acr_tls__x25519Scalarmult(k, base9);
}

/** Update one ChaCha20 quarter-round in a uniquely owned, packed state. */
// local
/** @param {bigint[]} s @param {bigint} a @param {bigint} b @param {bigint} c @param {bigint} d @unique s: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_tls__qrState(s, a, b, c, d) {
  const x = al_vec_ref(s, a);
  const y = al_vec_ref(s, b);
  const z = al_vec_ref(s, c);
  const w = al_vec_ref(s, d);
  const x_2 = acr_tls__u32Plus(x, y);
  const w_2 = acr_tls__u32Rotl((w ^ x_2), 16n);
  const z_2 = acr_tls__u32Plus(z, w_2);
  const y_2 = acr_tls__u32Rotl((y ^ z_2), 12n);
  const x_3 = acr_tls__u32Plus(x_2, y_2);
  const w_3 = acr_tls__u32Rotl((w_2 ^ x_3), 8n);
  const z_3 = acr_tls__u32Plus(z_2, w_3);
  const y_3 = acr_tls__u32Rotl((y_2 ^ z_3), 7n);
  return i64VecSet(i64VecSet(i64VecSet(i64VecSet(s, a, x_3), b, y_3), c, z_3), d, w_3);
}

/** Pack constants, key, counter and nonce into the RFC 8439 layout. */
// local
/** @param {string} key @param {bigint} counter @param {string} nonce @unique -> !i64-vec @returns {bigint[]} */
function acr_tls__chacha20InitState(key, counter, nonce) {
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
/** @param {bigint} r @param {bigint[]} s @unique s: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_tls__chacha20Rounds(r, s) {
  if ((r === 10n)) {
    return s;
  } else {
    const s_2 = acr_tls__qrState(s, 0n, 4n, 8n, 12n); // !unique
    const s_3 = acr_tls__qrState(s_2, 1n, 5n, 9n, 13n); // !unique
    const s_4 = acr_tls__qrState(s_3, 2n, 6n, 10n, 14n); // !unique
    const s_5 = acr_tls__qrState(s_4, 3n, 7n, 11n, 15n); // !unique
    const s_6 = acr_tls__qrState(s_5, 0n, 5n, 10n, 15n); // !unique
    const s_7 = acr_tls__qrState(s_6, 1n, 6n, 11n, 12n); // !unique
    const s_8 = acr_tls__qrState(s_7, 2n, 7n, 8n, 13n); // !unique
    const s_9 = acr_tls__qrState(s_8, 3n, 4n, 9n, 14n); // !unique
    return acr_tls__chacha20Rounds(al_wrap((r + 1n)), s_9);
  }
}

/** Add the initial state back into the mixed state and serialize little-endian. */
// local
/** @param {bigint[]} init @param {bigint[]} mixed @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_tls__chacha20Serialize(init, mixed, i, acc) {
  if ((i === 16n)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_tls__chacha20Serialize(init, mixed, al_wrap((i + 1n)), cons(bytesU32(acr_tls__u32Plus(al_vec_ref(init, i), al_vec_ref(mixed, i))), acc));
  }
}

/** Produce a block after the caller has checked key, nonce and counter bounds. */
// local
/** @param {string} key @param {bigint} counter @param {string} nonce @returns {string} */
function acr_tls__chacha20BlockCore(key, counter, nonce) {
  return acr_tls__chacha20Serialize(acr_tls__chacha20InitState(key, counter, nonce), acr_tls__chacha20Rounds(0n, acr_tls__chacha20InitState(key, counter, nonce)), 0n, null);
}

/** Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter. */
// local
/** @param {string} key @param {bigint} ctr @param {string} nonce @param {bigint} n @returns {boolean} */
function acr_tls__chacha20InputsOk(key, ctr, nonce, n) {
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
/** @param {string} key @param {bigint} counter @param {string} nonce @returns {string} */
function acr_tls__chacha20Block(key, counter, nonce) {
  if (al_truthy(acr_tls__chacha20InputsOk(key, counter, nonce, 64n))) {
    return acr_tls__chacha20BlockCore(key, counter, nonce);
  } else {
    throw new Error("Invalid ChaCha20 key, nonce or counter");
  }
}

/** XOR four stream bytes at a time, using byte-sized work only for the final short word. */
// local
/** @param {string} data @param {string} block @param {bigint} off @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {readonly string[]} */
function acr_tls__chacha20XorBlock(data, block, off, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else if ((al_wrap((i + 4n)) <= n)) {
    return acr_tls__chacha20XorBlock(data, block, al_wrap((off + 4n)), al_wrap((i + 4n)), n, cons(bytesU32((bytesU32At(data, off) ^ bytesU32At(block, i))), acc));
  } else {
    return acr_tls__chacha20XorBlock(data, block, al_wrap((off + 1n)), al_wrap((i + 1n)), n, cons(bytesByte((al_at(data, off) ^ al_at(block, i))), acc));
  }
}

/** Encrypt/decrypt without slicing or copying each input block. */
// local
/** @param {string} key @param {bigint} ctr @param {string} nonce @param {string} data @param {bigint} off @param {readonly string[]} acc @returns {string} */
function acr_tls__chacha20Stream(key, ctr, nonce, data, off, acc) {
  const rem = al_wrap((al_len(data) - off));
  if ((rem <= 0n)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_tls__chacha20Stream(key, al_wrap((ctr + 1n)), nonce, data, al_wrap((off + 64n)), acr_tls__chacha20XorBlock(data, acr_tls__chacha20BlockCore(key, ctr, nonce), off, 0n, ((rem < 64n) ? rem : 64n), acc));
  }
}

/** Encrypt/decrypt a stream without ever reusing block counter zero on overflow. */
/** @param {string} key @param {bigint} counter @param {string} nonce @param {string} plaintext @returns {string} */
function acr_tls__chacha20Encrypt(key, counter, nonce, plaintext) {
  if (al_truthy(acr_tls__chacha20InputsOk(key, counter, nonce, al_len(plaintext)))) {
    return acr_tls__chacha20Stream(key, counter, nonce, plaintext, 0n, null);
  } else {
    throw new Error("Invalid ChaCha20 key, nonce or counter range");
  }
}

/** Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s. */
// local
/** @param {string} key @param {bigint} h0 @param {bigint} h1 @param {bigint} h2 @param {bigint} h3 @param {bigint} h4 @returns {string} */
function acr_tls__poly1305Finish(key, h0, h1, h2, h3, h4) {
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
  const f0 = al_wrap((acr_tls__u32((h0_4 | al_wrap((h1_4 << 26n)))) + bytesU32At(key, 16n)));
  const f1 = al_wrap((al_wrap((acr_tls__u32(((h1_4 >> 6n) | al_wrap((h2_4 << 20n)))) + bytesU32At(key, 20n))) + (f0 >> 32n)));
  const f2 = al_wrap((al_wrap((acr_tls__u32(((h2_4 >> 12n) | al_wrap((h3_4 << 14n)))) + bytesU32At(key, 24n))) + (f1 >> 32n)));
  const f3 = al_wrap((al_wrap((acr_tls__u32(((h3_4 >> 18n) | al_wrap((h4_4 << 8n)))) + bytesU32At(key, 28n))) + (f2 >> 32n)));
  return (bytesU32(f0) + bytesU32(f1) + bytesU32(f2) + bytesU32(f3));
}

/** Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. */
// local
/** @param {string} key @param {string} msg @param {bigint} i @param {bigint} r0 @param {bigint} r1 @param {bigint} r2 @param {bigint} r3 @param {bigint} r4 @param {bigint} h0 @param {bigint} h1 @param {bigint} h2 @param {bigint} h3 @param {bigint} h4 @returns {string} */
function acr_tls__poly1305Loop(key, msg, i, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4) {
  const remaining = al_wrap((al_len(msg) - i));
  if ((remaining <= 0n)) {
    return acr_tls__poly1305Finish(key, h0, h1, h2, h3, h4);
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
    return acr_tls__poly1305Loop(key, msg, al_wrap((i + 16n)), r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26n))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask));
  }
}

/** Clamp r as five limbs and authenticate msg with a 32-byte one-time key. */
/** @param {string} key @param {string} msg @returns {string} */
function acr_tls__poly1305Mac(key, msg) {
  if ((!(al_len(key) === 32n))) {
    throw new Error("Poly1305 requires a 32-byte key");
  } else {
    return acr_tls__poly1305Loop(key, msg, 0n, (bytesU32At(key, 0n) & 67108863n), ((bytesU32At(key, 3n) >> 2n) & 67108611n), ((bytesU32At(key, 6n) >> 4n) & 67092735n), ((bytesU32At(key, 9n) >> 6n) & 66076671n), ((bytesU32At(key, 12n) >> 8n) & 1048575n), 0n, 0n, 0n, 0n, 0n);
  }
}

/** Pad to 16-byte boundary. */
// local
/** @param {string} data @returns {string} */
function acr_tls__aeadPad16(data) {
  const rem = al_mod(al_len(data), 16n);
  if ((rem === 0n)) {
    return "";
  } else {
    return acr_tls__zeroBytes(al_wrap((16n - al_int(rem))));
  }
}

/** Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct). */
// local
/** @param {string} aad @param {string} ct @returns {string} */
function acr_tls__aeadConstruct(aad, ct) {
  return (aad + acr_tls__aeadPad16(aad) + ct + acr_tls__aeadPad16(ct) + bytesU64(al_len(aad)) + bytesU64(al_len(ct)));
}

/** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__aeadEncrypt(key, nonce, aad, plaintext) {
  const polyKey = al_sub((acr_tls__chacha20Block(key, 0n, nonce)), 0n, 32n);
  const ct = acr_tls__chacha20Encrypt(key, 1n, nonce, plaintext);
  const __th_1 = ct;
  const __th_2 = acr_tls__aeadConstruct(aad, __th_1);
  const __th_3 = acr_tls__poly1305Mac(polyKey, __th_2);
  return (ct + __th_3);
}

/** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ciphertextTag @returns {(string | null)} */
function acr_tls__aeadDecrypt(key, nonce, aad, ciphertextTag) {
  const total = al_len(ciphertextTag);
  if (((total < 16n) ||
    (!(al_truthy(acr_tls__chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
    return null;
  } else {
    const ctLen = al_wrap((total - 16n));
    const ct = al_sub(ciphertextTag, 0n, ctLen);
    const tag = al_sub(ciphertextTag, ctLen, total);
    const polyKey = al_sub((acr_tls__chacha20Block(key, 0n, nonce)), 0n, 32n);
    const macData = acr_tls__aeadConstruct(aad, ct);
    const expected = acr_tls__poly1305Mac(polyKey, macData);
    if (al_truthy(acr_tls__bytesCtEq(tag, expected))) {
      return acr_tls__chacha20Encrypt(key, 1n, nonce, ct);
    } else {
      return null;
    }
  }
}

/** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
/** @param {string} salt @param {string} ikm @returns {string} */
function acr_tls__hkdfExtract(salt, ikm) {
  return hmacSha256(salt, ikm);
}

/** Derive HKDF blocks with a one-byte counter that terminates before it can wrap. */
// local
/** @param {string} prk @param {string} info @param {bigint} n @param {bigint} i @param {string} prev @param {string} acc @returns {string} */
function acr_tls__hkdfExpandLoop(prk, info, n, i, prev, acc) {
  if ((al_len(acc) >= n)) {
    return al_sub(acc, 0n, n);
  } else {
    const block = hmacSha256(prk, (prev + info + bytesByte(i)));
    return acr_tls__hkdfExpandLoop(prk, info, n, al_wrap((i + 1n)), block, (acc + block));
  }
}

/** Expand up to 255 SHA-256 blocks as required by RFC 5869. */
/** @param {string} prk @param {string} info @param {bigint} length @returns {string} */
function acr_tls__hkdfExpand(prk, info, length) {
  if (((length < 0n) || (length > 8160n))) {
    throw new Error("Invalid HKDF output length");
  } else {
    return acr_tls__hkdfExpandLoop(prk, info, length, 1n, "", "");
  }
}

/** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding. */
/** @param {string} secret @param {string} label @param {string} context @param {bigint} length @returns {string} */
function acr_tls__hkdfExpandLabel(secret, label, context, length) {
  const tlsLabel = ("tls13 " + label);
  if ((al_equal(label, "") ||
    (al_len(tlsLabel) > 255n) ||
    (al_len(context) > 255n) ||
    (length < 0n) ||
    (length > 8160n))) {
    throw new Error("Invalid TLS HKDF label or length");
  } else {
    return acr_tls__hkdfExpand(secret, (acr_tls__bytesU16Be(length) + bytesByte(al_len(tlsLabel)) + tlsLabel + bytesByte(al_len(context)) + context), length);
  }
}

/** Derive-Secret for TLS 1.3 key schedule. */
/** @param {string} secret @param {string} label @param {string} messages @returns {string} */
function acr_tls__deriveSecret(secret, label, messages) {
  return acr_tls__hkdfExpandLabel(secret, label, sha256(messages), 32n);
}

/** 32 zero bytes for HKDF inputs. */
// local
/** @returns {string} */
function acr_tls__zeroKey() {
  return acr_tls__zeroBytes(32n);
}

/** Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash. */
// local
/** @param {string} sharedSecret @param {string} helloHash @returns {ReadonlyMap<string, string>} */
function acr_tls__tls13DeriveHsSecrets(sharedSecret, helloHash) {
  const earlySecret = acr_tls__hkdfExtract(acr_tls__zeroKey(), acr_tls__zeroKey());
  const derived = acr_tls__deriveSecret(earlySecret, "derived", "");
  const hsSecret = acr_tls__hkdfExtract(derived, sharedSecret);
  const cHs = acr_tls__hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32n);
  const sHs = acr_tls__hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32n);
  const cKey = acr_tls__hkdfExpandLabel(cHs, "key", "", 32n);
  const cIv = acr_tls__hkdfExpandLabel(cHs, "iv", "", 12n);
  const sKey = acr_tls__hkdfExpandLabel(sHs, "key", "", 32n);
  const sIv = acr_tls__hkdfExpandLabel(sHs, "iv", "", 12n);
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
/** @param {string} hsSecret @param {string} fullHash @returns {ReadonlyMap<string, string>} */
function acr_tls__tls13DeriveAppSecrets(hsSecret, fullHash) {
  const derived = acr_tls__deriveSecret(hsSecret, "derived", "");
  const master = acr_tls__hkdfExtract(derived, acr_tls__zeroKey());
  const cAp = acr_tls__hkdfExpandLabel(master, "c ap traffic", fullHash, 32n);
  const sAp = acr_tls__hkdfExpandLabel(master, "s ap traffic", fullHash, 32n);
  const cKey = acr_tls__hkdfExpandLabel(cAp, "key", "", 32n);
  const cIv = acr_tls__hkdfExpandLabel(cAp, "iv", "", 12n);
  const sKey = acr_tls__hkdfExpandLabel(sAp, "key", "", 32n);
  const sIv = acr_tls__hkdfExpandLabel(sAp, "iv", "", 12n);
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
/** @param {string} baseKey @param {string} th @returns {string} */
function acr_tls__tls13FinishedVerify(baseKey, th) {
  const fk = acr_tls__hkdfExpandLabel(baseKey, "finished", "", 32n);
  return hmacSha256(fk, th);
}

/** Add two SHA-512 words, propagating the low-lane carry before truncating. */
// local
/** @param {AcrTls__Word64} a @param {AcrTls__Word64} b @returns {AcrTls__Word64} */
function acr_tls__word64Add(a, b) {
  const lo = al_wrap((acr_tls__word64Lo(a) + acr_tls__word64Lo(b)));
  return acr_tls__makeWord64(
    acr_tls__u32(al_wrap((al_wrap((acr_tls__word64Hi(a) + acr_tls__word64Hi(b))) + (lo >> 32n)))),
    acr_tls__u32(lo)
  );
}

/** Rotate right across the two lanes; SHA-512 never requests a multiple of 32. */
// local
/** @param {AcrTls__Word64} v @param {bigint} n @returns {AcrTls__Word64} */
function acr_tls__word64Rotr(v, n) {
  const lo = acr_tls__word64Lo(v);
  const hi = acr_tls__word64Hi(v);
  const a = ((n < 32n) ? hi : lo);
  const b = ((n < 32n) ? lo : hi);
  const k = (n & 31n);
  return acr_tls__makeWord64(
    acr_tls__u32(((a >> (k & 63n)) | al_wrap((b << (al_wrap((32n - k)) & 63n))))),
    acr_tls__u32(((b >> (k & 63n)) | al_wrap((a << (al_wrap((32n - k)) & 63n)))))
  );
}

/** Shift by the public schedule count, which is always strictly between zero and 32. */
// local
/** @param {AcrTls__Word64} v @param {bigint} n @returns {AcrTls__Word64} */
function acr_tls__word64Shr(v, n) {
  return acr_tls__makeWord64(
    (acr_tls__word64Hi(v) >> (n & 63n)),
    acr_tls__u32(((acr_tls__word64Lo(v) >> (n & 63n)) | al_wrap((acr_tls__word64Hi(v) << (al_wrap((32n - n)) & 63n)))))
  );
}

/** XOR the three outputs of a SHA-512 sigma function without extra intermediate words. */
// local
/** @param {AcrTls__Word64} a @param {AcrTls__Word64} b @param {AcrTls__Word64} c @returns {AcrTls__Word64} */
function acr_tls__word64Xor3(a, b, c) {
  return acr_tls__makeWord64(
    ((acr_tls__word64Hi(a) ^ acr_tls__word64Hi(b)) ^ acr_tls__word64Hi(c)),
    ((acr_tls__word64Lo(a) ^ acr_tls__word64Lo(b)) ^ acr_tls__word64Lo(c))
  );
}

/** Select y or z bitwise with x as the per-lane mask. */
// local
/** @param {bigint} x @param {bigint} y @param {bigint} z @returns {bigint} */
function acr_tls__choose32(x, y, z) {
  return (z ^ (x & (y ^ z)));
}

/** Apply SHA-512's choose operation independently to the two lanes. */
// local
/** @param {AcrTls__Word64} x @param {AcrTls__Word64} y @param {AcrTls__Word64} z @returns {AcrTls__Word64} */
function acr_tls__sha512Ch(x, y, z) {
  return acr_tls__makeWord64(
    acr_tls__choose32(acr_tls__word64Hi(x), acr_tls__word64Hi(y), acr_tls__word64Hi(z)),
    acr_tls__choose32(acr_tls__word64Lo(x), acr_tls__word64Lo(y), acr_tls__word64Lo(z))
  );
}

/** Take the majority of three bits in parallel across a lane. */
// local
/** @param {bigint} x @param {bigint} y @param {bigint} z @returns {bigint} */
function acr_tls__majority32(x, y, z) {
  return ((x & y) | ((x | y) & z));
}

/** Apply SHA-512's majority operation independently to the two lanes. */
// local
/** @param {AcrTls__Word64} x @param {AcrTls__Word64} y @param {AcrTls__Word64} z @returns {AcrTls__Word64} */
function acr_tls__sha512Maj(x, y, z) {
  return acr_tls__makeWord64(
    acr_tls__majority32(acr_tls__word64Hi(x), acr_tls__word64Hi(y), acr_tls__word64Hi(z)),
    acr_tls__majority32(acr_tls__word64Lo(x), acr_tls__word64Lo(y), acr_tls__word64Lo(z))
  );
}

/** SHA-512 lowercase sigma0 combines shifts used by the message schedule. */
// local
/** @param {AcrTls__Word64} x @returns {AcrTls__Word64} */
function acr_tls__sha512S0(x) {
  return acr_tls__word64Xor3(acr_tls__word64Rotr(x, 1n), acr_tls__word64Rotr(x, 8n), acr_tls__word64Shr(x, 7n));
}

/** SHA-512 lowercase sigma1 combines shifts used by the message schedule. */
// local
/** @param {AcrTls__Word64} x @returns {AcrTls__Word64} */
function acr_tls__sha512S1(x) {
  return acr_tls__word64Xor3(acr_tls__word64Rotr(x, 19n), acr_tls__word64Rotr(x, 61n), acr_tls__word64Shr(x, 6n));
}

/** SHA-512 uppercase Sigma0 mixes the a lane of the compressor. */
// local
/** @param {AcrTls__Word64} x @returns {AcrTls__Word64} */
function acr_tls__sha512CapS0(x) {
  return acr_tls__word64Xor3(acr_tls__word64Rotr(x, 28n), acr_tls__word64Rotr(x, 34n), acr_tls__word64Rotr(x, 39n));
}

/** SHA-512 uppercase Sigma1 mixes the e lane of the compressor. */
// local
/** @param {AcrTls__Word64} x @returns {AcrTls__Word64} */
function acr_tls__sha512CapS1(x) {
  return acr_tls__word64Xor3(acr_tls__word64Rotr(x, 14n), acr_tls__word64Rotr(x, 18n), acr_tls__word64Rotr(x, 41n));
}

/** Read a 32-bit word in SHA-512's big-endian wire order. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls__u32BeAt(s, i) {
  return (al_wrap((acr_tls__u16BeAt(s, i) << 16n)) | acr_tls__u16BeAt(s, al_wrap((i + 2n))));
}

/** Read a full packed word without needing an unsigned integer type. */
// local
/** @param {string} s @param {bigint} i @returns {AcrTls__Word64} */
function acr_tls__getU64Be(s, i) {
  return acr_tls__makeWord64(acr_tls__u32BeAt(s, i), acr_tls__u32BeAt(s, al_wrap((i + 4n))));
}

/** SHA-512 round constants. */
// local
/** @returns {readonly AcrTls__Word64[]} */
function acr_tls__sha512K() {
  return [
    acr_tls__makeWord64(1116352408n, 3609767458n),
    acr_tls__makeWord64(1899447441n, 602891725n),
    acr_tls__makeWord64(3049323471n, 3964484399n),
    acr_tls__makeWord64(3921009573n, 2173295548n),
    acr_tls__makeWord64(961987163n, 4081628472n),
    acr_tls__makeWord64(1508970993n, 3053834265n),
    acr_tls__makeWord64(2453635748n, 2937671579n),
    acr_tls__makeWord64(2870763221n, 3664609560n),
    acr_tls__makeWord64(3624381080n, 2734883394n),
    acr_tls__makeWord64(310598401n, 1164996542n),
    acr_tls__makeWord64(607225278n, 1323610764n),
    acr_tls__makeWord64(1426881987n, 3590304994n),
    acr_tls__makeWord64(1925078388n, 4068182383n),
    acr_tls__makeWord64(2162078206n, 991336113n),
    acr_tls__makeWord64(2614888103n, 633803317n),
    acr_tls__makeWord64(3248222580n, 3479774868n),
    acr_tls__makeWord64(3835390401n, 2666613458n),
    acr_tls__makeWord64(4022224774n, 944711139n),
    acr_tls__makeWord64(264347078n, 2341262773n),
    acr_tls__makeWord64(604807628n, 2007800933n),
    acr_tls__makeWord64(770255983n, 1495990901n),
    acr_tls__makeWord64(1249150122n, 1856431235n),
    acr_tls__makeWord64(1555081692n, 3175218132n),
    acr_tls__makeWord64(1996064986n, 2198950837n),
    acr_tls__makeWord64(2554220882n, 3999719339n),
    acr_tls__makeWord64(2821834349n, 766784016n),
    acr_tls__makeWord64(2952996808n, 2566594879n),
    acr_tls__makeWord64(3210313671n, 3203337956n),
    acr_tls__makeWord64(3336571891n, 1034457026n),
    acr_tls__makeWord64(3584528711n, 2466948901n),
    acr_tls__makeWord64(113926993n, 3758326383n),
    acr_tls__makeWord64(338241895n, 168717936n),
    acr_tls__makeWord64(666307205n, 1188179964n),
    acr_tls__makeWord64(773529912n, 1546045734n),
    acr_tls__makeWord64(1294757372n, 1522805485n),
    acr_tls__makeWord64(1396182291n, 2643833823n),
    acr_tls__makeWord64(1695183700n, 2343527390n),
    acr_tls__makeWord64(1986661051n, 1014477480n),
    acr_tls__makeWord64(2177026350n, 1206759142n),
    acr_tls__makeWord64(2456956037n, 344077627n),
    acr_tls__makeWord64(2730485921n, 1290863460n),
    acr_tls__makeWord64(2820302411n, 3158454273n),
    acr_tls__makeWord64(3259730800n, 3505952657n),
    acr_tls__makeWord64(3345764771n, 106217008n),
    acr_tls__makeWord64(3516065817n, 3606008344n),
    acr_tls__makeWord64(3600352804n, 1432725776n),
    acr_tls__makeWord64(4094571909n, 1467031594n),
    acr_tls__makeWord64(275423344n, 851169720n),
    acr_tls__makeWord64(430227734n, 3100823752n),
    acr_tls__makeWord64(506948616n, 1363258195n),
    acr_tls__makeWord64(659060556n, 3750685593n),
    acr_tls__makeWord64(883997877n, 3785050280n),
    acr_tls__makeWord64(958139571n, 3318307427n),
    acr_tls__makeWord64(1322822218n, 3812723403n),
    acr_tls__makeWord64(1537002063n, 2003034995n),
    acr_tls__makeWord64(1747873779n, 3602036899n),
    acr_tls__makeWord64(1955562222n, 1575990012n),
    acr_tls__makeWord64(2024104815n, 1125592928n),
    acr_tls__makeWord64(2227730452n, 2716904306n),
    acr_tls__makeWord64(2361852424n, 442776044n),
    acr_tls__makeWord64(2428436474n, 593698344n),
    acr_tls__makeWord64(2756734187n, 3733110249n),
    acr_tls__makeWord64(3204031479n, 2999351573n),
    acr_tls__makeWord64(3329325298n, 3815920427n),
    acr_tls__makeWord64(3391569614n, 3928383900n),
    acr_tls__makeWord64(3515267271n, 566280711n),
    acr_tls__makeWord64(3940187606n, 3454069534n),
    acr_tls__makeWord64(4118630271n, 4000239992n),
    acr_tls__makeWord64(116418474n, 1914138554n),
    acr_tls__makeWord64(174292421n, 2731055270n),
    acr_tls__makeWord64(289380356n, 3203993006n),
    acr_tls__makeWord64(460393269n, 320620315n),
    acr_tls__makeWord64(685471733n, 587496836n),
    acr_tls__makeWord64(852142971n, 1086792851n),
    acr_tls__makeWord64(1017036298n, 365543100n),
    acr_tls__makeWord64(1126000580n, 2618297676n),
    acr_tls__makeWord64(1288033470n, 3409855158n),
    acr_tls__makeWord64(1501505948n, 4234509866n),
    acr_tls__makeWord64(1607167915n, 987167468n),
    acr_tls__makeWord64(1816402316n, 1246189591n)
  ];
}

/** SHA-512 initial hash values. */
// local
/** @returns {readonly AcrTls__Word64[]} */
function acr_tls__sha512H0() {
  return [
    acr_tls__makeWord64(1779033703n, 4089235720n),
    acr_tls__makeWord64(3144134277n, 2227873595n),
    acr_tls__makeWord64(1013904242n, 4271175723n),
    acr_tls__makeWord64(2773480762n, 1595750129n),
    acr_tls__makeWord64(1359893119n, 2917565137n),
    acr_tls__makeWord64(2600822924n, 725511199n),
    acr_tls__makeWord64(528734635n, 4215389547n),
    acr_tls__makeWord64(1541459225n, 327033209n)
  ];
}

/** Pad message for SHA-512. */
// local
/** @param {string} msg @returns {string} */
function acr_tls__sha512Pad(msg) {
  const ml = al_len(msg);
  const mlBits = (ml * 8n);
  const padded = (msg + bytesByte(128n));
  const pl = al_len(padded);
  const rem = al_mod(pl, 128n);
  const zerosNeeded = ((al_int(rem) > 112n) ? al_wrap((240n - al_int(rem))) : al_wrap((112n - al_int(rem))));
  const padded_2 = (padded + acr_tls__zeroBytes(zerosNeeded));
  const padded_3 = (padded_2 + bytesU64(0n) + acr_tls__bytesU32Be(al_div(mlBits, 4294967296n)) + acr_tls__bytesU32Be(al_mod(mlBits, 4294967296n)));
  return padded_3;
}

/** Fill the 80-word message schedule, with the first 16 words loaded from the block. */
// local
/** @param {string} msg @param {bigint} off @param {bigint} i @param {readonly AcrTls__Word64[]} w @returns {readonly AcrTls__Word64[]} */
function acr_tls__sha512Schedule(msg, off, i, w) {
  if ((i === 80n)) {
    return w;
  } else {
    const x = (
      (i < 16n)
        ? acr_tls__getU64Be(msg, al_wrap((off + al_wrap((i * 8n)))))
        : acr_tls__word64Add(acr_tls__word64Add(acr_tls__sha512S1(al_at(w, al_wrap((i - 2n)))), al_at(w, al_wrap((i - 7n)))), acr_tls__word64Add(acr_tls__sha512S0(al_at(w, al_wrap((i - 15n)))), al_at(w, al_wrap((i - 16n)))))
    );
    return acr_tls__sha512Schedule(msg, off, al_wrap((i + 1n)), mapPut(w, i, x));
  }
}

/** Compress 80 rounds, then add the chaining state modulo 2^64. */
// local
/** @param {readonly AcrTls__Word64[]} k @param {readonly AcrTls__Word64[]} w @param {readonly AcrTls__Word64[]} h @param {bigint} i @param {AcrTls__Word64} a @param {AcrTls__Word64} b @param {AcrTls__Word64} c @param {AcrTls__Word64} d @param {AcrTls__Word64} e @param {AcrTls__Word64} f @param {AcrTls__Word64} g @param {AcrTls__Word64} hh @returns {readonly AcrTls__Word64[]} */
function acr_tls__sha512Rounds(k, w, h, i, a, b, c, d, e, f, g, hh) {
  if ((i === 80n)) {
    return [
      acr_tls__word64Add(al_at(h, 0n), a),
      acr_tls__word64Add(al_at(h, 1n), b),
      acr_tls__word64Add(al_at(h, 2n), c),
      acr_tls__word64Add(al_at(h, 3n), d),
      acr_tls__word64Add(al_at(h, 4n), e),
      acr_tls__word64Add(al_at(h, 5n), f),
      acr_tls__word64Add(al_at(h, 6n), g),
      acr_tls__word64Add(al_at(h, 7n), hh)
    ];
  } else {
    const t1 = acr_tls__word64Add(acr_tls__word64Add(acr_tls__word64Add(hh, acr_tls__sha512CapS1(e)), acr_tls__sha512Ch(e, f, g)), acr_tls__word64Add(al_at(k, i), al_at(w, i)));
    const t2 = acr_tls__word64Add(acr_tls__sha512CapS0(a), acr_tls__sha512Maj(a, b, c));
    return acr_tls__sha512Rounds(k, w, h, al_wrap((i + 1n)), acr_tls__word64Add(t1, t2), a, b, c, acr_tls__word64Add(d, t1), e, f, g);
  }
}

/** Walk SHA-512 blocks without copying a block or rebuilding round constants. */
// local
/** @param {string} msg @param {bigint} off @param {readonly AcrTls__Word64[]} k @param {readonly AcrTls__Word64[]} h @returns {string} */
function acr_tls__sha512Loop(msg, off, k, h) {
  if ((off >= al_len(msg))) {
    return (acr_tls__word64Be(al_at(h, 0n)) + acr_tls__word64Be(al_at(h, 1n)) + acr_tls__word64Be(al_at(h, 2n)) + acr_tls__word64Be(al_at(h, 3n)) + acr_tls__word64Be(al_at(h, 4n)) + acr_tls__word64Be(al_at(h, 5n)) + acr_tls__word64Be(al_at(h, 6n)) + acr_tls__word64Be(al_at(h, 7n)));
  } else {
    const z = acr_tls__makeWord64(0n, 0n);
    const w = acr_tls__sha512Schedule(msg, off, 0n, [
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
    return acr_tls__sha512Loop(msg, al_wrap((off + 128n)), k, acr_tls__sha512Rounds(k, w, h, 0n, al_at(h, 0n), al_at(h, 1n), al_at(h, 2n), al_at(h, 3n), al_at(h, 4n), al_at(h, 5n), al_at(h, 6n), al_at(h, 7n)));
  }
}

/** Compute the raw, 64-byte SHA-512 digest. */
/** @param {string} msg @returns {string} */
function acr_tls__sha512(msg) {
  return acr_tls__sha512Loop(acr_tls__sha512Pad(msg), 0n, acr_tls__sha512K(), acr_tls__sha512H0());
}

/** Twice the Edwards constant, used in the extended-coordinate addition formula. */
// local
/** @returns {AcrTls__Field} */
function acr_tls__edD2() {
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
/** @returns {AcrTls__Field} */
function acr_tls__edD() {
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
function acr_tls__edL() {
  return 7237005577332262213973186563042994240857116359379907606001950938285454250989n;
}

/** Ed25519 base point y coordinate (4/5 mod p). */
// local
/** @returns {AcrTls__Field} */
function acr_tls__edBy() {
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
/** @returns {AcrTls__Field} */
function acr_tls__edSqrtMinusOne() {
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
/** @param {AcrTls__Field} v @returns {AcrTls__Field} */
function acr_tls__edPow22523(v) {
  return acr_tls__fpMul(acr_tls__fpSquares(head(acr_tls__fpChain250(v)), 2n), v);
}

/** Ed25519 base point x coordinate. */
// local
/** @returns {AcrTls__Field} */
function acr_tls__edBx() {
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
/** @returns {readonly AcrTls__Field[]} */
function acr_tls__edB() {
  return [
    acr_tls__edBx(),
    acr_tls__edBy(),
    acr_tls__fpSmall(1n),
    acr_tls__fpMul(acr_tls__edBx(), acr_tls__edBy())
  ];
}

/** Ed25519 identity point. */
// local
/** @returns {readonly AcrTls__Field[]} */
function acr_tls__edIdentity() {
  return [acr_tls__fpSmall(0n), acr_tls__fpSmall(1n), acr_tls__fpSmall(1n), acr_tls__fpSmall(0n)];
}

/** Ed25519 extended point addition. */
// local
/** @param {readonly AcrTls__Field[]} p1 @param {readonly AcrTls__Field[]} p2 @returns {readonly AcrTls__Field[]} */
function acr_tls__edPointAdd(p1, p2) {
  const x1 = nth(0n, p1);
  const y1 = nth(1n, p1);
  const z1 = nth(2n, p1);
  const t1 = nth(3n, p1);
  const x2 = nth(0n, p2);
  const y2 = nth(1n, p2);
  const z2 = nth(2n, p2);
  const t2 = nth(3n, p2);
  const a = acr_tls__fpMul(acr_tls__fpSub(y1, x1), acr_tls__fpSub(y2, x2));
  const b = acr_tls__fpMul(acr_tls__fpAdd(y1, x1), acr_tls__fpAdd(y2, x2));
  const c = acr_tls__fpMul(acr_tls__edD2(), acr_tls__fpMul(t1, t2));
  const zz = acr_tls__fpMul(z1, z2);
  const dd = acr_tls__fpAdd(zz, zz);
  const e = acr_tls__fpSub(b, a);
  const f = acr_tls__fpSub(dd, c);
  const g = acr_tls__fpAdd(dd, c);
  const hv = acr_tls__fpAdd(b, a);
  const x3 = acr_tls__fpMul(e, f);
  const y3 = acr_tls__fpMul(g, hv);
  const t3 = acr_tls__fpMul(e, hv);
  const z3 = acr_tls__fpMul(f, g);
  return [x3, y3, z3, t3];
}

/** Double an extended Edwards point (a = -1) using four squares and four products. */
// local
/** @param {readonly AcrTls__Field[]} p @returns {readonly AcrTls__Field[]} */
function acr_tls__edPointDouble(p) {
  const x = nth(0n, p);
  const y = nth(1n, p);
  const z = nth(2n, p);
  const a = acr_tls__fpSquare(x);
  const b = acr_tls__fpSquare(y);
  const z2 = acr_tls__fpSquare(z);
  const c = acr_tls__fpAdd(z2, z2);
  const d = acr_tls__fpSub(acr_tls__fpSmall(0n), a);
  const e = acr_tls__fpSub(acr_tls__fpSub(acr_tls__fpSquare(acr_tls__fpAdd(x, y)), a), b);
  const g = acr_tls__fpAdd(d, b);
  const f = acr_tls__fpSub(g, c);
  const h = acr_tls__fpSub(d, b);
  return [acr_tls__fpMul(e, f), acr_tls__fpMul(g, h), acr_tls__fpMul(f, g), acr_tls__fpMul(e, h)];
}

/** Copy the four 15-limb coordinates of one point into its 60-limb slot of a flat table. */
// local
/** @param {bigint[]} tbl @param {readonly AcrTls__Field[]} pt @param {bigint} base @param {bigint} i @unique tbl: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_tls__edTableStore(tbl, pt, base, i) {
  if ((i === 60n)) {
    return tbl;
  } else {
    const tbl_2 = mapPut(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap(al_div(i, 15n)), pt), al_mod(i, 15n))); // !unique
    return acr_tls__edTableStore(tbl_2, pt, base, al_wrap((i + 1n)));
  }
}

/** Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry. */
// local
/** @param {bigint[]} tbl @param {readonly AcrTls__Field[]} p @param {readonly AcrTls__Field[]} prev @param {bigint} j @unique tbl: !i64-vec @returns {bigint[]} */
function acr_tls__edTableFill(tbl, p, prev, j) {
  if ((j === 16n)) {
    return tbl;
  } else {
    const cur = ((j === 2n) ? acr_tls__edPointDouble(p) : acr_tls__edPointAdd(prev, p));
    const tbl_2 = acr_tls__edTableStore(tbl, cur, al_wrap((j * 60n)), 0n); // !unique
    return acr_tls__edTableFill(tbl_2, p, cur, al_wrap((j + 1n)));
  }
}

/** Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication. */
// local
/** @param {readonly AcrTls__Field[]} p @returns {bigint[]} */
function acr_tls__edTable(p) {
  const tbl = acr_tls__edTableStore(new Array(al_idx(960n)).fill(0n), acr_tls__edIdentity(), 0n, 0n); // !unique
  const tbl_2 = acr_tls__edTableStore(tbl, p, 60n, 0n); // !unique
  return acr_tls__edTableFill(tbl_2, p, p, 2n);
}

/** Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches. */
// local
/** @param {bigint} digit @param {bigint[]} m @param {bigint} j @unique m: !i64-vec @returns {bigint[]} */
function acr_tls__edDigitMasks(digit, m, j) {
  if ((j === 16n)) {
    return m;
  } else {
    const m_2 = mapPut(m, j, al_wrap((0n - ((al_wrap(((j ^ digit) - 1n)) >> 8n) & 1n)))); // !unique
    return acr_tls__edDigitMasks(digit, m_2, al_wrap((j + 1n)));
  }
}

/** OR one limb of every table entry under its mask; all sixteen entries are read for every digit. */
// local
/** @param {bigint[]} tbl @param {bigint[]} masks @param {bigint} off @param {bigint} j @param {bigint} acc @returns {bigint} */
function acr_tls__edTableLimb(tbl, masks, off, j, acc) {
  if ((j === 16n)) {
    return acc;
  } else {
    return acr_tls__edTableLimb(tbl, masks, al_wrap((off + 60n)), al_wrap((j + 1n)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))));
  }
}

/** Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index. */
// local
/** @param {bigint[]} tbl @param {(bigint[] | null)} masks @param {bigint} digit @param {bigint} c @param {bigint[]} v @param {bigint} i @unique v: !i64-vec @returns {AcrTls__Field} */
function acr_tls__edTableCoord(tbl, masks, digit, c, v, i) {
  if ((i === 15n)) {
    return v;
  } else {
    const off = al_wrap((al_wrap((c * 15n)) + i));
    const x = (
      (masks === null)
        ? al_vec_ref(tbl, al_wrap((al_wrap((digit * 60n)) + off)))
        : acr_tls__edTableLimb(tbl, masks, off, 0n, 0n)
    );
    const v_2 = mapPut(v, i, x); // !unique
    return acr_tls__edTableCoord(tbl, masks, digit, c, v_2, al_wrap((i + 1n)));
  }
}

/** Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index. */
// local
/** @param {bigint[]} tbl @param {bigint} digit @param {boolean} secret @returns {readonly AcrTls__Field[]} */
function acr_tls__edTableEntry(tbl, digit, secret) {
  const masks = (al_truthy(secret) ? acr_tls__edDigitMasks(digit, new Array(al_idx(16n)).fill(0n), 0n) : null);
  return [
    acr_tls__edTableCoord(tbl, masks, digit, 0n, new Array(al_idx(15n)).fill(0n), 0n),
    acr_tls__edTableCoord(tbl, masks, digit, 1n, new Array(al_idx(15n)).fill(0n), 0n),
    acr_tls__edTableCoord(tbl, masks, digit, 2n, new Array(al_idx(15n)).fill(0n), 0n),
    acr_tls__edTableCoord(tbl, masks, digit, 3n, new Array(al_idx(15n)).fill(0n), 0n)
  ];
}

/** Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar. */
// local
/** @param {string} scalar @param {bigint[]} tbl @param {boolean} secret @param {bigint} w @param {readonly AcrTls__Field[]} acc @returns {readonly AcrTls__Field[]} */
function acr_tls__edWindowLoop(scalar, tbl, secret, w, acc) {
  if ((w < 0n)) {
    return acc;
  } else {
    const d = ((al_at(scalar, (w >> 1n)) >> (al_wrap(((w & 1n) << 2n)) & 63n)) & 15n);
    const acc_2 = acr_tls__edPointDouble(acr_tls__edPointDouble(acr_tls__edPointDouble(acr_tls__edPointDouble(acc))));
    return acr_tls__edWindowLoop(scalar, tbl, secret, al_wrap((w - 1n)), acr_tls__edPointAdd(acc_2, acr_tls__edTableEntry(tbl, d, secret)));
  }
}

/** Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value. */
// local
/** @param {string} scalar @param {bigint[]} tbl @param {boolean} secret @returns {readonly AcrTls__Field[]} */
function acr_tls__edScalarmult(scalar, tbl, secret) {
  return acr_tls__edWindowLoop(scalar, tbl, secret, 63n, acr_tls__edIdentity());
}

/** The masked and direct table walks must agree, including the all-ones digit and [L]B = identity. */
// local
/** @returns {boolean} */
function acr_tls__edWindowSelfCheck() {
  const tbl = acr_tls__edTable(acr_tls__edB());
  const k = (bytesU64(-1n) + bytesU64(81985529216486895n) + acr_tls__zeroBytes(15n) + bytesByte(15n));
  const lb = acr_tls__exactToBytes32(acr_tls__edL());
  return (
    al_equal(acr_tls__edEncodePoint(acr_tls__edScalarmult(k, tbl, true)), acr_tls__edEncodePoint(acr_tls__edScalarmult(k, tbl, null))) &&
    al_equal(acr_tls__edEncodePoint(acr_tls__edScalarmult(lb, tbl, true)), acr_tls__edEncodePoint(acr_tls__edIdentity()))
  );
}

/** Encode Ed25519 point to 32 bytes. */
// local
/** @param {readonly AcrTls__Field[]} pt @returns {string} */
function acr_tls__edEncodePoint(pt) {
  const x = nth(0n, pt);
  const y = nth(1n, pt);
  const z = nth(2n, pt);
  const zi = acr_tls__fpInv(z);
  const xn = acr_tls__fpToBytes(acr_tls__fpMul(x, zi));
  const yn = acr_tls__fpMul(y, zi);
  const enc = acr_tls__fpToBytes(yn);
  if (((al_at(xn, 0n) & 1n) === 1n)) {
    return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | 128n)));
  } else {
    return enc;
  }
}

/** Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding. */
// local
/** @param {string} s @returns {(readonly AcrTls__Field[] | null)} */
function acr_tls__edDecodePoint(s) {
  const rawY = (al_sub(s, 0n, 31n) + bytesByte((al_at(s, 31n) & 127n)));
  const y = acr_tls__fpLoad(rawY, 0n, new Array(al_idx(15n)).fill(0n));
  const xSign = (al_at(s, 31n) & 128n);
  if ((!(al_equal(rawY, acr_tls__fpToBytes(y))))) {
    return null;
  } else {
    const y2 = acr_tls__fpMul(y, y);
    const num = acr_tls__fpSub(y2, acr_tls__fpSmall(1n));
    const den = acr_tls__fpAdd(acr_tls__fpMul(acr_tls__edD(), y2), acr_tls__fpSmall(1n));
    const v2 = acr_tls__fpMul(den, den);
    const v3 = acr_tls__fpMul(v2, den);
    const v7 = acr_tls__fpMul(acr_tls__fpMul(v3, v3), den);
    const x = acr_tls__fpMul(acr_tls__fpMul(num, v3), acr_tls__edPow22523(acr_tls__fpMul(num, v7)));
    const check = acr_tls__fpMul(den, acr_tls__fpMul(x, x));
    const x_2 = (al_truthy(acr_tls__fpEq(check, num)) ? x : (al_truthy(acr_tls__fpEq(check, acr_tls__fpSub(acr_tls__fpSmall(0n), num))) ? acr_tls__fpMul(x, acr_tls__edSqrtMinusOne()) : null));
    if ((x_2 === null)) {
      return null;
    } else if ((al_truthy(acr_tls__fpEq(x_2, acr_tls__fpSmall(0n))) && (!(xSign === 0n)))) {
      return null;
    } else {
      const x_3 = ((((al_at(acr_tls__fpToBytes(x_2), 0n) & 1n) === 0n) && (!(xSign === 0n))) ? acr_tls__fpSub(acr_tls__fpSmall(0n), x_2) : ((((al_at(acr_tls__fpToBytes(x_2), 0n) & 1n) === 1n) && (xSign === 0n)) ? acr_tls__fpSub(acr_tls__fpSmall(0n), x_2) : x_2));
      return [x_3, y, acr_tls__fpSmall(1n), acr_tls__fpMul(x_3, y)];
    }
  }
}

/** Expand Ed25519 secret: returns (cons scalar prefix). */
// local
/** @param {string} seed @returns {[string, string]} */
function acr_tls__edExpandSecret(seed) {
  const h = acr_tls__sha512(seed);
  const aBytes = al_sub(h, 0n, 32n);
  const b0 = (al_at(aBytes, 0n) & 248n);
  const b31 = ((al_at(aBytes, 31n) & 63n) | 64n);
  const a = (bytesByte(b0) + al_sub(aBytes, 1n, 31n) + bytesByte(b31));
  return cons(a, al_sub(h, 32n, 64n));
}

/** Compute Ed25519 public key from seed with the constant-time base-point multiplication. */
// local
/** @param {string} seed @returns {string} */
function acr_tls__ed25519Pubkey(seed) {
  const expanded = acr_tls__edExpandSecret(seed);
  const a = head(expanded);
  return acr_tls__edEncodePoint(acr_tls__edScalarmult(a, acr_tls__edTable(acr_tls__edB()), true));
}

/** Reduce the 64-byte little-endian hash modulo the group order. */
// local
/** @param {string} h @returns {string} */
function acr_tls__edHashToScalar(h) {
  return acr_tls__exactToBytes32(al_mod((acr_tls__bytes32ToExact(al_sub(h, 0n, 32n)) + (115792089237316195423570985008687907853269984665640564039457584007913129639936n * acr_tls__bytes32ToExact(al_sub(h, 32n, 64n)))), acr_tls__edL()));
}

/**
 * Sign a message with Ed25519 (returns 64-byte signature). Both secret scalar multiplications
 * share one base-point table and use the masked fixed-window lookup, so no table read depends on a key bit.
 */
/** @param {string} seed @param {string} msg @returns {string} */
function acr_tls__ed25519Sign(seed, msg) {
  if ((!(al_len(seed) === 32n))) {
    throw new Error("Ed25519 requires a 32-byte seed");
  } else {
    const expanded = acr_tls__edExpandSecret(seed);
    const a = head(expanded);
    const prefix = tail(expanded);
    const btbl = acr_tls__edTable(acr_tls__edB());
    const pub = acr_tls__edEncodePoint(acr_tls__edScalarmult(a, btbl, true));
    const rHash = acr_tls__sha512((prefix + msg));
    const rSc = acr_tls__edHashToScalar(rHash);
    const rEnc = acr_tls__edEncodePoint(acr_tls__edScalarmult(rSc, btbl, true));
    const kHash = acr_tls__sha512((rEnc + pub + msg));
    const k = acr_tls__edHashToScalar(kHash);
    const sv = acr_tls__exactToBytes32(al_mod((acr_tls__bytes32ToExact(rSc) + (acr_tls__bytes32ToExact(k) * acr_tls__bytes32ToExact(a))), acr_tls__edL()));
    return (rEnc + sv);
  }
}

/** Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding. */
// local
/** @param {readonly AcrTls__Field[]} p @returns {boolean} */
function acr_tls__edSmallOrder(p) {
  const q = acr_tls__edPointDouble(p);
  const q_2 = acr_tls__edPointDouble(q);
  const q_3 = acr_tls__edPointDouble(q_2);
  return (
    al_truthy(acr_tls__fpEq(nth(0n, q_3), acr_tls__fpSmall(0n)))
      ? acr_tls__fpEq(nth(1n, q_3), nth(2n, q_3))
      : null
  );
}

/** Compare two extended points projectively without computing two field inverses. */
// local
/** @param {readonly AcrTls__Field[]} a @param {readonly AcrTls__Field[]} b @returns {boolean} */
function acr_tls__edPointEq(a, b) {
  const az = nth(2n, a);
  const bz = nth(2n, b);
  return (
    al_truthy(acr_tls__fpEq(acr_tls__fpMul(nth(0n, a), bz), acr_tls__fpMul(nth(0n, b), az)))
      ? acr_tls__fpEq(acr_tls__fpMul(nth(1n, a), bz), acr_tls__fpMul(nth(1n, b), az))
      : null
  );
}

/** Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points. */
/** @param {string} pub @param {string} msg @param {string} sig @returns {boolean} */
function acr_tls__ed25519Verify(pub, msg, sig) {
  if (((!(al_len(pub) === 32n)) || (!(al_len(sig) === 64n)))) {
    return null;
  } else {
    const sv = al_sub(sig, 32n, 64n);
    if ((acr_tls__bytes32ToExact(sv) >= acr_tls__edL())) {
      return null;
    } else {
      const rBytes = al_sub(sig, 0n, 32n);
      const r = acr_tls__edDecodePoint(rBytes);
      const a = acr_tls__edDecodePoint(pub);
      if (((r === null) ||
        (a === null) ||
        al_truthy(acr_tls__edSmallOrder(r)) ||
        al_truthy(acr_tls__edSmallOrder(a)))) {
        return null;
      } else {
        const k = acr_tls__edHashToScalar(acr_tls__sha512((rBytes + pub + msg)));
        const sb = acr_tls__edScalarmult(sv, acr_tls__edTable(acr_tls__edB()), null);
        const ka = acr_tls__edScalarmult(k, acr_tls__edTable(a), null);
        return acr_tls__edPointEq(sb, acr_tls__edPointAdd(r, ka));
      }
    }
  }
}

/** Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits. */
// local
/** @param {string} s @param {bigint} i @param {bigint} carry @param {string} acc @returns {string} */
function acr_tls__decimalMulByteLoop(s, i, carry, acc) {
  if ((i < 0n)) {
    if ((carry === 0n)) {
      return acc;
    } else {
      return (String(carry) + acc);
    }
  } else {
    const v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48n)) * 256n)) + carry));
    const digit = al_mod(v, 10n);
    return acr_tls__decimalMulByteLoop(s, al_wrap((i - 1n)), al_wrap(al_div(v, 10n)), (bytesByte(al_wrap((48n + digit))) + acc));
  }
}

/** Decode bytes to a decimal string so arbitrary integers never cross a typed boundary. */
// local
/** @param {string} s @param {bigint} i @param {string} v @returns {string} */
function acr_tls__beToDecimalLoop(s, i, v) {
  if ((i >= al_len(s))) {
    return v;
  } else {
    return acr_tls__beToDecimalLoop(s, al_wrap((i + 1n)), acr_tls__decimalMulByteLoop(v, al_wrap((al_len(v) - 1n)), al_at(s, i), ""));
  }
}

/** Decode an unsigned big-endian value inside its caller, preserving BigInt promotion. */
// macro
function acr_tls__beToInt(value) {
  return [sym("int"), [sym("be-to-decimal-loop"), value, 0n, "0"]];
}

/** Emit fixed-width bytes while carrying the exact value as a decimal string. */
// local
/** @param {string} v @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_tls__intStringToBeLoop(v, n, acc) {
  if ((n === 0n)) {
    return bytesConcat(acc);
  } else {
    const number = al_int(v);
    return acr_tls__intStringToBeLoop(String(al_div(number, 256n)), al_wrap((n - 1n)), cons(bytesByte(al_int(al_mod(number, 256n))), acc));
  }
}

/** Encode an unsigned local exact integer without imposing an i64 function guard. */
// macro
function acr_tls__intToBe(value, count) {
  return [sym("int-string-to-be-loop"), [sym("str"), value], count, null];
}

/** Count significant bits while carrying the exact value as decimal text. */
// local
/** @param {string} v @param {bigint} n @returns {bigint} */
function acr_tls__intBitLength(v, n) {
  const number = al_int(v);
  if ((number === 0n)) {
    return n;
  } else {
    return acr_tls__intBitLength(String(al_div(number, 2n)), al_wrap((n + 1n)));
  }
}

/** NIST P-256 field prime. */
// macro
function acr_tls__p256P() {
  return 115792089210356248762697446949407573530086143415290314195533631308867097853951n;
}

/** NIST P-256 subgroup order. */
// macro
function acr_tls__p256N() {
  return 115792089210356248762697446949407573529996955224135760342422259061068512044369n;
}

/** Reduce a local exact integer to its canonical P-256 field representative. */
// macro
function acr_tls__p256Mod(value) {
  return [sym("mod"), value, [sym("p256-p")]];
}

/** Binary modular exponentiation with exact state serialized across recursive calls. */
// local
/** @param {string} baseStr @param {string} expStr @param {string} mStr @param {string} accStr @returns {string} */
function acr_tls__modPowLoop(baseStr, expStr, mStr, accStr) {
  const base = al_int(baseStr);
  const exp = al_int(expStr);
  const m = al_int(mStr);
  const acc = al_int(accStr);
  if ((exp === 0n)) {
    return accStr;
  } else {
    return acr_tls__modPowLoop(String(al_mod((base * base), m)), String(al_div(exp, 2n)), mStr, String(((al_mod(exp, 2n) === 1n) ? al_mod((acc * base), m) : acc)));
  }
}

/** Raise a value modulo m without applying an i64 guard to exact operands. */
// macro
function acr_tls__modPow(base, exp, modulus) {
  return [sym("int"), [sym("mod-pow-loop"), [sym("str"), [sym("mod"), base, modulus]], [sym("str"), exp], [sym("str"), modulus], "1"]];
}

/** Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields. */
class AcrTls__P256Point {
  constructor(x, y, z) {
    this.x = x;
    this.y = y;
    this.z = z;
    Object.freeze(this);
  }
}

/** Read a serialized Jacobian x coordinate as a local exact integer. */
// macro
function acr_tls__p256X(point) {
  return [sym("int"), [sym("p256point-x"), point]];
}

/** Read a serialized Jacobian y coordinate as a local exact integer. */
// macro
function acr_tls__p256Y(point) {
  return [sym("int"), [sym("p256point-y"), point]];
}

/** Read a serialized Jacobian z coordinate as a local exact integer. */
// macro
function acr_tls__p256Z(point) {
  return [sym("int"), [sym("p256point-z"), point]];
}

/** Return the P-256 identity point. */
// local
/** @returns {AcrTls__P256Point} */
function acr_tls__p256Infinity() {
  return acr_tls__makeP256point("0", "1", "0");
}

/** Double a Jacobian point using the a=-3 formulas from SEC 1. */
// local
/** @param {AcrTls__P256Point} p @returns {AcrTls__P256Point} */
function acr_tls__p256Double(p) {
  if (((acr_tls__p256Z(p) === 0n) || (acr_tls__p256Y(p) === 0n))) {
    return acr_tls__p256Infinity();
  } else {
    const x = acr_tls__p256X(p);
    const y = acr_tls__p256Y(p);
    const z = acr_tls__p256Z(p);
    const yy = acr_tls__p256Mod((y * y));
    const yyyy = acr_tls__p256Mod((yy * yy));
    const zz = acr_tls__p256Mod((z * z));
    const s = acr_tls__p256Mod((4n * (x * yy)));
    const m = acr_tls__p256Mod((3n * (acr_tls__p256Mod((x - zz)) * acr_tls__p256Mod((x + zz)))));
    const nx = acr_tls__p256Mod(((m * m) - (2n * s)));
    const ny = acr_tls__p256Mod(((m * acr_tls__p256Mod((s - nx))) - (8n * yyyy)));
    const nz = acr_tls__p256Mod((2n * (y * z)));
    return acr_tls__makeP256point(String(nx), String(ny), String(nz));
  }
}

/** Add two Jacobian points, handling identity, equality and opposite points explicitly. */
// local
/** @param {AcrTls__P256Point} p @param {AcrTls__P256Point} q @returns {AcrTls__P256Point} */
function acr_tls__p256Add(p, q) {
  if ((acr_tls__p256Z(p) === 0n)) {
    return q;
  } else if ((acr_tls__p256Z(q) === 0n)) {
    return p;
  } else {
    const z1z1 = acr_tls__p256Mod((acr_tls__p256Z(p) * acr_tls__p256Z(p)));
    const z2z2 = acr_tls__p256Mod((acr_tls__p256Z(q) * acr_tls__p256Z(q)));
    const u1 = acr_tls__p256Mod((acr_tls__p256X(p) * z2z2));
    const u2 = acr_tls__p256Mod((acr_tls__p256X(q) * z1z1));
    const s1 = acr_tls__p256Mod((acr_tls__p256Y(p) * (acr_tls__p256Z(q) * z2z2)));
    const s2 = acr_tls__p256Mod((acr_tls__p256Y(q) * (acr_tls__p256Z(p) * z1z1)));
    if ((u1 === u2)) {
      if ((s1 === s2)) {
        return acr_tls__p256Double(p);
      } else {
        return acr_tls__p256Infinity();
      }
    } else {
      const h = acr_tls__p256Mod((u2 - u1));
      const r = acr_tls__p256Mod((s2 - s1));
      const hh = acr_tls__p256Mod((h * h));
      const hhh = acr_tls__p256Mod((h * hh));
      const v = acr_tls__p256Mod((u1 * hh));
      const nx = acr_tls__p256Mod((((r * r) - hhh) - (2n * v)));
      const ny = acr_tls__p256Mod(((r * acr_tls__p256Mod((v - nx))) - (s1 * hhh)));
      const nz = acr_tls__p256Mod((h * (acr_tls__p256Z(p) * acr_tls__p256Z(q))));
      return acr_tls__makeP256point(String(nx), String(ny), String(nz));
    }
  }
}

/** Multiply a public P-256 point with double-and-add using a serialized scalar. */
// local
/** @param {string} kStr @param {AcrTls__P256Point} p @param {AcrTls__P256Point} acc @returns {AcrTls__P256Point} */
function acr_tls__p256MulLoop(kStr, p, acc) {
  const k = al_int(kStr);
  if ((k === 0n)) {
    return acc;
  } else {
    return acr_tls__p256MulLoop(String(al_div(k, 2n)), acr_tls__p256Double(p), ((al_mod(k, 2n) === 1n) ? acr_tls__p256Add(acc, p) : acc));
  }
}

/** Multiply a P-256 point by a local exact scalar. */
// macro
function acr_tls__p256Mul(scalar, point) {
  return [sym("p256-mul-loop"), [sym("str"), scalar], point, [sym("p256-infinity")]];
}

/** Convert a non-infinity Jacobian x coordinate to serialized affine form. */
// local
/** @param {AcrTls__P256Point} p @returns {string} */
function acr_tls__p256AffineX(p) {
  const zi = acr_tls__modPow(acr_tls__p256Z(p), (acr_tls__p256P() - 2n), acr_tls__p256P());
  const zi2 = acr_tls__p256Mod((zi * zi));
  return String(acr_tls__p256Mod((acr_tls__p256X(p) * zi2)));
}

/** Validate and decode an uncompressed SEC1 P-256 public point. */
// local
/** @param {string} wire @returns {(AcrTls__P256Point | null)} */
function acr_tls__p256DecodePublic(wire) {
  if (((!(al_len(wire) === 65n)) || (!(al_at(wire, 0n) === 4n)))) {
    return null;
  } else {
    const x = acr_tls__beToInt(al_sub(wire, 1n, 33n));
    const y = acr_tls__beToInt(al_sub(wire, 33n, 65n));
    if (((x >= acr_tls__p256P()) ||
      (y >= acr_tls__p256P()) ||
      (!(acr_tls__p256Mod((y * y)) === acr_tls__p256Mod(((((x * x) * x) - (3n * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291n)))))) {
      return null;
    } else {
      return acr_tls__makeP256point(String(x), String(y), "1");
    }
  }
}

/** Parse one canonical positive DER INTEGER and return its value and next offset. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @returns {([string, bigint] | null)} */
function acr_tls__derPositiveInteger(s, off, end) {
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
      return cons(String(acr_tls__beToInt(al_sub(s, start, next))), next);
    }
  }
}

/** Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s. */
// local
/** @param {string} sig @returns {([string, string] | null)} */
function acr_tls__ecdsaDerRs(sig) {
  if (((al_len(sig) < 6n) ||
    (!(al_at(sig, 0n) === 48n)) ||
    (!(al_at(sig, 1n) === al_wrap((al_len(sig) - 2n)))) ||
    (al_len(sig) >= 128n))) {
    return null;
  } else {
    const r = acr_tls__derPositiveInteger(sig, 2n, al_len(sig));
    if ((r === null)) {
      return null;
    } else {
      const s = acr_tls__derPositiveInteger(sig, tail(r), al_len(sig));
      if (((s === null) || (!(tail(s) === al_len(sig))))) {
        return null;
      } else {
        return cons(head(r), head(s));
      }
    }
  }
}

/** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation. */
/** @param {string} publicKey @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls__ecdsaP256Verify(publicKey, msg, signature) {
  const q = acr_tls__p256DecodePublic(publicKey);
  const rs = acr_tls__ecdsaDerRs(signature);
  if (((q === null) || (rs === null))) {
    return null;
  } else {
    const r = al_int(head(rs));
    const s = al_int(tail(rs));
    if (((r <= 0n) || (r >= acr_tls__p256N()) || (s <= 0n) || (s >= acr_tls__p256N()))) {
      return null;
    } else {
      const w = acr_tls__modPow(s, (acr_tls__p256N() - 2n), acr_tls__p256N());
      const z = acr_tls__beToInt(sha256(msg));
      const u1 = al_mod((z * w), acr_tls__p256N());
      const u2 = al_mod((r * w), acr_tls__p256N());
      const g = acr_tls__makeP256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
      );
      const rpoint = acr_tls__p256Add(acr_tls__p256Mul(u1, g), acr_tls__p256Mul(u2, q));
      return (
        al_bool((!(acr_tls__p256Z(rpoint) === 0n))) &&
        al_bool((al_mod(al_int(acr_tls__p256AffineX(rpoint)), acr_tls__p256N()) === r))
      );
    }
  }
}

/** Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced. */
// local
/** @param {string} seed @param {bigint} maskLen @param {bigint} counter @param {string} acc @returns {string} */
function acr_tls__mgf1Loop(seed, maskLen, counter, acc) {
  if ((al_len(acc) >= maskLen)) {
    return al_sub(acc, 0n, maskLen);
  } else {
    return acr_tls__mgf1Loop(seed, maskLen, al_wrap((counter + 1n)), (acc + sha256((seed + acr_tls__bytesU32Be(counter)))));
  }
}

/** MGF1 with SHA-256. */
// local
/** @param {string} seed @param {bigint} maskLen @returns {string} */
function acr_tls__mgf1Sha256(seed, maskLen) {
  return acr_tls__mgf1Loop(seed, maskLen, 0n, "");
}

/** Require a run of zero bytes followed by the PSS 0x01 delimiter. */
// local
/** @param {string} db @param {bigint} i @param {bigint} one @returns {boolean} */
function acr_tls__pssDbPrefixOk(db, i, one) {
  if ((i === one)) {
    return al_bool((al_at(db, i) === 1n));
  } else if ((!(al_at(db, i) === 0n))) {
    return null;
  } else {
    return acr_tls__pssDbPrefixOk(db, al_wrap((i + 1n)), one);
  }
}

/** Recover a fixed-width RSA encoded message after checking signature range. */
// local
/** @param {string} modulus @param {bigint} exponent @param {string} signature @returns {(string | null)} */
function acr_tls__rsaRecover(modulus, exponent, signature) {
  const n = acr_tls__beToInt(modulus);
  const s = acr_tls__beToInt(signature);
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
    return acr_tls__intToBe(acr_tls__modPow(s, exponent, n), k);
  }
}

/** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
/** @param {string} modulus @param {bigint} exponent @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls__rsaPssSha256Verify(modulus, exponent, msg, signature) {
  const em = acr_tls__rsaRecover(modulus, exponent, signature);
  if ((em === null)) {
    return null;
  } else {
    const emLen = al_len(em);
    const emBits = al_wrap((acr_tls__intBitLength(acr_tls__beToDecimalLoop(modulus, 0n, "0"), 0n) - 1n));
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
      const mask = acr_tls__mgf1Sha256(h, dbLen);
      const db0 = acr_tls__bytesXor(masked, mask);
      const topMask = (255n >> (unused & 63n));
      const db = (bytesByte((al_at(db0, 0n) & topMask)) + al_sub(db0, 1n, dbLen));
      const one = al_wrap((dbLen - 33n));
      const salt = al_sub(db, al_wrap((dbLen - 32n)), dbLen);
      const hp = sha256((acr_tls__zeroBytes(8n) + sha256(msg) + salt));
      return (
        ((al_at(masked, 0n) & (topMask ^ 255n)) === 0n)
          ? (al_truthy(acr_tls__pssDbPrefixOk(db, 0n, one)) ? acr_tls__bytesCtEq(h, hp) : null)
          : null
      );
    }
  }
}

/** Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block. */
/** @param {string} modulus @param {bigint} exponent @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls__rsaPkcs1Sha256Verify(modulus, exponent, msg, signature) {
  const em = acr_tls__rsaRecover(modulus, exponent, signature);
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
                  al_truthy(acr_tls__rsaPkcsPaddingOk(em, 2n, psEnd))
                    ? ((al_at(em, psEnd) === 0n) ? acr_tls__bytesCtEq(al_sub(em, sep, al_len(em)), tail_2) : null)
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
/** @param {string} em @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_tls__rsaPkcsPaddingOk(em, i, end) {
  return (
    (i >= end)
      ? true
      : ((al_at(em, i) === 255n) ? acr_tls__rsaPkcsPaddingOk(em, al_wrap((i + 1n)), end) : null)
  );
}

/** DER encode length. */
// local
/** @param {bigint} n @returns {string} */
function acr_tls__derLength(n) {
  if ((n < 128n)) {
    return bytesByte(n);
  } else if ((n < 256n)) {
    return (bytesByte(129n) + bytesByte(n));
  } else {
    return (bytesByte(130n) + acr_tls__bytesU16Be(n));
  }
}

/** DER wrap content with tag. */
// local
/** @param {bigint} tag @param {string} content @returns {string} */
function acr_tls__derWrap(tag, content) {
  return (bytesByte(tag) + acr_tls__derLength(al_len(content)) + content);
}

/** DER SEQUENCE. */
// local
/** @param {string} content @returns {string} */
function acr_tls__derSeq(content) {
  return acr_tls__derWrap(48n, content);
}

/** DER BIT STRING with 0 unused bits. */
// local
/** @param {string} content @returns {string} */
function acr_tls__derBitstring(content) {
  return acr_tls__derWrap(3n, (bytesByte(0n) + content));
}

/** Ed25519 OID: 1.3.101.112. */
// local
/** @returns {string} */
function acr_tls__ed25519Oid() {
  return (bytesByte(6n) + bytesByte(3n) + bytesByte(43n) + bytesByte(101n) + bytesByte(112n));
}

/** Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed). */
/** @caps !fs-ro @returns {[string, string]} */
function acr_tls__acrTlsSelfSignedCert() {
  const seed = acr_tls__random32();
  const pub = acr_tls__ed25519Pubkey(seed);
  const version = acr_tls__derWrap(160n, acr_tls__derWrap(2n, bytesByte(2n)));
  const serial = acr_tls__derWrap(2n, bytesByte(1n));
  const sigAlg = acr_tls__derSeq(acr_tls__ed25519Oid());
  const cnOid = (bytesByte(85n) + bytesByte(4n) + bytesByte(3n));
  const issuer = acr_tls__derSeq(acr_tls__derWrap(49n, acr_tls__derSeq((acr_tls__derWrap(6n, cnOid) + acr_tls__derWrap(12n, "alien")))));
  const validity = acr_tls__derSeq((acr_tls__derWrap(23n, "240101000000Z") + acr_tls__derWrap(23n, "340101000000Z")));
  const spki = acr_tls__derSeq((acr_tls__derSeq(acr_tls__ed25519Oid()) + acr_tls__derBitstring(pub)));
  const tbs = acr_tls__derSeq((version + serial + sigAlg + issuer + validity + issuer + spki));
  const sig = acr_tls__ed25519Sign(seed, tbs);
  const cert = acr_tls__derSeq((tbs + sigAlg + acr_tls__derBitstring(sig)));
  return cons(cert, seed);
}

/** Record tuple preserves the exact transmitted header for AEAD additional data. */
/** @typedef {[bigint, string, string]} AcrTls__TLSRecord */

/**
 * Opaque application traffic state; use only the latest returned state for each socket. It keeps
 * both traffic secrets for KeyUpdate and whether this side still owes the peer its own KeyUpdate.
 */
class AcrTls__TLSConnection {
  constructor(fd, client, cKey, cIv, sKey, sIv, cSeq, sSeq, cSecret, sSecret, updateOwed) {
    this.fd = fd;
    this.client = client;
    this.cKey = cKey;
    this.cIv = cIv;
    this.sKey = sKey;
    this.sIv = sIv;
    this.cSeq = cSeq;
    this.sSeq = sSeq;
    this.cSecret = cSecret;
    this.sSecret = sSecret;
    this.updateOwed = updateOwed;
    Object.freeze(this);
  }
}

/** One reassembled handshake message, unconsumed data, and the next record sequence number. */
/** @typedef {[string, string, AcrTls__Word64]} AcrTls__TLSHandshake */

/** Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1. */
/** @typedef {[readonly string[], readonly string[], bigint, bigint]} AcrTls__TLSPostHs */

/** Build one record header, shared by framing and AEAD. */
// local
/** @param {bigint} ct @param {bigint} n @returns {string} */
function acr_tls__tlsHeader(ct, n) {
  return (bytesByte(ct) + bytesByte(3n) + bytesByte(3n) + acr_tls__bytesU16Be(n));
}

/** Write a bounded nonempty TLSPlaintext record. */
// local
/** @param {bigint} fd @param {bigint} ct @param {string} body @caps !io @returns {(bigint | null)} */
function acr_tls__tlsWriteRecord(fd, ct, body) {
  if (((al_len(body) === 0n) || (al_len(body) > 16384n))) {
    return null;
  } else {
    return acrTcpWrite(fd, (acr_tls__tlsHeader(ct, al_len(body)) + body), 10000n);
  }
}

/** Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping. */
// local
/** @param {AcrTls__Word64} seq @returns {boolean} */
function acr_tls__tlsSeqOk(seq) {
  return al_bool((!((acr_tls__word64Hi(seq) === 4294967295n) && (acr_tls__word64Lo(seq) === 4294967295n))));
}

/** Advance one record after checking the sequence is not exhausted. */
// local
/** @param {AcrTls__Word64} seq @returns {AcrTls__Word64} */
function acr_tls__tlsSeqNext(seq) {
  return acr_tls__word64Add(seq, acr_tls__makeWord64(0n, 1n));
}

/** The first record at each encryption level uses the all-zero sequence number. */
// local
/** @returns {AcrTls__Word64} */
function acr_tls__tlsSeqZero() {
  return acr_tls__makeWord64(0n, 0n);
}

/** XOR the 96-bit IV with four zero bytes followed by the network-order sequence number. */
// local
/** @param {string} iv @param {AcrTls__Word64} seq @returns {string} */
function acr_tls__tlsNonce(iv, seq) {
  return acr_tls__bytesXor(iv, (bytesU32(0n) + acr_tls__word64Be(seq)));
}

/** Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header. */
// local
/** @param {bigint} fd @param {string} key @param {string} iv @param {AcrTls__Word64} seq @param {bigint} ct @param {string} body @caps !io @returns {(bigint | null)} */
function acr_tls__tlsWriteEnc(fd, key, iv, seq, ct, body) {
  if (((!al_truthy(acr_tls__tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
    return null;
  } else {
    const inner = (body + bytesByte(ct));
    const aad = acr_tls__tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
    const encrypted = acr_tls__aeadEncrypt(key, acr_tls__tlsNonce(iv, seq), aad, inner);
    return acrTcpWrite(fd, (aad + encrypted), 10000n);
  }
}

/** Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day). */
// local
/** @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_tls__tlsDeadline(timeoutMs) {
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
/** @param {bigint} deadline @caps !io @returns {bigint} */
function acr_tls__tlsMsLeft(deadline) {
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
/** @param {bigint} fd @param {bigint} remaining @param {bigint} deadline @param {readonly string[]} acc @caps !io @returns {(string | null)} */
function acr_tls__tcpReadExactLoop(fd, remaining, deadline, acc) {
  if ((remaining <= 0n)) {
    return bytesConcat(reverse(acc));
  } else {
    const chunk = acrTcpRead(fd, remaining, acr_tls__tlsMsLeft(deadline));
    if (((chunk === null) || al_equal(chunk, ""))) {
      return null;
    } else {
      return acr_tls__tcpReadExactLoop(fd, al_wrap((remaining - al_len(chunk))), deadline, cons(chunk, acc));
    }
  }
}

/** Check the framing bounds before allocating or reading an untrusted record body. */
// local
/** @param {string} hdr @returns {boolean} */
function acr_tls__tlsRecordHeaderOk(hdr) {
  if ((!(al_len(hdr) === 5n))) {
    return null;
  } else {
    const ct = al_at(hdr, 0n);
    const n = acr_tls__u16BeAt(hdr, 3n);
    if ((ct === 20n)) {
      return al_bool((n === 1n));
    } else if ((ct === 21n)) {
      return al_bool((n === 2n));
    } else if ((ct === 22n)) {
      return (al_bool((n > 0n)) && al_bool((n <= 16384n)));
    } else if ((ct === 23n)) {
      return (
        al_bool((acr_tls__u16BeAt(hdr, 1n) === 771n)) &&
        (al_bool((n >= 17n)) && al_bool((n <= 16640n)))
      );
    } else {
      return null;
    }
  }
}

/** Read exactly one bounded record before deadline, retaining the original five header bytes. */
// local
/** @param {bigint} fd @param {bigint} deadline @caps !io @returns {(AcrTls__TLSRecord | null)} */
function acr_tls__tlsReadRecord(fd, deadline) {
  const hdr = acr_tls__tcpReadExactLoop(fd, 5n, deadline, null);
  if (((hdr === null) || (!al_truthy(acr_tls__tlsRecordHeaderOk(hdr))))) {
    return null;
  } else {
    const body = acr_tls__tcpReadExactLoop(fd, acr_tls__u16BeAt(hdr, 3n), deadline, null);
    if ((body === null)) {
      return null;
    } else {
      return [al_at(hdr, 0n), hdr, body];
    }
  }
}

/** Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid. */
// local
/** @param {string} inner @param {bigint} i @returns {([bigint, string] | null)} */
function acr_tls__tlsStripInner(inner, i) {
  if ((i < 0n)) {
    return null;
  } else {
    const ct = al_at(inner, i);
    if ((ct === 0n)) {
      return acr_tls__tlsStripInner(inner, al_wrap((i - 1n)));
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
/** @param {AcrTls__TLSRecord} rec @param {string} key @param {string} iv @param {AcrTls__Word64} seq @returns {([bigint, string] | null)} */
function acr_tls__tlsDecryptRecord(rec, key, iv, seq) {
  if (((!(al_at(rec, 0n) === 23n)) || (!al_truthy(acr_tls__tlsSeqOk(seq))))) {
    return null;
  } else {
    const inner = acr_tls__aeadDecrypt(key, acr_tls__tlsNonce(iv, seq), al_at(rec, 1n), al_at(rec, 2n));
    if (((inner === null) || (al_len(inner) > 16624n))) {
      return null;
    } else {
      return acr_tls__tlsStripInner(inner, al_wrap((al_len(inner) - 1n)));
    }
  }
}

/** Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only. */
// local
/** @param {AcrTls__TLSRecord} rec @returns {boolean} */
function acr_tls__tlsDummyCcs(rec) {
  return (al_bool((al_at(rec, 0n) === 20n)) && al_bool((al_at(al_at(rec, 2n), 0n) === 1n)));
}

/**
 * Read one handshake fragment under the current traffic keys (empty key means plaintext).
 * When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
 */
// local
/** @param {bigint} fd @param {bigint} deadline @param {string} key @param {string} iv @param {AcrTls__Word64} seq @param {boolean} allowCcs @caps !io @returns {([AcrTls__Word64, string] | null)} */
function acr_tls__tlsReadHsFragment(fd, deadline, key, iv, seq, allowCcs) {
  const rec = acr_tls__tlsReadRecord(fd, deadline);
  if ((rec === null)) {
    return null;
  } else if ((al_truthy(allowCcs) && al_truthy(acr_tls__tlsDummyCcs(rec)))) {
    return acr_tls__tlsReadHsFragment(fd, deadline, key, iv, seq, null);
  } else if (al_equal(key, "")) {
    if ((al_at(rec, 0n) === 22n)) {
      return cons(seq, al_at(rec, 2n));
    } else {
      return null;
    }
  } else {
    const dec = acr_tls__tlsDecryptRecord(rec, key, iv, seq);
    if (((!(dec === null)) && (head(dec) === 22n))) {
      return cons(acr_tls__tlsSeqNext(seq), tail(dec));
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
/** @param {bigint} fd @param {bigint} deadline @param {string} key @param {string} iv @param {AcrTls__Word64} seq @param {bigint} want @param {readonly string[]} acc @caps !io @returns {(AcrTls__TLSHandshake | null)} */
function acr_tls__tlsGatherHs(fd, deadline, key, iv, seq, want, acc) {
  const part = acr_tls__tlsReadHsFragment(fd, deadline, key, iv, seq, null);
  if ((part === null)) {
    return null;
  } else {
    const seq_2 = head(part);
    const body = tail(part);
    const n = al_len(body);
    if ((n < want)) {
      return acr_tls__tlsGatherHs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc));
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
/** @param {bigint} fd @param {bigint} deadline @param {string} key @param {string} iv @param {AcrTls__Word64} seq @param {string} buf @param {bigint} expectedType @param {boolean} allowCcs @caps !io @returns {(AcrTls__TLSHandshake | null)} */
function acr_tls__tlsReadHs(fd, deadline, key, iv, seq, buf, expectedType, allowCcs) {
  const n = al_len(buf);
  if (((n > 0n) && (!(al_at(buf, 0n) === expectedType)))) {
    return null;
  } else if ((n < 4n)) {
    const part = acr_tls__tlsReadHsFragment(fd, deadline, key, iv, seq, (al_truthy(allowCcs) ? al_bool((n === 0n)) : null));
    if ((part === null)) {
      return null;
    } else {
      return acr_tls__tlsReadHs(fd, deadline, key, iv, head(part), (buf + tail(part)), expectedType, null);
    }
  } else {
    const end = al_wrap((4n + acr_tls__u24BeAt(buf, 1n)));
    if ((end > 262144n)) {
      return null;
    } else if ((n >= end)) {
      return [al_sub(buf, 0n, end), al_sub(buf, end, n), seq];
    } else {
      return acr_tls__tlsGatherHs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf]);
    }
  }
}

/** Bound an outgoing record to at most 16 KiB of source bytes. */
// local
/** @param {string} data @param {bigint} off @returns {bigint} */
function acr_tls__tlsChunkEnd(data, off) {
  const end = al_wrap((off + 16384n));
  if ((end < al_len(data))) {
    return end;
  } else {
    return al_len(data);
  }
}

/** Send a handshake message in one or more encrypted TLS records, returning the next sequence. */
// local
/** @param {bigint} fd @param {string} key @param {string} iv @param {AcrTls__Word64} seq @param {string} msg @param {bigint} off @caps !io @returns {(AcrTls__Word64 | null)} */
function acr_tls__tlsWriteHs(fd, key, iv, seq, msg, off) {
  if ((off === al_len(msg))) {
    return seq;
  } else {
    const end = acr_tls__tlsChunkEnd(msg, off);
    if ((acr_tls__tlsWriteEnc(fd, key, iv, seq, 22n, al_sub(msg, off, end)) === null)) {
      return null;
    } else {
      return acr_tls__tlsWriteHs(fd, key, iv, acr_tls__tlsSeqNext(seq), msg, end);
    }
  }
}

/** Close an unsuccessful handshake exactly once and return failure to its owner. */
// local
/** @template R @param {bigint} fd @caps !io @returns {(R | null)} */
function acr_tls__tlsAbort(fd) {
  acrTcpClose(fd);
  return null;
}

/** Build ClientHello handshake message, omitting RFC 6066 SNI for empty or IP-literal hosts. */
// local
/** @param {string} random @param {string} pubKey @param {string} sniHost @returns {string} */
function acr_tls__tlsBuildClientHello(random, pubKey, sniHost) {
  const ciphers = (acr_tls__bytesU16Be(2n) + bytesByte(19n) + bytesByte(3n));
  const comp = (bytesByte(1n) + bytesByte(0n));
  const extVer = (acr_tls__bytesU16Be(43n) + acr_tls__bytesU16Be(3n) + bytesByte(2n) + bytesByte(3n) + bytesByte(4n));
  const extGrp = (acr_tls__bytesU16Be(10n) + acr_tls__bytesU16Be(4n) + acr_tls__bytesU16Be(2n) + acr_tls__bytesU16Be(29n));
  const extSig = (acr_tls__bytesU16Be(13n) + acr_tls__bytesU16Be(8n) + acr_tls__bytesU16Be(6n) + bytesByte(8n) + bytesByte(7n) + bytesByte(4n) + bytesByte(3n) + bytesByte(8n) + bytesByte(4n));
  const ke = (acr_tls__bytesU16Be(29n) + acr_tls__bytesU16Be(32n) + pubKey);
  const extKs = (acr_tls__bytesU16Be(51n) + acr_tls__bytesU16Be(al_wrap((2n + al_len(ke)))) + acr_tls__bytesU16Be(al_len(ke)) + ke);
  const extSni = (
    ((al_len(sniHost) === 0n) || al_truthy(acr_tls__hostnameIpLiteral(sniHost)))
      ? ""
      : (() => {
        const sniE = (bytesByte(0n) + acr_tls__bytesU16Be(al_len(sniHost)) + sniHost);
        return (acr_tls__bytesU16Be(0n) + acr_tls__bytesU16Be(al_wrap((2n + al_len(sniE)))) + acr_tls__bytesU16Be(al_len(sniE)) + sniE);
      })()
  );
  const exts = (extSni + extVer + extGrp + extSig + extKs);
  const chBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(0n) + ciphers + comp + acr_tls__bytesU16Be(al_len(exts)) + exts);
  return (bytesByte(1n) + acr_tls__bytesU24Be(al_len(chBody)) + chBody);
}

/** Build ServerHello handshake message. */
// local
/** @param {string} random @param {string} pubKey @param {string} sessionId @returns {string} */
function acr_tls__tlsBuildServerHello(random, pubKey, sessionId) {
  const extVer = (acr_tls__bytesU16Be(43n) + acr_tls__bytesU16Be(2n) + bytesByte(3n) + bytesByte(4n));
  const extKs = (acr_tls__bytesU16Be(51n) + acr_tls__bytesU16Be(36n) + acr_tls__bytesU16Be(29n) + acr_tls__bytesU16Be(32n) + pubKey);
  const exts = (extVer + extKs);
  const shBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(al_len(sessionId)) + sessionId + bytesByte(19n) + bytesByte(3n) + bytesByte(0n) + acr_tls__bytesU16Be(al_len(exts)) + exts);
  return (bytesByte(2n) + acr_tls__bytesU24Be(al_len(shBody)) + shBody);
}

/** Parse a vector of TLS extensions into a duplicate-free map of its raw contents. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {ReadonlyMap<bigint, string>} out @returns {(ReadonlyMap<bigint, string> | null)} */
function acr_tls__tlsExtensions(s, off, end, out) {
  if ((off === end)) {
    return out;
  } else if ((al_wrap((off + 4n)) > end)) {
    return null;
  } else {
    const tag = acr_tls__u16BeAt(s, off);
    const start = al_wrap((off + 4n));
    const next = al_wrap((start + acr_tls__u16BeAt(s, al_wrap((off + 2n)))));
    if (((next > end) || out.has(tag))) {
      return null;
    } else {
      return acr_tls__tlsExtensions(s, next, end, mapPut(out, tag, al_sub(s, start, next)));
    }
  }
}

/** Read the extension vector only when it consumes the remainder of the enclosing message. */
// local
/** @param {string} s @param {bigint} off @returns {(ReadonlyMap<bigint, string> | null)} */
function acr_tls__tlsExtAt(s, off) {
  const start = al_wrap((off + 2n));
  if (((start > al_len(s)) || (!(acr_tls__u16BeAt(s, off) === al_wrap((al_len(s) - start)))))) {
    return null;
  } else {
    return acr_tls__tlsExtensions(s, start, al_len(s), new Map());
  }
}

/** Scan aligned big-endian identifiers in a vector that has already been bounds checked. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {bigint} code @returns {boolean} */
function acr_tls__tlsU16Member(s, off, end, code) {
  return (
    (off < end)
      ? (
        (acr_tls__u16BeAt(s, off) === code)
          ? true
          : acr_tls__tlsU16Member(s, al_wrap((off + 2n)), end, code)
      )
      : null
  );
}

/** Validate a one- or two-byte length prefixed vector of identifiers and check membership. */
// local
/** @param {string} wire @param {bigint} prefix @param {bigint} id @returns {boolean} */
function acr_tls__tlsIdOffered(wire, prefix, id) {
  const n = al_len(wire);
  return (
    (n >= al_wrap((prefix + 2n)))
      ? (
        ((al_wrap((n - prefix)) & 1n) === 0n)
          ? (
            (((prefix === 1n) ? al_at(wire, 0n) : acr_tls__u16BeAt(wire, 0n)) === al_wrap((n - prefix)))
              ? acr_tls__tlsU16Member(wire, prefix, n, id)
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
/** @param {string} s @param {bigint} off @param {string} pub @param {ReadonlyMap<bigint, boolean>} seen @returns {(string | null)} */
function acr_tls__tlsChShare(s, off, pub, seen) {
  const end = al_len(s);
  const start = al_wrap((off + 4n));
  if ((off === end)) {
    return pub;
  } else if ((start > end)) {
    return null;
  } else {
    const group = acr_tls__u16BeAt(s, off);
    const n = acr_tls__u16BeAt(s, al_wrap((off + 2n)));
    const next = al_wrap((start + n));
    if (((next > end) || (n === 0n) || seen.has(group) || ((group === 29n) && (!(n === 32n))))) {
      return null;
    } else {
      return acr_tls__tlsChShare(s, next, ((group === 29n) ? al_sub(s, start, next) : pub), mapPut(seen, group, true));
    }
  }
}

/**
 * Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
 * The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
 */
// local
/** @param {string} ch @returns {([string, string] | null)} */
function acr_tls__tlsParseClientHello(ch) {
  if (((al_len(ch) < 45n) || (!(acr_tls__u16BeAt(ch, 4n) === 771n)))) {
    return null;
  } else {
    const sidLen = al_at(ch, 38n);
    const off = al_wrap((39n + sidLen));
    const csStart = al_wrap((off + 2n));
    if (((sidLen > 32n) || (csStart > al_len(ch)))) {
      return null;
    } else {
      const csLen = acr_tls__u16BeAt(ch, off);
      const cm = al_wrap((csStart + csLen));
      if (((csLen < 2n) ||
        ((csLen & 1n) === 1n) ||
        (al_wrap((cm + 4n)) > al_len(ch)) ||
        (!(al_truthy(acr_tls__tlsU16Member(ch, csStart, cm, 4867n)))) ||
        (!(acr_tls__u16BeAt(ch, cm) === 256n)))) {
        return null;
      } else {
        const ext = acr_tls__tlsExtAt(ch, al_wrap((cm + 2n)));
        if (((ext === null) ||
          (!(al_truthy(acr_tls__tlsIdOffered(al_map_get_or(ext, 43n, ""), 1n, 772n)))) ||
          (!(al_truthy(acr_tls__tlsIdOffered(al_map_get_or(ext, 10n, ""), 2n, 29n)))) ||
          (!(al_truthy(acr_tls__tlsIdOffered(al_map_get_or(ext, 13n, ""), 2n, 2055n)))))) {
          return null;
        } else {
          const shares = al_map_get_or(ext, 51n, "");
          const pub = (
            ((al_len(shares) >= 2n) && (acr_tls__u16BeAt(shares, 0n) === al_wrap((al_len(shares) - 2n))))
              ? acr_tls__tlsChShare(shares, 2n, "", new Map())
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
/** @returns {string} */
function acr_tls__tlsHrrRandom() {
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
/** @param {string} sessionId @returns {string} */
function acr_tls__tlsBuildHrr(sessionId) {
  const exts = (acr_tls__bytesU16Be(43n) + acr_tls__bytesU16Be(2n) + acr_tls__bytesU16Be(772n) + acr_tls__bytesU16Be(51n) + acr_tls__bytesU16Be(2n) + acr_tls__bytesU16Be(29n));
  const body = (acr_tls__bytesU16Be(771n) + acr_tls__tlsHrrRandom() + bytesByte(al_len(sessionId)) + sessionId + acr_tls__bytesU16Be(4867n) + bytesByte(0n) + acr_tls__bytesU16Be(al_len(exts)) + exts);
  return (bytesByte(2n) + acr_tls__bytesU24Be(al_len(body)) + body);
}

/** Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels. */
// local
/** @param {string} sh @returns {boolean} */
function acr_tls__tlsShRandomOk(sh) {
  const rand = al_sub(sh, 6n, 38n);
  const tail8 = al_sub(sh, 30n, 38n);
  return (
    al_bool((!(al_equal(rand, acr_tls__tlsHrrRandom())))) &&
    (
      al_bool((!(al_equal(tail8, ("DOWNGRD" + bytesByte(1n)))))) &&
      al_bool((!(al_equal(tail8, ("DOWNGRD" + bytesByte(0n))))))
    )
  );
}

/** Require the offered TLS version, cipher, group, and valid random; this client sent an empty legacy session ID. */
// local
/** @param {string} sh @returns {(string | null)} */
function acr_tls__tlsParseServerHello(sh) {
  if (((al_len(sh) < 44n) ||
    (!(acr_tls__u16BeAt(sh, 4n) === 771n)) ||
    (!(al_at(sh, 38n) === 0n)) ||
    (!(acr_tls__u16BeAt(sh, 39n) === 4867n)) ||
    (!(al_at(sh, 41n) === 0n)) ||
    (!al_truthy(acr_tls__tlsShRandomOk(sh))))) {
    return null;
  } else {
    const ext = acr_tls__tlsExtAt(sh, 42n);
    if (((ext === null) ||
      (!(al_len(ext) === 2n)) ||
      (!(al_equal(al_map_get_or(ext, 43n, ""), acr_tls__bytesU16Be(772n)))))) {
      return null;
    } else {
      const share = al_map_get_or(ext, 51n, "");
      if (((al_len(share) === 36n) &&
        (acr_tls__u16BeAt(share, 0n) === 29n) &&
        (acr_tls__u16BeAt(share, 2n) === 32n))) {
        return al_sub(share, 4n, 36n);
      } else {
        return null;
      }
    }
  }
}

/** Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes. */
// local
/** @param {string} priv @param {string} peer @returns {(string | null)} */
function acr_tls__tlsSharedSecret(priv, peer) {
  const shared = acr_tls__x25519Scalarmult(priv, peer);
  if (al_truthy(acr_tls__bytesCtEq(shared, acr_tls__zeroKey()))) {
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
/** @returns {boolean} */
function acr_tls__acrTlsSelfCheck() {
  const last = acr_tls__makeWord64(4294967295n, 4294967294n);
  const spent = acr_tls__tlsSeqNext(last);
  const carry = acr_tls__tlsSeqNext(acr_tls__makeWord64(0n, 4294967295n));
  const pad = (bytesByte(0n) + "abc" + bytesByte(23n) + acr_tls__zeroBytes(5n));
  const inner = acr_tls__tlsStripInner(pad, al_wrap((al_len(pad) - 1n)));
  const full = acr_tls__tlsStripInner((acr_tls__zeroBytes(16384n) + bytesByte(23n) + acr_tls__zeroBytes(239n)), 16623n);
  const priv = ("abcd" + acr_tls__zeroBytes(28n));
  return (
    al_truthy(acr_tls__tlsRecordHeaderOk(acr_tls__tlsHeader(22n, 16384n)))
      ? (
        (!(al_truthy(acr_tls__tlsRecordHeaderOk(acr_tls__tlsHeader(22n, 16385n)))))
          ? (
            al_truthy(acr_tls__tlsRecordHeaderOk(acr_tls__tlsHeader(23n, 16640n)))
              ? (
                (!(al_truthy(acr_tls__tlsRecordHeaderOk(acr_tls__tlsHeader(23n, 16641n)))))
                  ? (
                    (!(al_truthy(acr_tls__tlsRecordHeaderOk(acr_tls__tlsHeader(23n, 16n)))))
                      ? (
                        al_truthy(acr_tls__tlsSeqOk(last))
                          ? (
                            (!al_truthy(acr_tls__tlsSeqOk(spent)))
                              ? (
                                al_equal(acr_tls__word64Be(carry), (acr_tls__bytesU32Be(1n) + acr_tls__bytesU32Be(0n)))
                                  ? (
                                    (!(inner === null))
                                      ? (
                                        (head(inner) === 23n)
                                          ? (
                                            al_equal(tail(inner), (bytesByte(0n) + "abc"))
                                              ? (
                                                (acr_tls__tlsStripInner(acr_tls__zeroBytes(16n), 15n) === null)
                                                  ? (
                                                    (acr_tls__tlsStripInner(bytesByte(20n), 0n) === null)
                                                      ? (
                                                        (!(full === null))
                                                          ? (
                                                            (head(full) === 23n)
                                                              ? (
                                                                (al_len(tail(full)) === 16384n)
                                                                  ? (
                                                                    (acr_tls__tlsStripInner((acr_tls__zeroBytes(16385n) + bytesByte(23n)), 16385n) === null)
                                                                      ? (
                                                                        (acr_tls__tlsSharedSecret(priv, acr_tls__zeroKey()) === null)
                                                                          ? (
                                                                            (acr_tls__tlsSharedSecret(priv, (bytesByte(1n) + acr_tls__zeroBytes(31n))) === null)
                                                                              ? (
                                                                                al_equal(acr_tls__tlsHrrRandom(), sha256("HelloRetryRequest"))
                                                                                  ? (
                                                                                    al_truthy(acr_tls__edWindowSelfCheck())
                                                                                      ? (
                                                                                        al_truthy(acr_tls__tlsPostHsSelfCheck())
                                                                                          ? (al_truthy(acr_tls__httpsSelfCheck()) ? acr_tls__tlsCertMsgSelfCheck() : null)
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
/** @param {string} der @param {string} ext @returns {string} */
function acr_tls__tlsCertMsgFixture(der, ext) {
  const entry = (acr_tls__bytesU24Be(al_len(der)) + der + acr_tls__bytesU16Be(al_len(ext)) + ext);
  const body = (bytesByte(0n) + acr_tls__bytesU24Be(al_len(entry)) + entry);
  return (bytesByte(11n) + acr_tls__bytesU24Be(al_len(body)) + body);
}

/** A Certificate entry may not carry extensions this client never requested; an empty vector is accepted. */
// local
/** @returns {boolean} */
function acr_tls__tlsCertMsgSelfCheck() {
  const der = (bytesByte(48n) + bytesByte(1n) + bytesByte(0n));
  return (
    al_equal(acr_tls__tlsExtractLeafCert(acr_tls__tlsCertMsgFixture(der, "")), der) &&
    (
      al_bool((acr_tls__tlsExtractLeafCert(acr_tls__tlsCertMsgFixture(der, (acr_tls__bytesU16Be(18n) + acr_tls__bytesU16Be(0n)))) === null)) &&
      al_bool((acr_tls__tlsExtractCertChain(acr_tls__tlsCertMsgFixture(der, (acr_tls__bytesU16Be(5n) + acr_tls__bytesU16Be(0n)))) === null))
    )
  );
}

/** Build EncryptedExtensions (empty). */
// local
/** @returns {string} */
function acr_tls__tlsBuildEe() {
  const body = acr_tls__bytesU16Be(0n);
  return (bytesByte(8n) + acr_tls__bytesU24Be(al_len(body)) + body);
}

/** Build Certificate message. */
// local
/** @param {string} certDer @returns {string} */
function acr_tls__tlsBuildCert(certDer) {
  const entry = (acr_tls__bytesU24Be(al_len(certDer)) + certDer + acr_tls__bytesU16Be(0n));
  const clist = (bytesByte(0n) + acr_tls__bytesU24Be(al_len(entry)) + entry);
  return (bytesByte(11n) + acr_tls__bytesU24Be(al_len(clist)) + clist);
}

/** Build CertificateVerify message. */
// local
/** @param {string} seed @param {string} th @returns {string} */
function acr_tls__tlsBuildCv(seed, th) {
  const ctx = acr_tls__tlsCvContext(th);
  const sig = acr_tls__ed25519Sign(seed, ctx);
  const body = (bytesByte(8n) + bytesByte(7n) + acr_tls__bytesU16Be(al_len(sig)) + sig);
  return (bytesByte(15n) + acr_tls__bytesU24Be(al_len(body)) + body);
}

/** Build Finished message. */
// local
/** @param {string} baseKey @param {string} th @returns {string} */
function acr_tls__tlsBuildFinished(baseKey, th) {
  const verify = acr_tls__tls13FinishedVerify(baseKey, th);
  return (bytesByte(20n) + acr_tls__bytesU24Be(al_len(verify)) + verify);
}

/**
 * Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
 * Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
 * timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
 */
// local
/** @param {string} host @param {bigint} port @param {string} sni @param {string} pinPub @param {string} caPem @param {boolean} requireCa @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsConnectImpl(host, port, sni, pinPub, caPem, requireCa, timeoutMs) {
  if ((al_truthy(requireCa) &&
    ((!al_truthy(acr_tls__httpsWireAtomP(sni))) ||
      al_equal(caPem, "") ||
      (acr_tls__x509ParseRoots(acr_tls__acrTlsParsePem(caPem), null) === null)))) {
    return null;
  } else {
    const deadline = acr_tls__tlsDeadline(timeoutMs);
    const fd = acrTcpConnect(host, port, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      const priv = acr_tls__random32();
      const pub = acr_tls__x25519Base(priv);
      const ch = acr_tls__tlsBuildClientHello(acr_tls__random32(), pub, sni);
      const wr = acr_tls__tlsWriteRecord(fd, 22n, ch);
      const rec = (
        (wr === null)
          ? null
          : acr_tls__tlsReadHs(fd, deadline, "", "", acr_tls__tlsSeqZero(), "", 2n, null)
      );
      if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
        return acr_tls__tlsAbort(fd);
      } else {
        const sh = al_at(rec, 0n);
        const spub = acr_tls__tlsParseServerHello(sh);
        const shared = ((spub === null) ? null : acr_tls__tlsSharedSecret(priv, spub));
        if ((shared === null)) {
          return acr_tls__tlsAbort(fd);
        } else {
          const tr = (ch + sh);
          const hk = acr_tls__tls13DeriveHsSecrets(shared, sha256(tr));
          return acr_tls__tlsClientProcessHs(fd, hk, tr, pinPub, caPem, requireCa, sni, deadline);
        }
      }
    }
  }
}

/**
 * Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
 * Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
 */
/** @param {string} host @param {bigint} port @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnectPinned(host, port, expectedPub, timeoutMs) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return acr_tls__tlsConnectImpl(host, port, host, expectedPub, "", null, timeoutMs);
  }
}

/**
 * Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
 * Use acr-tls-connect-pinned when authenticating a specific server identity.
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnect(host, port, timeoutMs) {
  return acr_tls__tlsConnectImpl(host, port, host, "", "", null, timeoutMs);
}

/**
 * Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
 * Always fails closed when the CA bundle is empty or contains no usable trust anchors.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {string} caPemOrPath @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnectCa(host, port, sni, caPemOrPath) {
  if ((!al_truthy(acr_tls__httpsWireAtomP(sni)))) {
    return null;
  } else {
    const pem = acr_tls__x509LoadCaArgument(caPemOrPath);
    return acr_tls__tlsConnectImpl(host, port, sni, "", pem, true, 15000n);
  }
}

/** Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @returns {(readonly bigint[] | null)} */
function acr_tls__derReadTlv(buf, off, end) {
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
/** @param {string} buf @param {bigint} off @param {bigint} end @param {bigint} n @returns {bigint} */
function acr_tls__derSkipN(buf, off, end, n) {
  if ((n <= 0n)) {
    return off;
  } else {
    const tlv = acr_tls__derReadTlv(buf, off, end);
    if ((tlv === null)) {
      return -1n;
    } else {
      return acr_tls__derSkipN(buf, nth(3n, tlv), end, al_wrap((n - 1n)));
    }
  }
}

/** Public-key material decoded from SubjectPublicKeyInfo. */
class AcrTls__X509PublicKey {
  constructor(kind, key, exponent) {
    this.kind = kind;
    this.key = key;
    this.exponent = exponent;
    Object.freeze(this);
  }
}

/** Parsed extension state accumulated while walking an Extensions sequence. */
class AcrTls__X509Extensions {
  constructor(sanDnsNames, sanIpNames, sanPresent, isCa, pathLen, keyUsagePresent, keyCertSign, digitalSignature, ekuServerAuth) {
    this.sanDnsNames = sanDnsNames;
    this.sanIpNames = sanIpNames;
    this.sanPresent = sanPresent;
    this.isCa = isCa;
    this.pathLen = pathLen;
    this.keyUsagePresent = keyUsagePresent;
    this.keyCertSign = keyCertSign;
    this.digitalSignature = digitalSignature;
    this.ekuServerAuth = ekuServerAuth;
    Object.freeze(this);
  }
}

/** Parsed certificate fields required by path and endpoint validation. */
class AcrTls__X509Certificate {
  constructor(der, tbs, sigAlg, signature, issuer, subject, notBefore, notAfter, commonName, sanDnsNames, sanIpNames, sanPresent, isCa, pathLen, keyUsagePresent, keyCertSign, digitalSignature, ekuServerAuth, publicKey) {
    this.der = der;
    this.tbs = tbs;
    this.sigAlg = sigAlg;
    this.signature = signature;
    this.issuer = issuer;
    this.subject = subject;
    this.notBefore = notBefore;
    this.notAfter = notAfter;
    this.commonName = commonName;
    this.sanDnsNames = sanDnsNames;
    this.sanIpNames = sanIpNames;
    this.sanPresent = sanPresent;
    this.isCa = isCa;
    this.pathLen = pathLen;
    this.keyUsagePresent = keyUsagePresent;
    this.keyCertSign = keyCertSign;
    this.digitalSignature = digitalSignature;
    this.ekuServerAuth = ekuServerAuth;
    this.publicKey = publicKey;
    Object.freeze(this);
  }
}

/** Compare an OID value against its compact DER value octets. */
// local
/** @param {string} buf @param {readonly bigint[]} tlv @param {string} value @returns {boolean} */
function acr_tls__derOidEqual(buf, tlv, value) {
  return (al_bool((nth(0n, tlv) === 6n)) && al_equal(al_sub(buf, nth(1n, tlv), nth(2n, tlv)), value));
}

/** Map supported X.509 signature OIDs to internal names. */
// local
/** @param {string} buf @param {readonly bigint[]} alg @returns {(string | null)} */
function acr_tls__x509SignatureKind(buf, alg) {
  const oid = acr_tls__derReadTlv(buf, nth(1n, alg), nth(2n, alg));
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
/** @param {string} buf @param {bigint} off @param {bigint} end @param {bigint} v @returns {(bigint | null)} */
function acr_tls__derSmallUintLoop(buf, off, end, v) {
  if ((off === end)) {
    return v;
  } else if ((v > 4503599627370495n)) {
    return null;
  } else {
    return acr_tls__derSmallUintLoop(buf, al_wrap((off + 1n)), end, al_wrap((al_wrap((v * 256n)) + al_at(buf, off))));
  }
}

/** Decode one canonical DER INTEGER used for exponents and path lengths. */
// local
/** @param {string} buf @param {readonly bigint[]} tlv @returns {(bigint | null)} */
function acr_tls__derUnsignedValue(buf, tlv) {
  const start = nth(1n, tlv);
  const end = nth(2n, tlv);
  const n = al_wrap((end - start));
  if (((!(nth(0n, tlv) === 2n)) ||
    (n === 0n) ||
    (!((al_at(buf, start) & 128n) === 0n)) ||
    ((n > 1n) && (al_at(buf, start) === 0n) && ((al_at(buf, al_wrap((start + 1n))) & 128n) === 0n)))) {
    return null;
  } else {
    return acr_tls__derSmallUintLoop(buf, start, end, 0n);
  }
}

/** Decode Ed25519, P-256 or RSA SubjectPublicKeyInfo. */
// local
/** @param {string} buf @param {readonly bigint[]} spki @returns {(AcrTls__X509PublicKey | null)} */
function acr_tls__x509ParseSpki(buf, spki) {
  const alg = acr_tls__derReadTlv(buf, nth(1n, spki), nth(2n, spki));
  const bits = ((alg === null) ? null : acr_tls__derReadTlv(buf, nth(3n, alg), nth(2n, spki)));
  if (((alg === null) ||
    (bits === null) ||
    (!(nth(0n, alg) === 48n)) ||
    (!(nth(0n, bits) === 3n)) ||
    (nth(2n, bits) <= nth(1n, bits)) ||
    (!(al_at(buf, nth(1n, bits)) === 0n)) ||
    (!(nth(3n, bits) === nth(2n, spki))))) {
    return null;
  } else {
    const oid = acr_tls__derReadTlv(buf, nth(1n, alg), nth(2n, alg));
    const key = al_sub(buf, al_wrap((nth(1n, bits) + 1n)), nth(2n, bits));
    if ((oid === null)) {
      return null;
    } else {
      const ov = al_sub(buf, nth(1n, oid), nth(2n, oid));
      if (al_equal(ov, (bytesByte(43n) + bytesByte(101n) + bytesByte(112n)))) {
        if (((al_len(key) === 32n) && (nth(3n, oid) === nth(2n, alg)))) {
          return acr_tls__makeX509publickey(sym("ed25519"), key, 0n);
        } else {
          return null;
        }
      } else if (al_equal(ov, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(2n) + bytesByte(1n)))) {
        const curve = acr_tls__derReadTlv(buf, nth(3n, oid), nth(2n, alg));
        if (((!(curve === null)) &&
          al_truthy(acr_tls__derOidEqual(buf, curve, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(206n) + bytesByte(61n) + bytesByte(3n) + bytesByte(1n) + bytesByte(7n)))) &&
          (!(acr_tls__p256DecodePublic(key) === null)))) {
          return acr_tls__makeX509publickey(sym("p256"), key, 0n);
        } else {
          return null;
        }
      } else if (al_equal(ov, (bytesByte(42n) + bytesByte(134n) + bytesByte(72n) + bytesByte(134n) + bytesByte(247n) + bytesByte(13n) + bytesByte(1n) + bytesByte(1n) + bytesByte(1n)))) {
        return acr_tls__x509ParseRsaKey(key);
      } else {
        return null;
      }
    }
  }
}

/** Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string. */
// local
/** @param {string} wire @returns {(AcrTls__X509PublicKey | null)} */
function acr_tls__x509ParseRsaKey(wire) {
  const seq = acr_tls__derReadTlv(wire, 0n, al_len(wire));
  if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === al_len(wire))))) {
    return null;
  } else {
    const nt = acr_tls__derReadTlv(wire, nth(1n, seq), nth(2n, seq));
    const et = ((nt === null) ? null : acr_tls__derReadTlv(wire, nth(3n, nt), nth(2n, seq)));
    if (((nt === null) || (et === null) || (!(nth(3n, et) === nth(2n, seq))))) {
      return null;
    } else {
      const e = acr_tls__derUnsignedValue(wire, et);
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
        return acr_tls__makeX509publickey(sym("rsa"), al_sub(wire, nStart_2, nth(2n, nt)), e);
      }
    }
  }
}

/** Parse two decimal digits at a fixed offset, returning -1 on malformed input. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_tls__decimal2(s, off) {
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
/** @param {bigint} year @returns {boolean} */
function acr_tls__leapYear(year) {
  return (
    al_bool((al_mod(year, 400n) === 0n)) ||
    (al_bool((!(al_mod(year, 100n) === 0n))) && al_bool((al_mod(year, 4n) === 0n)))
  );
}

/** Count complete days before a year from the Unix epoch. */
// local
/** @param {bigint} year @param {bigint} cur @param {bigint} days @returns {bigint} */
function acr_tls__daysBeforeYear(year, cur, days) {
  if ((cur >= year)) {
    return days;
  } else {
    return acr_tls__daysBeforeYear(year, al_wrap((cur + 1n)), al_wrap((days + (al_truthy(acr_tls__leapYear(cur)) ? 366n : 365n))));
  }
}

/** Days in one Gregorian month. */
// local
/** @param {bigint} year @param {bigint} month @returns {bigint} */
function acr_tls__monthDays(year, month) {
  if (((month === 1n) ||
    (month === 3n) ||
    (month === 5n) ||
    (month === 7n) ||
    (month === 8n) ||
    (month === 10n) ||
    (month === 12n))) {
    return 31n;
  } else if ((month === 2n)) {
    if (al_truthy(acr_tls__leapYear(year))) {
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
/** @param {bigint} year @param {bigint} month @param {bigint} cur @param {bigint} days @returns {bigint} */
function acr_tls__daysBeforeMonth(year, month, cur, days) {
  if ((cur >= month)) {
    return days;
  } else {
    return acr_tls__daysBeforeMonth(year, month, al_wrap((cur + 1n)), al_wrap((days + acr_tls__monthDays(year, cur))));
  }
}

/** Convert a validated UTC calendar tuple to Unix seconds. */
// local
/** @param {bigint} year @param {bigint} month @param {bigint} day @param {bigint} hour @param {bigint} minute @param {bigint} second @returns {bigint} */
function acr_tls__calendarToEpoch(year, month, day, hour, minute, second) {
  if (((year < 1970n) ||
    (year > 9999n) ||
    (month < 1n) ||
    (month > 12n) ||
    (day < 1n) ||
    (day > acr_tls__monthDays(year, month)) ||
    (hour < 0n) ||
    (hour > 23n) ||
    (minute < 0n) ||
    (minute > 59n) ||
    (second < 0n) ||
    (second > 59n))) {
    return -1n;
  } else {
    return al_wrap((al_wrap((al_wrap((acr_tls__daysBeforeYear(year, 1970n, 0n) + al_wrap((acr_tls__daysBeforeMonth(year, month, 1n, 0n) + al_wrap((day - 1n)))))) * 86400n)) + al_wrap((al_wrap((hour * 3600n)) + al_wrap((al_wrap((minute * 60n)) + second))))));
  }
}

/** Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years. */
// local
/** @param {string} buf @param {readonly bigint[]} tlv @returns {bigint} */
function acr_tls__x509Time(buf, tlv) {
  const s = al_sub(buf, nth(1n, tlv), nth(2n, tlv));
  const tag = nth(0n, tlv);
  const general = al_bool((tag === 24n));
  const want = (al_truthy(general) ? 15n : 13n);
  if (((!(al_truthy(general) || (tag === 23n))) ||
    (!(al_len(s) === want)) ||
    (!(al_at(s, al_wrap((want - 1n))) === 90n)))) {
    return -1n;
  } else {
    const yy = acr_tls__decimal2(s, 0n);
    const ylo = (al_truthy(general) ? acr_tls__decimal2(s, 2n) : 0n);
    if (((yy < 0n) || (ylo < 0n))) {
      return -1n;
    } else {
      const year = (al_truthy(general) ? al_wrap((al_wrap((yy * 100n)) + ylo)) : ((yy >= 50n) ? al_wrap((1900n + yy)) : al_wrap((2000n + yy))));
      const off = (al_truthy(general) ? 4n : 2n);
      return acr_tls__calendarToEpoch(year, acr_tls__decimal2(s, off), acr_tls__decimal2(s, al_wrap((off + 2n))), acr_tls__decimal2(s, al_wrap((off + 4n))), acr_tls__decimal2(s, al_wrap((off + 6n))), acr_tls__decimal2(s, al_wrap((off + 8n))));
    }
  }
}

/** Extract the first commonName value from a Name. */
// local
/** @param {string} buf @param {readonly bigint[]} name @param {bigint} off @returns {string} */
function acr_tls__x509NameCn(buf, name, off) {
  if ((off >= nth(2n, name))) {
    return "";
  } else {
    const setv = acr_tls__derReadTlv(buf, off, nth(2n, name));
    if (((setv === null) || (!(nth(0n, setv) === 49n)))) {
      return "";
    } else {
      const seq = acr_tls__derReadTlv(buf, nth(1n, setv), nth(2n, setv));
      if (((seq === null) || (!(nth(0n, seq) === 48n)))) {
        return acr_tls__x509NameCn(buf, name, nth(3n, setv));
      } else {
        const oid = acr_tls__derReadTlv(buf, nth(1n, seq), nth(2n, seq));
        const val = ((oid === null) ? null : acr_tls__derReadTlv(buf, nth(3n, oid), nth(2n, seq)));
        if (((!(oid === null)) &&
          (!(val === null)) &&
          al_truthy(acr_tls__derOidEqual(buf, oid, (bytesByte(85n) + bytesByte(4n) + bytesByte(3n)))))) {
          return al_sub(buf, nth(1n, val), nth(2n, val));
        } else {
          return acr_tls__x509NameCn(buf, name, nth(3n, setv));
        }
      }
    }
  }
}

/** Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature, EKU. */
// local
/** @returns {AcrTls__X509Extensions} */
function acr_tls__x509ExtensionDefaults() {
  return acr_tls__makeX509extensions(null, null, null, null, -1n, null, null, null, true);
}

/** Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @param {readonly string[]} dnsAcc @param {readonly string[]} ipAcc @returns {([readonly string[], readonly string[]] | null)} */
function acr_tls__x509SanLoop(buf, off, end, dnsAcc, ipAcc) {
  if ((off === end)) {
    return cons(reverse(dnsAcc), reverse(ipAcc));
  } else {
    const name = acr_tls__derReadTlv(buf, off, end);
    if ((name === null)) {
      return null;
    } else if ((nth(0n, name) === 130n)) {
      return acr_tls__x509SanLoop(buf, nth(3n, name), end, cons(al_sub(buf, nth(1n, name), nth(2n, name)), dnsAcc), ipAcc);
    } else if ((nth(0n, name) === 135n)) {
      const n = al_wrap((nth(2n, name) - nth(1n, name)));
      if ((n === 4n)) {
        return acr_tls__x509SanLoop(buf, nth(3n, name), end, dnsAcc, cons(
          (String(al_at(buf, nth(1n, name))) + "." + String(al_at(buf, al_wrap((nth(1n, name) + 1n)))) + "." + String(al_at(buf, al_wrap((nth(1n, name) + 2n)))) + "." + String(al_at(buf, al_wrap((nth(1n, name) + 3n))))),
          ipAcc
        ));
      } else if ((n === 16n)) {
        return acr_tls__x509SanLoop(buf, nth(3n, name), end, dnsAcc, cons(acr_tls__formatIpv6Hex(al_sub(buf, nth(1n, name), nth(2n, name)), 0n, null), ipAcc));
      } else {
        return null;
      }
    } else {
      return acr_tls__x509SanLoop(buf, nth(3n, name), end, dnsAcc, ipAcc);
    }
  }
}

/** Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @param {boolean} atStart @returns {boolean} */
function acr_tls__derOidValidLoop(buf, off, end, atStart) {
  if ((off >= end)) {
    return atStart;
  } else {
    const b = al_at(buf, off);
    if ((al_truthy(atStart) && (b === 128n))) {
      return null;
    } else if ((b >= 128n)) {
      return acr_tls__derOidValidLoop(buf, al_wrap((off + 1n)), end, null);
    } else {
      return acr_tls__derOidValidLoop(buf, al_wrap((off + 1n)), end, true);
    }
  }
}

/** Validate all EKU OID TLVs in a SEQUENCE and return (cons t has-server-auth), or nil on malformed DER. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @param {boolean} found @returns {([boolean, boolean] | null)} */
function acr_tls__x509EkuWalk(buf, off, end, found) {
  if ((off >= end)) {
    return cons(true, found);
  } else {
    const tlv = acr_tls__derReadTlv(buf, off, end);
    if (((tlv === null) ||
      (!(nth(0n, tlv) === 6n)) ||
      (nth(1n, tlv) >= nth(2n, tlv)) ||
      (!(al_truthy(acr_tls__derOidValidLoop(buf, nth(1n, tlv), nth(2n, tlv), true)))))) {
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
      return acr_tls__x509EkuWalk(buf, nth(3n, tlv), end, hit);
    }
  }
}

/** Apply one recognized X.509 extension to the path-validation state. */
// local
/** @param {string} buf @param {readonly bigint[]} ext @param {AcrTls__X509Extensions} state @returns {(AcrTls__X509Extensions | null)} */
function acr_tls__x509ApplyExtension(buf, ext, state) {
  const oid = acr_tls__derReadTlv(buf, nth(1n, ext), nth(2n, ext));
  const next0 = ((oid === null) ? null : acr_tls__derReadTlv(buf, nth(3n, oid), nth(2n, ext)));
  const critical = (al_bool((!(next0 === null))) && al_bool((nth(0n, next0) === 1n)));
  const value = (al_truthy(critical) ? acr_tls__derReadTlv(buf, nth(3n, next0), nth(2n, ext)) : next0);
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
      const seq = acr_tls__derReadTlv(buf, innerStart, innerEnd);
      if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === innerEnd)))) {
        return null;
      } else {
        const parsed = acr_tls__x509SanLoop(buf, nth(1n, seq), nth(2n, seq), null, null);
        if ((parsed === null)) {
          return null;
        } else {
          return acr_tls__makeX509extensions(
            head(parsed),
            tail(parsed),
            true,
            acr_tls__x509extensionsIsCa(state),
            acr_tls__x509extensionsPathLen(state),
            acr_tls__x509extensionsKeyUsagePresent(state),
            acr_tls__x509extensionsKeyCertSign(state),
            acr_tls__x509extensionsDigitalSignature(state),
            acr_tls__x509extensionsEkuServerAuth(state)
          );
        }
      }
    } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(19n)))) {
      return acr_tls__x509ParseBasicConstraints(buf, innerStart, innerEnd, state);
    } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(30n)))) {
      return null;
    } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(15n)))) {
      const bits = acr_tls__derReadTlv(buf, innerStart, innerEnd);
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
          return acr_tls__makeX509extensions(
            acr_tls__x509extensionsSanDnsNames(state),
            acr_tls__x509extensionsSanIpNames(state),
            acr_tls__x509extensionsSanPresent(state),
            acr_tls__x509extensionsIsCa(state),
            acr_tls__x509extensionsPathLen(state),
            true,
            al_bool((!((b0 & 4n) === 0n))),
            al_bool((!((b0 & 128n) === 0n))),
            acr_tls__x509extensionsEkuServerAuth(state)
          );
        }
      }
    } else if (al_equal(ov, (bytesByte(85n) + bytesByte(29n) + bytesByte(37n)))) {
      const seq = acr_tls__derReadTlv(buf, innerStart, innerEnd);
      if (((seq === null) ||
        (!(nth(0n, seq) === 48n)) ||
        (!(nth(3n, seq) === innerEnd)) ||
        (nth(1n, seq) >= nth(2n, seq)))) {
        return null;
      } else {
        const ek = acr_tls__x509EkuWalk(buf, nth(1n, seq), nth(2n, seq), null);
        if ((ek === null)) {
          return null;
        } else {
          return acr_tls__makeX509extensions(
            acr_tls__x509extensionsSanDnsNames(state),
            acr_tls__x509extensionsSanIpNames(state),
            acr_tls__x509extensionsSanPresent(state),
            acr_tls__x509extensionsIsCa(state),
            acr_tls__x509extensionsPathLen(state),
            acr_tls__x509extensionsKeyUsagePresent(state),
            acr_tls__x509extensionsKeyCertSign(state),
            acr_tls__x509extensionsDigitalSignature(state),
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
/** @param {string} buf @param {bigint} start @param {bigint} end @param {AcrTls__X509Extensions} state @returns {(AcrTls__X509Extensions | null)} */
function acr_tls__x509ParseBasicConstraints(buf, start, end, state) {
  const seq = acr_tls__derReadTlv(buf, start, end);
  if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === end)))) {
    return null;
  } else {
    const first = ((nth(1n, seq) === nth(2n, seq)) ? null : acr_tls__derReadTlv(buf, nth(1n, seq), nth(2n, seq)));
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
    const pt = ((poff === nth(2n, seq)) ? null : acr_tls__derReadTlv(buf, poff, nth(2n, seq)));
    const pv = ((pt === null) ? -1n : acr_tls__derUnsignedValue(buf, pt));
    if ((((!(pt === null)) && (pv === null)) || ((!(pt === null)) && (!(nth(3n, pt) === nth(2n, seq)))))) {
      return null;
    } else {
      return acr_tls__makeX509extensions(
        acr_tls__x509extensionsSanDnsNames(state),
        acr_tls__x509extensionsSanIpNames(state),
        acr_tls__x509extensionsSanPresent(state),
        ca,
        ((pt === null) ? -1n : al_int(pv)),
        acr_tls__x509extensionsKeyUsagePresent(state),
        acr_tls__x509extensionsKeyCertSign(state),
        acr_tls__x509extensionsDigitalSignature(state),
        acr_tls__x509extensionsEkuServerAuth(state)
      );
    }
  }
}

/** Walk the Extensions SEQUENCE and reject duplicates. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @param {ReadonlyMap<string, boolean>} seen @param {AcrTls__X509Extensions} state @returns {(AcrTls__X509Extensions | null)} */
function acr_tls__x509ExtensionsLoop(buf, off, end, seen, state) {
  if ((off === end)) {
    return state;
  } else {
    const ext = acr_tls__derReadTlv(buf, off, end);
    if (((ext === null) || (!(nth(0n, ext) === 48n)))) {
      return null;
    } else {
      const oid = acr_tls__derReadTlv(buf, nth(1n, ext), nth(2n, ext));
      if ((oid === null)) {
        return null;
      } else {
        const ov = al_sub(buf, nth(1n, oid), nth(2n, oid));
        if (seen.has(ov)) {
          return null;
        } else {
          const next = acr_tls__x509ApplyExtension(buf, ext, state);
          if ((next === null)) {
            return null;
          } else {
            return acr_tls__x509ExtensionsLoop(buf, nth(3n, ext), end, mapPut(seen, ov, true), next);
          }
        }
      }
    }
  }
}

/** Decode the optional v3 Extensions wrapper. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @returns {(AcrTls__X509Extensions | null)} */
function acr_tls__x509ParseExtensions(buf, off, end) {
  if ((off === end)) {
    return acr_tls__x509ExtensionDefaults();
  } else {
    const wrap = acr_tls__derReadTlv(buf, off, end);
    if (((wrap === null) || (!(nth(0n, wrap) === 163n)) || (!(nth(3n, wrap) === end)))) {
      return null;
    } else {
      const seq = acr_tls__derReadTlv(buf, nth(1n, wrap), nth(2n, wrap));
      if (((seq === null) || (!(nth(0n, seq) === 48n)) || (!(nth(3n, seq) === nth(2n, wrap))))) {
        return null;
      } else {
        return acr_tls__x509ExtensionsLoop(buf, nth(1n, seq), nth(2n, seq), new Map(), acr_tls__x509ExtensionDefaults());
      }
    }
  }
}

/** Parse the X.509 fields needed for TLS authentication and path validation. */
// local
/** @param {string} der @returns {(AcrTls__X509Certificate | null)} */
function acr_tls__x509ParseCertificate(der) {
  const cert = acr_tls__derReadTlv(der, 0n, al_len(der));
  if (((cert === null) || (!(nth(0n, cert) === 48n)) || (!(nth(3n, cert) === al_len(der))))) {
    return null;
  } else {
    const tbs = acr_tls__derReadTlv(der, nth(1n, cert), nth(2n, cert));
    const outerAlg = ((tbs === null) ? null : acr_tls__derReadTlv(der, nth(3n, tbs), nth(2n, cert)));
    const sigbits = ((outerAlg === null) ? null : acr_tls__derReadTlv(der, nth(3n, outerAlg), nth(2n, cert)));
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
      const first = acr_tls__derReadTlv(der, nth(1n, tbs), nth(2n, tbs));
      const base = (((!(first === null)) && (nth(0n, first) === 160n)) ? nth(3n, first) : nth(1n, tbs));
      const serial = acr_tls__derReadTlv(der, base, nth(2n, tbs));
      const innerAlg = ((serial === null) ? null : acr_tls__derReadTlv(der, nth(3n, serial), nth(2n, tbs)));
      const issuer = ((innerAlg === null) ? null : acr_tls__derReadTlv(der, nth(3n, innerAlg), nth(2n, tbs)));
      const validity = ((issuer === null) ? null : acr_tls__derReadTlv(der, nth(3n, issuer), nth(2n, tbs)));
      const subject = ((validity === null) ? null : acr_tls__derReadTlv(der, nth(3n, validity), nth(2n, tbs)));
      const spki = ((subject === null) ? null : acr_tls__derReadTlv(der, nth(3n, subject), nth(2n, tbs)));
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
        const nb = acr_tls__derReadTlv(der, nth(1n, validity), nth(2n, validity));
        const na = ((nb === null) ? null : acr_tls__derReadTlv(der, nth(3n, nb), nth(2n, validity)));
        const key = acr_tls__x509ParseSpki(der, spki);
        const ext = acr_tls__x509ParseExtensions(der, nth(3n, spki), nth(2n, tbs));
        const kind = acr_tls__x509SignatureKind(der, outerAlg);
        const nbSec = ((nb === null) ? -1n : acr_tls__x509Time(der, nb));
        const naSec = ((na === null) ? -1n : acr_tls__x509Time(der, na));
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
          return acr_tls__makeX509certificate(
            der,
            al_sub(der, nth(1n, cert), nth(3n, tbs)),
            kind,
            al_sub(der, al_wrap((nth(1n, sigbits) + 1n)), nth(2n, sigbits)),
            al_sub(der, nth(3n, innerAlg), nth(3n, issuer)),
            al_sub(der, nth(3n, validity), nth(3n, subject)),
            nbSec,
            naSec,
            acr_tls__x509NameCn(der, subject, nth(1n, subject)),
            acr_tls__x509extensionsSanDnsNames(ext),
            acr_tls__x509extensionsSanIpNames(ext),
            acr_tls__x509extensionsSanPresent(ext),
            acr_tls__x509extensionsIsCa(ext),
            acr_tls__x509extensionsPathLen(ext),
            acr_tls__x509extensionsKeyUsagePresent(ext),
            acr_tls__x509extensionsKeyCertSign(ext),
            acr_tls__x509extensionsDigitalSignature(ext),
            acr_tls__x509extensionsEkuServerAuth(ext),
            key
          );
        }
      }
    }
  }
}

/** Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo. */
// local
/** @param {string} certDer @returns {(string | null)} */
function acr_tls__tlsExtractCertEd25519Pub(certDer) {
  const n = al_len(certDer);
  const cTlv = acr_tls__derReadTlv(certDer, 0n, n);
  if (((cTlv === null) || (!(nth(0n, cTlv) === 48n)) || (!(nth(3n, cTlv) === n)))) {
    return null;
  } else {
    const tbs = acr_tls__derReadTlv(certDer, nth(1n, cTlv), nth(2n, cTlv));
    if (((tbs === null) || (!(nth(0n, tbs) === 48n)))) {
      return null;
    } else {
      const tstart = nth(1n, tbs);
      const tend = nth(2n, tbs);
      const first = acr_tls__derReadTlv(certDer, tstart, tend);
      if ((first === null)) {
        return null;
      } else {
        const afterVer = ((nth(0n, first) === 160n) ? nth(3n, first) : tstart);
        const spkiOff = acr_tls__derSkipN(certDer, afterVer, tend, 5n);
        if ((spkiOff < 0n)) {
          return null;
        } else {
          const spki = acr_tls__derReadTlv(certDer, spkiOff, tend);
          if (((spki === null) || (!(nth(0n, spki) === 48n)))) {
            return null;
          } else {
            const alg = acr_tls__derReadTlv(certDer, nth(1n, spki), nth(2n, spki));
            const bs = ((alg === null) ? null : acr_tls__derReadTlv(certDer, nth(3n, alg), nth(2n, spki)));
            if (((alg === null) || (!(nth(0n, alg) === 48n)) || (bs === null) || (!(nth(0n, bs) === 3n)))) {
              return null;
            } else {
              const oidTlv = acr_tls__derReadTlv(certDer, nth(1n, alg), nth(2n, alg));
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
/** @param {string} certDer @returns {(string | null)} */
function acr_tls__acrTlsCertPubkey(certDer) {
  return acr_tls__tlsExtractCertEd25519Pub(certDer);
}

/** Parse a decimal integer beginning at off, stopping at the first nondigit. */
// local
/** @param {string} s @param {bigint} off @param {bigint} v @returns {bigint} */
function acr_tls__decimalAt(s, off, v) {
  if ((off >= al_len(s))) {
    return v;
  } else {
    const c = al_at(s, off);
    if (((c >= 48n) && (c <= 57n))) {
      return acr_tls__decimalAt(s, al_wrap((off + 1n)), al_wrap((al_wrap((v * 10n)) + al_wrap((c - 48n)))));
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
/** @caps !fs-ro @returns {bigint} */
function acr_tls__x509NowSeconds() {
  const stat = readFile("/proc/stat");
  const at = stringFind(stat, "btime ", 0n);
  const uptime = readFile("/proc/uptime");
  const procNow = (
    (at < 0n)
      ? -1n
      : al_wrap((acr_tls__decimalAt(stat, al_wrap((at + 6n)), 0n) + acr_tls__decimalAt(uptime, 0n, 0n)))
  );
  if (((procNow < 0n) || (sysStat("/sys/class/rtc/rtc0/since_epoch") === null))) {
    return procNow;
  } else {
    const rtcS = readFile("/sys/class/rtc/rtc0/since_epoch");
    if (((al_len(rtcS) > 0n) && (al_at(rtcS, 0n) >= 48n) && (al_at(rtcS, 0n) <= 57n))) {
      const rtc = acr_tls__decimalAt(rtcS, 0n, 0n);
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
/** @param {AcrTls__X509Certificate} cert @param {AcrTls__X509Certificate} issuer @returns {boolean} */
function acr_tls__x509VerifySignature(cert, issuer) {
  const key = acr_tls__x509certificatePublicKey(issuer);
  const kind = acr_tls__x509certificateSigAlg(cert);
  const msg = acr_tls__x509certificateTbs(cert);
  const sig = acr_tls__x509certificateSignature(cert);
  if ((al_eq(kind, sym("ed25519")) && al_eq(acr_tls__x509publickeyKind(key), sym("ed25519")))) {
    return acr_tls__ed25519Verify(acr_tls__x509publickeyKey(key), msg, sig);
  } else if ((al_eq(kind, sym("ecdsa-sha256")) && al_eq(acr_tls__x509publickeyKind(key), sym("p256")))) {
    return acr_tls__ecdsaP256Verify(acr_tls__x509publickeyKey(key), msg, sig);
  } else if ((al_eq(kind, sym("rsa-sha256")) && al_eq(acr_tls__x509publickeyKind(key), sym("rsa")))) {
    return acr_tls__rsaPkcs1Sha256Verify(acr_tls__x509publickeyKey(key), acr_tls__x509publickeyExponent(key), msg, sig);
  } else if ((al_eq(kind, sym("rsa-pss-sha256")) && al_eq(acr_tls__x509publickeyKind(key), sym("rsa")))) {
    return acr_tls__rsaPssSha256Verify(acr_tls__x509publickeyKey(key), acr_tls__x509publickeyExponent(key), msg, sig);
  } else {
    return null;
  }
}

/** Require current validity and CA/keyCertSign constraints for an issuing certificate. */
// local
/** @param {AcrTls__X509Certificate} cert @param {bigint} now @returns {boolean} */
function acr_tls__x509IssuerValid(cert, now) {
  return (
    (now >= acr_tls__x509certificateNotBefore(cert))
      ? (
        (now <= acr_tls__x509certificateNotAfter(cert))
          ? (
            al_truthy(acr_tls__x509certificateIsCa(cert))
              ? (
                (!al_truthy(acr_tls__x509certificateKeyUsagePresent(cert)))
                  ? true
                  : acr_tls__x509certificateKeyCertSign(cert)
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Return t if issuer is a valid CA within pathLenConstraint that verifies cert's signature. */
// local
/** @param {AcrTls__X509Certificate} cert @param {AcrTls__X509Certificate} issuer @param {bigint} now @param {bigint} caBelow @returns {boolean} */
function acr_tls__x509IssuerSignsCert(cert, issuer, now, caBelow) {
  return (
    al_equal(acr_tls__x509certificateIssuer(cert), acr_tls__x509certificateSubject(issuer))
      ? (
        al_truthy(acr_tls__x509IssuerValid(issuer, now))
          ? (
            ((acr_tls__x509certificatePathLen(issuer) < 0n) ||
              (caBelow <= acr_tls__x509certificatePathLen(issuer)))
              ? acr_tls__x509VerifySignature(cert, issuer)
              : null
          )
          : null
      )
      : null
  );
}

/** Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed. */
// local
/** @param {AcrTls__X509Certificate} cert @param {readonly AcrTls__X509Certificate[]} roots @param {bigint} now @param {bigint} caBelow @returns {boolean} */
function acr_tls__x509TryRoots(cert, roots, now, caBelow) {
  if ((roots === null)) {
    return null;
  } else if (al_truthy(acr_tls__x509IssuerSignsCert(cert, head(roots), now, caBelow))) {
    return true;
  } else {
    return acr_tls__x509TryRoots(cert, tail(roots), now, caBelow);
  }
}

/** Try every matching intermediate candidate in cands and continue path building toward roots. */
// local
/** @param {AcrTls__X509Certificate} cert @param {readonly AcrTls__X509Certificate[]} cands @param {readonly AcrTls__X509Certificate[]} allInter @param {readonly AcrTls__X509Certificate[]} roots @param {bigint} now @param {bigint} caBelow @param {bigint} depth @returns {boolean} */
function acr_tls__x509TryIntermediates(cert, cands, allInter, roots, now, caBelow, depth) {
  if ((cands === null)) {
    return null;
  } else if ((al_truthy(acr_tls__x509certificateEkuServerAuth(head(cands))) &&
    al_truthy(acr_tls__x509IssuerSignsCert(cert, head(cands), now, caBelow)) &&
    al_truthy(acr_tls__x509ValidatePathLoop(head(cands), allInter, roots, now, al_wrap((caBelow + 1n)), al_wrap((depth + 1n)))))) {
    return true;
  } else {
    return acr_tls__x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth);
  }
}

/** Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen constraints. */
// local
/** @param {AcrTls__X509Certificate} cert @param {readonly AcrTls__X509Certificate[]} intermediates @param {readonly AcrTls__X509Certificate[]} roots @param {bigint} now @param {bigint} caBelow @param {bigint} depth @returns {boolean} */
function acr_tls__x509ValidatePathLoop(cert, intermediates, roots, now, caBelow, depth) {
  if ((depth > 16n)) {
    return null;
  } else {
    return al_or(
      acr_tls__x509TryRoots(cert, roots, now, caBelow),
      () => acr_tls__x509TryIntermediates(cert, intermediates, intermediates, roots, now, caBelow, depth)
    );
  }
}

/** Require leaf digitalSignature when keyUsage is present and EKU serverAuth when EKU is present. */
// local
/** @param {AcrTls__X509Certificate} cert @returns {boolean} */
function acr_tls__x509LeafUsageOk(cert) {
  return (
    al_truthy((
      (!al_truthy(acr_tls__x509certificateKeyUsagePresent(cert)))
        ? true
        : acr_tls__x509certificateDigitalSignature(cert)
    ))
      ? acr_tls__x509certificateEkuServerAuth(cert)
      : null
  );
}

/** Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor. */
// local
/** @param {readonly AcrTls__X509Certificate[]} chain @param {readonly AcrTls__X509Certificate[]} roots @param {string} hostname @param {bigint} now @returns {boolean} */
function acr_tls__x509ValidateChain(chain, roots, hostname, now) {
  return (
    (!(chain === null))
      ? (
        (!(roots === null))
          ? (
            (now >= 0n)
              ? (() => {
                const leaf = head(chain);
                return (
                  (now >= acr_tls__x509certificateNotBefore(leaf))
                    ? (
                      (now <= acr_tls__x509certificateNotAfter(leaf))
                        ? (
                          al_truthy(acr_tls__x509LeafUsageOk(leaf))
                            ? (
                              al_truthy(acr_tls__x509EndpointMatch(hostname, acr_tls__x509certificateSanDnsNames(leaf), acr_tls__x509certificateSanIpNames(leaf), acr_tls__x509certificateCommonName(leaf), acr_tls__x509certificateSanPresent(leaf)))
                                ? acr_tls__x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n)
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
/** @param {readonly string[]} ders @param {readonly AcrTls__X509Certificate[]} acc @returns {(readonly AcrTls__X509Certificate[] | null)} */
function acr_tls__x509ParseList(ders, acc) {
  if ((ders === null)) {
    return reverse(acc);
  } else {
    const cert = acr_tls__x509ParseCertificate(head(ders));
    if ((cert === null)) {
      return null;
    } else {
      return acr_tls__x509ParseList(tail(ders), cons(cert, acc));
    }
  }
}

/** Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms. */
// local
/** @param {readonly string[]} ders @param {readonly AcrTls__X509Certificate[]} acc @returns {readonly AcrTls__X509Certificate[]} */
function acr_tls__x509ParseRoots(ders, acc) {
  if ((ders === null)) {
    return reverse(acc);
  } else {
    const cert = acr_tls__x509ParseCertificate(head(ders));
    return acr_tls__x509ParseRoots(tail(ders), ((cert === null) ? acc : cons(cert, acc)));
  }
}

/** Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path. */
// local
/** @param {string} pemOrPath @caps !fs-ro @returns {string} */
function acr_tls__x509LoadCaArgument(pemOrPath) {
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
/** @param {string} msg @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_tls__tlsCertEntriesOk(msg, i, end) {
  if ((i === end)) {
    return true;
  } else if ((al_wrap((i + 5n)) > end)) {
    return null;
  } else {
    const n = acr_tls__u24BeAt(msg, i);
    const ext = al_wrap((al_wrap((i + 3n)) + n));
    const off = al_wrap((ext + 2n));
    return (
      (n > 0n)
        ? (
          (off <= end)
            ? ((acr_tls__u16BeAt(msg, ext) === 0n) ? acr_tls__tlsCertEntriesOk(msg, off, end) : null)
            : null
        )
        : null
    );
  }
}

/** Extract leaf DER only from a well-framed server Certificate with an empty request context. */
// local
/** @param {string} msg @returns {(string | null)} */
function acr_tls__tlsExtractLeafCert(msg) {
  const n = al_len(msg);
  if (((n >= 14n) &&
    (al_at(msg, 4n) === 0n) &&
    (acr_tls__u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
    al_truthy(acr_tls__tlsCertEntriesOk(msg, 8n, n)))) {
    return al_sub(msg, 11n, al_wrap((11n + acr_tls__u24BeAt(msg, 8n))));
  } else {
    return null;
  }
}

/** Collect every DER certificate from a validated TLS Certificate list. */
// local
/** @param {string} msg @param {bigint} i @param {bigint} end @param {readonly string[]} acc @returns {readonly string[]} */
function acr_tls__tlsCertListLoop(msg, i, end, acc) {
  if ((i === end)) {
    return reverse(acc);
  } else {
    const n = acr_tls__u24BeAt(msg, i);
    const certEnd = al_wrap((al_wrap((i + 3n)) + n));
    const next = al_wrap((al_wrap((certEnd + 2n)) + acr_tls__u16BeAt(msg, certEnd)));
    return acr_tls__tlsCertListLoop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3n)), certEnd), acc));
  }
}

/** Extract a complete, nonempty DER chain from a framed TLS Certificate message. */
// local
/** @param {string} msg @returns {(readonly string[] | null)} */
function acr_tls__tlsExtractCertChain(msg) {
  const n = al_len(msg);
  if (((n >= 14n) &&
    (al_at(msg, 4n) === 0n) &&
    (acr_tls__u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
    al_truthy(acr_tls__tlsCertEntriesOk(msg, 8n, n)))) {
    const out = acr_tls__tlsCertListLoop(msg, 8n, n, null);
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
/** @param {string} thHash @returns {string} */
function acr_tls__tlsCvContext(thHash) {
  return ("                                                                " + "TLS 1.3, server CertificateVerify" + bytesByte(0n) + thHash);
}

/** Parse and verify a supported TLS 1.3 CertificateVerify signature. */
// local
/** @param {string} msg @param {AcrTls__X509PublicKey} certPub @param {string} transcript @returns {boolean} */
function acr_tls__tlsVerifyCv(msg, certPub, transcript) {
  if ((al_len(msg) < 8n)) {
    return null;
  } else {
    const scheme = acr_tls__u16BeAt(msg, 4n);
    const sigLen = acr_tls__u16BeAt(msg, 6n);
    if ((!(al_len(msg) === al_wrap((8n + sigLen))))) {
      return null;
    } else {
      const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
      const ctx = acr_tls__tlsCvContext(sha256(transcript));
      if (((scheme === 2055n) &&
        al_eq(acr_tls__x509publickeyKind(certPub), sym("ed25519")) &&
        (sigLen === 64n))) {
        return acr_tls__ed25519Verify(acr_tls__x509publickeyKey(certPub), ctx, sig);
      } else if (((scheme === 1027n) && al_eq(acr_tls__x509publickeyKind(certPub), sym("p256")))) {
        return acr_tls__ecdsaP256Verify(acr_tls__x509publickeyKey(certPub), ctx, sig);
      } else if (((scheme === 2052n) && al_eq(acr_tls__x509publickeyKind(certPub), sym("rsa")))) {
        return acr_tls__rsaPssSha256Verify(acr_tls__x509publickeyKey(certPub), acr_tls__x509publickeyExponent(certPub), ctx, sig);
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
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {string} pin @param {string} caPem @param {boolean} requireCa @param {string} sni @param {bigint} deadline @param {bigint} expected @param {AcrTls__Word64} seq @param {string} buf @param {AcrTls__X509PublicKey} pub @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientFlight(fd, hk, tr, pin, caPem, requireCa, sni, deadline, expected, seq, buf, pub) {
  const allowCcs = (
    al_bool((expected === 8n)) &&
    (
      al_bool((acr_tls__word64Hi(seq) === 0n)) &&
      (al_bool((acr_tls__word64Lo(seq) === 0n)) && al_equal(buf, ""))
    )
  );
  const part = acr_tls__tlsReadHs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allowCcs);
  if ((part === null)) {
    return acr_tls__tlsAbort(fd);
  } else {
    const msg = al_at(part, 0n);
    const rest = al_at(part, 1n);
    const next = al_at(part, 2n);
    if ((expected === 8n)) {
      const ext = acr_tls__tlsExtAt(msg, 4n);
      if (((ext === null) || (!al_truthy(acr_tls__tlsEeValid(ext))))) {
        return acr_tls__tlsAbort(fd);
      } else {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), pin, caPem, requireCa, sni, deadline, 11n, next, rest, pub);
      }
    } else if ((expected === 11n)) {
      const ders = acr_tls__tlsExtractCertChain(msg);
      const edKey = ((ders === null) ? null : acr_tls__tlsExtractCertEd25519Pub(head(ders)));
      const fastKey = ((edKey === null) ? null : acr_tls__makeX509publickey(sym("ed25519"), edKey, 0n));
      const chain = (
        (al_truthy(requireCa) || (fastKey === null))
          ? ((ders === null) ? null : acr_tls__x509ParseList(ders, null))
          : null
      );
      const leaf = ((chain === null) ? null : head(chain));
      const key = (
        (fastKey === null)
          ? ((leaf === null) ? null : acr_tls__x509certificatePublicKey(leaf))
          : fastKey
      );
      const roots = ((!al_truthy(requireCa)) ? null : acr_tls__x509ParseRoots(acr_tls__acrTlsParsePem(caPem), null));
      const trusted = (
        (!al_truthy(requireCa))
          ? true
          : (
            (!(roots === null))
              ? acr_tls__x509ValidateChain(chain, roots, sni, acr_tls__x509NowSeconds())
              : null
          )
      );
      const pinned = (
        al_equal(pin, "")
          ? true
          : (
            (!(key === null))
              ? (
                al_eq(acr_tls__x509publickeyKind(key), sym("ed25519"))
                  ? acr_tls__bytesCtEq(acr_tls__x509publickeyKey(key), pin)
                  : null
              )
              : null
          )
      );
      if (((key === null) || (!al_truthy(trusted)) || (!al_truthy(pinned)))) {
        return acr_tls__tlsAbort(fd);
      } else {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), pin, caPem, requireCa, sni, deadline, 15n, next, rest, key);
      }
    } else if ((expected === 15n)) {
      if (al_truthy(acr_tls__tlsVerifyCv(msg, pub, tr))) {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), pin, caPem, requireCa, sni, deadline, 20n, next, rest, pub);
      } else {
        return acr_tls__tlsAbort(fd);
      }
    } else if ((expected === 20n)) {
      if ((al_equal(rest, "") && al_truthy(acr_tls__tlsFinishedOk(msg, hk.get(sym("s-hs")), sha256(tr))))) {
        return acr_tls__tlsClientSendFinished(fd, hk, sha256((tr + msg)));
      } else {
        return acr_tls__tlsAbort(fd);
      }
    } else {
      return acr_tls__tlsAbort(fd);
    }
  }
}

/** This ClientHello requests only the optional SNI acknowledgement or supported group hint in EE. */
// local
/** @param {ReadonlyMap<bigint, string>} ext @returns {boolean} */
function acr_tls__tlsEeValid(ext) {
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
                  (al_bool(((n & 1n) === 0n)) && al_bool((acr_tls__u16BeAt(ids, 0n) === al_wrap((n - 2n)))))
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
/** @param {string} msg @param {string} key @param {string} th @returns {boolean} */
function acr_tls__tlsFinishedOk(msg, key, th) {
  return (
    (al_len(msg) === 36n)
      ? acr_tls__bytesCtEq(al_sub(msg, 4n, 36n), acr_tls__tls13FinishedVerify(key, th))
      : null
  );
}

/** Start the authenticated server flight with EncryptedExtensions, before accepting any certificate. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {string} pin @param {string} caPem @param {boolean} requireCa @param {string} sni @param {bigint} deadline @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientProcessHs(fd, hk, tr, pin, caPem, requireCa, sni, deadline) {
  return acr_tls__tlsClientFlight(fd, hk, tr, pin, caPem, requireCa, sni, deadline, 8n, acr_tls__tlsSeqZero(), "", acr_tls__makeX509publickey(sym("none"), "", 0n));
}

/** Install application traffic keys and secrets only after the expected Finished is verified. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} ak @param {boolean} client @returns {AcrTls__TLSConnection} */
function acr_tls__tlsAppConnection(fd, ak, client) {
  return acr_tls__makeTlsconnection(
    fd,
    client,
    ak.get(sym("c-key")),
    ak.get(sym("c-iv")),
    ak.get(sym("s-key")),
    ak.get(sym("s-iv")),
    acr_tls__tlsSeqZero(),
    acr_tls__tlsSeqZero(),
    ak.get(sym("c-ap")),
    ak.get(sym("s-ap")),
    null
  );
}

/** Send the client Finished before installing application keys. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} fh @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientSendFinished(fd, hk, fh) {
  const msg = acr_tls__tlsBuildFinished(hk.get(sym("c-hs")), fh);
  if ((acr_tls__tlsWriteEnc(fd, hk.get(sym("c-key")), hk.get(sym("c-iv")), acr_tls__tlsSeqZero(), 22n, msg) === null)) {
    return acr_tls__tlsAbort(fd);
  } else {
    return acr_tls__tlsAppConnection(fd, acr_tls__tls13DeriveAppSecrets(hk.get(sym("hs-secret")), fh), true);
  }
}

/**
 * Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
 * timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
 */
/** @param {bigint} lfd @param {string} certDer @param {string} privSeed @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsAccept(lfd, certDer, privSeed, timeoutMs) {
  const fd = acrTcpAccept(lfd, timeoutMs);
  if ((fd === null)) {
    return null;
  } else {
    return acr_tls__tlsServerHs(fd, certDer, privSeed, acr_tls__tlsDeadline(timeoutMs));
  }
}

/**
 * Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
 * supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
 */
// local
/** @param {bigint} fd @param {string} certDer @param {string} seed @param {bigint} deadline @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerHs(fd, certDer, seed, deadline) {
  const rec = acr_tls__tlsReadHs(fd, deadline, "", "", acr_tls__tlsSeqZero(), "", 1n, null);
  if (((rec === null) ||
    (!(al_equal(al_at(rec, 1n), ""))) ||
    (al_len(certDer) > 262131n) ||
    (!(al_len(seed) === 32n)))) {
    return acr_tls__tlsAbort(fd);
  } else {
    const ch = al_at(rec, 0n);
    const hello = acr_tls__tlsParseClientHello(ch);
    if ((hello === null)) {
      return acr_tls__tlsAbort(fd);
    } else if (al_equal(head(hello), "")) {
      return acr_tls__tlsServerRetry(fd, certDer, seed, deadline, ch, tail(hello));
    } else {
      return acr_tls__tlsServerHello(fd, certDer, seed, deadline, ch, hello, null);
    }
  }
}

/**
 * Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
 * X25519 share and the same session ID. The transcript restarts with message_hash(ClientHello1).
 */
// local
/** @param {bigint} fd @param {string} certDer @param {string} seed @param {bigint} deadline @param {string} ch1 @param {string} sid @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerRetry(fd, certDer, seed, deadline, ch1, sid) {
  const hrr = acr_tls__tlsBuildHrr(sid);
  const sent = (
    al_bool((!(acr_tls__tlsWriteRecord(fd, 22n, hrr) === null))) &&
    (al_equal(sid, "") || al_bool((!(acr_tls__tlsWriteRecord(fd, 20n, bytesByte(1n)) === null))))
  );
  const rec = (
    al_truthy(sent)
      ? acr_tls__tlsReadHs(fd, deadline, "", "", acr_tls__tlsSeqZero(), "", 1n, true)
      : null
  );
  if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
    return acr_tls__tlsAbort(fd);
  } else {
    const ch2 = al_at(rec, 0n);
    const hello = acr_tls__tlsParseClientHello(ch2);
    if (((hello === null) || al_equal(head(hello), "") || (!(al_equal(tail(hello), sid))))) {
      return acr_tls__tlsAbort(fd);
    } else {
      return acr_tls__tlsServerHello(fd, certDer, seed, deadline, (bytesByte(254n) + acr_tls__bytesU24Be(32n) + sha256(ch1) + hrr + ch2), hello, true);
    }
  }
}

/**
 * Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
 * retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
 */
// local
/** @param {bigint} fd @param {string} certDer @param {string} seed @param {bigint} deadline @param {string} prefix @param {[string, string]} hello @param {boolean} ccsSent @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerHello(fd, certDer, seed, deadline, prefix, hello, ccsSent) {
  const priv = acr_tls__random32();
  const shared = acr_tls__tlsSharedSecret(priv, head(hello));
  if ((shared === null)) {
    return acr_tls__tlsAbort(fd);
  } else {
    const sh = acr_tls__tlsBuildServerHello(acr_tls__random32(), acr_tls__x25519Base(priv), tail(hello));
    const tr = (prefix + sh);
    const hk = acr_tls__tls13DeriveHsSecrets(shared, sha256(tr));
    if (((acr_tls__tlsWriteRecord(fd, 22n, sh) === null) ||
      ((!al_truthy(ccsSent)) &&
        (!(al_equal(tail(hello), ""))) &&
        (acr_tls__tlsWriteRecord(fd, 20n, bytesByte(1n)) === null)))) {
      return acr_tls__tlsAbort(fd);
    } else {
      return acr_tls__tlsServerSendFlight(fd, hk, tr, certDer, seed, deadline);
    }
  }
}

/** Write server flight messages, splitting large messages without resetting their sequence number. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {string} der @param {string} seed @param {bigint} deadline @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerSendFlight(fd, hk, tr, der, seed, deadline) {
  const sk = hk.get(sym("s-key"));
  const iv = hk.get(sym("s-iv"));
  const ee = acr_tls__tlsBuildEe();
  const cert = acr_tls__tlsBuildCert(der);
  const tr_2 = (tr + ee + cert);
  const cv = acr_tls__tlsBuildCv(seed, sha256(tr_2));
  const tr_3 = (tr_2 + cv);
  const fin = acr_tls__tlsBuildFinished(hk.get(sym("s-hs")), sha256(tr_3));
  const seq = acr_tls__tlsWriteHs(fd, sk, iv, acr_tls__tlsSeqZero(), ee, 0n);
  const seq_2 = ((seq === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq, cert, 0n));
  const seq_3 = ((seq_2 === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq_2, cv, 0n));
  const seq_4 = ((seq_3 === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq_3, fin, 0n));
  if ((seq_4 === null)) {
    return acr_tls__tlsAbort(fd);
  } else {
    return acr_tls__tlsServerReadFin(fd, hk, sha256((tr_3 + fin)), deadline);
  }
}

/** Verify the reassembled client Finished, then derive application keys up to server Finished. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} fh @param {bigint} deadline @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerReadFin(fd, hk, fh, deadline) {
  const fin = acr_tls__tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), acr_tls__tlsSeqZero(), "", 20n, true);
  if (((!(fin === null)) &&
    al_equal(al_at(fin, 1n), "") &&
    al_truthy(acr_tls__tlsFinishedOk(al_at(fin, 0n), hk.get(sym("c-hs")), fh)))) {
    return acr_tls__tlsAppConnection(fd, acr_tls__tls13DeriveAppSecrets(hk.get(sym("hs-secret")), fh), null);
  } else {
    return acr_tls__tlsAbort(fd);
  }
}

/** Copy the state with one direction's traffic secret, key, IV and sequence replaced. */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {string} secret @param {string} key @param {string} iv @param {AcrTls__Word64} seq @param {boolean} owed @returns {AcrTls__TLSConnection} */
function acr_tls__tlsSetDir(c, clientDir, secret, key, iv, seq, owed) {
  return acr_tls__makeTlsconnection(
    acr_tls__tlsconnectionFd(c),
    acr_tls__tlsconnectionClient(c),
    (al_truthy(clientDir) ? key : acr_tls__tlsconnectionCKey(c)),
    (al_truthy(clientDir) ? iv : acr_tls__tlsconnectionCIv(c)),
    (al_truthy(clientDir) ? acr_tls__tlsconnectionSKey(c) : key),
    (al_truthy(clientDir) ? acr_tls__tlsconnectionSIv(c) : iv),
    (al_truthy(clientDir) ? seq : acr_tls__tlsconnectionCSeq(c)),
    (al_truthy(clientDir) ? acr_tls__tlsconnectionSSeq(c) : seq),
    (al_truthy(clientDir) ? secret : acr_tls__tlsconnectionCSecret(c)),
    (al_truthy(clientDir) ? acr_tls__tlsconnectionSSecret(c) : secret),
    owed
  );
}

/** Copy the state with one current direction's record sequence advanced. */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {AcrTls__Word64} seq @returns {AcrTls__TLSConnection} */
function acr_tls__tlsUpdateSeq(c, clientDir, seq) {
  return acr_tls__tlsSetDir(c, clientDir, (al_truthy(clientDir) ? acr_tls__tlsconnectionCSecret(c) : acr_tls__tlsconnectionSSecret(c)), (al_truthy(clientDir) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c)), (al_truthy(clientDir) ? acr_tls__tlsconnectionCIv(c) : acr_tls__tlsconnectionSIv(c)), seq, acr_tls__tlsconnectionUpdateOwed(c));
}

/**
 * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
 * sequence at zero, and record whether this side now owes the peer a KeyUpdate.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {boolean} owed @returns {AcrTls__TLSConnection} */
function acr_tls__tlsRotate(c, clientDir, owed) {
  const next = acr_tls__hkdfExpandLabel((al_truthy(clientDir) ? acr_tls__tlsconnectionCSecret(c) : acr_tls__tlsconnectionSSecret(c)), "traffic upd", "", 32n);
  return acr_tls__tlsSetDir(c, clientDir, next, acr_tls__hkdfExpandLabel(next, "key", "", 32n), acr_tls__hkdfExpandLabel(next, "iv", "", 12n), acr_tls__tlsSeqZero(), owed);
}

/** This endpoint's write sequence (the client direction for a client). */
// local
/** @param {AcrTls__TLSConnection} c @returns {AcrTls__Word64} */
function acr_tls__tlsWriteSeq(c) {
  if (al_truthy(acr_tls__tlsconnectionClient(c))) {
    return acr_tls__tlsconnectionCSeq(c);
  } else {
    return acr_tls__tlsconnectionSSeq(c);
  }
}

/** Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3). */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} request @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsSendKeyUpdate(c, request) {
  const client = acr_tls__tlsconnectionClient(c);
  const seq = acr_tls__tlsWriteSeq(c);
  if (((!al_truthy(acr_tls__tlsSeqOk(seq))) ||
    (acr_tls__tlsWriteEnc(acr_tls__tlsconnectionFd(c), (al_truthy(client) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c)), (al_truthy(client) ? acr_tls__tlsconnectionCIv(c) : acr_tls__tlsconnectionSIv(c)), seq, 22n, (bytesByte(24n) + acr_tls__bytesU24Be(1n) + bytesByte((al_truthy(request) ? 1n : 0n)))) === null))) {
    return null;
  } else {
    return acr_tls__tlsRotate(c, client, null);
  }
}

/** Write application records without wrapping or resetting the current key's sequence. */
// local
/** @param {AcrTls__TLSConnection} conn @param {string} key @param {string} iv @param {string} data @param {bigint} off @param {AcrTls__Word64} seq @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsWriteLoop(conn, key, iv, data, off, seq) {
  if ((off >= al_len(data))) {
    return acr_tls__tlsUpdateSeq(conn, acr_tls__tlsconnectionClient(conn), seq);
  } else {
    const fd = acr_tls__tlsconnectionFd(conn);
    const end = acr_tls__tlsChunkEnd(data, off);
    const wr = acr_tls__tlsWriteEnc(fd, key, iv, seq, 23n, al_sub(data, off, end));
    if ((wr === null)) {
      return acr_tls__tlsAbort(fd);
    } else {
      return acr_tls__tlsWriteLoop(conn, key, iv, data, end, acr_tls__tlsSeqNext(seq));
    }
  }
}

/**
 * Write application data, first sending any KeyUpdate the peer requested.
 * Use only the returned state; nil is terminal and already closes the socket.
 */
/** @param {AcrTls__TLSConnection} conn @param {string} data @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsWrite(conn, data) {
  const c = (
    al_truthy(acr_tls__tlsconnectionUpdateOwed(conn))
      ? acr_tls__tlsSendKeyUpdate(conn, null)
      : conn
  );
  if (((c === null) || (!al_truthy(acr_tls__tlsSeqOk(acr_tls__tlsWriteSeq(c)))))) {
    return acr_tls__tlsAbort(acr_tls__tlsconnectionFd(conn));
  } else {
    const client = acr_tls__tlsconnectionClient(c);
    return acr_tls__tlsWriteLoop(c, (al_truthy(client) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c)), (al_truthy(client) ? acr_tls__tlsconnectionCIv(c) : acr_tls__tlsconnectionSIv(c)), data, 0n, acr_tls__tlsWriteSeq(c));
  }
}

/**
 * Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
 * Use only the returned state; nil is terminal and already closes the socket.
 */
/** @param {AcrTls__TLSConnection} conn @param {boolean} requestPeer @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsKeyUpdate(conn, requestPeer) {
  const c = acr_tls__tlsSendKeyUpdate(conn, requestPeer);
  if ((c === null)) {
    return acr_tls__tlsAbort(acr_tls__tlsconnectionFd(conn));
  } else {
    return c;
  }
}

/** Validate one NewSessionTicket's vectors. This profile intentionally discards tickets. */
// local
/** @param {string} msg @returns {boolean} */
function acr_tls__tlsTicketOk(msg) {
  const n = al_len(msg);
  return (
    (n >= 17n)
      ? (() => {
        const ticket = al_wrap((13n + al_at(msg, 12n)));
        return (
          (al_wrap((ticket + 2n)) <= n)
            ? (() => {
              const size = acr_tls__u16BeAt(msg, ticket);
              return (
                al_bool((size > 0n)) &&
                al_bool((!(acr_tls__tlsExtAt(msg, al_wrap((al_wrap((ticket + 2n)) + size))) === null)))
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
/** @param {string} body @param {bigint} off @param {readonly string[]} pend @param {bigint} have @param {bigint} want @param {readonly string[]} msgs @param {boolean} client @returns {(AcrTls__TLSPostHs | null)} */
function acr_tls__tlsPhSplit(body, off, pend, have, want, msgs, client) {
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
      const total = al_wrap((4n + acr_tls__u24BeAt(hdr, 1n)));
      if ((((typ === 4n) && al_truthy(client) && (total <= 131850n)) || ((typ === 24n) && (total === 5n)))) {
        return acr_tls__tlsPhSplit(body, al_wrap((off + take)), [hdr], 4n, total, msgs, client);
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
      return acr_tls__tlsPhSplit(body, al_wrap((off + take)), null, 0n, -1n, cons(bytesConcat(reverse(pend_2)), msgs), client);
    }
  }
}

/**
 * Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
 * with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
 * this side owe its own KeyUpdate before its next application data.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {readonly string[]} msgs @param {boolean} aligned @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsPhApply(c, msgs, aligned) {
  if ((msgs === null)) {
    return c;
  } else {
    const m = head(msgs);
    if ((al_at(m, 0n) === 4n)) {
      if (al_truthy(acr_tls__tlsTicketOk(m))) {
        return acr_tls__tlsPhApply(c, tail(msgs), aligned);
      } else {
        return null;
      }
    } else if (((al_at(m, 0n) === 24n) && al_truthy(aligned) && (tail(msgs) === null) && (al_at(m, 4n) <= 1n))) {
      return acr_tls__tlsRotate(c, al_bool((!al_truthy(acr_tls__tlsconnectionClient(c)))), al_or(acr_tls__tlsconnectionUpdateOwed(c), () => al_bool((al_at(m, 4n) === 1n))));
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
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} deadline @param {readonly string[]} pend @param {bigint} have @param {bigint} want @param {bigint} budget @caps !io @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__tlsReadLoop(conn, deadline, pend, have, want, budget) {
  const client = acr_tls__tlsconnectionClient(conn);
  const seq = (al_truthy(client) ? acr_tls__tlsconnectionSSeq(conn) : acr_tls__tlsconnectionCSeq(conn));
  if (((budget <= 0n) || (!al_truthy(acr_tls__tlsSeqOk(seq))))) {
    return null;
  } else {
    const rec = acr_tls__tlsReadRecord(acr_tls__tlsconnectionFd(conn), deadline);
    const dec = (
      (rec === null)
        ? null
        : acr_tls__tlsDecryptRecord(rec, (al_truthy(client) ? acr_tls__tlsconnectionSKey(conn) : acr_tls__tlsconnectionCKey(conn)), (al_truthy(client) ? acr_tls__tlsconnectionSIv(conn) : acr_tls__tlsconnectionCIv(conn)), seq)
    );
    if ((dec === null)) {
      return null;
    } else {
      const ct = head(dec);
      const body = tail(dec);
      const next = acr_tls__tlsUpdateSeq(conn, al_bool((!al_truthy(client))), acr_tls__tlsSeqNext(seq));
      if ((ct === 22n)) {
        const sp = acr_tls__tlsPhSplit(body, 0n, pend, have, want, null, client);
        if ((sp === null)) {
          return null;
        } else {
          const c2 = acr_tls__tlsPhApply(next, al_at(sp, 0n), al_bool((al_at(sp, 2n) === 0n)));
          if ((c2 === null)) {
            return null;
          } else {
            return acr_tls__tlsReadLoop(c2, deadline, al_at(sp, 1n), al_at(sp, 2n), al_at(sp, 3n), al_wrap((budget - 1n)));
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
/** @returns {boolean} */
function acr_tls__tlsPostHsSelfCheck() {
  const sec = acr_tls__zeroBytes(32n);
  const iv = acr_tls__zeroBytes(12n);
  const conn = acr_tls__makeTlsconnection(
    -1n,
    true,
    sec,
    iv,
    sec,
    iv,
    acr_tls__tlsSeqZero(),
    acr_tls__makeWord64(0n, 7n),
    sec,
    sec,
    null
  );
  const ku = (bytesByte(24n) + acr_tls__bytesU24Be(1n) + bytesByte(1n));
  const nst = (bytesByte(4n) + acr_tls__bytesU24Be(15n) + acr_tls__bytesU32Be(3600n) + acr_tls__bytesU32Be(0n) + bytesByte(1n) + "a" + acr_tls__bytesU16Be(1n) + "b" + acr_tls__bytesU16Be(0n));
  const both = acr_tls__tlsPhSplit((nst + ku), 0n, null, 0n, -1n, null, true);
  const rot = (
    (both === null)
      ? null
      : acr_tls__tlsPhApply(conn, al_at(both, 0n), al_bool((al_at(both, 2n) === 0n)))
  );
  const half = acr_tls__tlsPhSplit(al_sub(ku, 0n, 2n), 0n, null, 0n, -1n, null, true);
  const rest = (
    (half === null)
      ? null
      : acr_tls__tlsPhSplit(al_sub(ku, 2n, 5n), 0n, al_at(half, 1n), al_at(half, 2n), al_at(half, 3n), null, true)
  );
  const late = acr_tls__tlsPhSplit((ku + nst), 0n, null, 0n, -1n, null, true);
  return (
    (!(rot === null))
      ? (
        al_truthy(acr_tls__tlsconnectionUpdateOwed(rot))
          ? (
            al_equal(acr_tls__tlsconnectionSSecret(rot), acr_tls__hkdfExpandLabel(sec, "traffic upd", "", 32n)) &&
            (
              al_equal(acr_tls__word64Be(acr_tls__tlsconnectionSSeq(rot)), acr_tls__word64Be(acr_tls__tlsSeqZero())) &&
              (
                al_equal(acr_tls__tlsconnectionCSecret(rot), sec) &&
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
                                al_bool((acr_tls__tlsPhApply(conn, al_at(late, 0n), true) === null)) &&
                                (
                                  al_bool((acr_tls__tlsPhApply(conn, [(bytesByte(24n) + acr_tls__bytesU24Be(1n) + bytesByte(2n))], true) === null)) &&
                                  (
                                    al_bool((acr_tls__tlsPhSplit(nst, 0n, null, 0n, -1n, null, null) === null)) &&
                                    (
                                      al_bool((acr_tls__tlsPhSplit((bytesByte(13n) + acr_tls__bytesU24Be(1n) + bytesByte(0n)), 0n, null, 0n, -1n, null, true) === null)) &&
                                      al_bool((acr_tls__tlsPhSplit((bytesByte(24n) + acr_tls__bytesU24Be(2n) + acr_tls__bytesU16Be(0n)), 0n, null, 0n, -1n, null, true) === null))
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
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} timeoutMs @caps !io @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__acrTlsRead(conn, timeoutMs) {
  return acr_tls__tlsReadLoop(conn, acr_tls__tlsDeadline(timeoutMs), null, 0n, -1n, 32n);
}

/** Send close_notify when the write sequence is still usable, then release the socket once. */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {boolean} */
function acr_tls__acrTlsClose(conn) {
  const fd = acr_tls__tlsconnectionFd(conn);
  const client = acr_tls__tlsconnectionClient(conn);
  acr_tls__tlsWriteEnc(fd, (al_truthy(client) ? acr_tls__tlsconnectionCKey(conn) : acr_tls__tlsconnectionSKey(conn)), (al_truthy(client) ? acr_tls__tlsconnectionCIv(conn) : acr_tls__tlsconnectionSIv(conn)), acr_tls__tlsWriteSeq(conn), 21n, acr_tls__bytesU16Be(256n));
  return acrTcpClose(fd);
}

/** Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default). */
// local
/** @returns {bigint} */
function acr_tls__httpsMaxHeader() {
  return 65536n;
}

/** Empty mailbox marker for an HTTPS worker actor monitored by https-reaper. */
/** @typedef {{ tag: "AcrTls__HttpsWorkerUnused" }} AcrTls__HttpsWorkerMsg */
/** @returns {AcrTls__HttpsWorkerMsg} */
function AcrTls__HttpsWorkerUnused() { return { tag: "AcrTls__HttpsWorkerUnused" }; }

/** Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid). */
/** @typedef {(string | readonly (string | bigint | Pid<AcrTls__HttpsWorkerMsg>)[])} AcrTls__TlsHttpsReaperMsg */

/** Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper. */
// local
/** @template R @param {bigint} fd @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {Pid<AcrTls__TlsHttpsReaperMsg>} reaper @caps (!io !fs-ro !actors !dyn) @returns {boolean} */
function acr_tls__httpsConnActor(fd, certDer, privSeed, handler, reaper) {
  acr_tls__acrHttpsHandleConn(fd, certDer, privSeed, handler);
  {
    const me = self();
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
/** @template R @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {ReadonlyMap<Pid<AcrTls__HttpsWorkerMsg>, bigint>} active @param {boolean} stopping @caps (!io !fs-ro !actors !dyn) @returns {boolean} */
function acr_tls__httpsReaper(certDer, privSeed, handler, active, stopping) {
  if ((al_truthy(stopping) && (al_len(active) === 0n))) {
    return true;
  } else {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
      const fd = nth(1n, msg);
      const me = self();
      const w = spawn(
        (() => {
          return acr_tls__httpsConnActor(fd, certDer, privSeed, handler, me);
        }),
        null
      );
      monitor(w);
      return acr_tls__httpsReaper(certDer, privSeed, handler, mapPut(active, w, fd), stopping);
    } else if ((pairp(msg) &&
      (al_eq(head(msg), sym("closed")) || al_eq(head(msg), sym("down"))) &&
      active.has(nth(1n, msg)))) {
      if (al_eq(head(msg), sym("down"))) {
        acrTcpClose(active.get(nth(1n, msg)));
      }
      return acr_tls__httpsReaper(certDer, privSeed, handler, mapDel(active, nth(1n, msg)), stopping);
    } else if (al_eq(msg, sym("stop"))) {
      return acr_tls__httpsReaper(certDer, privSeed, handler, active, true);
    } else {
      return acr_tls__httpsReaper(certDer, privSeed, handler, active, stopping);
    }
  }
}

/**
 * Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
 * still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
 * silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
 */
// local
/** @param {bigint} lfd @param {Pid<AcrTls__TlsHttpsReaperMsg>} reaper @caps (!io !actors) @returns {boolean} */
function acr_tls__acrHttpsAcceptLoop(lfd, reaper) {
  const fd = acrTcpAccept(lfd, -1n);
  if ((!(fd === null))) {
    send(reaper, cons(sym("accept"), cons(fd, null)));
    return acr_tls__acrHttpsAcceptLoop(lfd, reaper);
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
    return acr_tls__acrHttpsAcceptLoop(lfd, reaper);
  }
}

/**
 * Start HTTPS with a handler receiving :method, :path, :query and :body strings.
 * The returned listener handle supplies the bound port and supports stop.
 */
/** @template R @param {bigint} port @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !dyn) @returns {ReadonlyMap<string, bigint>} */
function acr_tls__acrHttpsStart(port, handler, certDer, privSeed) {
  const lr = acrTcpListen(port);
  if ((lr === null)) {
    throw new Error("acr-https-start: cannot listen");
  } else {
    const lfd = head(lr);
    const actualPort = tail(lr);
    const parent = self();
    const reaper = spawn(
      (() => {
        return acr_tls__httpsReaper(certDer, privSeed, handler, new Map(), null);
      }),
      null
    );
    const srvPid = spawn(
      (() => {
        send(parent, [sym("ready"), actualPort]);
        return acr_tls__acrHttpsAcceptLoop(lfd, reaper);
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
/** @param {ReadonlyMap<string, bigint>} handle @returns {bigint} */
function acr_tls__acrHttpsPort(handle) {
  return handle.get(sym("port"));
}

/** Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper. */
/** @param {ReadonlyMap<string, bigint>} handle @caps (!io !actors) @returns {boolean} */
function acr_tls__acrHttpsStop(handle) {
  acrTcpClose(handle.get(sym("lfd")));
  return true;
}

/**
 * Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
 * seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
 */
class AcrTls__HttpAcc {
  constructor(chunks, total, tail, bodyStart, want) {
    this.chunks = chunks;
    this.total = total;
    this.tail = tail;
    this.bodyStart = bodyStart;
    this.want = want;
    Object.freeze(this);
  }
}

/** An empty reader. */
// local
/** @returns {AcrTls__HttpAcc} */
function acr_tls__httpAccNew() {
  return acr_tls__makeHttpacc(null, 0n, "", -1n, -1n);
}

/**
 * Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
 * Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
 */
// local
/** @param {string} tail_2 @param {string} data @param {bigint} base @returns {bigint} */
function acr_tls__httpAccFindEnd(tail_2, data, base) {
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
/** @param {string} tail_2 @param {string} data @returns {string} */
function acr_tls__httpAccTail(tail_2, data) {
  if ((al_len(data) >= 3n)) {
    return al_sub(data, al_wrap((al_len(data) - 3n)), al_len(data));
  } else {
    const j = (tail_2 + data);
    return al_sub(j, ((al_len(j) > 3n) ? al_wrap((al_len(j) - 3n)) : 0n), al_len(j));
  }
}

/** Join the received chunks once. */
// local
/** @param {AcrTls__HttpAcc} a @returns {string} */
function acr_tls__httpAccBytes(a) {
  return bytesConcat(reverse(acr_tls__httpaccChunks(a)));
}

/**
 * Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
 * An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
 * rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
 * Transfer-Encoding.
 */
// local
/** @param {AcrTls__HttpAcc} a @param {string} data @param {bigint} maxLen @returns {(AcrTls__HttpAcc | null)} */
function acr_tls__httpAccPush(a, data, maxLen) {
  if ((al_len(data) === 0n)) {
    return a;
  } else {
    const base = acr_tls__httpaccTotal(a);
    const total = al_wrap((base + al_len(data)));
    const chunks = cons(data, acr_tls__httpaccChunks(a));
    if ((total > maxLen)) {
      return null;
    } else if ((acr_tls__httpaccBodyStart(a) >= 0n)) {
      return acr_tls__makeHttpacc(chunks, total, "", acr_tls__httpaccBodyStart(a), acr_tls__httpaccWant(a));
    } else {
      const bs = acr_tls__httpAccFindEnd(acr_tls__httpaccTail(a), data, base);
      if ((bs < 0n)) {
        if ((total > acr_tls__httpsMaxHeader())) {
          return null;
        } else {
          return acr_tls__makeHttpacc(chunks, total, acr_tls__httpAccTail(acr_tls__httpaccTail(a), data), -1n, -1n);
        }
      } else if ((bs > acr_tls__httpsMaxHeader())) {
        return null;
      } else {
        const buf = bytesConcat(reverse(chunks));
        const cl = acr_tls__parseHttpContentLength(buf, 0n, bs, -2n);
        if ((cl === -1n)) {
          return null;
        } else if ((cl === -2n)) {
          return acr_tls__makeHttpacc([buf], total, "", bs, -2n);
        } else if ((al_wrap((bs + cl)) > maxLen)) {
          return null;
        } else {
          return acr_tls__makeHttpacc([buf], total, "", bs, al_wrap((bs + cl)));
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
/** @param {AcrTls__TLSConnection} conn @param {bigint} deadline @param {AcrTls__HttpAcc} acc @param {bigint} maxLen @param {bigint} remEmpty @caps !io @returns {([AcrTls__TLSConnection, string] | null)} */
function acr_tls__acrHttpsReadReqLoop(conn, deadline, acc, maxLen, remEmpty) {
  if ((acr_tls__httpaccWant(acc) === -2n)) {
    return cons(conn, acr_tls__httpAccBytes(acc));
  } else if (((acr_tls__httpaccWant(acc) >= 0n) && (acr_tls__httpaccTotal(acc) >= acr_tls__httpaccWant(acc)))) {
    return cons(conn, al_sub(acr_tls__httpAccBytes(acc), 0n, acr_tls__httpaccWant(acc)));
  } else {
    const rd = acr_tls__acrTlsRead(conn, acr_tls__tlsMsLeft(deadline));
    if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
      return null;
    } else if ((al_len(tail(rd)) === 0n)) {
      if ((remEmpty <= 0n)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadReqLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
      }
    } else {
      const next = acr_tls__httpAccPush(acc, tail(rd), maxLen);
      if ((next === null)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadReqLoop(head(rd), deadline, next, maxLen, 16n);
      }
    }
  }
}

/** Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response. */
// local
/** @template R @param {bigint} fd @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @caps (!io !fs-ro !actors !dyn) @returns {boolean} */
function acr_tls__acrHttpsHandleConn(fd, certDer, privSeed, handler) {
  const conn = acr_tls__tlsServerHs(fd, certDer, privSeed, acr_tls__tlsDeadline(10000n));
  if ((conn === null)) {
    return null;
  } else {
    const rd = acr_tls__acrHttpsReadReqLoop(conn, acr_tls__tlsDeadline(30000n), acr_tls__httpAccNew(), 4194304n, 16n);
    if ((rd === null)) {
      return acrTcpClose(acr_tls__tlsconnectionFd(conn));
    } else {
      const conn2 = head(rd);
      const respWire = acr_tls__buildHttpResp(acr_tls__callHttpHandler(handler, tail(rd)));
      const conn3 = acr_tls__acrTlsWrite(conn2, respWire);
      if ((conn3 === null)) {
        return null;
      } else {
        return acr_tls__acrTlsClose(conn3);
      }
    }
  }
}

/** Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile. */
// local
/** @template R @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {string} data @caps !dyn @returns {ReadonlyMap<string, R>} */
function acr_tls__callHttpHandler(handler, data) {
  const nl = stringFind(data, "\r\n", 0n);
  const line = ((nl < 0n) ? "" : al_sub(data, 0n, nl));
  const sp1 = bytesFindByte(line, 0n, 32n);
  const sp2 = ((sp1 < 0n) ? -1n : bytesFindByte(line, al_wrap((sp1 + 1n)), 32n));
  const method = ((sp1 < 0n) ? "" : al_sub(line, 0n, sp1));
  const fpath = ((sp2 < 0n) ? "" : al_sub(line, al_wrap((sp1 + 1n)), sp2));
  const qpos = bytesFindByte(fpath, 0n, 63n);
  const path = ((qpos < 0n) ? fpath : al_sub(fpath, 0n, qpos));
  const query = ((qpos < 0n) ? "" : al_sub(fpath, al_wrap((qpos + 1n)), al_len(fpath)));
  const start = acr_tls__findHttpBodyStart(data, 0n);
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
/** @param {string} s @param {bigint} i @returns {boolean} */
function acr_tls__httpValueOk(s, i) {
  return (
    (i >= al_len(s))
      ? true
      : (() => {
        const c = al_at(s, i);
        return (
          ((c === 9n) || ((c >= 32n) && (!(c === 127n))))
            ? acr_tls__httpValueOk(s, al_wrap((i + 1n)))
            : null
        );
      })()
  );
}

/** True when s[i..) is all ASCII digits. */
// local
/** @param {string} s @param {bigint} i @returns {boolean} */
function acr_tls__httpDigitsOk(s, i) {
  return (
    (i >= al_len(s))
      ? true
      : (
        (al_at(s, i) >= 48n)
          ? ((al_at(s, i) <= 57n) ? acr_tls__httpDigitsOk(s, al_wrap((i + 1n))) : null)
          : null
      )
  );
}

/** Standard reason phrases for common codes; other valid codes get a neutral phrase. */
// local
/** @param {bigint} code @returns {string} */
function acr_tls__httpReason(code) {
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
/** @param {bigint} code @param {string} ct @param {string} body @returns {string} */
function acr_tls__httpRespWire(code, ct, body) {
  return ("HTTP/1.1 " + acr_tls__numberToString(code) + " " + acr_tls__httpReason(code) + "\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + acr_tls__numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
}

/**
 * Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string), a Content-Type
 * that is not one header field value, or a non-string body becomes a 500, so handler output that echoes
 * request data can never split the response or inject headers.
 */
// local
/** @template V @param {ReadonlyMap<string, V>} resp @returns {string} */
function acr_tls__buildHttpResp(resp) {
  const status = (resp.has(sym(":status")) ? resp.get(sym(":status")) : 200n);
  const body = (resp.has(sym(":body")) ? resp.get(sym(":body")) : "");
  const ct = (resp.has(sym(":content-type")) ? resp.get(sym(":content-type")) : "text/plain");
  const code = ((numberp(status) && (status >= 100n) && (status <= 999n)) ? al_int(status) : ((stringp(status) &&
    (al_len(status) === 3n) &&
    al_truthy(acr_tls__httpDigitsOk(status, 0n)) &&
    (!(al_at(status, 0n) === 48n))) ? al_int(status) : -1n));
  if (((code > 0n) &&
    stringp(body) &&
    stringp(ct) &&
    (al_len(ct) > 0n) &&
    al_truthy(acr_tls__httpValueOk(ct, 0n)))) {
    return acr_tls__httpRespWire(code, ct, body);
  } else {
    return acr_tls__httpRespWire(500n, "text/plain", "Internal Server Error");
  }
}

/** Make HTTPS GET request (unpinned). */
/** @param {string} host @param {bigint} port @param {string} path @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsGet(host, port, path) {
  return acr_tls__acrHttpsRequest(host, port, "GET", path, "", 10000n);
}

/** Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
/** @param {string} host @param {bigint} port @param {string} path @param {string} expectedPub @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsGetPinned(host, port, path, expectedPub) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return acr_tls__acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000n);
  }
}

/** Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity. */
/** @param {string} host @param {bigint} port @param {string} path @param {string} caPemOrPath @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsGetCa(host, port, path, caPemOrPath) {
  return acr_tls__acrHttpsRequestCa(host, port, host, "GET", path, "", caPemOrPath, 10000n);
}

/** Find the offset after the HTTP header terminator, or -1 when incomplete. */
// local
/** @param {string} resp @param {bigint} i @returns {bigint} */
function acr_tls__findHttpBodyStart(resp, i) {
  const end = stringFind(resp, "\r\n\r\n", i);
  if ((end < 0n)) {
    return -1n;
  } else {
    return al_wrap((end + 4n));
  }
}

/** Accept only trailing spaces/tabs after the decimal header value. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_tls__httpOwsOnly(s, i, end) {
  return (
    (i === end)
      ? true
      : (() => {
        const c = al_at(s, i);
        return (((c === 32n) || (c === 9n)) ? acr_tls__httpOwsOnly(s, al_wrap((i + 1n)), end) : null);
      })()
  );
}

/** Parse a bounded decimal Content-Length with optional whitespace on either side. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} acc @param {boolean} seen @returns {bigint} */
function acr_tls__parseClDigits(s, i, end, acc, seen) {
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
          return acr_tls__parseClDigits(s, al_wrap((i + 1n)), end, v, true);
        }
      }
    } else if (((c === 32n) || (c === 9n))) {
      if (al_truthy(seen)) {
        if (al_truthy(acr_tls__httpOwsOnly(s, al_wrap((i + 1n)), end))) {
          return acc;
        } else {
          return -1n;
        }
      } else {
        return acr_tls__parseClDigits(s, al_wrap((i + 1n)), end, acc, null);
      }
    } else {
      return -1n;
    }
  }
}

/** Case-insensitive prefix check for "content-length:" at s[i..end). */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {string} pat @param {bigint} j @returns {boolean} */
function acr_tls__isClHeaderAt(s, i, end, pat, j) {
  if ((j >= al_len(pat))) {
    return true;
  } else if ((al_wrap((i + j)) >= end)) {
    return null;
  } else {
    const c = al_at(s, al_wrap((i + j)));
    const lc = (((c >= 65n) && (c <= 90n)) ? al_wrap((c + 32n)) : c);
    if ((lc === al_at(pat, j))) {
      return acr_tls__isClHeaderAt(s, i, end, pat, al_wrap((j + 1n)));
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
/** @param {string} hdrs @param {bigint} i @param {bigint} end @param {bigint} found @returns {bigint} */
function acr_tls__parseHttpContentLength(hdrs, i, end, found) {
  if ((i >= end)) {
    return found;
  } else {
    const nl0 = bytesFindByte(hdrs, i, 10n);
    const nextI = (((nl0 < 0n) || (nl0 >= end)) ? end : al_wrap((nl0 + 1n)));
    if (al_truthy(acr_tls__isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0n))) {
      return -1n;
    } else if (al_truthy(acr_tls__isClHeaderAt(hdrs, i, end, "content-length:", 0n))) {
      if ((!(found === -2n))) {
        return -1n;
      } else {
        const v = (
          ((nl0 < al_wrap((i + 16n))) || (!(al_at(hdrs, al_wrap((nl0 - 1n))) === 13n)))
            ? -1n
            : acr_tls__parseClDigits(hdrs, al_wrap((i + 15n)), al_wrap((nl0 - 1n)), 0n, null)
        );
        if ((v < 0n)) {
          return -1n;
        } else {
          return acr_tls__parseHttpContentLength(hdrs, nextI, end, v);
        }
      }
    } else {
      return acr_tls__parseHttpContentLength(hdrs, nextI, end, found);
    }
  }
}

/** Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_tls__httpsWireAtomLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const b = al_at(s, i);
    return (al_bool((b <= 32n)) || al_bool((b === 127n)));
  })())) {
    return null;
  } else {
    return acr_tls__httpsWireAtomLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes. */
// local
/** @param {string} s @returns {boolean} */
function acr_tls__httpsWireAtomP(s) {
  return ((al_len(s) > 0n) ? acr_tls__httpsWireAtomLoop(s, 0n, al_len(s)) : null);
}

/**
 * Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
 * linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
 */
// local
/** @param {AcrTls__TLSConnection} conn @param {bigint} deadline @param {AcrTls__HttpAcc} acc @param {bigint} maxLen @param {bigint} remEmpty @caps !io @returns {([AcrTls__TLSConnection, string] | null)} */
function acr_tls__acrHttpsReadLoop(conn, deadline, acc, maxLen, remEmpty) {
  if (((acr_tls__httpaccWant(acc) >= 0n) && (acr_tls__httpaccTotal(acc) >= acr_tls__httpaccWant(acc)))) {
    return cons(conn, acr_tls__httpAccBytes(acc));
  } else {
    const rd = acr_tls__acrTlsRead(conn, acr_tls__tlsMsLeft(deadline));
    if ((rd === null)) {
      return null;
    } else if (al_eq(tail(rd), sym("eof"))) {
      return cons(head(rd), acr_tls__httpAccBytes(acc));
    } else if ((al_len(tail(rd)) === 0n)) {
      if ((remEmpty <= 0n)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
      }
    } else {
      const next = acr_tls__httpAccPush(acc, tail(rd), maxLen);
      if ((next === null)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadLoop(head(rd), deadline, next, maxLen, 16n);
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
/** @returns {boolean} */
function acr_tls__httpsSelfCheck() {
  const a1 = acr_tls__httpAccPush(acr_tls__httpAccNew(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304n);
  const a2 = ((a1 === null) ? null : acr_tls__httpAccPush(a1, "\n\r", 4194304n));
  const a3 = ((a2 === null) ? null : acr_tls__httpAccPush(a2, "\nab", 4194304n));
  const a4 = ((a3 === null) ? null : acr_tls__httpAccPush(a3, "c", 4194304n));
  const a5 = ((a4 === null) ? null : acr_tls__httpAccPush(a4, "", 4194304n));
  const badCt = acr_tls__buildHttpResp(new Map([
    [sym(":status"), "200"],
    [sym(":content-type"), "text/html\r\nSet-Cookie: a=b"],
    [sym(":body"), "x"]
  ]));
  const ok = acr_tls__buildHttpResp(new Map([[sym(":status"), "404"], [sym(":body"), "none"]]));
  return (
    (!(a2 === null))
      ? (
        (acr_tls__httpaccBodyStart(a2) < 0n)
          ? (
            (!(a3 === null))
              ? (
                (acr_tls__httpaccBodyStart(a3) === 37n)
                  ? (
                    (acr_tls__httpaccWant(a3) === 40n)
                      ? (
                        (acr_tls__httpaccTotal(a3) === 39n)
                          ? (
                            (!(a4 === null))
                              ? (
                                al_equal(al_sub(acr_tls__httpAccBytes(a4), 0n, 40n), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc")
                                  ? (
                                    (!(a5 === null))
                                      ? (
                                        (acr_tls__httpaccTotal(a5) === 40n)
                                          ? (
                                            (al_len(acr_tls__httpaccChunks(a5)) === al_len(acr_tls__httpaccChunks(a4)))
                                              ? (
                                                (acr_tls__httpAccPush(acr_tls__httpAccNew(), acr_tls__zeroBytes(65537n), 4194304n) === null)
                                                  ? (
                                                    (acr_tls__httpAccPush(acr_tls__httpAccNew(), "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n", 4194304n) === null)
                                                      ? (
                                                        (acr_tls__httpAccPush(acr_tls__httpAccNew(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304n) === null)
                                                          ? (
                                                            (stringFind(badCt, "HTTP/1.1 500 ", 0n) === 0n)
                                                              ? (
                                                                (stringFind(badCt, "Set-Cookie", 0n) < 0n)
                                                                  ? (
                                                                    (stringFind(ok, "HTTP/1.1 404 Not Found\r\n", 0n) === 0n)
                                                                      ? (
                                                                        (stringFind(
                                                                          acr_tls__buildHttpResp(new Map([[sym(":status"), "2x0"], [sym(":body"), ""]])),
                                                                          "HTTP/1.1 500 ",
                                                                          0n
                                                                        ) === 0n)
                                                                          ? (
                                                                            al_truthy(acr_tls__httpsWireAtomP("/ok?x=1"))
                                                                              ? (
                                                                                al_bool((!(al_truthy(acr_tls__httpsWireAtomP("/a\r\nX: y"))))) &&
                                                                                al_bool((!(al_truthy(acr_tls__httpsWireAtomP("GE T")))))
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
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {string} pinPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsRequestImpl(host, port, method, path, body, pinPub, timeoutMs) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if ((!(al_truthy(acr_tls__httpsWireAtomP(host)) &&
    al_truthy(acr_tls__httpsWireAtomP(method)) &&
    al_truthy(acr_tls__httpsWireAtomP(reqPath))))) {
    return null;
  } else {
    const deadline = acr_tls__tlsDeadline(timeoutMs);
    const conn = (
      (al_len(pinPub) > 0n)
        ? acr_tls__acrTlsConnectPinned(host, port, pinPub, timeoutMs)
        : acr_tls__acrTlsConnect(host, port, timeoutMs)
    );
    return acr_tls__acrHttpsRequestConnection(conn, host, method, reqPath, body, deadline);
  }
}

/** Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline. */
// local
/** @param {(AcrTls__TLSConnection | null)} conn @param {string} host @param {string} method @param {string} path @param {string} body @param {bigint} deadline @caps !io @returns {(string | null)} */
function acr_tls__acrHttpsRequestConnection(conn, host, method, path, body, deadline) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if (((conn === null) ||
    (!(al_truthy(acr_tls__httpsWireAtomP(host)) &&
      al_truthy(acr_tls__httpsWireAtomP(method)) &&
      al_truthy(acr_tls__httpsWireAtomP(reqPath)))))) {
    if ((conn === null)) {
      return null;
    } else {
      const _ = acrTcpClose(acr_tls__tlsconnectionFd(conn));
      return null;
    }
  } else {
    const req = (method + " " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + acr_tls__numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
    const conn2 = acr_tls__acrTlsWrite(conn, req);
    if ((conn2 === null)) {
      return null;
    } else {
      const rdResult = acr_tls__acrHttpsReadLoop(conn2, deadline, acr_tls__httpAccNew(), 4194304n, 16n);
      if ((rdResult === null)) {
        const _ = acrTcpClose(acr_tls__tlsconnectionFd(conn2));
        return null;
      } else {
        const conn3 = head(rdResult);
        const resp = tail(rdResult);
        acr_tls__acrTlsClose(conn3);
        const bs = acr_tls__findHttpBodyStart(resp, 0n);
        if ((bs < 0n)) {
          return null;
        } else {
          const cl = acr_tls__parseHttpContentLength(resp, 0n, bs, -2n);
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
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsRequest(host, port, method, path, body, timeoutMs) {
  return acr_tls__acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs);
}

/** Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsRequestPinned(host, port, method, path, body, expectedPub, timeoutMs) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return acr_tls__acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs);
  }
}

/** Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110. */
// local
/** @param {string} sni @returns {string} */
function acr_tls__httpsHostHeader(sni) {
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
/** @param {string} host @param {bigint} port @param {string} sni @param {string} method @param {string} path @param {string} body @param {string} caPemOrPath @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsRequestCa(host, port, sni, method, path, body, caPemOrPath, timeoutMs) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if ((!(al_truthy(acr_tls__httpsWireAtomP(host)) &&
    al_truthy(acr_tls__httpsWireAtomP(sni)) &&
    al_truthy(acr_tls__httpsWireAtomP(method)) &&
    al_truthy(acr_tls__httpsWireAtomP(reqPath))))) {
    return null;
  } else {
    const deadline = acr_tls__tlsDeadline(timeoutMs);
    const pem = acr_tls__x509LoadCaArgument(caPemOrPath);
    return acr_tls__acrHttpsRequestConnection(acr_tls__tlsConnectImpl(host, port, sni, "", pem, true, timeoutMs), acr_tls__httpsHostHeader(sni), method, reqPath, body, deadline);
  }
}

