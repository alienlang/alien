// [Alien pure view (js) | 166 fns, 3 structs | 54 effectful]
// effects: spawn=3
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
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_tls

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// import acr_net

// import acr_tls_crypto

// import acr_tls_asn1

// import acr_tls_msg

/** Match a host against SAN identities, falling back to CN only when SAN is absent. */
/** @param {string} host @param {readonly string[]} sanNames @param {string} commonName @param {boolean} sanPresent @returns {boolean} */
function acr_tls__acrTlsHostnameMatch(host, sanNames, commonName, sanPresent) {
  return x509HostnameMatch(host, sanNames, commonName, sanPresent);
}

/** Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body. */
/** @param {string} pem @returns {readonly string[]} */
function acr_tls__acrTlsParsePem(pem) {
  return pemParseCerts(pem);
}

/** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
/** @caps (!fs-ro !try) @returns {string} */
function acr_tls__acrTlsLoadSystemCa() {
  return pemLoadSystemCa();
}

/**
 * Emit n carry passes over the ten radix-2^25.5 limbs v0..v9 (26 bits for even limbs, 25 for odd; the carry out
 * of v9 folds into v0 as 2^255 = 19 mod p), then one more v0 -> v1 carry, and pack the limbs into a Field vector.
 */
// macro
function acr_tls__fpReducePasses(n) {
  const limb = ((i) => {
    return stringToSymbol(("v" + al_str(i)));
  });
  const width = ((i) => {
    if ((al_mod(i, 2n) === 0n)) {
      return 26n;
    } else {
      return 25n;
    }
  });
  const mask = ((i) => {
    if ((al_mod(i, 2n) === 0n)) {
      return 67108863n;
    } else {
      return 33554431n;
    }
  });
  const addPass = ((self, i, acc) => {
    if ((i >= 10n)) {
      return cons([sym("v0"), [sym("fx+"), sym("v0"), [sym("fx*"), sym("c"), 19n]]], acc);
    } else {
      const v = limb(i);
      const acc1 = ((i === 0n) ? acc : cons([v, [sym("fx+"), v, sym("c")]], acc));
      const acc2 = cons([sym("c"), [sym("fxshr"), v, width(i)]], acc1);
      const acc3 = cons([v, [sym("fxand"), v, mask(i)]], acc2);
      return self(self, (i + 1n), acc3);
    }
  });
  const passes = ((self, p, acc) => {
    if ((p >= n)) {
      return acc;
    } else {
      return self(self, (p + 1n), addPass(addPass, 0n, acc));
    }
  });
  const tail_2 = [
    [sym("v0"), [sym("fxand"), sym("v0"), 67108863n]],
    [sym("v1"), [sym("fx+"), sym("v1"), [sym("fxshr"), sym("v0"), 26n]]]
  ];
  const limbs = ((self, i, acc) => {
    if ((i < 0n)) {
      return acc;
    } else {
      return self(self, (i - 1n), cons(limb(i), acc));
    }
  });
  const bnds = reverse(
    cons(
      [
        [sym("r"), [sym("!i64-vec"), 10n]],
        [sym("i64-vec-from-list"), cons(sym("list"), limbs(limbs, 9n, null))]
      ],
      append(tail_2, passes(passes, 0n, null))
    )
  );
  return [sym("let*"), bnds, sym("r")];
}

/** Emit a 10-limb fp-reduce call applying binary op to corresponding limbs of a and b. */
// macro
function acr_tls__fpBinopReduce(op, a, b) {
  const go = ((self, i, acc) => {
    if ((i < 0n)) {
      return cons(sym("fp-reduce"), acc);
    } else {
      return self(self, (i - 1n), cons([op, [sym("i64-vec-ref"), a, i], [sym("i64-vec-ref"), b, i]], acc));
    }
  });
  return go(go, 9n, null);
}

/**
 * Emit a 10-limb fp-reduce call of a - b + 4p, whose limbs (each at least the matching limb of a reduced b)
 * keep every intermediate limb nonnegative.
 */
// macro
function acr_tls__fpSubReduce(a, b) {
  const go = ((self, i, acc) => {
    if ((i < 0n)) {
      return cons(sym("fp-reduce"), acc);
    } else {
      return self(self, (i - 1n), cons(
        [
          sym("fx+"),
          [sym("fx-"), [sym("i64-vec-ref"), a, i], [sym("i64-vec-ref"), b, i]],
          ((i === 0n) ? 268435380n : ((al_mod(i, 2n) === 0n) ? 268435452n : 134217724n))
        ],
        acc
      ));
    }
  });
  return go(go, 9n, null);
}

/** Emit a 10-limb fp-reduce call scaling each limb of a by constant or scalar k. */
// macro
function acr_tls__fpScaleReduce(a, k) {
  const go = ((self, i, acc) => {
    if ((i < 0n)) {
      return cons(sym("fp-reduce"), acc);
    } else {
      return self(self, (i - 1n), cons([sym("fx*"), k, [sym("i64-vec-ref"), a, i]], acc));
    }
  });
  return go(go, 9n, null);
}

/** Emit a 10-limb masked selection packed into a Field vector. */
// macro
function acr_tls__fpSelectLimbs(a, b, mask) {
  const go = ((self, i, acc) => {
    if ((i < 0n)) {
      return [sym("i64-vec-from-list"), cons(sym("list"), acc)];
    } else {
      return self(self, (i - 1n), cons([sym("fp-select-limb"), a, b, mask, i], acc));
    }
  });
  return go(go, 9n, null);
}

/**
 * Emit the unrolled radix-2^25.5 product. Coefficient k sums a[i]*b[j] over i+j = k plus 19*a[i]*b[j] over
 * i+j = k+10, doubling a[i] when i and j are both odd (two odd limb weights overshoot their sum by one bit);
 * 19*b[j] and 2*a[i] are computed once.
 */
// macro
function acr_tls__fpMulBody(a, b) {
  const lsym = ((pfx, i) => {
    return stringToSymbol((pfx + al_str(i)));
  });
  const sumFold = ((self, acc, xs) => {
    if ((xs === null)) {
      return acc;
    } else {
      return self(self, [sym("fx+"), acc, head(xs)], tail(xs));
    }
  });
  const sumList = ((xs) => {
    return sumFold(sumFold, head(xs), tail(xs));
  });
  const term = ((i, j) => {
    return [
      sym("fx*"),
      (((al_mod(i, 2n) === 1n) && (al_mod(j, 2n) === 1n)) ? lsym("a2_", i) : lsym("a", i)),
      (((i + j) >= 10n) ? lsym("b19_", j) : lsym("b", j))
    ];
  });
  const terms = ((self, k, i, acc) => {
    if ((i > 9n)) {
      return reverse(acc);
    } else {
      return self(self, k, (i + 1n), cons(term(i, al_mod(((k - i) + 10n), 10n)), acc));
    }
  });
  const coeffs = ((self, k, acc) => {
    if ((k < 0n)) {
      return acc;
    } else {
      return self(self, (k - 1n), cons(sumList(terms(terms, k, 0n, null)), acc));
    }
  });
  const loads = ((self, i, acc) => {
    if ((i < 0n)) {
      return acc;
    } else {
      return self(self, (i - 1n), cons(
        [lsym("a", i), [sym("i64-vec-ref"), a, i]],
        cons([lsym("b", i), [sym("i64-vec-ref"), b, i]], acc)
      ));
    }
  });
  const scaled = ((self, i, acc) => {
    if ((i > 9n)) {
      return acc;
    } else {
      return self(self, (i + 1n), append(
        acc,
        cons(
          [lsym("b19_", i), [sym("fx*"), 19n, lsym("b", i)]],
          ((al_mod(i, 2n) === 1n) ? [[lsym("a2_", i), [sym("fx*"), 2n, lsym("a", i)]]] : null)
        )
      ));
    }
  });
  const bnds = scaled(scaled, 1n, loads(loads, 9n, null));
  return [sym("let*"), bnds, cons(sym("fp-reduce"), coeffs(coeffs, 9n, null))];
}

/**
 * Emit the unrolled radix-2^25.5 square: each pair i < j counts twice, odd-odd pairs double again and pairs with
 * i+j >= 10 fold by 19 (so 55 limb products instead of 100).
 */
// macro
function acr_tls__fpSquareBody(a) {
  const asym = ((i) => {
    return stringToSymbol(("a" + al_str(i)));
  });
  const sumFold = ((self, acc, xs) => {
    if ((xs === null)) {
      return acc;
    } else {
      return self(self, [sym("fx+"), acc, head(xs)], tail(xs));
    }
  });
  const sumList = ((xs) => {
    return sumFold(sumFold, head(xs), tail(xs));
  });
  const loads = ((self, i, acc) => {
    if ((i < 0n)) {
      return acc;
    } else {
      return self(self, (i - 1n), cons([asym(i), [sym("i64-vec-ref"), a, i]], acc));
    }
  });
  const term = ((i, j) => {
    const f = (((i < j) ? 2n : 1n) * (((al_mod(i, 2n) === 1n) && (al_mod(j, 2n) === 1n)) ? 2n : 1n) * (((i + j) >= 10n) ? 19n : 1n));
    const prod = [sym("fx*"), asym(i), asym(j)];
    if ((f === 1n)) {
      return prod;
    } else {
      return [sym("fx*"), f, prod];
    }
  });
  const pairs = ((self, k, i, acc) => {
    if ((i > 9n)) {
      return reverse(acc);
    } else {
      const j = al_mod(((k - i) + 10n), 10n);
      return self(self, k, (i + 1n), ((i <= j) ? cons(term(i, j), acc) : acc));
    }
  });
  const coeffs = ((self, k, acc) => {
    if ((k < 0n)) {
      return acc;
    } else {
      return self(self, (k - 1n), cons(sumList(pairs(pairs, k, 0n, null)), acc));
    }
  });
  return [sym("let*"), loads(loads, 9n, null), cons(sym("fp-reduce"), coeffs(coeffs, 9n, null))];
}

/**
 * Carry ten nonnegative limb sums once through every limb (folding 2^255 -> 19) and once more from limb 0 into
 * limb 1, then materialize one Field vector. Each limb ends within its width except limb 1, which may exceed
 * 2^25 by less than 2^13; with such inputs every product coefficient stays below 125*2^52 < 2^59, inside the
 * signed 61-bit fixnum range.
 */
// local
/** @param {bigint} v0 @param {bigint} v1 @param {bigint} v2 @param {bigint} v3 @param {bigint} v4 @param {bigint} v5 @param {bigint} v6 @param {bigint} v7 @param {bigint} v8 @param {bigint} v9 @returns {Field} */
function acr_tls__fpReduce(v0, v1, v2, v3, v4, v5, v6, v7, v8, v9) {
  return acr_tls__fpReducePasses(1n);
}

/** Add two field elements modulo p. */
// local
/** @param {Field} a @param {Field} b @returns {Field} */
function acr_tls__fpAdd(a, b) {
  return acr_tls__fpBinopReduce(fxPlus, a, b);
}

/** Subtract two field elements modulo p (adding 4p keeps every limb nonnegative). */
// local
/** @param {Field} a @param {Field} b @returns {Field} */
function acr_tls__fpSub(a, b) {
  return acr_tls__fpSubReduce(a, b);
}

/** Reduced schoolbook product of two reduced elements (see fp-reduce for the coefficient bound). */
// local
/** @param {Field} a @param {Field} b @returns {Field} */
function acr_tls__fpMul(a, b) {
  return acr_tls__fpMulBody(a, b);
}

/** Multiply by the public Montgomery coefficient without a full convolution. */
// local
/** @param {Field} a @param {bigint} k @returns {Field} */
function acr_tls__fpScale(a, k) {
  return acr_tls__fpScaleReduce(a, k);
}

/**
 * Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
 * an X25519 scalar bit.
 */
// local
/** @param {Field} a @param {Field} b @param {bigint} bit @returns {Field} */
function acr_tls__fpSelect(a, b, bit) {
  const mask = al_wrap((-bit));
  const r = acr_tls__fpSelectLimbs(a, b, mask);
  return r;
}

/** Square in radix 2^25.5 with a fixed access pattern; the coefficient bound matches fp-mul. */
// local
/** @param {Field} a @returns {Field} */
function acr_tls__fpSquare(a) {
  return acr_tls__fpSquareBody(a);
}

/** Repeated squares over a fixed field exponent or addition-chain segment. */
// local
/** @param {Field} a @param {bigint} count @returns {Field} */
function acr_tls__fpSquares(a, count) {
  if ((count === 0n)) {
    return a;
  } else {
    return acr_tls__fpSquares(acr_tls__fpSquare(a), al_wrap((count - 1n)));
  }
}

/** Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root. */
// local
/** @param {Field} z @returns {[Field, Field]} */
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
/** @param {Field} z @returns {Field} */
function acr_tls__fpInv(z) {
  const chain = acr_tls__fpChain250(z);
  return acr_tls__fpMul(acr_tls__fpSquares(head(chain), 5n), tail(chain));
}

/**
 * Advance the RFC 7748 Montgomery ladder in projective coordinates.
 * The ladder uses fixed-width field operations and masked swaps on every scalar bit.
 */
// local
/** @param {string} scalar @param {Field} u @param {bigint} i @param {Field} x2 @param {Field} z2 @param {Field} x3 @param {Field} z3 @param {bigint} swap @returns {string} */
function acr_tls__x25519Ladder(scalar, u, i, x2, z2, x3, z3, swap) {
  if ((i < 0n)) {
    const x = acr_tls__fpSelect(x2, x3, swap);
    const z = acr_tls__fpSelect(z2, z3, swap);
    return fpToBytes(acr_tls__fpMul(x, acr_tls__fpInv(z)));
  } else {
    const bit = scalarBit(scalar, i);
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
    return acr_tls__x25519Ladder(scalar, u, al_wrap((i - 1n)), acr_tls__fpMul(aa, bb), acr_tls__fpMul(e, acr_tls__fpAdd(aa, acr_tls__fpScale(e, 121665n))), acr_tls__fpSquare(sum_2), acr_tls__fpMul(u, acr_tls__fpSquare(diff)), bit);
  }
}

/** Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys. */
/** @param {string} k @param {string} u @returns {string} */
function acr_tls__x25519Scalarmult(k, u) {
  if (((!(al_len(k) === 32n)) || (!(al_len(u) === 32n)))) {
    throw new Error("X25519 requires 32-byte inputs");
  } else {
    const coord = fpLoad(u);
    return acr_tls__x25519Ladder(x25519ClampScalar(k), coord, 254n, fpSmall(1n), fpSmall(0n), coord, fpSmall(1n), 0n);
  }
}

/**
 * X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the fixed-base
 * comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
 */
/** @param {string} k @returns {string} */
function acr_tls__x25519Base(k) {
  if ((!(al_len(k) === 32n))) {
    throw new Error("X25519 requires 32-byte inputs");
  } else {
    const pt = acr_tls__edScalarmultBase(x25519ClampScalar(k));
    const y = nth(1n, pt);
    const z = nth(2n, pt);
    return fpToBytes(acr_tls__fpMul(acr_tls__fpAdd(z, y), acr_tls__fpInv(acr_tls__fpSub(z, y))));
  }
}

/** Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers. */
// macro
function acr_tls__chacha20UnrolledXor64(key, ctr, nonce, data, off) {
  const xsym = ((i) => {
    return stringToSymbol(("x" + al_str(i)));
  });
  const rot32 = ((v, l, r) => {
    return [sym("fxand"), [sym("fxor"), [sym("fxshl"), v, l], [sym("fxshr"), v, r]], 4294967295n];
  });
  const qrStep = ((a, b, d, l, r, acc) => {
    return cons(
      [d, rot32(d, l, r)],
      cons([d, [sym("fxxor"), d, a]], cons([a, [sym("fxand"), [sym("fx+"), a, b], 4294967295n]], acc))
    );
  });
  const qr = ((ia, ib, ic, id, acc) => {
    const a = xsym(ia);
    const b = xsym(ib);
    const c = xsym(ic);
    const d = xsym(id);
    return qrStep(c, d, b, 7n, 25n, qrStep(a, b, d, 8n, 24n, qrStep(c, d, b, 12n, 20n, qrStep(a, b, d, 16n, 16n, acc))));
  });
  const dr = ((acc) => {
    return qr(3n, 4n, 9n, 14n, qr(2n, 7n, 8n, 13n, qr(1n, 6n, 11n, 12n, qr(0n, 5n, 10n, 15n, qr(3n, 7n, 11n, 15n, qr(2n, 6n, 10n, 14n, qr(1n, 5n, 9n, 13n, qr(0n, 4n, 8n, 12n, acc))))))));
  });
  const rounds = ((self, n, acc) => {
    if ((n <= 0n)) {
      return acc;
    } else {
      return self(self, (n - 1n), dr(acc));
    }
  });
  const initBnds = [
    [sym("k0"), [sym("bytes-u32-at"), key, 0n]],
    [sym("k1"), [sym("bytes-u32-at"), key, 4n]],
    [sym("k2"), [sym("bytes-u32-at"), key, 8n]],
    [sym("k3"), [sym("bytes-u32-at"), key, 12n]],
    [sym("k4"), [sym("bytes-u32-at"), key, 16n]],
    [sym("k5"), [sym("bytes-u32-at"), key, 20n]],
    [sym("k6"), [sym("bytes-u32-at"), key, 24n]],
    [sym("k7"), [sym("bytes-u32-at"), key, 28n]],
    [sym("n0"), [sym("bytes-u32-at"), nonce, 0n]],
    [sym("n1"), [sym("bytes-u32-at"), nonce, 4n]],
    [sym("n2"), [sym("bytes-u32-at"), nonce, 8n]],
    [sym("x0"), 1634760805n],
    [sym("x1"), 857760878n],
    [sym("x2"), 2036477234n],
    [sym("x3"), 1797285236n],
    [sym("x4"), sym("k0")],
    [sym("x5"), sym("k1")],
    [sym("x6"), sym("k2")],
    [sym("x7"), sym("k3")],
    [sym("x8"), sym("k4")],
    [sym("x9"), sym("k5")],
    [sym("x10"), sym("k6")],
    [sym("x11"), sym("k7")],
    [sym("x12"), ctr],
    [sym("x13"), sym("n0")],
    [sym("x14"), sym("n1")],
    [sym("x15"), sym("n2")]
  ];
  const inits = [
    1634760805n,
    857760878n,
    2036477234n,
    1797285236n,
    sym("k0"),
    sym("k1"),
    sym("k2"),
    sym("k3"),
    sym("k4"),
    sym("k5"),
    sym("k6"),
    sym("k7"),
    ctr,
    sym("n0"),
    sym("n1"),
    sym("n2")
  ];
  const outWords = ((self, i, ys, acc) => {
    if ((ys === null)) {
      return cons(sym("cat"), reverse(acc));
    } else {
      const pos = ((i === 0n) ? off : [sym("fx+"), off, (i * 4n)]);
      return self(self, (i + 1n), tail(ys), cons(
        [
          sym("bytes-u32"),
          [sym("fxxor"), [sym("fx+"), xsym(i), head(ys)], [sym("bytes-u32-at"), data, pos]]
        ],
        acc
      ));
    }
  });
  const allBnds = reverse(rounds(rounds, 10n, reverse(initBnds)));
  return [sym("let*"), allBnds, outWords(outWords, 0n, inits, null)];
}

/**
 * XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
 * are unrolled at compile time into flat locals so the state stays in registers/frame.
 */
// local
/** @param {string} key @param {bigint} ctr @param {string} nonce @param {string} data @param {bigint} off @returns {string} */
function acr_tls__chacha20Xor64(key, ctr, nonce, data, off) {
  return acr_tls__chacha20UnrolledXor64(key, ctr, nonce, data, off);
}

/** Produce a block after the caller has checked key, nonce and counter bounds. */
// local
/** @param {string} key @param {bigint} counter @param {string} nonce @returns {string} */
function acr_tls__chacha20BlockCore(key, counter, nonce) {
  return acr_tls__chacha20Xor64(key, counter, nonce, zeroBytes(64n), 0n);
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

/**
 * Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
 * Only a final partial block slices its input and keystream.
 */
// local
/** @param {string} key @param {bigint} ctr @param {string} nonce @param {string} data @param {bigint} off @param {bigint} end @param {readonly string[]} acc @returns {string} */
function acr_tls__chacha20Stream(key, ctr, nonce, data, off, end, acc) {
  const rem = al_wrap((end - off));
  if ((rem <= 0n)) {
    return bytesConcat(reverse(acc));
  } else if ((rem >= 64n)) {
    return acr_tls__chacha20Stream(key, al_wrap((ctr + 1n)), nonce, data, al_wrap((off + 64n)), end, cons(acr_tls__chacha20Xor64(key, ctr, nonce, data, off), acc));
  } else {
    return bytesConcat(
      reverse(
        cons(
          bytesXor(al_sub(data, off, end), al_sub((acr_tls__chacha20BlockCore(key, ctr, nonce)), 0n, rem)),
          acc
        )
      )
    );
  }
}

/** Encrypt/decrypt a stream without ever reusing block counter zero on overflow. */
/** @param {string} key @param {bigint} counter @param {string} nonce @param {string} plaintext @returns {string} */
function acr_tls__chacha20Encrypt(key, counter, nonce, plaintext) {
  if (al_truthy(acr_tls__chacha20InputsOk(key, counter, nonce, al_len(plaintext)))) {
    return acr_tls__chacha20Stream(key, counter, nonce, plaintext, 0n, al_len(plaintext), null);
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
/** @param {string} key @param {string} msg @param {bigint} i @param {bigint} n @param {readonly [string, bigint][]} segs @param {boolean} padded @param {bigint} r0 @param {bigint} r1 @param {bigint} r2 @param {bigint} r3 @param {bigint} r4 @param {bigint} h0 @param {bigint} h1 @param {bigint} h2 @param {bigint} h3 @param {bigint} h4 @returns {string} */
function acr_tls__poly1305Loop(key, msg, i, n, segs, padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4) {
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
    return acr_tls__poly1305Loop(key, msg, al_wrap((i + 16n)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26n))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask));
  } else if ((segs === null)) {
    return acr_tls__poly1305Finish(key, h0, h1, h2, h3, h4);
  } else {
    const seg = head(segs);
    return acr_tls__poly1305Loop(key, head(seg), 0n, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4);
  }
}

/** Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs. */
// local
/** @param {string} key @param {string} msg @param {bigint} n @param {readonly [string, bigint][]} segs @param {boolean} padded @returns {string} */
function acr_tls__poly1305Run(key, msg, n, segs, padded) {
  return acr_tls__poly1305Loop(key, msg, 0n, n, segs, padded, (bytesU32At(key, 0n) & 67108863n), ((bytesU32At(key, 3n) >> 2n) & 67108611n), ((bytesU32At(key, 6n) >> 4n) & 67092735n), ((bytesU32At(key, 9n) >> 6n) & 66076671n), ((bytesU32At(key, 12n) >> 8n) & 1048575n), 0n, 0n, 0n, 0n, 0n);
}

/** Clamp r as five limbs and authenticate msg with a 32-byte one-time key. */
/** @param {string} key @param {string} msg @returns {string} */
function acr_tls__poly1305Mac(key, msg) {
  if ((!(al_len(key) === 32n))) {
    throw new Error("Poly1305 requires a 32-byte key");
  } else {
    return acr_tls__poly1305Run(key, msg, al_len(msg), null, null);
  }
}

/**
 * RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
 * in place instead of first concatenating the whole construction.
 */
// local
/** @param {string} polyKey @param {string} aad @param {string} ct @param {bigint} ctLen @returns {string} */
function acr_tls__aeadTag(polyKey, aad, ct, ctLen) {
  return acr_tls__poly1305Run(polyKey, aad, al_len(aad), [cons(ct, ctLen), cons((bytesU64(al_len(aad)) + bytesU64(ctLen)), 16n)], true);
}

/** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__aeadEncrypt(key, nonce, aad, plaintext) {
  const polyKey = al_sub((acr_tls__chacha20Block(key, 0n, nonce)), 0n, 32n);
  const ct = acr_tls__chacha20Encrypt(key, 1n, nonce, plaintext);
  return (ct + acr_tls__aeadTag(polyKey, aad, ct, al_len(ct)));
}

/**
 * AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
 * time over the ciphertext prefix in place, before any plaintext is produced.
 */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ciphertextTag @returns {(string | null)} */
function acr_tls__aeadDecrypt(key, nonce, aad, ciphertextTag) {
  const total = al_len(ciphertextTag);
  if (((total < 16n) ||
    (!(al_truthy(acr_tls__chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
    return null;
  } else {
    const ctLen = al_wrap((total - 16n));
    const polyKey = al_sub((acr_tls__chacha20Block(key, 0n, nonce)), 0n, 32n);
    const expected = acr_tls__aeadTag(polyKey, aad, ciphertextTag, ctLen);
    if (al_truthy(bytesCtEq(al_sub(ciphertextTag, ctLen, total), expected))) {
      return acr_tls__chacha20Stream(key, 1n, nonce, ciphertextTag, 0n, ctLen, null);
    } else {
      return null;
    }
  }
}

/** Concatenate 16 byte values into one S-box row. */
// local
/** @param {bigint} a @param {bigint} b @param {bigint} c @param {bigint} d @param {bigint} e @param {bigint} f @param {bigint} g @param {bigint} h @param {bigint} i @param {bigint} j @param {bigint} k @param {bigint} l @param {bigint} m @param {bigint} n @param {bigint} o @param {bigint} p @returns {string} */
function acr_tls__bytes16(a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p) {
  return (bytesByte(a) + bytesByte(b) + bytesByte(c) + bytesByte(d) + bytesByte(e) + bytesByte(f) + bytesByte(g) + bytesByte(h) + bytesByte(i) + bytesByte(j) + bytesByte(k) + bytesByte(l) + bytesByte(m) + bytesByte(n) + bytesByte(o) + bytesByte(p));
}

/** FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte. */
// local
/** @returns {string} */
function acr_tls__aesSbox() {
  return bytesConcat(
    [
      acr_tls__bytes16(99n, 124n, 119n, 123n, 242n, 107n, 111n, 197n, 48n, 1n, 103n, 43n, 254n, 215n, 171n, 118n),
      acr_tls__bytes16(202n, 130n, 201n, 125n, 250n, 89n, 71n, 240n, 173n, 212n, 162n, 175n, 156n, 164n, 114n, 192n),
      acr_tls__bytes16(183n, 253n, 147n, 38n, 54n, 63n, 247n, 204n, 52n, 165n, 229n, 241n, 113n, 216n, 49n, 21n),
      acr_tls__bytes16(4n, 199n, 35n, 195n, 24n, 150n, 5n, 154n, 7n, 18n, 128n, 226n, 235n, 39n, 178n, 117n),
      acr_tls__bytes16(9n, 131n, 44n, 26n, 27n, 110n, 90n, 160n, 82n, 59n, 214n, 179n, 41n, 227n, 47n, 132n),
      acr_tls__bytes16(83n, 209n, 0n, 237n, 32n, 252n, 177n, 91n, 106n, 203n, 190n, 57n, 74n, 76n, 88n, 207n),
      acr_tls__bytes16(208n, 239n, 170n, 251n, 67n, 77n, 51n, 133n, 69n, 249n, 2n, 127n, 80n, 60n, 159n, 168n),
      acr_tls__bytes16(81n, 163n, 64n, 143n, 146n, 157n, 56n, 245n, 188n, 182n, 218n, 33n, 16n, 255n, 243n, 210n),
      acr_tls__bytes16(205n, 12n, 19n, 236n, 95n, 151n, 68n, 23n, 196n, 167n, 126n, 61n, 100n, 93n, 25n, 115n),
      acr_tls__bytes16(96n, 129n, 79n, 220n, 34n, 42n, 144n, 136n, 70n, 238n, 184n, 20n, 222n, 94n, 11n, 219n),
      acr_tls__bytes16(224n, 50n, 58n, 10n, 73n, 6n, 36n, 92n, 194n, 211n, 172n, 98n, 145n, 149n, 228n, 121n),
      acr_tls__bytes16(231n, 200n, 55n, 109n, 141n, 213n, 78n, 169n, 108n, 86n, 244n, 234n, 101n, 122n, 174n, 8n),
      acr_tls__bytes16(186n, 120n, 37n, 46n, 28n, 166n, 180n, 198n, 232n, 221n, 116n, 31n, 75n, 189n, 139n, 138n),
      acr_tls__bytes16(112n, 62n, 181n, 102n, 72n, 3n, 246n, 14n, 97n, 53n, 87n, 185n, 134n, 193n, 29n, 158n),
      acr_tls__bytes16(225n, 248n, 152n, 17n, 105n, 217n, 142n, 148n, 155n, 30n, 135n, 233n, 206n, 85n, 40n, 223n),
      acr_tls__bytes16(140n, 161n, 137n, 13n, 191n, 230n, 66n, 104n, 65n, 153n, 45n, 15n, 176n, 84n, 187n, 22n)
    ]
  );
}

/** GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte. */
// local
/** @param {bigint} a @returns {bigint} */
function acr_tls__aesXtime(a) {
  return ((al_wrap((a << 1n)) & 255n) ^ (27n & al_wrap((0n - (a >> 7n)))));
}

/** Eleven AES-128 round keys as 44 little-endian 32-bit words. */
/** @typedef {bigint[]} AcrTls__AesKeys */

/** S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table. */
// local
/** @param {string} sbox @param {bigint} a @param {bigint} b @param {bigint} c @param {bigint} d @returns {bigint} */
function acr_tls__aesSubShift(sbox, a, b, c, d) {
  return ((al_at(sbox, (a & 255n)) | al_wrap((al_at(sbox, ((b >> 8n) & 255n)) << 8n))) | (al_wrap((al_at(sbox, ((c >> 16n) & 255n)) << 16n)) | al_wrap((al_at(sbox, (d >> 24n)) << 24n))));
}

/** MixColumns of one little-endian packed column u, then AddRoundKey rk. */
// local
/** @param {bigint} u @param {bigint} rk @returns {bigint} */
function acr_tls__aesMixColumn(u, rk) {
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
/** @param {string} sbox @param {bigint} i @param {bigint} rcon @param {bigint} w0 @param {bigint} w1 @param {bigint} w2 @param {bigint} w3 @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_tls__aes128Expand(sbox, i, rcon, w0, w1, w2, w3, acc) {
  if ((i === 44n)) {
    return reverse(acc);
  } else {
    const word0 = al_bool(((i & 3n) === 0n));
    const rot = ((w3 >> 8n) | al_wrap(((w3 & 255n) << 24n)));
    const w = (al_truthy(word0) ? ((w0 ^ rcon) ^ acr_tls__aesSubShift(sbox, rot, rot, rot, rot)) : (w0 ^ w3));
    return acr_tls__aes128Expand(sbox, al_wrap((i + 1n)), (al_truthy(word0) ? acr_tls__aesXtime(rcon) : rcon), w1, w2, w3, w, cons(w, acc));
  }
}

/** Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector. */
// local
/** @param {string} sbox @param {string} key @returns {AcrTls__AesKeys} */
function acr_tls__aes128KeySchedule(sbox, key) {
  const k0 = bytesU32At(key, 0n);
  const k1 = bytesU32At(key, 4n);
  const k2 = bytesU32At(key, 8n);
  const k3 = bytesU32At(key, 12n);
  const ks = [...acr_tls__aes128Expand(sbox, 4n, 1n, k0, k1, k2, k3, [k3, k2, k1, k0])];
  return ks;
}

/** Emit 10-round unrolled AES-128 encryption and XOR with data[off..off+16) in flat let* locals. */
// macro
function acr_tls__aes128UnrolledXor(sbox, ks, w0, w1, w2, w3, data, off) {
  const addRound = ((r, acc) => {
    const base = (r * 4n);
    return cons(
      [sym("s3"), sym("t3")],
      cons(
        [sym("s2"), sym("t2")],
        cons(
          [sym("s1"), sym("t1")],
          cons(
            [sym("s0"), sym("t0")],
            cons(
              [
                sym("t3"),
                [
                  sym("aes-mix-column"),
                  [sym("aes-sub-shift"), sbox, sym("s3"), sym("s0"), sym("s1"), sym("s2")],
                  [sym("i64-vec-ref"), ks, (base + 3n)]
                ]
              ],
              cons(
                [
                  sym("t2"),
                  [
                    sym("aes-mix-column"),
                    [sym("aes-sub-shift"), sbox, sym("s2"), sym("s3"), sym("s0"), sym("s1")],
                    [sym("i64-vec-ref"), ks, (base + 2n)]
                  ]
                ],
                cons(
                  [
                    sym("t1"),
                    [
                      sym("aes-mix-column"),
                      [sym("aes-sub-shift"), sbox, sym("s1"), sym("s2"), sym("s3"), sym("s0")],
                      [sym("i64-vec-ref"), ks, (base + 1n)]
                    ]
                  ],
                  cons(
                    [
                      sym("t0"),
                      [
                        sym("aes-mix-column"),
                        [sym("aes-sub-shift"), sbox, sym("s0"), sym("s1"), sym("s2"), sym("s3")],
                        [sym("i64-vec-ref"), ks, base]
                      ]
                    ],
                    acc
                  )
                )
              )
            )
          )
        )
      )
    );
  });
  const rounds = ((self, r, acc) => {
    if ((r >= 10n)) {
      return acc;
    } else {
      return self(self, (r + 1n), addRound(r, acc));
    }
  });
  const init = [
    [sym("s3"), [sym("fxxor"), w3, [sym("i64-vec-ref"), ks, 3n]]],
    [sym("s2"), [sym("fxxor"), w2, [sym("i64-vec-ref"), ks, 2n]]],
    [sym("s1"), [sym("fxxor"), w1, [sym("i64-vec-ref"), ks, 1n]]],
    [sym("s0"), [sym("fxxor"), w0, [sym("i64-vec-ref"), ks, 0n]]]
  ];
  const finalWord = ((a, b, c, d, ki, byteOff) => {
    const pos = ((byteOff === 0n) ? off : [sym("fx+"), off, byteOff]);
    return [
      sym("bytes-u32"),
      [
        sym("fxxor"),
        [sym("fxxor"), [sym("aes-sub-shift"), sbox, a, b, c, d], [sym("i64-vec-ref"), ks, ki]],
        [sym("bytes-u32-at"), data, pos]
      ]
    ];
  });
  return [
    sym("let*"),
    reverse(rounds(rounds, 1n, init)),
    [
      sym("cat"),
      finalWord(sym("s0"), sym("s1"), sym("s2"), sym("s3"), 40n, 0n),
      finalWord(sym("s1"), sym("s2"), sym("s3"), sym("s0"), 41n, 4n),
      finalWord(sym("s2"), sym("s3"), sym("s0"), sym("s1"), 42n, 8n),
      finalWord(sym("s3"), sym("s0"), sym("s1"), sym("s2"), 43n, 12n)
    ]
  ];
}

/**
 * Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
 * All ten rounds are unrolled at compile time into flat locals so state stays in registers.
 */
// local
/** @param {string} sbox @param {AcrTls__AesKeys} ks @param {bigint} w0 @param {bigint} w1 @param {bigint} w2 @param {bigint} w3 @param {string} data @param {bigint} off @returns {string} */
function acr_tls__aesXorBlock(sbox, ks, w0, w1, w2, w3, data, off) {
  return acr_tls__aes128UnrolledXor(sbox, ks, w0, w1, w2, w3, data, off);
}

/** Encrypt one 16-byte block. */
// local
/** @param {string} sbox @param {AcrTls__AesKeys} ks @param {string} input @returns {string} */
function acr_tls__aes128Block(sbox, ks, input) {
  return acr_tls__aesXorBlock(sbox, ks, bytesU32At(input, 0n), bytesU32At(input, 4n), bytesU32At(input, 8n), bytesU32At(input, 12n), zeroBytes(16n), 0n);
}

/** Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes. */
// local
/** @param {bigint} v @returns {bigint} */
function acr_tls__bswap32(v) {
  return ((al_wrap(((v & 255n) << 24n)) | al_wrap(((v & 65280n) << 8n))) | (((v >> 8n) & 65280n) | (v >> 24n)));
}

/** XOR two 16-byte blocks in four 32-bit lanes. */
// local
/** @param {string} a @param {string} b @returns {string} */
function acr_tls__block16Xor(a, b) {
  return (bytesU32((bytesU32At(a, 0n) ^ bytesU32At(b, 0n))) + bytesU32((bytesU32At(a, 4n) ^ bytesU32At(b, 4n))) + bytesU32((bytesU32At(a, 8n) ^ bytesU32At(b, 8n))) + bytesU32((bytesU32At(a, 12n) ^ bytesU32At(b, 12n))));
}

/** Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free. */
// local
/** @param {bigint} xa @param {bigint} xb @param {bigint} xc @param {bigint} y @returns {bigint} */
function acr_tls__clmul32x16(xa, xb, xc, y) {
  const ya = (y & 37449n);
  const yb = (y & 9362n);
  const yc = (y & 18724n);
  return (((((al_wrap((xa * ya)) ^ al_wrap((xb * yc))) ^ al_wrap((xc * yb))) & 40210710958665n) | (((al_wrap((xa * yb)) ^ al_wrap((xb * ya))) ^ al_wrap((xc * yc))) & 80421421917330n)) | (((al_wrap((xa * yc)) ^ al_wrap((xb * yb))) ^ al_wrap((xc * ya))) & 160842843834660n));
}

/** Right shift of a 128-bit value by s, for the word whose next higher word is hi. */
// local
/** @param {bigint} hi @param {bigint} lo @param {bigint} s @returns {bigint} */
function acr_tls__shr128Word(hi, lo, s) {
  return (((lo >> (s & 63n)) | al_wrap((hi << (al_wrap((32n - s)) & 63n)))) & 4294967295n);
}

/** Emit branch-free Karatsuba GF(2^128) multiplication of (y xor block) * h into z0..z3, then evaluate body. */
// macro
function acr_tls__ghashKaratsubaStep(data, off, y0, y1, y2, y3, h0, h1, h2, h3, body) {
  const psym = ((pfx, name) => {
    return stringToSymbol((pfx + name));
  });
  const clmul32 = ((pfx, xExpr, yExpr, out0, out1, acc) => {
    const vx = psym(pfx, "_x");
    const vy = psym(pfx, "_y");
    const xa = psym(pfx, "_xa");
    const xb = psym(pfx, "_xb");
    const xc = psym(pfx, "_xc");
    const rl = psym(pfx, "_rl");
    const rh = psym(pfx, "_rh");
    return cons(
      [out1, [sym("fxxor"), [sym("fxshr"), rh, 16n], [sym("fxshr"), rl, 32n]]],
      cons(
        [out0, [sym("fxand"), [sym("fxxor"), rl, [sym("fxshl"), rh, 16n]], 4294967295n]],
        cons(
          [rh, [sym("clmul-32x16"), xa, xb, xc, [sym("fxshr"), vy, 16n]]],
          cons(
            [rl, [sym("clmul-32x16"), xa, xb, xc, [sym("fxand"), vy, 65535n]]],
            cons(
              [xc, [sym("fxand"), vx, 613566756n]],
              cons(
                [xb, [sym("fxand"), vx, 2454267026n]],
                cons([xa, [sym("fxand"), vx, 1227133513n]], cons([vy, yExpr], cons([vx, xExpr], acc)))
              )
            )
          )
        )
      )
    );
  });
  const clmul64 = ((pfx, u1E, u0E, v1E, v0E, acc) => {
    const u1 = psym(pfx, "_u1");
    const u0 = psym(pfx, "_u0");
    const v1 = psym(pfx, "_v1");
    const v0 = psym(pfx, "_v0");
    const l0 = psym(pfx, "_l0");
    const l1 = psym(pfx, "_l1");
    const hh0 = psym(pfx, "_h0");
    const hh1 = psym(pfx, "_h1");
    const m0 = psym(pfx, "_m0");
    const m1 = psym(pfx, "_m1");
    const acc0 = cons([v0, v0E], cons([v1, v1E], cons([u0, u0E], cons([u1, u1E], acc))));
    const acc1 = clmul32((pfx + "_l"), u0, v0, l0, l1, acc0);
    const acc2 = clmul32((pfx + "_h"), u1, v1, hh0, hh1, acc1);
    const acc3 = clmul32((pfx + "_m"), [sym("fxxor"), u0, u1], [sym("fxxor"), v0, v1], m0, m1, acc2);
    return cons(
      [psym(pfx, "0"), l0],
      cons(
        [psym(pfx, "1"), [sym("fxxor"), l1, [sym("fxxor"), m0, [sym("fxxor"), l0, hh0]]]],
        cons(
          [psym(pfx, "2"), [sym("fxxor"), hh0, [sym("fxxor"), m1, [sym("fxxor"), l1, hh1]]]],
          cons([psym(pfx, "3"), hh1], acc3)
        )
      )
    );
  });
  const init = [
    [
      sym("a3"),
      [sym("fxxor"), y3, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 12n]]]]
    ],
    [
      sym("a2"),
      [sym("fxxor"), y2, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 8n]]]]
    ],
    [
      sym("a1"),
      [sym("fxxor"), y1, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 4n]]]]
    ],
    [sym("a0"), [sym("fxxor"), y0, [sym("bswap32"), [sym("bytes-u32-at"), data, off]]]]
  ];
  const afterMuls = clmul64("pm", [sym("fxxor"), sym("a0"), sym("a2")], [sym("fxxor"), sym("a1"), sym("a3")], [sym("fxxor"), h0, h2], [sym("fxxor"), h1, h3], clmul64("ph", sym("a0"), sym("a1"), h0, h1, clmul64("pl", sym("a2"), sym("a3"), h2, h3, init)));
  const shrMix = ((hi, lo) => {
    return [
      sym("fxxor"),
      [sym("fxxor"), lo, [sym("shr128-word"), hi, lo, 1n]],
      [sym("fxxor"), [sym("shr128-word"), hi, lo, 2n], [sym("shr128-word"), hi, lo, 7n]]
    ];
  });
  const reduceBnds = [
    [
      sym("p2"),
      [sym("fxxor"), sym("pl2"), [sym("fxxor"), sym("pm0"), [sym("fxxor"), sym("pl0"), sym("ph0")]]]
    ],
    [
      sym("p3"),
      [sym("fxxor"), sym("pl3"), [sym("fxxor"), sym("pm1"), [sym("fxxor"), sym("pl1"), sym("ph1")]]]
    ],
    [
      sym("p4"),
      [sym("fxxor"), sym("ph0"), [sym("fxxor"), sym("pm2"), [sym("fxxor"), sym("pl2"), sym("ph2")]]]
    ],
    [
      sym("p5"),
      [sym("fxxor"), sym("ph1"), [sym("fxxor"), sym("pm3"), [sym("fxxor"), sym("pl3"), sym("ph3")]]]
    ],
    [sym("d0"), [sym("fxand"), [sym("fxshl"), sym("pl0"), 1n], 4294967295n]],
    [
      sym("d1"),
      [
        sym("fxand"),
        [sym("fxor"), [sym("fxshl"), sym("pl1"), 1n], [sym("fxshr"), sym("pl0"), 31n]],
        4294967295n
      ]
    ],
    [
      sym("d2"),
      [
        sym("fxand"),
        [sym("fxor"), [sym("fxshl"), sym("p2"), 1n], [sym("fxshr"), sym("pl1"), 31n]],
        4294967295n
      ]
    ],
    [
      sym("d3"),
      [
        sym("fxand"),
        [sym("fxor"), [sym("fxshl"), sym("p3"), 1n], [sym("fxshr"), sym("p2"), 31n]],
        4294967295n
      ]
    ],
    [
      sym("e3"),
      [
        sym("fxand"),
        [
          sym("fxxor"),
          [sym("fxxor"), [sym("fxshl"), sym("d0"), 31n], [sym("fxshl"), sym("d0"), 30n]],
          [sym("fxshl"), sym("d0"), 25n]
        ],
        4294967295n
      ]
    ],
    [
      sym("f0"),
      [
        sym("fxxor"),
        [sym("fxxor"), sym("e3"), [sym("fxshr"), sym("e3"), 1n]],
        [sym("fxxor"), [sym("fxshr"), sym("e3"), 2n], [sym("fxshr"), sym("e3"), 7n]]
      ]
    ],
    [
      sym("z0"),
      [
        sym("fxxor"),
        [
          sym("fxxor"),
          [
            sym("fxand"),
            [sym("fxor"), [sym("fxshl"), sym("ph3"), 1n], [sym("fxshr"), sym("ph2"), 31n]],
            4294967295n
          ],
          sym("f0")
        ],
        [
          sym("fxxor"),
          [sym("fxxor"), sym("d3"), [sym("fxshr"), sym("d3"), 1n]],
          [sym("fxxor"), [sym("fxshr"), sym("d3"), 2n], [sym("fxshr"), sym("d3"), 7n]]
        ]
      ]
    ],
    [
      sym("z1"),
      [
        sym("fxxor"),
        [
          sym("fxand"),
          [sym("fxor"), [sym("fxshl"), sym("ph2"), 1n], [sym("fxshr"), sym("p5"), 31n]],
          4294967295n
        ],
        shrMix(sym("d3"), sym("d2"))
      ]
    ],
    [
      sym("z2"),
      [
        sym("fxxor"),
        [
          sym("fxand"),
          [sym("fxor"), [sym("fxshl"), sym("p5"), 1n], [sym("fxshr"), sym("p4"), 31n]],
          4294967295n
        ],
        shrMix(sym("d2"), sym("d1"))
      ]
    ],
    [
      sym("z3"),
      [
        sym("fxxor"),
        [
          sym("fxand"),
          [sym("fxor"), [sym("fxshl"), sym("p4"), 1n], [sym("fxshr"), sym("p3"), 31n]],
          4294967295n
        ],
        shrMix(sym("d1"), sym("d0"))
      ]
    ]
  ];
  return [sym("let*"), append(reverse(afterMuls), reduceBnds), body];
}

/**
 * Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
 * h0..h3, using branch-free table-free Karatsuba carry-less multiplication unrolled at compile time.
 */
// local
/** @param {string} data @param {bigint} off @param {bigint} end @param {readonly [string, bigint][]} segs @param {bigint} h0 @param {bigint} h1 @param {bigint} h2 @param {bigint} h3 @param {bigint} y0 @param {bigint} y1 @param {bigint} y2 @param {bigint} y3 @returns {string} */
function acr_tls__ghashLoop(data, off, end, segs, h0, h1, h2, h3, y0, y1, y2, y3) {
  const rem = al_wrap((end - off));
  if ((rem >= 16n)) {
    return acr_tls__ghashKaratsubaStep(data, off, y0, y1, y2, y3, h0, h1, h2, h3, acr_tls__ghashLoop(data, al_wrap((off + 16n)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3));
  } else if ((rem > 0n)) {
    return acr_tls__ghashLoop((al_sub(data, off, end) + zeroBytes(al_wrap((16n - rem)))), 0n, 16n, segs, h0, h1, h2, h3, y0, y1, y2, y3);
  } else if ((segs === null)) {
    return (bytesU32(acr_tls__bswap32(y0)) + bytesU32(acr_tls__bswap32(y1)) + bytesU32(acr_tls__bswap32(y2)) + bytesU32(acr_tls__bswap32(y3)));
  } else {
    const seg = head(segs);
    return acr_tls__ghashLoop(head(seg), 0n, tail(seg), tail(segs), h0, h1, h2, h3, y0, y1, y2, y3);
  }
}

/** Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block. */
// local
/** @param {bigint} n @returns {string} */
function acr_tls__ghashBitLength(n) {
  return (bytesU32Be((n >> 29n)) + bytesU32Be((al_wrap((n << 3n)) & 4294967295n)));
}

/** GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths. */
// local
/** @param {string} h @param {string} aad @param {string} ct @param {bigint} ctLen @returns {string} */
function acr_tls__ghash(h, aad, ct, ctLen) {
  return acr_tls__ghashLoop(aad, 0n, al_len(aad), [
    cons(ct, ctLen),
    cons((acr_tls__ghashBitLength(al_len(aad)) + acr_tls__ghashBitLength(ctLen)), 16n)
  ], acr_tls__bswap32(bytesU32At(h, 0n)), acr_tls__bswap32(bytesU32At(h, 4n)), acr_tls__bswap32(bytesU32At(h, 8n)), acr_tls__bswap32(bytesU32At(h, 12n)), 0n, 0n, 0n, 0n);
}

/**
 * CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
 * incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
 */
// local
/** @param {string} sbox @param {AcrTls__AesKeys} ks @param {bigint} n0 @param {bigint} n1 @param {bigint} n2 @param {string} data @param {bigint} off @param {bigint} end @param {bigint} ctr @param {readonly string[]} acc @returns {string} */
function acr_tls__aesGcmCtr(sbox, ks, n0, n1, n2, data, off, end, ctr, acc) {
  const rem = al_wrap((end - off));
  if ((rem <= 0n)) {
    return bytesConcat(reverse(acc));
  } else if ((rem >= 16n)) {
    return acr_tls__aesGcmCtr(sbox, ks, n0, n1, n2, data, al_wrap((off + 16n)), end, (al_wrap((ctr + 1n)) & 4294967295n), cons(acr_tls__aesXorBlock(sbox, ks, n0, n1, n2, acr_tls__bswap32(ctr), data, off), acc));
  } else {
    return bytesConcat(
      reverse(
        cons(
          bytesXor(
            al_sub(data, off, end),
            al_sub((acr_tls__aesXorBlock(sbox, ks, n0, n1, n2, acr_tls__bswap32(ctr), zeroBytes(16n), 0n)), 0n, rem)
          ),
          acc
        )
      )
    );
  }
}

/** Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces. */
// local
/** @param {string} sbox @param {AcrTls__AesKeys} ks @param {string} nonce @param {string} aad @param {string} ct @param {bigint} ctLen @returns {string} */
function acr_tls__aesGcmTag(sbox, ks, nonce, aad, ct, ctLen) {
  return acr_tls__block16Xor(acr_tls__ghash(acr_tls__aes128Block(sbox, ks, zeroBytes(16n)), aad, ct, ctLen), acr_tls__aes128Block(sbox, ks, (al_sub(nonce, 0n, 12n) + bytesU32Be(1n))));
}

/** Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks. */
// local
/** @param {string} key @param {string} nonce @param {bigint} n @returns {boolean} */
function acr_tls__aesGcmInputsOk(key, nonce, n) {
  return (
    al_bool((al_len(key) === 16n)) &&
    (al_bool((al_len(nonce) === 12n)) && (al_bool((n >= 0n)) && al_bool((n <= 68719476704n))))
  );
}

/** AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__aes128GcmEncrypt(key, nonce, aad, plaintext) {
  if ((!(al_truthy(acr_tls__aesGcmInputsOk(key, nonce, al_len(plaintext)))))) {
    throw new Error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
  } else {
    const sbox = acr_tls__aesSbox();
    const ks = acr_tls__aes128KeySchedule(sbox, key);
    const ct = acr_tls__aesGcmCtr(sbox, ks, bytesU32At(nonce, 0n), bytesU32At(nonce, 4n), bytesU32At(nonce, 8n), plaintext, 0n, al_len(plaintext), 2n, null);
    return (ct + acr_tls__aesGcmTag(sbox, ks, nonce, aad, ct, al_len(ct)));
  }
}

/**
 * AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
 * constant time over the ciphertext prefix in place, before any plaintext is produced).
 */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ciphertextTag @returns {(string | null)} */
function acr_tls__aes128GcmDecrypt(key, nonce, aad, ciphertextTag) {
  const total = al_len(ciphertextTag);
  if (((total < 16n) || (!(al_truthy(acr_tls__aesGcmInputsOk(key, nonce, al_wrap((total - 16n)))))))) {
    return null;
  } else {
    const ctLen = al_wrap((total - 16n));
    const sbox = acr_tls__aesSbox();
    const ks = acr_tls__aes128KeySchedule(sbox, key);
    if (al_truthy(bytesCtEq(
      al_sub(ciphertextTag, ctLen, total),
      acr_tls__aesGcmTag(sbox, ks, nonce, aad, ciphertextTag, ctLen)
    ))) {
      return acr_tls__aesGcmCtr(sbox, ks, bytesU32At(nonce, 0n), bytesU32At(nonce, 4n), bytesU32At(nonce, 8n), ciphertextTag, 0n, ctLen, 2n, null);
    } else {
      return null;
    }
  }
}

/** Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305. */
// local
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext @returns {string} */
function acr_tls__tlsAeadEncrypt(key, nonce, aad, plaintext) {
  if ((al_len(key) === 16n)) {
    return acr_tls__aes128GcmEncrypt(key, nonce, aad, plaintext);
  } else {
    return acr_tls__aeadEncrypt(key, nonce, aad, plaintext);
  }
}

/** Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure. */
// local
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_tls__tlsAeadDecrypt(key, nonce, aad, ct) {
  if ((al_len(key) === 16n)) {
    return acr_tls__aes128GcmDecrypt(key, nonce, aad, ct);
  } else {
    return acr_tls__aeadDecrypt(key, nonce, aad, ct);
  }
}

/** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
/** @param {string} salt @param {string} ikm @returns {string} */
function acr_tls__hkdfExtract(salt, ikm) {
  return hkdfExtractImpl(salt, ikm);
}

/** Expand up to 255 SHA-256 blocks as required by RFC 5869. */
/** @param {string} prk @param {string} info @param {bigint} length @returns {string} */
function acr_tls__hkdfExpand(prk, info, length) {
  return hkdfExpandImpl(prk, info, length);
}

/** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding. */
/** @param {string} secret @param {string} label @param {string} context @param {bigint} length @returns {string} */
function acr_tls__hkdfExpandLabel(secret, label, context, length) {
  return hkdfExpandLabelImpl(secret, label, context, length);
}

/** Derive-Secret for TLS 1.3 key schedule. */
/** @param {string} secret @param {string} label @param {string} messages @returns {string} */
function acr_tls__deriveSecret(secret, label, messages) {
  return deriveSecretImpl(secret, label, messages);
}

/** Compute the raw, 64-byte SHA-512 digest. */
/** @param {string} msg @returns {string} */
function acr_tls__sha512(msg) {
  return sha512Impl(msg);
}

/** Compute v^((p-5)/8) using 251 squares and 11 general products. */
// local
/** @param {Field} v @returns {Field} */
function acr_tls__edPow22523(v) {
  return acr_tls__fpMul(acr_tls__fpSquares(head(acr_tls__fpChain250(v)), 2n), v);
}

/** Ed25519 base point in extended coordinates (x, y, z, t). */
// local
/** @returns {readonly Field[]} */
function acr_tls__edB() {
  return [edBx(), edBy(), fpSmall(1n), acr_tls__fpMul(edBx(), edBy())];
}

/** Ed25519 extended point addition. */
// local
/** @param {readonly Field[]} p1 @param {readonly Field[]} p2 @returns {readonly Field[]} */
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
  const c = acr_tls__fpMul(edD2(), acr_tls__fpMul(t1, t2));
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
/** @param {readonly Field[]} p @returns {readonly Field[]} */
function acr_tls__edPointDouble(p) {
  const x = nth(0n, p);
  const y = nth(1n, p);
  const z = nth(2n, p);
  const a = acr_tls__fpSquare(x);
  const b = acr_tls__fpSquare(y);
  const z2 = acr_tls__fpSquare(z);
  const c = acr_tls__fpAdd(z2, z2);
  const d = acr_tls__fpSub(fpSmall(0n), a);
  const e = acr_tls__fpSub(acr_tls__fpSub(acr_tls__fpSquare(acr_tls__fpAdd(x, y)), a), b);
  const g = acr_tls__fpAdd(d, b);
  const f = acr_tls__fpSub(g, c);
  const h = acr_tls__fpSub(d, b);
  return [acr_tls__fpMul(e, f), acr_tls__fpMul(g, h), acr_tls__fpMul(f, g), acr_tls__fpMul(e, h)];
}

/** Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry. */
// local
/** @param {bigint[]} tbl @param {readonly Field[]} p @param {readonly Field[]} prev @param {bigint} j @returns {bigint[]} */
function acr_tls__edTableFill(tbl, p, prev, j) {
  if ((j === 16n)) {
    return tbl;
  } else {
    const cur = ((j === 2n) ? acr_tls__edPointDouble(p) : acr_tls__edPointAdd(prev, p));
    const tbl_2 = edTableStore(tbl, cur, al_wrap((j * 40n)), 0n);
    return acr_tls__edTableFill(tbl_2, p, cur, al_wrap((j + 1n)));
  }
}

/** Precompute [0]P..[15]P as one 640-limb table for the radix-16 fixed-window multiplication. */
// local
/** @param {readonly Field[]} p @returns {bigint[]} */
function acr_tls__edTable(p) {
  const tbl = edTableStore(new Array(al_idx(640n)).fill(0n), edIdentity(), 0n, 0n);
  const tbl_2 = edTableStore(tbl, p, 40n, 0n);
  return acr_tls__edTableFill(tbl_2, p, p, 2n);
}

/** Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar. */
// local
/** @param {string} scalar @param {bigint[]} tbl @param {boolean} secret @param {bigint} w @param {readonly Field[]} acc @returns {readonly Field[]} */
function acr_tls__edWindowLoop(scalar, tbl, secret, w, acc) {
  if ((w < 0n)) {
    return acc;
  } else {
    const d = ((al_at(scalar, (w >> 1n)) >> (al_wrap(((w & 1n) << 2n)) & 63n)) & 15n);
    const acc_2 = acr_tls__edPointDouble(acr_tls__edPointDouble(acr_tls__edPointDouble(acr_tls__edPointDouble(acc))));
    return acr_tls__edWindowLoop(scalar, tbl, secret, al_wrap((w - 1n)), acr_tls__edPointAdd(acc_2, edTableEntry(tbl, d, secret)));
  }
}

/** Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value. */
// local
/** @param {string} scalar @param {bigint[]} tbl @param {boolean} secret @returns {readonly Field[]} */
function acr_tls__edScalarmult(scalar, tbl, secret) {
  return acr_tls__edWindowLoop(scalar, tbl, secret, 63n, edIdentity());
}

/**
 * Add a comb entry (Niels y+x, y-x, 2dxy with z = 1) to an extended point in seven products. A negative digit
 * swaps y+x with y-x and negates 2dxy under masks, so the sign never selects a branch.
 */
// local
/** @param {readonly Field[]} p @param {[readonly Field[], bigint]} entry @returns {readonly Field[]} */
function acr_tls__edCombMadd(p, entry) {
  const n = head(entry);
  const neg = tail(entry);
  const ypx = nth(0n, n);
  const ymx = nth(1n, n);
  const t2d = nth(2n, n);
  const qp = acr_tls__fpSelect(ypx, ymx, neg);
  const qm = acr_tls__fpSelect(ymx, ypx, neg);
  const qt = acr_tls__fpSelect(t2d, acr_tls__fpSub(fpSmall(0n), t2d), neg);
  const x1 = nth(0n, p);
  const y1 = nth(1n, p);
  const z1 = nth(2n, p);
  const a = acr_tls__fpMul(acr_tls__fpSub(y1, x1), qm);
  const b = acr_tls__fpMul(acr_tls__fpAdd(y1, x1), qp);
  const c = acr_tls__fpMul(nth(3n, p), qt);
  const dd = acr_tls__fpAdd(z1, z1);
  const e = acr_tls__fpSub(b, a);
  const f = acr_tls__fpSub(dd, c);
  const g = acr_tls__fpAdd(dd, c);
  const h = acr_tls__fpAdd(b, a);
  return [acr_tls__fpMul(e, f), acr_tls__fpMul(g, h), acr_tls__fpMul(f, g), acr_tls__fpMul(e, h)];
}

/** Add the comb entries of digits i, i+2, .. 63 (row i/2 each) to acc. */
// local
/** @param {bigint[]} e @param {bigint} i @param {readonly Field[]} acc @returns {readonly Field[]} */
function acr_tls__edCombLoop(e, i, acc) {
  if ((i > 63n)) {
    return acc;
  } else {
    return acr_tls__edCombLoop(e, al_wrap((i + 2n)), acr_tls__edCombMadd(acc, edCombEntry((i >> 1n), al_vec_ref(e, i))));
  }
}

/**
 * Fixed-base [s]B for a 32-byte scalar below 2^255 from the precomputed comb: the odd digits, four doublings,
 * then the even digits (64 masked lookups and mixed additions, no secret-dependent branch or index).
 */
// local
/** @param {string} s @returns {readonly Field[]} */
function acr_tls__edScalarmultBase(s) {
  const e = edCombDigits(s);
  const odd = acr_tls__edCombLoop(e, 1n, edIdentity());
  return acr_tls__edCombLoop(e, 0n, acr_tls__edPointDouble(acr_tls__edPointDouble(acr_tls__edPointDouble(acr_tls__edPointDouble(odd)))));
}

/**
 * The masked and direct table walks and the fixed-base comb must agree, including the all-ones digit and
 * [L]B = identity.
 */
// local
/** @returns {boolean} */
function acr_tls__edWindowSelfCheck() {
  const tbl = acr_tls__edTable(acr_tls__edB());
  const k = (bytesU64(-1n) + bytesU64(81985529216486895n) + zeroBytes(15n) + bytesByte(15n));
  const k2 = (bytesU64(-1n) + bytesU64(-1n) + bytesU64(-1n) + bytesU64(9223372036854775807n));
  const lb = decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
  const kb = acr_tls__edEncodePoint(acr_tls__edScalarmult(k, tbl, true));
  return (
    al_equal(kb, acr_tls__edEncodePoint(acr_tls__edScalarmult(k, tbl, null))) &&
    (
      al_equal(kb, acr_tls__edEncodePoint(acr_tls__edScalarmultBase(k))) &&
      (
        al_equal(acr_tls__edEncodePoint(acr_tls__edScalarmult(k2, tbl, null)), acr_tls__edEncodePoint(acr_tls__edScalarmultBase(k2))) &&
        (
          al_equal(acr_tls__edEncodePoint(acr_tls__edScalarmult(lb, tbl, true)), acr_tls__edEncodePoint(edIdentity())) &&
          al_equal(acr_tls__edEncodePoint(acr_tls__edScalarmultBase(lb)), acr_tls__edEncodePoint(edIdentity()))
        )
      )
    )
  );
}

/**
 * ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
 * y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
 * or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
 */
// local
/** @returns {boolean} */
function acr_tls__edDecodeSelfCheck() {
  return (
    al_bool((!(acr_tls__edDecodePoint((bytesByte(3n) + zeroBytes(31n))) === null))) &&
    al_bool((acr_tls__edDecodePoint(decimalToLe32("57896044618658097711785492504343953926634992332820282019728792003956564819952")) === null))
  );
}

/** Encode Ed25519 point to 32 bytes. */
// local
/** @param {readonly Field[]} pt @returns {string} */
function acr_tls__edEncodePoint(pt) {
  const x = nth(0n, pt);
  const y = nth(1n, pt);
  const z = nth(2n, pt);
  const zi = acr_tls__fpInv(z);
  const xn = fpToBytes(acr_tls__fpMul(x, zi));
  const yn = acr_tls__fpMul(y, zi);
  const enc = fpToBytes(yn);
  if (((al_at(xn, 0n) & 1n) === 1n)) {
    return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | 128n)));
  } else {
    return enc;
  }
}

/** Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding. */
// local
/** @param {string} s @ensures al_truthy([field]) @returns {P} */
function acr_tls__edDecodePoint(s) {
  const rawY = (al_sub(s, 0n, 31n) + bytesByte((al_at(s, 31n) & 127n)));
  const y = fpLoad(rawY);
  const xSign = (al_at(s, 31n) & 128n);
  if ((!(al_equal(rawY, fpToBytes(y))))) {
    return null;
  } else {
    const y2 = acr_tls__fpMul(y, y);
    const num = acr_tls__fpSub(y2, fpSmall(1n));
    const den = acr_tls__fpAdd(acr_tls__fpMul(edD(), y2), fpSmall(1n));
    const v2 = acr_tls__fpMul(den, den);
    const v3 = acr_tls__fpMul(v2, den);
    const v7 = acr_tls__fpMul(acr_tls__fpMul(v3, v3), den);
    const x = acr_tls__fpMul(acr_tls__fpMul(num, v3), acr_tls__edPow22523(acr_tls__fpMul(num, v7)));
    const check = acr_tls__fpMul(den, acr_tls__fpMul(x, x));
    const x_2 = (al_truthy(fpEq(check, num)) ? x : (al_truthy(fpEq(check, acr_tls__fpSub(fpSmall(0n), num))) ? acr_tls__fpMul(x, edSqrtMinusOne()) : null));
    if ((x_2 === null)) {
      return null;
    } else if ((al_truthy(fpEq(x_2, fpSmall(0n))) && (!(xSign === 0n)))) {
      return null;
    } else {
      const x_3 = ((((al_at(fpToBytes(x_2), 0n) & 1n) === 0n) && (!(xSign === 0n))) ? acr_tls__fpSub(fpSmall(0n), x_2) : ((((al_at(fpToBytes(x_2), 0n) & 1n) === 1n) && (xSign === 0n)) ? acr_tls__fpSub(fpSmall(0n), x_2) : x_2));
      return [x_3, y, fpSmall(1n), acr_tls__fpMul(x_3, y)];
    }
  }
}

/** Compute Ed25519 public key from seed with the constant-time base-point multiplication. */
// local
/** @param {string} seed @returns {string} */
function acr_tls__ed25519Pubkey(seed) {
  const expanded = edExpandSecret(seed);
  const a = head(expanded);
  return acr_tls__edEncodePoint(acr_tls__edScalarmultBase(a));
}

/** Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed. */
/** @param {string} seed @param {string} msg @returns {string} */
function acr_tls__ed25519Sign(seed, msg) {
  if ((!(al_len(seed) === 32n))) {
    throw new Error("Ed25519 requires a 32-byte seed");
  } else {
    return acr_tls__edSignCore(seed, null, msg);
  }
}

/**
 * Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
 * (pub given), which saves one of the two secret scalar multiplications per signature. Both use one base-point
 * table and the masked fixed-window lookup, so no table read depends on a key bit.
 */
// local
/** @param {string} seed @param {(string | null)} pub @param {string} msg @returns {string} */
function acr_tls__edSignCore(seed, pub, msg) {
  const expanded = edExpandSecret(seed);
  const a = head(expanded);
  const prefix = tail(expanded);
  const pub_2 = ((pub === null) ? acr_tls__edEncodePoint(acr_tls__edScalarmultBase(a)) : pub);
  const rHash = acr_tls__sha512((prefix + msg));
  const rSc = edHashToScalar(rHash);
  const rEnc = acr_tls__edEncodePoint(acr_tls__edScalarmultBase(rSc));
  const kHash = acr_tls__sha512((rEnc + pub_2 + msg));
  const k = edHashToScalar(kHash);
  const sv = decimalToLe32(al_str(al_mod((al_int(le32Decimal(rSc)) + (al_int(le32Decimal(k)) * al_int(le32Decimal(a)))), 7237005577332262213973186563042994240857116359379907606001950938285454250989n)));
  return (rEnc + sv);
}

/** Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding. */
// local
/** @param {readonly Field[]} p @returns {boolean} */
function acr_tls__edSmallOrder(p) {
  const q = acr_tls__edPointDouble(p);
  const q_2 = acr_tls__edPointDouble(q);
  const q_3 = acr_tls__edPointDouble(q_2);
  return (al_truthy(fpEq(nth(0n, q_3), fpSmall(0n))) ? fpEq(nth(1n, q_3), nth(2n, q_3)) : null);
}

/** Compare two extended points projectively without computing two field inverses. */
// local
/** @param {readonly Field[]} a @param {readonly Field[]} b @returns {boolean} */
function acr_tls__edPointEq(a, b) {
  const az = nth(2n, a);
  const bz = nth(2n, b);
  return (
    al_truthy(fpEq(acr_tls__fpMul(nth(0n, a), bz), acr_tls__fpMul(nth(0n, b), az)))
      ? fpEq(acr_tls__fpMul(nth(1n, a), bz), acr_tls__fpMul(nth(1n, b), az))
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
    if ((al_int(le32Decimal(sv)) >= 7237005577332262213973186563042994240857116359379907606001950938285454250989n)) {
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
        const k = edHashToScalar(acr_tls__sha512((rBytes + pub + msg)));
        const sb = acr_tls__edScalarmultBase(sv);
        const ka = acr_tls__edScalarmult(k, acr_tls__edTable(a), null);
        return acr_tls__edPointEq(sb, acr_tls__edPointAdd(r, ka));
      }
    }
  }
}

/** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order). */
/** @param {string} publicKey @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls__ecdsaP256Verify(publicKey, msg, signature) {
  return ecdsaP256VerifyImpl(publicKey, msg, signature);
}

/** Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range. */
/** @param {string} privateKey @returns {(string | null)} */
function acr_tls__ecdsaP256PublicKey(privateKey) {
  return ecdsaP256PublicKeyImpl(privateKey);
}

/**
 * Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
 * outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
 */
/** @param {string} privateKey @param {string} msg @returns {(string | null)} */
function acr_tls__ecdsaP256Sign(privateKey, msg) {
  return ecdsaP256SignImpl(privateKey, msg);
}

/**
 * Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
 * (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
 */
/** @param {string} pem @returns {([string, string] | null)} */
function acr_tls__acrTlsParseEcKey(pem) {
  return pemParseEcKey(pem);
}

/** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
/** @param {string} modulus @param {bigint} exponent @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls__rsaPssSha256Verify(modulus, exponent, msg, signature) {
  return rsaPssSha256VerifyImpl(modulus, exponent, msg, signature);
}

/** Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block. */
/** @param {string} modulus @param {bigint} exponent @param {string} msg @param {string} signature @returns {boolean} */
function acr_tls__rsaPkcs1Sha256Verify(modulus, exponent, msg, signature) {
  return rsaPkcs1Sha256VerifyImpl(modulus, exponent, msg, signature);
}

/** Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed). */
/** @caps !fs-ro @returns {[string, string]} */
function acr_tls__acrTlsSelfSignedCert() {
  const seed = random32();
  const pub = acr_tls__ed25519Pubkey(seed);
  const version = derWrap(160n, derWrap(2n, bytesByte(2n)));
  const serial = derWrap(2n, bytesByte(1n));
  const sigAlg = derSeq(ed25519Oid());
  const cnOid = (bytesByte(85n) + bytesByte(4n) + bytesByte(3n));
  const issuer = derSeq(derWrap(49n, derSeq((derWrap(6n, cnOid) + derWrap(12n, "alien")))));
  const validity = derSeq((derWrap(23n, "240101000000Z") + derWrap(23n, "340101000000Z")));
  const spki = derSeq((derSeq(ed25519Oid()) + derBitstring(pub)));
  const tbs = derSeq((version + serial + sigAlg + issuer + validity + issuer + spki));
  const sig = acr_tls__ed25519Sign(seed, tbs);
  const cert = derSeq((tbs + sigAlg + derBitstring(sig)));
  return cons(cert, seed);
}

/**
 * Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite, the ALPN protocol
 * ("" for none), the authenticated peer leaf DER ("" when none), and ciphertext read ahead past the last record
 * (unread bytes of rbuf from offset roff).
 */
class AcrTls__TLSConnMeta {
  constructor(updateOwed, cipher, alpn, peerCert, rbuf, roff) {
    this.updateOwed = updateOwed;
    this.cipher = cipher;
    this.alpn = alpn;
    this.peerCert = peerCert;
    this.rbuf = rbuf;
    this.roff = roff;
    Object.freeze(this);
  }
}

/**
 * Opaque application traffic state; use only the latest returned state for each socket. It keeps
 * both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
 * interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
 * The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
 * ahead in the metadata. lib/acr_grpc_tls.aln splits a connection without its metadata, which lib/acr_grpc.aln does
 * right after the handshake; a split after acr-tls-read would drop read-ahead and fail closed on the next record.
 */
class AcrTls__TLSConnection {
  constructor(fd, client, cKey, cIv, sKey, sIv, cSeq, sSeq, cSecret, sSecret, meta) {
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
    this.meta = meta;
    Object.freeze(this);
  }
}

/**
 * Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
 * server preference order, client trust anchors (non-empty requests a client certificate), whether a
 * client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
 */
class AcrTls__TLSServerCfg {
  constructor(chain, key, keyKind, alpn, clientRoots, requireClient, cipherPref) {
    this.chain = chain;
    this.key = key;
    this.keyKind = keyKind;
    this.alpn = alpn;
    this.clientRoots = clientRoots;
    this.requireClient = requireClient;
    this.cipherPref = cipherPref;
    Object.freeze(this);
  }
}

/** Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header. */
// local
/** @param {bigint} fd @param {string} key @param {string} iv @param {Word64} seq @param {bigint} ct @param {string} body @caps !io @returns {(bigint | null)} */
function acr_tls__tlsWriteEnc(fd, key, iv, seq, ct, body) {
  if (((!al_truthy(tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
    return null;
  } else {
    const inner = (body + bytesByte(ct));
    const aad = tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
    const encrypted = acr_tls__tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner);
    return acrTcpWrite(fd, (aad + encrypted), 10000n);
  }
}

/**
 * Authenticate and decode one encrypted record, including its exact wire header.
 * Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
 * tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
 */
// local
/** @param {Tlsrecord} rec @param {string} key @param {string} iv @param {Word64} seq @returns {([bigint, string] | null)} */
function acr_tls__tlsDecryptRecord(rec, key, iv, seq) {
  if (((!(al_at(rec, 0n) === 23n)) || (!al_truthy(tlsSeqOk(seq))))) {
    return null;
  } else {
    const inner = acr_tls__tlsAeadDecrypt(key, tlsNonce(iv, seq), al_at(rec, 1n), al_at(rec, 2n));
    if (((inner === null) || (al_len(inner) > 16624n))) {
      return null;
    } else {
      return tlsStripInner(inner, al_wrap((al_len(inner) - 1n)));
    }
  }
}

/**
 * Read one handshake fragment under the current traffic keys (empty key means plaintext).
 * When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
 */
// local
/** @param {bigint} fd @param {bigint} deadline @param {string} key @param {string} iv @param {Word64} seq @param {boolean} allowCcs @caps !io @ensures al_truthy(pair(word64, str)) @returns {P} */
function acr_tls__tlsReadHsFragment(fd, deadline, key, iv, seq, allowCcs) {
  const rec = tlsReadRecord(fd, deadline);
  if ((rec === null)) {
    return null;
  } else if ((al_truthy(allowCcs) && al_truthy(tlsDummyCcs(rec)))) {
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
/** @param {bigint} fd @param {bigint} deadline @param {string} key @param {string} iv @param {Word64} seq @param {bigint} want @param {readonly string[]} acc @caps !io @returns {(Tlshandshake | null)} */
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
/** @param {bigint} fd @param {bigint} deadline @param {string} key @param {string} iv @param {Word64} seq @param {string} buf @param {bigint} expectedType @param {boolean} allowCcs @caps !io @returns {(Tlshandshake | null)} */
function acr_tls__tlsReadHs(fd, deadline, key, iv, seq, buf, expectedType, allowCcs) {
  const n = al_len(buf);
  if (((n > 0n) && (!(al_truthy(tlsHsTypeOk(al_at(buf, 0n), expectedType)))))) {
    return null;
  } else if ((n < 4n)) {
    const part = acr_tls__tlsReadHsFragment(fd, deadline, key, iv, seq, (al_truthy(allowCcs) ? al_bool((n === 0n)) : null));
    if ((part === null)) {
      return null;
    } else {
      return acr_tls__tlsReadHs(fd, deadline, key, iv, head(part), (buf + tail(part)), expectedType, null);
    }
  } else {
    const end = al_wrap((4n + u24BeAt(buf, 1n)));
    if ((end > 262144n)) {
      return null;
    } else if ((n >= end)) {
      return [al_sub(buf, 0n, end), al_sub(buf, end, n), seq];
    } else {
      return acr_tls__tlsGatherHs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf]);
    }
  }
}

/** Send a handshake message in one or more encrypted TLS records, returning the next sequence. */
// local
/** @param {bigint} fd @param {string} key @param {string} iv @param {Word64} seq @param {string} msg @param {bigint} off @caps !io @returns {(Word64 | null)} */
function acr_tls__tlsWriteHs(fd, key, iv, seq, msg, off) {
  if ((off === al_len(msg))) {
    return seq;
  } else {
    const end = tlsChunkEnd(msg, off);
    if ((acr_tls__tlsWriteEnc(fd, key, iv, seq, 22n, al_sub(msg, off, end)) === null)) {
      return null;
    } else {
      return acr_tls__tlsWriteHs(fd, key, iv, tlsSeqNext(seq), msg, end);
    }
  }
}

/** Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes. */
// local
/** @param {string} priv @param {string} peer @returns {(string | null)} */
function acr_tls__tlsSharedSecret(priv, peer) {
  const shared = acr_tls__x25519Scalarmult(priv, peer);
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
/** @returns {boolean} */
function acr_tls__acrTlsSelfCheck() {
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
                                                                        (acr_tls__tlsSharedSecret(priv, zeroKey()) === null)
                                                                          ? (
                                                                            (acr_tls__tlsSharedSecret(priv, (bytesByte(1n) + zeroBytes(31n))) === null)
                                                                              ? (
                                                                                al_equal(tlsHrrRandom(), sha256("HelloRetryRequest"))
                                                                                  ? (
                                                                                    al_truthy(acr_tls__edWindowSelfCheck())
                                                                                      ? (
                                                                                        al_truthy(acr_tls__edDecodeSelfCheck())
                                                                                          ? (
                                                                                            al_truthy(acr_tls__tlsPostHsSelfCheck())
                                                                                              ? (
                                                                                                al_truthy(httpsSelfCheck())
                                                                                                  ? (
                                                                                                    al_truthy(tlsCertMsgSelfCheck())
                                                                                                      ? (al_truthy(acr_tls__tlsAesAlpnSelfCheck()) ? x509SelfCheck() : null)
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

/** NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules. */
// local
/** @returns {boolean} */
function acr_tls__tlsAesAlpnSelfCheck() {
  const k = zeroBytes(16n);
  const iv = zeroBytes(12n);
  const tc1 = acr_tls__aes128GcmEncrypt(k, iv, "", "");
  const tc2 = acr_tls__aes128GcmEncrypt(k, iv, "", zeroBytes(16n));
  const bad = (al_sub(tc2, 0n, 31n) + bytesByte((al_at(tc2, 31n) ^ 1n)));
  const wire = tlsAlpnWire(["h2", "http/1.1"], null);
  return (
    al_equal(tc1, beWords(1491270862n, 4202573921n, 914300247n, 2766619994n))
      ? (
        al_equal(tc2, (beWords(59300558n, 1622582162n, 4079534777n, 1907555960n) + beWords(2876131284n, 753669053n, 4114245554n, 307740127n)))
          ? (
            al_equal(acr_tls__aes128GcmDecrypt(k, iv, "", tc2), zeroBytes(16n))
              ? (
                (acr_tls__aes128GcmDecrypt(k, iv, "", bad) === null)
                  ? (
                    (acr_tls__aes128GcmDecrypt(k, iv, "x", tc2) === null)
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
 * Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
 * ECDSA-P256-SHA256; nil when the signing key is unusable.
 */
// local
/** @param {string} key @param {string} kind @param {string} th @param {boolean} client @returns {(string | null)} */
function acr_tls__tlsBuildCv(key, kind, th, client) {
  const ctx = tlsCvContext(th, client);
  const sig = (al_eq(kind, sym("p256")) ? acr_tls__ecdsaP256Sign(key, ctx) : ((al_len(key) === 32n) ? acr_tls__ed25519Sign(key, ctx) : ((al_len(key) === 64n) ? acr_tls__edSignCore(al_sub(key, 0n, 32n), al_sub(key, 32n, 64n), ctx) : null)));
  if ((sig === null)) {
    return null;
  } else {
    const body = (bytesU16Be(tlsKeyScheme(kind)) + bytesU16Be(al_len(sig)) + sig);
    return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
  }
}

/**
 * Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
 * Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
 * timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
 */
// local
/** @param {string} host @param {bigint} port @param {Tlsclientcfg} cfg @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsConnectImpl(host, port, cfg, timeoutMs) {
  if ((al_truthy(tlsclientcfgRequireCa(cfg)) &&
    ((!al_truthy(httpsWireAtomP(tlsclientcfgSni(cfg)))) ||
      al_equal(tlsclientcfgCaPem(cfg), "") ||
      (x509ParseRoots(acr_tls__acrTlsParsePem(tlsclientcfgCaPem(cfg)), null) === null)))) {
    return null;
  } else {
    const deadline = tlsDeadline(timeoutMs);
    const fd = acrTcpConnect(host, port, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      const rnd = random32Pair();
      const priv = head(rnd);
      const pub = acr_tls__x25519Base(priv);
      const ch = tlsBuildClientHello(
        tail(rnd),
        pub,
        tlsclientcfgSni(cfg),
        tlsclientcfgCiphers(cfg),
        tlsclientcfgAlpn(cfg)
      );
      const wr = tlsWriteRecord(fd, 22n, ch);
      const rec = ((wr === null) ? null : acr_tls__tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2n, null));
      if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
        return tlsAbort(fd);
      } else {
        const sh = al_at(rec, 0n);
        const parsed = tlsParseServerHello(sh, tlsclientcfgCiphers(cfg));
        if ((parsed === null)) {
          return tlsAbort(fd);
        } else {
          const shared = acr_tls__tlsSharedSecret(priv, tail(parsed));
          const cipher = head(parsed);
          if ((shared === null)) {
            return tlsAbort(fd);
          } else {
            const tr = (ch + sh);
            const hk = tls13DeriveHsSecrets(shared, sha256(tr), tlsCipherKeyLen(cipher));
            return acr_tls__tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher);
          }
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
    return acr_tls__tlsConnectImpl(host, port, tlsClientCfg(host, expectedPub, "", null), timeoutMs);
  }
}

/**
 * Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
 * Use acr-tls-connect-pinned when authenticating a specific server identity.
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnect(host, port, timeoutMs) {
  return acr_tls__tlsConnectImpl(host, port, tlsClientCfg(host, "", "", null), timeoutMs);
}

/**
 * Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
 * Always fails closed when the CA bundle is empty or contains no usable trust anchors.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {string} caPemOrPath @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnectCa(host, port, sni, caPemOrPath) {
  if ((!al_truthy(httpsWireAtomP(sni)))) {
    return null;
  } else {
    const pem = x509LoadCaArgument(caPemOrPath);
    return acr_tls__tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), 15000n);
  }
}

/**
 * Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
 * sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
 * ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
 * Invalid options return nil before connecting.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsConnectOpts(host, port, sni, opts) {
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
    return acr_tls__tlsConnectImpl(host, port, cfg, timeout);
  }
}

/** Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil). */
/** @param {string} certDer @returns {(string | null)} */
function acr_tls__acrTlsCertPubkey(certDer) {
  return x509CertPubkey(certDer);
}

/** Verify one certificate signature with the issuer public key. */
// local
/** @param {X509certificate} cert @param {X509certificate} issuer @returns {boolean} */
function acr_tls__x509VerifySignature(cert, issuer) {
  const key = x509certificatePublicKey(issuer);
  const kind = x509certificateSigAlg(cert);
  const msg = x509certificateTbs(cert);
  const sig = x509certificateSignature(cert);
  if ((al_eq(kind, sym("ed25519")) && al_eq(x509publickeyKind(key), sym("ed25519")))) {
    return acr_tls__ed25519Verify(x509publickeyKey(key), msg, sig);
  } else if ((al_eq(kind, sym("ecdsa-sha256")) && al_eq(x509publickeyKind(key), sym("p256")))) {
    return acr_tls__ecdsaP256Verify(x509publickeyKey(key), msg, sig);
  } else if ((al_eq(kind, sym("rsa-sha256")) && al_eq(x509publickeyKind(key), sym("rsa")))) {
    return acr_tls__rsaPkcs1Sha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig);
  } else if ((al_eq(kind, sym("rsa-pss-sha256")) && al_eq(x509publickeyKind(key), sym("rsa")))) {
    return acr_tls__rsaPssSha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig);
  } else {
    return null;
  }
}

/**
 * Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
 * enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
 */
// local
/** @param {X509certificate} cert @param {readonly X509certificate[]} roots @param {bigint} now @param {bigint} caBelow @param {boolean} clientAuth @param {bigint} budget @returns {X509pathres} */
function acr_tls__x509TryRoots(cert, roots, now, caBelow, clientAuth, budget) {
  if ((roots === null)) {
    return makeX509pathres(null, budget);
  } else if ((budget <= 0n)) {
    return makeX509pathres(null, 0n);
  } else if (((!(al_truthy(x509EkuPermits(head(roots), clientAuth)))) ||
    (!(al_truthy(x509IssuerEligible(cert, head(roots), now, caBelow)))))) {
    return acr_tls__x509TryRoots(cert, tail(roots), now, caBelow, clientAuth, budget);
  } else if (al_truthy(acr_tls__x509VerifySignature(cert, head(roots)))) {
    return makeX509pathres(true, al_wrap((budget - 1n)));
  } else {
    return acr_tls__x509TryRoots(cert, tail(roots), now, caBelow, clientAuth, al_wrap((budget - 1n)));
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
/** @param {X509certificate} cert @param {readonly X509certificate[]} cands @param {readonly X509certificate[]} allInter @param {readonly X509certificate[]} roots @param {bigint} now @param {bigint} caBelow @param {bigint} depth @param {boolean} clientAuth @param {bigint} budget @returns {X509pathres} */
function acr_tls__x509TryIntermediates(cert, cands, allInter, roots, now, caBelow, depth, clientAuth, budget) {
  if ((cands === null)) {
    return makeX509pathres(null, budget);
  } else if ((budget <= 0n)) {
    return makeX509pathres(null, 0n);
  } else {
    const cand = head(cands);
    if (((!(al_truthy(x509EkuPermits(cand, clientAuth)))) ||
      (!(al_truthy(x509IssuerEligible(cert, cand, now, caBelow)))))) {
      return acr_tls__x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, budget);
    } else if ((!(al_truthy(acr_tls__x509VerifySignature(cert, cand))))) {
      return acr_tls__x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, al_wrap((budget - 1n)));
    } else {
      const deeper = acr_tls__x509ValidatePathLoop(cand, x509Without(allInter, cand, null), roots, now, al_wrap((caBelow + 1n)), al_wrap((depth + 1n)), clientAuth, al_wrap((budget - 1n)));
      if (al_truthy(x509pathresOk(deeper))) {
        return deeper;
      } else {
        return acr_tls__x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, x509pathresBudget(deeper));
      }
    }
  }
}

/**
 * Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
 * constraints, bounded by the depth limit and the shared signature-verification budget.
 */
// local
/** @param {X509certificate} cert @param {readonly X509certificate[]} intermediates @param {readonly X509certificate[]} roots @param {bigint} now @param {bigint} caBelow @param {bigint} depth @param {boolean} clientAuth @param {bigint} budget @returns {X509pathres} */
function acr_tls__x509ValidatePathLoop(cert, intermediates, roots, now, caBelow, depth, clientAuth, budget) {
  if (((depth > 16n) || (budget <= 0n))) {
    return makeX509pathres(null, ((budget <= 0n) ? 0n : budget));
  } else {
    const r = acr_tls__x509TryRoots(cert, roots, now, caBelow, clientAuth, budget);
    if (al_truthy(x509pathresOk(r))) {
      return r;
    } else {
      return acr_tls__x509TryIntermediates(cert, intermediates, intermediates, roots, now, caBelow, depth, clientAuth, x509pathresBudget(r));
    }
  }
}

/**
 * Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
 * spending at most x509-max-sig-checks signature verifications on the whole search.
 */
// local
/** @param {readonly X509certificate[]} chain @param {readonly X509certificate[]} roots @param {string} hostname @param {bigint} now @returns {boolean} */
function acr_tls__x509ValidateChain(chain, roots, hostname, now) {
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
                              al_truthy(x509EndpointMatch(
                                hostname,
                                x509certificateSanDnsNames(leaf),
                                x509certificateSanIpNames(leaf),
                                x509certificateCommonName(leaf),
                                x509certificateSanPresent(leaf)
                              ))
                                ? x509pathresOk(acr_tls__x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, null, x509MaxSigChecks()))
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
/** @param {readonly X509certificate[]} chain @param {readonly X509certificate[]} roots @param {bigint} now @returns {boolean} */
function acr_tls__x509ValidateClientChain(chain, roots, now) {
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
                            ? x509pathresOk(acr_tls__x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, true, x509MaxSigChecks()))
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
 * Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
 * context when client is true (mTLS) and the server context otherwise.
 */
// local
/** @param {string} msg @param {X509publickey} certPub @param {string} transcript @param {boolean} client @returns {boolean} */
function acr_tls__tlsVerifyCv(msg, certPub, transcript, client) {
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
        return acr_tls__ed25519Verify(x509publickeyKey(certPub), ctx, sig);
      } else if (((scheme === 1027n) && al_eq(x509publickeyKind(certPub), sym("p256")))) {
        return acr_tls__ecdsaP256Verify(x509publickeyKey(certPub), ctx, sig);
      } else if (((scheme === 2052n) && al_eq(x509publickeyKind(certPub), sym("rsa")))) {
        return acr_tls__rsaPssSha256Verify(x509publickeyKey(certPub), x509publickeyExponent(certPub), ctx, sig);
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
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {Tlsclientcfg} cfg @param {bigint} deadline @param {bigint} expected @param {Word64} seq @param {string} buf @param {X509publickey} pub @param {bigint} cipher @param {string} alpn @param {string} creq @param {string} peer @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientFlight(fd, hk, tr, cfg, deadline, expected, seq, buf, pub, cipher, alpn, creq, peer) {
  const allowCcs = (
    al_bool((expected === 8n)) &&
    (al_bool((word64Hi(seq) === 0n)) && (al_bool((word64Lo(seq) === 0n)) && al_equal(buf, "")))
  );
  const part = acr_tls__tlsReadHs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allowCcs);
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
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 1311n, next, rest, pub, cipher, sel, creq, peer);
      }
    } else if ((al_at(msg, 0n) === 13n)) {
      const algs = tlsParseCertRequest(msg);
      if ((algs === null)) {
        return tlsAbort(fd);
      } else {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 11n, next, rest, pub, cipher, alpn, algs, peer);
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
      const roots = (
        (!al_truthy(requireCa))
          ? null
          : x509ParseRoots(acr_tls__acrTlsParsePem(tlsclientcfgCaPem(cfg)), null)
      );
      const trusted = (
        (!al_truthy(requireCa))
          ? true
          : (
            (!(roots === null))
              ? acr_tls__x509ValidateChain(chain, roots, tlsclientcfgSni(cfg), x509NowSeconds())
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
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 15n, next, rest, key, cipher, alpn, creq, head(ders));
      }
    } else if ((expected === 15n)) {
      if (al_truthy(acr_tls__tlsVerifyCv(msg, pub, tr, null))) {
        return acr_tls__tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 20n, next, rest, pub, cipher, alpn, creq, peer);
      } else {
        return tlsAbort(fd);
      }
    } else if ((expected === 20n)) {
      if ((al_equal(rest, "") && al_truthy(tlsFinishedOk(msg, hk.get(sym("s-hs")), sha256(tr))))) {
        return acr_tls__tlsClientSendFinished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer);
      } else {
        return tlsAbort(fd);
      }
    } else {
      return tlsAbort(fd);
    }
  }
}

/** Start the authenticated server flight with EncryptedExtensions, before accepting any certificate. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {Tlsclientcfg} cfg @param {bigint} deadline @param {bigint} cipher @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher) {
  return acr_tls__tlsClientFlight(fd, hk, tr, cfg, deadline, 8n, tlsSeqZero(), "", makeX509publickey(sym("none"), "", 0n), cipher, "", "", "");
}

/** Install application traffic keys and secrets only after the expected Finished is verified. */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} ak @param {boolean} client @param {bigint} cipher @param {string} alpn @param {string} peer @returns {AcrTls__TLSConnection} */
function acr_tls__tlsAppConnection(fd, ak, client, cipher, alpn, peer) {
  return acr_tls__makeTlsconnection(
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
    acr_tls__makeTlsconnmeta(null, cipher, alpn, peer, "", 0n)
  );
}

/**
 * Send the client's second flight, then install application keys derived from the transcript through
 * server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
 * configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
 */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {Tlsclientcfg} cfg @param {string} tr @param {bigint} cipher @param {string} alpn @param {string} creq @param {string} peer @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsClientSendFinished(fd, hk, cfg, tr, cipher, alpn, creq, peer) {
  const kind = tlsclientcfgKeyKind(cfg);
  const asked = al_bool((!(al_equal(creq, ""))));
  const useCert = (
    al_truthy(asked)
      ? ((!(tlsclientcfgCertChain(cfg) === null)) ? tlsIdOffered(creq, 2n, tlsKeyScheme(kind)) : null)
      : null
  );
  const certMsg = ((!al_truthy(asked)) ? "" : (al_truthy(useCert) ? tlsBuildCert(tlsclientcfgCertChain(cfg)) : tlsBuildCert(null)));
  const tr2 = (tr + certMsg);
  const cv = (al_truthy(useCert) ? acr_tls__tlsBuildCv(tlsclientcfgKey(cfg), kind, sha256(tr2), true) : "");
  if ((cv === null)) {
    return tlsAbort(fd);
  } else {
    const ck = hk.get(sym("c-key"));
    const civ = hk.get(sym("c-iv"));
    const fin = tlsBuildFinished(hk.get(sym("c-hs")), sha256((tr2 + cv)));
    const s1 = acr_tls__tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0n);
    const s2 = ((s1 === null) ? null : acr_tls__tlsWriteHs(fd, ck, civ, s1, cv, 0n));
    const s3 = ((s2 === null) ? null : acr_tls__tlsWriteHs(fd, ck, civ, s2, fin, 0n));
    if ((s3 === null)) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsAppConnection(fd, tls13DeriveAppSecrets(hk.get(sym("hs-secret")), sha256(tr), tlsCipherKeyLen(cipher)), true, cipher, alpn, peer);
    }
  }
}

/** Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order. */
// local
/** @param {string} certDer @param {string} seed @returns {AcrTls__TLSServerCfg} */
function acr_tls__tlsServerCfg(certDer, seed) {
  return acr_tls__makeTlsservercfg([certDer], seed, sym("ed25519"), null, null, null, 0n);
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
    return acr_tls__tlsServerHs(fd, acr_tls__tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs));
  }
}

/**
 * Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
 * 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
 * ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
 * CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
 * clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
 */
/** @param {bigint} lfd @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsAcceptOpts(lfd, certDer, key, opts) {
  const cfg = acr_tls__acrTlsServerCfgOpts(certDer, key, opts);
  const timeout = tlsOptMs(opts, sym("timeout-ms"), 10000n);
  if (((cfg === null) || (timeout < 0n))) {
    return null;
  } else {
    const fd = acrTcpAccept(lfd, timeout);
    if ((fd === null)) {
      return null;
    } else {
      return acr_tls__tlsServerHs(fd, cfg, tlsDeadline(timeout));
    }
  }
}

/**
 * Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
 * client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
 * acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
 */
/** @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro) @returns {(AcrTls__TLSServerCfg | null)} */
function acr_tls__acrTlsServerCfgOpts(certDer, key, opts) {
  const kindS = al_map_get_or(opts, sym("key-kind"), "ed25519");
  const kind = (al_equal(kindS, "p256") ? sym("p256") : (al_equal(kindS, "ed25519") ? sym("ed25519") : sym("none")));
  const alpnS = al_map_get_or(opts, sym("alpn"), "");
  const caArg = al_map_get_or(opts, sym("client-ca-pem"), "");
  const roots = (
    al_equal(caArg, "")
      ? null
      : x509ParseRoots(acr_tls__acrTlsParsePem(x509LoadCaArgument(caArg)), null)
  );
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
    return acr_tls__makeTlsservercfg(
      [certDer],
      (al_eq(kind, sym("ed25519")) ? (key + acr_tls__ed25519Pubkey(key)) : key),
      kind,
      tlsAlpnCsv(alpnS, 0n, null),
      roots,
      required,
      pref
    );
  }
}

/**
 * A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
 * acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
 */
// local
/** @param {AcrTls__TLSServerCfg} cfg @returns {boolean} */
function acr_tls__tlsServerKeyOk(cfg) {
  const n = al_len(acr_tls__tlsservercfgKey(cfg));
  return (
    al_bool((n === 32n)) ||
    (al_bool((n === 64n)) && al_eq(acr_tls__tlsservercfgKeyKind(cfg), sym("ed25519")))
  );
}

/**
 * Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
 * accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
 * timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
 */
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsAcceptFdOpts(fd, cfg, timeoutMs) {
  return acr_tls__tlsServerHs(fd, cfg, tlsDeadline(timeoutMs));
}

/**
 * Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
 * configured one if offered), provided it offers this key's signature scheme and, when both sides list
 * ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
 */
// local
/** @param {Tlshello} hello @param {AcrTls__TLSServerCfg} cfg @returns {bigint} */
function acr_tls__tlsServerPick(hello, cfg) {
  const suites = al_at(hello, 2n);
  const pref = acr_tls__tlsservercfgCipherPref(cfg);
  const cipher = ((pref === 0n) ? head(suites) : (al_truthy(i64Member(pref, suites)) ? pref : 0n));
  const salpn = acr_tls__tlsservercfgAlpn(cfg);
  const calpn = al_at(hello, 3n);
  if (((cipher === 0n) ||
    (!(al_truthy(tlsIdOffered(al_at(hello, 4n), 2n, tlsKeyScheme(acr_tls__tlsservercfgKeyKind(cfg)))))))) {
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
/** @param {bigint} fd @param {string} certDer @param {string} privSeed @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsAcceptFd(fd, certDer, privSeed, timeoutMs) {
  return acr_tls__tlsServerHs(fd, acr_tls__tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs));
}

/**
 * Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
 * supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerHs(fd, cfg, deadline) {
  const rec = acr_tls__tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, null);
  if (((rec === null) ||
    (!(al_equal(al_at(rec, 1n), ""))) ||
    (al_len(tlsBuildCert(acr_tls__tlsservercfgChain(cfg))) > 262144n) ||
    (!al_truthy(acr_tls__tlsServerKeyOk(cfg))))) {
    return tlsAbort(fd);
  } else {
    const ch = al_at(rec, 0n);
    const hello = tlsParseClientHello(ch);
    if ((hello === null)) {
      return tlsAbort(fd);
    } else {
      const cipher = acr_tls__tlsServerPick(hello, cfg);
      if ((cipher === 0n)) {
        return tlsAbort(fd);
      } else if (al_equal(al_at(hello, 0n), "")) {
        return acr_tls__tlsServerRetry(fd, cfg, deadline, ch, hello, cipher);
      } else {
        return acr_tls__tlsServerHello(fd, cfg, deadline, ch, hello, cipher, null);
      }
    }
  }
}

/**
 * Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
 * X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @param {string} ch1 @param {Tlshello} hello1 @param {bigint} cipher @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerRetry(fd, cfg, deadline, ch1, hello1, cipher) {
  const sid = al_at(hello1, 1n);
  const hrr = tlsBuildHrr(sid, cipher);
  const sent = (
    al_bool((!(tlsWriteRecord(fd, 22n, hrr) === null))) &&
    (al_equal(sid, "") || al_bool((!(tlsWriteRecord(fd, 20n, bytesByte(1n)) === null))))
  );
  const rec = (al_truthy(sent) ? acr_tls__tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, true) : null);
  if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
    return tlsAbort(fd);
  } else {
    const ch2 = al_at(rec, 0n);
    const hello = tlsParseClientHello(ch2);
    if ((hello === null)) {
      return tlsAbort(fd);
    } else if ((al_equal(al_at(hello, 0n), "") ||
      (!(al_equal(al_at(hello, 1n), sid))) ||
      (acr_tls__tlsServerPick(hello, cfg) === 0n) ||
      (!(al_truthy(i64Member(cipher, al_at(hello, 2n))))))) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsServerHello(fd, cfg, deadline, (bytesByte(254n) + bytesU24Be(32n) + sha256(ch1) + hrr + ch2), hello, cipher, true);
    }
  }
}

/**
 * Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
 * retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {bigint} deadline @param {string} prefix @param {Tlshello} hello @param {bigint} cipher @param {boolean} ccsSent @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerHello(fd, cfg, deadline, prefix, hello, cipher, ccsSent) {
  const rnd = random32Pair();
  const priv = head(rnd);
  const shared = acr_tls__tlsSharedSecret(priv, al_at(hello, 0n));
  const sid = al_at(hello, 1n);
  if ((shared === null)) {
    return tlsAbort(fd);
  } else {
    const sh = tlsBuildServerHello(tail(rnd), acr_tls__x25519Base(priv), sid, cipher);
    const tr = (prefix + sh);
    const hk = tls13DeriveHsSecrets(shared, sha256(tr), tlsCipherKeyLen(cipher));
    if (((tlsWriteRecord(fd, 22n, sh) === null) ||
      ((!al_truthy(ccsSent)) &&
        (!(al_equal(sid, ""))) &&
        (tlsWriteRecord(fd, 20n, bytesByte(1n)) === null)))) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsServerSendFlight(fd, cfg, hk, tr, deadline, cipher, tlsAlpnSelect(acr_tls__tlsservercfgAlpn(cfg), al_at(hello, 3n)));
    }
  }
}

/**
 * Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
 * CertificateVerify and Finished, splitting large messages without resetting their sequence number.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {ReadonlyMap<string, string>} hk @param {string} tr @param {bigint} deadline @param {bigint} cipher @param {string} alpn @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerSendFlight(fd, cfg, hk, tr, deadline, cipher, alpn) {
  const sk = hk.get(sym("s-key"));
  const iv = hk.get(sym("s-iv"));
  const ee = tlsBuildEe(alpn);
  const cr = ((acr_tls__tlsservercfgClientRoots(cfg) === null) ? "" : tlsBuildCertRequest());
  const cert = tlsBuildCert(acr_tls__tlsservercfgChain(cfg));
  const tr_2 = (tr + ee + cr + cert);
  const cv = acr_tls__tlsBuildCv(acr_tls__tlsservercfgKey(cfg), acr_tls__tlsservercfgKeyKind(cfg), sha256(tr_2), null);
  if ((cv === null)) {
    return tlsAbort(fd);
  } else {
    const tr_3 = (tr_2 + cv);
    const fin = tlsBuildFinished(hk.get(sym("s-hs")), sha256(tr_3));
    const seq = acr_tls__tlsWriteHs(fd, sk, iv, tlsSeqZero(), ee, 0n);
    const seq_2 = ((seq === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq, cr, 0n));
    const seq_3 = ((seq_2 === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq_2, cert, 0n));
    const seq_4 = ((seq_3 === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq_3, cv, 0n));
    const seq_5 = ((seq_4 === null) ? null : acr_tls__tlsWriteHs(fd, sk, iv, seq_4, fin, 0n));
    if ((seq_5 === null)) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsServerReadFin(fd, cfg, hk, (tr_3 + fin), deadline, cipher, alpn);
    }
  }
}

/**
 * Read the client's second flight. Without client authentication only Finished is expected; otherwise
 * Certificate comes first, and an empty one is accepted only when a client certificate is optional.
 * tr runs through server Finished and keys the application secrets.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {ReadonlyMap<string, string>} hk @param {string} tr @param {bigint} deadline @param {bigint} cipher @param {string} alpn @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerReadFin(fd, cfg, hk, tr, deadline, cipher, alpn) {
  if ((acr_tls__tlsservercfgClientRoots(cfg) === null)) {
    return acr_tls__tlsServerClientFin(fd, hk, tr, tr, deadline, tlsSeqZero(), "", true, cipher, alpn, "");
  } else {
    const cm = acr_tls__tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tlsSeqZero(), "", 11n, true);
    if ((cm === null)) {
      return tlsAbort(fd);
    } else if (al_truthy(tlsEmptyCertMsg(al_at(cm, 0n)))) {
      if (al_truthy(acr_tls__tlsservercfgRequireClient(cfg))) {
        return tlsAbort(fd);
      } else {
        return acr_tls__tlsServerClientFin(fd, hk, tr, (tr + al_at(cm, 0n)), deadline, al_at(cm, 2n), al_at(cm, 1n), null, cipher, alpn, "");
      }
    } else {
      return acr_tls__tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn);
    }
  }
}

/**
 * Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
 * CertificateVerify must sign the transcript through that Certificate with the client context.
 */
// local
/** @param {bigint} fd @param {AcrTls__TLSServerCfg} cfg @param {ReadonlyMap<string, string>} hk @param {string} tr @param {bigint} deadline @param {Tlshandshake} cm @param {bigint} cipher @param {string} alpn @caps (!io !fs-ro) @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn) {
  const msg = al_at(cm, 0n);
  const ders = tlsExtractCertChain(msg);
  const chain = (((ders === null) || (al_len(ders) > tlsMaxClientChain())) ? null : x509ParseList(ders, null));
  const trusted = (
    (!(chain === null))
      ? acr_tls__x509ValidateClientChain(chain, acr_tls__tlsservercfgClientRoots(cfg), x509NowSeconds())
      : null
  );
  if ((!al_truthy(trusted))) {
    return tlsAbort(fd);
  } else {
    const tr2 = (tr + msg);
    const cv = acr_tls__tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2n), al_at(cm, 1n), 15n, null);
    if (((cv === null) ||
      (!(al_truthy(acr_tls__tlsVerifyCv(al_at(cv, 0n), x509certificatePublicKey(head(chain)), tr2, true)))))) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsServerClientFin(fd, hk, tr, (tr2 + al_at(cv, 0n)), deadline, al_at(cv, 2n), al_at(cv, 1n), null, cipher, alpn, head(ders));
    }
  }
}

/**
 * Verify the reassembled client Finished over ftr (the transcript through the client's last message),
 * then derive application keys from tr (through server Finished).
 */
// local
/** @param {bigint} fd @param {ReadonlyMap<string, string>} hk @param {string} tr @param {string} ftr @param {bigint} deadline @param {Word64} seq @param {string} buf @param {boolean} allowCcs @param {bigint} cipher @param {string} alpn @param {string} peer @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsServerClientFin(fd, hk, tr, ftr, deadline, seq, buf, allowCcs, cipher, alpn, peer) {
  const fin = acr_tls__tlsReadHs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20n, allowCcs);
  if (((!(fin === null)) &&
    al_equal(al_at(fin, 1n), "") &&
    al_truthy(tlsFinishedOk(al_at(fin, 0n), hk.get(sym("c-hs")), sha256(ftr))))) {
    return acr_tls__tlsAppConnection(fd, tls13DeriveAppSecrets(hk.get(sym("hs-secret")), sha256(tr), tlsCipherKeyLen(cipher)), null, cipher, alpn, peer);
  } else {
    return tlsAbort(fd);
  }
}

/** Whether this side still owes the peer its own KeyUpdate. */
// local
/** @param {AcrTls__TLSConnection} c @returns {boolean} */
function acr_tls__tlsUpdateOwed(c) {
  return acr_tls__tlsconnmetaUpdateOwed(acr_tls__tlsconnectionMeta(c));
}

/** Copy the state with one direction's traffic secret, key, IV and sequence replaced. */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {string} secret @param {string} key @param {string} iv @param {Word64} seq @param {boolean} owed @returns {AcrTls__TLSConnection} */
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
    acr_tls__tlsconnmetaWithUpdateOwed(acr_tls__tlsconnectionMeta(c), owed)
  );
}

/** Copy the state with one current direction's record sequence advanced. */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {Word64} seq @returns {AcrTls__TLSConnection} */
function acr_tls__tlsUpdateSeq(c, clientDir, seq) {
  return acr_tls__tlsSetDir(c, clientDir, (al_truthy(clientDir) ? acr_tls__tlsconnectionCSecret(c) : acr_tls__tlsconnectionSSecret(c)), (al_truthy(clientDir) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c)), (al_truthy(clientDir) ? acr_tls__tlsconnectionCIv(c) : acr_tls__tlsconnectionSIv(c)), seq, acr_tls__tlsUpdateOwed(c));
}

/**
 * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
 * sequence at zero, and record whether this side now owes the peer a KeyUpdate.
 */
// local
/** @param {AcrTls__TLSConnection} c @param {boolean} clientDir @param {boolean} owed @returns {AcrTls__TLSConnection} */
function acr_tls__tlsRotate(c, clientDir, owed) {
  const next = acr_tls__hkdfExpandLabel((al_truthy(clientDir) ? acr_tls__tlsconnectionCSecret(c) : acr_tls__tlsconnectionSSecret(c)), "traffic upd", "", 32n);
  return acr_tls__tlsSetDir(c, clientDir, next, acr_tls__hkdfExpandLabel(next, "key", "", tlsCipherKeyLen(acr_tls__acrTlsCipher(c))), acr_tls__hkdfExpandLabel(next, "iv", "", 12n), tlsSeqZero(), owed);
}

/** This endpoint's write sequence (the client direction for a client). */
// local
/** @param {AcrTls__TLSConnection} c @returns {Word64} */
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
  if (((!al_truthy(tlsSeqOk(seq))) ||
    (acr_tls__tlsWriteEnc(acr_tls__tlsconnectionFd(c), (al_truthy(client) ? acr_tls__tlsconnectionCKey(c) : acr_tls__tlsconnectionSKey(c)), (al_truthy(client) ? acr_tls__tlsconnectionCIv(c) : acr_tls__tlsconnectionSIv(c)), seq, 22n, (bytesByte(24n) + bytesU24Be(1n) + bytesByte((al_truthy(request) ? 1n : 0n)))) === null))) {
    return null;
  } else {
    return acr_tls__tlsRotate(c, client, null);
  }
}

/** Write application records without wrapping or resetting the current key's sequence. */
// local
/** @param {AcrTls__TLSConnection} conn @param {string} key @param {string} iv @param {string} data @param {bigint} off @param {Word64} seq @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__tlsWriteLoop(conn, key, iv, data, off, seq) {
  if ((off >= al_len(data))) {
    return acr_tls__tlsUpdateSeq(conn, acr_tls__tlsconnectionClient(conn), seq);
  } else {
    const fd = acr_tls__tlsconnectionFd(conn);
    const end = tlsChunkEnd(data, off);
    const wr = acr_tls__tlsWriteEnc(fd, key, iv, seq, 23n, al_sub(data, off, end));
    if ((wr === null)) {
      return tlsAbort(fd);
    } else {
      return acr_tls__tlsWriteLoop(conn, key, iv, data, end, tlsSeqNext(seq));
    }
  }
}

/**
 * Write application data, first sending any KeyUpdate the peer requested.
 * Use only the returned state; nil is terminal and already closes the socket.
 */
/** @param {AcrTls__TLSConnection} conn @param {string} data @caps !io @returns {(AcrTls__TLSConnection | null)} */
function acr_tls__acrTlsWrite(conn, data) {
  const c = (al_truthy(acr_tls__tlsUpdateOwed(conn)) ? acr_tls__tlsSendKeyUpdate(conn, null) : conn);
  if (((c === null) || (!al_truthy(tlsSeqOk(acr_tls__tlsWriteSeq(c)))))) {
    return tlsAbort(acr_tls__tlsconnectionFd(conn));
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
    return tlsAbort(acr_tls__tlsconnectionFd(conn));
  } else {
    return c;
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
      if (al_truthy(tlsTicketOk(m))) {
        return acr_tls__tlsPhApply(c, tail(msgs), aligned);
      } else {
        return null;
      }
    } else if (((al_at(m, 0n) === 24n) && al_truthy(aligned) && (tail(msgs) === null) && (al_at(m, 4n) <= 1n))) {
      return acr_tls__tlsRotate(c, al_bool((!al_truthy(acr_tls__tlsconnectionClient(c)))), al_or(acr_tls__tlsUpdateOwed(c), () => al_bool((al_at(m, 4n) === 1n))));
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
  if (((budget <= 0n) || (!al_truthy(tlsSeqOk(seq))))) {
    return null;
  } else {
    const m = acr_tls__tlsconnectionMeta(conn);
    const rr = acr_tls__tlsBufRecord(acr_tls__tlsconnectionFd(conn), acr_tls__tlsconnmetaRbuf(m), acr_tls__tlsconnmetaRoff(m), deadline);
    const rec = ((rr === null) ? null : al_at(rr, 0n));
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
      const c1 = acr_tls__tlsUpdateSeq(conn, al_bool((!al_truthy(client))), tlsSeqNext(seq));
      const m1 = acr_tls__tlsconnmetaWithRbuf(acr_tls__tlsconnectionMeta(c1), ((rr === null) ? "" : al_at(rr, 1n)));
      const next = acr_tls__tlsconnectionWithMeta(
        c1,
        acr_tls__tlsconnmetaWithRoff(m1, ((rr === null) ? 0n : al_at(rr, 2n)))
      );
      if ((ct === 22n)) {
        const sp = tlsPhSplit(body, 0n, pend, have, want, null, client);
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
 * Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
 * timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
 * A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
 */
// local
/** @param {bigint} fd @param {bigint} have @param {bigint} need @param {bigint} deadline @param {readonly string[]} acc @caps !io @returns {(string | null)} */
function acr_tls__tlsFillLoop(fd, have, need, deadline, acc) {
  if ((have >= need)) {
    if ((tail(acc) === null)) {
      return head(acc);
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const miss = al_wrap((need - have));
    const c = acrTcpReadOpt(fd, ((miss > 4096n) ? al_wrap((miss + 4096n)) : 4096n), tlsMsLeft(deadline));
    if (((c === null) || (al_len(c) === 0n))) {
      return null;
    } else {
      return acr_tls__tlsFillLoop(fd, al_wrap((have + al_len(c))), need, deadline, cons(c, acc));
    }
  }
}

/** Read-ahead buffer buf extended to at least need bytes. */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} need @param {bigint} deadline @caps !io @returns {(string | null)} */
function acr_tls__tlsFill(fd, buf, need, deadline) {
  if ((al_len(buf) >= need)) {
    return buf;
  } else if ((al_len(buf) === 0n)) {
    return acr_tls__tlsFillLoop(fd, 0n, need, deadline, null);
  } else {
    return acr_tls__tlsFillLoop(fd, al_len(buf), need, deadline, [buf]);
  }
}

/** The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read). */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} off @param {bigint} need @param {bigint} deadline @caps !io @returns {(string | null)} */
function acr_tls__tlsFillAt(fd, buf, off, need, deadline) {
  return acr_tls__tlsFill(fd, ((off === 0n) ? buf : al_sub(buf, off, al_len(buf))), need, deadline);
}

/**
 * Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
 * the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
 * two per record, and slicing never copies the unread tail.
 */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} off @param {bigint} deadline @caps !io @ensures al_truthy(tuple(tlsrecord, str, i64)) @returns {P} */
function acr_tls__tlsBufRecord(fd, buf, off, deadline) {
  const ok5 = al_bool((al_wrap((al_len(buf) - off)) >= 5n));
  const b0 = (al_truthy(ok5) ? buf : acr_tls__tlsFillAt(fd, buf, off, 5n, deadline));
  const b = ((b0 === null) ? "" : b0);
  const o = (al_truthy(ok5) ? off : 0n);
  const hdr = ((b0 === null) ? "" : al_sub(b, o, al_wrap((o + 5n))));
  if ((!al_truthy(tlsRecordHeaderOk(hdr)))) {
    return null;
  } else {
    const n = al_wrap((5n + u16BeAt(hdr, 3n)));
    const okb = al_bool((al_wrap((al_len(b) - o)) >= n));
    const all = (al_truthy(okb) ? b : acr_tls__tlsFillAt(fd, b, o, n, deadline));
    const o2 = (al_truthy(okb) ? o : 0n);
    const end = al_wrap((o2 + n));
    if ((all === null)) {
      return null;
    } else if ((end === al_len(all))) {
      return [[al_at(hdr, 0n), hdr, al_sub(all, al_wrap((o2 + 5n)), end)], "", 0n];
    } else {
      return [[al_at(hdr, 0n), hdr, al_sub(all, al_wrap((o2 + 5n)), end)], all, end];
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
  const sec = zeroBytes(32n);
  const iv = zeroBytes(12n);
  const conn = acr_tls__makeTlsconnection(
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
    acr_tls__makeTlsconnmeta(null, 4867n, "", "", "", 0n)
  );
  const ku = (bytesByte(24n) + bytesU24Be(1n) + bytesByte(1n));
  const nst = (bytesByte(4n) + bytesU24Be(15n) + bytesU32Be(3600n) + bytesU32Be(0n) + bytesByte(1n) + "a" + bytesU16Be(1n) + "b" + bytesU16Be(0n));
  const both = tlsPhSplit((nst + ku), 0n, null, 0n, -1n, null, true);
  const rot = (
    (both === null)
      ? null
      : acr_tls__tlsPhApply(conn, al_at(both, 0n), al_bool((al_at(both, 2n) === 0n)))
  );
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
        al_truthy(acr_tls__tlsUpdateOwed(rot))
          ? (
            al_equal(acr_tls__tlsconnectionSSecret(rot), acr_tls__hkdfExpandLabel(sec, "traffic upd", "", 32n)) &&
            (
              al_equal(word64Be(acr_tls__tlsconnectionSSeq(rot)), word64Be(tlsSeqZero())) &&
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
                                  al_bool((acr_tls__tlsPhApply(conn, [(bytesByte(24n) + bytesU24Be(1n) + bytesByte(2n))], true) === null)) &&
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
/** @template R @param {AcrTls__TLSConnection} conn @param {bigint} timeoutMs @caps !io @returns {([AcrTls__TLSConnection, R] | null)} */
function acr_tls__acrTlsRead(conn, timeoutMs) {
  return acr_tls__tlsReadLoop(conn, tlsDeadline(timeoutMs), null, 0n, -1n, 32n);
}

/**
 * Send close_notify when the write sequence is still usable but keep the socket open, so a server can drain
 * pipelined input before closing (RFC 9112 9.6). Returns whether the alert was written; conn is spent either way.
 */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {boolean} */
function acr_tls__acrTlsCloseNotify(conn) {
  const client = acr_tls__tlsconnectionClient(conn);
  return al_bool((!(acr_tls__tlsWriteEnc(acr_tls__tlsconnectionFd(conn), (al_truthy(client) ? acr_tls__tlsconnectionCKey(conn) : acr_tls__tlsconnectionSKey(conn)), (al_truthy(client) ? acr_tls__tlsconnectionCIv(conn) : acr_tls__tlsconnectionSIv(conn)), acr_tls__tlsWriteSeq(conn), 21n, bytesU16Be(256n)) === null)));
}

/** Send close_notify when the write sequence is still usable, then release the socket once. */
/** @param {AcrTls__TLSConnection} conn @caps !io @returns {boolean} */
function acr_tls__acrTlsClose(conn) {
  const fd = acr_tls__tlsconnectionFd(conn);
  acr_tls__acrTlsCloseNotify(conn);
  return acrTcpClose(fd);
}

/** Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256). */
/** @param {AcrTls__TLSConnection} conn @returns {bigint} */
function acr_tls__acrTlsCipher(conn) {
  return acr_tls__tlsconnmetaCipher(acr_tls__tlsconnectionMeta(conn));
}

/** Negotiated ALPN protocol, or "" when none was agreed. */
/** @param {AcrTls__TLSConnection} conn @returns {string} */
function acr_tls__acrTlsAlpn(conn) {
  return acr_tls__tlsconnmetaAlpn(acr_tls__tlsconnectionMeta(conn));
}

/** Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response. */
/** @param {AcrTls__TLSConnection} conn @returns {boolean} */
function acr_tls__acrTlsUpdateOwed(conn) {
  return acr_tls__tlsUpdateOwed(conn);
}

/**
 * DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
 * verified client certificate on an mTLS server connection, or "" when the peer sent none.
 */
/** @param {AcrTls__TLSConnection} conn @returns {string} */
function acr_tls__acrTlsPeerCert(conn) {
  return acr_tls__tlsconnmetaPeerCert(acr_tls__tlsconnectionMeta(conn));
}

/** Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper. */
// local
/** @template R @param {bigint} fd @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {Pid<Tlshttpsreapermsg>} reaper @caps (!io !fs-ro !actors !e) @returns {boolean} */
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
/** @template R @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {ReadonlyMap<Pid<Httpsworkermsg>, bigint>} active @param {boolean} stopping @caps (!io !fs-ro !actors !e) @returns {boolean} */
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
 * Start HTTPS with a handler receiving :method, :path, :query and :body strings.
 * The returned listener handle supplies the bound port and supports stop.
 */
/** @template R @param {bigint} port @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !e) @returns {ReadonlyMap<string, bigint>} */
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
 * Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
 * Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
 * Application Data records are tolerated, so an empty-record peer fails fast.
 */
// local
/** @param {AcrTls__TLSConnection} conn @param {bigint} deadline @param {Httpacc} acc @param {bigint} maxLen @param {bigint} remEmpty @caps !io @returns {([AcrTls__TLSConnection, string] | null)} */
function acr_tls__acrHttpsReadReqLoop(conn, deadline, acc, maxLen, remEmpty) {
  if ((httpaccWant(acc) === -2n)) {
    return cons(conn, httpAccBytes(acc));
  } else if (((httpaccWant(acc) >= 0n) && (httpaccTotal(acc) >= httpaccWant(acc)))) {
    return cons(conn, al_sub(httpAccBytes(acc), 0n, httpaccWant(acc)));
  } else {
    const rd = acr_tls__acrTlsRead(conn, tlsMsLeft(deadline));
    if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
      return null;
    } else if ((al_len(tail(rd)) === 0n)) {
      if ((remEmpty <= 0n)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadReqLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
      }
    } else {
      const next = httpAccPush(acc, tail(rd), maxLen);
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
/** @template R @param {bigint} fd @param {string} certDer @param {string} privSeed @param {((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)} handler @caps (!io !fs-ro !actors !e) @returns {boolean} */
function acr_tls__acrHttpsHandleConn(fd, certDer, privSeed, handler) {
  const conn = acr_tls__tlsServerHs(fd, acr_tls__tlsServerCfg(certDer, privSeed), tlsDeadline(10000n));
  if ((conn === null)) {
    return null;
  } else {
    const rd = acr_tls__acrHttpsReadReqLoop(conn, tlsDeadline(30000n), httpAccNew(), 4194304n, 16n);
    if ((rd === null)) {
      return acrTcpClose(acr_tls__tlsconnectionFd(conn));
    } else {
      const conn2 = head(rd);
      const respWire = buildHttpResp(callHttpHandler(handler, tail(rd)));
      const conn3 = acr_tls__acrTlsWrite(conn2, respWire);
      if ((conn3 === null)) {
        return null;
      } else {
        return acr_tls__acrTlsClose(conn3);
      }
    }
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

/**
 * Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
 * linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
 */
// local
/** @param {AcrTls__TLSConnection} conn @param {bigint} deadline @param {Httpacc} acc @param {bigint} maxLen @param {bigint} remEmpty @caps !io @returns {([AcrTls__TLSConnection, string] | null)} */
function acr_tls__acrHttpsReadLoop(conn, deadline, acc, maxLen, remEmpty) {
  if (((httpaccWant(acc) >= 0n) && (httpaccTotal(acc) >= httpaccWant(acc)))) {
    return cons(conn, httpAccBytes(acc));
  } else {
    const rd = acr_tls__acrTlsRead(conn, tlsMsLeft(deadline));
    if ((rd === null)) {
      return null;
    } else if (al_eq(tail(rd), sym("eof"))) {
      return cons(head(rd), httpAccBytes(acc));
    } else if ((al_len(tail(rd)) === 0n)) {
      if ((remEmpty <= 0n)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
      }
    } else {
      const next = httpAccPush(acc, tail(rd), maxLen);
      if ((next === null)) {
        return null;
      } else {
        return acr_tls__acrHttpsReadLoop(head(rd), deadline, next, maxLen, 16n);
      }
    }
  }
}

/**
 * Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
 * whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
 */
// local
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {string} pinPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsRequestImpl(host, port, method, path, body, pinPub, timeoutMs) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if ((!(al_truthy(httpsWireAtomP(host)) &&
    al_truthy(httpsWireAtomP(method)) &&
    al_truthy(httpsWireAtomP(reqPath))))) {
    return null;
  } else {
    const deadline = tlsDeadline(timeoutMs);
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
    (!(al_truthy(httpsWireAtomP(host)) &&
      al_truthy(httpsWireAtomP(method)) &&
      al_truthy(httpsWireAtomP(reqPath)))))) {
    if ((conn === null)) {
      return null;
    } else {
      const _ = acrTcpClose(acr_tls__tlsconnectionFd(conn));
      return null;
    }
  } else {
    const req = (method + " " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
    const conn2 = acr_tls__acrTlsWrite(conn, req);
    if ((conn2 === null)) {
      return null;
    } else {
      const rdResult = acr_tls__acrHttpsReadLoop(conn2, deadline, httpAccNew(), 4194304n, 16n);
      if ((rdResult === null)) {
        const _ = acrTcpClose(acr_tls__tlsconnectionFd(conn2));
        return null;
      } else {
        const conn3 = head(rdResult);
        const resp = tail(rdResult);
        acr_tls__acrTlsClose(conn3);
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

/**
 * Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
 * Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {string} method @param {string} path @param {string} body @param {string} caPemOrPath @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(string | null)} */
function acr_tls__acrHttpsRequestCa(host, port, sni, method, path, body, caPemOrPath, timeoutMs) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if ((!(al_truthy(httpsWireAtomP(host)) &&
    al_truthy(httpsWireAtomP(sni)) &&
    al_truthy(httpsWireAtomP(method)) &&
    al_truthy(httpsWireAtomP(reqPath))))) {
    return null;
  } else {
    const deadline = tlsDeadline(timeoutMs);
    const pem = x509LoadCaArgument(caPemOrPath);
    return acr_tls__acrHttpsRequestConnection(acr_tls__tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), timeoutMs), httpsHostHeader(sni), method, reqPath, body, deadline);
  }
}

